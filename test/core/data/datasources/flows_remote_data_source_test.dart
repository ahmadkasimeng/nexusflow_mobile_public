import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/data/datasources/flows_remote_data_source.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';

class MockDio extends Mock implements Dio {}

void main() {
  late MockDio mockDio;
  late FlowsRemoteDataSourceImpl dataSource;

  setUp(() {
    mockDio = MockDio();
    dataSource = FlowsRemoteDataSourceImpl(mockDio);
  });

  group('getFlowsPage', () {
    test('parses paginated response data', () async {
      when(
        () => mockDio.get(
          '/flows',
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/flows'),
          statusCode: 200,
          data: {
            'data': [
              {'_id': 'flow-1', 'name': 'Flow 1', 'userId': 'user-1'},
            ],
            'total': 1,
            'page': 1,
            'limit': 10,
            'totalPages': 1,
          },
        ),
      );

      final page = await dataSource.getFlowsPage(
        const PaginationQuery(page: 1, limit: 10),
      );

      expect(page.data, hasLength(1));
      expect(page.data.first.id, 'flow-1');
      expect(page.page, 1);
      expect(page.totalPages, 1);
      expect(page.hasMore, false);
    });

    test('throws when payload is malformed', () async {
      when(
        () => mockDio.get(
          '/flows',
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/flows'),
          statusCode: 200,
          data: [],
        ),
      );

      expect(
        () =>
            dataSource.getFlowsPage(const PaginationQuery(page: 1, limit: 10)),
        throwsA(isA<ServerException>()),
      );
    });
  });

  group('updateFlowNotificationPreference', () {
    test('calls put with expected payload', () async {
      when(
        () => mockDio.put(
          '/v1/flows/flow-1/notification-preferences',
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(
            path: '/v1/flows/flow-1/notification-preferences',
          ),
          statusCode: 200,
        ),
      );

      await dataSource.updateFlowNotificationPreference(
        flowId: 'flow-1',
        notificationsEnabled: true,
      );

      verify(
        () => mockDio.put(
          '/v1/flows/flow-1/notification-preferences',
          data: {
            'notificationsEnabled': true,
            'channels': ['push'],
          },
        ),
      ).called(1);
    });
  });
}
