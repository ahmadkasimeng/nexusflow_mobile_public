import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/theme/domain/repositories/theme_preferences_repository.dart';

class GetThemeMode {
  const GetThemeMode(this._repository);

  final ThemePreferencesRepository _repository;

  ThemeMode call() => _repository.getThemeMode();
}
