import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/network/authenticated_request_context.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_local_data_source.dart';

/// Final request-pipeline check after asynchronous cookie loading completes.
final class SessionDispatchGuardInterceptor extends Interceptor {
  SessionDispatchGuardInterceptor({
    required AuthLocalDataSource localDataSource,
  }) : _localDataSource = localDataSource;

  final AuthLocalDataSource _localDataSource;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final stamp = options.extra[authenticatedSessionStampKey];
    if (stamp == null) return handler.next(options);
    if (stamp is SessionWriteLease &&
        _localDataSource.isSessionWriteLeaseCurrent(stamp)) {
      return handler.next(options);
    }
    handler.reject(
      DioException(
        requestOptions: options,
        type: DioExceptionType.cancel,
        error: StateError('Authenticated session changed before dispatch.'),
      ),
      true,
    );
  }
}
