import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';

class DeviceStatusModel extends DeviceStatus {
  const DeviceStatusModel({
    required super.deviceId,
    required super.lastSeen,
    required super.isOnline,
  });

  factory DeviceStatusModel.fromJson(Map<String, dynamic> json) {
    return DeviceStatusModel(
      deviceId: json['deviceId'] as String,
      lastSeen: DateTime.parse(json['lastSeen'] as String),
      isOnline: json['status'] == 'online',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'deviceId': deviceId,
      'lastSeen': lastSeen.toIso8601String(),
      'status': isOnline ? 'online' : 'offline',
    };
  }

  factory DeviceStatusModel.fromEntity(DeviceStatus status) {
    return DeviceStatusModel(
      deviceId: status.deviceId,
      lastSeen: status.lastSeen,
      isOnline: status.isOnline,
    );
  }
}
