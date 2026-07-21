import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_metrics.dart';

sealed class DeviceEvent {
  const DeviceEvent();
}

final class LoadDevicesEvent extends DeviceEvent {
  final String query;

  const LoadDevicesEvent({this.query = ''});
}

final class RefreshDevicesEvent extends DeviceEvent {
  const RefreshDevicesEvent();
}

final class LoadMoreDevicesEvent extends DeviceEvent {
  const LoadMoreDevicesEvent();
}

final class SearchDevicesEvent extends DeviceEvent {
  final String query;

  const SearchDevicesEvent({required this.query});
}

final class UpdateDeviceStatusEvent extends DeviceEvent {
  final String deviceId;
  final bool isOnline;
  final DateTime lastSeen;

  const UpdateDeviceStatusEvent({
    required this.deviceId,
    required this.isOnline,
    required this.lastSeen,
  });
}

final class DeleteDeviceEvent extends DeviceEvent {
  final String deviceId;

  const DeleteDeviceEvent({required this.deviceId});
}

final class ResetDeviceWifiEvent extends DeviceEvent {
  final String deviceId;
  final String resetWifiTopic;

  const ResetDeviceWifiEvent({
    required this.deviceId,
    required this.resetWifiTopic,
  });
}

final class UpdateDeviceMetricsEvent extends DeviceEvent {
  final String macAddress;
  final DeviceMetrics metrics;

  const UpdateDeviceMetricsEvent({
    required this.macAddress,
    required this.metrics,
  });
}

/// Internal event — fired when the global MQTT connection state changes.
/// This event should not be dispatched from outside [DeviceBloc].
final class MqttStateChangedEvent extends DeviceEvent {
  final MqttConnectionState mqttState;
  const MqttStateChangedEvent(this.mqttState);
}

/// Dispatched when the user taps the Link button on a device card.
final class LinkFlowToDeviceEvent extends DeviceEvent {
  final String deviceId;
  final String flowId;
  final String flowName;

  const LinkFlowToDeviceEvent({
    required this.deviceId,
    required this.flowId,
    required this.flowName,
  });
}

/// Dispatched when the user unlinks the currently selected flow.
final class UnlinkFlowFromDeviceEvent extends DeviceEvent {
  final String deviceId;

  const UnlinkFlowFromDeviceEvent({required this.deviceId});
}
