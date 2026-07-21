import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/brand_mark.dart';

class BrandLoadingIndicator extends StatelessWidget {
  const BrandLoadingIndicator({
    required this.statusMessage,
    super.key,
    this.action,
    this.brand = const BrandMark(),
    this.indicator = const CircularProgressIndicator(),
  });

  final String statusMessage;
  final Widget? action;
  final Widget brand;
  final Widget indicator;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        brand,
        const SizedBox(height: 20),
        indicator,
        const SizedBox(height: 20),
        Text(
          statusMessage,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        if (action != null) ...[const SizedBox(height: 12), action!],
      ],
    );
  }
}
