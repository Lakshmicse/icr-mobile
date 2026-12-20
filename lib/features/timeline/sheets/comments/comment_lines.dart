import '../../../feed/feed_models.dart';
import '../../data/timeline_models.dart' show ReplySort;
import 'thread_line.dart';

/// One line of a post's comments as the sheet and the post page draw them, top to bottom.
sealed class CommentLine {
  const CommentLine({required this.role});

  /// Its piece of its comment's thread line.
  final ThreadRole role;

  /// The comment it stands for (the notice stands for its comment's hidden answers).
  FeedReply get reply;
}

/// A comment or an answer.
final class CommentRowLine extends CommentLine {
  const CommentRowLine(this.reply, {required super.role, this.indent = false, this.lead, this.replies = 0});

  @override
  final FeedReply reply;

  /// An answer, 40 dp in.
  final bool indent;

  /// The person an answer is to, named before its words (none when its words already open on them).
  final FeedAuthor? lead;

  /// How many answers hang under it.
  final int replies;
}

/// "Some replies may not be displayed in the Most relevant view…", after the answers of [reply] that it shows.
final class CommentNoticeLine extends CommentLine {
  const CommentNoticeLine(this.reply, {super.role = ThreadRole.last});

  @override
  final FeedReply reply;
}

/// A comment the reader hid for themselves ("You won’t see this comment again." with Undo), with the answers under it.
final class CommentHiddenLine extends CommentLine {
  const CommentHiddenLine(this.reply, {super.role = ThreadRole.none, this.indent = false});

  @override
  final FeedReply reply;
  final bool indent;
}

/// The lines for [comments] (top-level comments, each with its answers nested) in [sort]:
///
/// * every comment, then its answers one step in (LinkedIn draws one level however deep the forum nests them), each
///   answer named after the person it answers unless its words already open on them, as LinkedIn's do;
/// * in **Most relevant**, LinkedIn shows a comment's most relevant answers only and says so under them
///   (comments-open.png: a comment with one answer shows none, then the notice). ICR's rule for "relevant": an answer
///   from the post's author ([postAuthorId]), from the reader ([viewerId], so what they wrote is never missing), or
///   one someone reacted to; the rest wait behind [CommentNoticeLine], whose tap turns the order to Most recent. In
///   **Most recent** every answer shows and there is no notice;
/// * a comment the reader hid becomes [CommentHiddenLine], and its answers go with it;
/// * the thread line runs from a comment to its last line ([ThreadRole]).
List<CommentLine> commentLines(
  List<FeedReply> comments, {
  required ReplySort sort,
  String? postAuthorId,
  String? viewerId,
}) {
  final out = <CommentLine>[];
  for (final top in comments) {
    if (top.hiddenByMe) {
      out.add(CommentHiddenLine(top));
      continue;
    }
    final under = <CommentLine Function(ThreadRole)>[];
    var held = false;
    void walk(FeedReply parent) {
      for (final child in parent.children) {
        if (child.hiddenByMe) {
          under.add((role) => CommentHiddenLine(child, role: role, indent: true));
          continue;
        }
        final shown =
            sort == ReplySort.recent ||
            (postAuthorId != null && child.author.id == postAuthorId) ||
            (viewerId != null && child.author.id == viewerId) ||
            child.likes > 0;
        if (shown) {
          final lead = _namesParent(child, parent.author) ? null : parent.author;
          final count = child.descendants.length;
          under.add((role) => CommentRowLine(child, role: role, indent: true, lead: lead, replies: count));
        } else {
          held = true;
        }
        walk(child);
      }
    }

    walk(top);
    if (held) under.add((role) => CommentNoticeLine(top, role: role));
    out.add(
      CommentRowLine(top, role: under.isEmpty ? ThreadRole.none : ThreadRole.parent, replies: top.descendants.length),
    );
    for (var i = 0; i < under.length; i++) {
      out.add(under[i](i == under.length - 1 ? ThreadRole.last : ThreadRole.middle));
    }
  }
  return out;
}

/// Whether an answer's words already open on [parent]'s name (with or without "@"), so no name is put before them.
bool _namesParent(FeedReply child, FeedAuthor parent) {
  final name = parent.name.trim().toLowerCase();
  if (name.isEmpty) return true;
  final opens = child.body.trimLeft().toLowerCase();
  return opens.startsWith(name) || opens.startsWith('@$name');
}
