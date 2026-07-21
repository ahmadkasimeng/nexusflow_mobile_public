import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';

/// Keeps the global flow catalog inside the current authentication scope.
void syncFlowsSessionFromAuthState(FlowsCubit flowsCubit, AuthState authState) {
  switch (authState) {
    case AuthSuccess(:final user):
      flowsCubit.activateUser(user.id);
    case AuthSuccessNeedsVerification(:final user):
      flowsCubit.activateUser(user.id);
    case AuthSessionEnding():
      flowsCubit.clearSession();
    case AuthInitial():
      flowsCubit.clearSession();
    default:
      break;
  }
}
