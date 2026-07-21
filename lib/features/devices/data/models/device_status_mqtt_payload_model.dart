class DeviceStatusMqttPayloadModel {
  final bool isOnline;
  final DateTime timestamp;

  const DeviceStatusMqttPayloadModel({
    required this.isOnline,
    required this.timestamp,
  });

  factory DeviceStatusMqttPayloadModel.fromJson(Map<String, dynamic> json) {
    final rawTimestamp = json['timestamp'];
    final timestampSeconds = rawTimestamp is num ? rawTimestamp.toInt() : 0;

    return DeviceStatusMqttPayloadModel(
      isOnline: json['online'] as bool? ?? false,
      timestamp: DateTime.fromMillisecondsSinceEpoch(timestampSeconds * 1000),
    );
  }
}
