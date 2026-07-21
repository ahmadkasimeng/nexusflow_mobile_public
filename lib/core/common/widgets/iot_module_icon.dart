import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';

enum VisualState { deactivated, activated }

extension IotModuleIconData on IoTEntityType {
  IconData getIcon({VisualState? state}) {
    final effectiveState = state ?? VisualState.activated;
    switch (this) {
      case IoTEntityType.ledOutput:
        return effectiveState == VisualState.activated
            ? Icons.lightbulb
            : Icons.lightbulb_outline;
      case IoTEntityType.soilSensor:
        return Icons.compost;
      case IoTEntityType.rainSensor:
        return Icons.water_drop;
      case IoTEntityType.mq2Sensor:
        return Icons.local_fire_department;
      case IoTEntityType.pirSensor:
        return Icons.directions_run;
      case IoTEntityType.ultrasonicSensor:
        return Icons.settings_input_antenna;
      case IoTEntityType.dht11:
      case IoTEntityType.dht22:
        return Icons.thermostat;
      case IoTEntityType.dacOutput:
        return Icons.settings_input_component;
      case IoTEntityType.pwmOutput:
        return Icons.tune;
      case IoTEntityType.servoMotor:
        return Icons.autorenew;
      case IoTEntityType.digitalOutput:
        return effectiveState == VisualState.activated
            ? Icons.toggle_on
            : Icons.toggle_off;
      case IoTEntityType.analogInput:
        return Icons.show_chart;
      case IoTEntityType.digitalInput:
      case IoTEntityType.digitalInputPullup:
        return Icons.input;
      case IoTEntityType.logicFunction:
        return Icons.functions;
      case IoTEntityType.flowBridgeIn:
        return Icons.move_to_inbox_rounded;
      case IoTEntityType.flowBridgeOut:
        return Icons.outbox_rounded;
      case IoTEntityType.unknown:
        return Icons.device_unknown;
    }
  }
}
