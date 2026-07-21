import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/theme/domain/usecases/get_theme_mode.dart';
import 'package:nexusflow_mobile/core/theme/domain/usecases/save_theme_mode.dart';

enum ThemeType { dark, white, system }

final themeNotifier = ThemeNotifier();

class ThemeNotifier extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.system;
  SaveThemeMode? _saveThemeMode;

  ThemeMode get mode => _mode;

  Future<void> initialize({
    required GetThemeMode getThemeMode,
    required SaveThemeMode saveThemeMode,
  }) async {
    _saveThemeMode = saveThemeMode;
    _mode = getThemeMode();
  }

  void setMode(ThemeMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    final saveThemeMode = _saveThemeMode;
    if (saveThemeMode != null) {
      unawaited(saveThemeMode(mode));
    }
    notifyListeners();
  }

  void setThemeMode(ThemeType themeType) {
    setMode(switch (themeType) {
      ThemeType.dark => ThemeMode.dark,
      ThemeType.white => ThemeMode.light,
      ThemeType.system => ThemeMode.system,
    });
  }

  void toggleTheme() {
    if (_mode == ThemeMode.dark) {
      _mode = ThemeMode.light;
    } else {
      _mode = ThemeMode.dark;
    }
    notifyListeners();
  }
}
