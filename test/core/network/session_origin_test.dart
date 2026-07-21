import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/network/session_origin.dart';

void main() {
  group('SessionOrigin', () {
    test('normalizes host casing and explicit default ports', () {
      expect(
        SessionOrigin.isSame(
          'https://API.EXAMPLE.TEST:443/v1',
          'https://api.example.test/elsewhere?query=ignored',
        ),
        isTrue,
      );
      expect(
        SessionOrigin.isSame(
          'http://api.example.test:80',
          'http://API.EXAMPLE.TEST',
        ),
        isTrue,
      );
    });

    test('treats scheme and effective-port changes as different origins', () {
      expect(
        SessionOrigin.isSame(
          'https://api.example.test',
          'http://api.example.test',
        ),
        isFalse,
      );
      expect(
        SessionOrigin.isSame(
          'https://api.example.test',
          'https://api.example.test:8443',
        ),
        isFalse,
      );
    });

    test('rejects relative and non-HTTP origins', () {
      expect(() => SessionOrigin.canonicalize('/api'), throwsFormatException);
      expect(
        () => SessionOrigin.canonicalize('file://api.example.test'),
        throwsFormatException,
      );
    });
  });
}
