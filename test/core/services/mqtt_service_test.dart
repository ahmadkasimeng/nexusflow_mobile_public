import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';

void main() {
  group('MqttService transport policy', () {
    test('accepts a secure broker configuration', () {
      final service = MqttService(host: 'mqtt.example.test');
      addTearDown(service.dispose);

      expect(service.isConnected, isFalse);
    });

    test('rejects plaintext MQTT by default', () {
      expect(
        () => MqttService(
          host: '192.168.1.10',
          port: 1883,
          isSecureConnection: false,
        ),
        throwsStateError,
      );
    });

    test('rejects malformed broker endpoints', () {
      expect(
        () => MqttService(host: 'mqtt://mqtt.example.test'),
        throwsArgumentError,
      );
      expect(
        () => MqttService(host: 'mqtt.example.test', port: 70000),
        throwsRangeError,
      );
    });

    test(
      'clearCredentials prevents reconnect until credentials are replaced',
      () async {
        final service = MqttService(host: 'mqtt.example.test');
        addTearDown(service.dispose);
        service.updateCredentials(
          username: 'account-a',
          password: 'account-a-password',
          clientId: 'account-a-client',
        );

        service.clearCredentials();

        expect(await service.connect(), MqttConnectResult.failed);
      },
    );
  });
}
