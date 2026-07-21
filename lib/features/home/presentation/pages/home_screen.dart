import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/common/widgets/brand_mark.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/features/home/presentation/widgets/mqtt_health_indicator.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.navigationShell,
    required this.state,
    required this.branchNavigatorKeys,
  });

  final StatefulNavigationShell navigationShell;
  final GoRouterState state;
  final List<GlobalKey<NavigatorState>> branchNavigatorKeys;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _exitBackWindow = Duration(seconds: 2);

  DateTime? _lastRootBackPressedAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return MultiBlocListener(
      listeners: [
        BlocListener<AuthBloc, AuthState>(
          listener: (context, authState) {
            if (authState is AuthInitial) {
              if (authState.sessionEndReason == null) {
                CoreSnackBar.show(
                  context,
                  message: "Logged out successfully. Goodbye!",
                  level: SnackBarLevel.info,
                );
              }
              context.go(AppRoutes.login);
            }
          },
        ),
        BlocListener<MqttConnectionBloc, MqttConnectionState>(
          listener: (context, mqttState) {
            if (mqttState is MqttConnectionError && mqttState.isPermanent) {
              CoreSnackBar.show(
                context,
                message: 'MQTT Connection Error: ${mqttState.message}',
                level: SnackBarLevel.error,
              );
            }
          },
        ),
      ],
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          _handleSystemBack(context);
        },
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: BrandMark(
              direction: Axis.horizontal,
              iconSize: 32,
              spacing: 8,
              textStyle: theme.textTheme.titleLarge?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            actions: const [MqttHealthIndicator()],

            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(
                height: 1,
                color: colorScheme.primary.withValues(alpha: 0.28),
              ),
            ),
          ),
          body: widget.navigationShell,
          bottomNavigationBar: NavigationBar(
            selectedIndex: widget.navigationShell.currentIndex,
            backgroundColor: colorScheme.surface,
            indicatorColor: colorScheme.primary.withValues(alpha: 0.12),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.device_hub_outlined),
                selectedIcon: Icon(Icons.device_hub),
                label: 'Flows',
              ),
              NavigationDestination(
                icon: Icon(Icons.memory_outlined),
                selectedIcon: Icon(Icons.memory),
                label: 'Devices',
              ),
              NavigationDestination(
                icon: _HomeNavIcon(),
                selectedIcon: _HomeNavIcon(selected: true),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.notifications_none_rounded),
                selectedIcon: Icon(Icons.notifications_active_outlined),
                label: 'Alerts',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
            onDestinationSelected: (index) => _onTabTapped(context, index),
          ),
        ),
      ),
    );
  }

  void _onTabTapped(BuildContext context, int index) {
    _lastRootBackPressedAt = null;
    final currentIndex = widget.navigationShell.currentIndex;

    if (index == currentIndex) {
      widget.navigationShell.goBranch(index, initialLocation: true);
      return;
    }

    widget.navigationShell.goBranch(index);
  }

  void _handleSystemBack(BuildContext context) {
    if (_activeBranchCanPop()) {
      _lastRootBackPressedAt = null;
      _popActiveBranch();
      return;
    }

    final now = DateTime.now();
    final lastPressedAt = _lastRootBackPressedAt;
    if (lastPressedAt != null &&
        now.difference(lastPressedAt) <= _exitBackWindow) {
      SystemNavigator.pop();
      return;
    }

    _lastRootBackPressedAt = now;
    CoreSnackBar.show(context, message: 'Press back again to exit');
  }

  bool _activeBranchCanPop() {
    return _activeBranchNavigator()?.canPop() ?? false;
  }

  void _popActiveBranch() {
    final navigator = _activeBranchNavigator();
    if (navigator?.canPop() ?? false) {
      navigator!.pop();
    }
  }

  NavigatorState? _activeBranchNavigator() {
    final index = widget.navigationShell.currentIndex;
    if (index < 0 || index >= widget.branchNavigatorKeys.length) return null;
    return widget.branchNavigatorKeys[index].currentState;
  }
}

class _HomeNavIcon extends StatelessWidget {
  const _HomeNavIcon({this.selected = false});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final backgroundColor = selected
        ? colorScheme.primary
        : colorScheme.surfaceContainerHighest;
    final foregroundColor = selected
        ? colorScheme.onPrimary
        : colorScheme.onSurfaceVariant;

    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
        boxShadow: selected
            ? [
                BoxShadow(
                  color: colorScheme.primary.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Icon(Icons.home_rounded, color: foregroundColor, size: 22),
    );
  }
}
