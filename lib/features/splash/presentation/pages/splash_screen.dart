import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/common/widgets/brand_loading_indicator.dart';
import 'package:nexusflow_mobile/core/common/widgets/brand_mark.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/update/google_play_update_gate.dart';
import 'package:nexusflow_mobile/core/update/startup_connectivity_checker.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

enum _SplashBlockReason { offline, playUpdateRequired, playUpdateCheckFailed }

class _SplashScreenState extends State<SplashScreen>
    with WidgetsBindingObserver {
  final _updater = ShorebirdUpdater();
  late final GooglePlayUpdateGate _googlePlayUpdateGate;
  late final StartupConnectivityChecker _connectivityChecker;

  String _statusMessage = 'Checking for updates...';
  _SplashBlockReason? _blockReason;
  int? _availableVersionCode;
  bool _isCheckingStartup = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _googlePlayUpdateGate = serviceLocator<GooglePlayUpdateGate>();
    _connectivityChecker = serviceLocator<StartupConnectivityChecker>();
    _runStartupChecks();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _blockReason != null) {
      _runStartupChecks();
    }
  }

  Future<void> _runStartupChecks() async {
    if (_isCheckingStartup) return;
    _isCheckingStartup = true;

    _setActiveStatus('Checking connection...');

    final hasInternet = await _connectivityChecker.hasInternet();
    if (!mounted) return;

    if (!hasInternet) {
      _setBlocked(
        _SplashBlockReason.offline,
        statusMessage: 'No internet connection.',
      );
      return;
    }

    _setActiveStatus('Checking Google Play updates...');

    final playGateResult = await _googlePlayUpdateGate.check();
    if (!mounted) return;

    switch (playGateResult.status) {
      case GooglePlayUpdateGateStatus.skipped:
      case GooglePlayUpdateGateStatus.upToDate:
        await _checkShorebirdUpdates();
      case GooglePlayUpdateGateStatus.required:
        _availableVersionCode = playGateResult.availableVersionCode;
        if (playGateResult.canStartImmediateUpdate) {
          await _startImmediateGooglePlayUpdate();
        } else {
          _setBlocked(
            _SplashBlockReason.playUpdateRequired,
            statusMessage: 'Update required.',
          );
        }
      case GooglePlayUpdateGateStatus.checkFailed:
        _setBlocked(
          _SplashBlockReason.playUpdateCheckFailed,
          statusMessage: 'Could not check for Google Play updates.',
        );
    }
  }

  Future<void> _startImmediateGooglePlayUpdate() async {
    _setActiveStatus('Opening Google Play update...');

    final result = await _googlePlayUpdateGate.performImmediateUpdate();
    if (!mounted) return;

    if (result == ImmediateUpdateLaunchResult.success) {
      _isCheckingStartup = false;
      await _runStartupChecks();
      return;
    }

    _setBlocked(
      _SplashBlockReason.playUpdateRequired,
      statusMessage: 'Update required.',
    );
  }

  Future<void> _openGooglePlayListing() async {
    await _googlePlayUpdateGate.openStoreListing();
  }

  Future<void> _checkShorebirdUpdates() async {
    // Check if Shorebird is available
    if (!_updater.isAvailable) {
      _checkAuthStatus();
      return;
    }

    try {
      setState(() => _statusMessage = 'Checking for updates...');

      final status = await _updater.checkForUpdate();

      if (!mounted) return;

      switch (status) {
        case UpdateStatus.outdated:
          await _downloadUpdate();
        case UpdateStatus.upToDate:
          _checkAuthStatus();
        case UpdateStatus.restartRequired:
          _showRestartMessage();
        case UpdateStatus.unavailable:
          _checkAuthStatus();
      }
    } catch (_) {
      AppLogger.e('Update check failed');
      _checkAuthStatus();
    }
  }

  Future<void> _downloadUpdate() async {
    try {
      setState(() => _statusMessage = 'Downloading update...');

      await _updater.update();

      if (!mounted) return;

      CoreSnackBar.show(
        context,
        message: "Update downloaded. Please restart the app to apply changes.",
        level: SnackBarLevel.info,
      );

      await Future.delayed(const Duration(seconds: 2));
      exit(0);
    } on UpdateException {
      AppLogger.e('Update download failed');
      _checkAuthStatus();
    } catch (_) {
      AppLogger.e('Update download failed unexpectedly');
      _checkAuthStatus();
    }
  }

  void _showRestartMessage() async {
    if (mounted) {
      CoreSnackBar.show(
        context,
        message: "A new patch is ready! Please restart the app.",
        level: SnackBarLevel.info,
      );
      await Future.delayed(const Duration(seconds: 2));
      exit(0);
    }
  }

  void _checkAuthStatus() {
    _isCheckingStartup = false;
    setState(() => _statusMessage = 'Checking authentication...');
    context.read<AuthBloc>().add(AuthCheckStatus());
  }

  void _setActiveStatus(String statusMessage) {
    if (!mounted) return;
    setState(() {
      _blockReason = null;
      _statusMessage = statusMessage;
    });
  }

  void _setBlocked(_SplashBlockReason reason, {required String statusMessage}) {
    if (!mounted) return;
    setState(() {
      _isCheckingStartup = false;
      _blockReason = reason;
      _statusMessage = statusMessage;
    });
  }

  void _navigateToLogin() {
    if (mounted) context.go(AppRoutes.login);
  }

  void _navigateToDashboard() {
    if (mounted) context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthSuccess) {
            _navigateToDashboard();
          } else if (state is AuthInitial || state is AuthFailure) {
            _navigateToLogin();
          }
        },
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: _blockReason == null
                ? _StartupProgress(statusMessage: _statusMessage)
                : _StartupBlock(
                    reason: _blockReason!,
                    statusMessage: _statusMessage,
                    availableVersionCode: _availableVersionCode,
                    onRetry: _runStartupChecks,
                    onOpenStore: _openGooglePlayListing,
                  ),
          ),
        ),
      ),
    );
  }
}

class _StartupProgress extends StatelessWidget {
  const _StartupProgress({required this.statusMessage});

  final String statusMessage;

  @override
  Widget build(BuildContext context) {
    return BrandLoadingIndicator(statusMessage: statusMessage);
  }
}

class _StartupBlock extends StatelessWidget {
  const _StartupBlock({
    required this.reason,
    required this.statusMessage,
    required this.onRetry,
    required this.onOpenStore,
    this.availableVersionCode,
  });

  final _SplashBlockReason reason;
  final String statusMessage;
  final int? availableVersionCode;
  final VoidCallback onRetry;
  final VoidCallback onOpenStore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isUpdateBlock = reason == _SplashBlockReason.playUpdateRequired;
    final title = switch (reason) {
      _SplashBlockReason.offline => 'No internet connection',
      _SplashBlockReason.playUpdateRequired => 'Update required',
      _SplashBlockReason.playUpdateCheckFailed => 'Update check failed',
    };
    final body = switch (reason) {
      _SplashBlockReason.offline =>
        'NexusFlow needs internet to check updates and sign you in. Reconnect, then try again.',
      _SplashBlockReason.playUpdateRequired =>
        availableVersionCode == null
            ? 'A newer Google Play version is required before the app can continue.'
            : 'Version code $availableVersionCode is required before the app can continue.',
      _SplashBlockReason.playUpdateCheckFailed =>
        'NexusFlow could not confirm whether a required Google Play update exists. Check your connection and try again.',
    };

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: BrandMark()),
          const SizedBox(height: 28),
          Icon(
            isUpdateBlock
                ? Icons.system_update_alt_rounded
                : Icons.wifi_off_rounded,
            size: 44,
            color: colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            statusMessage,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          if (isUpdateBlock)
            FilledButton.icon(
              onPressed: onOpenStore,
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Open Google Play'),
            )
          else
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          if (isUpdateBlock) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('I updated, check again'),
            ),
          ],
        ],
      ),
    );
  }
}
