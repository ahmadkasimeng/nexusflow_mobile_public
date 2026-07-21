part of 'iot_modules_bloc.dart';

sealed class IotModulesEvent {}

final class LoadIoTModules extends IotModulesEvent {
  final String flowId;
  final bool retryMqttNow;

  LoadIoTModules(this.flowId, {this.retryMqttNow = false});
}

final class MqttMessageReceived extends IotModulesEvent {
  final String topic;
  final Map<String, dynamic> data;
  MqttMessageReceived({required this.topic, required this.data});
}

final class UpdateActuator extends IotModulesEvent {
  final IoTModule module;
  final int value;
  UpdateActuator({required this.module, required this.value});
}

final class SetModuleFloating extends IotModulesEvent {
  final IoTModule module;
  final bool isFloating;

  SetModuleFloating({required this.module, required this.isFloating});
}

final class ClearChartSeries extends IotModulesEvent {
  final List<String> chartKeys;

  ClearChartSeries({required this.chartKeys});
}
