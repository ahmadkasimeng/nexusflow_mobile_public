import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_sync_service.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class NotificationLifecycleSyncListener extends StatefulWidget {
  const NotificationLifecycleSyncListener({required this.child, super.key});

  final Widget child;

  @override
  State<NotificationLifecycleSyncListener> createState() =>
      _NotificationLifecycleSyncListenerState();
}

class _NotificationLifecycleSyncListenerState
    extends State<NotificationLifecycleSyncListener>
    with WidgetsBindingObserver {
  late final NotificationSyncService _notificationSyncService;

  @override
  void initState() {
    super.initState();
    _notificationSyncService = serviceLocator<NotificationSyncService>();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<AuthBloc>().state is AuthSuccess) {
        unawaited(_notificationSyncService.syncOnAuthenticatedResume());
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (mounted && context.read<AuthBloc>().state is AuthSuccess) {
          unawaited(_notificationSyncService.syncOnAuthenticatedResume());
        }
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        unawaited(_notificationSyncService.recordAppInactive());
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (_, current) => current is AuthSuccess,
      listener: (_, __) {
        unawaited(_notificationSyncService.syncOnAuthenticatedResume());
      },
      child: widget.child,
    );
  }
}
