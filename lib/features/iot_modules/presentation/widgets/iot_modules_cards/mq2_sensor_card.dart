import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/multi_input_sensor_card.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';

/// Dedicated MQ2 card reusing the shared multi-input base layout.
class Mq2SensorCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const Mq2SensorCard({super.key, required this.module, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return MultiInputSensorCard(
      module: module,
      subtitle: 'MQ2 Gas Sensor',
      leadingIcon: module.entityType.getIcon(),
      analogLabel: 'Gas Analog',
      digitalLabel: 'Gas Digital',
      onLongPress: onLongPress,
    );
  }
}
