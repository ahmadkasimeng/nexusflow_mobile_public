import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_device_registration_request_model.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

abstract interface class PushDeviceRegistrationRemoteDataSource {
  Future<void> registerDevice(
    PushDeviceRegistrationRequestModel request, {
    CancelToken? cancelToken,
  });
}

final class PushDeviceRegistrationCancelledException implements Exception {
  const PushDeviceRegistrationCancelledException();
}

class PushDeviceRegistrationRemoteDataSourceImpl
    implements PushDeviceRegistrationRemoteDataSource {
  PushDeviceRegistrationRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<void> registerDevice(
    PushDeviceRegistrationRequestModel request, {
    CancelToken? cancelToken,
  }) async {
    const endpoint = '/v1/notifications/devices/register';

    try {
      AppLogger.i('Registering push notification device');
      final response = await _dio.post(
        endpoint,
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      final statusCode = response.statusCode ?? 0;
      if (statusCode < 200 || statusCode >= 300) {
        AppLogger.e(
          'Push device registration returned non-success status. '
          'status=${response.statusCode}',
          stackTrace: StackTrace.current,
        );
        throw ServerException(
          _extractErrorMessage(
            response.data,
            fallback: 'Failed to register notification device',
          ),
          statusCode: response.statusCode,
        );
      }
      AppLogger.i('Push device registration succeeded.');
    } on DioException catch (error, stackTrace) {
      if (CancelToken.isCancel(error)) {
        throw const PushDeviceRegistrationCancelledException();
      }
      AppLogger.e(
        'Push device registration DioException. '
        'type=${error.type.name}, status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw ServerException(
        _extractErrorMessage(
          error.response?.data,
          fallback: error.message ?? 'Failed to register notification device',
        ),
        statusCode: error.response?.statusCode,
      );
    } catch (error, stackTrace) {
      if (error is ServerException) rethrow;
      AppLogger.e(
        'Unexpected push device registration error',
        stackTrace: stackTrace,
      );
      throw ServerException('Failed to register notification device');
    }
  }

  String _extractErrorMessage(dynamic data, {required String fallback}) {
    if (data is Map<String, dynamic>) {
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) return message;
    }
    return fallback;
  }
}
