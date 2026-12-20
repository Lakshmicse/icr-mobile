import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_colors.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/my_mentoring_controller.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/add_goal.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/hosted_session.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/more_pages.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/purchase_sheet.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_item_tile.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_items.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/side_frame.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/side_rows.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:icr_mobile/features/workspaces/page_kit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/mentoring_cast.dart';

/// The parts both side screens are built from (contract §2.5, §2.7): the frame, a session row and its Join, the person
/// with their plan, a goal, a fold, a closed sale or purchase, the purchase sheet, the ⋯ pages and Add Goal.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();
  final repo = repoOf(FakeApi({}));

  Future<void> pumpBody(WidgetTester tester, Widget body, {double height = 1828}) async {
    phone(tester, height: height);
    await pumpApp(
      tester,
      Scaffold(
        body: ListView(padding: const EdgeInsets.all(16), children: [body]),
      ),
    );
  }

  SessionItem itemOf(
    MentoringSide side, {
    List<Map<String, Object?>> sessions = const [],
    List<Map<String, Object?>> bookings = const [],
    SessionSources sources = const SessionSources(),
  }) => buildSessionItems(
    side: side,
    sessions: [for (final s in sessions) repo.sessionFrom(s)],
    bookings: [for (final b in bookings) repo.rangeBookingFrom(b)],
    sources: sources,
    from: DateTime(2026, 10),
    to: DateTime(2027, 3),
    newestFirst: false,
    now: designNow,
  ).single;

  group('sides', () {
    test('the tab names, their sub words and the paths that open each side', () {
      expect(MentorTab.values.map((t) => t.label), ['Mentees', 'Upcoming', 'Past', 'Requests', 'Goals']);
      expect(MenteeTab.values.map((t) => t.label), ['Mentors', 'Upcoming', 'Past', 'Requests', 'Goals']);
      expect(MentorTab.fromSub('requests'), MentorTab.requests);
      expect(MentorTab.fromSub('mentors'), isNull);
      expect(MentorTab.fromSub(null), isNull);
      expect(MenteeTab.fromSub('mentors'), MenteeTab.mentors);
      expect(MenteeTab.fromSub('work'), isNull);
      expect(mentorSidePath(), '/mentorship/my?tab=work');
      expect(
        mentorSidePath(tab: MentorTab.requests, focusId: 'req-1'),
        '/mentorship/my?tab=work&sub=requests&focus=req-1',
      );
      expect(mentorSidePath(focusId: 'p-1'), '/mentorship/my?tab=work&focus=p-1');
      expect(menteeSidePath(), '/mentorship/my?tab=purchases');
      expect(
        menteeSidePath(tab: MenteeTab.past, purchaseId: 'p-2'),
        '/mentorship/my?tab=purchases&sub=past&purchase=p-2',
      );
      expect(mentorSideTitle, 'My Mentor Engagements');
      expect(menteeSideTitle, 'My Mentoring Sessions');
      expect(mentorSideCaption, 'Manage mentoring relationships where you provide guidance to other professionals.');
      expect(menteeSideCaption, 'Manage your learning and development engagements with mentors.');
    });
  });

  group('the frame', () {
    testWidgets('the title, the caption, five tabs with the badge, the calendar and ⋯ with its counts', (tester) async {
      final semantics = tester.ensureSemantics();
      phone(tester);
      var calendar = 0;
      final picked = <String>[];
      final tabs = <int>[];
      await pumpApp(
        tester,
        MentoringSideFrame(
          title: mentorSideTitle,
          caption: mentorSideCaption,
          tabs: [for (final t in MentorTab.values) t.label],
          selected: 3,
          onSelect: tabs.add,
          badges: const [0, 0, 0, 3, 0],
          onCalendar: () => calendar++,
          more: [
            SideMoreEntry('Certificates', count: 2, onTap: () => picked.add('certificates'), key: 'certificates'),
            SideMoreEntry('Reports', onTap: () => picked.add('reports'), key: 'reports'),
          ],
          onBell: () {},
          body: const Text('The Requests tab'),
        ),
      );
      expect(find.text('My Mentor Engagements'), findsOneWidget);
      expect(find.text(mentorSideCaption), findsOneWidget);
      for (final t in MentorTab.values) {
        expect(find.text(t.label), findsOneWidget);
      }
      expect(find.text('3'), findsOneWidget);
      expect(find.text('The Requests tab'), findsOneWidget);
      expect(find.bySemanticsLabel('Calendar'), findsOneWidget);
      expect(find.bySemanticsLabel('More'), findsOneWidget);
      // The calendar, then ⋯, then the bell.
      final calendarX = tester.getCenter(find.byKey(const ValueKey('side-calendar'))).dx;
      final moreX = tester.getCenter(find.byKey(const ValueKey('side-more'))).dx;
      expect(calendarX, lessThan(moreX));
      expect(moreX, lessThan(tester.getCenter(find.bySemanticsLabel(RegExp('^Notifications'))).dx));

      await tester.tap(find.byKey(const ValueKey('side-calendar')));
      expect(calendar, 1);
      await tester.tap(find.text('Mentees'));
      expect(tabs, [0]);

      await tester.tap(find.byKey(const ValueKey('side-more')));
      await tester.pumpAndSettle();
      final certificates = find.byKey(const ValueKey('side-more-certificates'));
      expect(find.descendant(of: certificates, matching: find.text('Certificates')), findsOneWidget);
      expect(find.descendant(of: certificates, matching: find.text('2')), findsOneWidget);
      final reports = find.byKey(const ValueKey('side-more-reports'));
      expect(find.descendant(of: reports, matching: find.text('Reports')), findsOneWidget);
      expect(
        find.descendant(of: reports, matching: find.byType(Text)),
        findsOneWidget,
        reason: 'no count',
      );
      // Under the bar, at the right.
      expect(tester.getTopLeft(certificates).dy, greaterThanOrEqualTo(56));
      await tester.tap(certificates);
      await tester.pumpAndSettle();
      expect(picked, ['certificates']);
      semantics.dispose();
    });

    testWidgets('with nothing in it there is no ⋯', (tester) async {
      phone(tester);
      await pumpApp(
        tester,
        MentoringSideFrame(
          title: menteeSideTitle,
          caption: menteeSideCaption,
          tabs: [for (final t in MenteeTab.values) t.label],
          selected: 0,
          onSelect: (_) {},
          onCalendar: () {},
          onBell: () {},
          body: const SizedBox(),
        ),
      );
      expect(find.byKey(const ValueKey('side-calendar')), findsOneWidget);
      expect(find.byKey(const ValueKey('side-more')), findsNothing);
      expect(find.text(menteeSideCaption), findsOneWidget);
    });
  });

  group('a session row', () {
    testWidgets('its words, kind, pill, buttons, ⋯ entries, focus tint and tap', (tester) async {
      final item = itemOf(MentoringSide.mentor, sessions: [rangeSessionJson('rahul', at: designDay(7, 18))]);
      final chosen = <String>[];
      var opened = 0;
      await pumpBody(
        tester,
        SessionItemTile(
          item: item,
          now: designNow,
          focused: true,
          onTap: () => opened++,
          buttons: [
            sessionJoinButton(item, designNow)!,
            QuietButton(label: 'Message', icon: LucideIcons.messageSquare, onPressed: () => chosen.add('message')),
          ],
          menu: [
            SessionItemMenu('Move Session', () => chosen.add('move')),
            SessionItemMenu('Cancel Session', () => chosen.add('cancel'), danger: true),
          ],
        ),
      );
      expect(find.text('Mentoring Session'), findsOneWidget);
      expect(find.text('Rahul Recruiter · Talent Acquisition Lead, FM'), findsOneWidget);
      expect(find.text('Mon · 6:00 PM · 1 hr · Video Call · Free'), findsOneWidget);
      expect(find.text('Mentoring'), findsOneWidget);
      expect(find.text('Scheduled'), findsOneWidget);
      expect(find.text('Join from 5:45 PM'), findsOneWidget);
      expect(find.byKey(const ValueKey('join-later')), findsOneWidget);
      expect(find.text('DEC'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      final card = tester.widget<MentoringCard>(find.byKey(const ValueKey('session-item-session-rahul')));
      expect(card.tint, MentoringColors.focus);

      await tester.tap(find.byKey(const ValueKey('session-more-session-rahul')));
      await tester.pumpAndSettle();
      expect(find.text('Move Session'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Cancel Session')).style?.color, AppColors.error);
      await tester.tap(find.text('Move Session'));
      await tester.pumpAndSettle();
      expect(chosen, ['move']);

      await tester.tap(find.text('Message'));
      expect(chosen, ['move', 'message']);
      await tester.tap(find.text('Mentoring Session'));
      expect(opened, 1);
    });

    testWidgets('a row with no menu has no ⋯, and an ended one has a grey date', (tester) async {
      final item = itemOf(
        MentoringSide.mentor,
        sessions: [rangeSessionJson('held', at: designDay(3, 18), status: 'COMPLETED', counterpart: Cast.bina)],
      );
      await pumpBody(tester, SessionItemTile(item: item, now: designNow));
      expect(find.byKey(const ValueKey('session-more-session-held')), findsNothing);
      expect(find.text('Completed'), findsOneWidget);
      final card = tester.widget<MentoringCard>(find.byKey(const ValueKey('session-item-session-held')));
      expect(card.tint, isNull);
    });

    testWidgets('a key the caller gives is the row\'s only one', (tester) async {
      final item = itemOf(MentoringSide.mentor, sessions: [rangeSessionJson('rahul', at: designDay(7, 18))]);
      await pumpBody(
        tester,
        SessionItemTile(key: const ValueKey('session-item-session-rahul'), item: item, now: designNow),
      );
      expect(find.byKey(const ValueKey('session-item-session-rahul')), findsOneWidget);
    });

    test('Join shows only for a booked, paid session with a link, on its own day, until its window closes', () {
      SessionItem mentoring(DateTime at, {String status = 'SCHEDULED', String? link = 'https://meet.google.com/x'}) =>
          itemOf(
            MentoringSide.mentor,
            sessions: [rangeSessionJson('s', at: at, status: status, link: link)],
          );
      expect(sessionJoinButton(mentoring(designDay(7, 18)), designNow), isA<JoinButton>());
      expect(sessionJoinButton(mentoring(designDay(7, 10)), designNow), isA<JoinButton>(), reason: 'under way');
      expect(sessionJoinButton(mentoring(designDay(8, 18)), designNow), isNull, reason: 'another day');
      expect(sessionJoinButton(mentoring(designDay(7, 8)), designNow), isNull, reason: 'its window has closed');
      expect(sessionJoinButton(mentoring(designDay(7, 18), link: null), designNow), isNull);
      expect(sessionJoinButton(mentoring(designDay(7, 18), status: 'CANCELLED'), designNow), isNull);
      expect(
        sessionJoinButton(mentoring(designDay(7, 18), status: 'REQUESTED'), designNow),
        isNull,
        reason: 'not booked yet',
      );
      final due = itemOf(
        MentoringSide.mentee,
        bookings: [rangeBookingJson('b', purchaseId: 'p-due', at: designDay(7, 17), side: 'MENTEE')],
        sources: SessionSources(
          purchases: [repo.purchaseFrom(purchaseJson('p-due', side: 'BUYER', status: 'CONFIRMED'))],
        ),
      );
      expect(sessionJoinButton(due, designNow), isNull, reason: 'not paid for yet');
    });
  });

  group('the person with their plan', () {
    final rahul = repo.personFrom(castPerson(Cast.rahul));
    final bina = repo.personFrom(castPerson(Cast.bina));

    testWidgets('a free mentorship: kind, next session, what was held, Message, Open and ⋯', (tester) async {
      final calls = <String>[];
      await pumpBody(
        tester,
        PairingPlanRow(
          key: const ValueKey('mentee-pair-rahul'),
          person: rahul,
          statusLabel: 'Active',
          statusTone: PillTone.mint,
          kindLine: 'Free Mentorship · Every Two Weeks · Since 14 Sep',
          nextLine: 'Next: Mon 7 Dec, 6:00 PM (today)',
          heldLine: '5 sessions held · 5 hr',
          onOpen: () => calls.add('open'),
          onMessage: () => calls.add('message'),
          onPerson: () => calls.add('person'),
          menu: [SessionItemMenu('Book a Session', () => calls.add('book'))],
        ),
      );
      expect(find.text('Rahul Recruiter'), findsOneWidget);
      expect(find.text('Talent Acquisition Lead, FM · Kestrel Workplace Solutions'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Free Mentorship · Every Two Weeks · Since 14 Sep'), findsOneWidget);
      expect(find.byIcon(LucideIcons.handshake), findsOneWidget);
      expect(find.text('Next: Mon 7 Dec, 6:00 PM (today)'), findsOneWidget);
      expect(find.text('5 sessions held · 5 hr'), findsOneWidget);
      expect(find.text('No session booked yet'), findsNothing);
      await tester.tap(find.text('Message'));
      await tester.tap(find.text('Open'));
      await tester.tap(find.text('Rahul Recruiter'));
      await tester.tap(find.byKey(const ValueKey('mentee-pair-rahul-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Book a Session'));
      await tester.pumpAndSettle();
      expect(calls, ['message', 'open', 'person', 'book']);
    });

    testWidgets('a plan: its allowance over one segment per session, the used ones green', (tester) async {
      await pumpBody(
        tester,
        PairingPlanRow(
          person: bina,
          statusLabel: 'Active',
          statusTone: PillTone.mint,
          kindLine: 'Monthly Mentoring Plan · Ongoing Plan · ₹2,500/month',
          kindIcon: LucideIcons.repeat,
          allowanceUsed: 1,
          allowance: 2,
          allowanceText: '1 of 2 sessions left · ends 31 Dec',
          nextLine: 'Next: Tue 15 Dec, 6:00 PM (in 8 days)',
          onOpen: () {},
          onMessage: () {},
        ),
      );
      expect(find.text('1 of 2 sessions left · ends 31 Dec'), findsOneWidget);
      expect(find.byIcon(LucideIcons.repeat), findsOneWidget);
      expect(find.byKey(const ValueKey('segment-0-used')), findsOneWidget);
      expect(find.byKey(const ValueKey('segment-1-left')), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('1 of 2 sessions left · ends 31 Dec')).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('segment-0-used'))).dy),
      );
    });

    testWidgets('twelve sessions are twelve segments; more are one bar', (tester) async {
      await pumpBody(tester, const AllowanceSegments(used: 5, allowance: 12));
      expect(find.byKey(const ValueKey('segment-4-used')), findsOneWidget);
      expect(find.byKey(const ValueKey('segment-11-left')), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await pumpBody(tester, const AllowanceSegments(used: 5, allowance: 13));
      expect(find.byKey(const ValueKey('segment-0-used')), findsNothing);
      expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, closeTo(5 / 13, 1e-9));
    });

    testWidgets('a programme: its next step; no session booked reads so while the row offers Message', (tester) async {
      await pumpBody(
        tester,
        Column(
          children: [
            PairingPlanRow(
              person: rahul,
              statusLabel: 'Paused',
              statusTone: PillTone.amber,
              kindLine: 'Chiller Plant Reliability Programme · Programme · 6 sessions in order',
              allowanceUsed: 3,
              allowance: 6,
              allowanceText: '3 of 6 sessions left · ends 15 Feb 2027',
              nextStep: 'Next step: Step 4 of 6 · Condenser Water Treatment',
              onOpen: () {},
              onMessage: () {},
            ),
            PairingPlanRow(
              person: bina,
              statusLabel: 'Completed',
              statusTone: PillTone.blue,
              kindLine: 'Free Mentorship · Monthly · Since 2 Oct',
              onOpen: () {},
            ),
          ],
        ),
      );
      expect(find.text('Next step: Step 4 of 6 · Condenser Water Treatment'), findsOneWidget);
      expect(find.byIcon(LucideIcons.layers), findsOneWidget);
      expect(find.text('No session booked yet'), findsOneWidget, reason: 'only the live row says so');
      expect(find.text('Message'), findsOneWidget);
      expect(find.text('Open'), findsNWidgets(2));
    });
  });

  group('a goal', () {
    testWidgets('open, achieved and dropped, with whom, the target or when it was met, and its progress', (
      tester,
    ) async {
      PairingGoal goal(Map<String, Object?> json) => repo.goalFrom(json);
      var opened = 0;
      await pumpBody(
        tester,
        Column(
          children: [
            GoalProgressRow(
              goal: goal(goalJson2('g-open', progress: 80, targetDate: DateTime(2027, 1, 15))),
              onTap: () => opened++,
            ),
            GoalProgressRow(
              goal: goal(
                goalJson2(
                  'g-met',
                  title: 'Draft a business case for occupancy sensors',
                  status: 'ACHIEVED',
                  progress: 100,
                  achievedAt: DateTime(2026, 11, 20),
                ),
              ),
            ),
            GoalProgressRow(
              goal: goal(goalJson2('g-dropped', title: 'Shadow a night shift', status: 'DROPPED', progress: 10)),
            ),
          ],
        ),
      );
      expect(find.text('With Rahul Recruiter · Target 15 Jan 2027'), findsOneWidget);
      expect(find.text('80%'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('With Rahul Recruiter · Achieved 20 Nov'), findsOneWidget);
      expect(find.text('Achieved'), findsOneWidget);
      expect(find.text('Dropped'), findsOneWidget);
      expect(find.text('With Rahul Recruiter'), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-g-open')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('goal-g-open')));
      expect(opened, 1);
    });
  });

  group('a fold', () {
    testWidgets('folded first; Show opens it, Hide folds it again', (tester) async {
      final changes = <bool>[];
      await pumpBody(
        tester,
        FoldLine('Finished', 3, onChanged: changes.add, children: const [Text('Hema HiringManager')]),
      );
      expect(find.text('Finished (3)'), findsOneWidget);
      expect(find.text('Show'), findsOneWidget);
      expect(find.text('Hema HiringManager'), findsNothing);
      await tester.tap(find.text('Finished (3)'));
      await tester.pump();
      expect(find.text('Hide'), findsOneWidget);
      expect(find.text('Hema HiringManager'), findsOneWidget);
      await tester.tap(find.text('Hide'));
      await tester.pump();
      expect(find.text('Hema HiringManager'), findsNothing);
      expect(changes, [true, false]);
    });

    testWidgets('a fold opened for a focused row inside it, and one a screen holds', (tester) async {
      await pumpBody(
        tester,
        Column(
          children: [
            const FoldLine('Recently Answered', 2, initiallyOpen: true, children: [Text('Pooja Professional')]),
            FoldLine('Earlier', 1, open: false, onChanged: (_) {}, children: const [Text('Vivek Vendor')]),
          ],
        ),
      );
      expect(find.text('Pooja Professional'), findsOneWidget);
      expect(find.text('Vivek Vendor'), findsNothing);
      await tester.tap(find.text('Earlier (1)'));
      await tester.pump();
      expect(find.text('Vivek Vendor'), findsNothing, reason: 'the screen decides');
    });
  });

  group('closed sales and purchases', () {
    ServicePurchase p(Map<String, Object?> json) => repo.purchaseFrom(json);

    test('a sale on the mentor side: the kind and buyer, and how it ended', () {
      final held = closedPurchase(
        p(
          purchaseJson(
            'p1',
            title: 'Vendor Scorecard Design',
            status: 'FULFILLED',
            buyer: Cast.hema,
            fulfilledAt: DateTime(2026, 11, 20, 19),
          ),
        ),
        MentoringSide.mentor,
      );
      expect(
        (held.title, held.kindLine, held.outcome, held.amountPaisa),
        ('Vendor Scorecard Design', '1:1 Call · Hema HiringManager', 'Held 20 Nov', 149900),
      );
      expect(held.outcomeIcon, LucideIcons.circleCheck);
      final resource = closedPurchase(
        p(
          purchaseJson(
            'p2',
            type: 'RESOURCE',
            title: 'FM Contract KPI Templates',
            pricePaisa: 49900,
            status: 'FULFILLED',
            buyer: Cast.rahul,
            paidAt: DateTime(2026, 11, 12, 10),
          ),
        ),
        MentoringSide.mentor,
      );
      expect((resource.kindLine, resource.outcome), ('Resource · Rahul Recruiter', 'Delivered 12 Nov'));
      expect(resource.outcomeIcon, LucideIcons.fileText);
      final refunded = closedPurchase(
        p(
          purchaseJson(
            'p3',
            status: 'REFUNDED',
            refundedAt: DateTime(2026, 10, 26, 10),
            cancelReason: 'The call clashed with a plant shutdown.',
          ),
        ),
        MentoringSide.mentor,
      );
      expect(refunded.outcome, 'Refunded 26 Oct · Reason: The call clashed with a plant shutdown.');
      String outcome(Map<String, Object?> json) => closedPurchase(p(json), MentoringSide.mentor).outcome;
      expect(
        outcome(purchaseJson('p4', status: 'CANCELLED', cancelReason: 'Moved to the spring audit.')),
        'Cancelled · Reason: Moved to the spring audit.',
      );
      expect(outcome(purchaseJson('p5', status: 'CANCELLED')), 'Cancelled');
      expect(
        outcome(
          purchaseJson(
            'p6',
            status: 'DECLINED',
            request: sessionRequestJson(declineReason: 'Fully booked until January.'),
          ),
        ),
        'Declined · Reason: Fully booked until January.',
      );
      expect(outcome(purchaseJson('p7', status: 'REFUND_DUE')), 'Refund due');
      expect(
        outcome(
          purchaseJson(
            'p8',
            status: 'CONFIRMED',
            booking: bookingJson(at: designDay(1, 17), status: 'COMPLETED'),
          ),
        ),
        'Payment still due',
      );
      expect(outcome(purchaseJson('p9', status: 'EXPIRED')), 'Expired');
      final query = closedPurchase(
        p(purchaseJson('p10', type: 'QUERY', status: 'FULFILLED', fulfilledAt: DateTime(2026, 11, 2, 10))),
        MentoringSide.mentor,
      );
      expect((query.kindLine, query.outcome), ('Written Consultation · Vivek Vendor', 'Delivered 2 Nov'));
    });

    test('a purchase on the mentee side names the kind and the mentor', () {
      final call = closedPurchase(
        p(
          purchaseJson(
            'p1',
            side: 'BUYER',
            status: 'FULFILLED',
            mentor: Cast.vivek,
            fulfilledAt: DateTime(2026, 10, 23),
          ),
        ),
        MentoringSide.mentee,
      );
      expect(call.kindLine, '1:1 Call · Vivek Vendor', reason: 'one kind, one name, on both sides (R5)');
      final seat = closedPurchase(
        p(
          purchaseJson(
            'p2',
            type: 'GROUP_SESSION',
            side: 'BUYER',
            status: 'FULFILLED',
            mentor: Cast.aarav,
            fulfilledAt: DateTime(2026, 11, 14, 13),
          ),
        ),
        MentoringSide.mentee,
      );
      expect((seat.kindLine, seat.outcome), ('Group Session · Aarav Khanna', 'Held 14 Nov'));
    });

    test('a term and a cohort place', () {
      PlanTerm t(Map<String, Object?> json) => repo.planTermFrom(json);
      final done = closedTerm(t(termJson('t1', status: 'COMPLETED')), MentoringSide.mentor);
      expect(
        (done.title, done.kindLine, done.outcome, done.amountPaisa),
        ('Chiller Plant Reliability Programme', 'Programme · Vivek Vendor', 'Completed', 1499900),
      );
      final plan = closedTerm(
        t(
          termJson('t2', kind: 'RECURRING', title: 'Monthly Mentoring Plan', status: 'EXPIRED', counterpart: Cast.bina),
        ),
        MentoringSide.mentor,
      );
      expect((plan.kindLine, plan.outcome), ('Ongoing Plan · Bina BranchAdmin', 'Expired'));
      String outcome(Map<String, Object?> json) => closedTerm(t(json), MentoringSide.mentee).outcome;
      expect(
        outcome(termJson('t3', status: 'DECLINED', declineReason: 'No openings this quarter.')),
        'Declined · Reason: No openings this quarter.',
      );
      expect(
        outcome(termJson('t4', status: 'CANCELLED', cancelReason: 'Changed roles.')),
        'Cancelled · Reason: Changed roles.',
      );
      expect(
        outcome(termJson('t5', status: 'REFUNDED', cancelReason: 'Sessions could not be held.')),
        'Refunded · Reason: Sessions could not be held.',
      );

      final place = closedEnrolment(
        repo.enrolmentFrom({
          'id': 'e1',
          'programId': 'prog-1',
          'role': 'MENTEE',
          'status': 'REJECTED',
          'program': {
            'id': 'prog-1',
            'slug': 'fm-leaders',
            'name': 'FM Leaders Cohort',
            'status': 'RUNNING',
            'organiser': castPerson(Cast.chetan),
          },
        }),
      );
      expect(
        (place.title, place.kindLine, place.outcome, place.amountPaisa),
        ('FM Leaders Cohort', 'Cohort Programme · Applied as Mentee', 'Not Selected', null),
      );
    });

    testWidgets('the row: title and amount, the kind, how it ended, its buttons and ⋯', (tester) async {
      var reported = 0;
      await pumpBody(
        tester,
        Column(
          children: [
            ClosedRow(
              data: const ClosedRowData(
                id: 'p1',
                title: 'Portfolio Lease Tracker Template',
                kindLine: 'Resource · Chetan CompanyAdmin',
                outcome: 'Delivered 18 Nov',
                outcomeIcon: LucideIcons.fileText,
                amountPaisa: 49900,
              ),
              buttons: [SolidButton(label: 'Download', onPressed: () {})],
              menu: [SessionItemMenu('Report a Problem', () => reported++)],
            ),
            const ClosedRow(
              data: ClosedRowData(
                id: 'p2',
                title: 'Starter Call',
                kindLine: '1:1 Call · Vivek Vendor',
                outcome: 'Held 2 Nov',
                amountPaisa: 0,
              ),
            ),
          ],
        ),
      );
      expect(find.text('Portfolio Lease Tracker Template'), findsOneWidget);
      expect(find.text('₹499'), findsOneWidget);
      expect(find.text('Resource · Chetan CompanyAdmin'), findsOneWidget);
      expect(find.text('Delivered 18 Nov'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      expect(find.byKey(const ValueKey('closed-p1')), findsOneWidget);
      expect(find.byKey(const ValueKey('closed-more-p2')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('closed-more-p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report a Problem'));
      await tester.pumpAndSettle();
      expect(reported, 1);
    });

    testWidgets('a link row', (tester) async {
      var found = 0;
      await pumpBody(tester, LinkLine(label: 'Find Another Mentor', onTap: () => found++));
      expect(find.byIcon(LucideIcons.search), findsOneWidget);
      await tester.tap(find.text('Find Another Mentor'));
      expect(found, 1);
    });
  });

  group('the purchase sheet', () {
    Future<void> openSheet(WidgetTester tester, ServicePurchase p, MentoringSide side) async {
      phone(tester);
      await pumpApp(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPurchaseSheet(
                context,
                purchase: p,
                side: side,
                actions: [QuietButton(label: 'Message', onPressed: () {})],
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    }

    final sold = purchaseJson(
      'p1',
      title: '24x7 Shift Roster Review',
      buyer: Cast.hema,
      paidAt: designDay(1, 10),
      netPaisa: 127400,
      booking: bookingJson(at: designDay(9, 16)),
    );

    testWidgets('the mentor\'s: the kind, title, buyer, time, amount and what they earn, the pill', (tester) async {
      await openSheet(tester, repo.purchaseFrom(sold), MentoringSide.mentor);
      expect(find.text('1:1 CALL'), findsOneWidget);
      expect(find.text('24x7 Shift Roster Review'), findsOneWidget);
      expect(find.text('With Hema HiringManager'), findsOneWidget);
      expect(find.text('Wed 9 Dec, 4:00 PM (in 2 days)'), findsOneWidget);
      expect(find.text('45 min · Video Call'), findsOneWidget);
      expect(find.text('Paid ₹1,499 · You earn ₹1,274'), findsOneWidget);
      expect(find.text('Booked'), findsOneWidget);
      expect(find.text('Message'), findsOneWidget);
    });

    testWidgets('the mentee\'s never says what the mentor earns', (tester) async {
      final bought = repo.purchaseFrom({...sold, 'side': 'BUYER'});
      await openSheet(tester, bought, MentoringSide.mentee);
      expect(find.text('1:1 CALL'), findsOneWidget, reason: 'one kind, one name, on both sides (R5)');
      expect(find.text('With Aarav Khanna'), findsOneWidget);
      expect(find.textContaining('You earn'), findsNothing);
      expect(find.text('Paid ₹1,499'), findsOneWidget);
    });

    testWidgets('a time set and not paid shows its price; a declined request says why', (tester) async {
      final held = repo.purchaseFrom(
        purchaseJson(
          'p2',
          status: 'DECLINED',
          request: sessionRequestJson(scheduledAt: designDay(10, 19), declineReason: 'Fully booked until January.'),
        ),
      );
      await openSheet(tester, held, MentoringSide.mentor);
      expect(find.text('₹1,499'), findsOneWidget);
      expect(find.text('Declined: Fully booked until January.'), findsOneWidget);
      expect(find.text('Thu 10 Dec, 7:00 PM (in 3 days)'), findsOneWidget);
    });
  });

  group('the ⋯ pages', () {
    Map<String, Reply> pages() => {
      'GET /mentorship/mentors/saved': (_) => pageOf([
        {
          'id': Cast.hema.mentorProfileId,
          'user': castPerson(Cast.hema),
          'headline': Cast.hema.headline,
          'rating': 4.8,
          'ratingCount': 12,
          'openSlots': 2,
          'city': Cast.hema.city,
        },
      ]),
      'GET /mentorship/mine/certificates': (_) => [
        {
          'id': 'cert-1',
          'certificateId': 'ICR-MENTOR-2026-AARAVK',
          'kind': 'MENTOR',
          'title': 'Mentoring Certificate',
          'counterpartName': 'Rahul Recruiter',
          'sessionsCount': 6,
          'hours': 6,
          'issuedAt': iso(designDay(20, 10, 0, 11)),
        },
      ],
      'GET /mentorship/concerns/mine': (_) => [
        {
          'id': 'c1',
          'category': 'UNRESPONSIVE',
          'detail': 'The mentee has not replied for three weeks.',
          'status': 'REVIEWING',
          'createdAt': iso(designDay(1, 10)),
          'mentorshipId': 'pair-hema',
        },
      ],
    };

    Future<void> openFrom(WidgetTester tester, Future<void> Function(BuildContext context) open) async {
      phone(tester);
      await pumpApp(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(onPressed: () => open(context), child: const Text('Go')),
          ),
        ),
      );
      await tester.tap(find.text('Go'));
      await settle(tester);
      await settle(tester);
    }

    testWidgets('Saved Mentors, Certificates and Reports open with their titles and content', (tester) async {
      final api = FakeApi(pages());
      final rec = LinkRecorder();
      final c = MyMentoringController(repoOf(api));
      addTearDown(c.dispose);

      await openFrom(tester, (context) => openSavedMentorsPage(context, controller: c, links: rec.links));
      expect(find.text('Saved Mentors'), findsOneWidget);
      expect(find.text('Hema HiringManager'), findsOneWidget);
      expect(api.count('GET /mentorship/mentors/saved'), 1);
      await tester.tap(find.text('View Profile'));
      expect(rec.opened, ['mentor:mp-hema']);

      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await openFrom(tester, (context) => openCertificatesPage(context, controller: c, links: rec.links));
      expect(find.text('Certificates'), findsOneWidget);
      expect(find.text('Mentoring Certificate'), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await openFrom(tester, (context) => openReportsPage(context, controller: c, links: rec.links));
      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('Not Responding'), findsOneWidget);
      expect(find.text('The mentee has not replied for three weeks.'), findsOneWidget);
    });

    testWidgets('opened with no screen behind it, a page reads with its own controller', (tester) async {
      phone(tester);
      final api = FakeApi(pages());
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api.client(),
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => openCertificatesPage(context, links: LinkRecorder().links),
                  child: const Text('Go'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Go'));
      await settle(tester);
      await settle(tester);
      expect(find.text('Certificates'), findsOneWidget);
      expect(find.text('Mentoring Certificate'), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
    });
  });

  group('Add Goal', () {
    Map<String, Reply> goals(String id) => {
      'POST /mentorship/$id/goals': (_) => goalJson2('g-new', mentorshipId: id, title: 'Run a site audit on my own'),
      'GET /mentorship/$id/goals': (_) => [goalJson2('g-new', mentorshipId: id, title: 'Run a site audit on my own')],
    };

    Future<bool?> run(WidgetTester tester, FakeApi api, List<Pairing> pairings) async {
      phone(tester);
      bool? added;
      await pumpApp(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => added = await showAddGoalFlow(
                context,
                repository: repoOf(api),
                pairings: pairings,
                chooseTitle: 'Choose a Mentee',
              ),
              child: const Text('Add Goal'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Add Goal'));
      await tester.pumpAndSettle();
      return added;
    }

    Future<void> fillAndSend(WidgetTester tester) async {
      expect(find.text('Add a Goal'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('goal-title')), 'Run a site audit on my own');
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Add Goal')));
      await settle(tester);
    }

    testWidgets('with one pairing it opens the goal form at once', (tester) async {
      final api = FakeApi(goals('pair-rahul'));
      final rahul = repo.pairingFrom(pairingJson2('pair-rahul'));
      await run(tester, api, [rahul]);
      expect(find.text('Choose a Mentee'), findsNothing);
      await fillAndSend(tester);
      expect(api.bodyOf('POST /mentorship/pair-rahul/goals'), {'title': 'Run a site audit on my own'});
      expect(find.text('Add a Goal'), findsNothing);
    });

    testWidgets('with two it asks which first', (tester) async {
      final api = FakeApi(goals('pair-bina'));
      final pairs = [
        repo.pairingFrom(pairingJson2('pair-rahul')),
        repo.pairingFrom(pairingJson2('pair-bina', mentee: Cast.bina)),
      ];
      await run(tester, api, pairs);
      expect(find.text('Choose a Mentee'), findsOneWidget);
      expect(find.text('Rahul Recruiter'), findsOneWidget);
      await tester.tap(find.text('Bina BranchAdmin'));
      await tester.pumpAndSettle();
      await fillAndSend(tester);
      expect(api.bodyOf('POST /mentorship/pair-bina/goals'), {'title': 'Run a site audit on my own'});
    });

    testWidgets('with none it does nothing', (tester) async {
      final added = await run(tester, FakeApi({}), const []);
      expect(find.text('Add a Goal'), findsNothing);
      expect(added, isFalse);
    });

    testWidgets('review C4: the form names who the goal is with, and its example is in no one\'s voice', (
      tester,
    ) async {
      await run(tester, FakeApi(goals('pair-rahul')), [repo.pairingFrom(pairingJson2('pair-rahul'))]);
      expect(find.text('A goal you and Rahul agree to work towards. Either of you can update it.'), findsOneWidget);
      final title = tester.widget<TextField>(find.byKey(const ValueKey('goal-title')));
      expect(title.decoration!.hintText, 'Lead a site audit end to end');
    });
  });

  group('the kit\'s additions', () {
    testWidgets('a heading\'s grey note shows only when it has no action', (tester) async {
      await pumpBody(
        tester,
        Column(
          children: [
            const SectionTitle(title: 'Past Engagements', note: 'Newest First'),
            SectionTitle(title: 'Recommended for You', note: 'Unseen', action: 'Browse All Mentors', onAction: () {}),
          ],
        ),
      );
      expect(find.text('Newest First'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Newest First')).style, MentoringText.meta);
      expect(find.text('Unseen'), findsNothing);
      expect(find.text('Browse All Mentors'), findsOneWidget);
    });

    testWidgets('a date tile without its weekday, and one gone by in grey', (tester) async {
      await pumpBody(
        tester,
        Column(
          children: [
            WsDateTile(key: const ValueKey('full'), at: designDay(7, 18)),
            WsDateTile(key: const ValueKey('short'), at: designDay(9, 16), weekday: false),
            WsDateTile(key: const ValueKey('past'), at: designDay(3, 18), weekday: false, past: true),
          ],
        ),
      );
      expect(find.text('MON'), findsOneWidget);
      expect(find.text('WED'), findsNothing);
      expect(find.text('THU'), findsNothing);
      BoxDecoration fill(String key) =>
          tester
                  .widget<Container>(
                    find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Container)).first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(fill('short').color, WsColors.tint);
      expect(fill('past').color, WsColors.grey);
      expect(tester.widget<Text>(find.text('3')).style?.color, AppColors.onSurfaceVariant);
      expect(tester.widget<Text>(find.text('9')).style?.color, AppColors.primary);
    });

    testWidgets('tabs take a tighter pill when asked, and keep 14 dp otherwise', (tester) async {
      await pumpBody(
        tester,
        Column(
          children: [
            SegmentTabs(
              key: const ValueKey('tight'),
              labels: const ['Mentees'],
              selected: 0,
              onSelect: (_) {},
              pillPadding: 12,
            ),
            SegmentTabs(key: const ValueKey('plain'), labels: const ['Overview'], selected: 0, onSelect: (_) {}),
          ],
        ),
      );
      EdgeInsetsGeometry? padding(String key) => tester
          .widget<Container>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Container)).first)
          .padding;
      expect(padding('tight'), const EdgeInsets.symmetric(horizontal: 12));
      expect(padding('plain'), const EdgeInsets.symmetric(horizontal: 14));
    });

    testWidgets('with glyphs beside it a long title gives way on a narrow phone, never pushing them off', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(640, 1400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await pumpApp(
        tester,
        MentoringPage(
          title: mentorSideTitle,
          onBell: () {},
          actions: const [Icon(LucideIcons.calendarDays), Icon(LucideIcons.ellipsisVertical)],
          body: const SizedBox(),
        ),
      );
      expect(tester.takeException(), isNull);
      final title = tester.widget<Text>(find.text(mentorSideTitle));
      expect(title.overflow, TextOverflow.ellipsis);
      expect(find.byIcon(LucideIcons.ellipsisVertical), findsOneWidget);
      expect(tester.getTopRight(find.byIcon(LucideIcons.ellipsisVertical)).dx, lessThanOrEqualTo(320));
    });
  });

  group('bringing a row into view, and a hosted session that cannot be read', () {
    testWidgets('revealOnce scrolls a named row into view once, and never again', (tester) async {
      phone(tester, height: 1400);
      final row = GlobalKey();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpApp(
        tester,
        Scaffold(
          body: ListView(
            controller: scroll,
            children: [
              for (var i = 0; i < 30; i++) SizedBox(key: i == 7 ? row : null, height: 120, child: Text('Row $i')),
            ],
          ),
        ),
      );
      expect(scroll.offset, 0);
      revealOnce(row);
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(find.text('Row 7')).dy;
      expect(top, inInclusiveRange(0, 700 * 0.2));
      scroll.jumpTo(0);
      await tester.pump();
      revealOnce(row);
      await tester.pumpAndSettle();
      expect(scroll.offset, 0, reason: 'once');
    });

    testWidgets('openHostedGroupSession says the API\'s sentence when the session cannot be read', (tester) async {
      phone(tester);
      final api = FakeApi({
        'GET /mentorship/group-sessions/g-gone': (_) => refuse('This session was removed.', status: 404),
      });
      await pumpApp(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => openHostedGroupSession(context, 'g-gone', api: api.client()),
              child: const Text('Open Session'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Session'));
      await settle(tester);
      expect(find.text('This session was removed.'), findsOneWidget);
      expect(api.calls, ['GET /mentorship/group-sessions/g-gone']);
    });
  });
}
