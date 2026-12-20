import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_colors.dart';
import 'package:icr_mobile/features/mentor_desk/desk_people_tabs.dart' show DeskEarningsTab, DeskReviewsTab;
import 'package:icr_mobile/features/mentor_desk/desk_setup_tabs.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_controller.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_models.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';

import 'helpers/fonts.dart';
import 'mentor_desk_fakes.dart';
import 'mentoring_fakes.dart';

final _now = DateTime(2026, 10, 26, 10);

Future<void> tapText(WidgetTester tester, String text, {int index = 0}) async {
  final f = find.text(text).at(index);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

Finder inCard(String key, String text) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));

Future<void> tapIn(WidgetTester tester, String key, String text) async {
  final f = inCard(key, text);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => mentoringNow = () => _now);
  tearDown(() => mentoringNow = DateTime.now);

  group('the desk\'s own rules', () {
    test('weekly windows are checked as the API checks them', () {
      const mon = 1;
      expect(hoursProblem(const []), isNull);
      expect(hoursProblem(const [WeeklyBlock(weekday: mon, startMin: 600, endMin: 720)]), isNull);
      expect(
        hoursProblem(const [WeeklyBlock(weekday: mon, startMin: 720, endMin: 720)]),
        'Each window must end after it starts.',
      );
      expect(
        hoursProblem(const [WeeklyBlock(weekday: mon, startMin: 800, endMin: 700)]),
        'Each window must end after it starts.',
      );
      expect(
        hoursProblem(const [
          WeeklyBlock(weekday: mon, startMin: 600, endMin: 720),
          WeeklyBlock(weekday: mon, startMin: 700, endMin: 800),
        ]),
        'Windows on the same day must not overlap.',
      );
      expect(
        hoursProblem(const [
          WeeklyBlock(weekday: mon, startMin: 600, endMin: 720),
          WeeklyBlock(weekday: mon, startMin: 720, endMin: 800),
        ]),
        isNull,
        reason: 'back to back is not an overlap',
      );
      expect(
        hoursProblem(const [
          WeeklyBlock(weekday: mon, startMin: 600, endMin: 720),
          WeeklyBlock(weekday: 2, startMin: 600, endMin: 720),
        ]),
        isNull,
        reason: 'the same hours on another day are fine',
      );
      final tooMany = [
        for (var i = 0; i < 22; i++)
          WeeklyBlock(weekday: i % 7, startMin: 60 * (i ~/ 7) * 3, endMin: 60 * (i ~/ 7) * 3 + 30),
      ];
      expect(hoursProblem(tooMany), 'You can keep at most 21 windows.');
    });

    test('a bio typed as plain text is sent as escaped paragraphs', () {
      expect(bioToHtml('One.\n\nTwo & <three>.'), '<p>One.</p><p>Two &amp; &lt;three&gt;.</p>');
      expect(bioToHtml('   '), '');
    });

    test('minutes read as the clock', () {
      expect(hm(1080), '18:00');
      expect(hm(605), '10:05');
      const b = WeeklyBlock(weekday: 2, startMin: 1080, endMin: 1230);
      expect(b.span, '18:00 to 20:30');
      expect(weekdayNames[b.weekday], 'Tuesday');
    });

    test('the gate tells no profile from a profile in review from the desk', () async {
      Future<DeskGate> gate(DeskWorld w) async {
        final c = MentorDeskController(MentorDeskRepository(api: w.api().client()), nowFn: () => _now);
        await c.dashboard.load();
        final g = c.gate;
        c.dispose();
        return g;
      }

      expect(await gate(DeskWorld(hasProfile: false)), DeskGate.noProfile);
      expect(await gate(DeskWorld(status: 'PENDING')), DeskGate.notLive);
      expect(await gate(DeskWorld(status: 'DRAFT')), DeskGate.notLive);
      expect(await gate(DeskWorld(status: 'REJECTED')), DeskGate.notLive);
      expect(await gate(DeskWorld()), DeskGate.ready);
      expect(await gate(DeskWorld(status: 'PAUSED')), DeskGate.ready);
    });
  });

  // The tab read "Hours" until 7 Dec 2026; it is Availability, the website's name (decision 11). My Mentoring's Settings
  // took its place, and the Dashboard's Settings', on 10 Dec 2026 (the website's MentorSettings); both are read here on
  // their own, as their rules and pieces are the new tab's.
  group('Availability', () {
    testWidgets('shows the week in the mentor\'s own timezone, Monday first', (tester) async {
      await pumpDeskTab(tester, DeskWorld(), DeskTab.availability);
      expect(find.textContaining('in Asia/Kolkata'), findsOneWidget);
      for (final d in [1, 2, 3, 4, 5, 6, 0]) {
        expect(find.byKey(ValueKey('day-$d')), findsOneWidget);
      }
      expect(find.text('18:00 to 20:30'), findsNWidgets(2));
      expect(find.text('10:00 to 13:00'), findsOneWidget);
      expect(find.text('Not available'), findsNWidgets(4));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('day-1'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('day-0'))).dy),
      );
      expect(
        tester.widget<SolidButton>(find.widgetWithText(SolidButton, 'Save Hours')).onPressed,
        isNull,
        reason: 'nothing changed',
      );
    });

    testWidgets('a window is added on several days at once, and the API gets the whole week, replaced', (tester) async {
      final w = DeskWorld();
      final (api, _) = await pumpDeskTab(tester, w, DeskTab.availability);
      await tapKey(tester, 'add-window');
      await tester.tap(find.text('Add Window'));
      await tester.pump();
      expect(find.text('Select at least one day.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pick-day-1')));
      await tester.tap(find.byKey(const ValueKey('pick-day-3')));
      await tester.pump();
      await tester.tap(find.text('Add Window'));
      await settle(tester);
      expect(find.byKey(const ValueKey('window-1-1080-1200')), findsOneWidget);
      expect(find.byKey(const ValueKey('window-3-1080-1200')), findsOneWidget);
      await tester.tap(find.text('Save Hours'));
      await settle(tester);
      expect(api.bodyOf('PUT /mentorship/mentors/me/availability'), {
        'blocks': [
          {'weekday': 1, 'startMin': 1080, 'endMin': 1200},
          {'weekday': 2, 'startMin': 1080, 'endMin': 1230},
          {'weekday': 3, 'startMin': 1080, 'endMin': 1200},
          {'weekday': 4, 'startMin': 1080, 'endMin': 1230},
          {'weekday': 6, 'startMin': 600, 'endMin': 780},
        ],
      });
      expect(find.text('Hours saved.'), findsOneWidget);
      expect(w.blocks, hasLength(5));
    });

    testWidgets('a window on top of another is refused before it is added', (tester) async {
      await pumpDeskTab(tester, DeskWorld(), DeskTab.availability);
      await tapKey(tester, 'add-window');
      await tester.tap(find.byKey(const ValueKey('pick-day-2')));
      await tester.pump();
      await tester.tap(find.text('Add Window'));
      await tester.pump();
      expect(find.text('Windows on the same day must not overlap.'), findsOneWidget);
      expect(find.text('Add Hours'), findsWidgets);
    });

    testWidgets('a window is removed, saved, and Discard puts the saved week back', (tester) async {
      final (api, _) = await pumpDeskTab(tester, DeskWorld(), DeskTab.availability);
      await tester.tap(find.byTooltip('Remove Tuesday 18:00 to 20:30'));
      await tester.pump();
      expect(find.byKey(const ValueKey('window-2-1080-1230')), findsNothing);
      await tapText(tester, 'Discard');
      expect(find.byKey(const ValueKey('window-2-1080-1230')), findsOneWidget);
      await tester.tap(find.byTooltip('Remove Tuesday 18:00 to 20:30'));
      await tester.pump();
      await tester.tap(find.text('Save Hours'));
      await settle(tester);
      final sent = ((api.bodyOf('PUT /mentorship/mentors/me/availability') as Map)['blocks'] as List).cast<Map>();
      expect(sent.map((b) => b['weekday']), [4, 6]);
    });

    testWidgets('an API refusal on save is shown and the edit is kept', (tester) async {
      final (_, _) = await pumpDeskTab(
        tester,
        DeskWorld(),
        DeskTab.availability,
        extra: {'PUT /mentorship/mentors/me/availability': (_) => refuse('Each window must end after it starts.')},
      );
      await tester.tap(find.byTooltip('Remove Tuesday 18:00 to 20:30'));
      await tester.pump();
      await tester.tap(find.text('Save Hours'));
      await settle(tester);
      expect(find.text('Each window must end after it starts.'), findsOneWidget);
      expect(find.byKey(const ValueKey('window-2-1080-1230')), findsNothing, reason: 'the edit stays');
    });

    testWidgets('with no hours the tab says members can still ask for a time', (tester) async {
      final w = DeskWorld()..blocks = [];
      await pumpDeskTab(tester, w, DeskTab.availability);
      expect(find.textContaining('No hours set.'), findsOneWidget);
    });
  });

  group('Settings', () {
    testWidgets('only what changed is sent, and a bio left alone keeps its formatting', (tester) async {
      final w = DeskWorld();
      final (api, _) = await pumpDeskTab(tester, w, DeskTab.settings);
      expect(find.byKey(const ValueKey('capacity-value')), findsNothing, reason: 'no mentee limit since 27 Oct');
      await tapKey(tester, 'mode-IN_PERSON');
      await tapKey(tester, 'cadence-MONTHLY');
      await tester.enterText(find.byKey(const ValueKey('timezone')), 'Asia/Dubai');
      await tester.enterText(find.byKey(const ValueKey('standing-link')), 'meet.google.com/new-room');
      expect(find.text('My Time Zone'), findsOneWidget);
      expect(find.text('My Standing Meeting Link'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('availability-note')), 'Weekday evenings');
      await tapText(tester, 'Save Settings');
      expect(api.bodyOf('PUT /mentorship/mentors/me'), {
        'preferredModes': ['VIDEO', 'PHONE', 'IN_PERSON'],
        'cadence': 'MONTHLY',
        'timezone': 'Asia/Dubai',
        'meetingLink': 'https://meet.google.com/new-room',
        'availabilityNote': 'Weekday evenings',
      });
      expect(find.text('Saved.'), findsOneWidget);
      expect(w.bioHtml, '<p>Nine years running facilities for large campuses.</p>');
    });

    testWidgets('a bio that was edited is sent as escaped paragraphs', (tester) async {
      final (api, _) = await pumpDeskTab(tester, DeskWorld(), DeskTab.settings);
      await tester.enterText(find.byKey(const ValueKey('bio')), 'I help people grow.\n\nSites & portfolios');
      await tapText(tester, 'Save Settings');
      expect(api.bodyOf('PUT /mentorship/mentors/me'), {
        'bioHtml': '<p>I help people grow.</p><p>Sites &amp; portfolios</p>',
      });
    });

    testWidgets('saving with nothing changed sends nothing', (tester) async {
      final (api, _) = await pumpDeskTab(tester, DeskWorld(), DeskTab.settings);
      await tapText(tester, 'Save Settings');
      expect(api.count('PUT /mentorship/mentors/me'), 0);
    });

    testWidgets('the form checks what the API checks, before it sends', (tester) async {
      final (api, _) = await pumpDeskTab(tester, DeskWorld(), DeskTab.settings);
      await tapKey(tester, 'mode-VIDEO');
      await tapKey(tester, 'mode-PHONE');
      await tapText(tester, 'Save Settings');
      expect(find.text('Select at least one meeting mode.'), findsOneWidget);
      await tapKey(tester, 'mode-VIDEO');
      await tester.enterText(find.byKey(const ValueKey('standing-link')), 'not a link');
      await tapText(tester, 'Save Settings');
      expect(find.textContaining('Enter a full web address'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('standing-link')), 'meet.google.com/ok-room');
      await tester.enterText(find.byKey(const ValueKey('timezone')), '');
      await tapText(tester, 'Save Settings');
      expect(find.text('Enter your time zone, for example Asia/Kolkata.'), findsOneWidget);
      expect(api.count('PUT /mentorship/mentors/me'), 0);
    });

    testWidgets('a standing link can be cleared', (tester) async {
      final (api, _) = await pumpDeskTab(tester, DeskWorld(), DeskTab.settings);
      await tester.enterText(find.byKey(const ValueKey('standing-link')), '');
      await tapText(tester, 'Save Settings');
      expect(api.bodyOf('PUT /mentorship/mentors/me'), {'meetingLink': ''});
    });

    testWidgets('an API refusal keeps what was typed', (tester) async {
      final (_, _) = await pumpDeskTab(
        tester,
        DeskWorld(),
        DeskTab.settings,
        extra: {'PUT /mentorship/mentors/me': (_) => refuse('That note is too long.')},
      );
      await tester.enterText(find.byKey(const ValueKey('availability-note')), 'Evenings');
      await tapText(tester, 'Save Settings');
      expect(find.text('That note is too long.'), findsOneWidget);
      expect(find.text('Evenings'), findsOneWidget);
    });
  });

  group('Earnings', () {
    testWidgets('DC1-8: the statement first, then what awaits settlement and what was settled, in the website\'s '
        'words, and changes nothing', (tester) async {
      await pumpDesk(tester, DeskWorld(), tab: DeskTab.earnings);
      expect(find.text('₹8,796'), findsOneWidget);
      expect(find.text('Awaiting Settlement'), findsOneWidget);
      expect(find.text('₹1,997.60'), findsOneWidget);
      expect(find.text('Settled to You'), findsOneWidget);
      expect(find.text('Awaiting Payout'), findsNothing);
      expect(find.text('Paid Out'), findsNothing);
      expect(find.text('₹1,199.20'), findsOneWidget);
      expect(find.text('Facilities leadership strategy session'), findsOneWidget);
      expect(find.text('Meera Nair · 23 Oct · awaiting settlement'), findsOneWidget);
      expect(find.text('Monthly leadership coaching'), findsOneWidget);
      expect(find.text('Meera Nair · 16 Oct · settled 21 Oct (NEFT-DEMO-0042)'), findsOneWidget);
      // The website's order on a phone: the statement's lines, then the two figures under them.
      final firstLine = tester.getTopLeft(find.byKey(const ValueKey('earning-led-1'))).dy;
      final lastLine = tester.getBottomLeft(find.byKey(const ValueKey('earning-led-2'))).dy;
      final figures = tester.getTopLeft(find.text('₹8,796')).dy;
      expect(firstLine, lessThan(figures));
      expect(lastLine, lessThanOrEqualTo(figures));
      // Nothing here moves money: no button of its own but the note's way to Mentor Engagements.
      expect(find.descendant(of: find.byType(DeskEarningsTab), matching: find.byType(SolidButton)), findsNothing);
      final quiet = tester.widgetList<QuietButton>(
        find.descendant(of: find.byType(DeskEarningsTab), matching: find.byType(QuietButton)),
      );
      expect(quiet.map((b) => b.label), everyElement('Open Engagements'));
    });

    testWidgets('RL-1: a refund reads as a refund reversal, its amount and the figure with a minus sign, in red', (
      tester,
    ) async {
      final w = DeskWorld()
        ..earnings = {
          'unsettledPaisa': -119920,
          'settledPaisa': 119920,
          'entries': [
            {
              'id': 'led-rev',
              'kind': 'REFUND_REVERSAL',
              'amountPaisa': -119920,
              'purchaseId': 'p-ended',
              'subscriptionId': null,
              'settledAt': null,
              'settlementRef': null,
              'createdAt': iso(DateTime(2026, 10, 24)),
            },
            {
              'id': 'led-1',
              'kind': 'EARNING',
              'amountPaisa': 119920,
              'purchaseId': 'p-ended',
              'subscriptionId': null,
              'settledAt': iso(DateTime(2026, 10, 21)),
              'settlementRef': 'NEFT-DEMO-0042',
              'createdAt': iso(DateTime(2026, 10, 16)),
            },
          ],
        };
      await pumpDesk(tester, w, tab: DeskTab.earnings);
      final reversal = find.byKey(const ValueKey('earning-led-rev'));
      expect(
        find.descendant(of: reversal, matching: find.text('Facilities leadership strategy session')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: reversal, matching: find.textContaining('Refund reversal · Meera Nair · 24 Oct · ')),
        findsOneWidget,
      );
      final amount = find.descendant(of: reversal, matching: find.text('−₹1,199.20'));
      expect(amount, findsOneWidget);
      expect(tester.widget<Text>(amount).style?.color, AppColors.error);
      // The sale itself stays a sale: no reversal words, its amount as it was, in the ordinary ink.
      final sale = find.byKey(const ValueKey('earning-led-1'));
      expect(find.descendant(of: sale, matching: find.textContaining('Refund reversal')), findsNothing);
      final saleAmount = find.descendant(of: sale, matching: find.text('₹1,199.20'));
      expect(saleAmount, findsOneWidget);
      expect(tester.widget<Text>(saleAmount).style?.color, isNot(AppColors.error));
      // What awaits settlement went below nothing: the figure carries the same minus sign, and no amount is garbled.
      expect(find.text('−₹1,199.20'), findsNWidgets(2));
      expect(find.textContaining('₹-'), findsNothing);
    });

    testWidgets('RL-4: no sentence says the page could be edited somewhere else', (tester) async {
      await pumpDesk(tester, DeskWorld(), tab: DeskTab.earnings);
      expect(find.textContaining('cannot be edited'), findsNothing);
      expect(find.textContaining('This page'), findsNothing);
    });

    testWidgets('RL-4: a mentor with no sales yet is told a sale appears once it is fulfilled, not as it is sold', (
      tester,
    ) async {
      final w = DeskWorld()..earnings = {'unsettledPaisa': 0, 'settledPaisa': 0, 'entries': <Object?>[]};
      await pumpDesk(tester, w, tab: DeskTab.earnings);
      expect(find.text('No Earnings Yet'), findsOneWidget);
      expect(
        find.text(
          'Each paid sale appears here once it is fulfilled: a session held, a resource bought, or a programme or plan '
          'paid for. A refund appears as a reversal.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('as they are sold'), findsNothing);
    });

    testWidgets('RL-5: the list is headed "Statement", the website\'s name; the open tab is not named again', (
      tester,
    ) async {
      await pumpDesk(tester, DeskWorld(), tab: DeskTab.earnings);
      expect(find.descendant(of: find.byType(DeskEarningsTab), matching: find.text('Earnings')), findsNothing);
      expect(find.text('Statement'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Statement')).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('earning-led-1'))).dy),
      );
      // With no line yet, the heading still says what the list is, over the empty note.
      final empty = DeskWorld()..earnings = {'unsettledPaisa': 0, 'settledPaisa': 0, 'entries': <Object?>[]};
      await pumpDesk(tester, empty, tab: DeskTab.earnings);
      expect(find.descendant(of: find.byType(DeskEarningsTab), matching: find.text('Earnings')), findsNothing);
      expect(find.text('Statement'), findsOneWidget);
    });

    testWidgets('G2a-settlement: under the figures, the website\'s notes: how ICR pays, and how settlement works with '
        'the standard fee', (tester) async {
      await pumpDesk(tester, DeskWorld(), tab: DeskTab.earnings);
      const pays = 'ICR collects payments and transfers your share monthly. Figures are shown after the platform fee.';
      expect(find.text(pays), findsOneWidget);
      expect(find.text('How Settlement Works'), findsOneWidget);
      expect(
        find.text(
          'A sale is credited once it is fulfilled: a session held, a consultation delivered, a resource purchased, '
          'the final day of a seat recorded, or a term paid. The 20% platform fee is deducted from your share. A '
          'refund reverses the credit. ICR settles outstanding earnings monthly by bank transfer and records the '
          'reference here.',
        ),
        findsOneWidget,
      );
      // The website's order: the figures, their note, then how settlement works.
      final figures = tester.getTopLeft(find.text('₹8,796')).dy;
      final note = tester.getTopLeft(find.text(pays)).dy;
      final how = tester.getTopLeft(find.text('How Settlement Works')).dy;
      expect(figures, lessThan(note));
      expect(note, lessThan(how));
    });

    testWidgets('G2a-settlement: the fee is the mentor\'s own, less what their plan takes off (the website\'s '
        'useMentorFeeBps)', (tester) async {
      final (api, _) = await pumpDesk(
        tester,
        DeskWorld(),
        tab: DeskTab.earnings,
        extra: {
          'GET /subscriptions/entitlements': (_) => {
            'benefits': {
              'mentorship.feeReduction': {'kind': 'DISCOUNT', 'bps': 250},
            },
          },
        },
      );
      expect(find.textContaining('The 17.5% platform fee is deducted from your share.'), findsOneWidget);
      expect(api.count('GET /subscriptions/entitlements'), 1);
    });

    testWidgets('a failed read says why and Try again reads it again', (tester) async {
      var fail = true;
      final w = DeskWorld();
      final (api, _) = await pumpDesk(
        tester,
        w,
        tab: DeskTab.earnings,
        extra: {
          'GET /mentor-services/mine/earnings': (_) =>
              fail ? refuse('Earnings are unavailable.', status: 500) : w.earnings,
        },
      );
      expect(find.text('Unable to Load My Earnings'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try Again'));
      await settle(tester);
      expect(find.text('₹8,796'), findsOneWidget);
      expect(api.count('GET /mentor-services/mine/earnings'), 2);
    });
  });

  group('Reviews', () {
    testWidgets('lists the anonymous ratings from mentees and the reviews of what the mentor sells', (tester) async {
      await pumpDesk(tester, DeskWorld(), tab: DeskTab.reviews);
      expect(find.text('FROM MY MENTEES'), findsOneWidget);
      expect(find.text('ON MY OFFERINGS'), findsOneWidget);
      expect(find.text('Rating'), findsOneWidget);
      expect(find.text('4.8'), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
      expect(find.text('Anand asked the questions I had been avoiding.'), findsOneWidget);
      expect(find.text('Anonymous mentee'), findsNWidgets(2));
      expect(find.text('Worth every rupee.'), findsOneWidget);
      expect(find.text('Tanvi Joshi'), findsOneWidget);
      expect(find.text('Facilities leadership strategy session'), findsOneWidget);
      expect(find.descendant(of: find.byType(DeskReviewsTab), matching: find.byType(SolidButton)), findsNothing);
    });

    testWidgets('with none yet, each list says so', (tester) async {
      final w = DeskWorld()
        ..feedback = []
        ..serviceReviews = {'svc-strategy': [], 'svc-kit': []};
      await pumpDesk(tester, w, tab: DeskTab.reviews);
      expect(find.textContaining('No mentee has rated a mentorship with you yet'), findsOneWidget);
      expect(find.text('No reviews of your sessions or resources yet.'), findsOneWidget);
    });
  });
}
