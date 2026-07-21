part of 'auth_bloc.dart';

@immutable
sealed class AuthState {}

final class AuthInitial extends AuthState {
  /// Non-null when ending the session needs a user-visible warning.
  /// Null for a clean user-initiated logout.
  final String? sessionEndReason;
  AuthInitial({this.sessionEndReason});
}

/// A terminal session transition is in progress.
///
/// Consumers must immediately discard account-scoped state and stop using
/// authenticated transports rather than waiting for credential deletion.
final class AuthSessionEnding extends AuthState {}

final class AuthLoading extends AuthState {}

final class AuthSuccess extends AuthState {
  final User user;

  AuthSuccess(this.user);
}

final class AuthFailure extends AuthState {
  final String message;

  AuthFailure(this.message);
}

final class AuthSuccessNeedsVerification extends AuthState {
  final User user;
  AuthSuccessNeedsVerification(this.user);
}

final class AuthForgotPasswordSuccess extends AuthState {}

final class AuthPasswordResetSuccess extends AuthState {}

// في auth_state.dart
final class AuthEmailNotVerified extends AuthState {
  AuthEmailNotVerified({required this.email});
  final String email;
}
