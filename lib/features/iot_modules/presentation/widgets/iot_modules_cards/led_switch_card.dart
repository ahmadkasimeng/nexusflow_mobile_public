import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/digital_output_switch_card.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';

/// Dedicated LED widget built on top of the shared digital output base.
class LedSwitchCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const LedSwitchCard({super.key, required this.module, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DigitalOutputSwitchCard(
      module: module,
      subtitle: 'LED',
      activeIcon: module.entityType.getIcon(state: VisualState.activated),
      inactiveIcon: module.entityType.getIcon(state: VisualState.deactivated),
      activeColor:
          theme.extension<AppThemeExtension>()?.warning ??
          theme.colorScheme.tertiary,
      onLongPress: onLongPress,
    );
  }
}
