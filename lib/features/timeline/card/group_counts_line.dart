import 'package:flutter/material.dart';

import '../../feed/feed_models.dart';
import '../data/timeline_models.dart' show groupedNumber;
import '../look/li_group_kit.dart' show LiDivider;
import '../look/li_look.dart';
import '../look/reaction_art.dart';
import 'card_look.dart';
import 'card_sheets.dart';
import 'group_bits.dart';

/// Whether a group card draws its counts line for [post]: a reaction, a comment or a repost to count.
bool groupCountsShown(FeedPost post) => post.reactions > 0 || post.comments > 0 || (post.shares ?? 0) > 0;

/// The counts line between a group post's content and its bar (GROUPS.md §2.3.5; LI-OUT §5.5, LI-MEM §10.4): 44.2 dp,
/// then a 1 dp #E8E8E8 line 12.2 dp in from each side. At the left, one button ("`<N>` reactions", opening who
/// reacted): the post's most used reaction faces (16 dp, 12 dp apart, at most three) from x 12.2 and, 5.7 dp after
/// them, the total in 14 sp 400 #666666. At the right, ending 12.2 dp from the edge in the same type, "`<N>`
/// comments • `<N>` reposts", each part only above 0 ("1 comment", "1 repost"), for every reader (settlement S1); the
/// comments part opens the comments. Both texts' baseline 27.4 dp down the row.
class GroupCountsLine extends StatelessWidget {
  const GroupCountsLine({super.key, required this.item, required this.post});

  /// The item as the list holds it (the sheets take it), and the post drawn (its counts).
  final FeedPost item;
  final FeedPost post;

  static String _plural(int n, String one) => n == 1 ? '1 $one' : '${groupedNumber(n)} ${one}s';

  @override
  Widget build(BuildContext context) {
    final id = item.id;
    final grow = CardLook.textGrowth(context);
    final baseline = GroupCardLook.countsBaseline * grow;
    final reactions = post.reactions;
    final faces = post.reactionCounts.isNotEmpty
        ? topReactionKinds(post.reactionCounts)
        : post.reactionKinds.take(LiLook.facesMax).toList();
    final comments = post.comments;
    final reposts = post.shares ?? 0;
    Widget words(String text) => Baseline(
      baseline: baseline,
      baselineType: TextBaseline.alphabetic,
      child: Text(text, style: LiType.countsText, maxLines: 1, softWrap: false),
    );

    return Column(
      key: ValueKey('li-counts:$id'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: LiLook.groupCountsRow * grow,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: reactions <= 0
                    ? const SizedBox.shrink()
                    : Semantics(
                        container: true,
                        button: true,
                        label: _plural(reactions, 'reaction'),
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: ValueKey('li-counts-reactions:$id'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => CardSheets.of(context).reactions(context, item),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(width: GroupCardLook.countsLeft),
                              if (faces.isNotEmpty) ...[
                                SizedBox(
                                  height: LiLook.groupCountsRow * grow,
                                  child: Center(child: ReactionFaces(kinds: faces)),
                                ),
                                const SizedBox(width: GroupCardLook.countsGap),
                              ],
                              words(groupedNumber(reactions)),
                            ],
                          ),
                        ),
                      ),
              ),
              if (comments > 0)
                Semantics(
                  container: true,
                  button: true,
                  label: _plural(comments, 'comment'),
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('li-counts-comments:$id'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => CardSheets.of(context).comments(context, item),
                    child: words(_plural(comments, 'comment')),
                  ),
                ),
              if (comments > 0 && reposts > 0) ExcludeSemantics(child: words(' • ')),
              if (reposts > 0) words(_plural(reposts, 'repost')),
              const SizedBox(width: LiLook.groupSide),
            ],
          ),
        ),
        const LiDivider(left: LiLook.groupSide, right: LiLook.groupSide),
      ],
    );
  }
}
