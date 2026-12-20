import 'dart:math' as math;

import 'package:flutter/material.dart';

/// LinkedIn's #OpenToWork green, the website's `NextRoleRing`.
const _green = Color(0xFF57A64A);

/// The website's `MENTOR_GREEN`: the band a listed mentor wears on their public page.
const _mentorGreen = Color(0xFF15803D);

/// The green band a person wears on their photo while they are ready for their next role and show it to everyone,
/// with "NEXT ROLE" set along it (the website's `NextRoleRing`, drawn as LinkedIn draws its frame): it lies over the
/// photo's lower edge from just below the left middle round to just below the right, fading out at both ends.
/// [size] is the photo's diameter. My Profile draws it, and so does another member's page, where a listed mentor wears
/// [NextRoleRing.mentor] instead (the website's `PublicMemberProfile`). Keys: `profile.nextRoleRing`,
/// `profile.mentorRing`.
class NextRoleRing extends StatelessWidget {
  const NextRoleRing({super.key, required this.size, this.text = 'NEXT ROLE'})
    : tone = _green,
      heavy = false,
      label = 'Ready for their next role',
      _ringKey = const Key('profile.nextRoleRing');

  /// "MENTOR" along the band, in the deeper green and set a little bolder, as the website draws it for a mentor.
  const NextRoleRing.mentor({super.key, required this.size})
    : text = 'MENTOR',
      tone = _mentorGreen,
      heavy = true,
      label = 'ICR Mentor',
      _ringKey = const Key('profile.mentorRing');

  final double size;
  final String text;

  /// The band's colour.
  final Color tone;

  /// A wider band and larger letters (the website's `heavy`).
  final bool heavy;

  /// What a screen reader says for it.
  final String label;
  final Key _ringKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: _ringKey,
      label: label,
      image: true,
      child: IgnorePointer(
        child: CustomPaint(size: Size.square(size), painter: _RingPainter(text, tone, heavy)),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.text, this.tone, this.heavy);

  final String text;
  final Color tone;
  final bool heavy;

  // In the website's 100-unit box: the band's width, its letters and their spacing, each a little larger when heavy.
  double get _band => heavy ? 13 : 12;
  double get _font => heavy ? 8 : 7.2;
  double get _tracking => heavy ? 1.2 : 0.9;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 100;
    final band = _band * unit;
    final r = (50 - _band / 2) * unit;
    final centre = Offset(size.width / 2, size.height / 2);
    final box = Offset.zero & size;

    // From 172° (just below the left middle) round the bottom to 8°: clockwise from 8° on a canvas whose y points
    // down, the same arc.
    const start = 8 * math.pi / 180;
    const sweep = 164 * math.pi / 180;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = band
      ..shader = LinearGradient(
        colors: [tone.withValues(alpha: 0), tone, tone, tone.withValues(alpha: 0)],
        stops: const [0, 0.24, 0.76, 1],
      ).createShader(box);
    canvas.drawArc(Rect.fromCircle(center: centre, radius: r), start, sweep, false, paint);

    // The letters, left to right along the bottom so they read upright, centred on the band.
    final glyphs = [
      for (final ch in text.characters)
        TextPainter(
          text: TextSpan(
            text: ch,
            style: TextStyle(color: Colors.white, fontSize: _font * unit, fontWeight: FontWeight.w800, height: 1),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final tracking = _tracking * unit;
    final total = glyphs.fold<double>(0, (w, g) => w + g.width) + tracking * (glyphs.length - 1);
    var along = -total / 2;
    for (final g in glyphs) {
      final mid = along + g.width / 2;
      // The bottom of the circle is 90°; left of the middle is a larger angle.
      final theta = math.pi / 2 - mid / r;
      final at = centre + Offset(r * math.cos(theta), r * math.sin(theta));
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(theta - math.pi / 2);
      g.paint(canvas, Offset(-g.width / 2, -g.height / 2));
      canvas.restore();
      along += g.width + tracking;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.text != text || old.tone != tone || old.heavy != heavy;
}
