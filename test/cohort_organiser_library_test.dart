// The cohort library on the organiser's page (the website's `ResourceShelf` with `programId`): what is shared, opening
// a file or a link, sharing a link or a file with the cohort, and removing one.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_manage.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_repository.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';

import 'mentoring_fakes.dart';

Map<String, Object?> _cohort() => {
  'id': 'p-1',
  'slug': 'graduate-intake-2027',
  'name': 'Graduate Intake 2027',
  'summary': null,
  'coverUrl': null,
  'status': 'RUNNING',
  'applicationsOpenAt': null,
  'applicationsCloseAt': null,
  'startsAt': null,
  'endsAt': null,
  'menteeCapacity': null,
  'mentorCapacity': null,
  'focusAreas': const <Object>[],
  'competencies': const <Object>[],
  'chapter': null,
  'council': null,
  'organiser': {'id': 'u-meera', 'firstName': 'Meera', 'lastName': 'Krishnan', 'avatarUrl': null},
  'enrolmentCount': 0,
  'mentorshipCount': 0,
  'createdAt': '2026-12-01T05:00:00.000Z',
  'detailHtml': null,
  'menteesTaken': 0,
  'mentorsTaken': 0,
  'myEnrolments': const <Object>[],
  'canOrganise': true,
};

final _handbook = {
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
};

final _deck = {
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
};

FakeApi _api({List<Map<String, Object?>>? shelf, Map<String, Reply> extra = const {}}) => FakeApi({
  'GET /mentorship/programmes/graduate-intake-2027': (_) => _cohort(),
  'GET /mentorship/programmes/p-1/enrolments': (_) => const <Object>[],
  'GET /mentorship/resources': (_) => shelf ?? [_handbook, _deck],
  'POST /mentorship/resources': (_) => _handbook,
  'DELETE /mentorship/resources/r-handbook': (_) => {'ok': true},
  'GET http://api.test/uploads/onboarding-handbook.pdf': (_) => [37, 80, 68, 70],
  'POST /uploads': (_) => {'url': '/uploads/ab12cd.pdf', 'name': 'cohort-plan.pdf', 'size': 4096},
  ...extra,
});

Future<(FakeApi, LinkRecorder)> _pump(
  WidgetTester tester,
  FakeApi api, {
  Future<PickedShare?> Function()? pickFile,
}) async {
  phone(tester, height: 3600);
  final rec = LinkRecorder();
  await pumpApp(
    tester,
    CohortManageScreen(
      slug: 'graduate-intake-2027',
      repository: CohortOrganiserRepository(api: api.client()),
      links: rec.links,
      pickFile: pickFile,
    ),
  );
  return (api, rec);
}

Finder _inSheet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);

void main() {
  setUp(() => mentoringNow = () => DateTime(2026, 12, 10, 10));
  tearDown(() => mentoringNow = DateTime.now);

  testWidgets('the library lists what is shared, as the pairing\'s library does', (tester) async {
    final (api, _) = await _pump(tester, _api());
    expect(api.queryOf('GET /mentorship/resources'), {'programId': 'p-1'});
    expect(find.text('Onboarding Handbook'), findsOneWidget);
    expect(find.text('Whitepaper · 2 KB · Meera Krishnan'), findsOneWidget);
    expect(find.text('Read chapter 2 before the first session.'), findsOneWidget);
    expect(find.text('Kick-off Deck'), findsOneWidget);
    expect(find.text('Presentation · Aarav Khanna'), findsOneWidget);
    // Remove only where the API allows it.
    expect(find.byKey(const ValueKey('remove-r-handbook')), findsOneWidget);
    expect(find.byKey(const ValueKey('remove-r-deck')), findsNothing);
  });

  testWidgets('a file opens through the session, never a browser link, and a link opens as a link', (tester) async {
    final (api, rec) = await _pump(tester, _api());
    await tester.tap(find.text('Onboarding Handbook'));
    await settle(tester);
    expect(api.count('GET http://api.test/uploads/onboarding-handbook.pdf'), 1);
    expect(rec.shared.single, startsWith('onboarding-handbook.pdf:'));

    final urls = launches(tester);
    await tester.tap(find.text('Kick-off Deck'));
    await settle(tester);
    expect(urls, ['https://slides.example.com/kick-off']);
  });

  testWidgets('nothing shared yet says how to add', (tester) async {
    await _pump(tester, _api(shelf: const []));
    expect(find.text('Nothing Shared Yet'), findsOneWidget);
    expect(find.text('Add a link or upload a file. Everyone here can open it.'), findsOneWidget);
  });

  testWidgets('a link is shared with the cohort, checked as the pairing\'s form checks it', (tester) async {
    final (api, _) = await _pump(tester, _api());
    final before = api.count('GET /mentorship/resources');
    await tester.tap(find.text('Share a Link or File'));
    await settle(tester);
    expect(_inSheet(find.text('Share a Link')), findsOneWidget);
    expect(_inSheet(find.text('Everyone accepted onto the cohort can open it.')), findsOneWidget);

    await tester.tap(_inSheet(find.text('Share')));
    await settle(tester);
    expect(_inSheet(find.text('Enter a title of at least 2 characters.')), findsOneWidget);

    await tester.enterText(_inSheet(find.byKey(const ValueKey('resource-title'))), 'Reading List');
    await tester.tap(_inSheet(find.text('Share')));
    await settle(tester);
    expect(_inSheet(find.text('Paste the link to share.')), findsOneWidget);

    await tester.enterText(_inSheet(find.byKey(const ValueKey('resource-url'))), 'example.com/reading');
    await tester.tap(_inSheet(find.text('Template')));
    await tester.enterText(_inSheet(find.byKey(const ValueKey('resource-note'))), 'Start with the first three.');
    await tester.tap(_inSheet(find.text('Share')));
    await settle(tester);

    expect(api.bodyOf('POST /mentorship/resources'), {
      'programId': 'p-1',
      'title': 'Reading List',
      'kind': 'TEMPLATE',
      'url': 'https://example.com/reading',
      'note': 'Start with the first three.',
    });
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Shared.'), findsOneWidget);
    expect(api.count('GET /mentorship/resources'), greaterThan(before));
  });

  testWidgets('a file is uploaded as a mentorship resource and shared with the cohort', (tester) async {
    final (api, _) = await _pump(
      tester,
      _api(),
      pickFile: () async => PickedShare(
        bytes: Uint8List.fromList(List.filled(4096, 1)),
        name: 'cohort-plan.pdf',
        mimeType: 'application/pdf',
      ),
    );
    await tester.tap(find.text('Share a Link or File'));
    await settle(tester);
    await tester.tap(_inSheet(find.byKey(const ValueKey('share-file'))));
    await tester.pump();
    await tester.tap(_inSheet(find.byKey(const ValueKey('choose-file'))));
    await settle(tester);
    expect(_inSheet(find.text('cohort-plan.pdf · 4 KB')), findsOneWidget);
    await tester.tap(_inSheet(find.text('Share')));
    await settle(tester);

    expect(api.queryOf('POST /uploads'), {'purpose': 'mentorship-resource'});
    expect(api.bodyOf('POST /mentorship/resources'), {
      'programId': 'p-1',
      'title': 'cohort-plan',
      'kind': 'OTHER',
      'uploadId': 'ab12cd.pdf',
      'fileName': 'cohort-plan.pdf',
      'fileSize': 4096,
    });
  });

  testWidgets('Remove takes it off the shelf, and a refusal says why', (tester) async {
    final (api, _) = await _pump(tester, _api());
    final before = api.count('GET /mentorship/resources');
    await tester.tap(find.byKey(const ValueKey('remove-r-handbook')));
    await settle(tester);
    expect(api.count('DELETE /mentorship/resources/r-handbook'), 1);
    expect(find.text('Removed.'), findsOneWidget);
    // The shelf is read again, as after Share, so it shows what the API now holds (F4R-5).
    expect(api.count('GET /mentorship/resources'), greaterThan(before));

    api.routes['DELETE /mentorship/resources/r-handbook'] = (_) =>
        refuse('Only the person who shared it can remove it.', status: 403);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('remove-r-handbook')));
    await settle(tester);
    expect(find.text('Only the person who shared it can remove it.'), findsOneWidget);
  });

  testWidgets('a library that cannot be read says so with Try Again, and the rest of the page still shows', (
    tester,
  ) async {
    final (api, _) = await _pump(
      tester,
      _api(extra: {'GET /mentorship/resources': (_) => refuse('Shared resources could not be loaded.', status: 500)}),
    );
    expect(find.text('Unable to Load the Library'), findsOneWidget);
    expect(find.text('Mentees'), findsOneWidget);
    api.routes['GET /mentorship/resources'] = (_) => [_handbook];
    await tester.tap(find.text('Try Again'));
    await settle(tester);
    expect(find.text('Onboarding Handbook'), findsOneWidget);
  });
}
