import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/network/no_internet_interceptor.dart';
import 'package:nexusflow_mobile/core/data/models/flow_model.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_response_parser.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

abstract interface class FlowsRemoteDataSource {
  Future<PaginatedResult<FlowModel>> getFlowsPage(PaginationQuery query);
  Future<void> updateFlowNotificationPreference({
    required String flowId,
    required bool notificationsEnabled,
  });
}

class FlowsRemoteDataSourceImpl implements FlowsRemoteDataSource {
  final Dio dio;

  FlowsRemoteDataSourceImpl(this.dio);

  @override
  Future<PaginatedResult<FlowModel>> getFlowsPage(PaginationQuery query) async {
    try {
      final response = await dio.get(
        '/flows',
        queryParameters: query.toQueryParameters(),
      );
      if (response.statusCode == 200) {
        return PaginatedResponseParser.parse<FlowModel>(
          responseData: response.data,
          fromJson: FlowModel.fromJson,
          source: 'flows_remote_data_source',
        );
      } else {
        throw ServerException(response.data['message'] ?? 'Unknown error');
      }
    } on DioException catch (e) {
      throw ServerException(messageFromDioException(e));
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  @override
  Future<void> updateFlowNotificationPreference({
    required String flowId,
    required bool notificationsEnabled,
  }) async {
    final payload = <String, dynamic>{
      'notificationsEnabled': notificationsEnabled,
      'channels': const ['push'],
    };

    try {
      AppLogger.i('Updating flow notification preference');
      await dio.put(
        '/v1/flows/$flowId/notification-preferences',
        data: payload,
      );
      AppLogger.i('Flow notification preference updated');
    } on DioException catch (e, s) {
      final message = messageFromDioException(
        e,
        fallback: 'Failed to update flow notification preference',
      );
      AppLogger.e(
        'Flow notification preference update failed; '
        'status=${e.response?.statusCode}, type=${e.type.name}',
        stackTrace: s,
      );
      throw ServerException(message);
    } catch (_, s) {
      AppLogger.e(
        'Flow notification preference update failed unexpectedly',
        stackTrace: s,
      );
      throw ServerException('Failed to update flow notification preference');
    }
  }
}
