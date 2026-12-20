import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Where a block of text's lines fall as this host lays it out: its first and last baselines below its top, its
/// height and how many lines it took.
///
/// The group page places its words by their baselines, as LinkedIn's were measured (GROUPS.md §2.2, §6: Flutter rounds
/// each line's height to a whole dp and the test host measures Roboto on other metrics, so a box sized from LinkedIn's
/// line heights would put the words elsewhere). A widget lays the same words out with the same style, width and line
/// limit, so it draws them where these facts say.
class LineFacts {
  const LineFacts({required this.first, required this.last, required this.height, required this.lines});

  /// The first line's baseline below the block's top.
  final double first;

  /// The last line's baseline below the block's top.
  final double last;
  final double height;
  final int lines;

  /// [text] laid out [width] wide (no more than [maxLines], the last one cut with "…").
  factory LineFacts.of(InlineSpan text, double width, TextScaler scaler, {int? maxLines, TextAlign? align}) {
    final painter = TextPainter(
      text: text,
      textDirection: TextDirection.ltr,
      textAlign: align ?? TextAlign.start,
      textScaler: scaler,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '…',
    )..layout(maxWidth: math.max(0, width));
    final metrics = painter.computeLineMetrics();
    final first = metrics.isEmpty
        ? painter.computeDistanceToActualBaseline(TextBaseline.alphabetic)
        : metrics.first.baseline;
    final facts = LineFacts(
      first: first,
      last: metrics.isEmpty ? first : metrics.last.baseline,
      height: painter.height,
      lines: math.max(1, metrics.length),
    );
    painter.dispose();
    return facts;
  }

  /// One line of [style]: where its baseline sits below its top.
  static double ascentOf(TextStyle style, TextScaler scaler) =>
      LineFacts.of(TextSpan(text: 'Hg', style: style), double.infinity, scaler).first;

  /// One line of [style]: the part of it below its baseline.
  static double descentOf(TextStyle style, TextScaler scaler) {
    final line = LineFacts.of(TextSpan(text: 'Hg', style: style), double.infinity, scaler);
    return line.height - line.first;
  }

  /// The part of the block below its last baseline.
  double get below => height - last;
}

/// [child] (text) with its first baseline [baseline] below the top of a box [height] tall: one line of a group screen
/// set where LinkedIn's sat.
class BaselineLine extends StatelessWidget {
  const BaselineLine({super.key, required this.height, required this.baseline, required this.child});

  final double height;
  final double baseline;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Align(
      alignment: Alignment.topLeft,
      child: Baseline(baseline: baseline, baselineType: TextBaseline.alphabetic, child: child),
    ),
  );
}

/// Half a capital's height of [style] (Roboto's caps are 1456 of 2048 units) plus the fifth of a dp LinkedIn's centred
/// words sit lower by: where a single line's baseline goes to centre its caps on a row.
double capHalfOf(TextStyle style) => (style.fontSize ?? 14) * 1456 / 2048 / 2 + 0.2;
