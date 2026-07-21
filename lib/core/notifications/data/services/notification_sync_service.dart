import 'dart:async';

import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/notifications/data/datasources/notification_remote_data_source.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_local_store.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/notification_interaction.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

class NotificationSyncService {
  NotificationSyncService({
    required NotificationLocalStore localStore,
    required NotificationRemoteDataSource remoteDataSource,
    DateTime Function()? now,
  }) : _localStore = localStore,
       _remoteDataSource = remoteDataSource,
       _now = now ?? DateTime.now;

  static const Duration recoveryGapThreshold = Duration(minutes: 2);
  static const int recoveryPageSize = 50;

  final NotificationLocalStore _localStore;
  final NotificationRemoteDataSource _remoteDataSource;
  final DateTime Function() _now;

  int _sessionGeneration = 0;
  CancelToken _sessionCancelToken = CancelToken();
  String? _activeUserId;
  int? _receiptFlushGeneration;
  int? _handledFlushGeneration;
  int? _recoveryGeneration;

  Future<bool> persistIncomingNotification(
    PushNotification notification, {
    DateTime? receivedAt,
  }) async {
    final userId = _activeUserId;
    final generation = _sessionGeneration;
    final cancelToken = _sessionCancelToken;
    if (userId == null || notification.userId?.trim() != userId) return false;

    final accepted = await _localStore.persistReceivedNotification(
      notification,
      receivedAt: receivedAt ?? _now(),
    );
    return accepted && _isActiveSessionCurrent(generation, cancelToken, userId);
  }

  Future<bool> storePendingIntent(NotificationInteraction interaction) async {
    final userId = _activeUserId;
    final generation = _sessionGeneration;
    final cancelToken = _sessionCancelToken;
    if (userId == null || interaction.notification.userId?.trim() != userId) {
      return false;
    }
    final stored = await _localStore.storePendingIntent(interaction);
    return stored && _isActiveSessionCurrent(generation, cancelToken, userId);
  }

  Future<void> clearPendingIntent() {
    if (_activeUserId == null) return Future<void>.value();
    return _localStore.clearPendingIntent();
  }

  Future<PendingNotificationIntent?> getPendingIntent() async {
    final userId = _activeUserId;
    if (userId == null) return null;
    final generation = _sessionGeneration;
    final cancelToken = _sessionCancelToken;
    final pending = await _localStore.getPendingIntent();
    return _isActiveSessionCurrent(generation, cancelToken, userId)
        ? pending
        : null;
  }

  Future<void> markHandledOrQueue(String notificationId) async {
    final userId = _activeUserId;
    if (userId == null) return;
    final generation = _sessionGeneration;
    final cancelToken = _sessionCancelToken;
    try {
      if (!_isActiveSessionCurrent(generation, cancelToken, userId)) return;
      await _remoteDataSource.markHandled(
        notificationId,
        cancelToken: cancelToken,
      );
      AppLogger.i('Notification marked handled');
    } catch (_, stackTrace) {
      AppLogger.e(
        'Queueing notification handled retry',
        stackTrace: stackTrace,
      );
      if (_isActiveSessionCurrent(generation, cancelToken, userId)) {
        await _localStore.enqueueHandled(notificationId);
      }
    }
  }

  Future<void> flushPendingReceipts() async {
    final userId = _activeUserId;
    if (userId == null) return;
    final generation = _sessionGeneration;
    final cancelToken = _sessionCancelToken;
    if (_receiptFlushGeneration == generation) return;
    _receiptFlushGeneration = generation;

    try {
      final pending = await _localStore.pendingReceipts();
      if (pending.isEmpty) return;

      final grouped = <String, List<PendingNotificationReceipt>>{};
      for (final receipt in pending) {
        final key = receipt.receivedAt.toUtc().toIso8601String();
        grouped.putIfAbsent(key, () => []).add(receipt);
      }

      for (final group in grouped.entries) {
        if (!_isActiveSessionCurrent(generation, cancelToken, userId)) return;
        final receivedAt = DateTime.parse(group.key).toUtc();
        final notificationIds = group.value
            .map((receipt) => receipt.notificationId)
            .toList(growable: false);
        await _remoteDataSource.recordReceipts(
          notificationIds: notificationIds,
          receivedAt: receivedAt,
          cancelToken: cancelToken,
        );
        if (!_isActiveSessionCurrent(generation, cancelToken, userId)) return;
        await _localStore.markReceiptsSent(group.value);
        AppLogger.i('Notification receipts flushed: ${notificationIds.length}');
      }
    } catch (_, stackTrace) {
      AppLogger.e(
        'Notification receipt flush failed; will retry later',
        stackTrace: stackTrace,
      );
    } finally {
      if (_receiptFlushGeneration == generation) {
        _receiptFlushGeneration = null;
      }
    }
  }

  Future<void> flushPendingHandled() async {
    final userId = _activeUserId;
    if (userId == null) return;
    final generation = _sessionGeneration;
    final cancelToken = _sessionCancelToken;
    if (_handledFlushGeneration == generation) return;
    _handledFlushGeneration = generation;

    try {
      final pending = await _localStore.pendingHandled();
      for (final item in pending) {
        if (!_isActiveSessionCurrent(generation, cancelToken, userId)) return;
        try {
          await _remoteDataSource.markHandled(
            item.notificationId,
            cancelToken: cancelToken,
          );
          if (!_isActiveSessionCurrent(generation, cancelToken, userId)) return;
          await _localStore.markHandledSent(item);
        } on ServerException catch (_, stackTrace) {
          AppLogger.e('Pending handled flush failed', stackTrace: stackTrace);
        }
      }
    } finally {
      if (_handledFlushGeneration == generation) {
        _handledFlushGeneration = null;
      }
    }
  }

  Future<void> recordAppInactive() async {
    final activeUserId = _activeUserId;
    if (activeUserId == null) return;
    final generation = _sessionGeneration;
    final cancelToken = _sessionCancelToken;
    final userId = await _localStore.getActiveUserId();
    if (userId != activeUserId ||
        !_isActiveSessionCurrent(generation, cancelToken, activeUserId)) {
      return;
    }
    await _localStore.saveLastActiveAt(_now(), expectedUserId: userId);
  }

  Future<void> syncOnAuthenticatedResume() async {
    await flushPendingReceipts();
    await flushPendingHandled();
    await recoverMissedNotificationsIfNeeded();
  }

  Future<void> recoverMissedNotificationsIfNeeded({
    Duration minimumGap = recoveryGapThreshold,
  }) async {
    final activeUserId = _activeUserId;
    if (activeUserId == null) return;
    final generation = _sessionGeneration;
    final cancelToken = _sessionCancelToken;
    if (_recoveryGeneration == generation) return;
    _recoveryGeneration = generation;

    final now = _now().toUtc();
    try {
      final userId = await _localStore.getActiveUserId();
      if (userId != activeUserId ||
          !_isActiveSessionCurrent(generation, cancelToken, activeUserId)) {
        return;
      }
      final lastActiveAt = await _localStore.getLastActiveAt();
      if (!_isActiveSessionCurrent(generation, cancelToken, activeUserId)) {
        return;
      }
      if (lastActiveAt == null) {
        await _localStore.saveLastActiveAt(now, expectedUserId: userId);
        return;
      }

      final gap = now.difference(lastActiveAt);
      if (gap < minimumGap) {
        await _localStore.saveLastActiveAt(now, expectedUserId: userId);
        return;
      }

      var page = 1;
      while (true) {
        if (!_isActiveSessionCurrent(generation, cancelToken, activeUserId)) {
          return;
        }
        final historyPage = await _remoteDataSource.getNotificationHistory(
          since: lastActiveAt,
          limit: recoveryPageSize,
          page: page,
          cancelToken: cancelToken,
        );
        if (!_isActiveSessionCurrent(generation, cancelToken, activeUserId)) {
          return;
        }

        for (final notification in historyPage.items) {
          if (!_isActiveSessionCurrent(generation, cancelToken, activeUserId)) {
            return;
          }
          await _localStore.upsertNotification(notification);
        }

        if (!historyPage.hasMore || historyPage.items.isEmpty) break;
        page += 1;
      }

      if (!_isActiveSessionCurrent(generation, cancelToken, activeUserId)) {
        return;
      }
      await _localStore.saveLastSuccessfulSyncAt(now, expectedUserId: userId);
      await _localStore.saveLastActiveAt(now, expectedUserId: userId);
      AppLogger.i('Notification recovery completed from $lastActiveAt');
    } catch (_, stackTrace) {
      AppLogger.e(
        'Notification recovery failed; last_active_at preserved for retry',
        stackTrace: stackTrace,
      );
    } finally {
      if (_recoveryGeneration == generation) {
        _recoveryGeneration = null;
      }
    }
  }

  /// Invalidates in-flight work and activates storage for one authenticated
  /// user. Returns whether data of unknown/different ownership was purged.
  Future<bool> activateUser(String userId) async {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      throw ArgumentError.value(userId, 'userId', 'must not be empty');
    }
    _advanceSessionGeneration('Notification user changed');
    final generation = _sessionGeneration;
    final cancelToken = _sessionCancelToken;
    final changed = await _localStore.activateUser(normalizedUserId);
    if (!_isGenerationCurrent(generation, cancelToken)) {
      throw StateError('Notification session activation was superseded.');
    }
    _activeUserId = normalizedUserId;
    return changed;
  }

  /// Invalidates in-flight work before removing all local notification state.
  Future<void> clearSessionData() async {
    _advanceSessionGeneration('Authenticated session ended');
    await _localStore.clearAll();
  }

  void _advanceSessionGeneration(String reason) {
    // This in-memory capability, not the persisted marker, authorizes all
    // foreground notification work. Revoke it before any async cleanup.
    _activeUserId = null;
    _sessionGeneration++;
    _sessionCancelToken.cancel(reason);
    _sessionCancelToken = CancelToken();
  }

  bool _isGenerationCurrent(int generation, CancelToken cancelToken) {
    return generation == _sessionGeneration &&
        identical(cancelToken, _sessionCancelToken) &&
        !cancelToken.isCancelled;
  }

  bool _isActiveSessionCurrent(
    int generation,
    CancelToken cancelToken,
    String userId,
  ) {
    return _activeUserId == userId &&
        _isGenerationCurrent(generation, cancelToken);
  }
}
