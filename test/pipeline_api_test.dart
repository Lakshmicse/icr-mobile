import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/jobs/employer/api_hiring_repository.dart';

import 'career_fakes.dart';

/// What the app sends for a job's pipeline and reads back, against the API's own shapes: a page of applicants
/// (`GET /jobs/:id/applications`, `{ data, meta }`), the counts around it (`GET /jobs/:id/applications/summary`), the
/// job's title (`GET /jobs/:id`) and a move or rejection (`PATCH /applications/:id/stage`).

Map<String, Object?> _row(String id, {String stage = 'APPLIED', String? reason}) => {
  'id': id,
  'jobId': 'j1',
  'applicantId': 'u-$id',
  'stage': stage,
  'createdAt': '2026-10-20T10:00:00.000Z',
  'viewedAt': null,
  'rating': null,
  'matchScore': 77,
  'rejectionReason': reason,
  'applicant': {'id': 'u-$id', 'firstName': 'Rhea', 'lastName': 'Shah', 'email': 'rhea@example.test'},
  'resume': {'id': 'r1', 'headline': 'Facilities lead', 'skills': <String>[], 'experienceYears': 8},
  'nextInterview': null,
  'latestOffer': null,
  'qualification': null,
  'currentCompany': 'Northwind',
};

Map<String, Object?> _page(List<Map<String, Object?>> rows, {int page = 1, int total = 120, bool next = true}) => {
  'data': rows,
  'meta': {'page': page, 'limit': 50, 'total': total, 'totalPages': 3, 'hasNext': next, 'hasPrev': page > 1},
};

void main() {
  group('a page of applicants', () {
    test('asks page 1 of 50 and reads the total, whether more follow, and each row\'s rejection reason', () async {
      final api = FakeApi({
        'GET /jobs/j1/applications': (o) =>
            _page([_row('a1'), _row('a2', stage: 'REJECTED', reason: 'POSITION_FILLED')]),
      });
      final page = await ApiHiringRepository(api: fakeClient(api)).applicants('j1');
      final sent = api.last('GET /jobs/j1/applications').queryParameters;
      expect(sent, {'page': 1, 'limit': 50, 'sort': 'recent'});
      expect(page.total, 120);
      expect(page.page, 1);
      expect(page.hasMore, isTrue);
      expect(page.applicants.map((a) => a.id), ['a1', 'a2']);
      expect(page.applicants.last.rejectionReason, 'POSITION_FILLED');
      expect(page.applicants.first.rejectionReason, isNull);
      expect(page.stageCounts, isEmpty, reason: 'the API sends no counts with the list');
    });

    test('sends the stage, sort and filters when set, and the page asked', () async {
      final api = FakeApi({'GET /jobs/j1/applications': (o) => _page([], page: 2, next: false)});
      final page = await ApiHiringRepository(
        api: fakeClient(api),
      ).applicants('j1', stage: 'SCREENING', sort: 'match', minRating: 4, qualifiedOnly: true, page: 2);
      expect(api.last('GET /jobs/j1/applications').queryParameters, {
        'page': 2,
        'limit': 50,
        'stage': 'SCREENING',
        'sort': 'match',
        'minRating': 4,
        'qualifiedOnly': true,
      });
      expect(page.page, 2);
      expect(page.hasMore, isFalse);
    });

    test('a page with no meta still knows whether more follow, from the rows it holds', () async {
      final api = FakeApi({
        'GET /jobs/j1/applications': (o) => {
          'data': [_row('a1')],
        },
      });
      final page = await ApiHiringRepository(api: fakeClient(api)).applicants('j1');
      expect(page.total, 1);
      expect(page.hasMore, isFalse);
    });
  });

  test('the counts are asked with the list\'s filters and read whole', () async {
    final api = FakeApi({
      'GET /jobs/j1/applications/summary': (o) => {
        'stageCounts': {'APPLIED': 4, 'SCREENING': 2, 'REJECTED': 1},
        'reachedCounts': {'APPLIED': 7, 'SCREENING': 3, 'INTERVIEW': 0, 'OFFER': 0, 'HIRED': 0},
        'views': {'all': 4, 'unreviewed': 3, 'top': 1, 'must': 2, 'new': 4},
        'rejectionReasons': {'SALARY': 1},
        'rejectedWithoutReason': 0,
        'averageMatch': 64,
        'qualified': 2,
        'screened': 5,
        'unviewed': 3,
        'skills': [
          {'skill': 'HVAC', 'count': 3},
        ],
      },
    });
    final s = await ApiHiringRepository(
      api: fakeClient(api),
    ).pipelineSummary('j1', stage: 'APPLIED', minRating: 4, qualifiedOnly: true);
    expect(api.calls, ['GET /jobs/j1/applications/summary']);
    expect(api.last('GET /jobs/j1/applications/summary').queryParameters, {
      'stage': 'APPLIED',
      'minRating': 4,
      'qualifiedOnly': true,
    });
    expect(s.total, 7);
    expect(s.count('SCREENING'), 2);
    expect(s.unviewed, 3);
    expect(s.views['unreviewed'], 3);
    expect(s.rejectionReasons, {'SALARY': 1});
    expect(s.averageMatch, 64);
    expect(s.skills.single.skill, 'HVAC');

    await ApiHiringRepository(api: fakeClient(api)).pipelineSummary('j1');
    expect(api.last('GET /jobs/j1/applications/summary').queryParameters, isEmpty);
  });

  test('the job\'s title is read from the job', () async {
    final api = FakeApi({
      'GET /jobs/j1': (o) => {'id': 'j1', 'title': 'Energy Manager', 'status': 'OPEN', 'description': '<p>x</p>'},
    });
    final job = await ApiHiringRepository(api: fakeClient(api)).pipelineJob('j1');
    expect(job.title, 'Energy Manager');
    expect(job.status, 'OPEN');
    expect(api.calls, ['GET /jobs/j1'], reason: 'the title alone: no screening questions are read');
  });

  group('a move', () {
    test('a rejection sends its reason and the message, exactly', () async {
      final api = FakeApi({
        'PATCH /applications/a1/stage': (o) => {'id': 'a1'},
      });
      await ApiHiringRepository(
        api: fakeClient(api),
      ).moveStage('a1', 'REJECTED', rejectionReason: 'POSITION_FILLED', message: 'Hi {first name}');
      expect(api.last('PATCH /applications/a1/stage').data, {
        'stage': 'REJECTED',
        'rejectionReason': 'POSITION_FILLED',
        'message': 'Hi {first name}',
      });
    });

    test(
      'a blank message and a missing note are left out; a plain move sends the stage, and a note when given',
      () async {
        final api = FakeApi({
          'PATCH /applications/a1/stage': (o) => {'id': 'a1'},
        });
        final repo = ApiHiringRepository(api: fakeClient(api));
        await repo.moveStage('a1', 'REJECTED', rejectionReason: 'OTHER', message: '   ');
        expect(api.last('PATCH /applications/a1/stage').data, {'stage': 'REJECTED', 'rejectionReason': 'OTHER'});
        await repo.moveStage('a1', 'SCREENING');
        expect(api.last('PATCH /applications/a1/stage').data, {'stage': 'SCREENING'});
        await repo.moveStage('a1', 'INTERVIEW', note: ' Strong on audits ');
        expect(api.last('PATCH /applications/a1/stage').data, {'stage': 'INTERVIEW', 'note': 'Strong on audits'});
      },
    );

    test('a move the API refuses comes back as its sentence', () async {
      final api = FakeApi({
        'PATCH /applications/a1/stage': (o) => (
          400,
          '{"statusCode":400,"message":"Cannot move application from REJECTED to SCREENING.","error":"Bad Request"}',
        ),
      });
      await expectLater(
        ApiHiringRepository(api: fakeClient(api)).moveStage('a1', 'SCREENING'),
        throwsA(
          isA<ApiError>()
              .having((e) => e.statusCode, 'status', 400)
              .having((e) => e.message, 'message', 'Cannot move application from REJECTED to SCREENING.'),
        ),
      );
    });
  });
}
