import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_entry.dart';

class NotificationHistoryCard extends StatelessWidget {
  const NotificationHistoryCard({
    super.key,
    required this.notification,
    required this.isPendingHandled,
    required this.isNew,
    required this.onOpenRelated,
    required this.onMarkHandled,
  });

  final NotificationHistoryEntry notification;
  final bool isPendingHandled;
  final bool isNew;
  final VoidCallback? onOpenRelated;
  final VoidCallback? onMarkHandled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();
    final severityColor = _severityColor(context, notification.severity);
    final canHandle = !notification.isHandled && !isPendingHandled;

    return TweenAnimationBuilder<double>(
      key: ValueKey(notification.id),
      duration: isNew ? const Duration(milliseconds: 360) : Duration.zero,
      curve: Curves.easeOutCubic,
      tween: Tween<double>(begin: isNew ? 0 : 1, end: 1),
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 12),
            child: child,
          ),
        );
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isNew
                ? colorScheme.primary.withValues(alpha: 0.72)
                : colorScheme.outlineVariant,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: severityColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _severityIcon(notification.severity),
                      color: severityColor,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                notification.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _relativeSentTime(notification.occurredAt),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          notification.body,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatusBadge(
                    label: notification.severity.rawValue,
                    icon: _severityIcon(notification.severity),
                    color: severityColor,
                  ),
                  if ((notification.type ?? '').isNotEmpty)
                    _StatusBadge(
                      label: notification.type!,
                      icon: Icons.category_outlined,
                      color: colorScheme.primary,
                    ),
                  _StatusBadge(
                    label: notification.isHandled
                        ? 'Handled'
                        : isPendingHandled
                        ? 'Updating'
                        : 'Open',
                    icon: notification.isHandled
                        ? Icons.done_all_rounded
                        : isPendingHandled
                        ? Icons.sync_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: notification.isHandled
                        ? colorScheme.onSurfaceVariant
                        : isPendingHandled
                        ? colorScheme.secondary
                        : appColors?.success ?? colorScheme.primary,
                  ),
                ],
              ),
              if (_metadataItems(notification).isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: _metadataItems(notification),
                ),
              ],
              if (onOpenRelated != null || canHandle) ...[
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (onOpenRelated != null)
                      TextButton.icon(
                        onPressed: onOpenRelated,
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: const Text('Open flow'),
                      ),
                    if (onOpenRelated != null && canHandle)
                      const SizedBox(width: 8),
                    if (canHandle)
                      OutlinedButton.icon(
                        onPressed: onMarkHandled,
                        icon: const Icon(Icons.task_alt_rounded, size: 18),
                        label: const Text('Mark handled'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colorScheme.onSurface,
                          side: BorderSide(color: colorScheme.outlineVariant),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _metadataItems(NotificationHistoryEntry notification) {
    return [
      if ((notification.flowId ?? '').isNotEmpty)
        _MetadataItem(
          icon: Icons.account_tree_outlined,
          label: 'Flow ${_compactId(notification.flowId!)}',
        ),
      if ((notification.nodeId ?? '').isNotEmpty)
        _MetadataItem(
          icon: Icons.hub_outlined,
          label: 'Node ${_compactId(notification.nodeId!)}',
        ),
      if ((notification.moduleId ?? '').isNotEmpty)
        _MetadataItem(
          icon: Icons.sensors_outlined,
          label: 'Module ${notification.moduleId!}',
        ),
      if (_readingSummary(notification) != null)
        _MetadataItem(
          icon: Icons.speed_outlined,
          label: _readingSummary(notification)!,
        ),
    ];
  }

  Color _severityColor(
    BuildContext context,
    PushNotificationSeverity severity,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();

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

  String _relativeSentTime(DateTime? timestamp) {
    if (timestamp == null) return 'Recently';

    final now = DateTime.now().toUtc();
    final difference = now.difference(timestamp.toUtc());
    if (difference.isNegative || difference.inSeconds < 45) {
      return 'Now';
    }
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    }
    if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    }
    if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    }

    return DateFormat('MMM d').format(timestamp.toLocal());
  }

  static String _compactId(String value) {
    if (value.length <= 18) return value;
    return '${value.substring(0, 8)}...${value.substring(value.length - 5)}';
  }

  static String? _readingSummary(NotificationHistoryEntry notification) {
    final reading = notification.readingKey;
    final value = notification.valueText;
    final operator = notification.operatorText;
    final threshold = notification.thresholdText;

    if (reading == null || value == null) return null;
    if (operator == null || threshold == null) return '$reading $value';
    return '$reading $value $operator $threshold';
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetadataItem extends StatelessWidget {
  const _MetadataItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colorScheme.primary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
