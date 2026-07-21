import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_notification_payload_model.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_local_store.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/notification_interaction.dart';

void main() {
  late Directory tempDir;
  late NotificationLocalStore store;
  late String boxPrefix;
  late NotificationLocalWriteKind? blockedWriteKind;
  late Completer<void> writeReached;
  late Completer<void> releaseWrite;
  late bool blockConsumed;
  late int sessionGeneration;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('nexusflow_hive_test_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  setUp(() async {
    boxPrefix = '${DateTime.now().microsecondsSinceEpoch}_';
    blockedWriteKind = null;
    writeReached = Completer<void>();
    releaseWrite = Completer<void>();
    blockConsumed = false;
    sessionGeneration = 0;
    store = NotificationLocalStore(
      initializeHive: false,
      boxPrefix: boxPrefix,
      sessionGenerationFactory: () => 'session-${++sessionGeneration}',
      beforeWrite: (kind) async {
        if (kind != blockedWriteKind || blockConsumed) return;
        blockConsumed = true;
        writeReached.complete();
        await releaseWrite.future;
      },
    );
    await store.activateUser('u-1');
  });

  test('persists notifications and queues unsent receipts', () async {
    final notification = PushNotificationPayloadModel.fromMap({
      'notification_id': 'n-1',
      'user_id': 'u-1',
      'flow_id': 'f-1',
      'severity': 'critical',
      'title': 'Alert',
      'body': 'Body',
    });
    final receivedAt = DateTime.utc(2026, 5, 3, 10, 30);

    await store.persistReceivedNotification(
      notification,
      receivedAt: receivedAt,
    );

    final inbox = await store.getInboxNotifications();
    final pendingReceipts = await store.pendingReceipts();

    expect(inbox, hasLength(1));
    expect(inbox.single.id, 'n-1');
    expect(pendingReceipts, hasLength(1));
    expect(pendingReceipts.single.notificationId, 'n-1');
    expect(pendingReceipts.single.receivedAt, receivedAt);
  });

  test('dedupes notifications by id and marks receipts sent', () async {
    final first = PushNotificationPayloadModel.fromMap({
      'notification_id': 'n-1',
      'user_id': 'u-1',
      'flow_id': 'f-1',
      'severity': 'warning',
      'title': 'First',
      'body': 'Body',
    });
    final updated = PushNotificationPayloadModel.fromMap({
      'notification_id': 'n-1',
      'user_id': 'u-1',
      'flow_id': 'f-1',
      'severity': 'critical',
      'title': 'Updated',
      'body': 'Body',
    });

    await store.persistReceivedNotification(
      first,
      receivedAt: DateTime.utc(2026, 5, 3, 10, 30),
    );
    await store.upsertNotification(updated);

    final inbox = await store.getInboxNotifications();
    final pending = await store.pendingReceipts();
    await store.markReceiptsSent(pending);

    expect(inbox, hasLength(1));
    expect(inbox.single.title, 'Updated');
    expect(await store.pendingReceipts(), isEmpty);
  });

  test('latest pending intent overwrites earlier intent', () async {
    final first = PushNotificationPayloadModel.fromMap({
      'notification_id': 'n-1',
      'user_id': 'u-1',
      'flow_id': 'f-1',
      'title': 'First',
      'body': 'Body',
    });
    final second = PushNotificationPayloadModel.fromMap({
      'notification_id': 'n-2',
      'user_id': 'u-1',
      'flow_id': 'f-2',
      'title': 'Second',
      'body': 'Body',
    });

    await store.storePendingIntent(
      NotificationInteraction(
        notification: first,
        source: NotificationInteractionSource.localNotification,
      ),
    );
    await store.storePendingIntent(
      NotificationInteraction(
        notification: second,
        source: NotificationInteractionSource.localNotification,
      ),
    );

    final pendingIntent = await store.getPendingIntent();

    expect(pendingIntent?.notification.id, 'n-2');
    expect(pendingIntent?.notification.flowId, 'f-2');
  });

  test('stores metadata timestamps', () async {
    final lastActiveAt = DateTime.utc(2026, 5, 3, 10, 30);
    final syncAt = DateTime.utc(2026, 5, 3, 10, 35);

    await store.saveLastActiveAt(lastActiveAt);
    await store.saveLastSuccessfulSyncAt(syncAt);

    expect(await store.getLastActiveAt(), lastActiveAt);
    expect(await store.getLastSuccessfulSyncAt(), syncAt);
  });

  test('logout and account activation cannot expose notifications received for '
      'the previous user', () async {
    final userANotification = PushNotificationPayloadModel.fromMap({
      'notification_id': 'a-1',
      'user_id': 'u-1',
      'flow_id': 'f-1',
      'title': 'User A',
      'body': 'Private payload',
    });

    expect(await store.persistReceivedNotification(userANotification), isTrue);
    await store.enqueueHandled(userANotification.id);
    await store.storePendingIntent(
      NotificationInteraction(
        notification: userANotification,
        source: NotificationInteractionSource.localNotification,
      ),
    );
    await store.saveLastActiveAt(DateTime.utc(2026, 5, 3));

    await store.clearAll();

    // A delayed push after logout is rejected because no user owns storage.
    expect(await store.persistReceivedNotification(userANotification), isFalse);
    expect(await store.activateUser('u-2'), isTrue);

    expect(await store.getActiveUserId(), 'u-2');
    expect(await store.getInboxNotifications(), isEmpty);
    expect(await store.pendingReceipts(), isEmpty);
    expect(await store.pendingHandled(), isEmpty);
    expect(await store.getPendingIntent(), isNull);
    expect(await store.getLastActiveAt(), isNull);
    expect(await store.getLastSuccessfulSyncAt(), isNull);
  });

  test(
    'changing directly from user A to user B purges unknown ownership',
    () async {
      final notification = PushNotificationPayloadModel.fromMap({
        'notification_id': 'a-1',
        'user_id': 'u-1',
        'title': 'User A',
        'body': 'Private payload',
      });
      await store.persistReceivedNotification(notification);

      expect(await store.activateUser('u-2'), isTrue);
      expect(await store.getInboxNotifications(), isEmpty);
      expect(await store.getActiveUserId(), 'u-2');
    },
  );

  test('late user A inbox write is rolled back after logout clear', () async {
    blockedWriteKind = NotificationLocalWriteKind.inbox;
    final notification = _notificationFor('u-1', id: 'shared-id');

    final lateWrite = store.upsertNotification(notification);
    await writeReached.future;
    await store.clearAll();
    releaseWrite.complete();

    expect(await lateWrite, isFalse);
    final inbox = Hive.box<dynamic>(
      '$boxPrefix${NotificationLocalStore.inboxBoxName}',
    );
    expect(inbox.values, isEmpty);
  });

  test(
    'late user A rollback cannot delete same-ID notification for user B',
    () async {
      blockedWriteKind = NotificationLocalWriteKind.inbox;
      final lateUserAWrite = store.upsertNotification(
        _notificationFor('u-1', id: 'shared-id'),
      );
      await writeReached.future;

      await store.activateUser('u-2');
      expect(
        await store.upsertNotification(
          _notificationFor('u-2', id: 'shared-id'),
        ),
        isTrue,
      );
      releaseWrite.complete();

      expect(await lateUserAWrite, isFalse);
      final inbox = Hive.box<dynamic>(
        '$boxPrefix${NotificationLocalStore.inboxBoxName}',
      );
      expect(inbox.values, hasLength(1));
      expect((await store.getInboxNotifications()).single.userId, 'u-2');
    },
  );

  test(
    'late receipt and intent writes leave no physical user A records',
    () async {
      blockedWriteKind = NotificationLocalWriteKind.receipt;
      final notification = _notificationFor('u-1', id: 'a-1');
      final latePersist = store.persistReceivedNotification(notification);
      await writeReached.future;
      await store.clearAll();
      releaseWrite.complete();

      expect(await latePersist, isFalse);
      final inbox = Hive.box<dynamic>(
        '$boxPrefix${NotificationLocalStore.inboxBoxName}',
      );
      final receipts = Hive.box<dynamic>(
        '$boxPrefix${NotificationLocalStore.receiptsBoxName}',
      );
      expect(inbox.values, isEmpty);
      expect(receipts.values, isEmpty);

      // Reactivate A solely to open a second controlled race in this test.
      await store.activateUser('u-1');
      blockedWriteKind = NotificationLocalWriteKind.pendingIntent;
      blockConsumed = false;
      writeReached = Completer<void>();
      releaseWrite = Completer<void>();
      final lateIntent = store.storePendingIntent(
        NotificationInteraction(
          notification: notification,
          source: NotificationInteractionSource.localNotification,
        ),
      );
      await writeReached.future;
      await store.clearAll();
      releaseWrite.complete();

      expect(await lateIntent, isFalse);
      final metadata = Hive.box<dynamic>(
        '$boxPrefix${NotificationLocalStore.metadataBoxName}',
      );
      expect(metadata.values, isEmpty);
    },
  );

  test('late handled and sync metadata writes are rolled back', () async {
    Future<void> expectLateWriteRolledBack({
      required NotificationLocalWriteKind kind,
      required Future<void> Function() write,
      required String boxName,
    }) async {
      blockedWriteKind = kind;
      blockConsumed = false;
      writeReached = Completer<void>();
      releaseWrite = Completer<void>();

      final lateWrite = write();
      await writeReached.future;
      await store.clearAll();
      releaseWrite.complete();
      await lateWrite;

      final box = Hive.box<dynamic>('$boxPrefix$boxName');
      expect(box.values, isEmpty);
    }

    await expectLateWriteRolledBack(
      kind: NotificationLocalWriteKind.handled,
      write: () => store.enqueueHandled('a-1'),
      boxName: NotificationLocalStore.handledBoxName,
    );

    await store.activateUser('u-1');
    await expectLateWriteRolledBack(
      kind: NotificationLocalWriteKind.lastSuccessfulSyncAt,
      write: () =>
          store.saveLastSuccessfulSyncAt(DateTime.utc(2026, 5, 3, 10, 35)),
      boxName: NotificationLocalStore.metadataBoxName,
    );
  });
}

PushNotificationPayloadModel _notificationFor(
  String userId, {
  required String id,
}) {
  return PushNotificationPayloadModel.fromMap({
    'notification_id': id,
    'user_id': userId,
    'title': 'Private alert',
    'body': 'Private payload',
  });
}
