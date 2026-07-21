import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/theme/data/datasources/theme_preferences_local_data_source.dart';
import 'package:nexusflow_mobile/core/theme/domain/repositories/theme_preferences_repository.dart';

class ThemePreferencesRepositoryImpl implements ThemePreferencesRepository {
  ThemePreferencesRepositoryImpl(this._localDataSource);

  final ThemePreferencesLocalDataSource _localDataSource;

  @override
  ThemeMode getThemeMode() => _localDataSource.getThemeMode();

  @override
  Future<void> saveThemeMode(ThemeMode mode) {
    return _localDataSource.saveThemeMode(mode);
  }
}
