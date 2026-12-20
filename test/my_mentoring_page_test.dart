import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/become_mentor/pitch/become_mentor_pitch_screen.dart' show BecomeMentorPitchScreen;
import 'package:icr_mobile/features/mentor_desk/mentor_desk_models.dart' show DeskStatus;
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_controller.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_header.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:icr_mobile/features/mentorship_my/hub/overview_tab.dart' show MentoringOverviewTab;
import 'package:icr_mobile/features/mentorship_my/hub/settings_tab.dart' show MentorSettingsTab;
import 'package:icr_mobile/features/mentorship_my/mentee_side/mentee_sessions_screen.dart';
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_asks.dart' show countMentorAsks;
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_engagements_screen.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_links.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart' show Person;
import 'package:icr_mobile/features/mentorship_my/sessions/mentoring_calendar.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart'
    show MentoringCard, MentoringColors, PersonAvatar, PillTone, QuietButton, SegmentTabs, SolidButton;
import 'package:provider/provider.dart';

import 'helpers/f4_held_api.dart';
import 'helpers/mentee_side_world.dart';
import 'helpers/mentor_settings_world.dart' show SettingsWorld;
import 'helpers/mentor_side_world.dart';
import 'helpers/my_mentoring_hub.dart';
import 'live/live.dart' show MemoryTokens;
import 'mentoring_fakes.dart' show concernJson, summaryJson;

/// My Mentoring, the one mentoring page (owner, 10 Dec 2026; `docs/mentoring/MENTORING_SIDES.md` §10): the tab row in
/// the website's order with each side's tabs only while the member holds that side, Cohorts and Reports only when there
/// is something in them, a tab a link names always, and no tab ever taken away while the page is open; the counts on
/// the two side tabs; moving between tabs, each side coming back on the sub-tab it was left on; the header card's words
/// and buttons; the Calendar's Open Booking for both sides; a mentor's tab for a member with no mentor profile; and
/// reads made once. Aarav Khanna's world (`helpers/mentor_side_world.dart`) and Pooja Professional's
/// (`helpers/mentee_side_world.dart`) answer the reads, on the design's clock. Only ICR's local test personas.
void main() {
  useDesignClock();

  /// Aarav mentoring his four and mentored by nobody, asking nobody, buying nothing.
  Map<String, Reply> onlyMentors(MentorWorld world) => {
    'GET /mentorship/summary': (_) =>
        summaryJson(asMentor: 4, asMentee: 0, outgoing: 0, isMentor: true, mentorStatus: 'APPROVED'),
    'GET /mentor-services/purchases/mine': (o) => o.queryParameters['side'] == 'BUYER'
        ? pageOf(const [], limit: 1, total: 0)
        : world.routes['GET /mentor-services/purchases/mine']!(o),
    'GET /mentor-plans/subscriptions/mine': (_) => const <Object>[],
    'GET /mentorship/programmes/mine': (_) => const <Object>[],
    'GET /mentorship/group-sessions/mine/upcoming': (_) => const <Object>[],
  };

  /// A member with no mentor profile, as the dashboard answers for them.
  final noProfile = <String, Reply>{
    'GET /mentorship/mentors/me/dashboard': (_) => {'hasProfile': false},
  };

  /// A cohort Aarav runs.
  const cohort = {
    'id': 'prog-circle',
    'slug': 'soft-services-circle',
    'name': 'Soft Services Leaders Circle',
    'status': 'OPEN',
    'enrolmentCount': 4,
    'mentorshipCount': 2,
  };

  /// My Mentoring on [place], signed in as [user], over [api].
  Future<LinkRecorder> pumpPage(
    WidgetTester tester,
    FakeApi api, {
    required SessionUser user,
    HubPlace place = const HubPlace(),
    double height = 2400,
    bool settled = true,
    DateTime Function()? now,
    MentorshipLinks? links,
  }) async {
    designPhone(tester, height: height);
    final client = api.client();
    final rec = LinkRecorder();
    // A page pumped before in the same test goes first: its state would otherwise be kept.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: client,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: MyMentoringPage(
            place: place,
            repository: MentorDeskRepository(api: client),
            links: links ?? rec.links,
            now: now ?? () => designNow,
            user: user,
          ),
        ),
      ),
    );
    if (settled) {
      await settle(tester);
      await settle(tester);
    }
    return rec;
  }

  Finder inKey(String key, Finder what) => find.descendant(of: find.byKey(ValueKey(key)), matching: what);
  Finder textIn(String key, String text) => inKey(key, find.text(text));

  /// Every word the header card draws, in order, the photo's initials left out: the name, the chips, then the buttons.
  /// Nothing else is written under the name (owner, 15 Dec 2026).
  List<String?> headerWords(WidgetTester tester) {
    final header = find.byKey(const ValueKey('hub-header'));
    final photo = find.descendant(of: header, matching: find.byType(PersonAvatar));
    final inPhoto = {for (final e in find.descendant(of: photo, matching: find.byType(Text)).evaluate()) e.widget};
    return [
      for (final t in tester.widgetList<Text>(find.descendant(of: header, matching: find.byType(Text))))
        if (!inPhoto.contains(t)) t.data,
    ];
  }

  /// The open side's sub-tab (its pills), and one of them by its words.
  int selectedSub(WidgetTester tester) => tester.widget<SegmentTabs>(find.byType(SegmentTabs)).selected;
  Future<void> chooseSub(WidgetTester tester, String label) async {
    final pill = find.descendant(of: find.byType(SegmentTabs), matching: find.textContaining(label));
    // The pills run wider than a phone: the member swipes along them first.
    await tester.ensureVisible(pill);
    await tester.pumpAndSettle();
    await tester.tap(pill);
    await settle(tester);
    await settle(tester);
  }

  /// The ring on a row: its card's tint (the key is on the card, or on a row around it).
  Color? tintOf(WidgetTester tester, String key) => tester
      .widget<MentoringCard>(
        find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(MentoringCard), matchRoot: true).first,
      )
      .tint;

  const everyTab = [
    HubTab.active,
    HubTab.work,
    HubTab.purchases,
    HubTab.services,
    HubTab.calendar,
    HubTab.saved,
    HubTab.sales,
    HubTab.settings,
  ];
  const mentorTabs = [HubTab.active, HubTab.work, HubTab.services, HubTab.calendar, HubTab.sales, HubTab.settings];

  group('the tab row', () {
    testWidgets('a mentor mentored by nobody who bought nothing has the mentor\'s tabs, in the website\'s order', (
      tester,
    ) async {
      final world = MentorWorld();
      await pumpPage(tester, FakeApi({...world.routes, ...onlyMentors(world)}), user: aaravSession(world));
      expect(hubTabsOf(tester), mentorTabs);
      expect(openHubTabOf(tester), HubTab.active);
    });

    testWidgets('Cohorts while the member runs a cohort and Reports once they raised a concern, each in its place', (
      tester,
    ) async {
      final world = MentorWorld()
        ..organising = [cohort]
        ..concerns = [concernJson()];
      await pumpPage(tester, FakeApi(world.routes), user: aaravSession(world));
      expect(hubTabsOf(tester), [
        HubTab.active,
        HubTab.work,
        HubTab.purchases,
        HubTab.services,
        HubTab.cohorts,
        HubTab.calendar,
        HubTab.saved,
        HubTab.sales,
        HubTab.settings,
        HubTab.reports,
      ]);
    });

    testWidgets('Reports for a mentee who raised a concern, last in the row (the website\'s visibleTabs)', (
      tester,
    ) async {
      final w = MenteeSideWorld()..concerns = [concernJson()];
      await pumpPage(tester, w.api(extra: noProfile), user: poojaSession);
      expect(hubTabsOf(tester), [HubTab.active, HubTab.purchases, HubTab.calendar, HubTab.saved, HubTab.reports]);
    });

    testWidgets('a mentor keeps the mentee\'s tabs while it is not known that they bought nothing', (tester) async {
      final world = MentorWorld();
      await pumpPage(
        tester,
        FakeApi({
          ...world.routes,
          ...onlyMentors(world),
          'GET /mentor-plans/subscriptions/mine': (_) => (500, '{"message":"Down"}'),
        }),
        user: aaravSession(world),
      );
      expect(hubTabsOf(tester), everyTab);
    });

    testWidgets('a mentor keeps the mentee\'s tabs when the summary cannot be read (SH-5)', (tester) async {
      final world = MentorWorld();
      await pumpPage(
        tester,
        FakeApi({
          ...world.routes,
          ...onlyMentors(world),
          'GET /mentorship/summary': (_) => (500, '{"message":"Down"}'),
        }),
        user: aaravSession(world),
      );
      expect(hubTabsOf(tester), everyTab, reason: 'a read that failed leaves a side shown, never hidden');
    });

    test('a summary read again while the first is on its way still starts the mentee\'s reads, once (SH-5)', () async {
      final world = MentorWorld();
      // The second read of the summary (the refresh's) answers only when the test lets it.
      var summaries = 0;
      final api = HeldApi(
        world.routes,
        (o) => '${o.method} ${o.path}' == 'GET /mentorship/summary' && ++summaries == 2,
      );
      final c = MyMentoringHubController(
        MentorDeskRepository(api: api.client()),
        now: () => designNow,
        viewerId: Cast.aarav.id,
        sessionMentor: true,
        sessionMentorsSomeone: true,
      );
      final started = c.start();
      // A refresh reads the summary again while the start's read is on its way: the start's answer is dropped.
      final again = c.my.summary.load();
      await started.timeout(const Duration(seconds: 5));
      expect(c.my.summary.data, isNull, reason: 'the start finished before the refresh answered');
      api.release();
      await again;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(c.mentee, isTrue, reason: 'Bhavna mentors him');
      expect(api.count('GET /mentorship/mine'), 1, reason: 'the mentee\'s reads started, once');
      c.dispose();
    });

    testWidgets('a member the summary is the first to call a mentor gets the mentor\'s tabs', (tester) async {
      final world = MentorWorld();
      // A session from before the member's profile was listed: it says nothing of mentoring.
      final stale = SessionUser(
        id: Cast.aarav.id,
        email: 'aarav@example.test',
        firstName: Cast.aarav.firstName,
        lastName: Cast.aarav.lastName,
        role: 'PROFESSIONAL',
      );
      await pumpPage(tester, FakeApi(world.routes), user: stale);
      expect(hubTabsOf(tester), everyTab);
    });

    testWidgets('a tab a link names is in the row for anyone, and stays there once they move on', (tester) async {
      final w = MenteeSideWorld();
      await pumpPage(
        tester,
        w.api(extra: noProfile),
        user: poojaSession,
        place: const HubPlace(tab: HubTab.sales),
      );
      expect(hubTabsOf(tester), [HubTab.active, HubTab.purchases, HubTab.calendar, HubTab.saved, HubTab.sales]);
      expect(openHubTabOf(tester), HubTab.sales);
      await openHubTab(tester, HubTab.calendar);
      expect(openHubTabOf(tester), HubTab.calendar);
      expect(hubTabsOf(tester), [HubTab.active, HubTab.purchases, HubTab.calendar, HubTab.saved, HubTab.sales]);
    });
  });

  group('a tab never comes and goes', () {
    /// Aarav's row frame by frame (a millisecond apart, so the fake API's answers come in) while the summary and the
    /// dashboard answer and the four reads of what he bought wait; then frame by frame once they answer. [held] is the
    /// row on each frame the mentor's chip was drawn on (the summary and the dashboard had answered); [first] the row
    /// before any read answered; [after] every frame once the bought reads were let through, the last one settled.
    Future<({List<HubTab> first, List<List<HubTab>> held, List<List<HubTab>> after})> rowsWhileBoughtWaits(
      WidgetTester tester,
      Map<String, Reply> routes,
    ) async {
      final world = MentorWorld();
      final api = HeldApi(routes, isBoughtRead);
      await pumpPage(tester, api, user: aaravSession(world), settled: false);
      final first = hubTabsOf(tester);
      final held = <List<HubTab>>[];
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await tester.pump(const Duration(milliseconds: 1));
        if (find.byKey(const ValueKey('hub-mentor-chip')).evaluate().isNotEmpty) held.add(hubTabsOf(tester));
      }
      api.release();
      final after = <List<HubTab>>[];
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await tester.pump(const Duration(milliseconds: 1));
        after.add(hubTabsOf(tester));
      }
      await settle(tester);
      await settle(tester);
      after.add(hubTabsOf(tester));
      return (first: first, held: held, after: after);
    }

    testWidgets('the row waits until the member\'s sides are known, so no tab is drawn and then taken away', (
      tester,
    ) async {
      final world = MentorWorld();
      final rows = await rowsWhileBoughtWaits(tester, {...world.routes, ...onlyMentors(world)});
      expect(rows.first, isEmpty, reason: 'nothing is drawn before any read answers');
      expect(rows.held, isNotEmpty, reason: 'the summary and the dashboard answered while the bought reads waited');
      for (final (i, row) in rows.held.indexed) {
        expect(row, isEmpty, reason: 'held frame $i: what he bought is not known yet');
      }
      for (final (i, row) in rows.after.indexed) {
        expect(row, anyOf(isEmpty, mentorTabs), reason: 'frame $i after: nothing, or his whole row');
      }
      expect(rows.after.last, mentorTabs, reason: 'he bought nothing: the mentor\'s tabs');
    });

    testWidgets('a mentor who bought something gets the whole row at once, Mentoring Sessions never added later', (
      tester,
    ) async {
      final world = MentorWorld();
      // The call he bought from Bhavna, his own mentor: the purchases read of the buyer's side answers it.
      final bought = boughtJson(
        'p-aarav-bought',
        title: 'Lease Abstract Review',
        mentor: Cast.bhavna,
        createdAt: designDay(2, 10),
        paidAt: designDay(2, 10),
        booking: bookingJson(id: 'b-aarav-bought', at: designDay(8, 17)),
      );
      final rows = await rowsWhileBoughtWaits(tester, {
        ...world.routes,
        ...onlyMentors(world),
        'GET /mentor-services/purchases/mine': (o) => o.queryParameters['side'] == 'BUYER'
            ? pageOf([bought], limit: 1, total: 1)
            : world.routes['GET /mentor-services/purchases/mine']!(o),
      });
      expect(rows.first, isEmpty);
      expect(rows.held, isNotEmpty, reason: 'the summary and the dashboard answered while the bought reads waited');
      for (final (i, row) in rows.held.indexed) {
        expect(row, isEmpty, reason: 'held frame $i: never the mentor\'s row alone');
      }
      for (final (i, row) in rows.after.indexed) {
        expect(row, anyOf(isEmpty, everyTab), reason: 'frame $i after: from nothing straight to every tab');
      }
      expect(rows.after.last, everyTab);
    });

    test('a tab drawn once stays when the member\'s sides change while the page is open', () async {
      final world = MentorWorld();
      var mentored = true;
      final api = FakeApi({
        ...world.routes,
        ...onlyMentors(world),
        'GET /mentorship/summary': (_) =>
            summaryJson(asMentor: 4, asMentee: mentored ? 1 : 0, outgoing: 0, isMentor: true, mentorStatus: 'APPROVED'),
      });
      final c = MyMentoringHubController(
        MentorDeskRepository(api: api.client()),
        now: () => designNow,
        viewerId: Cast.aarav.id,
        sessionMentor: true,
        sessionMentorsSomeone: true,
      );
      expect(c.tabs, isEmpty, reason: 'nothing before the sides are known');
      await c.start();
      expect(c.tabs, everyTab);

      // Bhavna's mentoring of Aarav ends, and he bought nothing: he is no longer a mentee.
      mentored = false;
      await c.my.summary.load();
      await c.bought.load();
      expect(c.mentee, isFalse);
      expect(c.tabs, everyTab, reason: 'Mentoring Sessions and Saved Mentors stay while the page is open');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      c.dispose();
    });
  });

  group('the counts on the two side tabs', () {
    testWidgets('Mentor Engagements counts what waits on the mentor wherever the page opens, as the menu does', (
      tester,
    ) async {
      final world = MentorWorld();
      final asks = await tester.runAsync(
        () => countMentorAsks(FakeApi(world.routes).client(), viewerId: Cast.aarav.id, now: designNow),
      );
      expect(asks, 3, reason: 'Pooja\'s request, Hema\'s move and Bina\'s session request');
      for (final tab in [HubTab.purchases, HubTab.calendar, HubTab.services, HubTab.active, HubTab.work]) {
        await pumpPage(
          tester,
          FakeApi(world.routes),
          user: aaravSession(world),
          place: HubPlace(tab: tab),
        );
        expect(textIn('hub-badge-work', '3'), findsOneWidget, reason: 'opened on ${tab.label}');
      }
    });

    testWidgets('so does it for a member the summary is the first to call a mentor', (tester) async {
      final world = MentorWorld();
      final stale = SessionUser(
        id: Cast.aarav.id,
        email: 'aarav@example.test',
        firstName: Cast.aarav.firstName,
        lastName: Cast.aarav.lastName,
        role: 'PROFESSIONAL',
      );
      await pumpPage(
        tester,
        FakeApi(world.routes),
        user: stale,
        place: const HubPlace(tab: HubTab.calendar),
      );
      expect(textIn('hub-badge-work', '3'), findsOneWidget);
    });

    testWidgets('Mentoring Sessions counts the requests awaiting a reply before its tab is opened', (tester) async {
      await pumpPage(tester, MenteeSideWorld().api(), user: poojaSession);
      expect(openHubTabOf(tester), HubTab.active);
      // Aarav's request to be mentored, the 1:1 Hema has not answered and the time Bhavna set, which waits on Pooja:
      // the website's `pendingOutgoing`.
      expect(textIn('hub-badge-purchases', '3'), findsOneWidget);
      expect(find.byKey(const ValueKey('hub-badge-work')), findsNothing);
    });
  });

  group('moving between tabs', () {
    testWidgets('a side comes back on the sub-tab the member left it on', (tester) async {
      final world = MentorWorld();
      await pumpPage(
        tester,
        FakeApi(world.routes),
        user: aaravSession(world),
        place: const HubPlace(tab: HubTab.work),
      );
      expect(selectedSub(tester), MentorTab.requests.index, reason: 'Requests, while anything waits');
      await chooseSub(tester, MentorTab.past.label);
      expect(selectedSub(tester), MentorTab.past.index);

      await openHubTab(tester, HubTab.calendar);
      expect(find.byType(MentoringCalendarScreen), findsOneWidget);
      expect(find.byType(MentorEngagementsScreen), findsNothing, reason: 'the body below is the open tab\'s');
      await openHubTab(tester, HubTab.work);
      expect(selectedSub(tester), MentorTab.past.index);

      await openHubTab(tester, HubTab.purchases);
      expect(selectedSub(tester), MenteeTab.mentors.index);
      await chooseSub(tester, MenteeTab.goals.label);
      await openHubTab(tester, HubTab.saved);
      expect(find.byType(MenteeSessionsScreen), findsNothing);
      await openHubTab(tester, HubTab.purchases);
      expect(selectedSub(tester), MenteeTab.goals.index);
    });

    testWidgets('a side a link opened on a record comes back on the sub-tab that listed it, the ring gone', (
      tester,
    ) async {
      final world = MentorWorld();
      await pumpPage(
        tester,
        FakeApi(world.routes),
        user: aaravSession(world),
        place: const HubPlace(tab: HubTab.work, focusId: 'g-energy'),
      );
      expect(selectedSub(tester), MentorTab.upcoming.index);
      await openHubTab(tester, HubTab.calendar);
      await openHubTab(tester, HubTab.work);
      expect(selectedSub(tester), MentorTab.upcoming.index);
      expect(tester.widget<MentorEngagementsScreen>(find.byType(MentorEngagementsScreen)).focusId, isNull);

      // A closed sale is read first, then placed on Past.
      await pumpPage(
        tester,
        FakeApi(world.routes),
        user: aaravSession(world),
        place: const HubPlace(tab: HubTab.work, focusId: 'p-scorecard'),
        height: 3600,
      );
      await settle(tester);
      expect(selectedSub(tester), MentorTab.past.index);
      await openHubTab(tester, HubTab.calendar);
      await openHubTab(tester, HubTab.work);
      expect(selectedSub(tester), MentorTab.past.index);

      // The mentee's side: Bhavna's time, on Requests.
      await pumpPage(
        tester,
        MenteeSideWorld().api(),
        user: poojaSession,
        place: const HubPlace(tab: HubTab.purchases, purchaseId: 'p-contract'),
      );
      expect(selectedSub(tester), MenteeTab.requests.index);
      expect(tintOf(tester, 'sreq-p-contract'), MentoringColors.focus);
      await openHubTab(tester, HubTab.saved);
      await openHubTab(tester, HubTab.purchases);
      expect(selectedSub(tester), MenteeTab.requests.index);
      expect(tester.widget<MenteeSessionsScreen>(find.byType(MenteeSessionsScreen)).focusPurchaseId, isNull);
      expect(tintOf(tester, 'sreq-p-contract'), isNull);
    });
  });

  // Only the chips are words of the card's own: the headline, goal, focus and listing lines the website draws under the
  // name are left out (owner, 15 Dec 2026), so nothing feeds them any more.
  group('the header card\'s words (the website\'s MentoringHeader)', () {
    const listed = HubHeaderMentor(status: DeskStatus.approved, isListed: true);

    test('a listed mentor: Open to New Mentees', () {
      final f = hubHeaderFacts(mentor: listed, mentee: false);
      expect(f.reading, HubReading.mentor);
      expect((f.mentorChip, f.mentorChipTone, f.menteeChip), ('Open to New Mentees', PillTone.mint, null));
    });

    test('a listed mentor hidden from the directory, and a profile not listed yet, say so', () {
      final hidden = hubHeaderFacts(
        mentor: const HubHeaderMentor(status: DeskStatus.approved, isListed: false),
        mentee: false,
      );
      expect((hidden.mentorChip, hidden.mentorChipTone), ('Not Taking New Mentees', PillTone.grey));
      for (final (status, chip, tone) in [
        (DeskStatus.pending, 'Being Checked', PillTone.blue),
        (DeskStatus.draft, 'Draft', PillTone.grey),
        (DeskStatus.paused, 'Paused', PillTone.grey),
        (DeskStatus.rejected, 'Turned Down', PillTone.grey),
      ]) {
        final f = hubHeaderFacts(mentor: HubHeaderMentor(status: status, isListed: false), mentee: false);
        expect((f.mentorChip, f.mentorChipTone), (chip, tone), reason: status.name);
      }
    });

    test('a mentee: their mentors, and no chip before they have one', () {
      final f = hubHeaderFacts(mentee: true, mentorCount: 2);
      expect(f.reading, HubReading.mentee);
      expect((f.mentorChip, f.menteeChip), (null, 'Mentee · 2 Mentors'));
      expect(hubHeaderFacts(mentee: true, mentorCount: 1).menteeChip, 'Mentee · 1 Mentor');
      expect(hubHeaderFacts(mentee: true).menteeChip, isNull);
    });

    test('both sides: a chip for each', () {
      final both = hubHeaderFacts(mentor: listed, mentee: true, mentorCount: 1);
      expect(both.reading, HubReading.both);
      expect((both.mentorChip, both.menteeChip), ('Open to New Mentees', 'Mentee · 1 Mentor'));
      expect(hubHeaderFacts(mentor: listed, mentee: true).menteeChip, isNull, reason: 'no mentor yet');
    });
  });

  group('the header card', () {
    testWidgets("a mentor mentored by nobody never sees Find a Mentor while what they bought is being read (SH-5)", (
      tester,
    ) async {
      final world = MentorWorld();
      final api = HeldApi({...world.routes, ...onlyMentors(world)}, isBoughtRead);
      await pumpPage(tester, api, user: aaravSession(world), settled: false);
      List<String> buttons() => [
        for (final k in ['hub-find-mentor', 'hub-manage-availability', 'hub-edit-mentor-profile', 'hub-edit-goals'])
          if (find.byKey(ValueKey(k)).evaluate().isNotEmpty) k,
      ];
      // Frame by frame while the summary and the dashboard answer and the four bought reads wait (a frame a millisecond
      // apart, so the fake API's answers come in).
      final withChip = <List<String>>[];
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await tester.pump(const Duration(milliseconds: 1));
        if (find.byKey(const ValueKey('hub-mentor-chip')).evaluate().isNotEmpty) withChip.add(buttons());
      }
      expect(withChip, isNotEmpty, reason: 'the mentor chip is drawn before the bought reads answer');
      expect(
        withChip.where((b) => b.contains('hub-find-mentor')),
        isEmpty,
        reason: 'the website reads him as a mentor',
      );
      api.release();
      await settle(tester);
      await settle(tester);
      expect(buttons(), ['hub-manage-availability', 'hub-edit-mentor-profile']);
    });

    testWidgets('a listed mentor who is mentored: both chips and nothing else under the name, Find a Mentor and Edit '
        'Mentor Profile', (tester) async {
      final world = MentorWorld();
      final rec = await pumpPage(tester, FakeApi(world.routes), user: aaravSession(world));
      expect(textIn('hub-mentor-chip', 'Open to New Mentees'), findsOneWidget);
      expect(textIn('hub-mentee-chip', 'Mentee · 1 Mentor'), findsOneWidget);
      expect(headerWords(tester), [
        'Aarav Khanna',
        'Open to New Mentees',
        'Mentee · 1 Mentor',
        'Find a Mentor',
        'Edit Mentor Profile',
      ], reason: 'no headline and no listing line (owner, 15 Dec 2026)');
      expect(textIn('hub-header', Cast.aarav.headline), findsNothing);
      expect(find.byKey(const ValueKey('hub-manage-availability')), findsNothing);
      expect(find.byKey(const ValueKey('hub-edit-goals')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('hub-find-mentor')));
      await settle(tester);
      expect(rec.opened, ['directory']);
      await tester.tap(find.byKey(const ValueKey('hub-edit-mentor-profile')));
      await settle(tester);
      expect(rec.sites, ['/mentorship/become-a-mentor']);
    });

    testWidgets('a mentor mentored by nobody: Manage Availability opens Settings on Availability', (tester) async {
      final world = MentorWorld();
      await pumpPage(tester, FakeApi({...world.routes, ...onlyMentors(world)}), user: aaravSession(world));
      expect(textIn('hub-mentor-chip', 'Open to New Mentees'), findsOneWidget);
      expect(find.byKey(const ValueKey('hub-mentee-chip')), findsNothing);
      expect(find.byKey(const ValueKey('hub-find-mentor')), findsNothing);
      expect(find.byKey(const ValueKey('hub-edit-mentor-profile')), findsOneWidget);
      expect(headerWords(tester), [
        'Aarav Khanna',
        'Open to New Mentees',
        'Manage Availability',
        'Edit Mentor Profile',
      ], reason: 'no headline and no listing line (owner, 15 Dec 2026)');
      await tester.tap(find.byKey(const ValueKey('hub-manage-availability')));
      await settle(tester);
      expect(openHubTabOf(tester), HubTab.settings);
    });

    testWidgets('a mentee: their chip and nothing else under the name; Edit Goals opens Mentoring Sessions on Goals, '
        'and is not drawn there', (tester) async {
      final rec = await pumpPage(tester, MenteeSideWorld().api(), user: poojaSession);
      expect(find.byKey(const ValueKey('hub-mentor-chip')), findsNothing);
      expect(textIn('hub-mentee-chip', 'Mentee · 2 Mentors'), findsOneWidget);
      expect(headerWords(tester), [
        'Pooja Professional',
        'Mentee · 2 Mentors',
        'Edit Goals',
        'Find a Mentor',
      ], reason: 'no goal line and no focus line (owner, 15 Dec 2026)');
      expect(find.byKey(const ValueKey('hub-edit-mentor-profile')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('hub-edit-goals')));
      await settle(tester);
      await settle(tester);
      expect(openHubTabOf(tester), HubTab.purchases);
      expect(selectedSub(tester), MenteeTab.goals.index);
      expect(find.byKey(const ValueKey('hub-edit-goals')), findsNothing, reason: 'the member is on Goals');
      expect(headerWords(tester), ['Pooja Professional', 'Mentee · 2 Mentors', 'Find a Mentor']);

      await chooseSub(tester, MenteeTab.mentors.label);
      expect(find.byKey(const ValueKey('hub-edit-goals')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hub-find-mentor')));
      await settle(tester);
      expect(rec.opened, ['directory']);
    });

    testWidgets('the header asks for no goals: opened on Mentoring Sessions, the page reads them only once Goals is '
        'opened', (tester) async {
      final api = MenteeSideWorld().api();
      await pumpPage(
        tester,
        api,
        user: poojaSession,
        place: const HubPlace(tab: HubTab.purchases),
      );
      expect(selectedSub(tester), MenteeTab.mentors.index);
      expect(headerWords(tester), ['Pooja Professional', 'Mentee · 2 Mentors', 'Edit Goals', 'Find a Mentor']);
      expect(
        api.count('GET /mentorship/mentees/me'),
        0,
        reason: 'nothing under the name needs the goals any more (owner, 15 Dec 2026)',
      );

      await chooseSub(tester, MenteeTab.goals.label);
      expect(api.count('GET /mentorship/mentees/me'), greaterThan(0), reason: 'the Goals tab reads them');
      expect(textIn('intent-card', 'Mid Career'), findsOneWidget);
    });
  });

  // Where the buttons go (owner, 15 Dec 2026: "its below the Buttons should come and the space should be well
  // utilised"): right under the name and the chips, in the column beside the photo, filling it; under the photo row
  // only when one button alone is wider than that column. Each case is set up from the buttons' own widths, measured
  // as drawn, so it holds whatever the type measures. This file draws in flutter_test's font, where a mentee's two
  // buttons are wider than in the app's and go one under the other at 360 dp; what the owner's phone shows, in the
  // app's fonts, is checked in test/my_mentoring_header_look_test.dart.
  group('the header card\'s buttons', () {
    /// The header card alone on a phone [width] dp wide at a text [scale]: a mentee with two mentors unless [facts]
    /// says otherwise; [goals] false is the Goals tab, where Edit Goals is not drawn.
    Future<void> pumpCard(
      WidgetTester tester, {
      required double width,
      double scale = 1,
      HubHeaderFacts? facts,
      bool goals = true,
    }) async {
      tester.view.physicalSize = Size(width * 2, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            backgroundColor: Colors.white,
            body: HubHeaderCard(
              person: const Person(id: 'u-pooja', firstName: 'Pooja', lastName: 'Professional'),
              facts: facts ?? hubHeaderFacts(mentee: true, mentorCount: 2),
              onFindMentor: () {},
              onEditMentorProfile: () {},
              onManageAvailability: () {},
              onEditGoals: goals ? () {} : null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// How wide [button] is on its own at a text [scale], as drawn: its words, its icon and its padding.
    Future<double> ownWidth(WidgetTester tester, Widget button, {double scale = 1}) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(body: Center(child: button)),
        ),
      );
      return tester.getSize(find.byWidget(button)).width;
    }

    /// A mentee's two buttons on their own: Edit Goals (outlined) and Find a Mentor (solid).
    Future<(double, double)> menteeButtons(WidgetTester tester, {double scale = 1}) async => (
      await ownWidth(
        tester,
        QuietButton(label: 'Edit Goals', icon: Icons.edit, onPressed: () {}),
        scale: scale,
      ),
      await ownWidth(
        tester,
        SolidButton(label: 'Find a Mentor', icon: Icons.search, onPressed: () {}),
        scale: scale,
      ),
    );

    Rect rectOf(WidgetTester tester, String key) => tester.getRect(find.byKey(ValueKey(key)));
    Rect nameOf(WidgetTester tester) => tester.getRect(
      find.descendant(of: find.byKey(const ValueKey('hub-header')), matching: find.text('Pooja Professional')),
    );
    Rect photoOf(WidgetTester tester) => tester.getRect(find.byType(PersonAvatar));

    testWidgets('a mentee with no mentor yet (the owner\'s phone, 360 dp): the photo level with the name, and the '
        'buttons right under the name, beside the photo', (tester) async {
      await pumpCard(tester, width: 360, facts: hubHeaderFacts(mentee: true));
      expect(tester.takeException(), isNull);
      expect(headerWords(tester), ['Pooja Professional', 'Edit Goals', 'Find a Mentor']);
      final (name, photo) = (nameOf(tester), photoOf(tester));
      final (goals, findMentor) = (rectOf(tester, 'hub-edit-goals'), rectOf(tester, 'hub-find-mentor'));
      expect((photo.left, photo.top, photo.width), (16.0, 14.0, 56.0));
      expect(name.top, photo.top, reason: 'the photo is top-aligned with the name');
      expect(name.left, photo.right + 12);
      expect(goals.top, closeTo(name.bottom + 10, 0.5), reason: 'right under the name');
      expect(goals.left, name.left, reason: 'in the column beside the photo');
      expect(findMentor.right, closeTo(360 - 16, 0.5), reason: 'filling the column');
      expect(findMentor.top, greaterThanOrEqualTo(goals.top));
    });

    testWidgets('side by side in equal halves while each one\'s words fit half the column', (tester) async {
      final (goalsOwn, findOwn) = await menteeButtons(tester);
      final column = 2 * (goalsOwn > findOwn ? goalsOwn : findOwn) + 8 + 40;
      await pumpCard(tester, width: column + 100);
      final (name, chip) = (nameOf(tester), rectOf(tester, 'hub-mentee-chip'));
      final (goals, findMentor) = (rectOf(tester, 'hub-edit-goals'), rectOf(tester, 'hub-find-mentor'));
      expect(chip.top, closeTo(name.bottom + 4, 0.5), reason: 'the chip under the name');
      expect(goals.top, closeTo(chip.bottom + 10, 0.5), reason: 'the buttons right under the chips');
      expect(findMentor.top, goals.top);
      expect(goals.left, name.left);
      expect(goals.width, closeTo((column - 8) / 2, 0.5));
      expect(findMentor.width, closeTo((column - 8) / 2, 0.5));
      expect(findMentor.right, closeTo(column + 100 - 16, 0.5));
    });

    testWidgets('side by side, each as wide as its words and the rest shared, when equal halves do not hold the wider '
        'one but the two together fit', (tester) async {
      final (goalsOwn, findOwn) = await menteeButtons(tester);
      final column = goalsOwn + findOwn + 8 + 12;
      expect(findOwn, greaterThan((column - 8) / 2 + 3), reason: 'Find a Mentor is wider than half the column');
      await pumpCard(tester, width: column + 100);
      expect(tester.takeException(), isNull);
      final name = nameOf(tester);
      final (goals, findMentor) = (rectOf(tester, 'hub-edit-goals'), rectOf(tester, 'hub-find-mentor'));
      expect(findMentor.top, goals.top, reason: 'side by side');
      expect(goals.left, name.left);
      expect(goals.width, greaterThanOrEqualTo(goalsOwn));
      expect(findMentor.width, greaterThanOrEqualTo(findOwn));
      expect(findMentor.width - goals.width, closeTo(findOwn - goalsOwn, 3), reason: 'each sized to its words');
      expect(goals.width + 8 + findMentor.width, closeTo(column, 0.5), reason: 'filling the column');
    });

    testWidgets('one under the other, each as wide as the column, when the two do not fit side by side', (
      tester,
    ) async {
      final (goalsOwn, findOwn) = await menteeButtons(tester);
      final column = findOwn + 20;
      expect(goalsOwn + findOwn + 8, greaterThan(column + 4), reason: 'the two together are wider than the column');
      await pumpCard(tester, width: column + 100);
      expect(tester.takeException(), isNull);
      final (name, chip) = (nameOf(tester), rectOf(tester, 'hub-mentee-chip'));
      final (goals, findMentor) = (rectOf(tester, 'hub-edit-goals'), rectOf(tester, 'hub-find-mentor'));
      expect(goals.top, closeTo(chip.bottom + 10, 0.5));
      expect(findMentor.top, closeTo(goals.bottom + 8, 0.5));
      for (final button in [goals, findMentor]) {
        expect(button.left, name.left, reason: 'still beside the photo');
        expect(button.width, closeTo(column, 0.5));
      }
    });

    testWidgets('under the photo row, across the card, one under the other, only when one button alone is wider than '
        'the column', (tester) async {
      final (_, findOwn) = await menteeButtons(tester);
      final column = findOwn - 20;
      await pumpCard(tester, width: column + 100);
      expect(tester.takeException(), isNull);
      final (photo, chip) = (photoOf(tester), rectOf(tester, 'hub-mentee-chip'));
      final (goals, findMentor) = (rectOf(tester, 'hub-edit-goals'), rectOf(tester, 'hub-find-mentor'));
      final rowFoot = photo.bottom > chip.bottom ? photo.bottom : chip.bottom;
      expect(goals.top, closeTo(rowFoot + 12, 0.5), reason: 'under the photo row');
      expect(findMentor.top, closeTo(goals.bottom + 8, 0.5));
      for (final button in [goals, findMentor]) {
        expect(button.left, 16);
        expect(button.width, closeTo(column + 68, 0.5), reason: 'across the card');
      }
    });

    testWidgets('Find a Mentor alone, on the Goals tab, goes across the column', (tester) async {
      final (_, findOwn) = await menteeButtons(tester);
      final column = findOwn + 60;
      await pumpCard(tester, width: column + 100, goals: false);
      expect(find.byKey(const ValueKey('hub-edit-goals')), findsNothing);
      final (name, chip, findMentor) = (
        nameOf(tester),
        rectOf(tester, 'hub-mentee-chip'),
        rectOf(tester, 'hub-find-mentor'),
      );
      expect(findMentor.top, closeTo(chip.bottom + 10, 0.5));
      expect(findMentor.left, name.left);
      expect(findMentor.width, closeTo(column, 0.5));
    });

    testWidgets('a larger text size: side by side at 1x, one under the other in the column at 2x on the same phone', (
      tester,
    ) async {
      final (goals1, find1) = await menteeButtons(tester);
      final column = 2 * (goals1 > find1 ? goals1 : find1) + 8 + 20;
      final (goals2, find2) = await menteeButtons(tester, scale: 2);
      expect(goals2 + find2 + 8, greaterThan(column + 4), reason: 'at 2x the two together are wider than the column');
      expect(find2, lessThan(column - 4), reason: 'and each still fits it');

      await pumpCard(tester, width: column + 100);
      expect(rectOf(tester, 'hub-find-mentor').top, rectOf(tester, 'hub-edit-goals').top);

      await pumpCard(tester, width: column + 100, scale: 2);
      expect(tester.takeException(), isNull);
      final (goals, findMentor) = (rectOf(tester, 'hub-edit-goals'), rectOf(tester, 'hub-find-mentor'));
      expect(findMentor.top, closeTo(goals.bottom + 8, 0.5));
      expect(goals.left, nameOf(tester).left);
      expect(goals.width, closeTo(column, 0.5));
      expect(findMentor.width, closeTo(column, 0.5));
    });

    testWidgets('a mentor and a member on both sides: no line under the name in either reading', (tester) async {
      const listed = HubHeaderMentor(status: DeskStatus.approved, isListed: true);
      await pumpCard(tester, width: 411, facts: hubHeaderFacts(mentor: listed, mentee: false));
      expect(headerWords(tester), [
        'Pooja Professional',
        'Open to New Mentees',
        'Manage Availability',
        'Edit Mentor Profile',
      ]);
      expect(
        rectOf(tester, 'hub-manage-availability').top,
        closeTo(rectOf(tester, 'hub-mentor-chip').bottom + 10, 0.5),
      );

      await pumpCard(tester, width: 411, facts: hubHeaderFacts(mentor: listed, mentee: true, mentorCount: 1));
      expect(headerWords(tester), [
        'Pooja Professional',
        'Open to New Mentees',
        'Mentee · 1 Mentor',
        'Find a Mentor',
        'Edit Mentor Profile',
      ]);
      expect(rectOf(tester, 'hub-find-mentor').left, nameOf(tester).left);
    });
  });

  group('the Calendar', () {
    testWidgets('Open Booking on a call the member sold opens Mentor Engagements with its row rung; on one they '
        'bought, Mentoring Sessions', (tester) async {
      final world = MentorWorld();
      // The call Aarav bought from Bhavna, his own mentor, as the buyer's lists hold it.
      final bought = boughtJson(
        'p-aarav-bought',
        title: 'Lease Abstract Review',
        mentor: Cast.bhavna,
        createdAt: designDay(2, 10),
        paidAt: designDay(2, 10),
        booking: bookingJson(id: 'b-aarav-bought', at: designDay(8, 17)),
      );
      final rec = await pumpPage(
        tester,
        FakeApi({
          ...world.routes,
          'GET /mentor-services/purchases/mine': (o) {
            final q = o.queryParameters;
            if (q['side'] != 'BUYER') return world.routes['GET /mentor-services/purchases/mine']!(o);
            return pageOf(q['scope'] == 'open' && q['requests'] == 'exclude' ? [bought] : const [], limit: 50);
          },
        }),
        user: aaravSession(world),
      );
      await openHubTab(tester, HubTab.calendar);
      expect(tester.widget<MentoringCalendarScreen>(find.byType(MentoringCalendarScreen)).side, isNull, reason: 'All');

      await tester.tap(find.byKey(const ValueKey('day-9')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('calendar-item-b-roster')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Booking'));
      await settle(tester);
      await settle(tester);
      expect(openHubTabOf(tester), HubTab.work);
      expect(find.byType(MentoringCalendarScreen), findsNothing);
      expect(selectedSub(tester), MentorTab.requests.index, reason: 'Hema\'s move waits there');
      expect(tintOf(tester, 'ask-move:p-roster'), MentoringColors.focus);

      await openHubTab(tester, HubTab.calendar);
      await tester.tap(find.byKey(const ValueKey('day-8')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('calendar-item-b-aarav-bought')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Booking'));
      await settle(tester);
      await settle(tester);
      expect(openHubTabOf(tester), HubTab.purchases);
      expect(selectedSub(tester), MenteeTab.mentors.index, reason: 'a booked call is under Mentors');
      expect(tintOf(tester, 'purchase-p-aarav-bought'), MentoringColors.focus);
      expect(rec.sites, isEmpty, reason: 'nothing went to the website');
    });
  });

  group('a mentor\'s tab for a member with no mentor profile', () {
    testWidgets('says they are not listed yet, with Create My Mentor Profile and What Is Involved', (tester) async {
      for (final tab in [HubTab.services, HubTab.sales, HubTab.settings, HubTab.work]) {
        final rec = await pumpPage(
          tester,
          MenteeSideWorld().api(extra: noProfile),
          user: poojaSession,
          place: HubPlace(tab: tab),
        );
        expect(openHubTabOf(tester), tab);
        expect(find.text('You\'re Not Listed as a Mentor Yet'), findsOneWidget, reason: tab.label);
        await tester.tap(find.byKey(const ValueKey('hub-create-mentor-profile')));
        await settle(tester);
        await tester.tap(find.byKey(const ValueKey('hub-what-is-involved')));
        await settle(tester);
        // The form, and the app's own page about mentoring (SH-7, P01).
        expect(rec.sites, ['/mentorship/become-a-mentor'], reason: tab.label);
        expect(find.byType(BecomeMentorPitchScreen), findsOneWidget, reason: tab.label);
        Navigator.of(tester.element(find.byType(BecomeMentorPitchScreen))).pop();
        await settle(tester);
      }
    });

    testWidgets('Mentor Engagements still opens for a member who mentors someone, whatever their profile says', (
      tester,
    ) async {
      final world = MentorWorld();
      await pumpPage(
        tester,
        FakeApi({...world.routes, ...noProfile}),
        user: aaravSession(world),
        place: const HubPlace(tab: HubTab.work),
      );
      expect(find.byType(MentorEngagementsScreen), findsOneWidget);
      expect(find.text('You\'re Not Listed as a Mentor Yet'), findsNothing);
      expect(find.byKey(const ValueKey('ask-move:p-roster')), findsOneWidget);
    });
  });

  /// Taps [f], first bringing it into view (the header card scrolls away with the tab's content).
  Future<void> tapInView(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await settle(tester);
    await settle(tester);
  }

  /// The call Aarav bought from Bhavna, his own mentor, as the buyer's lists hold it (the Calendar's world too).
  Map<String, Reply> boughtCall(MentorWorld world) {
    final bought = boughtJson(
      'p-aarav-bought',
      title: 'Lease Abstract Review',
      mentor: Cast.bhavna,
      createdAt: designDay(2, 10),
      paidAt: designDay(2, 10),
      booking: bookingJson(id: 'b-aarav-bought', at: designDay(8, 17)),
    );
    return {
      'GET /mentor-services/purchases/mine': (o) {
        final q = o.queryParameters;
        if (q['side'] != 'BUYER') return world.routes['GET /mentor-services/purchases/mine']!(o);
        return pageOf(q['scope'] == 'open' && q['requests'] == 'exclude' ? [bought] : const [], limit: 50);
      },
    };
  }

  // --- back from the member's mentor profile (SH-2) ----------------------------------------------------------------

  group('back from the mentor profile, the page reads it again (SH-2)', () {
    /// Links whose pages of the website are screens pushed over the page, as the app's are: the page waits until the
    /// member comes back. What was opened is recorded.
    ({MentorshipLinks links, List<String> sites}) awayLinks() {
      final sites = <String>[];
      Future<void> push(BuildContext context, String path) {
        sites.add(path);
        return Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Away', key: ValueKey('away'))),
          ),
        );
      }

      return (links: MentorshipLinks(openSite: push, openDirectory: (_) {}), sites: sites);
    }

    /// Back from the pushed screen, and the reads it set off answered.
    Future<void> comeBack(WidgetTester tester) async {
      Navigator.of(tester.element(find.byKey(const ValueKey('away')))).pop();
      await settle(tester);
      await settle(tester);
      await settle(tester);
    }

    /// A profile listed at once on submit (since 30 Nov 2026).
    const listedDashboard = {
      'hasProfile': true,
      'profile': {
        'id': 'mp-pooja',
        'status': 'APPROVED',
        'headline': 'Soft services lead, Mumbai',
        'discoverable': true,
        'rating': 0,
        'ratingCount': 0,
        'menteesHelped': 0,
      },
      'completeness': {
        'score': 90,
        'missing': ['Add a profile photo'],
      },
      'requests': {'pending': 0},
      'mentees': {'active': 0, 'completed': 0},
      'isListed': true,
    };

    /// Aarav, mentoring and mentored by nobody, with a dashboard whose headline and listing [saved] holds: what he
    /// saves while away is what the dashboard answers next.
    FakeApi savedDashboard(MentorWorld world, Map<String, Object?> saved) {
      final dashboard = world.routes['GET /mentorship/mentors/me/dashboard']!;
      return FakeApi({
        ...world.routes,
        ...onlyMentors(world),
        'GET /mentorship/mentors/me/dashboard': (o) {
          final d = Map<String, Object?>.from(dashboard(o) as Map);
          return {
            ...d,
            'profile': {...(d['profile']! as Map), 'headline': saved['headline'] ?? Cast.aarav.headline},
            'isListed': saved['listed'] ?? true,
          };
        },
      });
    }

    testWidgets("Edit Mentor Profile: back, the header's chip shows the listing as it was saved", (tester) async {
      final world = MentorWorld();
      final saved = <String, Object?>{};
      final away = awayLinks();
      await pumpPage(tester, savedDashboard(world, saved), user: aaravSession(world), links: away.links);
      expect(textIn('hub-mentor-chip', 'Open to New Mentees'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hub-edit-mentor-profile')));
      await settle(tester);
      expect(away.sites, ['/mentorship/become-a-mentor']);
      // Saved there: a new headline, and Accepting New Requests switched off.
      saved['headline'] = 'Critical environments and data centre operations';
      saved['listed'] = false;
      await comeBack(tester);
      expect(textIn('hub-mentor-chip', 'Not Taking New Mentees'), findsOneWidget);
      expect(headerWords(tester), [
        'Aarav Khanna',
        'Not Taking New Mentees',
        'Manage Availability',
        'Edit Mentor Profile',
      ], reason: 'the header shows no headline (owner, 15 Dec 2026)');
    });

    testWidgets("Create My Mentor Profile: back with a listed profile, the mentor's tabs and chip are there", (
      tester,
    ) async {
      final listed = <String, Object?>{'yes': false};
      final api = MenteeSideWorld().api(
        extra: {
          'GET /mentorship/mentors/me/dashboard': (_) =>
              listed['yes'] == true ? listedDashboard : <String, Object?>{'hasProfile': false},
          'GET /mentorship/summary': (_) => summaryJson(
            asMentee: 0,
            outgoing: 0,
            isMentor: listed['yes'] == true,
            mentorStatus: listed['yes'] == true ? 'APPROVED' : null,
          ),
        },
      );
      final away = awayLinks();
      await pumpPage(
        tester,
        api,
        user: poojaSession,
        place: const HubPlace(tab: HubTab.settings),
        links: away.links,
      );
      expect(find.text('You\'re Not Listed as a Mentor Yet'), findsOneWidget);
      expect(hubTabsOf(tester), isNot(contains(HubTab.work)));
      await tester.tap(find.byKey(const ValueKey('hub-create-mentor-profile')));
      await settle(tester);
      expect(away.sites, ['/mentorship/become-a-mentor']);
      // Submitted there, and listed at once.
      listed['yes'] = true;
      await comeBack(tester);
      expect(find.text('You\'re Not Listed as a Mentor Yet'), findsNothing);
      expect(hubTabsOf(tester), containsAll([HubTab.work, HubTab.services, HubTab.sales]));
      expect(textIn('hub-mentor-chip', 'Open to New Mentees'), findsOneWidget);
    });

    testWidgets(
      "What Is Involved: back from the page about mentoring, whose form listed the profile, the mentor's tabs "
      'are there',
      (tester) async {
        final listed = <String, Object?>{'yes': false};
        final api = MenteeSideWorld().api(
          extra: {
            'GET /mentorship/mentors/me/dashboard': (_) =>
                listed['yes'] == true ? listedDashboard : <String, Object?>{'hasProfile': false},
            'GET /mentorship/summary': (_) => summaryJson(
              asMentee: 0,
              outgoing: 0,
              isMentor: listed['yes'] == true,
              mentorStatus: listed['yes'] == true ? 'APPROVED' : null,
            ),
          },
        );
        final away = awayLinks();
        await pumpPage(
          tester,
          api,
          user: poojaSession,
          place: const HubPlace(tab: HubTab.settings),
          links: away.links,
        );
        expect(find.text('You\'re Not Listed as a Mentor Yet'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('hub-what-is-involved')));
        await settle(tester);
        expect(find.byType(BecomeMentorPitchScreen), findsOneWidget, reason: "the app's page about mentoring (P01)");
        expect(away.sites, isEmpty);
        // Its Become a Mentor led to the form: submitted there, and listed at once.
        await tester.ensureVisible(find.byKey(const ValueKey('pitch-cta')));
        await tester.tap(find.byKey(const ValueKey('pitch-cta')));
        await settle(tester);
        expect(away.sites, ['/mentorship/become-a-mentor']);
        listed['yes'] = true;
        await comeBack(tester);
        Navigator.of(tester.element(find.byType(BecomeMentorPitchScreen))).pop();
        await settle(tester);
        await settle(tester);
        expect(find.text('You\'re Not Listed as a Mentor Yet'), findsNothing);
        expect(hubTabsOf(tester), containsAll([HubTab.work, HubTab.services, HubTab.sales]));
        expect(textIn('hub-mentor-chip', 'Open to New Mentees'), findsOneWidget);
      },
    );

    testWidgets("the header's photo is the session's as it is now: a photo the profile gave shows at once", (
      tester,
    ) async {
      final world = MentorWorld();
      final client = FakeApi({...world.routes, ...onlyMentors(world)}).client();
      final auth = AuthController(api: client, tokens: MemoryTokens());
      Map<String, dynamic> aarav({String? avatarUrl}) => {
        'id': Cast.aarav.id,
        'email': 'aarav@example.test',
        'firstName': Cast.aarav.firstName,
        'lastName': Cast.aarav.lastName,
        'role': 'PROFESSIONAL',
        'mentorStatus': world.profileStatus,
        'mentorsSomeone': true,
        'avatarUrl': avatarUrl,
      };
      await tester.runAsync(() => auth.adoptSession(accessToken: 'a', refreshToken: 'r', user: aarav()));
      designPhone(tester, height: 2400);
      // No `user:` here: the page reads the signed-in session, as the app opens it.
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: client),
            ChangeNotifierProvider<AuthController>.value(value: auth),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: MyMentoringPage(
              repository: MentorDeskRepository(api: client),
              links: LinkRecorder().links,
              now: () => designNow,
            ),
          ),
        ),
      );
      await settle(tester);
      await settle(tester);
      String? photo() => tester.widget<HubHeaderCard>(find.byType(HubHeaderCard)).person.photo?.url;
      expect(textIn('hub-mentor-chip', 'Open to New Mentees'), findsOneWidget, reason: 'the session says he mentors');
      expect(photo(), isNull, reason: 'no photo yet');
      // Submitting his profile on the website gave him a photo: the session now carries it.
      await tester.runAsync(
        () => auth.adoptSession(
          accessToken: 'a',
          refreshToken: 'r',
          user: aarav(avatarUrl: '/uploads/aarav-new.jpg'),
        ),
      );
      await tester.pump();
      expect(photo(), endsWith('/uploads/aarav-new.jpg'));
    });

    testWidgets("the Overview's Edit Public Profile: back, the header and the Overview read the profile again", (
      tester,
    ) async {
      final world = MentorWorld();
      final saved = <String, Object?>{};
      final away = awayLinks();
      final api = savedDashboard(world, saved);
      await pumpPage(tester, api, user: aaravSession(world), links: away.links);
      final roster = api.count('GET /mentorship/mentors/me/roster');
      final edit = find.text('Edit Public Profile');
      await tester.scrollUntilVisible(edit, 200, scrollable: hubBodyList());
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await settle(tester);
      expect(away.sites, ['/mentorship/become-a-mentor']);
      saved['headline'] = 'Critical environments and data centre operations';
      saved['listed'] = false;
      await comeBack(tester);
      // Up to the header again.
      await tester.scrollUntilVisible(find.byKey(const ValueKey('hub-mentor-chip')), -200, scrollable: hubBodyList());
      await tester.pumpAndSettle();
      expect(textIn('hub-mentor-chip', 'Not Taking New Mentees'), findsOneWidget);
      expect(headerWords(tester), [
        'Aarav Khanna',
        'Not Taking New Mentees',
        'Manage Availability',
        'Edit Mentor Profile',
      ], reason: 'the header shows no headline (owner, 15 Dec 2026)');
      expect(api.count('GET /mentorship/mentors/me/roster'), roster + 1, reason: 'the Overview read its lists again');
    });
  });

  // --- the Overview's listing switch and the header share one dashboard (SH-3) -------------------------------------

  testWidgets("the Overview's Open to New Mentees switched off: the header says so at once, as the card does (SH-3)", (
    tester,
  ) async {
    final world = MentorWorld();
    var discoverable = true;
    final api = FakeApi({
      ...world.routes,
      ...onlyMentors(world),
      'GET /mentorship/mentors/me/dashboard': (o) {
        final d = Map<String, Object?>.from(world.routes['GET /mentorship/mentors/me/dashboard']!(o) as Map);
        return {
          ...d,
          'profile': {...(d['profile']! as Map), 'discoverable': discoverable},
          'isListed': discoverable,
        };
      },
      'PATCH /mentorship/mentors/me/visibility': (o) {
        discoverable = (o.data as Map)['discoverable'] == true;
        return const <String, Object?>{};
      },
    });
    await pumpPage(tester, api, user: aaravSession(world));
    expect(textIn('hub-mentor-chip', 'Open to New Mentees'), findsOneWidget);
    final reads = api.count('GET /mentorship/mentors/me/dashboard');
    final open = find.byKey(const ValueKey('overview-open-switch'));
    await tester.scrollUntilVisible(open, 200, scrollable: hubBodyList());
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: open, matching: find.byType(Switch)));
    await settle(tester);
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(const ValueKey('listing-line'))).data, 'Hidden from the directory');
    expect(api.count('GET /mentorship/mentors/me/dashboard'), reads + 1, reason: 'one dashboard, read once again');
    await tester.scrollUntilVisible(find.byKey(const ValueKey('hub-mentor-chip')), -200, scrollable: hubBodyList());
    await tester.pumpAndSettle();
    expect(textIn('hub-mentor-chip', 'Not Taking New Mentees'), findsOneWidget);
    expect(headerWords(tester), [
      'Aarav Khanna',
      'Not Taking New Mentees',
      'Manage Availability',
      'Edit Mentor Profile',
    ], reason: 'the chip alone says it: no listing line (owner, 15 Dec 2026)');
  });

  group('Overview (the website\'s MentoringOverview)', () {
    testWidgets(
      'is mounted once the member\'s sides are known, as a mentor only for a member who only mentors (OV-4)',
      (tester) async {
        final world = MentorWorld();
        await pumpPage(
          tester,
          FakeApi({...world.routes, ...onlyMentors(world)}),
          user: aaravSession(world),
          settled: false,
          // Tall enough for every card of the Overview to be built.
          height: 6000,
        );
        // Frame by frame while the reads answer: what the Overview was told, and whether the row was drawn yet.
        final frames = <({bool row, bool? mentee})>[];
        void look() {
          final tab = find.byType(MentoringOverviewTab);
          frames.add((
            row: hubTabsOf(tester).isNotEmpty,
            mentee: tab.evaluate().isEmpty ? null : tester.widget<MentoringOverviewTab>(tab).actsAsMentee,
          ));
        }

        look();
        for (var i = 0; i < 40; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
          // A millisecond a frame: with no time passing, the fake API's answers would not come in between frames.
          await tester.pump(const Duration(milliseconds: 1));
          look();
        }
        expect(frames.where((f) => f.row), isNotEmpty, reason: 'the reads answered while the frames were watched');
        await settle(tester);
        await settle(tester);
        look();
        expect(frames.where((f) => f.mentee != null && !f.row), isEmpty, reason: 'not before the sides are known');
        expect(frames.where((f) => f.mentee == true), isEmpty, reason: 'never drawn as a mentee\'s, then narrowed');
        final tab = tester.widget<MentoringOverviewTab>(find.byType(MentoringOverviewTab));
        expect((tab.actsAsMentor, tab.actsAsMentee), (true, false));
        expect(find.byKey(const ValueKey('overview-figures')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('overview-groups'), skipOffstage: false),
          findsOneWidget,
          reason: 'a mentor who is not a mentee',
        );
        expect(find.byKey(const ValueKey('overview-recommended'), skipOffstage: false), findsNothing);
      },
    );

    testWidgets('Details on a call the member bought opens Mentoring Sessions in this page, its row rung (OV-2)', (
      tester,
    ) async {
      final world = MentorWorld();
      final rec = await pumpPage(tester, FakeApi({...world.routes, ...boughtCall(world)}), user: aaravSession(world));
      expect(openHubTabOf(tester), HubTab.active);
      await tapInView(tester, find.byKey(const ValueKey('up-next-details-paid-b-aarav-bought')));
      expect(find.byType(MyMentoringPage), findsOneWidget, reason: 'the tab changed; no second page was pushed');
      expect(openHubTabOf(tester), HubTab.purchases);
      expect(tester.widget<MenteeSessionsScreen>(find.byType(MenteeSessionsScreen)).focusPurchaseId, 'p-aarav-bought');
      expect(tintOf(tester, 'purchase-p-aarav-bought'), MentoringColors.focus);
      expect(rec.sites, isEmpty, reason: 'nothing went to the website');
    });

    testWidgets('a row of Needs You opens Mentor Engagements in this page on its record, rung', (tester) async {
      final world = MentorWorld();
      await pumpPage(tester, FakeApi(world.routes), user: aaravSession(world));
      final open = find.byKey(const ValueKey('need-action-mentor-preq:req-pooja'));
      if (open.evaluate().isEmpty) await tapInView(tester, find.byKey(const ValueKey('needs-more')));
      await tapInView(tester, open);
      expect(find.byType(MyMentoringPage), findsOneWidget);
      expect(openHubTabOf(tester), HubTab.work);
      expect(tester.widget<MentorEngagementsScreen>(find.byType(MentorEngagementsScreen)).focusId, 'req-pooja');
      expect(tintOf(tester, 'ask-preq:req-pooja'), MentoringColors.focus);
    });

    testWidgets('Show All Mentees opens Mentor Engagements on Mentees', (tester) async {
      final world = MentorWorld();
      await pumpPage(tester, FakeApi(world.routes), user: aaravSession(world));
      await tapInView(tester, find.text('Show All Mentees'));
      expect(openHubTabOf(tester), HubTab.work);
      expect(selectedSub(tester), MentorTab.mentees.index);
    });

    testWidgets('coming back to Overview draws it at once, and reads again only once a minute has passed (OV-3)', (
      tester,
    ) async {
      final world = MentorWorld();
      var clock = designNow;
      final api = FakeApi({...world.routes, ...onlyMentors(world)});
      await pumpPage(tester, api, user: aaravSession(world), now: () => clock);
      // Reads the Overview makes: the mentees and the featured placement only it reads; the bookings window is its
      // paid calls, and the count of what waits on the mentor read the same address once before it.
      const own = ['GET /mentorship/mentors/me/roster', 'GET /mentor-services/bookings/range', 'GET /promotions/quote'];
      Map<String, int> counts() => {for (final r in own) r: api.count(r)};
      final first = counts();
      expect(first, {for (final r in own) r: r == 'GET /mentor-services/bookings/range' ? 2 : 1});
      expect(find.byKey(const ValueKey('overview-figures')), findsOneWidget);

      await openHubTab(tester, HubTab.sales);
      final back = hubTabFinder(HubTab.active);
      await tester.dragUntilVisible(back, hubRow, const Offset(120, 0));
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pump();
      expect(find.byKey(const ValueKey('overview-figures')), findsOneWidget, reason: 'drawn at once, no spinner');
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await settle(tester);
      expect(counts(), first, reason: 'read less than a minute ago');

      clock = designNow.add(const Duration(minutes: 2));
      await openHubTab(tester, HubTab.sales);
      await openHubTab(tester, HubTab.active);
      expect(counts(), {
        for (final r in own) r: first[r]! + 1,
      }, reason: 'over a minute old: read again, behind the cards');
      expect(find.byKey(const ValueKey('overview-figures')), findsOneWidget);
    });
  });

  group('Settings (the website\'s MentorSettings)', () {
    testWidgets('is mounted on the section a link names: section=availability opens on Weekly Availability', (
      tester,
    ) async {
      final world = MentorWorld();
      await pumpPage(
        tester,
        FakeApi({...world.routes, ...onlyMentors(world), ...SettingsWorld().routes}),
        user: aaravSession(world),
        place: const HubPlace(tab: HubTab.settings, section: 'availability'),
        height: 900,
      );
      final tab = tester.widget<MentorSettingsTab>(find.byType(MentorSettingsTab));
      expect((tab.focusSection, tab.focusRequest), ('availability', 0));
      final rowFoot = tester.getBottomLeft(hubRow).dy;
      final section = tester.getTopLeft(find.byKey(const ValueKey('settings-availability'))).dy;
      expect(section - rowFoot, inInclusiveRange(-1, 40), reason: 'the weekly hours start under the row of tabs');
    });

    testWidgets('a change made there reaches the header: Taking New Mentees off reads Not Taking New Mentees', (
      tester,
    ) async {
      final world = MentorWorld();
      final settings = SettingsWorld();
      final api = FakeApi({...world.routes, ...onlyMentors(world), ...settings.routes});
      await pumpPage(
        tester,
        api,
        user: aaravSession(world),
        place: const HubPlace(tab: HubTab.settings),
      );
      expect(textIn('hub-mentor-chip', 'Open to New Mentees'), findsOneWidget);
      await tapInView(tester, find.byKey(const ValueKey('taking-switch')));
      expect(settings.discoverable, isFalse);
      await tester.ensureVisible(find.byKey(const ValueKey('hub-header'), skipOffstage: false));
      await tester.pumpAndSettle();
      expect(textIn('hub-mentor-chip', 'Not Taking New Mentees'), findsOneWidget);
      expect(headerWords(tester), [
        'Aarav Khanna',
        'Not Taking New Mentees',
        'Manage Availability',
        'Edit Mentor Profile',
      ], reason: 'the chip alone says it: no listing line (owner, 15 Dec 2026)');
    });

    testWidgets('Manage Availability while Settings is open, and Settings chosen again, keep what was typed (S4)', (
      tester,
    ) async {
      final world = MentorWorld();
      await pumpPage(
        tester,
        FakeApi({...world.routes, ...onlyMentors(world), ...SettingsWorld().routes}),
        user: aaravSession(world),
        place: const HubPlace(tab: HubTab.settings),
        height: 1200,
      );
      final kept = tester.state(find.byType(MentorSettingsTab));
      final note = find.byKey(const ValueKey('availability-note'), skipOffstage: false);
      await tester.ensureVisible(note);
      await tester.pumpAndSettle();
      await tester.enterText(note, 'Weekday evenings after 7 pm IST');
      await tester.pump();
      String typed() => tester.widget<TextField>(note).controller!.text;
      MentorSettingsTab tab() => tester.widget<MentorSettingsTab>(find.byType(MentorSettingsTab));

      for (final asked in [1, 2]) {
        await tapInView(tester, find.byKey(const ValueKey('hub-manage-availability'), skipOffstage: false));
        expect(openHubTabOf(tester), HubTab.settings);
        expect(tester.state(find.byType(MentorSettingsTab)), same(kept), reason: 'press $asked: the tab was kept');
        expect((tab().focusSection, tab().focusRequest), ('availability', asked), reason: 'press $asked scrolls');
        expect(typed(), 'Weekday evenings after 7 pm IST', reason: 'press $asked');
      }
      final rowFoot = tester.getBottomLeft(hubRow).dy;
      final section = tester.getTopLeft(find.byKey(const ValueKey('settings-availability'))).dy;
      expect(section - rowFoot, inInclusiveRange(-1, 40), reason: 'scrolled to the weekly hours');

      await openHubTab(tester, HubTab.settings);
      expect(tester.state(find.byType(MentorSettingsTab)), same(kept));
      expect(typed(), 'Weekday evenings after 7 pm IST');
    });
  });

  testWidgets('each read is made once, however often the member moves between tabs', (tester) async {
    final world = MentorWorld();
    final api = FakeApi(world.routes);
    await pumpPage(tester, api, user: aaravSession(world));
    for (final tab in [...everyTab.skip(1), HubTab.active]) {
      await openHubTab(tester, tab);
      expect(openHubTabOf(tester), tab);
    }
    // Each side's Goals, which read the same goals.
    await openHubTab(tester, HubTab.work);
    await chooseSub(tester, MentorTab.goals.label);
    await openHubTab(tester, HubTab.purchases);
    await chooseSub(tester, MenteeTab.goals.label);
    expect(selectedSub(tester), MenteeTab.goals.index);
    const reads = [
      'GET /mentorship/summary',
      'GET /mentorship/mentors/me/dashboard',
      'GET /mentorship/concerns/mine',
      'GET /mentorship/mine/certificates',
      'GET /mentorship/programmes/organising',
      'GET /mentorship/mine',
      'GET /mentorship/requests/mine',
      'GET /mentorship/goals/mine',
    ];
    expect(
      {for (final r in reads) r: api.count(r)},
      {for (final r in reads) r: 1},
      reason: "the Settings tab shares the page's dashboard: it reads only its profile and readiness itself",
    );
  });

  testWidgets("a save in Settings reads the shared dashboard once, and the header shows it at once", (tester) async {
    final world = MentorWorld();
    // Settings' own reads and writes (the profile, the readiness, the directory switch) from its world; the dashboard
    // is Aarav's, listed while the switch is on.
    final settings = SettingsWorld();
    final api = FakeApi({
      ...world.routes,
      ...onlyMentors(world),
      ...{
        for (final e in settings.routes.entries)
          if (e.key != 'GET /mentorship/mentors/me/dashboard') e.key: e.value,
      },
      'GET /mentorship/mentors/me/dashboard': (o) => {
        ...(world.routes['GET /mentorship/mentors/me/dashboard']!(o) as Map),
        'isListed': settings.discoverable,
      },
    });
    await pumpPage(
      tester,
      api,
      user: aaravSession(world),
      place: const HubPlace(tab: HubTab.settings),
    );
    expect(textIn('hub-mentor-chip', 'Open to New Mentees'), findsOneWidget);
    expect(api.count('GET /mentorship/mentors/me/dashboard'), 1, reason: "Settings reads the page's dashboard");
    final taking = find.byKey(const ValueKey('taking-switch'));
    await tester.scrollUntilVisible(taking, 200, scrollable: hubBodyList());
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: taking, matching: find.byType(Switch)));
    await settle(tester);
    await settle(tester);
    expect(api.count('GET /mentorship/mentors/me/dashboard'), 2, reason: 'one read again, for the tab and the header');
    await tester.scrollUntilVisible(find.byKey(const ValueKey('hub-mentor-chip')), -200, scrollable: hubBodyList());
    await tester.pumpAndSettle();
    expect(textIn('hub-mentor-chip', 'Not Taking New Mentees'), findsOneWidget);
  });

  testWidgets("Re-Accept in Settings: back on the Overview, Directory Listing shows the listing's new end (W1)", (
    tester,
  ) async {
    final world = MentorWorld();
    // A renewal due: Settings' own reads and writes from its world, the dashboard Aarav's, listed.
    final settings = SettingsWorld()..renewalDue = true;
    final api = FakeApi({
      ...world.routes,
      ...onlyMentors(world),
      ...{
        for (final e in settings.routes.entries)
          if (e.key != 'GET /mentorship/mentors/me/dashboard') e.key: e.value,
      },
      'GET /mentorship/mentors/me/dashboard': (o) => {
        ...(world.routes['GET /mentorship/mentors/me/dashboard']!(o) as Map),
        'isListed': settings.discoverable,
      },
    });
    await pumpPage(tester, api, user: aaravSession(world));
    Future<void> toListing() async {
      await tester.scrollUntilVisible(find.byKey(const ValueKey('overview-listing')), 200, scrollable: hubBodyList());
      await tester.pumpAndSettle();
    }

    await toListing();
    expect(textIn('overview-listing', 'Listed until 12 Mar 2028'), findsOneWidget);

    await openHubTab(tester, HubTab.settings);
    // The code of conduct's card, near the foot of the tab.
    await tester.scrollUntilVisible(find.text('Re-Accept'), 300, scrollable: hubBodyList());
    await tapInView(tester, find.text('Re-Accept'));
    await tapInView(tester, find.text('I Agree').last);
    expect(api.bodyOf('POST /mentorship/mentors/me/code-of-conduct'), {'version': '1.2'});

    await openHubTab(tester, HubTab.active);
    await toListing();
    expect(
      textIn('overview-listing', 'Listed until 7 Dec 2028'),
      findsOneWidget,
      reason: 'two years on from the acceptance, though the Overview read its lists less than a minute ago',
    );
  });
}
