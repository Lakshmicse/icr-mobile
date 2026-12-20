import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../library/pdf_engine.dart';
import '../lesson_words.dart';
import 'lesson_styles.dart';

/// A PDF read in the player (the website's `PdfViewer`): its pages one under another, each a white sheet of the
/// page's own shape while it is drawn, the reader's name three times across every page, pinch to zoom, and a
/// "Page n of N" pill. Used by a notes lesson, a viewed resource and a free preview.
///
/// [bytes] null while they are fetched ("Loading document"); [failed] when they could not be, or the phone could
/// not open them ("This document could not be opened." with Try Again).
class LessonPdfReader extends StatefulWidget {
  const LessonPdfReader({
    super.key,
    required this.bytes,
    required this.engine,
    this.failed = false,
    this.watermark,
    this.height,
    this.onRetry,
  });

  final Uint8List? bytes;
  final PdfEngine engine;
  final bool failed;

  /// Who is reading, over every page; none on a preview.
  final String? watermark;

  /// The reader's height; about 68% of the screen when not given, so what is under it stays in sight.
  final double? height;
  final VoidCallback? onRetry;

  @override
  State<LessonPdfReader> createState() => _LessonPdfReaderState();
}

class _LessonPdfReaderState extends State<LessonPdfReader> {
  static const _gap = 12.0;
  static const _margin = 12.0;

  PdfDocumentHandle? _doc;
  Uint8List? _opened;
  bool _problem = false;
  bool _gone = false;
  int _page = 1;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_track);
    _openIfNew();
  }

  @override
  void didUpdateWidget(LessonPdfReader old) {
    super.didUpdateWidget(old);
    if (!identical(old.bytes, widget.bytes)) _openIfNew();
  }

  void _openIfNew() {
    final bytes = widget.bytes;
    if (bytes == null || identical(bytes, _opened)) return;
    _opened = bytes;
    final was = _doc;
    _doc = null;
    _problem = false;
    if (was != null) unawaited(was.close());
    unawaited(_open(bytes));
  }

  Future<void> _open(Uint8List bytes) async {
    try {
      final doc = await widget.engine.open(bytes);
      if (_gone || !identical(bytes, _opened)) {
        unawaited(doc.close());
        return;
      }
      setState(() => _doc = doc);
    } catch (_) {
      if (!_gone && identical(bytes, _opened)) setState(() => _problem = true);
    }
  }

  @override
  void dispose() {
    _gone = true;
    _scroll.dispose();
    final doc = _doc;
    if (doc != null) unawaited(doc.close());
    super.dispose();
  }

  double _width = 0;

  double _pageHeight(PdfDocumentHandle doc, int i, double width) {
    final s = doc.pageSizes[i];
    return width * s.height / s.width;
  }

  void _track() {
    final doc = _doc;
    if (doc == null || !_scroll.hasClients || _width <= 0) return;
    final width = _width - _margin * 2;
    final probe = _scroll.offset + _scroll.position.viewportDimension / 3;
    var top = _margin;
    var page = doc.pageCount;
    for (var i = 0; i < doc.pageCount; i++) {
      top += _pageHeight(doc, i, width) + _gap;
      if (probe < top) {
        page = i + 1;
        break;
      }
    }
    if (page != _page) setState(() => _page = page);
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.height ?? MediaQuery.sizeOf(context).height * 0.68;
    return SizedBox(
      key: const ValueKey('lesson-pdf-reader'),
      height: height,
      child: ColoredBox(color: AppColors.surfaceContainer, child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    if (widget.failed || _problem) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.description_outlined, size: 32, color: AppColors.outline),
              const SizedBox(height: 10),
              Text(LessonWords.documentError, style: LessonStyle.body, textAlign: TextAlign.center),
              if (widget.onRetry != null) ...[
                const SizedBox(height: 12),
                LessonButton.outlined(label: LessonWords.tryAgain, onPressed: widget.onRetry),
              ],
            ],
          ),
        ),
      );
    }
    final doc = _doc;
    if (doc == null) {
      return Center(
        child: Semantics(
          label: LessonWords.loadingDocument,
          child: const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5)),
        ),
      );
    }
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        _width = box.maxWidth;
        final width = math.max(80.0, box.maxWidth - _margin * 2);
        final pixels = (width * dpr).round().clamp(200, 2600);
        return Stack(
          children: [
            InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(_margin),
                addAutomaticKeepAlives: false,
                itemCount: doc.pageCount,
                itemBuilder: (_, i) => Padding(
                  padding: EdgeInsets.only(bottom: i == doc.pageCount - 1 ? 0 : _gap),
                  child: _Page(
                    key: ValueKey('lesson-pdf-page-$i-$pixels'),
                    doc: doc,
                    index: i,
                    width: width,
                    height: _pageHeight(doc, i, width),
                    pixels: pixels,
                    watermark: widget.watermark,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 10,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(color: const Color(0xCC111C2D), borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      LessonWords.pageOf(_page, doc.pageCount),
                      key: const ValueKey('lesson-pdf-page-pill'),
                      style: LessonStyle.small.copyWith(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One page and the reader's name over it.
class _Page extends StatefulWidget {
  const _Page({
    super.key,
    required this.doc,
    required this.index,
    required this.width,
    required this.height,
    required this.pixels,
    required this.watermark,
  });

  final PdfDocumentHandle doc;
  final int index;
  final double width;
  final double height;
  final int pixels;
  final String? watermark;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late final Future<Uint8List> _png = widget.doc.render(widget.index, widget.pixels);

  @override
  Widget build(BuildContext context) {
    final watermark = widget.watermark;
    return Center(
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Color(0x2E0F172A), blurRadius: 4, offset: Offset(0, 1))],
        ),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FutureBuilder<Uint8List>(
              future: _png,
              builder: (context, snap) {
                final png = snap.data;
                if (png == null) return const SizedBox.shrink();
                return Image.memory(png, fit: BoxFit.fill, gaplessPlayback: true);
              },
            ),
            if (watermark != null) _PageWatermark(text: watermark, width: widget.width),
          ],
        ),
      ),
    );
  }
}

/// The reader's name three times down the page, turned 24° (`rgba(15,23,42,0.09)`, bold, a 34th of the page's
/// width and at least 12).
class _PageWatermark extends StatelessWidget {
  const _PageWatermark({required this.text, required this.width});

  final String text;
  final double width;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: math.max(12, (width / 34).roundToDouble()),
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
      color: const Color(0x170F172A),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: ClipRect(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < 3; i++)
                Transform.rotate(
                  angle: -24 * math.pi / 180,
                  child: Text(
                    text,
                    key: ValueKey('lesson-pdf-watermark-$i'),
                    style: style,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    textScaler: TextScaler.noScaling,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
