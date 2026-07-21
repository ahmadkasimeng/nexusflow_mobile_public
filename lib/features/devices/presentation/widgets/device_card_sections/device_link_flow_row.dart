import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_bloc.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_events.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_state.dart';

class DeviceLinkFlowRow extends StatefulWidget {
  final Device device;

  const DeviceLinkFlowRow({super.key, required this.device});

  @override
  State<DeviceLinkFlowRow> createState() => _DeviceLinkFlowRowState();
}

class _DeviceLinkFlowRowState extends State<DeviceLinkFlowRow> {
  FlowMetadata? _selectedFlow;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _initSelectedFlow();
    }
  }

  @override
  void didUpdateWidget(covariant DeviceLinkFlowRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.device.id != widget.device.id ||
        oldWidget.device.activeFlowId != widget.device.activeFlowId) {
      setState(() {
        _selectedFlow = null;
        _initSelectedFlow();
      });
    }
  }

  void _initSelectedFlow() {
    if (widget.device.activeFlowId == null) return;
    final flowsState = context.read<FlowsCubit>().state;
    if (flowsState is FlowsLoaded) {
      _selectedFlow = _findFlow(flowsState.flows, widget.device.activeFlowId!);
    }
  }

  FlowMetadata? _findFlow(List<FlowMetadata> flows, String id) {
    final matches = flows.where((flow) => flow.id == id);
    return matches.isEmpty ? null : matches.first;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return BlocBuilder<DeviceBloc, DeviceState>(
      buildWhen: (_, curr) =>
          curr is DeviceLinkFlowInProgress ||
          curr is DeviceLinkFlowSuccess ||
          curr is DeviceLinkFlowFailure ||
          curr is DeviceUnlinkFlowInProgress ||
          curr is DeviceUnlinkFlowSuccess ||
          curr is DeviceUnlinkFlowFailure ||
          curr is DeviceLoaded,
      builder: (context, deviceState) {
        final isLinkingThisDevice =
            deviceState is DeviceLinkFlowInProgress &&
            deviceState.deviceId == widget.device.id;
        final isUnlinkingThisDevice =
            deviceState is DeviceUnlinkFlowInProgress &&
            deviceState.deviceId == widget.device.id;
        final isMutatingThisDevice =
            isLinkingThisDevice || isUnlinkingThisDevice;

        return BlocBuilder<FlowsCubit, FlowsState>(
          builder: (context, flowsState) {
            final flows = flowsState is FlowsLoaded
                ? flowsState.flows
                : <FlowMetadata>[];

            if (_selectedFlow == null &&
                widget.device.activeFlowId != null &&
                flows.isNotEmpty) {
              _selectedFlow = _findFlow(flows, widget.device.activeFlowId!);
            }

            final FlowMetadata? resolvedValue = _selectedFlow != null
                ? _findFlow(flows, _selectedFlow!.id)
                : null;
            final selectedFlowId = resolvedValue?.id ?? _selectedFlow?.id;
            final activeFlowId = widget.device.activeFlowId;
            final isSelectedActiveFlow =
                selectedFlowId != null &&
                activeFlowId != null &&
                selectedFlowId == activeFlowId;
            final canSubmit = selectedFlowId != null && !isMutatingThisDevice;
            final buttonLabel = isSelectedActiveFlow ? 'Unlink' : 'Link';
            final buttonIcon = isSelectedActiveFlow
                ? Icons.link_off_rounded
                : Icons.link_rounded;

            return Row(
              children: [
                Expanded(
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<FlowMetadata>(
                        value: resolvedValue,
                        hint: Text(
                          'Select flow',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        dropdownColor: colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        icon: Icon(
                          Icons.keyboard_arrow_down,
                          color: colorScheme.onSurfaceVariant,
                          size: 18,
                        ),
                        isExpanded: true,
                        items: flows.map((flow) {
                          final isLinked =
                              flow.id == widget.device.activeFlowId;
                          return DropdownMenuItem<FlowMetadata>(
                            value: flow,
                            child: Text(
                              isLinked ? '${flow.name} (Linked)' : flow.name,
                              style: TextStyle(
                                color: isLinked ? colorScheme.primary : null,
                                fontWeight: isLinked
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: isMutatingThisDevice
                            ? null
                            : (value) => setState(() => _selectedFlow = value),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 40,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(78, 40),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      backgroundColor: isSelectedActiveFlow
                          ? colorScheme.error
                          : colorScheme.primary,
                      foregroundColor: isSelectedActiveFlow
                          ? colorScheme.onError
                          : colorScheme.onPrimary,
                      disabledBackgroundColor: colorScheme.surfaceContainerHigh,
                      disabledForegroundColor: colorScheme.onSurfaceVariant,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: canSubmit
                        ? () {
                            if (isSelectedActiveFlow) {
                              context.read<DeviceBloc>().add(
                                UnlinkFlowFromDeviceEvent(
                                  deviceId: widget.device.id,
                                ),
                              );
                              return;
                            }

                            final selectedFlow = resolvedValue ?? _selectedFlow;
                            if (selectedFlow == null) return;
                            context.read<DeviceBloc>().add(
                              LinkFlowToDeviceEvent(
                                deviceId: widget.device.id,
                                flowId: selectedFlow.id,
                                flowName: selectedFlow.name,
                              ),
                            );
                          }
                        : null,
                    label: isMutatingThisDevice
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isUnlinkingThisDevice
                                    ? colorScheme.onError
                                    : colorScheme.onPrimary,
                              ),
                            ),
                          )
                        : Text(buttonLabel),
                    icon: isMutatingThisDevice
                        ? const SizedBox.shrink()
                        : Icon(buttonIcon, size: 16),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
