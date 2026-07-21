import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/push_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/push_device_registration_cancellation.dart';
import 'package:nexusflow_mobile/core/notifications/domain/usecases/register_push_device.dart';
import 'package:nexusflow_mobile/core/notifications/presentation/widgets/push_device_registration_listener.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class _MockRegisterPushDevice extends Mock implements RegisterPushDevice {}

class _MockPushNotificationService extends Mock
    implements PushNotificationService {}

class _MockAuthBloc extends Mock implements AuthBloc {}

void main() {
  late _MockRegisterPushDevice registerPushDevice;
  late _MockPushNotificationService pushNotificationService;
  late _MockAuthBloc authBloc;
  late StreamController<AuthState> authStates;
  late AuthState currentAuthState;

  setUpAll(() {
    registerFallbackValue(
      RegisterPushDeviceParams(
        cancellation: PushDeviceRegistrationCancellation(),
      ),
    );
  });

  setUp(() async {
    await serviceLocator.reset();
    registerPushDevice = _MockRegisterPushDevice();
    pushNotificationService = _MockPushNotificationService();
    authBloc = _MockAuthBloc();
    authStates = StreamController<AuthState>.broadcast();
    currentAuthState = AuthInitial();

    serviceLocator
      ..registerSingleton<RegisterPushDevice>(registerPushDevice)
      ..registerSingleton<PushNotificationService>(pushNotificationService);
    when(
      () => pushNotificationService.tokenRefreshes,
    ).thenAnswer((_) => const Stream<String>.empty());
    when(() => authBloc.stream).thenAnswer((_) => authStates.stream);
    when(() => authBloc.state).thenAnswer((_) => currentAuthState);
  });

  tearDown(() async {
    await authStates.close();
    await serviceLocator.reset();
  });

  testWidgets('logout cancels A and B registration drains after A settles', (
    tester,
  ) async {
    final userAResult = Completer<Either<Failure, void>>();
    final cancellations = <PushDeviceRegistrationCancellation>[];
    var invocationCount = 0;
    when(() => registerPushDevice(any())).thenAnswer((invocation) {
      final params =
          invocation.positionalArguments.single as RegisterPushDeviceParams;
      cancellations.add(params.cancellation);
      invocationCount++;
      if (invocationCount == 1) return userAResult.future;
      return Future.value(const Right<Failure, void>(null));
    });

    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: const MaterialApp(
          home: Scaffold(
            body: PushDeviceRegistrationListener(child: SizedBox.shrink()),
          ),
        ),
      ),
    );

    currentAuthState = AuthSuccess(_user('user-a'));
    authStates.add(currentAuthState);
    await tester.pump();
    expect(invocationCount, 1);
    expect(cancellations.single.isCancelled, isFalse);

    currentAuthState = AuthSessionEnding();
    authStates.add(currentAuthState);
    await tester.pump();
    expect(cancellations.single.isCancelled, isTrue);

    currentAuthState = AuthSuccess(_user('user-b'));
    authStates.add(currentAuthState);
    await tester.pump();
    expect(invocationCount, 1, reason: 'B waits only for A to settle');

    userAResult.complete(Left(Failure('cancelled')));
    await tester.pumpAndSettle();

    expect(invocationCount, 2);
    expect(cancellations, hasLength(2));
    expect(cancellations.last.isCancelled, isFalse);
  });
}

User _user(String id) =>
    User(id: id, email: '$id@example.test', name: id, isEmailVerified: true);
