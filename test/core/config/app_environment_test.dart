import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/config/app_environment.dart';

void main() {
  group('AppEnvironment.validateBackendUrl', () {
    test('accepts and normalizes an HTTPS origin', () {
      expect(
        AppEnvironment.validateBackendUrl(' https://api.example.test/ '),
        'https://api.example.test',
      );
    });

    test('rejects HTTP by default', () {
      expect(
        () => AppEnvironment.validateBackendUrl('http://192.168.1.10:3000'),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('must use HTTPS'),
          ),
        ),
      );
    });

    test('allows explicitly enabled HTTP only for local hosts', () {
      expect(
        AppEnvironment.validateBackendUrl(
          'http://192.168.1.10:3000/',
          allowInsecureHttp: true,
          requireLocalHost: true,
        ),
        'http://192.168.1.10:3000',
      );
      expect(
        () => AppEnvironment.validateBackendUrl(
          'http://api.example.test',
          allowInsecureHttp: true,
          requireLocalHost: true,
        ),
        throwsFormatException,
      );
    });

    test(
      'accepts private IPv6 literals but not prefix-lookalike hostnames',
      () {
        for (final value in [
          'http://[::1]:3000',
          'http://[fc00::1]:3000',
          'http://[fd12:3456::1]:3000',
          'http://[fe80::1]:3000',
        ]) {
          expect(
            AppEnvironment.validateBackendUrl(
              value,
              allowInsecureHttp: true,
              requireLocalHost: true,
            ),
            value,
            reason: value,
          );
        }

        for (final value in [
          'http://fdomain.example:3000',
          'http://fca.example:3000',
          'http://[2001:db8::1]:3000',
        ]) {
          expect(
            () => AppEnvironment.validateBackendUrl(
              value,
              allowInsecureHttp: true,
              requireLocalHost: true,
            ),
            throwsFormatException,
            reason: value,
          );
        }
      },
    );

    test('rejects credentials, paths, queries, and fragments', () {
      for (final value in [
        'https://user:pass@api.example.test',
        'https://api.example.test/v1',
        'https://api.example.test?debug=true',
        'https://api.example.test#fragment',
      ]) {
        expect(
          () => AppEnvironment.validateBackendUrl(value),
          throwsFormatException,
          reason: value,
        );
      }
    });

    test('rejects an invalid port', () {
      expect(
        () => AppEnvironment.validateBackendUrl('https://api.example.test:0'),
        throwsFormatException,
      );
    });
  });
}
