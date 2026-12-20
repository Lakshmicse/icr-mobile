import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_text.dart';
import '../lesson_words.dart';
import 'lesson_styles.dart';

/// Over the finished video: the next lesson, starting by itself in five seconds unless the learner says otherwise
/// (the website's `NextLessonCard`). Cancel stops the count and leaves Play Now and Stay on This Lesson; it never
/// counts again.
class NextLessonOverlay extends StatefulWidget {
  const NextLessonOverlay({super.key, required this.title, required this.onGo, required this.onDismiss});

  /// Seconds before the next lesson starts on its own.
  static const countdown = 5;

  final String title;
  final VoidCallback onGo;
  final VoidCallback onDismiss;

  @override
  State<NextLessonOverlay> createState() => _NextLessonOverlayState();
}

class _NextLessonOverlayState extends State<NextLessonOverlay> {
  int? _left = NextLessonOverlay.countdown;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final left = _left;
    if (left == null) return;
    if (left <= 1) {
      _timer?.cancel();
      setState(() => _left = 0);
      widget.onGo();
      return;
    }
    setState(() => _left = left - 1);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _cancel() {
    if (_left == null) return widget.onDismiss();
    _timer?.cancel();
    setState(() => _left = null);
  }

  @override
  Widget build(BuildContext context) {
    final left = _left;
    return Semantics(
      label: LessonWords.upNext,
      container: true,
      child: Container(
        key: const ValueKey('next-lesson-card'),
        color: const Color(0xB8000000),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(LessonWords.upNext, style: AppText.plexSans(12, FontWeight.w700, Colors.white70, spacing: 0.5)),
              const SizedBox(height: 6),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.workSans(16, FontWeight.w700, Colors.white, lineHeight: 22),
              ),
              const SizedBox(height: 4),
              Text(
                left != null && left > 0 ? LessonWords.startsIn(left) : '',
                key: const ValueKey('next-lesson-count'),
                style: AppText.plexSans(13, FontWeight.w400, Colors.white70),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  LessonButton.filled(
                    key: const ValueKey('next-lesson-go'),
                    label: LessonWords.playNow,
                    icon: Icons.skip_next,
                    onPressed: widget.onGo,
                  ),
                  LessonButton.outlined(
                    key: const ValueKey('next-lesson-cancel'),
                    label: left == null ? LessonWords.stayHere : LessonWords.cancel,
                    color: Colors.white,
                    onPressed: _cancel,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
