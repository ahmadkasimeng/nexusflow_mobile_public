import 'package:flutter/material.dart';

import 'app_color.dart';

@immutable
class AppThemeExtension extends ThemeExtension<AppThemeExtension> {
  const AppThemeExtension({
    required this.brandGradient,
    required this.onBrandGradient,
    required this.success,
    required this.warning,
  });

  final List<Color> brandGradient;
  final Color onBrandGradient;
  final Color success;
  final Color warning;

  static const dark = AppThemeExtension(
    brandGradient: AppPallete.gradient,
    onBrandGradient: AppPallete.white,
    success: AppPallete.green,
    warning: AppPallete.orange,
  );

  static const light = AppThemeExtension(
    brandGradient: AppPallete.gradient,
    onBrandGradient: AppPallete.white,
    success: AppPallete.green,
    warning: AppPallete.orange,
  );

  @override
  AppThemeExtension copyWith({
    List<Color>? brandGradient,
    Color? onBrandGradient,
    Color? success,
    Color? warning,
  }) {
    return AppThemeExtension(
      brandGradient: brandGradient ?? this.brandGradient,
      onBrandGradient: onBrandGradient ?? this.onBrandGradient,
      success: success ?? this.success,
      warning: warning ?? this.warning,
    );
  }

  @override
  AppThemeExtension lerp(ThemeExtension<AppThemeExtension>? other, double t) {
    if (other is! AppThemeExtension) return this;

    return AppThemeExtension(
      brandGradient: t < 0.5 ? brandGradient : other.brandGradient,
      onBrandGradient:
          Color.lerp(onBrandGradient, other.onBrandGradient, t) ??
          onBrandGradient,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
    );
  }
}
