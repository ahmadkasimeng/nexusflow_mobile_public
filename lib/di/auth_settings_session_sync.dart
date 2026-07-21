import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/features/settings/presentation/cubit/settings/settings_cubit.dart';

/// Keeps the global settings cache inside the current authentication scope.
///
/// This belongs at the application composition boundary so neither feature
/// needs to depend on the other's implementation.
void syncSettingsSessionFromAuthState(
  SettingsCubit settingsCubit,
  AuthState authState,
) {
  switch (authState) {
    case AuthSuccess(:final user):
      settingsCubit.setCurrentUser(user);
    case AuthSuccessNeedsVerification(:final user):
      settingsCubit.setCurrentUser(user);
    case AuthSessionEnding():
      settingsCubit.clearSession();
    case AuthInitial():
      settingsCubit.clearSession();
    default:
      break;
  }
}
