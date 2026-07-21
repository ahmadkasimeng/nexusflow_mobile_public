import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/app_card.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_text_style_extension.dart';

class FlowItemWidget extends StatelessWidget {
  final FlowMetadata flow;
  final VoidCallback? onTap;
  final VoidCallback? onNotificationTap;
  final bool isNotificationLoading;

  const FlowItemWidget({
    super.key,
    required this.flow,
    this.onTap,
    this.onNotificationTap,
    this.isNotificationLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appText = theme.extension<AppTextStyleExtension>();
    final mutedColor = colorScheme.onSurfaceVariant;

    return AppCard(
      onTap: onTap,
      borderRadius: 12,
      borderColor: colorScheme.outlineVariant,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  flow.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(
                width: 28,
                height: 28,
                child: isNotificationLoading
                    ? const Padding(
                        padding: EdgeInsets.all(6),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        onPressed: onNotificationTap,
                        tooltip: flow.isNotificationsEnabled
                            ? 'Disable notifications'
                            : 'Enable notifications',
                        padding: EdgeInsets.zero,
                        splashRadius: 16,
                        iconSize: 18,
                        color: flow.isNotificationsEnabled
                            ? colorScheme.primary
                            : mutedColor,
                        icon: Icon(
                          flow.isNotificationsEnabled
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_off_outlined,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.person_outline, size: 14, color: mutedColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  flow.userId,
                  style: (appText?.compactMetadata ?? theme.textTheme.bodySmall)
                      ?.copyWith(color: mutedColor),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: mutedColor),
            ],
          ),
        ],
      ),
    );
  }
}
