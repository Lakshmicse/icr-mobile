import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../library/pdf_engine.dart';
import 'lesson_words.dart';
import 'widgets/lesson_pdf_reader.dart';
import 'widgets/lesson_styles.dart';

/// A course's stored file read in the app (the website's `ResourceViewer`): a PDF in the player's own reader, a
/// picture as itself. A lesson's resource carries the reader's name over a PDF's pages; a handout or a handed-in file
/// on the learner's course page carries none, as the website draws none on those (it opens a handout as it is and
/// saves a handed-in file). The file is fetched with the learner's sign-in; Download in the bar saves the same bytes,
/// Close leaves. There is no Share: the website shares no course file.
class ResourceViewerScreen extends StatefulWidget {
  const ResourceViewerScreen({
    super.key,
    required this.title,
    required this.type,
    required this.fileName,
    required this.load,
    required this.save,
    required this.pdf,
    this.watermark,
  });

  /// The file's title, in the bar.
  final String title;

  /// What it is (`viewableTypeOf`): a PDF is read in the reader, anything else is shown as a picture.
  final String? type;

  /// The name Download saves it under.
  final String fileName;

  /// Fetches the file with the learner's sign-in.
  final Future<Uint8List> Function() load;

  /// Saves the bytes shown where the person chooses; false when they cancel.
  final Future<bool> Function(Uint8List bytes) save;

  /// Draws a PDF's pages.
  final PdfEngine pdf;

  /// Who is reading, over a PDF's pages; none for a file on the learner's course page.
  final String? watermark;

  @override
  State<ResourceViewerScreen> createState() => _ResourceViewerScreenState();
}

class _ResourceViewerScreenState extends State<ResourceViewerScreen> {
  Uint8List? _bytes;
  bool _failed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final bytes = await widget.load();
      if (mounted) setState(() => _bytes = bytes);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _download() async {
    final bytes = _bytes;
    if (bytes == null || _saving) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    void say(String text) => messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
    setState(() => _saving = true);
    try {
      final saved = await widget.save(bytes);
      if (saved) say(LessonWords.saved(widget.fileName));
    } catch (_) {
      // The phone's Save sheet would not take it.
      say(LessonWords.couldNotDownloadFile);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.workSans(16, FontWeight.w700, AppColors.onSurface, lineHeight: 20),
                      ),
                    ),
                  ),
                  LessonButton.outlined(
                    key: const ValueKey('resource-viewer-download'),
                    label: _saving ? LessonWords.downloading : LessonWords.download,
                    icon: Icons.file_download_outlined,
                    onPressed: _bytes == null || _saving ? null : _download,
                  ),
                  IconButton(
                    key: const ValueKey('resource-viewer-close'),
                    tooltip: LessonWords.close,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close, color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
            LessonStyle.rule,
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_failed) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Align(
          alignment: Alignment.topLeft,
          child: Text(LessonWords.couldNotOpenFile, style: LessonStyle.body),
        ),
      );
    }
    final bytes = _bytes;
    if (bytes == null) return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    if (widget.type == 'application/pdf') {
      return LayoutBuilder(
        builder: (context, box) =>
            LessonPdfReader(bytes: bytes, engine: widget.pdf, watermark: widget.watermark, height: box.maxHeight),
      );
    }
    return InteractiveViewer(
      maxScale: 5,
      child: Center(
        child: Image.memory(
          bytes,
          key: const ValueKey('resource-viewer-image'),
          fit: BoxFit.contain,
          semanticLabel: widget.title,
          errorBuilder: (_, _, _) => Padding(
            padding: const EdgeInsets.all(16),
            child: Text(LessonWords.couldNotOpenFile, style: LessonStyle.body),
          ),
        ),
      ),
    );
  }
}
