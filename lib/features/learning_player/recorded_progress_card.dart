import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'lesson_entry.dart';
import 'lesson_models.dart';
import 'lesson_repository.dart';
import 'lesson_rules.dart';
import 'lesson_words.dart';
import 'widgets/lesson_styles.dart';

/// The learner's half of a recorded course's page (the website's `RecordedEnrollPanel` for a confirmed or finished
/// place): My Progress with the lessons done and a bar, then Start Learning, Continue Learning or Watch Again on the
/// lesson to continue, with how long access lasts; or, once access has ended, the sentence that says so. Anyone
/// without a confirmed place gets nothing here (the course page shows the place's other states itself).
class RecordedProgressCard extends StatefulWidget {
  const RecordedProgressCard({super.key, required this.code, this.repository, this.onOpenLesson, this.now});

  final String code;
  final LessonRepository? repository;

  /// Opens the player on a lesson; [openLessonPlayer] when null. The card reads the course again once the returned
  /// future completes (the page that was opened has closed).
  final FutureOr<void> Function(BuildContext context, String lessonId, LessonWorkspace workspace)? onOpenLesson;

  /// The clock; a test hands in its own.
  final DateTime Function()? now;

  @override
  State<RecordedProgressCard> createState() => _RecordedProgressCardState();
}

class _RecordedProgressCardState extends State<RecordedProgressCard> {
  late final LessonRepository _repo = widget.repository ?? lessonRepositoryFor(context);
  late Future<LessonWorkspace?> _workspace = _read();

  /// The course as last read, kept when a later read fails.
  LessonWorkspace? _last;

  Future<LessonWorkspace?> _read() async {
    try {
      return _last = await _repo.workspace(widget.code);
    } on CourseNotEnrolled {
      // No place (403), or a place still pending: nothing to show here.
      return _last = null;
    } catch (_) {
      // A course that would not open: nothing to show the first time, the card as it was after that.
      return _last;
    }
  }

  Future<void> _open(LessonWorkspace w) async {
    final id = resumeLessonId(w);
    if (id == null) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(LessonWords.noLessonsYet)));
      return;
    }
    final open = widget.onOpenLesson;
    if (open != null) {
      await open(context, id, w);
    } else {
      await openLessonPlayer(context, code: widget.code, lessonId: id, repository: _repo, workspace: w);
    }
    // Back from the lessons: what was watched or finished moves the count, the bar and the button on (the website
    // reads the learner's places again when the course page is shown).
    if (!mounted) return;
    final fresh = _read();
    setState(() {
      _workspace = fresh;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LessonWorkspace?>(
      future: _workspace,
      builder: (context, snap) {
        final w = snap.data;
        if (w == null) return const SizedBox.shrink();
        final status = w.enrollment.status;
        if (status != 'CONFIRMED' && status != 'COMPLETED') return const SizedBox.shrink();
        final now = (widget.now ?? DateTime.now)();
        final ends = w.accessEndsAt;
        final ended = w.accessExpired || (ends != null && ends.isBefore(now));
        final total = w.lessonsTotal;
        final done = w.lessonsDone;
        return Padding(
          key: const ValueKey('recorded-progress'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (total > 0) ...[
                Row(
                  children: [
                    Expanded(child: Text(LessonWords.myProgress, style: LessonStyle.rowTitle)),
                    Text(
                      LessonWords.lessonsOf(done, total),
                      key: const ValueKey('recorded-progress-count'),
                      style: LessonStyle.rowTitle,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Semantics(
                  label: LessonWords.myProgress,
                  value: LessonWords.percent(w.percent.clamp(0, 100)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      key: const ValueKey('recorded-progress-bar'),
                      value: w.percent.clamp(0, 100) / 100,
                      minHeight: 6,
                      backgroundColor: AppColors.surfaceContainer,
                      color: w.percent >= 100 ? LessonStyle.success : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (ended)
                Text(
                  ends == null ? LessonWords.accessEndedUndated : LessonWords.accessEndedOn(ends),
                  key: const ValueKey('recorded-access-ended'),
                  style: LessonStyle.muted,
                )
              else ...[
                LessonButton.filled(
                  key: const ValueKey('recorded-continue'),
                  label: continueLabel(status, done, w.percent),
                  icon: Icons.play_arrow_rounded,
                  expand: true,
                  onPressed: () => unawaited(_open(w)),
                ),
                if (ends != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    LessonWords.accessUntil(ends),
                    key: const ValueKey('recorded-access-until'),
                    style: LessonStyle.small,
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
