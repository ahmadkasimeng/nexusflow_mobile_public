import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/multi_input_sensor_card.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';

/// Dedicated soil card reusing the shared multi-input base layout.
class SoilSensorCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const SoilSensorCard({super.key, required this.module, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return MultiInputSensorCard(
      module: module,
      subtitle: 'Soil Sensor',
      leadingIcon: module.entityType.getIcon(),
      analogLabel: 'Moisture Analog',
      digitalLabel: 'Moisture Digital',
      onLongPress: onLongPress,
    );
  }
}
