import 'package:flutter/material.dart';

import '../../feed/feed_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import 'composer_rules.dart';
import 'composer_sheets.dart';
import 'post_box.dart';

/// "Post settings", opened from "Anyone ▾" and the line under it (HOME_TIMELINE.md §1.12): who can see the post
/// (Anyone, Connections only, Followers) and who can comment (Anyone, Connections only, No one), in the Compose-sheet
/// shell. Connections only is offered only by a server with the LinkedIn pass (§1.14); a post in a group keeps its
/// audience, so only the comment choice is offered for one. A tap chooses at once; Done closes the sheet.
Future<void> showPostSettings(BuildContext context, PostBox box) => showComposeSheet<void>(
  context,
  builder: (context) => ListenableBuilder(
    listenable: box,
    builder: (context, _) => SingleChildScrollView(
      key: const ValueKey('composer-settings'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (box.place == null) ...[
            const ComposeSheetTitle(ComposerWords.whoCanSee),
            for (final (value, glyph, hint) in [
              (PostAudience.anyone, LiGlyph.globe, ComposerWords.anyoneHint),
              if (box.offersConnections || box.audience == PostAudience.connections)
                (PostAudience.connections, LiGlyph.connections, null),
              (PostAudience.followers, LiGlyph.followers, ComposerWords.followersHint),
            ])
              ComposeSheetRow(
                key: ValueKey('composer-audience:${value.name}'),
                glyph: glyph,
                label: ComposerWords.audience(value),
                hint: hint,
                selected: box.audience == value,
                onTap: () => box.setAudience(value),
              ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: LiLook.dividerInset),
              child: Divider(height: LiLook.hairline, thickness: LiLook.hairline, color: LiLook.divider),
            ),
          ],
          ComposeSheetTitle(ComposerWords.whoCanComment, top: box.place == null ? 12 : 32 * LiLook.refPx),
          for (final (value, glyph) in [
            (CommentScope.anyone, LiGlyph.globe),
            if (box.offersConnections || box.commentScope == CommentScope.connections)
              (CommentScope.connections, LiGlyph.connections),
            (CommentScope.nobody, LiGlyph.commentOff),
          ])
            ComposeSheetRow(
              key: ValueKey('composer-comments:${value.name}'),
              glyph: glyph,
              label: ComposerWords.scope(value),
              selected: box.commentScope == value,
              onTap: () => box.setCommentScope(value),
            ),
          Padding(
            padding: const EdgeInsets.all(LiLook.sheetPad),
            child: ComposeSheetButton(
              key: const ValueKey('composer-settings-done'),
              label: ComposerWords.done,
              filled: true,
              onTap: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    ),
  ),
);
