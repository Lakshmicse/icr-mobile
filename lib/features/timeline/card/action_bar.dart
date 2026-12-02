import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../forum/widgets/forum_sheets.dart' show showViewersSheet;
import '../data/timeline_models.dart' show groupedNumber;
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../look/reaction_art.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'card_bits.dart';
import 'card_look.dart';
import 'card_sheets.dart';
import 'reaction_picker.dart';

/// How long Like is held before the reactions open (the website's 450 ms, HOME_TIMELINE.md §1.8).
const reactionHold = Duration(milliseconds: 450);

/// The reactions a picker offers on this server: LinkedIn's six, less Love and Funny where portal `main` refuses
/// them (HOME_TIMELINE.md §1.14).
List<ReactionKind> offeredReactions(TimelineController controller) => [
  for (final kind in ReactionKind.values)
    if (controller.capabilities.linkedinPass || !linkedinOnlyReactions.contains(kind)) kind,
];

/// LinkedIn's social bar under a post (spec §3.5): 44 dp, 12 dp in from each side, content-width items 2 dp apart —
/// Like, Comment, Repost, Send — each [8][20 dp glyph][4][count][8] with its count in 14 sp 600 #404040 (no "0"),
/// and the post's top three reaction faces at the right, which open who reacted.
///
/// Like: a tap likes or takes the reaction back; held, the six reactions open above it (Love and Funny only where the
/// server takes them); once reacted, its glyph is the reaction's 20 dp face and its count takes the reaction's ink
/// (owner, 13 Nov 2026). Comment opens the comments (not drawn when the author turned them off); Repost only on a
/// post that may be reposted; Send the Send sheet. Every action is the controller's or a sheet's; the bar draws [post]
/// (the item, or a wordless repost's original) and hands the sheets [item] as the timeline lists it.
class PostActionBar extends StatelessWidget {
  const PostActionBar({super.key, required this.item, required this.post, this.onComment});

  final FeedPost item;
  final FeedPost post;

  /// The post page focuses its own comment box instead of opening the comments.
  final VoidCallback? onComment;

  static String? _count(int? n) => n == null || n <= 0 ? null : groupedNumber(n);

  @override
  Widget build(BuildContext context) {
    final id = item.id;
    final faces = post.reactionCounts.isNotEmpty
        ? topReactionKinds(post.reactionCounts)
        : post.reactionKinds.take(LiLook.facesMax).toList();
    final reactions = post.reactions;
    return SizedBox(
      height: LiLook.actionBar,
      child: Row(
        children: [
          const SizedBox(width: CardLook.barSide),
          // The items at their own size; on a narrow phone with large text they shrink together rather than overflow.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _LikeItem(item: item, post: post),
                  if (!post.commentsOff) ...[
                    const SizedBox(width: CardLook.itemGap),
                    _BarItem(
                      key: ValueKey('li-comment:$id'),
                      glyph: const LiIcon(LiGlyph.comment, size: LiLook.actionGlyph),
                      count: _count(post.comments),
                      label: 'Comment',
                      onTap: onComment ?? () => CardSheets.of(context).comments(context, item),
                    ),
                  ],
                  if (post.repostable) ...[
                    const SizedBox(width: CardLook.itemGap),
                    _BarItem(
                      key: ValueKey('li-repost:$id'),
                      glyph: const LiIcon(LiGlyph.repost, size: LiLook.actionGlyph),
                      count: _count(post.shares),
                      label: 'Repost',
                      onTap: () => CardSheets.of(context).repost(context, item),
                    ),
                  ],
                  const SizedBox(width: CardLook.itemGap),
                  _BarItem(
                    key: ValueKey('li-send:$id'),
                    glyph: const LiIcon(LiGlyph.send, size: LiLook.actionGlyph),
                    label: 'Send',
                    onTap: () => CardSheets.of(context).send(context, item),
                  ),
                ],
              ),
            ),
          ),
          if (reactions > 0 && faces.isNotEmpty)
            Semantics(
              container: true,
              button: true,
              label: reactions == 1 ? '1 reaction' : '${groupedNumber(reactions)} reactions',
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('li-faces:$id'),
                behavior: HitTestBehavior.opaque,
                onTap: () => CardSheets.of(context).reactions(context, item),
                child: SizedBox(
                  height: LiLook.actionBar,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 2 * CardLook.facesLift),
                      child: ReactionFaces(kinds: faces, step: CardLook.faceStep),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(width: CardLook.barSide),
        ],
      ),
    );
  }
}

/// Like, with its hold for the reactions.
class _LikeItem extends StatefulWidget {
  const _LikeItem({required this.item, required this.post});

  final FeedPost item;
  final FeedPost post;

  @override
  State<_LikeItem> createState() => _LikeItemState();
}

class _LikeItemState extends State<_LikeItem> {
  ReactionPickerSession? _session;

  @override
  void dispose() {
    // A picker left open over a card that is going away (the page changed under it) must not stay on screen.
    _session?.close();
    super.dispose();
  }

  Future<void> _tap() async {
    final controller = context.read<TimelineController>();
    final failed = await controller.toggleLike(widget.item);
    if (mounted) showCardMessage(context, failed);
  }

  void _hold(LongPressStartDetails details) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final controller = context.read<TimelineController>();
    final current = widget.post.myReaction;
    final session = _session = openReactionPicker(
      context,
      anchor: box.localToGlobal(Offset.zero) & box.size,
      current: current,
      kinds: offeredReactions(controller),
    );
    session.result.then((kind) async {
      if (identical(_session, session)) _session = null;
      if (kind == null) return;
      // Picking the reaction the reader already gave takes it back, as on the website.
      final failed = await controller.react(widget.item, kind == current ? null : kind);
      if (mounted) showCardMessage(context, failed);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mine = widget.post.myReaction;
    final count = PostActionBar._count(widget.post.reactions);
    return RawGestureDetector(
      gestures: {
        LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(duration: reactionHold, debugOwner: this),
          (recognizer) => recognizer
            ..onLongPressStart = _hold
            ..onLongPressMoveUpdate = ((d) => _session?.move(d.globalPosition))
            ..onLongPressEnd = ((d) => _session?.release(d.globalPosition)),
        ),
      },
      child: _BarItem(
        key: ValueKey('li-like:${widget.item.id}'),
        glyph: mine == null
            ? const LiIcon(LiGlyph.like, size: LiLook.actionGlyph)
            : ReactionArt.badge(mine, LiLook.actionGlyph),
        count: count,
        ink: mine == null ? null : reactionInk(mine),
        // LinkedIn's words for the button (spec §9).
        label: 'Reaction button state: ${mine == null ? 'no reaction' : reactionLabels[mine]!.toLowerCase()}',
        onTap: _tap,
      ),
    );
  }
}

/// One item of the bar: [8 dp][the 20 dp glyph][4 dp][the count][8 dp], placed at Android's whole pixels
/// ([CardLook]); the count's baseline where home-01 has it, its box widened to a whole pixel.
class _BarItem extends StatelessWidget {
  const _BarItem({super.key, required this.glyph, required this.label, required this.onTap, this.count, this.ink});

  final Widget glyph;
  final String label;
  final VoidCallback onTap;
  final String? count;

  /// The count's colour (a reacted Like's ink); #404040 otherwise.
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    final style = ink == null ? LiType.actionCount : LiType.actionCount.copyWith(color: ink);
    Widget? number;
    if (count != null) {
      final painter = TextPainter(
        text: TextSpan(text: count, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = CardLook.countBox(painter.width);
      painter.dispose();
      number = SizedBox(
        width: width,
        height: LiLook.actionBar,
        child: Baseline(
          baseline: CardLook.countBaseline,
          baselineType: TextBaseline.alphabetic,
          child: Text(count, style: style, maxLines: 1, softWrap: false),
        ),
      );
    }
    return Semantics(
      container: true,
      button: true,
      label: label,
      value: count,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: LiLook.actionBar,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: CardLook.itemPad),
              SizedBox(
                width: CardLook.glyphBox,
                child: Align(alignment: Alignment.centerLeft, child: glyph),
              ),
              const SizedBox(width: CardLook.countGap),
              ?number,
              const SizedBox(width: CardLook.itemPad),
            ],
          ),
        ),
      ),
    );
  }
}

/// "N impressions" under the reader's own post (HOME_TIMELINE.md §1.8): 12 sp #666666 on a 32 dp row, 12 dp in. A
/// tap shows who viewed it, as the website's "View analytics" does.
class ImpressionsRow extends StatelessWidget {
  const ImpressionsRow({super.key, required this.post, required this.count});

  final FeedPost post;
  final int count;

  @override
  Widget build(BuildContext context) {
    final words = count == 1 ? '1 impression' : '${groupedNumber(count)} impressions';
    final controller = context.read<TimelineController>();
    final nav = context.read<TimelineNav>();
    return Semantics(
      container: true,
      button: true,
      label: words,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showViewersSheet(
          context,
          load: () => controller.repository.forum.viewers(post.id),
          onOpenMember: (id) => nav.openProfile(context, id),
        ),
        child: SizedBox(
          height: LiLook.impressionsRow,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.side),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(words, style: LiType.impressions, maxLines: 1),
            ),
          ),
        ),
      ),
    );
  }
}
