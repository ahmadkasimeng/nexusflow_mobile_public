import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/entities/mqtt_credentials.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/domain/usecases/current_user.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';

class _MockMqttService extends Mock implements MqttService {}

class _MockCurrentUserUseCase extends Mock implements CurrentUserUseCase {}

void main() {
  const credentialsA = MqttCredentials(
    username: 'account-a',
    password: 'password-a',
    clientId: 'client-a',
  );
  const credentialsB = MqttCredentials(
    username: 'account-b',
    password: 'password-b',
    clientId: 'client-b',
  );

  late _MockMqttService mqttService;
  late _MockCurrentUserUseCase currentUser;
  late MqttConnectionManager manager;

  setUpAll(() {
    registerFallbackValue(NoParams());
  });

  setUp(() {
    mqttService = _MockMqttService();
    currentUser = _MockCurrentUserUseCase();
    when(
      () => mqttService.lifecycleStream,
    ).thenAnswer((_) => const Stream<MqttLifecycleEvent>.empty());
    when(() => mqttService.isConnected).thenReturn(false);
    when(() => mqttService.cancelPendingConnect()).thenReturn(null);
    when(() => mqttService.disconnect()).thenReturn(null);
    when(
      () => mqttService.updateCredentials(
        username: any(named: 'username'),
        password: any(named: 'password'),
        clientId: any(named: 'clientId'),
      ),
    ).thenReturn(null);

    manager = MqttConnectionManager(
      mqttService: mqttService,
      currentUserUseCase: currentUser,
    );
    addTearDown(manager.dispose);
  });

  test('disconnect invalidates a pending transport connect result', () async {
    final connectStarted = Completer<void>();
    final connectResult = Completer<MqttConnectResult>();
    when(() => mqttService.connect()).thenAnswer((_) {
      connectStarted.complete();
      return connectResult.future;
    });

    final connecting = manager.connectWithCredentials(credentialsA);
    await connectStarted.future;
    manager.disconnect();
    connectResult.complete(MqttConnectResult.success);

    expect(await connecting, MqttConnectResult.failed);
    expect(manager.shouldMaintainConnection, isFalse);
    expect(manager.health.status, MqttHealthStatus.disconnected);
  });

  test('disconnect invalidates credentials fetched after rejection', () async {
    final fetchStarted = Completer<void>();
    final fetchedUser = Completer<Either<Failure, User>>();
    when(
      () => mqttService.connect(),
    ).thenAnswer((_) async => MqttConnectResult.badCredentials);
    when(() => currentUser(any())).thenAnswer((_) {
      fetchStarted.complete();
      return fetchedUser.future;
    });

    final connecting = manager.connectWithCredentials(credentialsA);
    await fetchStarted.future;
    manager.disconnect();
    fetchedUser.complete(
      const Right(
        User(
          id: 'account-a',
          email: 'a@example.test',
          name: 'Account A',
          isEmailVerified: true,
          mqttUsername: 'late-account-a',
          mqttPassword: 'late-password-a',
        ),
      ),
    );

    expect(await connecting, MqttConnectResult.failed);
    verify(() => mqttService.connect()).called(1);
    verify(
      () => mqttService.updateCredentials(
        username: credentialsA.username,
        password: credentialsA.password,
        clientId: credentialsA.clientId,
      ),
    ).called(1);
    verifyNever(
      () => mqttService.updateCredentials(
        username: 'late-account-a',
        password: 'late-password-a',
        clientId: any(named: 'clientId'),
      ),
    );
  });

  test('account B waits out and supersedes account A connect work', () async {
    final aStarted = Completer<void>();
    final aResult = Completer<MqttConnectResult>();
    final bStarted = Completer<void>();
    final bResult = Completer<MqttConnectResult>();
    var connectCount = 0;
    when(() => mqttService.connect()).thenAnswer((_) {
      connectCount++;
      if (connectCount == 1) {
        aStarted.complete();
        return aResult.future;
      }
      bStarted.complete();
      return bResult.future;
    });

    final accountAConnect = manager.connectWithCredentials(credentialsA);
    await aStarted.future;
    final accountBConnect = manager.connectWithCredentials(credentialsB);
    expect(connectCount, 1);

    aResult.complete(MqttConnectResult.success);
    await bStarted.future;
    bResult.complete(MqttConnectResult.success);

    expect(await accountAConnect, MqttConnectResult.failed);
    expect(await accountBConnect, MqttConnectResult.success);
    verify(
      () => mqttService.updateCredentials(
        username: credentialsB.username,
        password: credentialsB.password,
        clientId: credentialsB.clientId,
      ),
    ).called(1);
  });
}
