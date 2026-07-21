import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/app_card.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/models/iot_chart_series_definition.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_module_chart_panel.dart';

/// Displays modules that can publish both analog and digital values.
/// Intended for MQ2, Rain, and Soil sensors.
class MultiInputSensorCard extends StatelessWidget {
  final IoTModule module;
  final String subtitle;
  final IconData? leadingIcon;
  final String analogLabel;
  final String digitalLabel;
  final VoidCallback? onLongPress;

  const MultiInputSensorCard({
    super.key,
    required this.module,
    this.subtitle = 'Analog + Digital',
    this.leadingIcon,
    this.analogLabel = 'Analog',
    this.digitalLabel = 'Digital',
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final successColor =
        theme.extension<AppThemeExtension>()?.success ?? colorScheme.primary;
    final iconCandidate = leadingIcon ?? module.entityType.getIcon();
    final hasAnalogCapability = module.isAnalog ?? true;
    final hasDigitalCapability = module.isDigital ?? true;
    final analogChart = iotChartSeriesDefinitionForModule(module, 'analog');
    final digitalChart = iotChartSeriesDefinitionForModule(module, 'digital');
    final analogChartKey = analogChart?.storageKey(module);
    final digitalChartKey = digitalChart?.storageKey(module);
    final chartGroupKey = iotChartVisibilityGroupFor(module);

    final analogValue =
        module.outputResponse['analog'] ?? module.outputResponse['raw'];
    final hasAnalogData = analogValue != null;
    final analogInt = hasAnalogData ? (analogValue as num).toInt() : 0;
    final analogProgress = hasAnalogData ? analogInt / 4095.0 : 0.0;

    final digitalValue =
        module.outputResponse['digital'] ?? module.outputResponse['result'];
    final hasDigitalData = digitalValue != null;
    final isHigh = digitalValue == 1 || digitalValue == true;

    return AppCard(
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(width: 10),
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
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (hasAnalogCapability) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$analogLabel${module.analogPin != null ? ' (Pin ${module.analogPin})' : ''}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  hasAnalogData ? '$analogInt' : '--',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                if (analogChart != null && analogChartKey != null) ...[
                  const SizedBox(width: 4),
                  IotChartVisibilityButton(
                    chartKey: analogChartKey,
                    groupKey: chartGroupKey,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: analogProgress,
                minHeight: 8,
                backgroundColor: colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
              ),
            ),
          ],
          if (hasDigitalCapability) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$digitalLabel${module.digitalPin != null ? ' (Pin ${module.digitalPin})' : ''}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: hasDigitalData
                        ? (isHigh
                              ? successColor.withValues(alpha: 0.15)
                              : colorScheme.onSurfaceVariant.withValues(
                                  alpha: 0.12,
                                ))
                        : colorScheme.onSurfaceVariant.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: hasDigitalData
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
                          color: hasDigitalData
                              ? (isHigh
                                    ? successColor
                                    : colorScheme.onSurfaceVariant)
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        hasDigitalData ? (isHigh ? 'HIGH' : 'LOW') : '--',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: hasDigitalData
                              ? (isHigh
                                    ? successColor
                                    : colorScheme.onSurfaceVariant)
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (digitalChart != null && digitalChartKey != null) ...[
                  const SizedBox(width: 4),
                  IotChartVisibilityButton(
                    chartKey: digitalChartKey,
                    groupKey: chartGroupKey,
                  ),
                ],
              ],
            ),
          ],
          if (analogChart != null && analogChartKey != null)
            IotChartVisibilityExpansion(
              chartKey: analogChartKey,
              child: IotModuleChartPanel(
                module: module,
                definitions: [analogChart],
              ),
            ),
          if (digitalChart != null && digitalChartKey != null)
            IotChartVisibilityExpansion(
              chartKey: digitalChartKey,
              child: IotModuleChartPanel(
                module: module,
                definitions: [digitalChart],
              ),
            ),
        ],
      ),
    );
  }
}
