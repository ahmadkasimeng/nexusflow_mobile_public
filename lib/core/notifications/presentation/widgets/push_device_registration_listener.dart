import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/notifications/domain/usecases/register_push_device.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/push_device_registration_cancellation.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/push_notification_service.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class PushDeviceRegistrationListener extends StatefulWidget {
  const PushDeviceRegistrationListener({required this.child, super.key});

  final Widget child;

  @override
  State<PushDeviceRegistrationListener> createState() =>
      _PushDeviceRegistrationListenerState();
}

class _PushDeviceRegistrationListenerState
    extends State<PushDeviceRegistrationListener> {
  late final RegisterPushDevice _registerPushDevice;
  StreamSubscription<String>? _tokenRefreshSubscription;
  bool _registrationInFlight = false;
  bool _registrationRequested = false;
  int _authGeneration = 0;
  PushDeviceRegistrationCancellation? _activeCancellation;

  @override
  void initState() {
    super.initState();
    _registerPushDevice = serviceLocator<RegisterPushDevice>();
    _tokenRefreshSubscription = serviceLocator<PushNotificationService>()
        .tokenRefreshes
        .listen((_) {
          if (!mounted || context.read<AuthBloc>().state is! AuthSuccess) {
            return;
          }
          _replaceRegistration(context);
        });
  }

  @override
  void dispose() {
    _activeCancellation?.cancel();
    _tokenRefreshSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          current is AuthSessionEnding ||
          previous is AuthSuccess ||
          current is AuthSuccess,
      listener: (context, state) {
        _authGeneration++;
        _activeCancellation?.cancel();
        if (state is AuthSuccess) {
          _requestRegistration(context);
        } else {
          _registrationRequested = false;
        }
      },
      child: widget.child,
    );
  }

  void _requestRegistration(BuildContext context) {
    _registrationRequested = true;
    unawaited(_drainRegistrationRequests(context));
  }

  void _replaceRegistration(BuildContext context) {
    _authGeneration++;
    _activeCancellation?.cancel();
    _requestRegistration(context);
  }

  Future<void> _drainRegistrationRequests(BuildContext context) async {
    if (_registrationInFlight) return;
    _registrationInFlight = true;

    try {
      while (_registrationRequested) {
        _registrationRequested = false;
        final requestGeneration = _authGeneration;
        final cancellation = PushDeviceRegistrationCancellation();
        _activeCancellation = cancellation;
        try {
          final result = await _registerPushDevice(
            RegisterPushDeviceParams(cancellation: cancellation),
          );
          if (!mounted || !context.mounted) return;

          // A logout/account switch invalidates the UI result. A newer
          // AuthSuccess leaves _registrationRequested set, so the loop
          // performs a fresh registration for that authenticated session.
          if (requestGeneration != _authGeneration ||
              context.read<AuthBloc>().state is! AuthSuccess) {
            continue;
          }

          result.fold(
            (failure) {
              AppLogger.e(
                'Push device registration failed in UI listener',
                stackTrace: StackTrace.current,
              );
              CoreSnackBar.show(
                context,
                message: 'Notification registration failed. Please try again.',
                level: SnackBarLevel.error,
              );
            },
            (_) {
              AppLogger.i('Push device registration completed.');
              CoreSnackBar.show(
                context,
                message: 'Notification registration successful.',
              );
            },
          );
        } catch (_, stackTrace) {
          if (mounted &&
              context.mounted &&
              requestGeneration == _authGeneration &&
              context.read<AuthBloc>().state is AuthSuccess) {
            AppLogger.e(
              'Unexpected push device registration failure',
              stackTrace: stackTrace,
            );
            CoreSnackBar.show(
              context,
              message: 'Notification registration failed. Please try again.',
              level: SnackBarLevel.error,
            );
          }
        } finally {
          if (identical(_activeCancellation, cancellation)) {
            _activeCancellation = null;
          }
        }
      }
    } finally {
      _registrationInFlight = false;
    }
  }
}
