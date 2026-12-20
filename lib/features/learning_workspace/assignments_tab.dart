import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart';
import '../site/html_view.dart';
import 'hand_in_sheet.dart';
import 'workspace_controller.dart';
import 'workspace_files.dart';
import 'workspace_format.dart';
import 'workspace_kit.dart';
import 'workspace_models.dart';
import 'workspace_rules.dart';

/// The Assignments (`CourseAssignmentsPanel.tsx`): each piece of work with its brief, due date, state and feedback,
/// and the way to hand it in, again, or change the answer.
class AssignmentsTab extends StatelessWidget {
  const AssignmentsTab({
    super.key,
    required this.controller,
    required this.clock,
    this.pickFile,
    this.files = const WorkspaceFiles(),
  });

  final WorkspaceController controller;
  final DateTime Function() clock;
  final WorkPicker? pickFile;

  /// Where a handed-in file is read and saved.
  final WorkspaceFiles files;

  @override
  Widget build(BuildContext context) {
    final load = controller.assignments;
    final rows = load.data;
    if (rows == null) {
      if (load.error != null) {
        return WorkspaceState(
          icon: LucideIcons.circleAlert,
          title: 'Unable to Load Assignments',
          body: load.error!,
          actions: [WorkspaceButton(label: 'Try Again', outline: true, onPressed: controller.loadAssignments)],
        );
      }
      return const WorkspaceSpinner(top: 40);
    }
    if (rows.isEmpty) {
      return const WorkspaceState(
        icon: LucideIcons.fileText,
        title: 'No Assignments Yet',
        body: 'No work has been set for this course yet.',
      );
    }
    final now = clock();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final a in rows) ...[
          AssignmentRow(assignment: a, controller: controller, now: now, pickFile: pickFile, files: files),
          const WorkspaceHairline(),
        ],
      ],
    );
  }
}

/// One piece of work.
class AssignmentRow extends StatelessWidget {
  const AssignmentRow({
    super.key,
    required this.assignment,
    required this.controller,
    required this.now,
    this.pickFile,
    this.files = const WorkspaceFiles(),
  });

  final MyAssignment assignment;
  final WorkspaceController controller;
  final DateTime now;
  final WorkPicker? pickFile;

  /// Where the handed-in file is read and saved.
  final WorkspaceFiles files;

  @override
  Widget build(BuildContext context) {
    final a = assignment;
    final sub = a.submission;
    final chip = assignmentChip(a, now);
    final action = handInAction(sub);
    final tone = switch (chip.kind) {
      AssignmentChipKind.graded => PillTone.success,
      AssignmentChipKind.handedIn => PillTone.primary,
      AssignmentChipKind.sentBack => PillTone.warning,
      AssignmentChipKind.overdue => PillTone.error,
      AssignmentChipKind.notHandedIn => PillTone.grey,
    };
    final dueLine = a.dueAt == null
        ? 'Out of ${scoreLabel(a.maxScore)}'
        : 'Due ${dateTimeOf(a.dueAt!)} · Out of ${scoreLabel(a.maxScore)}';
    void link(String href) {
      final uri = normaliseJoinLink(href);
      if (uri != null) openUrl(context, uri);
    }

    return Padding(
      key: ValueKey('assignment-${a.id}'),
      padding: const EdgeInsets.fromLTRB(workspaceGutter, 14, workspaceGutter, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(a.title, style: WorkspaceText.rowTitle)),
              const SizedBox(width: 10),
              WorkspacePill(key: ValueKey('assignment-chip-${a.id}'), label: chip.label, tone: tone),
            ],
          ),
          const SizedBox(height: 4),
          Text(dueLine, style: WorkspaceText.meta),
          if (a.brief.trim().isNotEmpty) ...[const SizedBox(height: 8), HtmlView(html: a.brief, onLink: link)],
          if (sub?.feedback != null) ...[
            const SizedBox(height: 12),
            sub!.status == SubmissionStatus.returned
                ? WorkspaceCallout(
                    tone: CalloutTone.warning,
                    title: 'Sent Back',
                    text: 'Please have another go.\n${sub.feedback}',
                  )
                : WorkspaceCallout(tone: CalloutTone.info, title: 'Feedback', text: sub.feedback!),
          ],
          if (sub != null) ...[
            const SizedBox(height: 12),
            Text(
              sub.submittedAt == null
                  ? 'Handed in'
                  : sub.attempt > 1
                  ? 'Handed in ${dateTimeOf(sub.submittedAt!)} (attempt ${sub.attempt})'
                  : 'Handed in ${dateTimeOf(sub.submittedAt!)}',
              style: WorkspaceText.small,
            ),
            if (sub.uploadId != null)
              TextButton.icon(
                key: ValueKey('assignment-file-${a.id}'),
                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                onPressed: () => openWorkspaceFile(
                  context,
                  controller.repository,
                  url: '/uploads/${sub.uploadId}',
                  title: sub.fileName ?? 'My File',
                  fileName: sub.fileName,
                  files: files,
                ),
                icon: const Icon(LucideIcons.paperclip, size: 15, color: AppColors.primary),
                label: Text(sub.fileName ?? 'My File', style: WorkspaceText.link),
              ),
            if (sub.text != null) ...[const SizedBox(height: 6), HtmlView(html: sub.text!, onLink: link)],
          ],
          if (action != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: WorkspaceButton(
                key: ValueKey('hand-in-${a.id}'),
                label: action,
                outline: sub != null,
                onPressed: () => showHandInSheet(context, controller: controller, assignment: a, pickFile: pickFile),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
