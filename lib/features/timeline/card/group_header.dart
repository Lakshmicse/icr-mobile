import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../data/timeline_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'card_look.dart';
import 'group_bits.dart';
import 'group_card_context.dart';

/// A post's head on a group's card (GROUPS.md §2.3.3; LI-OUT §5.2, LI-MEM §10.3): 72 dp, or 64 dp under the "Pinned
/// by admin" row ([pinned]). The 48 dp photo 12.2 dp from the left and from the card's top (8 dp under the pinned
/// row), T its top; at x 68.2 the name in 16 sp 700 #404040 with " • 2nd" in 12 sp 400 #666666 on the same baseline
/// (T + 14.86), the headline in 12 sp 400 #666666 cut at a word with " …" (T + 31.62), and the third line (T + 48.0,
/// [GroupThirdLine]; on T + 31.62 for an author with no headline). At the right "+ Follow" while the reader does not
/// follow the author, and the ⋮ ([more]) unless the pinned row holds it. No X. The photo and the name open the
/// author's profile.
class GroupPostHeader extends StatelessWidget {
  const GroupPostHeader({
    super.key,
    required this.item,
    required this.post,
    required this.now,
    required this.group,
    this.pinned = false,
    this.more,
  });

  /// The timeline item (its id keys the header's parts).
  final FeedPost item;

  /// The post drawn: the item, or a wordless repost's original.
  final FeedPost post;
  final DateTime now;
  final GroupCardContext group;

  /// Under the "Pinned by admin" row: 64 dp, the photo 8 dp down, "+ Follow" at the right edge, no ⋮.
  final bool pinned;

  /// The ⋮, when the header holds it.
  final Widget? more;

  /// The photo's top below the header's: 12.2 dp (32 px), 8 dp under the pinned row.
  static const photoTop = 32 * LiLook.refPx;
  static const photoTopPinned = 8.0;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final author = post.author;
    final own = controller.isOwn(post);
    final degree = controller.degreeLabelOf(author.id);
    final headline = author.headline?.trim() ?? '';
    final grow = CardLook.textGrowth(context);
    final t = pinned ? photoTopPinned : photoTop;
    final nominal = pinned ? LiLook.groupPostHeaderPinned : LiLook.groupPostHeader;
    // Under the third line's baseline the header ends 11.8 dp down (8 dp under the pinned row: g09-feed-1 puts the
    // pinned post's words 19.43 dp under a 64 dp header as on any other); a larger text setting grows it.
    final foot = nominal - t - LiLook.groupThirdBaseline;
    final height = math.max(nominal, t + LiLook.groupThirdBaseline * grow + foot);
    final follow = post.showFollow && !own;
    final more = pinned ? null : this.more;
    // "+ Follow" sits beside the ⋮ (its box's right edge on the ⋮ box's left), at the right edge under the pinned
    // row; the text column stops 8 dp before whichever stands first (the ⋮ box when there is no "+ Follow").
    final followRight = more == null ? 0.0 : LiLook.groupMoreBox;
    final textRight = follow
        ? followRight + LiLook.groupFollowBoxWidth + LiLook.groupNameGap
        : (more == null ? LiLook.groupSide : LiLook.groupMoreBox + LiLook.groupNameGap);
    void openProfile() => context.read<TimelineNav>().openProfile(context, author.id);

    Widget line(double baseline, Widget child) => Positioned(
      left: LiLook.groupPostTextLeft,
      right: textRight,
      top: t,
      child: Baseline(baseline: baseline * grow, baselineType: TextBaseline.alphabetic, child: child),
    );

    return GestureDetector(
      key: ValueKey('li-author:${item.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: openProfile,
      child: SizedBox(
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: LiLook.groupSide,
              top: t,
              child: Semantics(
                container: true,
                button: true,
                label: 'View ${author.name}’s profile',
                excludeSemantics: true,
                child: FeedAvatar(photo: author.photo, initials: author.initials, size: LiLook.avatar),
              ),
            ),
            line(
              LiLook.groupNameBaseline,
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(author.name, style: LiType.groupAuthor, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  if (degree != null)
                    Text('\u00A0• $degree', style: LiType.degree, maxLines: 1, semanticsLabel: ' • $degree'),
                ],
              ),
            ),
            if (headline.isNotEmpty)
              line(
                LiLook.groupHeadlineBaseline,
                LayoutBuilder(
                  builder: (context, box) => Text(
                    wordCut(headline, LiType.headline, box.maxWidth, MediaQuery.textScalerOf(context)),
                    style: LiType.headline,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    semanticsLabel: headline,
                  ),
                ),
              ),
            Positioned(
              left: LiLook.groupPostTextLeft,
              right: textRight,
              top: t,
              child: GroupThirdLine(
                item: item,
                post: post,
                now: now,
                group: group,
                // An author with no headline has the third line in the headline's place, as Home's card moves its
                // time row up; the head keeps its height, as Home's keeps the photo's.
                baseline: headline.isEmpty ? LiLook.groupHeadlineBaseline : LiLook.groupThirdBaseline,
              ),
            ),
            if (follow)
              Positioned(
                right: followRight,
                top: 0,
                child: GroupFollowButton(
                  key: ValueKey('li-follow:${item.id}'),
                  name: author.name,
                  height: pinned ? GroupCardLook.followHeightPinned : LiLook.groupFollowBoxHeight,
                  onTap: () async {
                    final place = groupNoticePlace(context);
                    final failed = await controller.follow(item);
                    if (place != null && place.mounted) groupNotice(place, failed);
                  },
                ),
              ),
            if (more != null) Positioned(right: 0, top: LiLook.groupMoreBoxTop, child: more),
          ],
        ),
      ),
    );
  }
}

/// The third line of a group post's head (GROUPS.md §2.3.3; LI-OUT §5.2), its baseline [baseline] dp under the
/// photo's top, in 12 sp 400 #666666: for a post by one of the group's owners or managers a filled #56687A star and
/// "Admin" in 12 sp 700 #56687A, then " • " — once (LinkedIn repeats the word; ICR draws it once); the age ("3d",
/// "2w"); " • " and the audience glyph at LinkedIn's 9.1 dp of ink, #666666: a globe in a public group, a padlock in
/// a private one; then " • Awaiting review" or " • Waiting for the group’s managers" on the reader's own waiting post.
/// No " • in `<group>`" (it is the group's own list). A screen reader hears "Admin • 2 days ago • Visible to anyone on
/// or off ICR".
class GroupThirdLine extends StatelessWidget {
  const GroupThirdLine({
    super.key,
    required this.item,
    required this.post,
    required this.now,
    required this.group,
    required this.baseline,
  });

  final FeedPost item;
  final FeedPost post;
  final DateTime now;
  final GroupCardContext group;

  /// The line's baseline under the widget's top (T + 48.0 on a post's head, T + 31.62 when its author has no headline).
  final double baseline;

  /// The star's 16 dp box: its middle 4.95 dp above the baseline (m12-member-feed-4: the star's ink 14.5 dp tall,
  /// from 11.8 dp above the baseline to 2.3 dp below), then 3 dp to "Admin" (a space's width at 12 sp).
  static const starSize = 16.0;
  static const starAboveBaseline = 4.95;
  static const starGap = 3.0;

  /// The audience glyph's middle sits 3.6 dp above the baseline (its 9.1 dp of ink from 8.0 dp above to 0.8 dp below).
  static const glyphAboveBaseline = 3.6;

  /// [LiGlyph.globe] spans 13.7 of its 16 dp; drawn at this size its ink is LinkedIn's 9.1 dp (24 px), and its ring
  /// is drawn in proportion ([globeStroke], 1 dp): LinkedIn's small globe on `m12-member-feed-4` has a ring of about
  /// 3 px, where the 1.5 dp line every larger glyph keeps would draw 4.
  static const globeSize = 16 * LiLook.groupAudienceGlyph / 13.7;
  static const globeStroke = 1.5 * globeSize / 16;

  /// [LiGlyph.lock] is fitted to LinkedIn's 9.1 dp of ink at 11 dp.
  static const lockSize = 11.0;

  /// "2 days ago", "1 year ago": the age as a screen reader hears it (LinkedIn's "2 years ago").
  static String ageWords(DateTime at, DateTime now) {
    String of(int n, String unit) => '$n $unit${n == 1 ? '' : 's'} ago';
    final minutes = now.difference(at).inMinutes;
    if (minutes < 1) return 'just now';
    if (minutes < 60) return of(minutes, 'minute');
    final hours = minutes ~/ 60;
    if (hours < 24) return of(hours, 'hour');
    final days = hours ~/ 24;
    if (days < 7) return of(days, 'day');
    if (days < 30) return of(days ~/ 7, 'week');
    if (days < 365) return of(math.max(1, days ~/ 30), 'month');
    return of(days ~/ 365, 'year');
  }

  @override
  Widget build(BuildContext context) {
    final grow = CardLook.textGrowth(context);
    final line = baseline * grow;
    final admin = group.isAdminAuthor(post.author.id);
    final age = postAge(post.createdAt, now);
    final notes = [if (post.pending) 'Awaiting review', if (post.heldForGroup) 'Waiting for the group’s managers'];
    final visibility = group.privateGroup ? 'Visible to group members only' : 'Visible to anyone on or off ICR';
    final label = [if (admin) 'Admin', ageWords(post.createdAt, now), visibility, ...notes].join(' • ');
    final glyphSize = group.privateGroup ? lockSize : globeSize;

    Widget words(String text, TextStyle style) => Baseline(
      baseline: line,
      baselineType: TextBaseline.alphabetic,
      child: Text(text, style: style, maxLines: 1, softWrap: false),
    );

    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (admin) ...[
            Padding(
              key: ValueKey('li-admin:${item.id}'),
              padding: EdgeInsets.only(top: math.max(0, line - starAboveBaseline - starSize / 2)),
              child: const LiIcon(LiGlyph.starFilled, size: starSize, color: LiLook.slate),
            ),
            const SizedBox(width: starGap),
            words('Admin', LiType.adminBadge),
            words(' • ', LiType.time),
          ],
          words('$age • ', LiType.time),
          Padding(
            padding: EdgeInsets.only(top: math.max(0, line - glyphAboveBaseline - glyphSize / 2)),
            child: group.privateGroup
                ? const LiIcon(LiGlyph.lock, size: lockSize, color: LiLook.secondary)
                : const LiIcon(LiGlyph.globe, size: globeSize, color: LiLook.secondary, stroke: globeStroke),
          ),
          if (notes.isNotEmpty)
            Flexible(
              child: Baseline(
                baseline: line,
                baselineType: TextBaseline.alphabetic,
                child: Text(
                  [for (final note in notes) ' • $note'].join(),
                  style: LiType.time,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
