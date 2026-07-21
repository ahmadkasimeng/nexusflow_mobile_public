import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:get_it/get_it.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/network/authenticated_request_context.dart';
import 'package:nexusflow_mobile/core/network/csrf_interceptor.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:nexusflow_mobile/features/auth/data/models/user_model.dart';

/// Typed return value from [AuthRemoteDataSource.login].
typedef LoginResult = ({
  String accessToken,
  Map<String, dynamic>? mqttCreds,
  List<SessionCookieUpdate> cookieUpdates,
});

/// A refresh response whose cookies are still isolated from the active jar.
final class RefreshTokenResult {
  const RefreshTokenResult({
    required this.accessToken,
    required this.cookieUpdates,
  });

  final String accessToken;
  final List<SessionCookieUpdate> cookieUpdates;
}

abstract interface class AuthRemoteDataSource {
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  });

  /// Logs in and returns the access token together with MQTT credentials.
  Future<LoginResult> login({
    required String email,
    required String password,
    CancelToken? cancelToken,
  });

  /// Calls `POST /auth/refresh` and returns a fresh access token.
  ///
  /// The HttpOnly refresh-token cookie is sent **automatically** by the
  /// OS network stack (via [CookieManager]).  No Authorization header is
  /// required — the expired access token is meaningless to this endpoint.
  Future<RefreshTokenResult> refreshToken({CancelToken? cancelToken});

  Future<UserModel> getCurrentUserProfile({
    CancelToken? cancelToken,
    Object? sessionStamp,
  });
  Future<String> getMqttOtpPassword({
    CancelToken? cancelToken,
    Object? sessionStamp,
  });

  Future<void> logout({String? deviceId, CancelToken? cancelToken});

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  });

  Future<void> forgotPassword(String email);
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final Dio dio;
  final CookieJar _cookieJar;
  final Dio Function(BaseOptions options)? _isolatedDioFactory;

  AuthRemoteDataSourceImpl(
    this.dio, {
    CookieJar? cookieJar,
    Dio Function(BaseOptions options)? isolatedDioFactory,
  }) : _cookieJar = cookieJar ?? GetIt.I<PersistCookieJar>(),
       _isolatedDioFactory = isolatedDioFactory;

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final isolated = await _createIsolatedSessionClient(
        requestUri: Uri.parse(dio.options.baseUrl).resolve('/auth/register'),
      );
      final response = await isolated.dio.post(
        '/auth/register',
        data: {'username': name, 'email': email, 'password': password},
      );
      if (response.statusCode != 201 && response.statusCode != 200) {
        throw ServerException(
          _extractErrorMessage(response.data, fallback: 'Unknown error'),
          statusCode: response.statusCode,
        );
      }
    } on DioException catch (e) {
      throw ServerException(
        _extractErrorMessage(e.response?.data, fallback: e.message),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  @override
  Future<LoginResult> login({
    required String email,
    required String password,
    CancelToken? cancelToken,
  }) async {
    try {
      final isolated = await _createIsolatedSessionClient(
        requestUri: Uri.parse(dio.options.baseUrl).resolve('/auth/login'),
      );
      final response = await isolated.dio.post(
        '/auth/login',
        data: {'email': email, 'password': password},
        cancelToken: cancelToken,
      );
      if (response.statusCode != 201 && response.statusCode != 200) {
        throw ServerException(
          _extractErrorMessage(response.data, fallback: 'Unknown error'),
          statusCode: response.statusCode,
        );
      }
      final data = response.data as Map<String, dynamic>;
      final accessToken = data['access_token'] as String? ?? '';
      if (accessToken.isEmpty) {
        throw ServerException(
          'No access token in login response',
          statusCode: response.statusCode,
        );
      }
      final mqttCreds = data['mqtt'] as Map<String, dynamic>?;
      return (
        accessToken: accessToken,
        mqttCreds: mqttCreds,
        cookieUpdates: isolated.cookieJar.recordedUpdates,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 428) {
        throw EmailNotVerifiedException(email);
      }
      throw ServerException(
        _extractErrorMessage(e.response?.data, fallback: e.message),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  @override
  Future<RefreshTokenResult> refreshToken({CancelToken? cancelToken}) async {
    try {
      // A refresh can finish after logout and a different account login. Keep
      // all Set-Cookie effects in a temporary jar; the repository commits them
      // together with the token only if the originating session lease remains
      // current.
      final refreshUri = Uri.parse(
        dio.options.baseUrl,
      ).resolve('/auth/refresh');
      final isolated = await _createIsolatedSessionClient(
        requestUri: refreshUri,
        seedSharedCookies: true,
      );

      final response = await isolated.dio.post(
        '/auth/refresh',
        cancelToken: cancelToken,
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw ServerException(
          _extractErrorMessage(response.data, fallback: 'Token refresh failed'),
          statusCode: response.statusCode,
        );
      }
      final data = response.data as Map<String, dynamic>;
      final newToken = data['access_token'] as String?;
      if (newToken == null || newToken.isEmpty) {
        throw ServerException(
          'No access token in refresh response',
          statusCode: response.statusCode,
        );
      }
      return RefreshTokenResult(
        accessToken: newToken,
        cookieUpdates: isolated.cookieJar.recordedUpdates,
      );
    } on DioException catch (e) {
      throw ServerException(
        _extractErrorMessage(e.response?.data, fallback: e.message),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  Dio _createIsolatedDio() =>
      _isolatedDioFactory?.call(dio.options) ?? Dio(dio.options);

  Future<_IsolatedSessionClient> _createIsolatedSessionClient({
    required Uri requestUri,
    bool seedSharedCookies = false,
  }) async {
    final isolatedJar = _RecordingCookieJar();
    if (seedSharedCookies) {
      await isolatedJar.seed(
        requestUri,
        await _cookieJar.loadForRequest(requestUri),
      );
    }
    isolatedJar.startRecording();

    final isolatedDio = _createIsolatedDio();
    final bootstrapDio = _createIsolatedDio()
      ..interceptors.add(CookieManager(isolatedJar));
    final csrfManager = CsrfTokenManager(
      sourceDio: isolatedDio,
      cookieJar: isolatedJar,
      bootstrapDio: bootstrapDio,
    );
    isolatedDio.interceptors.add(
      CsrfInterceptor(dio: isolatedDio, manager: csrfManager),
    );
    isolatedDio.interceptors.add(CookieManager(isolatedJar));
    return _IsolatedSessionClient(dio: isolatedDio, cookieJar: isolatedJar);
  }

  /// Fetches the slim user profile payload from `/users/profile`.
  @override
  Future<UserModel> getCurrentUserProfile({
    CancelToken? cancelToken,
    Object? sessionStamp,
  }) async {
    try {
      final response = await dio.get(
        '/users/profile',
        cancelToken: cancelToken,
        options: Options(
          extra: {
            if (sessionStamp != null)
              authenticatedSessionStampKey: sessionStamp,
          },
        ),
      );
      if (response.statusCode == 201 || response.statusCode == 200) {
        if (response.data is! Map<String, dynamic>) {
          throw ServerException(
            'Invalid profile response format',
            statusCode: response.statusCode,
          );
        }
        return UserModel.fromJson(response.data as Map<String, dynamic>);
      } else {
        throw ServerException(
          _extractErrorMessage(response.data, fallback: 'Unknown error'),
          statusCode: response.statusCode,
        );
      }
    } on DioException catch (e) {
      throw ServerException(
        _extractErrorMessage(e.response?.data, fallback: e.message),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  /// Fetches fresh MQTT OTP credentials from `/users/mqtt-otp`.
  @override
  Future<String> getMqttOtpPassword({
    CancelToken? cancelToken,
    Object? sessionStamp,
  }) async {
    try {
      final response = await dio.get(
        '/users/mqtt-otp',
        cancelToken: cancelToken,
        options: Options(
          extra: {
            if (sessionStamp != null)
              authenticatedSessionStampKey: sessionStamp,
          },
        ),
      );
      if (response.statusCode == 201 || response.statusCode == 200) {
        if (response.data is! Map<String, dynamic>) {
          throw ServerException(
            'Invalid MQTT OTP response format',
            statusCode: response.statusCode,
          );
        }
        final data = response.data as Map<String, dynamic>;
        final mqttPassword = data['mqtt_password'] as String?;
        if (mqttPassword == null || mqttPassword.isEmpty) {
          throw ServerException(
            'MQTT password is missing from response',
            statusCode: response.statusCode,
          );
        }
        return mqttPassword;
      }
      throw ServerException(
        _extractErrorMessage(response.data, fallback: 'Unknown error'),
        statusCode: response.statusCode,
      );
    } on DioException catch (e) {
      throw ServerException(
        _extractErrorMessage(e.response?.data, fallback: e.message),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  @override
  Future<void> logout({String? deviceId, CancelToken? cancelToken}) async {
    try {
      await dio.post(
        '/auth/logout',
        data: deviceId == null || deviceId.trim().isEmpty
            ? null
            : {'deviceId': deviceId},
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      // Even if logout fails on server, we should continue to clear cookies
      // But here we just report error if any, or ignore.
      // Usually we want to propagate, but if 401, it's fine.
      throw ServerException(
        _extractErrorMessage(e.response?.data, fallback: e.message),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  String _extractErrorMessage(dynamic data, {String? fallback}) {
    if (data is Map<String, dynamic>) {
      final message = data['message'];
      if (message is String && message.isNotEmpty) {
        return message;
      }
    }
    return fallback ?? 'Unknown error';
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    try {
      final isolated = await _createIsolatedSessionClient(
        requestUri: Uri.parse(
          dio.options.baseUrl,
        ).resolve('/auth/reset-password'),
      );
      final response = await isolated.dio.post(
        '/auth/reset-password',
        data: {'email': email, 'otp': otp, 'newPassword': newPassword},
      );

      if (response.statusCode != 201 && response.statusCode != 200) {
        throw ServerException(
          _extractErrorMessage(
            response.data,
            fallback: 'Failed to reset password',
          ),
          statusCode: response.statusCode,
        );
      }
    } on DioException catch (e) {
      throw ServerException(
        _extractErrorMessage(e.response?.data, fallback: e.message),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  @override
  Future<void> forgotPassword(String email) async {
    try {
      final isolated = await _createIsolatedSessionClient(
        requestUri: Uri.parse(
          dio.options.baseUrl,
        ).resolve('/auth/forgot-password'),
      );
      await isolated.dio.post('/auth/forgot-password', data: {'email': email});
    } on DioException catch (e) {
      if (e.response?.statusCode == 428) {
        throw EmailNotVerifiedException(email);
      }
      throw ServerException(
        _extractErrorMessage(e.response?.data, fallback: e.message),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      throw ServerException(e.toString());
    }
  }
}

/// In-memory cookie jar that records only network response writes after seed.
final class _RecordingCookieJar implements CookieJar {
  final CookieJar _delegate = CookieJar();
  final List<SessionCookieUpdate> _updates = [];
  bool _isRecording = false;

  @override
  bool get ignoreExpires => _delegate.ignoreExpires;

  List<SessionCookieUpdate> get recordedUpdates => List.unmodifiable(_updates);

  Future<void> seed(Uri uri, List<Cookie> cookies) {
    return _delegate.saveFromResponse(uri, cookies);
  }

  void startRecording() {
    _isRecording = true;
  }

  @override
  Future<void> saveFromResponse(Uri uri, List<Cookie> cookies) async {
    await _delegate.saveFromResponse(uri, cookies);
    if (_isRecording && cookies.isNotEmpty) {
      _updates.add(
        SessionCookieUpdate(uri: uri, cookies: List.unmodifiable(cookies)),
      );
    }
  }

  @override
  Future<List<Cookie>> loadForRequest(Uri uri) => _delegate.loadForRequest(uri);

  @override
  Future<void> delete(Uri uri, [bool withDomainSharedCookie = false]) =>
      _delegate.delete(uri, withDomainSharedCookie);

  @override
  Future<void> deleteAll() => _delegate.deleteAll();
}

final class _IsolatedSessionClient {
  const _IsolatedSessionClient({required this.dio, required this.cookieJar});

  final Dio dio;
  final _RecordingCookieJar cookieJar;
}
