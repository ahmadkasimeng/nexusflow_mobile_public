import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_bloc.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_state.dart';

class DeviceConnectivityRow extends StatelessWidget {
  final Device device;

  const DeviceConnectivityRow({super.key, required this.device});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DeviceBloc, DeviceState>(
      buildWhen: (_, curr) => curr is DeviceLoaded,
      builder: (context, state) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final appColors = theme.extension<AppThemeExtension>();
        final success = appColors?.success ?? colorScheme.primary;
        final warning = appColors?.warning ?? colorScheme.tertiary;
        final status = state is DeviceLoaded
            ? state.statusMap[device.id]
            : null;
        final lastSeen =
            status?.lastSeen ?? device.lastSeen ?? device.lastActiveAt;
        final isOnline = status?.isOnline ?? device.isOnline;
        final hasTelemetry =
            (device.deviceOnlineStatusTopic ?? '').isNotEmpty ||
            (device.deviceMetricsTopic ?? '').isNotEmpty;

        return Row(
          children: [
            Expanded(
              child: _ConnectivityTile(
                icon: Icons.access_time_rounded,
                label: 'Last seen',
                value: isOnline ? 'Live now' : _formatLastSeen(lastSeen),
                color: isOnline ? success : colorScheme.primary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ConnectivityTile(
                icon: Icons.sensors_rounded,
                label: 'Telemetry',
                value: hasTelemetry ? 'Ready' : 'Missing',
                color: hasTelemetry ? colorScheme.primary : warning,
              ),
            ),
          ],
        );
      },
    );
  }

  String _formatLastSeen(DateTime dateTime) {
    final duration = DateTime.now().difference(dateTime);
    if (duration.inMinutes < 1) return 'Just now';
    if (duration.inMinutes < 60) return '${duration.inMinutes}m ago';
    if (duration.inHours < 24) return '${duration.inHours}h ago';
    return DateFormat('MMM d, h:mm a').format(dateTime);
  }
}

class _ConnectivityTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _ConnectivityTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
