import 'dart:math';

import 'package:hive/hive.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_notification_payload_model.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_storage_bootstrap.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/notification_interaction.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification.dart';

class NotificationLocalStore {
  NotificationLocalStore({
    HiveInterface? hive,
    bool initializeHive = true,
    String boxPrefix = '',
    String Function()? sessionGenerationFactory,
    Future<void> Function(NotificationLocalWriteKind kind)? beforeWrite,
  }) : _hive = hive ?? Hive,
       _initializeHive = initializeHive,
       _boxPrefix = boxPrefix,
       _sessionGenerationFactory =
           sessionGenerationFactory ?? _defaultSessionGeneration,
       _beforeWrite = beforeWrite;

  static const String inboxBoxName = 'nexusflow_notifications_inbox';
  static const String receiptsBoxName = 'nexusflow_notification_receipts';
  static const String handledBoxName = 'nexusflow_notification_handled';
  static const String metadataBoxName = 'nexusflow_notification_metadata';

  static const String lastActiveAtKey = 'last_active_at';
  static const String lastSuccessfulSyncAtKey = 'last_successful_sync_at';
  static const String pendingIntentKey = 'pending_intent';
  static const String activeUserIdKey = 'active_user_id';
  static const String activeSessionKey = 'active_session';

  static final Random _secureRandom = Random.secure();
  static int _generationCounter = 0;

  final HiveInterface _hive;
  final bool _initializeHive;
  final String _boxPrefix;
  final String Function() _sessionGenerationFactory;
  final Future<void> Function(NotificationLocalWriteKind kind)? _beforeWrite;
  bool _initialized = false;
  Future<void> _lifecycleMutationTail = Future<void>.value();

  Future<void> initialize() async {
    if (_initialized) return;
    if (_initializeHive) {
      await NotificationStorageBootstrap.ensureInitialized();
    }
    _initialized = true;
  }

  Future<bool> persistReceivedNotification(
    PushNotification notification, {
    DateTime? receivedAt,
  }) async {
    final timestamp = (receivedAt ?? DateTime.now()).toUtc();
    final accepted = await upsertNotification(
      notification,
      receivedAt: timestamp,
      receiptSent: false,
    );
    if (!accepted) return false;
    return enqueueReceipt(
      notification.id,
      userId: notification.userId!,
      receivedAt: timestamp,
    );
  }

  Future<bool> upsertNotification(
    PushNotification notification, {
    DateTime? receivedAt,
    bool? receiptSent,
  }) async {
    final session = await _activeSessionForUser(notification.userId);
    if (session == null) return false;

    final box = await _openBox(_inboxBoxName);
    final recordKey = _scopedKey(session, notification.id);
    final existing = _asStringMap(box.get(recordKey));
    final existingReceivedAt = _firstString(existing, const ['received_at']);
    final existingReceiptSent = existing['receipt_sent'];
    final model = PushNotificationPayloadModel.fromEntity(notification);

    return _putForSession(
      box: box,
      key: recordKey,
      session: session,
      kind: NotificationLocalWriteKind.inbox,
      value: {
        ...existing,
        ...model.toMap(),
        'notification_id': notification.id,
        'user_id': session.userId,
        'session_generation': session.generation,
        'received_at':
            receivedAt?.toUtc().toIso8601String() ?? existingReceivedAt,
        'receipt_sent': receiptSent ?? existingReceiptSent ?? false,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<List<PushNotificationPayloadModel>> getInboxNotifications() async {
    final session = await _getActiveSession();
    if (session == null) return const [];
    final box = await _openBox(_inboxBoxName);
    return box.values
        .map(_asStringMap)
        .where((value) => _recordBelongsToSession(value, session))
        .map(PushNotificationPayloadModel.fromMap)
        .toList(growable: false);
  }

  Future<bool> enqueueReceipt(
    String notificationId, {
    required String userId,
    required DateTime receivedAt,
  }) async {
    final session = await _activeSessionForUser(userId);
    if (session == null) return false;
    final box = await _openBox(_receiptsBoxName);
    return _putForSession(
      box: box,
      key: _scopedKey(session, notificationId),
      session: session,
      kind: NotificationLocalWriteKind.receipt,
      value: {
        'notification_id': notificationId,
        'user_id': session.userId,
        'session_generation': session.generation,
        'received_at': receivedAt.toUtc().toIso8601String(),
        'receipt_sent': false,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<List<PendingNotificationReceipt>> pendingReceipts() async {
    final session = await _getActiveSession();
    if (session == null) return const [];
    final box = await _openBox(_receiptsBoxName);
    return box
        .toMap()
        .entries
        .expand((entry) {
          final value = _asStringMap(entry.value);
          if (value['receipt_sent'] == true) {
            return const <PendingNotificationReceipt>[];
          }
          if (!_recordBelongsToSession(value, session)) {
            return const <PendingNotificationReceipt>[];
          }
          final notificationId = _firstString(value, const ['notification_id']);
          final receivedAtText = _firstString(value, const ['received_at']);
          final receivedAt = receivedAtText == null
              ? null
              : DateTime.tryParse(receivedAtText)?.toUtc();
          if (notificationId == null || receivedAt == null) {
            return const <PendingNotificationReceipt>[];
          }
          return [
            PendingNotificationReceipt(
              key: entry.key,
              notificationId: notificationId,
              receivedAt: receivedAt,
            ),
          ];
        })
        .toList(growable: false);
  }

  Future<void> markReceiptsSent(
    Iterable<PendingNotificationReceipt> receipts,
  ) async {
    final session = await _getActiveSession();
    if (session == null) return;
    final receiptBox = await _openBox(_receiptsBoxName);
    final inboxBox = await _openBox(_inboxBoxName);
    final sentAt = DateTime.now().toUtc().toIso8601String();

    for (final receipt in receipts) {
      final receiptRecord = _asStringMap(receiptBox.get(receipt.key));
      if (!_recordBelongsToSession(receiptRecord, session)) continue;
      final receiptUpdated = await _putForSession(
        box: receiptBox,
        key: receipt.key,
        session: session,
        kind: NotificationLocalWriteKind.receipt,
        value: {...receiptRecord, 'receipt_sent': true, 'sent_at': sentAt},
      );
      if (!receiptUpdated) return;

      final notificationRecord = _asStringMap(
        inboxBox.get(_scopedKey(session, receipt.notificationId)),
      );
      if (_recordBelongsToSession(notificationRecord, session)) {
        await _putForSession(
          box: inboxBox,
          key: _scopedKey(session, receipt.notificationId),
          session: session,
          kind: NotificationLocalWriteKind.inbox,
          value: {
            ...notificationRecord,
            'receipt_sent': true,
            'receipt_sent_at': sentAt,
          },
        );
      }
    }
  }

  Future<void> enqueueHandled(String notificationId) async {
    final session = await _getActiveSession();
    if (session == null) return;
    final box = await _openBox(_handledBoxName);
    await _putForSession(
      box: box,
      key: _scopedKey(session, notificationId),
      session: session,
      kind: NotificationLocalWriteKind.handled,
      value: {
        'notification_id': notificationId,
        'user_id': session.userId,
        'session_generation': session.generation,
        'handled_sent': false,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<List<PendingHandledNotification>> pendingHandled() async {
    final session = await _getActiveSession();
    if (session == null) return const [];
    final box = await _openBox(_handledBoxName);
    return box
        .toMap()
        .entries
        .expand((entry) {
          final value = _asStringMap(entry.value);
          if (value['handled_sent'] == true) {
            return const <PendingHandledNotification>[];
          }
          if (!_recordBelongsToSession(value, session)) {
            return const <PendingHandledNotification>[];
          }
          final notificationId = _firstString(value, const ['notification_id']);
          if (notificationId == null) {
            return const <PendingHandledNotification>[];
          }
          return [
            PendingHandledNotification(
              key: entry.key,
              notificationId: notificationId,
            ),
          ];
        })
        .toList(growable: false);
  }

  Future<void> markHandledSent(PendingHandledNotification pending) async {
    final session = await _getActiveSession();
    if (session == null) return;
    final box = await _openBox(_handledBoxName);
    final existing = _asStringMap(box.get(pending.key));
    if (!_recordBelongsToSession(existing, session)) return;
    await _putForSession(
      box: box,
      key: pending.key,
      session: session,
      kind: NotificationLocalWriteKind.handled,
      value: {
        ...existing,
        'handled_sent': true,
        'sent_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<bool> storePendingIntent(
    NotificationInteraction interaction, {
    DateTime? storedAt,
  }) async {
    final session = await _activeSessionForUser(
      interaction.notification.userId,
    );
    if (session == null) return false;
    final metadataBox = await _openBox(_metadataBoxName);
    return _putForSession(
      box: metadataBox,
      key: _scopedKey(session, pendingIntentKey),
      session: session,
      kind: NotificationLocalWriteKind.pendingIntent,
      value: {
        'user_id': session.userId,
        'session_generation': session.generation,
        'notification': PushNotificationPayloadModel.fromEntity(
          interaction.notification,
        ).toMap(),
        'source': interaction.source.name,
        'stored_at': (storedAt ?? DateTime.now()).toUtc().toIso8601String(),
      },
    );
  }

  Future<PendingNotificationIntent?> getPendingIntent() async {
    final session = await _getActiveSession();
    if (session == null) return null;
    final metadataBox = await _openBox(_metadataBoxName);
    final raw = _asStringMap(
      metadataBox.get(_scopedKey(session, pendingIntentKey)),
    );
    if (!_recordBelongsToSession(raw, session)) return null;

    final notificationData = _asStringMap(raw['notification']);
    if (notificationData.isEmpty) return null;

    final sourceName = _firstString(raw, const ['source']);
    final source = NotificationInteractionSource.values.firstWhere(
      (value) => value.name == sourceName,
      orElse: () => NotificationInteractionSource.localNotification,
    );

    final notification = PushNotificationPayloadModel.fromMap(notificationData);
    if (notification.userId != session.userId) return null;

    return PendingNotificationIntent(
      notification: notification,
      source: source,
      storedAt: DateTime.tryParse(
        _firstString(raw, const ['stored_at']) ?? '',
      )?.toUtc(),
    );
  }

  Future<void> clearPendingIntent() async {
    final session = await _getActiveSession();
    if (session == null) return;
    final metadataBox = await _openBox(_metadataBoxName);
    await metadataBox.delete(_scopedKey(session, pendingIntentKey));
  }

  Future<DateTime?> getLastActiveAt() async {
    final session = await _getActiveSession();
    if (session == null) return null;
    final box = await _openBox(_metadataBoxName);
    return _ownedTimestamp(
      box.get(_scopedKey(session, lastActiveAtKey)),
      session,
    );
  }

  Future<void> saveLastActiveAt(
    DateTime value, {
    String? expectedUserId,
  }) async {
    final session = await _getActiveSession();
    final ownerUserId = expectedUserId?.trim() ?? session?.userId;
    if (session == null || ownerUserId != session.userId) return;
    final box = await _openBox(_metadataBoxName);
    await _putForSession(
      box: box,
      key: _scopedKey(session, lastActiveAtKey),
      session: session,
      kind: NotificationLocalWriteKind.lastActiveAt,
      value: {
        'user_id': ownerUserId,
        'session_generation': session.generation,
        'value': value.toUtc().toIso8601String(),
      },
    );
  }

  Future<DateTime?> getLastSuccessfulSyncAt() async {
    final session = await _getActiveSession();
    if (session == null) return null;
    final box = await _openBox(_metadataBoxName);
    return _ownedTimestamp(
      box.get(_scopedKey(session, lastSuccessfulSyncAtKey)),
      session,
    );
  }

  Future<void> saveLastSuccessfulSyncAt(
    DateTime value, {
    String? expectedUserId,
  }) async {
    final session = await _getActiveSession();
    final ownerUserId = expectedUserId?.trim() ?? session?.userId;
    if (session == null || ownerUserId != session.userId) return;
    final box = await _openBox(_metadataBoxName);
    await _putForSession(
      box: box,
      key: _scopedKey(session, lastSuccessfulSyncAtKey),
      session: session,
      kind: NotificationLocalWriteKind.lastSuccessfulSyncAt,
      value: {
        'user_id': ownerUserId,
        'session_generation': session.generation,
        'value': value.toUtc().toIso8601String(),
      },
    );
  }

  Future<String?> getActiveUserId() async {
    return (await _getActiveSession())?.userId;
  }

  /// Activates storage for [userId], clearing data when ownership changed.
  ///
  /// Returns whether a purge was needed. A missing marker is deliberately
  /// treated as unknown ownership, including data received while logged out.
  Future<bool> activateUser(String userId) {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      throw ArgumentError.value(userId, 'userId', 'must not be empty');
    }

    return _enqueueLifecycleMutation(() async {
      final currentSession = await _getActiveSession();
      if (currentSession?.userId == normalizedUserId) return false;

      await _clearAllUnsafe();
      final metadataBox = await _openBox(_metadataBoxName);
      await metadataBox.put(activeSessionKey, {
        'user_id': normalizedUserId,
        'generation': _sessionGenerationFactory(),
      });
      return true;
    });
  }

  Future<void> clearAll() => _enqueueLifecycleMutation(_clearAllUnsafe);

  Future<void> _clearAllUnsafe() async {
    Object? firstError;
    StackTrace? firstStackTrace;
    for (final boxName in [
      // Invalidate ownership first. Any write already in flight will observe
      // the missing/changed generation and roll back its scoped record.
      _metadataBoxName,
      _inboxBoxName,
      _receiptsBoxName,
      _handledBoxName,
    ]) {
      try {
        final box = await _openBox(boxName);
        await box.clear();
      } catch (error, stackTrace) {
        firstError ??= error;
        firstStackTrace ??= stackTrace;
      }
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstStackTrace!);
    }
  }

  Future<T> _enqueueLifecycleMutation<T>(Future<T> Function() action) {
    final operation = _lifecycleMutationTail.then((_) => action());
    _lifecycleMutationTail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return operation;
  }

  Future<_NotificationSession?> _activeSessionForUser(
    String? notificationUserId,
  ) async {
    final normalizedUserId = notificationUserId?.trim();
    if (normalizedUserId == null || normalizedUserId.isEmpty) return null;
    final session = await _getActiveSession();
    return session?.userId == normalizedUserId ? session : null;
  }

  Future<_NotificationSession?> _getActiveSession() async {
    final box = await _openBox(_metadataBoxName);
    final record = _asStringMap(box.get(activeSessionKey));
    final userId = _firstString(record, const ['user_id']);
    final generation = _firstString(record, const ['generation']);
    if (userId == null || generation == null) return null;
    return _NotificationSession(userId: userId, generation: generation);
  }

  Future<bool> _putForSession({
    required Box<dynamic> box,
    required Object key,
    required Object value,
    required _NotificationSession session,
    required NotificationLocalWriteKind kind,
  }) async {
    if (!await _isSessionCurrent(session)) return false;

    // The hook is a deterministic test seam for the real async window between
    // authorization and Hive completing the write.
    await _beforeWrite?.call(kind);
    await box.put(key, value);

    if (await _isSessionCurrent(session)) return true;

    // Keys include the old generation, so this rollback can never delete a
    // same-ID record created for the newly authenticated account.
    await box.delete(key);
    return false;
  }

  Future<bool> _isSessionCurrent(_NotificationSession expected) async {
    final current = await _getActiveSession();
    return current == expected;
  }

  static bool _recordBelongsToSession(
    Map<String, dynamic> record,
    _NotificationSession session,
  ) {
    return _firstString(record, const ['user_id']) == session.userId &&
        _firstString(record, const ['session_generation']) ==
            session.generation;
  }

  static String _scopedKey(_NotificationSession session, String logicalKey) =>
      '${session.generation}::$logicalKey';

  static String _defaultSessionGeneration() {
    final timestamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final random = _secureRandom.nextInt(0x100000000).toRadixString(36);
    final counter = (_generationCounter++).toRadixString(36);
    return '$timestamp-$random-$counter';
  }

  Future<Box<dynamic>> _openBox(String boxName) async {
    await initialize();
    if (_hive.isBoxOpen(boxName)) return _hive.box<dynamic>(boxName);
    return _hive.openBox<dynamic>(boxName);
  }

  String get _inboxBoxName => '$_boxPrefix$inboxBoxName';
  String get _receiptsBoxName => '$_boxPrefix$receiptsBoxName';
  String get _handledBoxName => '$_boxPrefix$handledBoxName';
  String get _metadataBoxName => '$_boxPrefix$metadataBoxName';

  static Map<String, dynamic> _asStringMap(Object? value) {
    if (value is Map<String, dynamic>) return Map<String, dynamic>.from(value);
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }

  static String? _firstString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      final text = value?.toString().trim();
      if (text != null && text.isNotEmpty) return text;
    }
    return null;
  }

  static DateTime? _parseDate(Object? value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return null;
    return DateTime.tryParse(text)?.toUtc();
  }

  static DateTime? _ownedTimestamp(
    Object? value,
    _NotificationSession session,
  ) {
    final record = _asStringMap(value);
    if (!_recordBelongsToSession(record, session)) return null;
    return _parseDate(record['value']);
  }
}

enum NotificationLocalWriteKind {
  inbox,
  receipt,
  handled,
  pendingIntent,
  lastActiveAt,
  lastSuccessfulSyncAt,
}

final class _NotificationSession {
  const _NotificationSession({required this.userId, required this.generation});

  final String userId;
  final String generation;

  @override
  bool operator ==(Object other) =>
      other is _NotificationSession &&
      other.userId == userId &&
      other.generation == generation;

  @override
  int get hashCode => Object.hash(userId, generation);
}

class PendingNotificationReceipt {
  const PendingNotificationReceipt({
    required this.key,
    required this.notificationId,
    required this.receivedAt,
  });

  final Object key;
  final String notificationId;
  final DateTime receivedAt;
}

class PendingHandledNotification {
  const PendingHandledNotification({
    required this.key,
    required this.notificationId,
  });

  final Object key;
  final String notificationId;
}

class PendingNotificationIntent {
  const PendingNotificationIntent({
    required this.notification,
    required this.source,
    required this.storedAt,
  });

  final PushNotificationPayloadModel notification;
  final NotificationInteractionSource source;
  final DateTime? storedAt;
}
