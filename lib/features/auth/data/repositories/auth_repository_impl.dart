import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/network/csrf_interceptor.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/notification_session_lifecycle.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:nexusflow_mobile/features/auth/data/models/user_model.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;
  final AuthLocalDataSource localDataSource;
  final NotificationSessionLifecycle notificationSessionLifecycle;
  final CsrfTokenManager? _csrfTokenManager;
  final Duration _remoteLogoutTimeout;
  CancelToken? _activeLoginCancelToken;
  CancelToken? _activeRefreshCancelToken;
  CancelToken? _activeSessionReadCancelToken;
  int _credentialOperationGeneration = 0;

  AuthRepositoryImpl(
    this.remoteDataSource,
    this.localDataSource,
    this.notificationSessionLifecycle, {
    CsrfTokenManager? csrfTokenManager,
    Duration remoteLogoutTimeout = const Duration(seconds: 5),
  }) : _csrfTokenManager = csrfTokenManager,
       _remoteLogoutTimeout = remoteLogoutTimeout;

  @override
  Future<Either<Failure, User>> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final operationGeneration = ++_credentialOperationGeneration;
    _cancelActiveRefresh('Superseded by sign-up');
    late SessionWriteLease lease;
    var loginStarted = false;

    try {
      lease = localDataSource.createSessionWriteLease();

      // 1. Register
      await remoteDataSource.signUp(
        name: name,
        email: email,
        password: password,
      );
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }

      // 2. Login to get the access token + MQTT credentials
      loginStarted = true;
      final loginResult = await remoteDataSource.login(
        email: email,
        password: password,
      );
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }

      // 3. Persist the access token securely
      final replacementLease = await localDataSource
          .replaceAuthenticatedSession(
            token: loginResult.accessToken,
            cookieUpdates: loginResult.cookieUpdates,
            lease: lease,
          );
      if (replacementLease == null) {
        return Left(_sessionChangedFailure());
      }
      lease = replacementLease;
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }
      _csrfTokenManager?.invalidate();

      // 4. Get User Profile
      final user = await remoteDataSource.getCurrentUserProfile(
        sessionStamp: lease,
      );
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }

      final activationFailure = await _activateNotificationSession(user.id);
      if (activationFailure != null) {
        final cleanupFailure = await _clearCredentialResponseIfCurrent(
          operationGeneration,
          lease,
        );
        return Left(cleanupFailure ?? activationFailure);
      }
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }

      // 5. Merge MQTT credentials from login response
      return Right(_mergeUserWithMqttCreds(user, loginResult.mqttCreds));
    } on ServerException catch (e) {
      if (loginStarted) {
        final cleanupFailure = await _clearCredentialResponseIfCurrent(
          operationGeneration,
          lease,
        );
        if (cleanupFailure != null) return Left(cleanupFailure);
      }
      return Left(Failure(e.message));
    } catch (_, stackTrace) {
      if (loginStarted) {
        final cleanupFailure = await _clearCredentialResponseIfCurrent(
          operationGeneration,
          lease,
        );
        if (cleanupFailure != null) return Left(cleanupFailure);
      }
      return Left(Failure('Sign-up could not be completed', stackTrace));
    }
  }

  @override
  Future<Either<Failure, User>> login({
    required String email,
    required String password,
  }) async {
    final operationGeneration = ++_credentialOperationGeneration;
    _cancelActiveRefresh('Superseded by login');
    _activeLoginCancelToken?.cancel('Superseded by a new login attempt');
    final cancelToken = CancelToken();
    _activeLoginCancelToken = cancelToken;
    late SessionWriteLease lease;
    var loginStarted = false;

    try {
      lease = localDataSource.createSessionWriteLease();
      loginStarted = true;
      final loginResult = await remoteDataSource.login(
        email: email,
        password: password,
        cancelToken: cancelToken,
      );
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }

      // Persist the access token securely
      final replacementLease = await localDataSource
          .replaceAuthenticatedSession(
            token: loginResult.accessToken,
            cookieUpdates: loginResult.cookieUpdates,
            lease: lease,
          );
      if (replacementLease == null) {
        return Left(_sessionChangedFailure());
      }
      lease = replacementLease;
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }
      _csrfTokenManager?.invalidate();

      final user = await remoteDataSource.getCurrentUserProfile(
        cancelToken: cancelToken,
        sessionStamp: lease,
      );
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }

      final activationFailure = await _activateNotificationSession(user.id);
      if (activationFailure != null) {
        final cleanupFailure = await _clearCredentialResponseIfCurrent(
          operationGeneration,
          lease,
        );
        return Left(cleanupFailure ?? activationFailure);
      }
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }

      // Merge MQTT credentials from login response
      return Right(_mergeUserWithMqttCreds(user, loginResult.mqttCreds));
    } on EmailNotVerifiedException catch (error) {
      return Left(EmailNotVerifiedFailure(error.email));
    } on ServerException catch (e) {
      if (loginStarted) {
        final cleanupFailure = await _clearCredentialResponseIfCurrent(
          operationGeneration,
          lease,
        );
        if (cleanupFailure != null) return Left(cleanupFailure);
      }
      return Left(Failure(e.message));
    } catch (_, stackTrace) {
      if (loginStarted) {
        final cleanupFailure = await _clearCredentialResponseIfCurrent(
          operationGeneration,
          lease,
        );
        if (cleanupFailure != null) return Left(cleanupFailure);
      }
      return Left(Failure('Login could not be completed', stackTrace));
    } finally {
      if (identical(_activeLoginCancelToken, cancelToken)) {
        _activeLoginCancelToken = null;
      }
    }
  }

  @override
  Future<Either<Failure, void>> cancelActiveLogin() async {
    _credentialOperationGeneration++;
    _cancelActiveRefresh('Authentication cancelled');
    _activeLoginCancelToken?.cancel('Login aborted by user');
    _activeLoginCancelToken = null;
    final failure = await _clearLocalSession(
      failureMessage: 'Failed to clear the cancelled login session',
    );
    return failure == null ? const Right(null) : Left(failure);
  }

  @override
  Future<Either<Failure, User>> getCurrentUser() async {
    final operationGeneration = _credentialOperationGeneration;
    _activeSessionReadCancelToken?.cancel('Superseded session read');
    final cancelToken = CancelToken();
    _activeSessionReadCancelToken = cancelToken;
    late final SessionWriteLease lease;
    try {
      lease = localDataSource.createSessionWriteLease();
    } on StateError catch (_, stackTrace) {
      if (identical(_activeSessionReadCancelToken, cancelToken)) {
        _activeSessionReadCancelToken = null;
      }
      return Left(Failure('No authenticated session is available', stackTrace));
    }

    try {
      // 1) Fetch slim profile.
      AppLogger.i('getCurrentUser: fetching profile');
      final user = await remoteDataSource.getCurrentUserProfile(
        cancelToken: cancelToken,
        sessionStamp: lease,
      );
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }
      AppLogger.i('getCurrentUser: profile fetched');

      // 2) Fetch fresh MQTT OTP password (required for broker auth).
      AppLogger.i('getCurrentUser: fetching mqtt otp');
      final mqttPassword = await remoteDataSource.getMqttOtpPassword(
        cancelToken: cancelToken,
        sessionStamp: lease,
      );
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }
      AppLogger.i('getCurrentUser: mqtt otp fetched');

      final userWithMqtt = user.copyWithMqtt(
        mqttUsername: user.mqttUsername ?? user.name,
        mqttPassword: mqttPassword,
      );

      if (userWithMqtt.mqttUsername == null ||
          userWithMqtt.mqttUsername!.isEmpty ||
          userWithMqtt.mqttPassword == null ||
          userWithMqtt.mqttPassword!.isEmpty) {
        final clearFailure = await _clearLocalSession(
          failureMessage: 'Failed to clear an invalid local session',
        );
        return Left(clearFailure ?? Failure('MQTT credentials are incomplete'));
      }

      final activationFailure = await _activateNotificationSession(
        userWithMqtt.id,
      );
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }
      if (activationFailure != null) {
        final cleanupFailure = await _clearLocalSession(
          failureMessage: 'Failed to clear an invalid local session',
        );
        return Left(cleanupFailure ?? activationFailure);
      }

      return Right(userWithMqtt);
    } on ServerException catch (e) {
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }
      final clearFailure = await _clearLocalSession(
        failureMessage: 'Failed to clear an invalid local session',
      );
      if (clearFailure != null) return Left(clearFailure);
      return Left(
        Failure(
          _isUnauthorized(e.statusCode)
              ? 'Session expired. Please log in again.'
              : e.message,
        ),
      );
    } catch (_, stackTrace) {
      if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
        return Left(_sessionChangedFailure());
      }
      final clearFailure = await _clearLocalSession(
        failureMessage: 'Failed to clear an invalid local session',
      );
      return Left(
        clearFailure ?? Failure('Failed to get current user', stackTrace),
      );
    } finally {
      if (identical(_activeSessionReadCancelToken, cancelToken)) {
        _activeSessionReadCancelToken = null;
      }
    }
  }

  @override
  void cancelActiveSessionRead() {
    final cancelToken = _activeSessionReadCancelToken;
    _activeSessionReadCancelToken = null;
    if (cancelToken != null && !cancelToken.isCancelled) {
      cancelToken.cancel('Session read cancelled');
    }
  }

  @override
  Future<Either<Failure, void>> logout({String? deviceId}) async {
    _credentialOperationGeneration++;
    _invalidateLocalSessionEpochs('Logout requested');
    _activeLoginCancelToken?.cancel('Login interrupted by logout');
    _activeLoginCancelToken = null;

    // Dio's auth, CSRF, and cookie interceptors load credentials
    // asynchronously. Keep the session intact until the request settles, or
    // cancel it after a short bound, so clearing cannot race request setup.
    // Notification work is independent: invalidate its epoch and purge its
    // local state before waiting for the best-effort remote logout.
    var notificationFailure = await _clearNotificationSession(
      failureMessage: 'Failed to clear local session',
    );
    final cancelToken = CancelToken();
    Failure? credentialFailure;
    try {
      await remoteDataSource
          .logout(deviceId: deviceId, cancelToken: cancelToken)
          .timeout(_remoteLogoutTimeout);
    } on TimeoutException {
      cancelToken.cancel('Remote logout timed out');
    } catch (_) {
      // Remote logout is best-effort; local deletion is authoritative.
    } finally {
      credentialFailure = await _clearAuthCredentials(
        failureMessage: 'Failed to clear local session',
      );
      // Always purge again: a notification activation that was already
      // awaiting when logout began may have completed after the first purge.
      notificationFailure = await _clearNotificationSession(
        failureMessage: 'Failed to clear local session',
      );
    }

    final localFailure = credentialFailure ?? notificationFailure;
    return localFailure == null ? const Right(null) : Left(localFailure);
  }

  @override
  Future<Either<Failure, void>> softLogout() async {
    _credentialOperationGeneration++;
    _invalidateLocalSessionEpochs('Session clearing requested');
    _activeLoginCancelToken?.cancel('Login interrupted by session clearing');
    _activeLoginCancelToken = null;
    final failure = await _clearLocalSession(
      failureMessage: 'Failed to clear local session',
    );
    return failure == null ? const Right(null) : Left(failure);
  }

  /// Attempts to refresh the access token using the HttpOnly refresh-token
  /// cookie.  Returns the new token on success, or `null` if the refresh
  /// token itself was rejected (session fully expired).
  @override
  Future<String?> refreshAccessToken() async {
    final cancelToken = CancelToken();
    _activeRefreshCancelToken?.cancel('Superseded by a newer token refresh');
    _activeRefreshCancelToken = cancelToken;
    try {
      final lease = localDataSource.createSessionWriteLease();
      final result = await remoteDataSource.refreshToken(
        cancelToken: cancelToken,
      );
      if (!localDataSource.isSessionWriteLeaseCurrent(lease)) {
        return null;
      }

      final sessionSaved = await localDataSource.saveRefreshedSession(
        token: result.accessToken,
        cookieUpdates: result.cookieUpdates,
        lease: lease,
      );
      if (!sessionSaved || !localDataSource.isSessionWriteLeaseCurrent(lease)) {
        return null;
      }

      // An isolated refresh may rotate the CSRF cookie. Force the shared
      // manager to bootstrap from the newly committed session next time.
      _csrfTokenManager?.invalidate();
      return result.accessToken;
    } on ServerException catch (e) {
      AppLogger.e(
        'Access-token refresh failed with status '
        '${e.statusCode ?? 'unavailable'}',
      );
      return null;
    } catch (_) {
      AppLogger.e('Access-token refresh failed unexpectedly');
      return null;
    } finally {
      if (identical(_activeRefreshCancelToken, cancelToken)) {
        _activeRefreshCancelToken = null;
      }
    }
  }

  /// Merges MQTT credentials from the login response into the User model.
  User _mergeUserWithMqttCreds(
    UserModel user,
    Map<String, dynamic>? mqttCreds,
  ) {
    if (mqttCreds == null) return user;
    return user.copyWithMqtt(
      mqttUsername: mqttCreds['username'] as String?,
      mqttPassword: mqttCreds['password'] as String?,
      mqttClientId: mqttCreds['clientId'] as String?,
    );
  }

  bool _isUnauthorized(int? statusCode) {
    return statusCode == 401 || statusCode == 403;
  }

  bool _isCredentialOperationCurrent(
    int operationGeneration,
    SessionWriteLease lease,
  ) {
    return operationGeneration == _credentialOperationGeneration &&
        localDataSource.isSessionWriteLeaseCurrent(lease);
  }

  Failure _sessionChangedFailure() =>
      Failure('Authentication was cancelled or the session changed');

  Future<Failure?> _clearCredentialResponseIfCurrent(
    int operationGeneration,
    SessionWriteLease lease,
  ) {
    if (!_isCredentialOperationCurrent(operationGeneration, lease)) {
      return Future<Failure?>.value();
    }
    return _clearLocalSession(
      failureMessage: 'Failed to clear an incomplete authentication session',
    );
  }

  Future<Failure?> _clearLocalSession({required String failureMessage}) async {
    _invalidateLocalSessionEpochs('Local session clearing');
    final credentialFailure = await _clearAuthCredentials(
      failureMessage: failureMessage,
    );

    // Notification state has an independent persistence stack. Always attempt
    // its purge even if secure token or cookie deletion failed.
    final notificationFailure = await _clearNotificationSession(
      failureMessage: failureMessage,
    );

    return credentialFailure ?? notificationFailure;
  }

  void _invalidateLocalSessionEpochs(String reason) {
    _csrfTokenManager?.invalidate();
    _cancelActiveRefresh(reason);
    cancelActiveSessionRead();
  }

  void _cancelActiveRefresh(String reason) {
    final cancelToken = _activeRefreshCancelToken;
    _activeRefreshCancelToken = null;
    if (cancelToken != null && !cancelToken.isCancelled) {
      cancelToken.cancel(reason);
    }
  }

  Future<Failure?> _clearAuthCredentials({
    required String failureMessage,
  }) async {
    try {
      await localDataSource.clearTokens();
      return null;
    } catch (_, stackTrace) {
      return Failure(failureMessage, stackTrace);
    }
  }

  Future<Failure?> _clearNotificationSession({
    required String failureMessage,
  }) async {
    try {
      await notificationSessionLifecycle.clearSessionData();
      return null;
    } catch (_, stackTrace) {
      return Failure(failureMessage, stackTrace);
    }
  }

  Future<Failure?> _activateNotificationSession(String userId) async {
    try {
      await notificationSessionLifecycle.activateUser(userId);
      return null;
    } catch (_, stackTrace) {
      return Failure(
        'Failed to prepare local notification data for this account',
        stackTrace,
      );
    }
  }

  @override
  Future<Either<Failure, void>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    try {
      await remoteDataSource.resetPassword(
        email: email,
        otp: otp,
        newPassword: newPassword,
      );
      return const Right(null);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }

  @override
  Future<Either<Failure, void>> forgotPassword(String email) async {
    try {
      await remoteDataSource.forgotPassword(email);
      return const Right(null);
    } on EmailNotVerifiedException catch (e) {
      return Left(EmailNotVerifiedFailure(e.email));
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }
}
