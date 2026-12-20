import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/util/links.dart' show openUrl;
import '../library/pdf_engine.dart';
import '../site/html_view.dart';
import 'lesson_models.dart';
import 'lesson_player_screen.dart' show LessonOpener;
import 'lesson_repository.dart';
import 'lesson_words.dart';
import 'widgets/lesson_pdf_reader.dart';
import 'widgets/lesson_styles.dart';
import 'widgets/lesson_video.dart';

/// A free preview lesson, opened from a course's outline (the website's `PreviewDialog`): a full-screen white
/// sheet with the lesson's video, which starts at once, or its notes. The pass is asked for only once the sheet
/// opens. Nothing is recorded: a preview has no progress and no viewer's name over it. With [onEnrol] and
/// [enrolLabel] the course page's own button sits under it.
Future<void> showLessonPreview(
  BuildContext context, {
  required String code,
  required String lessonId,
  required String title,
  String? enrolLabel,
  VoidCallback? onEnrol,
  LessonRepository? repository,
  PdfEngine Function() pdf = PlatformPdfEngine.new,
  LessonOpener open = openUrl,
}) {
  final repo = repository ?? lessonRepositoryFor(context);
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => LessonPreviewPage(
        code: code,
        lessonId: lessonId,
        title: title,
        enrolLabel: enrolLabel,
        onEnrol: onEnrol,
        repository: repo,
        pdf: pdf,
        open: open,
      ),
    ),
  );
}

enum _Preview { loading, ready, rateLimited, failed }

class LessonPreviewPage extends StatefulWidget {
  const LessonPreviewPage({
    super.key,
    required this.code,
    required this.lessonId,
    required this.title,
    required this.repository,
    this.enrolLabel,
    this.onEnrol,
    this.pdf = PlatformPdfEngine.new,
    this.open = openUrl,
  });

  final String code;
  final String lessonId;
  final String title;
  final String? enrolLabel;
  final VoidCallback? onEnrol;
  final LessonRepository repository;
  final PdfEngine Function() pdf;
  final LessonOpener open;

  @override
  State<LessonPreviewPage> createState() => _LessonPreviewPageState();
}

class _LessonPreviewPageState extends State<LessonPreviewPage> {
  late final PdfEngine _pdf = widget.pdf();
  _Preview _state = _Preview.loading;
  LessonPlayback? _playback;
  Uint8List? _bytes;
  bool _docFailed = false;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<LessonPlayback?> _renew() async {
    try {
      return await widget.repository.preview(widget.code, widget.lessonId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    final gen = ++_gen;
    void reset() {
      _state = _Preview.loading;
      _bytes = null;
      _docFailed = false;
    }

    // The first load runs from initState, before the first frame.
    gen == 1 ? reset() : setState(reset);
    try {
      final p = await widget.repository.preview(widget.code, widget.lessonId);
      if (!mounted || gen != _gen) return;
      // A quiz is never a free preview.
      if (p.kind == LessonKind.quiz) throw StateError('quiz');
      setState(() {
        _playback = p;
        _state = _Preview.ready;
      });
      if (p.kind == LessonKind.article && p.document != null) await _loadDocument(gen);
    } on PreviewRateLimited {
      if (mounted && gen == _gen) setState(() => _state = _Preview.rateLimited);
    } catch (_) {
      if (mounted && gen == _gen) setState(() => _state = _Preview.failed);
    }
  }

  /// The notes' PDF; a stale address asks for the preview again and tries once more.
  Future<void> _loadDocument(int gen) async {
    final doc = _playback?.document;
    if (doc == null) return;
    Uint8List? bytes;
    try {
      bytes = await widget.repository.documentBytes(doc);
    } catch (_) {
      final again = (await _renew())?.document;
      if (again != null) {
        try {
          bytes = await widget.repository.documentBytes(again);
        } catch (_) {
          bytes = null;
        }
      }
    }
    if (!mounted || gen != _gen) return;
    setState(() {
      _bytes = bytes;
      _docFailed = bytes == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final enrol = widget.onEnrol != null && (widget.enrolLabel ?? '').isNotEmpty;
    return Scaffold(
      key: const ValueKey('lesson-preview'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          LessonWords.freePreview,
                          key: const ValueKey('preview-caption'),
                          style: AppText.plexSans(12, FontWeight.w700, AppColors.inkSoft, lineHeight: 16),
                        ),
                        const SizedBox(height: 2),
                        Text(widget.title, key: const ValueKey('preview-title'), style: LessonStyle.sectionHeading),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('preview-close'),
                    tooltip: LessonWords.close,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close, color: AppColors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            LessonStyle.rule,
            Expanded(child: ListView(children: [_body()])),
            if (enrol) ...[
              LessonStyle.rule,
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      LessonWords.likeWhatYouSee,
                      key: const ValueKey('preview-enrol-line'),
                      style: LessonStyle.muted,
                    ),
                    const SizedBox(height: 10),
                    LessonButton.filled(
                      key: const ValueKey('preview-enrol'),
                      label: widget.enrolLabel!,
                      expand: true,
                      onPressed: () {
                        Navigator.of(context).maybePop();
                        widget.onEnrol!();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _body() {
    switch (_state) {
      case _Preview.loading:
        return const AspectRatio(aspectRatio: 16 / 9, child: SkeletonBlock(radius: 0));
      case _Preview.rateLimited:
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            LessonWords.tooManyPreviews,
            key: const ValueKey('preview-rate-limited'),
            style: LessonStyle.body,
          ),
        );
      case _Preview.failed:
        return LessonMessage(
          key: const ValueKey('preview-failed'),
          text: LessonWords.previewUnavailable,
          action: LessonWords.tryAgain,
          onAction: () => unawaited(_load()),
        );
      case _Preview.ready:
        break;
    }
    final p = _playback!;
    if (p.kind == LessonKind.article) {
      if (p.document != null) {
        return LessonPdfReader(
          bytes: _bytes,
          engine: _pdf,
          failed: _docFailed,
          height: MediaQuery.sizeOf(context).height * 0.6,
          onRetry: () => unawaited(_load()),
        );
      }
      return Padding(
        padding: const EdgeInsets.all(16),
        child: HtmlView(
          html: p.bodyHtml ?? '',
          onLink: (href) =>
              unawaited(widget.open(context, href.startsWith('/') ? AppConfig.sitePage(href) : Uri.parse(href))),
        ),
      );
    }
    // Keyed by lesson so one preview's position never leaks into the next.
    return LessonVideo(key: ValueKey('preview-video-${p.lessonId}'), playback: p, autoPlay: true, renew: _renew);
  }
}
