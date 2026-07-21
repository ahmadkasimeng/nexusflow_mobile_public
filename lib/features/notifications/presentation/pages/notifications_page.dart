import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/common/widgets/paginated_list_body.dart';
import 'package:nexusflow_mobile/core/common/widgets/refreshable_list.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_entry.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/bloc/notification_history_bloc.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/bloc/notification_history_event.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/bloc/notification_history_state.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/widgets/notification_history_card.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          serviceLocator<NotificationHistoryBloc>()
            ..add(const NotificationHistoryStarted()),
      child: const NotificationsView(),
    );
  }
}

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  Timer? _clearHighlightsTimer;
  int _lastShownActionErrorVersion = 0;

  @override
  void dispose() {
    _clearHighlightsTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<NotificationHistoryBloc, NotificationHistoryState>(
      listenWhen: (previous, current) {
        if (current is! NotificationHistoryLoaded) return false;
        final previousVersion = previous is NotificationHistoryLoaded
            ? previous.actionErrorVersion
            : -1;
        return current.newNotificationIds.isNotEmpty ||
            (current.actionErrorMessage != null &&
                current.actionErrorVersion != previousVersion);
      },
      listener: (context, state) {
        if (state is! NotificationHistoryLoaded) return;

        if (state.actionErrorMessage != null &&
            state.actionErrorVersion != _lastShownActionErrorVersion) {
          _lastShownActionErrorVersion = state.actionErrorVersion;
          CoreSnackBar.show(
            context,
            message: state.actionErrorMessage!,
            level: SnackBarLevel.error,
          );
        }

        if (state.newNotificationIds.isNotEmpty) {
          _clearHighlightsTimer?.cancel();
          _clearHighlightsTimer = Timer(const Duration(seconds: 2), () {
            if (mounted) {
              context.read<NotificationHistoryBloc>().add(
                const NotificationHistoryHighlightsCleared(),
              );
            }
          });
        }
      },
      builder: (context, state) {
        final loaded = state is NotificationHistoryLoaded ? state : null;
        final header = _NotificationsHeader(state: loaded);

        if (state is NotificationHistoryLoading ||
            state is NotificationHistoryInitial) {
          return Column(
            children: [
              header,
              const Expanded(child: Center(child: CircularProgressIndicator())),
            ],
          );
        }

        if (state is NotificationHistoryError) {
          return Column(
            children: [
              header,
              Expanded(
                child: RefreshableItemList(
                  onRefresh: () async {
                    context.read<NotificationHistoryBloc>().add(
                      const NotificationHistoryStarted(),
                    );
                  },
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        state.message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        if (state is NotificationHistoryLoaded) {
          return PaginatedListBody(
            header: header,
            onRefresh: () async {
              context.read<NotificationHistoryBloc>().add(
                const NotificationHistoryRefreshRequested(),
              );
            },
            itemCount: state.notifications.length,
            itemBuilder: (context, index) {
              final notification = state.notifications[index];
              return NotificationHistoryCard(
                key: ValueKey(notification.id),
                notification: notification,
                isPendingHandled: state.isPendingHandled(notification),
                isNew: state.newNotificationIds.contains(notification.id),
                onOpenRelated: notification.hasFlowTarget
                    ? () => _openRelatedFlow(context, notification)
                    : null,
                onMarkHandled: notification.isHandled
                    ? null
                    : () {
                        context.read<NotificationHistoryBloc>().add(
                          NotificationHistoryHandledRequested(
                            notificationId: notification.id,
                            incidentId: notification.incidentId,
                          ),
                        );
                      },
              );
            },
            onLoadMore: () {
              context.read<NotificationHistoryBloc>().add(
                const NotificationHistoryLoadMoreRequested(),
              );
            },
            hasMore: state.hasMore,
            isLoadingMore: state.isLoadingMore,
            loadMoreError: state.loadMoreError,
            onRetryLoadMore: () {
              context.read<NotificationHistoryBloc>().add(
                const NotificationHistoryLoadMoreRequested(),
              );
            },
            emptyState: Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  'No notifications yet',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          );
        }

        return const SizedBox.shrink();
      },
    );
  }

  void _openRelatedFlow(
    BuildContext context,
    NotificationHistoryEntry notification,
  ) {
    final flowId = notification.flowId;
    if (flowId == null || flowId.trim().isEmpty) return;
    final router = GoRouter.of(context);
    router.go(AppRoutes.flows);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      router.push(AppRoutes.flowDetail(flowId));
    });
  }
}

class _NotificationsHeader extends StatelessWidget {
  const _NotificationsHeader({required this.state});

  final NotificationHistoryLoaded? state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = state?.notifications.length ?? 0;
    final open =
        state?.notifications
            .where((notification) => !notification.isHandled)
            .length ??
        0;
    final handled = total - open;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.notifications_active_outlined,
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
                        'Notifications',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _lastUpdatedText(state?.lastUpdatedAt),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (state?.isRefreshing == true)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: () {
                      context.read<NotificationHistoryBloc>().add(
                        const NotificationHistoryRefreshRequested(),
                      );
                    },
                    icon: const Icon(Icons.refresh_rounded),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _SummaryPill(label: 'Total', value: total.toString()),
                _SummaryPill(label: 'Open', value: open.toString()),
                _SummaryPill(label: 'Handled', value: handled.toString()),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _lastUpdatedText(DateTime? lastUpdatedAt) {
    if (lastUpdatedAt == null) return 'Waiting for latest history';

    final difference = DateTime.now().toUtc().difference(lastUpdatedAt.toUtc());
    if (difference.isNegative || difference.inSeconds < 45) {
      return 'Updated just now';
    }
    if (difference.inMinutes < 60) {
      return 'Updated ${difference.inMinutes} min ago';
    }
    return 'Updated ${difference.inHours} hr ago';
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
