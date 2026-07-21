import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_gateway.dart';
import 'package:nexusflow_mobile/core/network/no_internet_interceptor.dart';
import 'package:nexusflow_mobile/features/iot_modules/data/models/iot_modules_flow_model.dart';

abstract interface class DashboardRemoteDataSource {
  /// Fetches dashboard module configuration from GET /ui/flow/{flowId}.
  Future<IoTModulesFlowModel> getModulesFlow(String flowId);

  /// Subscribes to a specific module topic and yields incoming JSON payloads.
  Stream<Map<String, dynamic>> subscribeToModuleData(String topic);

  /// Publishes a command payload to a topic.
  Future<void> publishCommand(String topic, Map<String, dynamic> payload);

  /// Toggles flow skip-logic for a connected GPIO output node.
  Future<void> setSkipLogic({
    required String flowId,
    required String nodeId,
    required bool skip,
  });
}

class DashboardRemoteDataSourceImpl implements DashboardRemoteDataSource {
  final Dio dio;
  final MqttGateway mqttGateway;

  DashboardRemoteDataSourceImpl(this.dio, this.mqttGateway);

  @override
  Future<IoTModulesFlowModel> getModulesFlow(String flowId) async {
    try {
      // The endpoint returns the flow dashboard config plus its UI items.
      final response = await dio.get('/ui/flow/$flowId');
      if (response.statusCode == 200) {
        return IoTModulesFlowModel.fromJson(
          response.data as Map<String, dynamic>,
        );
      } else {
        throw ServerException(_messageFromResponse(response.data));
      }
    } on DioException catch (e) {
      throw ServerException(messageFromDioException(e));
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(e.toString());
    }
  }

  @override
  Stream<Map<String, dynamic>> subscribeToModuleData(String topic) async* {
    try {
      await for (final payload in mqttGateway.subscribeText(topic)) {
        try {
          final decoded = json.decode(payload);
          if (decoded is Map<String, dynamic>) {
            yield decoded;
          } else {
            yield {'__value': decoded};
          }
        } catch (e) {
          yield {'__rawText': payload};
        }
      }
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException('Failed to subscribe to module data: $e');
    }
  }

  @override
  Future<void> publishCommand(
    String topic,
    Map<String, dynamic> payload,
  ) async {
    try {
      await mqttGateway.publishJson(topic, payload);
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException('Failed to publish command: $e');
    }
  }

  @override
  Future<void> setSkipLogic({
    required String flowId,
    required String nodeId,
    required bool skip,
  }) async {
    try {
      final response = await dio.post(
        '/flows/$flowId/skip-logic',
        data: {'nodeId': nodeId, 'skip': skip},
      );

      final statusCode = response.statusCode ?? 0;
      if (statusCode < 200 || statusCode >= 300) {
        throw ServerException(
          _messageFromResponse(response.data, 'Failed to update control mode'),
          statusCode: response.statusCode,
        );
      }
    } on DioException catch (e) {
      throw ServerException(
        messageFromDioException(e, fallback: 'Failed to update control mode'),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException('Failed to update control mode: $e');
    }
  }

  String _messageFromResponse(
    dynamic data, [
    String fallback = 'Unknown error',
  ]) {
    if (data is Map && data['message'] != null) {
      return data['message'].toString();
    }
    if (data is String && data.trim().isNotEmpty) return data;
    return fallback;
  }
}
