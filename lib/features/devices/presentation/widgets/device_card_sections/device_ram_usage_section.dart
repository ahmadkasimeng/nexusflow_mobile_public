import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_bloc.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_state.dart';

class DeviceRamUsageSection extends StatelessWidget {
  final Device device;

  const DeviceRamUsageSection({super.key, required this.device});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DeviceBloc, DeviceState>(
      buildWhen: (_, curr) => curr is DeviceLoaded,
      builder: (context, state) {
        if (state is! DeviceLoaded) return const SizedBox.shrink();

        final metrics = state.metricsMap[device.macAddress];
        if (metrics == null || metrics.ramSize == 0) {
          return const SizedBox.shrink();
        }

        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final ramFreeKb = metrics.ramFree ~/ 1024;
        final ramTotalKb = metrics.ramSize ~/ 1024;
        final ramUsedPercent =
            ((metrics.ramSize - metrics.ramFree) / metrics.ramSize)
                .clamp(0.0, 1.0)
                .toDouble();
        final percentLabel = '${(ramUsedPercent * 100).round()}%';

        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.memory_rounded,
                      size: 17,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'RAM usage',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      percentLabel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: ramUsedPercent,
                    minHeight: 7,
                    backgroundColor: colorScheme.surface,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$ramFreeKb KB free of $ramTotalKb KB',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
