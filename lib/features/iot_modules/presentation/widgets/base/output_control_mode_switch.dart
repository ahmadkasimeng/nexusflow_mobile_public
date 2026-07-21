import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/bloc/iot_modules/iot_modules_bloc.dart';

class OutputControlModeSwitch extends StatelessWidget {
  final IoTModule module;

  const OutputControlModeSwitch({super.key, required this.module});

  @override
  Widget build(BuildContext context) {
    if (!module.supportsOutputControlMode) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final warningColor =
        theme.extension<AppThemeExtension>()?.warning ?? colorScheme.tertiary;
    final manualControlEnabled = module.isUiControllable;
    final tooltip = manualControlEnabled
        ? 'Manual control enabled'
        : 'Flow control enabled';

    return Semantics(
      button: true,
      toggled: manualControlEnabled,
      label: 'Manual output control',
      child: Tooltip(
        message: '$tooltip. Tap to switch mode.',
        child: Material(
          color: manualControlEnabled
              ? colorScheme.primary.withValues(alpha: 0.14)
              : colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              context.read<IoTModulesBloc>().add(
                SetModuleFloating(
                  module: module,
                  isFloating: !manualControlEnabled,
                ),
              );
            },
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(
                manualControlEnabled
                    ? Icons.touch_app_rounded
                    : Icons.account_tree_outlined,
                color: manualControlEnabled
                    ? colorScheme.primary
                    : warningColor,
                size: 19,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
