import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import 'class_calendar_links.dart';
import 'workspace_kit.dart';

/// The four choices' words. The course page and the calendar word them as the website's two menus do.
class CalendarChoiceWords {
  const CalendarChoiceWords({
    this.google = 'Google Calendar',
    required this.outlookWork,
    this.outlookPersonal = 'Outlook.com (Personal)',
    required this.download,
  });

  final String google;
  final String outlookWork;
  final String outlookPersonal;
  final String download;

  /// The Schedule tab's (`ClassCalendarMenu.tsx`).
  static const course = CalendarChoiceWords(outlookWork: 'Outlook / Teams (Work)', download: 'Download .ics File');

  /// My Calendar's (`CalendarEventRow`).
  static const calendar = CalendarChoiceWords(
    outlookWork: 'Outlook / Teams (Work or School)',
    download: 'Download .ics (Apple and Others)',
  );
}

/// "Add to Calendar": Google, Outlook for work, Outlook.com, or the `.ics` file, for one class.
Future<void> showAddToCalendarSheet(
  BuildContext context, {
  required ClassCalendarEntry entry,
  required String fileName,
  required ClassCalendarDevice device,
  CalendarChoiceWords words = CalendarChoiceWords.course,
  String prodId = '-//ICR//Learning//EN',
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final picked = await showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (sheet) => _AddToCalendarSheet(words: words, onPick: (i) => Navigator.of(sheet).pop(i)),
  );
  if (picked == null) return;
  var ok = true;
  try {
    switch (picked) {
      case 0:
        ok = await device.open(googleCalendarUri(entry));
      case 1:
        ok = await device.open(outlookCalendarUri(entry, OutlookAccount.work));
      case 2:
        ok = await device.open(outlookCalendarUri(entry, OutlookAccount.personal));
      default:
        // Backing out of "Save as" is the member's choice, not a failure.
        await device.saveIcs(fileName, classIcs(entry, prodId: prodId));
    }
  } catch (_) {
    ok = false;
  }
  if (!ok) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Unable to open your calendar. Try again.')));
  }
}

class _AddToCalendarSheet extends StatelessWidget {
  const _AddToCalendarSheet({required this.words, required this.onPick});

  final CalendarChoiceWords words;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final rows = [
      (LucideIcons.calendar, words.google),
      (LucideIcons.mail, words.outlookWork),
      (LucideIcons.mail, words.outlookPersonal),
      (LucideIcons.download, words.download),
    ];
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10),
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: AppColors.outlineVariant, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(workspaceGutter, 14, workspaceGutter, 10),
            child: Text('Add to Calendar', style: WorkspaceText.heading),
          ),
          const WorkspaceHairline(),
          for (final (i, (icon, label)) in rows.indexed) ...[
            if (i > 0) const WorkspaceHairline(indent: workspaceGutter),
            InkWell(
              key: ValueKey('calendar-choice-$i'),
              onTap: () => onPick(i),
              child: SizedBox(
                height: 52,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: workspaceGutter),
                  child: Row(
                    children: [
                      Icon(icon, size: 20, color: AppColors.onSurfaceVariant),
                      const SizedBox(width: 14),
                      Expanded(child: Text(label, style: WorkspaceText.bodyInk)),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
