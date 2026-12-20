import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/jobs/employer/applicants_controller.dart';
import 'package:icr_mobile/features/jobs/employer/hiring_models.dart';
import 'package:icr_mobile/features/jobs/employer/pipeline/pipeline_models.dart';

import 'helpers/fonts.dart';
import 'hiring_fakes.dart';
import 'pipeline_fakes.dart';

/// A job's pipeline as the API serves it since 1 Nov 2026: the counts from the summary, the rows 50 at a time, and
/// nobody skipped or shown twice when rows leave the stage on show. 120 applicants unless a test says otherwise
/// (`pagedStages`: Applied 70, Screening 20, Interview 15, Offer 5, Hired 3, Rejected 7; 37 never opened).

Key _k(String key) => ValueKey(key);

typedef _PageQuery = ({
  String jobId,
  String? stage,
  String sort,
  int? minRating,
  bool qualifiedOnly,
  int page,
  int limit,
});
typedef _SummaryQuery = ({String jobId, String? stage, int? minRating, bool qualifiedOnly});

/// [PagedHiring] whose replies can be held back, as a slow network does: a read is made when it is asked (the rows as
/// they are then) and its reply waits while [holdPage] or [holdSummary] says so, until [releaseAll].
class _HeldHiring extends PagedHiring {
  bool Function(_PageQuery query) holdPage = (_) => false;
  bool Function(_SummaryQuery query) holdSummary = (_) => false;

  /// Counts to answer in place of the demo's, when it gives any.
  PipelineSummary? Function(_SummaryQuery query) summaryReply = (_) => null;

  final _held = <Completer<void>>[];

  Future<T> _maybeHold<T>(bool hold, Future<T> answer) async {
    if (!hold) return answer;
    final gate = Completer<void>();
    _held.add(gate);
    await gate.future;
    return answer;
  }

  /// Lets every held reply go, oldest first, and any held while doing so.
  Future<void> releaseAll() async {
    while (_held.isNotEmpty) {
      _held.removeAt(0).complete();
      await pumpEventQueue();
    }
  }

  @override
  Future<ApplicantsPage> applicants(
    String jobId, {
    String? stage,
    String sort = 'recent',
    int? minRating,
    bool qualifiedOnly = false,
    int page = 1,
    int limit = pipelinePageSize,
  }) {
    final query = (
      jobId: jobId,
      stage: stage,
      sort: sort,
      minRating: minRating,
      qualifiedOnly: qualifiedOnly,
      page: page,
      limit: limit,
    );
    final answer = super.applicants(
      jobId,
      stage: stage,
      sort: sort,
      minRating: minRating,
      qualifiedOnly: qualifiedOnly,
      page: page,
      limit: limit,
    );
    return _maybeHold(holdPage(query), answer);
  }

  @override
  Future<PipelineSummary> pipelineSummary(String jobId, {String? stage, int? minRating, bool qualifiedOnly = false}) {
    final query = (jobId: jobId, stage: stage, minRating: minRating, qualifiedOnly: qualifiedOnly);
    final own = summaryReply(query);
    final answer = own != null
        ? Future.value(own)
        : super.pipelineSummary(jobId, stage: stage, minRating: minRating, qualifiedOnly: qualifiedOnly);
    return _maybeHold(holdSummary(query), answer);
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(_k(key)));
  await tester.tap(find.byKey(_k(key)));
  await tester.pumpAndSettle();
}

Future<void> _menu(WidgetTester tester, String id, String item) async {
  await tester.ensureVisible(find.byKey(_k('applicant-menu-$id')));
  await tester.tap(find.byKey(_k('applicant-menu-$id')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('the counts come from the summary', () {
    testWidgets('the tabs and the header count everyone, though the page holds 50', (tester) async {
      final repo = PagedHiring();
      await openApplicants(tester, repo);
      expect(await tabLabels(tester), [
        'All 120',
        'Applied 70',
        'Screening 20',
        'Interview 15',
        'Offer 5',
        'Hired 3',
        'Rejected 7',
      ]);
      expect(find.text('120 applicants • 37 not viewed'), findsOneWidget);
      expect(shownIds(tester), hasLength(50));
      final asked = repo.applicantQueries.single;
      expect((asked.page, asked.limit, asked.stage), (1, 50, null));
      expect(repo.summaryQueries.single.stage, isNull);
    });

    testWidgets('"not viewed" is the summary\'s, not the rows on show', (tester) async {
      // The first page holds 30 unopened; the summary counts every stage.
      final repo = PagedHiring(unviewed: const {'APPLIED': 30, 'SCREENING': 7, 'REJECTED': 2});
      await openApplicants(tester, repo);
      expect(find.text('120 applicants • 39 not viewed'), findsOneWidget);
    });

    testWidgets('a stage tab asks the summary for that stage, and the list for that stage', (tester) async {
      final repo = PagedHiring();
      await openApplicants(tester, repo);
      await _tap(tester, 'stage-SCREENING');
      expect(repo.applicantQueries.last.stage, 'SCREENING');
      expect(repo.summaryQueries.last.stage, 'SCREENING');
      expect(shownIds(tester), hasLength(20));
      expect(find.byKey(_k('view-more')), findsNothing, reason: 'all 20 are on the first page');
      expect((await tabLabels(tester)).first, 'All 120', reason: 'the tabs still count every stage');
    });

    testWidgets('after a move the summary is read again, and its numbers replace the guess', (tester) async {
      final repo = PagedHiring();
      await openApplicants(tester, repo);
      final first = (await repo.idsAt('APPLIED')).first;
      final before = repo.summaryQueries.length;
      repo.summaryAnswer = (q) async => const PipelineSummary(
        stageCounts: {'APPLIED': 60, 'SCREENING': 31, 'INTERVIEW': 15, 'OFFER': 5, 'HIRED': 3, 'REJECTED': 7},
        unviewed: 12,
      );
      await _menu(tester, first, 'Move to Screening');
      expect(repo.moves.single, (id: first, stage: 'SCREENING', note: null));
      expect(repo.summaryQueries.length, before + 1);
      expect((await tabLabels(tester)).sublist(1, 3), ['Applied 60', 'Screening 31'], reason: 'not the guessed 69');
      expect(find.text('121 applicants • 12 not viewed'), findsOneWidget);
    });

    testWidgets('a summary that cannot be read leaves the list, the tabs without numbers and no count line', (
      tester,
    ) async {
      final repo = PagedHiring()..failures['pipelineSummary'] = ApiError('We could not reach ICR.');
      await openApplicants(tester, repo);
      expect(shownIds(tester), hasLength(50));
      expect(await tabLabels(tester), ['All', 'Applied', 'Screening', 'Interview', 'Offer', 'Hired', 'Rejected']);
      expect(find.byKey(_k('applicants-total')), findsNothing);
      expect(find.byKey(_k('applicants-error')), findsNothing);

      // It comes back with the next read.
      repo.failures.remove('pipelineSummary');
      await _tap(tester, 'stage-APPLIED');
      expect((await tabLabels(tester))[1], 'Applied 70');
    });

    testWidgets('a list that cannot be read says why, with the API\'s sentence', (tester) async {
      final repo = PagedHiring()..failures['applicants'] = ApiError('This job belongs to a different office.');
      await openApplicants(tester, repo);
      expect(find.byKey(_k('applicants-error')), findsOneWidget);
      expect(find.text('This job belongs to a different office.'), findsOneWidget);
    });
  });

  group('paging', () {
    testWidgets('View More reads page 2, then 3; everyone once, and no View More at the end', (tester) async {
      final repo = PagedHiring();
      await openApplicants(tester, repo);
      expect(find.byKey(_k('view-more')), findsOneWidget);
      await _tap(tester, 'view-more');
      expect(repo.applicantQueries.last.page, 2);
      expect(shownIds(tester), hasLength(100));
      await _tap(tester, 'view-more');
      expect(repo.applicantQueries.last.page, 3);
      final ids = shownIds(tester);
      expect(ids, hasLength(120));
      expect(ids.toSet(), hasLength(120), reason: 'nobody twice');
      expect(find.byKey(_k('view-more')), findsNothing);
      expect(repo.summaryQueries, hasLength(1), reason: 'a page adds rows, not counts');
    });

    testWidgets('a row that leaves the stage on show lets the next one up: View More skips nobody', (tester) async {
      final repo = PagedHiring();
      await openApplicants(tester, repo, stage: 'APPLIED');
      final applied = await repo.idsAt('APPLIED');
      expect(shownIds(tester), applied.take(50).toList());
      final tenth = applied[9];

      await _menu(tester, tenth, 'Move to Screening');
      expect(find.byKey(_k('applicant-$tenth')), findsNothing, reason: 'it left the Applied tab');
      final reread = repo.applicantQueries.last;
      expect((reread.page, reread.stage), (1, 'APPLIED'), reason: 'the last page read is read again');
      expect(shownIds(tester), hasLength(50), reason: 'the 51st slid up into the gap');

      await _tap(tester, 'view-more');
      final remaining = await repo.idsAt('APPLIED');
      expect(remaining, hasLength(69));
      expect(shownIds(tester), remaining, reason: 'every one of the 69, once, in order');
      expect(find.byKey(_k('view-more')), findsNothing);
    });

    testWidgets('a filter, a sort or a stage starts again at page 1', (tester) async {
      final repo = PagedHiring();
      await openApplicants(tester, repo);
      await _tap(tester, 'view-more');
      expect(shownIds(tester), hasLength(100));
      await tester.tap(find.byKey(_k('applicants-sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Best Match').last);
      await tester.pumpAndSettle();
      expect(repo.applicantQueries.last.page, 1);
      expect(shownIds(tester), hasLength(50));
    });
  });

  group('the header', () {
    testWidgets('opened with no title, the job is read and named', (tester) async {
      final repo = PagedHiring();
      await openApplicants(tester, repo, title: null);
      expect(repo.jobReads, ['job-open']);
      expect(tester.widget<Text>(find.byKey(_k('applicants-job'))).data, 'Facilities Operations Lead');
    });

    testWidgets('opened with a title, the job is not read', (tester) async {
      final repo = PagedHiring();
      await openApplicants(tester, repo);
      expect(repo.jobReads, isEmpty);
    });

    testWidgets('a job that cannot be read leaves the header to the counts', (tester) async {
      final repo = PagedHiring()..failures['pipelineJob'] = ApiError('Job not found');
      await openApplicants(tester, repo, title: null);
      expect(find.byKey(_k('applicants-job')), findsNothing);
      expect(find.text('120 applicants • 37 not viewed'), findsOneWidget);
    });
  });

  group('when a list holds nobody', () {
    testWidgets('each empty stage says what the website says, with no button', (tester) async {
      const words = {
        'APPLIED': (
          'No Applicants Yet',
          'There are no new applicants right now. Share the job link or source candidates to build your pipeline.',
        ),
        'SCREENING': ('No Candidates in Screening', 'No candidates are in screening. Move one from Applied.'),
        'INTERVIEW': (
          'No Interviews Yet',
          'No interviews are in progress. Move a screened candidate to this stage to schedule one.',
        ),
        'OFFER': (
          'No Offers Yet',
          'No offers have been sent. Candidates move here once you send them an offer from their profile.',
        ),
        'HIRED': ('No Hires Yet', 'No hires yet. Accepted offers land here automatically.'),
        'REJECTED': (
          'No Rejected Candidates',
          'No candidates have been rejected. A rejection is final, so candidates listed here cannot be moved back.',
        ),
      };
      for (final MapEntry(key: stage, value: (title, body)) in words.entries) {
        // One applicant somewhere else, so the job is not empty.
        final repo = PagedHiring(stages: {stage == 'APPLIED' ? 'HIRED' : 'APPLIED': 1}, unviewed: const {});
        await tester.pumpWidget(const SizedBox());
        await openApplicants(tester, repo, stage: stage, size: const Size(390, 1600));
        expect(find.byKey(_k('applicants-empty')), findsOneWidget, reason: stage);
        expect(find.text(title), findsOneWidget, reason: stage);
        expect(find.text(body), findsOneWidget, reason: stage);
        expect(find.byType(OutlinedButton), findsNothing, reason: '$stage: nothing to clear');
      }
    });

    testWidgets('filters that leave nobody offer Clear Filters, which keeps the stage', (tester) async {
      final repo = SpyHiring();
      await openApplicants(tester, repo, stage: 'APPLIED', size: const Size(390, 1600));
      await tester.tap(find.byKey(_k('applicants-rating')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5 Stars and Up'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_k('applicants-qualified')));
      await tester.pumpAndSettle();
      expect(find.text('No Candidates Match These Filters'), findsOneWidget);
      expect(find.text('Loosen or clear the filters to see the rest of your pipeline.'), findsOneWidget);

      await tester.tap(find.text('Clear Filters'));
      await tester.pumpAndSettle();
      final q = repo.applicantQueries.last;
      expect((q.stage, q.minRating, q.qualifiedOnly), ('APPLIED', null, false));
      expect(find.byKey(_k('applicant-app-aarav')), findsOneWidget);
      expect(find.text('5+ Stars'), findsNothing);
    });

    testWidgets('a job nobody has applied to says so, in the website\'s words', (tester) async {
      await openApplicants(
        tester,
        SpyHiring(),
        jobId: 'job-quiet',
        title: 'Energy Manager',
        size: const Size(390, 1600),
      );
      expect(find.byKey(_k('applicants-empty')), findsOneWidget);
      expect(find.text('No Applicants Yet'), findsOneWidget);
      expect(
        find.text(
          'Candidates who apply will appear here, organised by stage. Share the public job link or source candidates '
          'to get started.',
        ),
        findsOneWidget,
      );
      expect(find.text('No applicants yet'), findsOneWidget, reason: 'the header line');
    });

    testWidgets('a stage tab on a job nobody has applied to says the job is empty', (tester) async {
      await openApplicants(tester, SpyHiring(), jobId: 'job-quiet', stage: 'SCREENING', size: const Size(390, 1600));
      expect(find.text('No Applicants Yet'), findsOneWidget);
      expect(find.text('No Candidates in Screening'), findsNothing);
    });
  });

  testWidgets('the unviewed dot is on any row nobody opened, Screening included', (tester) async {
    final repo = PagedHiring();
    await openApplicants(tester, repo, stage: 'SCREENING');
    final screening = await repo.idsAt('SCREENING');
    final dots = [
      for (final id in screening)
        if (find.byKey(_k('unviewed-$id')).evaluate().isNotEmpty) id,
    ];
    expect(dots, hasLength(7));
  });

  group('the controller', () {
    test('pages without doubling, and a refused page keeps what is on show', () async {
      final repo = PagedHiring();
      final c = ApplicantsController(repo, jobId: 'job-open', jobTitle: 'Facilities Operations Lead');
      addTearDown(c.dispose);
      await c.start();
      expect((c.applicants.length, c.hasMore, c.total, c.unviewed), (50, true, 120, 37));
      repo.failures['applicants'] = ApiError('We could not reach ICR.');
      await c.loadMore();
      expect((c.applicants.length, c.hasMore), (50, true));
      repo.failures.remove('applicants');
      await c.loadMore();
      await c.loadMore();
      expect(c.applicants.map((a) => a.id).toSet(), hasLength(120));
      expect(c.hasMore, isFalse);
      await c.loadMore();
      expect(repo.applicantQueries.last.page, 3, reason: 'nothing past the end is asked');
    });

    test('a reply to an older choice is dropped: the stage tapped last is the one on show', () async {
      final repo = _HeldHiring();
      final c = ApplicantsController(repo, jobId: 'job-open', jobTitle: 'x');
      addTearDown(c.dispose);
      await c.start();
      // Applied's page and counts wait; Hired's answer at once, so the older choice's reply lands last.
      repo.holdPage = (q) => q.stage == 'APPLIED';
      repo.holdSummary = (q) => q.stage == 'APPLIED';
      repo.summaryReply = (q) =>
          q.stage == 'APPLIED' ? const PipelineSummary(stageCounts: {'APPLIED': 999}, unviewed: 999) : null;
      final slow = c.selectStage('APPLIED');
      await c.selectStage('HIRED');
      expect((c.stage, c.applicants.length), ('HIRED', 3));
      await repo.releaseAll();
      await slow;
      expect(c.stage, 'HIRED');
      expect(c.applicants.map((a) => a.stage).toSet(), {'HIRED'});
      expect(c.applicants, hasLength(3));
      expect((c.total, c.unviewed, c.loading), (120, 37, false), reason: 'the older choice\'s counts are dropped too');
    });

    test('a page asked before a new choice is dropped when it lands after it', () async {
      final repo = _HeldHiring();
      final c = ApplicantsController(repo, jobId: 'job-open', jobTitle: 'x');
      addTearDown(c.dispose);
      await c.start();
      repo.holdPage = (q) => q.page == 2;
      final more = c.loadMore();
      await pumpEventQueue();
      repo.holdPage = (_) => false;
      await c.selectStage('SCREENING');
      await repo.releaseAll();
      await more;
      expect(c.applicants, hasLength(20));
      expect(c.applicants.map((a) => a.stage).toSet(), {'SCREENING'});
      expect(c.hasMore, isFalse);
    });

    test('the page read again after a row left is dropped when another stage is on show by then', () async {
      final repo = _HeldHiring();
      final c = ApplicantsController(repo, jobId: 'job-open', jobTitle: 'x', stage: 'APPLIED');
      addTearDown(c.dispose);
      await c.start();
      repo.holdPage = (q) => q.stage == 'APPLIED';
      expect(await c.move(c.applicants[2], 'SCREENING'), isNull);
      await pumpEventQueue();
      repo.holdPage = (_) => false;
      await c.selectStage('HIRED');
      await repo.releaseAll();
      expect(c.applicants.map((a) => a.stage).toSet(), {'HIRED'});
      expect(c.applicants, hasLength(3));
    });

    test('counts read after a move are dropped when a later read has already answered', () async {
      final repo = _HeldHiring();
      final c = ApplicantsController(repo, jobId: 'job-open', jobTitle: 'x');
      addTearDown(c.dispose);
      await c.start();
      final [first, second, ...] = c.applicants.where((a) => a.stage == 'APPLIED').toList();
      // The counts read after the first move wait and answer last, with numbers older than the second's.
      repo.holdSummary = (_) => true;
      repo.summaryReply = (_) => const PipelineSummary(
        stageCounts: {'APPLIED': 69, 'SCREENING': 21, 'INTERVIEW': 15, 'OFFER': 5, 'HIRED': 3, 'REJECTED': 7},
        unviewed: 36,
      );
      expect(await c.move(first, 'SCREENING'), isNull);
      await pumpEventQueue();
      repo.holdSummary = (_) => false;
      repo.summaryReply = (_) => const PipelineSummary(
        stageCounts: {'APPLIED': 68, 'SCREENING': 22, 'INTERVIEW': 15, 'OFFER': 5, 'HIRED': 3, 'REJECTED': 7},
        unviewed: 35,
      );
      expect(await c.move(second, 'SCREENING'), isNull);
      await pumpEventQueue();
      expect((c.count('APPLIED'), c.count('SCREENING'), c.unviewed), (68, 22, 35));
      await repo.releaseAll();
      expect(
        (c.count('APPLIED'), c.count('SCREENING'), c.unviewed),
        (68, 22, 35),
        reason: 'the older reply is dropped',
      );
    });

    test('View More while the pages on show are read again: everyone once, nobody skipped', () async {
      final repo = _HeldHiring();
      final c = ApplicantsController(repo, jobId: 'job-open', jobTitle: 'x');
      addTearDown(c.dispose);
      await c.start();
      await c.loadMore();
      expect(c.applicants, hasLength(100));
      // Coming back from an applicant reads pages 1 and 2 again; they wait, and View More's page 3 lands first.
      repo.holdPage = (q) => q.page <= 2;
      final reload = c.reload();
      await pumpEventQueue();
      await c.loadMore();
      expect((c.applicants.length, c.hasMore), (120, false));
      repo.holdPage = (_) => false;
      await repo.releaseAll();
      await reload;
      while (c.hasMore) {
        await c.loadMore();
      }
      final ids = [for (final a in c.applicants) a.id];
      expect(ids, hasLength(120));
      expect(ids.toSet(), hasLength(120), reason: 'nobody twice');
      expect(c.hasMore, isFalse);
    });

    test('a row rejected while the pages on show are read again stays rejected', () async {
      final repo = _HeldHiring();
      final c = ApplicantsController(repo, jobId: 'job-open', jobTitle: 'x');
      addTearDown(c.dispose);
      await c.start();
      final row = c.applicants.firstWhere((a) => a.stage == 'APPLIED');
      // The read made before the rejection answers after it, with the row still Applied.
      repo.holdPage = (_) => true;
      final reload = c.reload();
      await pumpEventQueue();
      repo.holdPage = (_) => false;
      expect(await c.reject(row, const RejectDecision(RejectionReason.salary)), isNull);
      await repo.releaseAll();
      await reload;
      final now = c.applicants.firstWhere((a) => a.id == row.id);
      expect((now.stage, now.rejectionReason), ('REJECTED', 'SALARY'));
      expect(c.applicants, hasLength(50));
    });

    test('a row that left the stage tab while the pages are read again does not come back', () async {
      final repo = _HeldHiring();
      final c = ApplicantsController(repo, jobId: 'job-open', jobTitle: 'x', stage: 'APPLIED');
      addTearDown(c.dispose);
      await c.start();
      final row = c.applicants[4];
      repo.holdPage = (_) => true;
      final reload = c.reload();
      await pumpEventQueue();
      repo.holdPage = (_) => false;
      expect(await c.move(row, 'SCREENING'), isNull);
      await pumpEventQueue();
      await repo.releaseAll();
      await reload;
      expect(c.applicants.any((a) => a.id == row.id), isFalse);
      expect([for (final a in c.applicants) a.id], (await repo.idsAt('APPLIED')).take(50).toList());
    });

    test('a detail change that takes a row off the tab lets the next one up', () async {
      final repo = PagedHiring();
      final c = ApplicantsController(repo, jobId: 'job-open', jobTitle: 'x', stage: 'APPLIED');
      addTearDown(c.dispose);
      await c.start();
      final row = c.applicants[3];
      await repo.moveStage(row.id, 'INTERVIEW');
      c.changed(row.copyWith(stage: 'INTERVIEW'));
      await pumpEventQueue();
      expect(c.applicants.any((a) => a.id == row.id), isFalse);
      expect(c.applicants, hasLength(50));
      expect(c.count('INTERVIEW'), 16);
      while (c.hasMore) {
        await c.loadMore();
      }
      expect([for (final a in c.applicants) a.id], await repo.idsAt('APPLIED'));
    });

    test('an applicant who withdrew is never a row', () async {
      final repo = PagedHiring(stages: const {'APPLIED': 3, 'WITHDRAWN': 2}, unviewed: const {});
      final c = ApplicantsController(repo, jobId: 'job-open', jobTitle: 'x');
      addTearDown(c.dispose);
      await c.start();
      expect(c.applicants, hasLength(3));
      expect(c.total, 3);
      expect(<Applicant>[
        for (final a in c.applicants)
          if (a.stage == 'WITHDRAWN') a,
      ], isEmpty);
    });
  });
}
