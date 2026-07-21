import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/domain/usecases/current_user.dart';
import 'package:nexusflow_mobile/core/domain/usecases/forget_password.dart';
import 'package:nexusflow_mobile/core/domain/usecases/user_logout.dart';
import 'package:nexusflow_mobile/core/domain/usecases/user_soft_logout.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/reset_password.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/user_login.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/user_sign_up.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';

class _MockUserSignUpUseCase extends Mock implements UserSignUpUseCase {}

class _MockUserLoginUseCase extends Mock implements UserLoginUseCase {}

class _MockCurrentUserUseCase extends Mock implements CurrentUserUseCase {}

class _MockUserLogoutUseCase extends Mock implements UserLogoutUseCase {}

class _MockUserSoftLogoutUseCase extends Mock
    implements UserSoftLogoutUseCase {}

class _MockResetPasswordUseCase extends Mock implements ResetPasswordUseCase {}

class _MockForgotPassword extends Mock implements ForgotPassword {}

void main() {
  const user = User(
    id: 'user-id',
    email: 'user@example.test',
    name: 'Test User',
    isEmailVerified: true,
  );

  late _MockUserSignUpUseCase userSignUp;
  late _MockUserLoginUseCase userLogin;
  late _MockCurrentUserUseCase currentUser;
  late _MockUserLogoutUseCase userLogout;
  late _MockUserSoftLogoutUseCase userSoftLogout;
  late _MockResetPasswordUseCase resetPassword;
  late _MockForgotPassword forgotPassword;

  AuthBloc buildBloc({Duration authCheckTimeout = const Duration(seconds: 8)}) {
    return AuthBloc(
      userSignUp: userSignUp,
      userLogin: userLogin,
      currentUser: currentUser,
      userLogout: userLogout,
      userSoftLogout: userSoftLogout,
      resetpassword: resetPassword,
      forgotPassword: forgotPassword,
      authCheckTimeout: authCheckTimeout,
    );
  }

  setUpAll(() {
    registerFallbackValue(NoParams());
    registerFallbackValue(
      const UserLoginUseCaseParams(
        email: 'fallback@example.test',
        password: 'fallback',
      ),
    );
    registerFallbackValue(
      const UserSignUpUseCaseParams(
        email: 'fallback@example.test',
        password: 'fallback',
        name: 'Fallback',
      ),
    );
  });

  setUp(() {
    userSignUp = _MockUserSignUpUseCase();
    userLogin = _MockUserLoginUseCase();
    currentUser = _MockCurrentUserUseCase();
    userLogout = _MockUserLogoutUseCase();
    userSoftLogout = _MockUserSoftLogoutUseCase();
    resetPassword = _MockResetPasswordUseCase();
    forgotPassword = _MockForgotPassword();
  });

  blocTest<AuthBloc, AuthState>(
    'successful logout enters a fail-closed state before clearing',
    build: () {
      when(() => userLogout(any())).thenAnswer((_) async => const Right(null));
      return buildBloc();
    },
    seed: () => AuthSuccess(user),
    act: (bloc) => bloc.add(AuthLogout()),
    expect: () => [
      isA<AuthSessionEnding>(),
      isA<AuthInitial>().having(
        (state) => state.sessionEndReason,
        'sessionEndReason',
        isNull,
      ),
    ],
    verify: (_) => verify(() => userLogout(any())).called(1),
  );

  blocTest<AuthBloc, AuthState>(
    'logout deletion failure remains signed out and exposes a warning',
    build: () {
      when(
        () => userLogout(any()),
      ).thenAnswer((_) async => Left(Failure('Local session was not cleared')));
      return buildBloc();
    },
    seed: () => AuthSuccess(user),
    act: (bloc) => bloc.add(AuthLogout()),
    expect: () => [
      isA<AuthSessionEnding>(),
      isA<AuthInitial>().having(
        (state) => state.sessionEndReason,
        'sessionEndReason',
        'Local session was not cleared',
      ),
    ],
    verify: (_) => verify(() => userLogout(any())).called(1),
  );

  blocTest<AuthBloc, AuthState>(
    'soft-logout deletion failure also remains fail closed',
    build: () {
      when(() => userSoftLogout(any())).thenAnswer(
        (_) async => Left(Failure('Expired session was not cleared')),
      );
      return buildBloc();
    },
    seed: () => AuthSuccess(user),
    act: (bloc) => bloc.add(
      AuthSessionInvalidated(reason: 'The server ended this session'),
    ),
    expect: () => [
      isA<AuthSessionEnding>(),
      isA<AuthInitial>().having(
        (state) => state.sessionEndReason,
        'sessionEndReason',
        'Expired session was not cleared',
      ),
    ],
    verify: (_) => verify(() => userSoftLogout(any())).called(1),
  );

  final pendingLogoutStarted = Completer<void>();
  final pendingLogoutResponse = Completer<Either<Failure, void>>();

  blocTest<AuthBloc, AuthState>(
    'login, signup, and auth check are ignored while logout is pending',
    build: () {
      when(() => userLogout(any())).thenAnswer((_) {
        pendingLogoutStarted.complete();
        return pendingLogoutResponse.future;
      });
      return buildBloc();
    },
    seed: () => AuthSuccess(user),
    act: (bloc) async {
      bloc.add(AuthLogout());
      await pendingLogoutStarted.future;
      bloc
        ..add(AuthLogin(email: user.email, password: 'password'))
        ..add(
          AuthSignUp(
            email: 'new@example.test',
            password: 'password',
            name: 'New User',
          ),
        )
        ..add(AuthCheckStatus());
      await Future<void>.delayed(Duration.zero);
      pendingLogoutResponse.complete(const Right(null));
    },
    expect: () => [isA<AuthSessionEnding>(), isA<AuthInitial>()],
    verify: (_) {
      verifyNever(() => userLogin(any()));
      verifyNever(() => userSignUp(any()));
      verifyNever(() => currentUser(any()));
    },
  );

  final delayedStatusStarted = Completer<void>();
  final delayedStatusResult = Completer<Either<Failure, User>>();
  blocTest<AuthBloc, AuthState>(
    'delayed status result cannot overwrite a completed logout',
    build: () {
      when(() => currentUser(any())).thenAnswer((_) {
        delayedStatusStarted.complete();
        return delayedStatusResult.future;
      });
      when(() => userLogout(any())).thenAnswer((_) async => const Right(null));
      return buildBloc();
    },
    seed: () => AuthSuccess(user),
    act: (bloc) async {
      bloc.add(AuthCheckStatus());
      await delayedStatusStarted.future;
      bloc.add(AuthLogout());
      await Future<void>.delayed(Duration.zero);
      delayedStatusResult.complete(const Right(user));
    },
    expect: () => [isA<AuthSessionEnding>(), isA<AuthInitial>()],
  );

  final delayedSignupStarted = Completer<void>();
  final delayedSignupResult = Completer<Either<Failure, User>>();
  blocTest<AuthBloc, AuthState>(
    'delayed signup result cannot overwrite a completed logout',
    build: () {
      when(() => userSignUp(any())).thenAnswer((_) {
        delayedSignupStarted.complete();
        return delayedSignupResult.future;
      });
      when(() => userLogout(any())).thenAnswer((_) async => const Right(null));
      return buildBloc();
    },
    act: (bloc) async {
      bloc.add(
        AuthSignUp(
          email: 'new@example.test',
          password: 'ValidPass9',
          name: 'New User',
        ),
      );
      await delayedSignupStarted.future;
      bloc.add(AuthLogout());
      await Future<void>.delayed(Duration.zero);
      delayedSignupResult.complete(const Right(user));
    },
    expect: () => [
      isA<AuthLoading>(),
      isA<AuthSessionEnding>(),
      isA<AuthInitial>(),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'status timeout cancels work and clears the local session',
    build: () {
      when(
        () => currentUser(any()),
      ).thenAnswer((_) => Completer<Either<Failure, User>>().future);
      when(
        () => userSoftLogout(any()),
      ).thenAnswer((_) async => const Right(null));
      return buildBloc(authCheckTimeout: const Duration(milliseconds: 10));
    },
    act: (bloc) => bloc.add(AuthCheckStatus()),
    wait: const Duration(milliseconds: 30),
    expect: () => [
      isA<AuthSessionEnding>(),
      isA<AuthInitial>().having(
        (state) => state.sessionEndReason,
        'sessionEndReason',
        contains('timed out'),
      ),
    ],
    verify: (_) {
      verify(() => currentUser.cancelActiveRequest()).called(1);
      verify(() => userSoftLogout(any())).called(1);
    },
  );

  blocTest<AuthBloc, AuthState>(
    'unexpected logout exception still retries local soft clear',
    build: () {
      when(() => userLogout(any())).thenThrow(StateError('device lookup'));
      when(
        () => userSoftLogout(any()),
      ).thenAnswer((_) async => const Right(null));
      return buildBloc();
    },
    seed: () => AuthSuccess(user),
    act: (bloc) => bloc.add(AuthLogout()),
    expect: () => [
      isA<AuthSessionEnding>(),
      isA<AuthInitial>().having(
        (state) => state.sessionEndReason,
        'sessionEndReason',
        contains('retried'),
      ),
    ],
    verify: (_) => verify(() => userSoftLogout(any())).called(1),
  );

  blocTest<AuthBloc, AuthState>(
    'login 428 is emitted only by the originating login transition',
    build: () {
      when(
        () => userLogin(any()),
      ).thenAnswer((_) async => Left(EmailNotVerifiedFailure()));
      return buildBloc();
    },
    act: (bloc) => bloc.add(
      AuthLogin(email: 'unverified@example.test', password: 'ValidPass9'),
    ),
    expect: () => [
      isA<AuthLoading>(),
      isA<AuthEmailNotVerified>().having(
        (state) => state.email,
        'email',
        'unverified@example.test',
      ),
    ],
  );
}
