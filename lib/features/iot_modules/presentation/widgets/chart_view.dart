import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_color.dart';

enum IoTChartType { line, spline, step }

typedef ChartValueFormatter = String Function(double value);
typedef ChartTimeFormatter = String Function(DateTime time);

class ChartDataPoint {
  final DateTime time;
  final double value;

  const ChartDataPoint({required this.time, required this.value});
}

class ChartSeries {
  final String label;
  final List<ChartDataPoint> points;
  final Color color;
  final String? unit;
  final ChartValueFormatter? valueFormatter;

  const ChartSeries({
    required this.label,
    required this.points,
    this.color = AppPallete.cyan,
    this.unit,
    this.valueFormatter,
  });
}

class ChartConfiguration {
  final IoTChartType type;
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color lineColor;
  final double? minY;
  final double? maxY;
  final double height;
  final int yDivisions;
  final bool showGrid;
  final bool showAxisLabels;
  final bool showLatestValue;
  final String emptyLabel;
  final ChartValueFormatter? valueFormatter;
  final ChartTimeFormatter? timeFormatter;

  const ChartConfiguration({
    required this.title,
    this.type = IoTChartType.line,
    this.subtitle,
    this.icon,
    this.lineColor = AppPallete.cyan,
    this.minY,
    this.maxY,
    this.height = 180,
    this.yDivisions = 4,
    this.showGrid = true,
    this.showAxisLabels = true,
    this.showLatestValue = true,
    this.emptyLabel = 'No chart data yet',
    this.valueFormatter,
    this.timeFormatter,
  }) : assert(height > 0),
       assert(yDivisions > 0),
       assert(minY == null || maxY == null || minY < maxY);
}

class ChartView extends StatelessWidget {
  final ChartConfiguration configuration;
  final List<ChartSeries> series;
  final VoidCallback? onClear;

  const ChartView({
    super.key,
    required this.configuration,
    required List<ChartDataPoint> points,
    this.onClear,
  }) : series = const [],
       _points = points;

  const ChartView.multi({
    super.key,
    required this.configuration,
    required this.series,
    this.onClear,
  }) : _points = const [];

  final List<ChartDataPoint> _points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chartSeries = series.isNotEmpty
        ? series
        : [
            ChartSeries(
              label: configuration.title,
              points: _points,
              color: configuration.lineColor,
            ),
          ];
    final visibleSeries = chartSeries
        .where((item) => item.points.isNotEmpty)
        .toList(growable: false);
    final showHeaderLatestValue =
        series.isEmpty && configuration.showLatestValue;
    final latestPoint = visibleSeries.isEmpty
        ? null
        : visibleSeries
              .expand((item) => item.points)
              .reduce((a, b) => a.time.isAfter(b.time) ? a : b);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ChartHeader(
            configuration: configuration,
            latestPoint: latestPoint,
            showLatestValue: showHeaderLatestValue,
            onClear: onClear,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: configuration.height,
            width: double.infinity,
            child: visibleSeries.isEmpty
                ? _EmptyChart(label: configuration.emptyLabel)
                : CustomPaint(
                    painter: _ChartPainter(
                      configuration: configuration,
                      series: visibleSeries,
                      axisColor: theme.colorScheme.outlineVariant,
                      labelColor: theme.colorScheme.onSurfaceVariant,
                      gridColor: theme.colorScheme.outlineVariant,
                    ),
                  ),
          ),
          if (series.isNotEmpty && visibleSeries.isNotEmpty) ...[
            const SizedBox(height: 10),
            _ChartLegend(series: visibleSeries),
          ],
        ],
      ),
    );
  }
}

class _ChartHeader extends StatelessWidget {
  final ChartConfiguration configuration;
  final ChartDataPoint? latestPoint;
  final bool showLatestValue;
  final VoidCallback? onClear;

  const _ChartHeader({
    required this.configuration,
    required this.latestPoint,
    required this.showLatestValue,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final latestLabel = latestPoint == null
        ? '--'
        : _formatValue(configuration, latestPoint!.value);

    return Row(
      children: [
        if (configuration.icon != null) ...[
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: configuration.lineColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              configuration.icon,
              size: 16,
              color: configuration.lineColor,
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                configuration.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (configuration.subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  configuration.subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (showLatestValue) ...[
          const SizedBox(width: 8),
          Text(
            latestLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              color: configuration.lineColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
        if (onClear != null) ...[
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Clear chart',
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            onPressed: onClear,
            icon: const Icon(Icons.clear_all_rounded),
          ),
        ],
      ],
    );
  }
}

class _EmptyChart extends StatelessWidget {
  final String label;

  const _EmptyChart({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.24,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  final List<ChartSeries> series;

  const _ChartLegend({required this.series});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: series.map((item) {
        final latestPoint = item.points.reduce(
          (a, b) => a.time.isAfter(b.time) ? a : b,
        );
        final latestLabel = _formatSeriesValue(item, latestPoint.value);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: item.color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              item.label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              latestLabel,
              style: theme.textTheme.labelSmall?.copyWith(
                color: item.color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        );
      }).toList(),
    );
  }
}

class _ChartPainter extends CustomPainter {
  static const double _leftPadding = 42;
  static const double _rightPadding = 12;
  static const double _topPadding = 10;
  static const double _bottomPadding = 24;

  final ChartConfiguration configuration;
  final List<ChartSeries> series;
  final Color axisColor;
  final Color labelColor;
  final Color gridColor;

  _ChartPainter({
    required this.configuration,
    required this.series,
    required this.axisColor,
    required this.labelColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final plotRect = Rect.fromLTRB(
      configuration.showAxisLabels ? _leftPadding : 4,
      _topPadding,
      size.width - _rightPadding,
      size.height - (configuration.showAxisLabels ? _bottomPadding : 4),
    );

    if (plotRect.width <= 0 || plotRect.height <= 0) return;

    final bounds = _ChartBounds.fromSeries(
      series,
      minY: configuration.minY,
      maxY: configuration.maxY,
    );

    _drawGridAndLabels(canvas, plotRect, bounds);
    _drawSeries(canvas, plotRect, bounds);
  }

  void _drawGridAndLabels(Canvas canvas, Rect plotRect, _ChartBounds bounds) {
    final axisPaint = Paint()
      ..color = axisColor.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.55)
      ..strokeWidth = 1;

    if (configuration.showGrid) {
      for (var i = 0; i <= configuration.yDivisions; i++) {
        final dy =
            plotRect.top + plotRect.height * i / configuration.yDivisions;
        canvas.drawLine(
          Offset(plotRect.left, dy),
          Offset(plotRect.right, dy),
          gridPaint,
        );
      }
    }

    canvas.drawLine(plotRect.bottomLeft, plotRect.bottomRight, axisPaint);
    canvas.drawLine(plotRect.bottomLeft, plotRect.topLeft, axisPaint);

    if (!configuration.showAxisLabels) return;

    for (var i = 0; i <= configuration.yDivisions; i++) {
      final value =
          bounds.maxY -
          ((bounds.maxY - bounds.minY) * i / configuration.yDivisions);
      final dy = plotRect.top + plotRect.height * i / configuration.yDivisions;
      _drawText(
        canvas,
        _formatValue(configuration, value),
        Offset(plotRect.left - 8, dy),
        TextAlign.right,
        labelColor,
      );
    }

    _drawText(
      canvas,
      _formatTime(configuration, bounds.minTime),
      Offset(plotRect.left, plotRect.bottom + 14),
      TextAlign.left,
      labelColor,
    );
    _drawText(
      canvas,
      _formatTime(configuration, bounds.maxTime),
      Offset(plotRect.right, plotRect.bottom + 14),
      TextAlign.right,
      labelColor,
    );
  }

  void _drawSeries(Canvas canvas, Rect plotRect, _ChartBounds bounds) {
    for (final item in series) {
      final offsets = item.points
          .map((point) => _mapPoint(point, plotRect, bounds))
          .toList(growable: false);
      if (offsets.isEmpty) continue;

      final linePaint = Paint()
        ..color = item.color
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      if (offsets.length == 1) {
        canvas.drawCircle(offsets.first, 4, Paint()..color = item.color);
        continue;
      }

      canvas.drawPath(_buildPath(offsets), linePaint);

      final latest = offsets.last;
      canvas.drawCircle(
        latest,
        4,
        Paint()
          ..color = item.color
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        latest,
        7,
        Paint()
          ..color = item.color.withValues(alpha: 0.18)
          ..style = PaintingStyle.fill,
      );
    }
  }

  Path _buildPath(List<Offset> points) {
    switch (configuration.type) {
      case IoTChartType.step:
        return _buildStepPath(points);
      case IoTChartType.spline:
        return _buildSplinePath(points);
      case IoTChartType.line:
        return _buildLinePath(points);
    }
  }

  Path _buildLinePath(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    return path;
  }

  Path _buildStepPath(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      path.lineTo(current.dx, previous.dy);
      path.lineTo(current.dx, current.dy);
    }
    return path;
  }

  Path _buildSplinePath(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final current = points[i];
      final next = points[i + 1];
      final controlDistance = (next.dx - current.dx) / 2;
      path.cubicTo(
        current.dx + controlDistance,
        current.dy,
        next.dx - controlDistance,
        next.dy,
        next.dx,
        next.dy,
      );
    }
    return path;
  }

  Offset _mapPoint(ChartDataPoint point, Rect plotRect, _ChartBounds bounds) {
    final xRange = math.max(
      1,
      bounds.maxTime.difference(bounds.minTime).inMilliseconds,
    );
    final xProgress =
        point.time.difference(bounds.minTime).inMilliseconds / xRange;
    final yRange = bounds.maxY - bounds.minY;
    final yProgress = yRange == 0 ? 0.5 : (point.value - bounds.minY) / yRange;

    return Offset(
      plotRect.left + plotRect.width * xProgress.clamp(0.0, 1.0),
      plotRect.bottom - plotRect.height * yProgress.clamp(0.0, 1.0),
    );
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    TextAlign align,
    Color color,
  ) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 72);

    final dx = switch (align) {
      TextAlign.right => offset.dx - textPainter.width,
      TextAlign.center => offset.dx - textPainter.width / 2,
      _ => offset.dx,
    };
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, offset.dx + 80, offset.dy + 20));
    textPainter.paint(canvas, Offset(dx, offset.dy - textPainter.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) {
    return oldDelegate.configuration != configuration ||
        oldDelegate.series != series ||
        oldDelegate.axisColor != axisColor ||
        oldDelegate.labelColor != labelColor ||
        oldDelegate.gridColor != gridColor;
  }
}

class _ChartBounds {
  final DateTime minTime;
  final DateTime maxTime;
  final double minY;
  final double maxY;

  const _ChartBounds({
    required this.minTime,
    required this.maxTime,
    required this.minY,
    required this.maxY,
  });

  factory _ChartBounds.fromSeries(
    List<ChartSeries> series, {
    double? minY,
    double? maxY,
  }) {
    final points = series.expand((item) => item.points).toList(growable: false);
    var minTime = points.first.time;
    var maxTime = points.first.time;
    var dataMinY = points.first.value;
    var dataMaxY = points.first.value;

    for (final point in points.skip(1)) {
      if (point.time.isBefore(minTime)) minTime = point.time;
      if (point.time.isAfter(maxTime)) maxTime = point.time;
      dataMinY = math.min(dataMinY, point.value);
      dataMaxY = math.max(dataMaxY, point.value);
    }

    if (minTime == maxTime) {
      minTime = minTime.subtract(const Duration(seconds: 30));
      maxTime = maxTime.add(const Duration(seconds: 30));
    }

    var resolvedMinY = minY ?? dataMinY;
    var resolvedMaxY = maxY ?? dataMaxY;
    if (resolvedMinY == resolvedMaxY) {
      final padding = resolvedMinY == 0 ? 1.0 : resolvedMinY.abs() * 0.12;
      resolvedMinY -= padding;
      resolvedMaxY += padding;
    } else {
      final padding = (resolvedMaxY - resolvedMinY) * 0.08;
      if (minY == null) resolvedMinY -= padding;
      if (maxY == null) resolvedMaxY += padding;
    }

    return _ChartBounds(
      minTime: minTime,
      maxTime: maxTime,
      minY: resolvedMinY,
      maxY: resolvedMaxY,
    );
  }
}

String _formatValue(ChartConfiguration configuration, double value) {
  final formatter = configuration.valueFormatter;
  if (formatter != null) return formatter(value);
  return _formatPlainValue(value);
}

String _formatSeriesValue(ChartSeries series, double value) {
  final formatter = series.valueFormatter;
  if (formatter != null) return formatter(value);
  final formatted = _formatPlainValue(value);
  final unit = series.unit;
  if (unit == null || unit.isEmpty) return formatted;
  return '$formatted $unit';
}

String _formatPlainValue(double value) {
  if (value.abs() >= 100 || value == value.roundToDouble()) {
    return value.round().toString();
  }
  return value.toStringAsFixed(1);
}

String _formatTime(ChartConfiguration configuration, DateTime time) {
  final formatter = configuration.timeFormatter;
  if (formatter != null) return formatter(time);
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}
