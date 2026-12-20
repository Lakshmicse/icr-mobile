import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/post_photo_viewer.dart';
import '../post/post_page_scope.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import '../timeline_scope.dart';
import 'action_bar.dart' show offeredReactions;
import 'card_bits.dart';
import 'card_sheets.dart';
import 'group_card_context.dart';
import 'reaction_picker.dart';

/// Opens a timeline post's photos full screen at [index] (spec §6.1, HOME_TIMELINE.md §1.8), inside the timeline's
/// scope so the viewer's buttons act as the card's do: Like and its reactions through the [TimelineController], the
/// comments in their sheet over the photos, Repost (on a post that may be reposted) and Send through their sheets, the
/// three dots the post's menu. The timeline hears that a photo was opened (`notePhotoOpened`), except from a group's
/// list ([GroupCardContext] above [context]): a group's page sends the timeline no signals (GROUPS.md decision 31).
///
/// [item] is the post as the feed lists it; a wordless repost's photos are its original's, and the viewer follows
/// the original's latest copy as the reader acts on it. Every button reads the post as it is when it is pressed, not
/// as it was when the viewer opened: after "Save" the three dots offer "Unsave", after "Follow" "Unfollow".
///
/// The viewer closes with `true` when its post was deleted from its own three dots; the post page it was opened from,
/// if any, then closes too. Only once the viewer is off the stack: the page's own close pops whatever route is on top.
Future<void> openTimelinePhotos(BuildContext context, FeedPost item, int index) async {
  final controller = context.read<TimelineController>();
  final nav = context.read<TimelineNav>();
  // The card's openers, kept for the viewer's buttons (the viewer's own page is above the card's providers).
  final sheets = CardSheets.of(context);
  // Read now: the viewer is pushed beside the post page, not inside it, so its menu cannot reach the page itself.
  final page = TimelinePostPageScope.of(context);
  final shown = item.actionTarget;
  if (context.getInheritedWidgetOfExactType<GroupCardContext>() == null) controller.notePhotoOpened(item);
  final host = PhotoViewerHost(
    listenable: controller,
    post: () => controller.postById(shown.id) ?? shown,
    onLike: (viewer) async {
      final failed = await controller.toggleLike(item);
      if (viewer.mounted) showCardMessage(viewer, failed);
    },
    onPickReaction: (viewer, anchor) async {
      final current = (controller.postById(shown.id) ?? shown).myReaction;
      final kind = await pickReaction(viewer, anchor: anchor, current: current, kinds: offeredReactions(controller));
      if (kind == null) return;
      final failed = await controller.react(item, kind == current ? null : kind);
      if (viewer.mounted) showCardMessage(viewer, failed);
    },
    onComments: (viewer) => sheets.comments(viewer, item),
    onRepost: shown.repostable ? (viewer) => sheets.repost(viewer, item) : null,
    onShare: (viewer) => sheets.send(viewer, item),
    // The post as it is now (the card does the same on every build): a copy from when the viewer opened offered
    // "Save" again after a save, whose tap then unsaved the post under a "Post saved" toast. A post that has left the
    // feed keeps the copy the viewer opened with.
    onMore: (viewer) => sheets.menu(viewer, controller.postById(item.id) ?? item),
    // From the viewer's own place: the card that opened it leaves the list when its author is blocked while the
    // photos are open, and a profile cannot be pushed from a card that is gone.
    onOpenAuthor: (viewer) => nav.openProfile(viewer, shown.author.id),
    onOpenMention: (viewer, id) => nav.openProfile(viewer, id),
  );
  final deleted = await TimelineScope.push<bool>(
    context,
    (_) => PostPhotoViewer(host: host, initial: index),
    fullscreenDialog: true,
  );
  if (deleted == true) page?.onDeleted();
}
