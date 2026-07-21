import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/provisioning/data/datasources/provisioning_backend_data_source.dart';
import 'package:nexusflow_mobile/features/provisioning/data/models/manual_device_registration_model.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/device_registration_code.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/manual_device_registration.dart';

class ProvisioningBackendDataSourceImpl
    implements ProvisioningBackendDataSource {
  final Dio dio;

  ProvisioningBackendDataSourceImpl(this.dio);

  @override
  Future<DeviceRegistrationCode> getDeviceRegistrationCode() async {
    try {
      final response = await dio.get(
        '/devices/registration-code',
        options: Options(
          validateStatus: (status) => status != null && status < 600,
        ),
      );

      final data = response.data;

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data is Map<String, dynamic>) {
        final code = data['code'];
        final expiresAtRaw = data['expiresAt'];
        final expiresInMinutesRaw = data['expiresInMinutes'];

        if (code is! String || code.isEmpty) {
          throw ServerException('Invalid registration code in server response');
        }

        final expiresAt = DateTime.tryParse(expiresAtRaw?.toString() ?? '');
        if (expiresAt == null) {
          throw ServerException('Invalid code expiry date in server response');
        }

        final expiresInMinutes = expiresInMinutesRaw is int
            ? expiresInMinutesRaw
            : int.tryParse(expiresInMinutesRaw?.toString() ?? '');
        if (expiresInMinutes == null) {
          throw ServerException('Invalid expiry duration in server response');
        }

        return DeviceRegistrationCode(
          code: code,
          expiresAt: expiresAt.toUtc(),
          expiresInMinutes: expiresInMinutes,
        );
      }

      throw ServerException(
        _extractErrorMessage(
          data,
          fallback:
              'Failed to get registration code (Status: ${response.statusCode})',
        )!,
      );
    } on DioException catch (e) {
      AppLogger.e('Registration code request failed (${e.type})');
      throw ServerException(
        _extractErrorMessage(
          e.response?.data,
          fallback: 'Could not contact the registration service.',
        )!,
      );
    } on ServerException {
      rethrow;
    } catch (_) {
      AppLogger.e('Unexpected registration code request failure');
      throw ServerException('Unexpected registration service failure.');
    }
  }

  @override
  Future<ManualDeviceRegistration> registerDeviceManually({
    required String macAddress,
    required String mqttPass,
    String? name,
  }) async {
    try {
      final registrationCode = await getDeviceRegistrationCode();
      final response = await dio.post(
        '/devices/verify-registration-code',
        data: {
          'code': registrationCode.code,
          'macAddress': macAddress,
          if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
          'mqtt_pass': mqttPass,
        },
        options: Options(
          contentType: Headers.jsonContentType,
          validateStatus: (status) => status != null && status < 600,
        ),
      );

      final data = response.data;
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data is Map<String, dynamic>) {
        return ManualDeviceRegistrationModel.fromJson(data);
      }

      throw ServerException(
        _extractErrorMessage(
          data,
          fallback:
              'Failed to register device (Status: ${response.statusCode})',
        )!,
      );
    } on DioException catch (e) {
      AppLogger.e('Manual device registration request failed (${e.type})');
      throw ServerException(
        _extractErrorMessage(
          e.response?.data,
          fallback: 'Could not contact the device registration service.',
        )!,
      );
    } on FormatException catch (e) {
      AppLogger.e('Manual device registration response was invalid');
      throw ServerException(e.message);
    } on ServerException {
      rethrow;
    } catch (_) {
      AppLogger.e('Unexpected manual device registration failure');
      throw ServerException('Unexpected device registration failure.');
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
