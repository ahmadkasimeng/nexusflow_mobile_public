import 'dart:async';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/notification_session_lifecycle.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:nexusflow_mobile/features/auth/data/models/user_model.dart';
import 'package:nexusflow_mobile/features/auth/data/repositories/auth_repository_impl.dart';

class _MockAuthRemoteDataSource extends Mock implements AuthRemoteDataSource {}

class _MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

class _MockCookieJar extends Mock implements CookieJar {}

class _MockNotificationSessionLifecycle extends Mock
    implements NotificationSessionLifecycle {}

void main() {
  const origin = 'https://api.example.test';
  const user = UserModel(
    id: 'user-id',
    email: 'user@example.test',
    name: 'Test User',
    isEmailVerified: true,
  );

  late _MockAuthRemoteDataSource remoteDataSource;
  late _MockFlutterSecureStorage secureStorage;
  late _MockCookieJar cookieJar;
  late Map<String, String> storedValues;
  late bool failTokenDeletion;
  late AuthLocalDataSourceImpl localDataSource;
  late _MockNotificationSessionLifecycle notificationSessionLifecycle;
  late AuthRepositoryImpl repository;

  setUp(() async {
    remoteDataSource = _MockAuthRemoteDataSource();
    secureStorage = _MockFlutterSecureStorage();
    cookieJar = _MockCookieJar();
    notificationSessionLifecycle = _MockNotificationSessionLifecycle();
    storedValues = {AuthStorageKeys.sessionOrigin: origin};
    failTokenDeletion = false;

    when(() => secureStorage.read(key: any(named: 'key'))).thenAnswer((
      invocation,
    ) async {
      final key = invocation.namedArguments[#key]! as String;
      return storedValues[key];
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
      if (failTokenDeletion) {
        throw StateError('secure storage unavailable');
      }
      final key = invocation.namedArguments[#key]! as String;
      storedValues.remove(key);
    });
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
    when(
      () => notificationSessionLifecycle.clearSessionData(),
    ).thenAnswer((_) async {});
    when(
      () => notificationSessionLifecycle.activateUser(any()),
    ).thenAnswer((_) async {});

    localDataSource = AuthLocalDataSourceImpl(secureStorage, cookieJar);
    await localDataSource.bindSessionToOrigin(origin);
    repository = AuthRepositoryImpl(
      remoteDataSource,
      localDataSource,
      notificationSessionLifecycle,
    );
  });

  test(
    'abort after login response clears provisional session while profile waits',
    () async {
      final profileRequested = Completer<void>();
      final profileResponse = Completer<UserModel>();
      when(
        () => remoteDataSource.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => (
          accessToken: 'provisional-token',
          mqttCreds: null,
          cookieUpdates: <SessionCookieUpdate>[],
        ),
      );
      when(
        () => remoteDataSource.getCurrentUserProfile(
          cancelToken: any(named: 'cancelToken'),
          sessionStamp: any(named: 'sessionStamp'),
        ),
      ).thenAnswer((_) {
        profileRequested.complete();
        return profileResponse.future;
      });

      final login = repository.login(email: 'user@example.test', password: 'p');
      await profileRequested.future;
      expect(storedValues[AuthStorageKeys.accessToken], 'provisional-token');

      final cancellation = await repository.cancelActiveLogin();
      profileResponse.complete(user);

      expect(cancellation.isRight(), isTrue);
      expect((await login).isLeft(), isTrue);
      expect(storedValues[AuthStorageKeys.accessToken], isNull);
      // Abort clears immediately, and the late profile completion triggers a
      // defensive second clear before the stale operation returns.
      verify(() => cookieJar.deleteAll()).called(2);
    },
  );

  test('late A login response cannot overwrite or clear account B', () async {
    final loginRequested = Completer<void>();
    final loginResponse = Completer<LoginResult>();
    CancelToken? loginCancelToken;
    when(
      () => remoteDataSource.login(
        email: any(named: 'email'),
        password: any(named: 'password'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((invocation) {
      loginCancelToken =
          invocation.namedArguments[#cancelToken] as CancelToken?;
      loginRequested.complete();
      return loginResponse.future;
    });
    when(
      () => remoteDataSource.logout(
        deviceId: any(named: 'deviceId'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async {});

    final login = repository.login(
      email: 'a@example.test',
      password: 'ValidPass9',
    );
    await loginRequested.future;
    final logout = await repository.logout(deviceId: 'device-id');
    final bLease = localDataSource.createSessionWriteLease();
    await localDataSource.saveAccessToken('account-b-token', bLease);

    final aUri = Uri.parse('$origin/auth/login');
    final aCookies = [Cookie('refresh_token', 'late-account-a-cookie')];
    loginResponse.complete((
      accessToken: 'late-account-a-token',
      mqttCreds: null,
      cookieUpdates: [SessionCookieUpdate(uri: aUri, cookies: aCookies)],
    ));

    expect(logout.isRight(), isTrue);
    expect(loginCancelToken?.isCancelled, isTrue);
    expect((await login).isLeft(), isTrue);
    expect(storedValues[AuthStorageKeys.accessToken], 'account-b-token');
    verify(() => cookieJar.deleteAll()).called(1);
    verifyNever(() => cookieJar.saveFromResponse(aUri, aCookies));
  });

  test('current-user flow stops before MQTT after session switch', () async {
    final profileRequested = Completer<void>();
    final profileResponse = Completer<UserModel>();
    storedValues[AuthStorageKeys.accessToken] = 'account-a-token';
    when(
      () => remoteDataSource.getCurrentUserProfile(
        cancelToken: any(named: 'cancelToken'),
        sessionStamp: any(named: 'sessionStamp'),
      ),
    ).thenAnswer((_) {
      profileRequested.complete();
      return profileResponse.future;
    });
    when(
      () => remoteDataSource.logout(
        deviceId: any(named: 'deviceId'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async {});

    final currentUser = repository.getCurrentUser();
    await profileRequested.future;
    profileResponse.complete(user);
    final logout = await repository.logout(deviceId: 'device-id');
    final bLease = localDataSource.createSessionWriteLease();
    await localDataSource.saveAccessToken('account-b-token', bLease);

    expect(logout.isRight(), isTrue);
    expect((await currentUser).isLeft(), isTrue);
    expect(storedValues[AuthStorageKeys.accessToken], 'account-b-token');
    verifyNever(
      () => remoteDataSource.getMqttOtpPassword(
        cancelToken: any(named: 'cancelToken'),
        sessionStamp: any(named: 'sessionStamp'),
      ),
    );
    verifyNever(() => notificationSessionLifecycle.activateUser(user.id));
  });

  test(
    'startup profile failure clears credentials and notification owner',
    () async {
      storedValues[AuthStorageKeys.accessToken] = 'account-a-token';
      when(
        () => remoteDataSource.getCurrentUserProfile(
          cancelToken: any(named: 'cancelToken'),
          sessionStamp: any(named: 'sessionStamp'),
        ),
      ).thenThrow(ServerException('service unavailable', statusCode: 503));

      final result = await repository.getCurrentUser();

      expect(result.isLeft(), isTrue);
      expect(storedValues[AuthStorageKeys.accessToken], isNull);
      verify(() => cookieJar.deleteAll()).called(1);
      verify(() => notificationSessionLifecycle.clearSessionData()).called(1);
    },
  );

  test(
    'logout keeps credentials available until the remote request settles',
    () async {
      final remoteStarted = Completer<void>();
      final remoteResponse = Completer<void>();
      storedValues[AuthStorageKeys.accessToken] = 'current-token';

      when(
        () => remoteDataSource.logout(
          deviceId: any(named: 'deviceId'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async {
        verify(() => notificationSessionLifecycle.clearSessionData()).called(1);
        expect(
          await localDataSource.getAccessTokenForOrigin(origin),
          'current-token',
        );
        verifyNever(() => cookieJar.deleteAll());
        remoteStarted.complete();
        await remoteResponse.future;
      });

      final logout = repository.logout(deviceId: 'device-id');
      await remoteStarted.future;

      expect(storedValues[AuthStorageKeys.accessToken], 'current-token');
      expect(storedValues[AuthStorageKeys.sessionOrigin], origin);
      verifyNever(() => cookieJar.deleteAll());

      remoteResponse.complete();
      expect((await logout).isRight(), isTrue);
      expect(storedValues[AuthStorageKeys.accessToken], isNull);
      expect(storedValues[AuthStorageKeys.sessionOrigin], origin);
      verify(() => cookieJar.deleteAll()).called(1);
      // The final purge closes activation work that completed during logout.
      verify(() => notificationSessionLifecycle.clearSessionData()).called(1);
    },
  );

  test(
    'logout re-purges notification state after in-flight activation',
    () async {
      final activationStarted = Completer<void>();
      final activationGate = Completer<void>();
      final remoteLogoutStarted = Completer<void>();
      final remoteLogoutGate = Completer<void>();
      var purgeCount = 0;
      when(
        () => remoteDataSource.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => (
          accessToken: 'account-a-token',
          mqttCreds: null,
          cookieUpdates: <SessionCookieUpdate>[],
        ),
      );
      when(
        () => remoteDataSource.getCurrentUserProfile(
          cancelToken: any(named: 'cancelToken'),
          sessionStamp: any(named: 'sessionStamp'),
        ),
      ).thenAnswer((_) async => user);
      when(() => notificationSessionLifecycle.activateUser(user.id)).thenAnswer(
        (_) async {
          activationStarted.complete();
          await activationGate.future;
        },
      );
      when(() => notificationSessionLifecycle.clearSessionData()).thenAnswer((
        _,
      ) async {
        purgeCount++;
      });
      when(
        () => remoteDataSource.logout(
          deviceId: any(named: 'deviceId'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async {
        remoteLogoutStarted.complete();
        await remoteLogoutGate.future;
      });

      final login = repository.login(
        email: 'a@example.test',
        password: 'ValidPass9',
      );
      await activationStarted.future;
      final logout = repository.logout(deviceId: 'device-id');
      await remoteLogoutStarted.future;
      expect(purgeCount, 1);

      activationGate.complete();
      await Future<void>.delayed(Duration.zero);
      remoteLogoutGate.complete();

      expect((await login).isLeft(), isTrue);
      expect((await logout).isRight(), isTrue);
      expect(purgeCount, 2);
    },
  );

  test('signup can acquire a fresh session lease after logout', () async {
    when(
      () => remoteDataSource.logout(
        deviceId: any(named: 'deviceId'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => remoteDataSource.signUp(
        name: 'New User',
        email: 'new@example.test',
        password: 'ValidPass9',
      ),
    ).thenAnswer((_) async {});
    when(
      () => remoteDataSource.login(
        email: 'new@example.test',
        password: 'ValidPass9',
      ),
    ).thenAnswer(
      (_) async => (
        accessToken: 'new-access-token',
        mqttCreds: null,
        cookieUpdates: <SessionCookieUpdate>[],
      ),
    );
    when(
      () => remoteDataSource.getCurrentUserProfile(
        sessionStamp: any(named: 'sessionStamp'),
      ),
    ).thenAnswer((_) async => user);

    final logout = await repository.logout(deviceId: 'device-id');

    expect(logout.isRight(), isTrue);
    expect(localDataSource.createSessionWriteLease().origin, origin);

    final signup = await repository.signUp(
      name: 'New User',
      email: 'new@example.test',
      password: 'ValidPass9',
    );

    expect(signup.isRight(), isTrue);
    expect(storedValues[AuthStorageKeys.accessToken], 'new-access-token');
    expect(storedValues[AuthStorageKeys.sessionOrigin], origin);
  });

  test(
    'remote logout failure remains best-effort and clears locally',
    () async {
      when(
        () => remoteDataSource.logout(
          deviceId: any(named: 'deviceId'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenThrow(ServerException('server unavailable'));
      storedValues[AuthStorageKeys.accessToken] = 'current-token';

      final logout = await repository.logout(deviceId: 'device-id');

      expect(logout.isRight(), isTrue);
      expect(storedValues[AuthStorageKeys.accessToken], isNull);
      expect(storedValues[AuthStorageKeys.sessionOrigin], origin);
      verify(() => cookieJar.deleteAll()).called(1);
    },
  );

  test(
    'remote logout timeout cancels the request and clears locally',
    () async {
      final remoteResponse = Completer<void>();
      CancelToken? receivedCancelToken;
      storedValues[AuthStorageKeys.accessToken] = 'current-token';
      repository = AuthRepositoryImpl(
        remoteDataSource,
        localDataSource,
        notificationSessionLifecycle,
        remoteLogoutTimeout: const Duration(milliseconds: 20),
      );
      when(
        () => remoteDataSource.logout(
          deviceId: any(named: 'deviceId'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((invocation) {
        receivedCancelToken =
            invocation.namedArguments[#cancelToken] as CancelToken?;
        return remoteResponse.future;
      });

      final logout = await repository.logout(deviceId: 'device-id');

      expect(logout.isRight(), isTrue);
      expect(receivedCancelToken?.isCancelled, isTrue);
      expect(storedValues[AuthStorageKeys.accessToken], isNull);
      expect(storedValues[AuthStorageKeys.sessionOrigin], origin);
      verify(() => cookieJar.deleteAll()).called(1);
      remoteResponse.complete();
    },
  );

  test('logout and soft logout propagate local deletion failures', () async {
    when(
      () => remoteDataSource.logout(
        deviceId: any(named: 'deviceId'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async {});
    failTokenDeletion = true;

    final logout = await repository.logout(deviceId: 'device-id');
    final softLogout = await repository.softLogout();

    expect(logout.isLeft(), isTrue);
    expect(softLogout.isLeft(), isTrue);
    logout.fold(
      (failure) => expect(failure.message, 'Failed to clear local session'),
      (_) => fail('logout unexpectedly succeeded'),
    );
    verify(() => cookieJar.deleteAll()).called(2);
    verify(() => notificationSessionLifecycle.clearSessionData()).called(3);
  });

  test(
    'successful login activates notification ownership before returning',
    () async {
      when(
        () => remoteDataSource.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => (
          accessToken: 'access-token',
          mqttCreds: null,
          cookieUpdates: <SessionCookieUpdate>[],
        ),
      );
      when(
        () => remoteDataSource.getCurrentUserProfile(
          cancelToken: any(named: 'cancelToken'),
          sessionStamp: any(named: 'sessionStamp'),
        ),
      ).thenAnswer((_) async => user);

      final result = await repository.login(
        email: 'user@example.test',
        password: 'ValidPass9',
      );

      expect(result.isRight(), isTrue);
      verify(
        () => notificationSessionLifecycle.activateUser(user.id),
      ).called(1);
    },
  );

  test(
    'notification purge is attempted when credential deletion fails',
    () async {
      failTokenDeletion = true;

      final result = await repository.softLogout();

      expect(result.isLeft(), isTrue);
      verify(() => notificationSessionLifecycle.clearSessionData()).called(1);
    },
  );

  test('notification purge failure is propagated by soft logout', () async {
    when(
      () => notificationSessionLifecycle.clearSessionData(),
    ).thenThrow(StateError('notification storage unavailable'));

    final result = await repository.softLogout();

    expect(result.isLeft(), isTrue);
    result.fold(
      (failure) => expect(failure.message, 'Failed to clear local session'),
      (_) => fail('soft logout unexpectedly succeeded'),
    );
  });

  test(
    'late A refresh cannot overwrite or clear a newly established B session',
    () async {
      final refreshRequested = Completer<void>();
      final refreshResponse = Completer<RefreshTokenResult>();
      CancelToken? refreshCancelToken;
      when(
        () => remoteDataSource.refreshToken(
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((invocation) {
        refreshCancelToken =
            invocation.namedArguments[#cancelToken] as CancelToken?;
        refreshRequested.complete();
        return refreshResponse.future;
      });
      when(
        () => remoteDataSource.logout(
          deviceId: any(named: 'deviceId'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async {});

      final refresh = repository.refreshAccessToken();
      await refreshRequested.future;
      final logout = await repository.logout(deviceId: 'device-id');
      final bLease = localDataSource.createSessionWriteLease();
      expect(
        await localDataSource.saveAccessToken('account-b-token', bLease),
        isTrue,
      );
      final refreshUri = Uri.parse('$origin/auth/refresh');
      final lateCookies = [Cookie('refresh_token', 'late-account-a-cookie')];
      refreshResponse.complete(
        RefreshTokenResult(
          accessToken: 'late-account-a-token',
          cookieUpdates: [
            SessionCookieUpdate(uri: refreshUri, cookies: lateCookies),
          ],
        ),
      );

      expect(logout.isRight(), isTrue);
      expect(refreshCancelToken?.isCancelled, isTrue);
      expect(await refresh, isNull);
      expect(storedValues[AuthStorageKeys.accessToken], 'account-b-token');
      verify(() => cookieJar.deleteAll()).called(1);
      verifyNever(() => cookieJar.saveFromResponse(refreshUri, lateCookies));
    },
  );
}
