import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/domain/usecases/forget_password.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/domain/usecases/current_user.dart';
import 'package:nexusflow_mobile/core/domain/usecases/user_soft_logout.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/reset_password.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/user_login.dart';
import 'package:nexusflow_mobile/core/domain/usecases/user_logout.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/user_sign_up.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final UserSignUpUseCase _userSignUp;
  final UserLoginUseCase _userLogin;
  final CurrentUserUseCase _currentUser;
  final UserLogoutUseCase _userLogout;
  final UserSoftLogoutUseCase _userSoftLogout;
  final ResetPasswordUseCase _resetPasswordUseCase;
  final ForgotPassword _forgotPassword;
  final Duration _authCheckTimeout;
  int _transitionEpoch = 0;

  AuthBloc({
    required UserSignUpUseCase userSignUp,
    required UserLoginUseCase userLogin,
    required CurrentUserUseCase currentUser,
    required UserLogoutUseCase userLogout,
    required UserSoftLogoutUseCase userSoftLogout,
    required ResetPasswordUseCase resetpassword,
    required ForgotPassword forgotPassword,
    Duration authCheckTimeout = const Duration(seconds: 8),
  }) : _userSignUp = userSignUp,
       _userLogin = userLogin,
       _currentUser = currentUser,
       _userLogout = userLogout,
       _userSoftLogout = userSoftLogout,
       _resetPasswordUseCase = resetpassword,
       _forgotPassword = forgotPassword,
       _authCheckTimeout = authCheckTimeout,
       super(AuthInitial()) {
    on<AuthSignUp>(_onAuthSignUp);
    on<AuthLogin>(_onAuthLogin);
    on<AuthLoginAbortRequested>(_onAuthLoginAbortRequested);
    on<AuthCheckStatus>(_onAuthCheckStatus);
    on<AuthLogout>(_onAuthLogout);
    on<AuthSessionInvalidated>(_onAuthSessionInvalidated);
    on<ResetPasswordRequested>(_onResetPasswordUseCase);
    on<ForgotPasswordRequested>(_onForgotPassword);
  }

  void _onAuthSignUp(AuthSignUp event, Emitter<AuthState> emit) async {
    if (state is AuthSessionEnding) return;

    final transitionEpoch = ++_transitionEpoch;
    AppLogger.i('Auth sign-up requested');
    emit(AuthLoading());
    final res = await _userSignUp(
      UserSignUpUseCaseParams(
        email: event.email,
        password: event.password,
        name: event.name,
      ),
    );

    if (!_canComplete(transitionEpoch)) return;

    res.fold(
      (failure) {
        emit(AuthFailure(failure.message));
      },

      (user) {
        emit(AuthSuccessNeedsVerification(user));
      },
    );
  }

  void _onAuthLogin(AuthLogin event, Emitter<AuthState> emit) async {
    if (state is AuthSessionEnding) return;

    AppLogger.i('Auth login requested');
    final transitionEpoch = ++_transitionEpoch;
    emit(AuthLoading());
    final res = await _userLogin(
      UserLoginUseCaseParams(email: event.email, password: event.password),
    );

    if (!_canComplete(transitionEpoch)) {
      AppLogger.i('Auth login result ignored after abort');
      return;
    }

    res.fold(
      (failure) {
        AppLogger.e('Auth login failed');
        if (failure is EmailNotVerifiedFailure) {
          emit(AuthEmailNotVerified(email: event.email));
        } else {
          emit(AuthFailure(failure.message));
        }
      },
      (user) {
        AppLogger.i('Auth login succeeded');
        emit(AuthSuccess(user));
      },
    );
  }

  void _onAuthLoginAbortRequested(
    AuthLoginAbortRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state is AuthSessionEnding) return;

    final transitionEpoch = ++_transitionEpoch;
    final result = await _userLogin.cancelActiveLogin();
    if (!_canComplete(transitionEpoch)) return;
    result.fold(
      (failure) {
        AppLogger.e('Cancelled login session could not be cleared');
        emit(AuthFailure(failure.message));
      },
      (_) {
        AppLogger.i('Auth login aborted by user');
        emit(AuthInitial());
      },
    );
  }

  void _onAuthCheckStatus(
    AuthCheckStatus event,
    Emitter<AuthState> emit,
  ) async {
    if (state is AuthSessionEnding) return;

    final transitionEpoch = ++_transitionEpoch;

    // Auth is Bearer-token based: the interceptor reads the stored token.
    // A valid token → profile succeeds → AuthSuccess.
    // An invalid/missing token → server returns 401 → profile fails → AuthInitial.
    AppLogger.i('AuthCheckStatus started');
    try {
      final res = await _currentUser(NoParams()).timeout(_authCheckTimeout);

      if (!_canComplete(transitionEpoch)) return;

      res.fold(
        (failure) => emit(AuthInitial()),
        (user) => emit(AuthSuccess(user)),
      );
    } on TimeoutException {
      if (!_canComplete(transitionEpoch)) return;
      AppLogger.e('AuthCheckStatus timed out');
      _currentUser.cancelActiveRequest();
      emit(AuthSessionEnding());
      final cleanup = await _userSoftLogout(NoParams());
      if (transitionEpoch != _transitionEpoch) return;
      cleanup.fold(
        (failure) => emit(AuthInitial(sessionEndReason: failure.message)),
        (_) => emit(
          AuthInitial(
            sessionEndReason:
                'Authentication check timed out. Please log in again.',
          ),
        ),
      );
    }
  }

  void _onAuthLogout(AuthLogout event, Emitter<AuthState> emit) async {
    if (state is AuthSessionEnding) return;

    final transitionEpoch = ++_transitionEpoch;
    emit(AuthSessionEnding());
    try {
      final res = await _userLogout(NoParams());
      if (transitionEpoch != _transitionEpoch) return;
      res.fold(
        (failure) {
          AppLogger.e('Auth logout failed to clear local session');
          emit(AuthInitial(sessionEndReason: failure.message));
        },
        (_) {
          AppLogger.i('Auth logout succeeded');
          emit(AuthInitial());
        },
      );
    } catch (_) {
      await _recoverFromTerminalException(
        transitionEpoch,
        emit,
        'Logout failed unexpectedly; local session cleanup was retried.',
      );
    }
  }

  void _onAuthSessionInvalidated(
    AuthSessionInvalidated event,
    Emitter<AuthState> emit,
  ) async {
    if (state is AuthSessionEnding) return;

    final transitionEpoch = ++_transitionEpoch;
    emit(AuthSessionEnding());
    try {
      final res = await _userSoftLogout(NoParams());
      if (transitionEpoch != _transitionEpoch) return;
      res.fold(
        (failure) {
          AppLogger.e('Soft logout failed');
          emit(AuthInitial(sessionEndReason: failure.message));
        },
        (_) {
          AppLogger.i('Soft logout completed');
          emit(AuthInitial(sessionEndReason: event.reason));
        },
      );
    } catch (_) {
      await _recoverFromTerminalException(
        transitionEpoch,
        emit,
        'Session cleanup failed unexpectedly and was retried.',
      );
    }
  }

  void _onResetPasswordUseCase(
    ResetPasswordRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state is AuthSessionEnding) return;

    final transitionEpoch = ++_transitionEpoch;
    AppLogger.i('Password reset requested');
    emit(AuthLoading());

    final res = await _resetPasswordUseCase(
      ResetPasswordUseCaseParams(
        email: event.email,
        otp: event.otp,
        newPassword: event.newPassword,
      ),
    );

    if (!_canComplete(transitionEpoch)) return;

    res.fold(
      (failure) {
        AppLogger.e('Password reset failed');
        emit(AuthFailure(failure.message));
      },
      (_) {
        AppLogger.i('Password reset succeeded');
        emit(AuthPasswordResetSuccess());
      },
    );
  }

  void _onForgotPassword(
    ForgotPasswordRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state is AuthSessionEnding) return;

    final transitionEpoch = ++_transitionEpoch;
    AppLogger.i('Forgot-password request started');
    emit(AuthLoading());
    final res = await _forgotPassword(ForgotPasswordParams(email: event.email));
    if (!_canComplete(transitionEpoch)) return;
    res.fold(
      (failure) {
        AppLogger.e('Forgot-password request failed');
        emit(AuthFailure(failure.message));
      },
      (_) {
        AppLogger.i('Forgot-password request succeeded');
        emit(AuthForgotPasswordSuccess());
      },
    );
  }

  bool _canComplete(int transitionEpoch) =>
      transitionEpoch == _transitionEpoch && state is! AuthSessionEnding;

  Future<void> _recoverFromTerminalException(
    int transitionEpoch,
    Emitter<AuthState> emit,
    String warning,
  ) async {
    AppLogger.e('Terminal auth transition failed unexpectedly');
    String message = warning;
    try {
      final fallback = await _userSoftLogout(NoParams());
      fallback.fold((failure) => message = failure.message, (_) {});
    } catch (_) {
      message = 'Local session cleanup failed unexpectedly.';
    }
    if (transitionEpoch == _transitionEpoch) {
      emit(AuthInitial(sessionEndReason: message));
    }
  }
}
