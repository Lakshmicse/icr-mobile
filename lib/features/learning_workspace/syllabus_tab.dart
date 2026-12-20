import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import 'workspace_controller.dart';
import 'workspace_files.dart';
import 'workspace_format.dart';
import 'workspace_kit.dart';
import 'workspace_models.dart';
import 'workspace_rules.dart';

/// The Syllabus (`CourseWorkspacePage.tsx`): the course handouts, then each module as a row with its tick (or, with
/// lessons, the lessons), its minutes, topics and handouts.
class SyllabusTab extends StatelessWidget {
  const SyllabusTab({
    super.key,
    required this.controller,
    required this.workspace,
    required this.onTick,
    this.files = const WorkspaceFiles(),
  });

  final WorkspaceController controller;
  final CourseWorkspace workspace;
  final void Function(WorkspaceModule module, bool done) onTick;

  /// Where a handout is read and saved.
  final WorkspaceFiles files;

  @override
  Widget build(BuildContext context) {
    final w = workspace;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (w.modulesTotal == 0)
          const WorkspaceState(
            icon: LucideIcons.bookOpen,
            title: 'No Syllabus Yet',
            body:
                'This course has no syllabus on ICR yet, so there is nothing to mark done. Your institute marks the '
                'place complete when you finish.',
          ),
        if (w.handouts.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(workspaceGutter, 16, workspaceGutter, 4),
            child: Text('Course Handouts', style: WorkspaceText.heading),
          ),
          for (final (i, m) in w.handouts.indexed) ...[
            if (i > 0) const WorkspaceHairline(indent: workspaceGutter),
            MaterialRow(material: m, controller: controller, files: files),
          ],
          const SizedBox(height: 8),
          const WorkspaceHairline(),
        ],
        for (final (i, m) in w.modules.indexed) ...[
          ModuleRow(
            module: m,
            index: i,
            code: w.code,
            busy: controller.ticking(m.id),
            controller: controller,
            onTick: (done) => onTick(m, done),
            files: files,
          ),
          const WorkspaceHairline(),
        ],
      ],
    );
  }
}

/// A handout: its kind's glyph, the title as a link, and its description.
class MaterialRow extends StatelessWidget {
  const MaterialRow({
    super.key,
    required this.material,
    required this.controller,
    this.indent = workspaceGutter,
    this.files = const WorkspaceFiles(),
  });

  final WorkspaceMaterial material;
  final WorkspaceController controller;
  final double indent;

  /// Where the handout is read and saved.
  final WorkspaceFiles files;

  @override
  Widget build(BuildContext context) {
    final m = material;
    final icon = switch (m.kind) {
      MaterialKind.file => LucideIcons.fileText,
      MaterialKind.link => LucideIcons.link,
      MaterialKind.video => LucideIcons.circlePlay,
    };
    return InkWell(
      key: ValueKey('material-${m.id}'),
      onTap: () => openWorkspaceFile(
        context,
        controller.repository,
        url: m.url,
        title: m.title,
        mimeType: m.mimeType,
        files: files,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(indent, 10, workspaceGutter, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 18, color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.title, style: WorkspaceText.link),
                  if (m.description != null) ...[
                    const SizedBox(height: 2),
                    Text(m.description!, style: WorkspaceText.meta),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One module: the tick at the left (a check or an empty circle for a module finished by its lessons), "1. Title",
/// its minutes and "Done", the summary, the topics, the lessons and the handouts.
class ModuleRow extends StatelessWidget {
  const ModuleRow({
    super.key,
    required this.module,
    required this.index,
    required this.code,
    required this.busy,
    required this.controller,
    required this.onTick,
    this.files = const WorkspaceFiles(),
  });

  final WorkspaceModule module;
  final int index;
  final String code;
  final bool busy;
  final WorkspaceController controller;
  final ValueChanged<bool> onTick;

  /// Where the module's handouts are read and saved.
  final WorkspaceFiles files;

  @override
  Widget build(BuildContext context) {
    final m = module;
    return Padding(
      key: ValueKey('module-${m.id}'),
      padding: const EdgeInsets.fromLTRB(8, 12, workspaceGutter, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: m.hasLessons
                ? Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      m.done ? LucideIcons.circleCheck : LucideIcons.circle,
                      size: 22,
                      color: m.done ? AppColors.emerald700 : AppColors.outline,
                    ),
                  )
                : Semantics(
                    label: 'Mark ${m.title} done',
                    child: SizedBox(
                      width: 40,
                      height: 26,
                      child: Checkbox(
                        key: ValueKey('tick-${m.id}'),
                        value: m.done,
                        activeColor: AppColors.primary,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: busy ? null : (v) => onTick(v ?? false),
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${index + 1}. ${m.title}', style: WorkspaceText.rowTitle),
                if ((m.durationMin ?? 0) > 0 || m.done) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if ((m.durationMin ?? 0) > 0) WorkspacePill(label: '${m.durationMin} min'),
                      if (m.done) const WorkspacePill(label: 'Done', tone: PillTone.success),
                    ],
                  ),
                ],
                if (m.summary != null) ...[const SizedBox(height: 6), Text(m.summary!, style: WorkspaceText.body)],
                if (m.topics.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final t in m.topics) WorkspacePill(label: t)]),
                ],
                if (m.hasLessons) ...[
                  const SizedBox(height: 10),
                  Text('This module is finished by watching its lessons.', style: WorkspaceText.small),
                  const SizedBox(height: 2),
                  for (final l in m.lessons) LessonRow(lesson: l, code: code),
                ],
                if (m.materials.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  for (final mat in m.materials)
                    MaterialRow(material: mat, controller: controller, indent: 0, files: files),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A recorded lesson under its module, opening the player; a closed one is named but not linked.
class LessonRow extends StatelessWidget {
  const LessonRow({super.key, required this.lesson, required this.code});

  final WorkspaceLesson lesson;
  final String code;

  @override
  Widget build(BuildContext context) {
    final l = lesson;
    final locked = l.locked != null;
    final icon = l.done
        ? LucideIcons.circleCheck
        : locked
        ? LucideIcons.lock
        : switch (l.kind) {
            LessonKind.article => LucideIcons.fileText,
            LessonKind.quiz => LucideIcons.fileQuestion,
            LessonKind.video => LucideIcons.circlePlay,
          };
    final trailing = switch (l.kind) {
      LessonKind.article => 'Notes',
      LessonKind.quiz => 'Quiz',
      LessonKind.video => videoClock(l.durationSec),
    };
    return InkWell(
      key: ValueKey('lesson-${l.id}'),
      onTap: locked ? null : () => openWorkspaceHref(context, lessonPath(code, l.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 16, color: l.done ? AppColors.emerald700 : AppColors.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l.title,
                style: locked
                    ? WorkspaceText.body.copyWith(color: AppColors.outline)
                    : WorkspaceText.body.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            Text(trailing, style: WorkspaceText.small),
          ],
        ),
      ),
    );
  }
}
