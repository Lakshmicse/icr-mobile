import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../learning/learning_format.dart' show titleCase;
import 'add_to_calendar_sheet.dart';
import 'class_calendar_links.dart';
import 'schedule_tab.dart' show CalendarButton, ClassJoinButton;
import 'workspace_format.dart';
import 'workspace_kit.dart';
import 'workspace_models.dart';

/// The calendar entry for a class on My Calendar (`toIcsEvent`, `components/calendar/addToCalendar.ts`): the class
/// and its course page in the description, the joining address (else the venue) as the location.
ClassCalendarEntry calendarClassEntry(ClassEvent e) {
  final c = e.lesson;
  final page = AppConfig.sitePage('/learning/courses/${Uri.encodeComponent(e.courseCode)}?tab=schedule').toString();
  return ClassCalendarEntry(
    uid: 'class-${c.id}@icr',
    start: c.startsAt,
    end: c.startsAt.add(Duration(minutes: c.durationMin)),
    title: '${e.courseTitle} — Day ${c.day}: ${c.title}',
    description: '${c.title}\n$page',
    location: c.joinLink ?? c.location,
    url: page,
  );
}

/// One class on My Calendar's agenda (`EventRow.tsx`): "Day 3 · Course", the time and what the class is about, the
/// venue for one with no link, how it meets, Join while its room is open, and Add to Calendar.
class ClassAgendaRow extends StatelessWidget {
  const ClassAgendaRow({
    super.key,
    required this.event,
    required this.clock,
    required this.device,
    required this.onOpen,
  });

  final ClassEvent event;
  final DateTime Function() clock;
  final ClassCalendarDevice device;

  /// Opens the course page on its Schedule.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final c = e.lesson;
    final hasLink = c.joinLink != null;
    return Padding(
      key: ValueKey('agenda-${c.id}'),
      padding: const EdgeInsets.fromLTRB(workspaceGutter, 12, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.10), shape: BoxShape.circle),
            child: const Icon(LucideIcons.graduationCap, size: 16, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: onOpen,
                  child: Text(
                    'Day ${c.day} · ${e.courseTitle}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: WorkspaceText.bodyInk.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${timeRange(c.startsAt, c.startsAt.add(Duration(minutes: c.durationMin)))} · ${c.title}',
                  style: WorkspaceText.meta,
                ),
                if (c.location != null && !hasLink) ...[
                  const SizedBox(height: 3),
                  IconLine(icon: LucideIcons.mapPin, text: c.location!),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    WorkspacePill(
                      label: titleCase(c.mode.label),
                      icon: hasLink ? LucideIcons.video : LucideIcons.mapPin,
                      tone: hasLink ? PillTone.primary : PillTone.grey,
                    ),
                    ClassJoinButton(lesson: c, clock: clock, label: 'Join'),
                  ],
                ),
              ],
            ),
          ),
          CalendarButton(
            onTap: () => showAddToCalendarSheet(
              context,
              entry: calendarClassEntry(e),
              fileName: classIcsName(c.id),
              device: device,
              words: CalendarChoiceWords.calendar,
            ),
          ),
        ],
      ),
    );
  }
}
