import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';

class PaginatedResponseParser {
  static const _requiredKeys = ['data', 'total', 'page', 'limit', 'totalPages'];

  static PaginatedResult<T> parse<T>({
    required dynamic responseData,
    required T Function(Map<String, dynamic> json) fromJson,
    required String source,
  }) {
    if (responseData is! Map<String, dynamic>) {
      throw ServerException(
        '[$source] Invalid paginated response: expected an object.',
      );
    }

    for (final key in _requiredKeys) {
      if (!responseData.containsKey(key)) {
        throw ServerException(
          '[$source] Invalid paginated response: missing "$key".',
        );
      }
    }

    final rawData = responseData['data'];
    if (rawData is! List) {
      throw ServerException(
        '[$source] Invalid paginated response: "data" must be a list.',
      );
    }

    final data = rawData
        .map((item) {
          if (item is! Map<String, dynamic>) {
            throw ServerException(
              '[$source] Invalid paginated response: list items must be objects.',
            );
          }
          return fromJson(item);
        })
        .toList(growable: false);

    final total = _asInt(responseData['total'], 'total', source);
    final page = _asInt(responseData['page'], 'page', source);
    final limit = _asInt(responseData['limit'], 'limit', source);
    final totalPages = _asInt(responseData['totalPages'], 'totalPages', source);

    return PaginatedResult<T>(
      data: data,
      total: total,
      page: page,
      limit: limit,
      totalPages: totalPages,
      hasMore: page < totalPages,
    );
  }

  static int _asInt(dynamic value, String key, String source) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    throw ServerException(
      '[$source] Invalid paginated response: "$key" must be a number.',
    );
  }
}
