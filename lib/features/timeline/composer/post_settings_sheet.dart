import 'dart:async';

import 'package:flutter/material.dart';

import '../../feed/feed_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import 'composer_rules.dart';
import 'composer_sheets.dart';
import 'post_box.dart';

/// "Post settings", opened from "Anyone ▾" and the line under it (HOME_TIMELINE.md §1.12): who can see the post
/// (Anyone, Connections only, Followers) and who can comment (Anyone, Connections only, No one), in the Compose-sheet
/// shell. Connections only is offered only by a server with the LinkedIn pass (§1.14). A tap chooses at once; Done
/// closes the sheet.
///
/// Where the post goes (GROUPS.md §2.21): a box fixed to a place (a group page's compose button, an edit of a post in
/// one) keeps it and its audience, so only the comment choice is offered. Home's box, for a new post, adds a "Group"
/// row under "Who can see your post?" while the reader has places to post to ([PostBox.offersPlaces]); it leads to a
/// second panel in the same sheet, "Post to a group", listing their member groups, chapters and councils. Choosing one
/// makes it the post's place and comes back; choosing Anyone, Connections only or Followers takes it back.
Future<void> showPostSettings(BuildContext context, PostBox box) =>
    showComposeSheet<void>(context, builder: (context) => _PostSettings(box: box));

class _PostSettings extends StatefulWidget {
  const _PostSettings({required this.box});

  final PostBox box;

  @override
  State<_PostSettings> createState() => _PostSettingsState();
}

class _PostSettingsState extends State<_PostSettings> {
  /// "Post to a group" is showing in place of the settings.
  bool _places = false;

  PostBox get _box => widget.box;

  void _openPlaces() {
    // Kept five minutes by the session; a list older than that is read again while the panel shows.
    unawaited(_box.loadPlaces());
    setState(() => _places = true);
  }

  void _choose(FeedGroupRef place) {
    _box.setPlace(place);
    setState(() => _places = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _box,
    builder: (context, _) {
      final places = _places && _box.offersPlaces;
      return SingleChildScrollView(
        key: ValueKey(places ? 'composer-places' : 'composer-settings'),
        child: places ? _placesPanel() : _settingsPanel(context),
      );
    },
  );

  Widget _settingsPanel(BuildContext context) {
    final box = _box;
    final chosen = box.place;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!box.placeFixed) ...[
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
              // A chosen place is who sees the post: none of the three is chosen then.
              selected: chosen == null && box.audience == value,
              onTap: () => box.setAudience(value),
            ),
          if (box.offersPlaces)
            _GroupRow(key: const ValueKey('composer-audience:group'), chosen: chosen?.name, onTap: _openPlaces),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: LiLook.dividerInset),
            child: Divider(height: LiLook.hairline, thickness: LiLook.hairline, color: LiLook.divider),
          ),
        ],
        ComposeSheetTitle(ComposerWords.whoCanComment, top: box.placeFixed ? 32 * LiLook.refPx : 12),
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
    );
  }

  /// "Post to a group": the reader's member groups, then chapters, then councils (the website's order), each under
  /// its heading and only when there is one; a private member group says who will see the post.
  Widget _placesPanel() {
    final box = _box;
    List<FeedGroupRef> of(FeedGroupKind kind) => [
      for (final p in box.placeChoices)
        if (p.kind == kind) p,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PanelHead(onBack: () => setState(() => _places = false)),
        for (final (heading, places) in [
          (ComposerWords.myGroups, of(FeedGroupKind.group)),
          (ComposerWords.myChapters, of(FeedGroupKind.chapter)),
          (ComposerWords.myCouncils, of(FeedGroupKind.council)),
        ])
          if (places.isNotEmpty) ...[
            ComposeSheetTitle(heading),
            for (final place in places)
              ComposeSheetRow(
                key: ValueKey('composer-place:${place.id}'),
                glyph: LiGlyph.groupPeople,
                label: place.name,
                hint: place.kind == FeedGroupKind.group && place.isPrivate ? ComposerWords.privateGroupHint : null,
                selected: box.place?.id == place.id,
                onTap: () => _choose(place),
              ),
          ],
        const SizedBox(height: LiLook.sheetPad),
      ],
    );
  }
}

/// "Group", under who can see the post: the post sheet's row (a 24 dp glyph at x 16, the words at x 48 in 14 sp 600
/// #404040, the chosen place under them in 12 sp #666666) ending with a chevron that says it leads on.
class _GroupRow extends StatelessWidget {
  const _GroupRow({super.key, required this.chosen, required this.onTap});

  /// The chosen place's name; null while the post goes to the timeline.
  final String? chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hint = chosen;
    return Semantics(
      button: true,
      label: hint == null ? ComposerWords.group : '${ComposerWords.group}, $hint',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: LiLook.menuRow),
          child: Row(
            children: [
              const SizedBox(width: LiLook.menuIconLeft),
              const LiIcon(LiGlyph.groupPeople, size: LiLook.menuIcon),
              const SizedBox(width: LiLook.menuText - LiLook.menuIconLeft - LiLook.menuIcon),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ComposerWords.group, style: LiType.menuRow, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (hint != null)
                      Text(
                        hint,
                        key: const ValueKey('composer-audience:group-hint'),
                        style: LiType.composerSubline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const LiIcon(LiGlyph.chevronRight, size: LiLook.menuIcon),
              const SizedBox(width: LiLook.sheetPad),
            ],
          ),
        ),
      ),
    );
  }
}

/// The places panel's head, a row of the sheet: the back arrow (to the settings) where a row's glyph is, in a 48 dp
/// touch box from the sheet's edge, and "Post to a group" in the sheet's heading type where a row's words are.
class _PanelHead extends StatelessWidget {
  const _PanelHead({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: SizedBox(
      height: LiLook.menuRow,
      child: Row(
        children: [
          Semantics(
            button: true,
            label: ComposerWords.back,
            excludeSemantics: true,
            child: InkResponse(
              key: const ValueKey('composer-places-back'),
              onTap: onBack,
              radius: LiLook.menuText / 2,
              child: const SizedBox(
                width: LiLook.menuText,
                height: LiLook.menuRow,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(start: LiLook.menuIconLeft),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: LiIcon(LiGlyph.back, size: LiLook.menuIcon),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                ComposerWords.postToGroup,
                style: LiType.sendTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: LiLook.sheetPad),
        ],
      ),
    ),
  );
}
