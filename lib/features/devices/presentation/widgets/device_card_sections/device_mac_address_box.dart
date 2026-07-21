import 'package:flutter/material.dart';

class DeviceMacAddressBox extends StatelessWidget {
  final String macAddress;
  final bool showFullMacAddress;
  final VoidCallback onToggleVisibility;

  const DeviceMacAddressBox({
    super.key,
    required this.macAddress,
    required this.showFullMacAddress,
    required this.onToggleVisibility,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.tag_rounded, size: 17, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MAC address',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  showFullMacAddress ? macAddress : _maskMac(macAddress),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: showFullMacAddress
                ? 'Hide MAC address'
                : 'Show MAC address',
            icon: Icon(
              showFullMacAddress ? Icons.visibility : Icons.visibility_off,
              size: 18,
              color: colorScheme.primary,
            ),
            onPressed: onToggleVisibility,
          ),
        ],
      ),
    );
  }

  String _maskMac(String mac) {
    final parts = mac.split(':');
    return parts.length > 3
        ? '${parts[0]}:${parts[1]}:${parts[2]}:••:••:••'
        : mac;
  }
}
