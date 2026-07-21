import 'dart:math' as math;

import 'package:flutter/material.dart';

class AuthBackground extends StatefulWidget {
  const AuthBackground({super.key, required this.child});

  final Widget child;

  @override
  State<AuthBackground> createState() => _AuthBackgroundState();
}

class _AuthBackgroundState extends State<AuthBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final backgroundColor = isDark
        ? colorScheme.surfaceContainerLow
        : colorScheme.surfaceContainerLowest;

    return DecoratedBox(
      decoration: BoxDecoration(color: backgroundColor),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final pulse = Curves.easeInOut.transform(_controller.value);
                  return Stack(
                    children: [
                      _GlowOrb(
                        alignment: const Alignment(-0.9, -0.72),
                        color: colorScheme.primary.withValues(
                          alpha: isDark
                              ? 0.16 + pulse * 0.08
                              : 0.11 + pulse * 0.05,
                        ),
                        scale: 1 + pulse * 0.08,
                      ),
                      _GlowOrb(
                        alignment: const Alignment(0.9, 0.7),
                        color: colorScheme.secondary.withValues(
                          alpha: isDark
                              ? 0.10 + (1 - pulse) * 0.06
                              : 0.08 + (1 - pulse) * 0.04,
                        ),
                        scale: 1.08 - pulse * 0.06,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _AuthGridPainter(
                  lineColor: colorScheme.primary.withValues(
                    alpha: isDark ? 0.12 : 0.08,
                  ),
                  majorLineColor: colorScheme.onSurface.withValues(
                    alpha: isDark ? 0.08 : 0.06,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(child: widget.child),
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({
    required this.alignment,
    required this.color,
    required this.scale,
  });

  final Alignment alignment;
  final Color color;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final diameter = math.max(size.width, size.height) * 0.62;

    return Align(
      alignment: alignment,
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: diameter,
          height: diameter,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                color,
                color.withValues(alpha: color.a * 0.32),
                Colors.transparent,
              ],
              stops: const [0, 0.42, 1],
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthGridPainter extends CustomPainter {
  const _AuthGridPainter({
    required this.lineColor,
    required this.majorLineColor,
  });

  final Color lineColor;
  final Color majorLineColor;

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 42.0;
    final paint = Paint()..strokeWidth = 1;

    for (var x = 0.0, index = 0; x <= size.width; x += spacing, index++) {
      paint.color = index % 4 == 0 ? majorLineColor : lineColor;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    for (var y = 0.0, index = 0; y <= size.height; y += spacing, index++) {
      paint.color = index % 4 == 0 ? majorLineColor : lineColor;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AuthGridPainter oldDelegate) {
    return oldDelegate.lineColor != lineColor ||
        oldDelegate.majorLineColor != majorLineColor;
  }
}
