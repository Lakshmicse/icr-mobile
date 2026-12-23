import 'package:flutter/material.dart';

/// Six glyphs in one painted family (owner, 17 Dec 2026: "Redesign the icons in the bottom bar like the premium way
/// possible looking odd"; Codex drew them that day): a house, an open book, a person with a star, two people, a
/// briefcase and a compass. They share a 24 dp canvas, 1.7 dp round strokes and one optical centre, and the filled and
/// outlined states keep the same shapes.
///
/// The bottom bar drew them from 18 to 22 Dec 2026; since 23 Dec it draws the website's icons (`nav_web_icons.dart`;
/// owner: "Copy the Web icons in the bottom navigation bar ."). The shell's stand-in pages for My Network and Jobs still
/// draw two of these.
///
/// They are painted here, never taken from `material_symbols_icons`: a release build tree-shakes every icon font, and
/// the subset it cut from that package drew `school` and `group` as nothing on a phone (27 Oct 2026).
enum NavGlyph { home, learning, mentorship, network, jobs, discover }

/// The outline's line: the weight of Material's outlined glyphs at this size.
const _line = 1.7;

Paint _stroke(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = _line
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// Paints a glyph made of several shapes in one coat of [color]: [draw] paints them opaque in a layer that is laid
/// down at [color]'s alpha, so where two shapes meet the bar's translucent grey stays one flat grey. Painted one over
/// the other they doubled it (60 % black became 84 %, #292929 specks at every join; LinkedIn's glyph has none). An
/// opaque ink (ICR blue) needs no layer: a shape over another is the same colour.
void _oneCoat(Canvas canvas, Size size, Color color, void Function(Color opaque) draw) {
  if (color.a == 1) {
    draw(color);
    return;
  }
  // The bounds reach past the box by a line, for the edges' smoothing.
  canvas.saveLayer((Offset.zero & size).inflate(2 * _line), Paint()..color = Color.fromRGBO(0, 0, 0, color.a));
  draw(color.withValues(alpha: 1));
  canvas.restore();
}

/// One of the bar's glyphs ([NavGlyph]), [extent] square, in [color].
class NavIcon extends StatelessWidget {
  const NavIcon(this.glyph, {super.key, required this.color, this.filled = true, this.accent});

  /// The glyph's square box.
  static const extent = 24.0;

  final NavGlyph glyph;

  /// The ink. A translucent one (LinkedIn's greys) is laid down as one flat coat.
  final Color color;

  /// The filled glyph, or its outline.
  final bool filled;

  /// A filled glyph's second tone: the open book's right page, the mentor's star, the second person. It is drawn in the
  /// glyph's one coat, opaque, so on the white bar it shows at [color]'s alpha like the rest. Null: [blueAccentOf],
  /// Codex's tone for ICR blue; [greyAccentOf] is the one for a grey ink.
  final Color? accent;

  /// The second tone for ICR blue (Codex, 17 Dec 2026): the ink 54 % of the way to light blue.
  static Color blueAccentOf(Color ink) => Color.lerp(ink, Colors.lightBlue, .54)!;

  /// The second tone for a grey ink (LinkedIn's): the same black, opaque, 46 % of the way to white. Laid down at the
  /// ink's alpha it is a lighter grey of the ink (#838383 for the open tab's 90 % black), as far from the white bar
  /// as [blueAccentOf]'s light blue is (3.8 : 1).
  static Color greyAccentOf(Color ink) => Color.lerp(ink.withValues(alpha: 1), const Color(0xFFFFFFFF), .46)!;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(extent),
    painter: _NavPainter(glyph, color, filled, accent ?? blueAccentOf(color)),
  );
}

class _NavPainter extends CustomPainter {
  const _NavPainter(this.glyph, this.color, this.filled, this.accent);

  final NavGlyph glyph;
  final Color color;
  final bool filled;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) => _oneCoat(canvas, size, color, (ink) => _draw(canvas, ink));

  /// The glyph's shapes in [ink], opaque; [paint] lays them down in one coat.
  void _draw(Canvas canvas, Color ink) {
    final stroke = _stroke(ink);
    final solid = Paint()..color = ink;
    final body = filled ? solid : stroke;
    final detail = filled ? _stroke(Colors.white) : stroke;
    final second = filled ? (Paint()..color = accent.withValues(alpha: 1)) : stroke;
    switch (glyph) {
      case NavGlyph.home:
        final home = Path()
          ..moveTo(3, 10.7)
          ..quadraticBezierTo(3, 9, 4.4, 7.9)
          ..lineTo(10.15, 3.3)
          ..quadraticBezierTo(12, 1.85, 13.85, 3.3)
          ..lineTo(19.6, 7.9)
          ..quadraticBezierTo(21, 9, 21, 10.7)
          ..lineTo(21, 17.7)
          ..quadraticBezierTo(21, 21, 17.7, 21)
          ..lineTo(6.3, 21)
          ..quadraticBezierTo(3, 21, 3, 17.7)
          ..close();
        canvas.drawPath(home, body);
        canvas.drawLine(const Offset(9.3, 16.9), const Offset(14.7, 16.9), detail);

      case NavGlyph.learning:
        // A soft spine and swept top edges give each page a separate silhouette.
        final page = Path()
          ..moveTo(12, 6)
          ..quadraticBezierTo(8.8, 3.5, 3.7, 3.9)
          ..quadraticBezierTo(2, 4, 2, 5.65)
          ..lineTo(2, 16.4)
          ..quadraticBezierTo(2, 18.1, 3.7, 18.05)
          ..quadraticBezierTo(8.3, 17.85, 12, 20.35);
        canvas.drawPath(page, body);
        canvas.save();
        canvas.translate(24, 0);
        canvas.scale(-1, 1);
        canvas.drawPath(page, second);
        canvas.restore();
        canvas.drawLine(const Offset(12, 6), const Offset(12, 20.35), detail);

      case NavGlyph.mentorship:
        canvas.drawCircle(const Offset(9.2, 7.6), 3.95, body);
        final shoulders = Path()
          ..moveTo(2, 19.8)
          ..cubicTo(2, 15.9, 5.1, 14.2, 9.2, 14.2)
          ..cubicTo(13.3, 14.2, 16.4, 15.9, 16.4, 19.8)
          ..quadraticBezierTo(16.4, 21, 15.2, 21)
          ..lineTo(3.2, 21)
          ..quadraticBezierTo(2, 21, 2, 19.8)
          ..close();
        canvas.drawPath(shoulders, body);
        final star = Path()
          ..moveTo(18.75, 2)
          ..quadraticBezierTo(19.45, 5.65, 22.9, 6.45)
          ..quadraticBezierTo(19.45, 7.25, 18.75, 10.9)
          ..quadraticBezierTo(18.05, 7.25, 14.6, 6.45)
          ..quadraticBezierTo(18.05, 5.65, 18.75, 2)
          ..close();
        canvas.drawPath(star, filled ? second : solid);

      case NavGlyph.network:
        // The second shoulder ends before the first. The top right stays
        // open for the invitation count.
        canvas.drawCircle(const Offset(8.5, 7.7), 3.65, body);
        final front = Path()
          ..moveTo(1.65, 19.1)
          ..cubicTo(1.65, 15.9, 4.45, 14.1, 8.5, 14.1)
          ..cubicTo(12.55, 14.1, 15.35, 15.9, 15.35, 19.1)
          ..quadraticBezierTo(15.35, 20.6, 13.85, 20.6)
          ..lineTo(3.15, 20.6)
          ..quadraticBezierTo(1.65, 20.6, 1.65, 19.1)
          ..close();
        canvas.drawPath(front, body);
        final back = Path()
          ..moveTo(16.5, 14.45)
          ..quadraticBezierTo(22.35, 14.85, 22.35, 19.1)
          ..quadraticBezierTo(22.35, 20.6, 20.85, 20.6)
          ..lineTo(18.35, 20.6);
        if (filled) {
          canvas.drawCircle(const Offset(17.15, 9.15), 3.1, second);
          back.quadraticBezierTo(18.9, 17.25, 16.5, 14.45);
        } else {
          canvas.drawPath(
            Path()
              ..moveTo(15.15, 6.2)
              ..cubicTo(20.25, 5.15, 21.3, 12.6, 15.15, 12.1),
            stroke,
          );
        }
        canvas.drawPath(back, second);

      case NavGlyph.jobs:
        final handle = Path()
          ..moveTo(8.2, 6.2)
          ..lineTo(8.2, 4.95)
          ..quadraticBezierTo(8.2, 2.65, 10.5, 2.65)
          ..lineTo(13.5, 2.65)
          ..quadraticBezierTo(15.8, 2.65, 15.8, 4.95)
          ..lineTo(15.8, 6.2);
        canvas.drawPath(handle, stroke);
        canvas.drawRRect(RRect.fromLTRBR(2.2, 6.2, 21.8, 20.8, const Radius.circular(3.4)), body);
        canvas.drawPath(
          Path()
            ..moveTo(2.3, 11.35)
            ..quadraticBezierTo(6.55, 13.05, 9.25, 13.05)
            ..moveTo(14.75, 13.05)
            ..quadraticBezierTo(17.45, 13.05, 21.7, 11.35),
          detail,
        );
        canvas.drawLine(const Offset(12, 12.2), const Offset(12, 14.5), detail);

      case NavGlyph.discover:
        canvas.drawCircle(const Offset(12, 12), 9.55, body);
        final needle = Path()
          ..moveTo(16.75, 7.25)
          ..lineTo(13.75, 13.75)
          ..lineTo(7.25, 16.75)
          ..lineTo(10.25, 10.25)
          ..close();
        canvas.drawPath(needle, filled ? (Paint()..color = Colors.white) : solid);
        canvas.drawCircle(const Offset(12, 12), 1, Paint()..color = filled ? ink : Colors.white);
    }
  }

  @override
  bool shouldRepaint(_NavPainter old) =>
      glyph != old.glyph || color != old.color || filled != old.filled || accent != old.accent;
}
