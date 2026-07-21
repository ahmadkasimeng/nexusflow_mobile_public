import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/config/app_environment.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/provisioning/data/datasources/esp32_provisioning_data_source.dart';

class Esp32ProvisioningDataSourceImpl implements Esp32ProvisioningDataSource {
  static const String defaultBaseUrl = 'http://192.168.4.1';
  static const Duration _requestTimeout = Duration(seconds: 7);

  final Dio _dio;

  /// Creates an isolated local-network client by default.
  ///
  /// The authenticated backend Dio must never be passed here: the ESP32 setup
  /// AP intentionally has no internet, and local requests must not carry
  /// backend connectivity, CSRF, cookie, authorization, or refresh interceptors.
  Esp32ProvisioningDataSourceImpl({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: defaultBaseUrl,
              connectTimeout: _requestTimeout,
              sendTimeout: _requestTimeout,
              receiveTimeout: _requestTimeout,
            ),
          );

  @override
  Future<void> provisionDevice({
    required String ssid,
    required String password,
    required String code,
    required String espName,
    required String backendUrl,
    required String mqttServer,
    required int mqttPort,
    required bool mqttUseTls,
  }) async {
    try {
      final normalizedBackendUrl =
          AppEnvironment.validateProvisionedDeviceBackendUrl(backendUrl);
      _validateMqttEndpoint(mqttServer, mqttPort);
      AppEnvironment.validateMqttTransport(
        host: mqttServer,
        useTls: mqttUseTls,
      );

      final response = await _dio.post(
        '/provision',
        data: {
          'ssid': ssid,
          'password': password,
          'code': code,
          'esp_name': espName,
          'backend_url': normalizedBackendUrl,
          'mqtt_server': mqttServer.trim(),
          'mqtt_port': mqttPort,
          'mqtt_use_tls': mqttUseTls,
        },
        options: Options(
          contentType: Headers.jsonContentType,
          validateStatus: (status) => status != null && status < 600,
        ),
      );

      final data = response.data;

      if (response.statusCode == 200) {
        if (data is Map && data['status'] == 'success') {
          return;
        }

        final error = _extractErrorMessage(data);
        if (error != null) throw ServerException(error);
        AppLogger.w('Provisioning: Received an unexpected success response');
        throw ServerException('Invalid response from device');
      }

      throw ServerException(
        _extractErrorMessage(data) ??
            'Unknown error from device (Status: ${response.statusCode})',
      );
    } on FormatException catch (e) {
      throw ServerException(e.message);
    } on StateError catch (e) {
      throw ServerException(e.message);
    } on DioException catch (e) {
      AppLogger.e('Provisioning: Device request failed (${e.type})');
      throw ServerException(
        _extractErrorMessage(
              e.response?.data,
              fallback: 'Could not contact the device setup endpoint.',
            ) ??
            'Could not contact the device setup endpoint.',
      );
    } on ServerException {
      rethrow;
    } catch (_) {
      AppLogger.e('Provisioning: Unexpected device request failure');
      throw ServerException('Unexpected device provisioning failure.');
    }
  }

  void _validateMqttEndpoint(String host, int port) {
    if (host.trim().isEmpty ||
        host.contains('://') ||
        host.contains('/') ||
        host.contains(RegExp(r'\s'))) {
      throw const FormatException(
        'MQTT server must be a hostname or IP address without a scheme.',
      );
    }
    if (port < 1 || port > 65535) {
      throw const FormatException('MQTT port must be between 1 and 65535.');
    }
  }

  String? _extractErrorMessage(dynamic data, {String? fallback}) {
    if (data is Map) {
      final error = data['error'] ?? data['message'];
      if (error is String && error.trim().isNotEmpty) {
        return error;
      }
    }
    return fallback;
  }
}
