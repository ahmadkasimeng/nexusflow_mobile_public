import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/network/csrf_interceptor.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

abstract class VerificationRemoteDataSource {
  Future<void> verifyOtp(String email, String otp);
  Future<void> generateOtp(String email);
}

class VerificationRemoteDataSourceImpl implements VerificationRemoteDataSource {
  final Dio dio;
  final Dio Function(BaseOptions options)? _ephemeralDioFactory;

  VerificationRemoteDataSourceImpl(
    this.dio, {
    Dio Function(BaseOptions options)? ephemeralDioFactory,
  }) : _ephemeralDioFactory = ephemeralDioFactory;

  @override
  Future<void> verifyOtp(String email, String otp) async {
    try {
      AppLogger.i('POST /verification/verify');
      final publicDio = _createEphemeralClient();
      await publicDio.post(
        '/verification/verify',
        data: {'email': email, 'otp': otp},
      );
    } on DioException catch (e) {
      AppLogger.e(
        'OTP verification request failed with status '
        '${e.response?.statusCode ?? 'unavailable'}',
      );
      throw ServerException(
        e.response?.data?['message'] as String? ?? e.message ?? 'Server error',
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      throw ServerException('Failed: $e');
    }
  }

  @override
  Future<void> generateOtp(String email) async {
    try {
      AppLogger.i('POST /verification/generate');
      final publicDio = _createEphemeralClient();
      await publicDio.post('/verification/generate', data: {'email': email});
    } on DioException catch (e) {
      AppLogger.e(
        'OTP generation request failed with status '
        '${e.response?.statusCode ?? 'unavailable'}',
      );
      throw ServerException(
        e.response?.data?['message'] as String? ?? e.message ?? 'Server error',
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      throw ServerException('Failed: $e');
    }
  }

  Dio _createEphemeralClient() {
    final cookieJar = CookieJar();
    final publicDio = _createDio();
    final bootstrapDio = _createDio()
      ..interceptors.add(CookieManager(cookieJar));
    final csrfManager = CsrfTokenManager(
      sourceDio: publicDio,
      cookieJar: cookieJar,
      bootstrapDio: bootstrapDio,
    );
    publicDio.interceptors.add(
      CsrfInterceptor(dio: publicDio, manager: csrfManager),
    );
    publicDio.interceptors.add(CookieManager(cookieJar));
    return publicDio;
  }

  Dio _createDio() =>
      _ephemeralDioFactory?.call(dio.options) ?? Dio(dio.options);
}
