import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nexusflow_mobile/core/network/session_origin.dart';

/// Keys used to persist auth tokens in [FlutterSecureStorage].
class AuthStorageKeys {
  AuthStorageKeys._();

  static const String accessToken = 'auth_access_token';
  static const String sessionOrigin = 'auth_session_origin';
}

enum SessionOriginBindingResult {
  unchanged,
  clearedUnscopedSession,
  clearedForOriginChange,
  superseded,
}

/// Capability captured before a login or refresh request starts.
///
/// It becomes invalid as soon as the session is cleared or an origin binding
/// is requested, preventing a late network response from restoring a token.
final class SessionWriteLease {
  const SessionWriteLease._({required this.origin, required this.generation});

  final String origin;
  final int generation;
}

/// Cookies produced by an isolated, session-bound authentication request.
///
/// They are committed to the shared jar only while the request's
/// [SessionWriteLease] is still current.
final class SessionCookieUpdate {
  const SessionCookieUpdate({required this.uri, required this.cookies});

  final Uri uri;
  final List<Cookie> cookies;
}

/// Contract for persisting and clearing the local authenticated session.
abstract interface class AuthLocalDataSource {
  /// Returns the stored access token only when it is scoped to [requestUrl].
  Future<String?> getAccessTokenForOrigin(String requestUrl);

  /// Returns the canonical origin currently authorized to use the session.
  Future<String?> getBoundSessionOrigin();

  /// Captures the current origin and session generation for a credential
  /// request that is about to start.
  SessionWriteLease createSessionWriteLease();

  /// Whether [lease] still targets the active origin and generation.
  bool isSessionWriteLeaseCurrent(SessionWriteLease lease);

  /// Persists [token] only if [lease] is still current.
  ///
  /// Returns `false` when logout, session clearing, or origin rebinding
  /// invalidated the request while it was in flight.
  Future<bool> saveAccessToken(String token, SessionWriteLease lease);

  /// Atomically commits a refreshed access token and any rotated cookies while
  /// [lease] still identifies the active session.
  Future<bool> saveRefreshedSession({
    required String token,
    required List<SessionCookieUpdate> cookieUpdates,
    required SessionWriteLease lease,
  });

  /// Replaces any previous session cookies and stores newly authenticated
  /// credentials only while [lease] remains current.
  Future<SessionWriteLease?> replaceAuthenticatedSession({
    required String token,
    required List<SessionCookieUpdate> cookieUpdates,
    required SessionWriteLease lease,
  });

  /// Removes the access token and every persisted session cookie.
  ///
  /// The persisted origin is invalidated first and restored only after every
  /// credential deletion succeeds, so a new authentication request can reuse
  /// the configured API origin without making partially cleared credentials
  /// accessible.
  Future<void> clearTokens();

  /// Associates the persisted token and cookies with [apiBaseUrl].
  ///
  /// Existing credentials are cleared when the origin changes. Credentials
  /// from a version without origin metadata are also cleared, because their
  /// destination cannot be proven.
  Future<SessionOriginBindingResult> bindSessionToOrigin(String apiBaseUrl);
}

class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  AuthLocalDataSourceImpl(this._secureStorage, this._cookieJar);

  final FlutterSecureStorage _secureStorage;
  final CookieJar _cookieJar;
  Future<void> _sessionMutationTail = Future<void>.value();
  String? _configuredOrigin;
  String? _boundOrigin;
  int _requestedGeneration = 0;

  @override
  Future<String?> getAccessTokenForOrigin(String requestUrl) async {
    String requestOrigin;
    try {
      requestOrigin = SessionOrigin.canonicalize(requestUrl);
    } on FormatException {
      return null;
    }
    final storedOrigin = await getBoundSessionOrigin();
    if (storedOrigin == null || storedOrigin != requestOrigin) return null;
    return _secureStorage.read(key: AuthStorageKeys.accessToken);
  }

  @override
  Future<String?> getBoundSessionOrigin() async {
    final expectedOrigin = _boundOrigin;
    if (expectedOrigin == null) return null;

    final storedOrigin = await _secureStorage.read(
      key: AuthStorageKeys.sessionOrigin,
    );
    if (storedOrigin == null || storedOrigin.trim().isEmpty) return null;
    try {
      final canonicalStoredOrigin = SessionOrigin.canonicalize(storedOrigin);
      return canonicalStoredOrigin == expectedOrigin ? expectedOrigin : null;
    } on FormatException {
      return null;
    }
  }

  @override
  SessionWriteLease createSessionWriteLease() {
    final origin = _boundOrigin;
    if (origin == null) {
      throw StateError('The authenticated session has no bound API origin.');
    }
    return SessionWriteLease._(
      origin: origin,
      generation: _requestedGeneration,
    );
  }

  @override
  bool isSessionWriteLeaseCurrent(SessionWriteLease lease) => _isCurrent(lease);

  @override
  Future<bool> saveAccessToken(String token, SessionWriteLease lease) =>
      _enqueueSessionMutation(() async {
        if (!_isCurrent(lease)) return false;

        await _secureStorage.write(
          key: AuthStorageKeys.accessToken,
          value: token,
        );

        // A clear/rebind can be requested while the platform write is
        // awaiting. Remove that just-written token before allowing the queued
        // invalidation to continue.
        if (!_isCurrent(lease)) {
          await _secureStorage.delete(key: AuthStorageKeys.accessToken);
          return false;
        }
        return true;
      });

  @override
  Future<bool> saveRefreshedSession({
    required String token,
    required List<SessionCookieUpdate> cookieUpdates,
    required SessionWriteLease lease,
  }) => _enqueueSessionMutation(() async {
    if (!_isCurrent(lease)) return false;

    for (final update in cookieUpdates) {
      await _cookieJar.saveFromResponse(update.uri, update.cookies);
      if (!_isCurrent(lease)) {
        await _cookieJar.deleteAll();
        return false;
      }
    }

    await _secureStorage.write(key: AuthStorageKeys.accessToken, value: token);
    if (!_isCurrent(lease)) {
      await _secureStorage.delete(key: AuthStorageKeys.accessToken);
      await _cookieJar.deleteAll();
      return false;
    }
    return true;
  });

  @override
  Future<SessionWriteLease?> replaceAuthenticatedSession({
    required String token,
    required List<SessionCookieUpdate> cookieUpdates,
    required SessionWriteLease lease,
  }) => _enqueueSessionMutation(() async {
    if (!_isCurrent(lease)) return null;

    await _cookieJar.deleteAll();
    if (!_isCurrent(lease)) return null;

    for (final update in cookieUpdates) {
      await _cookieJar.saveFromResponse(update.uri, update.cookies);
      if (!_isCurrent(lease)) {
        await _cookieJar.deleteAll();
        return null;
      }
    }

    await _secureStorage.write(key: AuthStorageKeys.accessToken, value: token);
    if (!_isCurrent(lease)) {
      await _secureStorage.delete(key: AuthStorageKeys.accessToken);
      await _cookieJar.deleteAll();
      return null;
    }

    // A successful credential replacement establishes a new session
    // incarnation even when the API origin is unchanged. Every request stamp
    // captured before login/register becomes stale immediately.
    final replacementGeneration = ++_requestedGeneration;
    return SessionWriteLease._(
      origin: lease.origin,
      generation: replacementGeneration,
    );
  });

  @override
  Future<SessionOriginBindingResult> bindSessionToOrigin(String apiBaseUrl) {
    final bindingGeneration = ++_requestedGeneration;
    _boundOrigin = null;
    return _enqueueSessionMutation(
      () => _bindSessionToOrigin(apiBaseUrl, bindingGeneration),
    );
  }

  Future<SessionOriginBindingResult> _bindSessionToOrigin(
    String apiBaseUrl,
    int bindingGeneration,
  ) async {
    // Canonicalize before reading or mutating credentials. Callers supply an
    // AppEnvironment-validated URL; this is a final fail-closed boundary.
    final currentOrigin = SessionOrigin.canonicalize(apiBaseUrl);
    final storedOrigin = await _secureStorage.read(
      key: AuthStorageKeys.sessionOrigin,
    );
    if (bindingGeneration != _requestedGeneration) {
      return SessionOriginBindingResult.superseded;
    }

    if (storedOrigin == null || storedOrigin.trim().isEmpty) {
      await _clearTokensUnsafe();
      if (bindingGeneration != _requestedGeneration) {
        return SessionOriginBindingResult.superseded;
      }
      await _writeSessionOrigin(currentOrigin);
      if (bindingGeneration != _requestedGeneration) {
        return SessionOriginBindingResult.superseded;
      }
      _configuredOrigin = currentOrigin;
      _boundOrigin = currentOrigin;
      return SessionOriginBindingResult.clearedUnscopedSession;
    }

    String? canonicalStoredOrigin;
    try {
      canonicalStoredOrigin = SessionOrigin.canonicalize(storedOrigin);
    } on FormatException {
      // Invalid scope metadata cannot safely authorize reuse of a session.
    }

    if (canonicalStoredOrigin != currentOrigin) {
      await _clearTokensUnsafe();
      if (bindingGeneration != _requestedGeneration) {
        return SessionOriginBindingResult.superseded;
      }
      await _writeSessionOrigin(currentOrigin);
      if (bindingGeneration != _requestedGeneration) {
        return SessionOriginBindingResult.superseded;
      }
      _configuredOrigin = currentOrigin;
      _boundOrigin = currentOrigin;
      return SessionOriginBindingResult.clearedForOriginChange;
    }

    if (storedOrigin != currentOrigin) {
      await _writeSessionOrigin(currentOrigin);
      if (bindingGeneration != _requestedGeneration) {
        return SessionOriginBindingResult.superseded;
      }
    }
    _configuredOrigin = currentOrigin;
    _boundOrigin = currentOrigin;
    return SessionOriginBindingResult.unchanged;
  }

  @override
  Future<void> clearTokens() {
    // Configuration is non-authorizing state. Keep it across failed and
    // overlapping clears so a later successful clear can prepare the next
    // login without re-enabling credentials that were not fully removed.
    final originToRestore = _configuredOrigin;
    final clearGeneration = ++_requestedGeneration;
    _boundOrigin = null;
    return _enqueueSessionMutation(
      () =>
          _clearTokensAndRestoreOriginUnsafe(originToRestore, clearGeneration),
    );
  }

  Future<void> _clearTokensAndRestoreOriginUnsafe(
    String? originToRestore,
    int clearGeneration,
  ) async {
    await _clearTokensUnsafe();

    if (originToRestore == null || clearGeneration != _requestedGeneration) {
      return;
    }

    // Keep the data source unbound until the marker is durably restored. A
    // write failure therefore cannot leave this instance authorizing tokens.
    await _writeSessionOrigin(originToRestore);

    // Binding requests invalidate generations immediately, including while a
    // platform storage write is in flight. Remove the superseded marker before
    // the newer queued binding inspects persistent state.
    if (clearGeneration != _requestedGeneration) {
      await _secureStorage.delete(key: AuthStorageKeys.sessionOrigin);
      return;
    }

    _boundOrigin = originToRestore;
  }

  Future<void> _clearTokensUnsafe() async {
    Object? firstError;
    StackTrace? firstStackTrace;

    // Invalidate the scope first. If the process stops before a token that
    // failed deletion can be retried, the next launch still cannot authorize
    // that token for any API origin.
    try {
      await _secureStorage.delete(key: AuthStorageKeys.sessionOrigin);
    } catch (error, stackTrace) {
      firstError = error;
      firstStackTrace = stackTrace;
    }

    try {
      await _secureStorage.delete(key: AuthStorageKeys.accessToken);
    } catch (error, stackTrace) {
      firstError ??= error;
      firstStackTrace ??= stackTrace;
    }

    try {
      await _cookieJar.deleteAll();
    } catch (error, stackTrace) {
      firstError ??= error;
      firstStackTrace ??= stackTrace;
    }

    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstStackTrace!);
    }
  }

  Future<void> _writeSessionOrigin(String origin) =>
      _secureStorage.write(key: AuthStorageKeys.sessionOrigin, value: origin);

  bool _isCurrent(SessionWriteLease lease) =>
      lease.generation == _requestedGeneration && lease.origin == _boundOrigin;

  Future<T> _enqueueSessionMutation<T>(Future<T> Function() action) {
    final operation = _sessionMutationTail.then((_) => action());
    _sessionMutationTail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return operation;
  }
}
