@Tags(['golden'])
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/workspace_embed.dart';
import 'package:icr_mobile/features/feed/feed_models.dart' show ReactionKind;
import 'package:icr_mobile/features/feed/widgets/home_header.dart';
import 'package:icr_mobile/features/timeline/look/li_icons.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/look/reaction_art.dart';

import '../helpers/fonts.dart';
import '../helpers/li_phone.dart';

/// The timeline's look kit on LinkedIn's reference phone (1080 x 2400 px at 2.625 px per dp), so each golden lines up
/// pixel for pixel with the captures it was measured from: the top bar against the top band of `li/home-00.png`, the
/// type scale, the glyphs and the reactions. Refresh with
/// `flutter test --update-goldens --tags golden test/golden/li_look_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  const frame = ValueKey('frame');

  /// [tall] (dp) stretches the phone downwards for a specimen longer than a screen; its width and density stay
  /// LinkedIn's.
  Future<void> pumpFrame(WidgetTester tester, Widget child, {Color background = LiLook.canvas, double? tall}) async {
    useLinkedInPhone(tester);
    if (tall != null) tester.view.physicalSize = Size(liPhonePixels.width, tall * LiLook.refDpr);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: Scaffold(
          backgroundColor: background,
          body: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: frame,
              // The frame paints its own background: a boundary's image holds only what is painted inside it.
              child: ColoredBox(
                color: background,
                child: SizedBox(width: liPhoneSize.width, child: child),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The frame at the reference density (1080 px wide), not at the 1x a finder's golden is taken at, so the file can
  /// be laid over a capture.
  Future<ui.Image> shot(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    late ui.Image image;
    await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
    return image;
  }

  HomeHeader header({int unread = 0}) =>
      HomeHeader(photo: null, initials: 'AR', unread: unread, onAvatarTap: () {}, onBellTap: () {});

  /// The status bar's white band (24 dp, 63 px), as the capture has it above the bar.
  const statusBand = ColoredBox(
    color: LiLook.white,
    child: SizedBox(height: LiLook.statusBar, width: double.infinity),
  );

  testWidgets('the top bar under the status bar, as the top band of LinkedIn\'s Home (home-00)', (tester) async {
    await pumpFrame(
      tester,
      SizedBox(
        // 96 dp = 252 px: the bar ends at 179 px, the 4 dp gap and the next card's top follow.
        height: 96,
        child: Column(
          children: [
            statusBand,
            header(),
            const SizedBox(height: LiLook.gap),
            const Expanded(
              child: ColoredBox(color: LiLook.white, child: SizedBox.expand()),
            ),
          ],
        ),
      ),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/li_look_top_bar.png'));
  });

  testWidgets('the bar with an unread bell, inside a workspace, and the status bar\'s shadow while it is hidden', (
    tester,
  ) async {
    await pumpFrame(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          statusBand,
          header(unread: 3),
          const SizedBox(height: LiLook.gap),
          statusBand,
          const WorkspaceEmbed(
            child: HomeHeader(photo: null, initials: 'AR', unread: 0, onAvatarTap: _none, onBellTap: _none),
          ),
          const SizedBox(height: LiLook.gap),
          // The bar scrolled away: the white status bar, then the shadow over the first card.
          statusBand,
          const SizedBox(
            height: 40,
            child: Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: LiLook.white)),
                Positioned(top: 0, left: 0, right: 0, child: LiStatusShadow()),
              ],
            ),
          ),
        ],
      ),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/li_look_top_bar_states.png'));
  });

  testWidgets("the glyphs where LinkedIn's sit: the action bar of home-01 and the post header's ⋮, X and globe", (
    tester,
  ) async {
    // Boxes from the capture's dump, in px: the action bar's 20 dp icons at x 53, 206, 338, 470 and 32 px below the
    // bar's top (1838 px); the header's 16 dp ⋮ and X at x 912 and 1006, 42 px below the card's top (934 px), the
    // globe at x 256, 118 px below it. Each frame is laid over the same band of the capture.
    Widget at(double x, double y, LiGlyph glyph, double size) => Positioned(
      left: x / LiLook.refDpr,
      top: y / LiLook.refDpr,
      child: LiIcon(glyph, size: size),
    );
    await pumpFrame(
      tester,
      SizedBox(
        height: (116 + 168) / LiLook.refDpr,
        child: Stack(
          children: [
            at(53, 32, LiGlyph.like, 20),
            at(206, 32, LiGlyph.comment, 20),
            at(338, 32, LiGlyph.repost, 20),
            at(470, 32, LiGlyph.send, 20),
            at(912, 116 + 42, LiGlyph.more, 16),
            at(1006, 116 + 42, LiGlyph.close, 16),
            at(256, 116 + 118, LiGlyph.globe, 16),
          ],
        ),
      ),
      background: LiLook.white,
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/li_look_glyphs_in_place.png'));
  });

  testWidgets('every glyph in its box, at the size the spec measured it', (tester) async {
    await pumpFrame(
      tester,
      Padding(
        padding: const EdgeInsets.all(8),
        child: Wrap(spacing: 4, runSpacing: 4, children: [for (final glyph in LiGlyph.values) _GlyphCell(glyph)]),
      ),
      background: LiLook.white,
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/li_look_icons.png'));
  });

  testWidgets('the type scale: every LiType role, paragraphs on their 1.25 pitch', (tester) async {
    Widget line(String role, TextStyle style, {Color background = LiLook.white}) => ColoredBox(
      color: background,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LiLook.side, vertical: 2),
        child: Text('$role  Priya Nambiar 1,606', style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
    Widget paragraph(String role, TextStyle style) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: LiLook.side, vertical: 2),
      child: Text(
        "$role: two lines of words on LinkedIn's 1.25 pitch, the first ascent and the last descent left unpadded.",
        style: style,
        textHeightBehavior: liParagraph,
      ),
    );
    await pumpFrame(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line('searchHint', LiType.searchHint),
          line('moduleTitle', LiType.moduleTitle),
          line('moduleName', LiType.moduleName),
          paragraph('moduleDescription', LiType.moduleDescription),
          line('moduleReason', LiType.moduleReason),
          line('showMore', LiType.showMore),
          line('showAll', LiType.showAll),
          line('pill', LiType.pill),
          line('authorName', LiType.authorName),
          line('degree', LiType.degree),
          line('headline', LiType.headline),
          line('cta', LiType.cta),
          line('time', LiType.time),
          line('contextName', LiType.contextName),
          line('contextText', LiType.contextText),
          paragraph('body', LiType.body),
          paragraph('bodyTitle', LiType.bodyTitle),
          paragraph('bodyMore', LiType.bodyMore),
          paragraph('bodyLink', LiType.bodyLink),
          paragraph('bodyBold', LiType.bodyBold),
          line('actionCount', LiType.actionCount),
          line('impressions', LiType.impressions),
          line('navLabel', LiType.navLabel),
          line('navLabelSelected', LiType.navLabelSelected),
          line('menuRow', LiType.menuRow),
          line('panel', LiType.panel),
          line('undo', LiType.undo),
          line('repostOutlined', LiType.repostOutlined),
          line('repostFilled', LiType.repostFilled, background: LiLook.blue),
          line('sendTitle', LiType.sendTitle),
          line('fieldHint', LiType.fieldHint, background: LiLook.fieldFill),
          line('fieldInput', LiType.fieldInput, background: LiLook.fieldFill),
          line('shareTile', LiType.shareTile),
          line('commentsSort', LiType.commentsSort),
          line('commentName', LiType.commentName),
          line('commentMeta', LiType.commentMeta),
          line('commentHeadline', LiType.commentHeadline),
          line('commentFollow', LiType.commentFollow),
          paragraph('commentBody', LiType.commentBody),
          line('commentCount', LiType.commentCount),
          paragraph('repliesNotice', LiType.repliesNotice),
          paragraph('repliesNoticeBold', LiType.repliesNoticeBold),
          line('authorChip', LiType.authorChip, background: LiLook.divider),
          line('commentHint', LiType.commentHint),
          paragraph('commentInput', LiType.commentInput),
          line('reactionsTitle', LiType.reactionsTitle),
          line('reactionsTab', LiType.reactionsTab),
          line('reactionsTabSelected', LiType.reactionsTabSelected),
          line('reactionsName', LiType.reactionsName),
          paragraph('reactionsHeadline', LiType.reactionsHeadline),
          line('reactionsAction', LiType.reactionsAction),
          line('composerHint', LiType.composerHint),
          paragraph('composerInput', LiType.composerInput),
          line('composerAudience', LiType.composerAudience),
          line('composerSubline', LiType.composerSubline),
          line('postButton', LiType.postButton, background: LiLook.blue),
          line('postButtonDisabled', LiType.postButtonDisabled, background: LiLook.divider),
        ],
      ),
      background: LiLook.white,
      tall: 1800,
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/li_look_type.png'));
  });

  testWidgets('the six reactions: badges at the sizes the timeline draws them, and the faces clusters', (tester) async {
    Widget row(List<Widget> children) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: LiLook.side, vertical: 6),
      child: Row(
        children: [
          for (final child in children) ...[child, const SizedBox(width: 8)],
        ],
      ),
    );
    await pumpFrame(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The reacted Like glyph (20), the Reactions tabs (24), the picker (44); a ringed face (16) and the ringed
          // badge on a reactor's photo (20).
          for (final size in [20.0, 24.0, 44.0])
            row([for (final kind in ReactionKind.values) ReactionArt.badge(kind, size)]),
          row([for (final kind in ReactionKind.values) ReactionArt.badge(kind, LiLook.face, ring: true)]),
          row([for (final kind in ReactionKind.values) ReactionArt.badge(kind, LiLook.reactorBadge, ring: true)]),
          // One, two and three faces; a fourth kind is never drawn.
          row(const [
            ReactionFaces(kinds: [ReactionKind.like]),
            ReactionFaces(kinds: [ReactionKind.like, ReactionKind.insightful]),
            ReactionFaces(kinds: [ReactionKind.like, ReactionKind.insightful, ReactionKind.love]),
            ReactionFaces(kinds: [ReactionKind.celebrate, ReactionKind.support, ReactionKind.funny, ReactionKind.like]),
          ]),
          // From counts: the most used first, LinkedIn's order on a tie.
          row([
            ReactionFaces.counts(const {ReactionKind.like: 88, ReactionKind.insightful: 4, ReactionKind.love: 2}),
            ReactionFaces.counts(const {ReactionKind.funny: 3, ReactionKind.celebrate: 3, ReactionKind.support: 1}),
          ]),
          // Each reaction's ink, as a reacted Like's count takes it.
          row([
            for (final kind in ReactionKind.values)
              Text('1,606', style: LiType.actionCount.copyWith(color: reactionInk(kind))),
          ]),
        ],
      ),
      background: LiLook.white,
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/li_look_reactions.png'));
  });
}

void _none() {}

/// One glyph at its spec size inside a hairline square showing its box, the glyph's name under it.
class _GlyphCell extends StatelessWidget {
  const _GlyphCell(this.glyph);

  final LiGlyph glyph;

  static double sizeOf(LiGlyph glyph) => switch (glyph) {
    LiGlyph.like || LiGlyph.comment || LiGlyph.repost || LiGlyph.send => 20,
    LiGlyph.more ||
    LiGlyph.moreHorizontal ||
    LiGlyph.close ||
    LiGlyph.globe ||
    LiGlyph.connections ||
    LiGlyph.followers ||
    LiGlyph.search ||
    LiGlyph.arrowRight ||
    LiGlyph.caretDown ||
    LiGlyph.trending ||
    LiGlyph.clock ||
    LiGlyph.plus ||
    LiGlyph.personPlus => 16,
    // The group screens' glyphs measured in a box under 24 (GROUPS.md §6.3).
    LiGlyph.groupPeople || LiGlyph.starFilled || LiGlyph.infoFilled || LiGlyph.pencil => 16,
    LiGlyph.lock => 11,
    _ => 24,
  };

  @override
  Widget build(BuildContext context) {
    final size = sizeOf(glyph);
    return SizedBox(
      width: 62,
      height: 52,
      child: Column(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: LiLook.divider, width: LiLook.refPx),
            ),
            child: LiIcon(glyph, size: size),
          ),
          const Spacer(),
          Text(glyph.name, style: LiType.navLabel, maxLines: 1, overflow: TextOverflow.clip),
        ],
      ),
    );
  }
}
