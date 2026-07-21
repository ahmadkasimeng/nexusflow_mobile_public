import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/domain/entities/mqtt_credentials.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/reset_password.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/user_login.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/user_sign_up.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/device_registration_code.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/usecases/provision_device.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/usecases/register_device_manually.dart';

void main() {
  test('User.toString omits identity and MQTT secrets', () {
    const secrets = <String>[
      'private-user-id',
      'person@example.com',
      'Private Person',
      'mqtt-user',
      'mqtt-password',
      'mqtt-client-id',
    ];
    const user = User(
      id: 'private-user-id',
      email: 'person@example.com',
      name: 'Private Person',
      isEmailVerified: true,
      mqttUsername: 'mqtt-user',
      mqttPassword: 'mqtt-password',
      mqttClientId: 'mqtt-client-id',
      roles: ['owner'],
    );

    _expectSecretsOmitted(user.toString(), secrets);
    expect(user.toString(), contains('hasMqttCredentials: true'));
  });

  test('MqttCredentials.toString omits credential values', () {
    const credentials = MqttCredentials(
      username: 'mqtt-user',
      password: 'mqtt-password',
      clientId: 'mqtt-client-id',
    );

    _expectSecretsOmitted(credentials.toString(), const [
      'mqtt-user',
      'mqtt-password',
      'mqtt-client-id',
    ]);
  });

  test('auth use-case parameters omit all submitted values', () {
    const login = UserLoginUseCaseParams(
      email: 'login@example.com',
      password: 'login-password',
    );
    const signUp = UserSignUpUseCaseParams(
      name: 'Sign Up Person',
      email: 'signup@example.com',
      password: 'signup-password',
    );
    const reset = ResetPasswordUseCaseParams(
      email: 'reset@example.com',
      otp: '123456',
      newPassword: 'reset-password',
    );

    _expectSecretsOmitted(login.toString(), const [
      'login@example.com',
      'login-password',
    ]);
    _expectSecretsOmitted(signUp.toString(), const [
      'Sign Up Person',
      'signup@example.com',
      'signup-password',
    ]);
    _expectSecretsOmitted(reset.toString(), const [
      'reset@example.com',
      '123456',
      'reset-password',
    ]);
  });

  test('provisioning objects omit submitted credentials and identifiers', () {
    const provision = ProvisionDeviceParams(
      ssid: 'private-home-network',
      password: 'private-wifi-password',
      code: 'registration-code-123',
      espName: 'private-device-name',
      backendUrl: 'https://private-backend.example',
      mqttServer: 'private-mqtt.example',
      mqttPort: 8883,
      mqttUseTls: true,
    );
    const manual = RegisterDeviceManuallyParams(
      macAddress: 'AA:BB:CC:DD:EE:FF',
      mqttPass: 'private-mqtt-password',
      name: 'private-device-name',
    );
    final code = DeviceRegistrationCode(
      code: 'registration-code-123',
      expiresAt: DateTime.utc(2026),
      expiresInMinutes: 10,
    );

    _expectSecretsOmitted(provision.toString(), const [
      'private-home-network',
      'private-wifi-password',
      'registration-code-123',
      'private-device-name',
      'private-backend.example',
      'private-mqtt.example',
    ]);
    _expectSecretsOmitted(manual.toString(), const [
      'AA:BB:CC:DD:EE:FF',
      'private-mqtt-password',
      'private-device-name',
    ]);
    _expectSecretsOmitted(code.toString(), const ['registration-code-123']);
  });
}

void _expectSecretsOmitted(String output, List<String> secrets) {
  for (final secret in secrets) {
    expect(output, isNot(contains(secret)));
  }
}
