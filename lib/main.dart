import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:nexusflow_mobile/core/common/widgets/auth_session_ending_gate.dart';
import 'package:nexusflow_mobile/core/domain/entities/mqtt_credentials.dart';
import 'package:nexusflow_mobile/core/network/mqtt_app_lifecycle_monitor.dart';
import 'package:nexusflow_mobile/core/network/mqtt_connectivity_monitor.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';
import 'package:nexusflow_mobile/core/notifications/background/firebase_messaging_background_handler.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/push_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/presentation/widgets/notification_interaction_listener.dart';
import 'package:nexusflow_mobile/core/notifications/presentation/widgets/notification_lifecycle_sync_listener.dart';
import 'package:nexusflow_mobile/core/notifications/presentation/widgets/push_device_registration_listener.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/theme_notifier.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/features/settings/presentation/cubit/settings/settings_cubit.dart';
import 'package:nexusflow_mobile/di/auth_flows_session_sync.dart';
import 'package:nexusflow_mobile/di/auth_settings_session_sync.dart';

import 'package:nexusflow_mobile/init_dependencies.dart';
import 'package:nexusflow_mobile/core/routes/app_router.dart';

// Release cmd
// shorebird release android --artifact=aab '--' --no-tree-shake-icons

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDependencies();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  await serviceLocator<PushNotificationService>().initialize();
  // conveys intention of not needing to wait the future to complete
  // before continuing execution of the program.
  unawaited(serviceLocator<MqttConnectivityMonitor>().start());
  serviceLocator<MqttAppLifecycleMonitor>().start();
  final authBloc = serviceLocator<AuthBloc>();
  final mqttBloc = serviceLocator<MqttConnectionBloc>();
  final flowsCubit = serviceLocator<FlowsCubit>();
  final settingsCubit = serviceLocator<SettingsCubit>();
  final appRouter = AppRouter(authBloc: authBloc);
  syncFlowsSessionFromAuthState(flowsCubit, authBloc.state);
  syncSettingsSessionFromAuthState(settingsCubit, authBloc.state);

  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: authBloc),
        BlocProvider<MqttConnectionBloc>.value(value: mqttBloc),
        BlocProvider<FlowsCubit>.value(value: flowsCubit),
        BlocProvider<SettingsCubit>.value(value: settingsCubit),
      ],
      child: NexusFlowApp(appRouter: appRouter),
    ),
  );
}

class NexusFlowApp extends StatelessWidget {
  const NexusFlowApp({required this.appRouter, super.key});

  final AppRouter appRouter;

  @override
  Widget build(BuildContext context) {
    final router = appRouter.router;

    return MultiBlocListener(
      listeners: [
        BlocListener<AuthBloc, AuthState>(
          listener: (context, state) {
            final mqttBloc = context.read<MqttConnectionBloc>();
            syncFlowsSessionFromAuthState(context.read<FlowsCubit>(), state);
            syncSettingsSessionFromAuthState(
              context.read<SettingsCubit>(),
              state,
            );
            if (state is AuthSuccess) {
              // Auto-connect MQTT when the user logs in.
              final user = state.user;
              if (user.mqttUsername != null && user.mqttPassword != null) {
                mqttBloc.add(
                  MqttConnect(
                    credentials: MqttCredentials(
                      username: user.mqttUsername!,
                      password: user.mqttPassword!,
                      clientId: user.mqttClientId,
                    ),
                  ),
                );
              }
            } else if (state is AuthSessionEnding || state is AuthInitial) {
              // Disconnect MQTT on logout.
              mqttBloc.add(MqttDisconnectRequested());
            }
          },
        ),
      ],
      child: ListenableBuilder(
        listenable: themeNotifier,
        builder: (context, _) => MaterialApp.router(
          debugShowCheckedModeBanner: false,
          title: 'NexusFlow',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeNotifier.mode,
          routerConfig: router,
          builder: (context, child) {
            return BlocListener<AuthBloc, AuthState>(
              // Only fires when the user is involuntarily logged out.
              listenWhen: (prev, curr) =>
                  curr is AuthInitial && curr.sessionEndReason != null,
              listener: (ctx, state) {
                if (state is AuthInitial && state.sessionEndReason != null) {
                  // Wait one frame so the login page's Scaffold is in the tree.
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (ctx.mounted) {
                      CoreSnackBar.show(
                        ctx,
                        message: state.sessionEndReason!,
                        level: SnackBarLevel.warning,
                      );
                    }
                  });
                }
              },
              child: BlocBuilder<AuthBloc, AuthState>(
                buildWhen: (previous, current) =>
                    (previous is AuthSessionEnding) !=
                    (current is AuthSessionEnding),
                builder: (context, state) => AuthSessionEndingGate(
                  isSessionEnding: state is AuthSessionEnding,
                  child: PushDeviceRegistrationListener(
                    child: NotificationLifecycleSyncListener(
                      child: NotificationInteractionListener(
                        router: router,
                        navigatorKey: appRouter.rootNavigatorKey,
                        child: child ?? const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
