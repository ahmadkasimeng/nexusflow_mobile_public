import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_response_parser.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_gateway.dart';
import 'package:nexusflow_mobile/core/network/no_internet_interceptor.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/devices/data/models/device_metrics_model.dart';
import 'package:nexusflow_mobile/features/devices/data/models/device_status_model.dart';
import 'package:nexusflow_mobile/features/devices/data/models/device_status_mqtt_payload_model.dart';

import '../models/device_model.dart';

abstract class DeviceRemoteDataSource {
  Future<PaginatedResult<DeviceModel>> getDevicesPage(PaginationQuery query);
  Future<DeviceStatusModel> getDeviceStatus(String deviceId);
  Stream<DeviceStatusModel> subscribeToDeviceStatus(
    String deviceId,
    String statusTopic,
  );
  Stream<DeviceMetricsModel> subscribeToDeviceMetrics(
    String macAddress,
    String metricsTopic,
  );
  Future<void> resetDeviceWifi(String resetWifiTopic);
  Future<DeviceModel> linkFlowToDevice(String deviceId, String flowId);
  Future<String> unlinkFlowFromDevice(String deviceId);
  Future<String> deleteDevice(String deviceId);
}

class DeviceRemoteDataSourceImpl implements DeviceRemoteDataSource {
  final Dio dio;
  final MqttGateway mqttGateway;

  DeviceRemoteDataSourceImpl(this.dio, this.mqttGateway);

  @override
  Future<PaginatedResult<DeviceModel>> getDevicesPage(
    PaginationQuery query,
  ) async {
    try {
      AppLogger.i('Loading devices');

      final res = await dio.get(
        '/devices',
        queryParameters: query.toQueryParameters(),
      );

      return PaginatedResponseParser.parse<DeviceModel>(
        responseData: res.data,
        fromJson: DeviceModel.fromJson,
        source: 'device_remote_data_source',
      );
    } on DioException catch (e) {
      _logRequestFailure('Loading devices', e);
      throw ServerException(
        messageFromDioException(e, fallback: 'Server error'),
      );
    } on ServerException {
      rethrow;
    } catch (_) {
      AppLogger.e('Loading devices failed unexpectedly');
      throw ServerException('Failed to load devices');
    }
  }

  @override
  Future<DeviceStatusModel> getDeviceStatus(String deviceId) async {
    try {
      final res = await dio.get('/devices/$deviceId/status');

      return DeviceStatusModel(
        isOnline: res.data['status'] == 'online',
        lastSeen: DateTime.now(),
        deviceId: deviceId,
      );
    } on DioException catch (e) {
      _logRequestFailure('Loading device status', e);
      throw ServerException(
        messageFromDioException(e, fallback: 'Server error'),
      );
    } on ServerException {
      rethrow;
    } catch (_) {
      AppLogger.e('Loading device status failed unexpectedly');
      throw ServerException('Failed to load device status');
    }
  }

  @override
  Stream<DeviceStatusModel> subscribeToDeviceStatus(
    String deviceId,
    String statusTopic,
  ) async* {
    try {
      await for (final payload in mqttGateway.subscribeText(statusTopic)) {
        try {
          final jsonData = json.decode(payload) as Map<String, dynamic>;
          final statusPayload = DeviceStatusMqttPayloadModel.fromJson(jsonData);

          yield DeviceStatusModel(
            isOnline: statusPayload.isOnline,
            lastSeen: statusPayload.timestamp,
            deviceId: deviceId,
          );
        } catch (_) {
          AppLogger.e('Failed to parse device status payload');
        }
      }
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException('Failed to subscribe to device status');
    }
  }

  @override
  Stream<DeviceMetricsModel> subscribeToDeviceMetrics(
    String macAddress,
    String metricsTopic,
  ) async* {
    try {
      await for (final payload in mqttGateway.subscribeText(metricsTopic)) {
        try {
          final jsonData = json.decode(payload) as Map<String, dynamic>;
          yield DeviceMetricsModel.fromMqttJson(jsonData, macAddress);
        } catch (_) {
          AppLogger.e('Failed to parse device metrics payload');
        }
      }
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException('Failed to subscribe to device metrics');
    }
  }

  @override
  Future<void> resetDeviceWifi(String resetWifiTopic) async {
    try {
      await mqttGateway.publishRaw(resetWifiTopic, '');
      AppLogger.i('Published reset Wi-Fi command');
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException('Failed to reset Wi-Fi credentials');
    }
  }

  @override
  Future<DeviceModel> linkFlowToDevice(String deviceId, String flowId) async {
    try {
      final res = await dio.patch(
        '/devices/$deviceId/flow',
        data: {'flowId': flowId},
      );
      return DeviceModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      _logRequestFailure('Linking flow to device', e);
      throw ServerException(
        messageFromDioException(e, fallback: 'Server error'),
      );
    } on ServerException {
      rethrow;
    } catch (_) {
      AppLogger.e('Linking flow to device failed unexpectedly');
      throw ServerException('Failed to link flow to device');
    }
  }

  @override
  Future<String> unlinkFlowFromDevice(String deviceId) async {
    try {
      final res = await dio.delete('/devices/$deviceId/flow');

      final data = res.data;
      if (data is Map<String, dynamic> && data['message'] is String) {
        return data['message'] as String;
      }
      return 'Device unlinked from flow successfully';
    } on DioException catch (e) {
      _logRequestFailure('Unlinking flow from device', e);
      throw ServerException(
        messageFromDioException(e, fallback: 'Server error'),
        statusCode: e.response?.statusCode,
      );
    } on ServerException {
      rethrow;
    } catch (_) {
      AppLogger.e('Unlinking flow from device failed unexpectedly');
      throw ServerException('Failed to unlink flow from device');
    }
  }

  @override
  Future<String> deleteDevice(String deviceId) async {
    try {
      final res = await dio.delete('/devices/$deviceId');

      final data = res.data;
      if (data is Map<String, dynamic> && data['message'] is String) {
        return data['message'] as String;
      }
      return 'Device deleted successfully';
    } on DioException catch (e) {
      _logRequestFailure('Deleting device', e);
      throw ServerException(
        messageFromDioException(e, fallback: 'Server error'),
        statusCode: e.response?.statusCode,
      );
    } on ServerException {
      rethrow;
    } catch (_) {
      AppLogger.e('Deleting device failed unexpectedly');
      throw ServerException('Failed to delete device');
    }
  }

  void _logRequestFailure(String operation, DioException error) {
    AppLogger.e(
      '$operation failed; '
      'type=${error.type.name}, status=${error.response?.statusCode}',
    );
  }
}
