import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';

enum SnackBarLevel { info, warning, error }

class CoreSnackBar {
  static void show(
    BuildContext context, {
    required String message,
    SnackBarLevel level = SnackBarLevel.info,
  }) {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();

    // Clear any existing SnackBars to prevent cascading/stacking
    scaffoldMessenger.hideCurrentSnackBar();

    Color backgroundColor;
    Color textColor = Colors.white;
    IconData icon;

    switch (level) {
      case SnackBarLevel.info:
        backgroundColor = colorScheme.primary;
        textColor = colorScheme.onPrimary;
        icon = Icons.info_outline;
        break;
      case SnackBarLevel.warning:
        backgroundColor = appColors?.warning ?? colorScheme.tertiary;
        textColor = colorScheme.onTertiary;
        icon = Icons.warning_amber_rounded;
        break;
      case SnackBarLevel.error:
        backgroundColor = colorScheme.error;
        textColor = colorScheme.onError;
        icon = Icons.error_outline;
        break;
    }

    scaffoldMessenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: textColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: textColor, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
