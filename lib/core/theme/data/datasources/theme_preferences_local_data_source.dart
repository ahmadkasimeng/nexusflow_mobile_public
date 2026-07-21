import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemePreferencesStorageKeys {
  const ThemePreferencesStorageKeys._();

  static const String themeMode = 'theme_mode';
}

abstract interface class ThemePreferencesLocalDataSource {
  ThemeMode getThemeMode();
  Future<void> saveThemeMode(ThemeMode mode);
}

class ThemePreferencesLocalDataSourceImpl
    implements ThemePreferencesLocalDataSource {
  ThemePreferencesLocalDataSourceImpl(this._preferences);

  final SharedPreferences _preferences;

  @override
  ThemeMode getThemeMode() {
    final raw = _preferences.getString(ThemePreferencesStorageKeys.themeMode);
    return switch (raw) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.system,
    };
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) {
    final value = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };
    return _preferences.setString(ThemePreferencesStorageKeys.themeMode, value);
  }
}
