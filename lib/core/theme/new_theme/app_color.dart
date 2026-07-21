import 'package:flutter/material.dart';

abstract class AppPallete {
  static const Color transparent = Color(0x00000000);
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color white10 = Color(0x1AFFFFFF);
  static const Color white12 = Color(0x1FFFFFFF);
  static const Color white54 = Color(0x8AFFFFFF);
  static const Color white70 = Color(0xB3FFFFFF);
  static const Color black26 = Color(0x42000000);
  static const Color black87 = Color(0xDD000000);
  static const Color black40 = Color(0x40000000);

  static const Color brandTeal = Color(0xFF1B9BA7);
  static const Color brandCyan = Color(0xFF12A7E2);
  static const Color brandTealBright = Color(0xFF2FCCDA);
  static const Color brandCyanBright = Color(0xFF3EB9EA);

  static const Color blue = brandTeal;
  static const Color cyan = brandCyan;
  static const Color blueAccent = brandCyanBright;
  static const Color cyanBright = brandTealBright;
  static const Color cyanGlow = brandCyanBright;

  static const Color darkGrey = Color(0xFF121212);
  static const Color grey = Color(0xFF1E1E1E);
  static const Color lightGrey = Color(0xFFE0E0E0);
  static const Color mutedGrey = Color(0xFF9E9E9E);
  static const Color grey900 = Color(0xFF212121);
  static const Color grey700 = Color(0xFF616161);
  static const Color grey600 = Color(0xFF757575);
  static const Color grey400 = Color(0xFFBDBDBD);
  static const Color grey300 = Color(0xFFE0E0E0);
  static const Color grey100 = Color(0xFFF5F7FA);
  static const Color grey150 = Color(0xFFF0F3F7);
  static const Color grey200 = Color(0xFFE8EDF3);
  static const Color slate950 = Color(0xFF0F1115);
  static const Color slate900 = Color(0xFF141922);
  static const Color slate800 = Color(0xFF1A1F26);
  static const Color slate700 = Color(0xFF232932);
  static const Color slate600 = Color(0xFF2C3645);
  static const Color slate500 = Color(0xFF2E3643);
  static const Color graphite = Color(0xFF2C2C2C);

  static const Color red = Color(0xFFF44336);
  static const Color redAccent = Color(0xFFFF5252);
  static const Color redBright = Color(0xFFEF4444);
  static const Color coral = Color(0xFFFF6B6B);
  static const Color green = Color(0xFF4CAF50);
  static const Color orange = Color(0xFFFF9800);
  static const Color orangeAccent = Color(0xFFFFA726);

  static const List<Color> gradient = [brandTeal, brandTeal];
}
