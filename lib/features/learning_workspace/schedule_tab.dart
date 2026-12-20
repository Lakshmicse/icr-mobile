import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/util/join_window.dart';
import '../../core/util/links.dart';
import 'add_to_calendar_sheet.dart';
import 'class_calendar_links.dart';
import 'workspace_controller.dart';
import 'workspace_format.dart';
import 'workspace_kit.dart';
import 'workspace_models.dart';
import 'workspace_rules.dart';

/// The Schedule (`CourseSchedulePanel.tsx`): the attendance figure, then every class as Day 1, Day 2 … with its
/// time, venue or ICR Meet, the learner's mark, Add to Calendar and Join Class.
class ScheduleTab extends StatelessWidget {
  const ScheduleTab({
    super.key,
    required this.controller,
    required this.courseTitle,
    required this.clock,
    required this.device,
  });

  final WorkspaceController controller;
  final String courseTitle;
  final DateTime Function() clock;
  final ClassCalendarDevice device;

  @override
  Widget build(BuildContext context) {
    final load = controller.schedule;
    final data = load.data;
    if (data == null) {
      if (load.error != null) {
        return WorkspaceState(
          icon: LucideIcons.circleAlert,
          title: 'Unable to Load Class Schedule',
          body: load.error!,
          actions: [WorkspaceButton(label: 'Try Again', outline: true, onPressed: controller.loadSchedule)],
        );
      }
      return const WorkspaceSpinner(top: 40);
    }
    if (data.classes.isEmpty) {
      return const WorkspaceState(
        icon: LucideIcons.calendarX,
        title: 'No Timetable Yet',
        body: 'Your batch has no timetable on ICR yet. Your institute will add classes as they are scheduled.',
      );
    }
    final now = clock();
    final next = nextClass(data.classes, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.sessionsHeld > 0) ...[
          Padding(
            key: const ValueKey('attendance'),
            padding: const EdgeInsets.fromLTRB(workspaceGutter, 16, workspaceGutter, 16),
            child: Row(
              children: [
                Text('${data.rate ?? 0}%', style: WorkspaceText.stat),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Attendance So Far', style: WorkspaceText.statLabel),
                      const SizedBox(height: 2),
                      Text(attendedOfHeld(data.attended, data.sessionsHeld), style: WorkspaceText.meta),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const WorkspaceHairline(),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(workspaceGutter, 16, workspaceGutter, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Class Schedule', style: WorkspaceText.heading),
              const SizedBox(height: 2),
              Text(
                next == null ? allClassesHeld(data.classes.length) : 'Next: Day ${next.day}, ${longDay(next.startsAt)}',
                style: WorkspaceText.meta,
              ),
            ],
          ),
        ),
        const WorkspaceHairline(),
        for (final c in data.classes) ...[
          ClassRow(lesson: c, courseTitle: courseTitle, clock: clock, device: device),
          const WorkspaceHairline(),
        ],
      ],
    );
  }
}

/// The calendar entry for a class of the course page (`ClassCalendarMenu.tsx`): the joining address is its location.
ClassCalendarEntry courseClassEntry(CourseClass c, String courseTitle) => ClassCalendarEntry(
  uid: 'learning-class-${c.id}@icr',
  start: c.startsAt,
  end: c.endsAtOrLength,
  title: '$courseTitle — Day ${c.day}: ${c.title}',
  description: c.joinLink ?? '',
  location: c.joinLink ?? c.location,
  url: c.joinLink,
);

/// One class: its Day chip (filled while the room is open), title, time, venue or ICR Meet, the mark, Add to
/// Calendar and Join Class. A class gone by with no mark is dimmed.
class ClassRow extends StatelessWidget {
  const ClassRow({
    super.key,
    required this.lesson,
    required this.courseTitle,
    required this.clock,
    required this.device,
  });

  final CourseClass lesson;
  final String courseTitle;
  final DateTime Function() clock;
  final ClassCalendarDevice device;

  @override
  Widget build(BuildContext context) {
    final c = lesson;
    return JoinWindowBuilder(
      windows: [classWindow(c)],
      clock: clock,
      builder: (context, state, _) {
        final past = state == JoinState.closed;
        final when = c.endsAt == null
            ? '${shortDay(c.startsAt)} · ${timeOf(c.startsAt)}'
            : '${shortDay(c.startsAt)} · ${timeRange(c.startsAt, c.endsAt!)}';
        final mark = c.mark;
        final markWidget = mark != null
            ? WorkspacePill(
                label: mark.label,
                tone: switch (mark) {
                  AttendanceMark.present => PillTone.success,
                  AttendanceMark.late => PillTone.warning,
                  AttendanceMark.absent => PillTone.error,
                  AttendanceMark.excused => PillTone.grey,
                },
              )
            : c.registerTakenAt != null
            ? Text('Not Marked', style: WorkspaceText.small)
            : past
            ? Text('Register Pending', style: WorkspaceText.small)
            : null;
        return Opacity(
          opacity: past && mark == null ? 0.72 : 1,
          child: Padding(
            key: ValueKey('class-${c.id}'),
            padding: const EdgeInsets.fromLTRB(workspaceGutter, 14, workspaceGutter, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WorkspacePill(
                  label: 'Day ${c.day}',
                  tone: state == JoinState.open ? PillTone.primarySolid : PillTone.grey,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.title, style: WorkspaceText.classTitle),
                      const SizedBox(height: 4),
                      IconLine(icon: LucideIcons.clock, text: when),
                      if (c.location != null) ...[
                        const SizedBox(height: 3),
                        IconLine(icon: LucideIcons.mapPin, text: c.location!),
                      ],
                      if (c.icrMeet) ...[
                        const SizedBox(height: 3),
                        const IconLine(icon: LucideIcons.video, text: 'On ICR Meet'),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ?markWidget,
                          CalendarButton(
                            onTap: () => showAddToCalendarSheet(
                              context,
                              entry: courseClassEntry(c, courseTitle),
                              fileName: classIcsName(c.id),
                              device: device,
                            ),
                          ),
                          ClassJoinButton(lesson: c, clock: clock, label: 'Join Class', showEarly: true),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The add-to-calendar glyph.
class CalendarButton extends StatelessWidget {
  const CalendarButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Add to Calendar',
    child: InkResponse(
      onTap: onTap,
      radius: 20,
      child: const SizedBox(
        width: 36,
        height: 36,
        child: Icon(LucideIcons.calendarPlus, size: 19, color: AppColors.onSurfaceVariant),
      ),
    ),
  );
}

/// Join for a class, read through the app's one join rule (`join_window.dart`): pressable from 15 minutes before
/// the start to 30 after the end; before that greyed with the time it opens ([showEarly]), or not drawn; gone after
/// it, and never drawn for a class with nothing to join.
class ClassJoinButton extends StatelessWidget {
  const ClassJoinButton({
    super.key,
    required this.lesson,
    required this.clock,
    required this.label,
    this.showEarly = false,
  });

  final CourseClass lesson;
  final DateTime Function() clock;
  final String label;
  final bool showEarly;

  @override
  Widget build(BuildContext context) {
    final link = normaliseJoinLink(lesson.joinLink);
    if (link == null) return const SizedBox.shrink();
    return JoinWindowBuilder(
      windows: [classWindow(lesson)],
      clock: clock,
      builder: (context, state, window) => switch (state) {
        JoinState.open => WorkspaceButton(
          key: ValueKey('join-${lesson.id}'),
          label: label,
          icon: LucideIcons.video,
          onPressed: () => openUrl(context, link),
        ),
        JoinState.early when showEarly => WorkspaceButton(
          key: ValueKey('join-later-${lesson.id}'),
          label: '$label from ${timeOf(window!.opensAt)}',
          icon: LucideIcons.video,
          outline: true,
          onPressed: null,
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}
