import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/learning/learning_models.dart' show Course, EnrolmentStatus, MyEnrolment;
import 'package:icr_mobile/features/learning_player/resource_viewer_screen.dart';
import 'package:icr_mobile/features/learning_workspace/class_calendar_links.dart';
import 'package:icr_mobile/features/learning_workspace/course_workspace_screen.dart';
import 'package:icr_mobile/features/learning_workspace/workspace_files.dart' show WorkspaceFiles;
import 'package:icr_mobile/features/learning_workspace/workspace_models.dart';
import 'package:icr_mobile/features/learning_workspace/workspace_repository.dart';
import 'package:icr_mobile/features/library/library_device.dart';
import 'package:icr_mobile/features/library/library_models.dart' show DocumentBytes, PickedFile;
import 'package:icr_mobile/features/library/widgets/document_viewer_screen.dart';
import 'package:icr_mobile/features/notifications/notification_router.dart';
import 'package:provider/provider.dart';

import 'helpers/community_fakes.dart' show FakePdfEngine, fakePagePng;
import 'helpers/fonts.dart';

/// 1 December 2026, 9:50 AM on the phone's clock: the third class (10:00 AM) is open to join.
DateTime _now = DateTime(2026, 12, 1, 9, 50);

/// A course page's answers, recorded and changeable.
class _Fake implements WorkspaceRepository {
  _Fake({CourseWorkspace? workspace, this.refusal}) : ws = workspace ?? _course();

  CourseWorkspace ws;
  WorkspaceRefusal? refusal;
  Object? markError;
  Object? assignmentsError;
  List<MyAssignment> rows = [];
  CourseSchedule sched = const CourseSchedule();
  final Map<String, Uint8List> files = {};
  final calls = <String>[];
  final handIns = <({String id, String? html, UploadedWork? file})>[];
  final uploads = <String>[];

  /// While set, an upload waits on it.
  Completer<void>? uploadGate;

  @override
  Future<CourseWorkspace> workspace(String code) async {
    calls.add('workspace $code');
    if (refusal != null) throw refusal!;
    return ws;
  }

  @override
  Future<ModuleTally> markModule(String code, String moduleId, bool done) async {
    calls.add('mark $moduleId $done');
    if (markError != null) throw markError!;
    final modules = [
      for (final m in ws.modules)
        if (m.id == moduleId) (done ? m.copyWith(completedAt: _now) : m.copyWith(clearCompleted: true)) else m,
    ];
    final n = modules.where((m) => m.done).length;
    ws = ws.copyWith(modules: modules, modulesDone: n);
    return ModuleTally(modulesTotal: ws.modulesTotal, modulesDone: n, completed: n == ws.modulesTotal);
  }

  @override
  Future<List<MyAssignment>> assignments(String code) async {
    calls.add('assignments');
    if (assignmentsError != null) throw assignmentsError!;
    return rows;
  }

  @override
  Future<UploadedWork> uploadWork(Uint8List bytes, String name) async {
    uploads.add(name);
    if (uploadGate != null) await uploadGate!.future;
    return UploadedWork(uploadId: 'stored-$name', name: name, size: bytes.length);
  }

  @override
  Future<AssignmentSubmission> handIn(String code, String assignmentId, {String? html, UploadedWork? file}) async {
    handIns.add((id: assignmentId, html: html, file: file));
    final sub = AssignmentSubmission(
      id: 's-$assignmentId',
      status: SubmissionStatus.submitted,
      text: html,
      uploadId: file?.uploadId,
      fileName: file?.name,
      fileSize: file?.size,
      submittedAt: _now,
    );
    rows = [
      for (final a in rows)
        if (a.id == assignmentId)
          MyAssignment(id: a.id, title: a.title, brief: a.brief, dueAt: a.dueAt, maxScore: a.maxScore, submission: sub)
        else
          a,
    ];
    return sub;
  }

  @override
  Future<Uint8List> fileBytes(String url) async {
    calls.add('file $url');
    final bytes = files[url];
    if (bytes == null) throw ApiError('Not found', statusCode: 404);
    return bytes;
  }

  @override
  Future<CourseSchedule> schedule(String code) async {
    calls.add('schedule');
    return sched;
  }

  @override
  Future<List<ClassEvent>> classes(DateTime from, DateTime to) async => const [];
}

/// The course's handout unless a test gives others.
const _handbook = WorkspaceMaterial(
  id: 'h1',
  kind: MaterialKind.file,
  title: 'Course Handbook',
  url: '/uploads/handbook.txt',
  mimeType: 'text/plain',
  description: 'Read this first.',
);

/// Eight modules, three done; the first carries a handout, the course a handout and a link.
CourseWorkspace _course({
  int done = 3,
  WorkspaceCertificate? certificate,
  int cpd = 0,
  List<String> topics = const ['Hard services'],
  List<WorkspaceMaterial> handouts = const [_handbook],
}) {
  final modules = [
    for (var i = 1; i <= 8; i++)
      WorkspaceModule(
        id: 'm$i',
        title: 'Module $i',
        summary: i == 1 ? 'What a facility manager does.' : null,
        durationMin: i == 1 ? 90 : null,
        topics: i == 1 ? topics : const [],
        materials: i == 1
            ? const [WorkspaceMaterial(id: 'mm1', kind: MaterialKind.file, title: 'Notes', url: '/uploads/notes.txt')]
            : const [],
        completedAt: i <= done ? DateTime(2026, 11, 20) : null,
      ),
  ];
  return CourseWorkspace(
    courseId: 'course-1',
    code: 'CFM-101',
    title: 'Facility Basics',
    cpdCredits: cpd,
    modules: modules,
    handouts: handouts,
    modulesTotal: 8,
    modulesDone: done,
    certificate: certificate,
  );
}

class _Device implements ClassCalendarDevice {
  final opened = <Uri>[];
  final saved = <(String, String)>[];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }

  @override
  Future<bool> saveIcs(String fileName, String text) async {
    saved.add((fileName, text));
    return true;
  }
}

/// Where the page saves a course file: recorded, and refused while [fail] is set. A course file is never shared.
class _Saver extends LibraryDevice {
  bool fail = false;
  final saved = <DocumentBytes>[];

  @override
  Future<bool> save(DocumentBytes file) async {
    if (fail) throw Exception('No room on the phone');
    saved.add(file);
    return true;
  }

  @override
  Future<void> shareFile(DocumentBytes file) => throw StateError('A course file is never shared.');

  @override
  Future<List<PickedFile>> pickFiles() async => const [];

  @override
  Future<bool> open(Uri uri) async => true;
}

class _Page {
  _Page(this.repo);

  final _Fake repo;
  final device = _Device();
  final saver = _Saver();
  final pdf = FakePdfEngine();
  final opened = <String>[];
  var backs = 0;
  var changes = 0;
  final picks = <PickedWork?>[];
}

Future<_Page> _pump(
  WidgetTester tester,
  _Fake repo, {
  WorkspaceTab tab = WorkspaceTab.syllabus,
  PickedWork? pick,
  double height = 3600,
  double width = 390,
  bool settle = true,
  bool fromMyCourses = false,
}) async {
  tester.view.physicalSize = Size(width * 2, height);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final page = _Page(repo);
  final router = NotificationRouter(openSite: (context, path) async => page.opened.add(path));
  await tester.pumpWidget(
    Provider<NotificationRouter>.value(
      value: router,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: CourseWorkspaceScreen(
          code: 'CFM-101',
          initialTab: tab,
          fromMyCourses: fromMyCourses,
          onBack: () => page.backs++,
          onChanged: () => page.changes++,
          repository: repo,
          device: page.device,
          clock: () => _now,
          pickFile: () async => pick,
          files: WorkspaceFiles(device: page.saver, pdf: page.pdf),
        ),
      ),
    ),
  );
  // A page that gives way keeps its spinner turning until whoever opened it takes it off: pump the read and the
  // frame after it instead of waiting for stillness.
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump();
  }
  return page;
}

MyAssignment _assignment(String id, {AssignmentSubmission? submission, DateTime? due}) => MyAssignment(
  id: id,
  title: 'Assignment $id',
  brief: '<p>Write a plan for $id.</p>',
  dueAt: due,
  maxScore: 10,
  submission: submission,
);

CourseClass _class(String id, int day, DateTime start, {AttendanceMark? mark, DateTime? taken, String? link}) =>
    CourseClass(
      id: id,
      day: day,
      title: 'Class $day',
      startsAt: start,
      endsAt: start.add(const Duration(hours: 3)),
      durationMin: 180,
      mark: mark,
      registerTakenAt: taken,
      joinLink: link,
      icrMeet: link != null,
    );

void main() {
  setUpAll(loadAppFonts);
  setUp(() => _now = DateTime(2026, 12, 1, 9, 50));

  group('Syllabus', () {
    testWidgets('the title, progress, handouts and modules', (tester) async {
      final page = await _pump(tester, _Fake());
      expect(find.text('My Course'), findsOneWidget);
      expect(find.text('Facility Basics'), findsOneWidget);
      expect(find.text('3 of 8 done'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(find.byKey(const ValueKey('workspace-progress')));
      expect(bar.value, closeTo(0.38, 0.001));
      expect(find.text('Syllabus'), findsOneWidget);
      expect(find.text('Assignments'), findsOneWidget);
      expect(find.text('Schedule'), findsOneWidget);
      expect(find.text('Course Handouts'), findsOneWidget);
      expect(find.text('Course Handbook'), findsOneWidget);
      expect(find.text('Read this first.'), findsOneWidget);
      expect(find.text('1. Module 1'), findsOneWidget);
      expect(find.text('8. Module 8'), findsOneWidget);
      expect(find.text('90 min'), findsOneWidget);
      expect(find.text('Hard services'), findsOneWidget);
      expect(find.text('Done'), findsNWidgets(3));
      expect(find.byKey(const ValueKey('workspace-finished')), findsNothing);
      expect(page.repo.calls, ['workspace CFM-101']);
    });

    testWidgets('a long topic stays inside its pill on a 360 dp phone', (tester) async {
      // A topic from ICR's own seeded course (`seed-icr-course.ts`).
      const topic = 'Planned preventive maintenance schedules that survive the year';
      await _pump(tester, _Fake(workspace: _course(topics: const [topic])), width: 360);
      expect(tester.takeException(), isNull);
      final label = tester.widget<Text>(find.text(topic));
      expect(label.maxLines, 1);
      expect(label.overflow, TextOverflow.ellipsis);
      final pill = tester.getRect(find.ancestor(of: find.text(topic), matching: find.byType(Container)).first);
      expect(pill.right, lessThanOrEqualTo(360 - 16 + 0.01));
    });

    testWidgets('a tick moves the count at once and tells My Courses', (tester) async {
      final page = await _pump(tester, _Fake());
      await tester.tap(find.byKey(const ValueKey('tick-m4')));
      await tester.pump();
      expect(find.text('4 of 8 done'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(page.repo.calls, contains('mark m4 true'));
      expect(find.text('4 of 8 done'), findsOneWidget);
      expect(page.changes, 1);
      // Taking it back.
      await tester.tap(find.byKey(const ValueKey('tick-m4')));
      await tester.pumpAndSettle();
      expect(page.repo.calls, contains('mark m4 false'));
      expect(find.text('3 of 8 done'), findsOneWidget);
    });

    testWidgets('a refused tick is put back and the API sentence shown', (tester) async {
      final repo = _Fake()
        ..markError = ApiError('This section is marked done as you finish its lessons.', statusCode: 400);
      final page = await _pump(tester, repo);
      await tester.tap(find.byKey(const ValueKey('tick-m5')));
      await tester.pumpAndSettle();
      expect(find.text('3 of 8 done'), findsOneWidget);
      expect(find.text('This section is marked done as you finish its lessons.'), findsOneWidget);
      expect(page.changes, 0);
    });

    testWidgets('every module done: the finished line and View Certificate', (tester) async {
      final repo = _Fake(
        workspace: _course(done: 8, certificate: const WorkspaceCertificate(certificateId: 'C-1')),
      );
      final page = await _pump(tester, repo);
      expect(find.text('8 of 8 done'), findsOneWidget);
      expect(find.text('Course finished. Your certificate is ready.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('view-certificate')));
      await tester.pumpAndSettle();
      expect(page.opened, ['/learning/courses/CFM-101/certificate']);
    });

    testWidgets('finished with CPD credits and no certificate', (tester) async {
      await _pump(tester, _Fake(workspace: _course(done: 8, cpd: 4)));
      expect(find.text('Course finished. 4 CPD credits were added to your record.'), findsOneWidget);
      expect(find.byKey(const ValueKey('view-certificate')), findsNothing);
    });

    testWidgets('a course with no syllabus says so', (tester) async {
      final repo = _Fake(
        workspace: const CourseWorkspace(
          courseId: 'c',
          code: 'CFM-101',
          title: 'Empty',
          modulesTotal: 0,
          modulesDone: 0,
        ),
      );
      await _pump(tester, repo);
      expect(find.text('No Syllabus Yet'), findsOneWidget);
      expect(find.text('0 of 0 done'), findsOneWidget);
    });

    testWidgets('a module finished by its lessons has no tick and opens its lessons', (tester) async {
      final repo = _Fake(
        workspace: CourseWorkspace(
          courseId: 'c',
          code: 'CFM-101',
          title: 'Mixed',
          modules: const [
            WorkspaceModule(
              id: 'm1',
              title: 'Watch',
              lessons: [
                WorkspaceLesson(id: 'l1', kind: LessonKind.video, title: 'Welcome', durationSec: 65),
                WorkspaceLesson(id: 'l2', kind: LessonKind.quiz, title: 'Check', locked: 'SEQUENTIAL'),
              ],
            ),
          ],
          modulesTotal: 1,
          modulesDone: 0,
        ),
      );
      final page = await _pump(tester, repo);
      expect(find.byKey(const ValueKey('tick-m1')), findsNothing);
      expect(find.text('This module is finished by watching its lessons.'), findsOneWidget);
      expect(find.text('1:05'), findsOneWidget);
      expect(find.text('Quiz'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lesson-l2')));
      await tester.pumpAndSettle();
      expect(page.opened, isEmpty);
      await tester.tap(find.byKey(const ValueKey('lesson-l1')));
      await tester.pumpAndSettle();
      expect(page.opened, ['/learning/courses/CFM-101/learn/l1']);
    });

    // The website's course page links a handout to open as it is, and shares no course file: the app reads it in the
    // course file viewer, with Download and no Share, and no name over it (only a lesson's resource carries one).
    testWidgets('a stored handout picture opens in the course file viewer: Download, no Share', (tester) async {
      const plan = WorkspaceMaterial(
        id: 'h2',
        kind: MaterialKind.file,
        title: 'Floor Plan',
        url: '/uploads/plan.png',
        mimeType: 'image/png',
      );
      final repo = _Fake(workspace: _course(handouts: const [plan]))..files['/uploads/plan.png'] = fakePagePng;
      final page = await _pump(tester, repo);
      await tester.tap(find.byKey(const ValueKey('material-h2')));
      await tester.pumpAndSettle();
      expect(find.byType(ResourceViewerScreen), findsOneWidget);
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(find.text('Floor Plan'), findsOneWidget);
      expect(find.byKey(const ValueKey('resource-viewer-image')), findsOneWidget);
      expect(find.byTooltip('Share'), findsNothing);
      expect(repo.calls, contains('file /uploads/plan.png'));

      await tester.tap(find.byKey(const ValueKey('resource-viewer-download')));
      await tester.pumpAndSettle();
      // Saved under its title, with the stored file's extension.
      expect(page.saver.saved.single.fileName, 'Floor Plan.png');
      expect(page.saver.saved.single.bytes, fakePagePng);
      expect(find.text('Saved Floor Plan.png.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('resource-viewer-close')));
      await tester.pumpAndSettle();
      expect(find.byType(ResourceViewerScreen), findsNothing);
      expect(find.text('Course Handouts'), findsOneWidget);
    });

    testWidgets('a PDF handout is read in the course file viewer, with no name over its pages', (tester) async {
      const guide = WorkspaceMaterial(
        id: 'h3',
        kind: MaterialKind.file,
        title: 'Safety Guide',
        url: '/uploads/guide.pdf',
        mimeType: 'application/pdf',
      );
      final pdfBytes = Uint8List.fromList(utf8.encode('%PDF-1.7'));
      final repo = _Fake(workspace: _course(handouts: const [guide]))..files['/uploads/guide.pdf'] = pdfBytes;
      final page = await _pump(tester, repo);
      await tester.tap(find.byKey(const ValueKey('material-h3')));
      await tester.pumpAndSettle();
      expect(find.byType(ResourceViewerScreen), findsOneWidget);
      expect(page.pdf.opened.single, pdfBytes);
      expect(page.pdf.rendered, isNotEmpty);
      expect(find.byKey(const ValueKey('lesson-pdf-watermark-0')), findsNothing);
      expect(find.byTooltip('Share'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('resource-viewer-download')));
      await tester.pumpAndSettle();
      expect(page.saver.saved.single.fileName, 'Safety Guide.pdf');
      expect(page.saver.saved.single.mimeType, 'application/pdf');
    });

    testWidgets('a handout the app cannot show is saved where the member chooses, as a browser saves it', (
      tester,
    ) async {
      final repo = _Fake()..files['/uploads/handbook.txt'] = Uint8List.fromList(utf8.encode('Fire exits first.'));
      final page = await _pump(tester, repo);
      await tester.tap(find.byKey(const ValueKey('material-h1')));
      await tester.pumpAndSettle();
      expect(find.byType(ResourceViewerScreen), findsNothing);
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(repo.calls, contains('file /uploads/handbook.txt'));
      expect(page.saver.saved.single.fileName, 'Course Handbook.txt');
      expect(find.text('Saved Course Handbook.txt.'), findsOneWidget);
    });

    testWidgets('a handout that cannot be read or saved says so', (tester) async {
      const guide = WorkspaceMaterial(
        id: 'h3',
        kind: MaterialKind.file,
        title: 'Safety Guide',
        url: '/uploads/guide.pdf',
        mimeType: 'application/pdf',
      );
      final repo = _Fake(workspace: _course(handouts: const [guide, _handbook]))
        ..files['/uploads/handbook.txt'] = Uint8List.fromList(utf8.encode('Fire exits first.'));
      final page = await _pump(tester, repo);

      // One the app can show: the viewer opens at once and says the file could not be opened.
      await tester.tap(find.byKey(const ValueKey('material-h3')));
      await tester.pumpAndSettle();
      expect(find.byType(ResourceViewerScreen), findsOneWidget);
      expect(find.text('We could not open this file.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('resource-viewer-close')));
      await tester.pumpAndSettle();

      // One it saves: nothing opens.
      await tester.tap(find.byKey(const ValueKey('material-mm1')));
      await tester.pumpAndSettle();
      expect(find.text('Unable to open Notes. Try again.'), findsOneWidget);
      expect(page.saver.saved, isEmpty);

      // The phone's Save sheet refusing it.
      page.saver.fail = true;
      await tester.tap(find.byKey(const ValueKey('material-h1')));
      await tester.pumpAndSettle();
      expect(find.text('We could not download this file. Try again.'), findsOneWidget);
      expect(page.saver.saved, isEmpty);
    });
  });

  group('Refusals and hand-offs', () {
    testWidgets('no place: this page gives way to the course page', (tester) async {
      final repo = _Fake(refusal: const WorkspaceRefusal.notEnrolled('/learning/professional-development/CFM-101'));
      final page = await _pump(tester, repo, settle: false);
      expect(page.backs, 1);
      expect(page.opened, ['/learning/professional-development/CFM-101']);
    });

    testWidgets('a place still waiting: told so, with My Courses', (tester) async {
      const sentence = 'Your place on this course is not confirmed yet. You can open the material once it is.';
      final page = await _pump(tester, _Fake(refusal: const WorkspaceRefusal.notConfirmed(sentence)));
      expect(find.text('Place Not Confirmed Yet'), findsOneWidget);
      expect(find.text(sentence), findsOneWidget);
      await tester.tap(find.text('My Courses'));
      await tester.pumpAndSettle();
      // The page closes and My Courses opens, wherever the page was opened from (a notice, a chat, the timeline).
      expect(page.backs, 1);
      expect(page.opened, ['/learning/courses']);
    });

    testWidgets('opened from My Courses, My Courses only closes the page', (tester) async {
      const sentence = 'Your place on this course is not confirmed yet. You can open the material once it is.';
      final page = await _pump(
        tester,
        _Fake(refusal: const WorkspaceRefusal.notConfirmed(sentence)),
        fromMyCourses: true,
      );
      await tester.tap(find.text('My Courses'));
      await tester.pumpAndSettle();
      expect(page.backs, 1);
      expect(page.opened, isEmpty);
    });

    testWidgets('a recorded course with no lessons: My Courses opens My Courses', (tester) async {
      final repo = _Fake(
        workspace: const CourseWorkspace(
          courseId: 'c',
          code: 'REC-1',
          title: 'Recorded',
          modulesTotal: 0,
          modulesDone: 0,
          recorded: true,
        ),
      );
      final page = await _pump(tester, repo);
      await tester.tap(find.text('My Courses'));
      await tester.pumpAndSettle();
      expect(page.backs, 1);
      expect(page.opened, ['/learning/courses']);
    });

    testWidgets('a recorded course opens its player where the member left off', (tester) async {
      final repo = _Fake(
        workspace: const CourseWorkspace(
          courseId: 'c',
          code: 'REC-1',
          title: 'Recorded',
          modules: [
            WorkspaceModule(
              id: 'm1',
              title: 'One',
              lessons: [WorkspaceLesson(id: 'l1', kind: LessonKind.video, title: 'A')],
            ),
          ],
          modulesTotal: 1,
          modulesDone: 0,
          recorded: true,
          resumeLessonId: 'l7',
        ),
      );
      final page = await _pump(tester, repo, settle: false);
      expect(page.backs, 1);
      expect(page.opened, ['/learning/courses/REC-1/learn/l7']);
    });

    testWidgets('a recorded course with no lessons says so', (tester) async {
      final repo = _Fake(
        workspace: const CourseWorkspace(
          courseId: 'c',
          code: 'REC-1',
          title: 'Recorded',
          modulesTotal: 0,
          modulesDone: 0,
          recorded: true,
        ),
      );
      final page = await _pump(tester, repo);
      expect(find.text('No Lessons Yet'), findsOneWidget);
      expect(page.opened, isEmpty);
      expect(page.backs, 0);
    });

    testWidgets('a failed read offers Try Again', (tester) async {
      final repo = _Fake();
      final failing = _Failing(repo);
      tester.view.physicalSize = const Size(780, 1690);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: CourseWorkspaceScreen(code: 'CFM-101', onBack: () {}, repository: failing, clock: () => _now),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unable to Open Course'), findsOneWidget);
      expect(find.text('We could not open this course.'), findsOneWidget);
      failing.fail = false;
      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();
      expect(find.text('Facility Basics'), findsOneWidget);
    });
  });

  group('Assignments', () {
    testWidgets('a link with ?tab=assignments opens on them; each shows its state and action', (tester) async {
      final repo = _Fake()
        ..rows = [
          _assignment(
            'a1',
            submission: AssignmentSubmission(
              id: 's1',
              status: SubmissionStatus.graded,
              score: 8,
              feedback: 'Clear and complete.',
              submittedAt: DateTime(2026, 11, 28, 17),
            ),
          ),
          _assignment(
            'a2',
            submission: const AssignmentSubmission(id: 's2', status: SubmissionStatus.returned, feedback: 'Add costs.'),
          ),
          _assignment(
            'a3',
            submission: const AssignmentSubmission(id: 's3', status: SubmissionStatus.submitted),
          ),
          _assignment('a4', due: DateTime(2026, 11, 30, 17)),
          _assignment('a5', due: DateTime(2026, 12, 4, 17)),
        ];
      await _pump(tester, repo, tab: WorkspaceTab.assignments);
      expect(repo.calls, ['workspace CFM-101', 'assignments']);
      expect(find.text('8/10'), findsOneWidget);
      expect(find.text('Feedback'), findsOneWidget);
      expect(find.text('Clear and complete.'), findsOneWidget);
      expect(find.text('Sent Back'), findsNWidgets(2));
      expect(find.textContaining('Please have another go.'), findsOneWidget);
      expect(find.text('Handed In'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('Not Handed In'), findsOneWidget);
      expect(find.text('Due 4 Dec 2026, 5:00 PM · Out of 10'), findsOneWidget);
      expect(find.byKey(const ValueKey('hand-in-a1')), findsNothing);
      expect(find.text('Hand In Again'), findsOneWidget);
      expect(find.text('Change My Answer'), findsOneWidget);
      expect(find.text('Hand In'), findsNWidgets(2));
    });

    testWidgets('none set yet', (tester) async {
      await _pump(tester, _Fake(), tab: WorkspaceTab.assignments);
      expect(find.text('No Assignments Yet'), findsOneWidget);
      expect(find.text('No work has been set for this course yet.'), findsOneWidget);
    });

    testWidgets('a failed read says so and reads again', (tester) async {
      final repo = _Fake()..assignmentsError = ApiError('Server is busy.', statusCode: 500);
      await _pump(tester, repo, tab: WorkspaceTab.assignments);
      expect(find.text('Unable to Load Assignments'), findsOneWidget);
      expect(find.text('Server is busy.'), findsOneWidget);
      repo.assignmentsError = null;
      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();
      expect(find.text('No Assignments Yet'), findsOneWidget);
    });

    testWidgets('a handed-in file opens in the course file viewer: Download, no Share', (tester) async {
      final repo = _Fake()
        ..rows = [
          _assignment(
            'a7',
            submission: AssignmentSubmission(
              id: 's7',
              status: SubmissionStatus.submitted,
              uploadId: 'stored-plan.png',
              fileName: 'My plan.png',
              submittedAt: DateTime(2026, 11, 30, 16, 12),
            ),
          ),
        ]
        ..files['/uploads/stored-plan.png'] = fakePagePng;
      final page = await _pump(tester, repo, tab: WorkspaceTab.assignments);
      await tester.tap(find.byKey(const ValueKey('assignment-file-a7')));
      await tester.pumpAndSettle();
      expect(find.byType(ResourceViewerScreen), findsOneWidget);
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(find.text('My plan.png'), findsOneWidget);
      expect(find.byTooltip('Share'), findsNothing);
      expect(repo.calls, contains('file /uploads/stored-plan.png'));
      await tester.tap(find.byKey(const ValueKey('resource-viewer-download')));
      await tester.pumpAndSettle();
      // Saved under the name it was handed in with.
      expect(page.saver.saved.single.fileName, 'My plan.png');
    });

    testWidgets('handing in nothing is refused and sends nothing', (tester) async {
      final repo = _Fake()..rows = [_assignment('a5', due: DateTime(2026, 12, 4, 17))];
      await _pump(tester, repo, tab: WorkspaceTab.assignments);
      await tester.tap(find.byKey(const ValueKey('hand-in-a5')));
      await tester.pumpAndSettle();
      expect(find.text('My Answer'), findsOneWidget);
      expect(find.text('Attach a File'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hand-in-send')));
      await tester.pumpAndSettle();
      expect(find.text('Write an answer or attach a file.'), findsOneWidget);
      expect(repo.handIns, isEmpty);
    });

    testWidgets('an answer and a file: uploaded on pick, handed in by its stored name, read again', (tester) async {
      final repo = _Fake()..rows = [_assignment('a5', due: DateTime(2026, 12, 4, 17))];
      await _pump(
        tester,
        repo,
        tab: WorkspaceTab.assignments,
        pick: PickedWork(bytes: Uint8List.fromList([1, 2, 3]), name: 'plan.pdf'),
      );
      await tester.tap(find.byKey(const ValueKey('hand-in-a5')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('hand-in-answer')), 'First line\n\nSecond line');
      await tester.tap(find.byKey(const ValueKey('hand-in-attach')));
      await tester.pumpAndSettle();
      expect(repo.uploads, ['plan.pdf']);
      expect(find.text('Replace File'), findsOneWidget);
      expect(find.byKey(const ValueKey('hand-in-file')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hand-in-send')));
      await tester.pumpAndSettle();
      expect(repo.handIns, hasLength(1));
      final sent = repo.handIns.single;
      expect(sent.id, 'a5');
      expect(sent.file?.uploadId, 'stored-plan.pdf');
      expect(sent.html, contains('First line'));
      expect(sent.html, contains('Second line'));
      expect(sent.html, startsWith('<p>'));
      // The sheet closed and the list was read again.
      expect(find.byKey(const ValueKey('hand-in-send')), findsNothing);
      expect(repo.calls.where((c) => c == 'assignments'), hasLength(2));
      expect(find.text('Handed In'), findsOneWidget);
      expect(find.text('plan.pdf'), findsOneWidget);
      expect(find.text('Change My Answer'), findsOneWidget);
    });

    testWidgets('a file of the wrong type is refused before any upload', (tester) async {
      final repo = _Fake()..rows = [_assignment('a5')];
      await _pump(
        tester,
        repo,
        tab: WorkspaceTab.assignments,
        pick: PickedWork(bytes: Uint8List.fromList([1]), name: 'plan.docx'),
      );
      await tester.tap(find.byKey(const ValueKey('hand-in-a5')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('hand-in-attach')));
      await tester.pumpAndSettle();
      expect(find.text('Choose a PDF or a picture (PNG, JPEG or WebP).'), findsOneWidget);
      expect(repo.uploads, isEmpty);
    });

    for (final (status, action) in [
      (SubmissionStatus.submitted, 'Change My Answer'),
      (SubmissionStatus.returned, 'Hand In Again'),
    ]) {
      testWidgets('$action opens with the stored answer and file and sends that file again', (tester) async {
        final repo = _Fake()
          ..rows = [
            _assignment(
              'a1',
              submission: AssignmentSubmission(
                id: 's1',
                status: status,
                text: '<p>Old answer</p>',
                uploadId: 'stored-a.pdf',
                fileName: 'a.pdf',
                fileSize: 3,
                submittedAt: DateTime(2026, 11, 28, 17),
              ),
            ),
          ];
        await _pump(tester, repo, tab: WorkspaceTab.assignments);
        await tester.tap(find.byKey(const ValueKey('hand-in-a1')));
        await tester.pumpAndSettle();
        final field = tester.widget<TextField>(find.byKey(const ValueKey('hand-in-answer')));
        expect(field.controller!.text, 'Old answer');
        expect(find.descendant(of: find.byKey(const ValueKey('hand-in-file')), matching: find.text('a.pdf')), findsOne);
        expect(find.text('Replace File'), findsOneWidget);
        await tester.enterText(find.byKey(const ValueKey('hand-in-answer')), 'New answer');
        await tester.tap(find.byKey(const ValueKey('hand-in-send')));
        await tester.pumpAndSettle();
        final sent = repo.handIns.single;
        expect(sent.file?.uploadId, 'stored-a.pdf');
        expect(sent.file?.name, 'a.pdf');
        expect(sent.html, contains('New answer'));
        expect(repo.uploads, isEmpty);
      });
    }

    group('leaving the Hand In sheet', () {
      Future<_Fake> openSheet(WidgetTester tester, {PickedWork? pick}) async {
        final repo = _Fake()..rows = [_assignment('a5', due: DateTime(2026, 12, 4, 17))];
        await _pump(tester, repo, tab: WorkspaceTab.assignments, pick: pick);
        await tester.tap(find.byKey(const ValueKey('hand-in-a5')));
        await tester.pumpAndSettle();
        return repo;
      }

      Finder sheet() => find.byKey(const ValueKey('hand-in-send'));
      Finder ask() => find.text('Discard Your Changes?');

      testWidgets('nothing typed: Back closes it without asking', (tester) async {
        await openSheet(tester);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(ask(), findsNothing);
        expect(sheet(), findsNothing);
      });

      testWidgets('an answer typed: Back asks; Keep Editing keeps it, Discard closes it', (tester) async {
        final repo = await openSheet(tester);
        await tester.enterText(find.byKey(const ValueKey('hand-in-answer')), 'Half an answer');
        await tester.pump();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(ask(), findsOneWidget);
        expect(find.text('Your answer has not been handed in.'), findsOneWidget);
        await tester.tap(find.text('Keep Editing'));
        await tester.pumpAndSettle();
        expect(ask(), findsNothing);
        expect(sheet(), findsOneWidget);
        expect(find.text('Half an answer'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        expect(sheet(), findsNothing);
        expect(repo.handIns, isEmpty);
      });

      testWidgets('an answer typed: a tap on the dimmed page asks, a drag down does not close it', (tester) async {
        await openSheet(tester);
        await tester.enterText(find.byKey(const ValueKey('hand-in-answer')), 'Half an answer');
        await tester.pump();
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(ask(), findsOneWidget);
        await tester.tap(find.text('Keep Editing'));
        await tester.pumpAndSettle();
        await tester.drag(find.byKey(const ValueKey('hand-in-title')), const Offset(0, 900));
        await tester.pumpAndSettle();
        expect(sheet(), findsOneWidget);
        expect(find.text('Half an answer'), findsOneWidget);
      });

      testWidgets('a file attached: Back asks', (tester) async {
        await openSheet(
          tester,
          pick: PickedWork(bytes: Uint8List.fromList([1, 2, 3]), name: 'plan.pdf'),
        );
        await tester.tap(find.byKey(const ValueKey('hand-in-attach')));
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(ask(), findsOneWidget);
      });

      testWidgets('a file still uploading: Back and a tap outside keep it open', (tester) async {
        final gate = Completer<void>();
        final repo = _Fake()
          ..rows = [_assignment('a5')]
          ..uploadGate = gate;
        await _pump(
          tester,
          repo,
          tab: WorkspaceTab.assignments,
          pick: PickedWork(bytes: Uint8List.fromList([1, 2, 3]), name: 'plan.pdf'),
        );
        await tester.tap(find.byKey(const ValueKey('hand-in-a5')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('hand-in-attach')));
        await tester.pump();
        expect(find.text('Uploading…'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(sheet(), findsOneWidget);
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(sheet(), findsOneWidget);
        expect(ask(), findsNothing);
        gate.complete();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('hand-in-file')), findsOneWidget);
      });
    });
  });

  group('Schedule', () {
    _Fake scheduled() => _Fake()
      ..sched = CourseSchedule(
        sessionsHeld: 2,
        attended: 2,
        rate: 75,
        classes: [
          _class('c1', 1, DateTime(2026, 11, 24, 10), mark: AttendanceMark.present, taken: DateTime(2026, 11, 24)),
          _class('c2', 2, DateTime(2026, 11, 26, 10), mark: AttendanceMark.late, taken: DateTime(2026, 11, 26)),
          _class('c3', 3, DateTime(2026, 12, 1, 10), link: 'https://icr.org.in/meet/class/c3'),
          _class('c4', 4, DateTime(2026, 11, 28, 10)),
          _class('c5', 5, DateTime(2026, 12, 8, 10), link: 'meet.example.com/c5'),
        ],
      );

    testWidgets('the attendance figure, the next class and each mark', (tester) async {
      final repo = scheduled();
      await _pump(tester, repo, tab: WorkspaceTab.schedule);
      expect(repo.calls, ['workspace CFM-101', 'schedule']);
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('Attendance So Far'), findsOneWidget);
      expect(find.text('2 of 2 sessions held'), findsOneWidget);
      expect(find.text('Class Schedule'), findsOneWidget);
      expect(find.text('Next: Day 3, Tuesday 1 December'), findsOneWidget);
      expect(find.text('Present'), findsOneWidget);
      expect(find.text('Late'), findsOneWidget);
      expect(find.text('Register Pending'), findsOneWidget);
      expect(find.text('On ICR Meet'), findsNWidgets(2));
      expect(find.text('Tue 1 Dec · 10:00 AM – 1:00 PM'), findsOneWidget);
    });

    testWidgets('no attendance figure before any class is held', (tester) async {
      final repo = _Fake()..sched = CourseSchedule(classes: [_class('c5', 1, DateTime(2026, 12, 8, 10))]);
      await _pump(tester, repo, tab: WorkspaceTab.schedule);
      expect(find.byKey(const ValueKey('attendance')), findsNothing);
      expect(find.text('Attendance So Far'), findsNothing);
      expect(find.text('Next: Day 1, Tuesday 8 December'), findsOneWidget);
    });

    testWidgets('no timetable yet', (tester) async {
      await _pump(tester, _Fake(), tab: WorkspaceTab.schedule);
      expect(find.text('No Timetable Yet'), findsOneWidget);
    });

    testWidgets('Join Class: open from 15 minutes before, early with its time, gone after', (tester) async {
      await _pump(tester, scheduled(), tab: WorkspaceTab.schedule);
      expect(find.byKey(const ValueKey('join-c3')), findsOneWidget);
      expect(find.text('Join Class'), findsOneWidget);
      expect(find.byKey(const ValueKey('join-later-c5')), findsOneWidget);
      expect(find.text('Join Class from 9:45 AM'), findsOneWidget);
    });

    testWidgets('half an hour before, Join Class says when it opens', (tester) async {
      _now = DateTime(2026, 12, 1, 9, 30);
      await _pump(tester, scheduled(), tab: WorkspaceTab.schedule);
      expect(find.byKey(const ValueKey('join-c3')), findsNothing);
      expect(find.byKey(const ValueKey('join-later-c3')), findsOneWidget);
    });

    testWidgets('forty minutes after the end there is nothing to join', (tester) async {
      _now = DateTime(2026, 12, 1, 13, 40);
      await _pump(tester, scheduled(), tab: WorkspaceTab.schedule);
      expect(find.byKey(const ValueKey('join-c3')), findsNothing);
      expect(find.byKey(const ValueKey('join-later-c3')), findsNothing);
      expect(find.text('Next: Day 5, Tuesday 8 December'), findsOneWidget);
    });

    testWidgets('Add to Calendar: four choices, Google opens its address, .ics is saved', (tester) async {
      final page = await _pump(tester, scheduled(), tab: WorkspaceTab.schedule);
      final button = find.descendant(
        of: find.byKey(const ValueKey('class-c3')),
        matching: find.bySemanticsLabel('Add to Calendar'),
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Google Calendar'), findsOneWidget);
      expect(find.text('Outlook / Teams (Work)'), findsOneWidget);
      expect(find.text('Outlook.com (Personal)'), findsOneWidget);
      expect(find.text('Download .ics File'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('calendar-choice-0')));
      await tester.pumpAndSettle();
      final google = page.device.opened.single;
      expect(google.host, 'calendar.google.com');
      expect(google.queryParameters['text'], 'Facility Basics — Day 3: Class 3');
      expect(google.queryParameters['location'], 'https://icr.org.in/meet/class/c3');

      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('calendar-choice-3')));
      await tester.pumpAndSettle();
      final (name, text) = page.device.saved.single;
      expect(name, 'icr-class-c3.ics');
      expect(text, contains('BEGIN:VCALENDAR'));
      expect(text, contains('UID:learning-class-c3@icr'));
    });
  });

  group('From My Courses', () {
    testWidgets('a confirmed place opens My Course from the API, and says when a module was ticked', (tester) async {
      final http = _Http();
      final api = ApiClient(tokens: _Tokens(), baseUrl: 'http://api.test/api/v1');
      api.dio.httpClientAdapter = http;
      tester.view.physicalSize = const Size(780, 3600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      const course = Course(
        id: 'course-1',
        code: 'CFM-101',
        title: 'Facility Basics',
        enrolment: MyEnrolment(id: 'e1', courseId: 'course-1', status: EnrolmentStatus.confirmed),
      );
      final results = <bool>[];
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async => results.add(await openLearnerCourse(context, course)),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(CourseWorkspaceScreen), findsOneWidget);
      expect(http.calls, ['GET /learning/me/courses/CFM-101']);
      expect(find.text('1 of 2 done'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tick-m2')));
      await tester.pumpAndSettle();
      expect(http.calls, contains('PUT /learning/me/courses/CFM-101/modules/m2'));
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(CourseWorkspaceScreen), findsNothing);
      expect(results, [true]);
    });

    testWidgets('a place still waiting: My Courses goes back to My Courses and opens nothing else', (tester) async {
      final http = _Http()..waiting = true;
      final api = ApiClient(tokens: _Tokens(), baseUrl: 'http://api.test/api/v1');
      api.dio.httpClientAdapter = http;
      tester.view.physicalSize = const Size(780, 1690);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final opened = <String>[];
      const course = Course(
        id: 'course-1',
        code: 'CFM-101',
        title: 'Facility Basics',
        enrolment: MyEnrolment(id: 'e1', courseId: 'course-1', status: EnrolmentStatus.confirmed),
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: api),
            Provider<NotificationRouter>.value(
              value: NotificationRouter(openSite: (_, path) async => opened.add(path)),
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(onPressed: () => openLearnerCourse(context, course), child: const Text('Open')),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Place Not Confirmed Yet'), findsOneWidget);
      await tester.tap(find.text('My Courses'));
      await tester.pumpAndSettle();
      expect(find.byType(CourseWorkspaceScreen), findsNothing);
      expect(find.text('Open'), findsOneWidget);
      expect(opened, isEmpty);
    });
  });
}

/// Fails every read until [fail] is cleared.
class _Failing implements WorkspaceRepository {
  _Failing(this.inner);

  final _Fake inner;
  var fail = true;

  @override
  Future<CourseWorkspace> workspace(String code) async {
    if (fail) throw ApiError('Server is busy.', statusCode: 500);
    return inner.workspace(code);
  }

  @override
  Future<ModuleTally> markModule(String code, String moduleId, bool done) => inner.markModule(code, moduleId, done);
  @override
  Future<List<MyAssignment>> assignments(String code) => inner.assignments(code);
  @override
  Future<UploadedWork> uploadWork(Uint8List bytes, String name) => inner.uploadWork(bytes, name);
  @override
  Future<AssignmentSubmission> handIn(String code, String assignmentId, {String? html, UploadedWork? file}) =>
      inner.handIn(code, assignmentId, html: html, file: file);
  @override
  Future<Uint8List> fileBytes(String url) => inner.fileBytes(url);
  @override
  Future<CourseSchedule> schedule(String code) => inner.schedule(code);
  @override
  Future<List<ClassEvent>> classes(DateTime from, DateTime to) => inner.classes(from, to);
}

class _Tokens extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => null;
}

/// The API for the course opened from My Courses: one course of two modules, one done.
class _Http implements HttpClientAdapter {
  final calls = <String>[];
  var done = 1;

  /// The place is still waiting: the course page is refused with the API's bare 403.
  var waiting = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final key = '${options.method} ${options.path}';
    calls.add(key);
    Object body;
    if (waiting && key == 'GET /learning/me/courses/CFM-101') {
      return ResponseBody.fromString(
        jsonEncode({'statusCode': 403, 'message': 'Your place on this course is not confirmed yet.'}),
        403,
        headers: _json,
      );
    }
    if (key == 'GET /learning/me/courses/CFM-101') {
      body = {
        'course': {'id': 'course-1', 'code': 'CFM-101', 'title': 'Facility Basics', 'cpdCredits': 0},
        'enrollment': {'id': 'e1', 'status': 'CONFIRMED'},
        'modules': [
          {'id': 'm1', 'title': 'One', 'completedAt': '2026-11-20T10:00:00.000Z', 'materials': [], 'lessons': []},
          {
            'id': 'm2',
            'title': 'Two',
            'completedAt': done > 1 ? '2026-12-01T10:00:00.000Z' : null,
            'materials': [],
            'lessons': [],
          },
        ],
        'materials': [],
        'modulesTotal': 2,
        'modulesDone': done,
        'certificate': null,
        'delivery': 'TAUGHT',
      };
    } else if (key == 'PUT /learning/me/courses/CFM-101/modules/m2') {
      done = 2;
      body = {'modulesTotal': 2, 'modulesDone': 2, 'completed': true};
    } else {
      return ResponseBody.fromString('{"message":"Not found"}', 404, headers: _json);
    }
    return ResponseBody.fromString(jsonEncode(body), 200, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}
