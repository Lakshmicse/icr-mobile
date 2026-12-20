import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/features/learning_workspace/api_workspace_repository.dart';
import 'package:icr_mobile/features/learning_workspace/workspace_models.dart';

class _Tokens extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => null;
}

/// Answers each route from a table and records the calls, their queries and bodies.
class _Api implements HttpClientAdapter {
  _Api(this.routes);

  final Map<String, Object Function(RequestOptions options)> routes;
  final List<String> calls = [];
  final List<Map<String, dynamic>> queries = [];
  final List<Object?> bodies = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final key = '${options.method} ${options.path}';
    calls.add(key);
    queries.add(options.queryParameters);
    bodies.add(options.data);
    final handler = routes[key];
    if (handler == null) return ResponseBody.fromString('{"message":"Not found"}', 404, headers: _json);
    final result = handler(options);
    if (result is (int, Object)) return ResponseBody.fromString(jsonEncode(result.$2), result.$1, headers: _json);
    if (result is List<int>) return ResponseBody.fromBytes(result, 200);
    return ResponseBody.fromString(jsonEncode(result), 200, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

ApiWorkspaceRepository _repo(_Api api) {
  final client = ApiClient(tokens: _Tokens(), baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return ApiWorkspaceRepository(api: client);
}

const _workspace = {
  'course': {
    'id': 'course-1',
    'code': 'CFM-101',
    'title': 'Facility Basics',
    'slug': 'facility-basics',
    'level': 'FOUNDATION',
    'cpdCredits': 4,
    'certificateEnabled': true,
  },
  'enrollment': {'id': 'e1', 'status': 'CONFIRMED', 'completedAt': null},
  'modules': [
    {
      'id': 'm1',
      'title': 'Basics',
      'summary': 'What a facility manager does.',
      'durationMin': 90,
      'topics': ['Hard services', 'Soft services'],
      'sortOrder': 0,
      'materials': [
        {
          'id': 'mm1',
          'kind': 'FILE',
          'title': 'Notes',
          'description': null,
          'url': '/uploads/notes.pdf',
          'fileSize': 1200,
          'mimeType': 'application/pdf',
        },
      ],
      'completedAt': '2026-12-01T10:00:00.000Z',
      'lessons': [],
    },
    {
      'id': 'm2',
      'title': 'Lessons',
      'summary': null,
      'durationMin': null,
      'topics': [],
      'sortOrder': 1,
      'materials': [],
      'completedAt': null,
      'lessons': [
        {
          'id': 'l1',
          'moduleId': 'm2',
          'kind': 'ARTICLE',
          'title': 'Reading',
          'summary': null,
          'durationSec': 0,
          'questionCount': 0,
          'isPreview': false,
          'sortOrder': 0,
          'positionSec': 0,
          'playedSec': 0,
          'completedAt': null,
          'locked': 'SEQUENTIAL',
          'resources': [],
        },
      ],
    },
  ],
  'materials': [
    {
      'id': 'h1',
      'kind': 'LINK',
      'title': 'Guide',
      'description': 'Read first.',
      'url': 'https://example.com/guide',
      'fileSize': null,
      'mimeType': null,
    },
  ],
  'modulesTotal': 2,
  'modulesDone': 1,
  'certificate': {'certificateId': 'ICR-C-1', 'issuedAt': '2026-12-02T10:00:00.000Z', 'revokedAt': null},
  'delivery': 'TAUGHT',
  'sequential': false,
  'lessonsTotal': 1,
  'lessonsDone': 0,
  'percent': 50,
  'resume': null,
  'accessEndsAt': null,
  'accessExpired': false,
};

Map<String, dynamic> _class(String id, {String? status, String mode = 'VIRTUAL'}) => {
  'id': id,
  'day': 3,
  'title': 'Fire drills',
  'startsAt': '2026-12-01T04:30:00.000Z',
  'endsAt': '2026-12-01T07:30:00.000Z',
  'durationMin': 180,
  'location': null,
  'mode': mode,
  'joinLink': 'https://icr.org.in/meet/class/$id',
  'icrMeet': true,
  'registerTakenAt': null,
  'status': status,
};

void main() {
  test('reads the whole workspace', () async {
    final api = _Api({'GET /learning/me/courses/CFM-101': (_) => _workspace});
    final w = await _repo(api).workspace('CFM-101');
    expect(w.code, 'CFM-101');
    expect(w.title, 'Facility Basics');
    expect(w.cpdCredits, 4);
    expect(w.place, WorkspacePlace.confirmed);
    expect(w.modulesTotal, 2);
    expect(w.modulesDone, 1);
    expect(w.recorded, isFalse);
    expect(w.certificate?.certificateId, 'ICR-C-1');
    expect(w.handouts.single.kind, MaterialKind.link);
    expect(w.handouts.single.description, 'Read first.');
    final m1 = w.modules.first;
    expect(m1.done, isTrue);
    expect(m1.durationMin, 90);
    expect(m1.topics, ['Hard services', 'Soft services']);
    expect(m1.materials.single.url, '/uploads/notes.pdf');
    expect(m1.materials.single.mimeType, 'application/pdf');
    final lesson = w.modules[1].lessons.single;
    expect(lesson.kind, LessonKind.article);
    expect(lesson.locked, 'SEQUENTIAL');
    expect(w.modules[1].hasLessons, isTrue);
  });

  test('a recorded course and a revoked certificate', () async {
    final api = _Api({
      'GET /learning/me/courses/REC-1': (_) => {
        ..._workspace,
        'delivery': 'RECORDED',
        'resume': {'lessonId': 'l1', 'positionSec': 40},
        'certificate': {'certificateId': 'X', 'issuedAt': null, 'revokedAt': '2026-12-03T00:00:00.000Z'},
      },
    });
    final w = await _repo(api).workspace('REC-1');
    expect(w.recorded, isTrue);
    expect(w.resumeLessonId, 'l1');
    expect(w.certificate, isNull);
  });

  test('no place: the course page the API names', () async {
    final api = _Api({
      'GET /learning/me/courses/CFM-101': (_) => (
        403,
        {
          'statusCode': 403,
          'message': 'Enrol on this course to open its material.',
          'code': 'COURSE_NOT_ENROLLED',
          'courseCode': 'CFM-101',
          'coursePath': '/learning/professional-development/CFM-101',
        },
      ),
    });
    await expectLater(
      _repo(api).workspace('CFM-101'),
      throwsA(const WorkspaceRefusal.notEnrolled('/learning/professional-development/CFM-101')),
    );
  });

  test('no place and an address outside Learning: the Professional Development page', () async {
    final api = _Api({
      'GET /learning/me/courses/x': (_) => (
        403,
        {
          'message': 'No.',
          'code': 'COURSE_NOT_ENROLLED',
          'courseCode': 'CFM-9',
          'coursePath': 'https://elsewhere.test',
        },
      ),
    });
    await expectLater(
      _repo(api).workspace('x'),
      throwsA(const WorkspaceRefusal.notEnrolled('/learning/professional-development/CFM-9')),
    );
  });

  test('a place still waiting: the API sentence', () async {
    const sentence = 'Your place on this course is not confirmed yet. You can open the material once it is.';
    final api = _Api({
      'GET /learning/me/courses/CFM-101': (_) => (403, {'statusCode': 403, 'message': sentence}),
    });
    await expectLater(_repo(api).workspace('CFM-101'), throwsA(const WorkspaceRefusal.notConfirmed(sentence)));
  });

  test('any other failure is an ApiError', () async {
    final api = _Api({});
    await expectLater(_repo(api).workspace('nope'), throwsA(isA<ApiError>()));
  });

  test('ticks a module', () async {
    final api = _Api({
      'PUT /learning/me/courses/CFM-101/modules/m2': (_) => {'modulesTotal': 2, 'modulesDone': 2, 'completed': true},
    });
    final tally = await _repo(api).markModule('CFM-101', 'm2', true);
    expect(api.calls.single, 'PUT /learning/me/courses/CFM-101/modules/m2');
    expect(api.bodies.single, {'done': true});
    expect(tally.modulesDone, 2);
    expect(tally.completed, isTrue);
  });

  test('reads assignments with no hand-in and with a graded one', () async {
    final api = _Api({
      'GET /learning/me/courses/CFM-101/assignments': (_) => [
        {
          'id': 'a1',
          'courseId': 'course-1',
          'batchId': null,
          'title': 'SLA review',
          'brief': '<p>Read it.</p>',
          'dueAt': '2026-12-01T11:30:00.000Z',
          'maxScore': 10,
          'published': true,
          'submission': {
            'id': 's1',
            'assignmentId': 'a1',
            'enrollmentId': 'e1',
            'status': 'GRADED',
            'text': '<p>Mine.</p>',
            'uploadId': 'abc.pdf',
            'fileName': 'answer.pdf',
            'fileSize': 2048,
            'submittedAt': '2026-11-30T10:00:00.000Z',
            'attempt': 2,
            'score': 8,
            'feedback': 'Good.',
            'gradedAt': '2026-12-01T10:00:00.000Z',
          },
        },
        {'id': 'a2', 'title': 'Drill plan', 'brief': '', 'dueAt': null, 'maxScore': 20, 'submission': null},
      ],
    });
    final rows = await _repo(api).assignments('CFM-101');
    expect(rows, hasLength(2));
    final graded = rows.first.submission!;
    expect(graded.status, SubmissionStatus.graded);
    expect(graded.score, 8);
    expect(graded.attempt, 2);
    expect(graded.uploadId, 'abc.pdf');
    expect(graded.fileName, 'answer.pdf');
    expect(graded.feedback, 'Good.');
    expect(rows.first.maxScore, 10);
    expect(rows[1].submission, isNull);
    expect(rows[1].dueAt, isNull);
  });

  test('uploads work and hands it in by its stored name', () async {
    final api = _Api({
      'POST /uploads': (_) => {
        'url': '/uploads/9f8e7d.pdf',
        'name': 'answer.pdf',
        'size': 5,
        'mimeType': 'application/pdf',
      },
      'PUT /learning/me/courses/CFM-101/assignments/a2': (_) => {
        'id': 's2',
        'status': 'SUBMITTED',
        'text': '<p>Hi</p>',
        'uploadId': '9f8e7d.pdf',
        'fileName': 'answer.pdf',
        'fileSize': 5,
        'submittedAt': '2026-12-11T10:00:00.000Z',
        'attempt': 1,
      },
    });
    final repo = _repo(api);
    final file = await repo.uploadWork(Uint8List.fromList([1, 2, 3, 4, 5]), 'answer.pdf');
    expect(api.calls.first, 'POST /uploads');
    expect(api.queries.first, {'purpose': 'learning-assignment'});
    expect(api.bodies.first, isA<FormData>());
    expect(file.uploadId, '9f8e7d.pdf');
    expect(file.size, 5);
    final sub = await repo.handIn('CFM-101', 'a2', html: '<p>Hi</p>', file: file);
    expect(api.calls.last, 'PUT /learning/me/courses/CFM-101/assignments/a2');
    expect(api.bodies.last, {'text': '<p>Hi</p>', 'uploadId': '9f8e7d.pdf', 'fileName': 'answer.pdf', 'fileSize': 5});
    expect(sub.status, SubmissionStatus.submitted);
  });

  test('a hand-in with only a file sends no text', () async {
    final api = _Api({
      'PUT /learning/me/courses/CFM-101/assignments/a2': (_) => {'id': 's2', 'status': 'SUBMITTED'},
    });
    await _repo(api).handIn(
      'CFM-101',
      'a2',
      file: const UploadedWork(uploadId: 'x.png', name: 'x.png', size: 3),
    );
    expect(api.bodies.single, {'uploadId': 'x.png', 'fileName': 'x.png', 'fileSize': 3});
  });

  test('reads a stored file with the session', () async {
    final api = _Api({
      'GET http://api.test/uploads/notes.pdf': (_) => <int>[37, 80, 68, 70],
    });
    final bytes = await _repo(api).fileBytes('/uploads/notes.pdf');
    expect(bytes, [37, 80, 68, 70]);
  });

  test('the schedule, before any class was held', () async {
    final api = _Api({
      'GET /learning/me/courses/CFM-101/attendance': (_) => {
        'sessionsHeld': 0,
        'attended': 0,
        'rate': null,
        'batchLocation': 'Bengaluru',
        'classes': [_class('c1'), _class('c2', status: 'LATE', mode: 'HYBRID')],
      },
    });
    final s = await _repo(api).schedule('CFM-101');
    expect(s.rate, isNull);
    expect(s.batchLocation, 'Bengaluru');
    expect(s.classes, hasLength(2));
    final c = s.classes.first;
    expect(c.day, 3);
    expect(c.durationMin, 180);
    expect(c.startsAt, DateTime.utc(2026, 12, 1, 4, 30).toLocal());
    expect(c.icrMeet, isTrue);
    expect(c.mark, isNull);
    expect(s.classes[1].mark, AttendanceMark.late);
    expect(s.classes[1].mode, ClassMode.hybrid);
  });

  test('the calendar asks for its span in UTC and reads a bare list', () async {
    final api = _Api({
      'GET /learning/me/classes': (_) => [
        {
          ..._class('c1'),
          'courseCode': 'CFM-101',
          'courseTitle': 'Facility Basics',
          'batchTitle': 'December cohort',
          'batchId': 'b1',
        },
      ],
    });
    final from = DateTime.utc(2026, 11, 29, 18, 30);
    final to = DateTime.utc(2027, 1, 10, 18, 30);
    final events = await _repo(api).classes(from, to);
    expect(api.queries.single, {'from': '2026-11-29T18:30:00.000Z', 'to': '2027-01-10T18:30:00.000Z'});
    expect(events.single.courseCode, 'CFM-101');
    expect(events.single.courseTitle, 'Facility Basics');
    expect(events.single.batchTitle, 'December cohort');
    expect(events.single.lesson.day, 3);
  });
}
