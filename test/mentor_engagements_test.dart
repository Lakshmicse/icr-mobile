import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_tab_row.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_asks.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/mentoring_calendar.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/purchase_sheet.dart' show PurchaseSheet;
import 'package:icr_mobile/features/mentorship_my/sessions/session_item_tile.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/side_rows.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';

import 'helpers/fonts.dart';
import 'helpers/mentor_side_world.dart';
import 'helpers/my_mentoring_hub.dart';

/// My Mentor Engagements (contract §3; the approved design, 02 to 06), a tab of My Mentoring since 10 Dec 2026: its
/// frame and badge, the tab it opens on and the row a notice names, the page's ⋯, and each tab's rows, folds, empty and
/// failed states, over the design's world.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Finder inRow(String key, Finder what) => find.descendant(of: find.byKey(ValueKey(key)), matching: what);
  Finder textIn(String key, String text) => inRow(key, find.text(text));
  int selectedTab(WidgetTester tester) => tester.widget<SegmentTabs>(find.byType(SegmentTabs)).selected;
  Color? tintOf(WidgetTester tester, String key) =>
      tester.widget<MentoringCard>(inRow(key, find.byType(MentoringCard)).first).tint;
  HubTab hubTab(WidgetTester tester) => tester.widget<HubTabRow>(find.byType(HubTabRow)).selected;

  /// The last read of the mentor's own sales (`side=SELLER`): the page reads the member's purchases too.
  Map<String, dynamic>? soldQuery(FakeApi api) {
    for (final r in api.requests.reversed) {
      if (r.path == '/mentor-services/purchases/mine' && r.queryParameters['side'] == 'SELLER') {
        return r.queryParameters;
      }
    }
    return null;
  }

  Future<void> openTab(WidgetTester tester, MentorTab tab) async {
    await tester.tap(find.descendant(of: find.byType(SegmentTabs), matching: find.text(tab.label)));
    await settle(tester);
  }

  /// A world where nothing waits on the mentor.
  MentorWorld quiet() => MentorWorld()
    ..incoming = []
    ..sold = [];

  group('the frame', () {
    testWidgets('My Mentoring on its Mentor Engagements tab, counted; the caption, five tabs, the Requests badge as '
        'many as Action Needed holds', (tester) async {
      final (api, _) = await pumpEngagements(tester);
      expect(find.text('My Mentoring'), findsOneWidget);
      expect(hubTab(tester), HubTab.work);
      expect(textIn('hub-badge-work', '3'), findsOneWidget);
      expect(find.text(mentorSideTitle), findsNothing, reason: 'the tab is named in the row, not over the body');
      expect(find.text(mentorSideCaption), findsOneWidget);
      for (final t in MentorTab.values) {
        expect(find.descendant(of: find.byType(SegmentTabs), matching: find.text(t.label)), findsOneWidget);
      }
      expect(tester.widget<SegmentTabs>(find.byType(SegmentTabs)).badges, [0, 0, 0, 3, 0]);
      expect(
        find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('ask-'),
        ),
        findsNWidgets(3),
      );
      // The calendar is a tab of the page; ⋯ holds Certificates.
      expect(find.byKey(const ValueKey('side-calendar')), findsNothing);
      expect(find.byKey(const ValueKey('hub-tab-calendar')), findsOneWidget);
      expect(find.byKey(const ValueKey('side-more')), findsOneWidget);
      // The drawer's count reads the same four things, so it says the same.
      final asks = await tester.runAsync(() => countMentorAsks(api.client(), now: designNow));
      expect(asks, 3);
    });

    testWidgets('opens on Requests while anything waits on the mentor', (tester) async {
      await pumpEngagements(tester);
      expect(selectedTab(tester), MentorTab.requests.index);
      expect(find.text('Action Needed'), findsOneWidget);
    });

    testWidgets('opens on Mentees when nothing does, with no badge', (tester) async {
      await pumpEngagements(tester, world: quiet());
      expect(selectedTab(tester), MentorTab.mentees.index);
      expect(tester.widget<SegmentTabs>(find.byType(SegmentTabs)).badges, [0, 0, 0, 0, 0]);
      expect(find.text('Rahul Recruiter'), findsOneWidget);
    });

    testWidgets('waits for its four reads before it shows a tab', (tester) async {
      designPhone(tester, height: 1200);
      final w = MentorWorld();
      final api = FakeApi(w.routes);
      await tester.pumpWidget(
        MaterialApp(
          home: MyMentoringPage(
            place: const HubPlace(tab: HubTab.work),
            repository: MentorDeskRepository(api: api.client()),
            links: LinkRecorder().links,
            now: () => designNow,
            user: aaravSession(w),
          ),
        ),
      );
      await tester.pump();
      // Before the reads answer: no tab is chosen and the body is loading.
      expect(selectedTab(tester), -1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await settle(tester);
      await settle(tester);
      expect(selectedTab(tester), MentorTab.requests.index);
    });

    testWidgets('a tab given opens on it, and each tab is selected by its pill', (tester) async {
      await pumpEngagements(tester, tab: MentorTab.goals);
      expect(selectedTab(tester), MentorTab.goals.index);
      await openTab(tester, MentorTab.upcoming);
      expect(selectedTab(tester), MentorTab.upcoming.index);
      expect(find.text('TODAY · 1'), findsOneWidget);
    });

    testWidgets('a tab reads what only it shows the first time it opens', (tester) async {
      final (api, _) = await pumpEngagements(tester);
      int sales({required bool closed}) => api.requests
          .where(
            (r) =>
                r.path == '/mentor-services/purchases/mine' &&
                r.queryParameters['side'] == 'SELLER' &&
                (r.queryParameters['scope'] == 'closed') == closed,
          )
          .length;
      expect(api.count('GET /mentorship/goals/mine'), 0);
      // The open sales and the first page of the closed ones: Upcoming reads the word of a call whose sale has closed
      // from there at once (owner, 9 Dec 2026).
      expect((sales(closed: false), sales(closed: true)), (1, 1));
      await openTab(tester, MentorTab.goals);
      expect(api.count('GET /mentorship/goals/mine'), 1);
      final sessions = api.count('GET /mentorship/sessions');
      await openTab(tester, MentorTab.past);
      expect(api.count('GET /mentorship/sessions'), greaterThan(sessions), reason: 'Past reads its own period');
      expect(sales(closed: true), 1, reason: 'the closed sales were read at start');
      await openTab(tester, MentorTab.goals);
      expect(api.count('GET /mentorship/goals/mine'), 1, reason: 'read once');
    });

    testWidgets('the Calendar tab shows both sides; a call of this side opened there is rung on Mentor Engagements', (
      tester,
    ) async {
      await pumpEngagements(tester, tab: MentorTab.mentees);
      await openHubTab(tester, HubTab.calendar);
      final calendar = tester.widget<MentoringCalendarScreen>(find.byType(MentoringCalendarScreen));
      expect(calendar.side, isNull, reason: 'both sides, as the website\'s calendar tab');
      calendar.onOpenOwnCall!(
        CalendarItem(
          kind: CalendarKind.booking,
          id: 'b-roster',
          title: '24x7 Shift Roster Review',
          at: designDay(9, 16),
          durationMin: 45,
          status: 'SCHEDULED',
          purchaseId: 'p-roster',
          side: MentoringSide.mentor,
        ),
      );
      await settle(tester);
      expect(hubTab(tester), HubTab.work);
      expect(selectedTab(tester), MentorTab.requests.index);
      expect(tintOf(tester, 'ask-move:p-roster'), MentoringColors.focus);
    });

    testWidgets('a member whose mentor profile is a draft, or turned down, still reaches their mentees', (
      tester,
    ) async {
      for (final status in ['DRAFT', 'REJECTED']) {
        await pumpEngagements(tester, world: MentorWorld()..profileStatus = status, tab: MentorTab.mentees);
        expect(find.byKey(const ValueKey('mentee-pair-rahul')), findsOneWidget, reason: status);
        expect(find.text('Rahul Recruiter'), findsOneWidget, reason: status);
      }
    });
  });

  group('a named record opens its tab with its row ringed', () {
    testWidgets('a session request on Requests', (tester) async {
      await pumpEngagements(tester, focusId: 'p-lease');
      expect(selectedTab(tester), MentorTab.requests.index);
      expect(tintOf(tester, 'ask-sreq:p-lease'), MentoringColors.focus);
      expect(tintOf(tester, 'ask-move:p-roster'), isNull);
    });

    testWidgets('a move by its own key', (tester) async {
      await pumpEngagements(tester, focusId: 'move:p-roster');
      expect(tintOf(tester, 'ask-move:p-roster'), MentoringColors.focus);
    });

    testWidgets('a time held, under Awaiting Their Reply', (tester) async {
      await pumpEngagements(tester, focusId: 'p-chiller');
      expect(tintOf(tester, 'wait-held:p-chiller'), MentoringColors.focus);
    });

    testWidgets('an answered request, with Earlier opened', (tester) async {
      await pumpEngagements(tester, focusId: 'req-hema');
      expect(selectedTab(tester), MentorTab.requests.index);
      expect(find.byKey(const ValueKey('answered-req-hema')), findsOneWidget);
      expect(tintOf(tester, 'answered-req-hema'), MentoringColors.focus);
      expect(find.text('Hide'), findsOneWidget);
    });

    testWidgets('a mentee by their pairing, or by the plan they are on', (tester) async {
      await pumpEngagements(tester, focusId: 'pair-bina');
      expect(selectedTab(tester), MentorTab.mentees.index);
      expect(tester.widget<PairingPlanRow>(find.byKey(const ValueKey('mentee-pair-bina'))).focused, isTrue);
      expect(tester.widget<PairingPlanRow>(find.byKey(const ValueKey('mentee-pair-rahul'))).focused, isFalse);

      await pumpEngagements(tester, focusId: 't-vivek');
      expect(tester.widget<PairingPlanRow>(find.byKey(const ValueKey('mentee-pair-vivek'))).focused, isTrue);
    });

    testWidgets('a finished mentee, with Finished opened', (tester) async {
      await pumpEngagements(tester, focusId: 'pair-chetan-free', height: 3600);
      expect(selectedTab(tester), MentorTab.mentees.index);
      expect(tester.widget<PairingPlanRow>(find.byKey(const ValueKey('mentee-pair-chetan-free'))).focused, isTrue);
    });

    testWidgets('a hosted group session on Upcoming, its next day ringed', (tester) async {
      await pumpEngagements(tester, focusId: 'g-energy');
      expect(selectedTab(tester), MentorTab.upcoming.index);
      expect(
        tester
            .widget<SessionItemTile>(
              find.byWidgetPredicate((w) => w is SessionItemTile && w.item.id == 'group-g-energy-2'),
            )
            .focused,
        isTrue,
      );
    });

    testWidgets('a closed sale is read, and opens Past with its row ringed in Past Engagements', (tester) async {
      final (api, _) = await pumpEngagements(tester, focusId: 'p-scorecard', height: 3600);
      await settle(tester);
      expect(api.calls, contains('GET /mentor-services/purchases/p-scorecard'));
      expect(selectedTab(tester), MentorTab.past.index);
      expect(tester.widget<ClosedRow>(find.byKey(const ValueKey('closed-p-scorecard'))).focused, isTrue);
      // Its call, among the past sessions, is not ringed as well.
      expect(
        tester
            .widget<SessionItemTile>(
              find.byWidgetPredicate((w) => w is SessionItemTile && w.item.id == 'call-b-scorecard'),
            )
            .focused,
        isFalse,
      );
    });

    testWidgets('a record nobody can read opens the default tab', (tester) async {
      final (api, _) = await pumpEngagements(tester, focusId: 'p-missing');
      expect(api.calls, contains('GET /mentor-services/purchases/p-missing'));
      expect(selectedTab(tester), MentorTab.requests.index);
    });
  });

  group('⋯ and Reports', () {
    testWidgets('Certificates with its count, always; Reports only once a concern exists', (tester) async {
      await pumpEngagements(tester);
      await tester.tap(find.byKey(const ValueKey('side-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('side-more-certificates')), findsOneWidget);
      expect(textIn('side-more-certificates', '2'), findsOneWidget);
      expect(find.byKey(const ValueKey('side-more-reports')), findsNothing);
      expect(find.byKey(const ValueKey('hub-tab-reports')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('side-more-certificates')));
      await settle(tester);
      expect(find.text('Certificates'), findsOneWidget);
      expect(find.textContaining('With Chetan CompanyAdmin'), findsOneWidget);
    });

    testWidgets('Reports, a tab of the page, once the member raised a concern', (tester) async {
      final w = MentorWorld()
        ..concerns = [
          {
            'id': 'concern-1',
            'category': 'UNRESPONSIVE',
            'detail': 'The mentee has not replied for three weeks.',
            'urgent': false,
            'status': 'OPEN',
            'outcomeNote': null,
            'createdAt': iso(designDay(1, 10)),
            'handledAt': null,
            'mentorshipId': 'pair-hema',
            'groupSessionId': null,
          },
        ];
      await pumpEngagements(tester, world: w);
      expect(find.byKey(const ValueKey('hub-tab-reports')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('side-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('side-more-reports')), findsNothing, reason: 'Reports left ⋯ for the row');
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      await openHubTab(tester, HubTab.reports);
      expect(hubTab(tester), HubTab.reports);
      expect(find.text('The mentee has not replied for three weeks.'), findsOneWidget);
    });
  });

  group('Requests', () {
    testWidgets('Action Needed, most urgent first, in the design\'s words', (tester) async {
      await pumpEngagements(tester);
      expect(find.text('Most Urgent First'), findsOneWidget);
      final hema = 'ask-move:p-roster';
      expect(textIn(hema, 'Asked to move a booked 1:1 call'), findsOneWidget);
      expect(inRow(hema, find.textContaining('24x7 Shift Roster Review', findRichText: true)), findsOneWidget);
      expect(inRow(hema, find.textContaining('45 min · Video Call · ₹1,499 Paid', findRichText: true)), findsOneWidget);
      expect(textIn(hema, '“Our data hall cutover moved to Wednesday.”'), findsOneWidget);
      expect(textIn(hema, 'Booked: Wed 9 Dec, 4:00 PM'), findsOneWidget);
      expect(textIn(hema, 'Requested: Fri 11 Dec, 5:00 PM'), findsOneWidget);
      for (final b in ['Accept New Time', 'Offer Another Time', 'Keep the Booked Time']) {
        expect(textIn(hema, b), findsOneWidget);
      }
      final bina = 'ask-sreq:p-lease';
      expect(
        inRow(bina, find.textContaining('Bina BranchAdmin · Session Request', findRichText: true)),
        findsOneWidget,
      );
      expect(textIn(bina, 'Requested a 1:1 call'), findsOneWidget);
      expect(textIn(bina, 'Preferred times: Mon 14 Dec or Wed 16 Dec, after 6 PM'), findsOneWidget);
      expect(textIn(bina, 'Expires Sun 13 Dec if not answered'), findsOneWidget);
      for (final b in ['Accept and Set Time', 'Decline', 'Message']) {
        expect(textIn(bina, b), findsOneWidget);
      }
      final pooja = 'ask-preq:req-pooja';
      expect(textIn(pooja, 'Mentee · Mid Career · Asked you on 5 Dec'), findsOneWidget);
      expect(textIn(pooja, 'Energy Management'), findsOneWidget);
      expect(textIn(pooja, 'Match score 86%'), findsOneWidget);
      expect(textIn(pooja, 'Expires Sat 26 Dec if not answered'), findsOneWidget);
      for (final b in ['Accept', 'Decline', 'View Profile']) {
        expect(textIn(pooja, b), findsOneWidget);
      }
      // The order on the page.
      final ys = [
        for (final k in [hema, bina, pooja]) tester.getTopLeft(find.byKey(ValueKey(k))).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
    });

    testWidgets('Awaiting Their Reply, each with its pill, and Earlier folded', (tester) async {
      await pumpEngagements(tester);
      expect(find.text('Awaiting Their Reply'), findsOneWidget);
      final vivek = 'wait-held:p-chiller';
      expect(textIn(vivek, 'Awaiting Answer'), findsOneWidget);
      expect(textIn(vivek, 'You set Thu 10 Dec, 7:00 PM'), findsOneWidget);
      expect(textIn(vivek, 'They answer by Wed 9 Dec, 9:00 AM'), findsOneWidget);
      expect(textIn(vivek, 'Withdraw This Time'), findsOneWidget);
      final rahul = 'wait-unpaid:t-fasttrack';
      expect(
        inRow(rahul, find.textContaining('Rahul Recruiter · Programme Request', findRichText: true)),
        findsOneWidget,
      );
      expect(textIn(rahul, 'Asked for a programme'), findsOneWidget);
      expect(textIn(rahul, 'Payment Due'), findsOneWidget);
      expect(inRow(rahul, find.textContaining('6 sessions · ₹14,999', findRichText: true)), findsOneWidget);
      expect(textIn(rahul, 'You accepted on 4 Dec'), findsOneWidget);
      expect(textIn(rahul, 'Expires if not paid by Fri 11 Dec'), findsOneWidget);
      expect(find.text('Earlier (3)'), findsOneWidget);
      expect(find.byKey(const ValueKey('answered-req-chetan')), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('fold-Earlier')));
      await tester.tap(find.byKey(const ValueKey('fold-Earlier')));
      await tester.pumpAndSettle();
      expect(textIn('answered-req-chetan', 'Declined'), findsOneWidget);
      // Read in the tab's one order (design-2): the name and the kind on one line, the words as a quote, the reply.
      expect(
        inRow('answered-req-chetan', find.text('Chetan CompanyAdmin · Mentoring Request', findRichText: true)),
        findsOneWidget,
      );
      expect(textIn('answered-req-chetan', 'Mentee · Senior · Asked you on 20 Nov'), findsOneWidget);
      expect(
        textIn('answered-req-chetan', '“I am looking for help with portfolio space planning across three cities.”'),
        findsOneWidget,
      );
      expect(
        textIn('answered-req-chetan', 'You replied 22 Nov: My mentoring places are full until January.'),
        findsOneWidget,
      );
      expect(textIn('answered-req-hema', 'Accepted'), findsOneWidget);
      expect(
        inRow('answered-req-hema', find.text('Hema HiringManager · Mentoring Request', findRichText: true)),
        findsOneWidget,
      );
    });

    testWidgets('the other kinds of ask, in their words', (tester) async {
      final w = MentorWorld()
        ..incoming = []
        ..sold = [
          {
            ...purchaseJson('p-issue', title: 'Vendor Scorecard Design', buyer: Cast.hema),
            'issueReportedAt': iso(designDay(6, 10)),
            'issueNote': 'The recording link does not open.',
            'issueRespondedAt': iso(designDay(6, 12)),
            'issueResponseNote': 'I have shared it again.',
          },
          purchaseJson(
            'p-ended',
            title: 'Soft Services Audit',
            buyer: Cast.rahul,
            booking: bookingJson(at: designDay(7, 9)),
          ),
          purchaseJson(
            'p-noshow',
            title: 'Chiller Plant Basics',
            buyer: Cast.vivek,
            booking: bookingJson(
              at: designDay(6, 17),
              status: 'NO_SHOW',
              noShowBy: 'MENTOR',
              noShowReportedById: Cast.vivek.id,
              noShowNote: 'I waited for 20 minutes.',
              noShowReportedAt: designDay(6, 18),
            ),
          ),
        ]
        ..terms = [
          termJson(
            't-req',
            title: 'Integrated FM Foundations',
            status: 'PENDING_MENTOR',
            counterpart: Cast.pooja,
            createdAt: designDay(1, 10),
          ),
        ]
        ..hosted = [
          hostedGroupJson(
            'g-energy',
            pricePaisa: 49900,
            occurrences: [
              occurrenceJson('o1', seq: 1, at: designDay(5, 10)),
              occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
            ],
          ),
        ];
      await pumpEngagements(tester, world: w, height: 3200);
      expect(textIn('ask-issue:p-issue', 'Reported a problem'), findsOneWidget);
      expect(textIn('ask-issue:p-issue', '“The recording link does not open.”'), findsOneWidget);
      expect(textIn('ask-issue:p-issue', 'Reported 6 Dec'), findsOneWidget);
      expect(textIn('ask-issue:p-issue', 'You replied 6 Dec: I have shared it again.'), findsOneWidget);
      expect(textIn('ask-issue:p-issue', 'Reply Again'), findsOneWidget);
      expect(textIn('ask-noshow:p-noshow', 'Says you missed this session'), findsOneWidget);
      expect(textIn('ask-noshow:p-noshow', '“I waited for 20 minutes.”'), findsOneWidget);
      expect(textIn('ask-noshow:p-noshow', 'Answer by Tue 8 Dec, 6:00 PM'), findsOneWidget);
      expect(textIn('ask-noshow:p-noshow', 'Open to Answer'), findsOneWidget);
      expect(textIn('ask-call:p-ended', 'Ended today'), findsOneWidget);
      expect(textIn('ask-call:p-ended', 'Booked: Mon 7 Dec, 9:00 AM'), findsOneWidget);
      expect(textIn('ask-call:p-ended', 'Settles Mon 7 Dec, 3:45 PM'), findsOneWidget);
      for (final b in ['Mark as Held', 'Cancel Session', 'Message']) {
        expect(textIn('ask-call:p-ended', b), findsOneWidget);
      }
      expect(
        inRow(
          'ask-grp:g-energy',
          find.textContaining('Energy Audits for Mid-Size Offices · Attendance to Record', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(textIn('ask-grp:g-energy', 'Attendance not recorded'), findsOneWidget);
      expect(
        inRow('ask-grp:g-energy', find.textContaining('Day 1 of 2 · 14 of 20 registered', findRichText: true)),
        findsOneWidget,
      );
      expect(textIn('ask-grp:g-energy', 'Record Attendance'), findsOneWidget);
      expect(textIn('ask-req:t-req', 'Requested a programme'), findsOneWidget);
      expect(textIn('ask-req:t-req', 'No payment is taken until you accept.'), findsOneWidget);
      expect(textIn('ask-req:t-req', 'Expires Tue 22 Dec if not answered'), findsOneWidget);
      // Urgent first: the missed session and the problem lead.
      final order = [
        for (final k in [
          'ask-noshow:p-noshow',
          'ask-issue:p-issue',
          'ask-grp:g-energy',
          'ask-call:p-ended',
          'ask-req:t-req',
        ])
          tester.getTopLeft(find.byKey(ValueKey(k))).dy,
      ];
      expect(order, orderedEquals([...order]..sort()));
      expect(tester.widget<SegmentTabs>(find.byType(SegmentTabs)).badges, [0, 0, 0, 5, 0]);
    });

    testWidgets('nothing waiting: the next session is named', (tester) async {
      await pumpEngagements(tester, world: quiet(), tab: MentorTab.requests);
      expect(find.text('Nothing Needs My Attention'), findsOneWidget);
      expect(find.text('Your next session is Mon 7 Dec, 6:00 PM with Rahul Recruiter.'), findsOneWidget);
      expect(find.text('Action Needed'), findsNothing);
    });

    testWidgets('nothing waiting and nothing booked: what will come here', (tester) async {
      final w = quiet()
        ..sessions = []
        ..bookings = []
        ..hosted = []
        ..terms = [];
      await pumpEngagements(tester, world: w, tab: MentorTab.requests);
      expect(
        find.text('Mentoring requests, session requests and programme requests will appear here.'),
        findsOneWidget,
      );
    });

    testWidgets('a failed read says so, with Try Again', (tester) async {
      await pumpEngagements(
        tester,
        tab: MentorTab.requests,
        extra: {
          'GET /mentorship/requests/incoming': (_) => refuse('The server could not answer.', status: 500),
          'GET /mentor-services/purchases/mine': (_) => refuse('The server could not answer.', status: 500),
          'GET /mentor-plans/subscriptions/sold': (_) => refuse('The server could not answer.', status: 500),
        },
      );
      expect(find.text('Unable to Load My Requests'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
    });
  });

  group('Mentees', () {
    testWidgets('the mentees, soonest session first, in the design\'s words, Finished folded', (tester) async {
      await pumpEngagements(tester, tab: MentorTab.mentees);
      expect(find.text('3 Active · 1 Paused'), findsOneWidget);
      expect(find.text('Soonest Session First'), findsOneWidget);
      final ys = [
        for (final id in ['pair-rahul', 'pair-bina', 'pair-vivek', 'pair-hema'])
          tester.getTopLeft(find.byKey(ValueKey('mentee-$id'))).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
      expect(textIn('mentee-pair-rahul', 'Free Mentorship · Every Two Weeks · Since 14 Sep'), findsOneWidget);
      expect(textIn('mentee-pair-rahul', 'Next: Mon 7 Dec, 6:00 PM (today)'), findsOneWidget);
      expect(textIn('mentee-pair-rahul', '5 sessions held · 5 hr'), findsOneWidget);
      expect(textIn('mentee-pair-bina', 'Monthly Mentoring Plan · Ongoing Plan · ₹2,500/month'), findsOneWidget);
      expect(textIn('mentee-pair-bina', '1 of 2 sessions left · ends 31 Dec'), findsOneWidget);
      expect(textIn('mentee-pair-vivek', 'Next step: Step 4 of 6 · Condenser Water Treatment'), findsOneWidget);
      expect(textIn('mentee-pair-vivek', '3 of 6 sessions left · ends 15 Feb 2027'), findsOneWidget);
      expect(textIn('mentee-pair-hema', 'Paused'), findsOneWidget);
      expect(textIn('mentee-pair-hema', 'No session booked yet'), findsOneWidget);
      // ⋯ on an active mentee, none on a paused one.
      expect(find.byKey(const ValueKey('mentee-pair-rahul-more')), findsOneWidget);
      expect(find.byKey(const ValueKey('mentee-pair-hema-more')), findsNothing);
      expect(find.text('Finished (3)'), findsOneWidget);
      expect(find.byKey(const ValueKey('mentee-pair-chetan-free')), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('fold-Finished')));
      await tester.tap(find.byKey(const ValueKey('fold-Finished')));
      await tester.pumpAndSettle();
      expect(textIn('mentee-pair-chetan-free', 'Completed'), findsOneWidget);
      expect(textIn('mentee-pair-chetan-plan', 'Ended'), findsOneWidget);
      expect(textIn('mentee-pair-chetan-plan', 'Open'), findsOneWidget);
      expect(textIn('mentee-pair-chetan-plan', 'Message'), findsNothing);
      expect(textIn('mentee-pair-pooja-old', 'No session booked yet'), findsNothing);
      // The member's own mentor is on the other side.
      expect(find.text('Bhavna Buyer'), findsNothing);
    });

    testWidgets('the ⋯ of a mentee on a plan: Book a Session and Refund This Term; on a free one, Book a Session', (
      tester,
    ) async {
      await pumpEngagements(tester, tab: MentorTab.mentees);
      await tester.tap(find.byKey(const ValueKey('mentee-pair-bina-more')));
      await tester.pumpAndSettle();
      expect(find.text('Book a Session'), findsOneWidget);
      expect(find.text('Refund This Term'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mentee-pair-rahul-more')));
      await tester.pumpAndSettle();
      expect(find.text('Book a Session'), findsOneWidget);
      expect(find.text('Refund This Term'), findsNothing);
    });

    testWidgets('no mentees: what will come here, and Open Offerings opens this page\'s Offerings tab (LB-2)', (
      tester,
    ) async {
      final w = MentorWorld()..roster = [];
      final (_, rec) = await pumpEngagements(tester, world: w, tab: MentorTab.mentees);
      expect(find.text('No Mentees Yet'), findsOneWidget);
      expect(
        find.text(
          'When you accept a request or a member pays for a plan, your mentee will appear here, with their sessions, '
          'goals and notes.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Open Offerings'));
      await settle(tester);
      await settle(tester);
      // The website's `/mentorship/my?tab=services`: the same page on another tab, never a second page over it.
      expect(rec.sites, isEmpty);
      expect(openHubTabOf(tester), HubTab.services);
      expect(find.byType(MyMentoringPage, skipOffstage: false), findsOneWidget);
    });

    testWidgets('a failed read says so', (tester) async {
      await pumpEngagements(
        tester,
        tab: MentorTab.mentees,
        extra: {'GET /mentorship/mentors/me/roster': (_) => refuse('The server could not answer.', status: 500)},
      );
      expect(find.text('Unable to Load My Mentees'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
    });
  });

  group('Upcoming', () {
    testWidgets('the mentor\'s sessions by when, in the design\'s words; the member\'s own as mentee left out', (
      tester,
    ) async {
      await pumpEngagements(tester, tab: MentorTab.upcoming);
      // Each group counted, as the website's board heads its groups ("LATER 1"; T3-7).
      expect(find.text('TODAY · 1'), findsOneWidget);
      expect(find.text('NEXT 7 DAYS · 3'), findsOneWidget);
      expect(find.text('LATER · 3'), findsOneWidget);
      expect(textIn('session-item-session-s-rahul-1', 'Mon · 6:00 PM · 1 hr · Video Call · Free'), findsOneWidget);
      expect(textIn('session-item-session-s-rahul-1', 'Join from 5:45 PM'), findsOneWidget);
      expect(textIn('session-item-call-b-roster', 'Awaiting My Reply'), findsOneWidget);
      expect(textIn('session-item-call-b-roster', 'Review the Move'), findsOneWidget);
      expect(textIn('session-item-held-p-chiller', 'Awaiting Mentee'), findsOneWidget);
      expect(textIn('session-item-held-p-chiller', 'Thu · 7:00 PM · 45 min · Video Call · ₹1,499'), findsOneWidget);
      expect(textIn('session-item-group-g-energy-2', 'Day 2 of 2 · 14 of 20 registered'), findsOneWidget);
      expect(textIn('session-item-group-g-energy-2', 'Open Session'), findsOneWidget);
      expect(textIn('session-item-session-s-vivek-4', 'Step 4 of 6 · Condenser Water Treatment'), findsOneWidget);
      expect(textIn('session-item-session-s-bina-15', 'Tue · 6:00 PM · 1 hr · Video Call · Plan'), findsOneWidget);
      expect(find.byKey(const ValueKey('session-item-session-s-aarav-own')), findsNothing);
      expect(find.byKey(const ValueKey('session-item-call-b-aarav-bought')), findsNothing);
      expect(find.text('Lease Abstract Review'), findsNothing);
    });

    testWidgets('each row\'s ⋯ holds its kind\'s own way to move it', (tester) async {
      await pumpEngagements(tester, tab: MentorTab.upcoming);
      Future<List<String>> menu(String id) async {
        await tester.ensureVisible(find.byKey(ValueKey('session-more-$id')));
        await tester.tap(find.byKey(ValueKey('session-more-$id')));
        await tester.pumpAndSettle();
        final words = [
          for (final w in tester.widgetList<Text>(
            find.descendant(of: find.byType(PopupMenuItem<int>), matching: find.byType(Text)),
          ))
            w.data ?? '',
        ];
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        return words;
      }

      expect(await menu('session-s-rahul-1'), ['Move Session', 'Cancel Session', 'Open Mentorship']);
      // A booked call's own link is the mentor's to change (behaviour-2); the move Hema asked for is answered on Requests.
      expect(await menu('call-b-roster'), ['Change Meeting Link', 'Cancel Session']);
      expect(await menu('held-p-chiller'), ['Withdraw the Time']);
      expect(find.byKey(const ValueKey('session-more-group-g-energy-2')), findsNothing);
    });

    testWidgets('no sessions ahead, and a failed read', (tester) async {
      final w = MentorWorld()
        ..sessions = []
        ..bookings = []
        ..hosted = []
        ..sold = [];
      await pumpEngagements(tester, world: w, tab: MentorTab.upcoming);
      expect(find.text('No Upcoming Sessions'), findsOneWidget);
      expect(find.text('No sessions booked in the next 60 days.'), findsOneWidget);

      await pumpEngagements(
        tester,
        tab: MentorTab.upcoming,
        extra: {'GET /mentorship/sessions': (_) => refuse('The server could not answer.', status: 500)},
      );
      expect(find.text('Unable to Load Sessions'), findsOneWidget);
    });
  });

  group('Past', () {
    testWidgets('the last 60 days newest first, a month at a time, then Past Engagements', (tester) async {
      await pumpEngagements(tester, tab: MentorTab.past, height: 3600);
      // Past 60 Days, newest first.
      final ys = [
        for (final id in [
          'session-s-bina-3',
          'session-s-rahul-nov23',
          'call-b-scorecard',
          'session-s-v3',
          'group-g-space-1',
          'session-s-rahul-nov9',
        ])
          tester.getTopLeft(find.byKey(ValueKey('session-item-$id'))).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
      expect(textIn('session-item-session-s-bina-3', 'Add Notes'), findsOneWidget);
      expect(textIn('session-item-session-s-rahul-nov23', 'Add Notes'), findsNothing);
      expect(find.byKey(const ValueKey('session-more-session-s-bina-3')), findsNothing);
      expect(find.text('Past Engagements'), findsOneWidget);
      expect(find.text('Newest First'), findsOneWidget);
      expect(textIn('closed-p-scorecard', '1:1 Call · Hema HiringManager'), findsOneWidget);
      expect(textIn('closed-p-scorecard', 'Held 20 Nov'), findsOneWidget);
      expect(textIn('closed-p-kpi', 'Resource · Rahul Recruiter'), findsOneWidget);
      expect(textIn('closed-p-kpi', 'Delivered 12 Nov'), findsOneWidget);
      expect(
        textIn('closed-p-water', 'Refunded 26 Oct · Reason: The call clashed with a plant shutdown.'),
        findsOneWidget,
      );
      await tester.tap(find.text('By Month'));
      await settle(tester);
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.byKey(const ValueKey('session-item-group-g-energy-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('session-item-session-s-bina-3')), findsOneWidget);
      expect(find.byKey(const ValueKey('session-item-session-s-rahul-nov23')), findsNothing);
    });

    testWidgets('closed sales page in as the list nears its end', (tester) async {
      final w = MentorWorld()
        ..closed = [
          for (var i = 0; i < 25; i++)
            purchaseJson(
              'p-old-$i',
              title: 'Vendor Review $i',
              status: 'FULFILLED',
              buyer: Cast.rahul,
              createdAt: DateTime(2026, 11, 30 - i, 10),
              fulfilledAt: DateTime(2026, 11, 30 - i, 12),
            ),
        ];
      final (api, _) = await pumpEngagements(tester, world: w, tab: MentorTab.past, height: 1200);
      expect(soldQuery(api), containsPair('scope', 'closed'));
      expect(soldQuery(api)?['page'], 1);
      expect(find.byKey(const ValueKey('closed-p-old-19'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('closed-p-old-20'), skipOffstage: false), findsNothing);
      // Down to the foot of the list: the next 20 are asked for.
      await tester.dragUntilVisible(
        find.byKey(const ValueKey('closed-p-old-19')),
        find.descendant(of: find.byType(RefreshIndicator), matching: find.byType(Scrollable)).first,
        const Offset(0, -400),
      );
      await settle(tester);
      expect(soldQuery(api)?['page'], 2);
      expect(find.byKey(const ValueKey('closed-p-old-24'), skipOffstage: false), findsOneWidget);
    });

    testWidgets('nothing closed yet', (tester) async {
      await pumpEngagements(tester, world: MentorWorld()..closed = [], tab: MentorTab.past);
      expect(find.text('Nothing has finished yet.'), findsOneWidget);
    });

    // T3-5 (fix round 5, 11 Dec 2026): every row of the website's Past engagements carries a round Message, the
    // purchase's thread (`HistoryRow`); the app's rows, and the sheet a row opens, had none.
    testWidgets('each Past Engagements row and the sheet it opens carry Message, the purchase\'s thread', (
      tester,
    ) async {
      final (api, rec) = await pumpEngagements(
        tester,
        tab: MentorTab.past,
        height: 3600,
        extra: {
          for (final id in ['p-scorecard', 'p-kpi', 'p-water'])
            'POST /mentor-services/purchases/$id/conversation': (_) => {'conversationId': 'conv-$id'},
        },
      );
      for (final id in ['p-scorecard', 'p-kpi', 'p-water']) {
        expect(textIn('closed-$id', 'Message'), findsOneWidget, reason: id);
      }
      await tester.ensureVisible(textIn('closed-p-kpi', 'Message'));
      await tester.pumpAndSettle();
      await tester.tap(textIn('closed-p-kpi', 'Message'));
      await settle(tester);
      expect(api.calls, contains('POST /mentor-services/purchases/p-kpi/conversation'));
      expect(rec.opened, ['conversation:conv-p-kpi']);

      await tester.tap(textIn('closed-p-scorecard', 'Vendor Scorecard Design'));
      await tester.pumpAndSettle();
      final sheet = find.byType(PurchaseSheet);
      expect(sheet, findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('Message')), findsOneWidget);
      await tester.tap(find.descendant(of: sheet, matching: find.text('Message')));
      await settle(tester);
      expect(sheet, findsNothing, reason: 'the sheet closes before the thread opens');
      expect(rec.opened, ['conversation:conv-p-kpi', 'conversation:conv-p-scorecard']);
    });
  });

  group('Goals', () {
    testWidgets('the summary, the open goals by target date, the rest folded; the member\'s own left out', (
      tester,
    ) async {
      await pumpEngagements(tester, tab: MentorTab.goals);
      expect(find.text('4 open · 1 achieved · 59% average progress'), findsOneWidget);
      expect(find.byKey(const ValueKey('add-goal')), findsOneWidget);
      final ys = [
        for (final id in ['goal-1', 'goal-2', 'goal-3', 'goal-4'])
          tester.getTopLeft(find.byKey(ValueKey('goal-$id'))).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
      expect(textIn('goal-goal-1', 'With Rahul Recruiter · Target 15 Jan 2027'), findsOneWidget);
      expect(find.text('Finished or Dropped (1)'), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-goal-5')), findsNothing);
      expect(find.byKey(const ValueKey('goal-goal-own')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('fold-Finished or Dropped')));
      await tester.pumpAndSettle();
      expect(textIn('goal-goal-5', 'With Rahul Recruiter · Achieved 20 Nov'), findsOneWidget);
    });

    testWidgets('the summary reads as the mentee side\'s: a count of nothing is left out (design-7)', (tester) async {
      final achieved = goalJson2(
        'goal-done',
        mentorshipId: 'pair-rahul',
        title: 'Draft a business case for occupancy sensors',
        status: 'ACHIEVED',
        progress: 100,
        achievedAt: DateTime(2026, 11, 20, 10),
      );
      await pumpEngagements(tester, world: MentorWorld()..goals = [achieved], tab: MentorTab.goals);
      expect(find.text('1 achieved · 100% average progress'), findsOneWidget);
      expect(find.textContaining('0 open'), findsNothing);

      final dropped = goalJson2('goal-dropped', mentorshipId: 'pair-bina', status: 'DROPPED', progress: 30);
      await pumpEngagements(tester, world: MentorWorld()..goals = [dropped], tab: MentorTab.goals);
      expect(find.textContaining('average progress'), findsNothing, reason: 'a dropped goal counts for neither');
      expect(find.byKey(const ValueKey('add-goal')), findsOneWidget, reason: 'Add Goal keeps its place');
      expect(find.text('Finished or Dropped (1)'), findsOneWidget);
    });

    testWidgets('no goals yet, and a failed read', (tester) async {
      await pumpEngagements(tester, world: MentorWorld()..goals = [], tab: MentorTab.goals);
      expect(find.text('No Goals Yet'), findsOneWidget);
      // The words lead to the button under them (the device check of 9 Dec 2026).
      expect(find.text('Add one with a mentee, and its progress will appear here.'), findsOneWidget);
      expect(find.text('Add Goal'), findsOneWidget);

      // With no mentee to add one with, no button, and the approved words.
      await pumpEngagements(
        tester,
        world: MentorWorld()
          ..goals = []
          ..roster = [],
        tab: MentorTab.goals,
      );
      expect(
        find.text('A goal is set with a mentee on the mentorship page, and its progress will appear here.'),
        findsOneWidget,
      );
      expect(find.text('Add Goal'), findsNothing);

      await pumpEngagements(
        tester,
        tab: MentorTab.goals,
        extra: {'GET /mentorship/goals/mine': (_) => refuse('The server could not answer.', status: 500)},
      );
      expect(find.text('Unable to Load My Goals'), findsOneWidget);
    });
  });

  group('for the drawer and the Dashboard', () {
    testWidgets('the glance: the same count, and the mentor\'s own next session, never one as the mentee', (
      tester,
    ) async {
      final w = MentorWorld()
        ..sessions.add(
          rangeSessionJson(
            's-aarav-early',
            at: designDay(7, 12),
            side: 'MENTEE',
            mentorshipId: 'pair-aarav-own',
            counterpart: Cast.bhavna,
          ),
        );
      final api = FakeApi(w.routes);
      final glance = await tester.runAsync(() => loadMentorGlance(api.client(), now: designNow));
      expect(glance!.asks, 3);
      expect(glance.next?.id, 'session-s-rahul-1');
      expect(glance.next?.person?.name, 'Rahul Recruiter');
      final none = await tester.runAsync(() => countMentorAsks(FakeApi(quiet().routes).client(), now: designNow));
      expect(none, 0);
      // A read that fails counts as nothing, as on the screen; the count never throws.
      final failing = await tester.runAsync(() => countMentorAsks(FakeApi({}).client(), now: designNow));
      expect(failing, 0);
    });
  });
}
