import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_flow_chart/flutter_flow_chart.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/flow_detailed.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/iot_node.dart';
import 'package:nexusflow_mobile/features/blueprint/presentation/cubit/flow_detailed_cubit.dart';
import 'package:nexusflow_mobile/features/blueprint/presentation/widgets/blueprint_node_widget.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

// TODO: Fix node border disconnect from dot connection when excessive zoom in is used.
class IoTSchemaViewer extends StatelessWidget {
  final FlowMetadata flow;

  const IoTSchemaViewer({super.key, required this.flow});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => serviceLocator<FlowDetailedCubit>()..loadFlow(flow),
      child: _BlueprintView(flow: flow),
    );
  }
}

class _BlueprintView extends StatefulWidget {
  final FlowMetadata flow;

  const _BlueprintView({required this.flow});

  @override
  State<_BlueprintView> createState() => _BlueprintViewState();
}

class _BlueprintViewState extends State<_BlueprintView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        context.read<FlowsCubit>().ensureCatalogCompleteForLinking();
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final flowNamesById = _flowNamesById(context);

    return ColoredBox(
      color: colorScheme.surfaceContainerLowest,
      child: BlocBuilder<FlowDetailedCubit, FlowDetailedState>(
        builder: (context, state) {
          if (state is FlowDetailedLoading || state is FlowDetailedInitial) {
            return Stack(
              fit: StackFit.expand,
              children: [
                const Center(child: CircularProgressIndicator()),
                _BlueprintRefreshButton(
                  onPressed: () => context.read<FlowDetailedCubit>().refresh(),
                ),
              ],
            );
          }

          if (state is FlowDetailedError) {
            return Stack(
              fit: StackFit.expand,
              children: [
                _BlueprintErrorState(message: state.message),
                _BlueprintRefreshButton(
                  onPressed: () => context.read<FlowDetailedCubit>().refresh(),
                ),
              ],
            );
          }

          if (state is FlowDetailedLoaded) {
            final dashboard = _buildDashboard(
              state.detailed,
              colorScheme: colorScheme,
              flowNamesById: flowNamesById,
            );

            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: FlowChart<BlueprintNodeViewData>(
                    dashboard: dashboard,
                    customElementBuilder: (context, element) {
                      return BlueprintNodeWidget(element: element);
                    },
                  ),
                ),
                _BlueprintRefreshButton(
                  onPressed: () => context.read<FlowDetailedCubit>().refresh(),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: FloatingActionButton.small(
                    heroTag: 'recenter_blueprint',
                    tooltip: 'Center canvas',
                    onPressed: dashboard.recenter,
                    child: const Icon(Icons.center_focus_strong),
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

  Dashboard<BlueprintNodeViewData> _buildDashboard(
    FlowDetailed detailed, {
    required ColorScheme colorScheme,
    required Map<String, String> flowNamesById,
  }) {
    final dashboard = Dashboard<BlueprintNodeViewData>();
    dashboard.setGridBackgroundParams(
      GridBackgroundParams(
        backgroundColor: colorScheme.surfaceContainerLowest,
        gridColor: colorScheme.outlineVariant,
        gridThickness: 0.8,
        secondarySquareStep: 5,
      ),
    );
    final elementsByNodeId = <String, FlowElement<BlueprintNodeViewData>>{};

    for (final node in detailed.nodes) {
      final targetFlowNames = node.targetFlowIds
          .map((id) => flowNamesById[id] ?? _shortFlowId(id))
          .toList(growable: false);

      final element = FlowElement<BlueprintNodeViewData>(
        position: Offset(node.x, node.y),
        size: node.moduleId == 'mqtt-out'
            ? const Size(156, 112)
            : const Size(130, 92),
        kind: ElementKind.custom,
        handlers: _resolveHandlers(node),
        isDraggable: false,
        isResizable: false,
        isConnectable: false,
        isDeletable: false,
        elementData: BlueprintNodeViewData(
          node: node,
          targetFlowNames: targetFlowNames,
        ),
        text: node.displayName,
      );

      elementsByNodeId[node.id] = element;
      dashboard.addElement(element, notify: false);
    }

    for (final edge in detailed.edges) {
      final sourceElement = elementsByNodeId[edge.source];
      final targetElement = elementsByNodeId[edge.target];

      if (sourceElement == null || targetElement == null) {
        continue;
      }

      dashboard.addNextById(
        sourceElement,
        targetElement.id,
        ArrowParams(
          style: ArrowStyle.curve,
          thickness: edge.animated ? 2.2 : 1.8,
          color: colorScheme.primary,
          startArrowPosition: Alignment.centerRight,
          endArrowPosition: Alignment.centerLeft,
        ),
        notify: false,
      );
    }

    return dashboard;
  }

  List<Handler> _resolveHandlers(IoTNode node) {
    switch (node.ports) {
      case 'source':
        return const [Handler.rightCenter];
      case 'target':
        return const [Handler.leftCenter];
      case 'both':
        return const [Handler.leftCenter, Handler.rightCenter];
      default:
        return const [Handler.leftCenter, Handler.rightCenter];
    }
  }

  Map<String, String> _flowNamesById(BuildContext context) {
    try {
      final flowsState = context.watch<FlowsCubit>().state;
      if (flowsState is! FlowsLoaded) return const {};

      return {
        for (final flow in [
          ...flowsState.catalogFlows,
          ...flowsState.visibleFlows,
        ])
          flow.id: flow.name,
      };
    } catch (_) {
      return const {};
    }
  }

  String _shortFlowId(String id) {
    if (id.length <= 8) return id;
    return '${id.substring(0, 6)}...${id.substring(id.length - 4)}';
  }
}

class _BlueprintRefreshButton extends StatelessWidget {
  const _BlueprintRefreshButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SafeArea(
      minimum: const EdgeInsets.only(top: 8, right: 8),
      child: Align(
        alignment: Alignment.topRight,
        child: Material(
          color: colorScheme.surfaceContainerHigh,
          shape: const CircleBorder(),
          elevation: 2,
          child: IconButton(
            tooltip: 'Refresh blueprint',
            onPressed: onPressed,
            icon: const Icon(Icons.refresh),
          ),
        ),
      ),
    );
  }
}

class _BlueprintErrorState extends StatelessWidget {
  final String message;

  const _BlueprintErrorState({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 56,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'Could not load this flow',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => context.read<FlowDetailedCubit>().refresh(),
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }
}
