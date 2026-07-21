import 'dart:async';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_local_data_source.dart';

class _MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

class _MockCookieJar extends Mock implements CookieJar {}

void main() {
  late _MockFlutterSecureStorage secureStorage;
  late _MockCookieJar cookieJar;
  late AuthLocalDataSourceImpl dataSource;

  setUp(() {
    secureStorage = _MockFlutterSecureStorage();
    cookieJar = _MockCookieJar();
    dataSource = AuthLocalDataSourceImpl(secureStorage, cookieJar);
    when(
      () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async {});
  });

  test(
    'an unbound clear removes the access token, cookies, and origin',
    () async {
      when(
        () => secureStorage.delete(key: AuthStorageKeys.accessToken),
      ).thenAnswer((_) async {});
      when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
      when(
        () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
      ).thenAnswer((_) async {});

      await dataSource.clearTokens();

      verify(
        () => secureStorage.delete(key: AuthStorageKeys.accessToken),
      ).called(1);
      verify(() => cookieJar.deleteAll()).called(1);
      verify(
        () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
      ).called(1);
    },
  );

  test('a successful clear safely restores the configured origin', () async {
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => 'https://api.example.test');
    when(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).thenAnswer((_) async {});
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://api.example.test',
      ),
    ).thenAnswer((_) async {});
    await dataSource.bindSessionToOrigin('https://api.example.test');

    await dataSource.clearTokens();

    expect(
      dataSource.createSessionWriteLease().origin,
      'https://api.example.test',
    );
    expect(
      await dataSource.getBoundSessionOrigin(),
      'https://api.example.test',
    );
    verifyInOrder([
      () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
      () => cookieJar.deleteAll(),
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://api.example.test',
      ),
    ]);
  });

  test('attempts every clear and preserves the first deletion error', () async {
    final originError = StateError('origin deletion failed');
    final tokenError = StateError('access-token deletion failed');
    when(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).thenThrow(tokenError);
    when(
      () => cookieJar.deleteAll(),
    ).thenThrow(StateError('cookie deletion failed'));
    when(
      () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
    ).thenThrow(originError);

    await expectLater(dataSource.clearTokens(), throwsA(same(originError)));

    verify(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).called(1);
    verify(() => cookieJar.deleteAll()).called(1);
    verify(
      () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
    ).called(1);
  });

  test(
    'a failed token deletion cannot revive the token after restart',
    () async {
      final storedValues = <String, String>{
        AuthStorageKeys.accessToken: 'stale-access-token',
        AuthStorageKeys.sessionOrigin: 'https://api.example.test',
      };
      var accessTokenDeleteAttempts = 0;
      when(
        () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
      ).thenAnswer((_) async => storedValues[AuthStorageKeys.sessionOrigin]);
      when(
        () => secureStorage.read(key: AuthStorageKeys.accessToken),
      ).thenAnswer((_) async => storedValues[AuthStorageKeys.accessToken]);
      when(
        () => secureStorage.delete(key: AuthStorageKeys.accessToken),
      ).thenAnswer((_) async {
        accessTokenDeleteAttempts++;
        if (accessTokenDeleteAttempts == 1) {
          throw StateError('access-token deletion failed');
        }
        storedValues.remove(AuthStorageKeys.accessToken);
      });
      when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
      when(
        () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
      ).thenAnswer((_) async {
        storedValues.remove(AuthStorageKeys.sessionOrigin);
      });
      when(
        () => secureStorage.write(
          key: AuthStorageKeys.sessionOrigin,
          value: 'https://api.example.test',
        ),
      ).thenAnswer((_) async {
        storedValues[AuthStorageKeys.sessionOrigin] =
            'https://api.example.test';
      });

      await dataSource.bindSessionToOrigin('https://api.example.test');
      await expectLater(dataSource.clearTokens(), throwsStateError);

      expect(storedValues[AuthStorageKeys.accessToken], 'stale-access-token');
      expect(storedValues[AuthStorageKeys.sessionOrigin], isNull);
      expect(dataSource.createSessionWriteLease, throwsStateError);

      final restartedDataSource = AuthLocalDataSourceImpl(
        secureStorage,
        cookieJar,
      );
      expect(
        await restartedDataSource.bindSessionToOrigin(
          'https://api.example.test',
        ),
        SessionOriginBindingResult.clearedUnscopedSession,
      );
      expect(
        await restartedDataSource.getAccessTokenForOrigin(
          'https://api.example.test/users/profile',
        ),
        isNull,
      );
      expect(accessTokenDeleteAttempts, 2);
    },
  );

  test('an origin restoration failure leaves the source unbound', () async {
    final writeError = StateError('origin restoration failed');
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => 'https://api.example.test');
    when(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).thenAnswer((_) async {});
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://api.example.test',
      ),
    ).thenThrow(writeError);
    await dataSource.bindSessionToOrigin('https://api.example.test');

    await expectLater(dataSource.clearTokens(), throwsA(same(writeError)));

    expect(dataSource.createSessionWriteLease, throwsStateError);
  });

  test('a successful retry can restore origin after a failed clear', () async {
    var failTokenDeletion = true;
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => 'https://api.example.test');
    when(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).thenAnswer((_) async {
      if (failTokenDeletion) {
        throw StateError('access-token deletion failed');
      }
    });
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://api.example.test',
      ),
    ).thenAnswer((_) async {});
    await dataSource.bindSessionToOrigin('https://api.example.test');

    await expectLater(dataSource.clearTokens(), throwsStateError);
    expect(dataSource.createSessionWriteLease, throwsStateError);

    failTokenDeletion = false;
    await dataSource.clearTokens();

    expect(
      dataSource.createSessionWriteLease().origin,
      'https://api.example.test',
    );
  });

  test(
    'overlapping successful clears preserve the configured origin',
    () async {
      const origin = 'https://api.example.test';
      final storedValues = <String, String>{
        AuthStorageKeys.sessionOrigin: origin,
        AuthStorageKeys.accessToken: 'access-token',
      };
      final firstClearStarted = Completer<void>();
      final releaseFirstClear = Completer<void>();
      var originDeleteCount = 0;

      when(
        () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
      ).thenAnswer((_) async => storedValues[AuthStorageKeys.sessionOrigin]);
      when(
        () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
      ).thenAnswer((_) async {
        originDeleteCount++;
        if (originDeleteCount == 1) {
          firstClearStarted.complete();
          await releaseFirstClear.future;
        }
        storedValues.remove(AuthStorageKeys.sessionOrigin);
      });
      when(
        () => secureStorage.delete(key: AuthStorageKeys.accessToken),
      ).thenAnswer((_) async {
        storedValues.remove(AuthStorageKeys.accessToken);
      });
      when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
      when(
        () => secureStorage.write(
          key: AuthStorageKeys.sessionOrigin,
          value: origin,
        ),
      ).thenAnswer((_) async {
        storedValues[AuthStorageKeys.sessionOrigin] = origin;
      });
      await dataSource.bindSessionToOrigin(origin);

      final firstClear = dataSource.clearTokens();
      await firstClearStarted.future;
      final secondClear = dataSource.clearTokens();
      releaseFirstClear.complete();

      await firstClear;
      await secondClear;
      expect(storedValues[AuthStorageKeys.accessToken], isNull);
      expect(storedValues[AuthStorageKeys.sessionOrigin], origin);
      expect(dataSource.createSessionWriteLease().origin, origin);
    },
  );

  test('does not bind a new origin when credential cleanup fails', () async {
    final tokenError = StateError('access-token deletion failed');
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => 'https://old.example.test');
    when(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).thenThrow(tokenError);
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});

    await expectLater(
      dataSource.bindSessionToOrigin('https://new.example.test'),
      throwsA(same(tokenError)),
    );

    verify(
      () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
    ).called(1);
    verifyNever(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://new.example.test',
      ),
    );
  });

  test('clears every unscoped legacy session before binding it', () async {
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => null);
    when(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).thenAnswer((_) async {});
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://api.example.test',
      ),
    ).thenAnswer((_) async {});

    final result = await dataSource.bindSessionToOrigin(
      'https://api.example.test',
    );

    expect(result, SessionOriginBindingResult.clearedUnscopedSession);
    verifyInOrder([
      () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
      () => cookieJar.deleteAll(),
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://api.example.test',
      ),
    ]);
  });

  test('clears credentials before binding a changed origin', () async {
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => 'https://old.example.test');
    when(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).thenAnswer((_) async {});
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://new.example.test',
      ),
    ).thenAnswer((_) async {});

    final result = await dataSource.bindSessionToOrigin(
      'https://new.example.test',
    );

    expect(result, SessionOriginBindingResult.clearedForOriginChange);
    verifyInOrder([
      () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
      () => cookieJar.deleteAll(),
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://new.example.test',
      ),
    ]);
  });

  test('keeps credentials for canonically identical origins', () async {
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => 'https://API.EXAMPLE.TEST:443/old-path');
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://api.example.test',
      ),
    ).thenAnswer((_) async {});

    final result = await dataSource.bindSessionToOrigin(
      'https://api.example.test',
    );

    expect(result, SessionOriginBindingResult.unchanged);
    verifyNever(() => secureStorage.delete(key: AuthStorageKeys.accessToken));
    verifyNever(() => cookieJar.deleteAll());
    verify(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://api.example.test',
      ),
    ).called(1);
  });

  test('returns the token only for its bound origin', () async {
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => 'https://api.example.test');
    when(
      () => secureStorage.read(key: AuthStorageKeys.accessToken),
    ).thenAnswer((_) async => 'access-token');
    await dataSource.bindSessionToOrigin('https://api.example.test');

    expect(
      await dataSource.getAccessTokenForOrigin(
        'https://API.EXAMPLE.TEST:443/users/profile',
      ),
      'access-token',
    );
    expect(
      await dataSource.getAccessTokenForOrigin(
        'https://other.example.test/users/profile',
      ),
      isNull,
    );

    verify(
      () => secureStorage.read(key: AuthStorageKeys.accessToken),
    ).called(1);
  });

  test('invalid origin metadata fails closed', () async {
    var storedOrigin = 'https://api.example.test';
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => storedOrigin);
    await dataSource.bindSessionToOrigin('https://api.example.test');
    storedOrigin = 'not-an-origin';

    expect(await dataSource.getBoundSessionOrigin(), isNull);
    expect(
      await dataSource.getAccessTokenForOrigin(
        'https://api.example.test/users/profile',
      ),
      isNull,
    );
    verifyNever(() => secureStorage.read(key: AuthStorageKeys.accessToken));
  });

  test('a current lease can persist an access token', () async {
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => 'https://api.example.test');
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.accessToken,
        value: 'new-token',
      ),
    ).thenAnswer((_) async {});
    await dataSource.bindSessionToOrigin('https://api.example.test');
    final lease = dataSource.createSessionWriteLease();

    expect(await dataSource.saveAccessToken('new-token', lease), isTrue);
  });

  test('clear invalidates and removes an in-flight token write', () async {
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => 'https://api.example.test');
    await dataSource.bindSessionToOrigin('https://api.example.test');
    final lease = dataSource.createSessionWriteLease();
    final writeStarted = Completer<void>();
    final releaseWrite = Completer<void>();
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.accessToken,
        value: 'late-token',
      ),
    ).thenAnswer((_) async {
      writeStarted.complete();
      await releaseWrite.future;
    });
    when(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).thenAnswer((_) async {});
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://api.example.test',
      ),
    ).thenAnswer((_) async {});

    final save = dataSource.saveAccessToken('late-token', lease);
    await writeStarted.future;
    final clear = dataSource.clearTokens();
    releaseWrite.complete();

    expect(await save, isFalse);
    await clear;
    verify(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).called(2);
    verify(() => cookieJar.deleteAll()).called(1);
  });

  test('a concurrent binding supersedes an in-flight origin restore', () async {
    const oldOrigin = 'https://old.example.test';
    const newOrigin = 'https://new.example.test';
    final storedValues = <String, String>{
      AuthStorageKeys.sessionOrigin: oldOrigin,
      AuthStorageKeys.accessToken: 'old-token',
    };
    final restoreStarted = Completer<void>();
    final releaseRestore = Completer<void>();

    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async => storedValues[AuthStorageKeys.sessionOrigin]);
    when(
      () => secureStorage.delete(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async {
      storedValues.remove(AuthStorageKeys.sessionOrigin);
    });
    when(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).thenAnswer((_) async {
      storedValues.remove(AuthStorageKeys.accessToken);
    });
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: any(named: 'value'),
      ),
    ).thenAnswer((invocation) async {
      final origin = invocation.namedArguments[#value]! as String;
      if (origin == oldOrigin) {
        restoreStarted.complete();
        await releaseRestore.future;
      }
      storedValues[AuthStorageKeys.sessionOrigin] = origin;
    });

    await dataSource.bindSessionToOrigin(oldOrigin);
    final clear = dataSource.clearTokens();
    await restoreStarted.future;
    final bind = dataSource.bindSessionToOrigin(newOrigin);
    releaseRestore.complete();

    await clear;
    expect(await bind, SessionOriginBindingResult.clearedUnscopedSession);
    expect(storedValues[AuthStorageKeys.sessionOrigin], newOrigin);
    expect(dataSource.createSessionWriteLease().origin, newOrigin);
  });

  test('a newer binding supersedes an older queued binding', () async {
    final firstReadStarted = Completer<void>();
    final releaseFirstRead = Completer<void>();
    var readCount = 0;
    when(
      () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
    ).thenAnswer((_) async {
      readCount++;
      if (readCount == 1) {
        firstReadStarted.complete();
        await releaseFirstRead.future;
      }
      return 'https://old.example.test';
    });
    when(
      () => secureStorage.delete(key: AuthStorageKeys.accessToken),
    ).thenAnswer((_) async {});
    when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
    when(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://newest.example.test',
      ),
    ).thenAnswer((_) async {});

    final older = dataSource.bindSessionToOrigin(
      'https://intermediate.example.test',
    );
    await firstReadStarted.future;
    final newer = dataSource.bindSessionToOrigin('https://newest.example.test');
    releaseFirstRead.complete();

    expect(await older, SessionOriginBindingResult.superseded);
    expect(await newer, SessionOriginBindingResult.clearedForOriginChange);
    expect(
      dataSource.createSessionWriteLease().origin,
      'https://newest.example.test',
    );
    verifyNever(
      () => secureStorage.write(
        key: AuthStorageKeys.sessionOrigin,
        value: 'https://intermediate.example.test',
      ),
    );
  });

  test(
    'credential replacement rotates the same-origin session stamp',
    () async {
      const origin = 'https://api.example.test';
      when(
        () => secureStorage.read(key: AuthStorageKeys.sessionOrigin),
      ).thenAnswer((_) async => origin);
      when(() => cookieJar.deleteAll()).thenAnswer((_) async {});
      when(
        () => secureStorage.write(
          key: AuthStorageKeys.accessToken,
          value: 'account-b-token',
        ),
      ).thenAnswer((_) async {});

      await dataSource.bindSessionToOrigin(origin);
      final accountAStamp = dataSource.createSessionWriteLease();
      final accountBStamp = await dataSource.replaceAuthenticatedSession(
        token: 'account-b-token',
        cookieUpdates: const [],
        lease: accountAStamp,
      );

      expect(accountBStamp, isNotNull);
      expect(dataSource.isSessionWriteLeaseCurrent(accountAStamp), isFalse);
      expect(dataSource.isSessionWriteLeaseCurrent(accountBStamp!), isTrue);
    },
  );
}
