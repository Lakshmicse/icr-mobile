import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/config.dart';
import '../../feed/feed_models.dart';
import 'li_icons.dart';
import 'li_look.dart';

/// The group screens' pictures (docs/groups/GROUPS.md §6.5): a group's cover and logo with the website's stand-ins
/// when it has none (decision 45, the portal's `frontend/src/components/groups/groupVisuals.tsx`), and the seven
/// pictures over an empty list (decision 68, `groupIllustrations.tsx`). Pictures only: no words live here, and none
/// reads a provider.

/// What an empty list on a group's pages is about; each has its own picture ([GroupIllustration]).
enum GroupArtKind { posts, members, admins, blocked, requests, invited, pending }

/// A group's cover: its picture, cropped to fill the box ([BoxFit.cover]) and asked at the served width for a full
/// screen (`AppConfig.sizedUpload(…, 1080)`, the 1024 px copy), or the website's default when it has none or while it
/// loads. With no [height] it is the width ÷ 4 tall (LinkedIn's 4:1 cover); the Discover card gives its strip's.
class GroupCoverArt extends StatelessWidget {
  const GroupCoverArt({super.key, this.cover, this.height, this.semanticLabel});

  final FeedPicture? cover;
  final double? height;

  /// "`<name>` group cover image" where the cover is a control; none leaves it out of the semantics tree.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final box = LayoutBuilder(
      builder: (context, constraints) {
        final picture = cover;
        const fallback = DefaultGroupCover();
        Widget art = fallback;
        if (picture?.asset != null) {
          art = Image.asset(
            picture!.asset!,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => fallback,
          );
        } else if (picture?.url != null) {
          final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 3;
          // Decoded no wider than a 4:1 picture covering this box needs.
          final across = math.max(constraints.maxWidth, constraints.maxHeight * LiLook.groupCoverAspect);
          final pixels = across.isFinite ? math.min((across * ratio).ceil(), 1024) : 1024;
          art = CachedNetworkImage(
            imageUrl: AppConfig.sizedUpload(picture!.url!, 1080),
            memCacheWidth: pixels,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            placeholder: (_, _) => fallback,
            errorWidget: (_, _, _) => fallback,
          );
        }
        return ClipRect(child: art);
      },
    );
    final sized = height == null
        ? AspectRatio(aspectRatio: LiLook.groupCoverAspect, child: box)
        : SizedBox(height: height, width: double.infinity, child: box);
    final label = semanticLabel;
    if (label == null) return ExcludeSemantics(child: sized);
    return Semantics(image: true, label: label, excludeSemantics: true, child: sized);
  }
}

/// The website's default cover: an 800 x 200 picture of two lavender halves and two discs on the right, scaled evenly
/// until it fills the box and centred, the rest cut off (the SVG's `xMidYMid slice`); never stretched.
class DefaultGroupCover extends StatelessWidget {
  const DefaultGroupCover({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(painter: _DefaultCoverPainter(), child: SizedBox.expand());
}

class _DefaultCoverPainter extends CustomPainter {
  const _DefaultCoverPainter();

  static const _width = 800.0;
  static const _height = 200.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.max(size.width / _width, size.height / _height);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate((size.width - _width * scale) / 2, (size.height - _height * scale) / 2);
    canvas.scale(scale);
    final paint = Paint()..isAntiAlias = true;
    canvas.drawRect(const Rect.fromLTWH(0, 0, 400, 200), paint..color = LiLook.coverLeft);
    canvas.drawRect(const Rect.fromLTWH(400, 0, 400, 200), paint..color = LiLook.coverRight);
    paint.color = LiLook.coverDisc;
    canvas.drawCircle(const Offset(552, 100), 92, paint);
    canvas.drawCircle(const Offset(752, 100), 92, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DefaultCoverPainter oldDelegate) => false;
}

/// A group's logo, square: its picture fitted inside on white (a wide logo is letterboxed, LI-OUT §4.2), or the
/// website's stand-in, a #E9E5DF tile with the groups mark in #8C8C8C at 60 % of its side. [size] is the whole box;
/// a [frame] is a white border inside it (the create form's 1.9 dp), so the picture is `size − 2 × frame` across.
class GroupLogoArt extends StatelessWidget {
  const GroupLogoArt({super.key, this.logo, required this.size, this.frame = 0, this.semanticLabel});

  final FeedPicture? logo;
  final double size;
  final double frame;

  /// "`<name>` group logo" where the logo is a control; none leaves it out of the semantics tree.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final inner = math.max(0.0, size - 2 * frame);
    final fallback = DefaultGroupLogo(size: inner);
    final picture = logo;
    Widget art = fallback;
    if (picture?.asset != null) {
      art = Image.asset(
        picture!.asset!,
        fit: BoxFit.contain,
        width: inner,
        height: inner,
        errorBuilder: (_, _, _) => fallback,
      );
    } else if (picture?.url != null) {
      final pixels = (inner * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 3)).ceil();
      art = CachedNetworkImage(
        imageUrl: AppConfig.sizedUpload(picture!.url!, pixels),
        memCacheWidth: pixels,
        fit: BoxFit.contain,
        width: inner,
        height: inner,
        placeholder: (_, _) => fallback,
        errorWidget: (_, _, _) => fallback,
      );
    }
    final box = SizedBox.square(
      dimension: size,
      child: ColoredBox(
        color: LiLook.white,
        child: Padding(
          padding: EdgeInsets.all(frame),
          child: SizedBox.square(dimension: inner, child: art),
        ),
      ),
    );
    final label = semanticLabel;
    if (label == null) return ExcludeSemantics(child: box);
    return Semantics(image: true, label: label, excludeSemantics: true, child: box);
  }
}

/// The website's stand-in logo: a [LiLook.groupGap] tile with the groups mark ([Icons.groups_rounded]) in
/// [LiLook.logoMark] at 60 % of its side.
class DefaultGroupLogo extends StatelessWidget {
  const DefaultGroupLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ColoredBox(
      color: LiLook.groupGap,
      child: Center(
        child: Icon(Icons.groups_rounded, size: size * 0.6, color: LiLook.logoMark),
      ),
    ),
  );
}

/// The four inks an illustration is drawn in. The website draws them in its theme's colours (the secondary text and
/// its primary blue at 12 % and 30 %, on the card's white); the group screens' are LinkedIn's: #666666 and #0A66C2.
class GroupArtInks {
  const GroupArtInks({
    this.ink = LiLook.secondary,
    this.soft = const Color(0x1F0A66C2),
    this.mid = const Color(0x4D0A66C2),
    this.paper = LiLook.white,
  });

  /// Outlines.
  final Color ink;

  /// The lightest fill (12 %).
  final Color soft;

  /// The stronger fill (30 %).
  final Color mid;

  /// The card's colour, for shapes that sit in front of others.
  final Color paper;
}

/// The picture above an empty list on a group's pages (decision 68): the website's drawing for [kind], 160 x 120
/// units standing on a soft shadow, fitted into a [size]-dp square (LinkedIn's 128 dp box: 128 x 96 dp, centred).
/// It carries no words and is left out of the semantics tree; the heading under it says what is empty.
class GroupIllustration extends StatelessWidget {
  const GroupIllustration(this.kind, {super.key, this.size = LiLook.groupEmptyArt, this.inks = const GroupArtInks()});

  final GroupArtKind kind;
  final double size;
  final GroupArtInks inks;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _IllustrationPainter(kind, inks)),
    ),
  );
}

/// One shape of a drawing: its outline (SVG path data or a primitive), filled and/or stroked in one of the four inks.
class _Shape {
  const _Shape(this.path, {this.fill, this.stroke, this.width = 0, this.round = false, this.dash});

  final Path path;
  final _Ink? fill;
  final _Ink? stroke;

  /// The stroke's width in the drawing's units (the website's `strokeWidth`).
  final double width;

  /// Round caps and joins (the website's `strokeLinecap` / `strokeLinejoin="round"`); SVG's butt caps and miter joins
  /// otherwise.
  final bool round;

  /// A dash pattern (on, off), in the drawing's units.
  final (double, double)? dash;
}

enum _Ink { ink, soft, mid, paper }

Path _svg(String d) => liReadSvgPath(d);

Path _circlePath(double cx, double cy, double r) => Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));

Path _rect(double x, double y, double w, double h, double r) =>
    Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)));

/// The portal's `groupIllustrations.tsx`, shape for shape, in its own units (a 160 x 120 canvas). Read once.
final Map<GroupArtKind, List<_Shape>> _drawings = {
  GroupArtKind.posts: [
    _Shape(_rect(30, 22, 78, 56, 8), fill: _Ink.paper, stroke: _Ink.ink, width: 2),
    _Shape(_rect(44, 34, 80, 58, 8), fill: _Ink.paper, stroke: _Ink.ink, width: 2),
    _Shape(_circlePath(58, 49, 6.5), fill: _Ink.mid),
    _Shape(_rect(70, 44, 40, 5, 2.5), fill: _Ink.mid),
    _Shape(_rect(70, 53, 26, 4, 2), fill: _Ink.soft),
    _Shape(_rect(54, 66, 60, 4, 2), fill: _Ink.soft),
    _Shape(_rect(54, 75, 44, 4, 2), fill: _Ink.soft),
    _Shape(
      _svg('M110 10h30a7 7 0 0 1 7 7v15a7 7 0 0 1-7 7h-16l-9 8v-8h-5a7 7 0 0 1-7-7V17a7 7 0 0 1 7-7z'),
      fill: _Ink.mid,
    ),
    _Shape(_circlePath(115, 24.5, 2.4), fill: _Ink.paper),
    _Shape(_circlePath(124, 24.5, 2.4), fill: _Ink.paper),
    _Shape(_circlePath(133, 24.5, 2.4), fill: _Ink.paper),
  ],
  GroupArtKind.members: [
    _Shape(_circlePath(64, 42, 15), fill: _Ink.mid),
    _Shape(_svg('M36 96c0-17 13-28 28-28s28 11 28 28z'), fill: _Ink.mid),
    _Shape(_circlePath(100, 50, 11), fill: _Ink.soft, stroke: _Ink.ink, width: 2),
    _Shape(_svg('M78 96c2-13 10-22 22-22s20 9 22 22z'), fill: _Ink.soft, stroke: _Ink.ink, width: 2, round: true),
    _Shape(_circlePath(124, 30, 10), fill: _Ink.paper, stroke: _Ink.ink, width: 2),
    _Shape(_svg('M124 25v10M119 30h10'), stroke: _Ink.ink, width: 2, round: true),
  ],
  GroupArtKind.admins: [
    _Shape(_circlePath(70, 42, 15), fill: _Ink.mid),
    _Shape(_svg('M42 96c0-17 13-28 28-28s28 11 28 28z'), fill: _Ink.mid),
    _Shape(
      _svg('M110 24l16 6v12c0 11-7 19-16 23-9-4-16-12-16-23V30z'),
      fill: _Ink.paper,
      stroke: _Ink.ink,
      width: 2,
      round: true,
    ),
    _Shape(
      _svg('M110 35l2.6 5.3 5.8.8-4.2 4.1 1 5.8-5.2-2.7-5.2 2.7 1-5.8-4.2-4.1 5.8-.8z'),
      fill: _Ink.soft,
      stroke: _Ink.ink,
      width: 1.5,
      round: true,
    ),
  ],
  GroupArtKind.blocked: [
    _Shape(_circlePath(66, 42, 15), fill: _Ink.mid),
    _Shape(_svg('M38 96c0-17 13-28 28-28s28 11 28 28z'), fill: _Ink.mid),
    _Shape(_circlePath(110, 48, 17), fill: _Ink.paper, stroke: _Ink.ink, width: 2.5),
    _Shape(_svg('M98 60l24-24'), stroke: _Ink.ink, width: 2.5, round: true),
  ],
  GroupArtKind.requests: [
    _Shape(_rect(36, 38, 84, 54, 6), fill: _Ink.paper, stroke: _Ink.ink, width: 2),
    _Shape(_svg('M36 45l42 27 42-27'), stroke: _Ink.ink, width: 2, round: true),
    _Shape(_rect(46, 80, 22, 4, 2), fill: _Ink.soft),
    _Shape(_circlePath(120, 34, 13), fill: _Ink.mid),
    _Shape(_svg('M114 34l4.5 4.5 7.5-8.5'), stroke: _Ink.paper, width: 2.6, round: true),
  ],
  GroupArtKind.invited: [
    _Shape(_svg('M30 88c10-3 20-8 30-16'), stroke: _Ink.mid, width: 2.6, round: true, dash: (2, 7)),
    _Shape(_svg('M40 60l90-36-28 66-17-22z'), fill: _Ink.paper, stroke: _Ink.ink, width: 2, round: true),
    _Shape(_svg('M85 68l45-44'), stroke: _Ink.ink, width: 2),
    _Shape(_svg('M85 68v20l11-13'), fill: _Ink.mid, stroke: _Ink.ink, width: 2, round: true),
  ],
  GroupArtKind.pending: [
    _Shape(_rect(42, 20, 62, 76, 6), fill: _Ink.paper, stroke: _Ink.ink, width: 2),
    _Shape(_rect(52, 32, 36, 5, 2.5), fill: _Ink.mid),
    _Shape(_rect(52, 44, 42, 4, 2), fill: _Ink.soft),
    _Shape(_rect(52, 53, 30, 4, 2), fill: _Ink.soft),
    _Shape(_rect(52, 62, 38, 4, 2), fill: _Ink.soft),
    _Shape(_circlePath(106, 78, 19), fill: _Ink.mid),
    _Shape(_circlePath(106, 78, 13.5), fill: _Ink.paper),
    _Shape(_svg('M106 70.5v8.5l5.5 4'), stroke: _Ink.ink, width: 2.2, round: true),
  ],
};

/// The soft shadow every drawing stands on: an ellipse at (80, 106), 112 x 12 units.
final _shadow = Path()..addOval(Rect.fromCenter(center: const Offset(80, 106), width: 112, height: 12));

class _IllustrationPainter extends CustomPainter {
  const _IllustrationPainter(this.kind, this.inks);

  final GroupArtKind kind;
  final GroupArtInks inks;

  static const _width = 160.0;
  static const _height = 120.0;

  Color _colour(_Ink ink) => switch (ink) {
    _Ink.ink => inks.ink,
    _Ink.soft => inks.soft,
    _Ink.mid => inks.mid,
    _Ink.paper => inks.paper,
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Fitted whole and centred, as the website's `viewBox` is in its box.
    final scale = math.min(size.width / _width, size.height / _height);
    canvas.save();
    canvas.translate((size.width - _width * scale) / 2, (size.height - _height * scale) / 2);
    canvas.scale(scale);
    canvas.drawPath(
      _shadow,
      Paint()
        ..color = inks.soft
        ..isAntiAlias = true,
    );
    for (final shape in _drawings[kind]!) {
      final fill = shape.fill;
      if (fill != null) {
        canvas.drawPath(
          shape.path,
          Paint()
            ..color = _colour(fill)
            ..isAntiAlias = true,
        );
      }
      final stroke = shape.stroke;
      if (stroke != null) {
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..color = _colour(stroke)
          ..strokeWidth = shape.width
          ..strokeCap = shape.round ? StrokeCap.round : StrokeCap.butt
          ..strokeJoin = shape.round ? StrokeJoin.round : StrokeJoin.miter
          ..isAntiAlias = true;
        final dash = shape.dash;
        canvas.drawPath(dash == null ? shape.path : _dashed(shape.path, dash.$1, dash.$2), paint);
      }
    }
    canvas.restore();
  }

  /// [path] cut into dashes [on] long, [off] apart, as SVG's `stroke-dasharray` does.
  static Path _dashed(Path path, double on, double off) {
    final dashes = Path();
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        dashes.addPath(metric.extractPath(distance, math.min(distance + on, metric.length)), Offset.zero);
        distance += on + off;
      }
    }
    return dashes;
  }

  @override
  bool shouldRepaint(_IllustrationPainter old) =>
      old.kind != kind ||
      old.inks.ink != inks.ink ||
      old.inks.soft != inks.soft ||
      old.inks.mid != inks.mid ||
      old.inks.paper != inks.paper;
}
