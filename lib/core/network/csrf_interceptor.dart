import 'dart:async';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:nexusflow_mobile/core/network/authenticated_request_context.dart';
import 'package:nexusflow_mobile/core/network/session_origin.dart';

const csrfHeaderName = 'x-csrf-token';
const _cookieHeaderName = 'Cookie';
const _csrfCookieName = 'XSRF-TOKEN';
const _csrfEndpoint = '/auth/csrf-token';
const _csrfRetryKey = 'csrf_retry_attempted';
const _skipCsrfKey = 'skip_csrf';

const _unsafeMethods = <String>{'POST', 'PUT', 'PATCH', 'DELETE'};

class CsrfTokenManager {
  CsrfTokenManager({
    required Dio sourceDio,
    required CookieJar cookieJar,
    Dio? bootstrapDio,
  }) : _sourceDio = sourceDio,
       _cookieJar = cookieJar,
       _bootstrapDio = bootstrapDio ?? Dio() {
    if (bootstrapDio == null) {
      _bootstrapDio.interceptors.add(CookieManager(cookieJar));
    }
  }

  final Dio _sourceDio;
  final CookieJar _cookieJar;
  final Dio _bootstrapDio;

  String? _token;
  String? _origin;
  Future<String>? _inFlight;
  CancelToken? _inFlightCancelToken;
  int _epoch = 0;

  Future<String> ensureToken({bool forceRefresh = false}) {
    final origin = _currentOrigin();
    if (_origin != origin) {
      _cancelInFlight('CSRF origin changed');
      _epoch++;
      _origin = origin;
      _token = null;
    }

    if (forceRefresh) _token = null;
    if (_token case final token?) return Future.value(token);
    if (_inFlight case final inFlight?) return inFlight;

    final requestEpoch = _epoch;
    final cancelToken = CancelToken();
    final future = _fetchToken(
      requestEpoch: requestEpoch,
      cancelToken: cancelToken,
    );
    _inFlight = future;
    _inFlightCancelToken = cancelToken;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) {
        _inFlight = null;
        _inFlightCancelToken = null;
      }
    });
  }

  void invalidate() {
    _epoch++;
    _token = null;
    _cancelInFlight('CSRF session invalidated');
  }

  void _cancelInFlight(String reason) {
    final cancelToken = _inFlightCancelToken;
    _inFlight = null;
    _inFlightCancelToken = null;
    if (cancelToken != null && !cancelToken.isCancelled) {
      cancelToken.cancel(reason);
    }
  }

  String _currentOrigin() {
    final uri = Uri.parse(_sourceDio.options.baseUrl);
    if (!uri.hasScheme || uri.host.isEmpty) {
      throw StateError('Dio baseUrl must be an absolute URL for CSRF setup');
    }
    return uri.origin;
  }

  Uri _uriForPath(String path) {
    final parsed = Uri.parse(path);
    if (parsed.hasScheme && parsed.host.isNotEmpty) return parsed;
    return Uri.parse(_sourceDio.options.baseUrl).resolve(path);
  }

  Future<String?> _loadCookieValue(String name, {String path = '/'}) async {
    final cookies = await _cookieJar.loadForRequest(_uriForPath(path));
    for (final cookie in cookies.reversed) {
      if (cookie.name == name && cookie.value.isNotEmpty) {
        return cookie.value;
      }
    }
    return null;
  }

  Future<String> cookieHeaderFor(String path) async {
    final cookies = await _cookieJar.loadForRequest(_uriForPath(path));
    return cookies
        .where((cookie) => cookie.value.isNotEmpty)
        .map((cookie) => '${cookie.name}=${cookie.value}')
        .join('; ');
  }

  Future<String> _fetchToken({
    required int requestEpoch,
    required CancelToken cancelToken,
  }) async {
    _bootstrapDio.options
      ..baseUrl = _sourceDio.options.baseUrl
      ..connectTimeout = _sourceDio.options.connectTimeout
      ..sendTimeout = _sourceDio.options.sendTimeout
      ..receiveTimeout = _sourceDio.options.receiveTimeout;

    await _bootstrapDio.get<dynamic>(
      _csrfEndpoint,
      options: Options(extra: const {_skipCsrfKey: true}),
      cancelToken: cancelToken,
    );

    _ensureEpochCurrent(requestEpoch, cancelToken);

    final token = await _loadCookieValue(_csrfCookieName, path: _csrfEndpoint);
    _ensureEpochCurrent(requestEpoch, cancelToken);
    if (token == null || token.isEmpty) {
      throw DioException(
        requestOptions: RequestOptions(
          baseUrl: _bootstrapDio.options.baseUrl,
          path: _csrfEndpoint,
        ),
        error: 'CSRF bootstrap did not store XSRF-TOKEN cookie',
      );
    }

    _token = token;
    return token;
  }

  void _ensureEpochCurrent(int requestEpoch, CancelToken cancelToken) {
    if (requestEpoch == _epoch && !cancelToken.isCancelled) return;
    throw DioException(
      requestOptions: RequestOptions(
        baseUrl: _bootstrapDio.options.baseUrl,
        path: _csrfEndpoint,
      ),
      type: DioExceptionType.cancel,
      error: StateError('CSRF session changed while bootstrapping.'),
    );
  }
}

class CsrfInterceptor extends Interceptor {
  CsrfInterceptor({
    required Dio dio,
    required CsrfTokenManager manager,
    bool Function(Object stamp)? isSessionStampCurrent,
  }) : _dio = dio,
       _manager = manager,
       _isSessionStampCurrent = isSessionStampCurrent;

  final Dio _dio;
  final CsrfTokenManager _manager;
  final bool Function(Object stamp)? _isSessionStampCurrent;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_requiresCsrf(options)) return handler.next(options);
    if (!_hasCurrentAuthenticatedSession(options)) {
      return handler.reject(_sessionChanged(options), true);
    }

    try {
      options.headers[csrfHeaderName] = await _manager.ensureToken();
      if (!_hasCurrentAuthenticatedSession(options)) {
        return handler.reject(_sessionChanged(options), true);
      }
      handler.next(options);
    } catch (error, stackTrace) {
      handler.reject(
        DioException(
          requestOptions: options,
          error: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final path = response.requestOptions.path;
    if (path.endsWith('/auth/logout') ||
        path.endsWith('/auth/reset-password')) {
      _manager.invalidate();
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    if (!_isCsrfFailure(err) ||
        !_requiresCsrf(request) ||
        request.extra[_csrfRetryKey] == true) {
      return handler.next(err);
    }
    if (!_hasCurrentAuthenticatedSession(request)) {
      return handler.next(err);
    }

    try {
      final token = await _manager.ensureToken(forceRefresh: true);
      if (!_hasCurrentAuthenticatedSession(request)) {
        return handler.next(err);
      }
      final cookieHeader = await _manager.cookieHeaderFor(request.path);
      if (!_hasCurrentAuthenticatedSession(request)) {
        return handler.next(err);
      }
      final retryRequest = request.copyWith(
        headers: {
          ...request.headers,
          if (cookieHeader.isNotEmpty) _cookieHeaderName: cookieHeader,
          csrfHeaderName: token,
        },
        extra: {...request.extra, _csrfRetryKey: true},
      );
      handler.resolve(await _dio.fetch<dynamic>(retryRequest));
    } catch (_) {
      handler.next(err);
    }
  }

  bool _requiresCsrf(RequestOptions options) {
    return options.extra[_skipCsrfKey] != true &&
        _isSameApiOrigin(options) &&
        _unsafeMethods.contains(options.method.toUpperCase());
  }

  bool _hasCurrentAuthenticatedSession(RequestOptions request) {
    if (!carriesAuthenticatedSession(request)) return true;
    final stamp = request.extra[authenticatedSessionStampKey];
    return stamp != null && _isSessionStampCurrent?.call(stamp) == true;
  }

  DioException _sessionChanged(RequestOptions request) => DioException(
    requestOptions: request,
    type: DioExceptionType.cancel,
    error: StateError('Authenticated session changed during CSRF handling.'),
  );

  bool _isSameApiOrigin(RequestOptions options) {
    try {
      return SessionOrigin.isSame(_dio.options.baseUrl, options.uri.toString());
    } on FormatException {
      return false;
    }
  }

  bool _isCsrfFailure(DioException error) {
    if (error.response?.statusCode != 403) return false;
    final data = error.response?.data;
    if (data is! Map) return false;
    final message = data['message'];
    if (message is String) {
      return message == 'Invalid or missing CSRF token';
    }
    return message is List && message.contains('Invalid or missing CSRF token');
  }
}
