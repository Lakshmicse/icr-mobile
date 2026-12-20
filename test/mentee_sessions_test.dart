import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship/mentor_saves.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/mentee_side/mentee_sessions_screen.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart' show CalendarItem, CalendarKind;
import 'package:icr_mobile/features/mentorship_my/sessions/mentoring_calendar.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/side_rows.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/mentee_side_world.dart';
import 'helpers/my_mentoring_hub.dart';

/// My Mentoring Sessions (contract §4; the approved design 07–11), a tab of My Mentoring since 10 Dec 2026: the frame,
/// the opening tab, a named purchase, each tab's rows, groups, folds, empty and error words, the page's ⋯, and Saved
/// Mentors and Reports, which left the side's ⋯ for the page's row.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Future<(FakeApi, LinkRecorder, MenteeSideWorld)> pump(
    WidgetTester tester, {
    MenteeSideWorld? world,
    MenteeTab? tab,
    String? focus,
    Map<String, Reply> extra = const {},
    double height = 6000,
  }) async {
    final w = world ?? MenteeSideWorld();
    final api = w.api(extra: extra);
    tester.view.physicalSize = Size(822, height);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final rec = LinkRecorder();
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: api.client(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: menteeSessionsPage(api, rec, tab: tab, focus: focus),
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
    return (api, rec, w);
  }

  Finder inRow(String key, String text) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));

  Future<void> select(WidgetTester tester, MenteeTab tab) async {
    await tester.tap(find.descendant(of: find.byType(SegmentTabs), matching: find.textContaining(tab.label)));
    await settle(tester);
    await settle(tester);
  }

  int selected(WidgetTester tester) => tester.widget<SegmentTabs>(find.byType(SegmentTabs)).selected;

  Color? tint(WidgetTester tester, String key) => tester.widget<MentoringCard>(find.byKey(ValueKey(key))).tint;

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f.first).dy;

  /// The side's own Find a Mentor (the page's header card offers one too).
  Finder bodyFindMentor() =>
      find.descendant(of: find.byType(MenteeSessionsScreen), matching: find.text('Find a Mentor'));

  group('the frame', () {
    testWidgets('My Mentoring on its Mentoring Sessions tab, counted; the caption, five tabs with the Requests badge; '
        'it opens on Mentors', (tester) async {
      await pump(tester);
      expect(find.text('My Mentoring'), findsOneWidget);
      expect(openHubTabOf(tester), HubTab.purchases);
      // The tab counts what waits on a reply (the website's pendingOutgoing): the request to Aarav, the time Bhavna
      // set and the 1:1 Hema has not answered.
      expect(
        find.descendant(of: find.byKey(const ValueKey('hub-badge-purchases')), matching: find.text('3')),
        findsOneWidget,
      );
      expect(find.text(menteeSideTitle), findsNothing, reason: 'the tab is named in the row, not over the body');
      expect(find.text(menteeSideCaption), findsOneWidget);
      final tabs = tester.widget<SegmentTabs>(find.byType(SegmentTabs));
      expect(tabs.labels, ['Mentors', 'Upcoming', 'Past', 'Requests', 'Goals']);
      // The badge counts what waits on the member: the time Bhavna set (not the requests waiting on mentors).
      expect(tabs.badges, [0, 0, 0, 1, 0]);
      expect(selected(tester), MenteeTab.mentors.index);
      // The calendar is a tab of the page; ⋯ holds Certificates.
      expect(find.byKey(const ValueKey('side-calendar')), findsNothing);
      expect(hubTabFinder(HubTab.calendar), findsOneWidget);
      expect(find.byKey(const ValueKey('side-more')), findsOneWidget);
    });

    testWidgets('the Calendar tab shows both sides; a call bought, opened there, is rung on Mentoring Sessions', (
      tester,
    ) async {
      await pump(tester);
      await openHubTab(tester, HubTab.calendar);
      final calendar = tester.widget<MentoringCalendarScreen>(find.byType(MentoringCalendarScreen));
      expect(calendar.side, isNull, reason: 'both sides, as the website\'s calendar tab');
      calendar.onOpenOwnCall!(
        CalendarItem(
          kind: CalendarKind.booking,
          id: 'b-lease',
          title: 'Lease Abstract Review',
          at: designDay(11, 17),
          durationMin: 30,
          status: 'SCHEDULED',
          purchaseId: 'p-lease',
          side: MentoringSide.mentee,
        ),
      );
      await settle(tester);
      await settle(tester);
      expect(openHubTabOf(tester), HubTab.purchases);
      expect(selected(tester), MenteeTab.mentors.index);
      expect(tint(tester, 'purchase-p-lease'), MentoringColors.focus);
    });

    testWidgets('a given tab opens as given', (tester) async {
      await pump(tester, tab: MenteeTab.goals);
      expect(selected(tester), MenteeTab.goals.index);
      expect(find.text('Development Goals'), findsOneWidget);
    });

    testWidgets('a member with no mentor and nothing bought still gets the screen, on Mentors', (tester) async {
      final w = MenteeSideWorld()
        ..pairings = []
        ..purchases = []
        ..terms = []
        ..seats = []
        ..recommended = [];
      final (_, rec, _) = await pump(tester, world: w);
      expect(selected(tester), MenteeTab.mentors.index);
      expect(find.text('No Mentors Yet'), findsOneWidget);
      expect(
        find.text('Once a mentor accepts your request, they will appear here with your next session.'),
        findsOneWidget,
      );
      expect(find.text('Action Needed'), findsNothing);
      expect(find.text('Active'), findsNothing);
      expect(find.text('Find Another Mentor'), findsNothing);
      await tester.tap(bodyFindMentor());
      expect(rec.opened, ['directory']);
    });
  });

  group('a named purchase', () {
    testWidgets('a session request opens Requests and rings its row', (tester) async {
      await pump(tester, focus: 'p-contract');
      expect(selected(tester), MenteeTab.requests.index);
      expect(tint(tester, 'sreq-p-contract'), MentoringColors.focus);
      expect(tint(tester, 'sreq-p-interview'), isNull);
    });

    testWidgets('one folded under Earlier opens the fold', (tester) async {
      await pump(tester, focus: 'p-audit');
      expect(selected(tester), MenteeTab.requests.index);
      expect(find.text('Hide'), findsOneWidget);
      expect(tint(tester, 'sreq-p-audit'), MentoringColors.focus);
    });

    testWidgets('a booking to pay for opens Mentors and rings its row', (tester) async {
      await pump(tester, focus: 'p-lease');
      expect(selected(tester), MenteeTab.mentors.index);
      expect(tint(tester, 'purchase-p-lease'), MentoringColors.focus);
      expect(tint(tester, 'purchase-p-chiller'), isNull);
    });

    testWidgets('a seat bought rings its seat', (tester) async {
      await pump(tester, focus: 'p-energy-seat');
      expect(selected(tester), MenteeTab.mentors.index);
      expect(tint(tester, 'seat-g-energy'), MentoringColors.focus);
    });

    testWidgets('a closed purchase opens Past and rings its row', (tester) async {
      await pump(tester, focus: 'p-tracker');
      expect(selected(tester), MenteeTab.past.index);
      expect(tester.widget<ClosedRow>(find.byKey(const ValueKey('closed-p-tracker'))).focused, isTrue);
      expect(tester.widget<ClosedRow>(find.byKey(const ValueKey('closed-p-space'))).focused, isFalse);
    });

    testWidgets('a purchase no list holds opens Mentors, as the website stays there', (tester) async {
      final (api, _, _) = await pump(tester, focus: 'p-gone');
      expect(selected(tester), MenteeTab.mentors.index);
      // Placed by the lists alone: nothing is read on its own.
      expect(api.count('GET /mentor-services/purchases/p-gone'), 0);
    });

    // A purchase is placed by the list that holds it, once the lists have answered (C11, with the API's own open
    // rule, `openPurchaseWhere`): what the API keeps open is under Mentors whatever its status says.
    Map<String, Object?> heldCall({bool reviewed = false}) => boughtJson(
      'p-fire',
      title: 'Fire Safety Audit Walkthrough',
      mentor: Cast.hema,
      status: 'FULFILLED',
      hasReview: reviewed,
      createdAt: designDay(30, 10, 0, 11),
      paidAt: designDay(30, 10, 0, 11),
      fulfilledAt: designDay(3, 18),
      booking: bookingJson(id: 'b-fire', at: designDay(3, 17), status: 'COMPLETED'),
    );

    testWidgets('a consultation answered late, waiting on the member, opens Mentors with its row ringed', (
      tester,
    ) async {
      final w = MenteeSideWorld()..purchases.add(MenteeSideWorld.lateAnswerJson('p-cooling'));
      await pump(tester, world: w, focus: 'p-cooling');
      expect(selected(tester), MenteeTab.mentors.index);
      expect(tint(tester, 'purchase-p-cooling'), MentoringColors.focus);
    });

    testWidgets('a file with a problem still reported opens Mentors, where the API lists it', (tester) async {
      final w = MenteeSideWorld();
      w.purchase('p-tracker')['issueReportedAt'] = iso(designDay(6, 12));
      await pump(tester, world: w, focus: 'p-tracker');
      expect(selected(tester), MenteeTab.mentors.index);
      expect(tint(tester, 'purchase-p-tracker'), MentoringColors.focus);
      expect(find.byKey(const ValueKey('closed-p-tracker')), findsNothing);
    });

    testWidgets('the mentor\'s reply to a problem on a reviewed 1:1 (the buyer\'s notice) opens Mentors, ringed', (
      tester,
    ) async {
      final w = MenteeSideWorld()
        ..purchases.add({
          ...heldCall(reviewed: true),
          'issueReportedAt': iso(designDay(4, 9)),
          'issueNote': 'The audit checklist we were promised never arrived.',
          'issueResponseNote': 'I have sent the checklist again by message.',
        });
      await pump(tester, world: w, focus: 'p-fire');
      expect(selected(tester), MenteeTab.mentors.index);
      expect(tint(tester, 'purchase-p-fire'), MentoringColors.focus);
    });

    testWidgets('a reviewed 1:1 on the first page of closed purchases opens Past', (tester) async {
      final w = MenteeSideWorld()..purchases.add(heldCall(reviewed: true));
      await pump(tester, world: w, focus: 'p-fire');
      expect(selected(tester), MenteeTab.past.index);
      expect(tester.widget<ClosedRow>(find.byKey(const ValueKey('closed-p-fire'))).focused, isTrue);
    });

    testWidgets('a held 1:1 not reviewed opens Mentors, where Action Needed asks for its review (C8)', (tester) async {
      final w = MenteeSideWorld()..purchases.add(heldCall());
      await pump(tester, world: w, focus: 'p-fire');
      expect(selected(tester), MenteeTab.mentors.index);
      expect(tint(tester, 'purchase-p-fire'), MentoringColors.focus);
    });

    testWidgets('a tab given with it wins; choosing a tab drops the ring', (tester) async {
      await pump(tester, tab: MenteeTab.requests, focus: 'p-lease');
      expect(selected(tester), MenteeTab.requests.index);
      await select(tester, MenteeTab.mentors);
      expect(tint(tester, 'purchase-p-lease'), isNull);
    });
  });

  group('Mentors', () {
    testWidgets('Action Needed first: the move to answer and the booking to pay for', (tester) async {
      final (api, _, _) = await pump(tester);
      expect(find.text('Action Needed'), findsOneWidget);
      expect(inRow('purchase-p-chiller', 'Booked'), findsOneWidget);
      expect(inRow('purchase-p-chiller', '1:1 Call with Vivek Vendor · ₹1,499'), findsOneWidget);
      expect(inRow('purchase-p-chiller', 'Wed 9 Dec, 5:00 PM (in 2 days) · 45 min · Video Call'), findsOneWidget);
      expect(
        inRow(
          'purchase-p-chiller',
          'Vivek asks to move this to Fri 11 Dec, 6:00 PM. “A plant shutdown moved to Wednesday.”',
        ),
        findsOneWidget,
      );
      expect(inRow('purchase-p-chiller', 'Accept New Time'), findsOneWidget);
      expect(inRow('purchase-p-chiller', 'Keep the Booked Time'), findsOneWidget);
      expect(inRow('purchase-p-chiller', 'Message'), findsOneWidget);
      expect(inRow('purchase-p-lease', 'Payment Due'), findsOneWidget);
      expect(inRow('purchase-p-lease', '1:1 Call with Chetan CompanyAdmin · ₹999'), findsOneWidget);
      expect(
        inRow('purchase-p-lease', 'Booked for Fri 11 Dec, 5:00 PM. Payment of ₹999 is due to confirm it.'),
        findsOneWidget,
      );
      expect(inRow('purchase-p-lease', 'Pay ₹999'), findsOneWidget);
      expect(inRow('purchase-p-lease', 'Cancel'), findsOneWidget);
      // Requests and what closed live on their own tabs.
      expect(find.byKey(const ValueKey('purchase-p-contract')), findsNothing);
      expect(find.byKey(const ValueKey('purchase-p-tracker')), findsNothing);
      // The open purchases are read without the requests, the requests on their own.
      final queries = [
        for (final r in api.requests)
          if (r.path == '/mentor-services/purchases/mine') r.queryParameters,
      ];
      expect(queries, contains(allOf(containsPair('scope', 'open'), containsPair('requests', 'exclude'))));
      expect(queries, contains(allOf(containsPair('scope', 'all'), containsPair('requests', 'only'))));
      expect(queries, contains(allOf(containsPair('scope', 'closed'), containsPair('requests', 'exclude'))));
    });

    testWidgets('My Mentors, soonest session first, each with its plan and next session', (tester) async {
      await pump(tester);
      expect(find.text('My Mentors'), findsOneWidget);
      expect(find.text('Soonest Session First'), findsOneWidget);
      expect(
        top(tester, find.byKey(const ValueKey('mentor-pair-chetan'))),
        lessThan(top(tester, find.byKey(const ValueKey('mentor-pair-bhavna')))),
      );
      expect(inRow('mentor-pair-chetan', 'Free Mentorship · Monthly · Since 6 Oct'), findsOneWidget);
      expect(inRow('mentor-pair-chetan', 'Next: Mon 7 Dec, 7:30 PM (today)'), findsOneWidget);
      expect(inRow('mentor-pair-chetan', '2 sessions held · 2 hr'), findsOneWidget);
      expect(
        inRow('mentor-pair-chetan', 'Director, Portfolio Operations · Silverline Corporate Realty'),
        findsOneWidget,
      );
      expect(
        inRow('mentor-pair-bhavna', 'FM Procurement Essentials · Programme · 4 sessions in order'),
        findsOneWidget,
      );
      expect(inRow('mentor-pair-bhavna', '2 of 4 sessions left · ends 31 Jan 2027'), findsOneWidget);
      expect(inRow('mentor-pair-bhavna', 'Next step: Step 3 of 4 · Writing an SLA Schedule'), findsOneWidget);
      expect(inRow('mentor-pair-bhavna', 'Next: Tue 15 Dec, 6:30 PM (in 8 days)'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('mentor-pair-bhavna')), matching: find.textContaining('held')),
        findsNothing,
        reason: 'a plan says how far through it the member is',
      );
      // No ⋯ on this side.
      expect(find.byKey(const ValueKey('mentor-pair-chetan-more')), findsNothing);
    });

    testWidgets('the finished mentorships are folded, then the link to find another', (tester) async {
      final (_, rec, _) = await pump(tester);
      expect(find.text('Finished (1)'), findsOneWidget);
      expect(find.byKey(const ValueKey('mentor-pair-vivek-done')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('fold-Finished')));
      await tester.pumpAndSettle();
      expect(inRow('mentor-pair-vivek-done', 'Completed'), findsOneWidget);
      expect(inRow('mentor-pair-vivek-done', 'Open'), findsOneWidget);
      expect(inRow('mentor-pair-vivek-done', 'Message'), findsNothing);
      await tester.tap(find.text('Find Another Mentor'));
      expect(rec.opened, ['directory']);
    });

    testWidgets('Active: the seat once, as its seat, and the programme waiting on the mentor', (tester) async {
      await pump(tester);
      expect(inRow('seat-g-energy', 'Seat Held'), findsOneWidget);
      expect(inRow('seat-g-energy', 'Group Session · Hosted by Aarav Khanna · 2 hr · Video Call'), findsOneWidget);
      expect(inRow('seat-g-energy', 'Day 2: Sat 12 Dec, 10:00 AM'), findsOneWidget);
      expect(inRow('seat-g-energy', 'Open Session'), findsOneWidget);
      expect(inRow('seat-g-energy', 'Give Up Seat'), findsNothing, reason: 'a paid seat');
      expect(find.byKey(const ValueKey('purchase-p-energy-seat')), findsNothing, reason: 'the seat bought is the seat');
      expect(inRow('term-t-portfolio', 'Awaiting Mentor'), findsOneWidget);
      expect(inRow('term-t-portfolio', 'Programme with Chetan CompanyAdmin · 4 sessions · ₹9,999'), findsOneWidget);
      expect(inRow('term-t-portfolio', 'Waiting for Chetan to accept. You pay only after they do.'), findsOneWidget);
      expect(inRow('term-t-portfolio', 'Withdraw'), findsOneWidget);
      // Bhavna's running programme is on her row above, not repeated here.
      expect(find.byKey(const ValueKey('term-t-bhavna')), findsNothing);
    });

    testWidgets('the order: Action Needed, My Mentors, Finished, Find Another Mentor, Active, Recommended', (
      tester,
    ) async {
      await pump(tester);
      final order = [
        find.text('Action Needed'),
        find.text('My Mentors'),
        find.text('Finished (1)'),
        find.text('Find Another Mentor'),
        find.widgetWithText(SectionTitle, 'Active'),
        find.text('Recommended for You'),
      ].map((f) => top(tester, f)).toList();
      expect([...order]..sort(), order);
    });

    testWidgets('Recommended for You: three at most, with the match; Browse All Mentors', (tester) async {
      final (_, rec, _) = await pump(tester);
      expect(inRow('recommended-mp-hema', 'Hema HiringManager'), findsOneWidget);
      expect(inRow('recommended-mp-hema', 'Match score 88%'), findsOneWidget);
      expect(inRow('recommended-mp-rahul', 'Match score 74%'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('recommended-mp-hema')));
      await tester.tap(find.text('Browse All Mentors'));
      expect(rec.opened, ['mentor:mp-hema', 'directory']);
    });

    testWidgets('a held 1:1 not reviewed waits under Action Needed, and Past Purchases leaves it out (C8)', (
      tester,
    ) async {
      final w = MenteeSideWorld();
      w.purchases.add(
        boughtJson(
          'p-held',
          title: 'Soft Services KPI Review',
          mentor: Cast.vivek,
          status: 'FULFILLED',
          createdAt: designDay(2, 9),
          paidAt: designDay(2, 9),
          fulfilledAt: designDay(4, 18),
          booking: bookingJson(id: 'bk-held', at: designDay(4, 17), status: 'COMPLETED'),
        ),
      );
      await pump(tester, world: w);
      expect(inRow('purchase-p-held', 'Delivered'), findsOneWidget);
      expect(inRow('purchase-p-held', 'Held 4 Dec'), findsOneWidget);
      expect(inRow('purchase-p-held', 'Leave a Review'), findsOneWidget);
      expect(inRow('purchase-p-held', 'Message'), findsOneWidget);
      await select(tester, MenteeTab.past);
      expect(find.byKey(const ValueKey('closed-p-held')), findsNothing);
      expect(find.byKey(const ValueKey('closed-p-tracker')), findsOneWidget);
    });

    testWidgets('a failed read says so, with Try Again', (tester) async {
      await pump(tester, extra: {'GET /mentorship/mine': (_) => refuse('Mentoring is unavailable.', status: 503)});
      expect(find.text('Unable to Load My Mentoring'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
    });
  });

  group('Upcoming', () {
    testWidgets('the member\'s sessions under Today, Next 7 Days and Later, with the design\'s words', (tester) async {
      await pump(tester, tab: MenteeTab.upcoming);
      // Each group counted, as the website's board heads its groups (T3-7).
      expect(find.text('TODAY · 1'), findsOneWidget);
      expect(find.text('NEXT 7 DAYS · 3'), findsOneWidget);
      expect(find.text('LATER · 2'), findsOneWidget);
      const today = 'session-item-session-s-chetan-today';
      expect(inRow(today, 'Mentoring Session'), findsOneWidget);
      expect(inRow(today, 'Chetan CompanyAdmin · Director, Portfolio Operations'), findsOneWidget);
      expect(inRow(today, 'Mon · 7:30 PM · 1 hr · Video Call · Free'), findsOneWidget);
      expect(inRow(today, 'Scheduled'), findsOneWidget);
      expect(inRow(today, 'Join from 7:15 PM'), findsOneWidget);
      expect(inRow(today, 'Message'), findsOneWidget);
      const chiller = 'session-item-call-b-chiller';
      expect(inRow(chiller, 'Awaiting My Reply'), findsOneWidget);
      expect(inRow(chiller, 'Wed · 5:00 PM · 45 min · Video Call · Paid'), findsOneWidget);
      expect(inRow(chiller, 'Review the Move'), findsOneWidget);
      const held = 'session-item-held-p-contract';
      expect(inRow(held, 'Contract Renewal Negotiation Basics'), findsOneWidget);
      expect(inRow(held, 'Thu · 6:30 PM · 30 min · Video Call · ₹999'), findsOneWidget);
      expect(inRow(held, 'Awaiting My Reply'), findsOneWidget);
      expect(inRow(held, 'Review Request'), findsOneWidget);
      expect(find.byKey(const ValueKey('session-more-held-p-contract')), findsNothing, reason: 'the design: no ⋯');
      const lease = 'session-item-call-b-lease';
      expect(inRow(lease, 'Payment Due'), findsOneWidget);
      expect(inRow(lease, 'Fri · 5:00 PM · 30 min · Video Call · ₹999'), findsOneWidget);
      expect(inRow(lease, 'Pay ₹999'), findsOneWidget);
      expect(inRow('session-item-session-s-bhavna-3', 'Step 3 of 4 · Writing an SLA Schedule'), findsOneWidget);
      expect(inRow('session-item-session-s-bhavna-3', 'Tue · 6:30 PM · 1 hr · Video Call · Plan'), findsOneWidget);
      const jan = 'session-item-session-s-chetan-jan';
      expect(inRow(jan, 'Mon · 4 Jan 2027 · 7:30 PM · 1 hr · Video Call · Free'), findsOneWidget);
      expect(inRow(jan, 'Awaiting Mentor'), findsOneWidget);
      // Only the member's own side; a group seat is not a row here (R6 not taken).
      expect(find.byKey(const ValueKey('session-item-session-s-other-side')), findsNothing);
      expect(find.text('Energy Audits for Mid-Size Offices'), findsNothing);
    });

    testWidgets('each row\'s ⋯: Move Session in a mentorship, Ask to Move on a booked call (R4)', (tester) async {
      final w = MenteeSideWorld();
      // A plain booked call, so its ⋯ offers Ask to Move.
      final chiller = w.purchase('p-chiller');
      chiller['booking'] = bookingJson(id: 'b-chiller', at: designDay(9, 17), minutes: 45);
      w.bookings.first['proposedScheduledAt'] = null;
      await pump(tester, world: w, tab: MenteeTab.upcoming);
      Future<List<String>> menu(String id) async {
        await tester.tap(find.byKey(ValueKey('session-more-$id')));
        await tester.pumpAndSettle();
        final words = [
          for (final t in tester.widgetList<Text>(
            find.descendant(of: find.byType(PopupMenuItem<int>), matching: find.byType(Text)),
          ))
            t.data!,
        ];
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        return words;
      }

      expect(await menu('session-s-chetan-today'), ['Move Session', 'Cancel Session', 'Open Mentorship']);
      // A paid call may also be reported (behaviour-3); one still to be paid for may not, and may be moved (owner,
      // 9 Dec 2026: the API takes a move on it, as the website's card offers one).
      expect(await menu('call-b-chiller'), ['Ask to Move', 'Cancel Session', 'Report a Problem']);
      expect(await menu('call-b-lease'), ['Ask to Move', 'Cancel Session']);
      expect(await menu('session-s-chetan-jan'), ['Withdraw Request', 'Open Mentorship']);
    });

    testWidgets('empty: what to do next; a failed read says so', (tester) async {
      final w = MenteeSideWorld()
        ..sessions = []
        ..bookings = []
        ..purchases = [];
      final (_, rec, _) = await pump(tester, world: w, tab: MenteeTab.upcoming);
      expect(find.text('No Upcoming Sessions'), findsOneWidget);
      expect(find.text('No sessions booked in the next 60 days.'), findsOneWidget);
      await tester.tap(bodyFindMentor());
      expect(rec.opened, ['directory']);
    });

    testWidgets('a failed read of the sessions says so', (tester) async {
      await pump(
        tester,
        tab: MenteeTab.upcoming,
        extra: {'GET /mentorship/sessions': (_) => refuse('Sessions are unavailable.', status: 503)},
      );
      expect(find.text('Unable to Load Sessions'), findsOneWidget);
    });
  });

  group('Past', () {
    testWidgets('the last 60 days, newest first, then Past Purchases with their buttons', (tester) async {
      await pump(tester, tab: MenteeTab.past);
      expect(find.text('Past 60 Days'), findsOneWidget);
      expect(find.text('By Month'), findsOneWidget);
      final rows = [
        'session-item-session-s-bhavna-2',
        'session-item-session-s-chetan-nov',
        'session-item-session-s-bhavna-1',
        'session-item-call-b-handover',
        'session-item-session-s-chetan-oct',
      ];
      final tops = [for (final r in rows) top(tester, find.byKey(ValueKey(r)))];
      expect([...tops]..sort(), tops, reason: 'newest first');
      expect(inRow(rows.first, 'Step 2 of 4 · Scoring Vendor Bids'), findsOneWidget);
      expect(inRow(rows.first, 'Completed'), findsOneWidget);
      expect(inRow(rows.first, 'Add Notes'), findsOneWidget);
      expect(inRow(rows.first, 'Message'), findsOneWidget);
      expect(inRow(rows[1], 'Add Notes'), findsNothing, reason: 'its notes are written');
      expect(inRow('session-item-call-b-handover', 'Cancelled'), findsOneWidget);
      expect(find.text('Past Purchases'), findsOneWidget);
      expect(find.text('Newest First'), findsOneWidget);
      expect(inRow('closed-p-tracker', 'Resource · Chetan CompanyAdmin'), findsOneWidget);
      expect(inRow('closed-p-tracker', 'Delivered 18 Nov'), findsOneWidget);
      expect(inRow('closed-p-tracker', '₹499'), findsOneWidget);
      expect(inRow('closed-p-tracker', 'Download'), findsOneWidget);
      expect(inRow('closed-p-tracker', 'Leave a Review'), findsOneWidget);
      expect(inRow('closed-p-tracker', 'Message'), findsNothing);
      expect(find.byKey(const ValueKey('closed-more-p-tracker')), findsOneWidget);
      expect(inRow('closed-p-space', 'Group Session · Aarav Khanna'), findsOneWidget);
      expect(inRow('closed-p-space', 'Held 14 Nov'), findsOneWidget);
      expect(inRow('closed-p-handover', '1:1 Call · Vivek Vendor'), findsOneWidget);
      expect(
        inRow('closed-p-handover', 'Refunded 23 Oct · Reason: The mentor cancelled because of a plant shutdown.'),
        findsOneWidget,
      );
      expect(inRow('closed-p-handover', 'Message'), findsOneWidget);
      expect(find.byKey(const ValueKey('closed-more-p-handover')), findsNothing, reason: 'refunded: nothing to report');
      // A request declined is history under Requests, not a purchase; a seat's days are not sessions here.
      expect(find.byKey(const ValueKey('closed-p-audit')), findsNothing);
      expect(find.text('Energy Audits for Mid-Size Offices'), findsNothing);
    });

    testWidgets('By Month shows one month, newest first', (tester) async {
      await pump(tester, tab: MenteeTab.past);
      await tester.tap(find.text('By Month'));
      await settle(tester);
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.byKey(const ValueKey('session-item-session-s-bhavna-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('session-item-session-s-chetan-nov')), findsNothing);
    });

    testWidgets('Past Purchases load 20 at a time as the list nears its end', (tester) async {
      final w = MenteeSideWorld();
      for (var i = 0; i < 25; i++) {
        w.purchases.add(
          boughtJson(
            'p-old-$i',
            type: 'RESOURCE',
            title: 'Old Guide $i',
            mentor: Cast.chetan,
            status: 'FULFILLED',
            hasReview: true,
            createdAt: designDay(1, 10, 0, 9).subtract(Duration(days: i)),
            paidAt: designDay(1, 10, 0, 9).subtract(Duration(days: i)),
            fulfilledAt: designDay(1, 10, 0, 9).subtract(Duration(days: i)),
          ),
        );
      }
      final (api, _, _) = await pump(tester, world: w, tab: MenteeTab.past, height: 1828);
      List<Object?> pages() => [
        for (final r in api.requests)
          if (r.path == '/mentor-services/purchases/mine' && r.queryParameters['scope'] == 'closed')
            r.queryParameters['page'],
      ];
      expect(pages(), [1]);
      await tester.dragUntilVisible(
        find.byKey(const ValueKey('closed-p-old-16')),
        find.byType(Scrollable).last,
        const Offset(0, -600),
      );
      await settle(tester);
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -4000));
      await settle(tester);
      expect(pages(), [1, 2]);
      await tester.dragUntilVisible(
        find.byKey(const ValueKey('closed-p-old-24')),
        find.byType(Scrollable).last,
        const Offset(0, -600),
      );
      expect(find.byKey(const ValueKey('closed-p-old-24')), findsOneWidget);
    });

    testWidgets('nothing closed yet says so', (tester) async {
      final w = MenteeSideWorld()
        ..purchases = [
          for (final p in MenteeSideWorld().purchases)
            if (MenteeSideWorld.isOpen(p) || MenteeSideWorld.isRequest(p)) p,
        ];
      await pump(tester, world: w, tab: MenteeTab.past);
      expect(find.text('Nothing you bought has finished yet.'), findsOneWidget);
    });
  });

  group('Requests', () {
    testWidgets('My Session Requests: the time set first, then waiting, then Earlier folded', (tester) async {
      await pump(tester, tab: MenteeTab.requests);
      expect(find.text('My Session Requests'), findsOneWidget);
      expect(find.text('1 to answer · 1 waiting'), findsOneWidget);
      expect(inRow('sreq-p-contract', 'Time Proposed'), findsOneWidget);
      expect(inRow('sreq-p-contract', '1:1 Call with Bhavna Buyer · 30 min · Video Call · ₹999'), findsOneWidget);
      expect(
        inRow(
          'sreq-p-contract',
          'Bhavna set a time: Thu 10 Dec, 6:30 PM · 30 min · Video Call. Reply by Wed 9 Dec, 9:00 AM.',
        ),
        findsOneWidget,
      );
      expect(inRow('sreq-p-contract', 'Accept This Time'), findsOneWidget);
      expect(inRow('sreq-p-contract', 'Ask for Another Time'), findsOneWidget);
      expect(inRow('sreq-p-contract', 'Sent 4 Dec'), findsOneWidget);
      expect(inRow('sreq-p-contract', 'Withdraw'), findsOneWidget);
      expect(inRow('sreq-p-interview', 'Requested'), findsOneWidget);
      expect(inRow('sreq-p-interview', 'Waiting for Hema to reply. A reply sets the time.'), findsOneWidget);
      expect(inRow('sreq-p-interview', 'Preferred times: Weekday evenings after 7 PM'), findsOneWidget);
      expect(inRow('sreq-p-interview', 'Sent 5 Dec'), findsOneWidget);
      expect(
        top(tester, find.byKey(const ValueKey('sreq-p-contract'))),
        lessThan(top(tester, find.byKey(const ValueKey('sreq-p-interview')))),
      );
      expect(find.text('Earlier (1)'), findsOneWidget);
      expect(find.byKey(const ValueKey('sreq-p-audit')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('fold-Earlier')));
      await tester.pumpAndSettle();
      expect(inRow('sreq-p-audit', 'Declined'), findsOneWidget);
      expect(inRow('sreq-p-audit', 'Vivek is unable to take it: Fully booked until January.'), findsOneWidget);
      expect(inRow('sreq-p-audit', 'Send a New Request'), findsOneWidget);
    });

    testWidgets('My Requests to Mentors: the plan line, pending first, then the rest', (tester) async {
      await pump(tester, tab: MenteeTab.requests);
      expect(find.text('My Requests to Mentors'), findsOneWidget);
      expect(find.text('You have 1 of 3 open requests on your plan.'), findsOneWidget);
      expect(inRow('request-req-aarav', 'Aarav Khanna'), findsOneWidget);
      expect(inRow('request-req-aarav', 'Awaiting Reply'), findsOneWidget);
      // The day asked is a line of its own, so a long headline never cuts it (device check, menteeside-7).
      expect(inRow('request-req-aarav', 'Head of Facilities & Sustainability'), findsOneWidget);
      expect(inRow('request-req-aarav', 'You asked on 5 Dec'), findsOneWidget);
      expect(inRow('request-req-aarav', 'Expires in 19 days if not answered'), findsOneWidget);
      expect(inRow('request-req-aarav', 'View Profile'), findsOneWidget);
      expect(inRow('request-req-aarav', 'Withdraw'), findsOneWidget);
      expect(inRow('request-req-bina', 'Expired'), findsOneWidget);
      expect(inRow('request-req-bina', 'Find Similar Mentors'), findsOneWidget);
      expect(
        top(tester, find.byKey(const ValueKey('request-req-aarav'))),
        lessThan(top(tester, find.byKey(const ValueKey('request-req-bina')))),
      );
    });

    testWidgets('with no 1:1 asked for, the section is not drawn; none sent says what to do', (tester) async {
      final w = MenteeSideWorld()
        ..purchases = []
        ..sent = [];
      final (_, rec, _) = await pump(tester, world: w, tab: MenteeTab.requests);
      expect(find.text('My Session Requests'), findsNothing);
      expect(find.text('No Requests Sent Yet'), findsOneWidget);
      expect(find.text('Find a mentor whose experience fits and send a request.'), findsOneWidget);
      await tester.tap(bodyFindMentor());
      expect(rec.opened, ['directory']);
    });

    testWidgets('a failed read says so', (tester) async {
      await pump(
        tester,
        tab: MenteeTab.requests,
        extra: {
          'GET /mentorship/requests/mine': (_) => refuse('Requests are unavailable.', status: 503),
          'GET /mentor-services/purchases/mine': (_) => refuse('Requests are unavailable.', status: 503),
        },
      );
      expect(find.text('Unable to Load My Requests'), findsOneWidget);
    });
  });

  group('one list failing alone', () {
    testWidgets('the requests sent fail: the session requests stay, and the failure is said in place', (tester) async {
      await pump(
        tester,
        tab: MenteeTab.requests,
        extra: {'GET /mentorship/requests/mine': (_) => refuse('Requests are unavailable.', status: 503)},
      );
      expect(find.byKey(const ValueKey('sreq-p-contract')), findsOneWidget);
      expect(find.text('Unable to Load My Requests'), findsOneWidget);
      expect(find.text('Requests are unavailable.'), findsOneWidget);
      expect(find.text('No Requests Sent Yet'), findsNothing, reason: 'a failure is not an empty list');
    });

    testWidgets('the goals fail: the intent and the matching profile stay', (tester) async {
      await pump(
        tester,
        tab: MenteeTab.goals,
        extra: {'GET /mentorship/goals/mine': (_) => refuse('Goals are unavailable.', status: 503)},
      );
      expect(find.text('Unable to Load My Goals'), findsOneWidget);
      expect(find.text('No Goals Yet'), findsNothing);
      expect(find.byKey(const ValueKey('intent-card')), findsOneWidget);
      expect(find.text('My Matching Profile'), findsOneWidget);
    });
  });

  group('Goals', () {
    testWidgets('the goals with the member\'s mentors, the intent and the matching profile', (tester) async {
      await pump(tester, tab: MenteeTab.goals);
      expect(find.text('Development Goals'), findsOneWidget);
      expect(find.text('2 open · 1 achieved · 60% average progress'), findsOneWidget);
      expect(find.byKey(const ValueKey('add-goal')), findsOneWidget);
      expect(inRow('goal-g-sla', 'With Bhavna Buyer · Target 15 Jan 2027'), findsOneWidget);
      expect(inRow('goal-g-sla', '50%'), findsOneWidget);
      expect(inRow('goal-g-lease', 'With Chetan CompanyAdmin · Target 28 Feb 2027'), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-g-mentor-side')), findsNothing, reason: 'the other side\'s goal');
      expect(find.text('Finished or Dropped (1)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('fold-Finished or Dropped')));
      await tester.pumpAndSettle();
      expect(inRow('goal-g-spend', 'With Bhavna Buyer · Achieved 5 Nov'), findsOneWidget);
      expect(inRow('goal-g-spend', 'Achieved'), findsOneWidget);
      expect(inRow('intent-card', 'What You Want from Mentoring'), findsOneWidget);
      expect(inRow('intent-card', 'Visible to Mentors'), findsOneWidget);
      expect(inRow('intent-card', 'Mid Career'), findsOneWidget);
      expect(
        inRow(
          'intent-card',
          '“Move from soft services into an integrated FM role, with energy and vendor management on my record.”',
        ),
        findsOneWidget,
      );
      expect(inRow('intent-card', 'Video Call · Monthly'), findsOneWidget);
      expect(inRow('intent-card', 'Edit'), findsOneWidget);
      expect(find.text('My Matching Profile'), findsOneWidget);
      expect(find.text('5 of 6 mentor matching criteria completed'), findsOneWidget);
      expect(inRow('missing-Target Certification', 'Not Added'), findsOneWidget);
      expect(find.byKey(const ValueKey('missing-Career Stage')), findsNothing, reason: 'only what is missing');
      expect(find.text('Find Matching Mentors'), findsOneWidget);
    });

    testWidgets('no goals, no intent, nothing missing: the words for each', (tester) async {
      final w = MenteeSideWorld()
        ..goals = []
        ..intent = null;
      await pump(tester, world: w, tab: MenteeTab.goals);
      expect(find.text('No Goals Yet'), findsOneWidget);
      // The words lead to the button under them (the device check of 9 Dec 2026).
      expect(find.text('Add one with a mentor. A goal is what you both work towards.'), findsOneWidget);
      expect(find.text('Add Goal'), findsOneWidget, reason: 'the member has mentors to add one with');
      expect(find.byKey(const ValueKey('intent-set-up')), findsOneWidget);
      expect(find.text('Set Up'), findsOneWidget);
      expect(find.text('1 of 6 mentor matching criteria completed'), findsOneWidget);
    });

    testWidgets('no goals and no mentor to add one with: the approved words, and no Add Goal', (tester) async {
      final w = MenteeSideWorld()
        ..goals = []
        ..pairings = [];
      await pump(tester, world: w, tab: MenteeTab.goals);
      expect(find.text('No Goals Yet'), findsOneWidget);
      expect(find.text('Open a mentorship and add one. A goal is what you both work towards.'), findsOneWidget);
      expect(find.text('Add Goal'), findsNothing);
    });

    testWidgets('every criterion met says so', (tester) async {
      final w = MenteeSideWorld()..intent = {...MenteeSideWorld().intent!, 'targetCertification': 'CFM'};
      await pump(tester, world: w, tab: MenteeTab.goals);
      expect(find.text('6 of 6 mentor matching criteria completed'), findsOneWidget);
      expect(find.text('All mentor matching criteria are complete.'), findsOneWidget);
    });

    testWidgets('a failed read says so', (tester) async {
      await pump(
        tester,
        tab: MenteeTab.goals,
        extra: {
          'GET /mentorship/goals/mine': (_) => refuse('Goals are unavailable.', status: 503),
          'GET /mentorship/mentees/me': (_) => refuse('Goals are unavailable.', status: 503),
        },
      );
      expect(find.text('Unable to Load My Goals'), findsOneWidget);
    });
  });

  group('the ⋯, Saved Mentors and Reports', () {
    testWidgets('⋯ holds Certificates with its count; Saved Mentors is a tab of the page, Reports one only with a '
        'concern', (tester) async {
      await pump(tester);
      expect(hubTabFinder(HubTab.saved), findsOneWidget);
      expect(hubTabFinder(HubTab.reports), findsNothing);
      await tester.tap(find.byKey(const ValueKey('side-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('side-more-saved')), findsNothing);
      expect(inRow('side-more-certificates', 'Certificates'), findsOneWidget);
      expect(inRow('side-more-certificates', '1'), findsOneWidget);
      expect(find.byKey(const ValueKey('side-more-reports')), findsNothing);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      await openHubTab(tester, HubTab.saved);
      expect(openHubTabOf(tester), HubTab.saved);
      expect(find.text('3 saved. Only you can see this list.'), findsOneWidget);
    });

    testWidgets('a member who raised a concern gets Reports', (tester) async {
      final w = MenteeSideWorld()
        ..concerns = [
          {
            'id': 'c1',
            'category': 'UNRESPONSIVE',
            'detail': 'My mentor has not replied for three weeks.',
            'status': 'REVIEWING',
            'createdAt': iso(designDay(1, 10)),
            'mentorshipId': 'pair-chetan',
          },
        ];
      await pump(tester, world: w);
      expect(hubTabFinder(HubTab.reports), findsOneWidget);
      await openHubTab(tester, HubTab.reports);
      expect(find.text('My mentor has not replied for three weeks.'), findsOneWidget);
    });

    // What each page does, opened as a member does: Certificates from the page's ⋯, Saved Mentors and Reports from
    // its row (the behaviour My Mentoring's old Saved, Certificates and Reports tabs were tested for; tests-7).
    Future<void> openMore(WidgetTester tester, String page) async {
      if (page == 'saved') return openHubTab(tester, HubTab.saved);
      if (page == 'reports') return openHubTab(tester, HubTab.reports);
      await tester.tap(find.byKey(const ValueKey('side-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('side-more-$page')));
      await settle(tester);
    }

    testWidgets('Saved Mentors: Remove takes a mentor off the list and says so', (tester) async {
      final unsave = 'DELETE /mentorship/mentors/${Cast.rahul.mentorProfileId}/save';
      final (api, _, _) = await pump(
        tester,
        extra: {
          unsave: (_) => {'saved': false},
        },
      );
      await openMore(tester, 'saved');
      final rahul = find.ancestor(of: find.text('Rahul Recruiter'), matching: find.byType(MentoringCard));
      expect(find.descendant(of: rahul, matching: find.text('4.7 · 9 reviews')), findsOneWidget);
      expect(find.descendant(of: rahul, matching: find.text('2 open mentoring slots')), findsOneWidget);
      // Remove wears the heart of Find Mentors' cards and the mentor's page (X1).
      final remove = find.byKey(ValueKey('saved-remove-${Cast.rahul.mentorProfileId}'));
      expect(find.descendant(of: remove, matching: find.byIcon(Icons.favorite)), findsOneWidget);
      final heard = <(String, bool)>[];
      addTearDown(MentorSaves.instance.listen((id, saved) => heard.add((id, saved))));
      await tester.tap(find.descendant(of: rahul, matching: find.text('Remove')));
      await settle(tester);
      expect(api.count(unsave), 1);
      expect(heard, [(Cast.rahul.mentorProfileId, false)], reason: "Find Mentors' heart empties too");
      expect(find.text('Rahul removed from your list.'), findsOneWidget);
      expect(find.text('Rahul Recruiter'), findsNothing);
      expect(find.text('2 saved. Only you can see this list.'), findsOneWidget);
    });

    testWidgets('Saved Mentors: none yet sends the member to the directory', (tester) async {
      final (_, rec, _) = await pump(tester, world: MenteeSideWorld()..saved = []);
      await openMore(tester, 'saved');
      expect(find.text('No Saved Mentors Yet'), findsOneWidget);
      await tester.tap(find.text('Browse Mentors'));
      expect(rec.opened, ['directory']);
    });

    testWidgets('Certificates: one opens in full and is checked online by its number', (tester) async {
      final (_, rec, _) = await pump(tester);
      await openMore(tester, 'certificates');
      await tester.tap(find.text('Mentoring Certificate'));
      await tester.pumpAndSettle();
      expect(find.text('ICR-MENTEE-2026-POOJAP'), findsOneWidget);
      expect(find.text('With Vivek Vendor'), findsWidgets);
      expect(find.text('4 sessions · 4 hr'), findsOneWidget);
      await tester.tap(find.text('Verify Online'));
      await tester.pump();
      expect(rec.sites, ['/mentorship/certificates/ICR-MENTEE-2026-POOJAP']);
    });

    testWidgets('Certificates: none yet says when one is issued', (tester) async {
      await pump(tester, world: MenteeSideWorld()..certificates = []);
      await openMore(tester, 'certificates');
      expect(find.text('No Certificates Available Yet'), findsOneWidget);
    });

    testWidgets('Reports: where a report stands and what ICR said, under FROM ICR', (tester) async {
      final w = MenteeSideWorld()
        ..concerns = [
          {
            'id': 'c1',
            'category': 'UNRESPONSIVE',
            'detail': 'My mentor has not replied for three weeks.',
            'status': 'ACTIONED',
            'outcomeNote': 'We spoke to your mentor and a site walk-through is booked for Thursday.',
            'createdAt': iso(designDay(1, 10)),
            'handledAt': iso(designDay(5, 12)),
            'mentorshipId': 'pair-chetan',
          },
        ];
      await pump(tester, world: w);
      await openMore(tester, 'reports');
      expect(find.text('Not Responding'), findsOneWidget);
      expect(find.text('Action Taken'), findsOneWidget);
      expect(find.text('FROM ICR'), findsOneWidget);
      expect(find.text('We spoke to your mentor and a site walk-through is booked for Thursday.'), findsOneWidget);
    });
  });
}
