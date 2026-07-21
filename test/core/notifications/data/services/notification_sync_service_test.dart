import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:dio/dio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/notifications/data/datasources/notification_remote_data_source.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/notification_history_page_model.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_notification_payload_model.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_local_store.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_sync_service.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/notification_interaction.dart';

void main() {
  late Directory tempDir;
  late NotificationLocalStore store;
  late FakeNotificationRemoteDataSource remote;
  late DateTime now;
  late NotificationSyncService service;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('nexusflow_sync_hive_test_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  setUp(() async {
    now = DateTime.utc(2026, 5, 3, 10, 35);
    store = NotificationLocalStore(
      initializeHive: false,
      boxPrefix: '${DateTime.now().microsecondsSinceEpoch}_',
    );
    remote = FakeNotificationRemoteDataSource();
    service = NotificationSyncService(
      localStore: store,
      remoteDataSource: remote,
      now: () => now,
    );
    await service.activateUser('u-1');
  });

  test('flushes receipts grouped by received_at timestamp', () async {
    final notificationOne = _notification('n-1');
    final notificationTwo = _notification('n-2');
    final firstTimestamp = DateTime.utc(2026, 5, 3, 10, 30);
    final secondTimestamp = DateTime.utc(2026, 5, 3, 10, 31);

    await store.persistReceivedNotification(
      notificationOne,
      receivedAt: firstTimestamp,
    );
    await store.persistReceivedNotification(
      notificationTwo,
      receivedAt: secondTimestamp,
    );

    await service.flushPendingReceipts();

    expect(remote.receiptCalls, hasLength(2));
    expect(remote.receiptCalls.first.notificationIds, ['n-1']);
    expect(remote.receiptCalls.first.receivedAt, firstTimestamp);
    expect(remote.receiptCalls.last.notificationIds, ['n-2']);
    expect(remote.receiptCalls.last.receivedAt, secondTimestamp);
    expect(await store.pendingReceipts(), isEmpty);
  });

  test('keeps receipts pending when flush fails', () async {
    remote.failReceipts = true;
    await store.persistReceivedNotification(
      _notification('n-1'),
      receivedAt: DateTime.utc(2026, 5, 3, 10, 30),
    );

    await service.flushPendingReceipts();

    expect(await store.pendingReceipts(), hasLength(1));
  });

  test(
    'skips missed recovery when last_active gap is under threshold',
    () async {
      await store.saveLastActiveAt(now.subtract(const Duration(seconds: 30)));

      await service.recoverMissedNotificationsIfNeeded();

      expect(remote.historyCalls, isEmpty);
      expect(await store.getLastActiveAt(), now);
    },
  );

  test(
    'fetches missed history when last_active gap exceeds threshold',
    () async {
      final lastActiveAt = now.subtract(const Duration(minutes: 5));
      await store.saveLastActiveAt(lastActiveAt);
      remote.historyPages = [
        NotificationHistoryPageModel(
          items: [_notification('n-1')],
          hasMore: false,
        ),
      ];

      await service.recoverMissedNotificationsIfNeeded();

      final inbox = await store.getInboxNotifications();
      expect(remote.historyCalls.single.since, lastActiveAt);
      expect(remote.historyCalls.single.limit, 50);
      expect(remote.historyCalls.single.page, 1);
      expect(inbox.single.id, 'n-1');
      expect(await store.getLastSuccessfulSyncAt(), now);
      expect(await store.getLastActiveAt(), now);
    },
  );

  test('preserves last_active when missed recovery fails', () async {
    final lastActiveAt = now.subtract(const Duration(minutes: 5));
    await store.saveLastActiveAt(lastActiveAt);
    remote.failHistory = true;

    await service.recoverMissedNotificationsIfNeeded();

    expect(await store.getLastActiveAt(), lastActiveAt);
    expect(await store.getLastSuccessfulSyncAt(), isNull);
  });

  test(
    'session change cancels user A work and lets user B flush immediately',
    () async {
      final userAStarted = Completer<void>();
      final userAGate = Completer<void>();
      remote.firstReceiptStarted = userAStarted;
      remote.firstReceiptGate = userAGate;
      await store.persistReceivedNotification(
        _notification('a-1'),
        receivedAt: DateTime.utc(2026, 5, 3, 10, 30),
      );

      final userAFlush = service.flushPendingReceipts();
      await userAStarted.future;
      final userACancelToken = remote.receiptCancelTokens.single;

      await service.clearSessionData();
      expect(userACancelToken?.isCancelled, isTrue);
      await service.activateUser('u-2');
      await store.persistReceivedNotification(
        _notification('b-1', userId: 'u-2'),
        receivedAt: DateTime.utc(2026, 5, 3, 10, 31),
      );

      // The generation-specific in-flight guard must not make B wait for A.
      await service.flushPendingReceipts();
      expect(remote.receiptCalls, hasLength(2));
      expect(remote.receiptCalls.last.notificationIds, ['b-1']);

      userAGate.complete();
      await userAFlush;
      expect(await store.pendingReceipts(), isEmpty);
      expect((await store.getInboxNotifications()).map((item) => item.id), [
        'b-1',
      ]);
    },
  );

  test(
    'persisted marker cannot authorize work before auth confirmation',
    () async {
      final restartedService = NotificationSyncService(
        localStore: store,
        remoteDataSource: remote,
        now: () => now,
      );
      final notification = _notification('pre-auth');

      expect(
        await restartedService.persistIncomingNotification(notification),
        isFalse,
      );
      expect(
        await restartedService.storePendingIntent(
          NotificationInteraction(
            notification: notification,
            source: NotificationInteractionSource.fcmOpenedApp,
          ),
        ),
        isFalse,
      );
      await restartedService.flushPendingReceipts();
      await restartedService.flushPendingHandled();
      await restartedService.recoverMissedNotificationsIfNeeded();

      expect(await store.getInboxNotifications(), isEmpty);
      expect(await store.getPendingIntent(), isNull);
      expect(remote.receiptCalls, isEmpty);
      expect(remote.handledIds, isEmpty);
      expect(remote.historyCalls, isEmpty);
    },
  );

  test('failed Hive clear still revokes in-memory authorization', () async {
    final localStore = _MockNotificationLocalStore();
    final isolatedService = NotificationSyncService(
      localStore: localStore,
      remoteDataSource: remote,
      now: () => now,
    );
    when(() => localStore.activateUser('u-1')).thenAnswer((_) async => true);
    await isolatedService.activateUser('u-1');
    final clearGate = Completer<void>();
    when(() => localStore.clearAll()).thenAnswer((_) async {
      await clearGate.future;
      throw StateError('Hive storage unavailable');
    });

    final clearFuture = isolatedService.clearSessionData();
    expect(
      await isolatedService.persistIncomingNotification(_notification('n-1')),
      isFalse,
      reason: 'memory authorization is revoked before Hive finishes clearing',
    );
    clearGate.complete();
    await expectLater(clearFuture, throwsStateError);
    reset(localStore);

    expect(
      await isolatedService.persistIncomingNotification(_notification('n-1')),
      isFalse,
    );
    await isolatedService.flushPendingReceipts();
    await isolatedService.flushPendingHandled();
    await isolatedService.recoverMissedNotificationsIfNeeded();
    verifyZeroInteractions(localStore);
  });

  test(
    'superseded activation cannot restore the old memory capability',
    () async {
      final localStore = _MockNotificationLocalStore();
      final isolatedService = NotificationSyncService(
        localStore: localStore,
        remoteDataSource: remote,
        now: () => now,
      );
      final userAActivation = Completer<bool>();
      when(
        () => localStore.activateUser('user-a'),
      ).thenAnswer((_) => userAActivation.future);
      when(
        () => localStore.activateUser('user-b'),
      ).thenAnswer((_) async => true);

      final staleActivation = isolatedService.activateUser('user-a');
      await Future<void>.delayed(Duration.zero);
      await isolatedService.activateUser('user-b');
      final staleExpectation = expectLater(staleActivation, throwsStateError);
      userAActivation.complete(true);
      await staleExpectation;

      final userBNotification = _notification('b-1', userId: 'user-b');
      when(
        () => localStore.persistReceivedNotification(
          userBNotification,
          receivedAt: now,
        ),
      ).thenAnswer((_) async => true);
      expect(
        await isolatedService.persistIncomingNotification(userBNotification),
        isTrue,
      );
      expect(
        await isolatedService.persistIncomingNotification(
          _notification('a-1', userId: 'user-a'),
        ),
        isFalse,
      );
    },
  );
}

PushNotificationPayloadModel _notification(String id, {String userId = 'u-1'}) {
  return PushNotificationPayloadModel.fromMap({
    'notification_id': id,
    'user_id': userId,
    'flow_id': 'f-1',
    'severity': 'critical',
    'title': 'Alert $id',
    'body': 'Body',
  });
}

class FakeNotificationRemoteDataSource implements NotificationRemoteDataSource {
  final List<ReceiptCall> receiptCalls = [];
  final List<HistoryCall> historyCalls = [];
  final List<String> handledIds = [];
  List<NotificationHistoryPageModel> historyPages = const [];
  bool failReceipts = false;
  bool failHistory = false;
  bool failHandled = false;
  Completer<void>? firstReceiptStarted;
  Completer<void>? firstReceiptGate;
  final List<CancelToken?> receiptCancelTokens = [];

  @override
  Future<void> recordReceipts({
    required List<String> notificationIds,
    required DateTime receivedAt,
    CancelToken? cancelToken,
  }) async {
    receiptCancelTokens.add(cancelToken);
    if (failReceipts) throw ServerException('receipt failed');
    receiptCalls.add(
      ReceiptCall(notificationIds: notificationIds, receivedAt: receivedAt),
    );
    if (receiptCalls.length == 1 && firstReceiptGate != null) {
      firstReceiptStarted?.complete();
      await firstReceiptGate!.future;
      if (cancelToken?.isCancelled == true) {
        throw ServerException('receipt cancelled');
      }
    }
  }

  @override
  Future<NotificationHistoryPageModel> getNotificationHistory({
    required DateTime since,
    required int limit,
    required int page,
    CancelToken? cancelToken,
  }) async {
    if (failHistory) throw ServerException('history failed');
    historyCalls.add(HistoryCall(since: since, limit: limit, page: page));
    if (page - 1 < historyPages.length) return historyPages[page - 1];
    return const NotificationHistoryPageModel(items: [], hasMore: false);
  }

  @override
  Future<void> markHandled(
    String notificationId, {
    CancelToken? cancelToken,
  }) async {
    if (failHandled) throw ServerException('handled failed');
    handledIds.add(notificationId);
  }
}

class _MockNotificationLocalStore extends Mock
    implements NotificationLocalStore {}

class ReceiptCall {
  const ReceiptCall({required this.notificationIds, required this.receivedAt});

  final List<String> notificationIds;
  final DateTime receivedAt;
}

class HistoryCall {
  const HistoryCall({
    required this.since,
    required this.limit,
    required this.page,
  });

  final DateTime since;
  final int limit;
  final int page;
}
