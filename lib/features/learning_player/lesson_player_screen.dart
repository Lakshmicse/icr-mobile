import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/util/links.dart' show openUrl;
import '../../core/widgets/title_bar.dart';
import '../library/library_device.dart';
import '../library/pdf_engine.dart';
import '../notifications/notifications_bell.dart' show bellUnread;
import '../notifications/notifications_screen.dart' show openNotifications;
import '../site/html_view.dart';
import 'lesson_models.dart';
import 'lesson_player_controller.dart';
import 'lesson_repository.dart';
import 'lesson_rules.dart';
import 'lesson_words.dart';
import 'widgets/course_content.dart';
import 'widgets/finished_band.dart';
import 'widgets/lesson_pdf_reader.dart';
import 'widgets/lesson_styles.dart';
import 'widgets/lesson_tabs.dart';
import 'widgets/lesson_video.dart';
import 'widgets/lock_notice.dart';
import 'widgets/next_lesson_overlay.dart';
import 'widgets/quiz_panel.dart';
import 'widgets/resource_rows.dart';

export 'widgets/lesson_tabs.dart' show ReviewsBuilder;

/// Opens an address: the app's own screen for a page of the website, else the web view or the browser.
typedef LessonOpener = Future<void> Function(BuildContext context, Uri uri);

/// One lesson of a recorded course (`/learning/courses/<code>/learn/<lessonId>`, the website's `LessonPlayerPage`
/// in its phone order): the course's title in the bar, the stage (the video, the notes, the quiz, or why the lesson
/// will not open), Course Content, the finished band, where the lesson sits, its title and chips, Previous and Next
/// Lesson, and the tabs. Moving to another lesson happens in place, so Back leaves the course as it came.
class LessonPlayerScreen extends StatefulWidget {
  const LessonPlayerScreen({
    super.key,
    required this.code,
    required this.lessonId,
    required this.onBack,
    this.repository,
    this.device = const SystemLibraryDevice(),
    this.pdf = PlatformPdfEngine.new,
    this.reviewsBuilder,
    this.workspace,
    this.open = openUrl,
  });

  /// The course's code (or id) as the address names it.
  final String code;
  final String lessonId;
  final VoidCallback onBack;
  final LessonRepository? repository;
  final LibraryDevice device;
  final PdfEngine Function() pdf;

  /// The course's reviews block with the way to write one (P21's); the read-only list when null.
  final ReviewsBuilder? reviewsBuilder;

  /// The course, when the opener has just read it.
  final LessonWorkspace? workspace;
  final LessonOpener open;

  @override
  State<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends State<LessonPlayerScreen> {
  late final LessonRepository _repo;
  late final LessonPlayerController _c;
  late final PdfEngine _pdf = widget.pdf();
  final _handle = LessonVideoHandle();
  final _scroll = ScrollController();
  final _tabsKey = GlobalKey();
  late String _shown;
  LessonTab _tab = LessonTab.overview;
  bool _showNext = false;
  LessonPlayback? _cuesOf;
  List<TranscriptCue> _cues = const [];

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? lessonRepositoryFor(context);
    _shown = widget.lessonId;
    _c = LessonPlayerController(
      repository: _repo,
      code: widget.code,
      lessonId: widget.lessonId,
      workspace: widget.workspace,
    )..addListener(_changed);
    unawaited(_c.start());
  }

  @override
  void dispose() {
    _c
      ..removeListener(_changed)
      ..dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {
      if (_c.lessonId != _shown) {
        _shown = _c.lessonId;
        _tab = LessonTab.overview;
        _showNext = false;
      }
    });
  }

  /// The course's own code for links, once it is read.
  String get _code {
    final own = _c.workspace?.course.code ?? '';
    return own.isNotEmpty ? own : widget.code;
  }

  void _openLesson(String id) {
    _c.open(id);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _openPath(String path) => unawaited(widget.open(context, AppConfig.sitePage(path)));

  void _say(String text) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _seek(int sec) {
    setState(() => _showNext = false);
    _handle.seekTo(sec);
  }

  void _leaveReview() {
    setState(() => _tab = LessonTab.reviews);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _tabsKey.currentContext;
      if (ctx != null && ctx.mounted) {
        unawaited(Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 250)));
      }
    });
  }

  Future<void> _download() async {
    final saved = await _c.download(widget.device);
    if (saved && mounted) _say(LessonWords.saved(_c.documentName));
  }

  ResourceActions _actions() => ResourceActions(
    repository: _repo,
    device: widget.device,
    pdf: _pdf,
    open: widget.open,
    watermark: _c.playback?.watermark,
  );

  List<TranscriptCue> _transcript(LessonPlayback? p) {
    if (p == null) return const [];
    if (!identical(p, _cuesOf)) {
      _cuesOf = p;
      // The app reads English (Accept-Language: en).
      final caption = transcriptCaption(p.captions, 'en');
      _cues = caption == null ? const [] : parseVttCues(caption.vtt);
    }
    return _cues;
  }

  @override
  Widget build(BuildContext context) {
    final title = _c.workspace?.course.title ?? '';
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            TitleBar(
              onBack: widget.onBack,
              middle: title.isEmpty ? const SizedBox.shrink() : _CourseTitle(title: title, onTap: _courseTitleTap),
              unread: bellUnread(context),
              onBell: () => openNotifications(context),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  void _courseTitleTap() => _openPath(coursePagePath(_code));

  Widget _body() {
    switch (_c.course) {
      case CourseLoad.loading:
        return const _Skeleton();
      case CourseLoad.notEnrolled:
        return ListView(
          children: [
            LockNotice(
              reason: LessonLockReason.notEnrolled,
              courseCode: widget.code,
              onOpenPath: _openPath,
              onOpenLesson: _openLesson,
            ),
          ],
        );
      case CourseLoad.failed:
        return ListView(
          children: [
            LessonMessage(
              key: const ValueKey('lesson-course-failed'),
              text: LessonWords.couldNotOpenCourse,
              action: LessonWords.myCourses,
              onAction: () => _openPath(myCoursesPath),
            ),
          ],
        );
      case CourseLoad.ready:
        break;
    }
    final w = _c.workspace!;
    final lesson = _c.lesson;
    if (lesson == null) {
      final resume = resumeLessonId(w);
      final usable = resume != null && resume != _c.lessonId && w.flatLessons.any((l) => l.id == resume);
      return ListView(
        children: [
          LessonMessage(
            key: const ValueKey('lesson-missing'),
            text: LessonWords.lessonNotInCourse,
            action: usable ? LessonWords.goToMyLesson : LessonWords.myCourses,
            onAction: usable ? () => _openLesson(resume) : () => _openPath(myCoursesPath),
          ),
        ],
      );
    }
    final p = _c.playback;
    final next = _c.next;
    final previous = _c.previous;
    final nextLock = _c.nextLock;
    // One column, all built: "Leave a Review" scrolls to the tabs, which a lazy list may not have made yet.
    return SingleChildScrollView(
      key: const ValueKey('lesson-page'),
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeyedSubtree(key: ValueKey('lesson-stage-${lesson.id}'), child: _stage(lesson, p, next, nextLock)),
          CourseContent(
            // A fresh list for each lesson, as the website draws its lesson view afresh: the section holding the
            // new lesson opens, and opening the list brings its row into view.
            key: ValueKey('content-${lesson.id}'),
            workspace: w,
            currentLessonId: lesson.id,
            lessonsDone: _c.lessonsDone,
            percent: _c.percent,
            onOpenLesson: _openLesson,
            onLocked: (reason) => _say(LessonWords.lockLine(reason)),
            onResources: (l) => showResourcesSheet(context, lesson: l, actions: _actions()),
            onCertificate: () => _openPath(courseCertificatePath(_code)),
          ),
          if (_c.courseDone)
            FinishedBand(
              workspace: w,
              onViewCertificate: () => _openPath(courseCertificatePath(_code)),
              onLeaveReview: _leaveReview,
            ),
          _Heading(controller: _c, lesson: lesson, playback: p),
          if (previous != null || next != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: previous == null
                            ? const SizedBox.shrink()
                            : LessonButton.outlined(
                                key: const ValueKey('lesson-previous'),
                                label: LessonWords.previous,
                                icon: Icons.chevron_left,
                                expand: true,
                                onPressed: () => _openLesson(previous.id),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: next == null
                            ? const SizedBox.shrink()
                            : LessonButton.filled(
                                key: const ValueKey('lesson-next'),
                                label: LessonWords.nextLesson,
                                trailingIcon: Icons.chevron_right,
                                expand: true,
                                onPressed: nextLock == null ? () => _openLesson(next.id) : null,
                              ),
                      ),
                    ],
                  ),
                  if (next != null && nextLock != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        LessonWords.lockLine(nextLock),
                        key: const ValueKey('lesson-next-lock'),
                        textAlign: TextAlign.end,
                        style: LessonStyle.small,
                      ),
                    ),
                ],
              ),
            ),
          LessonTabs(
            key: _tabsKey,
            tab: _tab,
            onTab: (t) => setState(() => _tab = t),
            summary: p?.summary ?? lesson.summary,
            chapters: p?.chapters ?? const [],
            transcript: _transcript(p),
            resources: lesson.resources,
            actions: _actions(),
            code: _code,
            repository: _repo,
            courseDone: _c.courseDone,
            onWriteReview: () => _openPath(coursePagePath(_code)),
            onSeek: p?.kind == LessonKind.video ? _seek : null,
            reviewsBuilder: widget.reviewsBuilder,
          ),
        ],
      ),
    );
  }

  Widget _stage(WorkspaceLesson lesson, LessonPlayback? p, WorkspaceLesson? next, LessonLockReason? nextLock) {
    if (_c.playbackLoading) {
      return const AspectRatio(
        key: ValueKey('lesson-stage-loading'),
        aspectRatio: 16 / 9,
        child: SkeletonBlock(radius: 0),
      );
    }
    final lock = _c.lock;
    if (lock != null) {
      return LockNotice(
        reason: lock.reason,
        courseCode: lock.courseCode ?? _code,
        previousLessonId: lock.previousLessonId ?? _c.previous?.id,
        accessEndsAt: _c.workspace?.accessEndsAt,
        onOpenPath: _openPath,
        onOpenLesson: _openLesson,
      );
    }
    if (p == null || (p.kind == LessonKind.quiz && p.quiz == null)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LessonMessage(
            key: const ValueKey('lesson-stage-error'),
            text: _c.playbackError ?? LessonWords.couldNotOpenLesson,
            action: LessonWords.tryAgain,
            onAction: () => unawaited(_c.retry()),
          ),
          LessonStyle.rule,
        ],
      );
    }
    switch (p.kind) {
      case LessonKind.quiz:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            QuizPanel(
              key: ValueKey('quiz-${p.lessonId}'),
              quiz: p.quiz!,
              // Staff looking at a course as a learner would leave no attempt behind.
              canSubmit: p.isLearner,
              onSubmit: _c.submitQuiz,
            ),
            LessonStyle.rule,
          ],
        );
      case LessonKind.article:
        return _article(p);
      case LessonKind.video:
        return Stack(
          children: [
            LessonVideo(
              key: ValueKey('video-${p.lessonId}'),
              playback: p,
              handle: _handle,
              // Staff looking at a course as a learner would leave no progress behind.
              onBeat: p.isLearner ? (beat) => _c.report(lesson.id, beat) : null,
              onEnded: () {
                if (mounted) setState(() => _showNext = true);
              },
              onFlush: _c.flushBeats,
              renew: _c.renew,
            ),
            if (_showNext && next != null && nextLock == null)
              Positioned.fill(
                child: NextLessonOverlay(
                  key: ValueKey('next-${next.id}'),
                  title: next.title,
                  onGo: () => _openLesson(next.id),
                  onDismiss: () => setState(() => _showNext = false),
                ),
              ),
          ],
        );
    }
  }

  Widget _article(LessonPlayback p) {
    final document = p.document;
    final done = _c.lessonDone;
    return Column(
      key: const ValueKey('lesson-article'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (document != null)
          LessonPdfReader(
            bytes: _c.documentBytes,
            engine: _pdf,
            failed: _c.documentFailed,
            watermark: p.watermark,
            onRetry: () => unawaited(_c.reloadDocument()),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: HtmlView(
              key: const ValueKey('lesson-article-html'),
              html: p.bodyHtml ?? '',
              onLink: (href) =>
                  unawaited(widget.open(context, href.startsWith('/') ? AppConfig.sitePage(href) : Uri.parse(href))),
            ),
          ),
        LessonStyle.rule,
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (done)
                Row(
                  key: const ValueKey('lesson-done'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle, size: 20, color: LessonStyle.success),
                    const SizedBox(width: 6),
                    Text(LessonWords.lessonDone, style: AppText.plexSans(14, FontWeight.w700, LessonStyle.success)),
                  ],
                )
              else if (p.isLearner)
                LessonButton.filled(
                  key: const ValueKey('lesson-mark-done'),
                  label: _c.marking ? LessonWords.saving : LessonWords.markAsDone,
                  onPressed: _c.marking ? null : () => unawaited(_c.markDone()),
                ),
              if (document != null)
                LessonButton.outlined(
                  key: const ValueKey('lesson-article-download'),
                  label: _c.downloading ? LessonWords.downloading : LessonWords.downloadPdf,
                  icon: Icons.file_download_outlined,
                  onPressed: _c.downloading ? null : () => unawaited(_download()),
                ),
            ],
          ),
        ),
        if (_c.downloadFailed)
          _ErrorLine(
            key: const ValueKey('lesson-download-error'),
            text: LessonWords.couldNotDownloadPdf,
            onClose: _c.dismissDownloadError,
            closeKey: const ValueKey('lesson-download-error-close'),
          ),
        if (_c.markError case final error?) _ErrorLine(key: const ValueKey('lesson-mark-error'), text: error),
        LessonStyle.rule,
      ],
    );
  }
}

/// The course's title in the bar: one line, a tap opens the course's page.
class _CourseTitle extends StatelessWidget {
  const _CourseTitle({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    label: title,
    excludeSemantics: true,
    child: GestureDetector(
      key: const ValueKey('lesson-course-title'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.barTitle),
      ),
    ),
  );
}

/// Where the lesson sits, its title and its chips.
class _Heading extends StatelessWidget {
  const _Heading({required this.controller, required this.lesson, required this.playback});

  final LessonPlayerController controller;
  final WorkspaceLesson lesson;
  final LessonPlayback? playback;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final w = c.workspace!;
    final p = playback;
    final sections = w.sections;
    final si = sections.indexWhere((m) => m.id == lesson.moduleId);
    final number = c.index + 1;
    final total = c.lessons.length;
    final where = si >= 0
        ? LessonWords.whereInCourse(si + 1, sections[si].title, number, total)
        : LessonWords.lessonOf(number, total);
    final kind = p?.kind ?? lesson.kind;
    final questions = p?.quiz?.questions.length ?? lesson.questionCount;
    final length = p?.durationSec ?? lesson.durationSec;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(where, key: const ValueKey('lesson-where'), style: LessonStyle.where),
          const SizedBox(height: 4),
          Text(p?.title ?? lesson.title, key: const ValueKey('lesson-title'), style: LessonStyle.heading),
          const SizedBox(height: 10),
          Wrap(
            key: const ValueKey('lesson-chips'),
            spacing: 8,
            runSpacing: 8,
            children: [
              if (kind == LessonKind.article)
                const LessonChip(label: LessonWords.notes, icon: Icons.description_outlined)
              else if (kind == LessonKind.quiz)
                LessonChip(
                  label: questions > 0
                      ? '${LessonWords.quiz} · ${LessonWords.questionsTitle(questions)}'
                      : LessonWords.quiz,
                  icon: Icons.quiz_outlined,
                )
              else if (length > 0)
                LessonChip(label: videoClock(length), icon: Icons.schedule),
              if (lesson.isPreview) const LessonChip(label: LessonWords.freePreview, icon: Icons.visibility_outlined),
              if (c.lessonDone)
                const LessonChip(label: LessonWords.completed, icon: Icons.check, color: LessonStyle.success),
            ],
          ),
        ],
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({super.key, required this.text, this.onClose, this.closeKey});

  final String text;

  /// Takes the line away (the website's Alert has a close); none when null.
  final VoidCallback? onClose;
  final Key? closeKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 0, onClose == null ? 16 : 4, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.error_outline, size: 18, color: AppColors.error),
        ),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: AppText.plexSans(13, FontWeight.w500, AppColors.error, lineHeight: 18))),
        if (onClose != null)
          IconButton(
            key: closeKey,
            tooltip: LessonWords.close,
            onPressed: onClose,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 32),
            icon: const Icon(Icons.close, size: 18, color: AppColors.onSurfaceVariant),
          ),
      ],
    ),
  );
}

/// The page while the course is read: the picture's place and four grey rows, no spinner.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => ListView(
    key: const ValueKey('lesson-skeleton'),
    physics: const NeverScrollableScrollPhysics(),
    children: [
      const AspectRatio(aspectRatio: 16 / 9, child: SkeletonBlock(radius: 0)),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final f in const [0.5, 0.85, 0.7, 0.4]) ...[
              FractionallySizedBox(widthFactor: f, child: const SkeletonBlock(height: 14)),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    ],
  );
}
