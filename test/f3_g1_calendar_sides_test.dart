import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/chips.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/month_grid.dart';
import 'package:provider/provider.dart';

import 'helpers/f4_held_api.dart';
import 'helpers/mentee_side_world.dart';
import 'helpers/mentor_side_world.dart';
import 'helpers/my_mentoring_hub.dart';
import 'mentoring_fakes.dart' show summaryJson;

/// My Mentoring's Calendar for the sides a member holds (SH-4, LB-3, RL-3 and DC1-4, 10 Dec 2026). The website offers
/// its role filter (All · Mentor · Mentee) only to someone on both sides of mentoring (`showRole = sides.length > 1`)
/// and otherwise keeps it on All, whatever a link named; it reads each side's group sessions only while the member
/// holds that side. Pooja Professional's world (a mentee who mentors nobody) and Aarav Khanna's (a mentor, mentored by
/// Bhavna too; or, with [onlyMentors], a mentor only). Only ICR's local test personas.
void main() {
  useDesignClock();

  /// Aarav mentoring his four and mentored by nobody, asking nobody, buying nothing; the calendar's feeds hold only
  /// his mentor's side, as the API answers such a member.
  Map<String, Reply> onlyMentors(MentorWorld world) => {
    'GET /mentorship/summary': (_) =>
        summaryJson(asMentor: 4, asMentee: 0, outgoing: 0, isMentor: true, mentorStatus: 'APPROVED'),
    'GET /mentor-services/purchases/mine': (o) => o.queryParameters['side'] == 'BUYER'
        ? pageOf(const [], limit: 1, total: 0)
        : world.routes['GET /mentor-services/purchases/mine']!(o),
    'GET /mentor-plans/subscriptions/mine': (_) => const <Object>[],
    'GET /mentorship/programmes/mine': (_) => const <Object>[],
    'GET /mentorship/group-sessions/mine/upcoming': (_) => const <Object>[],
    'GET /mentorship/sessions': (_) => [
      for (final s in world.sessions)
        if (s['side'] != 'MENTEE') s,
    ],
    'GET /mentor-services/bookings/range': (_) => [
      for (final b in world.bookings)
        if (b['side'] != 'MENTEE') b,
    ],
  };

  Future<void> pumpPage(
    WidgetTester tester,
    FakeApi api, {
    required SessionUser user,
    HubPlace place = const HubPlace(),
    bool settled = true,
  }) async {
    designPhone(tester, height: 2400);
    final client = api.client();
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
            links: LinkRecorder().links,
            now: () => designNow,
            user: user,
          ),
        ),
      ),
    );
    if (settled) {
      await settle(tester);
      await settle(tester);
    }
  }

  /// The chips drawn, by side.
  List<String> chips() => [
    for (final s in ['all', 'mentor', 'mentee'])
      if (find.byKey(ValueKey('calendar-side-$s')).evaluate().isNotEmpty) s,
  ];

  /// The days of December the month marks.
  List<int> markedDays(WidgetTester tester) =>
      tester.widget<MonthGrid>(find.byType(MonthGrid)).marks.keys.toList()..sort();

  /// The calendar's group-session reads, by side: the ones the member hosts (`mine`) and the ones they hold a seat at
  /// (`registered`).
  List<String> groupReads(FakeApi api) => [
    for (final r in api.requests)
      if ('${r.method} ${r.path}' == 'GET /mentorship/group-sessions')
        r.queryParameters.containsKey('mine') ? 'hosted' : 'registered',
  ];

  // Pooja's December, the world as it stands: her mentee days (3, 7, 9, 11, 15) and the one session it gives her on a
  // mentor's side on purpose (8).
  const poojaDays = [3, 7, 8, 9, 11, 15];

  group('a member on one side has no chips, and sees every entry', () {
    testWidgets('a mentee: no All, Mentor or Mentee, and the month marks all their days', (tester) async {
      await pumpPage(tester, MenteeSideWorld().api(), user: poojaSession);
      await openHubTab(tester, HubTab.calendar);
      expect(find.byType(MonthGrid), findsOneWidget);
      expect(chips(), isEmpty);
      expect(markedDays(tester), poojaDays);
    });

    testWidgets(
      'a mentee opened by a link that names the mentor\'s side (`/mentorship/mentor?tab=calendar`) is on All',
      (tester) async {
        final place = deskPlaceOf({'tab': 'calendar'}) as HubPlace;
        expect(place.calendarSide, MentoringSide.mentor, reason: 'what the link names');
        await pumpPage(tester, MenteeSideWorld().api(), user: poojaSession, place: place);
        expect(chips(), isEmpty, reason: 'no chip to come back to All with');
        expect(markedDays(tester), poojaDays, reason: 'every day, not the mentor\'s side alone');
      },
    );

    testWidgets('a mentor only, opened on the Calendar: no calendar until his sides are known, then no chip on any '
        'frame', (tester) async {
      final world = MentorWorld();
      // The four reads of what he bought wait: until they answer, he is known to mentor and not known to be mentored.
      final api = HeldApi({...world.routes, ...onlyMentors(world)}, isBoughtRead);
      await pumpPage(
        tester,
        api,
        user: aaravSession(world),
        place: const HubPlace(tab: HubTab.calendar),
        settled: false,
      );
      final seen = <List<String>>[chips()];
      var heldFrames = 0;
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await tester.pump(const Duration(milliseconds: 1));
        seen.add(chips());
        // The summary and the dashboard have answered (the header's mentor chip is drawn); the bought reads have not.
        if (find.byKey(const ValueKey('hub-mentor-chip')).evaluate().isNotEmpty) {
          heldFrames++;
          expect(find.byType(MonthGrid), findsNothing, reason: 'frame $i: the calendar waits for his sides');
        }
      }
      expect(heldFrames, greaterThan(0), reason: 'the mentor chip is drawn before the bought reads answer');
      api.release();
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await tester.pump(const Duration(milliseconds: 1));
        seen.add(chips());
      }
      await settle(tester);
      await settle(tester);
      seen.add(chips());
      expect(find.byType(MonthGrid), findsOneWidget, reason: 'drawn once his sides are known');
      expect(seen.where((c) => c.isNotEmpty), isEmpty, reason: 'never drawn, so never taken away');
      expect(hubTabsOf(tester), [
        HubTab.active,
        HubTab.work,
        HubTab.services,
        HubTab.calendar,
        HubTab.sales,
        HubTab.settings,
      ]);
      expect(markedDays(tester), [3, 5, 7, 9, 12, 15, 17, 21], reason: 'every day of his mentor\'s side');
    });
  });

  group('a member on both sides', () {
    Finder selected() => find.byWidgetPredicate(
      (w) =>
          w is IcrChip &&
          w.tone == ChipTone.primary &&
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('calendar-side-'),
    );
    String selectedSide(WidgetTester tester) =>
        (tester.widget<IcrChip>(selected()).key! as ValueKey<String>).value.replaceFirst('calendar-side-', '');

    testWidgets('keeps All, Mentor and Mentee, on All', (tester) async {
      final world = MentorWorld();
      await pumpPage(tester, FakeApi(world.routes), user: aaravSession(world));
      await openHubTab(tester, HubTab.calendar);
      expect(chips(), ['all', 'mentor', 'mentee']);
      expect(selectedSide(tester), 'all');
    });

    testWidgets('a link that names the mentor\'s side opens on Mentor', (tester) async {
      final world = MentorWorld();
      await pumpPage(
        tester,
        FakeApi(world.routes),
        user: aaravSession(world),
        place: deskPlaceOf({'tab': 'calendar'}) as HubPlace,
      );
      expect(chips(), ['all', 'mentor', 'mentee']);
      expect(selectedSide(tester), 'mentor');
    });
  });

  group('the month reads the group sessions of the sides held (the website\'s useMyGroups)', () {
    // The calendar asks `calendarFor` for a side's group sessions only while the member holds that side
    // (`hostedGroups`, `registeredGroups` in `mentoring_repository.dart`; landed by the join step, 10 Dec 2026).
    const readsBySide = true;

    testWidgets('a mentee: never the sessions they host', (tester) async {
      final api = MenteeSideWorld().api();
      await pumpPage(
        tester,
        api,
        user: poojaSession,
        place: const HubPlace(tab: HubTab.calendar),
      );
      expect(find.byType(MonthGrid), findsOneWidget);
      expect(groupReads(api), ['registered']);
    }, skip: !readsBySide);

    testWidgets('a mentor only: never the seats they hold, and every row of the two feeds still shown', (tester) async {
      final world = MentorWorld();
      final api = FakeApi({...world.routes, ...onlyMentors(world)});
      await pumpPage(
        tester,
        api,
        user: aaravSession(world),
        place: const HubPlace(tab: HubTab.calendar),
      );
      expect(find.byType(MonthGrid), findsOneWidget);
      expect(groupReads(api), isNot(contains('registered')));
      expect(markedDays(tester), [3, 5, 7, 9, 12, 15, 17, 21]);
    }, skip: !readsBySide);

    testWidgets('a member on both sides: both', (tester) async {
      final world = MentorWorld();
      final api = FakeApi(world.routes);
      await pumpPage(
        tester,
        api,
        user: aaravSession(world),
        place: const HubPlace(tab: HubTab.calendar),
      );
      expect(find.byType(MonthGrid), findsOneWidget);
      expect(groupReads(api), containsAll(['hosted', 'registered']));
    });
  });
}
