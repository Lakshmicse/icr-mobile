import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../library/library_device.dart';
import '../library/library_models.dart' show DocumentBytes;
import 'lesson_models.dart';
import 'lesson_repository.dart';
import 'lesson_rules.dart';
import 'lesson_words.dart';
import 'progress_reporter.dart';

/// Where the course stands for the page: still loading, read, refused (no confirmed place), or failed.
enum CourseLoad { loading, ready, notEnrolled, failed }

/// The lesson player's state (`LessonPlayerPage`'s `LessonView`): the learner's course, the lesson open in it, its
/// pass, the last progress answer laid over the course, and the reports on their way. Moving to another lesson
/// keeps the course and loads that lesson's pass; each lesson's reports have their own folder, so a report the
/// last lesson's video sends as it closes still reaches its own lesson.
class LessonPlayerController extends ChangeNotifier {
  LessonPlayerController({
    required this.repository,
    required this.code,
    required String lessonId,
    LessonWorkspace? workspace,
    DateTime Function()? now,
    BeatTimer? timer,
  }) : _lessonId = lessonId,
       _workspace = workspace,
       _course = workspace == null ? CourseLoad.loading : CourseLoad.ready,
       _now = now ?? DateTime.now,
       _timer = timer;

  final LessonRepository repository;

  /// The course's code as the route names it.
  final String code;
  final DateTime Function() _now;
  final BeatTimer? _timer;

  String _lessonId;
  LessonWorkspace? _workspace;
  CourseLoad _course;
  bool _disposed = false;

  /// Which lesson load the answers belong to; an older one's answer is dropped.
  int _gen = 0;
  LessonPlayback? _playback;
  bool _playbackLoading = true;
  LessonLocked? _lock;
  String? _playbackError;
  ProgressResult? _result;

  bool _marking = false;
  String? _markError;
  Uint8List? _docBytes;
  bool _docLoading = false;
  bool _docFailed = false;
  bool _downloading = false;
  bool _downloadFailed = false;
  final _folders = <String, BeatFolder>{};

  /// Reads the course (unless it was handed in) and the lesson, both at once.
  Future<void> start() async {
    final course = _workspace == null ? _loadWorkspace() : Future<void>.value();
    await Future.wait([course, _loadPlayback(quiet: true)]);
  }

  // ---- What the page reads --------------------------------------------------

  CourseLoad get course => _course;
  LessonWorkspace? get workspace => _workspace;
  String get lessonId => _lessonId;
  LessonPlayback? get playback => _playback;
  bool get playbackLoading => _playbackLoading;
  LessonLocked? get lock => _lock;

  /// The lesson would not open for a reason that is not a lock: the API's sentence, or ours.
  String? get playbackError => _playbackError;
  ProgressResult? get result => _result;
  bool get marking => _marking;
  bool get markFailed => _markError != null;

  /// Why Mark as Done failed: the API's own sentence, else ours.
  String? get markError => _markError;
  Uint8List? get documentBytes => _docBytes;
  bool get documentLoading => _docLoading;
  bool get documentFailed => _docFailed;
  bool get downloading => _downloading;
  bool get downloadFailed => _downloadFailed;

  List<WorkspaceLesson> get lessons => _workspace?.flatLessons ?? const [];
  int get index => lessons.indexWhere((l) => l.id == _lessonId);
  WorkspaceLesson? get lesson {
    final i = index;
    return i < 0 ? null : lessons[i];
  }

  /// The course was read and this lesson is not in it.
  bool get lessonMissing => _course == CourseLoad.ready && lesson == null;
  WorkspaceLesson? get previous => previousLessonOf(lessons, index);
  WorkspaceLesson? get next => index < 0 ? null : nextLessonOf(lessons, index, result: _result);

  bool get lessonDone {
    final l = lesson;
    return l != null && lessonIsDone(l, result: _result, playback: _playback);
  }

  /// Why Next Lesson is closed, or null when it opens.
  LessonLockReason? get nextLock => nextLockAfter(next, lessonDone: lessonDone);
  bool get courseDone {
    final w = _workspace;
    return w != null && courseFinished(w, result: _result);
  }

  /// What the last answer said, which is ahead of the course until it is read again.
  int get lessonsDone => math.max(_result?.lessonsDone ?? 0, _workspace?.lessonsDone ?? 0);
  int get percent => math.max(_result?.percent ?? 0, _workspace?.percent ?? 0);

  /// The name a notes lesson's PDF is saved under.
  String get documentName {
    final p = _playback;
    final name = p?.document?.name?.trim();
    return downloadNameFor(name == null || name.isEmpty ? (p?.title ?? lesson?.title ?? 'notes') : name, 'notes.pdf');
  }

  // ---- Loading --------------------------------------------------------------

  Future<void> _loadWorkspace() async {
    try {
      _workspace = await repository.workspace(code);
      _course = CourseLoad.ready;
    } on CourseNotEnrolled {
      _course = CourseLoad.notEnrolled;
    } catch (_) {
      _course = CourseLoad.failed;
    }
    _changed();
  }

  /// Reads the course again (after a lesson is finished: new padlocks, a section done, the certificate). Quietly:
  /// a failure keeps what the page shows.
  Future<void> _reread() async {
    try {
      final fresh = await repository.workspace(code);
      if (_disposed) return;
      _workspace = fresh;
      _course = CourseLoad.ready;
      _changed();
    } catch (_) {
      // The course laid over with the last answer stays.
    }
  }

  /// Reads the open lesson's pass. [quiet] for the first read, which starts before the page has drawn.
  Future<void> _loadPlayback({bool quiet = false}) async {
    final gen = ++_gen;
    final id = _lessonId;
    _playbackLoading = true;
    _lock = null;
    _playbackError = null;
    if (!quiet) _changed();
    try {
      final p = await repository.playback(id);
      if (_disposed || gen != _gen) return;
      _playback = p;
      _playbackLoading = false;
      _changed();
      if (p.kind == LessonKind.article && p.document != null) await _loadDocument();
      return;
    } on LessonLocked catch (e) {
      if (_disposed || gen != _gen) return;
      _lock = e;
    } catch (e) {
      if (_disposed || gen != _gen) return;
      _playbackError = _sentence(e, LessonWords.couldNotOpenLesson);
    }
    _playback = null;
    _playbackLoading = false;
    _changed();
  }

  /// Try Again after a lesson would not open.
  Future<void> retry() => _loadPlayback();

  /// Opens another lesson of the course in place: what waits for this one is sent first.
  void open(String lessonId) {
    if (lessonId == _lessonId || _disposed) return;
    flushBeats();
    _lessonId = lessonId;
    _playback = null;
    _result = null;
    _lock = null;
    _playbackError = null;
    _marking = false;
    _markError = null;
    _docBytes = null;
    _docLoading = false;
    _docFailed = false;
    _downloading = false;
    _downloadFailed = false;
    _playbackLoading = true;
    _changed();
    unawaited(_loadPlayback());
  }

  /// A fresh pass for the lesson open now (the video asks a minute before its pass runs out, or when it fails).
  Future<LessonPlayback?> renew() async {
    final id = _lessonId;
    try {
      final fresh = await repository.playback(id);
      return _disposed || id != _lessonId ? null : fresh;
    } catch (_) {
      return null;
    }
  }

  // ---- Notes ----------------------------------------------------------------

  /// Fetches the notes' PDF. The address carries a ten-minute pass: a failed fetch asks for the lesson again and
  /// tries the new address once.
  Future<void> _loadDocument() async {
    final gen = _gen;
    final p = _playback;
    final doc = p?.document;
    if (p == null || doc == null) return;
    _docLoading = true;
    _docFailed = false;
    _changed();
    Uint8List? bytes;
    try {
      bytes = await repository.documentBytes(doc);
    } catch (_) {
      try {
        final fresh = await repository.playback(_lessonId);
        if (_disposed || gen != _gen) return;
        _playback = p.withPass(fresh);
        final again = fresh.document;
        if (again != null) bytes = await repository.documentBytes(again);
      } catch (_) {
        bytes = null;
      }
    }
    if (_disposed || gen != _gen) return;
    _docBytes = bytes;
    _docFailed = bytes == null;
    _docLoading = false;
    _changed();
  }

  /// The reader's Try Again.
  Future<void> reloadDocument() => _loadDocument();

  /// Download PDF: saves the bytes the reader already has, else fetches them (with the same one retry). False
  /// when the person cancelled or it failed; [downloadFailed] tells which.
  Future<bool> download(LibraryDevice device) async {
    if (_downloading) return false;
    final gen = _gen;
    _downloading = true;
    _downloadFailed = false;
    _changed();
    var saved = false;
    try {
      if (_docBytes == null) await _loadDocument();
      final bytes = _docBytes;
      if (gen != _gen) return false;
      if (bytes == null) throw StateError('no document');
      saved = await device.save(DocumentBytes(bytes: bytes, fileName: documentName, mimeType: 'application/pdf'));
    } catch (_) {
      if (gen == _gen) _downloadFailed = true;
    } finally {
      if (gen == _gen) _downloading = false;
      _changed();
    }
    return saved;
  }

  void dismissDownloadError() {
    _downloadFailed = false;
    _changed();
  }

  /// Mark as Done on a notes lesson.
  Future<void> markDone() async {
    if (_marking) return;
    final id = _lessonId;
    _marking = true;
    _markError = null;
    _changed();
    try {
      final r = await repository.complete(id);
      if (_disposed) return;
      applyResult(r);
    } catch (e) {
      // The API's sentence first (access that ended while the notes were open), as the website shows it.
      if (id == _lessonId) _markError = _sentence(e, LessonWords.couldNotSave);
    } finally {
      if (id == _lessonId) _marking = false;
      _changed();
    }
  }

  // ---- Quiz -----------------------------------------------------------------

  /// One attempt; a pass finishes the lesson like any other answer. A refusal reaches the quiz, which says so.
  Future<QuizResult> submitQuiz(Map<String, List<int>> answers) async {
    final r = await repository.submitQuiz(_lessonId, answers);
    if (!_disposed) applyResult(r.progress);
    return r;
  }

  // ---- Reports --------------------------------------------------------------

  /// Lays a progress answer over the course; one that finished a lesson reads the course again.
  void applyResult(ProgressResult r) {
    if (_disposed) return;
    final w = _workspace;
    if (w != null) _workspace = applyProgress(w, r, now: _now());
    if (r.lessonId == _lessonId) _result = r;
    _changed();
    if (r.justCompleted) unawaited(_reread());
  }

  /// A report from [lessonId]'s video. A lesson that is no longer open, and the end of a video, send at once.
  void report(String lessonId, ProgressBeat beat) {
    final folder = _folders.putIfAbsent(
      lessonId,
      () => BeatFolder(
        now: _now,
        timer: _timer,
        send: (b) async {
          final r = await repository.saveProgress(lessonId, b);
          applyResult(r);
        },
      ),
    );
    folder.report(beat);
    if (beat.ended || lessonId != _lessonId || _disposed) folder.flush();
  }

  /// Sends every waiting report now (leaving, the app going to the background).
  void flushBeats() {
    for (final f in _folders.values) {
      f.flush();
    }
  }

  // ---- Plumbing -------------------------------------------------------------

  static String _sentence(Object error, String fallback) {
    if (error is ApiError) {
      final status = error.statusCode;
      if (status == null || status < 500) return error.message;
    }
    return fallback;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    flushBeats();
    for (final f in _folders.values) {
      f.dispose();
    }
    _disposed = true;
    super.dispose();
  }
}
