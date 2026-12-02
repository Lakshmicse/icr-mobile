import 'package:flutter/material.dart';

import '../look/li_icons.dart';
import '../look/li_look.dart';
import 'composer_rules.dart';

/// The post box's sheets in LinkedIn's Compose-sheet shell (spec §5, the post menu's): 28 dp top corners, a 24 dp
/// bar holding the 48 x 4 dp #1A1A1A handle 12.2 dp down, white to the screen's foot (it covers the gesture area),
/// over a 60 % black scrim. [builder] draws what goes under the handle.
Future<T?> showComposeSheet<T>(BuildContext context, {required WidgetBuilder builder}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  backgroundColor: LiLook.white,
  barrierColor: LiLook.scrim,
  elevation: 0,
  showDragHandle: false,
  constraints: const BoxConstraints(),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(LiLook.menuSheetRadius)),
  ),
  clipBehavior: Clip.antiAlias,
  builder: (context) => _ComposeSheet(child: builder(context)),
);

class _ComposeSheet extends StatelessWidget {
  const _ComposeSheet({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      // A field in the sheet stays above the keyboard; the gesture area under the sheet is white.
      padding: EdgeInsets.only(
        bottom: media.viewInsets.bottom > 0 ? media.viewInsets.bottom : media.viewPadding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(
            height: LiLook.sheetHandleBar,
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.only(top: LiLook.menuHandleTop),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: LiLook.text,
                    borderRadius: BorderRadius.all(Radius.circular(LiLook.handleHeight / 2)),
                  ),
                  child: SizedBox(width: LiLook.handleWidth, height: LiLook.handleHeight),
                ),
              ),
            ),
          ),
          Flexible(child: child),
        ],
      ),
    );
  }
}

/// A heading in a sheet ("Who can see your post?"): the Send sheet's title, 16 sp 600 #1A1A1A at x 16, 12.2 dp
/// under what is above it (spec §5.3).
class ComposeSheetTitle extends StatelessWidget {
  const ComposeSheetTitle(this.text, {super.key, this.top = 32 * LiLook.refPx, this.bottom = 4});

  final String text;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(LiLook.sheetPad, top, LiLook.sheetPad, bottom),
    child: Semantics(header: true, child: Text(text, style: LiType.sendTitle)),
  );
}

/// A row of a sheet as the post menu draws one (spec §5.1): 48.4 dp, a 24 dp glyph at x 16 in #404040, the words at
/// x 48 in 14 sp 600 #404040, and the hint, when there is one, under them in 12 sp #666666. A [selected] row ends
/// with a check in LinkedIn's selection green.
class ComposeSheetRow extends StatelessWidget {
  const ComposeSheetRow({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
    this.hint,
    this.selected,
  });

  final LiGlyph glyph;
  final String label;
  final String? hint;
  final VoidCallback onTap;

  /// Null for an action row; true or false for one of a choice.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final chosen = selected ?? false;
    return Semantics(
      button: selected == null,
      inMutuallyExclusiveGroup: selected != null,
      checked: selected,
      label: hint == null ? label : '$label, $hint',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: LiLook.menuRow),
          child: Row(
            children: [
              const SizedBox(width: LiLook.menuIconLeft),
              LiIcon(glyph, size: LiLook.menuIcon),
              const SizedBox(width: LiLook.menuText - LiLook.menuIconLeft - LiLook.menuIcon),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: LiType.menuRow, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (hint != null)
                      Text(hint!, style: LiType.composerSubline, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              if (chosen) const LiIcon(LiGlyph.check, size: LiLook.menuIcon, color: LiLook.green),
              const SizedBox(width: LiLook.sheetPad),
            ],
          ),
        ),
      ),
    );
  }
}

/// A full-width pill of a sheet, as the Repost sheet's two (spec §5.2): 48.4 dp tall, fully rounded, outlined in a
/// 1 dp #0A66C2 line with blue words, or filled #0A66C2 with white ones (16 sp 600). A disabled pill is LinkedIn's
/// grey Post (#E8E8E8, #A3A3A3).
class ComposeSheetButton extends StatelessWidget {
  const ComposeSheetButton({super.key, required this.label, required this.onTap, this.filled = false});

  final String label;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fill = !enabled ? LiLook.divider : (filled ? LiLook.blue : LiLook.white);
    final style = !enabled
        ? LiType.repostOutlined.copyWith(color: LiLook.disabledText)
        : (filled ? LiType.repostFilled : LiType.repostOutlined);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: fill,
        shape: StadiumBorder(
          side: enabled && !filled ? const BorderSide(color: LiLook.blue, width: LiLook.hairline) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: LiLook.sheetButton,
            child: Center(child: Text(label, style: style, maxLines: 1)),
          ),
        ),
      ),
    );
  }
}

/// What the "+" sheet adds (LinkedIn's "Select detour"; the website's "+" menu with the photo button's own two).
enum ComposerAdd { photo, video, document, poll }

/// The "+" sheet: Add a photo, Add a video, Add a document, and Create a poll (Edit poll when one is written; none on
/// an edit, whose poll stays as it was posted). Answers the row picked, or null.
Future<ComposerAdd?> showAddSheet(BuildContext context, {required bool offersPoll, required bool hasPoll}) =>
    showComposeSheet<ComposerAdd>(
      context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (add, glyph, label) in [
            (ComposerAdd.photo, LiGlyph.image, ComposerWords.addPhoto),
            (ComposerAdd.video, LiGlyph.video, ComposerWords.addVideo),
            (ComposerAdd.document, LiGlyph.document, ComposerWords.addDocument),
            if (offersPoll)
              (ComposerAdd.poll, LiGlyph.poll, hasPoll ? ComposerWords.editPoll : ComposerWords.createPoll),
          ])
            ComposeSheetRow(
              key: ValueKey('composer-add:${add.name}'),
              glyph: glyph,
              label: label,
              onTap: () => Navigator.of(context).pop(add),
            ),
        ],
      ),
    );

/// What the reader chose when leaving a box that holds something.
enum LeaveChoice { keepEditing, saveDraft, discard }

/// The question on leaving (the website's `PostDialog`): a new post of the reader's own offers "Save as draft" or
/// "Discard"; an edit asks "Discard changes?", a repost "Discard this post?", each with "Keep editing". Dismissing
/// the sheet keeps the box open.
Future<LeaveChoice> showLeaveSheet(BuildContext context, {required bool draft, required bool edit}) async {
  final (title, text) = draft
      ? (ComposerWords.saveDraftTitle, ComposerWords.saveDraftText)
      : edit
      ? (ComposerWords.discardChangesTitle, ComposerWords.discardChangesText)
      : (ComposerWords.discardPostTitle, ComposerWords.discardPostText);
  final choice = await showComposeSheet<LeaveChoice>(
    context,
    builder: (context) => Column(
      key: const ValueKey('composer-leave'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ComposeSheetTitle(title),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.sheetPad),
          child: Text(text, style: LiType.repliesNotice, textHeightBehavior: liParagraph),
        ),
        Padding(
          padding: const EdgeInsets.all(LiLook.sheetPad),
          child: Row(
            children: [
              Expanded(
                child: draft
                    ? ComposeSheetButton(
                        key: const ValueKey('composer-discard'),
                        label: ComposerWords.discard,
                        onTap: () => Navigator.of(context).pop(LeaveChoice.discard),
                      )
                    : ComposeSheetButton(
                        key: const ValueKey('composer-keep-editing'),
                        label: ComposerWords.keepEditing,
                        onTap: () => Navigator.of(context).pop(LeaveChoice.keepEditing),
                      ),
              ),
              const SizedBox(width: LiLook.sheetButtonGap),
              Expanded(
                child: draft
                    ? ComposeSheetButton(
                        key: const ValueKey('composer-save-draft'),
                        label: ComposerWords.saveDraft,
                        filled: true,
                        onTap: () => Navigator.of(context).pop(LeaveChoice.saveDraft),
                      )
                    : ComposeSheetButton(
                        key: const ValueKey('composer-discard'),
                        label: ComposerWords.discard,
                        filled: true,
                        onTap: () => Navigator.of(context).pop(LeaveChoice.discard),
                      ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  return choice ?? LeaveChoice.keepEditing;
}
