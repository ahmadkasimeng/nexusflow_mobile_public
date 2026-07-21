import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_response_parser.dart';

void main() {
  group('PaginatedResponseParser', () {
    test('parses a valid paginated payload', () {
      final result = PaginatedResponseParser.parse<Map<String, dynamic>>(
        responseData: {
          'data': [
            {'id': '1'},
            {'id': '2'},
          ],
          'total': 2,
          'page': 1,
          'limit': 10,
          'totalPages': 1,
        },
        fromJson: (json) => json,
        source: 'test',
      );

      expect(result.data, hasLength(2));
      expect(result.total, 2);
      expect(result.page, 1);
      expect(result.limit, 10);
      expect(result.totalPages, 1);
      expect(result.hasMore, false);
    });

    test('throws when a required key is missing', () {
      expect(
        () => PaginatedResponseParser.parse<Map<String, dynamic>>(
          responseData: {'data': [], 'total': 0, 'page': 1, 'limit': 10},
          fromJson: (json) => json,
          source: 'test',
        ),
        throwsA(isA<ServerException>()),
      );
    });

    test('throws when field types are invalid', () {
      expect(
        () => PaginatedResponseParser.parse<Map<String, dynamic>>(
          responseData: {
            'data': {},
            'total': 'x',
            'page': 1,
            'limit': 10,
            'totalPages': 1,
          },
          fromJson: (json) => json,
          source: 'test',
        ),
        throwsA(isA<ServerException>()),
      );
    });
  });
}
