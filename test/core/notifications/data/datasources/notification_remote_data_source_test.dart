import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/notifications/data/datasources/notification_remote_data_source.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  test('records receipts through the injected authenticated client', () async {
    final dio = _MockDio();
    final cancelToken = CancelToken();
    final receivedAt = DateTime.utc(2026, 7, 21, 10, 30);
    when(
      () => dio.post<dynamic>(
        '/v1/notifications/receipts',
        data: any(named: 'data'),
        cancelToken: cancelToken,
      ),
    ).thenAnswer(
      (_) async => Response<dynamic>(
        requestOptions: RequestOptions(path: '/v1/notifications/receipts'),
        statusCode: 204,
      ),
    );
    final dataSource = NotificationRemoteDataSourceImpl(dio);

    await dataSource.recordReceipts(
      notificationIds: const ['notification-1'],
      receivedAt: receivedAt,
      cancelToken: cancelToken,
    );

    verify(
      () => dio.post<dynamic>(
        '/v1/notifications/receipts',
        data: {
          'notification_ids': ['notification-1'],
          'received_at': receivedAt.toIso8601String(),
        },
        cancelToken: cancelToken,
      ),
    ).called(1);
  });
}
