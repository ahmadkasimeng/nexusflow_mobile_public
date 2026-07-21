import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/config/app_environment.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';

void main() {
  test(
    'explicit plaintext MQTT mode accepts local hosts and rejects public ones',
    () {
      expect(
        AppEnvironment.allowInsecureLocalMode,
        isTrue,
        reason: 'Run this test with ALLOW_INSECURE_LOCAL_MODE=true.',
      );

      final localService = MqttService(
        host: '192.168.1.10',
        port: 1883,
        isSecureConnection: false,
      );
      addTearDown(localService.dispose);

      expect(
        () => MqttService(
          host: 'mqtt.example.test',
          port: 1883,
          isSecureConnection: false,
        ),
        throwsFormatException,
      );
    },
    skip: !AppEnvironment.allowInsecureLocalMode,
  );
}
