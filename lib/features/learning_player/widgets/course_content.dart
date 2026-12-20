import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../lesson_models.dart';
import '../lesson_rules.dart';
import '../lesson_words.dart';
import 'lesson_styles.dart';

/// The phone's course list under the lesson (the website's `CurriculumSidebar`, `variant="card"`): one row that
/// opens every section and lesson, what is done, what is playing and what is still closed, then the certificate.
/// A locked lesson is not a link: a tap says why. An open lesson with files or links carries Resources.
class CourseContent extends StatefulWidget {
  const CourseContent({
    super.key,
    required this.workspace,
    required this.currentLessonId,
    required this.lessonsDone,
    required this.percent,
    required this.onOpenLesson,
    required this.onLocked,
    required this.onResources,
    required this.onCertificate,
  });

  final LessonWorkspace workspace;
  final String currentLessonId;

  /// Lessons finished and the course's percentage as of the last progress answer.
  final int lessonsDone;
  final int percent;
  final void Function(String lessonId) onOpenLesson;
  final void Function(LessonLockReason reason) onLocked;
  final void Function(WorkspaceLesson lesson) onResources;
  final VoidCallback onCertificate;

  @override
  State<CourseContent> createState() => _CourseContentState();
}

class _CourseContentState extends State<CourseContent> {
  bool _open = false;
  final _current = GlobalKey();

  void _toggle() {
    setState(() => _open = !_open);
    if (_open) {
      // Bring the lesson being watched into view in the list.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _current.currentContext;
        if (ctx != null && ctx.mounted) {
          Scrollable.ensureVisible(ctx, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.workspace;
    final sections = w.sections;
    final pct = widget.percent.clamp(0, 100);
    return Column(
      key: const ValueKey('lesson-curriculum'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LessonStyle.rule,
        Semantics(
          button: true,
          expanded: _open,
          label: _open ? LessonWords.hideContent : LessonWords.showContent,
          excludeSemantics: true,
          child: InkWell(
            key: const ValueKey('lesson-curriculum-toggle'),
            onTap: _toggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(LessonWords.courseContent, style: LessonStyle.sectionHeading),
                        Text(LessonWords.lessonsDoneOf(widget.lessonsDone, w.lessonsTotal), style: LessonStyle.small),
                      ],
                    ),
                  ),
                  Text(LessonWords.percent(pct), style: LessonStyle.clock),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.expand_more, color: AppColors.inkSoft),
                  ),
                ],
              ),
            ),
          ),
        ),
        Semantics(
          label: LessonWords.courseProgress,
          value: '$pct%',
          child: LinearProgressIndicator(
            key: const ValueKey('lesson-curriculum-bar'),
            value: pct / 100,
            minHeight: 4,
            backgroundColor: AppColors.surfaceContainer,
            color: pct >= 100 ? LessonStyle.success : AppColors.primary,
          ),
        ),
        if (_open) ...[
          const SizedBox(height: 4),
          for (var i = 0; i < sections.length; i++)
            _SectionBlock(
              key: ValueKey('lesson-section-${sections[i].id}'),
              number: i + 1,
              section: sections[i],
              currentLessonId: widget.currentLessonId,
              currentKey: _current,
              initiallyOpen: sections.length <= 3 || sections[i].lessons.any((l) => l.id == widget.currentLessonId),
              onOpenLesson: widget.onOpenLesson,
              onLocked: widget.onLocked,
              onResources: widget.onResources,
            ),
          if (w.course.certificateEnabled) ...[
            LessonStyle.rule,
            _CertificateLine(workspace: w, done: widget.lessonsDone, onCertificate: widget.onCertificate),
          ],
          LessonStyle.rule,
        ],
      ],
    );
  }
}

class _SectionBlock extends StatefulWidget {
  const _SectionBlock({
    super.key,
    required this.number,
    required this.section,
    required this.currentLessonId,
    required this.currentKey,
    required this.initiallyOpen,
    required this.onOpenLesson,
    required this.onLocked,
    required this.onResources,
  });

  final int number;
  final LessonSection section;
  final String currentLessonId;
  final GlobalKey currentKey;
  final bool initiallyOpen;
  final void Function(String lessonId) onOpenLesson;
  final void Function(LessonLockReason reason) onLocked;
  final void Function(WorkspaceLesson lesson) onResources;

  @override
  State<_SectionBlock> createState() => _SectionBlockState();
}

class _SectionBlockState extends State<_SectionBlock> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final lessons = widget.section.lessons;
    final done = lessons.where((l) => l.done).length;
    final seconds = lessons.fold<int>(0, (n, l) => n + l.durationSec);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        LessonWords.section(widget.number, widget.section.title),
                        style: LessonStyle.rowTitle.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        LessonWords.sectionProgress(done, lessons.length, seconds > 0 ? videoClock(seconds) : null),
                        style: LessonStyle.small,
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.expand_more, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
        ),
        if (_open)
          for (final lesson in lessons)
            _LessonRow(
              key: lesson.id == widget.currentLessonId ? widget.currentKey : ValueKey('lesson-row-${lesson.id}'),
              lesson: lesson,
              current: lesson.id == widget.currentLessonId,
              onOpen: () => widget.onOpenLesson(lesson.id),
              onLocked: widget.onLocked,
              onResources: () => widget.onResources(lesson),
            ),
      ],
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    super.key,
    required this.lesson,
    required this.current,
    required this.onOpen,
    required this.onLocked,
    required this.onResources,
  });

  final WorkspaceLesson lesson;
  final bool current;
  final VoidCallback onOpen;
  final void Function(LessonLockReason reason) onLocked;
  final VoidCallback onResources;

  @override
  Widget build(BuildContext context) {
    final done = lesson.done;
    final locked = lesson.locked;
    final closed = locked != null && !done;
    final article = lesson.kind == LessonKind.article;
    final quiz = lesson.kind == LessonKind.quiz;
    final mark = done
        ? const Icon(Icons.check_circle, size: 22, color: LessonStyle.success, semanticLabel: LessonWords.done)
        : locked != null
        ? const Icon(Icons.lock_outline, size: 20, color: AppColors.outline)
        : current
        ? const Icon(Icons.play_circle_fill, size: 22, color: AppColors.primary)
        : article
        ? const Icon(Icons.article_outlined, size: 21, color: AppColors.inkSoft)
        : quiz
        ? const Icon(Icons.quiz_outlined, size: 21, color: AppColors.inkSoft)
        : const Icon(Icons.play_circle_outline, size: 22, color: AppColors.inkSoft);
    final kind = article ? LessonWords.notes : (quiz ? LessonWords.quiz : LessonWords.video);
    final length = quiz && lesson.questionCount > 0
        ? LessonWords.questions(lesson.questionCount)
        : (!article && !quiz && lesson.durationSec > 0 ? videoClock(lesson.durationSec) : null);
    final ink = closed ? AppColors.outline : (current ? AppColors.primary : AppColors.onSurface);
    final metaInk = closed ? AppColors.outline : (current ? AppColors.primary : AppColors.inkSoft);
    final resources = locked == null && lesson.resources.isNotEmpty;
    return Material(
      color: current ? LessonStyle.currentTint : Colors.transparent,
      child: InkWell(
        onTap: locked != null ? () => onLocked(locked) : (current ? null : onOpen),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 24, child: Center(child: mark)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lesson.title,
                      style: LessonStyle.rowTitle.copyWith(
                        color: ink,
                        fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    Text(
                      length == null ? kind : LessonWords.lessonMeta(kind, length),
                      style: LessonStyle.small.copyWith(color: metaInk),
                    ),
                    if (resources) ...[
                      const SizedBox(height: 6),
                      LessonButton.outlined(
                        key: ValueKey('lesson-row-resources-${lesson.id}'),
                        label: LessonWords.resources,
                        icon: Icons.folder_open_outlined,
                        trailingIcon: Icons.expand_more,
                        onPressed: onResources,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CertificateLine extends StatelessWidget {
  const _CertificateLine({required this.workspace, required this.done, required this.onCertificate});

  final LessonWorkspace workspace;
  final int done;
  final VoidCallback onCertificate;

  @override
  Widget build(BuildContext context) {
    final issued = workspace.certificate != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Expanded(child: Text(LessonWords.certificate, style: LessonStyle.muted)),
          if (issued)
            LessonButton.text(
              key: const ValueKey('lesson-certificate-link'),
              label: LessonWords.viewCertificate,
              icon: Icons.workspace_premium_outlined,
              onPressed: onCertificate,
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline, size: 15, color: AppColors.inkSoft),
                  const SizedBox(width: 4),
                  Text(
                    LessonWords.certificateProgress(done, workspace.lessonsTotal),
                    key: const ValueKey('lesson-certificate-progress'),
                    style: LessonStyle.small,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
