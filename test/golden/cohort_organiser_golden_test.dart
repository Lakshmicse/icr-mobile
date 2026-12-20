@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_composer.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_manage.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_models.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_repository.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';

import '../helpers/fonts.dart';
import '../mentoring_fakes.dart';

/// The cohort organiser's two screens on the design's phone (411 × 914 dp) and a fixed clock (Thursday 10 December
/// 2026), so nothing here moves with the calendar: Open a Cohort at its top, Edit Cohort at its dates and at its foot
/// (places, competencies and focus areas filled in), the organiser's page at its head and at its foot (mentors and
/// the library), and the pair sheet. Only ICR's test personas. Refresh with
/// `flutter test --update-goldens --tags golden test/golden/cohort_organiser_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => mentoringNow = () => DateTime(2026, 12, 10, 10));
  tearDown(() => mentoringNow = DateTime.now);

  const frame = ValueKey('frame');

  Future<void> pumpFramed(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(822, 1828);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildAppTheme(), home: home),
      ),
    );
    await settle(tester);
  }

  Future<void> shoot(String name) => expectLater(find.byKey(frame), matchesGoldenFile('goldens/$name.png'));

  CohortOrganiserRepository repository() => CohortOrganiserRepository(api: _api().client());

  testWidgets('Open a Cohort at its top (cohort_organiser_new.png)', (tester) async {
    await pumpFramed(tester, CohortComposerScreen(repository: repository()));
    await shoot('cohort_organiser_new');
  });

  testWidgets('Edit Cohort at its dates, each a local day with Clear (cohort_organiser_edit_dates.png)', (
    tester,
  ) async {
    await pumpFramed(
      tester,
      CohortComposerScreen(repository: repository(), existing: CohortDetail.fromJson(_cohort())),
    );
    await tester.drag(find.byKey(const ValueKey('composer-scroll')), const Offset(0, -560));
    await settle(tester);
    await shoot('cohort_organiser_edit_dates');
  });

  testWidgets('Edit Cohort at its foot (cohort_organiser_edit_foot.png)', (tester) async {
    await pumpFramed(
      tester,
      CohortComposerScreen(repository: repository(), existing: CohortDetail.fromJson(_cohort())),
    );
    await tester.drag(find.byKey(const ValueKey('composer-scroll')), const Offset(0, -6000));
    await settle(tester);
    await shoot('cohort_organiser_edit_foot');
  });

  testWidgets('the organiser\'s page at its head (cohort_organiser_manage.png)', (tester) async {
    await pumpFramed(tester, CohortManageScreen(slug: 'graduate-intake-2027', repository: repository()));
    await shoot('cohort_organiser_manage');
  });

  testWidgets('the organiser\'s page at its foot (cohort_organiser_manage_foot.png)', (tester) async {
    await pumpFramed(tester, CohortManageScreen(slug: 'graduate-intake-2027', repository: repository()));
    await tester.drag(find.byType(ListView).first, const Offset(0, -6000));
    await settle(tester);
    await shoot('cohort_organiser_manage_foot');
  });

  testWidgets('the pair sheet (cohort_organiser_pair.png)', (tester) async {
    await pumpFramed(tester, CohortManageScreen(slug: 'graduate-intake-2027', repository: repository()));
    await tester.ensureVisible(find.byKey(const ValueKey('pair-en-rahul')));
    await tester.tap(find.byKey(const ValueKey('pair-en-rahul')));
    await settle(tester);
    await tester.pumpAndSettle();
    await shoot('cohort_organiser_pair');
  });
}

Map<String, Object?> _cohort() => {
  'id': 'p-1',
  'slug': 'graduate-intake-2027',
  'name': 'Graduate Intake 2027',
  'summary': 'For graduates in their first year of facility management.',
  'coverUrl': null,
  'status': 'OPEN',
  // Local midnights, as the form writes them, so each day reads the same in any time zone.
  'applicationsOpenAt': iso(DateTime(2026, 12, 2)),
  'applicationsCloseAt': iso(DateTime(2027, 1, 10)),
  'startsAt': iso(DateTime(2027, 1, 15)),
  'endsAt': iso(DateTime(2027, 4, 15)),
  'menteeCapacity': 12,
  'mentorCapacity': 4,
  'focusAreas': ['Hybrid work', 'Vendor management'],
  'competencies': ['Facility Management', 'Workplace Strategy'],
  'chapter': {'id': 'ch-blr', 'name': 'Bengaluru Chapter', 'slug': 'bengaluru'},
  'council': null,
  'organiser': {'id': 'u-meera', 'firstName': 'Meera', 'lastName': 'Krishnan', 'avatarUrl': null},
  'enrolmentCount': 5,
  'mentorshipCount': 1,
  'createdAt': '2026-12-01T05:00:00.000Z',
  'detailHtml': '<p>Twelve weeks of fortnightly sessions, each with a site visit.</p>',
  'menteesTaken': 2,
  'mentorsTaken': 2,
  'myEnrolments': const <Object>[],
  'canOrganise': true,
};

Map<String, Object?> _enrolment(
  String id, {
  required String role,
  required String status,
  required String first,
  required String last,
  String? motivation,
  String? note,
  String? headline,
  String? careerStage,
  String? goal,
}) => {
  'id': id,
  'programId': 'p-1',
  'role': role,
  'status': status,
  'createdAt': '2026-12-02T05:00:00.000Z',
  'decidedAt': null,
  'motivation': motivation,
  'decisionNote': note,
  'user': {
    'id': 'u-$id',
    'firstName': first,
    'lastName': last,
    'avatarUrl': null,
    'companyName': null,
    'city': 'Bengaluru',
    'careerStage': careerStage,
    'focusAreas': const <Object>[],
    'goalSummary': goal,
    'mentorProfileId': null,
    'headline': headline,
  },
};

final _rows = [
  _enrolment(
    'en-pooja',
    role: 'MENTEE',
    status: 'APPLIED',
    first: 'Pooja',
    last: 'Professional',
    careerStage: 'EARLY_CAREER',
    motivation: 'I want a mentor who has run a campus.',
  ),
  _enrolment(
    'en-rahul',
    role: 'MENTEE',
    status: 'ACCEPTED',
    first: 'Rahul',
    last: 'Recruiter',
    careerStage: 'GRADUATE',
    goal: 'Move from recruiting into workplace operations.',
  ),
  _enrolment(
    'en-bhavna',
    role: 'MENTEE',
    status: 'REJECTED',
    first: 'Bhavna',
    last: 'Buyer',
    note: 'This intake is for first-year graduates.',
  ),
  _enrolment(
    'en-meera',
    role: 'MENTOR',
    status: 'ACCEPTED',
    first: 'Meera',
    last: 'Krishnan',
    headline: 'Head of Workplace at a Bengaluru campus',
    motivation: 'Opened this cohort.',
  ),
  _enrolment(
    'en-aarav',
    role: 'MENTOR',
    status: 'APPLIED',
    first: 'Aarav',
    last: 'Khanna',
    headline: 'Facilities Lead',
  ),
];

FakeApi _api() => FakeApi({
  'GET /mentorship/programmes/graduate-intake-2027': (_) => _cohort(),
  'GET /mentorship/programmes/p-1/enrolments': (o) => [
    for (final e in _rows)
      if ((o.queryParameters['role'] == null || e['role'] == o.queryParameters['role']) &&
          (o.queryParameters['status'] == null || e['status'] == o.queryParameters['status']))
        e,
  ],
  'GET /mentorship/programmes/p-1/suggest/en-rahul': (_) => [
    {
      'mentorEnrolmentId': 'en-meera',
      'mentorProfileId': 'mp-meera',
      'userId': 'u-en-meera',
      'matchScore': 87.4,
      'matchSignals': [
        {'key': 'domain', 'label': 'Same Domain', 'score': 0.9, 'detail': 'Both work in facility management'},
        {'key': 'city', 'label': 'Same City', 'score': 1, 'detail': 'Both in Bengaluru'},
        {'key': 'goal', 'label': 'Goal Fit', 'score': 0.7, 'detail': 'Ran a workplace operations team'},
      ],
    },
  ],
  'GET /mentorship/resources': (_) => [
    {
      'id': 'r-handbook',
      'title': 'Onboarding Handbook',
      'kind': 'WHITEPAPER',
      'note': 'Read chapter 2 before the first session.',
      'url': '/uploads/onboarding-handbook.pdf',
      'fileName': 'onboarding-handbook.pdf',
      'fileSize': 2048,
      'addedBy': {'id': 'u-meera', 'firstName': 'Meera', 'lastName': 'Krishnan'},
      'canRemove': true,
      'createdAt': '2026-12-03T05:00:00.000Z',
    },
    {
      'id': 'r-deck',
      'title': 'Kick-off Deck',
      'kind': 'PRESENTATION',
      'note': null,
      'url': 'https://slides.example.com/kick-off',
      'fileName': null,
      'fileSize': null,
      'addedBy': {'id': 'u-aarav', 'firstName': 'Aarav', 'lastName': 'Khanna'},
      'canRemove': false,
      'createdAt': '2026-12-04T05:00:00.000Z',
    },
  ],
});
