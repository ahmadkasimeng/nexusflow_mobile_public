import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/app_card.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';

/// Reusable slider card for output modules with 0-255 ranges.
class OutputLevelSliderCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final double value;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChangeEnd;
  final bool isReadOnly;
  final double min;
  final double max;
  final int? divisions;
  final String minLabel;
  final String maxLabel;
  final Widget? controlModeSwitch;
  final Widget? valuePreview;
  final Widget? headerAction;
  final Widget? expandedContent;
  final VoidCallback? onLongPress;

  const OutputLevelSliderCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
    this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.isReadOnly = false,
    this.min = 0,
    this.max = 255,
    this.divisions = 255,
    this.minLabel = 'OFF',
    this.maxLabel = 'MAX',
    this.controlModeSwitch,
    this.valuePreview,
    this.headerAction,
    this.expandedContent,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final warningColor =
        theme.extension<AppThemeExtension>()?.warning ?? colorScheme.tertiary;
    final percentage = ((value - min) / (max - min) * 100).round();

    return AppCard(
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: colorScheme.primary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (isReadOnly) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: 'Externally Controlled',
                            child: Icon(
                              Icons.cloud_off,
                              size: 14,
                              color: warningColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (controlModeSwitch != null) ...[
                const SizedBox(width: 8),
                controlModeSwitch!,
                const SizedBox(width: 10),
              ],
              Text(
                '$percentage%',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
              ),
              if (headerAction != null) ...[
                const SizedBox(width: 4),
                headerAction!,
              ],
            ],
          ),
          if (valuePreview != null) ...[
            const SizedBox(height: 14),
            valuePreview!,
          ],
          const SizedBox(height: 12),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: colorScheme.primary,
              inactiveTrackColor: colorScheme.surfaceContainerHighest,
              thumbColor: colorScheme.primary,
              overlayColor: colorScheme.primary.withValues(alpha: 0.18),
              trackHeight: 6,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChangeStart: isReadOnly ? null : onChangeStart,
              onChanged: isReadOnly ? null : onChanged,
              onChangeEnd: isReadOnly ? null : onChangeEnd,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  minLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  maxLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (expandedContent != null) expandedContent!,
        ],
      ),
    );
  }
}
