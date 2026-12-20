import 'package:flutter/material.dart';

import '../../../core/api/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../lesson_models.dart';
import '../lesson_rules.dart';
import '../lesson_words.dart';
import 'lesson_styles.dart';

/// A quiz lesson (the website's `QuizPanel`): what the quiz is and how the learner has done, the questions once
/// they press Start (nothing begins by itself), their answers, and how the attempt went. The app never holds the
/// answers: the API marks an attempt and sends the right ones back only for questions answered right, or for all
/// once the quiz is passed. Attempts are unlimited and the best counts.
class QuizPanel extends StatefulWidget {
  const QuizPanel({super.key, required this.quiz, required this.canSubmit, required this.onSubmit});

  final LessonQuiz quiz;

  /// Only a learner's attempt is marked and kept.
  final bool canSubmit;

  /// Sends the answers, in question order; the panel shows the API's answer.
  final Future<QuizResult> Function(Map<String, List<int>> answers) onSubmit;

  @override
  State<QuizPanel> createState() => _QuizPanelState();
}

class _QuizPanelState extends State<QuizPanel> {
  bool _started = false;
  var _picked = <String, List<int>>{};
  QuizResult? _result;
  bool _checking = false;
  String? _error;
  final _top = GlobalKey();

  List<QuizQuestion> get _questions => widget.quiz.questions;

  int get _answered => _questions.where((q) => (_picked[q.id] ?? const []).isNotEmpty).length;

  void _toTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _top.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _toggle(QuizQuestion q, int index) {
    if (_result != null || _checking) return;
    setState(() => _picked = {..._picked, q.id: toggleAnswer(_picked[q.id] ?? const [], index, multiple: q.multiple)});
  }

  Future<void> _send() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final result = await widget.onSubmit({for (final q in _questions) q.id: _picked[q.id] ?? const []});
      if (!mounted) return;
      setState(() => _result = result);
      _toTop();
    } catch (e) {
      if (!mounted) return;
      final message = e is ApiError && e.statusCode != null && e.statusCode != 429 ? e.message : null;
      setState(() => _error = message ?? LessonWords.couldNotSubmit);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _tryAgain() {
    setState(() {
      _picked = keepRightAnswers(_picked, _result?.review ?? const []);
      _result = null;
      _error = null;
    });
    _toTop();
  }

  @override
  Widget build(BuildContext context) {
    final quiz = widget.quiz;
    final total = _questions.length;
    final result = _result;
    final attempts = result?.attempts ?? quiz.standing?.attempts ?? 0;
    final best = result?.bestPercent ?? quiz.standing?.bestPercent ?? 0;
    final passedBefore = quiz.standing?.passed ?? false;
    final reviews = {for (final r in result?.review ?? const <QuizReview>[]) r.questionId: r};
    return Padding(
      key: const ValueKey('lesson-quiz'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        key: _top,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(LessonWords.quizIntro(total, quiz.passPercent), style: LessonStyle.muted),
          if (attempts > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                LessonWords.quizStanding(best, attempts),
                key: const ValueKey('quiz-standing'),
                style: LessonStyle.small,
              ),
            ),
          const SizedBox(height: 14),
          if (!_started) ...[
            if (passedBefore) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_circle, size: 18, color: LessonStyle.success),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(LessonWords.passedBefore, style: LessonStyle.body.copyWith(color: LessonStyle.success)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: LessonButton.filled(
                key: const ValueKey('quiz-start'),
                label: attempts > 0 ? LessonWords.takeQuizAgain : LessonWords.startQuiz,
                onPressed: () => setState(() => _started = true),
              ),
            ),
          ] else ...[
            if (result != null) _ResultBand(result: result, onTryAgain: _tryAgain),
            for (var i = 0; i < total; i++) ...[
              if (i > 0 || result != null) const SizedBox(height: 4),
              _Question(
                question: _questions[i],
                number: i + 1,
                total: total,
                picked: _picked[_questions[i].id] ?? const [],
                review: reviews[_questions[i].id],
                locked: result != null || _checking,
                onToggle: (index) => _toggle(_questions[i], index),
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  key: const ValueKey('quiz-error'),
                  style: LessonStyle.body.copyWith(color: LessonStyle.warning),
                ),
              ),
            if (result == null) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  LessonButton.filled(
                    key: const ValueKey('quiz-submit'),
                    label: _checking ? LessonWords.checking : LessonWords.submitAnswers,
                    onPressed: !widget.canSubmit || _answered < total || _checking ? null : _send,
                  ),
                  Text(
                    widget.canSubmit ? LessonWords.answered(_answered, total) : LessonWords.previewOnly,
                    style: LessonStyle.small,
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// How the attempt went, at the top of the quiz: green when passed, amber when not, with Try Again.
class _ResultBand extends StatelessWidget {
  const _ResultBand({required this.result, required this.onTryAgain});

  final QuizResult result;
  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) {
    final passed = result.passed;
    final ink = passed ? LessonStyle.success : LessonStyle.warning;
    return Container(
      key: ValueKey(passed ? 'quiz-passed' : 'quiz-not-passed'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: passed ? LessonStyle.successTint : LessonStyle.warningTint,
        border: const Border(
          top: BorderSide(color: LessonStyle.hairline),
          bottom: BorderSide(color: LessonStyle.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(passed ? Icons.check_circle : Icons.info_outline, size: 18, color: ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  passed
                      ? LessonWords.quizPassed(result.scorePercent, result.correctCount, result.total)
                      : LessonWords.quizNotPassed(
                          result.scorePercent,
                          result.correctCount,
                          result.total,
                          result.passPercent,
                        ),
                  style: LessonStyle.body.copyWith(color: AppColors.onSurface),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: LessonButton.text(
              key: const ValueKey('quiz-try-again'),
              label: LessonWords.tryAgain,
              icon: Icons.replay,
              color: ink,
              onPressed: onTryAgain,
            ),
          ),
        ],
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.question,
    required this.number,
    required this.total,
    required this.picked,
    required this.review,
    required this.locked,
    required this.onToggle,
  });

  final QuizQuestion question;
  final int number;
  final int total;
  final List<int> picked;
  final QuizReview? review;
  final bool locked;
  final void Function(int index) onToggle;

  @override
  Widget build(BuildContext context) {
    final q = question;
    final right = review?.correctIndexes?.toSet();
    return Padding(
      key: ValueKey('quiz-question-${q.id}'),
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(LessonWords.questionOf(number, total), style: LessonStyle.where),
              if (review != null)
                LessonChip(
                  key: ValueKey(review!.correct ? 'quiz-correct-${q.id}' : 'quiz-wrong-${q.id}'),
                  label: review!.correct ? LessonWords.correct : LessonWords.notQuite,
                  color: review!.correct ? LessonStyle.success : LessonStyle.warning,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(q.prompt, style: AppText.workSans(16, FontWeight.w700, AppColors.onSurface, lineHeight: 22)),
          Text(q.multiple ? LessonWords.chooseAll : LessonWords.chooseOne, style: LessonStyle.small),
          const SizedBox(height: 8),
          LessonStyle.rule,
          for (var i = 0; i < q.options.length; i++) ...[
            _Option(
              key: ValueKey('quiz-option-${q.id}-$i'),
              text: q.options[i],
              multiple: q.multiple,
              chosen: picked.contains(i),
              isRight: right?.contains(i) ?? false,
              isWrongPick: right != null && picked.contains(i) && !right.contains(i),
              locked: locked,
              onTap: () => onToggle(i),
            ),
            LessonStyle.rule,
          ],
          if (review?.explanation != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${LessonWords.explanation} ',
                      style: LessonStyle.muted.copyWith(fontWeight: FontWeight.w700, color: AppColors.onSurface),
                    ),
                    TextSpan(text: review!.explanation),
                  ],
                ),
                key: ValueKey('quiz-explanation-${q.id}'),
                style: LessonStyle.muted,
              ),
            ),
        ],
      ),
    );
  }
}

/// One answer as a full-width row between hairlines: tinted blue when chosen, green when right, red when a wrong
/// pick.
class _Option extends StatelessWidget {
  const _Option({
    super.key,
    required this.text,
    required this.multiple,
    required this.chosen,
    required this.isRight,
    required this.isWrongPick,
    required this.locked,
    required this.onTap,
  });

  final String text;
  final bool multiple;
  final bool chosen;
  final bool isRight;
  final bool isWrongPick;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = isRight
        ? LessonStyle.successTint
        : isWrongPick
        ? LessonStyle.errorTint
        : chosen
        ? LessonStyle.currentTint
        : Colors.transparent;
    final control = multiple
        ? Checkbox(value: chosen, onChanged: locked ? null : (_) => onTap())
        : RadioGroup<bool>(
            groupValue: chosen ? true : null,
            onChanged: (_) {
              if (!locked) onTap();
            },
            child: Radio<bool>(value: true, enabled: !locked),
          );
    return Material(
      color: tint,
      child: InkWell(
        onTap: locked ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 2, 8, 2),
          child: Row(
            children: [
              control,
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(text, style: LessonStyle.body.copyWith(color: isWrongPick ? AppColors.error : null)),
                ),
              ),
              if (isRight)
                const Icon(
                  Icons.check_circle,
                  size: 20,
                  color: LessonStyle.success,
                  semanticLabel: LessonWords.rightAnswer,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
