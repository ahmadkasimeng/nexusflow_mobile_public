import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/network/internet_connectivity_monitor.dart';

const noInternetErrorMessage =
    'No internet connection. Check your network and try again.';

class NoInternetInterceptor extends Interceptor {
  final InternetConnectivityMonitor connectivityMonitor;

  NoInternetInterceptor({required this.connectivityMonitor});

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (connectivityMonitor.snapshot.isDefinitelyOffline) {
      return handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          message: noInternetErrorMessage,
          error: const NoInternetConnectionException(),
        ),
      );
    }

    handler.next(options);
  }
}

class NoInternetConnectionException implements Exception {
  const NoInternetConnectionException();
}

String messageFromDioException(
  DioException error, {
  String fallback = 'Network error',
}) {
  if (error.error is NoInternetConnectionException ||
      error.message == noInternetErrorMessage) {
    return noInternetErrorMessage;
  }

  final data = error.response?.data;
  if (data is Map && data['message'] != null) return data['message'].toString();
  if (data is String && data.trim().isNotEmpty) return data;
  return error.message ?? fallback;
}
