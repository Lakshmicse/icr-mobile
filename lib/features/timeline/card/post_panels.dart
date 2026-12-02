import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'card_bits.dart';
import 'card_look.dart';

/// What the X and "Not interested" leave in a post's place (spec §3.6, LinkedIn's words).
const hiddenPanelWords = "Post hidden in feed. You'll get less like this.";

/// What `Hide posts by <name>` leaves in place of each of their posts (the website's `authorHidden`).
String mutedPanelWords(String name) => 'You won’t see posts by $name on your timeline.';

/// What a report leaves in the post's place (the website's `reported`; no Undo).
const reportedPanelWords = 'Thanks for reporting this post. It is off your timeline, and a moderator will look at it.';

/// The panel that takes a card's place (spec §3.6, HOME_TIMELINE.md §1.8), as wide as the card with the feed's gaps
/// kept around it: its sentence (14 sp, 600, #1A1A1A) 12.2 dp in and 12.2 dp from the top and bottom, "Undo" in blue
/// ending 20.2 dp from the right edge (a 48 x 32 dp touch box). A hidden post adds LinkedIn's rows under a rule inset
/// 12 dp, each 48.4 dp with a 24 dp glyph at 12.2 dp and its words at 48.4 dp, offering what to do next:
/// `Unfollow <first name>` for an author the reader follows (the post drawn, a wordless repost's original, as the ⋮
/// menu's row), or `Hide posts by <name>` for one they do not (where the server can, never on a wordless repost: the
/// website's rule), then "Report post". No "Seems like AI slop": ICR has no such report.
class PostPanelView extends StatelessWidget {
  const PostPanelView({super.key, required this.item, required this.panel});

  final FeedPost item;
  final PostPanel panel;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final id = item.id;
    final busy = controller.panelBusy(item);
    final author = controller.mutedAuthorOf(item) ?? item.author;
    final (words, undo) = switch (panel) {
      PostPanel.hidden => (hiddenPanelWords, () => controller.undoHide(item)),
      PostPanel.muted => (mutedPanelWords(author.name), () => controller.undoMute(item)),
      PostPanel.reported => (reportedPanelWords, null),
    };
    final offersMute =
        panel == PostPanel.hidden &&
        controller.capabilities.linkedinPass &&
        !item.isWordlessRepost &&
        item.showFollow &&
        !controller.isOwn(item);
    // Without it a followed author's hidden post (and every hidden post on portal main) offered only "Report post".
    final shown = item.actionTarget;
    final viewer = controller.viewerId;
    final offersUnfollow =
        panel == PostPanel.hidden &&
        viewer != null &&
        shown.author.id != viewer &&
        !shown.showFollow &&
        !controller.isOwn(item);

    Future<void> run(Future<String?> Function() action) async {
      final failed = await action();
      if (context.mounted) showCardMessage(context, failed);
    }

    Future<void> unfollow() async {
      final failed = await controller.unfollow(item);
      if (context.mounted) showCardMessage(context, failed ?? 'You unfollowed ${shown.author.name}.');
    }

    return ColoredBox(
      key: ValueKey('li-panel:$id'),
      color: LiLook.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Semantics(
                container: true,
                liveRegion: true,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    LiLook.panelPad,
                    LiLook.panelPad,
                    // The words stop short of Undo's touch box.
                    undo == null ? LiLook.panelPad : CardLook.undoRightGap + CardLook.undoTouchWidth + 4,
                    LiLook.panelPad,
                  ),
                  child: panel == PostPanel.hidden
                      // One line, on Android's 16.4 dp line box (Flutter rounds the line itself to 16 dp).
                      ? SizedBox(
                          height: CardLook.panelLine * CardLook.textGrowth(context),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Text(words, style: LiType.panel),
                          ),
                        )
                      // LinkedIn's role on a paragraph's pitch, for the sentences that wrap (a long name, the report).
                      : Text(words, style: LiType.panel.copyWith(height: 1.25), textHeightBehavior: liParagraph),
                ),
              ),
              if (undo != null)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: CardLook.undoRightGap + CardLook.undoTouchWidth,
                  child: _Undo(key: ValueKey('li-undo:$id'), onTap: busy ? null : () => run(undo)),
                ),
            ],
          ),
          if (panel == PostPanel.hidden) ...[
            Container(
              height: LiLook.hairline,
              margin: const EdgeInsets.symmetric(horizontal: LiLook.dividerInset),
              color: LiLook.divider,
            ),
            if (offersUnfollow)
              _PanelRow(
                key: ValueKey('li-panel-unfollow:$id'),
                glyph: LiGlyph.personMinus,
                words: 'Unfollow ${shown.author.firstName}',
                onTap: busy ? null : unfollow,
              ),
            if (offersMute)
              _PanelRow(
                key: ValueKey('li-panel-mute:$id'),
                glyph: LiGlyph.eyeOff,
                words: 'Hide posts by ${item.author.name}',
                onTap: busy ? null : () => run(() => controller.mute(item)),
              ),
            _PanelRow(
              key: ValueKey('li-panel-report:$id'),
              glyph: LiGlyph.flag,
              words: 'Report post',
              onTap: () => context.read<TimelineNav>().report(context, item),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Undo": 14 sp, 600, #0A66C2, its word ending 20.2 dp from the card's right edge on the sentence's first line
/// (spec §3.6); the whole height of the row beside it is its touch area (LinkedIn's is 48 x 32 dp around the word).
class _Undo extends StatelessWidget {
  const _Undo({super.key, required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: 'Undo',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(top: LiLook.panelPad, right: CardLook.undoRightGap),
          child: Align(
            alignment: Alignment.topRight,
            child: Opacity(
              opacity: enabled ? 1 : 0.4,
              child: Text('Undo', style: LiType.undo, maxLines: 1),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row under a hidden post: a 24 dp glyph at 12.2 dp in the primary ink, its words at 48.4 dp (spec §3.6).
class _PanelRow extends StatelessWidget {
  const _PanelRow({super.key, required this.glyph, required this.words, required this.onTap});

  final LiGlyph glyph;
  final String words;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: words,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: LiLook.panelRow,
          child: Row(
            children: [
              const SizedBox(width: LiLook.panelPad),
              LiIcon(glyph, size: LiLook.panelIcon, color: LiLook.text),
              const SizedBox(width: LiLook.panelText - LiLook.panelPad - LiLook.panelIcon),
              Expanded(
                // Android's 16.4 dp line box, centred in the row (Flutter's own line is 16 dp).
                child: SizedBox(
                  height: CardLook.panelLine * CardLook.textGrowth(context),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Text(words, style: LiType.panel, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ),
              const SizedBox(width: LiLook.side),
            ],
          ),
        ),
      ),
    );
  }
}
