import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/account_rules.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/profile/my_profile_screen.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show AccountButton, CoverBand;

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';

/// Diversity and Inclusion on the person's own profile: the private declaration (the website's `DiversitySection`
/// and `DiversityDialog`), against the sample repository, which keeps the API's lock and stamps.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  DemoAccountRepository repoWith(DiversityDeclaration declaration) =>
      DemoAccountRepository()..profileNow = demoProfile.copyWith(declaration: declaration);

  Future<DemoAccountRepository> pump(WidgetTester tester, {DemoAccountRepository? repo, List<String>? tickets}) async {
    final r = repo ?? DemoAccountRepository();
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MyProfileScreen(
          repository: r,
          now: DateTime(2026, 10, 26),
          raiseTicket: (context, {required category, required subject}) async => tickets?.add('$category|$subject'),
        ),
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

  Future<void> openSheet(WidgetTester tester, {required bool empty}) async {
    final key = empty ? 'profile.diversity.add' : 'profile.diversity.edit';
    await scrollTo(tester, find.byKey(Key(key)));
    await tapKey(tester, key);
    expect(find.byKey(const Key('diversitySheet')), findsOneWidget);
  }

  bool saveEnabled(WidgetTester tester) =>
      tester.widget<AccountButton>(find.byKey(const Key('sheet.save'))).onPressed != null;

  group('the card', () {
    testWidgets('with nothing declared it says what it is for and offers Add a Declaration', (tester) async {
      await pump(tester);
      await scrollTo(tester, find.byKey(const Key('profile.diversity.add')));
      expect(find.text('Diversity and Inclusion'), findsOneWidget);
      expect(
        find.text(
          'Optional. A few job openings are for a certain group or gender. Declaring here lets you apply to them '
          'without being asked each time.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('profile.diversity.edit')), findsNothing);
    });

    testWidgets('declared: the gender, each group and when it was last confirmed', (tester) async {
      await pump(
        tester,
        repo: repoWith(
          const DiversityDeclaration(
            gender: 'WOMAN',
            groups: ['WOMEN', 'WOMEN_RETURNING'],
            genderDeclaredAt: '2026-08-01T10:00:00.000Z',
            groupsDeclaredAt: '2026-09-03T10:00:00.000Z',
          ),
        ),
      );
      await scrollTo(tester, find.text('Gender: Female'));
      expect(find.text('Women'), findsOneWidget);
      expect(find.text('Women Returning to Work'), findsOneWidget);
      expect(find.text('Last confirmed 3 Sep 2026.'), findsOneWidget, reason: 'the newer of the two stamps');
      expect(find.byKey(const Key('profile.diversity.edit')), findsOneWidget);
    });
  });

  group('the sheet', () {
    testWidgets('a locked gender is shown, not chosen, and Contact ICR Support raises the request', (tester) async {
      final tickets = <String>[];
      await pump(
        tester,
        repo: repoWith(const DiversityDeclaration(gender: 'WOMAN', genderDeclaredAt: '2026-08-01T10:00:00.000Z')),
        tickets: tickets,
      );
      await openSheet(tester, empty: false);
      expect(find.byKey(const Key('diversity.locked')), findsOneWidget);
      expect(
        find.text(
          'Your gender cannot be changed here once it is set, so roles open to one gender stay fair to everyone. '
          'If it is wrong, contact ICR support.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('diversity.gender.MAN')), findsNothing);
      expect(find.byType(RadioListTile<String>), findsNothing);
      await tapKey(tester, 'profile.diversity.support');
      expect(tickets, ['OTHER|Correct the gender on my profile']);
    });

    testWidgets('Male with a women\'s group cannot be saved', (tester) async {
      await pump(tester);
      await openSheet(tester, empty: true);
      await tapKey(tester, 'diversity.gender.MAN');
      await tapKey(tester, 'diversity.group.WOMEN');
      expect(
        find.text('“Women” and “Women Returning to Work” do not go with the gender Male. Change one of them.'),
        findsOneWidget,
      );
      expect(saveEnabled(tester), isFalse);
    });

    testWidgets('a women\'s group added with no gender asks for the gender first', (tester) async {
      await pump(tester);
      await openSheet(tester, empty: true);
      await tapKey(tester, 'diversity.group.WOMEN_RETURNING');
      expect(
        find.text('To declare “Women” or “Women Returning to Work”, first set your gender to Female or Non-Binary.'),
        findsOneWidget,
      );
      expect(saveEnabled(tester), isFalse);
      await tapKey(tester, 'diversity.gender.NON_BINARY');
      expect(find.byKey(const Key('diversity.problem')), findsNothing);
      expect(saveEnabled(tester), isTrue);
    });

    testWidgets('a women\'s group held from before with no gender may stay', (tester) async {
      final repo = await pump(tester, repo: repoWith(const DiversityDeclaration(groups: ['WOMEN'])));
      await openSheet(tester, empty: false);
      expect(find.byKey(const Key('diversity.problem')), findsNothing);
      await tapKey(tester, 'diversity.group.LGBTQ');
      expect(find.byKey(const Key('diversity.problem')), findsNothing);
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(repo.sent['updateMe'], {
        'diversityIdentities': ['WOMEN', 'LGBTQ'],
      });
    });

    testWidgets('only the half that changed is sent, then the card reads it', (tester) async {
      final repo = await pump(
        tester,
        repo: repoWith(const DiversityDeclaration(gender: 'PREFER_NOT_TO_SAY', genderDeclaredAt: '2026-08-01')),
      );
      await openSheet(tester, empty: false);
      await tapKey(tester, 'diversity.group.EX_DEFENCE');
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(repo.sent['updateMe'], {
        'diversityIdentities': ['EX_DEFENCE'],
      });
      expect(find.text('Declaration saved.'), findsOneWidget);
      expect(find.text('Ex-Defence Personnel'), findsOneWidget);
    });

    testWidgets('setting the gender sends the gender alone', (tester) async {
      final repo = await pump(tester);
      await openSheet(tester, empty: true);
      await tapKey(tester, 'diversity.gender.WOMAN');
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(repo.sent['updateMe'], {'gender': 'WOMAN'});
      expect(find.text('Gender: Female'), findsOneWidget);
    });

    testWidgets('the API\'s refusal of a locked gender shows beside Save', (tester) async {
      final repo = DemoAccountRepository()
        ..failures['updateMe'] = ApiError(
          'Your gender can’t be changed once it is set. If it is wrong, contact ICR support.',
          statusCode: 400,
        );
      await pump(tester, repo: repo);
      await openSheet(tester, empty: true);
      await tapKey(tester, 'diversity.gender.MAN');
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(
        find.text('Your gender can’t be changed once it is set. If it is wrong, contact ICR support.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('diversitySheet')), findsOneWidget);
    });
  });

  group('the rules', () {
    test('locked genders and the two contradictions', () {
      expect(genderIsLocked('WOMAN'), isTrue);
      expect(genderIsLocked('NON_BINARY'), isTrue);
      expect(genderIsLocked('PREFER_NOT_TO_SAY'), isFalse);
      expect(genderIsLocked(null), isFalse);
      expect(diversityProblem('MAN', ['WOMEN'], const []), contains('do not go with the gender Male'));
      expect(diversityProblem(null, ['WOMEN'], const []), contains('first set your gender'));
      expect(diversityProblem('PREFER_NOT_TO_SAY', ['WOMEN'], const ['WOMEN']), isNull);
      expect(diversityProblem('WOMAN', ['WOMEN', 'WOMEN_RETURNING'], const []), isNull);
      expect(diversityProblem('MAN', ['EX_DEFENCE'], const []), isNull);
    });

    test('the demo locks a set gender and stamps each half sent, as the API does', () async {
      final repo = repoWith(const DiversityDeclaration(gender: 'MAN'));
      await expectLater(repo.updateMe({'gender': 'WOMAN'}), throwsA(isA<ApiError>()));
      final same = await repo.updateMe({
        'gender': 'MAN',
        'diversityIdentities': ['EX_DEFENCE'],
      });
      expect(same.declaration.gender, 'MAN');
      expect(same.declaration.groups, ['EX_DEFENCE']);
      expect(same.declaration.groupsDeclaredAt, isNotNull);
    });
  });
}
