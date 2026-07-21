import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/output_level_actuator_card.dart';

/// Slider card for PWM output actuators.
/// Publishes CMD_ANALOG_WRITE (0x21) with value 0-255.
class PwmSliderCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const PwmSliderCard({super.key, required this.module, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return OutputLevelActuatorCard(
      module: module,
      title: module.name,
      subtitle: 'Pin ${module.pin}',
      icon: module.entityType.getIcon(),
      onLongPress: onLongPress,
      readValue: (module) {
        final rawValue = module.outputResponse['result'];
        if (rawValue is num) {
          return rawValue.toDouble().clamp(0, 255).toDouble();
        }
        return 0;
      },
    );
  }
}
