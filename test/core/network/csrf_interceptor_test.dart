import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/network/authenticated_request_context.dart';
import 'package:nexusflow_mobile/core/network/csrf_interceptor.dart';

const _cookieHeaderName = 'Cookie';
const _setCookieHeaderName = 'set-cookie';

void main() {
  group('CsrfTokenManager and CsrfInterceptor', () {
    late Dio sourceDio;
    late Dio bootstrapDio;
    late _StubAdapter bootstrapAdapter;
    late CookieJar cookieJar;

    setUp(() {
      sourceDio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
      cookieJar = CookieJar();
      bootstrapAdapter = _StubAdapter((options, call) {
        return _jsonResponse(options, 200, {'csrf_token': 'csrf-token-$call'});
      });
      bootstrapDio = Dio()..httpClientAdapter = bootstrapAdapter;
      bootstrapDio.interceptors.add(CookieManager(cookieJar));
    });

    test('safe requests do not bootstrap or attach a CSRF token', () async {
      final appAdapter = _StubAdapter(
        (options, _) => _jsonResponse(options, 200, {'ok': true}),
      );
      sourceDio.httpClientAdapter = appAdapter;
      final manager = _manager(sourceDio, bootstrapDio, cookieJar);
      sourceDio.interceptors.add(
        CsrfInterceptor(dio: sourceDio, manager: manager),
      );
      sourceDio.interceptors.add(CookieManager(cookieJar));

      await sourceDio.get<dynamic>('/profile');

      expect(bootstrapAdapter.calls, 0);
      expect(appAdapter.requests.single.headers[csrfHeaderName], isNull);
    });

    test('cross-origin unsafe requests do not receive a CSRF token', () async {
      final appAdapter = _StubAdapter(
        (options, _) => _jsonResponse(options, 200, {'ok': true}),
      );
      sourceDio.httpClientAdapter = appAdapter;
      final manager = _manager(sourceDio, bootstrapDio, cookieJar);
      sourceDio.interceptors.add(
        CsrfInterceptor(dio: sourceDio, manager: manager),
      );

      await sourceDio.post<dynamic>(
        'https://uploads.example.test/file',
        data: {'content': 'test'},
      );

      expect(bootstrapAdapter.calls, 0);
      expect(appAdapter.requests.single.headers[csrfHeaderName], isNull);
    });

    test('first unsafe request bootstraps and attaches the token', () async {
      final appAdapter = _StubAdapter(
        (options, _) => _jsonResponse(options, 200, {'ok': true}),
      );
      sourceDio.httpClientAdapter = appAdapter;
      final manager = _manager(sourceDio, bootstrapDio, cookieJar);
      sourceDio.interceptors.add(
        CsrfInterceptor(dio: sourceDio, manager: manager),
      );
      sourceDio.interceptors.add(CookieManager(cookieJar));

      await sourceDio.post<dynamic>('/flows', data: {'name': 'test'});

      expect(bootstrapAdapter.calls, 1);
      expect(
        appAdapter.requests.single.headers[csrfHeaderName],
        'csrf-token-1',
      );
      expect(
        appAdapter.requests.single.headers[_cookieHeaderName],
        contains('XSRF-TOKEN=csrf-token-1'),
      );
    });

    test('uses the stored CSRF cookie instead of the response body', () async {
      bootstrapAdapter = _StubAdapter((options, _) {
        return _jsonResponse(options, 200, {
          'csrf_token': 'body-token',
        }, setCookieToken: 'cookie-token');
      });
      bootstrapDio.httpClientAdapter = bootstrapAdapter;
      final appAdapter = _StubAdapter(
        (options, _) => _jsonResponse(options, 200, {'ok': true}),
      );
      sourceDio.httpClientAdapter = appAdapter;
      final manager = _manager(sourceDio, bootstrapDio, cookieJar);
      sourceDio.interceptors.add(
        CsrfInterceptor(dio: sourceDio, manager: manager),
      );
      sourceDio.interceptors.add(CookieManager(cookieJar));

      await sourceDio.post<dynamic>('/auth/login');

      expect(
        appAdapter.requests.single.headers[csrfHeaderName],
        'cookie-token',
      );
      expect(
        appAdapter.requests.single.headers[_cookieHeaderName],
        contains('XSRF-TOKEN=cookie-token'),
      );
    });

    test('concurrent unsafe requests share one bootstrap request', () async {
      final gate = Completer<void>();
      bootstrapAdapter = _StubAdapter((options, call) async {
        await gate.future;
        return _jsonResponse(options, 200, {'csrf_token': 'shared-token'});
      });
      bootstrapDio.httpClientAdapter = bootstrapAdapter;
      final appAdapter = _StubAdapter(
        (options, _) => _jsonResponse(options, 200, {'ok': true}),
      );
      sourceDio.httpClientAdapter = appAdapter;
      final manager = _manager(sourceDio, bootstrapDio, cookieJar);
      sourceDio.interceptors.add(
        CsrfInterceptor(dio: sourceDio, manager: manager),
      );
      sourceDio.interceptors.add(CookieManager(cookieJar));

      final requests = [
        sourceDio.post<dynamic>('/flows'),
        sourceDio.delete<dynamic>('/devices/1'),
      ];
      for (
        var attempt = 0;
        attempt < 20 && bootstrapAdapter.calls == 0;
        attempt++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(bootstrapAdapter.calls, 1);

      gate.complete();
      await Future.wait(requests);

      expect(bootstrapAdapter.calls, 1);
      expect(
        appAdapter.requests.map((request) => request.headers[csrfHeaderName]),
        everyElement('shared-token'),
      );
    });

    test(
      'an explicit CSRF failure refreshes and retries exactly once',
      () async {
        final appAdapter = _StubAdapter((options, call) {
          if (call == 1) {
            return _jsonResponse(options, 403, {
              'message': 'Invalid or missing CSRF token',
            });
          }
          return _jsonResponse(options, 200, {'ok': true});
        });
        sourceDio.httpClientAdapter = appAdapter;
        final manager = _manager(sourceDio, bootstrapDio, cookieJar);
        sourceDio.interceptors.add(
          CsrfInterceptor(dio: sourceDio, manager: manager),
        );
        sourceDio.interceptors.add(CookieManager(cookieJar));

        final response = await sourceDio.patch<dynamic>('/devices/1');

        expect(response.statusCode, 200);
        expect(bootstrapAdapter.calls, 2);
        expect(appAdapter.calls, 2);
        expect(
          appAdapter.requests.first.headers[csrfHeaderName],
          'csrf-token-1',
        );
        expect(
          appAdapter.requests.last.headers[csrfHeaderName],
          'csrf-token-2',
        );
        expect(
          appAdapter.requests.last.headers[_cookieHeaderName],
          contains('XSRF-TOKEN=csrf-token-2'),
        );
      },
    );

    test(
      'late authenticated CSRF failure cannot replay into B session',
      () async {
        final responseStarted = Completer<void>();
        final responseGate = Completer<void>();
        final accountAStamp = Object();
        Object activeStamp = accountAStamp;
        final appAdapter = _StubAdapter((options, _) async {
          responseStarted.complete();
          await responseGate.future;
          return _jsonResponse(options, 403, {
            'message': 'Invalid or missing CSRF token',
          });
        });
        sourceDio.httpClientAdapter = appAdapter;
        final manager = _manager(sourceDio, bootstrapDio, cookieJar);
        sourceDio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              options.headers['Authorization'] = 'Bearer managed-token';
              options.extra[authenticatedSessionStampKey] = accountAStamp;
              handler.next(options);
            },
          ),
        );
        sourceDio.interceptors.add(
          CsrfInterceptor(
            dio: sourceDio,
            manager: manager,
            isSessionStampCurrent: (stamp) => identical(stamp, activeStamp),
          ),
        );
        sourceDio.interceptors.add(CookieManager(cookieJar));

        final request = sourceDio.patch<dynamic>(
          '/devices/1',
          data: {'owner': 'account-a'},
        );
        final expectation = expectLater(
          request,
          throwsA(
            isA<DioException>().having(
              (error) => error.response?.statusCode,
              'status code',
              403,
            ),
          ),
        );
        await responseStarted.future;
        activeStamp = Object();
        responseGate.complete();
        await expectation;

        expect(appAdapter.calls, 1);
        expect(bootstrapAdapter.calls, 1);
        expect(appAdapter.requests.single.data, {'owner': 'account-a'});
      },
    );

    test('invalidate cancels and discards an in-flight bootstrap', () async {
      final firstStarted = Completer<void>();
      final firstGate = Completer<void>();
      bootstrapAdapter = _StubAdapter((options, call) async {
        if (call == 1) {
          firstStarted.complete();
          await firstGate.future;
        }
        return _jsonResponse(options, 200, {'csrf_token': 'csrf-token-$call'});
      });
      bootstrapDio.httpClientAdapter = bootstrapAdapter;
      final manager = _manager(sourceDio, bootstrapDio, cookieJar);

      final staleBootstrap = manager.ensureToken();
      final staleExpectation = expectLater(
        staleBootstrap,
        throwsA(isA<DioException>()),
      );
      await firstStarted.future;
      manager.invalidate();
      firstGate.complete();
      await staleExpectation;

      expect(await manager.ensureToken(), 'csrf-token-2');
      expect(bootstrapAdapter.calls, 2);
    });

    test('changing API origin causes a fresh bootstrap', () async {
      final manager = _manager(sourceDio, bootstrapDio, cookieJar);

      expect(await manager.ensureToken(), 'csrf-token-1');
      sourceDio.options.baseUrl = 'http://192.168.1.20:3000';
      expect(await manager.ensureToken(), 'csrf-token-2');

      expect(bootstrapAdapter.calls, 2);
      expect(
        bootstrapAdapter.requests.last.baseUrl,
        'http://192.168.1.20:3000',
      );
    });

    test('logout invalidates the cached token for the next mutation', () async {
      final appAdapter = _StubAdapter(
        (options, _) => _jsonResponse(options, 200, {'ok': true}),
      );
      sourceDio.httpClientAdapter = appAdapter;
      final manager = _manager(sourceDio, bootstrapDio, cookieJar);
      sourceDio.interceptors.add(
        CsrfInterceptor(dio: sourceDio, manager: manager),
      );
      sourceDio.interceptors.add(CookieManager(cookieJar));

      await sourceDio.post<dynamic>('/auth/logout');
      await sourceDio.post<dynamic>('/auth/login');

      expect(bootstrapAdapter.calls, 2);
      expect(appAdapter.requests.first.headers[csrfHeaderName], 'csrf-token-1');
      expect(appAdapter.requests.last.headers[csrfHeaderName], 'csrf-token-2');
    });
  });
}

CsrfTokenManager _manager(
  Dio sourceDio,
  Dio bootstrapDio,
  CookieJar cookieJar,
) {
  return CsrfTokenManager(
    sourceDio: sourceDio,
    cookieJar: cookieJar,
    bootstrapDio: bootstrapDio,
  );
}

ResponseBody _jsonResponse(
  RequestOptions options,
  int statusCode,
  Map<String, dynamic> body, {
  String? setCookieToken,
}) {
  final csrfToken = setCookieToken ?? body['csrf_token'];
  final headers = <String, List<String>>{
    Headers.contentTypeHeader: [Headers.jsonContentType],
    if (csrfToken is String)
      _setCookieHeaderName: ['XSRF-TOKEN=$csrfToken; Path=/'],
  };

  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: headers,
  );
}

typedef _ResponseFactory =
    FutureOr<ResponseBody> Function(RequestOptions options, int call);

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._responseFactory);

  final _ResponseFactory _responseFactory;
  final List<RequestOptions> requests = [];

  int get calls => requests.length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _responseFactory(options, calls);
  }

  @override
  void close({bool force = false}) {}
}
