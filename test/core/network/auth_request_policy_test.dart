import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/network/auth_request_policy.dart';

void main() {
  group('AuthRequestPolicy', () {
    test('does not attach bearer tokens to public auth endpoints', () {
      const publicPaths = <String>[
        '/auth/login',
        '/auth/register',
        '/auth/refresh',
        '/auth/forgot-password',
        '/auth/reset-password',
        '/auth/csrf-token',
        '/verification/generate',
        '/verification/verify',
      ];

      for (final path in publicPaths) {
        final request = RequestOptions(
          baseUrl: 'https://api.example.test',
          path: '$path/?source=test',
        );
        expect(
          AuthRequestPolicy.shouldAttachBearer(
            request,
            boundOrigin: 'https://api.example.test',
          ),
          isFalse,
          reason: path,
        );
      }

      final pathWithoutLeadingSlash = RequestOptions(
        baseUrl: 'https://api.example.test',
        path: 'auth/login',
      );
      expect(
        AuthRequestPolicy.shouldAttachBearer(
          pathWithoutLeadingSlash,
          boundOrigin: 'https://api.example.test',
        ),
        isFalse,
      );
    });

    test('attaches bearer tokens to authenticated same-origin endpoints', () {
      final request = RequestOptions(
        baseUrl: 'https://api.example.test',
        path: '/users/profile',
      );

      expect(
        AuthRequestPolicy.shouldAttachBearer(
          request,
          boundOrigin: 'https://api.example.test:443',
        ),
        isTrue,
      );
    });

    test('does not attach bearer tokens to an absolute foreign URL', () {
      final request = RequestOptions(
        baseUrl: 'https://api.example.test',
        path: 'https://uploads.example.test/file',
      );

      expect(
        AuthRequestPolicy.shouldAttachBearer(
          request,
          boundOrigin: 'https://api.example.test',
        ),
        isFalse,
      );
    });

    test('does not trust a foreign base URL with a relative path', () {
      final request = RequestOptions(
        baseUrl: 'https://attacker.example.test',
        path: '/users/profile',
      );

      expect(
        AuthRequestPolicy.shouldAttachBearer(
          request,
          boundOrigin: 'https://api.example.test',
        ),
        isFalse,
      );
    });
  });
}
