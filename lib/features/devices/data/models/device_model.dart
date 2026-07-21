import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';

class DeviceModel extends Device {
  DeviceModel({
    required super.id,
    required super.name,
    required super.macAddress,
    super.activeFlowId,
    required super.status,
    required super.lastActiveAt,
    super.resetWifiTopic,
    super.deviceOnlineStatusTopic,
    super.deviceMetricsTopic,
  });

  factory DeviceModel.fromJson(Map<String, dynamic> json) {
    final resolvedId =
        json['deviceId']?.toString() ??
        json['id']?.toString() ??
        json['_id']?.toString() ??
        '';

    return DeviceModel(
      id: resolvedId,
      name: json['name'],
      macAddress: json['macAddress'],
      activeFlowId: json['activeFlowId'],
      status: json['status'],
      resetWifiTopic: json['resetWifiTopic'] as String?,
      deviceOnlineStatusTopic: json['deviceOnlineStatusTopic'] as String?,
      deviceMetricsTopic: json['deviceMetricsTopic'] as String?,
      lastActiveAt: json['lastActiveAt'] != null
          ? DateTime.parse(json['lastActiveAt'] as String)
          : DateTime.now(),
    );
  }
}
