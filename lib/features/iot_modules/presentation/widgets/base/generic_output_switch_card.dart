import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/digital_output_switch_card.dart';

/// Dedicated generic digital output widget built on the shared base.
class GenericOutputSwitchCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const GenericOutputSwitchCard({
    super.key,
    required this.module,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return DigitalOutputSwitchCard(
      module: module,
      subtitle: 'Digital Output',
      activeColor: Theme.of(context).colorScheme.primary,
      onLongPress: onLongPress,
    );
  }
}
