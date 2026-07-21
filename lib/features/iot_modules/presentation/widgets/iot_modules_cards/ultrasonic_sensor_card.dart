import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/app_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/models/iot_chart_series_definition.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_module_chart_panel.dart';

/// Displays an ultrasonic sensor value (distance reading).
class UltrasonicSensorCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const UltrasonicSensorCard({
    super.key,
    required this.module,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final chartDefinitions = iotChartSeriesDefinitionsForModule(module);
    final chartKey = chartDefinitions.isEmpty
        ? null
        : iotChartVisibilityKeyFor(module, chartDefinitions);
    final chartGroupKey = iotChartVisibilityGroupFor(module);

    // Expected format {"distance_cm": 12.5}
    final distanceValue =
        module.outputResponse['distance_cm'] ?? module.outputResponse['value'];
    final hasData = distanceValue != null;
    final value = hasData ? (distanceValue as num).toDouble() : 0.0;

    // Max range for typical sensors like HC-SR04 is ~400cm
    final progress = hasData ? (value / 400.0).clamp(0.0, 1.0) : 0.0;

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
                      'Ultrasonic Sensor',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                hasData ? '${value.toStringAsFixed(1)} cm' : '--',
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
                '0 cm',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                '400 cm',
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
