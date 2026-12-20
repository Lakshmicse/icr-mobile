// The cohort organiser's page (the website's `ProgrammeManage`, `/mentorship/mentor/programmes/<slug>`): the cohort
// at its head, Publish and Close Intake, both sides' applications with Accept, Decline and Pair, and who may see it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_manage.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_repository.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';

import 'mentoring_fakes.dart';

Map<String, Object?> _cohort({String status = 'OPEN', bool canOrganise = true, String? closes}) => {
  'id': 'p-1',
  'slug': 'graduate-intake-2027',
  'name': 'Graduate Intake 2027',
  'summary': 'For graduates in their first year of facility management.',
  'coverUrl': '/uploads/cohort-cover.webp',
  'status': status,
  'applicationsOpenAt': '2026-12-01T18:30:00.000Z',
  'applicationsCloseAt': closes ?? '2027-01-09T18:30:00.000Z',
  'startsAt': '2027-01-14T18:30:00.000Z',
  'endsAt': '2027-04-14T18:30:00.000Z',
  'menteeCapacity': 12,
  'mentorCapacity': 4,
  'focusAreas': ['Hybrid work', 'Vendor management'],
  'competencies': ['Facility Management', 'Workplace Strategy'],
  'chapter': {'id': 'ch-blr', 'name': 'Bengaluru Chapter', 'slug': 'bengaluru'},
  'council': {'id': 'co-fm', 'name': 'Facility Management Council', 'slug': 'fm'},
  'organiser': {'id': 'u-meera', 'firstName': 'Meera', 'lastName': 'Krishnan', 'avatarUrl': null},
  'enrolmentCount': 5,
  'mentorshipCount': 1,
  'createdAt': '2026-12-01T05:00:00.000Z',
  'detailHtml': '<p>Twelve weeks of fortnightly sessions.</p>',
  'menteesTaken': 2,
  'mentorsTaken': 2,
  'myEnrolments': const <Object>[],
  'canOrganise': canOrganise,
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

List<Map<String, Object?>> _enrolments() => [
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
  _enrolment('en-aarav', role: 'MENTOR', status: 'APPLIED', first: 'Aarav', last: 'Khanna'),
];

/// The API for one cohort; [extra] replaces or adds routes.
FakeApi _api({Map<String, Object?>? cohort, Map<String, Reply> extra = const {}}) {
  final rows = _enrolments();
  return FakeApi({
    'GET /mentorship/programmes/graduate-intake-2027': (_) => cohort ?? _cohort(),
    'GET /mentorship/programmes/p-1/enrolments': (o) => [
      for (final e in rows)
        if ((o.queryParameters['role'] == null || e['role'] == o.queryParameters['role']) &&
            (o.queryParameters['status'] == null || e['status'] == o.queryParameters['status']))
          e,
    ],
    'GET /mentorship/resources': (_) => const <Object>[],
    'PATCH /mentorship/programmes/p-1': (_) => cohort ?? _cohort(),
    'POST /mentorship/programmes/enrolments/en-pooja/decide': (_) => rows.first,
    'POST /mentorship/programmes/enrolments/en-aarav/decide': (_) => rows.last,
    ...extra,
  });
}

Future<(FakeApi, LinkRecorder)> _pump(WidgetTester tester, FakeApi api, {double height = 3600}) async {
  phone(tester, height: height);
  final rec = LinkRecorder();
  await pumpApp(
    tester,
    CohortManageScreen(
      slug: 'graduate-intake-2027',
      repository: CohortOrganiserRepository(api: api.client()),
      links: rec.links,
    ),
  );
  return (api, rec);
}

Finder _inSheet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);

void main() {
  setUp(() => mentoringNow = () => DateTime(2026, 12, 10, 10));
  tearDown(() => mentoringNow = DateTime.now);

  testWidgets('the page is the website\'s: the cohort at its head, then Mentees, Mentors and the library', (
    tester,
  ) async {
    final (api, _) = await _pump(tester, _api());

    expect(find.text('Manage Cohort'), findsOneWidget);
    expect(find.text('Graduate Intake 2027'), findsOneWidget);
    expect(find.widgetWithText(StatusPill, 'Applications Open'), findsOneWidget);
    expect(find.text('5 enrolled · 1 paired'), findsOneWidget);
    expect(find.text('Public Page'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Close Intake — Start the Cohort'), findsOneWidget);
    expect(find.text('Publish — Open Applications'), findsNothing);
    expect(find.text('Close & Certify'), findsNothing, reason: 'closing and certifying stays with ICR staff');

    expect(find.text('Mentees'), findsOneWidget);
    expect(find.text('Mentors'), findsOneWidget);
    expect(find.text('Cohort Library'), findsOneWidget);
    expect(find.text('Everyone accepted onto the cohort can open these.'), findsOneWidget);

    // Each side is read on its own, as the website reads them.
    final roles = [
      for (final r in api.requests)
        if (r.path == '/mentorship/programmes/p-1/enrolments') r.queryParameters['role'],
    ];
    expect(roles, unorderedEquals(['MENTEE', 'MENTOR']));
    expect(api.queryOf('GET /mentorship/resources'), {'programId': 'p-1'});

    // A row: the person, their line, the status, why they applied and the decision's reason.
    expect(find.text('Pooja Professional'), findsOneWidget);
    expect(find.text('Early Career'), findsOneWidget);
    expect(find.text('“I want a mentor who has run a campus.”'), findsOneWidget);
    expect(find.text('Head of Workplace at a Bengaluru campus'), findsOneWidget);
    expect(find.text('Reason given: This intake is for first-year graduates.'), findsOneWidget);
    for (final (word, n) in [('Applied', 2), ('Accepted', 2), ('Not Selected', 1)]) {
      expect(find.widgetWithText(StatusPill, word), findsNWidgets(n), reason: word);
    }

    // Accept and Decline on an application waiting for a decision; Pair on an accepted mentee only.
    expect(find.byKey(const ValueKey('accept-en-pooja')), findsOneWidget);
    expect(find.byKey(const ValueKey('decline-en-pooja')), findsOneWidget);
    expect(find.byKey(const ValueKey('accept-en-aarav')), findsOneWidget);
    expect(find.byKey(const ValueKey('pair-en-rahul')), findsOneWidget);
    expect(find.byKey(const ValueKey('pair-en-meera')), findsNothing, reason: 'a mentor is paired from a mentee');
    expect(find.byKey(const ValueKey('accept-en-bhavna')), findsNothing);
  });

  testWidgets('Publish sends the whole cohort with its new status, never only its name and words', (tester) async {
    final (api, _) = await _pump(tester, _api(cohort: _cohort(status: 'DRAFT')));

    expect(find.widgetWithText(StatusPill, 'Draft'), findsOneWidget);
    expect(find.text('This cohort is a draft. Nobody can see or apply to it until you publish it.'), findsOneWidget);
    await tester.tap(find.text('Publish — Open Applications'));
    await settle(tester);

    expect(api.bodyOf('PATCH /mentorship/programmes/p-1'), {
      'name': 'Graduate Intake 2027',
      'summary': 'For graduates in their first year of facility management.',
      'detailHtml': '<p>Twelve weeks of fortnightly sessions.</p>',
      'coverUrl': '/uploads/cohort-cover.webp',
      'chapterId': 'ch-blr',
      'councilId': 'co-fm',
      'applicationsOpenAt': '2026-12-01T18:30:00.000Z',
      'applicationsCloseAt': '2027-01-09T18:30:00.000Z',
      'startsAt': '2027-01-14T18:30:00.000Z',
      'endsAt': '2027-04-14T18:30:00.000Z',
      'menteeCapacity': 12,
      'mentorCapacity': 4,
      'focusAreas': ['Hybrid work', 'Vendor management'],
      'competencies': ['Facility Management', 'Workplace Strategy'],
      'status': 'OPEN',
    });
    expect(api.count('GET /mentorship/programmes/graduate-intake-2027'), 2, reason: 'the head is read again');
  });

  testWidgets('Close Intake starts the cohort', (tester) async {
    final (api, _) = await _pump(tester, _api());
    await tester.tap(find.byKey(const ValueKey('cohort-status-action')));
    await settle(tester);
    expect((api.bodyOf('PATCH /mentorship/programmes/p-1')! as Map)['status'], 'RUNNING');
  });

  testWidgets('a refused status change says why', (tester) async {
    final (_, _) = await _pump(
      tester,
      _api(extra: {'PATCH /mentorship/programmes/p-1': (_) => refuse('Only this cohort\'s organisers can change it.')}),
    );
    await tester.tap(find.byKey(const ValueKey('cohort-status-action')));
    await settle(tester);
    expect(find.text('Only this cohort\'s organisers can change it.'), findsOneWidget);
  });

  testWidgets('a running cohort is closed by ICR staff, so the page says so and offers no status change', (
    tester,
  ) async {
    await _pump(tester, _api(cohort: _cohort(status: 'RUNNING')));
    expect(find.widgetWithText(StatusPill, 'In Progress'), findsOneWidget);
    expect(
      find.text('ICR staff close a cohort and issue its certificates. Tell us when you are finished.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('cohort-status-action')), findsNothing);
  });

  testWidgets('an open cohort past its closing day reads Applications Closed', (tester) async {
    await _pump(tester, _api(cohort: _cohort(closes: '2026-12-05T18:30:00.000Z')));
    expect(find.widgetWithText(StatusPill, 'Applications Closed'), findsOneWidget);
  });

  testWidgets('someone who does not run the cohort is told so, and no application is read', (tester) async {
    final (api, _) = await _pump(tester, _api(cohort: _cohort(canOrganise: false)));
    expect(find.text('Only this cohort\'s organisers can manage it.'), findsOneWidget);
    expect(find.text('Mentees'), findsNothing);
    expect(api.count('GET /mentorship/programmes/p-1/enrolments'), 0);
    expect(api.count('GET /mentorship/resources'), 0);
  });

  testWidgets('a cohort that cannot be read says so and offers Try Again', (tester) async {
    final api = _api(
      extra: {'GET /mentorship/programmes/graduate-intake-2027': (_) => refuse('Programme not found', status: 404)},
    );
    await _pump(tester, api);
    expect(find.text('Unable to Load This Cohort'), findsOneWidget);
    expect(find.text('Programme not found'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);
  });

  testWidgets('Accept decides at once and reads the side again', (tester) async {
    final (api, rec) = await _pump(tester, _api());
    final before = api.count('GET /mentorship/programmes/p-1/enrolments');
    await tester.tap(find.byKey(const ValueKey('accept-en-pooja')));
    await settle(tester);
    expect(api.bodyOf('POST /mentorship/programmes/enrolments/en-pooja/decide'), {'status': 'ACCEPTED'});
    expect(api.count('GET /mentorship/programmes/p-1/enrolments'), greaterThan(before));
    expect(find.text('Accepted.'), findsOneWidget);
    expect(rec.sites, isEmpty);
  });

  testWidgets('a refused Accept shows the API\'s sentence (the website showed nothing)', (tester) async {
    final (_, _) = await _pump(
      tester,
      _api(
        extra: {
          'POST /mentorship/programmes/enrolments/en-aarav/decide': (_) =>
              refuse('Another organiser has to decide your own application.', status: 403),
        },
      ),
    );
    await tester.tap(find.byKey(const ValueKey('accept-en-aarav')));
    await settle(tester);
    expect(find.text('Another organiser has to decide your own application.'), findsOneWidget);
  });

  testWidgets('Decline asks for the reason the applicant is shown, and sends nothing without one', (tester) async {
    final (api, _) = await _pump(tester, _api());
    await tester.tap(find.byKey(const ValueKey('decline-en-pooja')));
    await settle(tester);

    expect(_inSheet(find.text('Decline This Application')), findsOneWidget);
    expect(_inSheet(find.text('Pooja is shown this verbatim, so write it to them.')), findsOneWidget);
    expect(_inSheet(find.text('Reason')), findsOneWidget);
    await tester.tap(_inSheet(find.text('Decline')));
    await settle(tester);
    expect(_inSheet(find.text('Give a reason. The applicant is shown it verbatim.')), findsOneWidget);
    expect(api.count('POST /mentorship/programmes/enrolments/en-pooja/decide'), 0);

    await tester.enterText(_inSheet(find.byKey(const ValueKey('form-text'))), '  This intake is for graduates.  ');
    await tester.tap(_inSheet(find.text('Decline')));
    await settle(tester);
    expect(api.bodyOf('POST /mentorship/programmes/enrolments/en-pooja/decide'), {
      'status': 'REJECTED',
      'note': 'This intake is for graduates.',
    });
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('Pair lists the ranked mentors with their signals and pairs the one picked', (tester) async {
    final api = _api(
      extra: {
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
              {'key': 'stage', 'label': 'Career Stage', 'score': 0.5, 'detail': 'Mentors graduates'},
            ],
          },
          {
            'mentorEnrolmentId': 'en-other',
            'mentorProfileId': 'mp-other',
            'userId': 'u-other',
            'matchScore': null,
            'matchSignals': const <Object>[],
          },
        ],
        'POST /mentorship/programmes/p-1/pair': (_) => {'id': 'm-1'},
      },
    );
    final (_, _) = await _pump(tester, api);
    final before = api.count('GET /mentorship/programmes/graduate-intake-2027');
    await tester.tap(find.byKey(const ValueKey('pair-en-rahul')));
    await settle(tester);

    expect(_inSheet(find.text('Pair Rahul Recruiter')), findsOneWidget);
    expect(_inSheet(find.text('Move from recruiting into workplace operations.')), findsOneWidget);
    // The mentor's name comes from the cohort's accepted mentors, as on the website.
    final accepted = [
      for (final r in api.requests)
        if (r.path == '/mentorship/programmes/p-1/enrolments' && r.queryParameters['status'] == 'ACCEPTED')
          r.queryParameters['role'],
    ];
    expect(accepted, ['MENTOR']);
    expect(_inSheet(find.text('Meera Krishnan')), findsOneWidget);
    expect(_inSheet(find.text('87%')), findsOneWidget);
    expect(_inSheet(find.text('Same Domain')), findsOneWidget);
    expect(_inSheet(find.text('Goal Fit')), findsOneWidget);
    expect(_inSheet(find.text('Career Stage')), findsNothing, reason: 'three signals at most');
    expect(_inSheet(find.byTooltip('Both work in facility management')), findsOneWidget);
    // A mentor the list does not name reads "Mentor", with no score when the engine gave none.
    expect(_inSheet(find.text('Mentor')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pair-with-en-meera')));
    await settle(tester);
    expect(api.bodyOf('POST /mentorship/programmes/p-1/pair'), {
      'mentorEnrolmentId': 'en-meera',
      'menteeEnrolmentId': 'en-rahul',
    });
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Paired.'), findsOneWidget);
    expect(api.count('GET /mentorship/programmes/graduate-intake-2027'), greaterThan(before));
  });

  testWidgets('Pair with no accepted mentor says what to do first', (tester) async {
    final (_, _) = await _pump(
      tester,
      _api(extra: {'GET /mentorship/programmes/p-1/suggest/en-rahul': (_) => const <Object>[]}),
    );
    await tester.tap(find.byKey(const ValueKey('pair-en-rahul')));
    await settle(tester);
    expect(_inSheet(find.text('No Mentors Accepted Yet')), findsOneWidget);
    expect(
      _inSheet(find.text('Accept a mentor onto the cohort first. Pairing only offers people already on it.')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('pair-close')));
    await settle(tester);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('a refused pairing stays in the sheet with the API\'s sentence', (tester) async {
    final (_, _) = await _pump(
      tester,
      _api(
        extra: {
          'GET /mentorship/programmes/p-1/suggest/en-rahul': (_) => [
            {
              'mentorEnrolmentId': 'en-meera',
              'mentorProfileId': 'mp-meera',
              'userId': 'u-en-meera',
              'matchScore': 70,
              'matchSignals': const <Object>[],
            },
          ],
          'POST /mentorship/programmes/p-1/pair': (_) => refuse('These two are already working together.'),
        },
      ),
    );
    await tester.tap(find.byKey(const ValueKey('pair-en-rahul')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('pair-with-en-meera')));
    await settle(tester);
    expect(_inSheet(find.text('These two are already working together.')), findsOneWidget);
  });

  testWidgets('Public Page opens the cohort\'s own page, and Edit opens the form over this page', (tester) async {
    final (api, rec) = await _pump(tester, _api());
    await tester.tap(find.byKey(const ValueKey('cohort-public-page')));
    await settle(tester);
    expect(rec.sites, ['/mentorship/programmes/graduate-intake-2027']);

    await tester.tap(find.byKey(const ValueKey('cohort-edit')));
    await settle(tester);
    expect(find.text('Edit Cohort'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('composer-save')));
    await settle(tester);
    expect(find.text('Manage Cohort'), findsOneWidget);
    expect((api.bodyOf('PATCH /mentorship/programmes/p-1')! as Map).containsKey('status'), isFalse);
    expect(api.count('GET /mentorship/programmes/graduate-intake-2027'), 2, reason: 'the page shows the saved cohort');
  });

  testWidgets('an empty side says applications appear as they arrive', (tester) async {
    final api = _api(extra: {'GET /mentorship/programmes/p-1/enrolments': (_) => const <Object>[]});
    await _pump(tester, api);
    expect(find.text('No Applications Yet'), findsNWidgets(2));
    expect(find.text('They appear here as they arrive.'), findsNWidgets(2));
  });
}
