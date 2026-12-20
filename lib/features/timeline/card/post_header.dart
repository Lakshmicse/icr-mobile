import 'dart:math' as math;

import 'package:flutter/gestures.dart';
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

/// The post's head as LinkedIn's Android draws a person's post (spec §3.1): the 48 dp photo 12 dp from the card's
/// top and left, then the name (16 sp, 600) with " • 1st | 2nd | 3rd+" beside it, the headline (12 sp, one line), and
/// the time row ("3d • " and the audience's glyph, ` • in <group>` for a group's post); the ⋮ and the X at the top
/// right when no line above the post holds them. The whole row opens the author's profile (LinkedIn's one tap
/// target), the group's name its page. No Follow button (HOME_TIMELINE.md §1.8: it is in the ⋮ menu).
///
/// The rows are placed where Android places them (49 px and 86 px below the photo's top, [CardLook]); Flutter's own
/// line boxes are a fraction of a dp taller and are not clipped to LinkedIn's.
class PostHeader extends StatelessWidget {
  const PostHeader({
    super.key,
    required this.item,
    required this.post,
    required this.now,
    this.more,
    this.hide,
    this.showPlace = true,
  });

  /// The timeline item (its id keys the header).
  final FeedPost item;

  /// The post drawn: the item, or a wordless repost's original.
  final FeedPost post;

  /// The clock the age is read against.
  final DateTime now;

  /// The ⋮ and the X, when the header holds them.
  final Widget? more;
  final Widget? hide;

  /// The time row's ` • in <group>` ([TimeRow.showPlace]).
  final bool showPlace;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final author = post.author;
    final degree = controller.degreeLabelOf(author.id);
    final headline = author.headline?.trim() ?? '';
    // LinkedIn's rows at the default text size, grown with a larger one.
    final grow = CardLook.textGrowth(context);
    final headlineTop = CardLook.headlineTop * grow;
    final timeTop = headline.isEmpty ? headlineTop : CardLook.timeTop * grow;
    final timeRow = CardLook.timeRow * grow;
    final column = timeTop + timeRow;
    final height = CardLook.inset + math.max(column, LiLook.avatar) + CardLook.headerBottom;
    final corners = more != null || hide != null;
    void openProfile() => context.read<TimelineNav>().openProfile(context, author.id);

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
              left: CardLook.inset,
              top: CardLook.inset,
              child: Semantics(
                container: true,
                button: true,
                label: 'View ${author.name}’s profile',
                excludeSemantics: true,
                child: FeedAvatar(photo: author.photo, initials: author.initials, size: LiLook.avatar),
              ),
            ),
            Positioned(
              left: CardLook.textLeft,
              right: corners ? CardLook.textRightGap : CardLook.inset,
              top: CardLook.inset,
              child: _NameRow(name: author.name, degree: degree),
            ),
            if (headline.isNotEmpty)
              Positioned(
                left: CardLook.textLeft,
                right: corners ? CardLook.textRightGap : CardLook.inset,
                top: CardLook.inset + headlineTop,
                child: Text(headline, style: LiType.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            Positioned(
              left: CardLook.textLeft,
              right: corners ? CardLook.textRightGap : CardLook.inset,
              top: CardLook.inset + timeTop,
              height: timeRow,
              child: TimeRow(post: post, now: now, showPlace: showPlace),
            ),
            if (more != null)
              Positioned(right: CardLook.moreRight, top: CardLook.inset - CardLook.moreRaise, child: more!),
            if (hide != null)
              Positioned(right: CardLook.hideRight, top: CardLook.inset - CardLook.hideRaise, child: hide!),
          ],
        ),
      ),
    );
  }
}

/// The name, ellipsised, and the degree centred on its row: " • 3rd+" in 12 sp #666666, its baseline 1.66 dp above
/// the name's (spec §3.1).
class _NameRow extends StatelessWidget {
  const _NameRow({required this.name, required this.degree});

  final String name;
  final String? degree;

  @override
  Widget build(BuildContext context) {
    final degree = this.degree;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: Text(name, style: LiType.authorName, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        if (degree != null)
          Transform.translate(
            offset: const Offset(0, -CardLook.degreeLift),
            child: Text('\u00A0• $degree', style: LiType.degree, maxLines: 1, semanticsLabel: ' • $degree'),
          ),
      ],
    );
  }
}

/// The time row (spec §3.1): "20h • " in 12 sp #666666 sitting at the bottom of its 16 dp row (baseline 13 dp down),
/// then the audience's 16 dp glyph in #404040 centred in the row: a globe for anyone, two people for connections
/// only, one person for followers. A post written to a group, chapter or council adds ` • in <group>`, which opens
/// its page; the reader's own post waiting for a moderator or for its group's managers says so after it.
class TimeRow extends StatefulWidget {
  const TimeRow({super.key, required this.post, required this.now, this.showPlace = true});

  final FeedPost post;
  final DateTime now;

  /// Says ` • in <group>`: false only on the post page, under the group row that names the group already
  /// (GROUPS.md §2.5).
  final bool showPlace;

  /// What a screen reader hears for the audience (LinkedIn's "Visibility: Global").
  static String visibility(PostAudience? audience) => switch (audience) {
    PostAudience.anyone => 'Visibility: Global',
    PostAudience.connections => 'Visibility: Connections only',
    PostAudience.followers => 'Visibility: Followers',
    null => '',
  };

  @override
  State<TimeRow> createState() => _TimeRowState();
}

class _TimeRowState extends State<TimeRow> {
  final _group = TapGestureRecognizer();

  @override
  void dispose() {
    _group.dispose();
    super.dispose();
  }

  Widget _words(InlineSpan text) => Baseline(
    baseline: CardLook.timeBaseline * CardLook.textGrowth(context),
    baselineType: TextBaseline.alphabetic,
    child: Text.rich(text, style: LiType.time, maxLines: 1, overflow: TextOverflow.ellipsis),
  );

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final age = postAge(post.createdAt, widget.now);
    final glyph = switch (post.audience) {
      PostAudience.anyone => LiGlyph.globe,
      PostAudience.connections => LiGlyph.connections,
      PostAudience.followers => LiGlyph.followers,
      null => null,
    };
    final group = widget.showPlace ? post.group : null;
    _group.onTap = group == null ? null : () => context.read<TimelineNav>().openPath(context, group.sitePath);
    final notes = [if (post.pending) 'Awaiting review', if (post.heldForGroup) 'Waiting for the group’s managers'];
    final label = [
      glyph == null ? age : '$age • ${TimeRow.visibility(post.audience)}',
      if (group != null) 'in ${group.name}',
      ...notes,
    ].join(' • ');
    final tail = [
      if (group != null) ...[const TextSpan(text: ' • in '), TextSpan(text: group.name, recognizer: _group)],
      for (final note in notes) TextSpan(text: ' • $note'),
    ];
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        excluding: group == null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _words(TextSpan(text: glyph == null ? age : '$age • ')),
            if (glyph != null) LiIcon(glyph, size: LiLook.audienceGlyph),
            if (tail.isNotEmpty)
              Flexible(
                key: ValueKey('li-group:${post.id}'),
                child: _words(TextSpan(children: tail)),
              ),
          ],
        ),
      ),
    );
  }
}
