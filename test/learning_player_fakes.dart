/// Stand-ins for the lesson player's tests: the API's answers shaped as the website's DTOs, an HTTP table that
/// answers them, a lesson source a test can steer, a device that records saved files, and a video player with no
/// platform behind it.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/features/learning/learning_models.dart' show CourseReview, CourseReviews;
import 'package:icr_mobile/features/learning_player/lesson_models.dart';
import 'package:icr_mobile/features/learning_player/lesson_repository.dart';
import 'package:icr_mobile/features/library/library_device.dart';
import 'package:icr_mobile/features/library/library_models.dart';
import 'package:video_player/video_player.dart';

// ---------------------------------------------------------------------------
// Fixtures (the API's JSON)
// ---------------------------------------------------------------------------

const courseCode = 'FMOMS';
const courseTitle = 'Facility Operations and Maintenance Management';
const learnerName = 'Test Learner · learner@example.test';
const localStream = 'http://localhost:3001/api/v1/learning/video/local/asset-1/stream?pass=p1';
const documentUrl = '/api/v1/learning/lesson-documents/l3?pass=doc-pass';

const vtt = '''WEBVTT

NOTE written by the institute

1
00:00:01.000 --> 00:00:04.000
<v Trainer>Welcome to the course.</v>

2
00:01:05.500 --> 00:01:09.000
Look at the &lt;asset register&gt; first.
''';

Map<String, dynamic> resourceJson(String id, String kind, String title, String url, {int? size, String? mime}) => {
  'id': id,
  'kind': kind,
  'title': title,
  'description': kind == 'LINK' ? 'The shared folder' : null,
  'url': url,
  'fileSize': size,
  'mimeType': mime,
};

final threeResources = [
  resourceJson('r1', 'FILE', 'Checklist', '/uploads/checklist-1.pdf', size: 2516582, mime: 'application/pdf'),
  resourceJson('r2', 'LINK', 'Drive folder', 'https://drive.google.com/drive/folders/abc'),
  resourceJson(
    'r3',
    'FILE',
    'Budget sheet',
    '/uploads/budget-2.xlsx',
    size: 524288,
    mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  ),
];

Map<String, dynamic> lessonJson(
  String id,
  String kind,
  String title, {
  int duration = 0,
  int questions = 0,
  bool preview = false,
  String? completedAt,
  String? locked,
  List<Map<String, dynamic>> resources = const [],
  String? summary,
  int position = 0,
}) => {
  'id': id,
  'kind': kind,
  'title': title,
  'summary': summary,
  'durationSec': duration,
  'questionCount': questions,
  'isPreview': preview,
  'sortOrder': 0,
  'positionSec': position,
  'playedSec': 0,
  'completedAt': completedAt,
  'locked': locked,
  'resources': resources,
};

/// Two sections: a finished video, the video being watched (with three resources), notes, a quiz, and a video the
/// course keeps closed until the one before it is finished.
Map<String, dynamic> workspaceJson({
  String status = 'CONFIRMED',
  int done = 1,
  int total = 5,
  int percent = 20,
  Map<String, dynamic>? certificate,
  bool certificateEnabled = true,
  int cpdCredits = 4,
  String? accessEndsAt,
  bool accessExpired = false,
  String? resume = 'l2',
  List<Map<String, dynamic>>? modules,
}) => {
  'course': {
    'id': 'c1',
    'code': courseCode,
    'title': courseTitle,
    'slug': 'fmoms',
    'level': 'Foundation',
    'cpdCredits': cpdCredits,
    'certificateEnabled': certificateEnabled,
  },
  'enrollment': {'id': 'e1', 'status': status, 'completedAt': status == 'COMPLETED' ? '2026-12-01T10:00:00Z' : null},
  'modules':
      modules ??
      [
        {
          'id': 'm1',
          'title': 'Getting Started',
          'sortOrder': 0,
          'completedAt': null,
          'lessons': [
            lessonJson('l1', 'VIDEO', 'Welcome to the course', duration: 250, completedAt: '2026-12-01T09:00:00Z'),
            lessonJson(
              'l2',
              'VIDEO',
              'Walking the building',
              duration: 600,
              position: 30,
              resources: threeResources,
              summary: 'What to look at first.\nAnd what to write down.',
            ),
          ],
        },
        {
          'id': 'm2',
          'title': 'Running the Building',
          'sortOrder': 1,
          'completedAt': null,
          'lessons': [
            lessonJson('l3', 'ARTICLE', 'The maintenance plan', preview: true),
            lessonJson('l4', 'QUIZ', 'Check what you know', questions: 2, locked: 'SEQUENTIAL'),
            lessonJson('l5', 'VIDEO', 'Planned maintenance', duration: 3850, locked: 'SEQUENTIAL'),
          ],
        },
      ],
  'certificate': certificate,
  'delivery': 'RECORDED',
  'sequential': true,
  'lessonsTotal': total,
  'lessonsDone': done,
  'percent': percent,
  'resume': resume == null ? null : {'lessonId': resume, 'positionSec': 30},
  'accessEndsAt': accessEndsAt,
  'accessExpired': accessExpired,
};

LessonWorkspace makeWorkspace({
  String status = 'CONFIRMED',
  int done = 1,
  int total = 5,
  int percent = 20,
  Map<String, dynamic>? certificate,
  bool certificateEnabled = true,
  int cpdCredits = 4,
  String? accessEndsAt,
  bool accessExpired = false,
  String? resume = 'l2',
  List<Map<String, dynamic>>? modules,
}) => LessonWorkspace.fromJson(
  workspaceJson(
    status: status,
    done: done,
    total: total,
    percent: percent,
    certificate: certificate,
    certificateEnabled: certificateEnabled,
    cpdCredits: cpdCredits,
    accessEndsAt: accessEndsAt,
    accessExpired: accessExpired,
    resume: resume,
    modules: modules,
  ),
);

Map<String, dynamic> videoPlaybackJson({
  String lessonId = 'l2',
  String title = 'Walking the building',
  String access = 'LEARNER',
  int position = 30,
  int duration = 600,
  String url = localStream,
  String format = 'file',
  String? expiresAt,
  Map<String, String>? cookies,
  bool captions = true,
  bool chapters = true,
  String? watermark = learnerName,
  bool completed = false,
  int heartbeat = 15,
}) => {
  'lessonId': lessonId,
  'moduleId': 'm1',
  'courseId': 'c1',
  'courseCode': courseCode,
  'title': title,
  'summary': 'What to look at first.\nAnd what to write down.',
  'kind': 'VIDEO',
  'bodyHtml': null,
  'document': null,
  'quiz': null,
  'durationSec': duration,
  'stream': {
    'format': format,
    'url': url,
    'mimeType': format == 'hls' ? 'application/vnd.apple.mpegurl' : 'video/mp4',
    'withCredentials': false,
    'expiresAt': expiresAt,
    'cookies': cookies,
  },
  'posterUrl': null,
  'captions': captions
      ? [
          {'language': 'en', 'label': 'English', 'vtt': vtt},
        ]
      : [],
  'chapters': chapters
      ? [
          {'atSec': 0, 'title': 'Welcome'},
          {'atSec': 120, 'title': 'The plant room'},
        ]
      : [],
  'positionSec': position,
  'completed': completed,
  'completePercent': 90,
  'watermark': watermark,
  'access': access,
  'heartbeatSeconds': heartbeat,
};

Map<String, dynamic> notesPlaybackJson({
  String lessonId = 'l3',
  bool document = true,
  String access = 'LEARNER',
  bool completed = false,
}) => {
  'lessonId': lessonId,
  'moduleId': 'm2',
  'courseId': 'c1',
  'courseCode': courseCode,
  'title': 'The maintenance plan',
  'summary': null,
  'kind': 'ARTICLE',
  'bodyHtml': document ? null : '<p>Plan the work, then work the plan.</p>',
  'document': document
      ? {'url': documentUrl, 'name': 'Maintenance plan', 'sizeBytes': 120000, 'expiresAt': '2026-12-11T10:10:00Z'}
      : null,
  'quiz': null,
  'durationSec': 0,
  'stream': null,
  'captions': [],
  'chapters': [],
  'positionSec': 0,
  'completed': completed,
  'completePercent': 90,
  'watermark': access == 'PREVIEW' ? null : learnerName,
  'access': access,
  'heartbeatSeconds': 15,
};

Map<String, dynamic> quizPlaybackJson({
  Map<String, dynamic>? standing = const {'attempts': 2, 'bestPercent': 50, 'passed': false},
  String access = 'LEARNER',
}) => {
  'lessonId': 'l4',
  'moduleId': 'm2',
  'courseId': 'c1',
  'courseCode': courseCode,
  'title': 'Check what you know',
  'kind': 'QUIZ',
  'quiz': {
    'passPercent': 60,
    'questions': [
      {
        'id': 'q1',
        'type': 'SINGLE',
        'prompt': 'Which does an occupant notice first?',
        'options': ['The asset register', 'A broken lift', 'The budget'],
      },
      {
        'id': 'q2',
        'type': 'MULTIPLE',
        'prompt': 'Which belong in a service level?',
        'options': ['A response time', 'A fix time', 'A logo'],
      },
    ],
    'standing': standing,
  },
  'durationSec': 0,
  'stream': null,
  'captions': [],
  'chapters': [],
  'positionSec': 0,
  'completed': false,
  'completePercent': 90,
  'watermark': learnerName,
  'access': access,
  'heartbeatSeconds': 15,
};

Map<String, dynamic> progressJson({
  String lessonId = 'l2',
  int position = 45,
  int played = 45,
  bool completed = false,
  bool justCompleted = false,
  bool moduleCompleted = false,
  int done = 1,
  int total = 5,
  int percent = 20,
  bool courseCompleted = false,
  String? nextLessonId,
}) => {
  'lessonId': lessonId,
  'positionSec': position,
  'playedSec': played,
  'completed': completed,
  'justCompleted': justCompleted,
  'moduleCompleted': moduleCompleted,
  'lessonsDone': done,
  'lessonsTotal': total,
  'percent': percent,
  'courseCompleted': courseCompleted,
  'nextLessonId': nextLessonId,
};

ProgressResult progress({
  String lessonId = 'l2',
  int position = 45,
  bool completed = false,
  bool justCompleted = false,
  bool moduleCompleted = false,
  int done = 1,
  int percent = 20,
  bool courseCompleted = false,
  String? nextLessonId,
}) => ProgressResult.fromJson(
  progressJson(
    lessonId: lessonId,
    position: position,
    completed: completed,
    justCompleted: justCompleted,
    moduleCompleted: moduleCompleted,
    done: done,
    percent: percent,
    courseCompleted: courseCompleted,
    nextLessonId: nextLessonId,
  ),
);

Map<String, dynamic> quizResultJson({required bool passed}) => {
  'correctCount': passed ? 2 : 1,
  'total': 2,
  'scorePercent': passed ? 100 : 50,
  'passPercent': 60,
  'passed': passed,
  'review': passed
      ? [
          {
            'questionId': 'q1',
            'correct': true,
            'correctIndexes': [1],
            'explanation': 'Occupants see what fails.',
          },
          {
            'questionId': 'q2',
            'correct': true,
            'correctIndexes': [0, 1],
            'explanation': null,
          },
        ]
      : [
          {
            'questionId': 'q1',
            'correct': true,
            'correctIndexes': [1],
            'explanation': 'Occupants see what fails.',
          },
          {'questionId': 'q2', 'correct': false, 'correctIndexes': null, 'explanation': null},
        ],
  'attempts': 3,
  'bestPercent': passed ? 100 : 50,
  'progress': progressJson(
    lessonId: 'l4',
    position: 0,
    played: 0,
    completed: passed,
    justCompleted: passed,
    done: passed ? 3 : 2,
    percent: passed ? 60 : 40,
  ),
};

Map<String, dynamic> lockedBody(String reason, {String? previousLessonId, String? previousLessonTitle}) => {
  'statusCode': 403,
  'code': 'LESSON_LOCKED',
  'reason': reason,
  'courseCode': courseCode,
  'previousLessonId': ?previousLessonId,
  'previousLessonTitle': ?previousLessonTitle,
  'message': 'This lesson is locked.',
};

Map<String, dynamic> reviewsJson({int count = 2}) => {
  'data': [
    for (var i = 0; i < count; i++)
      {
        'id': 'rv$i',
        'body': 'Clear and practical, review $i.',
        'rating': 5,
        'roleLabel': 'Facility manager',
        'author': {'name': 'Reviewer $i', 'avatarUrl': null},
      },
  ],
  'meta': {'total': count},
};

// ---------------------------------------------------------------------------
// The HTTP table
// ---------------------------------------------------------------------------

class _Token extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => null;
}

/// Answers each `METHOD /path` (or `METHOD <full address>` for an absolute request) from a table: a value is sent as
/// JSON, `(status, Map)` as an error body, `Uint8List` as bytes. Records every request.
class FakeLessonApi implements HttpClientAdapter {
  FakeLessonApi(this.routes);

  final Map<String, Object? Function(RequestOptions options)> routes;
  final requests = <RequestOptions>[];

  List<String> get calls => [for (final r in requests) '${r.method} ${r.path}'];

  RequestOptions last(String route) =>
      requests.lastWhere((o) => '${o.method} ${o.path}' == route, orElse: () => throw StateError('no call to $route'));

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final handler = routes['${options.method} ${options.path}'];
    if (handler == null) return ResponseBody.fromString('{"message":"Not found"}', 404, headers: _json);
    final result = handler(options);
    if (result is (int, Map<String, dynamic>)) {
      return ResponseBody.fromString(jsonEncode(result.$2), result.$1, headers: _json);
    }
    if (result is Uint8List) {
      return ResponseBody.fromBytes(
        result,
        200,
        headers: {
          Headers.contentTypeHeader: ['application/pdf'],
        },
      );
    }
    return ResponseBody.fromString(jsonEncode(result ?? const {}), 200, headers: _json);
  }

  @override
  void close({bool force = false}) {}
}

ApiClient fakeLessonClient(FakeLessonApi api) {
  final client = ApiClient(tokens: _Token(), baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return client;
}

// ---------------------------------------------------------------------------
// A lesson source a test steers
// ---------------------------------------------------------------------------

/// Answers from fixtures; every call is written to [log]. A list of answers is used in turn, the last repeated;
/// an answer that is an exception is thrown. A [Completer] in a gate holds the call until the test completes it.
class FakeLessons implements LessonRepository {
  FakeLessons({LessonWorkspace? workspace, Map<String, List<Object>>? playbacks})
    : workspaceAnswers = [workspace ?? makeWorkspace()],
      playbacks = playbacks ?? defaultPlaybacks();

  static Map<String, List<Object>> defaultPlaybacks() => {
    'l1': [
      LessonPlayback.fromJson(
        videoPlaybackJson(lessonId: 'l1', title: 'Welcome to the course', position: 0, duration: 250),
      ),
    ],
    'l2': [LessonPlayback.fromJson(videoPlaybackJson())],
    'l3': [LessonPlayback.fromJson(notesPlaybackJson())],
    'l4': [LessonPlayback.fromJson(quizPlaybackJson())],
    'l5': [LessonLocked.fromBody(lockedBody('SEQUENTIAL', previousLessonId: 'l4'))],
  };

  final log = <String>[];
  List<Object> workspaceAnswers;
  final Map<String, List<Object>> playbacks;
  final previews = <String, List<Object>>{};
  ProgressResult Function(String lessonId, ProgressBeat beat)? progressAnswer;
  List<Object> completeAnswers = [];
  List<Object> quizAnswers = [];
  List<Object> documentAnswers = [
    Uint8List.fromList(const [37, 80, 68, 70]),
  ];
  List<Object> resourceAnswers = [
    Uint8List.fromList(const [1, 2, 3]),
  ];
  List<Object> reviewAnswers = [const CourseReviews()];
  final beats = <(String, ProgressBeat)>[];

  Completer<void>? completeGate;
  Completer<void>? quizGate;
  Completer<void>? resourceGate;

  Object _next(List<Object> answers) => answers.length > 1 ? answers.removeAt(0) : answers.first;

  T _give<T>(Object answer) {
    if (answer is Exception || answer is Error) throw answer;
    return answer as T;
  }

  @override
  Future<LessonWorkspace> workspace(String code) async {
    log.add('workspace $code');
    return _give<LessonWorkspace>(_next(workspaceAnswers));
  }

  @override
  Future<LessonPlayback> playback(String lessonId) async {
    log.add('playback $lessonId');
    final answers = playbacks[lessonId];
    if (answers == null) throw StateError('no playback for $lessonId');
    return _give<LessonPlayback>(_next(answers));
  }

  @override
  Future<LessonPlayback> preview(String code, String lessonId) async {
    log.add('preview $code $lessonId');
    final answers = previews[lessonId];
    if (answers == null) throw StateError('no preview for $lessonId');
    return _give<LessonPlayback>(_next(answers));
  }

  @override
  Future<ProgressResult> saveProgress(String lessonId, ProgressBeat beat) async {
    log.add('progress $lessonId $beat');
    beats.add((lessonId, beat));
    return progressAnswer?.call(lessonId, beat) ??
        progress(lessonId: lessonId, position: beat.positionSec, completed: beat.ended, justCompleted: false);
  }

  @override
  Future<ProgressResult> complete(String lessonId) async {
    log.add('complete $lessonId');
    await completeGate?.future;
    if (completeAnswers.isEmpty) {
      return progress(lessonId: lessonId, position: 0, completed: true, justCompleted: true, done: 2, percent: 40);
    }
    return _give<ProgressResult>(_next(completeAnswers));
  }

  @override
  Future<QuizResult> submitQuiz(String lessonId, Map<String, List<int>> answers) async {
    log.add('quiz $lessonId $answers');
    await quizGate?.future;
    return _give<QuizResult>(_next(quizAnswers));
  }

  @override
  Future<Uint8List> documentBytes(LessonDocument doc) async {
    log.add('document ${doc.url}');
    return _give<Uint8List>(_next(documentAnswers));
  }

  @override
  Future<Uint8List> resourceBytes(LessonResource resource) async {
    log.add('resource ${resource.id}');
    final gate = resourceGate;
    if (gate != null) await gate.future;
    return _give<Uint8List>(_next(resourceAnswers));
  }

  @override
  Future<CourseReviews> reviews(String code) async {
    log.add('reviews $code');
    return _give<CourseReviews>(_next(reviewAnswers));
  }
}

const twoReviews = CourseReviews(
  total: 2,
  items: [
    CourseReview(id: 'rv1', body: 'Clear and practical.', author: 'Reviewer One', role: 'Facility manager', rating: 5),
    CourseReview(id: 'rv2', body: 'Good checklists.', author: 'Reviewer Two', rating: 4),
  ],
);

// ---------------------------------------------------------------------------
// The phone
// ---------------------------------------------------------------------------

/// Writes down what would have been saved; [cancel] answers as a person who closed the Save sheet.
class RecordingDevice extends LibraryDevice {
  RecordingDevice({this.cancel = false, this.fail = false});

  final bool cancel;
  final bool fail;
  final saved = <DocumentBytes>[];

  @override
  Future<bool> save(DocumentBytes file) async {
    if (fail) throw Exception('disk full');
    saved.add(file);
    return !cancel;
  }

  @override
  Future<List<PickedFile>> pickFiles() async => const [];

  @override
  Future<bool> open(Uri uri) async => true;

  @override
  Future<void> shareFile(DocumentBytes file) async {}
}

/// A player with no platform behind it: it writes what it was asked to do to [log], and lets a test move the
/// playhead, end the video and show a caption.
class FakeLessonVideo extends VideoPlayerController {
  FakeLessonVideo(
    super.url,
    this.log, {
    super.httpHeaders,
    super.formatHint,
    this.fail,
    this.duration = 600,
    this.bufferFirst = false,
    this.initGate,
  }) : super.networkUrl();

  final List<String> log;

  /// Thrown from [initialize].
  final Object? fail;
  final int duration;

  /// Reports buffering at 0:00 before [initialize] finishes, as the Android plugin does while it prepares.
  final bool bufferFirst;

  /// Holds [initialize] until a test completes it (a player still loading).
  final Completer<void>? initGate;
  bool disposed = false;

  @override
  Future<void> initialize() async {
    log.add('init $dataSource');
    if (bufferFirst) value = value.copyWith(isBuffering: true, position: Duration.zero);
    final gate = initGate;
    if (gate != null) await gate.future;
    if (fail != null) throw fail!;
    value = value.copyWith(
      isInitialized: true,
      size: const Size(1280, 720),
      duration: Duration(seconds: duration),
    );
  }

  @override
  Future<void> play() async {
    log.add('play');
    value = value.copyWith(isPlaying: true, isCompleted: false);
  }

  @override
  Future<void> pause() async {
    log.add('pause');
    value = value.copyWith(isPlaying: false);
  }

  @override
  Future<void> seekTo(Duration position) async {
    log.add('seek ${position.inSeconds}');
    value = value.copyWith(position: position);
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    log.add('speed $speed');
    value = value.copyWith(playbackSpeed: speed);
  }

  @override
  Future<void> setClosedCaptionFile(Future<ClosedCaptionFile>? closedCaptionFile) async {
    if (closedCaptionFile == null) {
      log.add('captions off');
      value = value.copyWith(caption: Caption.none);
      return;
    }
    final file = await closedCaptionFile;
    log.add('captions ${file.captions.length}');
  }

  /// The player reports the playhead at [sec].
  void at(double sec, {bool? playing}) {
    value = value.copyWith(
      position: Duration(milliseconds: (sec * 1000).round()),
      isPlaying: playing,
    );
  }

  /// The video ran to its end.
  void end() {
    value = value.copyWith(position: Duration(seconds: duration), isPlaying: false, isCompleted: true);
  }

  /// A caption on screen.
  void say(String text) {
    value = value.copyWith(
      caption: Caption(number: 1, start: Duration.zero, end: const Duration(seconds: 5), text: text),
    );
  }

  /// The platform reports a failure while playing.
  void error(String description) {
    value = value.copyWith(errorDescription: description);
  }

  @override
  Future<void> dispose() async {
    if (disposed) return;
    disposed = true;
    log.add('dispose $dataSource');
    await super.dispose();
  }
}
