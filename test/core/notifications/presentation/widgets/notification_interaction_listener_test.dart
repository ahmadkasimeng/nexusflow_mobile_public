import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_notification_payload_model.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_local_store.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_sync_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/push_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/notification_interaction.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/routes/flow_focus_target.dart';
import 'package:nexusflow_mobile/core/notifications/presentation/widgets/notification_interaction_listener.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class MockPushNotificationService extends Mock
    implements PushNotificationService {}

class MockNotificationSyncService extends Mock
    implements NotificationSyncService {}

class MockGoRouter extends Mock implements GoRouter {}

class MockAuthBloc extends Mock implements AuthBloc {}

void main() {
  late MockPushNotificationService pushNotificationService;
  late MockNotificationSyncService syncService;
  late MockGoRouter router;
  late MockAuthBloc authBloc;
  late StreamController<AuthState> authStreamController;

  final matchingNotification = PushNotificationPayloadModel.fromMap({
    'notification_id': 'n-1',
    'user_id': 'u-1',
    'flow_id': 'f-1',
    'node_id': 'node-1',
    'module_id': 'MQ2-Sensor',
    'severity': 'critical',
    'title': 'Alert',
    'body': 'Body',
  });
  final matchingInteraction = NotificationInteraction(
    notification: matchingNotification,
    source: NotificationInteractionSource.localNotification,
  );

  setUpAll(() {
    registerFallbackValue(matchingInteraction);
  });

  setUp(() async {
    await serviceLocator.reset();
    pushNotificationService = MockPushNotificationService();
    syncService = MockNotificationSyncService();
    router = MockGoRouter();
    authBloc = MockAuthBloc();
    authStreamController = StreamController<AuthState>.broadcast();

    serviceLocator
      ..registerSingleton<PushNotificationService>(pushNotificationService)
      ..registerSingleton<NotificationSyncService>(syncService);

    when(
      () => pushNotificationService.interactions,
    ).thenAnswer((_) => const Stream<NotificationInteraction>.empty());
    when(
      () => pushNotificationService.takePendingInteractions(),
    ).thenReturn(<NotificationInteraction>[]);
    when(() => authBloc.stream).thenAnswer((_) => authStreamController.stream);
    when(() => authBloc.state).thenReturn(
      AuthSuccess(
        const User(
          id: 'u-1',
          email: 'user@example.com',
          name: 'User',
          isEmailVerified: true,
        ),
      ),
    );
  });

  tearDown(() async {
    await authStreamController.close();
    await serviceLocator.reset();
  });

  testWidgets('directly opens flow and marks handled for matching user', (
    tester,
  ) async {
    when(() => syncService.getPendingIntent()).thenAnswer(
      (_) async => PendingNotificationIntent(
        notification: matchingNotification,
        source: NotificationInteractionSource.localNotification,
        storedAt: DateTime.utc(2026, 5, 3),
      ),
    );
    when(() => syncService.clearPendingIntent()).thenAnswer((_) async {});
    when(() => syncService.markHandledOrQueue('n-1')).thenAnswer((_) async {});
    final focusQuery = const FlowFocusTarget(
      notificationId: 'n-1',
      severity: PushNotificationSeverity.critical,
      nodeId: 'node-1',
      moduleId: 'MQ2-Sensor',
    ).toQueryParameters();
    when(
      () => router.goNamed(
        'flow-detail',
        pathParameters: {'flowId': 'f-1'},
        queryParameters: focusQuery,
      ),
    ).thenReturn(null);

    await _pumpListener(tester, authBloc: authBloc, router: router);
    await tester.pumpAndSettle();

    verify(
      () => router.goNamed(
        'flow-detail',
        pathParameters: {'flowId': 'f-1'},
        queryParameters: focusQuery,
      ),
    ).called(1);
    verify(() => syncService.markHandledOrQueue('n-1')).called(1);
  });

  testWidgets('discards pending intent and goes home for mismatched user', (
    tester,
  ) async {
    final otherUserNotification = PushNotificationPayloadModel.fromMap({
      'notification_id': 'n-2',
      'user_id': 'other-user',
      'flow_id': 'f-2',
      'title': 'Alert',
      'body': 'Body',
    });

    when(() => syncService.getPendingIntent()).thenAnswer(
      (_) async => PendingNotificationIntent(
        notification: otherUserNotification,
        source: NotificationInteractionSource.localNotification,
        storedAt: DateTime.utc(2026, 5, 3),
      ),
    );
    when(() => syncService.clearPendingIntent()).thenAnswer((_) async {});
    when(() => router.go(AppRoutes.home)).thenReturn(null);

    await _pumpListener(tester, authBloc: authBloc, router: router);
    await tester.pumpAndSettle();

    verify(() => router.go(AppRoutes.home)).called(1);
    verifyNever(() => syncService.markHandledOrQueue(any()));
  });
}

Future<void> _pumpListener(
  WidgetTester tester, {
  required AuthBloc authBloc,
  required GoRouter router,
}) async {
  await tester.pumpWidget(
    BlocProvider<AuthBloc>.value(
      value: authBloc,
      child: MaterialApp(
        home: NotificationInteractionListener(
          router: router,
          navigatorKey: GlobalKey<NavigatorState>(),
          child: const SizedBox.shrink(),
        ),
      ),
    ),
  );
  await tester.pump();
}
