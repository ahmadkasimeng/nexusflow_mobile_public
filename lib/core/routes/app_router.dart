import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/routes/flow_focus_target.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/features/auth/presentation/pages/forget_password_screen.dart';
import 'package:nexusflow_mobile/features/auth/presentation/pages/login_screen.dart';
import 'package:nexusflow_mobile/features/auth/presentation/pages/otp_screen.dart';
import 'package:nexusflow_mobile/features/auth/presentation/pages/register_screen.dart';
import 'package:nexusflow_mobile/features/auth/presentation/pages/reset_password_screen.dart';
import 'package:nexusflow_mobile/features/home/presentation/bloc/dashboard_cubit.dart';
import 'package:nexusflow_mobile/features/home/presentation/pages/home_overview_page.dart';
import 'package:nexusflow_mobile/features/home/presentation/pages/home_screen.dart';
import 'package:nexusflow_mobile/features/devices/presentation/pages/devices_page.dart';
import 'package:nexusflow_mobile/features/flow_workspace/presentation/pages/flow_workspace.dart';
import 'package:nexusflow_mobile/features/flows/presentation/pages/flows_page.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/pages/alert_policies_page.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/pages/notifications_page.dart';
import 'package:nexusflow_mobile/features/provisioning/presentation/bloc/ap_provisioning_cubit.dart';
import 'package:nexusflow_mobile/features/provisioning/presentation/pages/ap_provisioning_wizard_screen.dart';
import 'package:nexusflow_mobile/features/provisioning/presentation/pages/manual_device_registration_screen.dart';
import 'package:nexusflow_mobile/features/settings/presentation/pages/account_screen.dart';
import 'package:nexusflow_mobile/features/settings/presentation/pages/settings_screen.dart';
import 'package:nexusflow_mobile/features/splash/presentation/pages/splash_screen.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

String? resolveAuthRedirect(AuthState authState, String matchedLocation) {
  final isAuthed = authState is AuthSuccess;
  final needsVerification = authState is AuthSuccessNeedsVerification;
  final isSessionEnding = authState is AuthSessionEnding;

  final loggingIn =
      matchedLocation == AppRoutes.login ||
      matchedLocation == AppRoutes.register ||
      matchedLocation == '/forgot-password';
  final atSplash = matchedLocation == AppRoutes.splash;
  final inDashboard = matchedLocation.startsWith(AppRoutes.dashboard);
  final atAlertPolicies = matchedLocation == AppRoutes.alertPolicies;

  // Hold the authenticated shell while credentials are being deleted. This
  // prevents another account from starting login before logout finishes. If a
  // stale navigation already reached an auth/splash route, move it to the
  // inert dashboard shell; importantly, never start SplashScreen's auth check.
  if (isSessionEnding) {
    return inDashboard ? null : AppRoutes.home;
  }

  if (atSplash) return null;
  if (needsVerification) return null;
  if (isAuthed && loggingIn) return AppRoutes.home;
  if (loggingIn) return null;
  if (!isAuthed && inDashboard) return AppRoutes.login;
  if (atAlertPolicies) {
    if (authState is! AuthSuccess || !authState.user.hasAdminAccess) {
      return AppRoutes.settings;
    }
  }
  return null;
}

class AppRouter {
  AppRouter({required this.authBloc});

  final AuthBloc authBloc;
  final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey<NavigatorState> flowsNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey<NavigatorState> devicesNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey<NavigatorState> homeNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey<NavigatorState> notificationsNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey<NavigatorState> settingsNavigatorKey =
      GlobalKey<NavigatorState>();

  List<GlobalKey<NavigatorState>> get dashboardBranchNavigatorKeys => [
    flowsNavigatorKey,
    devicesNavigatorKey,
    homeNavigatorKey,
    notificationsNavigatorKey,
    settingsNavigatorKey,
  ];

  late final ChangeNotifier _refreshListenable = _StreamRefreshListenable(
    authBloc.stream,
  );

  late final GoRouter router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: _refreshListenable,
    redirect: (_, state) =>
        resolveAuthRedirect(authBloc.state, state.matchedLocation),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        name: 'register',
        builder: (_, __) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        name: 'reset-password',
        builder: (_, state) =>
            ResetPasswordScreen(email: state.extra as String?),
      ),
      GoRoute(
        path: '/forgot-password',
        name: 'forgot-password',
        builder: (_, __) => const ForgotPasswordScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return BlocProvider(
            create: (_) => serviceLocator<DashboardCubit>(),
            child: HomeScreen(
              state: state,
              navigationShell: navigationShell,
              branchNavigatorKeys: dashboardBranchNavigatorKeys,
            ),
          );
        },
        branches: [
          // Flows
          StatefulShellBranch(
            navigatorKey: flowsNavigatorKey,
            routes: [
              GoRoute(
                path: AppRoutes.flows,
                name: 'flows',
                builder: (_, __) => const FlowsScreen(),
                routes: [
                  GoRoute(
                    path: ':flowId',
                    name: 'flow-detail',
                    builder: (context, state) {
                      final flow = state.extra is FlowMetadata
                          ? state.extra as FlowMetadata
                          : null;
                      final flowId = state.pathParameters['flowId'];
                      final focusTarget = FlowFocusTarget.fromQueryParameters(
                        state.uri.queryParameters,
                      );
                      return FlowWorkspace(
                        flow: flow,
                        flowId: flowId,
                        focusTarget: focusTarget,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          // Devices
          StatefulShellBranch(
            navigatorKey: devicesNavigatorKey,
            routes: [
              GoRoute(
                path: AppRoutes.devices,
                name: 'devices',
                builder: (_, __) => const DevicesPage(),
                routes: [
                  GoRoute(
                    path: 'provision',
                    name: 'devices-provision',
                    onExit: (_, __) {
                      ApProvisioningCubit.releaseProvisioningHold(
                        serviceLocator<MqttConnectionManager>(),
                      );
                      return true;
                    },
                    builder: (_, __) => const ApProvisioningWizardScreen(),
                  ),
                  GoRoute(
                    path: 'manual-registration',
                    name: 'devices-manual-registration',
                    builder: (_, __) => const ManualDeviceRegistrationScreen(),
                  ),
                ],
              ),
            ],
          ),
          // Home
          StatefulShellBranch(
            navigatorKey: homeNavigatorKey,
            routes: [
              GoRoute(
                path: AppRoutes.home,
                name: 'home',
                builder: (_, __) => const HomeOverviewPage(),
              ),
            ],
          ),
          // Notifications
          StatefulShellBranch(
            navigatorKey: notificationsNavigatorKey,
            routes: [
              GoRoute(
                path: AppRoutes.notifications,
                name: 'notifications',
                builder: (_, __) => const NotificationsPage(),
              ),
            ],
          ),
          // Settings
          StatefulShellBranch(
            navigatorKey: settingsNavigatorKey,
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                name: 'settings',
                builder: (_, __) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: 'account',
                    name: 'account',
                    builder: (_, __) => const AccountScreen(),
                    routes: [
                      GoRoute(
                        path: 'otp',
                        name: 'otp',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (_, state) =>
                            OtpScreen(email: state.extra as String),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'alert-policies',
                    name: 'alert-policies',
                    builder: (_, __) => const AlertPoliciesPage(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Minimal listenable to refresh GoRouter when the auth bloc emits.
class _StreamRefreshListenable extends ChangeNotifier {
  _StreamRefreshListenable(Stream<dynamic> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
