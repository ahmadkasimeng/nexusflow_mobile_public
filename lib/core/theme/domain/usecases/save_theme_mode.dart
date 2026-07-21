import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/theme/domain/repositories/theme_preferences_repository.dart';

class SaveThemeMode {
  const SaveThemeMode(this._repository);

  final ThemePreferencesRepository _repository;

  Future<void> call(ThemeMode mode) => _repository.saveThemeMode(mode);
}
