import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../data/timeline_models.dart';
import '../look/li_look.dart';
import '../timeline_nav.dart';
import 'card_look.dart';

/// The words of the line above a post, as the website words the reason it was ranked (`TimelineCard.tsx`
/// `ContextLine`, HOME_TIMELINE.md §1.8): the person they name first ("Priya Nambiar likes this"), or the words
/// around them ("Followed by Priya Nambiar", "Because you follow #hvac"), or "Suggested".
({String? lead, String? named, String rest}) contextWords(ContextLine line) {
  final name = line.person?.name;
  switch (line.kind) {
    case ContextLineKind.reacted:
      return (lead: null, named: name, rest: ' ${reactedVerb(line.reaction ?? ReactionKind.like)}');
    case ContextLineKind.commented:
      return (lead: null, named: name, rest: ' commented on this');
    case ContextLineKind.followedBy:
      return (lead: 'Followed by ', named: name, rest: '');
    case ContextLineKind.hashtag:
      return (lead: 'Because you follow ', named: '#${line.topic}', rest: '');
    case ContextLineKind.suggested:
      return (lead: null, named: null, rest: 'Suggested');
    case ContextLineKind.reposted:
      return (lead: null, named: name, rest: ' reposted this');
  }
}

/// What "`<name>` …" says a person did with their reaction (the website's `TimelineCard.line.*`).
String reactedVerb(ReactionKind kind) => switch (kind) {
  ReactionKind.like => 'likes this',
  ReactionKind.celebrate => 'celebrates this',
  ReactionKind.support => 'supports this',
  ReactionKind.love => 'loves this',
  ReactionKind.insightful => 'finds this insightful',
  ReactionKind.funny => 'finds this funny',
};

/// The slim line LinkedIn draws above some posts, with the post's ⋮ and X at its end (HOME_TIMELINE.md §1.8, not
/// captured on Android, so ICR's call): a 40 dp row, 12 dp in, the named person's 24 dp photo and 8 dp, the words in
/// 12 sp (the name 600 #1A1A1A, the rest 400 #666666) on one line; a 1 dp #E8E8E8 rule inset 12 dp under it. The
/// person's photo and name open their profile; "#topic" opens the posts with that tag.
class PostContextLine extends StatefulWidget {
  const PostContextLine({super.key, required this.line, required this.itemId, this.more, this.hide});

  final ContextLine line;

  /// The timeline item's id, for the line's key.
  final String itemId;

  /// The ⋮ and the X, drawn at the row's end where the header would hold them (spec §3.1's boxes).
  final Widget? more;
  final Widget? hide;

  @override
  State<PostContextLine> createState() => _PostContextLineState();
}

class _PostContextLineState extends State<PostContextLine> {
  final _tap = TapGestureRecognizer();

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  void _open() {
    final nav = context.read<TimelineNav>();
    final line = widget.line;
    final person = line.person;
    if (line.kind == ContextLineKind.hashtag) {
      final topic = line.topic;
      if (topic != null) nav.openPath(context, '/community?tag=${Uri.encodeQueryComponent(topic.toLowerCase())}');
    } else if (person != null) {
      nav.openProfile(context, person.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.line;
    final person = line.kind == ContextLineKind.hashtag ? null : line.person;
    final words = contextWords(line);
    _tap.onTap = _open;
    final named = words.named;
    final sentence = Text.rich(
      TextSpan(
        children: [
          if (words.lead != null) TextSpan(text: words.lead, style: LiType.contextText),
          if (named != null) TextSpan(text: named, style: LiType.contextName, recognizer: _tap),
          if (words.rest.isNotEmpty) TextSpan(text: words.rest, style: LiType.contextText),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    return Column(
      key: ValueKey('li-context:${widget.itemId}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: CardLook.contextRow,
          child: Row(
            children: [
              const SizedBox(width: CardLook.inset),
              if (person != null) ...[
                Semantics(
                  container: true,
                  button: true,
                  label: 'View ${person.name}’s profile',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: _open,
                    child: FeedAvatar(photo: person.photo, initials: person.initials, size: CardLook.contextPhoto),
                  ),
                ),
                const SizedBox(width: CardLook.contextGap),
              ],
              Expanded(child: sentence),
              if (widget.more == null && widget.hide == null)
                const SizedBox(width: CardLook.inset)
              else
                // The header's boxes, where the header would draw them: the words stop 8.7 dp before the ⋮.
                SizedBox(
                  width: CardLook.textRightGap,
                  height: LiLook.cornerButton,
                  child: Stack(
                    children: [
                      if (widget.more != null) Positioned(right: CardLook.moreRight, top: 0, child: widget.more!),
                      if (widget.hide != null) Positioned(right: CardLook.hideRight, top: 0, child: widget.hide!),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Container(
          height: LiLook.hairline,
          margin: const EdgeInsets.symmetric(horizontal: LiLook.dividerInset),
          color: LiLook.divider,
        ),
      ],
    );
  }
}
