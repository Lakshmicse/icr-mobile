import 'package:flutter/material.dart';

import '../look/li_group_kit.dart' show showGroupToast;
import '../look/li_icons.dart';
import '../look/li_look.dart';
import 'card_look.dart';
import 'group_card_context.dart';

/// What the pieces of a group's card share (GROUPS.md §2.3): its measured lengths, words placed by their baselines,
/// LinkedIn's toast for what the reader did, and the "+ Follow" text button.

/// The group card's lengths that the kit ([LiLook]) does not already hold, each the captured pixels × [LiLook.refPx]
/// with where it was measured (LI-OUT = `docs/groups/linkedin_groups_spec.md`, LI-MEM = `…member_spec.md`; the
/// m12 / g09 frames re-measured for this card).
abstract final class GroupCardLook {
  static double px(num pixels) => pixels * LiLook.refPx;

  // "Pinned by admin" (LI-OUT §5.1) and the "Pin this post" strip (GROUPS.md §2.3.2).

  /// The pin's 24 dp box at x 12.2; the words' view at x 44.2 (their ink from 45.3, LI-MEM §15), their baseline
  /// 25.16 dp down the 39.6 dp row.
  static const pinLeft = 32 * LiLook.refPx;
  static const pinnedTextLeft = 116 * LiLook.refPx;
  static const pinnedBaseline = 66 * LiLook.refPx;

  /// The pinned row's ⋮: a 40 x 39.6 dp box at the right edge (x 371.4).
  static const pinnedMoreWidth = 40.0;

  /// The strip: at least 48 dp, 12 dp above and below its words, the pill 12.2 dp from the right edge, the words
  /// ending 8 dp before it.
  static const stripMin = 48.0;
  static const stripPad = 12.0;
  static const stripWordsGap = 8.0;

  // The header (LI-OUT §5.2, LI-MEM §10.3).

  /// "+ Follow" under the pinned row: 91.8 x 37.7 dp from the header's top.
  static const followHeightPinned = 99 * LiLook.refPx;

  // The counts line (LI-OUT §5.5; g09-feed-1, m12-member-feed-1).

  /// The faces at x 12.2, the total 5.7 dp after their visible discs (the faces' 16 dp boxes end in a 0.75 dp white
  /// ring: 13 px from the boxes, which puts the digits' ink where m12-member-feed-1 has it); both texts' baseline
  /// 27.4 dp down the 44.2 dp row.
  static const countsLeft = 32 * LiLook.refPx;
  static const countsGap = 13 * LiLook.refPx;
  static const countsBaseline = 72 * LiLook.refPx;

  // The previewed comment (LI-MEM §10.5; m12-member-feed-2: preview top 522.7 dp).

  /// Its column from x 56 to 387.4 (24 dp from the right edge).
  static const previewRight = 63 * LiLook.refPx;

  /// The name's baseline 31.2 dp under the preview's top, the headline's 48.0, the words' first 75.0 (pitch 16.4).
  static const previewNameBaseline = 82 * LiLook.refPx;
  static const previewHeadlineBaseline = 126 * LiLook.refPx;
  static const previewTextBaseline = 197 * LiLook.refPx;

  /// The "Like | Reply" row starts 4.2 dp under the words' last baseline; its words' baseline 28.5 dp down; the
  /// rule 1 x 16 dp at x 88, centred on the row. "Like"'s view is at x 56 with its "L" inked from 57.5 dp (LI-MEM
  /// check 47), so its words are set at 56.8, where the bundled "L" inks the same pixel.
  static const previewActionsGap = 11 * LiLook.refPx;
  static const previewActionsBaseline = 75 * LiLook.refPx;
  static const previewRuleHeight = 16.0;
  static const previewLikeLeft = 149 * LiLook.refPx;

  /// A picture-only comment's picture: 120 dp tall, 8 dp corners, at most 255 dp wide.
  static const previewPicture = 120.0;
  static const previewPictureMaxWidth = 255.0;
  static const previewPictureRadius = 8.0;

  // A repost's box (LI-MEM §10.7; m12-member-feed-4: the box's outer top 561.1 dp).

  /// The box's view from x 11.8 to 399.6 dp: 11.8 dp from each edge.
  static const repostSide = 31 * LiLook.refPx;

  /// Inside the box: the original's 40 dp photo 8 dp from its top and left, the text column 56 dp in, its head
  /// 67.4 dp; the words 8 dp in, their first baseline 82.7 dp under the box's top.
  static const repostInset = 21 * LiLook.refPx;
  static const repostPhoto = 40.0;
  static const repostTextLeft = 56.0;
  static const repostHead = 177 * LiLook.refPx;
  static const repostWordsBaseline = 217 * LiLook.refPx;

  /// "+ Follow" in the box: 91.8 x 37.7 dp at its top right.
  static const repostFollowHeight = 99 * LiLook.refPx;

  // The post page's group row (LI-OUT §9.2).

  /// 40 dp, the three-people glyph's 24 dp box at x 12.2, the group's name with its ink from x 45.3 (its view at
  /// 44.2, as "Pinned by admin"'s), baseline 25.5 dp down.
  static const groupRow = 105 * LiLook.refPx;
  static const groupRowTextLeft = 116 * LiLook.refPx;
  static const groupRowBaseline = 67 * LiLook.refPx;
}

/// Where the lines of a block of words sit as this host lays them out: how far the first baseline is below the
/// block's top ([ascent]) and the foot below the last baseline ([descent]) for a paragraph of a style drawn with
/// [liParagraph]. LinkedIn's group card was measured by its baselines (LI-OUT §5.3: the first 19.43 dp under the
/// header, a picture 12.6 dp under the last), and a phone and the test host measure Roboto differently
/// (HOME_TIMELINE.md §6), so a block is padded by what this host draws: its baselines land where LinkedIn's do on
/// both. Measured at the default text size; a larger setting grows the lines inside the same padding.
abstract final class GroupLines {
  static final _cache = <TextStyle, ({double ascent, double descent})>{};

  static ({double ascent, double descent}) of(TextStyle style) => _cache.putIfAbsent(style, () {
    final painter = TextPainter(
      text: TextSpan(text: 'Hg\nHg', style: style),
      textDirection: TextDirection.ltr,
      textHeightBehavior: liParagraph,
    )..layout();
    final lines = painter.computeLineMetrics();
    final measured = (ascent: lines.first.baseline, descent: painter.height - lines.last.baseline);
    painter.dispose();
    return measured;
  });

  /// The padding above a block of [style] that puts its first baseline [baseline] dp under the block's top.
  static double above(TextStyle style, double baseline) {
    final gap = baseline - of(style).ascent;
    return gap < 0 ? 0 : gap;
  }

  /// The padding under a block of [style] that puts what follows [gap] dp under its last baseline.
  static double below(TextStyle style, double gap) {
    final left = gap - of(style).descent;
    return left < 0 ? 0 : left;
  }
}

/// Says [message] in LinkedIn's toast (GROUPS.md decision 40: every notice on a group's page is the toast), nothing
/// when it is null or empty. The toast is shown from the group's list ([GroupCardContext]'s place) while that is
/// still on screen, so a notice outlives the card that asked for it (a deleted post leaves the list before its
/// "Post deleted." is said); otherwise from [context], if it is still mounted.
void groupNotice(BuildContext context, String? message) {
  if (message == null || message.isEmpty) return;
  final place = groupNoticePlace(context);
  if (place != null) showGroupToast(place, message);
}

/// Where a group card's notice is shown from (see [groupNotice]), read before anything is awaited: the element of
/// the [GroupCardContext] above [context] (the group page's list), else [context]; null once neither is mounted.
BuildContext? groupNoticePlace(BuildContext context) {
  if (!context.mounted) return null;
  final list = context.getElementForInheritedWidgetOfExactType<GroupCardContext>();
  if (list != null && list.mounted) return list;
  return context;
}

/// LinkedIn's "+ Follow" text button on a group's card (LI-OUT §5.2, LI-MEM §10.3, §10.7): no fill, no border, a
/// 91.8 dp wide box [height] tall, holding a 16 dp #0A66C2 plus (12.95 dp of ink) and, 4.4 dp after its box, "Follow"
/// in 16 sp 500 #0A66C2, the pair centred in the box. As measured on m12-member-feed-4, the word's baseline sits
/// 6.3 dp below the box's middle and the plus's middle 0.4 dp above it (the header's 46.1 dp box: baseline T + 17.1;
/// the pinned header's and the repost box's 37.7 dp boxes alike). A screen reader hears "Follow `<name>`".
class GroupFollowButton extends StatelessWidget {
  const GroupFollowButton({super.key, required this.name, required this.height, required this.onTap});

  /// Whom it follows (the button's words for a screen reader).
  final String name;

  /// The box's height: 46.1 dp on a post's header, 37.7 dp under the pinned row and in a repost's box.
  final double height;
  final VoidCallback onTap;

  /// From the plus's box to the word's: the plus's ink ends 7.2 dp before the word's (LI-OUT §5.2).
  static const wordGap = 4.4;

  /// Where the word's baseline and the plus's middle sit against the box's middle.
  static const baselineBelowMiddle = 6.3;
  static const plusAboveMiddle = 0.4;

  @override
  Widget build(BuildContext context) {
    final middle = height / 2;
    final grow = CardLook.textGrowth(context);
    return Semantics(
      container: true,
      button: true,
      label: 'Follow $name',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        // At least the measured width; wider only when the words outgrow it (a large font size), never overflowing.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: LiLook.groupFollowBoxWidth),
          child: SizedBox(
            height: height,
            child: Align(
              widthFactor: 1,
              child: SizedBox(
                height: height,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: middle - plusAboveMiddle - LiLook.groupPillGlyph / 2),
                      child: const LiIcon(LiGlyph.plus, size: LiLook.groupPillGlyph, color: LiLook.blue),
                    ),
                    const SizedBox(width: wordGap),
                    Baseline(
                      baseline: middle + baselineBelowMiddle * grow,
                      baselineType: TextBaseline.alphabetic,
                      child: Text('Follow', style: LiType.followLink, maxLines: 1, softWrap: false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A group card's ⋮, "Post options" (LI-OUT §5.1-5.2): LinkedIn's three dots in #404040 ([LiGlyph.more] at 16 dp,
/// 3 x 12.6 dp of ink) centred in a 40 dp wide box, 40 dp tall on a post's head and 39.6 dp in the pinned row.
class GroupMoreButton extends StatelessWidget {
  const GroupMoreButton({super.key, required this.height, required this.onTap});

  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: 'Post options',
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: LiLook.groupMoreBox / 2,
      child: SizedBox(
        width: LiLook.groupMoreBox,
        height: height,
        child: const Center(child: LiIcon(LiGlyph.more, size: LiLook.cornerGlyph)),
      ),
    ),
  );
}

/// [text] on one line of [width] as LinkedIn cuts a post header's headline (LI-OUT §5.2: "a word-cut plus ellipsis"):
/// whole words while they fit, then " …"; a single word too long for the line is cut where it must, with "…". Text
/// that fits is returned as it is.
String wordCut(String text, TextStyle style, double width, TextScaler scaler) {
  if (width <= 0 || text.isEmpty) return text;
  final key = (text, style, width, scaler);
  final cached = _cuts[key];
  if (cached != null) return cached;
  double widthOf(String s) {
    final painter = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final w = painter.width;
    painter.dispose();
    return w;
  }

  var out = text;
  if (widthOf(text) > width) {
    out = '';
    // Back from the end, a word at a time.
    for (var end = text.lastIndexOf(' '); end > 0; end = text.lastIndexOf(' ', end - 1)) {
      final head = text.substring(0, end).trimRight();
      if (head.isNotEmpty && widthOf('$head …') <= width) {
        out = '$head …';
        break;
      }
    }
    if (out.isEmpty) {
      // One long word: as many characters as fit.
      var low = 0;
      var high = text.length;
      while (low < high) {
        final mid = (low + high + 1) ~/ 2;
        if (widthOf('${text.substring(0, mid)}…') <= width) {
          low = mid;
        } else {
          high = mid - 1;
        }
      }
      out = '${text.substring(0, low)}…';
    }
  }
  if (_cuts.length > 200) _cuts.remove(_cuts.keys.first);
  return _cuts[key] = out;
}

final _cuts = <(String, TextStyle, double, TextScaler), String>{};
