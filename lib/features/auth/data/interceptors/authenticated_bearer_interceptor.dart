import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/network/auth_request_policy.dart';
import 'package:nexusflow_mobile/core/network/authenticated_request_context.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_local_data_source.dart';

/// Attaches a bearer token together with the session lease that authorized it.
///
/// A retried request keeps its original lease. It can therefore receive a
/// refreshed token from the same session, but can never be silently rebound to
/// a user who logged in after the original request was dispatched.
final class AuthenticatedBearerInterceptor extends Interceptor {
  AuthenticatedBearerInterceptor({required AuthLocalDataSource localDataSource})
    : _localDataSource = localDataSource;

  final AuthLocalDataSource _localDataSource;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final existingStamp = options.extra[authenticatedSessionStampKey];
    if (existingStamp != null) {
      if (existingStamp is! SessionWriteLease ||
          !_localDataSource.isSessionWriteLeaseCurrent(existingStamp)) {
        return handler.reject(_sessionChanged(options), true);
      }
      return _attachForLease(options, handler, existingStamp);
    }

    SessionWriteLease stamp;
    try {
      stamp = _localDataSource.createSessionWriteLease();
    } on StateError {
      return handler.next(options);
    }
    if (!AuthRequestPolicy.shouldAttachBearer(
      options,
      boundOrigin: stamp.origin,
    )) {
      return handler.next(options);
    }
    return _attachForLease(options, handler, stamp);
  }

  Future<void> _attachForLease(
    RequestOptions options,
    RequestInterceptorHandler handler,
    SessionWriteLease stamp,
  ) async {
    final token = await _localDataSource.getAccessTokenForOrigin(
      options.uri.toString(),
    );
    if (!_localDataSource.isSessionWriteLeaseCurrent(stamp)) {
      return handler.reject(_sessionChanged(options), true);
    }

    if (token == null || token.isEmpty) {
      // A request with an existing stamp is a retry. Sending it without the
      // original session credential would turn a protected mutation into an
      // unauthenticated request with ambiguous server semantics.
      if (options.extra.containsKey(authenticatedSessionStampKey)) {
        return handler.reject(_sessionChanged(options), true);
      }
      return handler.next(options);
    }

    options.headers['Authorization'] = 'Bearer $token';
    options.extra[authenticatedSessionStampKey] = stamp;
    handler.next(options);
  }

  DioException _sessionChanged(RequestOptions options) => DioException(
    requestOptions: options,
    type: DioExceptionType.cancel,
    error: StateError('Authenticated session changed before request dispatch.'),
  );
}
