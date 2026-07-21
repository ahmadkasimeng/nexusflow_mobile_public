import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/notification_history_page_model.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

abstract interface class NotificationRemoteDataSource {
  Future<void> recordReceipts({
    required List<String> notificationIds,
    required DateTime receivedAt,
    CancelToken? cancelToken,
  });

  Future<NotificationHistoryPageModel> getNotificationHistory({
    required DateTime since,
    required int limit,
    required int page,
    CancelToken? cancelToken,
  });

  Future<void> markHandled(String notificationId, {CancelToken? cancelToken});
}

class NotificationRemoteDataSourceImpl implements NotificationRemoteDataSource {
  NotificationRemoteDataSourceImpl(this._authenticatedDio);

  final Dio _authenticatedDio;

  @override
  Future<void> recordReceipts({
    required List<String> notificationIds,
    required DateTime receivedAt,
    CancelToken? cancelToken,
  }) async {
    if (notificationIds.isEmpty) return;

    try {
      // Receipts are flushed only for the active user. Keeping this request on
      // the authenticated client binds it to that session's bearer, cookies,
      // CSRF token, cancellation stamp, and retry policy.
      await _authenticatedDio.post(
        '/v1/notifications/receipts',
        data: {
          'notification_ids': notificationIds,
          'received_at': receivedAt.toUtc().toIso8601String(),
        },
        cancelToken: cancelToken,
      );
    } on DioException catch (error, stackTrace) {
      AppLogger.e(
        'Failed to record notification receipts; '
        'status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw ServerException(
        _extractMessage(
          error.response?.data,
          fallback: error.message ?? 'Failed to record notification receipts',
        ),
        statusCode: error.response?.statusCode,
      );
    }
  }

  @override
  Future<NotificationHistoryPageModel> getNotificationHistory({
    required DateTime since,
    required int limit,
    required int page,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _authenticatedDio.get(
        '/v1/notifications/history',
        queryParameters: {
          'since': since.toUtc().toIso8601String(),
          'limit': limit,
          'page': page,
        },
        cancelToken: cancelToken,
      );
      return NotificationHistoryPageModel.fromJson(response.data);
    } on DioException catch (error, stackTrace) {
      AppLogger.e(
        'Failed to fetch notification history; '
        'status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw ServerException(
        _extractMessage(
          error.response?.data,
          fallback: error.message ?? 'Failed to fetch notification history',
        ),
        statusCode: error.response?.statusCode,
      );
    }
  }

  @override
  Future<void> markHandled(
    String notificationId, {
    CancelToken? cancelToken,
  }) async {
    try {
      await _authenticatedDio.post(
        '/v1/notifications/$notificationId/handled',
        data: const <String, dynamic>{},
        cancelToken: cancelToken,
      );
    } on DioException catch (error, stackTrace) {
      AppLogger.e(
        'Failed to mark notification handled; '
        'status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw ServerException(
        _extractMessage(
          error.response?.data,
          fallback: error.message ?? 'Failed to mark notification handled',
        ),
        statusCode: error.response?.statusCode,
      );
    }
  }

  String _extractMessage(dynamic data, {required String fallback}) {
    if (data is Map<String, dynamic>) {
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) return message;
    }
    return fallback;
  }
}
