import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/common/widgets/paginated_list_body.dart';
import 'package:nexusflow_mobile/core/common/widgets/refreshable_list.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';
import 'package:nexusflow_mobile/core/common/widgets/search_field.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/flows/presentation/widgets/flow_item_widget.dart';

class FlowsScreen extends StatelessWidget {
  const FlowsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FlowsView();
  }
}

class FlowsView extends StatefulWidget {
  const FlowsView({super.key});

  @override
  State<FlowsView> createState() => _FlowsViewState();
}

class _FlowsViewState extends State<FlowsView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<FlowsCubit>().loadInitial();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final header = Padding(
      padding: const EdgeInsets.all(16.0),
      child: SearchField(
        controller: _searchController,
        hintText: 'Search flows...',
        onChanged: (value) {
          context.read<FlowsCubit>().onSearchChanged(value);
        },
      ),
    );

    return BlocListener<FlowsCubit, FlowsState>(
      listenWhen: (previous, current) {
        if (previous is! FlowsLoaded || current is! FlowsLoaded) {
          return false;
        }
        return current.notificationPreferenceErrorMessage != null &&
            previous.notificationPreferenceErrorVersion !=
                current.notificationPreferenceErrorVersion;
      },
      listener: (context, state) {
        if (state is! FlowsLoaded) return;
        CoreSnackBar.show(
          context,
          message: state.notificationPreferenceErrorMessage!,
          level: SnackBarLevel.error,
        );
      },
      child: BlocBuilder<FlowsCubit, FlowsState>(
        builder: (context, state) {
          if (state is FlowsLoading || state is FlowsInitial) {
            return Column(
              children: [
                header,
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            );
          }

          if (state is FlowsError) {
            return Column(
              children: [
                header,
                Expanded(
                  child: RefreshableItemList(
                    onRefresh: () async {
                      await context.read<FlowsCubit>().refresh();
                    },
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          state.message,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colorScheme.error),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          if (state is FlowsLoaded) {
            return PaginatedListBody(
              header: header,
              onRefresh: () async {
                await context.read<FlowsCubit>().refresh();
              },
              itemCount: state.visibleFlows.length,
              itemBuilder: (context, index) {
                final flow = state.visibleFlows[index];
                return FlowItemWidget(
                  flow: flow,
                  isNotificationLoading: state.notificationUpdatingFlowIds
                      .contains(flow.id),
                  onNotificationTap: () {
                    context.read<FlowsCubit>().toggleFlowNotifications(flow.id);
                  },
                  onTap: () {
                    context.push(AppRoutes.flowDetail(flow.id), extra: flow);
                  },
                );
              },
              onLoadMore: () {
                context.read<FlowsCubit>().loadMore();
              },
              hasMore: state.hasMore,
              isLoadingMore: state.isLoadingMore,
              loadMoreError: state.loadMoreError,
              onRetryLoadMore: () {
                context.read<FlowsCubit>().loadMore();
              },
              emptyState: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Center(
                  child: Text(
                    'No flows found',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }
}
