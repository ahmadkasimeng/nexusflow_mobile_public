import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';
import 'package:nexusflow_mobile/features/home/presentation/cubit/home_overview_cubit.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_entry.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class HomeOverviewPage extends StatelessWidget {
  const HomeOverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => serviceLocator<HomeOverviewCubit>()..load(),
      child: const HomeOverviewView(),
    );
  }
}

class HomeOverviewView extends StatelessWidget {
  const HomeOverviewView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<HomeOverviewCubit, HomeOverviewState>(
      listenWhen: (previous, current) {
        return current.actionErrorMessage != null &&
            previous.actionErrorVersion != current.actionErrorVersion;
      },
      listener: (context, state) {
        CoreSnackBar.show(
          context,
          message: state.actionErrorMessage!,
          level: SnackBarLevel.error,
        );
      },
      builder: (context, state) {
        if ((state.status == HomeOverviewStatus.loading ||
                state.status == HomeOverviewStatus.initial) &&
            !state.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.status == HomeOverviewStatus.failure && !state.hasData) {
          return RefreshIndicator(
            onRefresh: context.read<HomeOverviewCubit>().refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                SizedBox(height: MediaQuery.sizeOf(context).height * 0.18),
                _FailureState(message: state.errorMessage),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: context.read<HomeOverviewCubit>().refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              _PulseCard(state: state),
              if (state.errorMessage != null) ...[
                const SizedBox(height: 12),
                _InlineNotice(message: state.errorMessage!),
              ],
              const SizedBox(height: 12),
              _MetricRow(state: state),
              const SizedBox(height: 18),
              _AttentionSection(state: state),
              const SizedBox(height: 18),
              _DeviceHealthSection(state: state),
              const SizedBox(height: 18),
              _FlowShortcutSection(state: state),
              const SizedBox(height: 18),
              const _QuickActionsSection(),
            ],
          ),
        );
      },
    );
  }
}

class _PulseCard extends StatelessWidget {
  const _PulseCard({required this.state});

  final HomeOverviewState state;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MqttConnectionBloc, MqttConnectionState>(
      builder: (context, mqttState) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final appColors = theme.extension<AppThemeExtension>();
        final successColor = appColors?.success ?? colorScheme.primary;
        final warningColor = appColors?.warning ?? colorScheme.tertiary;
        final openAlerts = state.openNotificationCount;
        final offlineDevices = state.offlineDevices.length;
        final mqttModel = _MqttStatusModel.fromState(
          context,
          mqttState,
          successColor: successColor,
          warningColor: warningColor,
        );

        final Color signalColor;
        final IconData signalIcon;
        final String title;
        final String subtitle;

        if (openAlerts > 0) {
          signalColor = colorScheme.error;
          signalIcon = Icons.notification_important_outlined;
          title =
              '$openAlerts alert${openAlerts == 1 ? '' : 's'} need handling';
          subtitle = 'Start with the newest incident, then jump into the flow.';
        } else if (offlineDevices > 0) {
          signalColor = warningColor;
          signalIcon = Icons.memory_rounded;
          title =
              '$offlineDevices device${offlineDevices == 1 ? '' : 's'} offline';
          subtitle = 'Device health is the main thing to check right now.';
        } else if (mqttState is! MqttConnected) {
          signalColor = mqttModel.color;
          signalIcon = mqttModel.icon;
          title = mqttModel.title;
          subtitle = mqttModel.subtitle;
        } else {
          signalColor = successColor;
          signalIcon = Icons.auto_awesome_motion_rounded;
          title = 'Everything looks calm';
          subtitle = 'No open alerts in the last 24 hours.';
        }

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                signalColor.withValues(alpha: 0.22),
                colorScheme.surfaceContainer,
              ],
            ),
            border: Border.all(color: signalColor.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: signalColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(signalIcon, color: signalColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Home',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _CompactBadge(
                    icon: mqttModel.icon,
                    label: mqttModel.shortLabel,
                    color: mqttModel.color,
                  ),
                  _CompactBadge(
                    icon: Icons.update_rounded,
                    label: _updatedLabel(state.lastUpdatedAt),
                    color: colorScheme.primary,
                  ),
                  if (state.isBusy)
                    _CompactBadge(
                      icon: Icons.sync_rounded,
                      label: 'Refreshing',
                      color: colorScheme.secondary,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.state});

  final HomeOverviewState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();
    final successColor = appColors?.success ?? colorScheme.primary;
    final warningColor = appColors?.warning ?? colorScheme.tertiary;
    final deviceValue = state.hasUncheckedDevices
        ? '${state.onlineCheckedDeviceCount}/${state.checkedDeviceCount}'
        : '${state.onlineCheckedDeviceCount}/${state.totalDevices}';
    final deviceLabel = state.hasUncheckedDevices ? 'online checked' : 'online';

    return Row(
      children: [
        Expanded(
          child: _MetricTile(
            icon: Icons.account_tree_outlined,
            value: state.totalFlows.toString(),
            label: 'flows',
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MetricTile(
            icon: Icons.memory_rounded,
            value: state.totalDevices == 0 ? '0' : deviceValue,
            label: deviceLabel,
            color: state.offlineCheckedDeviceCount > 0
                ? warningColor
                : successColor,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MetricTile(
            icon: Icons.notifications_active_outlined,
            value: state.openNotificationCount.toString(),
            label: 'open alerts',
            color: state.openNotificationCount > 0
                ? colorScheme.error
                : successColor,
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      constraints: const BoxConstraints(minHeight: 100),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 16),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttentionSection extends StatelessWidget {
  const _AttentionSection({required this.state});

  final HomeOverviewState state;

  @override
  Widget build(BuildContext context) {
    final openNotifications = state.openNotifications.take(3).toList();

    return _HomeSection(
      title: 'Needs attention',
      actionLabel: 'Inbox',
      onAction: () => context.go(AppRoutes.notifications),
      child: openNotifications.isEmpty
          ? const _EmptyWell(
              icon: Icons.done_all_rounded,
              title: 'No open alerts',
              subtitle: 'The last 24 hours are clear.',
            )
          : Column(
              children: [
                for (var index = 0; index < openNotifications.length; index++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: index == openNotifications.length - 1 ? 0 : 10,
                    ),
                    child: _NotificationPreviewCard(
                      notification: openNotifications[index],
                      isPendingHandled: state.isPendingHandled(
                        openNotifications[index],
                      ),
                      onOpenFlow: openNotifications[index].hasFlowTarget
                          ? () => _openFlowForNotification(
                              context,
                              openNotifications[index],
                              state,
                            )
                          : null,
                      onMarkHandled: () => context
                          .read<HomeOverviewCubit>()
                          .markNotificationHandled(openNotifications[index]),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _NotificationPreviewCard extends StatelessWidget {
  const _NotificationPreviewCard({
    required this.notification,
    required this.isPendingHandled,
    required this.onOpenFlow,
    required this.onMarkHandled,
  });

  final NotificationHistoryEntry notification;
  final bool isPendingHandled;
  final VoidCallback? onOpenFlow;
  final VoidCallback onMarkHandled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final severityColor = _severityColor(context, notification.severity);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: severityColor.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: severityColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _severityIcon(notification.severity),
                  color: severityColor,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _relativeTime(notification.occurredAt),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_readingSummary(notification) != null) ...[
            const SizedBox(height: 10),
            _CompactBadge(
              icon: Icons.speed_outlined,
              label: _readingSummary(notification)!,
              color: severityColor,
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onOpenFlow != null)
                TextButton.icon(
                  onPressed: onOpenFlow,
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: const Text('Open flow'),
                ),
              OutlinedButton.icon(
                onPressed: isPendingHandled ? null : onMarkHandled,
                icon: isPendingHandled
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.primary,
                        ),
                      )
                    : const Icon(Icons.task_alt_rounded, size: 17),
                label: Text(isPendingHandled ? 'Handling' : 'Mark handled'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeviceHealthSection extends StatelessWidget {
  const _DeviceHealthSection({required this.state});

  final HomeOverviewState state;

  @override
  Widget build(BuildContext context) {
    final offlineDevices = state.offlineDevices.take(3).toList();
    final unlinkedDevices = state.unlinkedDevices
        .where(
          (device) => !offlineDevices.any((offline) => offline.id == device.id),
        )
        .take(2)
        .toList();
    final rows = <_DeviceConcern>[
      ...offlineDevices.map((device) => _DeviceConcern.offline(device)),
      ...unlinkedDevices.map((device) => _DeviceConcern.unlinked(device)),
    ];

    return _HomeSection(
      title: 'Device health',
      actionLabel: 'Devices',
      onAction: () => context.go(AppRoutes.devices),
      child: rows.isEmpty
          ? _EmptyWell(
              icon: state.totalDevices == 0
                  ? Icons.add_circle_outline_rounded
                  : Icons.memory_rounded,
              title: state.totalDevices == 0
                  ? 'No ESP32 devices yet'
                  : 'Device fleet looks steady',
              subtitle: state.totalDevices == 0
                  ? 'Add a device to start seeing live health here.'
                  : _deviceHealthSubtitle(state),
            )
          : Column(
              children: [
                for (var index = 0; index < rows.length; index++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: index == rows.length - 1 ? 0 : 8,
                    ),
                    child: _DeviceConcernRow(
                      concern: rows[index],
                      status: state.deviceStatuses[rows[index].device.id],
                    ),
                  ),
              ],
            ),
    );
  }
}

class _DeviceConcernRow extends StatelessWidget {
  const _DeviceConcernRow({required this.concern, required this.status});

  final _DeviceConcern concern;
  final DeviceStatus? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();
    final warningColor = appColors?.warning ?? colorScheme.tertiary;
    final color = concern.type == _DeviceConcernType.offline
        ? colorScheme.error
        : warningColor;
    final title = concern.device.name;
    final subtitle = concern.type == _DeviceConcernType.offline
        ? 'Last seen ${_relativeTime(status?.lastSeen ?? concern.device.lastActiveAt)}'
        : 'No flow linked yet';

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.go(AppRoutes.devices),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.68),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(concern.icon, color: color, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _FlowShortcutSection extends StatelessWidget {
  const _FlowShortcutSection({required this.state});

  final HomeOverviewState state;

  @override
  Widget build(BuildContext context) {
    final flows = state.flows.take(3).toList();

    return _HomeSection(
      title: 'Recent flows',
      actionLabel: 'Flows',
      onAction: () => context.go(AppRoutes.flows),
      child: flows.isEmpty
          ? const _EmptyWell(
              icon: Icons.account_tree_outlined,
              title: 'No flows found',
              subtitle: 'Your mobile flow list will appear here.',
            )
          : Column(
              children: [
                for (var index = 0; index < flows.length; index++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: index == flows.length - 1 ? 0 : 8,
                    ),
                    child: _FlowShortcutRow(flow: flows[index]),
                  ),
              ],
            ),
    );
  }
}

class _FlowShortcutRow extends StatelessWidget {
  const _FlowShortcutRow({required this.flow});

  final FlowMetadata flow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openFlowWorkspace(context, flow),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.68),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.account_tree_outlined,
                color: colorScheme.primary,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    flow.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    flow.isNotificationsEnabled
                        ? 'Notifications active'
                        : 'Notifications muted',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              flow.isNotificationsEnabled
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
              size: 18,
              color: flow.isNotificationsEnabled
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _QuickActionsSection extends StatelessWidget {
  const _QuickActionsSection();

  @override
  Widget build(BuildContext context) {
    return _HomeSection(
      title: 'Quick actions',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.wifi_tethering_rounded,
                  label: 'Add ESP32',
                  onTap: () =>
                      _openDeviceSetup(context, AppRoutes.devicesProvision),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.terminal_rounded,
                  label: 'Manual setup',
                  onTap: () => _openDeviceSetup(
                    context,
                    AppRoutes.devicesManualRegistration,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.notifications_active_outlined,
                  label: 'Review alerts',
                  onTap: () => context.go(AppRoutes.notifications),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.device_hub_rounded,
                  label: 'Open flows',
                  onTap: () => context.go(AppRoutes.flows),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openDeviceSetup(BuildContext context, String setupRoute) {
    final router = GoRouter.of(context);
    router.go(AppRoutes.devices);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      router.push(setupRoute);
    });
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.68),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(icon, color: colorScheme.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeSection extends StatelessWidget {
  const _HomeSection({
    required this.title,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _EmptyWell extends StatelessWidget {
  const _EmptyWell({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: colorScheme.primary, size: 28),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.tertiary.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.tertiary.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: colorScheme.tertiary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FailureState extends StatelessWidget {
  const _FailureState({required this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Column(
        children: [
          Icon(Icons.cloud_off_rounded, size: 56, color: colorScheme.error),
          const SizedBox(height: 14),
          Text(
            'Could not load Home',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message ?? 'Pull to retry.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: context.read<HomeOverviewCubit>().refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _CompactBadge extends StatelessWidget {
  const _CompactBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _MqttStatusModel {
  const _MqttStatusModel({
    required this.title,
    required this.subtitle,
    required this.shortLabel,
    required this.icon,
    required this.color,
  });

  final String title;
  final String subtitle;
  final String shortLabel;
  final IconData icon;
  final Color color;

  factory _MqttStatusModel.fromState(
    BuildContext context,
    MqttConnectionState state, {
    required Color successColor,
    required Color warningColor,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    if (state is MqttConnected) {
      return _MqttStatusModel(
        title: 'Live stream connected',
        subtitle: 'MQTT is ready for telemetry and device commands.',
        shortLabel: 'MQTT live',
        icon: Icons.cloud_done_rounded,
        color: successColor,
      );
    }

    if (state is MqttPaused) {
      return _MqttStatusModel(
        title: 'MQTT paused',
        subtitle: 'Live updates are paused by the app lifecycle or network.',
        shortLabel: 'MQTT paused',
        icon: Icons.pause_circle_outline_rounded,
        color: warningColor,
      );
    }

    if (state is MqttConnecting) {
      return _MqttStatusModel(
        title: 'Connecting MQTT',
        subtitle: 'Opening the live telemetry channel.',
        shortLabel: 'Connecting',
        icon: Icons.sync_rounded,
        color: colorScheme.primary,
      );
    }

    if (state is MqttRetrying) {
      return _MqttStatusModel(
        title: 'MQTT retrying',
        subtitle: 'Reconnect is backing off after a failed attempt.',
        shortLabel: 'Retrying',
        icon: Icons.history_rounded,
        color: colorScheme.tertiary,
      );
    }

    if (state is MqttConnectionError) {
      return _MqttStatusModel(
        title: state.isPermanent ? 'MQTT needs attention' : 'MQTT error',
        subtitle: state.message,
        shortLabel: 'MQTT error',
        icon: Icons.error_outline_rounded,
        color: colorScheme.error,
      );
    }

    return _MqttStatusModel(
      title: 'MQTT disconnected',
      subtitle: 'Live telemetry is not connected.',
      shortLabel: 'Offline',
      icon: Icons.cloud_off_rounded,
      color: colorScheme.onSurfaceVariant,
    );
  }
}

enum _DeviceConcernType { offline, unlinked }

class _DeviceConcern {
  const _DeviceConcern._({
    required this.device,
    required this.type,
    required this.icon,
  });

  factory _DeviceConcern.offline(Device device) {
    return _DeviceConcern._(
      device: device,
      type: _DeviceConcernType.offline,
      icon: Icons.cloud_off_rounded,
    );
  }

  factory _DeviceConcern.unlinked(Device device) {
    return _DeviceConcern._(
      device: device,
      type: _DeviceConcernType.unlinked,
      icon: Icons.link_off_rounded,
    );
  }

  final Device device;
  final _DeviceConcernType type;
  final IconData icon;
}

void _openFlowForNotification(
  BuildContext context,
  NotificationHistoryEntry notification,
  HomeOverviewState state,
) {
  final flowId = notification.flowId;
  if (flowId == null || flowId.trim().isEmpty) return;

  final flow =
      state.flowById(flowId) ??
      FlowMetadata(
        id: flowId,
        name: 'Flow ${_compactId(flowId)}',
        userId: notification.userId ?? '',
      );

  _openFlowWorkspace(context, flow);
}

void _openFlowWorkspace(BuildContext context, FlowMetadata flow) {
  final router = GoRouter.of(context);
  router.go(AppRoutes.flows);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    router.push(AppRoutes.flowDetail(flow.id), extra: flow);
  });
}

Color _severityColor(BuildContext context, PushNotificationSeverity severity) {
  final colorScheme = Theme.of(context).colorScheme;
  final appColors = Theme.of(context).extension<AppThemeExtension>();

  return switch (severity) {
    PushNotificationSeverity.critical => colorScheme.error,
    PushNotificationSeverity.warning =>
      appColors?.warning ?? colorScheme.tertiary,
    PushNotificationSeverity.info => colorScheme.primary,
  };
}

IconData _severityIcon(PushNotificationSeverity severity) {
  return switch (severity) {
    PushNotificationSeverity.critical => Icons.priority_high_rounded,
    PushNotificationSeverity.warning => Icons.warning_amber_rounded,
    PushNotificationSeverity.info => Icons.info_outline_rounded,
  };
}

String? _readingSummary(NotificationHistoryEntry notification) {
  final reading = notification.readingKey;
  final value = notification.valueText;
  final operator = notification.operatorText;
  final threshold = notification.thresholdText;

  if (reading == null || value == null) return null;
  if (operator == null || threshold == null) return '$reading $value';
  return '$reading $value $operator $threshold';
}

String _deviceHealthSubtitle(HomeOverviewState state) {
  if (state.totalDevices == 0) return 'No registered devices yet.';
  if (state.hasUncheckedDevices) {
    return '${state.onlineCheckedDeviceCount} of ${state.checkedDeviceCount} checked devices are online.';
  }
  return '${state.onlineCheckedDeviceCount} of ${state.totalDevices} devices are online.';
}

String _updatedLabel(DateTime? value) {
  if (value == null) return 'Waiting';
  return 'Updated ${_relativeTime(value)}';
}

String _relativeTime(DateTime? timestamp) {
  if (timestamp == null) return 'recently';

  final now = DateTime.now();
  final localTimestamp = timestamp.toLocal();
  final difference = now.difference(localTimestamp);

  if (difference.isNegative || difference.inSeconds < 45) return 'now';
  if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
  if (difference.inHours < 24) return '${difference.inHours}h ago';
  if (difference.inDays < 7) return '${difference.inDays}d ago';

  return DateFormat('MMM d, h:mm a').format(localTimestamp);
}

String _compactId(String value) {
  if (value.length <= 12) return value;
  return '${value.substring(0, 6)}...${value.substring(value.length - 4)}';
}
