import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';
import 'package:nexusflow_mobile/core/network/token_refresh_interceptor.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:nexusflow_mobile/features/auth/data/interceptors/authenticated_bearer_interceptor.dart';
import 'package:nexusflow_mobile/features/auth/data/interceptors/session_dispatch_guard_interceptor.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

class _MockCookieJar extends Mock implements CookieJar {}

void main() {
  const origin = 'https://api.example.test';

  late _MockAuthRepository repository;
  late _MockFlutterSecureStorage secureStorage;
  late _MockCookieJar cookieJar;
  late Map<String, String> storedValues;
  late AuthLocalDataSourceImpl localDataSource;
  late Dio dio;
  late List<String> invalidationReasons;

  Future<void> saveToken(String token) async {
    final lease = localDataSource.createSessionWriteLease();
    expect(await localDataSource.saveAccessToken(token, lease), isTrue);
  }

  Future<void> switchToAccountB() async {
    await localDataSource.clearTokens();
    await saveToken('account-b-token');
  }

  setUp(() async {
    repository = _MockAuthRepository();
    secureStorage = _MockFlutterSecureStorage();
    cookieJar = _MockCookieJar();
    storedValues = {AuthStorageKeys.sessionOrigin: origin};
    invalidationReasons = [];

    when(() => secureStorage.read(key: any(named: 'key'))).thenAnswer((
      invocation,
    ) async {
      return storedValues[invocation.namedArguments[#key]! as String];
    });
    when(
      () => secureStorage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((invocation) async {
      final key = invocation.namedArguments[#key]! as String;
      final value = invocation.namedArguments[#value] as String?;
      if (value == null) {
        storedValues.remove(key);
      } else {
        storedValues[key] = value;
      }
    });
    when(() => secureStorage.delete(key: any(named: 'key'))).thenAnswer((
      invocation,
    ) async {
      storedValues.remove(invocation.namedArguments[#key]! as String);
    });
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});

    localDataSource = AuthLocalDataSourceImpl(secureStorage, cookieJar);
    await localDataSource.bindSessionToOrigin(origin);
    await saveToken('account-a-token');

    dio = Dio(BaseOptions(baseUrl: origin));
    dio.interceptors.add(
      AuthenticatedBearerInterceptor(localDataSource: localDataSource),
    );
    dio.interceptors.add(
      TokenRefreshInterceptor(
        dio: dio,
        localDataSource: localDataSource,
        authRepository: () => repository,
        onSessionInvalidated: invalidationReasons.add,
      ),
    );
  });

  test(
    'late A 401 after B login never refreshes or replays mutation',
    () async {
      final firstRequestArrived = Completer<void>();
      final lateResponse = Completer<void>();
      final adapter = _StubAdapter((options, _) async {
        firstRequestArrived.complete();
        await lateResponse.future;
        return _jsonResponse(options, 401, {'message': 'expired'});
      });
      dio.httpClientAdapter = adapter;

      final request = dio.patch<dynamic>(
        '/devices/1',
        data: {'owner': 'account-a'},
      );
      final expectation = expectLater(request, throwsA(_statusCode(401)));
      await firstRequestArrived.future;

      await switchToAccountB();
      lateResponse.complete();
      await expectation;

      expect(adapter.calls, 1);
      expect(adapter.requests.single.data, {'owner': 'account-a'});
      verifyNever(() => repository.refreshAccessToken());
      expect(invalidationReasons, isEmpty);
    },
  );

  test('parked A waiter independently fails closed after B login', () async {
    final refreshStarted = Completer<void>();
    final refreshResponse = Completer<String?>();
    when(() => repository.refreshAccessToken()).thenAnswer((_) {
      if (!refreshStarted.isCompleted) refreshStarted.complete();
      return refreshResponse.future;
    });
    final adapter = _StubAdapter(
      (options, _) => _jsonResponse(options, 401, {'message': 'expired'}),
    );
    dio.httpClientAdapter = adapter;

    final first = dio.patch<dynamic>('/flows/1', data: {'request': 'first'});
    final second = dio.patch<dynamic>('/flows/2', data: {'request': 'second'});
    final expectations = [
      expectLater(first, throwsA(_statusCode(401))),
      expectLater(second, throwsA(_statusCode(401))),
    ];
    await refreshStarted.future;
    await _waitForCalls(adapter, 2);

    await switchToAccountB();
    refreshResponse.complete('late-account-a-token');
    await Future.wait(expectations);

    expect(adapter.calls, 2);
    expect(
      adapter.requests.map((request) => request.data),
      containsAll([
        {'request': 'first'},
        {'request': 'second'},
      ]),
    );
    verify(() => repository.refreshAccessToken()).called(1);
    expect(invalidationReasons, isEmpty);
  });

  test(
    'same-session refresh retries once with fresh bearer and body',
    () async {
      when(() => repository.refreshAccessToken()).thenAnswer((_) async {
        await saveToken('account-a-fresh-token');
        return 'account-a-fresh-token';
      });
      final adapter = _StubAdapter((options, call) {
        if (call == 1) {
          return _jsonResponse(options, 401, {'message': 'expired'});
        }
        return _jsonResponse(options, 200, {'ok': true});
      });
      dio.httpClientAdapter = adapter;

      final response = await dio.patch<dynamic>(
        '/flows/1',
        data: {'enabled': true},
      );

      expect(response.statusCode, 200);
      expect(adapter.calls, 2);
      expect(adapter.requests.first.data, {'enabled': true});
      expect(adapter.requests.last.data, {'enabled': true});
      expect(
        adapter.requests.last.headers['Authorization'],
        'Bearer account-a-fresh-token',
      );
      verify(() => repository.refreshAccessToken()).called(1);
      expect(invalidationReasons, isEmpty);
    },
  );

  test(
    'logout during refresh prevents retry and does not re-invalidate',
    () async {
      final refreshStarted = Completer<void>();
      final refreshResponse = Completer<String?>();
      when(() => repository.refreshAccessToken()).thenAnswer((_) {
        refreshStarted.complete();
        return refreshResponse.future;
      });
      final adapter = _StubAdapter(
        (options, _) => _jsonResponse(options, 401, {'message': 'expired'}),
      );
      dio.httpClientAdapter = adapter;

      final request = dio.get<dynamic>('/users/profile');
      final expectation = expectLater(request, throwsA(_statusCode(401)));
      await refreshStarted.future;
      await localDataSource.clearTokens();
      refreshResponse.complete('late-token');
      await expectation;

      expect(adapter.calls, 1);
      verify(() => repository.refreshAccessToken()).called(1);
      expect(invalidationReasons, isEmpty);
    },
  );

  test(
    'session switch during token read never dispatches A body as B',
    () async {
      final storageReadStarted = Completer<void>();
      final storageReadGate = Completer<void>();
      when(
        () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
      ).thenAnswer((_) async {
        storageReadStarted.complete();
        await storageReadGate.future;
        return storedValues[AuthStorageKeys.sessionOrigin];
      });
      final adapter = _StubAdapter(
        (options, _) => _jsonResponse(options, 200, {'ok': true}),
      );
      final guardedDio = Dio(BaseOptions(baseUrl: origin))
        ..httpClientAdapter = adapter
        ..interceptors.add(
          AuthenticatedBearerInterceptor(localDataSource: localDataSource),
        )
        ..interceptors.add(
          SessionDispatchGuardInterceptor(localDataSource: localDataSource),
        );

      final request = guardedDio.patch<dynamic>(
        '/flows/1',
        data: {'owner': 'account-a'},
      );
      final expectation = expectLater(request, throwsA(_cancelledRequest));
      await storageReadStarted.future;
      await switchToAccountB();
      storageReadGate.complete();
      await expectation;

      expect(adapter.calls, 0);
    },
  );

  test(
    'final guard rejects a stamp invalidated during cookie loading',
    () async {
      final requestUri = Uri.parse('$origin/users/profile');
      final cookieLoadStarted = Completer<void>();
      final cookieLoadGate = Completer<void>();
      when(() => cookieJar.loadForRequest(requestUri)).thenAnswer((_) async {
        cookieLoadStarted.complete();
        await cookieLoadGate.future;
        return [Cookie('refresh_token', 'account-a-cookie')];
      });
      final adapter = _StubAdapter(
        (options, _) => _jsonResponse(options, 200, {'ok': true}),
      );
      final guardedDio = Dio(BaseOptions(baseUrl: origin))
        ..httpClientAdapter = adapter
        ..interceptors.add(
          AuthenticatedBearerInterceptor(localDataSource: localDataSource),
        )
        ..interceptors.add(CookieManager(cookieJar))
        ..interceptors.add(
          SessionDispatchGuardInterceptor(localDataSource: localDataSource),
        );

      final request = guardedDio.get<dynamic>('/users/profile');
      final expectation = expectLater(request, throwsA(_cancelledRequest));
      await cookieLoadStarted.future;
      await switchToAccountB();
      cookieLoadGate.complete();
      await expectation;

      expect(adapter.calls, 0);
    },
  );
}

final Matcher _cancelledRequest = isA<DioException>().having(
  (error) => error.type,
  'type',
  DioExceptionType.cancel,
);

Matcher _statusCode(int statusCode) => isA<DioException>().having(
  (error) => error.response?.statusCode,
  'status code',
  statusCode,
);

Future<void> _waitForCalls(_StubAdapter adapter, int expected) async {
  for (var attempt = 0; attempt < 100 && adapter.calls < expected; attempt++) {
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
  expect(adapter.calls, expected);
}

ResponseBody _jsonResponse(
  RequestOptions options,
  int statusCode,
  Map<String, dynamic> body,
) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

typedef _ResponseFactory =
    FutureOr<ResponseBody> Function(RequestOptions options, int call);

final class _StubAdapter implements HttpClientAdapter {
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
