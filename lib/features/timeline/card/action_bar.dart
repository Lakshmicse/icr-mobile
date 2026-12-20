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
import 'group_bits.dart' show groupNotice;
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

/// Like, with its hold for the reactions: Home's bar item, or a column of the group card's labelled bar ([group]).
class _LikeItem extends StatefulWidget {
  const _LikeItem({required this.item, required this.post, this.group = false});

  final FeedPost item;
  final FeedPost post;

  /// The group card's column ([GroupActionBar]); its notices are the group's toast.
  final bool group;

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

  /// What did not go through: Home's snackbar, or the group page's toast.
  void _say(String? failed) => widget.group ? groupNotice(context, failed) : showCardMessage(context, failed);

  Future<void> _tap() async {
    final controller = context.read<TimelineController>();
    final failed = await controller.toggleLike(widget.item);
    if (mounted) _say(failed);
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
      if (mounted) _say(failed);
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
      child: widget.group
          ? _GroupColumn(
              key: ValueKey('li-like:${widget.item.id}'),
              glyph: mine == null
                  ? const LiIcon(LiGlyph.like, size: LiLook.groupActionGlyph)
                  : ReactionArt.badge(mine, LiLook.groupActionGlyph),
              // Once reacted, the reaction's name in its ink ("Celebrate"), as LinkedIn's word follows the face.
              word: mine == null ? 'Like' : reactionLabels[mine]!,
              ink: mine == null ? null : reactionInk(mine),
              selected: mine != null,
              onTap: _tap,
            )
          : _BarItem(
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

/// A group post's bar (GROUPS.md §2.3.6; LI-OUT §5.6, LI-MEM §10.4): 44.2 dp, four equal columns of a quarter of the
/// width each, Like, Comment, Repost and Send, each its 16 dp #404040 glyph centred 5.7 dp down and its word under it
/// in 12 sp 500 #404040, centred, baseline 34.6 dp down. No counts (the counts line above holds them).
///
/// Like taps and holds as Home's does (the reacted face and the reaction's name in its ink). Comment is live exactly
/// when the API would take the reader's comment ([TimelineController.canComment], settlement S1: members and
/// non-members alike), and Repost on a post that may be reposted ([FeedPost.repostable]); otherwise each is drawn
/// #C6C6C6 and does nothing. Send always.
class GroupActionBar extends StatelessWidget {
  const GroupActionBar({super.key, required this.item, required this.post, this.onComment});

  final FeedPost item;
  final FeedPost post;

  /// The post page focuses its own comment box instead of opening the comments.
  final VoidCallback? onComment;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final id = item.id;
    final sheets = CardSheets.of(context);
    final canComment = controller.canComment(item);
    final canRepost = post.repostable;
    return SizedBox(
      height: LiLook.groupActionBar,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _LikeItem(item: item, post: post, group: true),
          ),
          Expanded(
            child: _GroupColumn(
              key: ValueKey('li-comment:$id'),
              glyph: LiIcon(
                LiGlyph.comment,
                size: LiLook.groupActionGlyph,
                color: canComment ? LiLook.icon : LiLook.disabledAction,
              ),
              word: 'Comment',
              enabled: canComment,
              semanticLabel: canComment ? 'Comment' : 'Comment, unavailable',
              onTap: onComment ?? () => sheets.comments(context, item),
            ),
          ),
          Expanded(
            child: _GroupColumn(
              key: ValueKey('li-repost:$id'),
              glyph: LiIcon(
                LiGlyph.repost,
                size: LiLook.groupActionGlyph,
                color: canRepost ? LiLook.icon : LiLook.disabledAction,
              ),
              word: 'Repost',
              enabled: canRepost,
              semanticLabel: canRepost ? 'Repost' : 'Repost, unavailable',
              onTap: () => sheets.repost(context, item),
            ),
          ),
          Expanded(
            child: _GroupColumn(
              key: ValueKey('li-send:$id'),
              glyph: const LiIcon(LiGlyph.send, size: LiLook.groupActionGlyph),
              word: 'Send',
              onTap: () => sheets.send(context, item),
            ),
          ),
        ],
      ),
    );
  }
}

/// One column of [GroupActionBar]: the glyph's 16 dp box centred 5.7 dp down the bar, the word centred under it with
/// its baseline 34.6 dp down; greyed (#C6C6C6) and inert while not [enabled].
class _GroupColumn extends StatelessWidget {
  const _GroupColumn({
    super.key,
    required this.glyph,
    required this.word,
    required this.onTap,
    this.enabled = true,
    this.ink,
    this.selected = false,
    this.semanticLabel,
  });

  final Widget glyph;
  final String word;
  final VoidCallback onTap;
  final bool enabled;

  /// The word's colour (a reacted Like's ink); #404040 otherwise.
  final Color? ink;
  final bool selected;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final style = !enabled
        ? LiType.actionWordOff
        : (ink == null ? LiType.actionWord : LiType.actionWord.copyWith(color: ink));
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: selected,
      label: semanticLabel ?? word,
      onTap: enabled ? onTap : null,
      excludeSemantics: true,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: SizedBox(
          height: LiLook.groupActionBar,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: LiLook.groupActionGlyphTop,
                child: Center(child: glyph),
              ),
              Positioned.fill(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Baseline(
                    baseline: LiLook.groupWordBaseline * CardLook.textGrowth(context),
                    baselineType: TextBaseline.alphabetic,
                    child: Text(word, style: style, maxLines: 1, softWrap: false),
                  ),
                ),
              ),
            ],
          ),
        ),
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
