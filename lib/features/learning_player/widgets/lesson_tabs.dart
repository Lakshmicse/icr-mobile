import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../learning/learning_models.dart' show CourseReviews;
import '../../learning/widgets/course_sections.dart' show Testimonials;
import '../lesson_models.dart';
import '../lesson_repository.dart';
import '../lesson_rules.dart';
import '../lesson_words.dart';
import 'lesson_styles.dart';
import 'resource_rows.dart';

/// The tabs under a lesson (`LessonTabs`).
enum LessonTab { overview, transcript, resources, reviews }

/// Builds the course's reviews block in place of the read-only list (P21's, where a finished learner also writes
/// one).
typedef ReviewsBuilder = Widget Function(BuildContext context, String code);

/// Overview · Transcript (only for a lesson with captions) · Resources · Reviews, under a hairline. The tabs are
/// decided once per lesson, so none comes and goes while it is open.
class LessonTabs extends StatelessWidget {
  const LessonTabs({
    super.key,
    required this.tab,
    required this.onTab,
    required this.summary,
    required this.chapters,
    required this.transcript,
    required this.resources,
    required this.actions,
    required this.code,
    required this.repository,
    required this.courseDone,
    required this.onWriteReview,
    this.onSeek,
    this.reviewsBuilder,
  });

  final LessonTab tab;
  final ValueChanged<LessonTab> onTab;
  final String? summary;
  final List<LessonChapter> chapters;

  /// The captions read as lines; empty for a lesson with none (and then no Transcript tab).
  final List<TranscriptCue> transcript;
  final List<LessonResource> resources;
  final ResourceActions actions;
  final String code;
  final LessonRepository repository;

  /// The course is finished: the reviews offer a way to write one.
  final bool courseDone;
  final VoidCallback onWriteReview;

  /// Moves the video; null for notes and quizzes, whose chapter rows do nothing.
  final ValueChanged<int>? onSeek;
  final ReviewsBuilder? reviewsBuilder;

  List<LessonTab> get tabs => [
    LessonTab.overview,
    if (transcript.isNotEmpty) LessonTab.transcript,
    LessonTab.resources,
    LessonTab.reviews,
  ];

  String _label(LessonTab t) => switch (t) {
    LessonTab.overview => LessonWords.overview,
    LessonTab.transcript => LessonWords.transcript,
    LessonTab.resources => resources.isEmpty ? LessonWords.resources : LessonWords.resourcesCount(resources.length),
    LessonTab.reviews => LessonWords.reviews,
  };

  @override
  Widget build(BuildContext context) {
    final shown = tabs.contains(tab) ? tab : LessonTab.overview;
    return Column(
      key: const ValueKey('lesson-tabs'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LessonStyle.rule,
        Semantics(
          label: LessonWords.lessonTabs,
          container: true,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                for (final t in tabs)
                  _TabButton(
                    key: ValueKey('lesson-tab-${t.name}'),
                    label: _label(t),
                    selected: t == shown,
                    onTap: () => onTab(t),
                  ),
              ],
            ),
          ),
        ),
        LessonStyle.rule,
        switch (shown) {
          LessonTab.overview => _Overview(summary: summary, chapters: chapters, onSeek: onSeek),
          LessonTab.transcript => _Transcript(cues: transcript, onSeek: onSeek),
          LessonTab.resources => ResourceList(resources: resources, actions: actions),
          LessonTab.reviews =>
            reviewsBuilder?.call(context, code) ??
                _Reviews(code: code, repository: repository, courseDone: courseDone, onWriteReview: onWriteReview),
        },
      ],
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: selected ? AppColors.primary : Colors.transparent, width: 2)),
        ),
        child: Text(
          label,
          style: AppText.plexSans(
            14,
            selected ? FontWeight.w700 : FontWeight.w600,
            selected ? AppColors.primary : AppColors.inkSoft,
            lineHeight: 20,
          ),
        ),
      ),
    ),
  );
}

class _Overview extends StatelessWidget {
  const _Overview({required this.summary, required this.chapters, required this.onSeek});

  final String? summary;
  final List<LessonChapter> chapters;
  final ValueChanged<int>? onSeek;

  @override
  Widget build(BuildContext context) {
    final text = summary?.trim() ?? '';
    return Column(
      key: const ValueKey('lesson-overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(text, key: const ValueKey('lesson-summary'), style: LessonStyle.body),
          )
        else if (chapters.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Text(LessonWords.noDescription, style: LessonStyle.muted),
          ),
        if (chapters.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text(LessonWords.chapters, style: LessonStyle.sectionHeading),
          ),
          LessonStyle.rule,
          for (final c in chapters) ...[
            _TimedRow(
              key: ValueKey('lesson-chapter-${c.atSec}'),
              atSec: c.atSec,
              text: c.title,
              onTap: onSeek == null ? null : () => onSeek!(c.atSec),
            ),
            LessonStyle.rule,
          ],
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

class _Transcript extends StatelessWidget {
  const _Transcript({required this.cues, required this.onSeek});

  final List<TranscriptCue> cues;
  final ValueChanged<int>? onSeek;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('lesson-transcript'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, c) in cues.indexed)
        _TimedRow(
          key: ValueKey('lesson-cue-$i'),
          atSec: c.atSec,
          text: c.text,
          onTap: onSeek == null ? null : () => onSeek!(c.atSec),
          dense: true,
        ),
      const SizedBox(height: 8),
    ],
  );
}

/// "4:10  Title": a chapter or a transcript line, which moves the video there.
class _TimedRow extends StatelessWidget {
  const _TimedRow({super.key, required this.atSec, required this.text, required this.onTap, this.dense = false});

  final int atSec;
  final String text;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: dense ? 8 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 56,
            child: Text(
              videoClock(atSec),
              style: AppText.plexSans(13, FontWeight.w700, onTap == null ? AppColors.inkMuted : AppColors.primary),
            ),
          ),
          Expanded(child: Text(text, style: LessonStyle.body)),
        ],
      ),
    ),
  );
}

class _Reviews extends StatefulWidget {
  const _Reviews({required this.code, required this.repository, required this.courseDone, required this.onWriteReview});

  final String code;
  final LessonRepository repository;
  final bool courseDone;
  final VoidCallback onWriteReview;

  @override
  State<_Reviews> createState() => _ReviewsState();
}

class _ReviewsState extends State<_Reviews> {
  late Future<CourseReviews> _reviews = widget.repository.reviews(widget.code);
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CourseReviews>(
      future: _reviews,
      builder: (context, snap) {
        final children = <Widget>[];
        if (snap.connectionState != ConnectionState.done) {
          children.add(
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
            ),
          );
        } else if (snap.hasError) {
          children.add(
            LessonMessage(
              key: const ValueKey('lesson-reviews-error'),
              text: LessonWords.couldNotLoadReviews,
              action: LessonWords.tryAgain,
              onAction: () => setState(() => _reviews = widget.repository.reviews(widget.code)),
            ),
          );
        } else {
          final data = snap.data!;
          if (data.items.isEmpty) {
            children.add(
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  LessonWords.noReviewsYet,
                  key: const ValueKey('lesson-reviews-empty'),
                  style: LessonStyle.muted,
                ),
              ),
            );
          } else {
            children.add(
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Testimonials(
                  reviews: data.items,
                  total: data.total,
                  expanded: _expanded,
                  onToggle: () => setState(() => _expanded = !_expanded),
                ),
              ),
            );
          }
        }
        if (widget.courseDone) {
          children.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: LessonButton.text(
                  key: const ValueKey('lesson-write-review'),
                  label: LessonWords.writeAReview,
                  icon: Icons.rate_review_outlined,
                  onPressed: widget.onWriteReview,
                ),
              ),
            ),
          );
        }
        children.add(const SizedBox(height: 16));
        return Column(
          key: const ValueKey('lesson-reviews'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      },
    );
  }
}
