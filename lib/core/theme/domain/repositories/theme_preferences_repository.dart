import 'package:flutter/material.dart';

abstract interface class ThemePreferencesRepository {
  ThemeMode getThemeMode();
  Future<void> saveThemeMode(ThemeMode mode);
}
