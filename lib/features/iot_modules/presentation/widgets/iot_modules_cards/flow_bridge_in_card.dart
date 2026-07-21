import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexusflow_mobile/core/common/widgets/app_card.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';

class FlowBridgeInCard extends StatelessWidget {
  final IoTModule module;
  final VoidCallback? onLongPress;

  const FlowBridgeInCard({super.key, required this.module, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final payloadText = _formatPayload(module.outputResponse);
    final hasPayload = module.outputResponse.isNotEmpty;
    final receivedAt = _formatReceivedAt(module.outputResponse['__receivedAt']);
    final channel = module.channel?.trim().isNotEmpty == true
        ? module.channel!.trim()
        : 'default';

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
                  gradient: LinearGradient(
                    colors: [
                      colorScheme.primary,
                      colorScheme.secondaryContainer,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  module.entityType.getIcon(),
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      module.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Channel: $channel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              _BridgeBadge(hasPayload: hasPayload),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 128, maxHeight: 260),
            decoration: BoxDecoration(
              color: theme.brightness == Brightness.dark
                  ? const Color(0xFF111827)
                  : const Color(0xFFF5F8FC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Scrollbar(
              thumbVisibility: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SelectableText(
                    payloadText,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12.5,
                      height: 1.45,
                      color: hasPayload
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.hub_outlined,
                size: 15,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  module.topic ?? 'No topic configured',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (receivedAt != null) ...[
                const SizedBox(width: 10),
                Text(
                  receivedAt,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _formatPayload(Map<String, dynamic> payload) {
    if (payload.isEmpty) {
      return 'Waiting for bridge payload...';
    }

    final rawText = payload['__rawText'];
    if (rawText != null) {
      return rawText.toString();
    }

    final scalarValue = payload['__value'];
    if (payload.length <= 2 && scalarValue != null) {
      return scalarValue.toString();
    }

    final displayPayload = Map<String, dynamic>.of(payload)
      ..remove('__receivedAt');

    try {
      return const JsonEncoder.withIndent('  ').convert(displayPayload);
    } catch (_) {
      return displayPayload.toString();
    }
  }

  String? _formatReceivedAt(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return null;
    return DateFormat('h:mm:ss a').format(parsed.toLocal());
  }
}

class _BridgeBadge extends StatelessWidget {
  final bool hasPayload;

  const _BridgeBadge({required this.hasPayload});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final successColor =
        theme.extension<AppThemeExtension>()?.success ?? colorScheme.primary;
    final color = hasPayload ? successColor : colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            hasPayload ? 'Live' : 'Idle',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
