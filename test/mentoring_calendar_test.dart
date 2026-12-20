import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_colors.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/chips.dart';
import 'package:icr_mobile/features/mentorship_my/group_sessions_screen.dart' show GroupSessionScreen;
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/pairing_screen.dart' show PairingScreen;
import 'package:icr_mobile/features/mentorship_my/sessions/mentoring_calendar.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/month_grid.dart';
import 'package:provider/provider.dart';

import 'helpers/mentoring_cast.dart';

/// The calendar both sides open from their title bars (contract §2.6, decision 8, R7): the side it opens on, the
/// chips, the month's marks and the day's entries, an entry in full and where each of its buttons goes.
void main() {
  useDesignClock();

  /// December on both sides of Aarav, who mentors Rahul and Hema and is mentored by Chetan.
  Map<String, Reply> december() => {
    'GET /mentorship/sessions': (_) => [
      rangeSessionJson('s-rahul', at: designDay(7, 18), side: 'MENTOR', mentorshipId: 'pair-rahul'),
      rangeSessionJson(
        's-chetan',
        at: designDay(7, 19, 30),
        side: 'MENTEE',
        mentorshipId: 'pair-chetan',
        counterpart: Cast.chetan,
      ),
    ],
    'GET /mentor-services/bookings/range': (_) => [
      rangeBookingJson(
        'b-hema',
        purchaseId: 'p-hema',
        at: designDay(9, 16),
        title: '24x7 Shift Roster Review',
        side: 'MENTOR',
        counterpart: Cast.hema,
      ),
      rangeBookingJson(
        'b-vivek',
        purchaseId: 'p-vivek',
        at: designDay(9, 17),
        title: 'Chiller Plant Basics for New FM Leads',
        side: 'MENTEE',
      ),
    ],
    'GET /mentorship/group-sessions': (o) => o.queryParameters['mine'] == true
        ? pageOf([
            hostedGroupJson(
              'g-energy',
              occurrences: [
                occurrenceJson('o1', seq: 1, at: designDay(5, 10), status: 'COMPLETED'),
                occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
              ],
            ),
          ])
        : pageOf([
            hostedGroupJson(
              'g-lease',
              title: 'Lease Exits Clinic',
              host: Cast.chetan,
              myStatus: 'ATTENDED',
              occurrences: [occurrenceJson('o9', seq: 1, at: designDay(3, 16), status: 'COMPLETED')],
            ),
          ]),
    'GET /mentor-plans/subscriptions/sold': (_) => const <Object>[],
    'GET /mentor-plans/subscriptions/mine': (_) => const <Object>[],
    'GET /mentorship/group-sessions/g-energy': (_) => hostedGroupJson(
      'g-energy',
      occurrences: [
        occurrenceJson('o1', seq: 1, at: designDay(5, 10), status: 'COMPLETED'),
        occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
      ],
    ),
  };

  Future<(FakeApi, LinkRecorder)> pumpCalendar(
    WidgetTester tester, {
    MentoringSide? side,
    Map<String, Reply>? routes,
    void Function(CalendarItem item)? onOpenOwnCall,
  }) async {
    phone(tester, height: 2400);
    final api = FakeApi(routes ?? december());
    final rec = LinkRecorder();
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: api.client(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => openMentoringCalendar(
                  context,
                  side: side,
                  links: rec.links,
                  repository: repoOf(api),
                  onOpenOwnCall: onOpenOwnCall,
                ),
                child: const Text('Open the Calendar'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open the Calendar'));
    await settle(tester);
    await settle(tester);
    return (api, rec);
  }

  ChipTone tone(WidgetTester tester, String side) =>
      tester.widget<IcrChip>(find.byKey(ValueKey('calendar-side-$side'))).tone;

  Finder entry(String id) => find.byKey(ValueKey('calendar-item-$id'));

  /// The day cell's own words (the cell's date number follows them on a line of its own).
  String dayLabel(WidgetTester tester, int day) =>
      tester.getSemantics(find.byKey(ValueKey('day-$day'))).label.split('\n').first;

  testWidgets('opened from the mentor side it opens on Mentor: its marks and today\'s entries only', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpCalendar(tester, side: MentoringSide.mentor);
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    expect(
      (tone(tester, 'mentor'), tone(tester, 'all'), tone(tester, 'mentee')),
      (ChipTone.primary, ChipTone.filled, ChipTone.filled),
    );
    for (final word in ['Mentoring', '1:1 Call', 'Group Session']) {
      expect(find.text(word), findsOneWidget);
    }
    expect(find.text('Today'), findsOneWidget);
    expect(entry('s-rahul'), findsOneWidget);
    expect(entry('s-chetan'), findsNothing);
    expect(dayLabel(tester, 12), 'Sat 12 Dec, one kind of event');
    expect(dayLabel(tester, 3), 'Thu 3 Dec', reason: 'a seat the member holds is the mentee side');
    expect(dayLabel(tester, 9), 'Wed 9 Dec, one kind of event');
    semantics.dispose();
  });

  testWidgets('the chips keep one side or show both, the marks and the day\'s entries alike', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpCalendar(tester, side: MentoringSide.mentor);
    await tester.tap(find.text('Mentee'));
    await tester.pumpAndSettle();
    expect(tone(tester, 'mentee'), ChipTone.primary);
    expect(entry('s-chetan'), findsOneWidget);
    expect(entry('s-rahul'), findsNothing);
    expect(dayLabel(tester, 3), 'Thu 3 Dec, one kind of event');
    expect(dayLabel(tester, 12), 'Sat 12 Dec');

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(tone(tester, 'all'), ChipTone.primary);
    expect(entry('s-rahul'), findsOneWidget);
    expect(entry('s-chetan'), findsOneWidget);
    expect(dayLabel(tester, 7), 'Mon 7 Dec, one kind of event');

    await tester.tap(find.byKey(const ValueKey('day-9')));
    await tester.pumpAndSettle();
    expect(entry('b-hema'), findsOneWidget);
    expect(entry('b-vivek'), findsOneWidget);
    expect(find.text('No events on this day.'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('day-10')));
    await tester.pumpAndSettle();
    expect(find.text('No events on this day.'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('opened from a link (no side) it opens on All', (tester) async {
    await pumpCalendar(tester);
    expect(tone(tester, 'all'), ChipTone.primary);
    expect(entry('s-rahul'), findsOneWidget);
    expect(entry('s-chetan'), findsOneWidget);
  });

  // T3-1 (fix round 5, 11 Dec 2026): what was cancelled or missed keeps its day marked, in grey, as the website's month
  // does ("a calendar that hides what was cancelled reads as free time that never was"; `isStruck`), and its row is
  // struck through and greyed, bar and title, as the website's `EventRow` draws it.
  group('cancelled and missed sessions', () {
    /// The dots under a day, left to right, as their colours.
    List<Color?> dots(WidgetTester tester, int day) => [
      for (final c in tester.widgetList<Container>(
        find.descendant(of: find.byKey(ValueKey('day-$day')), matching: find.byType(Container)),
      ))
        if (c.constraints?.maxWidth == 4) (c.decoration as BoxDecoration?)?.color,
    ];

    /// An entry's colour bar.
    Color? bar(WidgetTester tester, String id) =>
        (tester
                    .widgetList<Container>(find.descendant(of: entry(id), matching: find.byType(Container)))
                    .firstWhere((c) => c.constraints?.maxWidth == 4)
                    .decoration
                as BoxDecoration?)
            ?.color;

    TextStyle? titleStyle(WidgetTester tester, String id, String title) =>
        tester.widget<Text>(find.descendant(of: entry(id), matching: find.text(title))).style;

    /// A cancelled session alone on 1 Dec, a missed one alone on 2 Dec, and on 4 Dec a cancelled session beside a
    /// call that was held.
    Map<String, Reply> struckMonth() => {
      ...december(),
      'GET /mentorship/sessions': (_) => [
        rangeSessionJson('s-off', at: designDay(1, 18), status: 'CANCELLED', mentorshipId: 'pair-rahul'),
        rangeSessionJson('s-missed', at: designDay(2, 18), status: 'NO_SHOW', mentorshipId: 'pair-rahul'),
        rangeSessionJson('s-off-4', at: designDay(4, 11), status: 'CANCELLED', mentorshipId: 'pair-rahul'),
      ],
      'GET /mentor-services/bookings/range': (_) => [
        rangeBookingJson(
          'b-held',
          purchaseId: 'p-held',
          at: designDay(4, 16),
          status: 'COMPLETED',
          title: '24x7 Shift Roster Review',
          counterpart: Cast.hema,
        ),
      ],
    };

    testWidgets('a day holding only a cancelled or missed session has one grey dot; a shared day has the live '
        'kind\'s dot, then the grey one', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpCalendar(tester, routes: struckMonth());
      expect(dots(tester, 1), [AppColors.outline], reason: 'cancelled');
      expect(dots(tester, 2), [AppColors.outline], reason: 'missed (NO_SHOW), never its kind\'s colour');
      expect(dots(tester, 4), [MonthGrid.kindColor(CalendarKind.booking), AppColors.outline]);
      expect(dots(tester, 10), isEmpty, reason: 'a day with nothing has no dot');
      // A screen reader hears a day that held something, whatever became of it.
      expect(dayLabel(tester, 1), 'Tue 1 Dec, one kind of event');
      expect(dayLabel(tester, 4), 'Fri 4 Dec, events');
      expect(dayLabel(tester, 10), 'Thu 10 Dec');
      semantics.dispose();
    });

    testWidgets('a cancelled or missed row is struck through and grey, bar and title; a held one keeps its colour', (
      tester,
    ) async {
      await pumpCalendar(tester, routes: struckMonth());
      await tester.tap(find.byKey(const ValueKey('day-2')));
      await tester.pumpAndSettle();
      expect(entry('s-missed'), findsOneWidget);
      expect(bar(tester, 's-missed'), AppColors.outline);
      final missed = titleStyle(tester, 's-missed', 'Mentoring Session');
      expect((missed?.decoration, missed?.color), (TextDecoration.lineThrough, AppColors.outline));

      await tester.tap(find.byKey(const ValueKey('day-4')));
      await tester.pumpAndSettle();
      expect(bar(tester, 's-off-4'), AppColors.outline);
      expect(titleStyle(tester, 's-off-4', 'Mentoring Session')?.decoration, TextDecoration.lineThrough);
      expect(bar(tester, 'b-held'), MonthGrid.kindColor(CalendarKind.booking));
      final held = titleStyle(tester, 'b-held', '24x7 Shift Roster Review');
      expect(held?.decoration, isNot(TextDecoration.lineThrough));
      expect(held?.color, isNot(AppColors.outline));
    });
  });

  testWidgets('an entry in full: its kind, title, time, length, person, state, Join and the way to open it', (
    tester,
  ) async {
    await pumpCalendar(tester, side: MentoringSide.mentor);
    await tester.tap(entry('s-rahul'));
    await tester.pumpAndSettle();
    expect(find.text('MENTORING'), findsOneWidget);
    expect(find.text('Mon 7 Dec, 6:00 PM (today)'), findsOneWidget);
    expect(find.text('1 hr · Video Call'), findsOneWidget);
    expect(find.text('With Rahul Recruiter'), findsOneWidget);
    expect(find.text('Join from 5:45 PM'), findsOneWidget);
    expect(find.text('Open Mentorship'), findsOneWidget);
    expect(find.text('Open Booking'), findsNothing);
    await tester.tap(find.text('Open Mentorship'));
    await tester.pumpAndSettle();
    expect(find.byType(PairingScreen), findsOneWidget);
  });

  testWidgets('Open Booking on a call of the side it was opened from goes back to that side', (tester) async {
    final opened = <String?>[];
    await pumpCalendar(tester, side: MentoringSide.mentor, onOpenOwnCall: (i) => opened.add(i.purchaseId));
    await tester.tap(find.byKey(const ValueKey('day-9')));
    await tester.pumpAndSettle();
    await tester.tap(entry('b-hema'));
    await tester.pumpAndSettle();
    expect(find.text('1:1 CALL'), findsOneWidget);
    expect(find.text('With Hema HiringManager'), findsOneWidget);
    await tester.tap(find.text('Open Booking'));
    await tester.pumpAndSettle();
    expect(opened, ['p-hema']);
    expect(find.byType(MentoringCalendarScreen), findsNothing, reason: 'the sheet and the calendar close');
    expect(find.text('Open the Calendar'), findsOneWidget);
  });

  testWidgets('Open Booking on the other side\'s call opens the path that side answers', (tester) async {
    final opened = <String?>[];
    final (_, rec) = await pumpCalendar(
      tester,
      side: MentoringSide.mentor,
      onOpenOwnCall: (i) => opened.add(i.purchaseId),
    );
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('day-9')));
    await tester.pumpAndSettle();
    await tester.tap(entry('b-vivek'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Booking'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(rec.sites, ['/mentorship/my/sessions/p-vivek']);
    expect(find.byType(MentoringCalendarScreen), findsOneWidget);
  });

  testWidgets('from the mentee side, a call the member sold opens their engagements on it', (tester) async {
    final (_, rec) = await pumpCalendar(tester, side: MentoringSide.mentee, onOpenOwnCall: (_) {});
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('day-9')));
    await tester.pumpAndSettle();
    await tester.tap(entry('b-hema'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Booking'));
    await tester.pumpAndSettle();
    expect(rec.sites, [mentorSidePath(focusId: 'p-hema')]);
    expect(rec.sites.single, '/mentorship/my?tab=work&focus=p-hema');
  });

  testWidgets('Open Session: a session the member hosts opens the host\'s sheet', (tester) async {
    await pumpCalendar(tester, side: MentoringSide.mentor);
    await tester.tap(find.byKey(const ValueKey('day-12')));
    await tester.pumpAndSettle();
    await tester.tap(entry('g-energy:2'));
    await tester.pumpAndSettle();
    expect(find.text('GROUP SESSION'), findsOneWidget);
    expect(find.textContaining('Hosted by'), findsNothing);
    await tester.tap(find.text('Open Session'));
    await settle(tester);
    expect(find.byKey(const ValueKey('session-title')), findsOneWidget);
    expect(find.text('Energy Audits for Mid-Size Offices'), findsWidgets);
  });

  testWidgets('Open Session: one the member holds a seat at opens its page', (tester) async {
    await pumpCalendar(tester, side: MentoringSide.mentee);
    await tester.tap(find.byKey(const ValueKey('day-3')));
    await tester.pumpAndSettle();
    await tester.tap(entry('g-lease:1'));
    await tester.pumpAndSettle();
    expect(find.text('Hosted by Chetan CompanyAdmin'), findsOneWidget);
    await tester.tap(find.text('Open Session'));
    await settle(tester);
    expect(find.byType(GroupSessionScreen), findsOneWidget);
  });

  testWidgets('the month arrows read the month before and after', (tester) async {
    final (api, _) = await pumpCalendar(tester, side: MentoringSide.mentor);
    expect(api.queryOf('GET /mentorship/sessions'), {'from': iso(DateTime(2026, 12)), 'to': iso(DateTime(2027, 1))});
    await tester.tap(find.byTooltip('Next Month'));
    await settle(tester);
    expect(find.text('January 2027'), findsOneWidget);
    expect(api.queryOf('GET /mentorship/sessions'), {'from': iso(DateTime(2027, 1)), 'to': iso(DateTime(2027, 2))});
    await tester.tap(find.byTooltip('Previous Month'));
    await settle(tester);
    await tester.tap(find.byTooltip('Previous Month'));
    await settle(tester);
    expect(find.text('November 2026'), findsOneWidget);
    expect(api.queryOf('GET /mentor-services/bookings/range'), {
      'from': iso(DateTime(2026, 11)),
      'to': iso(DateTime(2026, 12)),
    });
  });

  testWidgets('a month that fails to load says so, with Try Again', (tester) async {
    var fail = true;
    await pumpCalendar(
      tester,
      side: MentoringSide.mentor,
      routes: {
        ...december(),
        'GET /mentorship/sessions': (_) => fail ? refuse('The calendar is resting.', status: 500) : <Object>[],
      },
    );
    expect(find.text('Unable to Load My Calendar'), findsOneWidget);
    expect(find.text('The calendar is resting.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try Again'));
    await settle(tester);
    expect(find.text('Unable to Load My Calendar'), findsNothing);
    expect(find.text('No events on this day.'), findsOneWidget);
  });

  test('the controller keeps the month and the side, and shows what the side holds', () async {
    final api = FakeApi(december());
    final c = MentoringCalendarController(repoOf(api), side: MentoringSide.mentee, now: () => designNow);
    expect(c.month, DateTime(2026, 12));
    await c.items.load();
    expect(c.shown.map((i) => i.id), ['g-lease:1', 's-chetan', 'b-vivek']);
    c.setSide(null);
    expect(c.shown, hasLength(7));
    c.setSide(MentoringSide.mentor);
    expect(c.shown.map((i) => i.id), ['g-energy:1', 's-rahul', 'b-hema', 'g-energy:2']);
    await c.goToMonth(DateTime(2027, 3, 18));
    expect(c.month, DateTime(2027, 3));
    expect(api.queryOf('GET /mentorship/sessions'), {'from': iso(DateTime(2027, 3)), 'to': iso(DateTime(2027, 4))});
    c.dispose();
  });

  // My Mentoring's Calendar for the sides a member holds (SH-4, 10 Dec 2026): the website offers its role filter only
  // to a member on both sides (`showRole = sides.length > 1`) and keeps everyone else on All.
  group('the sides a member holds', () {
    test('a member on one side has no side to choose: All, whatever the link named or a tap asks', () async {
      final api = FakeApi(december());
      final c = MentoringCalendarController(
        repoOf(api),
        side: MentoringSide.mentor,
        sides: const {MentoringSide.mentee},
        now: () => designNow,
      );
      expect((c.choosesSide, c.side), (false, null));
      c.setSide(MentoringSide.mentee);
      expect(c.side, isNull);
      await c.items.load();
      expect(c.shown, hasLength(c.items.data!.length), reason: 'every entry the month holds');
      c.dispose();
    });

    test('the controller follows the sides: a second side brings the choice and reads the month again, one going '
        'takes the choice back to All', () async {
      final api = FakeApi(december());
      final c = MentoringCalendarController(repoOf(api), sides: const {MentoringSide.mentor}, now: () => designNow);
      await c.items.load();
      var told = 0;
      c.addListener(() => told++);
      await c.setSides(const {MentoringSide.mentor});
      expect((told, api.count('GET /mentorship/sessions')), (0, 1), reason: 'the same sides change nothing');

      await c.setSides(bothMentoringSides);
      expect(c.choosesSide, isTrue);
      expect(api.count('GET /mentorship/sessions'), 2, reason: 'a side gained reads its group sessions');
      c.setSide(MentoringSide.mentee);
      expect(c.side, MentoringSide.mentee);

      await c.setSides(const {MentoringSide.mentor});
      expect((c.choosesSide, c.side), (false, null));
      expect(api.count('GET /mentorship/sessions'), 2, reason: 'a side lost needs no read');
      c.dispose();
    });

    testWidgets('the screen draws the chips only for both sides, and follows the page when its sides change', (
      tester,
    ) async {
      phone(tester, height: 2400);
      final api = FakeApi(december());
      final held = ValueNotifier<Set<MentoringSide>>(const {MentoringSide.mentor});
      addTearDown(held.dispose);
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api.client(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: Scaffold(
              body: ValueListenableBuilder<Set<MentoringSide>>(
                valueListenable: held,
                builder: (context, sides, child) => MentoringCalendarScreen(
                  embedded: true,
                  side: MentoringSide.mentor,
                  sides: sides,
                  links: LinkRecorder().links,
                  repository: repoOf(api),
                  now: () => designNow,
                ),
              ),
            ),
          ),
        ),
      );
      await settle(tester);
      expect(find.byKey(const ValueKey('calendar-side-all')), findsNothing);
      expect(entry('s-chetan'), findsOneWidget, reason: 'All, not Mentor');
      expect(entry('s-rahul'), findsOneWidget);

      held.value = bothMentoringSides;
      await settle(tester);
      expect((tone(tester, 'all'), tone(tester, 'mentor')), (ChipTone.primary, ChipTone.filled));
      expect(api.count('GET /mentorship/sessions'), 2);
      await tester.tap(find.text('Mentee'));
      await tester.pumpAndSettle();
      expect(entry('s-rahul'), findsNothing);

      held.value = const {MentoringSide.mentee};
      await settle(tester);
      expect(find.byKey(const ValueKey('calendar-side-all')), findsNothing);
      expect(entry('s-rahul'), findsOneWidget, reason: 'back on All');
      expect(entry('s-chetan'), findsOneWidget);
      expect(find.text('December 2026'), findsOneWidget, reason: 'the month it was on');
    });
  });
}
