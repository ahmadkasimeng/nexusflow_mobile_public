import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/common/widgets/refreshable_list.dart';
import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/routes/flow_focus_target.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/bloc/iot_modules/iot_modules_bloc.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_module_chart_panel.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_module_widget.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

// TODO: Consider refactoring the sensors or modules parsing into a more unified
// schema-based approach to avoid hardcoding specific module types in the UI layer.
// Additionally, these aren't feature-specific anymore, they are a core of the app.

class IoTModulesTab extends StatefulWidget {
  final FlowMetadata flow;
  final FlowFocusTarget? focusTarget;

  const IoTModulesTab({super.key, required this.flow, this.focusTarget});

  @override
  State<IoTModulesTab> createState() => _IoTModulesTabState();
}

class _IoTModulesTabState extends State<IoTModulesTab> {
  GlobalKey _focusedRowKey = GlobalKey();
  String? _scheduledFocusSignature;
  String? _focusedModuleInstanceId;
  String? _focusResolutionMessage;
  int? _focusedEntryIndex;
  int _entryCount = 0;

  @override
  void didUpdateWidget(covariant IoTModulesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusTarget?.notificationId !=
        widget.focusTarget?.notificationId) {
      _scheduledFocusSignature = null;
      _focusedModuleInstanceId = null;
      _focusResolutionMessage = null;
      _focusedEntryIndex = null;
      _entryCount = 0;
      _focusedRowKey = GlobalKey();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              serviceLocator<IoTModulesBloc>()
                ..add(LoadIoTModules(widget.flow.id)),
        ),
        BlocProvider(create: (_) => IotChartVisibilityCubit()),
      ],
      child: BlocConsumer<IoTModulesBloc, IoTModulesState>(
        buildWhen: _shouldRebuildModuleShell,
        listenWhen: (previous, current) {
          if (current is IoTModulesError) return true;
          if (current is! IoTModulesLoaded ||
              current.actionErrorMessage == null) {
            return false;
          }

          final previousVersion = previous is IoTModulesLoaded
              ? previous.actionErrorVersion
              : -1;
          return current.actionErrorVersion != previousVersion;
        },
        listener: (context, state) {
          if (state is IoTModulesError) {
            CoreSnackBar.show(
              context,
              message: state.message,
              level: SnackBarLevel.error,
            );
          } else if (state is IoTModulesLoaded &&
              state.actionErrorMessage != null) {
            CoreSnackBar.show(
              context,
              message: state.actionErrorMessage!,
              level: SnackBarLevel.warning,
            );
          }
        },
        builder: (context, state) {
          if (state is IoTModuleLoading) {
            return const Center(child: CircularProgressIndicator());
          } else if (state is IoTModulesError) {
            return RefreshableItemList(
              onRefresh: () async {
                context.read<IoTModulesBloc>().add(
                  LoadIoTModules(widget.flow.id, retryMqttNow: true),
                );
              },
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 48,
                        color: Colors.grey[600],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        state.message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      if (state.canRetryMqtt) ...[
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () {
                            context.read<IoTModulesBloc>().add(
                              LoadIoTModules(
                                widget.flow.id,
                                retryMqttNow: true,
                              ),
                            );
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry MQTT'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          } else if (state is IoTModulesLoaded) {
            if (state.modules.isEmpty) {
              return RefreshableItemList(
                onRefresh: () async {
                  context.read<IoTModulesBloc>().add(
                    LoadIoTModules(widget.flow.id),
                  );
                },
                child: Center(
                  child: Text(
                    'No modules configured',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyLarge?.copyWith(color: Colors.grey[500]),
                  ),
                ),
              );
            }
            final entries = _buildModuleEntries(state.modules);
            _scheduleFocusResolution(state.modules, entries);
            return Column(
              children: [
                if (_focusResolutionMessage != null)
                  _FocusResolutionBanner(message: _focusResolutionMessage!),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(top: 8, bottom: 16),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      return switch (entry) {
                        _ModuleHeaderEntry(:final type) => _ModuleSectionHeader(
                          key: ValueKey('module-section-$type'),
                          type: type,
                        ),
                        _ModuleCardEntry(:final module) => _ModuleListRow(
                          key: module.instanceId == _focusedModuleInstanceId
                              ? _focusedRowKey
                              : ValueKey('module-row-${module.instanceId}'),
                          moduleInstanceId: module.instanceId,
                          fallbackModule: module,
                          flow: widget.flow,
                          focusTarget:
                              module.instanceId == _focusedModuleInstanceId
                              ? widget.focusTarget
                              : null,
                        ),
                      };
                    },
                  ),
                ),
              ],
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  List<_ModuleListEntry> _buildModuleEntries(List<IoTModule> modules) {
    final entries = <_ModuleListEntry>[];
    final inputModules = modules
        .where((module) => module.moduleType == IoTEntityPeripheral.sensor)
        .toList();
    final outputModules = modules
        .where((module) => module.moduleType == IoTEntityPeripheral.actuator)
        .toList();

    if (inputModules.isNotEmpty) {
      entries.add(const _ModuleHeaderEntry(IoTEntityPeripheral.sensor));
      entries.addAll(inputModules.map(_ModuleCardEntry.new));
    }

    if (outputModules.isNotEmpty) {
      entries.add(const _ModuleHeaderEntry(IoTEntityPeripheral.actuator));
      entries.addAll(outputModules.map(_ModuleCardEntry.new));
    }

    return entries;
  }

  void _scheduleFocusResolution(
    List<IoTModule> modules,
    List<_ModuleListEntry> entries,
  ) {
    final target = widget.focusTarget;
    if (target == null) {
      return;
    }
    final signature =
        '${target.notificationId}|'
        '${modules.map((module) => module.instanceId).join('|')}';
    if (_scheduledFocusSignature == signature) return;
    _scheduledFocusSignature = signature;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          widget.focusTarget?.notificationId != target.notificationId) {
        return;
      }

      final resolution = _resolveFocusedModule(modules, target);
      final module = resolution.module;
      if (module == null) {
        setState(() {
          _focusedModuleInstanceId = null;
          _focusedEntryIndex = null;
          _entryCount = 0;
          _focusResolutionMessage = resolution.message;
        });
        return;
      }

      final entryIndex = entries.indexWhere(
        (entry) =>
            entry is _ModuleCardEntry &&
            entry.module.instanceId == module.instanceId,
      );
      setState(() {
        _focusedModuleInstanceId = module.instanceId;
        _focusedEntryIndex = entryIndex < 0 ? null : entryIndex;
        _entryCount = entries.length;
        _focusResolutionMessage = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _revealFocusedRow();
      });
    });
  }

  ({IoTModule? module, String? message}) _resolveFocusedModule(
    List<IoTModule> modules,
    FlowFocusTarget target,
  ) {
    final nodeId = target.nodeId?.trim();
    if (nodeId != null && nodeId.isNotEmpty) {
      for (final module in modules) {
        if (module.nodeId?.trim() == nodeId) {
          return (module: module, message: null);
        }
      }
    }

    final moduleId = target.moduleId?.trim();
    if (moduleId != null && moduleId.isNotEmpty) {
      final matches = modules
          .where((module) => module.id.trim() == moduleId)
          .toList(growable: false);
      if (matches.length == 1) {
        return (module: matches.single, message: null);
      }
      if (matches.length > 1) {
        return (
          module: null,
          message:
              'This alert matches more than one module in the flow, so its exact source could not be highlighted.',
        );
      }
    }

    return (
      module: null,
      message:
          'The module associated with this alert is no longer present in the flow.',
    );
  }

  Future<void> _revealFocusedRow() async {
    if (!mounted) return;
    final rowContext = _focusedRowKey.currentContext;
    if (rowContext != null) {
      await Scrollable.ensureVisible(
        rowContext,
        alignment: 0.25,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    final entryIndex = _focusedEntryIndex;
    final controller = PrimaryScrollController.maybeOf(context);
    if (entryIndex == null || controller == null || !controller.hasClients) {
      return;
    }

    final fraction = _entryCount <= 1 ? 0.0 : entryIndex / (_entryCount - 1);
    await controller.animateTo(
      controller.position.maxScrollExtent * fraction,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
    if (!mounted) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    final revealedContext = _focusedRowKey.currentContext;
    if (revealedContext != null && revealedContext.mounted) {
      await Scrollable.ensureVisible(
        revealedContext,
        alignment: 0.25,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }
}

bool _shouldRebuildModuleShell(
  IoTModulesState previous,
  IoTModulesState current,
) {
  if (previous.runtimeType != current.runtimeType) return true;
  if (previous is IoTModulesLoaded && current is IoTModulesLoaded) {
    return !_hasSameModuleLayout(previous.modules, current.modules);
  }
  return true;
}

bool _hasSameModuleLayout(List<IoTModule> previous, List<IoTModule> current) {
  if (previous.length != current.length) return false;

  for (var index = 0; index < previous.length; index++) {
    final previousModule = previous[index];
    final currentModule = current[index];
    if (previousModule.instanceId != currentModule.instanceId ||
        previousModule.id != currentModule.id ||
        previousModule.moduleType != currentModule.moduleType ||
        previousModule.entityType != currentModule.entityType) {
      return false;
    }
  }

  return true;
}

sealed class _ModuleListEntry {
  const _ModuleListEntry();
}

final class _ModuleHeaderEntry extends _ModuleListEntry {
  final IoTEntityPeripheral type;

  const _ModuleHeaderEntry(this.type);
}

final class _ModuleCardEntry extends _ModuleListEntry {
  final IoTModule module;

  const _ModuleCardEntry(this.module);
}

class _ModuleListRow extends StatelessWidget {
  final String moduleInstanceId;
  final IoTModule fallbackModule;
  final FlowMetadata flow;
  final FlowFocusTarget? focusTarget;

  const _ModuleListRow({
    super.key,
    required this.moduleInstanceId,
    required this.fallbackModule,
    required this.flow,
    this.focusTarget,
  });

  @override
  Widget build(BuildContext context) {
    return BlocSelector<IoTModulesBloc, IoTModulesState, IoTModule>(
      selector: (state) {
        if (state is! IoTModulesLoaded) return fallbackModule;
        for (final module in state.modules) {
          if (module.instanceId == moduleInstanceId) return module;
        }
        return fallbackModule;
      },
      builder: (context, module) {
        return IotModuleWidget(
          key: ValueKey('iot-module-${module.instanceId}'),
          module: module,
          flowId: flow.id,
          flowNotificationsEnabled: flow.isNotificationsEnabled,
          focusTarget: focusTarget,
        );
      },
    );
  }
}

class _FocusResolutionBanner extends StatelessWidget {
  const _FocusResolutionBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: colorScheme.onErrorContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onErrorContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleSectionHeader extends StatelessWidget {
  final IoTEntityPeripheral type;

  const _ModuleSectionHeader({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOutput = type == IoTEntityPeripheral.actuator;
    final title = isOutput ? 'Outputs' : 'Inputs & Sensors';
    final icon = isOutput ? Icons.output_rounded : Icons.sensors_rounded;
    final color = isOutput
        ? theme.colorScheme.secondary
        : theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
          if (!isOutput) ...[
            const SizedBox(width: 8),
            Text(
              'Hold a card for alerts',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.62,
                ),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(width: 10),
          Expanded(
            child: Divider(
              height: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

/* class _BlueprintTab extends StatelessWidget {
  const _BlueprintTab();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.architecture_outlined,
              size: 64,
              color: Colors.grey[600],
            ),
            const SizedBox(height: 16),
            Text(
              'This feature is yet to be implemented',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }
}
 */
