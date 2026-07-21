import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/entities/mqtt_credentials.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';

class MockMqttConnectionManager extends Mock implements MqttConnectionManager {}

void main() {
  late MockMqttConnectionManager mockConnectionManager;
  late MqttConnectionBloc bloc;

  const testCredentials = MqttCredentials(
    username: 'testUser',
    password: 'testPass',
    clientId: 'testClient',
  );

  setUp(() {
    mockConnectionManager = MockMqttConnectionManager();

    when(
      () => mockConnectionManager.lifecycleStream,
    ).thenAnswer((_) => const Stream<MqttLifecycleEvent>.empty());
    when(
      () => mockConnectionManager.pauseReasonsStream,
    ).thenAnswer((_) => const Stream<Set<MqttPauseReason>>.empty());
    when(
      () => mockConnectionManager.healthStream,
    ).thenAnswer((_) => const Stream<MqttConnectionHealth>.empty());
    when(
      () => mockConnectionManager.pauseReasons,
    ).thenReturn(<MqttPauseReason>{});
    when(() => mockConnectionManager.isReconnectPaused).thenReturn(false);
    when(() => mockConnectionManager.isConnected).thenReturn(false);
    when(
      () => mockConnectionManager.shouldMaintainConnection,
    ).thenReturn(false);
    when(() => mockConnectionManager.connectionContextGeneration).thenReturn(0);
    when(() => mockConnectionManager.disconnect()).thenReturn(null);

    bloc = MqttConnectionBloc(connectionManager: mockConnectionManager);
  });

  tearDown(() async {
    await bloc.close();
  });

  test('initial state is MqttDisconnected', () {
    expect(bloc.state, isA<MqttDisconnected>());
  });

  group('MqttConnect', () {
    blocTest<MqttConnectionBloc, MqttConnectionState>(
      'emits [MqttConnecting, MqttConnected] when connection succeeds',
      build: () {
        when(
          () => mockConnectionManager.connectWithCredentials(testCredentials),
        ).thenAnswer((_) async => MqttConnectResult.success);
        return bloc;
      },
      act: (bloc) => bloc.add(MqttConnect(credentials: testCredentials)),
      expect: () => [isA<MqttConnecting>(), isA<MqttConnected>()],
      verify: (_) {
        verify(
          () => mockConnectionManager.connectWithCredentials(testCredentials),
        ).called(1);
      },
    );

    blocTest<MqttConnectionBloc, MqttConnectionState>(
      'emits [MqttConnecting, MqttConnectionError] on generic failure',
      build: () {
        when(
          () => mockConnectionManager.connectWithCredentials(testCredentials),
        ).thenAnswer((_) async => MqttConnectResult.failed);
        return bloc;
      },
      act: (bloc) => bloc.add(MqttConnect(credentials: testCredentials)),
      expect: () => [
        isA<MqttConnecting>(),
        isA<MqttConnectionError>().having(
          (state) => state.message,
          'message',
          'Failed to connect to MQTT broker',
        ),
      ],
    );

    blocTest<MqttConnectionBloc, MqttConnectionState>(
      'emits MqttPaused when manager reports paused',
      build: () {
        when(
          () => mockConnectionManager.pauseReasons,
        ).thenReturn({MqttPauseReason.manual});
        when(
          () => mockConnectionManager.connectWithCredentials(testCredentials),
        ).thenAnswer((_) async => MqttConnectResult.paused);
        return bloc;
      },
      act: (bloc) => bloc.add(MqttConnect(credentials: testCredentials)),
      expect: () => [
        isA<MqttConnecting>(),
        isA<MqttPaused>().having(
          (state) => state.reasons,
          'reasons',
          contains(MqttPauseReason.manual),
        ),
      ],
    );
  });

  group('MqttDisconnectRequested', () {
    blocTest<MqttConnectionBloc, MqttConnectionState>(
      'emits MqttDisconnected and calls disconnect on manager',
      build: () => bloc,
      act: (bloc) => bloc.add(MqttDisconnectRequested()),
      expect: () => [isA<MqttDisconnected>()],
      verify: (_) {
        verify(() => mockConnectionManager.disconnect()).called(1);
      },
    );

    test('late connect success cannot replace a later disconnect', () async {
      final connectStarted = Completer<void>();
      final connectResult = Completer<MqttConnectResult>();
      final disconnectCalled = Completer<void>();
      when(
        () => mockConnectionManager.connectWithCredentials(testCredentials),
      ).thenAnswer((_) {
        connectStarted.complete();
        return connectResult.future;
      });
      when(() => mockConnectionManager.disconnect()).thenAnswer((_) {
        disconnectCalled.complete();
      });
      final emitted = <MqttConnectionState>[];
      final subscription = bloc.stream.listen(emitted.add);
      addTearDown(subscription.cancel);

      bloc.add(MqttConnect(credentials: testCredentials));
      await connectStarted.future;
      bloc.add(MqttDisconnectRequested());
      await disconnectCalled.future;
      connectResult.complete(MqttConnectResult.success);
      await Future<void>.delayed(Duration.zero);

      expect(emitted, [isA<MqttConnecting>(), isA<MqttDisconnected>()]);
      expect(bloc.state, isA<MqttDisconnected>());
    });
  });

  test('account B connect supersedes a late account A result', () async {
    const credentialsA = MqttCredentials(
      username: 'account-a',
      password: 'password-a',
    );
    const credentialsB = MqttCredentials(
      username: 'account-b',
      password: 'password-b',
    );
    final aStarted = Completer<void>();
    final aResult = Completer<MqttConnectResult>();
    final bStarted = Completer<void>();
    final bResult = Completer<MqttConnectResult>();
    when(
      () => mockConnectionManager.connectWithCredentials(credentialsA),
    ).thenAnswer((_) {
      aStarted.complete();
      return aResult.future;
    });
    when(
      () => mockConnectionManager.connectWithCredentials(credentialsB),
    ).thenAnswer((_) {
      bStarted.complete();
      return bResult.future;
    });

    final emitted = <MqttConnectionState>[];
    final subscription = bloc.stream.listen(emitted.add);
    addTearDown(subscription.cancel);

    bloc.add(MqttConnect(credentials: credentialsA));
    await aStarted.future;
    bloc.add(MqttConnect(credentials: credentialsB));
    await bStarted.future;
    bResult.complete(MqttConnectResult.success);
    await Future<void>.delayed(Duration.zero);
    aResult.complete(MqttConnectResult.success);
    await Future<void>.delayed(Duration.zero);

    expect(emitted.whereType<MqttConnected>(), hasLength(1));
    expect(bloc.state, isA<MqttConnected>());
  });
}
