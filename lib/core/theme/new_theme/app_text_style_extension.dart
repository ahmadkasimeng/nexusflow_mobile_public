import 'package:flutter/material.dart';

import 'app_text_theme.dart';

@immutable
class AppTextStyleExtension extends ThemeExtension<AppTextStyleExtension> {
  const AppTextStyleExtension({
    required this.brandButtonLabel,
    required this.compactMetadata,
    required this.controlValue,
  });

  final TextStyle brandButtonLabel;
  final TextStyle compactMetadata;
  final TextStyle controlValue;

  static final base = AppTextStyleExtension(
    brandButtonLabel: AppTextTheme.textTheme.titleMedium!.copyWith(
      fontSize: 20,
      fontWeight: FontWeight.bold,
    ),
    compactMetadata: AppTextTheme.textTheme.bodySmall!.copyWith(fontSize: 10),
    controlValue: AppTextTheme.textTheme.titleLarge!.copyWith(fontSize: 24),
  );

  @override
  AppTextStyleExtension copyWith({
    TextStyle? brandButtonLabel,
    TextStyle? compactMetadata,
    TextStyle? controlValue,
  }) {
    return AppTextStyleExtension(
      brandButtonLabel: brandButtonLabel ?? this.brandButtonLabel,
      compactMetadata: compactMetadata ?? this.compactMetadata,
      controlValue: controlValue ?? this.controlValue,
    );
  }

  @override
  AppTextStyleExtension lerp(
    ThemeExtension<AppTextStyleExtension>? other,
    double t,
  ) {
    if (other is! AppTextStyleExtension) return this;

    return AppTextStyleExtension(
      brandButtonLabel:
          TextStyle.lerp(brandButtonLabel, other.brandButtonLabel, t) ??
          brandButtonLabel,
      compactMetadata:
          TextStyle.lerp(compactMetadata, other.compactMetadata, t) ??
          compactMetadata,
      controlValue:
          TextStyle.lerp(controlValue, other.controlValue, t) ?? controlValue,
    );
  }
}
