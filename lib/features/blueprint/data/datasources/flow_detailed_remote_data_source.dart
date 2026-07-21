import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/blueprint/data/models/flow_detailed_model.dart';

abstract interface class FlowDetailedRemoteDataSource {
  Future<FlowDetailedModel> getFlowDetailed(String flowId);
}

class FlowDetailedRemoteDataSourceImpl implements FlowDetailedRemoteDataSource {
  final Dio dio;

  FlowDetailedRemoteDataSourceImpl(this.dio);

  @override
  Future<FlowDetailedModel> getFlowDetailed(String flowId) async {
    try {
      AppLogger.i('Loading flow details');
      final response = await dio.get('/flows/$flowId');

      final body = response.data;
      final payload = _extractPayload(body);

      AppLogger.d('Flow details response status=${response.statusCode}');

      return FlowDetailedModel.fromJson(payload);
    } on DioException catch (e, s) {
      final status = e.response?.statusCode;
      final message =
          _extractServerMessage(e.response?.data) ??
          'Failed to fetch flow details';

      AppLogger.e(
        'Loading flow details failed; '
        'status=$status, type=${e.type.name}',
        stackTrace: s,
      );
      throw ServerException(message, statusCode: status);
    } on ServerException {
      rethrow;
    } catch (_, s) {
      AppLogger.e('Loading flow details failed unexpectedly', stackTrace: s);
      throw ServerException('Failed to fetch flow details');
    }
  }

  Map<String, dynamic> _extractPayload(dynamic body) {
    if (body is Map<String, dynamic>) {
      if (body['_id'] != null) {
        return body;
      }

      if (body['flow'] is Map<String, dynamic>) {
        return body['flow'] as Map<String, dynamic>;
      }
    }

    throw ServerException(
      '[blueprint_remote_data_source] Invalid /flows/{id} payload shape. '
      'Expected a map containing _id or a flow object.',
    );
  }

  String? _extractServerMessage(dynamic responseData) {
    if (responseData is Map<String, dynamic>) {
      final value = responseData['message'];
      if (value is String && value.trim().isNotEmpty) {
        return value;
      }
    }

    return null;
  }
}
