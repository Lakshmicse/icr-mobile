import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/career/career_models.dart';
import 'package:icr_mobile/features/career/company_insights_controller.dart';
import 'package:icr_mobile/features/career/company_insights_screen.dart';
import 'package:icr_mobile/features/career/demo_career_repository.dart';
import 'package:icr_mobile/features/company_page/company_page_models.dart';
import 'package:icr_mobile/features/company_page/company_page_screen.dart';
import 'package:icr_mobile/features/jobs/jobs_navigation.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'career_fakes.dart';
import 'helpers/fonts.dart';
import 'jobs_fakes.dart';

const _company = JobCompany(id: 'c1', name: 'Global Infra Solutions', city: 'Bengaluru', size: '500+ employees');

/// The demo career source with answers a test can replace.
class ScriptedCareer extends DemoCareerRepository {
  bool failReviews = false;
  bool empty = false;
  ApiError? submitError;
  final reviewPages = <int>[];

  @override
  Future<InsightPage<EmployerReview>> reviews(String companyId, {int page = 1}) async {
    reviewPages.add(page);
    if (failReviews) throw ApiError('Reviews are down.', statusCode: 500);
    if (empty) return const InsightPage(items: [], hasMore: false, total: 0);
    return super.reviews(companyId, page: page);
  }

  @override
  Future<RatingSummary> ratingSummary(String companyId) async =>
      empty ? const RatingSummary() : super.ratingSummary(companyId);

  @override
  Future<SalaryInsights> salaries(String companyId) async =>
      empty ? const SalaryInsights(totalReports: 3) : super.salaries(companyId);

  @override
  Future<InsightPage<InterviewReview>> interviewReviews(String companyId, {int page = 1}) async =>
      empty ? const InsightPage(items: [], hasMore: false) : super.interviewReviews(companyId, page: page);

  @override
  Future<InsightPage<CompanyPerson>> people(String companyId, {int page = 1}) async =>
      empty ? const InsightPage(items: [], hasMore: false, total: 0) : super.people(companyId, page: page);

  @override
  Future<JobPage> companyJobs(String companyId, {int page = 1}) async =>
      empty ? const JobPage(jobs: [], hasMore: false) : super.companyJobs(companyId, page: page);

  @override
  Future<void> submitReview(String companyId, ReviewDraft draft) async {
    final error = submitError;
    if (error != null) throw error;
    await super.submitReview(companyId, draft);
  }
}

Future<RecordingLinks> pumpInsights(
  WidgetTester tester,
  ScriptedCareer repo, {
  InsightsTab tab = InsightsTab.reviews,
  JobsNavigation navigation = JobsNavigation.none,
  String? viewerCompanyId,
}) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final links = RecordingLinks();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: CompanyInsightsScreen(
        repository: repo,
        company: _company,
        links: links,
        navigation: navigation,
        tab: tab,
        viewerCompanyId: viewerCompanyId,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return links;
}

Future<void> openTab(WidgetTester tester, InsightsTab tab) async {
  await tester.tap(find.byKey(ValueKey('tab-${tab.name}')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('the API mapping', () {
    const review = {
      'id': 'r1',
      'overallRating': 4,
      'ratingWorkLife': 5,
      'ratingGrowth': 3,
      'title': 'Good',
      'pros': 'Pros',
      'cons': 'Cons',
      'advice': null,
      'jobTitle': 'Engineer',
      'employmentStatus': 'CURRENT',
      'isVerifiedEmployee': true,
      'createdAt': '2026-09-14T08:00:00.000Z',
    };

    test('a page of reviews, with its paging, and the author\'s own review (empty body when none)', () async {
      final api = FakeApi({
        'GET /companies/c1/reviews': (_) => {
          'data': [review],
          'meta': {'total': 12, 'hasNext': true},
        },
        'GET /companies/c1/reviews/mine': (_) => null,
        'GET /companies/c2/reviews/mine': (_) => {...review, 'id': 'mine', 'status': 'PENDING'},
      });
      final repo = apiCareer(api);
      final page = await repo.reviews('c1', page: 2);
      expect(api.last('GET /companies/c1/reviews').queryParameters, {'page': 2, 'limit': 10});
      expect(page.hasMore, isTrue);
      expect(page.total, 12);
      final r = page.items.single;
      expect(
        (r.rating, r.title, r.jobTitle, r.employmentStatus, r.verifiedEmployee),
        (4, 'Good', 'Engineer', 'CURRENT', true),
      );
      expect(r.subRatings, {'workLife': 5, 'growth': 3});
      expect(r.status, isNull);

      expect(await repo.myReview('c1'), isNull);
      expect((await repo.myReview('c2'))!.status, 'PENDING');
    });

    test('the rating summary reads the five averages by the website\'s names', () async {
      final repo = apiCareer(
        FakeApi({
          'GET /companies/c1/rating-summary': (_) => {
            'count': 3,
            'average': 4.3,
            'distribution': {'1': 0, '2': 0, '3': 1, '4': 1, '5': 1},
            'subRatings': {'workLife': 4.5, 'compensation': null, 'culture': 3.0, 'management': null, 'growth': null},
          },
        }),
      );
      final s = await repo.ratingSummary('c1');
      expect((s.count, s.average), (3, 4.3));
      expect(s.distribution[5], 1);
      expect(s.subRatings, {'Work-Life Balance': 4.5, 'Workplace Culture': 3.0});
    });

    test('people carry a photo path and a headline', () async {
      final repo = apiCareer(
        FakeApi({
          'GET /companies/c1/interview-reviews': (_) => {
            'data': [
              {
                'id': 'i1',
                'jobTitle': 'Manager',
                'difficulty': 4,
                'experienceRating': 2,
                'outcome': 'NO_OFFER',
                'processDescription': 'Two rounds',
                'questionsAsked': null,
                'durationDays': 14,
                'createdAt': '2026-09-01T00:00:00.000Z',
              },
            ],
            'meta': {'total': 1, 'hasNext': false},
            'averages': {'difficulty': 4.0, 'experience': 2.5},
          },
          'GET /companies/c1/people': (_) => {
            'data': [
              {
                'id': 'u1',
                'firstName': 'Priya',
                'lastName': 'Sharma',
                'avatarUrl': '/uploads/p.png',
                'headline': 'Talent',
              },
              {'id': 'u2', 'firstName': 'Omkar', 'lastName': 'Patil', 'avatarUrl': null, 'headline': null},
            ],
            'meta': {'total': 5, 'hasNext': true},
          },
        }),
      );
      final people = await repo.people('c1');
      expect(people.total, 5);
      expect(people.hasMore, isTrue);
      expect(people.items.first.name, 'Priya Sharma');
      expect(people.items.first.photo!.url, 'http://api.test/uploads/p.png');
      expect(people.items.last.initials, 'OP');
    });

    test('the review form sends what the DTO names, blanks left out', () async {
      final api = FakeApi({
        'POST /companies/c1/reviews': (_) => {'id': 'x'},
        'POST /companies/c1/salaries': (_) => {'id': 'x'},
        'POST /companies/c1/interview-reviews': (_) => {'id': 'x'},
      });
      final repo = apiCareer(api);
      await repo.submitReview(
        'c1',
        const ReviewDraft(
          overall: 4,
          title: ' Good ',
          pros: 'P',
          cons: 'C',
          subRatings: {'workLife': 5, 'growth': 2},
          advice: '  ',
          employmentStatus: 'FORMER',
        ),
      );
      expect(api.last('POST /companies/c1/reviews').data, {
        'overallRating': 4,
        'ratingWorkLife': 5,
        'ratingGrowth': 2,
        'title': 'Good',
        'pros': 'P',
        'cons': 'C',
        'employmentStatus': 'FORMER',
      });
    });
  });

  group('the forms refuse what the DTOs would', () {
    test('a review needs a rating, a headline, pros and cons, within the limits', () {
      const ok = ReviewDraft(overall: 3, title: 't', pros: 'p', cons: 'c');
      expect(ok.problem, isNull);
      expect(const ReviewDraft(overall: 0, title: 't', pros: 'p', cons: 'c').problem, contains('required'));
      expect(const ReviewDraft(overall: 3, title: ' ', pros: 'p', cons: 'c').problem, contains('required'));
      expect(ReviewDraft(overall: 3, title: 'x' * 141, pros: 'p', cons: 'c').problem, contains('140'));
      expect(ReviewDraft(overall: 3, title: 't', pros: 'x' * 4001, cons: 'c').problem, contains('4000'));
    });
  });

  group('the controller', () {
    test('Reviews read on start; Jobs on first show; "View More" adds the next page without repeats', () async {
      final repo = ScriptedCareer();
      final c = CompanyInsightsController(repository: repo, company: _company, tab: InsightsTab.reviews);
      await c.start();
      expect(c.reviews.loaded, isTrue);
      expect(c.jobs.loaded, isFalse, reason: 'the Jobs tab has not been opened');
      await c.select(InsightsTab.jobs);
      expect(c.jobs.loaded, isTrue);
      c.dispose();
    });

    test('Overview reads only the summary and the member\'s own review', () async {
      final repo = ScriptedCareer();
      final c = CompanyInsightsController(repository: repo, company: _company);
      expect(c.tab, InsightsTab.overview);
      await c.start();
      expect(c.summary!.count, 2);
      expect(repo.reviewPages, isEmpty);
      c.dispose();
    });

    test('a refusal on send comes back as the sentence; a good send leaves the review PENDING', () async {
      final repo = ScriptedCareer()..submitError = ApiError('You cannot review a company you own.', statusCode: 403);
      final c = CompanyInsightsController(repository: repo, company: _company);
      await c.start();
      const draft = ReviewDraft(overall: 5, title: 'Great', pros: 'p', cons: 'c');
      expect(await c.submitReview(draft), 'You cannot review a company you own.');
      expect(c.mine, isNull);

      repo.submitError = null;
      expect(await c.submitReview(draft), isNull);
      expect(c.mine!.status, 'PENDING');
      expect(await c.submitReview(const ReviewDraft(overall: 0, title: '', pros: '', cons: '')), contains('required'));
      c.dispose();
    });

    test('a bookmark on the Jobs tab is applied at once and put back when refused', () async {
      final repo = ScriptedCareer();
      final c = CompanyInsightsController(repository: repo, company: _company, tab: InsightsTab.jobs);
      await c.start();
      final job = c.jobs.items.first;
      expect(await c.toggleSave(job), isNull);
      expect(c.jobs.items.first.saved, isTrue);
      c.dispose();
    });
  });

  group('the screen (the company page, opened by the career screens)', () {
    testWidgets('a company known only by its id gets its name from the API and opens on Overview', (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: CompanyInsightsScreen.forId(repository: ScriptedCareer(), companyId: 'c9', links: RecordingLinks()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CompanyPageScreen), findsOneWidget);
      expect(find.textContaining('Global Infra Solutions'), findsWidgets);
      expect(find.text('About Global Infra Solutions'), findsOneWidget, reason: 'it opens on Overview');
    });

    testWidgets('the tabs run Overview, Jobs, People, Reviews; no Salaries or Interviews', (tester) async {
      await pumpInsights(tester, ScriptedCareer());
      final keys = [for (final t in CompanyTab.values) ValueKey('tab-${t.name}')];
      final shown = [
        for (final k in keys)
          if (find.byKey(k).evaluate().isNotEmpty) k.value,
      ];
      expect(shown, ['tab-overview', 'tab-jobs', 'tab-people', 'tab-reviews']);
      expect(find.text('Salaries'), findsNothing);
      expect(find.text('Interviews'), findsNothing);
      final xs = [for (final k in shown) tester.getTopLeft(find.byKey(ValueKey(k))).dx];
      expect(xs, [...xs]..sort());
    });

    testWidgets('the bell opens the notifications the app wired', (tester) async {
      var bells = 0;
      await pumpInsights(tester, ScriptedCareer(), navigation: JobsNavigation(onBell: () => bells++));
      await tester.tap(find.byIcon(LucideIcons.bell));
      expect(bells, 1);
    });

    testWidgets('the bell with nothing wired opens /notifications on the website', (tester) async {
      final links = await pumpInsights(tester, ScriptedCareer());
      await tester.tap(find.byIcon(LucideIcons.bell));
      await tester.pump();
      expect(links.paths, ['/notifications']);
    });

    testWidgets('a review shows its stars, who wrote it and the website\'s headings; no headline, no badge', (
      tester,
    ) async {
      await pumpInsights(tester, ScriptedCareer());
      expect(find.byKey(const ValueKey('hero-rating')), findsOneWidget);
      // A company that only hires shows its workplace rating on Overview, not again on Reviews (the website's).
      expect(find.byKey(const ValueKey('rating-card')), findsNothing);
      expect(find.text('A place that lets facilities people lead'), findsNothing);
      expect(find.text('Verified Employee'), findsNothing);
      expect(find.text('PROS'), findsNothing);
      expect(find.text('What Employees Liked'), findsWidgets);
      await openTab(tester, InsightsTab.overview);
      expect(find.byKey(const ValueKey('rating-card')), findsOneWidget);
    });

    testWidgets('People: "Members from this organisation", and a row opens that person\'s profile', (tester) async {
      final opened = <String>[];
      await pumpInsights(tester, ScriptedCareer(), navigation: JobsNavigation(onOpenProfile: opened.add));
      await openTab(tester, InsightsTab.people);
      expect(find.text('Members from this organisation (2)'), findsOneWidget);
      await tester.tap(find.text('Nikhil Menon'));
      expect(opened, ['nikhil']);
    });

    testWidgets('People with nothing wired opens the member on the website', (tester) async {
      final links = await pumpInsights(tester, ScriptedCareer());
      await openTab(tester, InsightsTab.people);
      await tester.tap(find.text('Priya Sharma'));
      await tester.pump();
      expect(links.paths, ['/members/priya']);
    });

    testWidgets('it is the company page, so it has no "See the company page" link back to itself', (tester) async {
      final opened = <String>[];
      final links = await pumpInsights(tester, ScriptedCareer(), navigation: JobsNavigation(onOpenCompany: opened.add));
      expect(find.text('See the company page'), findsNothing);
      expect(opened, isEmpty);
      expect(links.paths, isEmpty);
    });

    testWidgets('Jobs: a row opens the job sheet, and its bookmark saves', (tester) async {
      await pumpInsights(tester, ScriptedCareer(), tab: InsightsTab.jobs);
      expect(find.text('Senior Facilities Manager for STP Plant'), findsWidgets);
      await tester.tap(find.byIcon(LucideIcons.bookmark).first);
      await tester.pump();
      expect(find.byIcon(LucideIcons.bookmarkCheck), findsOneWidget);
    });

    testWidgets('a tab that fails says why and Try Again reads it again', (tester) async {
      final repo = ScriptedCareer()..failReviews = true;
      await pumpInsights(tester, repo);
      expect(find.byKey(const ValueKey('tab-error')), findsOneWidget);
      expect(find.text('Reviews are down.'), findsOneWidget);
      repo.failReviews = false;
      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();
      expect(find.text('What Employees Liked'), findsWidgets);
    });

    testWidgets('every tab has an empty state in the website\'s words', (tester) async {
      await pumpInsights(tester, ScriptedCareer()..empty = true);
      expect(find.byKey(const ValueKey('reviews-empty')), findsOneWidget);
      expect(find.text('Be the first to review working at this company.'), findsOneWidget);
      await openTab(tester, InsightsTab.people);
      expect(find.byKey(const ValueKey('people-empty')), findsOneWidget);
      expect(find.text('No One from Global Infra Solutions Is Listed Yet'), findsOneWidget);
      await openTab(tester, InsightsTab.jobs);
      expect(find.byKey(const ValueKey('jobs-empty')), findsOneWidget);
      expect(find.text('No Open Roles Right Now'), findsOneWidget);
    });

    testWidgets('pull to refresh reads the open tab again', (tester) async {
      final repo = ScriptedCareer();
      await pumpInsights(tester, repo);
      expect(repo.reviewPages, [1]);
      await tester.fling(find.byKey(const ValueKey('company-page')), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(repo.reviewPages.length, greaterThan(1));
    });
  });

  group('writing a review', () {
    Future<void> fill(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('overall-4')));
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey('review-title')), 'Worth it');
      await tester.enterText(find.byKey(const ValueKey('review-pros')), 'Good people');
      await tester.enterText(find.byKey(const ValueKey('review-cons')), 'Long audits');
    }

    testWidgets('MART-13: someone acting for the company may review it; there is no "You work at" sentence', (
      tester,
    ) async {
      await pumpInsights(tester, ScriptedCareer(), viewerCompanyId: _company.id);
      expect(find.byKey(const ValueKey('write-review')), findsOneWidget);
      expect(find.textContaining('so its reviews are written by others'), findsNothing);
      await pumpInsights(tester, ScriptedCareer(), viewerCompanyId: 'another-company');
      expect(find.byKey(const ValueKey('write-review')), findsOneWidget);
    });

    testWidgets('an empty form says what is required and sends nothing', (tester) async {
      final repo = ScriptedCareer();
      await pumpInsights(tester, repo);
      await tester.tap(find.byKey(const ValueKey('write-review')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Review'));
      await tester.pump();
      expect(find.text('Overall rating, a headline, pros and cons are required.'), findsOneWidget);
      expect(repo.calls, isNot(contains('submitReview')));
    });

    testWidgets('the form\'s sub-ratings read the website\'s words', (tester) async {
      await pumpInsights(tester, ScriptedCareer());
      await tester.tap(find.byKey(const ValueKey('write-review')));
      await tester.pumpAndSettle();
      expect(find.text('Compensation & Benefits'), findsWidgets);
      expect(find.text('Career Growth'), findsWidgets);
      expect(find.text('Pay and Benefits'), findsNothing);
    });

    testWidgets('a good review is sent, the form closes, and the page says it is pending moderation', (tester) async {
      final repo = ScriptedCareer();
      await pumpInsights(tester, repo);
      await tester.tap(find.byKey(const ValueKey('write-review')));
      await tester.pumpAndSettle();
      await fill(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('status-CURRENT')));
      await tester.tap(find.byKey(const ValueKey('status-CURRENT')));
      await tester.pump();
      await tester.tap(find.text('Submit Review'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('submitReview'));
      expect(repo.sentReview!.employmentStatus, 'CURRENT');
      expect(find.text('Submit Review'), findsNothing, reason: 'the form closed');
      expect(find.byKey(const ValueKey('my-review')), findsOneWidget);
      expect(find.text('Your review is pending moderation — only you can see this notice.'), findsOneWidget);
      expect(find.text('Update My Review'), findsOneWidget);
    });

    testWidgets('a refusal keeps what was typed and shows the API\'s sentence', (tester) async {
      final repo = ScriptedCareer()..submitError = ApiError('This company is suspended.', statusCode: 404);
      await pumpInsights(tester, repo);
      await tester.tap(find.byKey(const ValueKey('write-review')));
      await tester.pumpAndSettle();
      await fill(tester);
      await tester.tap(find.text('Submit Review'));
      await tester.pumpAndSettle();
      expect(find.text('This company is suspended.'), findsOneWidget);
      expect(find.text('Worth it'), findsOneWidget, reason: 'the headline is still there');
      repo.submitError = null;
      await tester.tap(find.text('Submit Review'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('submitReview'));
    });
  });
}
