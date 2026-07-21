import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';

class MqttHealthIndicator extends StatelessWidget {
  const MqttHealthIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MqttConnectionBloc, MqttConnectionState>(
      builder: (context, state) {
        final model = _IndicatorModel.fromState(context, state);
        return Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: Tooltip(
            message: 'MQTT connection',
            child: IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => _showDetails(context, state),
              icon: Badge(
                smallSize: 9,
                backgroundColor: model.color,
                child: Icon(model.icon, color: model.color),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showDetails(BuildContext context, MqttConnectionState state) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final model = _IndicatorModel.fromState(sheetContext, state);
        final canRetry = state is! MqttConnected && state is! MqttPaused;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: model.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(model.icon, color: model.color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            model.title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            model.subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (state is MqttPaused) ...[
                  const SizedBox(height: 16),
                  Text('Paused because', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  ...state.reasons.map(
                    (reason) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(_pauseReasonText(reason))),
                        ],
                      ),
                    ),
                  ),
                ],
                if (state is MqttRetrying) ...[
                  const SizedBox(height: 16),
                  Text(
                    _retryText(state),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (state is MqttConnectionError && state.isPermanent) ...[
                  const SizedBox(height: 16),
                  Text(
                    state.message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: canRetry
                        ? () {
                            Navigator.of(sheetContext).pop();
                            context.read<MqttConnectionBloc>().add(
                              MqttRetryRequested(),
                            );
                          }
                        : null,
                    icon: const Icon(Icons.refresh),
                    label: Text(
                      state is MqttPaused
                          ? 'Retry unavailable while paused'
                          : 'Retry now',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _retryText(MqttRetrying state) {
    final nextRetryAt = state.nextRetryAt;
    if (nextRetryAt == null) {
      return 'Reconnect attempt ${state.attempt} is waiting for the next retry.';
    }

    final seconds = nextRetryAt.difference(DateTime.now()).inSeconds;
    if (seconds <= 0) return 'Retrying now.';
    return 'Reconnect attempt ${state.attempt} failed. Next automatic retry in ${seconds}s.';
  }

  String _pauseReasonText(MqttPauseReason reason) {
    switch (reason) {
      case MqttPauseReason.manual:
        return 'Connection was stopped manually.';
      case MqttPauseReason.noInternet:
        return 'No internet connection is available.';
      case MqttPauseReason.provisioning:
        return 'Device provisioning is in progress.';
      case MqttPauseReason.appNotForeground:
        return 'The app is not in the foreground.';
    }
  }
}

class _IndicatorModel {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _IndicatorModel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  factory _IndicatorModel.fromState(
    BuildContext context,
    MqttConnectionState state,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (state is MqttConnected) {
      return _IndicatorModel(
        title: 'MQTT connected',
        subtitle: 'Live device updates are available.',
        icon: Icons.cloud_done_rounded,
        color: Colors.green.shade600,
      );
    }

    if (state is MqttPaused) {
      return _IndicatorModel(
        title: 'MQTT paused',
        subtitle: 'Reconnect is paused by app policy.',
        icon: Icons.pause_circle_outline_rounded,
        color: Colors.orange.shade700,
      );
    }

    if (state is MqttConnecting) {
      return _IndicatorModel(
        title: 'MQTT connecting',
        subtitle: 'Opening a broker connection.',
        icon: Icons.sync_rounded,
        color: colors.primary,
      );
    }

    if (state is MqttRetrying) {
      return _IndicatorModel(
        title: 'MQTT retrying',
        subtitle: 'Automatic reconnect is backing off.',
        icon: Icons.history_rounded,
        color: colors.tertiary,
      );
    }

    if (state is MqttConnectionError) {
      return _IndicatorModel(
        title: state.isPermanent ? 'MQTT needs attention' : 'MQTT error',
        subtitle: state.isPermanent
            ? 'A connection problem needs user action.'
            : 'A reconnect attempt failed.',
        icon: Icons.error_outline_rounded,
        color: colors.error,
      );
    }

    return _IndicatorModel(
      title: 'MQTT disconnected',
      subtitle: 'Live device updates are not connected.',
      icon: Icons.cloud_off_rounded,
      color: colors.onSurfaceVariant,
    );
  }
}
