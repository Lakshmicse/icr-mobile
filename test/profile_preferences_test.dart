import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/account_rules.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/profile/my_profile_screen.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';

/// Job Preferences and "Ready for my next role" on the person's own profile (the website's `JobPreferencesSection`,
/// its dialog, and the header's Open To, green chip and NEXT ROLE ring), against the sample repository.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  /// Everything set, ready now and seen by recruiters.
  const full = JobPreferences(
    status: 'READY_NOW',
    since: '2026-10-01T00:00:00.000Z',
    roles: ['Facility Manager', 'Site Lead'],
    locations: ['Pune', 'Mumbai'],
    relocate: true,
    workModes: ['HYBRID', 'ONSITE'],
    employmentTypes: ['FULL_TIME'],
    industries: ['FM_SERVICES'],
    functions: ['FACILITIES_OPS'],
    shift: 'DAY',
    noticePeriodDays: 30,
    expectedSalary: 1200000,
  );

  DemoAccountRepository repoWith(JobPreferences preferences) =>
      DemoAccountRepository()..profileNow = demoProfile.copyWith(preferences: preferences);

  Future<DemoAccountRepository> pump(WidgetTester tester, {DemoAccountRepository? repo}) async {
    final r = repo ?? DemoAccountRepository();
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        // The sheet's "today" is the page's clock: 26 Oct 2026.
        home: MyProfileScreen(repository: r, now: DateTime(2026, 10, 26)),
      ),
    );
    await tester.pumpAndSettle();
    return r;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final target = find.byKey(Key(key));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('sheet.save')));
    await tester.pumpAndSettle();
  }

  Future<void> pickStart(WidgetTester tester, String label) async {
    await tapKey(tester, 'prefs.start');
    final row = find.text(label).last;
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  group('the card', () {
    testWidgets('with nothing set it asks them to start, and Get Started opens the sheet', (tester) async {
      await pump(tester);
      await scrollTo(tester, find.byKey(const Key('profile.nextRole.start')));
      expect(find.text('Job Preferences'), findsOneWidget);
      expect(
        find.text(
          'Tell recruiters you are ready for your next role, and set the roles, cities and way of working you want. '
          'They also shape your “Recommended for You” jobs.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('profile.nextRole.edit')), findsNothing, reason: 'no pencil on an empty card');
      await tapKey(tester, 'profile.nextRole.start');
      expect(find.byKey(const Key('prefsSheet')), findsOneWidget);
    });

    testWidgets('while looking: the status line, then every fact in the website\'s order', (tester) async {
      await pump(tester, repo: repoWith(full));
      await scrollTo(tester, find.byKey(const Key('profile.nextRole.status')));
      expect(find.text('Ready for My Next Role'), findsOneWidget);
      expect(find.text('Ready to start now · Seen by recruiters only · Since Oct 2026'), findsOneWidget);
      final order = [
        'Roles',
        'Locations',
        'Work Mode',
        'Job Types',
        'Industry',
        'Job Functions',
        'Shift Preference',
        'Availability',
        'Expected Salary (Visible to Recruiters)',
      ];
      await tester.ensureVisible(find.text(order.last));
      await tester.pumpAndSettle();
      final tops = [for (final label in order) tester.getTopLeft(find.text(label)).dy];
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i], greaterThan(tops[i - 1]), reason: '${order[i]} comes after ${order[i - 1]}');
      }
      expect(find.text('Facility Manager'), findsOneWidget);
      expect(find.text('Pune, Mumbai · Open to relocating'), findsOneWidget);
      expect(find.text('Hybrid, On-Site'), findsOneWidget);
      expect(find.text('Full-Time'), findsOneWidget);
      expect(find.text('Facility management services'), findsOneWidget);
      expect(find.text('Facilities operations'), findsOneWidget);
      expect(find.text('Day Shift'), findsOneWidget);
      expect(find.text('Within 30 Days'), findsOneWidget);
      expect(find.text('₹12,00,000 a Year'), findsOneWidget);
      expect(find.byKey(const Key('profile.nextRole.edit')), findsOneWidget);
    });

    testWidgets('a private salary and a last working day read as such', (tester) async {
      await pump(
        tester,
        repo: repoWith(
          const JobPreferences(
            status: 'OPEN_TO_OFFERS',
            visibility: 'EVERYONE',
            lastWorkingDay: '2026-12-12',
            expectedSalary: 950000,
            showExpectedSalary: false,
          ),
        ),
      );
      await scrollTo(tester, find.text('Expected Salary (Private to You)'));
      expect(find.text('Open to the right offer · Seen by everyone'), findsOneWidget);
      expect(find.text('Serving notice. Last day 12 Dec 2026.'), findsOneWidget);
      expect(find.text('₹9,50,000 a Year'), findsOneWidget);
    });

    testWidgets('not looking with something set: only they see it, and the header has no chip', (tester) async {
      await pump(tester, repo: repoWith(const JobPreferences(roles: ['Facility Manager'])));
      expect(find.byKey(const Key('profile.nextRoleChip')), findsNothing);
      await scrollTo(tester, find.byKey(const Key('profile.nextRole.private')));
      expect(find.text('Not looking right now. Only you see these preferences.'), findsOneWidget);
      expect(find.text('Ready for My Next Role'), findsNothing);
    });
  });

  group('the header', () {
    testWidgets('Open To comes first and opens the sheet', (tester) async {
      await pump(tester);
      final openTo = tester.getTopLeft(find.byKey(const Key('profile.openTo')));
      final addSection = tester.getTopLeft(find.byKey(const Key('profile.addSection')));
      expect(openTo.dy < addSection.dy || (openTo.dy == addSection.dy && openTo.dx < addSection.dx), isTrue);
      await tapKey(tester, 'profile.openTo');
      expect(find.byKey(const Key('prefsSheet')), findsOneWidget);
      expect(find.text('Are You Looking?'), findsOneWidget);
    });

    testWidgets('no chip while nothing is set', (tester) async {
      await pump(tester);
      expect(find.byKey(const Key('profile.nextRoleChip')), findsNothing);
      expect(find.byKey(const Key('profile.nextRoleRing')), findsNothing);
    });

    testWidgets('the green chip shows while looking: status, roles and places on one line', (tester) async {
      await pump(
        tester,
        repo: repoWith(const JobPreferences(status: 'READY_NOW', roles: ['Facility Manager'], locations: ['Pune'])),
      );
      expect(find.byKey(const Key('profile.nextRoleChip')), findsOneWidget);
      expect(find.text('Ready to start now · Facility Manager · Pune'), findsOneWidget);
      await tapKey(tester, 'profile.nextRoleChip');
      expect(find.byKey(const Key('prefsSheet')), findsOneWidget);
    });

    testWidgets('the NEXT ROLE ring is on the photo only when everyone may see it', (tester) async {
      await pump(tester, repo: repoWith(const JobPreferences(status: 'READY_NOW')));
      expect(find.byKey(const Key('profile.nextRoleRing')), findsNothing, reason: 'recruiters only');
    });

    testWidgets('the ring shows for everyone', (tester) async {
      await pump(
        tester,
        repo: repoWith(const JobPreferences(status: 'READY_NOW', visibility: 'EVERYONE')),
      );
      expect(find.byKey(const Key('profile.nextRoleRing')), findsOneWidget);
      expect(find.bySemanticsLabel('Ready for their next role'), findsOneWidget);
    });
  });

  group('the sheet', () {
    testWidgets('"Who Can See It?" appears only while looking', (tester) async {
      await pump(tester);
      await tapKey(tester, 'profile.openTo');
      expect(find.text('Who Can See It?'), findsNothing);
      await tapKey(tester, 'prefs.status.READY_NOW');
      expect(find.text('Who Can See It?'), findsOneWidget);
      expect(find.text('Recruiters Only'), findsOneWidget);
      expect(find.text('This also keeps you findable in talent search.'), findsOneWidget);
      await tapKey(tester, 'prefs.status.OFF');
      expect(find.text('Who Can See It?'), findsNothing);
    });

    testWidgets('sends exactly the website\'s map: a notice period clears the last day', (tester) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.openTo');
      await tapKey(tester, 'prefs.status.READY_NOW');
      await tapKey(tester, 'prefs.visibility.EVERYONE');
      await tester.enterText(find.byKey(const Key('prefs.roles.input')), 'Facility Manager');
      await tester.pump();
      await tapKey(tester, 'prefs.roles.add');
      await tapKey(tester, 'prefs.relocate');
      await tapKey(tester, 'prefs.mode.HYBRID');
      await pickStart(tester, 'Within 30 Days');
      await tester.ensureVisible(find.byKey(const Key('prefs.salary')));
      await tester.enterText(find.byKey(const Key('prefs.salary')), '1200000');
      await tester.pump();
      await save(tester);
      expect(
        repo.sent['updateResume'],
        equals({
          'nextRoleStatus': 'READY_NOW',
          'nextRoleVisibility': 'EVERYONE',
          'desiredRoles': ['Facility Manager'],
          'desiredLocations': <String>[],
          'willingToRelocate': true,
          'desiredWorkModes': ['HYBRID'],
          'desiredEmploymentTypes': <String>[],
          'desiredIndustries': <String>[],
          'desiredFunctions': <String>[],
          'preferredShift': null,
          'lastWorkingDay': null,
          'noticePeriodDays': 30,
          'desiredSalaryMin': 1200000,
          'showExpectedSalary': true,
        }),
      );
      expect(find.text('Job preferences saved.'), findsOneWidget);
      expect(find.text('Ready to start now · Facility Manager'), findsOneWidget, reason: 'the header chip');
      expect(find.byKey(const Key('profile.nextRoleRing')), findsOneWidget);
    });

    testWidgets('serving notice sends the day and no period', (tester) async {
      final repo = await pump(
        tester,
        repo: repoWith(const JobPreferences(status: 'READY_NOW', lastWorkingDay: '2026-12-01')),
      );
      await tapKey(tester, 'profile.openTo');
      expect(find.byKey(const Key('prefs.lastDay')), findsOneWidget);
      await tapKey(tester, 'prefs.showSalary');
      await save(tester);
      expect(
        repo.sent['updateResume'],
        equals({
          'nextRoleStatus': 'READY_NOW',
          'nextRoleVisibility': 'RECRUITERS',
          'desiredRoles': <String>[],
          'desiredLocations': <String>[],
          'willingToRelocate': false,
          'desiredWorkModes': <String>[],
          'desiredEmploymentTypes': <String>[],
          'desiredIndustries': <String>[],
          'desiredFunctions': <String>[],
          'preferredShift': null,
          'lastWorkingDay': '2026-12-01',
          'desiredSalaryMin': null,
          'showExpectedSalary': false,
        }),
      );
    });

    testWidgets('serving notice asks for the last day, once Save is tried', (tester) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.openTo');
      await tapKey(tester, 'prefs.status.READY_NOW');
      await pickStart(tester, 'Serving Notice');
      expect(find.byKey(const Key('prefs.lastDay')), findsOneWidget);
      expect(find.text('Pick your last working day.'), findsNothing);
      await save(tester);
      expect(find.text('Pick your last working day.'), findsOneWidget);
      expect(repo.count('updateResume'), 0);
    });

    testWidgets('a last day more than 90 days ahead is refused', (tester) async {
      final repo = await pump(
        tester,
        repo: repoWith(const JobPreferences(status: 'READY_NOW', lastWorkingDay: '2027-03-01')),
      );
      await tapKey(tester, 'profile.openTo');
      await save(tester);
      expect(find.text('Your last working day can be at most 90 days from today.'), findsOneWidget);
      expect(repo.count('updateResume'), 0);
    });

    testWidgets('a salary that is not an amount says so at once and blocks Save', (tester) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.openTo');
      await tester.ensureVisible(find.byKey(const Key('prefs.salary')));
      await tester.enterText(find.byKey(const Key('prefs.salary')), '-5');
      await tester.pump();
      expect(find.text('Enter an amount in rupees.'), findsOneWidget);
      await save(tester);
      expect(repo.count('updateResume'), 0);
    });

    testWidgets('the API\'s refusal shows beside Save and keeps the sheet', (tester) async {
      final repo = DemoAccountRepository()
        ..failures['updateResume'] = ApiError(
          'Your last working day can be at most 90 days from today.',
          statusCode: 400,
        );
      await pump(tester, repo: repo);
      await tapKey(tester, 'profile.openTo');
      await tapKey(tester, 'prefs.status.READY_NOW');
      await save(tester);
      expect(find.text('Your last working day can be at most 90 days from today.'), findsOneWidget);
      expect(find.byKey(const Key('prefsSheet')), findsOneWidget);
    });

    testWidgets('the availability choices and "No Preference" read in one case', (tester) async {
      await pump(tester);
      await tapKey(tester, 'profile.openTo');
      expect(find.text('No preference'), findsNothing, reason: 'the same phrase is never in two cases');
      await tester.ensureVisible(find.byKey(const Key('prefs.start')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byKey(const Key('prefs.start')), matching: find.text('No Preference')),
        findsOneWidget,
      );
      await tapKey(tester, 'prefs.start');
      for (final label in [
        'No Preference',
        'Immediately',
        'Within 15 Days',
        'Within 30 Days',
        'Within 60 Days',
        'Within 90 Days',
        'Serving Notice',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      expect(find.text('Within 15 days'), findsNothing);
    });

    testWidgets('industries stop at five and functions at three', (tester) async {
      await pump(tester);
      await tapKey(tester, 'profile.openTo');
      await tapKey(tester, 'prefs.industries');
      const keys = ['CRE_SERVICES', 'FM_SERVICES', 'CORPORATE_OCCUPIER', 'DEVELOPER', 'REIT_INVESTOR'];
      for (final k in keys) {
        await tapKey(tester, 'prefs.industries.option.$k');
      }
      expect(
        tester.widget<CheckboxListTile>(find.byKey(const Key('prefs.industries.option.COWORKING'))).onChanged,
        isNull,
      );
      await tapKey(tester, 'prefs.industries.done');

      await tapKey(tester, 'prefs.functions');
      for (final k in ['FACILITIES_OPS', 'HARD_SERVICES', 'SOFT_SERVICES']) {
        await tapKey(tester, 'prefs.functions.option.$k');
      }
      expect(
        tester.widget<CheckboxListTile>(find.byKey(const Key('prefs.functions.option.PROJECT_MGMT'))).onChanged,
        isNull,
      );
      await tapKey(tester, 'prefs.functions.done');
      expect(
        find.text(
          'Commercial real estate services, Facility management services, Corporate occupier, Developer & builder, '
          'REIT & investor',
        ),
        findsOneWidget,
      );
    });
  });

  group('the career gap', () {
    // The last role ended in Dec 2024 and nothing follows it: a gap running up to today (26 Oct 2026).
    DemoAccountRepository lastRoleEnded() => DemoAccountRepository(
      experience: const [
        Experience(
          id: 'a',
          title: 'Analyst',
          organisation: 'Acme',
          startYear: 2015,
          startMonth: 1,
          endYear: 2024,
          endMonth: 12,
        ),
      ],
    );

    testWidgets('a gap running up to today offers "Ready for My Next Role", which opens the sheet', (tester) async {
      await pump(tester, repo: lastRoleEnded());
      await scrollTo(tester, find.byKey(const Key('gap.nextRole')));
      expect(find.textContaining('Present', findRichText: true), findsWidgets);
      expect(find.byKey(const Key('gap.addBreak')), findsOneWidget);
      expect(find.byKey(const Key('gap.addRole')), findsOneWidget);
      expect(find.text('Ready for My Next Role'), findsWidgets);
      await tapKey(tester, 'gap.nextRole');
      expect(find.byKey(const Key('prefsSheet')), findsOneWidget);
      expect(find.text('Are You Looking?'), findsOneWidget);
    });

    testWidgets('a gap between two roles does not offer it', (tester) async {
      await pump(
        tester,
        repo: DemoAccountRepository(
          experience: const [
            Experience(
              id: 'a',
              title: 'Analyst',
              organisation: 'Acme',
              startYear: 2015,
              startMonth: 1,
              endYear: 2018,
              endMonth: 12,
            ),
            Experience(
              id: 'b',
              title: 'Manager',
              organisation: 'Beta',
              startYear: 2020,
              startMonth: 1,
              isCurrent: true,
            ),
          ],
        ),
      );
      await scrollTo(tester, find.byKey(const Key('career.gap')));
      expect(find.byKey(const Key('gap.addBreak')), findsOneWidget);
      expect(find.byKey(const Key('gap.nextRole')), findsNothing);
    });
  });

  group('the rules', () {
    test('salary and last working day', () {
      final today = DateTime(2026, 10, 26);
      expect(preferenceProblems(salary: '', serving: false, today: today), (salary: null, lastDay: null));
      expect(preferenceProblems(salary: '12,00,000', serving: false, today: today).salary, isNull);
      expect(preferenceProblems(salary: '-5', serving: false, today: today).salary, 'Enter an amount in rupees.');
      expect(preferenceProblems(salary: '2000000000', serving: false, today: today).salary, isNotNull);
      expect(preferenceProblems(salary: '', serving: true, today: today).lastDay, 'Pick your last working day.');
      expect(
        preferenceProblems(salary: '', serving: true, lastDay: DateTime(2027, 1, 24), today: today).lastDay,
        isNull,
        reason: '90 days exactly',
      );
      expect(
        preferenceProblems(salary: '', serving: true, lastDay: DateTime(2027, 1, 25), today: today).lastDay,
        'Your last working day can be at most 90 days from today.',
      );
    });

    test('toPatch and applyPatch agree with the API', () {
      final now = DateTime(2026, 10, 26);
      final on = JobPreferences.none.applyPatch({
        'nextRoleStatus': 'READY_NOW',
        'lastWorkingDay': '2026-11-20',
      }, now: now);
      expect(on.looking, isTrue);
      expect(on.since, isNotNull, reason: 'switching on stamps since');
      expect(on.noticePeriodDays, 30, reason: '25 days ahead falls in the 30-day bucket');
      final off = on.applyPatch({'nextRoleStatus': null}, now: now);
      expect(off.looking, isFalse);
      expect(off.since, isNull);
      expect(JobPreferences.none.isEmpty, isTrue);
      expect(const JobPreferences(relocate: true).isEmpty, isFalse);
      expect(const JobPreferences(status: 'READY_NOW', visibility: 'EVERYONE').ringShown, isTrue);
      expect(const JobPreferences(status: 'READY_NOW').ringShown, isFalse);
    });
  });
}
