import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/digital_input_card.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';

/// Displays PIR motion status using the digital input card style.
class PirSensorCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const PirSensorCard({super.key, required this.module, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return DigitalInputCard(
      module: module,
      subtitle: 'PIR Motion Sensor',
      primaryValueKey: 'motion',
      secondaryValueKey: 'result',
      activeLabel: 'MOTION',
      inactiveLabel: 'NO MOTION',
      leadingIcon: module.entityType.getIcon(),
      onLongPress: onLongPress,
    );
  }
}
