import 'package:flutter/material.dart';

import '../lesson_models.dart';
import '../lesson_words.dart';
import 'lesson_styles.dart';

/// The course is finished: said once, above the lesson's own words (the website's `course-finished` band). A
/// green-tinted block between hairlines, the award in a green circle, View Certificate when one is issued and
/// Leave a Review.
class FinishedBand extends StatelessWidget {
  const FinishedBand({
    super.key,
    required this.workspace,
    required this.onViewCertificate,
    required this.onLeaveReview,
  });

  final LessonWorkspace workspace;
  final VoidCallback onViewCertificate;
  final VoidCallback onLeaveReview;

  @override
  Widget build(BuildContext context) {
    final certificate = workspace.certificate != null;
    final credits = workspace.course.cpdCredits;
    // A second line only when it says something the heading does not.
    final line = certificate
        ? LessonWords.finishedCertificate
        : (credits > 0 ? LessonWords.finishedCpd(credits) : null);
    return Container(
      key: const ValueKey('course-finished'),
      decoration: const BoxDecoration(
        color: LessonStyle.successTint,
        border: Border(
          top: BorderSide(color: LessonStyle.hairline),
          bottom: BorderSide(color: LessonStyle.hairline),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: LessonStyle.success, shape: BoxShape.circle),
                child: const Icon(Icons.workspace_premium_outlined, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(LessonWords.finishedTitle, style: LessonStyle.sectionHeading),
                    if (line != null) Text(line, style: LessonStyle.muted),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (certificate)
                LessonButton.filled(
                  key: const ValueKey('finished-certificate'),
                  label: LessonWords.viewCertificate,
                  color: LessonStyle.success,
                  onPressed: onViewCertificate,
                ),
              LessonButton.outlined(
                key: const ValueKey('finished-review'),
                label: LessonWords.leaveAReview,
                color: LessonStyle.success,
                onPressed: onLeaveReview,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
