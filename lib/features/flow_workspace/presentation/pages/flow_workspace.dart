import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';
import 'package:nexusflow_mobile/core/routes/flow_focus_target.dart';
import 'package:nexusflow_mobile/features/blueprint/presentation/pages/blue_print_screen.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/pages/iot_modules_screen.dart';

class FlowWorkspace extends StatelessWidget {
  final FlowMetadata? flow;
  final String? flowId;
  final FlowFocusTarget? focusTarget;

  const FlowWorkspace({super.key, this.flow, this.flowId, this.focusTarget});

  @override
  Widget build(BuildContext context) {
    final flowsState = context.watch<FlowsCubit>().state;
    final resolvedFlow = _lookupFlow(flowsState, flowId ?? flow?.id) ?? flow;

    if (resolvedFlow == null) {
      if (flowsState is FlowsLoading || flowsState is FlowsInitial) {
        return const Center(child: CircularProgressIndicator());
      }
      return const Center(child: Text('Flow not found'));
    }

    return DefaultTabController(
      // disable swiping between tabs to avoid conflicts with the canvas gestures
      length: 2,
      child: Builder(
        builder: (context) {
          final tabController = DefaultTabController.of(context);

          return AnimatedBuilder(
            animation: tabController,
            builder: (context, _) {
              if (tabController.index == 1) {
                return _BlueprintWorkspaceBody(flow: resolvedFlow);
              }

              return _ModulesWorkspaceBody(
                flow: resolvedFlow,
                focusTarget: focusTarget,
              );
            },
          );
        },
      ),
    );
  }

  FlowMetadata? _lookupFlow(FlowsState state, String? id) {
    if (id == null) return null;
    if (state is FlowsLoaded) {
      try {
        return state.flows.firstWhere((f) => f.id == id);
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}

class _ModulesWorkspaceBody extends StatelessWidget {
  const _ModulesWorkspaceBody({required this.flow, this.focusTarget});

  final FlowMetadata flow;
  final FlowFocusTarget? focusTarget;

  @override
  Widget build(BuildContext context) {
    return NestedScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      headerSliverBuilder: (context, innerBoxIsScrolled) {
        return [
          SliverToBoxAdapter(child: _FlowWorkspaceHeader(flow: flow)),
          const SliverPersistentHeader(
            pinned: true,
            delegate: _FlowTabsHeaderDelegate(),
          ),
        ];
      },
      body: IoTModulesTab(
        key: ValueKey('modules-${flow.id}'),
        flow: flow,
        focusTarget: focusTarget,
      ),
    );
  }
}

class _BlueprintWorkspaceBody extends StatelessWidget {
  const _BlueprintWorkspaceBody({required this.flow});

  final FlowMetadata flow;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _FlowWorkspaceHeader(flow: flow),
        const _FlowTabsHeader(),
        Expanded(
          child: IoTSchemaViewer(
            key: ValueKey('blueprint-${flow.id}'),
            flow: flow,
          ),
        ),
      ],
    );
  }
}

class _FlowTabsHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _FlowTabsHeaderDelegate();

  static const double _height = 54;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: overlapsContent
                  ? colorScheme.outlineVariant.withValues(alpha: 0.7)
                  : Colors.transparent,
            ),
          ),
        ),
        child: const _FlowTabsHeader(),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _FlowTabsHeaderDelegate oldDelegate) => false;
}

class _FlowTabsHeader extends StatelessWidget {
  const _FlowTabsHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: TabBar(
          indicator: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: colorScheme.primary,
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelColor: colorScheme.onPrimary,
          unselectedLabelColor: colorScheme.onSurfaceVariant,
          labelStyle: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          tabs: const [
            Tab(height: 38, text: 'Modules'),
            Tab(height: 38, text: 'Flow Blueprint'),
          ],
        ),
      ),
    );
  }
}

class _FlowWorkspaceHeader extends StatelessWidget {
  const _FlowWorkspaceHeader({required this.flow});

  final FlowMetadata flow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Back to flows',
            child: Material(
              color: colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => context.go(AppRoutes.flows),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.device_hub_outlined,
                        size: 15,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Flows',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Icon(
              Icons.chevron_right_rounded,
              size: 17,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
            ),
          ),
          Expanded(
            child: Text(
              flow.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
