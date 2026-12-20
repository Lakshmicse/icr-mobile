import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/learning_workspace/class_calendar_links.dart';
import 'package:icr_mobile/features/learning_workspace/course_workspace_screen.dart';
import 'package:icr_mobile/features/learning_workspace/learning_calendar_screen.dart';
import 'package:icr_mobile/features/learning_workspace/workspace_models.dart';
import 'package:icr_mobile/features/learning_workspace/workspace_repository.dart';

import 'helpers/fonts.dart';

/// Tuesday 1 December 2026, 9:50 AM: the morning class is open to join.
DateTime _now = DateTime(2026, 12, 1, 9, 50);

ClassEvent _event(
  String id,
  DateTime start, {
  ClassMode mode = ClassMode.virtual,
  String? link,
  String? location,
  int day = 1,
  int minutes = 180,
}) => ClassEvent(
  lesson: CourseClass(
    id: id,
    day: day,
    title: 'Class $id',
    startsAt: start,
    endsAt: start.add(Duration(minutes: minutes)),
    durationMin: minutes,
    mode: mode,
    joinLink: link,
    location: location,
  ),
  courseCode: 'CFM-101',
  courseTitle: 'Facility Basics',
  batchTitle: 'December cohort',
);

/// Every class of every course, answered for the span asked; the course page's reads for the row that opens it.
class _Classes implements WorkspaceRepository {
  _Classes(this.all);

  final List<ClassEvent> all;
  final spans = <(DateTime, DateTime)>[];
  final calls = <String>[];
  Object? error;

  @override
  Future<List<ClassEvent>> classes(DateTime from, DateTime to) async {
    spans.add((from, to));
    if (error != null) throw error!;
    return [
      for (final e in all)
        if (!e.startsAt.isBefore(from) && e.startsAt.isBefore(to)) e,
    ];
  }

  @override
  Future<CourseWorkspace> workspace(String code) async {
    calls.add('workspace $code');
    return CourseWorkspace(courseId: 'c', code: code, title: 'Facility Basics', modulesTotal: 1, modulesDone: 0);
  }

  @override
  Future<CourseSchedule> schedule(String code) async {
    calls.add('schedule $code');
    return CourseSchedule(classes: [for (final e in all) e.lesson]);
  }

  @override
  Future<ModuleTally> markModule(String code, String moduleId, bool done) => throw UnimplementedError();
  @override
  Future<List<MyAssignment>> assignments(String code) async => const [];
  @override
  Future<UploadedWork> uploadWork(Uint8List bytes, String name) => throw UnimplementedError();
  @override
  Future<AssignmentSubmission> handIn(String code, String assignmentId, {String? html, UploadedWork? file}) =>
      throw UnimplementedError();
  @override
  Future<Uint8List> fileBytes(String url) => throw UnimplementedError();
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

/// A December with one class gone by this morning, one open now, one in person, one hybrid; one in November.
List<ClassEvent> _december() => [
  _event('c5', DateTime(2026, 11, 26, 10), link: 'https://icr.org.in/meet/class/c5', minutes: 60),
  _event('c0', DateTime(2026, 12, 1, 6), link: 'https://icr.org.in/meet/class/c0', minutes: 60),
  _event('c1', DateTime(2026, 12, 1, 10), link: 'https://icr.org.in/meet/class/c1', day: 3),
  _event('c2', DateTime(2026, 12, 3, 10), mode: ClassMode.inPerson, location: 'Bengaluru', day: 4),
  _event('c3', DateTime(2026, 12, 10, 14), mode: ClassMode.hybrid, link: 'https://icr.org.in/meet/class/c3', day: 5),
];

Future<_Device> _pump(WidgetTester tester, _Classes repo) async {
  tester.view.physicalSize = const Size(780, 3600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final device = _Device();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: LearningCalendarScreen(onBack: () {}, repository: repo, device: device, clock: () => _now),
    ),
  );
  await tester.pumpAndSettle();
  return device;
}

Future<void> _month(WidgetTester tester, String which) async {
  await tester.tap(find.byTooltip(which));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => _now = DateTime(2026, 12, 1, 9, 50));

  testWidgets('asks for the six weeks the grid shows and opens on the next class', (tester) async {
    final repo = _Classes(_december());
    await _pump(tester, repo);
    expect(find.text('My Calendar'), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    // Monday 30 November to the day after Sunday 10 January.
    expect(repo.spans, [(DateTime(2026, 11, 30), DateTime(2027, 1, 11))]);
    // A hybrid class counts in both.
    expect(find.text('In Person (2)'), findsOneWidget);
    expect(find.text('Virtual (3)'), findsOneWidget);
    expect(find.text('Upcoming in December'), findsOneWidget);
    expect(find.text('2 classes'), findsOneWidget);
    expect(find.text('Tue 1 Dec · Today'), findsOneWidget);
    expect(find.text('Thu 10 Dec'), findsOneWidget);
    expect(find.byKey(const ValueKey('agenda-c0')), findsNothing);
    expect(find.byKey(const ValueKey('agenda-c1')), findsOneWidget);
    expect(find.text('Day 3 · Facility Basics'), findsOneWidget);
    expect(find.text('10:00 AM – 1:00 PM · Class c1'), findsOneWidget);
    // The website's words for the mode, in Title Case as every chip is.
    expect(find.text('Virtual — Live Online'), findsOneWidget);
    expect(find.text('Hybrid'), findsOneWidget);
    // Join only while the room is open, and no early form here.
    expect(find.byKey(const ValueKey('join-c1')), findsOneWidget);
    expect(find.byKey(const ValueKey('join-c3')), findsNothing);
    expect(find.byKey(const ValueKey('join-later-c3')), findsNothing);
    // A dot per virtual class; the in-person day has none on this tab.
    expect(find.byKey(const ValueKey('dot-12-1-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('dot-12-3-0')), findsNothing);
    expect(find.byKey(const ValueKey('dot-12-10-0')), findsOneWidget);
  });

  testWidgets('In Person lists the venue and the hybrid class; the pick sticks across months', (tester) async {
    final repo = _Classes(_december());
    await _pump(tester, repo);
    await tester.tap(find.text('In Person (2)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('agenda-c2')), findsOneWidget);
    expect(find.byKey(const ValueKey('agenda-c3')), findsOneWidget);
    expect(find.byKey(const ValueKey('agenda-c1')), findsNothing);
    expect(find.text('Bengaluru'), findsOneWidget);
    expect(find.text('In Person'), findsOneWidget);
    expect(find.byKey(const ValueKey('dot-12-3-0')), findsOneWidget);

    await _month(tester, 'Next Month');
    expect(find.text('January 2027'), findsOneWidget);
    expect(find.text('No In-Person Classes in January'), findsOneWidget);
    expect(
      find.text('Classes appear here once you are enrolled on a cohort and your institute has set its timetable.'),
      findsOneWidget,
    );
    // Monday 28 December to the day after Sunday 7 February.
    expect(repo.spans.last, (DateTime(2026, 12, 28), DateTime(2027, 2, 8)));

    // Back to December: read once already, so nothing is asked.
    await _month(tester, 'Previous Month');
    expect(repo.spans, hasLength(2));
    expect(find.text('Upcoming in December'), findsOneWidget);
    expect(find.byKey(const ValueKey('agenda-c2')), findsOneWidget);
  });

  testWidgets('a month gone by lists all its classes', (tester) async {
    final repo = _Classes(_december());
    await _pump(tester, repo);
    await _month(tester, 'Previous Month');
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Classes in November'), findsOneWidget);
    expect(find.text('1 class'), findsOneWidget);
    expect(find.text('Thu 26 Nov'), findsOneWidget);
    expect(find.byKey(const ValueKey('join-c5')), findsNothing);

    // Today comes back to December without asking again.
    await tester.tap(find.byKey(const ValueKey('calendar-today')));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(repo.spans, hasLength(2));
  });

  testWidgets('a day of the next month on the grid moves the page there', (tester) async {
    final repo = _Classes(_december());
    await _pump(tester, repo);
    await tester.tap(find.byKey(const ValueKey('day-2027-1-2')));
    await tester.pumpAndSettle();
    expect(find.text('January 2027'), findsOneWidget);
    expect(repo.spans, hasLength(2));
  });

  testWidgets('a failed read says so and reads again', (tester) async {
    final repo = _Classes(_december())..error = ApiError('Server is busy.', statusCode: 500);
    await _pump(tester, repo);
    expect(find.text('Unable to Load Classes'), findsOneWidget);
    expect(find.text('Server is busy.'), findsOneWidget);
    repo.error = null;
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(find.text('Upcoming in December'), findsOneWidget);
  });

  testWidgets('no classes at all', (tester) async {
    await _pump(tester, _Classes(const []));
    expect(find.text('In Person (0)'), findsOneWidget);
    expect(find.text('Virtual (0)'), findsOneWidget);
    expect(find.text('No Virtual Classes in December'), findsOneWidget);
  });

  testWidgets('Add to Calendar offers the calendar page words and builds the class entry', (tester) async {
    final device = await _pump(tester, _Classes(_december()));
    await tester.tap(
      find.descendant(of: find.byKey(const ValueKey('agenda-c1')), matching: find.bySemanticsLabel('Add to Calendar')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Outlook / Teams (Work or School)'), findsOneWidget);
    expect(find.text('Download .ics (Apple and Others)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('calendar-choice-3')));
    await tester.pumpAndSettle();
    final (name, text) = device.saved.single;
    expect(name, 'icr-class-c1.ics');
    expect(text, contains('UID:class-c1@icr'));
    expect(text, contains('/learning/courses/CFM-101?tab=schedule'));
  });

  testWidgets('a class opens its course page on the Schedule', (tester) async {
    final repo = _Classes(_december());
    await _pump(tester, repo);
    await tester.tap(find.text('Day 3 · Facility Basics'));
    await tester.pumpAndSettle();
    expect(find.byType(CourseWorkspaceScreen), findsOneWidget);
    expect(find.text('My Course'), findsOneWidget);
    expect(repo.calls, ['workspace CFM-101', 'schedule CFM-101']);
    expect(find.text('Class Schedule'), findsOneWidget);
  });
}
