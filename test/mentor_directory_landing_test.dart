import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:icr_mobile/features/mentorship/demo_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/find_mentors_screen.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/mentorship/mentorship_format.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';
import 'package:icr_mobile/features/mentorship/mentorship_screen.dart';
import 'package:icr_mobile/features/mentorship/widgets/featured_sessions.dart';
import 'package:icr_mobile/features/mentorship/widgets/landing_blocks.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_card.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_save_button.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentorship_numbers.dart';
import 'package:icr_mobile/features/mentorship/widgets/programmes_row.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'mentor_directory_fakes.dart';

/// The Mentorship landing below Explore by Expertise, as the website's (`MentorshipLanding.tsx`): the second grid, the
/// numbers line, New to ICR, the banner, Featured Sessions and Cohort Programmes; and the reads that feed them.
void main() {
  setUpAll(loadAppFonts);

  // --- the reads -------------------------------------------------------------------------------------------------

  List<Map<String, dynamic>> rows(String prefix, int n) => [
    for (var i = 1; i <= n; i++) mentorRow('$prefix$i', 'Mentor', '$prefix$i'),
  ];

  Map<String, dynamic> session(
    String id, {
    int? pricePaisa,
    int? seatsLeft = 4,
    List<String> focusAreas = const [],
    String? myStatus,
  }) => {
    'id': id,
    'title': 'Session $id',
    'scheduledAt': DateTime(2025, 12, 17, 18, 30).toUtc().toIso8601String(),
    'mode': 'VIDEO',
    'seatsLeft': seatsLeft,
    'waitlistCount': 0,
    'focusAreas': focusAreas,
    'competencies': <String>[],
    'host': {'firstName': 'Asha', 'lastName': 'Rao', 'avatarUrl': null, 'companyName': 'CBRE'},
    'myStatus': myStatus,
    'pricePaisa': pricePaisa,
  };

  Map<String, Object Function(dynamic)> landingRoutes({Set<String> failing = const {}}) => {
    'GET /mentorship/mentors/facets': (_) => {
      'total': 31,
      'competencies': [
        {'label': 'Domain 1', 'count': 9},
        {'label': 'Domain 2', 'count': 5},
      ],
    },
    'GET /mentorship/mentors/saved/ids': (_) => {'ids': <String>[]},
    'GET /mentorship/mentors': (o) {
      final sort = (o as dynamic).queryParameters['sortBy'] as String?;
      if (sort == 'createdAt' && failing.contains('newest')) return (500, '{"message":"Down"}');
      final prefix = switch (sort) {
        'sessionsCompleted' => 's',
        'createdAt' => 'n',
        _ => 'r',
      };
      // The newest read repeats one of the top rated, which New to ICR must not show again.
      final data = [if (sort == 'createdAt') mentorRow('r1', 'Mentor', 'r1'), ...rows(prefix, 10)];
      return {
        'data': data,
        'meta': {'total': 48, 'hasNext': true},
      };
    },
    'GET /mentorship/public-stats': (_) => failing.contains('stats')
        ? (500, '{"message":"Down"}')
        : {'listedMentors': 31, 'competencies': 12, 'cities': 0, 'mentorshipsCompleted': 140},
    'GET /mentorship/programmes': (_) => failing.contains('programmes')
        ? (500, '{"message":"Down"}')
        : {
            'data': [
              for (var i = 1; i <= 7; i++)
                {'id': 'p$i', 'slug': 'cohort-$i', 'name': 'Cohort $i', 'enrolmentCount': 3, 'organiser': null},
            ],
          },
    'GET /mentorship/group-sessions': (_) => failing.contains('sessions')
        ? (500, '{"message":"Down"}')
        : {
            'data': [session('g1', pricePaisa: 99900), session('g2', seatsLeft: 1)],
            'meta': {},
          },
  };

  group('the reads', () {
    test('New to ICR, the numbers, the sessions and the programmes, as the website asks them', () async {
      final api = DirectoryApi(landingRoutes());
      final o = await directoryRepo(api).overview();

      final mentorReads = api.queriesOf('GET /mentorship/mentors');
      expect(
        mentorReads.map((q) => (q['sortBy'], q['limit'], q['competencies'])),
        containsAll([('rating', 48, 'Domain 1'), ('sessionsCompleted', 24, 'Domain 1'), ('createdAt', 24, 'Domain 1')]),
      );
      final sessions = api.queryOf('GET /mentorship/group-sessions')!;
      expect(sessions['limit'], 8);
      expect(sessions['availableOnly'], true);
      expect(sessions['sortDir'], 'asc');
      final programmes = api.queryOf('GET /mentorship/programmes')!;
      expect(programmes['status'], 'OPEN');
      expect(programmes['limit'], 6);
      expect(api.asked('GET /mentorship/public-stats'), isTrue);
      expect(api.askedUnder('/mentor-services/mentors/'), isFalse);

      expect(o.shelves.map((s) => s.key), ['network', 'network-2', 'newest']);
      final newest = o.newest!;
      expect(newest.title, 'New to ICR');
      expect(newest.lead, 'Recently listed mentors, taking on their first mentees.');
      expect(newest.sort, MentorSort.createdAt);
      expect(newest.mentors.map((m) => m.id), isNot(contains('r1')), reason: 'already in the first grid');
      expect(newest.mentors.length, lessThanOrEqualTo(8));
      expect(o.shelves[1].sort, MentorSort.sessionsCompleted);

      expect(o.numbers!.shown, [(31, 'Mentors'), (140, 'Mentorships Completed'), (12, 'Domains')]);
      expect(o.cohorts.map((c) => c.link), [for (var i = 1; i <= 6; i++) '/mentorship/programmes/cohort-$i']);
      expect(o.sessions.map((s) => (s.kicker, s.action)), [
        ('PAID MASTERCLASS', SessionAction.reserveSeat),
        ('VIDEO CALL CLINIC', SessionAction.registerFree),
      ]);
      expect(o.sessions.first.when, 'WED, 17 DEC, 6:30 PM · 4 SEATS LEFT');
      expect(o.sessions.last.when, 'WED, 17 DEC, 6:30 PM · 1 SEAT LEFT');
      expect(o.sessions.first.host, 'Asha Rao · CBRE');
      expect(o.sessions.first.path, '/mentorship/groups/g1');
    });

    for (final failing in ['newest', 'stats', 'sessions', 'programmes']) {
      test('$failing failing leaves out only its block', () async {
        final o = await directoryRepo(DirectoryApi(landingRoutes(failing: {failing}))).overview();
        expect(o.shelves.where((s) => s.key != 'newest'), hasLength(2));
        expect(o.newest == null, failing == 'newest');
        expect(o.numbers == null, failing == 'stats');
        expect(o.sessions.isEmpty, failing == 'sessions');
        expect(o.cohorts.isEmpty, failing == 'programmes');
        // The banner counts the mentors when it can.
        expect(o.banner, isNotNull);
      });
    }

    test('an odd session or programme row leaves out only itself', () async {
      final routes = landingRoutes()
        ..['GET /mentorship/group-sessions'] = ((_) => {
          'data': [
            {'id': 's1', 'scheduledAt': 123},
            {'id': 's2', 'scheduledAt': '2025-12-17T13:00:00Z', 'title': 7, 'host': 'Asha'},
            'not a session',
          ],
          'meta': {},
        })
        ..['GET /mentorship/programmes'] = ((_) => {
          'data': [
            'not a programme',
            {'id': 'p1', 'slug': 'cohort-1', 'name': 'Cohort 1', 'enrolmentCount': 3, 'organiser': null},
          ],
        });
      final o = await directoryRepo(DirectoryApi(routes)).overview();
      expect(o.sessions, isEmpty);
      expect(o.cohorts.map((c) => c.link), ['/mentorship/programmes/cohort-1']);
      expect(o.shelves.map((s) => s.key), ['network', 'network-2', 'newest']);
      expect(o.numbers, isNotNull);
    });
  });

  group('the session rules', () {
    test('the kicker: paid, then the focus area, then the competency, then the mode\'s clinic', () {
      expect(sessionKicker(pricePaisa: 99900, focusAreas: ['Interviews'], modeWords: 'Video Call'), 'PAID MASTERCLASS');
      expect(
        sessionKicker(focusAreas: ['Career growth'], competencies: ['HVAC'], modeWords: 'Video Call'),
        'CAREER GROWTH',
      );
      expect(sessionKicker(competencies: ['Energy Management'], modeWords: 'Phone'), 'ENERGY MANAGEMENT');
      expect(sessionKicker(modeWords: 'Video Call'), 'VIDEO CALL CLINIC');
    });

    test('the button: registered, full, priced, free', () {
      expect(sessionAction(pricePaisa: 99900, seatsLeft: 4), SessionAction.reserveSeat);
      expect(sessionAction(seatsLeft: 4), SessionAction.registerFree);
      expect(sessionAction(seatsLeft: null), SessionAction.registerFree);
      expect(sessionAction(seatsLeft: 0), SessionAction.joinWaitlist);
      expect(sessionAction(seatsLeft: 0, pricePaisa: 99900), SessionAction.full);
      expect(sessionAction(myStatus: 'REGISTERED', seatsLeft: 0, pricePaisa: 99900), SessionAction.viewSession);
      expect(SessionAction.values.map((a) => a.label), [
        'View Session',
        'Join Waitlist',
        'Full',
        'Reserve a Seat',
        'Register Free',
      ]);
    });

    test('the when line, with the seats left', () {
      final at = DateTime(2025, 12, 17, 18, 30);
      expect(sessionWhen(at, seatsLeft: 4), 'WED, 17 DEC, 6:30 PM · 4 SEATS LEFT');
      expect(sessionWhen(at, seatsLeft: 1), 'WED, 17 DEC, 6:30 PM · 1 SEAT LEFT');
      expect(sessionWhen(at, seatsLeft: 0), 'WED, 17 DEC, 6:30 PM');
      expect(sessionWhen(at), 'WED, 17 DEC, 6:30 PM');
      expect(sessionWhen(DateTime(2026, 1, 5, 0, 5)), 'MON, 5 JAN, 12:05 AM');
      expect(sessionWhen(DateTime(2026, 1, 5, 12, 0)), 'MON, 5 JAN, 12:00 PM');
    });
  });

  group('the numbers', () {
    test('a zero is left out, and with every figure zero there are none', () {
      expect(const MentorshipNumbers(mentors: 48, cities: 12).shown, [(48, 'Mentors'), (12, 'Cities')]);
      expect(const MentorshipNumbers().shown, isEmpty);
    });

    testWidgets('one line of figures named for screen readers; none at all when every figure is zero', (tester) async {
      windowOf(tester, const Size(390, 400));
      Future<void> pump(MentorshipNumbers? n) => tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: MentorshipNumbersLine(numbers: n)),
        ),
      );
      await pump(const MentorshipNumbers(mentors: 1200, mentorshipsCompleted: 0, domains: 15, cities: 12));
      expect(find.bySemanticsLabel('ICR Mentorship in Numbers'), findsOneWidget);
      for (final t in ['1,200', 'Mentors', '15', 'Domains', '12', 'Cities']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('Mentorships Completed'), findsNothing);
      final tops = {
        for (final t in ['1,200', '15', '12']) tester.getTopLeft(find.text(t)).dy,
      };
      expect(tops, hasLength(1), reason: 'one row');

      await pump(const MentorshipNumbers());
      expect(find.bySemanticsLabel('ICR Mentorship in Numbers'), findsNothing);
      expect(find.byKey(const ValueKey('mentorship-numbers')), findsNothing);
      await pump(null);
      expect(find.byKey(const ValueKey('mentorship-numbers')), findsNothing);
    });
  });

  // --- the screen ------------------------------------------------------------------------------------------------

  Future<MentorshipController> pumpLanding(
    WidgetTester tester,
    RecordingDirectory repo,
    SiteCalls calls, {
    double height = 7000,
  }) async {
    windowOf(tester, Size(390, height));
    final mentorship = MentorshipController(repo);
    await tester.runAsync(mentorship.start);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: ChangeNotifierProvider.value(
          value: mentorship,
          child: MentorshipScreen(
            onBack: () {},
            onOpenMentor: calls.openMentor,
            viewer: DemoFeedRepository.me,
            onAccount: () {},
            openSite: calls.openSite,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return mentorship;
  }

  group('the landing', () {
    testWidgets('runs grid 2, the numbers, New to ICR, the banner, Featured Sessions, then Cohort Programmes', (
      tester,
    ) async {
      await pumpLanding(tester, RecordingDirectory(), SiteCalls());
      double top(Finder f) {
        expect(f, findsWidgets);
        return tester.getTopLeft(f.first).dy;
      }

      final order = [
        top(find.byKey(const ValueKey('view-more-network-2'))),
        top(find.byKey(const ValueKey('mentorship-numbers'))),
        top(find.text('New to ICR')),
        top(find.byType(BecomeMentorBanner)),
        top(find.text('Featured Sessions')),
        top(find.text('Cohort Programmes')),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(order[i], greaterThan(order[i - 1]), reason: 'block $i');
      }
      expect(find.text('Recently listed mentors, taking on their first mentees.'), findsOneWidget);
      expect(find.text('Featured Advisory Sessions'), findsNothing);
      expect(find.bySemanticsLabel('ICR Mentorship in Numbers'), findsOneWidget);
      expect(find.text('Mentorships Completed'), findsOneWidget);
    });

    testWidgets('the landing\'s cards carry the ribbon and the standing line but no heart', (tester) async {
      await pumpLanding(tester, RecordingDirectory(), SiteCalls());
      expect(find.byKey(const ValueKey('mentor-card-standing')), findsWidgets);
      expect(find.text('FEATURED'), findsWidgets);
      expect(find.text('TOP MENTOR'), findsWidgets);
      expect(find.byType(MentorSaveButton), findsNothing);
      expect(find.byType(MentorCard), findsWidgets);
    });

    testWidgets('New to ICR\'s View More opens Find Mentors on Newest, in the lit domain', (tester) async {
      final repo = RecordingDirectory();
      await pumpLanding(tester, repo, SiteCalls());
      await tester.tap(find.byKey(const ValueKey('view-more-newest')));
      await tester.pumpAndSettle();
      expect(find.byType(FindMentorsScreen), findsOneWidget);
      expect(repo.last.sort, MentorSort.createdAt);
      expect(repo.last.category, 'Operations & FM');
      expect(find.text('Newest'), findsOneWidget);
    });

    testWidgets('the second grid\'s View More opens it on Most Sessions, in the lit domain', (tester) async {
      final repo = RecordingDirectory();
      await pumpLanding(tester, repo, SiteCalls());
      await tester.tap(find.byKey(const ValueKey('view-more-network-2')));
      await tester.pumpAndSettle();
      expect(repo.last.sort, MentorSort.sessionsCompleted);
      expect(repo.last.category, 'Operations & FM');
    });

    testWidgets('the first grid\'s View More keeps Recommended', (tester) async {
      final repo = RecordingDirectory();
      await pumpLanding(tester, repo, SiteCalls());
      await tester.tap(find.byKey(const ValueKey('view-more-network')));
      await tester.pumpAndSettle();
      expect(repo.last.sort, MentorSort.rating);
      expect(repo.last.category, 'Operations & FM');
    });

    testWidgets('a session row and its button open the session; View More opens every session', (tester) async {
      final calls = SiteCalls();
      await pumpLanding(tester, RecordingDirectory(), calls);
      final rows = find.descendant(of: find.byType(FeaturedSessions), matching: find.text('Reserve a Seat'));
      expect(rows, findsOneWidget);
      expect(find.text('Register Free'), findsOneWidget);
      expect(find.text('Join Waitlist'), findsOneWidget);
      expect(find.text('WED, 16 DEC, 6:30 PM · 4 SEATS LEFT'), findsOneWidget);

      await tester.tap(find.text('Reserve a Seat'));
      await tester.tap(find.text(DemoMentorshipRepository.sessions[1].title));
      await tester.tap(find.byKey(const ValueKey('featured-sessions-more')));
      await tester.pumpAndSettle();
      expect(calls.sites, [
        '/mentorship/groups/${DemoMentorshipRepository.sessions[0].id}',
        '/mentorship/groups/${DemoMentorshipRepository.sessions[1].id}',
        '/mentorship/groups',
      ]);
    });

    testWidgets('the programmes swipe sideways, each opening its page; View More opens every programme', (
      tester,
    ) async {
      final calls = SiteCalls();
      await pumpLanding(tester, RecordingDirectory(), calls);
      expect(find.text(programmesLead), findsOneWidget);
      final row = find.byKey(const ValueKey('cohort-programmes-row'));
      expect(row, findsOneWidget);
      final cards = find.descendant(of: row, matching: find.byType(CohortCard));
      expect(cards, findsNWidgets(2));
      // Each narrower than the screen, so the next one peeks in.
      expect(tester.getSize(cards.first).width, closeTo(390 - programmesPeek, 0.5));

      await tester.tap(find.descendant(of: cards.first, matching: find.text('Learn More')));
      await tester.drag(row, const Offset(-300, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: cards.last, matching: find.text('Learn More')));
      await tester.tap(find.byKey(const ValueKey('cohort-programmes-more')));
      await tester.pumpAndSettle();
      expect(calls.sites, [
        DemoMentorshipRepository.cohorts[0].link,
        DemoMentorshipRepository.cohorts[1].link,
        '/mentorship/programmes',
      ]);
    });

    testWidgets('one programme stands full width', (tester) async {
      final one = _Shaped(cohorts: [DemoMentorshipRepository.cohorts.first]);
      await pumpLanding(tester, one, SiteCalls());
      expect(find.text('Cohort Programmes'), findsOneWidget);
      expect(find.byKey(const ValueKey('cohort-programmes-row')), findsNothing);
      expect(tester.getSize(find.byType(CohortCard)).width, 390);
    });

    testWidgets('with no programmes and no sessions neither section is drawn', (tester) async {
      await pumpLanding(tester, _Shaped(cohorts: const [], sessions: const []), SiteCalls());
      expect(find.text('Cohort Programmes'), findsNothing);
      expect(find.text('Featured Sessions'), findsNothing);
      expect(find.byType(CohortCard), findsNothing);
    });
  });
}

/// The demo, with its programmes and sessions replaced.
class _Shaped extends RecordingDirectory {
  _Shaped({required this.cohorts, this.sessions});

  final List<MentorCohort> cohorts;
  final List<FeaturedSession>? sessions;

  @override
  Future<MentorshipOverview> overview({String? category}) async {
    final o = await super.overview(category: category);
    return MentorshipOverview(
      categories: o.categories,
      selectedCategory: o.selectedCategory,
      domainsBadge: o.domainsBadge,
      domains: o.domains,
      companies: o.companies,
      shelves: o.shelves,
      topics: o.topics,
      banner: o.banner,
      cohorts: cohorts,
      sessions: sessions ?? o.sessions,
      numbers: o.numbers,
    );
  }
}
