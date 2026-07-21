import 'dart:math' as math;

import 'package:flutter/material.dart';

class ServoAnglePreview extends StatefulWidget {
  final double angle;
  final double min;
  final double max;

  const ServoAnglePreview({
    super.key,
    required this.angle,
    this.min = 0,
    this.max = 180,
  });

  @override
  State<ServoAnglePreview> createState() => _ServoAnglePreviewState();
}

class _ServoAnglePreviewState extends State<ServoAnglePreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _animation;
  late double _displayedAngle;

  @override
  void initState() {
    super.initState();
    _displayedAngle = _clampAngle(widget.angle);
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 180),
        )..addListener(() {
          setState(() {
            _displayedAngle = _animation.value;
          });
        });
    _animation = AlwaysStoppedAnimation<double>(_displayedAngle);
  }

  @override
  void didUpdateWidget(covariant ServoAnglePreview oldWidget) {
    super.didUpdateWidget(oldWidget);

    final target = _clampAngle(widget.angle);
    if ((target - _displayedAngle).abs() < 0.5) {
      _displayedAngle = target;
      return;
    }

    final delta = target - _displayedAngle;
    final overshoot = (delta * 0.1).clamp(-7.0, 7.0);
    final stopKick = (target + overshoot).clamp(widget.min, widget.max);
    final duration = (120 + delta.abs() * 1.3).clamp(150, 330).round();

    _animation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: _displayedAngle,
          end: stopKick.toDouble(),
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 72,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: stopKick.toDouble(),
          end: target,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 28,
      ),
    ]).animate(_controller);

    _controller.duration = Duration(milliseconds: duration);
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _clampAngle(double value) {
    return value.clamp(widget.min, widget.max).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final normalized = widget.max == widget.min
        ? 0.0
        : ((_displayedAngle - widget.min) / (widget.max - widget.min)).clamp(
            0.0,
            1.0,
          );

    return Container(
      height: 118,
      width: double.infinity,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          SizedBox(
            width: 112,
            height: 94,
            child: CustomPaint(
              painter: _ServoPreviewPainter(
                normalized: normalized,
                angle: _displayedAngle,
                colorScheme: colorScheme,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_displayedAngle.round()} deg',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Servo position',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: normalized,
                    minHeight: 5,
                    color: colorScheme.primary,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
        ],
      ),
    );
  }
}

class _ServoPreviewPainter extends CustomPainter {
  final double normalized;
  final double angle;
  final ColorScheme colorScheme;

  const _ServoPreviewPainter({
    required this.normalized,
    required this.angle,
    required this.colorScheme,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 4);
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 80, height: 72),
      const Radius.circular(14),
    );
    final faceRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 62, height: 54),
      const Radius.circular(28),
    );

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawRRect(bodyRect.shift(const Offset(0, 4)), shadowPaint);

    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colorScheme.surfaceContainerHigh,
          colorScheme.surface.withValues(alpha: 0.95),
        ],
      ).createShader(bodyRect.outerRect);
    canvas.drawRRect(bodyRect, bodyPaint);

    final facePaint = Paint()
      ..color = colorScheme.surface.withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(faceRect, facePaint);

    final faceStroke = Paint()
      ..color = colorScheme.outlineVariant.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(faceRect, faceStroke);

    final screwPaint = Paint()
      ..color = colorScheme.onSurfaceVariant.withValues(alpha: 0.78);
    for (final offset in const [
      Offset(-29, -27),
      Offset(29, -27),
      Offset(-29, 27),
      Offset(29, 27),
    ]) {
      canvas.drawCircle(center + offset, 5.8, screwPaint);
    }

    const sweepStart = -math.pi / 2;
    const sweepAmount = math.pi;
    final servoRadians = sweepStart + sweepAmount * normalized;
    final armLength = size.width * 0.25;
    final armVector = Offset(
      math.cos(servoRadians) * armLength,
      math.sin(servoRadians) * armLength,
    );

    final angleArcPaint = Paint()
      ..color = colorScheme.primary.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 26),
      sweepStart,
      (servoRadians - sweepStart).clamp(0, sweepAmount).toDouble(),
      false,
      angleArcPaint,
    );

    final armPaint = Paint()
      ..color = colorScheme.primary
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center - armVector * 0.62, center + armVector, armPaint);

    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center - armVector * 0.48 + const Offset(0, -2),
      center + armVector * 0.78 + const Offset(0, -2),
      highlightPaint,
    );

    final hubPaint = Paint()..color = colorScheme.primary;
    canvas.drawCircle(center, 12, hubPaint);
    canvas.drawCircle(
      center,
      5,
      Paint()..color = colorScheme.surface.withValues(alpha: 0.72),
    );

    final needlePaint = Paint()
      ..color = colorScheme.onSurfaceVariant.withValues(alpha: 0.32)
      ..strokeWidth = 1;
    final angleLabel = '${angle.round()}°';
    final textPainter = TextPainter(
      text: TextSpan(
        text: angleLabel,
        style: TextStyle(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final textOffset = Offset(
      center.dx - textPainter.width / 2,
      bodyRect.outerRect.bottom + 5,
    );
    canvas.drawLine(
      Offset(center.dx, bodyRect.outerRect.bottom - 2),
      Offset(center.dx, bodyRect.outerRect.bottom + 3),
      needlePaint,
    );
    textPainter.paint(canvas, textOffset);
  }

  @override
  bool shouldRepaint(covariant _ServoPreviewPainter oldDelegate) {
    return oldDelegate.normalized != normalized ||
        oldDelegate.angle != angle ||
        oldDelegate.colorScheme != colorScheme;
  }
}
