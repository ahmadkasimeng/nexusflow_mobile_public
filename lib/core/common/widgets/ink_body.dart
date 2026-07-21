import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_text_style_extension.dart';

class InkBody extends StatelessWidget {
  final String? text;
  final Widget? child;
  const InkBody({super.key, this.text, this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appText = theme.extension<AppTextStyleExtension>();
    final colorScheme = theme.colorScheme;

    return Ink(
      decoration: BoxDecoration(
        color: colorScheme.primary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Container(
        alignment: Alignment.center,
        height: 50,
        child:
            child ??
            Text(
              text ?? Constants.textNotSet,
              style: (appText?.brandButtonLabel ?? theme.textTheme.titleMedium)
                  ?.copyWith(color: colorScheme.onPrimary),
            ),
      ),
    );
  }
}
