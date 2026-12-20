import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../timeline/data/timeline_models.dart' show groupedNumber;
import '../../timeline/look/li_look.dart';
import 'manage_kit.dart';

/// One line of the analytics chart: a value per day, in [colour], solid or dashed (5 on, 5 off).
class ChartLine {
  const ChartLine({required this.values, required this.colour, this.dashed = false});

  final List<int> values;
  final Color colour;
  final bool dashed;
}

/// The y axis of the analytics chart (GROUPS.md §2.15): from 0 in whole numbers, a round step (1, 2, 5, 10, 20, 50…)
/// no smaller than a quarter of the highest value, so at most five gridlines; [top] is the highest gridline.
({int step, int top}) chartScale(int highest) {
  final max = highest < 0 ? 0 : highest;
  var step = 1;
  if (max > 4) {
    final raw = max / 4;
    var magnitude = 1;
    while (magnitude * 10 <= raw) {
      magnitude *= 10;
    }
    step = [1, 2, 5, 10].map((m) => m * magnitude).firstWhere((s) => s >= raw);
  }
  final top = math.max(step, (max / step).ceil() * step);
  return (step: step, top: top);
}

/// Which days of [count] carry a label under the chart: every day up to six, else six spread evenly from the first
/// to the last.
List<int> chartLabelDays(int count) {
  if (count <= 0) return const [];
  if (count <= 6) return [for (var i = 0; i < count; i++) i];
  return [for (var k = 0; k < 6; k++) ((count - 1) * k / 5).round()];
}

/// The analytics line chart (GROUPS.md §2.15), drawn natively (the app has no chart package): the y axis from 0 with
/// at most five 1 dp #E8E8E8 gridlines and their values 12/400 #666666 at the left; at most six day labels ("19 Nov")
/// under it; one 2 dp line per [lines] entry through a marker per day (a dot of 3 dp radius: the website's ApexCharts
/// marker size 3). The labels sit centred under their days, which is why the first and last days are drawn a label's
/// half-width in from the ends.
class GroupAnalyticsChart extends StatelessWidget {
  const GroupAnalyticsChart({super.key, required this.days, required this.lines, this.semanticLabel});

  final List<DateTime> days;
  final List<ChartLine> lines;

  /// What a screen reader says for the chart (its card's title).
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: semanticLabel,
    child: CustomPaint(
      size: Size.infinite,
      painter: _ChartPainter(days: days, lines: lines, scaler: MediaQuery.textScalerOf(context)),
    ),
  );
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({required this.days, required this.lines, required this.scaler});

  final List<DateTime> days;
  final List<ChartLine> lines;
  final TextScaler scaler;

  /// The marker's radius, the line's width, the gap between the y labels and the plot, the x labels' gap.
  static const _marker = 3.0;
  static const _stroke = 2.0;
  static const _labelGap = 8.0;
  static const _dayGap = 6.0;
  static const _dash = 5.0;

  TextPainter _label(String text) => TextPainter(
    text: TextSpan(text: text, style: LiType.chartLabel),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final highest = lines.fold<int>(0, (m, l) => l.values.fold<int>(m, math.max));
    final scale = chartScale(highest);
    final ticks = [for (var v = 0; v <= scale.top; v += scale.step) v];
    final yLabels = [for (final v in ticks) _label(groupedNumber(v))];
    final yWidth = yLabels.fold<double>(0, (w, p) => math.max(w, p.width));

    final count = days.length;
    final labelled = chartLabelDays(count);
    final xLabels = {for (final i in labelled) i: _label(webDayShort(days[i]))};
    final firstHalf = labelled.isEmpty ? 0.0 : xLabels[labelled.first]!.width / 2;
    final lastHalf = labelled.isEmpty ? 0.0 : xLabels[labelled.last]!.width / 2;
    final xHeight = xLabels.isEmpty ? 0.0 : xLabels.values.first.height;
    final yHalf = yLabels.isEmpty ? 0.0 : yLabels.first.height / 2;

    final left = math.max(yWidth + _labelGap, firstHalf);
    final right = size.width - math.max(lastHalf, _marker);
    final top = math.max(yHalf, _marker);
    final bottom = size.height - xHeight - _dayGap;
    double yOf(num v) => bottom - (v / scale.top) * (bottom - top);
    double xOf(int i) => count <= 1 ? (left + right) / 2 : left + i * (right - left) / (count - 1);

    final grid = Paint()
      ..color = LiLook.divider
      ..strokeWidth = LiLook.hairline;
    for (final (i, v) in ticks.indexed) {
      final y = yOf(v);
      canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      final label = yLabels[i];
      label.paint(canvas, Offset(left - _labelGap - label.width, y - label.height / 2));
    }
    for (final i in labelled) {
      final label = xLabels[i]!;
      label.paint(canvas, Offset(xOf(i) - label.width / 2, bottom + _dayGap));
    }

    for (final line in lines) {
      if (line.values.isEmpty) continue;
      final points = [
        for (var i = 0; i < math.min(count, line.values.length); i++) Offset(xOf(i), yOf(line.values[i])),
      ];
      if (points.isEmpty) continue;
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeJoin = StrokeJoin.round
        ..color = line.colour
        ..isAntiAlias = true;
      canvas.drawPath(line.dashed ? _dashed(path) : path, stroke);
      final dot = Paint()
        ..color = line.colour
        ..isAntiAlias = true;
      for (final p in points) {
        canvas.drawCircle(p, _marker, dot);
      }
    }
    for (final p in [...yLabels, ...xLabels.values]) {
      p.dispose();
    }
  }

  /// [path] cut into dashes: 5 dp on, 5 dp off along its length.
  static Path _dashed(Path path) {
    final out = Path();
    for (final ui.PathMetric metric in path.computeMetrics()) {
      var at = 0.0;
      while (at < metric.length) {
        out.addPath(metric.extractPath(at, math.min(at + _dash, metric.length)), Offset.zero);
        at += 2 * _dash;
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.days != days || old.lines != lines || old.scaler != scaler;
}

/// A legend's sample of a line: 18 dp of it in its colour, solid or dashed.
class ChartLineSample extends StatelessWidget {
  const ChartLineSample({super.key, required this.colour, this.dashed = false});

  final Color colour;
  final bool dashed;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 18, height: 2, child: CustomPaint(painter: _SamplePainter(colour, dashed)));
}

class _SamplePainter extends CustomPainter {
  const _SamplePainter(this.colour, this.dashed);

  final Color colour;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = colour;
    if (!dashed) {
      canvas.drawRect(Offset.zero & size, paint);
      return;
    }
    for (var x = 0.0; x < size.width; x += 2 * _ChartPainter._dash) {
      canvas.drawRect(Rect.fromLTWH(x, 0, math.min(_ChartPainter._dash, size.width - x), size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_SamplePainter old) => old.colour != colour || old.dashed != dashed;
}
