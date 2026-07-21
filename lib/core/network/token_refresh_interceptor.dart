import 'dart:async';

import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/network/authenticated_request_context.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_local_data_source.dart';

const _tokenRefreshRetryKey =
    'nexusflow.internal.token_refresh_retry_attempted';

/// Refreshes a session once for concurrent 401 responses without allowing a
/// request to cross an account/session boundary.
final class TokenRefreshInterceptor extends Interceptor {
  TokenRefreshInterceptor({
    required Dio dio,
    required AuthLocalDataSource localDataSource,
    required AuthRepository Function() authRepository,
    required void Function(String reason) onSessionInvalidated,
  }) : _dio = dio,
       _localDataSource = localDataSource,
       _authRepository = authRepository,
       _onSessionInvalidated = onSessionInvalidated;

  final Dio _dio;
  final AuthLocalDataSource _localDataSource;
  final AuthRepository Function() _authRepository;
  final void Function(String reason) _onSessionInvalidated;

  bool _isRefreshing = false;
  Completer<bool>? _refreshCompleter;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    if (statusCode != 401 || !_isRefreshableUnauthorized(err.requestOptions)) {
      return handler.next(err);
    }

    final stamp = _stampFor(err.requestOptions);
    if (stamp == null || !_isCurrent(stamp)) {
      return handler.next(err);
    }

    if (_isRefreshing) {
      AppLogger.d('Token refresh already in progress. Parking request.');
      final refreshSucceeded = await _refreshCompleter!.future;
      if (!refreshSucceeded || !_isCurrent(stamp)) {
        return handler.next(err);
      }
      return _retryOrContinue(err, handler, stamp);
    }

    _isRefreshing = true;
    _refreshCompleter = Completer<bool>();
    AppLogger.i('First refreshable 401 received. Starting token refresh.');

    var refreshSucceeded = false;
    String? invalidationReason;
    try {
      if (_isCurrent(stamp)) {
        final newToken = await _authRepository().refreshAccessToken();
        if (_isCurrent(stamp)) {
          if (newToken == null || newToken.isEmpty) {
            invalidationReason =
                'Your session has expired. Please log in again.';
          } else {
            refreshSucceeded = true;
          }
        }
      }
    } on ServerException catch (error) {
      if (_isCurrent(stamp)) {
        invalidationReason = error.statusCode == 429
            ? 'Too many requests — please wait a moment, then log in again.'
            : 'Your session has expired. Please log in again.';
      }
      AppLogger.e('Token refresh was rejected by the server.');
    } catch (_) {
      if (_isCurrent(stamp)) {
        invalidationReason =
            'Could not renew your session. Please log in again.';
      }
      AppLogger.e('Token refresh failed unexpectedly.');
    }

    _finishRefresh(refreshSucceeded);

    // A stale A refresh must not invalidate a newer B session.
    if (invalidationReason != null && _isCurrent(stamp)) {
      _onSessionInvalidated(invalidationReason);
    }
    if (!refreshSucceeded || !_isCurrent(stamp)) {
      return handler.next(err);
    }

    AppLogger.i('Token refresh succeeded. Resuming matching requests.');
    return _retryOrContinue(err, handler, stamp);
  }

  void _finishRefresh(bool succeeded) {
    final completer = _refreshCompleter;
    _refreshCompleter = null;
    _isRefreshing = false;
    if (completer != null && !completer.isCompleted) {
      completer.complete(succeeded);
    }
  }

  Future<void> _retryOrContinue(
    DioException originalError,
    ErrorInterceptorHandler handler,
    SessionWriteLease stamp,
  ) async {
    try {
      final response = await _retry(originalError.requestOptions, stamp);
      handler.resolve(response);
    } catch (_) {
      handler.next(originalError);
    }
  }

  Future<Response<dynamic>> _retry(
    RequestOptions original,
    SessionWriteLease stamp,
  ) {
    if (!_isCurrent(stamp)) {
      return Future<Response<dynamic>>.error(
        StateError('Authenticated session changed before retry.'),
      );
    }

    final headers = Map<String, dynamic>.from(original.headers)
      ..remove('Authorization');
    final retryRequest = original.copyWith(
      headers: headers,
      extra: {
        ...original.extra,
        authenticatedSessionStampKey: stamp,
        _tokenRefreshRetryKey: true,
      },
    );

    if (!_isCurrent(stamp)) {
      return Future<Response<dynamic>>.error(
        StateError('Authenticated session changed before retry.'),
      );
    }
    return _dio.fetch<dynamic>(retryRequest);
  }

  SessionWriteLease? _stampFor(RequestOptions request) {
    final stamp = request.extra[authenticatedSessionStampKey];
    return stamp is SessionWriteLease ? stamp : null;
  }

  bool _isCurrent(SessionWriteLease stamp) =>
      _localDataSource.isSessionWriteLeaseCurrent(stamp);

  bool _isRefreshableUnauthorized(RequestOptions request) {
    if (request.extra[_tokenRefreshRetryKey] == true ||
        _isAuthEndpoint(request)) {
      return false;
    }
    final authorization = request.headers['Authorization'];
    return authorization is String && authorization.startsWith('Bearer ');
  }

  bool _isAuthEndpoint(RequestOptions request) {
    const authPaths = {
      '/auth/csrf-token',
      '/auth/login',
      '/auth/register',
      '/auth/refresh',
      '/auth/forgot-password',
      '/auth/reset-password',
      '/auth/logout',
    };
    return authPaths.contains(_normalizedPath(request));
  }

  String _normalizedPath(RequestOptions request) {
    final parsed = Uri.tryParse(request.path);
    if (parsed != null && parsed.hasScheme) return parsed.path;
    return request.path.split('?').first;
  }
}
