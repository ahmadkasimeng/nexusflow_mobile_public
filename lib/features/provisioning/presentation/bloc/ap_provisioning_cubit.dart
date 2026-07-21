import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:wifi_iot/wifi_iot.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/usecases/provisioning_usecases.dart';

part 'ap_provisioning_state.dart';

class ApProvisioningCubit extends Cubit<ApProvisioningState> {
  final GetCurrentWifiSSID _getCurrentWifiSSID;
  final GetDeviceRegistrationCode _getDeviceRegistrationCode;
  final ProvisionDevice _provisionDevice;
  final MqttConnectionManager _mqttConnectionManager;

  // Expected SSID for the device AP
  static const String targetSSID = "ESP32_Setup";

  ApProvisioningCubit({
    required GetCurrentWifiSSID getCurrentWifiSSID,
    required GetDeviceRegistrationCode getDeviceRegistrationCode,
    required ProvisionDevice provisionDevice,
    required MqttConnectionManager mqttConnectionManager,
  }) : _getCurrentWifiSSID = getCurrentWifiSSID,
       _getDeviceRegistrationCode = getDeviceRegistrationCode,
       _mqttConnectionManager = mqttConnectionManager,
       _provisionDevice = provisionDevice,
       super(ApProvisioningInitial()) {
    _mqttConnectionManager.pauseReconnection(
      MqttPauseReason.provisioning,
      disconnectNow: true,
    );
  }

  bool _isCancelled = false;
  String? _registrationCode;
  DateTime? _registrationCodeExpiresAt;
  String? _registrationCodeErrorMessage;

  static void releaseProvisioningHold(
    MqttConnectionManager mqttConnectionManager,
  ) {
    mqttConnectionManager.resumeReconnection(
      MqttPauseReason.provisioning,
      resetBackoff: true,
    );
    unawaited(_resetWifiRouting());
  }

  void cancelOperation() {
    _isCancelled = true;
    _clearRegistrationCode();
    AppLogger.i("ApProvisioning: Operation cancelled by user");
    if (!isClosed) {
      emit(
        ApProvisioningInitial(),
      ); // Or revert to previous state? Initial is safest for now.
    }
  }

  Future<void> connectToDeviceAp({required String accessPointPassword}) async {
    _isCancelled = false;
    AppLogger.i('ApProvisioning: Attempting to connect to the device AP');
    if (isClosed) return;
    final passwordError = validateAccessPointPassword(accessPointPassword);
    if (passwordError != null) {
      emit(ApProvisioningFailure(passwordError));
      return;
    }
    emit(ApProvisioningLoading());
    try {
      // Always fetch/refresh registration code before moving traffic to ESP AP.
      await WiFiForIoTPlugin.forceWifiUsage(false);
      final code = await _getOrRefreshRegistrationCode(onEspAp: false);
      if (_isCancelled || isClosed) return;
      if (code == null) {
        if (!isClosed) {
          emit(
            ApProvisioningFailure(
              _registrationCodeErrorMessage ??
                  "Failed to fetch registration code. Check your internet and try again.",
            ),
          );
        }
        return;
      }

      // Route device traffic through the SoftAP for local provisioning endpoint.
      await WiFiForIoTPlugin.forceWifiUsage(true);

      final isConnected = await WiFiForIoTPlugin.connect(
        targetSSID,
        password: accessPointPassword,
        security: NetworkSecurity.WPA,
        joinOnce: true,
      );

      if (_isCancelled || isClosed) {
        AppLogger.i(
          "ApProvisioning: Connection finished but operation was cancelled/closed",
        );
        return;
      }

      if (isConnected) {
        AppLogger.i('ApProvisioning: Connected to the device AP');
        // Wait a moment for IP allocation
        await Future.delayed(const Duration(seconds: 2));
        if (isClosed) return;
        emit(ApProvisioningWifiConnected(targetSSID));
      } else {
        AppLogger.e('ApProvisioning: Failed to connect to the device AP');
        if (isClosed) return;
        checkWifiConnection();
      }
    } catch (_) {
      AppLogger.e('ApProvisioning: Device AP connection failed unexpectedly');
      if (isClosed) return;
      checkWifiConnection();
    }
  }

  static String? validateAccessPointPassword(String password) {
    if (password.length < 8 || password.length > 63) {
      return 'Enter the 8–63 character device Wi-Fi password printed on the '
          'device or shown during device setup.';
    }
    return null;
  }

  Future<void> submitCredentials({
    required String ssid,
    required String password,
    required String espName,
    required String backendUrl,
    required String mqttServer,
    required int mqttPort,
    required bool mqttUseTls,
  }) async {
    final bool startedFromEspAp = state is ApProvisioningWifiConnected;
    _isCancelled = false;
    AppLogger.i('ApProvisioning: Submitting device configuration');
    if (isClosed) return;
    emit(ApProvisioningLoading());

    // Try to refresh code via internet path first (mobile data/validated network).
    await WiFiForIoTPlugin.forceWifiUsage(false);

    String? code = await _getOrRefreshRegistrationCode(
      onEspAp: startedFromEspAp,
    );
    if (_isCancelled || isClosed) return;
    if (code == null) {
      if (!isClosed) {
        emit(
          ApProvisioningFailure(
            _registrationCodeErrorMessage ??
                "Failed to fetch registration code. Check your internet and try again.",
          ),
        );
      }
      return;
    }

    // Bind local provisioning request to ESP AP.
    await WiFiForIoTPlugin.forceWifiUsage(true);

    var res = await _provisionDevice(
      ProvisionDeviceParams(
        ssid: ssid,
        password: password,
        code: code,
        espName: espName,
        backendUrl: backendUrl,
        mqttServer: mqttServer,
        mqttPort: mqttPort,
        mqttUseTls: mqttUseTls,
      ),
    );

    String? provisioningFailureMessage;
    res.fold((failure) => provisioningFailureMessage = failure.message, (_) {});
    if (provisioningFailureMessage != null &&
        _isRegistrationCodeExpiryError(provisioningFailureMessage!)) {
      AppLogger.w(
        "ApProvisioning: Registration code expired during submit, retrying once",
      );
      await WiFiForIoTPlugin.forceWifiUsage(false);
      code = await _forceRefreshRegistrationCode(onEspAp: startedFromEspAp);
      if (code == null) {
        if (!isClosed) {
          emit(
            ApProvisioningFailure(
              _registrationCodeErrorMessage ??
                  _buildCodeRefreshWhileApMessage(),
            ),
          );
        }
        return;
      } else {
        await WiFiForIoTPlugin.forceWifiUsage(true);
        res = await _provisionDevice(
          ProvisionDeviceParams(
            ssid: ssid,
            password: password,
            code: code,
            espName: espName,
            backendUrl: backendUrl,
            mqttServer: mqttServer,
            mqttPort: mqttPort,
            mqttUseTls: mqttUseTls,
          ),
        );
      }
    }

    if (_isCancelled || isClosed) return;

    res.fold(
      (failure) {
        AppLogger.e('ApProvisioning: Device configuration failed');
        if (!isClosed) emit(ApProvisioningFailure(failure.message));
      },
      (_) {
        AppLogger.i("ApProvisioning Success");
        if (!isClosed) emit(ApProvisioningSuccess());
      },
    );
  }

  Future<void> checkWifiConnection() async {
    AppLogger.i("ApProvisioning: Checking Wi-Fi Connection");
    if (isClosed) return;
    emit(ApProvisioningLoading());
    final res = await _getCurrentWifiSSID(NoParams());

    if (isClosed) return;

    res.fold(
      (failure) {
        AppLogger.e('ApProvisioning: Wi-Fi connection check failed');
        if (!isClosed) emit(ApProvisioningFailure(failure.message));
      },
      (ssid) {
        AppLogger.d('ApProvisioning: Wi-Fi connection check completed');
        if (!isClosed) {
          if (ssid == targetSSID) {
            emit(ApProvisioningWifiConnected(ssid!));
          } else {
            _clearRegistrationCode();
            emit(ApProvisioningWifiDisconnected(currentSsid: ssid));
          }
        }
      },
    );
  }

  @override
  Future<void> close() async {
    _clearRegistrationCode();
    releaseProvisioningHold(_mqttConnectionManager);
    return super.close();
  }

  static Future<void> _resetWifiRouting() async {
    try {
      await WiFiForIoTPlugin.forceWifiUsage(false);
    } catch (_) {
      AppLogger.e('ApProvisioning: Failed to reset Wi-Fi routing');
    }
  }

  bool _hasValidRegistrationCode() {
    if (_registrationCode == null || _registrationCodeExpiresAt == null) {
      return false;
    }
    return DateTime.now().toUtc().isBefore(_registrationCodeExpiresAt!);
  }

  void _cacheRegistrationCode(String code, DateTime expiresAt) {
    _registrationCode = code;
    _registrationCodeExpiresAt = expiresAt.toUtc();
  }

  Future<String?> _getOrRefreshRegistrationCode({required bool onEspAp}) async {
    _registrationCodeErrorMessage = null;
    if (_hasValidRegistrationCode()) {
      return _registrationCode;
    }

    final result = await _getDeviceRegistrationCode(NoParams());
    return result.fold(
      (failure) {
        AppLogger.e('ApProvisioning: Failed to fetch registration code');
        _registrationCodeErrorMessage = onEspAp
            ? _buildCodeRefreshWhileApMessage()
            : "Unable to get a registration code. Connect to internet and try again.";
        return null;
      },
      (registrationCode) {
        _cacheRegistrationCode(
          registrationCode.code,
          registrationCode.expiresAt,
        );
        return registrationCode.code;
      },
    );
  }

  Future<String?> _forceRefreshRegistrationCode({required bool onEspAp}) async {
    _clearRegistrationCode();
    return _getOrRefreshRegistrationCode(onEspAp: onEspAp);
  }

  bool _isRegistrationCodeExpiryError(String message) {
    final normalized = message.toLowerCase();
    return normalized.contains('code') && normalized.contains('expire');
  }

  void _clearRegistrationCode() {
    _registrationCode = null;
    _registrationCodeExpiresAt = null;
  }

  String _buildCodeRefreshWhileApMessage() {
    return "Your device registration code expired while connected to "
        "$targetSSID. Turn on mobile data or connect to another Wi-Fi with internet, "
        "then start provisioning again.";
  }
}
