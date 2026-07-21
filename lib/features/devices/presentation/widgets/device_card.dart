import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_bloc.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_events.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_state.dart';
import 'package:nexusflow_mobile/features/devices/presentation/widgets/device_card_sections/device_card_header.dart';
import 'package:nexusflow_mobile/features/devices/presentation/widgets/device_card_sections/device_link_flow_row.dart';
import 'package:nexusflow_mobile/features/devices/presentation/widgets/device_card_sections/device_mac_address_box.dart';
import 'package:nexusflow_mobile/features/devices/presentation/widgets/device_card_sections/device_ram_usage_section.dart';

class DeviceCard extends StatefulWidget {
  final Device device;
  final VoidCallback? onTap;

  const DeviceCard({super.key, required this.device, this.onTap});

  @override
  State<DeviceCard> createState() => _DeviceCardState();
}

class _DeviceCardState extends State<DeviceCard> {
  bool _showFullMacAddress = false;
  _DeviceCardConfirmationAction _confirmationAction =
      _DeviceCardConfirmationAction.none;

  @override
  Widget build(BuildContext context) {
    return BlocListener<DeviceBloc, DeviceState>(
      listenWhen: (_, curr) =>
          (curr is DeviceDeleteSuccess && curr.deviceId == widget.device.id) ||
          (curr is DeviceDeleteFailure && curr.deviceId == widget.device.id) ||
          (curr is DeviceResetWifiSuccess &&
              curr.deviceId == widget.device.id) ||
          (curr is DeviceResetWifiFailure && curr.deviceId == widget.device.id),
      listener: (context, state) {
        if (_confirmationAction != _DeviceCardConfirmationAction.none) {
          setState(
            () => _confirmationAction = _DeviceCardConfirmationAction.none,
          );
        }
      },
      child: BlocBuilder<DeviceBloc, DeviceState>(
        buildWhen: (_, curr) =>
            curr is DeviceLoaded ||
            (curr is DeviceDeleteInProgress &&
                curr.deviceId == widget.device.id) ||
            (curr is DeviceDeleteSuccess &&
                curr.deviceId == widget.device.id) ||
            (curr is DeviceDeleteFailure &&
                curr.deviceId == widget.device.id) ||
            (curr is DeviceResetWifiInProgress &&
                curr.deviceId == widget.device.id) ||
            (curr is DeviceResetWifiSuccess &&
                curr.deviceId == widget.device.id) ||
            (curr is DeviceResetWifiFailure &&
                curr.deviceId == widget.device.id),
        builder: (context, state) {
          final isDeleting =
              state is DeviceDeleteInProgress &&
              state.deviceId == widget.device.id;
          final isResetting =
              state is DeviceResetWifiInProgress &&
              state.deviceId == widget.device.id;
          final isBusy = isDeleting || isResetting;
          final theme = Theme.of(context);
          final colorScheme = theme.colorScheme;

          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DeviceCardHeader(
                      device: widget.device,
                      onMenuSelected: isBusy
                          ? null
                          : (action) {
                              if (action == DeviceCardMenuAction.delete) {
                                setState(() {
                                  _confirmationAction =
                                      _DeviceCardConfirmationAction.delete;
                                });
                              } else if (action ==
                                  DeviceCardMenuAction.resetWifi) {
                                setState(() {
                                  _confirmationAction =
                                      _DeviceCardConfirmationAction.resetWifi;
                                });
                              }
                            },
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SizeTransition(
                          sizeFactor: animation,
                          child: child,
                        ),
                      ),
                      child:
                          _confirmationAction ==
                              _DeviceCardConfirmationAction.delete
                          ? Padding(
                              key: const ValueKey('delete_confirmation'),
                              padding: const EdgeInsets.only(top: 12),
                              child: _DeleteConfirmationRow(
                                isDeleting: isDeleting,
                                onNoPressed: () {
                                  setState(
                                    () => _confirmationAction =
                                        _DeviceCardConfirmationAction.none,
                                  );
                                },
                                onYesPressed: () {
                                  context.read<DeviceBloc>().add(
                                    DeleteDeviceEvent(
                                      deviceId: widget.device.id,
                                    ),
                                  );
                                },
                              ),
                            )
                          : _confirmationAction ==
                                _DeviceCardConfirmationAction.resetWifi
                          ? Padding(
                              key: const ValueKey('reset_wifi_confirmation'),
                              padding: const EdgeInsets.only(top: 12),
                              child: _ResetWifiConfirmationRow(
                                isResetting: isResetting,
                                onNoPressed: () {
                                  setState(
                                    () => _confirmationAction =
                                        _DeviceCardConfirmationAction.none,
                                  );
                                },
                                onYesPressed: () {
                                  context.read<DeviceBloc>().add(
                                    ResetDeviceWifiEvent(
                                      deviceId: widget.device.id,
                                      resetWifiTopic:
                                          widget.device.resetWifiTopic ?? '',
                                    ),
                                  );
                                },
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('no_confirmation'),
                            ),
                    ),
                    const SizedBox(height: 14),
                    DeviceMacAddressBox(
                      macAddress: widget.device.macAddress,
                      showFullMacAddress: _showFullMacAddress,
                      onToggleVisibility: () {
                        setState(
                          () => _showFullMacAddress = !_showFullMacAddress,
                        );
                      },
                    ),
                    // const SizedBox(height: 10),
                    //DeviceConnectivityRow(device: widget.device),
                    DeviceRamUsageSection(device: widget.device),
                    const SizedBox(height: 14),
                    Divider(color: colorScheme.outlineVariant, height: 1),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.account_tree_outlined,
                          size: 16,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Link flow',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    DeviceLinkFlowRow(
                      key: ValueKey(
                        'link-flow-${widget.device.id}-${widget.device.activeFlowId ?? 'none'}',
                      ),
                      device: widget.device,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

enum _DeviceCardConfirmationAction { none, delete, resetWifi }

class _DeleteConfirmationRow extends StatelessWidget {
  final bool isDeleting;
  final VoidCallback onNoPressed;
  final VoidCallback onYesPressed;

  const _DeleteConfirmationRow({
    required this.isDeleting,
    required this.onNoPressed,
    required this.onYesPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final errorColor = colorScheme.error;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: errorColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: errorColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.delete_outline, color: errorColor, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Delete device?',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: isDeleting ? null : onNoPressed,
            style: TextButton.styleFrom(
              foregroundColor: colorScheme.onSurfaceVariant,
              textStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('No'),
          ),
          const SizedBox(width: 4),
          SizedBox(
            height: 34,
            child: ElevatedButton(
              onPressed: isDeleting ? null : onYesPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: errorColor,
                foregroundColor: colorScheme.onError,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: isDeleting
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colorScheme.onError,
                        ),
                      ),
                    )
                  : const Text(
                      'Yes',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResetWifiConfirmationRow extends StatelessWidget {
  final bool isResetting;
  final VoidCallback onNoPressed;
  final VoidCallback onYesPressed;

  const _ResetWifiConfirmationRow({
    required this.isResetting,
    required this.onNoPressed,
    required this.onYesPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final accentColor = colorScheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.wifi_off_rounded, color: accentColor, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Reset Wi-Fi?',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: isResetting ? null : onNoPressed,
            style: TextButton.styleFrom(
              foregroundColor: colorScheme.onSurfaceVariant,
              textStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('No'),
          ),
          const SizedBox(width: 4),
          SizedBox(
            height: 34,
            child: ElevatedButton(
              onPressed: isResetting ? null : onYesPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: colorScheme.onPrimary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: isResetting
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colorScheme.onPrimary,
                        ),
                      ),
                    )
                  : const Text(
                      'Reset',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
