import 'package:flutter/material.dart';

class GradientText extends StatelessWidget {
  final String text;
  final double? fontSize;
  final TextStyle? style;
  const GradientText(this.text, {super.key, this.fontSize, this.style});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return FittedBox(
      child: Text(
        text,
        style:
            style ??
            TextStyle(
              fontSize: fontSize ?? theme.textTheme.displayLarge!.fontSize,
              fontWeight: FontWeight.bold,
              color: colorScheme.primary,
            ),
      ),
    );
  }
}
