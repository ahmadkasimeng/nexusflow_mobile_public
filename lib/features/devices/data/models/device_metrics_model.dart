import 'package:nexusflow_mobile/features/devices/domain/entity/device_metrics.dart';

class DeviceMetricsModel extends DeviceMetrics {
  DeviceMetricsModel({
    required super.macAddress,
    required super.core0,
    required super.core1,
    required super.ramSize,
    required super.ramFree,
  });

  factory DeviceMetricsModel.fromMqttJson(
    Map<String, dynamic> json,
    String macAddress,
  ) {
    return DeviceMetricsModel(
      macAddress: macAddress,
      core0: (json['core0'] as num?)?.toDouble() ?? 0.0,
      core1: (json['core1'] as num?)?.toDouble() ?? 0.0,
      ramSize: (json['size'] as num?)?.toInt() ?? 0,
      ramFree: (json['free'] as num?)?.toInt() ?? 0,
    );
  }
}
