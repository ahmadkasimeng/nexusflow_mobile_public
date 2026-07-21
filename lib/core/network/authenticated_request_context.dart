import 'package:dio/dio.dart';

/// Private request metadata key used to bind a request to its dispatch session.
///
/// The stored value is a non-secret, in-memory lease. It must never contain an
/// access token or another credential.
const authenticatedSessionStampKey =
    'nexusflow.internal.authenticated_session_stamp';

/// Whether [options] carries credentials managed by the authenticated client.
bool carriesAuthenticatedSession(RequestOptions options) {
  if (options.extra.containsKey(authenticatedSessionStampKey)) return true;

  final authorization = options.headers['Authorization'];
  return authorization is String && authorization.startsWith('Bearer ');
}
