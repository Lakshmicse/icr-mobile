import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import 'card_bits.dart';
import 'clamped_words.dart';
import 'group_bits.dart' show GroupLines, groupNotice;
import 'legacy_repost.dart';
import 'post_text.dart';

/// The runs a post's words are drawn from (HOME_TIMELINE.md §1.8): a timeline post's `postHtml` (its title is never
/// drawn: it is only its opening line); a discussion, question or announcement opens with its title (14 sp, 600) on
/// a line of its own, then its excerpt or, once read, its whole body; a repost with words draws only the reposter's
/// words (the original's title is in the box under them). Empty when there is nothing to say.
///
/// A repost an older app build wrote as words (legacy_repost.dart) draws them the same way: only the reposter's own
/// words, never its "Repost: …" title nor the quote's lines and link, whose original is boxed under them.
List<PostRun> postWordsOf(FeedPost post) {
  final words = rawWordsOf(post);
  if (legacyQuoteOf(post, words: words) case final legacy?) return postRunsFromPlain(legacy.rest);
  final title = post.title.trim();
  if (!post.hasTitle || post.repostOf != null || title.isEmpty) return words;
  return [
    PostRun(title, title: true),
    if (words.isNotEmpty) ...[const PostRun('\n'), ...words],
  ];
}

/// Whether [post]'s words on the card are only an excerpt (the API's list cuts them at 220 characters with "…"):
/// "… more" then reads the rest first ([TimelineController.loadWholeText]).
bool wordsAreExcerpt(FeedPost post) => !post.hasWholeText && post.body.trimRight().endsWith('…');

/// The words block of a card (spec §3.3): 4 dp above, 12 dp in from each side, 14 sp words on a 17.5 dp pitch cut at
/// three rows with "… more", then 8 dp when a picture follows or 4 dp when the action bar does ([bottom]).
///
/// A tap anywhere on the words opens them in place, as "more" does (owner, 1 Dec 2026, checked on LinkedIn Android:
/// it opens no page), and tells the timeline (`noteExpanded`); a discussion's or a `main` post's excerpt first reads
/// the whole words (`loadWholeText`). Links, mentions and hashtags keep their own taps. Opened, the words stay open
/// while the card is scrolled away and back (the scrollable's [PageStorage]); on the post page they are always open.
class PostBody extends StatefulWidget {
  const PostBody({
    super.key,
    required this.item,
    required this.post,
    required this.bottom,
    this.alwaysOpen = false,
    this.group = false,
  });

  /// The timeline item (its id keys the words and remembers that they were opened).
  final FeedPost item;

  /// The post whose words are drawn: the item, or a wordless repost's original.
  final FeedPost post;

  /// The space under the words; in the [group] look, from their last baseline to what follows.
  final double bottom;

  /// The post page: every word, no "more".
  final bool alwaysOpen;

  /// A group card's words (GROUPS.md §2.3.4; LI-OUT §5.3): 14 sp 400 #1A1A1A on LinkedIn's 18.29 dp pitch, "…" and
  /// "more" #666666, 12.2 dp in from each side, the first baseline 19.43 dp under the header and [bottom] dp from the
  /// last one to what follows; opening them tells the timeline nothing (a group's page sends no signals, decision 31)
  /// and a refusal is the group page's toast.
  final bool group;

  @override
  State<PostBody> createState() => _PostBodyState();
}

class _PostBodyState extends State<PostBody> {
  bool _open = false;
  bool _reading = false;

  String get _storageId => 'li-words-open:${widget.item.id}';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stored = PageStorage.maybeOf(context)?.readState(context, identifier: _storageId);
    if (stored == true) _open = true;
  }

  Future<void> _expand() async {
    if (_open || _reading || widget.alwaysOpen) return;
    final controller = context.read<TimelineController>();
    if (wordsAreExcerpt(widget.post)) {
      setState(() => _reading = true);
      final failed = await controller.loadWholeText(widget.item);
      if (!mounted) return;
      setState(() => _reading = false);
      if (failed != null) return widget.group ? groupNotice(context, failed) : showCardMessage(context, failed);
    }
    setState(() => _open = true);
    PageStorage.maybeOf(context)?.writeState(context, true, identifier: _storageId);
    if (!widget.group) controller.noteExpanded(widget.item);
  }

  @override
  Widget build(BuildContext context) {
    final runs = postWordsOf(widget.post);
    if (runs.isEmpty) return const SizedBox.shrink();
    final open = _open || widget.alwaysOpen;
    final id = widget.item.id;
    return Semantics(
      container: true,
      button: !open,
      onTapHint: open ? null : 'show more',
      child: GestureDetector(
        key: ValueKey('li-body:$id'),
        behavior: HitTestBehavior.opaque,
        onTap: open ? null : _expand,
        child: Padding(
          padding: widget.group
              ? EdgeInsets.fromLTRB(
                  LiLook.groupSide,
                  GroupLines.above(LiType.groupBody, LiLook.groupBodyFirstBaseline),
                  LiLook.groupSide,
                  GroupLines.below(LiType.groupBody, widget.bottom),
                )
              : EdgeInsets.fromLTRB(LiLook.side, LiLook.bodyTop, LiLook.side, widget.bottom),
          child: ClampedWords(
            runs: runs,
            style: widget.group ? LiWordsStyle.group : LiWordsStyle.card,
            expanded: open,
            incomplete: wordsAreExcerpt(widget.post),
            onLink: (link) => openPostLink(context, link),
            clampedKey: ValueKey('li-body-more:$id'),
          ),
        ),
      ),
    );
  }
}
