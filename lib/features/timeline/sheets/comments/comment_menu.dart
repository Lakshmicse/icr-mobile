import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../feed/feed_models.dart';
import '../../../forum/widgets/forum_sheets.dart' show confirm;
import '../../data/timeline_models.dart';
import '../../look/li_icons.dart';
import '../../timeline_controller.dart';
import '../../timeline_nav.dart';
import '../sheet_shells.dart';
import 'comments_session.dart';

/// What a comment's ⋮ offers (HOME_TIMELINE.md §1.10, `web_behaviour.md` §8.4), with the key a test finds each by.
enum CommentMenuItem {
  copyLink('comment-menu:copy-link'),
  edit('comment-menu:edit'),
  delete('comment-menu:delete'),
  message('comment-menu:message'),
  connect('comment-menu:connect'),
  report('comment-menu:report'),
  hide('comment-menu:hide'),
  block('comment-menu:block');

  const CommentMenuItem(this.key);

  final String key;
}

/// The rows of [reply]'s ⋮ under [item]'s post, for the reader of [controller], in the website's order (LinkedIn's
/// rows, row for row): Copy link to comment; Edit (the reader wrote it); Delete (the reader wrote it or moderates,
/// and on the LinkedIn pass the post's author too: a post's author may delete anyone's comment there); then on someone
/// else's comment `Message <name>`, Connect (only while nothing is open between the two: [relation]), Report comment,
/// I don’t want to see this (the LinkedIn pass), and ICR's `Block <name>` (App Store guideline 1.2).
///
/// What portal `main` (dev.icr.org.in) has no route or right for is never offered there: it would only answer the
/// reader with a refusal (HOME_TIMELINE.md §1.14).
List<CommentMenuItem> commentMenuItems(
  TimelineController controller,
  FeedPost item,
  FeedReply reply, {
  Relation? relation,
}) {
  final own = reply.author.id == controller.viewerId;
  return [
    CommentMenuItem.copyLink,
    if (own && reply.canEdit) CommentMenuItem.edit,
    // The post author's clause holds only on the LinkedIn pass (main's 403 "You can only delete your own replies.").
    if (controller.canDeleteReply(item, reply)) CommentMenuItem.delete,
    if (!own) CommentMenuItem.message,
    if (!own && relation != null && relation.canConnect) CommentMenuItem.connect,
    if (!own) CommentMenuItem.report,
    // `POST /forum/replies/:id/hide` is the LinkedIn pass's; main has no such route.
    if (!own && controller.capabilities.linkedinPass) CommentMenuItem.hide,
    if (!own) CommentMenuItem.block,
  ];
}

String _label(CommentMenuItem row, FeedReply reply) => switch (row) {
  CommentMenuItem.copyLink => 'Copy link to comment',
  CommentMenuItem.edit => 'Edit',
  CommentMenuItem.delete => 'Delete',
  CommentMenuItem.message => 'Message ${reply.author.name}',
  CommentMenuItem.connect => 'Connect',
  CommentMenuItem.report => 'Report comment',
  CommentMenuItem.hide => 'I don’t want to see this',
  CommentMenuItem.block => 'Block ${reply.author.name}',
};

LiGlyph _glyph(CommentMenuItem row) => switch (row) {
  CommentMenuItem.copyLink => LiGlyph.link,
  CommentMenuItem.edit => LiGlyph.edit,
  CommentMenuItem.delete => LiGlyph.trash,
  CommentMenuItem.message => LiGlyph.send,
  CommentMenuItem.connect => LiGlyph.personPlus,
  CommentMenuItem.report => LiGlyph.flag,
  CommentMenuItem.hide => LiGlyph.eyeOff,
  CommentMenuItem.block => LiGlyph.block,
};

/// A comment's ⋮ (HOME_TIMELINE.md §1.10): the post menu's Compose sheet with [commentMenuItems]. Connect waits for
/// the reader's relation to the writer, read when the menu opens (cached, batched on the LinkedIn pass); the row
/// appears once it is known. What the choice says lands in [context]'s messenger (the sheet's or the page's).
Future<void> showCommentMenu(
  BuildContext context, {
  required FeedPost item,
  required FeedReply reply,
  required CommentsSession session,
}) async {
  final controller = context.read<TimelineController>();
  final nav = context.read<TimelineNav>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final own = reply.author.id == controller.viewerId;
  final choice = await showLiSheet<CommentMenuItem>(
    context,
    shell: LiSheetShell.menu,
    builder: (_) => _CommentMenu(item: item, reply: reply, askRelation: !own),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case CommentMenuItem.copyLink:
      await nav.copyLink(context, postUrl(item.actionTarget, replyId: reply.id, medium: 'copy_link'));
      liToast(messenger, 'Link to this comment copied');
    case CommentMenuItem.edit:
      session.edit(reply);
    case CommentMenuItem.delete:
      final sure = await confirm(
        context,
        title: 'Delete comment?',
        body: 'Are you sure you want to permanently remove this comment?',
        action: 'Delete',
      );
      if (!sure) return;
      final error = await controller.deleteReply(item, reply);
      liToast(messenger, error ?? 'Comment deleted.');
    case CommentMenuItem.message:
      await nav.openMessages(context, userId: reply.author.id);
    case CommentMenuItem.connect:
      final error = await controller.connect(reply.author.id);
      liToast(messenger, error ?? 'Invitation sent to ${reply.author.name}.');
    case CommentMenuItem.report:
      final sent = await nav.report(context, item, reply: reply);
      if (sent) liToast(messenger, 'Thanks. A moderator will look at your report.');
    case CommentMenuItem.hide:
      final error = await session.hide(reply);
      if (error != null) liToast(messenger, error);
    case CommentMenuItem.block:
      await nav.confirmBlock(context, reply.author);
  }
}

class _CommentMenu extends StatefulWidget {
  const _CommentMenu({required this.item, required this.reply, required this.askRelation});

  final FeedPost item;
  final FeedReply reply;
  final bool askRelation;

  @override
  State<_CommentMenu> createState() => _CommentMenuState();
}

class _CommentMenuState extends State<_CommentMenu> {
  Relation? _relation;

  @override
  void initState() {
    super.initState();
    if (widget.askRelation) unawaited(_ask());
  }

  Future<void> _ask() async {
    final relation = await context.read<TimelineController>().loadRelation(widget.reply.author.id);
    if (mounted) setState(() => _relation = relation);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.read<TimelineController>();
    final rows = commentMenuItems(controller, widget.item, widget.reply, relation: _relation);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows)
          LiMenuRow(
            key: ValueKey(row.key),
            glyph: _glyph(row),
            label: _label(row, widget.reply),
            onTap: () => Navigator.of(context).pop(row),
          ),
      ],
    );
  }
}
