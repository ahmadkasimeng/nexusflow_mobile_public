import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_entry.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_page.dart';
import 'package:nexusflow_mobile/features/notifications/domain/usecases/get_notification_history.dart';
import 'package:nexusflow_mobile/features/notifications/domain/usecases/mark_notification_handled.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/bloc/notification_history_bloc.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/bloc/notification_history_event.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/bloc/notification_history_state.dart';

class MockGetNotificationHistory extends Mock
    implements GetNotificationHistory {}

class MockMarkNotificationHandled extends Mock
    implements MarkNotificationHandled {}

class FakeGetNotificationHistoryParams extends Fake
    implements GetNotificationHistoryParams {}

class FakeMarkNotificationHandledParams extends Fake
    implements MarkNotificationHandledParams {}

void main() {
  late MockGetNotificationHistory getNotificationHistory;
  late MockMarkNotificationHandled markNotificationHandled;
  late DateTime now;

  setUpAll(() {
    registerFallbackValue(FakeGetNotificationHistoryParams());
    registerFallbackValue(FakeMarkNotificationHandledParams());
  });

  setUp(() {
    getNotificationHistory = MockGetNotificationHistory();
    markNotificationHandled = MockMarkNotificationHandled();
    now = DateTime.utc(2026, 5, 9, 13);
  });

  NotificationHistoryBloc buildBloc() {
    return NotificationHistoryBloc(
      getNotificationHistory: getNotificationHistory,
      markNotificationHandled: markNotificationHandled,
      now: () => now,
      pollInterval: const Duration(days: 1),
    );
  }

  blocTest<NotificationHistoryBloc, NotificationHistoryState>(
    'loads the first notification history page',
    build: () {
      when(() => getNotificationHistory(any())).thenAnswer(
        (_) async => Right(
          NotificationHistoryPage(
            items: [_entry('n-1', sentAt: now)],
            page: 1,
            limit: 10,
            hasMore: true,
          ),
        ),
      );
      return buildBloc();
    },
    act: (bloc) => bloc.add(const NotificationHistoryStarted()),
    expect: () => [
      isA<NotificationHistoryLoading>(),
      isA<NotificationHistoryLoaded>()
          .having((state) => state.notifications.length, 'item count', 1)
          .having((state) => state.hasMore, 'has more', isTrue),
    ],
    verify: (_) {
      final params =
          verify(() => getNotificationHistory(captureAny())).captured.single
              as GetNotificationHistoryParams;
      expect(params.page, 1);
      expect(params.limit, 10);
      expect(params.since, now.subtract(const Duration(days: 7)));
    },
  );

  blocTest<NotificationHistoryBloc, NotificationHistoryState>(
    'polling inserts new notifications at the top without a loading state',
    build: () {
      when(() => getNotificationHistory(any())).thenAnswer(
        (_) async => Right(
          NotificationHistoryPage(
            items: [
              _entry('n-new', sentAt: now),
              _entry('n-old', sentAt: now.subtract(const Duration(hours: 1))),
            ],
            page: 1,
            limit: 10,
            hasMore: false,
          ),
        ),
      );
      return buildBloc();
    },
    seed: () => NotificationHistoryLoaded(
      notifications: [
        _entry('n-old', sentAt: now.subtract(const Duration(hours: 1))),
      ],
      page: 1,
      limit: 10,
      hasMore: false,
      isRefreshing: false,
      isLoadingMore: false,
      pendingHandledIncidentIds: const <String>{},
      pendingHandledNotificationIds: const <String>{},
      newNotificationIds: const <String>{},
      lastUpdatedAt: now.subtract(const Duration(hours: 1)),
    ),
    act: (bloc) => bloc.add(const NotificationHistoryPollRequested()),
    expect: () => [
      isA<NotificationHistoryLoaded>()
          .having(
            (state) => state.notifications.first.id,
            'first notification',
            'n-new',
          )
          .having((state) => state.newNotificationIds, 'new notification ids', {
            'n-new',
          })
          .having((state) => state.isRefreshing, 'refreshing', isFalse),
    ],
  );

  blocTest<NotificationHistoryBloc, NotificationHistoryState>(
    'keeps notifications open when only another row in the incident is handled',
    build: () {
      when(() => getNotificationHistory(any())).thenAnswer(
        (_) async => Right(
          NotificationHistoryPage(
            items: [
              _entry('n-handled', sentAt: now, handledAt: now),
              _entry(
                'n-open',
                sentAt: now.subtract(const Duration(minutes: 1)),
              ),
            ],
            page: 1,
            limit: 10,
            hasMore: false,
          ),
        ),
      );
      return buildBloc();
    },
    act: (bloc) => bloc.add(const NotificationHistoryStarted()),
    expect: () => [
      isA<NotificationHistoryLoading>(),
      isA<NotificationHistoryLoaded>()
          .having(
            (state) => state.notifications
                .where((notification) => !notification.isHandled)
                .map((notification) => notification.id)
                .toList(),
            'open notification ids',
            ['n-open'],
          )
          .having(
            (state) => state.notifications
                .where((notification) => notification.isHandled)
                .length,
            'handled count',
            1,
          ),
    ],
  );

  blocTest<NotificationHistoryBloc, NotificationHistoryState>(
    'marking handled disables the whole incident then settles related rows',
    build: () {
      when(
        () => markNotificationHandled(any()),
      ).thenAnswer((_) async => const Right(null));
      when(() => getNotificationHistory(any())).thenAnswer(
        (_) async => Right(
          NotificationHistoryPage(
            items: [_entry('n-1', sentAt: now, handledAt: now)],
            page: 1,
            limit: 10,
            hasMore: false,
          ),
        ),
      );
      return buildBloc();
    },
    seed: () => NotificationHistoryLoaded(
      notifications: [
        _entry('n-1', sentAt: now),
        _entry('n-2', sentAt: now.subtract(const Duration(minutes: 5))),
      ],
      page: 1,
      limit: 10,
      hasMore: false,
      isRefreshing: false,
      isLoadingMore: false,
      pendingHandledIncidentIds: const <String>{},
      pendingHandledNotificationIds: const <String>{},
      newNotificationIds: const <String>{},
      lastUpdatedAt: now,
    ),
    act: (bloc) => bloc.add(
      const NotificationHistoryHandledRequested(
        notificationId: 'n-1',
        incidentId: 'incident-1',
      ),
    ),
    expect: () => [
      isA<NotificationHistoryLoaded>().having(
        (state) => state.pendingHandledIncidentIds,
        'pending incidents',
        {'incident-1'},
      ),
      isA<NotificationHistoryLoaded>()
          .having(
            (state) => state.pendingHandledIncidentIds,
            'pending incidents',
            isEmpty,
          )
          .having(
            (state) => state.notifications.every((item) => item.isHandled),
            'all incident notifications handled',
            isTrue,
          ),
    ],
    verify: (_) {
      final params =
          verify(() => markNotificationHandled(captureAny())).captured.single
              as MarkNotificationHandledParams;
      expect(params.notificationId, 'n-1');
    },
  );
}

NotificationHistoryEntry _entry(
  String id, {
  DateTime? sentAt,
  DateTime? handledAt,
}) {
  return NotificationHistoryEntry(
    id: id,
    title: 'Gas Leak Alert',
    body: 'MQ2 analog level exceeded threshold',
    severity: PushNotificationSeverity.critical,
    data: const <String, dynamic>{},
    flowId: 'flow-1',
    incidentId: 'incident-1',
    type: 'alert',
    sentAt: sentAt,
    handledAt: handledAt,
  );
}
