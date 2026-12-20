import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/members/member_career.dart';
import 'package:icr_mobile/features/account/members/member_profile_screen.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;

import 'helpers/account_harness.dart' show usePhone;
import 'helpers/fonts.dart';

/// Experience on a member's page (COMM-20): roles and career breaks in one list, newest first, and several roles in a
/// row at one company as one block with the time there, as the website's `CareerRows`.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  const dlf = LinkedCompany(id: 'co-dlf', name: 'DLF');
  final now = DateTime.utc(2026, 12, 11);

  const director = Experience(
    id: 'e1',
    title: 'Director',
    organisation: 'DLF',
    company: dlf,
    employmentType: 'FULL_TIME',
    city: 'Gurugram',
    startYear: 2021,
    startMonth: 1,
    isCurrent: true,
    description: 'Runs workplace operations across the north.',
  );
  const manager = Experience(
    id: 'e2',
    title: 'Facilities Manager',
    organisation: 'DLF Limited',
    company: dlf,
    startYear: 2019,
    startMonth: 3,
    endYear: 2021,
    endMonth: 2,
  );
  const earlier = Experience(
    id: 'e3',
    title: 'Engineer',
    organisation: 'Sodexo',
    startYear: 2015,
    startMonth: 6,
    endYear: 2019,
    endMonth: 2,
  );
  const pause = CareerBreak(
    id: 'b1',
    reason: 'CAREGIVING',
    startYear: 2019,
    startMonth: 3,
    endYear: 2019,
    endMonth: 12,
  );

  group('companyKey', () {
    test('a linked company is its page, whatever the role calls it', () {
      expect(companyKey(director), 'co-dlf');
      expect(companyKey(manager), 'co-dlf');
    });

    test('an unlinked one is its name, trimmed and in lower case', () {
      expect(companyKey(const Experience(title: 'A', organisation: '  Sodexo ', startYear: 2020)), 'sodexo');
      expect(companyKey(const Experience(title: 'B', organisation: 'SODEXO', startYear: 2020)), 'sodexo');
    });
  });

  group('the list', () {
    test('roles and breaks newest first, the open role leading', () {
      final m = MemberProfile(
        id: 'm',
        firstName: 'A',
        lastName: 'B',
        experience: const [earlier, manager, director],
        careerBreaks: const [pause],
      );
      final order = [
        for (final e in memberCareer(m))
          switch (e) {
            CareerRole(:final role) => role.id,
            CareerPause(:final pause) => pause.id,
          },
      ];
      expect(order, ['e1', 'e2', 'b1', 'e3']);
    });

    test('neighbours at one company make one block', () {
      final blocks = groupCompanyRoles(const [CareerRole(director), CareerRole(manager), CareerRole(earlier)]);
      expect(blocks.length, 2);
      expect((blocks[0] as CompanyRoles).roles.map((r) => r.id), ['e1', 'e2']);
      expect((blocks[1] as CompanyRoles).roles.single.id, 'e3');
    });

    test('a break between two roles at one company keeps them apart', () {
      final blocks = groupCompanyRoles(const [CareerRole(director), CareerPause(pause), CareerRole(manager)]);
      expect(blocks.length, 3);
      expect(blocks[1], isA<PauseBlock>());
    });
  });

  group('companyTenure', () {
    test('overlapping roles are counted once, a current one to today', () {
      // Mar 2019 to Dec 2026.
      expect(companyTenure(const [director, manager], now: now), '7 yrs 9 mos');
    });

    test('a gap between two roles is not counted', () {
      const later = Experience(
        title: 'X',
        organisation: 'Y',
        startYear: 2022,
        startMonth: 1,
        endYear: 2022,
        endMonth: 7,
      );
      const before = Experience(
        title: 'X',
        organisation: 'Y',
        startYear: 2020,
        startMonth: 1,
        endYear: 2020,
        endMonth: 4,
      );
      expect(companyTenure(const [later, before], now: now), '9 mos');
    });

    test('an end given only as a year counts to its December, never past today', () {
      const lastYear = Experience(title: 'X', organisation: 'Y', startYear: 2025, startMonth: 1, endYear: 2025);
      expect(companyTenure(const [lastYear], now: now), '11 mos');
      const thisYear = Experience(title: 'X', organisation: 'Y', startYear: 2026, startMonth: 1, endYear: 2026);
      expect(companyTenure(const [thisYear], now: DateTime.utc(2026, 6, 15)), '5 mos');
    });

    test('nothing countable is empty; under a month says so', () {
      expect(companyTenure(const [Experience(title: 'X', organisation: 'Y', startYear: 2020)], now: now), '');
      const brief = Experience(
        title: 'X',
        organisation: 'Y',
        startYear: 2024,
        startMonth: 5,
        endYear: 2024,
        endMonth: 5,
      );
      expect(companyTenure(const [brief], now: now), 'Less than a month');
    });
  });

  group('on the page', () {
    Future<List<String>> pump(WidgetTester tester, MemberProfile m) async {
      final opened = <String>[];
      final repo = DemoAccountRepository()
        ..members = {m.id: m}
        ..posts = {m.id: const []};
      usePhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: MemberProfileScreen(userId: m.id, repository: repo, now: now, onOpenCompany: opened.add),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Experience'), 250, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      return opened;
    }

    final m = MemberProfile(
      id: 'm-asha',
      firstName: 'Asha',
      lastName: 'Verma',
      experience: const [earlier, manager, director],
      careerBreaks: const [pause],
      signedIn: true,
    );

    testWidgets('the company once with its time, then each role', (tester) async {
      final opened = await pump(
        tester,
        MemberProfile(
          id: 'm-asha',
          firstName: 'Asha',
          lastName: 'Verma',
          experience: const [manager, director],
          signedIn: true,
        ),
      );
      final block = find.byKey(const Key('expGroup.e1'));
      await tester.ensureVisible(block);
      await tester.pumpAndSettle();
      expect(find.descendant(of: block, matching: find.text('DLF')), findsOneWidget);
      expect(find.descendant(of: block, matching: find.text('7 yrs 9 mos')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('exp.e1')), matching: find.text('Director')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('exp.e1')), matching: find.text('Full-Time')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const Key('exp.e1')), matching: find.text('Jan 2021 — Present · 5 yrs 11 mos')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const Key('exp.e2')), matching: find.text('Facilities Manager')),
        findsOneWidget,
      );
      expect(find.text('DLF Limited'), findsNothing, reason: 'the block names the company once');
      await tester.tap(find.byKey(const Key('expCompany.e1')));
      expect(opened, ['co-dlf']);
    });

    testWidgets('a break sits in date order, and a lone role is its own row', (tester) async {
      await pump(tester, m);
      final breakRow = find.byKey(const Key('break.b1'));
      await tester.ensureVisible(breakRow);
      await tester.pumpAndSettle();
      expect(find.descendant(of: breakRow, matching: find.text('Career break · Caring for family')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const Key('expGroup.e1')), matching: find.byKey(const Key('exp.e2'))),
        findsOneWidget,
        reason: 'the two DLF roles are neighbours: one block',
      );
      expect(find.byKey(const Key('exp.e3')), findsOneWidget);
      final y = [
        for (final k in ['expGroup.e1', 'break.b1', 'exp.e3']) tester.getTopLeft(find.byKey(Key(k))).dy,
      ];
      expect(y, orderedEquals([...y]..sort()), reason: 'newest first: DLF, the break, Sodexo');
    });

    testWidgets('only breaks still make an Experience card', (tester) async {
      await pump(
        tester,
        MemberProfile(id: 'm-b', firstName: 'B', lastName: 'C', careerBreaks: const [pause], signedIn: true),
      );
      expect(find.byKey(const Key('break.b1')), findsOneWidget);
    });
  });
}
