import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/app_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/models/iot_chart_series_definition.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_module_chart_panel.dart';

/// Displays DHT sensor data: temperature and humidity side by side.
class DhtSensorCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const DhtSensorCard({super.key, required this.module, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final chartDefinitions = iotChartSeriesDefinitionsForModule(module);
    final chartKey = chartDefinitions.isEmpty
        ? null
        : iotChartVisibilityKeyFor(module, chartDefinitions);
    final chartGroupKey = iotChartVisibilityGroupFor(module);
    final temp = module.outputResponse['temperature'];
    final humidity = module.outputResponse['humidity'];
    final error = module.outputResponse['error'];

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
                child: Text(
                  module.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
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
          const SizedBox(height: 16),
          if (error != null)
            Text(
              error.toString(),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.error,
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: _GaugeBox(
                    label: 'TEMP',
                    value: temp != null
                        ? '${(temp as num).toStringAsFixed(1)}°C'
                        : '--',
                    icon: Icons.device_thermostat,
                    color: const Color(0xFFFF6B6B),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _GaugeBox(
                    label: 'HUMIDITY',
                    value: humidity != null
                        ? '${(humidity as num).toStringAsFixed(0)}%'
                        : '--',
                    icon: Icons.water_drop_outlined,
                    color: colorScheme.primary,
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
                title: '${module.name} Trends',
              ),
            ),
        ],
      ),
    );
  }
}

class _GaugeBox extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _GaugeBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(width: 6),
              Icon(icon, size: 14, color: color),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
