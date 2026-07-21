import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';

class AlertFocusHighlight extends StatefulWidget {
  const AlertFocusHighlight({
    required this.active,
    required this.notificationId,
    required this.severity,
    required this.moduleName,
    required this.child,
    super.key,
  });

  final bool active;
  final String notificationId;
  final PushNotificationSeverity severity;
  final String moduleName;
  final Widget child;

  @override
  State<AlertFocusHighlight> createState() => _AlertFocusHighlightState();
}

class _AlertFocusHighlightState extends State<AlertFocusHighlight>
    with SingleTickerProviderStateMixin {
  static const _pulseDuration = Duration(milliseconds: 650);
  static const _pulseLifetime = Duration(milliseconds: 2600);

  late final AnimationController _controller;
  Timer? _stopTimer;
  bool _reduceMotion = false;
  String? _pulsedNotificationId;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _pulseDuration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion == reduceMotion) {
      if (widget.active &&
          _pulsedNotificationId != widget.notificationId &&
          !_controller.isAnimating) {
        _startPulse();
      }
      return;
    }

    _reduceMotion = reduceMotion;
    if (_reduceMotion) {
      _stopPulse();
    } else if (widget.active) {
      _startPulse();
    }
  }

  @override
  void didUpdateWidget(covariant AlertFocusHighlight oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isNewFocus =
        oldWidget.notificationId != widget.notificationId ||
        (!oldWidget.active && widget.active);
    if (!widget.active) {
      _stopPulse();
    } else if (isNewFocus && !_reduceMotion) {
      _startPulse();
    }
  }

  @override
  void dispose() {
    _stopTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startPulse() {
    if (!widget.active || _reduceMotion) return;
    _pulsedNotificationId = widget.notificationId;
    _stopTimer?.cancel();
    _controller
      ..reset()
      ..repeat(reverse: true);
    _stopTimer = Timer(_pulseLifetime, _stopPulse);
  }

  void _stopPulse() {
    _stopTimer?.cancel();
    _stopTimer = null;
    _controller
      ..stop()
      ..value = 0;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;

    final theme = Theme.of(context);
    final color = switch (widget.severity) {
      PushNotificationSeverity.critical => theme.colorScheme.error,
      PushNotificationSeverity.warning =>
        theme.extension<AppThemeExtension>()?.warning ??
            theme.colorScheme.tertiary,
      PushNotificationSeverity.info => theme.colorScheme.primary,
    };
    final severityLabel = switch (widget.severity) {
      PushNotificationSeverity.critical => 'Critical alert source',
      PushNotificationSeverity.warning => 'Warning source',
      PushNotificationSeverity.info => 'Notification source',
    };

    return Semantics(
      container: true,
      liveRegion: true,
      label: '$severityLabel: ${widget.moduleName}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 20, 0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: color.withValues(alpha: 0.55)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.notification_important_rounded,
                        size: 15,
                        color: color,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        severityLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final pulse = _reduceMotion
                  ? 0.0
                  : Curves.easeInOut.transform(_controller.value);
              return Transform.scale(
                scale: 1 + (pulse * 0.012),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    child!,
                    Positioned(
                      left: 16,
                      right: 16,
                      top: 6,
                      bottom: 6,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: color.withValues(
                                alpha: 0.78 + (pulse * 0.22),
                              ),
                              width: 2 + pulse,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: color.withValues(
                                  alpha: 0.12 + (pulse * 0.16),
                                ),
                                blurRadius: 8 + (pulse * 12),
                                spreadRadius: pulse * 3,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
