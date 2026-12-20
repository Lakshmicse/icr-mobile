import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/join_window.dart';
import 'package:icr_mobile/features/learning/learning_models.dart' show EnrolmentStatus;
import 'package:icr_mobile/features/learning_workspace/class_calendar_links.dart';
import 'package:icr_mobile/features/learning_workspace/workspace_format.dart';
import 'package:icr_mobile/features/learning_workspace/workspace_models.dart';
import 'package:icr_mobile/features/learning_workspace/workspace_rules.dart';

CourseClass _class({
  String id = 'c1',
  int day = 1,
  required DateTime start,
  DateTime? end,
  int? minutes,
  ClassMode mode = ClassMode.virtual,
  String? link = 'https://meet.google.com/abc-defg-hij',
}) => CourseClass(
  id: id,
  day: day,
  title: 'Class $day',
  startsAt: start,
  endsAt: end,
  durationMin: minutes ?? classDurationMin(start, end),
  mode: mode,
  joinLink: link,
);

ClassEvent _event(CourseClass c) => ClassEvent(lesson: c, courseCode: 'CFM-101', courseTitle: 'Facility Basics');

void main() {
  group('where a place opens (learnerCourseHref)', () {
    test('a confirmed or finished place on a taught course opens the course page', () {
      expect(learnerCourseTarget(status: EnrolmentStatus.confirmed), LearnerTarget.workspace);
      expect(learnerCourseTarget(status: EnrolmentStatus.completed), LearnerTarget.workspace);
      expect(learnerCourseTarget(status: EnrolmentStatus.confirmed, recorded: false), LearnerTarget.workspace);
    });

    test('anything else opens the course sheet', () {
      for (final s in [EnrolmentStatus.pending, EnrolmentStatus.waitlisted, EnrolmentStatus.cancelled, null]) {
        expect(learnerCourseTarget(status: s), LearnerTarget.courseSheet, reason: '$s');
      }
      expect(learnerCourseTarget(status: EnrolmentStatus.confirmed, recorded: true), LearnerTarget.courseSheet);
    });
  });

  test('the tab a link names', () {
    expect(workspaceTabFromQuery(null), WorkspaceTab.syllabus);
    expect(workspaceTabFromQuery(''), WorkspaceTab.syllabus);
    expect(workspaceTabFromQuery('syllabus'), WorkspaceTab.syllabus);
    expect(workspaceTabFromQuery('assignments'), WorkspaceTab.assignments);
    expect(workspaceTabFromQuery('schedule'), WorkspaceTab.schedule);
    expect(workspaceTabFromQuery('attendance'), WorkspaceTab.schedule);
    expect(workspaceTabFromQuery('junk'), WorkspaceTab.syllabus);
  });

  test('progress and the finished line', () {
    expect(progressPercent(3, 8), 38);
    expect(progressPercent(0, 0), 0);
    expect(isFinished(0, 0), isFalse);
    expect(isFinished(7, 8), isFalse);
    expect(isFinished(8, 8), isTrue);
    expect(finishedLine(hasCertificate: true, cpdCredits: 4), 'Course finished. Your certificate is ready.');
    expect(
      finishedLine(hasCertificate: false, cpdCredits: 4),
      'Course finished. 4 CPD credits were added to your record.',
    );
    expect(finishedLine(hasCertificate: false, cpdCredits: 0), 'Course finished.');
  });

  group('assignments', () {
    final now = DateTime(2026, 12, 11, 12);
    MyAssignment work({AssignmentSubmission? sub, DateTime? due}) =>
        MyAssignment(id: 'a1', title: 'Plan', dueAt: due, maxScore: 10, submission: sub);
    AssignmentSubmission sub(SubmissionStatus s, {num? score}) =>
        AssignmentSubmission(id: 's', status: s, score: score);

    test('the chip by state', () {
      expect(assignmentChip(work(sub: sub(SubmissionStatus.graded, score: 8)), now).label, '8/10');
      expect(assignmentChip(work(sub: sub(SubmissionStatus.graded, score: 8)), now).kind, AssignmentChipKind.graded);
      expect(assignmentChip(work(sub: sub(SubmissionStatus.submitted)), now).label, 'Handed In');
      expect(assignmentChip(work(sub: sub(SubmissionStatus.returned)), now).label, 'Sent Back');
      expect(assignmentChip(work(due: now.subtract(const Duration(hours: 1))), now).label, 'Overdue');
      expect(assignmentChip(work(due: now.add(const Duration(days: 1))), now).label, 'Not Handed In');
      expect(assignmentChip(work(), now).label, 'Not Handed In');
    });

    test('who may hand in, and the button', () {
      expect(canHandIn(null), isTrue);
      expect(canHandIn(sub(SubmissionStatus.submitted)), isTrue);
      expect(canHandIn(sub(SubmissionStatus.returned)), isTrue);
      expect(canHandIn(sub(SubmissionStatus.graded)), isFalse);
      expect(handInAction(null), 'Hand In');
      expect(handInAction(sub(SubmissionStatus.returned)), 'Hand In Again');
      expect(handInAction(sub(SubmissionStatus.submitted)), 'Change My Answer');
      expect(handInAction(sub(SubmissionStatus.graded)), isNull);
    });

    test('what may be sent', () {
      expect(handInProblem('', hasFile: false), 'Write an answer or attach a file.');
      expect(handInProblem('<p> </p>', hasFile: false), 'Write an answer or attach a file.');
      expect(
        handInProblem('<p>${'a' * 50001}</p>', hasFile: false),
        'Your answer is too long. Shorten it, or attach a file.',
      );
      expect(handInProblem('<p>My answer</p>', hasFile: false), isNull);
      expect(handInProblem('', hasFile: true), isNull);
      expect(workFileProblem('work.docx', 100), 'Choose a PDF or a picture (PNG, JPEG or WebP).');
      expect(workFileProblem('work.pdf', 11 * 1024 * 1024), 'The file must be 10 MB or smaller. Choose a smaller one.');
      expect(workFileProblem('work.JPG', 1000), isNull);
    });
  });

  group('classes', () {
    final start = DateTime(2026, 12, 1, 10);
    final end = DateTime(2026, 12, 1, 13);

    test('a class length, 60 minutes with no end or a bad one', () {
      expect(classDurationMin(start, null), 60);
      expect(classDurationMin(start, start.subtract(const Duration(hours: 1))), 60);
      expect(classDurationMin(start, end), 180);
    });

    test('Join opens 15 minutes before and closes 30 after the end', () {
      final c = _class(start: start, end: end);
      expect(classJoinable(c, start.subtract(const Duration(minutes: 16))), isFalse);
      expect(classJoinable(c, start.subtract(const Duration(minutes: 15))), isTrue);
      expect(classJoinable(c, end.add(const Duration(minutes: 30))), isTrue);
      expect(classJoinable(c, end.add(const Duration(minutes: 31))), isFalse);
      expect(classJoinable(_class(start: start, end: end, link: null), start), isFalse);
      expect(classState(c, start.subtract(const Duration(hours: 1))), JoinState.early);
    });

    test('the next class, and the line when all are held', () {
      final classes = [
        _class(id: 'a', day: 1, start: start, end: end),
        _class(id: 'b', day: 2, start: start.add(const Duration(days: 2)), end: end.add(const Duration(days: 2))),
      ];
      expect(nextClass(classes, start.add(const Duration(days: 1)))?.id, 'b');
      expect(nextClass(classes, start.add(const Duration(days: 5))), isNull);
      expect(allClassesHeld(8), 'All 8 classes held');
      expect(allClassesHeld(1), '1 class, all held');
    });

    test('a join link gets https and nothing else is offered', () {
      expect(normaliseJoinLink('meet.google.com/x').toString(), 'https://meet.google.com/x');
      expect(normaliseJoinLink('  zoom.us/j/1 ').toString(), 'https://zoom.us/j/1');
      expect(normaliseJoinLink('https://icr.org.in/meet/class/c1').toString(), 'https://icr.org.in/meet/class/c1');
      expect(normaliseJoinLink('javascript://alert(1)'), isNull);
      expect(normaliseJoinLink('ftp://files.example.com/x'), isNull);
      expect(normaliseJoinLink('  '), isNull);
      expect(normaliseJoinLink(null), isNull);
    });
  });

  group('the calendar', () {
    test('how each mode meets', () {
      expect(meetsAs(ClassMode.hybrid, ClassWhere.inPerson), isTrue);
      expect(meetsAs(ClassMode.hybrid, ClassWhere.virtual), isTrue);
      expect(meetsAs(ClassMode.inPerson, ClassWhere.inPerson), isTrue);
      expect(meetsAs(ClassMode.inPerson, ClassWhere.virtual), isFalse);
      expect(meetsAs(ClassMode.virtual, ClassWhere.virtual), isTrue);
      expect(meetsAs(ClassMode.online, ClassWhere.virtual), isTrue);
      expect(meetsAs(ClassMode.online, ClassWhere.inPerson), isFalse);
    });

    test('the tab follows the soonest class', () {
      final month = DateTime(2026, 12);
      final now = DateTime(2026, 12, 10, 9);
      final pastVirtual = _event(_class(id: 'p', start: DateTime(2026, 12, 2, 10)));
      final aheadInPerson = _event(_class(id: 'i', start: DateTime(2026, 12, 15, 10), mode: ClassMode.inPerson));
      final aheadHybrid = _event(_class(id: 'h', start: DateTime(2026, 12, 12, 10), mode: ClassMode.hybrid));
      expect(autoWhere([aheadHybrid, aheadInPerson], month, now), ClassWhere.virtual);
      expect(autoWhere([aheadInPerson], month, now), ClassWhere.inPerson);
      expect(autoWhere([], month, now), ClassWhere.virtual);
      expect(autoWhere([pastVirtual, aheadInPerson], month, now), ClassWhere.inPerson);
      // A month wholly past: virtual if it has any.
      expect(autoWhere([pastVirtual], month, DateTime(2027, 1, 5)), ClassWhere.virtual);
      final counts = whereCounts([pastVirtual, aheadInPerson, aheadHybrid], month);
      expect(counts.inPerson, 2);
      expect(counts.virtual, 2);
    });

    test('six Monday-started weeks', () {
      final days = monthGridDays(2026, 12);
      expect(days, hasLength(42));
      expect(days.first, DateTime(2026, 11, 30));
      expect(days.first.weekday, DateTime.monday);
      expect(days.any((d) => d == DateTime(2026, 12, 31)), isTrue);
      // June 2026 starts on a Monday.
      expect(monthGridDays(2026, 6).first, DateTime(2026, 6));
      final span = gridSpan(2026, 12);
      expect(span.from, DateTime(2026, 11, 30));
      expect(span.to, DateTime(2027, 1, 11));
    });

    test('upcoming, else all; grouped by day', () {
      final a = _event(_class(id: 'a', start: DateTime(2026, 12, 1, 10)));
      final b = _event(_class(id: 'b', start: DateTime(2026, 12, 1, 15)));
      final c = _event(_class(id: 'c', start: DateTime(2026, 12, 3, 10)));
      final ofMonth = monthEvents([
        c,
        b,
        a,
        _event(_class(id: 'x', start: DateTime(2026, 11, 30, 9))),
      ], DateTime(2026, 12));
      expect(ofMonth.map((e) => e.id), ['a', 'b', 'c']);
      final mid = upcomingOrAll(ofMonth, DateTime(2026, 12, 2));
      expect(mid.upcoming, isTrue);
      expect(mid.events.map((e) => e.id), ['c']);
      final after = upcomingOrAll(ofMonth, DateTime(2027, 1, 2));
      expect(after.upcoming, isFalse);
      expect(after.events, hasLength(3));
      final groups = groupByDay(ofMonth);
      expect(groups, hasLength(2));
      expect(groups.first.events.map((e) => e.id), ['a', 'b']);
    });
  });

  test('lessons and the not-enrolled page', () {
    expect(
      firstLessonId(const [
        WorkspaceModule(id: 'm1', title: 'No lessons'),
        WorkspaceModule(
          id: 'm2',
          title: 'Lessons',
          lessons: [
            WorkspaceLesson(id: 'l1', kind: LessonKind.video, title: 'One'),
            WorkspaceLesson(id: 'l2', kind: LessonKind.quiz, title: 'Two'),
          ],
        ),
      ]),
      'l1',
    );
    expect(firstLessonId(const []), isNull);
    expect(notEnrolledPath('CFM-101', '/learning/assessment/cfm'), '/learning/assessment/cfm');
    expect(notEnrolledPath('CFM-101', 'https://evil.example.com'), '/learning/professional-development/CFM-101');
    expect(notEnrolledPath('CFM-101', null), '/learning/professional-development/CFM-101');
    expect(lessonPath('CFM-101', 'l1'), '/learning/courses/CFM-101/learn/l1');
    expect(certificatePath('CFM-101'), '/learning/courses/CFM-101/certificate');
  });

  group('calendar links', () {
    final entry = ClassCalendarEntry(
      uid: 'learning-class-c1@icr',
      start: DateTime.utc(2026, 12, 1, 4, 30),
      end: DateTime.utc(2026, 12, 1, 7, 30),
      title: 'Facility Basics — Day 3: Drills, fire; safety',
      description: 'https://meet.google.com/abc\nsecond line',
      location: 'https://meet.google.com/abc',
      url: 'https://meet.google.com/abc',
    );

    test('Google Calendar', () {
      final uri = googleCalendarUri(entry);
      expect(uri.host, 'calendar.google.com');
      expect(uri.path, '/calendar/render');
      expect(uri.queryParameters['action'], 'TEMPLATE');
      expect(uri.queryParameters['dates'], '20261201T043000Z/20261201T073000Z');
      expect(uri.queryParameters['details'], 'https://meet.google.com/abc\nsecond line');
      expect(uri.queryParameters['location'], 'https://meet.google.com/abc');
      expect(uri.queryParameters['text'], entry.title);
    });

    test('Outlook for work and Outlook.com', () {
      final work = outlookCalendarUri(entry, OutlookAccount.work);
      final personal = outlookCalendarUri(entry, OutlookAccount.personal);
      expect(work.host, 'outlook.office.com');
      expect(personal.host, 'outlook.live.com');
      expect(work.path, '/calendar/0/deeplink/compose');
      expect(work.queryParameters['rru'], 'addevent');
      expect(work.queryParameters['path'], '/calendar/action/compose');
      expect(work.queryParameters['startdt'], '2026-12-01T04:30:00.000Z');
      expect(work.queryParameters['enddt'], '2026-12-01T07:30:00.000Z');
      expect(work.queryParameters['subject'], entry.title);
    });

    test('the .ics file', () {
      final ics = classIcs(entry, stamp: DateTime.utc(2026, 11, 8, 12, 30));
      expect(ics, contains('\r\n'));
      final lines = ics.split('\r\n');
      expect(lines.first, 'BEGIN:VCALENDAR');
      expect(lines, contains('PRODID:-//ICR//Learning//EN'));
      expect(lines, contains('UID:learning-class-c1@icr'));
      expect(lines, contains('DTSTAMP:20261108T123000Z'));
      expect(lines, contains('DTSTART:20261201T043000Z'));
      expect(lines, contains(r'SUMMARY:Facility Basics — Day 3: Drills\, fire\; safety'));
      expect(lines, contains(r'DESCRIPTION:https://meet.google.com/abc\nsecond line'));
      expect(lines.last, 'END:VCALENDAR');
      expect(classIcsName('ck_12-3'), 'icr-class-ck123.ics');
    });
  });

  test('formats', () {
    final at = DateTime(2026, 12, 1, 17);
    expect(shortDay(at), 'Tue 1 Dec');
    expect(shortDay(DateTime(2026, 11, 30)), 'Mon 30 Nov');
    expect(longDay(DateTime(2026, 11, 30)), 'Monday 30 November');
    expect(dateTimeOf(at), '1 Dec 2026, 5:00 PM');
    expect(timeRange(DateTime(2026, 12, 1, 10), DateTime(2026, 12, 1, 13)), '10:00 AM – 1:00 PM');
    expect(timeOf(DateTime(2026, 12, 1, 0, 5)), '12:05 AM');
    expect(monthYear(DateTime(2026, 12)), 'December 2026');
    expect(videoClock(65), '1:05');
    expect(videoClock(3725), '1:02:05');
    expect(doneOfTotal(3, 8), '3 of 8 done');
    expect(classCount(1), '1 class');
    expect(classCount(3), '3 classes');
    expect(attendedOfHeld(3, 4), '3 of 4 sessions held');
    expect(scoreLabel(7.5), '7.5');
    expect(scoreLabel(8.0), '8');
  });
}
