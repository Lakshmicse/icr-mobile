// The cohort organiser's form (the website's `ProgrammeComposer`, `/mentorship/mentor/programmes/new` and the manage
// page's Edit): its words, the body it sends, the days it sends, what holds the save, and where a new cohort lands.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/screen_trail.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_composer.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_manage.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_models.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_repository.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_routes.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';

import 'mentoring_fakes.dart';

Map<String, Object?> _cohort({String status = 'DRAFT', String slug = 'graduate-intake-2027'}) => {
  'id': 'p-1',
  'slug': slug,
  'name': 'Graduate Intake 2027',
  'summary': 'For graduates in their first year of facility management.',
  'coverUrl': '/uploads/cohort-cover.webp',
  'status': status,
  'applicationsOpenAt': '2026-12-14T18:30:00.000Z',
  'applicationsCloseAt': '2027-01-09T18:30:00.000Z',
  'startsAt': '2027-01-14T18:30:00.000Z',
  'endsAt': '2027-04-14T18:30:00.000Z',
  'menteeCapacity': 12,
  'mentorCapacity': 4,
  'focusAreas': ['Hybrid work'],
  'competencies': ['Facility Management'],
  'chapter': {'id': 'ch-blr', 'name': 'Bengaluru Chapter', 'slug': 'bengaluru'},
  'council': null,
  'organiser': {'id': 'u-meera', 'firstName': 'Meera', 'lastName': 'Krishnan', 'avatarUrl': null},
  'enrolmentCount': 1,
  'mentorshipCount': 0,
  'createdAt': '2026-12-01T05:00:00.000Z',
  'detailHtml': '<p>Twelve weeks of fortnightly sessions.</p>',
  'menteesTaken': 0,
  'mentorsTaken': 1,
  'myEnrolments': const <Object>[],
  'canOrganise': true,
};

/// The API for a new cohort: the create, then the page it lands on.
FakeApi _api({Reply? create}) => FakeApi({
  'POST /mentorship/programmes': create ?? (_) => _cohort(),
  'GET /mentorship/programmes/graduate-intake-2027': (_) => _cohort(),
  'GET /mentorship/programmes/p-1/enrolments': (_) => const <Object>[],
  'GET /mentorship/resources': (_) => const <Object>[],
  'PATCH /mentorship/programmes/p-1': (_) => _cohort(),
});

/// A page with one button that runs [open]; what it resolved is counted in [done].
Widget _host(Future<void> Function(BuildContext context) open, List<String> done) => Scaffold(
  body: Builder(
    builder: (c) => Center(
      child: TextButton(onPressed: () => open(c).then((_) => done.add('back')), child: const Text('Go')),
    ),
  ),
);

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(ValueKey(key)), text);
  await tester.pump();
}

/// Picks [day] of the month the phone's calendar opens on.
Future<void> _pickDay(WidgetTester tester, String key, String day) async {
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.text(day));
  await tester.pump();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => mentoringNow = () => DateTime(2026, 12, 10, 10));
  tearDown(() => mentoringNow = DateTime.now);

  testWidgets('Open a Cohort is the website form, in the app words, and Create Draft waits for a name', (tester) async {
    phone(tester, height: 4000);
    final api = _api();
    final done = <String>[];
    await pumpApp(
      tester,
      _host((c) => openNewCohort(c, repository: CohortOrganiserRepository(api: api.client())), done),
    );
    await tester.tap(find.text('Go'));
    await settle(tester);

    expect(find.text('Open a Cohort'), findsOneWidget);
    expect(
      find.text('A cohort is a structured programme with defined start and end dates. You can run up to 3 at a time.'),
      findsOneWidget,
    );
    for (final label in [
      'Name',
      'One-Line Summary',
      'About This Cohort',
      'Applications Open',
      'Applications Close',
      'Cohort Start Date',
      'Cohort End Date',
      'Number of Mentee Places',
      'Number of Mentor Places',
      'Competencies',
      'Focus Areas',
    ]) {
      expect(find.textContaining(label, findRichText: true), findsWidgets, reason: label);
    }
    expect(find.text('Displayed on the listing card. Briefly describe who the cohort is for.'), findsOneWidget);
    expect(find.text('Leave blank for unlimited places.'), findsNWidgets(2));
    expect(find.text('Used to match mentors and mentees when you pair the cohort.'), findsOneWidget);
    expect(find.text('Create Draft'), findsOneWidget);
    // The competencies offer the website's list (the learning framework's domains).
    expect(find.byKey(const ValueKey('suggest-Facility Management')), findsOneWidget);

    // No name yet: the save says why and sends nothing.
    expect(find.text('Enter a name of at least 3 characters.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('composer-save')));
    await settle(tester);
    expect(api.count('POST /mentorship/programmes'), 0);

    await _type(tester, 'cohort-name', 'Gr');
    expect(find.byKey(const ValueKey('composer-blocker')), findsOneWidget);
    await _type(tester, 'cohort-name', 'Graduate Intake 2027');
    expect(find.byKey(const ValueKey('composer-blocker')), findsNothing);
    expect(
      find.text('Saved as a draft. It will not be visible to others until you publish it on the next screen.'),
      findsOneWidget,
    );
  });

  testWidgets('Create Draft sends what the website sends, and the cohort page takes the form\'s place', (tester) async {
    phone(tester, height: 4000);
    // The API makes each slug unique, so a second cohort of this name is '…-2': its page is read at the slug the API
    // answers, never at one made from the typed name (F4R-4).
    final api = _api(create: (_) => _cohort(slug: 'graduate-intake-2027-2'));
    api.routes['GET /mentorship/programmes/graduate-intake-2027-2'] = (_) => _cohort(slug: 'graduate-intake-2027-2');
    final done = <String>[];
    await pumpApp(
      tester,
      _host((c) => openNewCohort(c, repository: CohortOrganiserRepository(api: api.client())), done),
    );
    await tester.tap(find.text('Go'));
    await settle(tester);

    await _type(tester, 'cohort-name', '  Graduate Intake 2027  ');
    await _type(tester, 'cohort-summary', 'For graduates in their first year.');
    await _type(tester, 'cohort-mentee-places', '12');
    await tester.tap(find.byKey(const ValueKey('suggest-Facility Management')));
    await tester.pump();
    await _type(tester, 'cohort-focus', 'Hybrid work');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.byKey(const ValueKey('chip-Hybrid work')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('composer-save')));
    await settle(tester);

    expect(api.bodyOf('POST /mentorship/programmes'), {
      'name': 'Graduate Intake 2027',
      'summary': 'For graduates in their first year.',
      'menteeCapacity': 12,
      'focusAreas': ['Hybrid work'],
      'competencies': ['Facility Management'],
    });
    // The new cohort's own page, read by the slug the API gave it; the form is gone, not under it.
    expect(api.count('GET /mentorship/programmes/graduate-intake-2027-2'), 1);
    expect(api.count('GET /mentorship/programmes/graduate-intake-2027'), 0, reason: 'not the slug of the typed name');
    expect(find.byType(CohortManageScreen), findsOneWidget);
    expect(find.byType(CohortComposerScreen), findsNothing);
    expect(find.text('Manage Cohort'), findsOneWidget);
    expect(done, isEmpty, reason: 'the member is still on the new cohort\'s page');

    // Back from it lands where the member started, and only then does the opener resolve.
    await tester.tap(find.bySemanticsLabel('Back'));
    await settle(tester);
    expect(find.text('Go'), findsOneWidget);
    expect(done, ['back']);
  });

  testWidgets('Cancel goes back with nothing sent, and the opener resolves', (tester) async {
    phone(tester, height: 4000);
    final api = _api();
    final done = <String>[];
    await pumpApp(
      tester,
      _host((c) => openNewCohort(c, repository: CohortOrganiserRepository(api: api.client())), done),
    );
    await tester.tap(find.text('Go'));
    await settle(tester);
    await _type(tester, 'cohort-name', 'Graduate Intake 2027');
    await tester.tap(find.byKey(const ValueKey('composer-cancel')));
    await settle(tester);
    expect(find.text('Go'), findsOneWidget);
    expect(api.calls, isEmpty);
    expect(done, ['back']);
  });

  testWidgets('a day is picked on the phone\'s calendar and sent as that day\'s local midnight', (tester) async {
    phone(tester, height: 4000);
    final api = _api();
    await pumpApp(
      tester,
      _host((c) => openNewCohort(c, repository: CohortOrganiserRepository(api: api.client())), <String>[]),
    );
    await tester.tap(find.text('Go'));
    await settle(tester);
    await _type(tester, 'cohort-name', 'Graduate Intake 2027');

    await _pickDay(tester, 'cohort-opens', '15');
    expect(find.text('Tue 15 Dec'), findsOneWidget);
    // Closing before opening holds the save and says so under the field, as the website marks it red.
    await _pickDay(tester, 'cohort-closes', '12');
    const order = 'Applications must close on or after the day they open.';
    expect(find.text(order), findsNWidgets(2), reason: 'under the field and above the buttons');
    await tester.tap(find.byKey(const ValueKey('composer-save')));
    await settle(tester);
    expect(api.count('POST /mentorship/programmes'), 0);

    // Clearing it lets the form go.
    await tester.tap(find.byKey(const ValueKey('cohort-closes-clear')));
    await tester.pump();
    expect(find.text(order), findsNothing);
    await _pickDay(tester, 'cohort-starts', '20');
    await _pickDay(tester, 'cohort-ends', '18');
    expect(find.text('The cohort must end on or after the day it starts.'), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('cohort-ends-clear')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('composer-save')));
    await settle(tester);
    final body = api.bodyOf('POST /mentorship/programmes')! as Map;
    expect(body['applicationsOpenAt'], DateTime(2026, 12, 15).toUtc().toIso8601String());
    expect(body['startsAt'], DateTime(2026, 12, 20).toUtc().toIso8601String());
    expect(body.containsKey('applicationsCloseAt'), isFalse);
    expect(body.containsKey('endsAt'), isFalse);
  });

  testWidgets('places that are not a whole number of one or more hold the save', (tester) async {
    phone(tester, height: 4000);
    final api = _api();
    await pumpApp(
      tester,
      _host((c) => openNewCohort(c, repository: CohortOrganiserRepository(api: api.client())), <String>[]),
    );
    await tester.tap(find.text('Go'));
    await settle(tester);
    await _type(tester, 'cohort-name', 'Graduate Intake 2027');
    await _type(tester, 'cohort-mentor-places', '0');
    expect(find.text('Enter a whole number of places, 1 or more, or leave it blank.'), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('composer-save')));
    await settle(tester);
    expect(api.count('POST /mentorship/programmes'), 0);
  });

  testWidgets('the API\'s refusal stays on the form with what was typed', (tester) async {
    phone(tester, height: 4000);
    final api = _api(
      create: (_) => refuse('You can run 3 cohorts at a time. Close or cancel one before opening another.'),
    );
    await pumpApp(
      tester,
      _host((c) => openNewCohort(c, repository: CohortOrganiserRepository(api: api.client())), <String>[]),
    );
    await tester.tap(find.text('Go'));
    await settle(tester);
    await _type(tester, 'cohort-name', 'Graduate Intake 2027');
    await tester.tap(find.byKey(const ValueKey('composer-save')));
    await settle(tester);
    expect(find.text('You can run 3 cohorts at a time. Close or cancel one before opening another.'), findsOneWidget);
    expect(find.byType(CohortComposerScreen), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Graduate Intake 2027'), findsOneWidget);
  });

  testWidgets('Edit Cohort opens filled in, and Save Changes sends back what the form does not show', (tester) async {
    phone(tester, height: 4000);
    final api = _api();
    // Applications open on 15 Dec, stored as that day's midnight on the phone's clock: east of Greenwich, as in India,
    // its UTC day is the 14th, so a form that read the UTC day would show the day before (F4R-1).
    final opens = DateTime(2026, 12, 15).toUtc().toIso8601String();
    // A description the editor would write otherwise (it writes every heading as <h3>), so an untouched one that went
    // back as the editor's own HTML would show in the body (F4R-3).
    const about = '<h2>Plan</h2><p>Twelve weeks of fortnightly sessions.</p>';
    final existing = CohortDetail.fromJson({
      ..._cohort(status: 'OPEN'),
      'applicationsOpenAt': opens,
      'detailHtml': about,
    });
    final saved = <bool>[];
    await pumpApp(
      tester,
      _host(
        (c) async => saved.add(await editCohort(c, existing, repository: CohortOrganiserRepository(api: api.client()))),
        <String>[],
      ),
    );
    await tester.tap(find.text('Go'));
    await settle(tester);

    expect(find.text('Edit Cohort'), findsOneWidget);
    expect(find.text('Changes are live the moment you save.'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Graduate Intake 2027'), findsOneWidget);
    expect(find.widgetWithText(TextField, '12'), findsOneWidget);
    expect(find.byKey(const ValueKey('chip-Hybrid work')), findsOneWidget);
    expect(find.byKey(const ValueKey('chip-Facility Management')), findsOneWidget);
    expect(find.textContaining('Twelve weeks of fortnightly sessions.'), findsOneWidget);
    // The day the form shows is the stored moment's day on the phone's clock.
    expect(
      find.descendant(of: find.byKey(const ValueKey('cohort-opens')), matching: find.text('Tue 15 Dec')),
      findsOneWidget,
    );
    expect(find.text('Save Changes'), findsOneWidget);
    // A new cohort's draft note is the create form's alone.
    expect(find.byKey(const ValueKey('composer-footnote')), findsNothing);

    await _type(tester, 'cohort-name', 'Graduate Intake 2027 — Bengaluru');
    await tester.tap(find.byKey(const ValueKey('composer-save')));
    await settle(tester);

    expect(api.bodyOf('PATCH /mentorship/programmes/p-1'), {
      'name': 'Graduate Intake 2027 — Bengaluru',
      'summary': 'For graduates in their first year of facility management.',
      // Untouched, the description goes back as it came, not as the editor would write it.
      'detailHtml': about,
      // The website's edit cleared these three, which its form does not show.
      'coverUrl': '/uploads/cohort-cover.webp',
      'chapterId': 'ch-blr',
      'applicationsOpenAt': opens,
      'applicationsCloseAt': '2027-01-09T18:30:00.000Z',
      'startsAt': '2027-01-14T18:30:00.000Z',
      'endsAt': '2027-04-14T18:30:00.000Z',
      'menteeCapacity': 12,
      'mentorCapacity': 4,
      'focusAreas': ['Hybrid work'],
      'competencies': ['Facility Management'],
    });
    expect(saved, [true]);
    expect(find.text('Go'), findsOneWidget);
  });

  testWidgets('the form and the page say which website page they stand for', (tester) async {
    phone(tester, height: 4000);
    // As above: the API answers a unique slug, '…-2', and the new page stands for that address (F4R-4).
    final api = _api(create: (_) => _cohort(slug: 'graduate-intake-2027-2'));
    api.routes['GET /mentorship/programmes/graduate-intake-2027-2'] = (_) => _cohort(slug: 'graduate-intake-2027-2');
    await pumpApp(
      tester,
      _host((c) => openNewCohort(c, repository: CohortOrganiserRepository(api: api.client())), <String>[]),
    );
    await tester.tap(find.text('Go'));
    await settle(tester);
    expect(find.byWidgetPredicate((w) => w is SitePlace && w.path == newCohortPath), findsOneWidget);
    await _type(tester, 'cohort-name', 'Graduate Intake 2027');
    await tester.tap(find.byKey(const ValueKey('composer-save')));
    await settle(tester);
    expect(
      find.byWidgetPredicate((w) => w is SitePlace && w.path == '/mentorship/mentor/programmes/graduate-intake-2027-2'),
      findsOneWidget,
    );
    expect(cohortManagePath('graduate-intake-2027'), '/mentorship/mentor/programmes/graduate-intake-2027');
  });
}
