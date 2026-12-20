import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'li_look.dart';

/// The glyphs the timeline draws, in LinkedIn's Android style: 1.5 dp outlines (spec §1.2, §3.1, §3.5 measured
/// 3.9-4.3 px at 420 dpi), butt line ends, in one colour. Draw one with [LiIcon].
///
/// They are painted from path data in this file, not from an icon font: `material_symbols_icons` glyphs vanished from
/// Android release builds, and a font cannot keep a 1.5 dp stroke at every size. The glyphs LinkedIn's captures show
/// were traced from them (`li/*.png`, the coverage of each stroke) so that, drawn at the size named on each value, the
/// ink lands where LinkedIn's does; the others follow Lucide (ISC licence, lucide.dev), fitted to LinkedIn's measured
/// size where the spec has one.
enum LiGlyph {
  /// The action bar's Like: LinkedIn's thumbs-up outline with the knuckles on the left. Drawn at 20 dp (16.8 x 18.7
  /// dp of ink, spec §3.5).
  like,

  /// The action bar's Comment, and a comment's reply count: a round speech bubble with its tail at the bottom left.
  /// Drawn at 20 dp (18.7 x 17.5 dp of ink).
  comment,

  /// The action bar's Repost: two arrows making a square loop. Drawn at 20 dp (15.6 x 18.7 dp of ink); the Repost
  /// sheet's "Repost instantly" draws it at 24 dp.
  repost,

  /// The action bar's Send: a paper plane pointing up and to the right. Drawn at 20 dp (18.7 x 18.3 dp of ink).
  send,

  /// "View more options" (⋮): three 2.8 dp dots 4.9 dp apart. Drawn at 16 dp in a 32 dp box (spec §3.1).
  more,

  /// More options as a row of dots (•••): [more] on its side, the same dots and spacing, centred. The photo viewer's
  /// foot draws it at 16 dp beside the words, where LinkedIn's shows "…" rather than ⋮ (spec §6.1).
  moreHorizontal,

  /// "Hide Post" (X), and every sheet's or page's close. Drawn at 16 dp: 11.4 dp of ink (spec §3.1); the composer's
  /// close draws it at 24 dp.
  close,

  /// The audience "Anyone": a ring with the Americas filled in. Drawn at 16 dp after the time (13.7 dp of ink).
  globe,

  /// The audience "Connections only": two people. Drawn at 16 dp, the globe's size.
  connections,

  /// The audience "Followers": one person. Drawn at 16 dp, the globe's size.
  followers,

  /// The magnifier: the top bar's pill and the Send sheet's field draw it at 16 dp (13.3 dp of ink, spec §1.2, §5.3).
  search,

  /// The top bar's "Start a post": a rounded square with a plus. Drawn at 24 dp (17.9 dp of ink, spec §1.2).
  create,

  /// The top bar's Messaging: a speech bubble holding three dots. Drawn at 24 dp (20.2 x 19 dp of ink, spec §1.2).
  messaging,

  /// The top bar's notifications bell (ICR's own: LinkedIn's bar has none), in the weight of [messaging]. Drawn at 24
  /// dp.
  bell,

  /// "Show all" and a module title's arrow. Drawn at 16 dp: 12.6 x 9.9 dp of ink (spec §4.2).
  arrowRight,

  /// A page's back arrow. Drawn at 24 dp.
  back,

  /// The filled caret of "Most relevant ▾" and "Anyone ▾". Drawn at 16 dp: 9.1 x 5 dp (spec §5.4).
  caretDown,

  /// A reason line's trend arrow ("Popular on …"). Drawn at 16 dp: 14.9 x 9.5 dp of ink (spec §4.1).
  trending,

  /// A reason line's clock ("Recently active"), and the composer's schedule. Drawn at 16 dp: 13 dp of ink (spec §4.2).
  clock,

  /// The menus' Save. Drawn at 24 dp (16.4 x 21 dp of ink, spec §5.1).
  bookmark,

  /// The menus' Unsave: [bookmark] filled in.
  bookmarkFilled,

  /// "Share via": three joined circles. Drawn at 24 dp (18.7 x 19.4 dp of ink, spec §5.1, §5.3).
  share,

  /// "Hide posts by …" and "I don't want to see this": an eye struck through. Drawn at 24 dp (22.5 x 18.7 dp).
  eyeOff,

  /// "Not interested": LinkedIn's thumb turned down. Drawn at 24 dp (18.3 x 20.2 dp of ink, spec §5.1).
  thumbsDown,

  /// "Report post" and "Report comment": a flag. Drawn at 24 dp (16.4 x 18.3 dp of ink, spec §5.1).
  flag,

  /// "Block …": a circle struck through. Drawn at 24 dp.
  block,

  /// "Repost with thoughts" and "Edit post": a pencil over a square. Drawn at 24 dp (18.7 dp of ink, spec §5.2).
  edit,

  /// "Copy link": two chain links. Drawn at 24 dp (17.9 dp of ink, spec §5.3).
  link,

  /// "+ Follow" and the composer's "+". Drawn at 16 dp: 12.95 dp of ink (spec §5.5, §6.2).
  plus,

  /// "Connect": a person with a plus. Drawn at 16 dp (12.2 x 14.5 dp of ink, spec §5.5).
  personPlus,

  /// "Unfollow …" and "Remove connection": a person with a minus. Drawn at 16 dp or 24 dp.
  personMinus,

  /// A chosen option. Drawn at 24 dp.
  check,

  /// A video's play button: a filled triangle. Drawn at any size on a dark disc.
  play,

  /// A document: a page with a folded corner and lines. Drawn at 24 dp.
  document,

  /// A photo: a landscape frame with a hill and a sun. Drawn at 24 dp (14.5 x 11.4 dp of ink, spec §6.2).
  image,

  /// A poll: three bars of different lengths. Drawn at 24 dp.
  poll,

  /// A video: a camera. Drawn at 24 dp.
  video,

  /// "Delete post" and "Delete": a bin. Drawn at 24 dp.
  trash,

  /// "Who can comment on this post?" set to no one: a speech bubble struck through. Drawn at 24 dp.
  commentOff,

  // The group screens' glyphs (docs/groups/GROUPS.md §6.3). Each is fitted to the ink LinkedIn's capture measured at
  // the size named; drawn at another size its outline keeps its 1.5 dp line.

  /// A group: three heads, the middle one taller, their bodies standing on one base line (traced from LI-OUT's type
  /// line). Drawn at 16 dp (16.0 x 9.9 dp of ink) on the type line and the member highlights; at 24 dp on the post
  /// page's group row and the Manage and "Post to … Group" rows.
  groupPeople,

  /// "Pinned by admin" and Pin / Unpin: Lucide's push-pin. Drawn at 24 dp (17.1 x 21.3 dp of ink).
  pin,

  /// The admin star in a group post's header, and Manage's "Admins": a five-point star, filled. Drawn at 16 dp
  /// (14.5 dp tall, 15.2 wide as a regular star; LI-MEM's 40 x 38 px).
  starFilled,

  /// "View group info", a toast, a help button: a rounded square holding a serif "i" (traced). Drawn at 24 dp (17.9 dp
  /// of ink).
  info,

  /// The create form's type callout: [info] filled, the "i" knocked out (traced). Drawn at 16 dp (11.8 dp of ink).
  infoFilled,

  /// The bell sheet's "All": Lucide's ringing bell. Drawn at 24 dp (21.7 x 20.2 dp of ink).
  bellRinging,

  /// The bell sheet's "Off", and the group page's bell while its posts are not told: Lucide's bell struck through.
  /// Drawn at 24 dp (19.4 dp of ink).
  bellOff,

  /// A row that opens a page (the members row, waiting rows, Manage's rows): Lucide's chevron. Drawn at 24 dp
  /// (6.9 x 13 dp of ink).
  chevronRight,

  /// "Show N more admins": Lucide's chevron pointing down. Drawn at 24 dp (17.1 x 8.8 dp of ink).
  chevronDown,

  /// "Share this group": LinkedIn's hollow arrow, its head pointing right and its tail curving down to the lower left
  /// (traced from g06-group-more and m14-row-more). Drawn at 24 dp (19.4 x 20.2 dp of ink).
  forward,

  /// "Manage group", the approval rows: Lucide's cog. Drawn at 24 dp: 20.2 dp tall as LinkedIn's; Lucide's six-tooth
  /// cog is 18.7 dp wide where LinkedIn's eight-tooth one is square, and is kept in its proportion.
  settings,

  /// "Leave this group", "Withdraw request": Lucide's log-out, a door frame with an arrow out of it. Drawn at 24 dp
  /// (20.2 dp of ink).
  leave,

  /// The invite page's filters: LinkedIn's two sliders, each a line with a round knob on it, the upper knob right of
  /// the middle and the lower one left of it (traced from m09-invite). Drawn at 24 dp (17.9 x 16.4 dp of ink).
  filters,

  /// A private group's audience on its cards: Lucide's padlock. Drawn at 11 dp (7.6 x 9.1 dp of ink).
  lock,

  /// The create form's picture buttons: Lucide's bare pencil. Drawn at 16 dp (12.2 dp of ink).
  pencil,

  /// The group screens' toolbar back (`LiToolbar`): LinkedIn's arrow there, flatter than [back], its arms reaching 6 dp
  /// from the point and its shaft on to x 20 (traced from g02, m07 and m13). Drawn at 24 dp (16.4 x 12.6 dp of ink).
  toolbarBack,
}

/// One of [LiGlyph] at [size], in [color], its outlines [stroke] dp wide whatever the size (LinkedIn's icons keep
/// their 1.5 dp line from 16 dp to 24 dp). Like `Icon`, it is left out of the semantics tree unless given a
/// [semanticLabel]; a button around it names the action.
class LiIcon extends StatelessWidget {
  const LiIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color = LiLook.icon,
    this.stroke = 1.5,
    this.semanticLabel,
  });

  final LiGlyph glyph;
  final double size;
  final Color color;
  final double stroke;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final icon = SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _GlyphPainter(_Prepared.of(glyph), color, stroke)),
    );
    if (semanticLabel == null) return icon;
    return Semantics(label: semanticLabel, image: true, child: icon);
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.art, this.color, this.stroke);

  final _Prepared art;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / art.box;
    canvas.save();
    canvas.translate((size.width - art.box * scale) / 2, (size.height - art.box * scale) / 2);
    canvas.scale(scale);
    final outline = art.outline;
    if (outline != null) {
      canvas.drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = color
          // The line stays [stroke] dp wide on screen whatever the size the glyph is drawn at.
          ..strokeWidth = stroke / scale
          // LinkedIn's line ends are flat (the magnifier's handle, the plus, the X).
          ..strokeCap = StrokeCap.butt
          ..strokeJoin = art.join
          ..isAntiAlias = true,
      );
    }
    final fill = art.fill;
    if (fill != null) {
      canvas.drawPath(
        fill,
        Paint()
          ..color = color
          ..isAntiAlias = true,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.art != art || old.color != color || old.stroke != stroke;
}

/// A glyph's drawing as authored: SVG path data for its outlines and its filled parts, in the coordinates of a
/// [box]-dp square, or (with [ink]) in any coordinates, then fitted so the outline's ink fills [ink] in that square
/// when drawn at [box] dp with a 1.5 dp line.
class _Art {
  const _Art(
    this.box, {
    this.outline = '',
    this.fill = '',
    this.ink,
    this.uniform = false,
    this.flipY = false,
    this.join = StrokeJoin.round,
  });

  final double box;
  final String outline;
  final String fill;

  /// Where the ink should land in the box (LinkedIn's measured glyph, centred where the capture had it).
  final Rect? ink;

  /// Keeps the drawing's proportions when fitting (circles stay round); otherwise width and height fit separately.
  final bool uniform;

  /// Turned upside down before fitting (the thumb of [LiGlyph.thumbsDown]).
  final bool flipY;

  /// How corners meet: round where LinkedIn's are soft, miter where they come to a point (a bubble's tail, the plane).
  final StrokeJoin join;
}

/// A glyph's paths, ready to paint in its box's coordinates.
class _Prepared {
  _Prepared(this.box, this.outline, this.fill, this.join);

  final double box;
  final Path? outline;
  final Path? fill;
  final StrokeJoin join;

  static final _cache = <LiGlyph, _Prepared>{};

  static _Prepared of(LiGlyph glyph) => _cache.putIfAbsent(glyph, () => _prepare(_artOf(glyph)));

  static _Prepared _prepare(_Art art) {
    var outline = art.outline.isEmpty ? null : liReadSvgPath(art.outline);
    var fill = art.fill.isEmpty ? null : liReadSvgPath(art.fill);
    if (art.flipY) {
      final flip = _matrix(1, -1, 0, 0);
      outline = outline?.transform(flip);
      fill = fill?.transform(flip);
    }
    final ink = art.ink;
    if (ink != null) {
      // The centre line's extent, measured along the curves (a path's own bounds include its control points).
      final bounds = [?outline, ?fill].map(liTightBounds).reduce((a, b) => a.expandToInclude(b));
      final half = outline == null ? 0.0 : 0.75;
      final target = ink.deflate(half);
      var sx = target.width / bounds.width;
      var sy = target.height / bounds.height;
      if (art.uniform) sx = sy = math.min(sx, sy);
      final dx = target.center.dx - bounds.center.dx * sx;
      final dy = target.center.dy - bounds.center.dy * sy;
      final fit = _matrix(sx, sy, dx, dy);
      outline = outline?.transform(fit);
      fill = fill?.transform(fit);
    }
    return _Prepared(art.box, outline, fill, art.join);
  }

  static Float64List _matrix(double sx, double sy, double dx, double dy) =>
      Float64List.fromList([sx, 0, 0, 0, 0, sy, 0, 0, 0, 0, 1, 0, dx, dy, 0, 1]);
}

/// LinkedIn's thumb in its 20 dp box: the thumb up top, the hand's back curving into the right edge, the bottom rising
/// to the right, three knuckles stepping down the left (home-01's Like, traced stroke by stroke). Turned over, it is
/// "Not interested".
const _thumb =
    'M7.65 8.95 L7.32 3.4 C7.3 1.25 10.6 1.25 10.58 2.95 C11 4.4 12.2 6.9 13.43 7.81 '
    'C14.8 8.85 16.4 9.35 17.41 9.5 L17.41 16.45 Q17.41 17.05 16.55 17.08 C14.6 17.3 12.9 18.43 11.6 18.43 '
    'L5.2 18.43 C4.6 18.43 4.15 17.98 4.15 17.4 L4.15 16.2 C4.15 15.7 3.2 15.5 3.2 14.9 L3.2 13.4 '
    'C3.2 12.9 2.38 12.6 2.38 11.9 L2.38 10.9 C2.38 9.7 3.2 8.95 4.3 8.95 Z';

/// A circle as SVG path data (two arcs).
String _circle(double cx, double cy, double r) =>
    'M${cx - r} $cy A$r $r 0 1 0 ${cx + r} $cy A$r $r 0 1 0 ${cx - r} $cy Z';

/// Every glyph's drawing. Numbers are dp in the glyph's box unless the glyph is fitted ([_Art.ink]).
_Art _artOf(LiGlyph glyph) => switch (glyph) {
  // Traced from the Kasun post's action bar (home-01, icon boxes from the dump at x 53, 206, 338, 470 px).
  LiGlyph.like => const _Art(20, outline: _thumb),
  LiGlyph.comment => const _Art(
    20,
    outline:
        'M9.2 17.86 L9.199 15.368 C4.391 15.128 1.76 12.92 1.76 9.085 C1.76 5.018 4.719 2.78 10.095 2.78 '
        'C15.471 2.78 18.43 5.018 18.43 9.085 C18.43 13.6 15.23 15.16 12.8 16.216 Z',
    join: StrokeJoin.miter,
  ),
  LiGlyph.repost => const _Art(
    20,
    outline:
        'M3.28 12.2 V6.08 A1.7 1.7 0 0 1 4.98 4.38 H14.2 M11.12 1.3 L14.2 4.38 L11.12 7.46 '
        'M16.91 7.98 V14.1 A1.7 1.7 0 0 1 15.21 15.8 H5.99 M9.07 12.72 L5.99 15.8 L9.07 18.88',
    join: StrokeJoin.miter,
  ),
  LiGlyph.send => const _Art(
    20,
    outline: 'M1.99 7.58 L17.16 2.52 L12.15 17.6 L8.41 10.98 Z M8.41 10.98 L10.38 8.74',
    join: StrokeJoin.miter,
  ),
  // Traced from the Kasun post's header (home-01): dots of 2.78 dp, 4.94 dp apart and 0.3 dp below the box's middle
  // (the spec's ⋮ sits 0.4 dp lower than the X); the X 11.43 dp corner to corner.
  LiGlyph.more => _Art(16, fill: '${_circle(8, 3.38, 1.39)} ${_circle(8, 8.32, 1.39)} ${_circle(8, 13.26, 1.39)}'),
  // The ⋮'s dots on a row through the box's middle.
  LiGlyph.moreHorizontal => _Art(
    16,
    fill: '${_circle(3.06, 8, 1.39)} ${_circle(8, 8, 1.39)} ${_circle(12.94, 8, 1.39)}',
  ),
  LiGlyph.close => const _Art(16, outline: 'M2.815 2.815 L13.185 13.185 M13.185 2.815 L2.815 13.185'),
  // The time row's globe (home-01): a 13.71 dp ring and the Americas, one filled shape whose top meets the ring.
  LiGlyph.globe => _Art(
    16,
    outline: _circle(8, 8, 6.105),
    fill:
        'M6 2.7 L10 2.7 L9.9 3.3 L9.3 3.8 L9.55 4.5 L9.5 5.3 L7.5 5.7 L6.9 6.3 L6.9 6.8 L8.8 7.05 L9.6 7.9 '
        'L9.95 8.8 L9.7 9.6 L8.9 10.7 L7.9 11.7 L7.25 12.4 L6.85 11.8 L6.85 9.4 L6.1 8.9 L6 7.7 L5 7.1 L4.5 6.4 '
        'L3.8 5.2 L3.85 4.6 L4.6 3.9 L5.4 3.5 Z',
  ),
  LiGlyph.connections => _Art(
    16,
    outline:
        'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2 ${_circle(9, 7, 4)} M22 21v-2a4 4 0 0 0-3-3.87 '
        'M16 3.13a4 4 0 0 1 0 7.75',
    ink: const Rect.fromLTRB(1.15, 1.6, 14.85, 14.4),
    uniform: true,
  ),
  LiGlyph.followers => _Art(
    16,
    outline: 'M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2 ${_circle(12, 7, 4)}',
    ink: const Rect.fromLTRB(1.15, 1.15, 14.85, 14.85),
    uniform: true,
  ),
  // Traced from the top bar (home-00): a 4.73 dp ring, the handle at 45 degrees with a flat end.
  LiGlyph.search => _Art(16, outline: '${_circle(6.77, 6.78, 4.73)} M10.11 10.12 L13.95 13.95'),
  LiGlyph.create => const _Art(
    24,
    outline:
        'M5.72 3.72 H18.28 A2 2 0 0 1 20.28 5.72 V18.28 A2 2 0 0 1 18.28 20.28 H5.72 '
        'A2 2 0 0 1 3.72 18.28 V5.72 A2 2 0 0 1 5.72 3.72 Z M12 8 V16 M8 12 H16',
  ),
  LiGlyph.messaging => _Art(
    24,
    outline:
        'M10.95 19.78 L10.949 16.708 C5.387 16.465 2.76 14.222 2.76 9.745 C2.76 4.995 5.717 2.76 12 2.76 '
        'C18.283 2.76 21.24 4.995 21.24 9.745 C21.24 14.745 17.69 16.48 15 17.8 Z',
    fill: '${_circle(8, 9.745, 1)} ${_circle(12, 9.745, 1)} ${_circle(16, 9.745, 1)}',
    join: StrokeJoin.miter,
  ),
  LiGlyph.bell => const _Art(
    24,
    outline: 'M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9 M10.3 21a1.94 1.94 0 0 0 3.4 0',
    ink: Rect.fromLTRB(3.2, 2.5, 20.8, 21.4),
    uniform: true,
  ),
  LiGlyph.arrowRight => const _Art(
    16,
    outline: 'M5 12h14 M12 5l7 7-7 7',
    // The arms' flat ends reach 0.6 dp past their ends, not the 0.75 dp the fit allows: 0.15 dp more each way.
    ink: Rect.fromLTRB(1.71, 2.9, 14.29, 13.1),
    join: StrokeJoin.miter,
  ),
  LiGlyph.back => const _Art(24, outline: 'M12 19l-7-7 7-7 M19 12H5', join: StrokeJoin.miter),
  LiGlyph.caretDown => const _Art(16, fill: 'M3.43 5.52 L12.57 5.52 L8 10.48 Z'),
  LiGlyph.trending => const _Art(
    16,
    outline: 'M22 7 13.5 15.5 8.5 10.5 2 17 M16 7h6v6',
    ink: Rect.fromLTRB(0.57, 3.24, 15.43, 12.76),
    join: StrokeJoin.miter,
  ),
  LiGlyph.clock => _Art(
    16,
    outline: '${_circle(12, 12, 10)} M12 6v6l4 2',
    ink: const Rect.fromLTRB(1.52, 1.52, 14.48, 14.48),
    uniform: true,
  ),
  LiGlyph.bookmark => const _Art(
    24,
    outline: 'M19 21l-7-4-7 4V5a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2v16z',
    ink: Rect.fromLTRB(3.81, 1.52, 20.19, 22.48),
    join: StrokeJoin.miter,
  ),
  LiGlyph.bookmarkFilled => const _Art(
    24,
    outline: 'M19 21l-7-4-7 4V5a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2v16z',
    fill: 'M19 21l-7-4-7 4V5a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2v16z',
    ink: Rect.fromLTRB(3.81, 1.52, 20.19, 22.48),
    join: StrokeJoin.miter,
  ),
  LiGlyph.share => _Art(
    24,
    outline:
        '${_circle(18, 5, 3)} ${_circle(6, 12, 3)} ${_circle(18, 19, 3)} M8.59 13.51 L15.42 17.49 '
        'M15.41 6.51 L8.59 10.49',
    ink: const Rect.fromLTRB(2.67, 2.29, 21.33, 21.71),
    uniform: true,
  ),
  LiGlyph.eyeOff => const _Art(
    24,
    outline:
        'M10.733 5.076a10.744 10.744 0 0 1 11.205 6.575 1 1 0 0 1 0 .696 10.747 10.747 0 0 1-1.444 2.49 '
        'M14.084 14.158a3 3 0 0 1-4.242-4.242 '
        'M17.479 17.499a10.75 10.75 0 0 1-15.417-5.151 1 1 0 0 1 0-.696 10.75 10.75 0 0 1 4.446-5.143 '
        'M2 2l20 20',
    ink: Rect.fromLTRB(0.76, 2.67, 23.24, 21.33),
  ),
  LiGlyph.thumbsDown => const _Art(24, outline: _thumb, ink: Rect.fromLTRB(2.67, 1.9, 20.95, 22.1), flipY: true),
  LiGlyph.flag => const _Art(
    24,
    outline: 'M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1z M4 22v-7',
    ink: Rect.fromLTRB(3.81, 2.86, 20.19, 21.14),
  ),
  LiGlyph.block => _Art(
    24,
    outline: '${_circle(12, 12, 10)} M4.9 4.9l14.2 14.2',
    ink: const Rect.fromLTRB(2, 2, 22, 22),
    uniform: true,
  ),
  LiGlyph.edit => const _Art(
    24,
    outline:
        'M12 3H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7 '
        'M18.5 2.5a2.12 2.12 0 0 1 3 3L12 15l-4 1 1-4Z',
    ink: Rect.fromLTRB(2.67, 2.67, 21.33, 21.33),
    uniform: true,
  ),
  LiGlyph.link => const _Art(
    24,
    outline:
        'M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71 '
        'M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71',
    ink: Rect.fromLTRB(3.05, 3.05, 20.95, 20.95),
    uniform: true,
  ),
  // Flat ends: the arms' ink stops where the lines do, so the plus is drawn to its measured size directly.
  LiGlyph.plus => const _Art(16, outline: 'M8 1.52 V14.48 M1.52 8 H14.48'),
  LiGlyph.personPlus => _Art(
    16,
    outline: 'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2 ${_circle(9, 7, 4)} M19 8v6 M22 11h-6',
    ink: const Rect.fromLTRB(1.0, 0.76, 15.0, 15.24),
    uniform: true,
  ),
  LiGlyph.personMinus => _Art(
    16,
    outline: 'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2 ${_circle(9, 7, 4)} M22 11h-6',
    ink: const Rect.fromLTRB(1.0, 0.76, 15.0, 15.24),
    uniform: true,
  ),
  LiGlyph.check => const _Art(24, outline: 'M20 6 9 17l-5-5', join: StrokeJoin.miter),
  LiGlyph.play => const _Art(24, fill: 'M7 4.5 L19.5 12 L7 19.5 Z'),
  LiGlyph.document => const _Art(
    24,
    outline:
        'M15 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7Z M14 2v4a2 2 0 0 0 2 2h4 M10 9H8 M16 13H8 '
        'M16 17H8',
  ),
  LiGlyph.image => _Art(
    24,
    outline:
        'M7.25 7.05 H16.75 A1.75 1.75 0 0 1 18.5 8.8 V15.2 A1.75 1.75 0 0 1 16.75 16.95 H7.25 '
        'A1.75 1.75 0 0 1 5.5 15.2 V8.8 A1.75 1.75 0 0 1 7.25 7.05 Z M5.5 14.6 L9.4 11 L12.4 13.9 L14.3 12.2 '
        'L18.5 15.9 ${_circle(15.1, 9.95, 1.05)}',
  ),
  LiGlyph.poll => const _Art(24, outline: 'M4.5 6.5 H14.5 M4.5 12 H19.5 M4.5 17.5 H10.5'),
  LiGlyph.video => const _Art(
    24,
    outline:
        'M16 13l5.223 3.482a.5.5 0 0 0 .777-.416V7.87a.5.5 0 0 0-.752-.432L16 10.5 '
        'M4 6h10a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2Z',
  ),
  LiGlyph.trash => const _Art(
    24,
    outline: 'M3 6h18 M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6 M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2 M10 11v6 M14 11v6',
  ),
  LiGlyph.commentOff => const _Art(
    24,
    outline: 'M20.5 14.9A9 9 0 0 0 9.1 3.5 M2 2l20 20 M5.6 5.6C3 8.3 2.2 12.5 4 16l-2 6 6-2c3.4 1.8 7.6 1.1 10.3-1.7',
  ),

  // The group screens (docs/groups/GROUPS.md §6.3). The Lucide ones are its v0.400.0 sources, the release whose bell
  // is [LiGlyph.bell]'s, each subpath written from an absolute "M". Where a line ends flat at its ink's edge, the box
  // given to the fit is that much larger, so the ink lands on LinkedIn's (the fit allows 0.75 dp past every edge).

  // Traced from the type line and the post page's group row (LI-OUT §4.2, §9.2): three heads and three arches on a
  // base line, laid out as LinkedIn's 24 dp icon and fitted to its 16 dp one; the base's corners square as LinkedIn's.
  LiGlyph.groupPeople => _Art(
    16,
    outline:
        '${_circle(12, 3.75, 3)} ${_circle(4.05, 6.19, 2.45)} ${_circle(19.95, 6.19, 2.45)} '
        'M7.05 15.35 V13.1 A3.15 3.15 0 0 0 0.75 13.1 V15.35 H23.25 V13.1 A3.15 3.15 0 0 0 16.95 13.1 V15.35 '
        'M8.15 15.35 V11.9 A3.85 3.85 0 0 1 15.85 11.9 V15.35',
    ink: const Rect.fromLTRB(0, 3.05, 16, 12.95),
    join: StrokeJoin.miter,
  ),
  // The needle ends flat, so its foot is given 0.75 dp lower than the measured one.
  LiGlyph.pin => const _Art(
    24,
    outline:
        'M12 17v5 M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76'
        'a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z',
    ink: Rect.fromLTRB(3.45, 1.35, 20.55, 23.05),
  ),
  // A regular five-point star (Lucide's points), filled and outlined in one ink so its points are as soft as
  // LinkedIn's; kept regular, so 14.5 dp tall makes it 15.2 dp wide (LI-MEM: 40 x 38 px).
  LiGlyph.starFilled => const _Art(
    16,
    outline: _star,
    fill: _star,
    ink: Rect.fromLTRB(0.38, 0.75, 15.62, 15.25),
    uniform: true,
  ),
  // Traced from m03's "View group info" (LI-MEM §2.2): a 17.9 dp rounded square, a dot, and an "i" whose top serif
  // points left and whose foot points right.
  LiGlyph.info => _Art(
    24,
    outline:
        'M6 3.8 H18 A2.2 2.2 0 0 1 20.2 6 V18 A2.2 2.2 0 0 1 18 20.2 H6 '
        'A2.2 2.2 0 0 1 3.8 18 V6 A2.2 2.2 0 0 1 6 3.8 Z M10.1 11.1 H12.4 L11 16.35 H13.25',
    fill: _circle(12.3, 8.1, 1.07),
    join: StrokeJoin.miter,
  ),
  // Traced from the create form's callout (LI-OUT §12.5): the square turns clockwise and the dot and the italic "i"
  // the other way, so they are holes in it.
  LiGlyph.infoFilled => _Art(
    16,
    fill:
        'M3.65 2.25 H12.35 A1.4 1.4 0 0 1 13.75 3.65 V12.35 A1.4 1.4 0 0 1 12.35 13.75 H3.65 '
        'A1.4 1.4 0 0 1 2.25 12.35 V3.65 A1.4 1.4 0 0 1 3.65 2.25 Z ${_circle(9.03, 5.1, 1.31)} '
        'M7.34 7.34 L6.78 9.22 L6.15 11.09 L6.6 12.03 L9.03 12.03 L9.22 11.28 L8.62 9.78 L9.22 7.34 Z',
  ),
  LiGlyph.bellRinging => const _Art(
    24,
    outline:
        'M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9 M10.3 21a1.94 1.94 0 0 0 3.4 0 M4 2C2.8 3.7 2 5.7 2 8 '
        'M22 8c0-2.3-.8-4.3-2-6',
    ink: Rect.fromLTRB(1.15, 1.9, 22.85, 22.1),
  ),
  // The slash's flat ends reach only 0.53 dp past them sideways.
  LiGlyph.bellOff => const _Art(
    24,
    outline:
        'M8.7 3A6 6 0 0 1 18 8a21.3 21.3 0 0 0 .6 5 M17 17H3s3-2 3-9a4.67 4.67 0 0 1 .3-1.7 '
        'M10.3 21a1.94 1.94 0 0 0 3.4 0 M2 2 L22 22',
    ink: Rect.fromLTRB(2.08, 2.3, 21.92, 21.7),
  ),
  // Sharp at the tip as LinkedIn's (its miter reaches 1.06 dp past the point), the flat ends 0.53 dp past theirs.
  LiGlyph.chevronRight => const _Art(
    24,
    outline: 'M9 18 L15 12 L9 6',
    ink: Rect.fromLTRB(8.33, 5.08, 15.14, 18.92),
    join: StrokeJoin.miter,
  ),
  LiGlyph.chevronDown => const _Art(
    24,
    outline: 'M6 9 L12 15 L18 9',
    ink: Rect.fromLTRB(3.23, 7.38, 20.77, 16.09),
    join: StrokeJoin.miter,
  ),
  // Traced from g06-group-more and m14-row-more (LI-MEM §3.2, the 24 dp box at x 24 of the sheet's row, its middle
  // 14 px over the words' baseline): one outline, the head's back edge at x 13.24 from 3.1 to 16.5 with its point at
  // (20.98, 9.86); the body leaving that edge at 6.52 and 13.04 and curving down to a 1.4 dp flat foot on 21.03. Its
  // corners are sharp, as LinkedIn's.
  LiGlyph.forward => const _Art(
    24,
    outline:
        'M13.24 3.1 L20.98 9.86 L13.24 16.5 V13.04 C8.09 13.04 6.35 16.63 6.54 21.03 H5.12 '
        'C1.14 12.63 5.37 6.52 13.24 6.52 Z',
    join: StrokeJoin.miter,
  ),
  LiGlyph.settings => _Art(
    24,
    outline:
        'M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73'
        'l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73'
        'l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2'
        'v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73'
        'l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73'
        'l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z ${_circle(12, 12, 3)}',
    ink: const Rect.fromLTRB(1.9, 1.9, 22.1, 22.1),
    uniform: true,
  ),
  LiGlyph.leave => const _Art(
    24,
    outline: 'M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4 M16 17 L21 12 L16 7 M21 12 H9',
    ink: Rect.fromLTRB(1.9, 1.9, 22.1, 22.1),
    uniform: true,
  ),
  // Traced from m09-invite (LI-MEM §7, the 24 dp box centred at x 379.4 of the search row): two lines from x 3.23 to
  // 21.21 on 7.47 and 16.97, ending flat, each broken by a knob of 2.73 dp, the upper at x 15.21, the lower at 9.23.
  // LinkedIn's ink sits 0.2 dp right of and below the box's middle, as drawn here.
  LiGlyph.filters => _Art(
    24,
    outline:
        'M3.23 7.47 H12.48 M17.94 7.47 H21.21 M3.23 16.97 H6.5 M11.96 16.97 H21.21 '
        '${_circle(15.21, 7.47, 2.73)} ${_circle(9.23, 16.97, 2.73)}',
  ),
  LiGlyph.lock => const _Art(
    11,
    outline:
        'M5 11 H19 A2 2 0 0 1 21 13 V20 A2 2 0 0 1 19 22 H5 A2 2 0 0 1 3 20 V13 A2 2 0 0 1 5 11 Z '
        'M7 11 V7 A5 5 0 0 1 17 7 V11',
    ink: Rect.fromLTRB(1.89, 1.14, 9.11, 9.86),
  ),
  LiGlyph.pencil => const _Art(
    16,
    outline:
        'M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622'
        'l4.353-1.32a2 2 0 0 0 .83-.497z M15 5 L19 9',
    ink: Rect.fromLTRB(1.9, 1.9, 14.1, 14.1),
    uniform: true,
  ),
  // Traced from the Groups page, the members page and the group page's toolbars (g02, m07, m13; g05, m03, g07, g11):
  // the point at (4.75, 12), the arms at 45 degrees to (10.7, 6.05) and (10.7, 17.95), the shaft to x 20, ends flat
  // and the point sharp. It lies on the box's middle line, so both of the toolbar's placements centre it.
  LiGlyph.toolbarBack => const _Art(
    24,
    outline: 'M10.7 6.05 L4.75 12 L10.7 17.95 M4.75 12 H20',
    join: StrokeJoin.miter,
  ),
};

/// Lucide's star (v0.400.0) as a closed path: [LiGlyph.starFilled].
const _star = 'M12 2 L15.09 8.26 L22 9.27 L17 14.14 L18.18 21.02 L12 17.77 L5.82 21.02 L7 14.14 L2 9.27 L8.91 8.26 Z';

/// The extent of [path] measured along its curves, which `Path.getBounds` overstates (it counts control points).
@visibleForTesting
Rect liTightBounds(Path path) {
  var left = double.infinity, top = double.infinity, right = -double.infinity, bottom = -double.infinity;
  for (final metric in path.computeMetrics()) {
    final steps = math.max(2, (metric.length / 0.02).ceil());
    for (var i = 0; i <= steps; i++) {
      final tangent = metric.getTangentForOffset(metric.length * i / steps);
      if (tangent == null) continue;
      final p = tangent.position;
      left = math.min(left, p.dx);
      top = math.min(top, p.dy);
      right = math.max(right, p.dx);
      bottom = math.max(bottom, p.dy);
    }
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

/// Reads SVG path data — M L H V C S Q T A Z, absolute and relative, implicit repeats — into a [Path]. It is what the
/// glyphs above are written in (Lucide's sources are SVG), so a glyph can be copied from an SVG file as it is; the
/// group screens' illustrations (`li_group_art.dart`) are drawn from the website's SVG the same way.
Path liReadSvgPath(String data) {
  final tokens = RegExp(
    r'[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
  ).allMatches(data).map((m) => m[0]!).toList();
  final path = Path();
  var i = 0;
  var command = '';
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  // The previous segment's last control point, reflected by S (after C/S) and T (after Q/T).
  double? cubicX, cubicY, quadX, quadY;
  double number() {
    if (i >= tokens.length) throw FormatException('SVG path data ends early', data);
    return double.parse(tokens[i++]);
  }

  while (i < tokens.length) {
    final token = tokens[i];
    if (RegExp(r'^[A-Za-z]$').hasMatch(token)) {
      command = token;
      i++;
    } else if (command.isEmpty || command == 'Z' || command == 'z') {
      throw FormatException('SVG path data has a number where a command belongs: $token', data);
    }
    final relative = command == command.toLowerCase();
    final ox = relative ? x : 0.0, oy = relative ? y : 0.0;
    var keepCubic = false, keepQuad = false;
    switch (command.toUpperCase()) {
      case 'M':
        x = ox + number();
        y = oy + number();
        path.moveTo(x, y);
        startX = x;
        startY = y;
        // Pairs after a moveto are linetos.
        command = relative ? 'l' : 'L';
      case 'L':
        x = ox + number();
        y = oy + number();
        path.lineTo(x, y);
      case 'H':
        x = ox + number();
        path.lineTo(x, y);
      case 'V':
        y = oy + number();
        path.lineTo(x, y);
      case 'C':
        final x1 = ox + number(), y1 = oy + number(), x2 = ox + number(), y2 = oy + number();
        x = ox + number();
        y = oy + number();
        path.cubicTo(x1, y1, x2, y2, x, y);
        cubicX = x2;
        cubicY = y2;
        keepCubic = true;
      case 'S':
        final x1 = cubicX == null ? x : 2 * x - cubicX, y1 = cubicY == null ? y : 2 * y - cubicY;
        final x2 = ox + number(), y2 = oy + number();
        x = ox + number();
        y = oy + number();
        path.cubicTo(x1, y1, x2, y2, x, y);
        cubicX = x2;
        cubicY = y2;
        keepCubic = true;
      case 'Q':
        final x1 = ox + number(), y1 = oy + number();
        x = ox + number();
        y = oy + number();
        path.quadraticBezierTo(x1, y1, x, y);
        quadX = x1;
        quadY = y1;
        keepQuad = true;
      case 'T':
        final x1 = quadX == null ? x : 2 * x - quadX, y1 = quadY == null ? y : 2 * y - quadY;
        x = ox + number();
        y = oy + number();
        path.quadraticBezierTo(x1, y1, x, y);
        quadX = x1;
        quadY = y1;
        keepQuad = true;
      case 'A':
        final rx = number(), ry = number(), rotation = number(), large = number() != 0, sweep = number() != 0;
        x = ox + number();
        y = oy + number();
        // SVG's sweep flag 1 turns the positive way, which on a y-down screen is clockwise.
        path.arcToPoint(
          Offset(x, y),
          radius: Radius.elliptical(rx, ry),
          rotation: rotation,
          largeArc: large,
          clockwise: sweep,
        );
      case 'Z':
        path.close();
        x = startX;
        y = startY;
      default:
        throw FormatException('SVG path command not handled: $command', data);
    }
    if (!keepCubic) cubicX = cubicY = null;
    if (!keepQuad) quadX = quadY = null;
  }
  return path;
}
