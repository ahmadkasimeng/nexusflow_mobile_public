import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/app_card.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/models/iot_chart_series_definition.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_module_chart_panel.dart';

/// Displays a digital input status (HIGH / LOW).
class DigitalInputCard extends StatelessWidget {
  final IoTModule module;
  final String subtitle;
  final String primaryValueKey;
  final String secondaryValueKey;
  final String activeLabel;
  final String inactiveLabel;
  final IconData? leadingIcon;
  final VoidCallback? onLongPress;

  const DigitalInputCard({
    super.key,
    required this.module,
    this.subtitle = 'Digital Input',
    this.primaryValueKey = 'digital',
    this.secondaryValueKey = 'result',
    this.activeLabel = 'HIGH',
    this.inactiveLabel = 'LOW',
    this.leadingIcon,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final successColor =
        theme.extension<AppThemeExtension>()?.success ?? colorScheme.primary;
    final iconCandidate = leadingIcon ?? module.entityType.getIcon();
    final chartDefinitions = iotChartSeriesDefinitionsForModule(module);
    final chartKey = chartDefinitions.isEmpty
        ? null
        : iotChartVisibilityKeyFor(module, chartDefinitions);
    final chartGroupKey = iotChartVisibilityGroupFor(module);
    // Support both task-based format {"digital": 1} and command response {"result": 1, "cmd": 18}
    final digitalValue =
        module.outputResponse[primaryValueKey] ??
        module.outputResponse[secondaryValueKey];
    final isHigh = digitalValue == 1 || digitalValue == true;
    final hasData = digitalValue != null;

    return AppCard(
      onLongPress: onLongPress,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  iconCandidate,
                  color: colorScheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      module.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: hasData
                      ? (isHigh
                            ? successColor.withValues(alpha: 0.15)
                            : colorScheme.onSurfaceVariant.withValues(
                                alpha: 0.12,
                              ))
                      : colorScheme.onSurfaceVariant.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: hasData
                        ? (isHigh
                              ? successColor.withValues(alpha: 0.4)
                              : colorScheme.outlineVariant)
                        : colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hasData
                            ? (isHigh
                                  ? successColor
                                  : colorScheme.onSurfaceVariant)
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      hasData ? (isHigh ? activeLabel : inactiveLabel) : '--',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: hasData
                            ? (isHigh
                                  ? successColor
                                  : colorScheme.onSurfaceVariant)
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (chartKey != null) ...[
                const SizedBox(width: 4),
                IotChartVisibilityButton(
                  chartKey: chartKey,
                  groupKey: chartGroupKey,
                ),
              ],
            ],
          ),
          if (chartKey != null)
            IotChartVisibilityExpansion(
              chartKey: chartKey,
              child: IotModuleChartPanel(
                module: module,
                definitions: chartDefinitions,
              ),
            ),
        ],
      ),
    );
  }
}
