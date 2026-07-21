import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_remote_data_source.dart';

void main() {
  const origin = 'https://api.example.test';
  late CookieJar sharedCookieJar;
  late _RoutingAdapter adapter;
  late AuthRemoteDataSourceImpl dataSource;

  setUp(() async {
    sharedCookieJar = CookieJar();
    await sharedCookieJar.saveFromResponse(Uri.parse('$origin/'), [
      Cookie('refresh_token', 'account-b-cookie')..path = '/',
    ]);
    adapter = _RoutingAdapter();
    final sourceDio = Dio(BaseOptions(baseUrl: origin));
    dataSource = AuthRemoteDataSourceImpl(
      sourceDio,
      cookieJar: sharedCookieJar,
      isolatedDioFactory: (options) =>
          Dio(options)..httpClientAdapter = adapter,
    );
  });

  test('login response cookies stay isolated until lease commit', () async {
    final result = await dataSource.login(
      email: 'a@example.test',
      password: 'ValidPass9',
    );

    final sharedCookies = await sharedCookieJar.loadForRequest(
      Uri.parse('$origin/auth/login'),
    );
    expect(
      sharedCookies
          .where((cookie) => cookie.name == 'refresh_token')
          .single
          .value,
      'account-b-cookie',
    );
    expect(
      result.cookieUpdates
          .expand((update) => update.cookies)
          .any(
            (cookie) =>
                cookie.name == 'refresh_token' &&
                cookie.value == 'account-a-cookie',
          ),
      isTrue,
    );
    final loginRequest = adapter.requests.singleWhere(
      (request) => request.path == '/auth/login',
    );
    expect(loginRequest.headers['cookie'], isNot(contains('account-b-cookie')));
  });

  test(
    'forgot-password uses disposable cookies and cannot mutate shared jar',
    () async {
      await dataSource.forgotPassword('user@example.test');

      final request = adapter.requests.singleWhere(
        (request) => request.path == '/auth/forgot-password',
      );
      expect(request.headers['cookie'], isNot(contains('account-b-cookie')));
      final sharedCookies = await sharedCookieJar.loadForRequest(
        Uri.parse('$origin/auth/forgot-password'),
      );
      expect(
        sharedCookies
            .where((cookie) => cookie.name == 'refresh_token')
            .single
            .value,
        'account-b-cookie',
      );
    },
  );
}

final class _RoutingAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path == '/auth/csrf-token') {
      return _jsonResponse(
        200,
        {'ok': true},
        setCookies: const ['XSRF-TOKEN=csrf-token; Path=/'],
      );
    }
    if (options.path == '/auth/login') {
      return _jsonResponse(
        200,
        {'access_token': 'account-a-token'},
        setCookies: const ['refresh_token=account-a-cookie; Path=/'],
      );
    }
    if (options.path == '/auth/forgot-password') {
      return _jsonResponse(
        200,
        {'ok': true},
        setCookies: const ['refresh_token=untrusted-public-cookie; Path=/'],
      );
    }
    return _jsonResponse(404, {'message': 'not found'});
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(
  int statusCode,
  Map<String, dynamic> body, {
  List<String> setCookies = const [],
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      if (setCookies.isNotEmpty) 'set-cookie': setCookies,
    },
  );
}
