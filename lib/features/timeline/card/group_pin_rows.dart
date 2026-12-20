import 'package:flutter/material.dart';

import '../../feed/feed_models.dart';
import '../look/li_group_kit.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import 'card_look.dart';
import 'group_bits.dart';
import 'group_card_context.dart';

/// "Pinned by admin" across the top of a group's pinned post (GROUPS.md §2.3.1; LI-OUT §5.1, LI-MEM §2.9): a 39.6 dp
/// row, LinkedIn's push-pin in #666666 in a 24 dp box at x 12.2 (17.1 x 21.3 dp of ink), the words in 14 sp 400
/// #1A1A1A at x 45.3 with their baseline 25.16 dp down, and the post's ⋮ ([more]) at the right; then a 1 dp #E8E8E8
/// line 12.2 dp in from each side. The header under it is 64 dp and holds no ⋮ of its own.
class GroupPinnedRow extends StatelessWidget {
  const GroupPinnedRow({super.key, required this.more});

  /// The post's ⋮ (a 40 x 39.6 dp box).
  final Widget more;

  @override
  Widget build(BuildContext context) {
    final grow = CardLook.textGrowth(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: LiLook.groupPinnedRow * grow,
          child: Stack(
            children: [
              const Positioned(
                left: GroupCardLook.pinLeft,
                top: 0,
                bottom: 0,
                child: Center(child: LiIcon(LiGlyph.pin, color: LiLook.secondary)),
              ),
              Positioned(
                left: GroupCardLook.pinnedTextLeft,
                right: GroupCardLook.pinnedMoreWidth + LiLook.groupNameGap,
                top: 0,
                child: Baseline(
                  baseline: GroupCardLook.pinnedBaseline * grow,
                  baselineType: TextBaseline.alphabetic,
                  child: Text(
                    'Pinned by admin',
                    style: LiType.pinnedText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              Positioned(right: 0, top: 0, bottom: 0, child: more),
            ],
          ),
        ),
        const LiDivider(left: LiLook.groupSide, right: LiLook.groupSide),
      ],
    );
  }
}

/// The website's "Pin this post" strip (`ThreadCard` `inGroup.offerPin`) in LinkedIn's look (GROUPS.md §2.3.2): on
/// the first post of a group's list while nothing is pinned, for the people who run the group. At least 48 dp: the
/// push-pin in #666666 in a 24 dp box at x 12.2, centred; "Highlight this post by pinning it at the top." in 14 sp
/// 400 #666666 from x 45.3 to 8 dp before the pill, up to two lines, 12 dp above and below; the "Pin this post" pill
/// (white, 1 dp #B2B2B2, 16 sp 500 #404040) 12.2 dp from the right edge, centred on the row, at 40 % while a pin is
/// on its way ([GroupCardContext.pinning]); then a 1 dp #E8E8E8 line 12.2 dp in from each side. The pill pins
/// [item] through [GroupCardContext.onPin].
class GroupPinStrip extends StatelessWidget {
  const GroupPinStrip({super.key, required this.item, required this.group});

  final FeedPost item;
  final GroupCardContext group;

  @override
  Widget build(BuildContext context) {
    final pin = group.onPin;
    return Column(
      key: ValueKey('li-pin-strip:${item.id}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: GroupCardLook.stripMin),
          child: Row(
            children: [
              const SizedBox(width: GroupCardLook.pinLeft),
              const LiIcon(LiGlyph.pin, color: LiLook.secondary),
              const SizedBox(width: GroupCardLook.pinnedTextLeft - GroupCardLook.pinLeft - 24),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: GroupCardLook.stripPad),
                  child: Text(
                    'Highlight this post by pinning it at the top.',
                    style: LiType.pinPrompt,
                    textHeightBehavior: liParagraph,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: GroupCardLook.stripWordsGap),
              LiGroupPill(
                key: ValueKey('li-pin-this:${item.id}'),
                label: 'Pin this post',
                look: LiPillLook.choice,
                enabled: !group.pinning,
                onTap: pin == null ? null : () => pin(context, item, pin: true),
              ),
              const SizedBox(width: LiLook.groupSide),
            ],
          ),
        ),
        const LiDivider(left: LiLook.groupSide, right: LiLook.groupSide),
      ],
    );
  }
}
