import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_cohorts.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show PillTone, StatusPill;

import 'helpers/fonts.dart';
import 'helpers/mentoring_cast.dart';

/// RL-6 (10 Dec 2026): a cohort the member runs that takes applications reads "Applications Open", the app's word for
/// that state everywhere else (`Programme.statusLabel`), never a bare "Open" beside the "Open" button of a place on
/// another cohort; and one past its closing day reads "Applications Closed" in grey, as the cohort's own page does.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Future<void> pumpCohorts(
    WidgetTester tester,
    List<OrganisedCohort> organising, {
    double width = 390,
    Future<void> Function()? onRefresh,
    LinkRecorder? links,
  }) async {
    tester.view.physicalSize = Size(width * 2, 1700);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      Scaffold(
        body: CohortsBody(
          organising: organising,
          places: const [
            ProgrammeEnrolment(
              id: 'e-1',
              programId: 'p-other',
              role: ProgrammeRole.mentee,
              status: 'APPLIED',
              programme: null,
            ),
          ],
          loading: false,
          error: null,
          onRefresh: onRefresh ?? () async {},
          links: (links ?? LinkRecorder()).links,
        ),
      ),
    );
  }

  StatusPill pillOf(WidgetTester tester, String id) => tester.widget<StatusPill>(
    find.descendant(of: find.byKey(ValueKey('cohort-$id')), matching: find.byType(StatusPill)),
  );

  testWidgets('an OPEN cohort with no closing day reads "Applications Open"; "Open" is only the place\'s button', (
    tester,
  ) async {
    await pumpCohorts(tester, [
      const OrganisedCohort(id: 'c-1', slug: 'graduate-intake-2027', name: 'Graduate Intake 2027', status: 'OPEN'),
    ]);
    final pill = pillOf(tester, 'c-1');
    expect(pill.label, 'Applications Open');
    expect(pill.tone, PillTone.mint);
    expect(find.text('Open'), findsOneWidget, reason: 'the place on another cohort keeps its Open button');
    expect(
      find.descendant(of: find.byKey(const ValueKey('cohort-place-e-1')), matching: find.text('Open')),
      findsOneWidget,
    );
  });

  testWidgets('an OPEN cohort still before its closing day reads "Applications Open"', (tester) async {
    await pumpCohorts(tester, [
      OrganisedCohort.fromJson({
        'id': 'c-2',
        'slug': 'new-managers-year',
        'name': 'New Managers Year',
        'status': 'OPEN',
        'applicationsCloseAt': iso(designDay(20, 18)),
      }),
    ]);
    expect(pillOf(tester, 'c-2').label, 'Applications Open');
  });

  testWidgets('an OPEN cohort past its closing day reads "Applications Closed" in grey, and still counts as live', (
    tester,
  ) async {
    final past = OrganisedCohort.fromJson({
      'id': 'c-3',
      'slug': 'chiller-cohort',
      'name': 'Chiller Cohort',
      'status': 'OPEN',
      'applicationsCloseAt': iso(designDay(1, 18)),
      'enrolmentCount': 4,
      'mentorshipCount': 1,
    });
    await pumpCohorts(tester, [past]);
    final pill = pillOf(tester, 'c-3');
    expect(pill.label, 'Applications Closed');
    expect(pill.tone, PillTone.grey);
    expect(past.live, isTrue, reason: 'it still counts against the three in flight, as on the website');
    expect(find.textContaining('1 of 3 in flight'), findsOneWidget);
  });

  testWidgets('on a 360 dp phone the longer pill still fits beside a long name and Manage', (tester) async {
    await pumpCohorts(tester, width: 360, [
      OrganisedCohort.fromJson({
        'id': 'c-4',
        'slug': 'facility-managers-fast-track',
        'name': 'Facility Managers Fast Track, January Intake',
        'status': 'OPEN',
        'applicationsCloseAt': iso(designDay(1, 18)),
      }),
    ]);
    expect(tester.takeException(), isNull);
    expect(pillOf(tester, 'c-4').label, 'Applications Closed');
    expect(
      find.descendant(of: find.byKey(const ValueKey('cohort-c-4')), matching: find.text('Manage')),
      findsOneWidget,
    );
  });

  // LB-6 (10 Dec 2026): Open a Cohort and Manage open the app's organiser screens through the links, and the tab reads
  // its list again once the member is back, as the website's list is fresh when they return to it.
  group('back from the organiser\'s screens, the tab reads its list again (LB-6)', () {
    testWidgets('Open a Cohort: the form, then one read of the list', (tester) async {
      final rec = LinkRecorder();
      var refreshes = 0;
      await pumpCohorts(tester, const [], links: rec, onRefresh: () async => refreshes++);
      await tester.tap(find.byKey(const ValueKey('cohorts-open')));
      await tester.pumpAndSettle();
      expect(rec.sites, ['/mentorship/mentor/programmes/new']);
      expect(refreshes, 1, reason: 'read again once the member is back');
    });

    testWidgets('Manage: the cohort\'s own page, then one read of the list', (tester) async {
      final rec = LinkRecorder();
      var refreshes = 0;
      await pumpCohorts(tester, [
        const OrganisedCohort(id: 'c-1', slug: 'graduate-intake-2027', name: 'Graduate Intake 2027', status: 'DRAFT'),
      ], links: rec, onRefresh: () async => refreshes++);
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('cohort-c-1')), matching: find.text('Manage')));
      await tester.pumpAndSettle();
      expect(rec.sites, ['/mentorship/mentor/programmes/graduate-intake-2027']);
      expect(refreshes, 1, reason: 'read again once the member is back');
    });
  });
}
