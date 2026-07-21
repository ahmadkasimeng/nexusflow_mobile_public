import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/domain/usecases/forget_password.dart';
import 'package:nexusflow_mobile/core/domain/usecases/generate_otp.dart';
import 'package:nexusflow_mobile/core/domain/usecases/verify_otp.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/di/auth_settings_session_sync.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/features/settings/presentation/cubit/settings/settings_cubit.dart';

class _MockGenerateOtp extends Mock implements GenerateOtp {}

class _MockVerifyOtp extends Mock implements VerifyOtp {}

class _MockForgotPassword extends Mock implements ForgotPassword {}

void main() {
  const userA = User(
    id: 'user-a',
    email: 'a@example.test',
    name: 'User A',
    isEmailVerified: false,
    roles: ['owner'],
  );
  const userB = User(
    id: 'user-b',
    email: 'b@example.test',
    name: 'User B',
    isEmailVerified: false,
    roles: ['member'],
  );

  late _MockGenerateOtp generateOtp;
  late _MockVerifyOtp verifyOtp;
  late _MockForgotPassword forgotPassword;
  late SettingsCubit cubit;

  setUpAll(() {
    registerFallbackValue(GenerateOtpParams(email: 'fallback@example.test'));
    registerFallbackValue(
      VerifyOtpParams(email: 'fallback@example.test', otp: '000000'),
    );
    registerFallbackValue(ForgotPasswordParams(email: 'fallback@example.test'));
  });

  setUp(() {
    generateOtp = _MockGenerateOtp();
    verifyOtp = _MockVerifyOtp();
    forgotPassword = _MockForgotPassword();
    cubit = SettingsCubit(
      generateOtp: generateOtp,
      verifyOtp: verifyOtp,
      forgotPassword: forgotPassword,
    );
    addTearDown(cubit.close);
  });

  test('login A, logout, then signup B never exposes account A', () async {
    syncSettingsSessionFromAuthState(cubit, AuthSuccess(userA));
    expect(cubit.email, userA.email);
    expect(cubit.hasAdminAccess, isTrue);

    syncSettingsSessionFromAuthState(cubit, AuthSessionEnding());
    expect(cubit.state, isA<SettingsInitial>());
    expect(cubit.email, isNull);
    expect(cubit.username, isNull);
    expect(cubit.roles, isEmpty);

    syncSettingsSessionFromAuthState(cubit, AuthInitial());
    syncSettingsSessionFromAuthState(
      cubit,
      AuthSuccessNeedsVerification(userB),
    );
    await cubit.loadCurrentUser();

    final state = cubit.state as SettingsLoaded;
    expect(state.email, userB.email);
    expect(state.username, userB.name);
    expect(state.roles, userB.roles);
    expect(state.email, isNot(userA.email));
    expect(cubit.hasAdminAccess, isFalse);
  });

  test('soft-logout AuthInitial clears all cached account data', () {
    syncSettingsSessionFromAuthState(cubit, AuthSuccess(userA));

    syncSettingsSessionFromAuthState(cubit, AuthSessionEnding());
    syncSettingsSessionFromAuthState(
      cubit,
      AuthInitial(sessionEndReason: 'Session expired'),
    );

    expect(cubit.state, isA<SettingsInitial>());
    expect(cubit.email, isNull);
    expect(cubit.username, isNull);
    expect(cubit.isEmailVerified, isFalse);
    expect(cubit.roles, isEmpty);
    expect(cubit.hasAdminAccess, isFalse);
  });

  test(
    'account actions use B after A is cleared and cannot verify A',
    () async {
      when(() => generateOtp(any())).thenAnswer((_) async => const Right(null));
      when(
        () => forgotPassword(any()),
      ).thenAnswer((_) async => const Right(null));

      syncSettingsSessionFromAuthState(cubit, AuthSuccess(userA));
      await cubit.generateOtpForCurrentUser();
      expect(cubit.state, isA<SettingsGenerateOtpSuccess>());

      syncSettingsSessionFromAuthState(cubit, AuthInitial());
      await cubit.generateOtpForResetPassword();
      verifyNever(() => forgotPassword(any()));

      syncSettingsSessionFromAuthState(cubit, AuthSuccess(userB));

      await cubit.verifyOtp(otp: '123456');
      verifyNever(() => verifyOtp(any()));
      expect(cubit.state, isA<SettingsFailure>());
      expect(cubit.email, userB.email);

      await cubit.generateOtpForResetPassword();
      final resetParams =
          verify(() => forgotPassword(captureAny())).captured.single
              as ForgotPasswordParams;
      expect(resetParams.email, userB.email);
    },
  );

  test('late OTP response from A cannot replace B settings state', () async {
    final response = Completer<Either<Failure, void>>();
    when(() => generateOtp(any())).thenAnswer((_) => response.future);

    syncSettingsSessionFromAuthState(cubit, AuthSuccess(userA));
    final request = cubit.generateOtpForCurrentUser();
    syncSettingsSessionFromAuthState(cubit, AuthInitial());
    syncSettingsSessionFromAuthState(cubit, AuthSuccess(userB));

    response.complete(const Right(null));
    await request;

    final state = cubit.state as SettingsLoaded;
    expect(state.email, userB.email);
    expect(cubit.email, userB.email);
  });

  test('isolated signup verification uses only its bound email', () async {
    when(() => verifyOtp(any())).thenAnswer((_) async => const Right(null));
    cubit.beginEmailVerification(userB.email);

    await cubit.verifyOtp(otp: '123456');

    final params =
        verify(() => verifyOtp(captureAny())).captured.single
            as VerifyOtpParams;
    expect(params.email, userB.email);
    expect(params.otp, '123456');
    expect(cubit.state, isA<SettingsVerifyOtpSuccess>());
  });
}
