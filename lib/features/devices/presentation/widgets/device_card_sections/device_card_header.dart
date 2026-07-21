import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_bloc.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_state.dart';
import 'package:nexusflow_mobile/features/devices/presentation/widgets/device_card_sections/data_status_indicator.dart';

enum DeviceCardMenuAction { resetWifi, delete }

class DeviceCardHeader extends StatelessWidget {
  final Device device;
  final ValueChanged<DeviceCardMenuAction>? onMenuSelected;

  const DeviceCardHeader({
    super.key,
    required this.device,
    this.onMenuSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: colorScheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.memory_rounded,
            color: colorScheme.primary,
            size: 21,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                device.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Main Controller',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        BlocBuilder<DeviceBloc, DeviceState>(
          buildWhen: (_, curr) => curr is DeviceLoaded,
          builder: (context, state) {
            bool isOnline = device.isOnline;
            if (state is DeviceLoaded) {
              final status = state.statusMap[device.id];
              if (status != null) isOnline = status.isOnline;
            }
            return DeviceStatusIndicator(isOnline: isOnline);
          },
        ),
        PopupMenuButton<DeviceCardMenuAction>(
          enabled: onMenuSelected != null,
          tooltip: 'Device actions',
          icon: Icon(Icons.more_vert, color: colorScheme.onSurfaceVariant),
          color: colorScheme.surfaceContainerHigh,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          onSelected: (value) => onMenuSelected?.call(value),
          itemBuilder: (context) => [
            PopupMenuItem<DeviceCardMenuAction>(
              value: DeviceCardMenuAction.resetWifi,
              child: Row(
                children: [
                  Icon(
                    Icons.wifi_off_rounded,
                    color: colorScheme.primary,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Reset Wi-Fi',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuItem<DeviceCardMenuAction>(
              value: DeviceCardMenuAction.delete,
              child: Row(
                children: [
                  Icon(
                    Icons.delete_outline,
                    color: colorScheme.error,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Delete',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
