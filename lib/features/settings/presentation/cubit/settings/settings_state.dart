part of 'settings_cubit.dart';

sealed class SettingsState {}

final class SettingsInitial extends SettingsState {}

final class SettingsLoading extends SettingsState {}

final class SettingsLoaded extends SettingsState {
  final String email;
  final String username;
  final bool isEmailVerified;
  final List<String> roles;

  SettingsLoaded({
    required this.email,
    required this.username,
    required this.isEmailVerified,
    required this.roles,
  });
}

final class SettingsGenerateOtpSuccess extends SettingsState {
  final String email;

  SettingsGenerateOtpSuccess(this.email);
}

final class SettingsVerifyOtpSuccess extends SettingsState {}

final class SettingsFailure extends SettingsState {
  final String message;

  SettingsFailure(this.message);
}

final class SettingsResetPasswordLoading extends SettingsState {}

final class SettingsResetPasswordOtpSuccess extends SettingsState {
  final String email;

  SettingsResetPasswordOtpSuccess(this.email);
}
