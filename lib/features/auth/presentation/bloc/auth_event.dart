part of 'auth_bloc.dart';

@immutable
sealed class AuthEvent {}

final class AuthSignUp extends AuthEvent {
  final String email;
  final String password;
  final String name;

  AuthSignUp({required this.email, required this.password, required this.name});
}

final class AuthLogin extends AuthEvent {
  final String email;
  final String password;

  AuthLogin({required this.email, required this.password});
}

final class AuthLoginAbortRequested extends AuthEvent {}

final class AuthCheckStatus extends AuthEvent {}

final class AuthLogout extends AuthEvent {}

final class AuthSessionInvalidated extends AuthEvent {
  /// Human-readable explanation shown to the user on the login screen.
  final String? reason;
  AuthSessionInvalidated({this.reason});
}

class ResetPasswordRequested extends AuthEvent {
  final String email;
  final String otp;
  final String newPassword;

  ResetPasswordRequested({
    required this.email,
    required this.otp,
    required this.newPassword,
  });
}

class ForgotPasswordRequested extends AuthEvent {
  final String email;
  ForgotPasswordRequested({required this.email});
}
