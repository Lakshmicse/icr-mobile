import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../forum/widgets/forum_sheets.dart' show showPollVotersSheet;
import '../data/timeline_models.dart' show groupedNumber;
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'card_bits.dart';

/// A post's poll as the website's `PollCard` runs it (web_behaviour.md §6.10), in LinkedIn's type: its question
/// (14 sp, 600; a discussion's poll asks its title, drawn above as the words), then
/// * before the reader votes: each option a full-width pill, 1 dp #0A66C2 with its words in 16 sp 600 blue, one tap a
///   vote (on a multiple-choice poll a tap adds or takes away that option, but never the last one);
/// * once they voted, on their own poll, or once it closed: a bar per option filling to its share, the reader's pick
///   tinted blue with a check, "NN%" at its end; while the results wait for the close, a line saying so;
/// * under it "N votes" (who voted, where the poll shows it), the time left or "Poll closed", and "Undo" while their
///   vote may still be taken back (the LinkedIn pass), joined by " • ".
/// Votes go through the timeline's controller; a refusal is its snackbar.
class PostPoll extends StatefulWidget {
  const PostPoll({super.key, required this.item, required this.post, required this.now});

  final FeedPost item;
  final FeedPost post;
  final DateTime now;

  @override
  State<PostPoll> createState() => _PostPollState();
}

class _PostPollState extends State<PostPoll> {
  final _votes = TapGestureRecognizer();
  final _undo = TapGestureRecognizer();
  bool _busy = false;

  @override
  void dispose() {
    _votes.dispose();
    _undo.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final failed = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    showCardMessage(context, failed);
  }

  void _pick(FeedPoll poll, String optionId) {
    final controller = context.read<TimelineController>();
    if (!poll.allowMultiple) {
      _run(() => controller.vote(widget.item, [optionId]));
      return;
    }
    final picks = {...poll.myOptionIds, ?poll.myOptionId};
    picks.contains(optionId) ? picks.remove(optionId) : picks.add(optionId);
    // As the website's PollCard: a press never takes away the last pick (a vote needs one option). Only "Undo" takes
    // a vote back, and only where the server has that route (the LinkedIn pass; portal main answers 404 to it).
    if (picks.isEmpty) return;
    _run(() => controller.vote(widget.item, picks.toList()));
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final poll = post.poll!;
    final controller = context.watch<TimelineController>();
    final id = widget.item.id;
    final own = controller.isOwn(post);
    final showResults = !poll.resultsHidden && (poll.voted || own || !poll.acceptsVotes);
    final question = post.hasTitle ? null : poll.question?.trim();
    // The controller's rule: only where the server has the route that takes a vote back (not portal main).
    final canUndo = controller.canUndoVote(widget.item);
    final left = poll.closed ? 'Poll closed' : pollTimeLeft(poll.closesAt, widget.now);
    final votes = poll.totalVotes == 1 ? '1 vote' : '${groupedNumber(poll.totalVotes)} votes';
    final votersOpen = showResults && !poll.anonymous && poll.totalVotes > 0;
    _votes.onTap = votersOpen
        ? () => showPollVotersSheet(
            context,
            poll: poll,
            load: () => controller.repository.forum.pollVoters(post.id),
            onOpenMember: (member) => context.read<TimelineNav>().openProfile(context, member),
          )
        : null;
    _undo.onTap = canUndo ? () => _run(() => controller.undoVote(widget.item)) : null;
    final percents = poll.percents;

    return Padding(
      key: ValueKey('li-poll:$id'),
      padding: const EdgeInsets.symmetric(horizontal: LiLook.side),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (question != null && question.isNotEmpty) ...[
            Text(question, style: LiType.bodyTitle, textHeightBehavior: liParagraph),
            const SizedBox(height: 10),
          ],
          for (final (i, option) in poll.options.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            showResults
                ? _ResultBar(
                    key: ValueKey('li-poll-option:$id:${option.id}'),
                    label: option.label,
                    percent: percents[i],
                    picked: poll.picked(option.id),
                    onTap: poll.allowMultiple && poll.acceptsVotes && !own ? () => _pick(poll, option.id) : null,
                  )
                : _OptionPill(
                    key: ValueKey('li-poll-option:$id:${option.id}'),
                    label: option.label,
                    picked: poll.picked(option.id),
                    onTap: _busy || !poll.acceptsVotes ? null : () => _pick(poll, option.id),
                  ),
          ],
          if (poll.resultsHidden && poll.voted) ...[
            const SizedBox(height: 8),
            Text(_withheld(poll), style: LiType.bodyMore, textHeightBehavior: liParagraph),
          ],
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: votes, recognizer: _votes),
                if (left != null) TextSpan(text: ' • $left'),
                if (poll.anonymous) const TextSpan(text: ' • Anonymous'),
                if (poll.allowMultiple && !poll.voted && poll.acceptsVotes)
                  const TextSpan(text: ' • Pick one or more options'),
                if (canUndo) ...[
                  const TextSpan(text: ' • '),
                  TextSpan(text: 'Undo', style: LiType.undo, recognizer: _undo, semanticsLabel: 'Undo your vote'),
                ],
              ],
            ),
            key: ValueKey('li-poll-foot:$id'),
            style: LiType.bodyMore,
            textHeightBehavior: liParagraph,
          ),
        ],
      ),
    );
  }

  /// The website's words while the results wait for the poll to close.
  static String _withheld(FeedPoll poll) {
    final closes = poll.closesAt;
    if (closes == null) return 'The results show once the poll closes.';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final local = closes.toLocal();
    return 'The results show when the poll closes on ${local.day} ${months[local.month - 1]} ${local.year}.';
  }
}

/// An option before the reader votes: a full-width pill, at least 40 dp tall, 1 dp #0A66C2, its words in 16 sp 600
/// blue, centred.
class _OptionPill extends StatelessWidget {
  const _OptionPill({super.key, required this.label, required this.picked, this.onTap});

  final String label;
  final bool picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: picked,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: picked ? const Color(0x140A66C2) : LiLook.white,
        shape: const StadiumBorder(
          side: BorderSide(color: LiLook.blue, width: LiLook.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Center(
                child: Text(label, style: LiType.repostOutlined, textAlign: TextAlign.center),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An option's result: a bar at least 40 dp tall filling to its share (the reader's pick blue at 20 % with a check,
/// the rest #E8E8E8), its words at the start and "NN%" at the end.
class _ResultBar extends StatelessWidget {
  const _ResultBar({super.key, required this.label, required this.percent, required this.picked, this.onTap});

  final String label;
  final int percent;
  final bool picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final words = picked ? LiType.bodyTitle : LiType.body;
    return Semantics(
      container: true,
      label: '$label, $percent%',
      selected: picked,
      button: onTap != null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: (percent / 100).clamp(0.0, 1.0),
                      heightFactor: 1,
                      child: ColoredBox(color: picked ? const Color(0x330A66C2) : LiLook.divider),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      if (picked) ...[
                        const LiIcon(LiGlyph.check, size: 16, color: LiLook.blue),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(label, style: words, textHeightBehavior: liParagraph),
                      ),
                      const SizedBox(width: 8),
                      Text('$percent%', style: LiType.bodyTitle),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
