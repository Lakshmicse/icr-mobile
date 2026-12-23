@Tags(['golden'])
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/network/my_network/look/mn_kit.dart';
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart';
import 'package:icr_mobile/features/shell/nav_web_icons.dart';
import 'package:icr_mobile/features/timeline/look/li_group_art.dart';
import 'package:icr_mobile/features/timeline/look/li_icons.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';

import '../helpers/fonts.dart';
import '../helpers/li_phone.dart';

/// The My Network kit (docs/network/NETWORK.md, "Kit") on LinkedIn's reference phone (1080 px wide at 2.625 px per dp),
/// so each strip lies over the capture it was measured on: the cards over `n11`-`n17`, the rows and tabs over `n19` /
/// `n20`, the list header over `n02`, the rows of places over `n18`, the empty state over `n20`, the bar over `n10`.
/// The people are fictional (Member Pnn); nothing of the captures' people is used.
/// Refresh with `flutter test --no-pub --update-goldens test/golden/mn_kit_golden_test.dart`.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    // The bar's icons are parsed off the main isolate, which the fake clock never waits for.
    await NavWebIcon.precache();
  });
  setUp(() => CoverBand.loadArt = false);
  tearDown(() => CoverBand.loadArt = true);

  const headline =
      'Facilities lead for three campuses: hard services, energy audits and the vendors who keep the lights on';

  testWidgets('suggestion cards: Connect, Pending, Connected, a long name, faces, places, covers, no reason', (
    tester,
  ) async {
    final cards = <Widget>[
      // A missing photo (initials) and a missing cover (the profile's default band).
      MnSuggestionCard(
        name: 'Member P01',
        headline: headline,
        reason: 'Based on your profile',
        onPill: _no,
        onDismiss: _no,
      ),
      // A long name on two lines and a long headline, Pending with its clock, over a ready-made cover.
      MnSuggestionCard(
        name: 'Member P02 Ramaswamy-Venkataraghavan',
        headline: headline,
        reason: 'Based on your profile',
        cover: 'campus',
        pill: MnPillKind.pending,
        onPill: _no,
        onDismiss: _no,
      ),
      // A shared connection's face before the reason; Connected (a state).
      const MnSuggestionCard(
        name: 'Member P03',
        headline: 'Workplace manager',
        reason: 'Member P07 is a mutual connection',
        reasonPhotoName: 'Member P07',
        cover: 'teal',
        pill: MnPillKind.connected,
      ),
      // A place's letter before the reason, the pill busy.
      MnSuggestionCard(
        name: 'Member P04',
        headline: 'Energy auditor',
        reason: 'Mumbai Facilities Council',
        reasonMarkName: 'Mumbai Facilities Council',
        pillBusy: true,
        onPill: _no,
        onDismiss: _no,
      ),
      // A worded reason with its glyph.
      MnSuggestionCard(
        name: 'Member P05',
        headline: 'Soft services supervisor',
        reason: 'Follows you',
        reasonGlyph: LiGlyph.followers,
        onPill: _no,
        onDismiss: _no,
      ),
      // Simply on ICR: no headline, no reason.
      MnSuggestionCard(name: 'Member P06', cover: 'brand', onPill: _no, onDismiss: _no),
    ];
    await _pumpStrip(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MnSectionHeader(title: 'Invitations (2)', onTap: _no),
          const MnBand(),
          const MnSectionHeader(title: 'People you may know based on your recent activity'),
          for (var i = 0; i < cards.length; i += 2)
            Padding(
              padding: EdgeInsets.fromLTRB(MnLook.side, i == 0 ? 0 : MnLook.cardGap, MnLook.side, 0),
              child: MnCardRow(left: cards[i], right: cards[i + 1]),
            ),
          const SizedBox(height: 16),
        ],
      ),
      tall: 1100,
    );
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/mn_kit_cards.png'));
  });

  testWidgets('rows: tabs, invitations, an accepted row, people with pills, the list header', (tester) async {
    await _pumpStrip(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MnTabs(
            labels: const ['Received', 'Sent'],
            index: 0,
            onTap: (_) {},
            trailing: const SizedBox(width: 48, height: 48, child: Center(child: LiIcon(LiGlyph.settings))),
          ),
          MnPersonRow(
            name: 'Member P10',
            headline: headline,
            subLine: '12 mutual connections',
            note: 'We met at the Mumbai chapter meet. Happy to compare notes on the energy audit.',
            trailing: _answers('Member P10'),
          ),
          MnPersonRow(
            name: 'Member P11',
            headline: 'Site lead',
            subLine: '3 days ago',
            tinted: true,
            trailing: _answers('Member P11'),
          ),
          MnAcceptedRow(name: 'Member P12', sentence: 'You and Member P12 are now connected', onMessage: _no),
          MnBand(color: LiLook.window),
          const MnSectionHeader(title: 'People you may know', left: MnLook.listSide),
          MnPersonRow(
            name: 'Member P13',
            degree: '2nd',
            headline: headline,
            subLine: '4 mutual connections',
            trailing: MnPill(kind: MnPillKind.connect, onTap: _no),
            divider: false,
          ),
          MnPersonRow(
            name: 'Member P14 Ramaswamy-Venkataraghavan of the Mumbai Facilities Council',
            degree: '3rd+',
            headline: headline,
            subLine: '1 mutual connection',
            trailing: MnPill(kind: MnPillKind.pending, onTap: _no),
            divider: false,
          ),
          const MnBand(),
          MnListHeader(text: '214 connections', onSearch: _no, onSort: _no),
          MnPersonRow(
            name: 'Member P15',
            headline: 'Facilities manager, Mumbai',
            subLine: 'Connected 2 weeks ago',
            trailing: MnPill(kind: MnPillKind.message, onTap: _no),
            onMore: _no,
          ),
          MnPersonRow(
            name: 'Member P16',
            headline: 'Procurement lead',
            trailing: MnPill(kind: MnPillKind.following, onTap: _no),
          ),
          MnPersonRow(
            name: 'Member P17',
            headline: 'Workplace experience',
            trailing: MnPill(kind: MnPillKind.follow, onTap: _no),
          ),
          MnPersonRow(
            name: 'Member P18',
            headline: 'Invited 2 days ago',
            trailing: MnPill(kind: MnPillKind.withdraw, onTap: _no),
          ),
        ],
      ),
      tall: 1300,
    );
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/mn_kit_rows.png'));
  });

  testWidgets('pills, answers, and the rows of places', (tester) async {
    await _pumpStrip(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(MnLook.listSide),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final kind in MnPillKind.values)
                  MnPill(kind: kind, onTap: kind == MnPillKind.connected ? null : _no),
                MnPill(kind: MnPillKind.connect, onTap: _no, busy: true),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: MnLook.listSide),
            child: MnPill(kind: MnPillKind.connect, onTap: _no, expand: true),
          ),
          Padding(
            padding: const EdgeInsets.all(MnLook.listSide),
            child: Row(
              children: [
                MnCircleButton(kind: MnCircleKind.ignore, semanticLabel: 'Ignore', onTap: _no),
                const SizedBox(width: MnLook.circleGap),
                MnCircleButton(kind: MnCircleKind.accept, semanticLabel: 'Accept', onTap: _no),
                const SizedBox(width: 24),
                MnCircleButton(kind: MnCircleKind.ignore, semanticLabel: 'Ignore', onTap: _no, busy: true),
                const SizedBox(width: MnLook.circleGap),
                MnCircleButton(kind: MnCircleKind.accept, semanticLabel: 'Accept', onTap: _no, busy: true),
              ],
            ),
          ),
          const MnBand(),
          MnNavRow(label: 'Invites sent', count: 2, glyph: const LiIcon(LiGlyph.send), onTap: _no),
          MnNavRow(label: 'Connections', count: 1204, glyph: const LiIcon(LiGlyph.connections), onTap: _no),
          MnNavRow(label: 'Following', count: 18, glyph: const LiIcon(LiGlyph.followers), onTap: _no),
          MnNavRow(label: 'Groups', count: 0, glyph: const LiIcon(LiGlyph.groupPeople), onTap: _no),
          MnNavRow(label: 'Events', onTap: _no),
          MnNavRow(label: 'Councils', count: 8, onTap: _no, divider: false),
        ],
      ),
    );
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/mn_kit_pills_places.png'));
  });

  testWidgets('empty states, a failed page and a page on its way', (tester) async {
    await _pumpStrip(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MnTabs(labels: const ['Received', 'Sent'], index: 1, onTap: (_) {}),
          const MnEmptyState(title: 'No sent invitations', art: GroupIllustration(GroupArtKind.invited)),
          const SizedBox(height: 24),
          const MnBand(),
          MnEmptyState(
            title: 'No pending invitations',
            body: 'When someone invites you to connect, you will see it here.',
            art: const GroupIllustration(GroupArtKind.requests),
            top: 24,
            action: MnPill(kind: MnPillKind.connect, label: 'Find people', onTap: _no),
          ),
          const SizedBox(height: 24),
          const MnBand(),
          MnErrorRow(message: 'We could not load your connections. Try again.', onRetry: _no),
          const MnLoadingRow(),
        ],
      ),
      tall: 1000,
      settle: false,
    );
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/mn_kit_empty.png'));
  });

  testWidgets('the bar at LinkedIn\'s frame: My Network open with 3 invitations, Home open with 120', (tester) async {
    final three = ValueNotifier(3);
    final many = ValueNotifier(120);
    addTearDown(three.dispose);
    addTearDown(many.dispose);
    await _pumpStrip(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IcrBottomNav(current: AppTab.network, onSelect: (_) {}, networkBadge: three),
          const SizedBox(height: 8),
          IcrBottomNav(current: AppTab.home, onSelect: (_) {}, networkBadge: many),
        ],
      ),
    );
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/mn_bar_badge.png'));
  });
}

void _no() {}

/// Ignore and Accept as an invitation row ends.
Widget _answers(String name) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    MnCircleButton(kind: MnCircleKind.ignore, semanticLabel: 'Ignore $name\'s invitation', onTap: _no),
    const SizedBox(width: MnLook.circleGap),
    MnCircleButton(kind: MnCircleKind.accept, semanticLabel: 'Accept $name\'s invitation', onTap: _no),
  ],
);

const _frame = ValueKey('mn-kit-frame');

/// The strip at the reference density (1080 px wide), so it lies over the capture pixel for pixel.
Future<ui.Image> _shot(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_frame));
  late ui.Image image;
  await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
  return image;
}

/// A strip as wide as the reference phone at its density, on white; [tall] (dp) makes the surface taller than a screen
/// for a long strip (the shot is the strip's own height). [settle] false draws a strip that never settles (a spinner)
/// 300 ms after it is built, the same frame every run.
Future<void> _pumpStrip(WidgetTester tester, Widget child, {double? tall, bool settle = true}) async {
  useLinkedInPhone(tester);
  if (tall != null) tester.view.physicalSize = Size(liPhonePixels.width, tall * LiLook.refDpr);
  debugDisableShadows = true;
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: Scaffold(
        backgroundColor: LiLook.white,
        body: SingleChildScrollView(
          child: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: _frame,
              child: ColoredBox(
                color: LiLook.white,
                child: SizedBox(width: liPhoneSize.width, child: child),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 300));
  }
}
