import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/network/session_origin.dart';

/// Decides whether an API request may receive the persisted bearer token.
abstract final class AuthRequestPolicy {
  static const Set<String> _unauthenticatedPaths = {
    '/auth/csrf-token',
    '/auth/login',
    '/auth/register',
    '/auth/refresh',
    '/auth/forgot-password',
    '/auth/reset-password',
    '/verification/generate',
    '/verification/verify',
  };

  static bool isUnauthenticated(RequestOptions request) =>
      _unauthenticatedPaths.contains(normalizedPath(request));

  static bool shouldAttachBearer(
    RequestOptions request, {
    required String boundOrigin,
  }) {
    if (isUnauthenticated(request)) return false;

    try {
      return SessionOrigin.isSame(boundOrigin, request.uri.toString());
    } on FormatException {
      // A bearer token must never be sent when the target origin is ambiguous.
      return false;
    }
  }

  static String normalizedPath(RequestOptions request) {
    var rawPath = Uri.tryParse(request.path)?.path ?? request.path;
    if (!rawPath.startsWith('/')) rawPath = '/$rawPath';
    if (rawPath.length > 1 && rawPath.endsWith('/')) {
      return rawPath.substring(0, rawPath.length - 1);
    }
    return rawPath;
  }
}
