import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/app_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/models/iot_chart_series_definition.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_module_chart_panel.dart';

/// Displays an analog input value (ADC reading).
class AnalogInputCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const AnalogInputCard({super.key, required this.module, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final chartDefinitions = iotChartSeriesDefinitionsForModule(module);
    final chartKey = chartDefinitions.isEmpty
        ? null
        : iotChartVisibilityKeyFor(module, chartDefinitions);
    final chartGroupKey = iotChartVisibilityGroupFor(module);
    // Support both task-based format {"analog": 2300} and command response {"raw": 1017, "result": 63, "cmd": 32}
    final analogValue =
        module.outputResponse['analog'] ?? module.outputResponse['raw'];
    final hasData = analogValue != null;
    final value = hasData ? (analogValue as num).toInt() : 0;
    // ADC range: 0 - 4095
    final progress = hasData ? value / 4095.0 : 0.0;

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
                  module.entityType.getIcon(),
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
                      'Analog Input',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                hasData ? '$value' : '--',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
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
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '0',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                '4095',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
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
