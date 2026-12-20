/// The glyphs Manage my network's rows need that the LinkedIn kit (`LiGlyph`) does not draw: Events (LinkedIn's
/// calendar, measured), Chapters and Councils (ICR's own places, which LinkedIn has no glyph for, drawn in the same
/// line weight and size).
///
/// Measured on `n18-more-tab.png` (1080 x 2400 px, 2.625 px per dp), the Events row's calendar:
/// - ink x 84-132 px (18.48 dp wide), y 732-782 px (19.43 dp tall), centred in the 24 dp glyph box; #1A1A1A, as every
///   glyph of those rows (`LiLook.text`; the groups glyph and the words are #1A1A1A too, the chevron #666666);
/// - lines 3.5 px (1.33 dp): the verticals 85-88 and 128-131 px, the top line 739-742, the bottom 778-781;
/// - the band under the top line, centred 751 px (2.42 dp above the centre); the two rings 95-97 and 119-121 px
///   (centres 4.67 dp either side), from the ink's top (y 732) down to the top line;
/// - the top corners square, the bottom ones rounded (an outer radius of 8 px, 2.4 dp to the line's middle).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../timeline/look/li_look.dart';

/// Which of the places' glyphs.
enum MnPlaceGlyph {
  /// LinkedIn's Events calendar (n18).
  calendar,

  /// Chapters (a city's members): a map pin.
  chapter,

  /// Councils (a field's practitioners): a building with columns.
  council,
}

/// [glyph] in a 24 dp box (scaled to [size]), in [color] (#1A1A1A, n18's).
class MnPlaceIcon extends StatelessWidget {
  const MnPlaceIcon(this.glyph, {super.key, this.size = 24, this.color = LiLook.text});

  final MnPlaceGlyph glyph;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _PlacePainter(glyph, color)),
  );
}

/// The line every place glyph is drawn with: n18's calendar's 3.5 px.
const _stroke = 3.5 / LiLook.refDpr;

class _PlacePainter extends CustomPainter {
  const _PlacePainter(this.glyph, this.color);

  final MnPlaceGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeJoin = StrokeJoin.round;
    switch (glyph) {
      case MnPlaceGlyph.calendar:
        _calendar(canvas, line);
      case MnPlaceGlyph.chapter:
        _pin(canvas, line);
      case MnPlaceGlyph.council:
        _columns(canvas, line);
    }
    canvas.restore();
  }

  /// n18's calendar, about the box's centre (12, 12): the frame's line centres 8.57 dp either side, 6.38 above and
  /// 8.57 below; the band 2.42 dp above; the rings 4.67 dp either side, from 9.62 dp above to the frame's top.
  static void _calendar(Canvas canvas, Paint line) {
    const left = 12 - 8.57, right = 12 + 8.57, top = 12 - 6.38, bottom = 12 + 8.57, corner = 2.4;
    final frame = Path()
      ..moveTo(left, top)
      ..lineTo(right, top)
      ..lineTo(right, bottom - corner)
      ..arcToPoint(const Offset(right - corner, bottom), radius: const Radius.circular(corner))
      ..lineTo(left + corner, bottom)
      ..arcToPoint(const Offset(left, bottom - corner), radius: const Radius.circular(corner))
      ..close();
    canvas.drawPath(frame, line..strokeJoin = StrokeJoin.miter);
    canvas.drawLine(const Offset(left, 12 - 2.42), const Offset(right, 12 - 2.42), line);
    final ring = Paint()
      ..color = line.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.butt;
    for (final x in const [12 - 4.67, 12 + 4.67]) {
      canvas.drawLine(Offset(x, 12 - 9.62), Offset(x, top), ring);
    }
  }

  /// A map pin of the calendar's size: a ring of 6.4 dp about (12, 9.6) running down to a point at (12, 21.2), and a
  /// 2.3 dp ring in its middle.
  static void _pin(Canvas canvas, Paint line) {
    const centre = Offset(12, 9.6), r = 6.4, tip = Offset(12, 21.2);
    final d = tip.dy - centre.dy;
    final theta = math.acos(r / d);
    final start = math.pi / 2 - theta;
    final pin = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(centre.dx + r * math.cos(start), centre.dy + r * math.sin(start))
      ..arcTo(Rect.fromCircle(center: centre, radius: r), start, -(2 * math.pi - 2 * theta), false)
      ..close();
    canvas.drawPath(pin, line..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(centre, 2.3, line);
  }

  /// A building with columns of the calendar's size: a roof rising to 3.4 dp, its eave at 8.6, three columns from
  /// 11 to 17.8, the base at 20.6; 17.14 dp wide between the line centres.
  static void _columns(Canvas canvas, Paint line) {
    const left = 12 - 8.57, right = 12 + 8.57;
    final roof = Path()
      ..moveTo(left, 8.6)
      ..lineTo(12, 3.4)
      ..lineTo(right, 8.6)
      ..close();
    canvas.drawPath(roof, line..strokeJoin = StrokeJoin.round);
    final columns = Paint()
      ..color = line.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.butt;
    for (final x in const [12 - 5.4, 12.0, 12 + 5.4]) {
      canvas.drawLine(Offset(x, 11), Offset(x, 17.8), columns);
    }
    canvas.drawLine(const Offset(left - _stroke / 2, 20.6), const Offset(right + _stroke / 2, 20.6), columns);
  }

  @override
  bool shouldRepaint(_PlacePainter old) => old.glyph != glyph || old.color != color;
}
