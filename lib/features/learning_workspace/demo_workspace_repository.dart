import 'dart:convert';
import 'dart:typed_data';

import '../../core/api/api_error.dart';
import 'workspace_models.dart';
import 'workspace_repository.dart';

/// Sample content for the demo build: one taught course (`CFM-101`) with four modules, two handouts, two pieces of
/// work and six classes, timed around now so Join is open on one of them.
class DemoWorkspaceRepository implements WorkspaceRepository {
  DemoWorkspaceRepository({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Set<String> _done = {'m1', 'm2'};
  final Map<String, AssignmentSubmission> _handedIn = {};

  static const code = 'CFM-101';
  static const title = 'Certified Facility Manager Foundations';

  static const _modules = [
    (
      'm1',
      'Facility Management Basics',
      'What a facility manager does, and the services a building needs.',
      90,
      ['Hard and soft services', 'Service levels'],
    ),
    ('m2', 'Health, Safety and Fire', 'Risk assessments, permits to work and fire drills.', 120, <String>[]),
    ('m3', 'Maintenance Planning', 'Planned and reactive maintenance, and the asset register.', null, <String>[]),
    ('m4', 'Budgets and Contracts', 'Building a budget and managing service contracts.', 60, <String>[]),
  ];

  @override
  Future<CourseWorkspace> workspace(String code) async {
    if (code != DemoWorkspaceRepository.code) throw ApiError('Course not found', statusCode: 404);
    final now = _clock();
    final modules = [
      for (final (id, title, summary, minutes, topics) in _modules)
        WorkspaceModule(
          id: id,
          title: title,
          summary: summary,
          durationMin: minutes,
          topics: topics,
          completedAt: _done.contains(id) ? now.subtract(const Duration(days: 3)) : null,
          materials: id == 'm1'
              ? const [
                  WorkspaceMaterial(
                    id: 'mm1',
                    kind: MaterialKind.link,
                    title: 'BIFM service guide',
                    url: 'https://www.iwfm.org.uk',
                    description: 'Reading for the first class.',
                  ),
                ]
              : const [],
        ),
    ];
    return CourseWorkspace(
      courseId: 'demo-course',
      code: DemoWorkspaceRepository.code,
      title: title,
      cpdCredits: 4,
      certificateEnabled: true,
      modules: modules,
      handouts: const [
        WorkspaceMaterial(
          id: 'h1',
          kind: MaterialKind.file,
          title: 'Course handbook',
          url: '/uploads/demo-course-handbook.pdf',
          description: 'Timetable, reading list and how the course is assessed.',
          mimeType: 'application/pdf',
        ),
        WorkspaceMaterial(
          id: 'h2',
          kind: MaterialKind.link,
          title: 'ICR Learning Center',
          url: 'https://icr.org.in/learning',
        ),
      ],
      modulesTotal: modules.length,
      modulesDone: modules.where((m) => m.done).length,
    );
  }

  @override
  Future<ModuleTally> markModule(String code, String moduleId, bool done) async {
    done ? _done.add(moduleId) : _done.remove(moduleId);
    return ModuleTally(
      modulesTotal: _modules.length,
      modulesDone: _done.length,
      completed: _done.length >= _modules.length,
    );
  }

  @override
  Future<List<MyAssignment>> assignments(String code) async {
    final now = _clock();
    return [
      MyAssignment(
        id: 'a1',
        title: 'Service level agreement review',
        brief: '<p>Read the sample agreement and list three service levels you would change, with your reasons.</p>',
        dueAt: now.subtract(const Duration(days: 5)),
        maxScore: 10,
        submission:
            _handedIn['a1'] ??
            AssignmentSubmission(
              id: 's1',
              status: SubmissionStatus.graded,
              text: '<p>The cleaning response time, the helpdesk hours and the reporting cycle.</p>',
              submittedAt: now.subtract(const Duration(days: 6)),
              score: 8,
              feedback: 'Clear reasons. Say more about how you would measure the new levels.',
            ),
      ),
      MyAssignment(
        id: 'a2',
        title: 'Fire drill plan',
        brief: '<p>Write a fire drill plan for a three-floor office.</p>',
        dueAt: now.add(const Duration(days: 3)),
        maxScore: 20,
        submission: _handedIn['a2'],
      ),
    ];
  }

  @override
  Future<UploadedWork> uploadWork(Uint8List bytes, String name) async =>
      UploadedWork(uploadId: 'demo-$name', name: name, size: bytes.length);

  @override
  Future<AssignmentSubmission> handIn(String code, String assignmentId, {String? html, UploadedWork? file}) async {
    final sub = AssignmentSubmission(
      id: 'demo-$assignmentId',
      status: SubmissionStatus.submitted,
      text: html,
      uploadId: file?.uploadId,
      fileName: file?.name,
      fileSize: file?.size,
      submittedAt: _clock(),
    );
    _handedIn[assignmentId] = sub;
    return sub;
  }

  @override
  Future<Uint8List> fileBytes(String url) async =>
      Uint8List.fromList(utf8.encode('The demo has no stored files. On ICR this opens $url.'));

  List<CourseClass> _classes() {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    CourseClass at(int day, Duration from, int minutes, String title, {ClassMode mode = ClassMode.virtual}) {
      final start = today.add(from);
      return CourseClass(
        id: 'c$day',
        day: day,
        title: title,
        startsAt: start,
        endsAt: start.add(Duration(minutes: minutes)),
        durationMin: minutes,
        mode: mode,
        location: mode == ClassMode.inPerson ? 'ICR Training Centre, Bengaluru' : null,
        joinLink: mode == ClassMode.inPerson ? null : 'https://icr.org.in/meet/class/c$day',
        icrMeet: mode != ClassMode.inPerson,
        registerTakenAt: from.isNegative ? start : null,
        mark: day == 1 ? AttendanceMark.present : (day == 2 ? AttendanceMark.late : null),
      );
    }

    final soon = now.difference(today) + const Duration(minutes: 10);
    return [
      at(1, const Duration(days: -7, hours: 10), 180, 'What a facility manager does'),
      at(2, const Duration(days: -3, hours: 10), 180, 'Risk assessments'),
      at(3, soon, 120, 'Fire safety drills'),
      at(4, const Duration(days: 4, hours: 10), 180, 'Planned maintenance', mode: ClassMode.inPerson),
      at(5, const Duration(days: 8, hours: 10), 180, 'The asset register'),
      at(6, const Duration(days: 12, hours: 14), 120, 'Budgets and contracts'),
    ];
  }

  @override
  Future<CourseSchedule> schedule(String code) async =>
      CourseSchedule(sessionsHeld: 2, attended: 2, rate: 100, classes: _classes());

  @override
  Future<List<ClassEvent>> classes(DateTime from, DateTime to) async => [
    for (final c in _classes())
      if (!c.startsAt.isBefore(from) && c.startsAt.isBefore(to))
        ClassEvent(lesson: c, courseCode: code, courseTitle: title, batchTitle: 'December 2026 cohort'),
  ];
}
