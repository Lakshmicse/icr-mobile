import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/util/link_spans.dart' show splitLinks;
import '../../../feed/feed_models.dart';
import '../../../forum/mentions/mention_text.dart' show mentionSpans;
import '../../look/li_look.dart';
import '../sheet_look.dart';

/// A stretch of a comment's words: plain, a tagged member (opens their profile), or a web address.
@immutable
class CommentRun {
  const CommentRun(this.text, {this.memberId, this.link});

  final String text;
  final String? memberId;
  final Uri? link;

  bool get plain => memberId == null && link == null;

  @override
  bool operator ==(Object other) =>
      other is CommentRun && other.text == text && other.memberId == memberId && other.link == link;

  @override
  int get hashCode => Object.hash(text, memberId, link);

  @override
  String toString() => 'CommentRun($text${memberId == null ? '' : ' @$memberId'}${link == null ? '' : ' $link'})';
}

/// [text] cut into its runs: the members tagged in it ([mentions], placed as `mentionSpans` places them), and every
/// web address in the stretches between them (`splitLinks`), in order.
List<CommentRun> commentRuns(String text, List<Mention> mentions) {
  final runs = <CommentRun>[];
  void plain(String part) {
    for (final piece in splitLinks(part)) {
      if (piece.text.isEmpty) continue;
      runs.add(CommentRun(piece.text, link: piece.link));
    }
  }

  var at = 0;
  for (final m in mentionSpans(text, mentions)) {
    if (m.start > at) plain(text.substring(at, m.start));
    runs.add(CommentRun(text.substring(m.start, m.end), memberId: m.mention.id));
    at = m.end;
  }
  if (at < text.length) plain(text.substring(at));
  return runs;
}

/// What a clamped comment ends with: "…", a no-break space and "more" (the post's "… more", spec §3.3).
const commentMoreTail = '… more';

/// The words of a comment (spec §5.4): 14 sp 400 #1A1A1A on LinkedIn's 17.5 dp pitch; a tagged member and a web
/// address in 14 sp 700 #0A66C2, each opening its own; [lead], the person an answer is to, first in the same blue
/// (LinkedIn writes "Gaurav Sharma Agreed…", the name and a no-break space). Past [SheetLook.commentLines] lines the
/// words stop at a whole word with "… more" ("more" in #666666), and a tap anywhere on them opens the rest in place
/// ([onExpand]), as a post's words do (HOME_TIMELINE.md §1.11).
class CommentWords extends StatefulWidget {
  const CommentWords({
    super.key,
    required this.text,
    required this.mentions,
    required this.expanded,
    required this.onExpand,
    required this.onOpenMember,
    required this.onOpenLink,
    this.lead,
  });

  final String text;
  final List<Mention> mentions;

  /// The words are open in full.
  final bool expanded;
  final VoidCallback onExpand;
  final ValueChanged<String> onOpenMember;
  final ValueChanged<Uri> onOpenLink;

  /// The person this answer is to.
  final FeedAuthor? lead;

  @override
  State<CommentWords> createState() => _CommentWordsState();
}

class _CommentWordsState extends State<CommentWords> {
  final _taps = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  void _clear() {
    for (final tap in _taps) {
      tap.dispose();
    }
    _taps.clear();
  }

  TapGestureRecognizer _tap(VoidCallback onTap) {
    final tap = TapGestureRecognizer()..onTap = onTap;
    _taps.add(tap);
    return tap;
  }

  /// The words' spans, cut after [limit] characters of the runs (all of them when null), with [tail] after.
  List<InlineSpan> _spans(List<CommentRun> runs, {int? limit, List<InlineSpan> tail = const []}) {
    final spans = <InlineSpan>[];
    final lead = widget.lead;
    if (lead != null) {
      spans.add(
        TextSpan(text: '${lead.name} ', style: LiType.bodyLink, recognizer: _tap(() => widget.onOpenMember(lead.id))),
      );
    }
    var left = limit;
    for (final run in runs) {
      if (left != null && left <= 0) break;
      final text = left == null || run.text.length <= left ? run.text : run.text.substring(0, left);
      if (left != null) left -= text.length;
      final member = run.memberId;
      final link = run.link;
      spans.add(
        TextSpan(
          text: text,
          style: run.plain ? null : LiType.bodyLink,
          recognizer: member != null
              ? _tap(() => widget.onOpenMember(member))
              : link != null
              ? _tap(() => widget.onOpenLink(link))
              : null,
        ),
      );
    }
    return [...spans, ...tail];
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final runs = commentRuns(widget.text, widget.mentions);
    final whole = TextSpan(style: LiType.commentBody, children: _spans(runs));
    if (widget.expanded) return _text(whole);
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: whole,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          textHeightBehavior: liParagraph,
          maxLines: SheetLook.commentLines,
        )..layout(maxWidth: box.maxWidth);
        final over = painter.didExceedMaxLines;
        painter.dispose();
        if (!over) return _text(whole);
        // The longest whole-word opening that fits the lines with "… more" after it.
        final cut = _cut(context, runs, box.maxWidth);
        _clear();
        final tail = [const TextSpan(text: '…'), TextSpan(text: ' more', style: LiType.bodyMore)];
        return GestureDetector(
          key: const ValueKey('comment-words-more'),
          behavior: HitTestBehavior.opaque,
          onTap: widget.onExpand,
          child: _text(
            TextSpan(
              style: LiType.commentBody,
              children: _spans(runs, limit: cut, tail: tail),
            ),
          ),
        );
      },
    );
  }

  /// How many characters of [runs] fit [SheetLook.commentLines] lines of [width] with "… more" after them, cut back
  /// to the end of a word (a binary search on the length, then the word).
  int _cut(BuildContext context, List<CommentRun> runs, double width) {
    final total = runs.fold<int>(0, (n, r) => n + r.text.length);
    bool fits(int n) {
      final painter = TextPainter(
        text: TextSpan(
          style: LiType.commentBody,
          children: [
            ..._spans(runs, limit: n),
            const TextSpan(text: commentMoreTail),
          ],
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        textHeightBehavior: liParagraph,
        maxLines: SheetLook.commentLines,
      )..layout(maxWidth: width);
      final ok = !painter.didExceedMaxLines;
      painter.dispose();
      return ok;
    }

    var low = 0, high = total;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (fits(mid)) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    final plain = runs.map((r) => r.text).join();
    final space = plain.substring(0, low).lastIndexOf(RegExp(r'\s'));
    final word = space > 0 && low < plain.length ? space : low;
    return plain.substring(0, word).trimRight().length;
  }

  Widget _text(TextSpan span) => Text.rich(span, textHeightBehavior: liParagraph);
}
