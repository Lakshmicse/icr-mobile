import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../composer/post_composer.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import 'sheet_shells.dart';

/// What the repost sheet's buttons do once it has closed.
enum _Repost { thoughts, instantly, undo }

/// The Repost button's sheet (spec §5.2, HOME_TIMELINE.md §1.10): LinkedIn's View-based sheet with two full-width
/// pills 8 dp apart, 16 dp of white above and below them:
/// * "Repost with thoughts" (outlined): the post box with the original under the words ([openPostComposer]);
/// * "Repost instantly" (filled): a wordless repost at once, "Reposted. Your followers will see it on their
///   timelines.";
/// * when the reader already reposted it instantly ([FeedPost.myRepostId]), "Undo repost" in its place (the
///   website's menu), which deletes that repost: "Your repost was removed."
///
/// [post] is the item as the feed lists it; the controller acts on the original of a wordless repost.
///
/// Answers true when something changed: "Repost instantly" or "Undo repost" went through, or the post box sent a
/// repost with thoughts. False when the sheet closed with no choice, the box was left, the API refused (its sentence
/// is shown), or [context] went away first. A list the controller does not hold (the Forums screens) reads itself
/// again on true.
Future<bool> showRepostSheet(BuildContext context, FeedPost post) async {
  final controller = context.read<TimelineController>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final reposted = (controller.postById(post.actionTarget.id) ?? post.actionTarget).myRepostId != null;
  final choice = await showLiSheet<_Repost>(
    context,
    shell: LiSheetShell.action,
    builder: (sheet) => Padding(
      padding: const EdgeInsets.all(LiLook.sheetPad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LiSheetPill(
            key: const ValueKey('repost-thoughts'),
            label: 'Repost with thoughts',
            glyph: LiGlyph.edit,
            onTap: () => Navigator.of(sheet).pop(_Repost.thoughts),
          ),
          const SizedBox(height: LiLook.sheetButtonGap),
          if (reposted)
            LiSheetPill(
              key: const ValueKey('repost-undo'),
              label: 'Undo repost',
              glyph: LiGlyph.repost,
              filled: true,
              onTap: () => Navigator.of(sheet).pop(_Repost.undo),
            )
          else
            LiSheetPill(
              key: const ValueKey('repost-instant'),
              label: 'Repost instantly',
              glyph: LiGlyph.repost,
              filled: true,
              onTap: () => Navigator.of(sheet).pop(_Repost.instantly),
            ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return false;
  switch (choice) {
    case _Repost.thoughts:
      // The post box says how its post went (it owns that sentence); nothing more is said here.
      return await openPostComposer(context, repostOf: post) != null;
    case _Repost.instantly:
      final error = await controller.repostInstantly(post);
      liToast(messenger, error ?? 'Reposted. Your followers will see it on their timelines.');
      return error == null;
    case _Repost.undo:
      final error = await controller.undoRepost(post);
      liToast(messenger, error ?? 'Your repost was removed.');
      return error == null;
  }
}
