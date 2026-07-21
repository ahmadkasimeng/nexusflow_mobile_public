import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_sync_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/push_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/notification_interaction.dart';
import 'package:nexusflow_mobile/core/routes/flow_focus_target.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class NotificationInteractionListener extends StatefulWidget {
  const NotificationInteractionListener({
    required this.router,
    required this.navigatorKey,
    required this.child,
    super.key,
  });

  final GoRouter router;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<NotificationInteractionListener> createState() =>
      _NotificationInteractionListenerState();
}

class _NotificationInteractionListenerState
    extends State<NotificationInteractionListener> {
  late final PushNotificationService _notificationService;
  late final NotificationSyncService _notificationSyncService;
  StreamSubscription<NotificationInteraction>? _subscription;
  bool _resolvingIntent = false;

  @override
  void initState() {
    super.initState();
    _notificationService = serviceLocator<PushNotificationService>();
    _notificationSyncService = serviceLocator<NotificationSyncService>();
    _subscription = _notificationService.interactions.listen(_storeAndResolve);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final interaction
          in _notificationService.takePendingInteractions()) {
        unawaited(_storeAndResolve(interaction));
      }
      unawaited(_resolvePendingIntent());
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (_, current) => current is AuthSuccess,
      listener: (_, __) => unawaited(_resolvePendingIntent()),
      child: widget.child,
    );
  }

  Future<void> _storeAndResolve(NotificationInteraction interaction) async {
    await _notificationSyncService.storePendingIntent(interaction);
    await _resolvePendingIntent();
  }

  Future<void> _resolvePendingIntent() async {
    if (_resolvingIntent || !mounted) return;
    _resolvingIntent = true;

    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is! AuthSuccess) return;

      final pendingIntent = await _notificationSyncService.getPendingIntent();
      if (pendingIntent == null || !mounted) return;

      final notification = pendingIntent.notification;
      final userId = notification.userId;
      final flowId = notification.flowId;

      if (userId == null || userId != authState.user.id) {
        AppLogger.w('Discarding notification intent due to user mismatch');
        await _notificationSyncService.clearPendingIntent();
        if (mounted) widget.router.go(AppRoutes.home);
        return;
      }

      if (flowId == null || flowId.trim().isEmpty) {
        AppLogger.w('Discarding notification intent without a flow target');
        await _notificationSyncService.clearPendingIntent();
        if (mounted) widget.router.go(AppRoutes.home);
        return;
      }

      await _notificationSyncService.clearPendingIntent();
      if (!mounted) return;

      final focusTarget = FlowFocusTarget(
        notificationId: notification.id,
        severity: notification.severity,
        nodeId: notification.nodeId,
        moduleId: notification.moduleId,
      );
      widget.router.goNamed(
        'flow-detail',
        pathParameters: {'flowId': flowId},
        queryParameters: focusTarget.toQueryParameters(),
      );
      AppLogger.i('Notification intent resolved; marking it handled');
      await _notificationSyncService.markHandledOrQueue(notification.id);
    } finally {
      _resolvingIntent = false;
    }
  }
}
