import 'package:flutter/material.dart';

import '../../feed/feed_models.dart' show ReactionKind, topReactionKinds;
import 'li_look.dart';

// The faces' order is the model's rule (most used first, LinkedIn's order on a tie, at most three): one function for
// the card's faces, the JSON mapping and the demo, re-exported so a screen importing the art has it too.
export '../../feed/feed_models.dart' show topReactionKinds;

/// LinkedIn's six reactions as the ICR website draws them (`frontend/src/features/forum/components/Reactions.tsx`,
/// `REACTION_STYLE`; HOME_TIMELINE.md §1.9): a disc filled with a gradient from [from] at its top left to [to] at its
/// bottom right (CSS `linear-gradient(135deg, from, to)` on a square runs corner to corner), holding a white Material
/// Rounded glyph at 60 % of the disc. [ink] is the colour a reacted Like button's count takes (owner, 13 Nov 2026).
///
/// One art for the whole app: the timeline's action bar, faces, picker and Reactions sheet, the Forums tab and the
/// discussion page all draw these six, so a reaction looks the same wherever it is shown. LinkedIn's own faces (spec
/// §3.5) are not copied: the website's are ICR's.
class ReactionArt {
  const ReactionArt._(this.glyph, this.from, this.to, this.ink);

  final IconData glyph;
  final Color from;
  final Color to;
  final Color ink;

  static const like = ReactionArt._(Icons.thumb_up_rounded, Color(0xFF5AA6F0), Color(0xFF0A66C2), Color(0xFF0A66C2));
  static const celebrate = ReactionArt._(
    Icons.sign_language_rounded,
    Color(0xFF8BC86B),
    Color(0xFF44712E),
    Color(0xFF44712E),
  );
  static const support = ReactionArt._(
    Icons.volunteer_activism_rounded,
    Color(0xFFC9B3EC),
    Color(0xFF8A6BBE),
    Color(0xFF715E86),
  );
  static const love = ReactionArt._(Icons.favorite_rounded, Color(0xFFF59A7B), Color(0xFFDF4D2A), Color(0xFFB24020));
  static const insightful = ReactionArt._(
    Icons.emoji_objects_rounded,
    Color(0xFFF8CB6E),
    Color(0xFFE7A33E),
    Color(0xFF915907),
  );
  static const funny = ReactionArt._(
    Icons.sentiment_very_satisfied_rounded,
    Color(0xFF6FD3E3),
    Color(0xFF1A9AB0),
    Color(0xFF1A707E),
  );

  /// The glyph's share of the disc (the website's `fontSize: size * 0.6`).
  static const glyphShare = 0.6;

  static ReactionArt of(ReactionKind kind) => switch (kind) {
    ReactionKind.like => like,
    ReactionKind.celebrate => celebrate,
    ReactionKind.support => support,
    ReactionKind.love => love,
    ReactionKind.insightful => insightful,
    ReactionKind.funny => funny,
  };

  /// A reaction's badge, [size] dp across. With [ring], a [LiLook.faceRing] white ring is drawn inside that size, as
  /// LinkedIn rings the faces in the action bar (16 dp: a 14.5 dp disc) and the badge on a reactor's photo (20 dp), so
  /// overlapping badges stay apart.
  static Widget badge(ReactionKind kind, double size, {bool ring = false}) =>
      ReactionBadge(kind: kind, size: size, ring: ring);
}

/// The colour a reacted Like takes for [kind]: its count, and the word where one is drawn (HOME_TIMELINE.md §1.8).
Color reactionInk(ReactionKind kind) => ReactionArt.of(kind).ink;

/// See [ReactionArt.badge].
class ReactionBadge extends StatelessWidget {
  const ReactionBadge({super.key, required this.kind, required this.size, this.ring = false});

  final ReactionKind kind;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final art = ReactionArt.of(kind);
    final ringWidth = ring ? LiLook.faceRing : 0.0;
    final disc = size - 2 * ringWidth;
    final face = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [art.from, art.to]),
      ),
      child: SizedBox.square(
        dimension: disc,
        child: Center(
          child: Icon(art.glyph, size: disc * ReactionArt.glyphShare, color: LiLook.white),
        ),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ring
            ? DecoratedBox(
                decoration: const BoxDecoration(color: LiLook.white, shape: BoxShape.circle),
                child: Padding(padding: EdgeInsets.all(ringWidth), child: face),
              )
            : face,
      ),
    );
  }
}

/// The stacked faces at the right of a post's action bar (spec §3.5): at most three ringed [LiLook.face] faces,
/// [LiLook.faceStep] apart so each overlaps the one before by 4 dp, the later ones drawn over the earlier (LinkedIn's
/// z-order runs left to right). [kinds] are drawn in the order given; [ReactionFaces.counts] orders a post's counts
/// for it. It is decoration: the button around it says "N reactions".
class ReactionFaces extends StatelessWidget {
  const ReactionFaces({super.key, required this.kinds, this.size = LiLook.face, this.step = LiLook.faceStep});

  /// The most-used kinds first: the count, then LinkedIn's order on a tie (Like before the rest in every capture).
  ReactionFaces.counts(
    Map<ReactionKind, int> counts, {
    Key? key,
    double size = LiLook.face,
    double step = LiLook.faceStep,
  }) : this(key: key, kinds: topReactionKinds(counts), size: size, step: step);

  final List<ReactionKind> kinds;
  final double size;
  final double step;

  /// The cluster's width for [count] faces: 16 dp, 28 dp, 40 dp (spec §3.5 measured 16, 28.2 and 40.4).
  static double widthFor(int count, {double size = LiLook.face, double step = LiLook.faceStep}) =>
      count <= 0 ? 0 : size + step * (count.clamp(1, LiLook.facesMax) - 1);

  @override
  Widget build(BuildContext context) {
    final shown = kinds.take(LiLook.facesMax).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      width: widthFor(shown.length, size: size, step: step),
      height: size,
      child: Stack(
        children: [
          // A Stack paints its children in order: each face lands over the one before it.
          for (var i = 0; i < shown.length; i++)
            Positioned(left: i * step, top: 0, child: ReactionArt.badge(shown[i], size, ring: true)),
        ],
      ),
    );
  }
}
