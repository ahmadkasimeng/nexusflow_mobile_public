import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/common/widgets/app_card.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_color.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/bloc/iot_modules/iot_modules_bloc.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/models/iot_chart_series_definition.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/output_control_mode_switch.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_module_chart_panel.dart';

/// Reusable base switch card for digital output actuators.
class DigitalOutputSwitchCard extends StatefulWidget {
  final IoTModule module;
  final IconData? activeIcon;
  final IconData? inactiveIcon;
  final Color activeColor;
  final String subtitle;
  final VoidCallback? onLongPress;

  const DigitalOutputSwitchCard({
    super.key,
    required this.module,
    this.activeIcon,
    this.inactiveIcon,
    this.activeColor = AppPallete.cyan,
    this.subtitle = 'Digital Output',
    this.onLongPress,
  });

  @override
  State<DigitalOutputSwitchCard> createState() =>
      _DigitalOutputSwitchCardState();
}

class _DigitalOutputSwitchCardState extends State<DigitalOutputSwitchCard> {
  bool _isPending = false;
  bool _pendingValue = false;
  Timer? _pendingTimer;

  @override
  void dispose() {
    _pendingTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant DigitalOutputSwitchCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.module.id != widget.module.id) {
      _pendingTimer?.cancel();
      _isPending = false;
      return;
    }

    if (_isPending) {
      final responseValue = _getModuleValue();
      if (responseValue == _pendingValue) {
        _clearPending();
      }
    }
  }

  bool _getModuleValue() {
    final rawValue = widget.module.outputResponse['result'];
    return rawValue == 1 || rawValue == true;
  }

  void _clearPending() {
    _pendingTimer?.cancel();
    if (mounted) {
      setState(() {
        _isPending = false;
      });
    }
  }

  void _onToggle(bool newValue) {
    if (!widget.module.isUiControllable) return;

    if (!widget.module.hasCommandTopic) {
      context.read<IoTModulesBloc>().add(
        UpdateActuator(module: widget.module, value: newValue ? 1 : 0),
      );
      return;
    }

    setState(() {
      _isPending = true;
      _pendingValue = newValue;
    });

    context.read<IoTModulesBloc>().add(
      UpdateActuator(module: widget.module, value: newValue ? 1 : 0),
    );

    _pendingTimer?.cancel();
    _pendingTimer = Timer(const Duration(milliseconds: 1500), _clearPending);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final warningColor =
        theme.extension<AppThemeExtension>()?.warning ?? colorScheme.tertiary;
    final isOn = _isPending ? _pendingValue : _getModuleValue();
    final isExternallyControlled = !widget.module.isUiControllable;
    final chartDefinitions = iotChartSeriesDefinitionsForModule(widget.module);
    final chartKey = chartDefinitions.isEmpty
        ? null
        : iotChartVisibilityKeyFor(widget.module, chartDefinitions);
    final chartGroupKey = iotChartVisibilityGroupFor(widget.module);

    return AppCard(
      onLongPress: widget.onLongPress,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isOn
                      ? widget.activeColor.withValues(alpha: 0.15)
                      : colorScheme.onSurfaceVariant.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isOn
                      ? (widget.activeIcon ??
                            widget.module.entityType.getIcon(
                              state: VisualState.activated,
                            ))
                      : (widget.inactiveIcon ??
                            widget.module.entityType.getIcon(
                              state: VisualState.deactivated,
                            )),
                  color: isOn
                      ? widget.activeColor
                      : colorScheme.onSurfaceVariant,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.module.name,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (isExternallyControlled) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: 'Manual control is disabled',
                            child: Icon(
                              Icons.link_rounded,
                              size: 14,
                              color: warningColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pin ${widget.module.pin} · ${widget.subtitle} · ${isOn ? 'ON' : 'OFF'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.module.supportsOutputControlMode) ...[
                const SizedBox(width: 8),
                OutputControlModeSwitch(module: widget.module),
                const SizedBox(width: 8),
              ],
              if (chartKey != null) ...[
                IotChartVisibilityButton(
                  chartKey: chartKey,
                  groupKey: chartGroupKey,
                ),
                const SizedBox(width: 4),
              ],
              Switch.adaptive(
                value: isOn,
                onChanged: isExternallyControlled ? null : _onToggle,
                activeThumbColor: colorScheme.primary,
                activeTrackColor: colorScheme.primary.withValues(alpha: 0.4),
              ),
            ],
          ),
          if (chartKey != null)
            IotChartVisibilityExpansion(
              chartKey: chartKey,
              child: IotModuleChartPanel(
                module: widget.module,
                definitions: chartDefinitions,
              ),
            ),
        ],
      ),
    );
  }
}
