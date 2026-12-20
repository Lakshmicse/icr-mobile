import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/api_account_repository.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/profile/my_profile_screen.dart';
import 'package:icr_mobile/features/account/profile/profile_controller.dart';
import 'package:icr_mobile/features/account/profile/side_cards.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';

/// The person's own profile's other cards: Analytics and Performance, Recommended Mentors and AI Résumé Insights
/// (the website's `ProfileExtraCards` and `ResumeInsightsCard`), the public card's new name, and what a staff
/// account reads (nothing of these).
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  Future<DemoAccountRepository> pump(
    WidgetTester tester, {
    DemoAccountRepository? repo,
    List<String>? opened,
    double width = 390,
    double height = 844,
  }) async {
    final r = repo ?? DemoAccountRepository();
    usePhone(tester, width: width, height: height);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MyProfileScreen(repository: r, now: DateTime(2026, 10, 26), onOpenSitePage: opened?.add),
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

  Section<T> ready<T>(T value) => Section<T>()
    ..value = value
    ..loading = false;

  Widget insightsCard({required Section<bool> allowed, Section<ResumeTips>? insights, bool sells = true}) =>
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ResumeInsightsCard(
            allowed: allowed,
            insights: insights ?? Section<ResumeTips>(),
            sellsDigitalGoods: sells,
            onOpenPlans: () {},
          ),
        ),
      );

  group('Analytics and Performance', () {
    testWidgets('the two 30-day figures, private to the person', (tester) async {
      await pump(tester);
      await scrollTo(tester, find.byKey(const Key('profile.analytics')));
      expect(find.text('Analytics and Performance'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const Key('profile.analytics.views')), matching: find.text('37')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const Key('profile.analytics.search')), matching: find.text('112')),
        findsOneWidget,
      );
      expect(find.text('Profile views in 30 days'), findsOneWidget);
      expect(find.text('Search appearances in 30 days'), findsOneWidget);
    });

    testWidgets('a failed read shows nothing rather than an error', (tester) async {
      final repo = DemoAccountRepository()..failures['profilePerformance'] = ApiError('Down.', statusCode: 500);
      await pump(tester, repo: repo);
      expect(find.byKey(const Key('profile.analytics')), findsNothing);
      expect(find.text('Down.'), findsNothing);
    });

    testWidgets('large figures are grouped the Indian way', (tester) async {
      final repo = DemoAccountRepository()
        ..statsNow = const ProfileStats(profileViews30d: 123456, searchAppearances30d: 1200);
      await pump(tester, repo: repo);
      await scrollTo(tester, find.byKey(const Key('profile.analytics')));
      expect(find.text('1,23,456'), findsOneWidget);
      expect(find.text('1,200'), findsOneWidget);
    });
  });

  group('Recommended Mentors', () {
    testWidgets('three mentors, each with View Profile; Explore All Mentors at the foot', (tester) async {
      final opened = <String>[];
      await pump(tester, opened: opened);
      await scrollTo(tester, find.byKey(const Key('profile.mentors')));
      expect(find.text('Recommended Mentors'), findsOneWidget);
      expect(find.text('Industry Experts'), findsOneWidget);
      for (final id in ['mentor-anita', 'mentor-farhan', 'mentor-meera']) {
        await scrollTo(tester, find.byKey(Key('profile.mentors.row.$id')));
      }
      expect(find.text('18 yrs experience · Bengaluru · 42 sessions'), findsOneWidget);
      expect(find.text('4.8'), findsOneWidget);
      expect(find.text('Workplace strategy'), findsOneWidget);
      expect(find.text('ESG reporting'), findsNothing, reason: 'two competencies at most');
      await tapKey(tester, 'profile.mentors.view.mentor-farhan');
      await tapKey(tester, 'profile.mentors.all');
      expect(opened, ['/mentorship/mentors/mentor-farhan', '/mentorship/mentors']);
    });

    testWidgets('a long competency is cut short on a 360 x 640 phone, never overflowing the row', (tester) async {
      // Real competency labels run to 38 characters (the website's competency framework).
      const long = 'Communication & Stakeholder Management';
      const second = 'Data Analytics & Business Intelligence';
      final repo = DemoAccountRepository()
        ..mentorsNow = const [
          ProfileMentor(
            id: 'mentor-long',
            firstName: 'Kavya',
            lastName: 'Menon',
            headline: 'Head of Workplace Strategy',
            yearsExperience: 12,
            city: 'Chennai',
            competencies: [long, second],
          ),
        ];
      await pump(tester, repo: repo, width: 360, height: 640);
      await scrollTo(tester, find.byKey(const Key('profile.mentors.view.mentor-long')));
      expect(tester.takeException(), isNull);
      final row = tester.getRect(find.byKey(const Key('profile.mentors.row.mentor-long')));
      for (final label in [long, second]) {
        final text = tester.widget<Text>(find.text(label));
        expect(text.maxLines, 1, reason: label);
        expect(text.overflow, TextOverflow.ellipsis, reason: label);
        expect(tester.getRect(find.text(label)).right, lessThanOrEqualTo(row.right), reason: '$label stays in the row');
      }
    });

    testWidgets('with nobody to show the card is not there', (tester) async {
      await pump(tester, repo: DemoAccountRepository()..mentorsNow = const []);
      await scrollTo(tester, find.text('Languages'));
      expect(find.byKey(const Key('profile.mentors')), findsNothing);
      expect(find.text('Recommended Mentors'), findsNothing);
    });

    group('where they come from (the API)', () {
      Map<String, dynamic> mentor(String id) => {
        'id': id,
        'headline': 'Head of $id',
        'yearsExperience': 9,
        'city': 'Pune',
        'rating': 4.5,
        'sessionsCompleted': 3,
        'competencies': ['Energy audits'],
        'user': {'firstName': 'Test', 'lastName': id, 'avatarUrl': null},
      };

      test('smart match off: the directory\'s first, and no matched read', () async {
        final h = AccountHarness(
          routes: {
            'GET /mentorship/mentees/me/access': (_) => {
              'capabilities': {'mentorshipSmartMatch': false},
            },
            'GET /mentorship/mentors': (_) => {
              'data': [mentor('a'), mentor('b'), mentor('c'), mentor('d')],
              'meta': {'total': 4},
            },
          },
        );
        final rows = await ApiAccountRepository(api: h.client).profileMentors();
        expect(rows.map((m) => m.id), ['a', 'b', 'c']);
        expect(h.api.count('GET /mentorship/mentors/recommended'), 0);
        expect(h.api.last('GET /mentorship/mentors').query['limit'], 3);
        expect(rows.first.fullName, 'Test a');
        expect(rows.first.rating, 4.5);
      });

      test('smart match on: the matched ones', () async {
        final h = AccountHarness(
          routes: {
            'GET /mentorship/mentees/me/access': (_) => {
              'capabilities': {'mentorshipSmartMatch': true},
            },
            'GET /mentorship/mentors/recommended': (_) => [mentor('m1'), mentor('m2')],
          },
        );
        final rows = await ApiAccountRepository(api: h.client).profileMentors();
        expect(rows.map((m) => m.id), ['m1', 'm2']);
        expect(h.api.count('GET /mentorship/mentors'), 0);
      });

      test('smart match on but refused or empty: the directory\'s first', () async {
        for (final answer in <Object>[ApiReply.refusal(403, 'Upgrade to Gold.'), <Object>[]]) {
          final h = AccountHarness(
            routes: {
              'GET /mentorship/mentees/me/access': (_) => {
                'capabilities': {'mentorshipSmartMatch': true},
              },
              'GET /mentorship/mentors/recommended': (_) => answer,
              'GET /mentorship/mentors': (_) => {
                'data': [mentor('d1')],
              },
            },
          );
          final rows = await ApiAccountRepository(api: h.client).profileMentors();
          expect(rows.map((m) => m.id), ['d1']);
          expect(h.api.count('GET /mentorship/mentors/recommended'), 1);
        }
      });

      test('the access read failing still falls back to the directory', () async {
        final h = AccountHarness(
          routes: {
            'GET /mentorship/mentees/me/access': (_) => ApiReply.refusal(500, 'Down.'),
            'GET /mentorship/mentors': (_) => {
              'data': [mentor('d1')],
            },
          },
        );
        final rows = await ApiAccountRepository(api: h.client).profileMentors();
        expect(rows.single.id, 'd1');
      });
    });
  });

  group('AI Résumé Insights', () {
    testWidgets('entitled: the score and each tip', (tester) async {
      await pump(tester);
      await scrollTo(tester, find.byKey(const Key('profile.insights')));
      expect(find.text('AI Résumé Insights'), findsOneWidget);
      expect(find.text('72% Complete'), findsOneWidget);
      expect(
        find.text('Add a measurable result to your current role, such as the area you run or the cost you saved.'),
        findsOneWidget,
      );
    });

    testWidgets('entitled with nothing to improve says so', (tester) async {
      final repo = DemoAccountRepository()..insightsNow = const ResumeTips(score: 100);
      await pump(tester, repo: repo);
      await scrollTo(tester, find.byKey(const Key('profile.insights')));
      expect(find.text('100% Complete'), findsOneWidget);
      expect(find.text('Your résumé looks complete. Nice work.'), findsOneWidget);
    });

    testWidgets('not entitled: names Career Pro, which opens the plans; the insights are never read', (tester) async {
      final opened = <String>[];
      final repo = DemoAccountRepository()..insightsAllowedNow = false;
      await pump(tester, repo: repo, opened: opened);
      await scrollTo(tester, find.byKey(const Key('profile.insights.upsell')));
      expect(
        find.textContaining('Get an AI completeness score and personalised improvement tips with'),
        findsOneWidget,
      );
      expect(repo.count('resumeInsights'), 0);
      await tapKey(tester, 'profile.insights.careerPro');
      expect(opened, ['/career/plans']);
    });

    testWidgets('the insights refused with a 403 read as not entitled', (tester) async {
      final repo = DemoAccountRepository()
        ..failures['resumeInsights'] = ApiError('Upgrade to Career Pro for AI resume insights.', statusCode: 403);
      await pump(tester, repo: repo);
      await scrollTo(tester, find.byKey(const Key('profile.insights.upsell')));
      expect(find.byKey(const Key('profile.insights.score')), findsNothing);
    });

    testWidgets('a failed read hides the card', (tester) async {
      final repo = DemoAccountRepository()..failures['resumeInsights'] = ApiError('Down.', statusCode: 500);
      await pump(tester, repo: repo);
      await scrollTo(tester, find.text('Languages'));
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile.insights')), findsNothing);
    });

    testWidgets('hidden until the plan is read, and with no plan where the app sells nothing', (tester) async {
      await tester.pumpWidget(insightsCard(allowed: Section<bool>()));
      expect(find.byKey(const Key('profile.insights')), findsNothing, reason: 'the quota is still being read');
      await tester.pumpWidget(insightsCard(allowed: ready(false), sells: false));
      expect(find.byKey(const Key('profile.insights')), findsNothing, reason: 'the iOS build sells no plans');
      await tester.pumpWidget(insightsCard(allowed: ready(false)));
      expect(find.byKey(const Key('profile.insights.upsell')), findsOneWidget);
      await tester.pumpWidget(insightsCard(allowed: ready(true), insights: Section<ResumeTips>()));
      expect(find.text('Analysing your résumé…'), findsOneWidget);
    });
  });

  group('the public card and who reads what', () {
    testWidgets('the public card is "Public Profile & URL"', (tester) async {
      await pump(tester);
      await scrollTo(tester, find.byKey(const Key('profile.publicCard')));
      expect(find.text('Public Profile & URL'), findsOneWidget);
      expect(find.text('Your Public Profile'), findsNothing);
    });

    testWidgets('a person reads each card once, on arrival', (tester) async {
      final repo = await pump(tester);
      for (final call in ['libraryResumes', 'profilePerformance', 'resumeInsightsAllowed', 'resumeInsights']) {
        expect(repo.count(call), 1, reason: call);
      }
      expect(repo.count('profileMentors'), 1);
      expect(repo.count('masters'), 0, reason: 'read only when the preferences sheet opens');
    });

    testWidgets('pull to refresh reads the cards again with the profile', (tester) async {
      final repo = await pump(tester);
      await tester.fling(find.byType(ListView).first, const Offset(0, 400), 1000);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(repo.count('myProfile'), 2);
      expect(repo.count('libraryResumes'), 2);
      expect(repo.count('profileMentors'), 2);
    });

    testWidgets('ICR staff (a Learning Administrator) read none of them and see none of them', (tester) async {
      final repo = DemoAccountRepository()
        ..profileNow = MyProfile.fromJson({
          'user': {
            'id': 'staff',
            'email': 'staff@icr.example',
            'firstName': 'Staff',
            'lastName': 'Member',
            'role': 'LEARNING_ADMIN',
          },
          'resume': null,
        });
      await pump(tester, repo: repo);
      for (final call in [
        'libraryResumes',
        'profilePerformance',
        'resumeInsightsAllowed',
        'resumeInsights',
        'profileMentors',
        'masters',
      ]) {
        expect(repo.count(call), 0, reason: call);
      }
      expect(find.byKey(const Key('profile.openTo')), findsNothing);
      expect(find.byKey(const Key('profile.resumes.add')), findsNothing);
      expect(find.byKey(const Key('profile.analytics')), findsNothing);
      await tester.drag(find.byType(ListView).first, const Offset(0, -6000));
      await tester.pumpAndSettle();
      expect(find.text('Languages'), findsOneWidget, reason: 'the foot of the page');
      for (final key in ['profile.nextRole.start', 'profile.diversity.add', 'profile.mentors', 'profile.insights']) {
        expect(find.byKey(Key(key)), findsNothing, reason: key);
      }
    });
  });
}
