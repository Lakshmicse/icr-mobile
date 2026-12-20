import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/post_photo_viewer.dart' show PostPhotoViewer;
import '../../forum/widgets/forum_sheets.dart' show confirm;
import '../card/group_bits.dart' show groupNotice, groupNoticePlace;
import '../card/group_card_context.dart';
import '../composer/post_composer.dart';
import '../data/timeline_models.dart';
import '../look/li_group_kit.dart' show GroupMenuRow, showGroupSheet;
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../post/post_page_scope.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'sheet_look.dart';
import 'sheet_shells.dart';

/// What the post's ⋮ sheet offers (HOME_TIMELINE.md §1.10, `web_behaviour.md` §9; a group's list's rows GROUPS.md
/// §2.4), each with the key a test finds it by (`menu:<item>`).
enum PostMenuItem {
  save('menu:save'),
  unsave('menu:unsave'),
  shareVia('menu:share-via'),
  follow('menu:follow'),
  unfollow('menu:unfollow'),
  hidePostsBy('menu:hide-posts-by'),
  notInterested('menu:not-interested'),
  report('menu:report'),
  block('menu:block'),
  edit('menu:edit'),
  whoCanComment('menu:who-can-comment'),
  delete('menu:delete'),

  /// A group's member: "Copy link to post".
  copyLink('menu:copy-link'),

  /// The group's owners and managers: "Pin to top of group" / "Unpin from top of group".
  pin('menu:pin'),
  unpin('menu:unpin');

  const PostMenuItem(this.key);

  final String key;
}

/// The rows of [item]'s ⋮ sheet for the reader of [controller], in LinkedIn's order (spec §5.1: Save, Share via, Hide
/// posts by, Not interested, Report post), with ICR's follow and block rows where HOME_TIMELINE.md §1.10 puts them:
/// * someone else's post: Save | Unsave, Share via, `Follow <first name>` | `Unfollow <first name>`,
///   `Hide posts by <name>` (the LinkedIn pass only; not for a member the reader follows, nor over a wordless repost,
///   whose author is not the person drawn, as the website rules), Not interested, Report post, `Block <name>` (App
///   Store 1.2);
/// * the reader's own: Save | Unsave, Share via, Edit post (a timeline post), Who can comment on this post? (the
///   LinkedIn pass), Delete post.
///
/// The post page drops the two rows that take a post off the timeline ([onPostPage]; the website offers them on the
/// timeline only). Save, follow, report and block act on the post drawn (a wordless repost's original); Not interested
/// and Hide posts by on the item itself (HOME_TIMELINE.md §5).
List<PostMenuItem> postMenuItems(TimelineController controller, FeedPost item, {bool onPostPage = false}) {
  final shown = item.actionTarget;
  final saved = shown.saved;
  if (controller.isOwn(item)) {
    final editable = !item.isWordlessRepost && !shown.locked;
    return [
      saved ? PostMenuItem.unsave : PostMenuItem.save,
      PostMenuItem.shareVia,
      if (editable && shown.kind == ThreadKind.post) PostMenuItem.edit,
      if (editable && controller.capabilities.linkedinPass) PostMenuItem.whoCanComment,
      PostMenuItem.delete,
    ];
  }
  final someoneElse = shown.author.id != controller.viewerId;
  return [
    saved ? PostMenuItem.unsave : PostMenuItem.save,
    PostMenuItem.shareVia,
    if (someoneElse) shown.showFollow ? PostMenuItem.follow : PostMenuItem.unfollow,
    if (!onPostPage && controller.capabilities.linkedinPass && item.showFollow && !item.isWordlessRepost)
      PostMenuItem.hidePostsBy,
    if (!onPostPage) PostMenuItem.notInterested,
    if (someoneElse) PostMenuItem.report,
    if (someoneElse) PostMenuItem.block,
  ];
}

/// The words of [row] on [item]'s sheet: LinkedIn's English, the website's where LinkedIn has no row.
String postMenuLabel(PostMenuItem row, FeedPost item) {
  final shown = item.actionTarget;
  return switch (row) {
    PostMenuItem.save => 'Save',
    PostMenuItem.unsave => 'Unsave',
    PostMenuItem.shareVia => 'Share via',
    PostMenuItem.follow => 'Follow ${shown.author.firstName}',
    PostMenuItem.unfollow => 'Unfollow ${shown.author.firstName}',
    PostMenuItem.hidePostsBy => 'Hide posts by ${item.author.name}',
    PostMenuItem.notInterested => 'Not interested',
    PostMenuItem.report => 'Report post',
    PostMenuItem.block => 'Block ${shown.author.name}',
    PostMenuItem.edit => 'Edit post',
    PostMenuItem.whoCanComment => 'Who can comment on this post?',
    PostMenuItem.delete => 'Delete post',
    PostMenuItem.copyLink => 'Copy link to post',
    PostMenuItem.pin => 'Pin to top of group',
    PostMenuItem.unpin => 'Unpin from top of group',
  };
}

LiGlyph _glyphOf(PostMenuItem row) => switch (row) {
  PostMenuItem.save => LiGlyph.bookmark,
  PostMenuItem.unsave => LiGlyph.bookmarkFilled,
  PostMenuItem.shareVia => LiGlyph.share,
  PostMenuItem.follow => LiGlyph.personPlus,
  PostMenuItem.unfollow => LiGlyph.personMinus,
  PostMenuItem.hidePostsBy => LiGlyph.eyeOff,
  PostMenuItem.notInterested => LiGlyph.thumbsDown,
  PostMenuItem.report => LiGlyph.flag,
  PostMenuItem.block => LiGlyph.block,
  PostMenuItem.edit => LiGlyph.edit,
  PostMenuItem.whoCanComment => LiGlyph.comment,
  PostMenuItem.delete => LiGlyph.trash,
  PostMenuItem.copyLink => LiGlyph.link,
  PostMenuItem.pin || PostMenuItem.unpin => LiGlyph.pin,
};

/// The rows of [item]'s ⋮ on a group's list ([group]; GROUPS.md §2.4, decisions 6 and 38), in this order, each only
/// where it applies: Save | Unsave and Share via (always); Copy link to post (a member); Pin to top of group | Unpin
/// from top of group (the group's owners and managers, on a post that is up: neither waiting for its managers nor for
/// a moderator); the reader's own post's Edit post (a timeline post, as on Home), Who can comment on this post? (the
/// LinkedIn pass) and Delete post; someone else's post's Report post and `Block <name>`. No Follow row (the card's
/// "+ Follow"), and nothing that takes a post off the timeline.
List<PostMenuItem> groupMenuItems(TimelineController controller, FeedPost item, GroupCardContext group) {
  final shown = item.actionTarget;
  final own = controller.isOwn(item);
  final editable = !item.isWordlessRepost && !shown.locked;
  final someoneElse = shown.author.id != controller.viewerId;
  return [
    shown.saved ? PostMenuItem.unsave : PostMenuItem.save,
    PostMenuItem.shareVia,
    if (group.member) PostMenuItem.copyLink,
    if (group.manager && !item.heldForGroup && !item.pending) item.groupPinned ? PostMenuItem.unpin : PostMenuItem.pin,
    if (own && editable && shown.kind == ThreadKind.post) PostMenuItem.edit,
    if (own && editable && controller.capabilities.linkedinPass) PostMenuItem.whoCanComment,
    if (own) PostMenuItem.delete,
    if (!own && someoneElse) PostMenuItem.report,
    if (!own && someoneElse) PostMenuItem.block,
  ];
}

/// What "Report post" says on a group's page once the report is sent (the website's off-timeline notice).
const groupReportedSentence = 'Thanks. A moderator will look at your report.';

/// The post's ⋮ (HOME_TIMELINE.md §1.10): LinkedIn's Compose sheet with [postMenuItems], each acting through the
/// timeline's controller and nav once the sheet has closed. A confirmation or a refusal is said on the page under the
/// sheet ("Post saved", "Post deleted.", the API's sentence).
///
/// Under a [GroupCardContext] (a group's list) it is the group's menu instead ([showGroupPostMenu]).
Future<void> showTimelinePostMenu(BuildContext context, FeedPost post) async {
  final group = context.getInheritedWidgetOfExactType<GroupCardContext>();
  if (group != null) return showGroupPostMenu(context, post, group);
  final controller = context.read<TimelineController>();
  final nav = context.read<TimelineNav>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final page = TimelinePostPageScope.of(context);
  final rows = postMenuItems(controller, post, onPostPage: page != null);
  final choice = await showLiSheet<PostMenuItem>(
    context,
    shell: LiSheetShell.menu,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows)
          LiMenuRow(
            key: ValueKey(row.key),
            glyph: _glyphOf(row),
            label: postMenuLabel(row, post),
            onTap: () => Navigator.of(sheet).pop(row),
          ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;
  await _run(context, choice, post, controller: controller, nav: nav, messenger: messenger, page: page);
}

Future<void> _run(
  BuildContext context,
  PostMenuItem choice,
  FeedPost item, {
  required TimelineController controller,
  required TimelineNav nav,
  required ScaffoldMessengerState? messenger,
  required TimelinePostPageScope? page,
}) async {
  final shown = item.actionTarget;
  switch (choice) {
    case PostMenuItem.save:
    case PostMenuItem.unsave:
      final error = await controller.toggleSave(item);
      liToast(messenger, error ?? savedSentence(shown, saved: choice == PostMenuItem.save));
    case PostMenuItem.shareVia:
      // The phone's share sheet with the post's address, tagged as the website tags a native share (`shareLink`).
      await nav.share(context, '', postUrl(shown, medium: 'native'));
    case PostMenuItem.follow:
    case PostMenuItem.unfollow:
      final error = choice == PostMenuItem.follow ? await controller.follow(item) : await controller.unfollow(item);
      if (error != null) liToast(messenger, error);
    case PostMenuItem.hidePostsBy:
      final error = await controller.mute(item);
      if (error != null) liToast(messenger, error);
    case PostMenuItem.notInterested:
      final error = await controller.notInterested(item);
      if (error != null) liToast(messenger, error);
    case PostMenuItem.report:
      await nav.report(context, item);
    case PostMenuItem.block:
      final blocked = await nav.confirmBlock(context, shown.author);
      // The photos of someone just blocked are not left open: the viewer this menu came from closes (review R23).
      if (blocked && context.mounted && _fromPhotoViewer(context)) Navigator.of(context).pop();
    case PostMenuItem.edit:
      await openPostComposer(context, editing: item);
    case PostMenuItem.whoCanComment:
      await _chooseWhoCanComment(context, controller, item, messenger);
    case PostMenuItem.delete:
      await _delete(context, controller, item, messenger, page);
    case PostMenuItem.copyLink:
    case PostMenuItem.pin:
    case PostMenuItem.unpin:
      // A group's list's rows ([showGroupPostMenu]); Home's menu never offers them.
      break;
  }
}

/// A post's ⋮ on a group's list (GROUPS.md §2.4; LI-OUT §10): LinkedIn's groups sheet with post-menu rows (the glyph
/// centred in a 48 dp box at x 0, the words in 14 sp 500 #666666 at x 48, rows of 48 dp, 8 dp of list padding and
/// 24 dp under the last row), [groupMenuItems] for the reader, each acting once the sheet has closed. Pin and Unpin
/// wait (40 %) while a pin is on its way, and hand the post to [GroupCardContext.onPin], which pins it, says so and
/// reads the list again. Every notice is the group page's toast ("Post saved", "Link copied", "Post deleted.", the
/// API's sentence); after "Report post" the card stays where it is and the page says
/// [groupReportedSentence] ([GroupCardContext.onReported], or the toast itself when the page gives none).
Future<void> showGroupPostMenu(BuildContext context, FeedPost post, GroupCardContext group) async {
  final controller = context.read<TimelineController>();
  final nav = context.read<TimelineNav>();
  // Read before anything is awaited: the list outlives a card that leaves it (a deleted post).
  final place = groupNoticePlace(context);
  final rows = groupMenuItems(controller, post, group);
  final choice = await showGroupSheet<PostMenuItem>(
    context,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows)
          GroupMenuRow(
            key: ValueKey(row.key),
            glyph: _glyphOf(row),
            label: postMenuLabel(row, post),
            enabled: !group.pinning || (row != PostMenuItem.pin && row != PostMenuItem.unpin),
            onTap: () => Navigator.of(sheet).pop(row),
          ),
        const SizedBox(height: LiLook.groupMenuPad),
      ],
    ),
  );
  if (choice == null) return;
  void say(String? text) {
    final where = place;
    if (where != null && where.mounted) groupNotice(where, text);
  }

  final shown = post.actionTarget;
  switch (choice) {
    case PostMenuItem.save:
    case PostMenuItem.unsave:
      final error = await controller.toggleSave(post);
      say(error ?? savedSentence(shown, saved: choice == PostMenuItem.save));
    case PostMenuItem.shareVia:
      // Home's branch: the phone's share sheet with the post's address, tagged as a native share.
      if (context.mounted) await nav.share(context, '', postUrl(shown, medium: 'native'));
    case PostMenuItem.copyLink:
      if (!context.mounted) return;
      await nav.copyLink(context, postUrl(shown, medium: 'copy_link'));
      say('Link copied');
    case PostMenuItem.pin:
    case PostMenuItem.unpin:
      final pin = group.onPin;
      if (pin != null && context.mounted) await pin(context, post, pin: choice == PostMenuItem.pin);
    case PostMenuItem.edit:
      if (context.mounted) await openPostComposer(context, editing: post);
    case PostMenuItem.whoCanComment:
      if (!context.mounted) return;
      final current = shown.commentScope;
      final chosen = await showLiSheet<CommentScope>(
        context,
        shell: LiSheetShell.menu,
        builder: (_) => CommentScopeChoice(current: current, connections: controller.capabilities.linkedinPass),
      );
      if (chosen == null || chosen == current) return;
      final error = await controller.setCommentScope(post, chosen);
      say(error ?? commentScopeSaved(chosen));
    case PostMenuItem.delete:
      if (!context.mounted) return;
      final sure = await confirm(
        context,
        title: 'Delete post?',
        body: 'Are you sure you want to permanently remove this post from ICR? Its comments and reactions go with it.',
        action: 'Delete',
      );
      if (!sure) return;
      if (post.isWordlessRepost) {
        final error = await controller.undoRepost(post);
        say(error ?? 'Your repost was removed.');
        return;
      }
      final error = await controller.deletePost(post);
      say(error ?? 'Post deleted.');
    case PostMenuItem.report:
      if (!context.mounted) return;
      final sent = await nav.report(context, post);
      if (!sent) return;
      final reported = group.onReported;
      final where = place;
      if (reported != null && where != null && where.mounted) {
        reported(where);
      } else {
        say(groupReportedSentence);
      }
    case PostMenuItem.block:
      if (context.mounted) await nav.confirmBlock(context, shown.author);
    case PostMenuItem.follow:
    case PostMenuItem.unfollow:
    case PostMenuItem.hidePostsBy:
    case PostMenuItem.notInterested:
      // Home's rows; a group's menu never offers them.
      break;
  }
}

/// What Save and Unsave say (the website's `postSaved` / `removedFromSavedPosts`, and the discussion forms).
String savedSentence(FeedPost post, {required bool saved}) {
  final isPost = post.kind == ThreadKind.post || post.kind == ThreadKind.celebration;
  if (saved) return isPost ? 'Post saved' : 'Discussion saved';
  return isPost ? 'Removed from saved posts' : 'Removed from saved discussions';
}

/// "Delete post?" (the website's dialog), then the delete. The reader's own wordless repost is taken back the way
/// "Undo repost" takes it back, so its original's count and repost state follow.
Future<void> _delete(
  BuildContext context,
  TimelineController controller,
  FeedPost item,
  ScaffoldMessengerState? messenger,
  TimelinePostPageScope? page,
) async {
  final sure = await confirm(
    context,
    title: 'Delete post?',
    body: 'Are you sure you want to permanently remove this post from ICR? Its comments and reactions go with it.',
    action: 'Delete',
  );
  if (!sure) return;
  if (item.isWordlessRepost) {
    final error = await controller.undoRepost(item);
    liToast(messenger, error ?? 'Your repost was removed.');
    return;
  }
  final error = await controller.deletePost(item);
  liToast(messenger, error ?? 'Post deleted.');
  if (error != null) return;
  if (page != null) {
    page.onDeleted();
  } else if (context.mounted && _fromPhotoViewer(context)) {
    // Opened from the photo viewer, which is pushed beside the post page and so cannot reach it: the viewer closes
    // with `true`, and its opener then closes the post page under it (review R23).
    Navigator.of(context).pop(true);
  }
}

/// Whether this menu was opened from the post's photo viewer ([PostPhotoViewer] is the page [context] sits in).
bool _fromPhotoViewer(BuildContext context) => context.findAncestorWidgetOfExactType<PostPhotoViewer>() != null;

/// What "Who can comment on this post?" says once saved (`feed.CommentControl.saved`).
String commentScopeSaved(CommentScope scope) => switch (scope) {
  CommentScope.anyone => 'Anyone can comment on this post now.',
  CommentScope.connections => 'Only your connections can comment on this post now.',
  CommentScope.nobody => 'Comments are now off for this post.',
};

Future<void> _chooseWhoCanComment(
  BuildContext context,
  TimelineController controller,
  FeedPost item,
  ScaffoldMessengerState? messenger,
) async {
  final current = item.actionTarget.commentScope;
  final chosen = await showLiSheet<CommentScope>(
    context,
    shell: LiSheetShell.menu,
    builder: (_) => CommentScopeChoice(current: current, connections: controller.capabilities.linkedinPass),
  );
  if (chosen == null || chosen == current) return;
  final error = await controller.setCommentScope(item, chosen);
  liToast(messenger, error ?? commentScopeSaved(chosen));
}

/// "Who can comment on this post?" drawn as LinkedIn's sheets are: the website's three choices (`CommentControl`)
/// as Compose-sheet rows (Anyone, Connections only, No one, each with its glyph), a green mark on the chosen one,
/// and Save. "Connections only" is the LinkedIn pass's (portal `main` knows only on or off). Pops with the choice.
class CommentScopeChoice extends StatefulWidget {
  const CommentScopeChoice({super.key, required this.current, this.connections = true});

  final CommentScope current;

  /// Offer "Connections only".
  final bool connections;

  @override
  State<CommentScopeChoice> createState() => _CommentScopeChoiceState();
}

class _CommentScopeChoiceState extends State<CommentScopeChoice> {
  late CommentScope _scope = widget.current;

  static String _label(CommentScope scope) => switch (scope) {
    CommentScope.anyone => 'Anyone',
    CommentScope.connections => 'Connections only',
    CommentScope.nobody => 'No one',
  };

  static LiGlyph _glyph(CommentScope scope) => switch (scope) {
    CommentScope.anyone => LiGlyph.globe,
    CommentScope.connections => LiGlyph.connections,
    CommentScope.nobody => LiGlyph.commentOff,
  };

  @override
  Widget build(BuildContext context) {
    final scopes = [
      for (final s in CommentScope.values)
        if (s != CommentScope.connections || widget.connections || widget.current == s) s,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(LiLook.sheetPad, 0, LiLook.sheetPad, SheetLook.sendFormGap),
          child: Text('Who can comment on this post?', key: const ValueKey('scope-title'), style: LiType.sendTitle),
        ),
        for (final scope in scopes)
          LiMenuRow(
            key: ValueKey('scope:${scope.name}'),
            glyph: _glyph(scope),
            label: _label(scope),
            onTap: () => setState(() => _scope = scope),
            trailing: ChoiceMark(on: scope == _scope),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(LiLook.sheetPad, LiLook.sheetButtonGap, LiLook.sheetPad, LiLook.sheetPad),
          child: LiSheetPill(
            key: const ValueKey('scope-save'),
            label: 'Save',
            filled: true,
            onTap: () => Navigator.of(context).pop(_scope),
          ),
        ),
      ],
    );
  }
}

/// A choice's round mark: a grey ring, LinkedIn's green ring around a white dot once chosen.
class ChoiceMark extends StatelessWidget {
  const ChoiceMark({super.key, required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    child: SizedBox.square(
      dimension: 20,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: on ? SheetLook.picked : LiLook.secondary, width: on ? 6 : 1.5),
        ),
      ),
    ),
  );
}
