import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_gateway.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';

class _MockMqttService extends Mock implements MqttService {}

class _MockMqttConnectionManager extends Mock
    implements MqttConnectionManager {}

MqttReceivedMessage<MqttMessage> _message(String topic, String text) {
  final payload = MqttClientPayloadBuilder()..addString(text);
  final publish = MqttPublishMessage()..publishData(payload.payload!);
  return MqttReceivedMessage<MqttMessage>(topic, publish);
}

void main() {
  test(
    'logout prevents account A topics and streams crossing into B',
    () async {
      const topicA = 'accounts/a/devices';
      const topicB = 'accounts/b/devices';
      final service = _MockMqttService();
      final manager = _MockMqttConnectionManager();
      final lifecycle = StreamController<MqttLifecycleEvent>.broadcast(
        sync: true,
      );
      final invalidations = StreamController<void>.broadcast(sync: true);
      final messages =
          StreamController<MqttReceivedMessage<MqttMessage>>.broadcast(
            sync: true,
          );
      var connectionGeneration = 1;

      when(() => manager.lifecycleStream).thenAnswer((_) => lifecycle.stream);
      when(
        () => manager.sessionInvalidationStream,
      ).thenAnswer((_) => invalidations.stream);
      when(
        () => manager.ensureConnected(),
      ).thenAnswer((_) async => MqttConnectResult.success);
      when(() => manager.pauseReasons).thenReturn(<MqttPauseReason>{});
      when(() => service.isConnected).thenReturn(true);
      when(
        () => service.connectionGeneration,
      ).thenAnswer((_) => connectionGeneration);
      when(() => service.messageStream).thenAnswer((_) => messages.stream);
      when(() => service.subscribe(any())).thenReturn(null);

      final gateway = MqttGatewayImpl(
        mqttService: service,
        connectionManager: manager,
      );
      final accountAValues = <String>[];
      final accountADone = Completer<void>();
      gateway
          .subscribeText(topicA)
          .listen(accountAValues.add, onDone: accountADone.complete);
      await Future<void>.delayed(Duration.zero);
      verify(() => service.subscribe(topicA)).called(1);

      invalidations.add(null);
      connectionGeneration++;
      lifecycle.add(MqttLifecycleEvent.connected);
      verifyNever(() => service.subscribe(topicA));

      messages.add(_message(topicA, 'stale A payload'));
      await accountADone.future;
      expect(accountAValues, isEmpty);

      final accountBValues = <String>[];
      final accountBSubscription = gateway
          .subscribeText(topicB)
          .listen(accountBValues.add);
      addTearDown(accountBSubscription.cancel);
      await Future<void>.delayed(Duration.zero);
      verify(() => service.subscribe(topicB)).called(1);

      connectionGeneration++;
      lifecycle.add(MqttLifecycleEvent.connected);
      verify(() => service.subscribe(topicB)).called(1);
      messages.add(_message(topicA, 'another A payload'));
      messages.add(_message(topicB, 'B payload'));
      await Future<void>.delayed(Duration.zero);
      expect(accountBValues, ['B payload']);

      await messages.close();
      await lifecycle.close();
      await invalidations.close();
    },
  );
}
