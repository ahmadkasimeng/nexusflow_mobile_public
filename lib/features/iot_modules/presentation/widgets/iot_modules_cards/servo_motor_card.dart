import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/output_level_actuator_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/servo_angle_preview.dart';

/// Slider card for Servo Motor actuators.
/// Typically handles values from 0 to 180 degrees.
class ServoMotorCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const ServoMotorCard({super.key, required this.module, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return OutputLevelActuatorCard(
      module: module,
      title: module.name,
      subtitle: 'Servo Motor - Pin ${module.pin}',
      icon: module.entityType.getIcon(),
      max: 180,
      divisions: 180,
      minLabel: '0°',
      maxLabel: '180°',
      valuePreviewBuilder: (context, value) => ServoAnglePreview(angle: value),
      onLongPress: onLongPress,
      readValue: (module) {
        final rawValue =
            module.outputResponse['result'] ?? module.outputResponse['angle'];
        if (rawValue is num) {
          return rawValue.toDouble().clamp(0, 180).toDouble();
        }
        return 0;
      },
    );
  }
}
