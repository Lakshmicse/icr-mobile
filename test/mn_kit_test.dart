import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/groups/people/person_row.dart' show PersonMoreButton;
import 'package:icr_mobile/features/network/my_network/look/mn_kit.dart';
import 'package:icr_mobile/features/timeline/look/li_group_art.dart';
import 'package:icr_mobile/features/timeline/look/li_icons.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';

import 'helpers/fonts.dart';
import 'helpers/li_phone.dart';

/// The My Network kit (docs/network/NETWORK.md, "Kit"): its measured heights, the equal-height card rows, the
/// pills' states, the screen-reader sentences and the taps. Fonts are the app's, so line counts are Roboto's.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => CoverBand.loadArt = false);
  tearDown(() => CoverBand.loadArt = true);

  const longHeadline =
      'Facilities lead for three campuses, hard services, energy audits and the vendors who keep the lights on';

  Future<void> pump(WidgetTester tester, Widget child, {double textScale = 1}) async {
    useLinkedInPhone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          backgroundColor: LiLook.white,
          body: SingleChildScrollView(child: child),
        ),
      ),
    );
    await tester.pump();
  }

  /// A card as wide as LinkedIn's on the reference phone: (411.43 - 2 x 12.19 - 8) / 2 = 189.5 dp.
  Widget cardWidth(Widget card) => Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: (liPhoneSize.width - 2 * MnLook.side - MnLook.cardGap) / 2, child: card),
  );

  group('MnLines', () {
    testWidgets('one line is LinkedIn\'s line box, two add the pitch, and the reader\'s text size scales both', (
      tester,
    ) async {
      await pump(
        tester,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MnLines(
              'Member P01',
              key: const Key('one'),
              style: LiType.moduleName,
              firstLine: MnLook.cardNameLine,
              pitch: MnLook.cardNamePitch,
              maxLines: 2,
            ),
            SizedBox(
              width: 120,
              child: MnLines(
                longHeadline,
                key: const Key('two'),
                style: MnType.headline,
                firstLine: MnLook.cardLineLine,
                pitch: MnLook.cardLinePitch,
                maxLines: 2,
              ),
            ),
          ],
        ),
      );
      expect(tester.getSize(find.byKey(const Key('one'))).height, moreOrLessEquals(49 / 2.625, epsilon: 0.01));
      expect(tester.getSize(find.byKey(const Key('two'))).height, moreOrLessEquals(89 / 2.625, epsilon: 0.01));
      expect(find.text('Member P01'), findsOneWidget);

      await pump(
        tester,
        MnLines('Member P01', key: const Key('scaled'), style: LiType.moduleName, firstLine: MnLook.cardNameLine),
        textScale: 1.3,
      );
      expect(tester.getSize(find.byKey(const Key('scaled'))).height, moreOrLessEquals(1.3 * 49 / 2.625, epsilon: 0.01));
    });

    testWidgets('answers its intrinsic height, so an IntrinsicHeight row can be as tall as its tallest words', (
      tester,
    ) async {
      await pump(
        tester,
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: MnLines(
                  longHeadline,
                  style: MnType.headline,
                  firstLine: MnLook.cardLineLine,
                  pitch: MnLook.cardLinePitch,
                  maxLines: 2,
                ),
              ),
              const Expanded(
                child: ColoredBox(key: Key('beside'), color: LiLook.divider),
              ),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.byKey(const Key('beside'))).height, moreOrLessEquals(89 / 2.625, epsilon: 0.01));
    });
  });

  group('MnSuggestionCard', () {
    testWidgets('is as tall as LinkedIn\'s card: 255.6 dp with a one-line name and a two-line headline', (
      tester,
    ) async {
      await pump(
        tester,
        cardWidth(
          MnSuggestionCard(
            key: const Key('card'),
            name: 'Member P01',
            headline: longHeadline,
            reason: 'Based on your profile',
            onPill: () {},
            onDismiss: () {},
          ),
        ),
      );
      // 12.19 + 96 + 12.19 + 18.67 + 33.9 (head) + 12.19 + 14.1 + 12.19 + 32 + 12.19 (foot), as n13's dump.
      expect(tester.getSize(find.byKey(const Key('card'))).height, moreOrLessEquals(255.62, epsilon: 0.05));
      final card = tester.getRect(find.byKey(const Key('card')));
      final pill = tester.getRect(find.byType(MnPill));
      expect(pill.height, MnLook.pill);
      expect(pill.left - card.left, moreOrLessEquals(MnLook.cardPad, epsilon: 0.01));
      expect(card.right - pill.right, moreOrLessEquals(MnLook.cardPad, epsilon: 0.01));
      expect(card.bottom - pill.bottom, moreOrLessEquals(MnLook.cardPad, epsilon: 0.01));
      final photo = tester.getRect(find.byType(MnAvatar));
      expect(photo.top - card.top, moreOrLessEquals(MnLook.cardPhotoTop, epsilon: 0.01));
      expect(photo.center.dx, moreOrLessEquals(card.center.dx, epsilon: 0.01));
      expect(find.text('MP'), findsOneWidget, reason: 'no photo: the initials');
    });

    testWidgets('names the person in LinkedIn\'s screen-reader sentences and answers each tap', (tester) async {
      final handle = tester.ensureSemantics();
      var pill = 0;
      var dismissed = 0;
      var opened = 0;
      await pump(
        tester,
        cardWidth(
          MnSuggestionCard(
            name: 'Member P01',
            headline: 'Site lead',
            reason: 'Based on your profile',
            onPill: () => pill++,
            onDismiss: () => dismissed++,
            onOpen: () => opened++,
          ),
        ),
      );
      expect(find.bySemanticsLabel('Invite Member P01 to connect'), findsOneWidget);
      expect(find.bySemanticsLabel('Remove Member P01 as a suggestion'), findsOneWidget);
      expect(find.bySemanticsLabel('Member P01, Site lead'), findsOneWidget);
      await tester.tap(find.text('Connect'));
      await tester.tap(find.bySemanticsLabel('Remove Member P01 as a suggestion'));
      await tester.tap(find.text('Member P01'));
      expect((pill, dismissed, opened), (1, 1, 1));
      handle.dispose();
    });

    testWidgets('Pending says so with its clock, Connected is a state, and a busy pill ignores taps', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await pump(
        tester,
        Column(
          children: [
            cardWidth(MnSuggestionCard(name: 'Member P02', pill: MnPillKind.pending, onPill: () => taps++)),
            cardWidth(const MnSuggestionCard(name: 'Member P03', pill: MnPillKind.connected)),
            cardWidth(MnSuggestionCard(name: 'Member P04', pillBusy: true, onPill: () => taps++)),
          ],
        ),
      );
      expect(find.bySemanticsLabel('Invitation to Member P02 pending. Withdraw it'), findsOneWidget);
      expect(find.bySemanticsLabel('Connected with Member P03'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(MnPill).at(0), matching: find.byType(LiIcon)).evaluate().single.widget,
        isA<LiIcon>().having((i) => i.glyph, 'glyph', LiGlyph.clock),
      );
      await tester.tap(find.text('Pending'));
      await tester.tap(find.text('Connected'));
      await tester.tap(find.text('Connect'), warnIfMissed: false);
      expect(taps, 1, reason: 'Pending is pressed; Connected has no tap; the busy Connect waits');
      expect(tester.getSemantics(find.bySemanticsLabel('Connected with Member P03')).flagsCollection.isButton, isFalse);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Invite Member P04 to connect')).flagsCollection.isEnabled,
        ui.Tristate.isFalse,
      );
      handle.dispose();
    });

    testWidgets('a missing headline or reason leaves no line; a face, a place or a glyph may lead the reason', (
      tester,
    ) async {
      await pump(
        tester,
        Column(
          children: [
            cardWidth(const MnSuggestionCard(key: Key('bare'), name: 'Member P05')),
            cardWidth(
              const MnSuggestionCard(
                name: 'Member P06',
                reason: 'Member P07 is a mutual connection',
                reasonPhotoName: 'Member P07',
              ),
            ),
            cardWidth(
              const MnSuggestionCard(
                name: 'Member P08',
                reason: 'Mumbai Facilities Council',
                reasonMarkName: 'Mumbai Facilities Council',
              ),
            ),
            cardWidth(
              const MnSuggestionCard(name: 'Member P09', reason: 'Follows you', reasonGlyph: LiGlyph.followers),
            ),
          ],
        ),
      );
      // Head 108.19 + 12.19 + 18.67, foot 12.19 + 32 + 12.19.
      expect(tester.getSize(find.byKey(const Key('bare'))).height, moreOrLessEquals(195.43, epsilon: 0.05));
      expect(find.text('MP'), findsNWidgets(5), reason: 'four photos and the mutual connection\'s face');
      expect(find.text('M'), findsOneWidget, reason: 'the place\'s letter on its stand-in');
      expect(tester.widgetList<LiIcon>(find.byType(LiIcon)).where((i) => i.glyph == LiGlyph.followers), hasLength(1));
    });
  });

  group('MnCardRow and mnSuggestionGrid', () {
    testWidgets('two cards of different lengths stand equally tall, their reasons and pills on one line', (
      tester,
    ) async {
      await pump(
        tester,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: MnLook.side),
          child: MnCardRow(
            left: const MnSuggestionCard(key: Key('short'), name: 'Member P10', reason: 'Based on your profile'),
            right: MnSuggestionCard(
              key: const Key('long'),
              name: 'Member P11 with a name long enough for two lines',
              headline: longHeadline,
              reason: 'Based on your profile',
              onPill: () {},
            ),
          ),
        ),
      );
      final short = tester.getRect(find.byKey(const Key('short')));
      final long = tester.getRect(find.byKey(const Key('long')));
      expect(short.height, long.height);
      expect(short.width, long.width);
      expect(long.left - short.right, moreOrLessEquals(MnLook.cardGap, epsilon: 0.01));
      final pills = tester.getRect(find.byType(MnPill).first).top;
      expect(tester.getRect(find.byType(MnPill).last).top, pills);
      final reasons = find.text('Based on your profile');
      expect(tester.getRect(reasons.first).top, tester.getRect(reasons.last).top);
      // The long card: 108.19 + 12.19 + 38.86 + 33.9 + 12.19 + 14.1 + 12.19 + 32 + 12.19.
      expect(long.height, moreOrLessEquals(275.81, epsilon: 0.05));
    });

    testWidgets('lays an odd count out two by two, the last card alone at half the width', (tester) async {
      useLinkedInPhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                mnSuggestionGrid(
                  count: 3,
                  builder: (context, i) => MnSuggestionCard(key: Key('c$i'), name: 'Member P1$i'),
                ),
              ],
            ),
          ),
        ),
      );
      final first = tester.getRect(find.byKey(const Key('c0')));
      final second = tester.getRect(find.byKey(const Key('c1')));
      final third = tester.getRect(find.byKey(const Key('c2')));
      expect(first.left, moreOrLessEquals(MnLook.side, epsilon: 0.01));
      expect(liPhoneSize.width - second.right, moreOrLessEquals(MnLook.side, epsilon: 0.01));
      expect(third.top - first.bottom, moreOrLessEquals(MnLook.cardGap, epsilon: 0.01));
      expect(third.width, first.width);
      expect(third.left, first.left);
    });

    testWidgets('at text scale 1.3 on a 360 dp phone the cards still line up with nothing overflowing', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 800 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                mnSuggestionGrid(
                  count: 2,
                  builder: (context, i) => MnSuggestionCard(
                    key: Key('s$i'),
                    name: i == 0 ? 'Member P20' : 'Member P21 Facilities',
                    headline: i == 0 ? null : longHeadline,
                    reason: 'Member P22 and 3 other mutual connections',
                    reasonPhotoName: 'Member P22',
                    pill: i == 0 ? MnPillKind.pending : MnPillKind.connect,
                    onPill: () {},
                    onDismiss: () {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const Key('s0'))).height, tester.getSize(find.byKey(const Key('s1'))).height);
    });
  });

  group('MnPersonRow and MnAcceptedRow', () {
    testWidgets('a row with a two-line headline and a sub-line steps 96.8 dp, its words starting at 100.19', (
      tester,
    ) async {
      await pump(
        tester,
        Column(
          children: [
            MnPersonRow(
              key: const Key('row'),
              name: 'Member P30',
              degree: '2nd',
              headline: longHeadline,
              subLine: '12 mutual connections',
              trailing: MnPill(kind: MnPillKind.connect, onTap: () {}),
              divider: false,
            ),
          ],
        ),
      );
      expect(tester.getSize(find.byKey(const Key('row'))).height, moreOrLessEquals(96.8, epsilon: 0.1));
      expect(tester.getRect(find.text('Member P30')).left, moreOrLessEquals(MnLook.rowText, epsilon: 0.01));
      expect(find.text(' • 2nd'), findsOneWidget);
      final pill = tester.getRect(find.byType(MnPill));
      expect(liPhoneSize.width - pill.right, moreOrLessEquals(MnLook.listSide, epsilon: 0.01));
      final photo = tester.getRect(find.byType(MnAvatar));
      expect(photo.left, MnLook.listSide);
      // n19: every row's pill top stands 22.1 dp (58 px) under its photo's top, not centred on it (20 dp).
      expect(pill.top - photo.top, moreOrLessEquals(58 * LiLook.refPx, epsilon: 0.01));
    });

    testWidgets('every pill on a row stands where n19’s does; the answer circles stay centred on the photo', (
      tester,
    ) async {
      await pump(
        tester,
        Column(
          children: [
            for (final kind in [MnPillKind.message, MnPillKind.withdraw, MnPillKind.following])
              MnPersonRow(
                key: Key('row-${kind.name}'),
                name: 'Member P34',
                headline: 'Site lead',
                trailing: MnPill(key: Key('pill-${kind.name}'), kind: kind, onTap: () {}),
              ),
            MnAcceptedRow(
              key: const Key('accepted'),
              name: 'Member P35',
              sentence: 'You and Member P35 are now connected',
              onMessage: () {},
              messageKey: const Key('pill-accepted'),
            ),
            MnPersonRow(
              key: const Key('answers'),
              name: 'Member P36',
              headline: 'Site lead',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MnCircleButton(kind: MnCircleKind.ignore, semanticLabel: 'Ignore', onTap: () {}),
                  const SizedBox(width: MnLook.circleGap),
                  MnCircleButton(kind: MnCircleKind.accept, semanticLabel: 'Accept', onTap: () {}),
                ],
              ),
            ),
          ],
        ),
      );
      Rect photoOf(String row) =>
          tester.getRect(find.descendant(of: find.byKey(Key(row)), matching: find.byType(MnAvatar)));
      for (final (row, pill) in [
        ('row-message', 'pill-message'),
        ('row-withdraw', 'pill-withdraw'),
        ('row-following', 'pill-following'),
        ('accepted', 'pill-accepted'),
      ]) {
        final top = tester.getRect(find.byKey(Key(pill))).top - photoOf(row).top;
        expect(top, moreOrLessEquals(58 * LiLook.refPx, epsilon: 0.01), reason: row);
      }
      final circles = find.descendant(of: find.byKey(const Key('answers')), matching: find.byType(MnCircleButton));
      for (final circle in circles.evaluate()) {
        expect(tester.getRect(find.byWidget(circle.widget)).center.dy, photoOf('answers').center.dy);
      }
    });

    testWidgets('a row’s ⋮ is the groups’ member row’s: 17.1 dp of dots in a 48 dp box, centred where it was', (
      tester,
    ) async {
      await pump(
        tester,
        Column(
          children: [
            MnPersonRow(
              name: 'Member P37',
              headline: 'Facilities manager',
              subLine: 'Connected 2 weeks ago',
              trailing: MnPill(kind: MnPillKind.message, onTap: () {}),
              onMore: () {},
            ),
          ],
        ),
      );
      final dots = find.byWidgetPredicate((w) => w is LiIcon && w.glyph == LiGlyph.more);
      // LinkedIn's member-row ⋮ (LI-MEM §6.3): 4.2 x 17.1 dp of ink, LiGlyph.more's 12.95 dp of ink in 16 scaled up.
      expect(tester.getSize(dots).height, moreOrLessEquals(16 * 17.1 / 12.95, epsilon: 0.01));
      expect(tester.getSize(dots).height, PersonMoreButton.glyph);
      final button = find.byType(PersonMoreButton);
      expect(tester.getSize(button), const Size.square(48));
      // The dots' centre stays at x 387.43 dp (1017 px), where the 40 dp box 4 dp from the edge put it.
      expect(tester.getRect(dots).center.dx, moreOrLessEquals(liPhoneSize.width - 24, epsilon: 0.01));
      expect(tester.getRect(button).right, moreOrLessEquals(liPhoneSize.width, epsilon: 0.01));
      expect(
        tester.getRect(dots).center.dy,
        moreOrLessEquals(tester.getRect(find.byType(MnAvatar)).center.dy, epsilon: 0.01),
      );
    });

    testWidgets('the row, its answers and its more button are separate buttons for a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      final taps = <String>[];
      await pump(
        tester,
        Column(
          children: [
            MnPersonRow(
              name: 'Member P31',
              headline: 'Site lead',
              subLine: '3 days ago',
              note: 'We met at the Mumbai chapter meet.',
              onTap: () => taps.add('open'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MnCircleButton(
                    kind: MnCircleKind.ignore,
                    semanticLabel: 'Ignore Member P31\'s invitation',
                    onTap: () => taps.add('ignore'),
                  ),
                  const SizedBox(width: MnLook.circleGap),
                  MnCircleButton(
                    kind: MnCircleKind.accept,
                    semanticLabel: 'Accept Member P31\'s invitation',
                    onTap: () => taps.add('accept'),
                  ),
                ],
              ),
            ),
            MnPersonRow(name: 'Member P32', onMore: () => taps.add('more'), tinted: true),
            MnAcceptedRow(
              name: 'Member P33',
              sentence: 'You and Member P33 are now connected',
              onMessage: () => taps.add('message'),
            ),
          ],
        ),
      );
      expect(
        find.bySemanticsLabel('Member P31, Site lead, 3 days ago, We met at the Mumbai chapter meet.'),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsLabel('Ignore Member P31\'s invitation'));
      await tester.tap(find.bySemanticsLabel('Accept Member P31\'s invitation'));
      await tester.tap(find.bySemanticsLabel('More actions for Member P32'));
      await tester.tap(find.bySemanticsLabel('Message Member P33'));
      await tester.tap(find.text('Member P31'));
      expect(taps, ['ignore', 'accept', 'more', 'message', 'open']);
      final tinted = tester.widgetList<Material>(find.byType(Material)).where((m) => m.color == MnLook.tint);
      expect(tinted, hasLength(1));
      handle.dispose();
    });
  });

  group('titles, rows of places, tabs and the list header', () {
    testWidgets(
      'a section title is 43.34 dp (16 sp since 20 Dec 2026); with a tap it is a button ending in the arrow',
      (tester) async {
        final handle = tester.ensureSemantics();
        var opened = 0;
        await pump(
          tester,
          Column(
            children: [
              const MnSectionHeader(key: Key('plain'), title: 'People you may know'),
              MnSectionHeader(key: Key('open'), title: 'Invitations (3)', onTap: () => opened++),
            ],
          ),
        );
        expect(tester.getSize(find.byKey(const Key('plain'))).height, moreOrLessEquals(43.34, epsilon: 0.01));
        expect(find.descendant(of: find.byKey(const Key('plain')), matching: find.byType(LiIcon)), findsNothing);
        final arrow = tester.getRect(find.descendant(of: find.byKey(const Key('open')), matching: find.byType(LiIcon)));
        expect(liPhoneSize.width - arrow.right, moreOrLessEquals(MnLook.side, epsilon: 0.01));
        await tester.tap(find.bySemanticsLabel('Invitations (3)'));
        expect(opened, 1);
        handle.dispose();
      },
    );

    testWidgets('a row of places: 48 dp, its count grouped, said with its label', (tester) async {
      final handle = tester.ensureSemantics();
      var opened = 0;
      await pump(
        tester,
        Column(
          children: [
            MnNavRow(
              key: const Key('groups'),
              label: 'Groups',
              count: 1204,
              glyph: const LiIcon(LiGlyph.groupPeople),
              onTap: () => opened++,
            ),
            const MnNavRow(label: 'Events'),
          ],
        ),
      );
      expect(tester.getSize(find.byKey(const Key('groups'))).height, MnLook.navRow);
      expect(find.text('1,204'), findsOneWidget);
      expect(tester.getRect(find.text('Groups')).left, moreOrLessEquals(MnLook.navText, epsilon: 0.01));
      expect(tester.getRect(find.text('Events')).left, MnLook.listSide);
      await tester.tap(find.bySemanticsLabel('Groups, 1,204'));
      expect(opened, 1);
      handle.dispose();
    });

    testWidgets('tabs: at least 89.9 dp each, the chosen one selected, a tap answers its index', (tester) async {
      final handle = tester.ensureSemantics();
      final chosen = <int>[];
      await pump(
        tester,
        MnTabs(
          labels: const ['Received', 'Sent'],
          index: 1,
          onTap: chosen.add,
          tabKeys: const [Key('received'), Key('sent')],
        ),
      );
      expect(
        tester.getSize(find.byKey(const Key('received'))).width,
        moreOrLessEquals(MnLook.tabMinWidth, epsilon: 0.01),
      );
      expect(tester.getSize(find.byKey(const Key('sent'))).height, MnLook.tabRow);
      expect(tester.getSemantics(find.byKey(const Key('sent'))).flagsCollection.isSelected, ui.Tristate.isTrue);
      expect(tester.getSemantics(find.byKey(const Key('received'))).flagsCollection.isSelected, ui.Tristate.isFalse);
      await tester.tap(find.text('Received'));
      expect(chosen, [0]);
      handle.dispose();
    });

    testWidgets('the list header: 50.67 dp and a hairline, its glyphs flush with the end', (tester) async {
      final handle = tester.ensureSemantics();
      final taps = <String>[];
      await pump(
        tester,
        MnListHeader(
          key: const Key('header'),
          text: '12 connections',
          onSearch: () => taps.add('search'),
          onSort: () => taps.add('sort'),
        ),
      );
      expect(
        tester.getSize(find.byKey(const Key('header'))).height,
        moreOrLessEquals(MnLook.headerRow + LiLook.hairline, epsilon: 0.01),
      );
      final icons = tester.widgetList<LiIcon>(find.byType(LiIcon)).toList();
      expect(icons.map((i) => i.glyph), [LiGlyph.search, LiGlyph.filters]);
      final sort = tester.getRect(find.byType(LiIcon).last);
      expect(liPhoneSize.width - sort.center.dx, moreOrLessEquals(16, epsilon: 0.01));
      await tester.tap(find.bySemanticsLabel('Search connections'));
      await tester.tap(find.bySemanticsLabel('Sort by'));
      expect(taps, ['search', 'sort']);
      handle.dispose();
    });
  });

  group('empty, loading, error', () {
    testWidgets('the empty state draws its picture, title, words and action', (tester) async {
      var acted = 0;
      await pump(
        tester,
        MnEmptyState(
          title: 'No sent invitations',
          body: 'People you invite to connect show here until they answer.',
          action: TextButton(onPressed: () => acted++, child: const Text('Find people')),
        ),
      );
      expect(find.text('No sent invitations'), findsOneWidget);
      expect(find.text('People you invite to connect show here until they answer.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mn-empty-action')));
      expect(acted, 1);
      final art = tester.getRect(find.byType(SizedBox).first);
      expect(art.width, greaterThan(0));
    });

    testWidgets('the groups’ picture fills its 128 dp box, as LinkedIn’s does (n19, n20, n01: 336 x 336 px of ink)', (
      tester,
    ) async {
      for (final art in [null, const GroupIllustration(GroupArtKind.invited, size: MnLook.emptyArt)]) {
        await pump(tester, MnEmptyState(title: 'No sent invitations', art: art));
        final box = tester.getRect(find.byKey(const ValueKey('mn-empty-art')));
        // A global rect carries floating noise (its corners are placed separately), so sizes are compared closely.
        expect(box.width, moreOrLessEquals(MnLook.emptyArt, epsilon: 0.01));
        expect(box.height, moreOrLessEquals(MnLook.emptyArt, epsilon: 0.01));
        expect(box.center.dx, moreOrLessEquals(liPhoneSize.width / 2, epsilon: 0.01));
        // The drawing is 160 x 120 units, fitted whole in its square, and stands on a shadow from x 24 to x 136 whose
        // foot is at y 112: the shadow spans the box and stands on its foot.
        final picture = tester.getRect(find.byType(GroupIllustration));
        final unit = picture.width / 160;
        final canvasTop = picture.top + (picture.height - 120 * unit) / 2;
        expect(picture.left + 24 * unit, moreOrLessEquals(box.left, epsilon: 0.01));
        expect(picture.left + 136 * unit, moreOrLessEquals(box.right, epsilon: 0.01));
        expect(canvasTop + 112 * unit, moreOrLessEquals(box.bottom, epsilon: 0.01));
        // The title stays where it was: the frame that sets its baseline 142 px down starts at the box's foot, and
        // nothing of the drawing pushes it.
        final frame = tester.getRect(
          find.ancestor(of: find.text('No sent invitations'), matching: find.byType(Baseline)),
        );
        expect(frame.top, moreOrLessEquals(box.bottom, epsilon: 0.01));
        expect(tester.widget<Baseline>(find.byType(Baseline)).baseline, MnLook.emptyTitleBaseline);
      }
    });

    testWidgets('a picture of the screen’s own is drawn as given, in the whole box', (tester) async {
      await pump(
        tester,
        const MnEmptyState(
          title: 'Nothing here',
          art: SizedBox.square(key: Key('own'), dimension: 64),
        ),
      );
      // It is the screen's to draw: it gets the whole box, as before.
      final box = tester.getRect(find.byKey(const ValueKey('mn-empty-art')));
      expect(tester.getRect(find.byKey(const Key('own'))), rectMoreOrLessEquals(box, epsilon: 0.01));
    });

    testWidgets('a failed page offers Try again; a loading row holds the spinner', (tester) async {
      var retried = 0;
      await pump(
        tester,
        Column(
          children: [
            MnErrorRow(message: 'We could not load your connections.', onRetry: () => retried++),
            const MnLoadingRow(),
          ],
        ),
      );
      await tester.tap(find.text('Try again'));
      expect(retried, 1);
      expect(find.byKey(const ValueKey('li-spinner')), findsOneWidget);
    });
  });

  test('initials are the first letters of the first and last words', () {
    expect(MnAvatar.initialsOf('Member P01'), 'MP');
    expect(MnAvatar.initialsOf('  asha  '), 'A');
    expect(MnAvatar.initialsOf('Asha Rao Menon'), 'AM');
    expect(MnAvatar.initialsOf(''), '?');
  });

  test('every pill kind has its words, and the actions are the blue ones', () {
    expect(MnPillKind.values.map((k) => k.label), [
      'Connect',
      'Pending',
      'Connected',
      'Message',
      'Follow',
      'Following',
      'Withdraw',
    ]);
    expect(MnPillKind.values.where((k) => !k.grey), [MnPillKind.connect, MnPillKind.follow]);
    expect(MnSuggestionCard.pillSentence(MnPillKind.connect, 'Member P01'), 'Invite Member P01 to connect');
  });

  testWidgets('the render box of words answers dry layout as it lays out', (tester) async {
    await pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          child: MnLines(
            longHeadline,
            key: const Key('dry'),
            style: MnType.headline,
            firstLine: MnLook.rowLineLine,
            pitch: MnLook.rowLinePitch,
            maxLines: 2,
          ),
        ),
      ),
    );
    final box = tester.renderObject<RenderBox>(find.byKey(const Key('dry')));
    expect(box.getDryLayout(const BoxConstraints(maxWidth: 200)).height, box.size.height);
  });
}
