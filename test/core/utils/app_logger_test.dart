import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

void main() {
  group('AppLogger.sanitize', () {
    test('redacts credentials and personal identifiers', () {
      const secrets = <String>[
        'person@example.com',
        'correct horse battery staple',
        '654321',
        'firebase-registration-token',
        'device-identifier',
        'broker-user',
      ];
      final sanitized = AppLogger.sanitize(
        'email=person@example.com, '
        'password: correct horse battery staple, '
        'otp: 654321, '
        'fcmToken: firebase-registration-token, '
        'deviceId=device-identifier, '
        'mqttUsername: broker-user',
      );

      for (final secret in secrets) {
        expect(sanitized, isNot(contains(secret)));
      }
      expect(sanitized, contains(AppLogger.redactedValue));
    });

    test('redacts bearer tokens, JWTs, and free-form email addresses', () {
      final jwt = <String>[
        'eyJhbGciOiJIUzI1NiJ9',
        'eyJzdWIiOiJwcml2YXRlLXVzZXIifQ',
        'signaturevalue',
      ].join('.');
      final sanitized = AppLogger.sanitize(
        'Request by person@example.com used Authorization: Bearer $jwt',
      );

      expect(sanitized, isNot(contains('person@example.com')));
      expect(sanitized, isNot(contains(jwt)));
      expect(sanitized, contains(AppLogger.redactedValue));
    });
  });
}
