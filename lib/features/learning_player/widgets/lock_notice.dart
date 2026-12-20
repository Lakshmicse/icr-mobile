import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../lesson_models.dart';
import '../lesson_rules.dart';
import '../lesson_words.dart';
import 'lesson_styles.dart';

/// Why a lesson will not open, and the one thing to do about it (`LessonLockNotice`). Drawn from the refusal's
/// reason, never its sentence, in the stage's place: white, centred, no border.
class LockNotice extends StatelessWidget {
  const LockNotice({
    super.key,
    required this.reason,
    required this.courseCode,
    this.previousLessonId,
    this.accessEndsAt,
    required this.onOpenPath,
    required this.onOpenLesson,
  });

  final LessonLockReason reason;
  final String courseCode;

  /// SEQUENTIAL: the lesson to finish first, when it is known.
  final String? previousLessonId;

  /// ACCESS_ENDED: when the place ran out.
  final DateTime? accessEndsAt;

  /// Opens a page of the website (the course page, My Courses, support).
  final void Function(String path) onOpenPath;

  /// Opens another lesson of this course in the player.
  final void Function(String lessonId) onOpenLesson;

  @override
  Widget build(BuildContext context) {
    final action = lockAction(reason, courseCode: courseCode, previousLessonId: previousLessonId);
    return Container(
      key: ValueKey('lesson-locked-${reason.api}'),
      color: Colors.white,
      constraints: const BoxConstraints(minHeight: 260),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.lock_outline, color: AppColors.primary),
            ),
            const SizedBox(height: 14),
            Text(
              LessonWords.lockTitle(reason),
              textAlign: TextAlign.center,
              style: AppText.workSans(18, FontWeight.w700, AppColors.onSurface, lineHeight: 24),
            ),
            const SizedBox(height: 8),
            Text(
              LessonWords.lockBody(reason, accessEndsAt: accessEndsAt),
              textAlign: TextAlign.center,
              style: LessonStyle.muted,
            ),
            const SizedBox(height: 16),
            LessonButton.filled(
              key: const ValueKey('lesson-lock-action'),
              label: action.label,
              onPressed: () {
                final lesson = action.lessonId;
                if (lesson != null) return onOpenLesson(lesson);
                final path = action.path;
                if (path != null) onOpenPath(path);
              },
            ),
          ],
        ),
      ),
    );
  }
}
