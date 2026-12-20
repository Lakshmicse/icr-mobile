import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../library/library_device.dart';
import '../../library/library_models.dart' show DocumentBytes;
import '../../library/pdf_engine.dart';
import '../lesson_models.dart';
import '../lesson_repository.dart';
import '../lesson_rules.dart';
import '../lesson_words.dart';
import '../resource_viewer_screen.dart';
import 'lesson_styles.dart';

/// What can be done with a lesson's resource (`useResourceDownload`, `ResourceViewer`): a stored file is fetched
/// with the learner's sign-in and saved under its title with the stored file's extension, or read in the app when
/// it is a PDF or a picture; a link opens where it points.
class ResourceActions {
  const ResourceActions({
    required this.repository,
    required this.device,
    required this.pdf,
    required this.open,
    this.watermark,
  });

  final LessonRepository repository;
  final LibraryDevice device;
  final PdfEngine pdf;

  /// Opens an address: the app's own screen for a page of the website, else the web view or the browser.
  final Future<void> Function(BuildContext context, Uri uri) open;

  /// Who is reading, over a viewed PDF's pages.
  final String? watermark;

  /// The name a resource is saved under.
  static String fileNameOf(LessonResource r) => downloadNameFor(r.title, r.url);

  /// Saves [bytes] already fetched; false when the person cancels.
  Future<bool> saveBytes(LessonResource r, Uint8List bytes) =>
      device.save(DocumentBytes(bytes: bytes, fileName: fileNameOf(r), mimeType: r.mimeType ?? ''));

  /// Fetches and saves a stored file; false when the person cancels. Throws when it cannot be fetched.
  Future<bool> save(LessonResource r) async => saveBytes(r, await repository.resourceBytes(r));

  Future<void> view(BuildContext context, LessonResource r) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ResourceViewerScreen(
        title: r.title,
        type: viewableTypeOf(r.url, r.mimeType),
        fileName: fileNameOf(r),
        load: () => repository.resourceBytes(r),
        save: (bytes) => saveBytes(r, bytes),
        pdf: pdf,
        watermark: watermark,
      ),
    ),
  );

  Future<void> openLink(BuildContext context, LessonResource r) => open(context, Uri.parse(r.url));
}

IconData _iconOf(LessonResource r) => switch (r.kind) {
  ResourceKind.link => Icons.link,
  ResourceKind.video => Icons.play_circle_outline,
  ResourceKind.file => Icons.description_outlined,
};

void _saved(BuildContext context, LessonResource r) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(LessonWords.saved(ResourceActions.fileNameOf(r)))));
}

/// The Resources tab's list: each file or link as a full-width row between hairlines, with View for a PDF or a
/// picture, Download for any stored file, Open Link for a link.
class ResourceList extends StatefulWidget {
  const ResourceList({super.key, required this.resources, required this.actions});

  final List<LessonResource> resources;
  final ResourceActions actions;

  @override
  State<ResourceList> createState() => _ResourceListState();
}

class _ResourceListState extends State<ResourceList> {
  String? _busy;
  String? _failed;

  Future<void> _download(LessonResource r) async {
    setState(() {
      _busy = r.id;
      _failed = null;
    });
    try {
      final saved = await widget.actions.save(r);
      if (saved && mounted) _saved(context, r);
    } catch (_) {
      if (mounted) setState(() => _failed = r.id);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.resources.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Text(LessonWords.noResources, style: LessonStyle.muted),
      );
    }
    return Column(
      children: [
        for (final r in widget.resources) ...[
          _ResourceRow(
            resource: r,
            busy: _busy == r.id,
            failed: _failed == r.id,
            onView: () => widget.actions.view(context, r),
            onDownload: () => _download(r),
            onLink: () => widget.actions.openLink(context, r),
          ),
          LessonStyle.rule,
        ],
      ],
    );
  }
}

class _ResourceRow extends StatelessWidget {
  const _ResourceRow({
    required this.resource,
    required this.busy,
    required this.failed,
    required this.onView,
    required this.onDownload,
    required this.onLink,
  });

  final LessonResource resource;
  final bool busy;
  final bool failed;
  final VoidCallback onView;
  final VoidCallback onDownload;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    final r = resource;
    final own = isOwnFile(r.url);
    final viewable = own && viewableTypeOf(r.url, r.mimeType) != null;
    final detail = own ? sizeLabel(r.fileSize) : hostOf(r.url);
    return Padding(
      key: ValueKey('lesson-resource-${r.id}'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(_iconOf(r), size: 22, color: AppColors.icon),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.title, style: LessonStyle.rowTitle),
                    if (r.description != null) Text(r.description!, style: LessonStyle.small),
                    if (detail != null)
                      Text(
                        detail,
                        style: LessonStyle.small,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                      ),
                    if (failed)
                      Text(LessonWords.couldNotDownloadFile, style: LessonStyle.small.copyWith(color: AppColors.error)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 30),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (viewable)
                  LessonButton.text(
                    key: ValueKey('lesson-resource-view-${r.id}'),
                    label: LessonWords.view,
                    icon: Icons.visibility_outlined,
                    onPressed: onView,
                  ),
                if (own)
                  LessonButton.outlined(
                    key: ValueKey('lesson-resource-download-${r.id}'),
                    label: busy ? LessonWords.downloading : LessonWords.download,
                    icon: Icons.file_download_outlined,
                    onPressed: busy ? null : onDownload,
                  )
                else
                  LessonButton.outlined(
                    key: ValueKey('lesson-resource-link-${r.id}'),
                    label: LessonWords.openLink,
                    icon: Icons.open_in_new,
                    onPressed: onLink,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The Resources button's sheet on a lesson's row in the course list (`LessonResourcesMenu`): each file or link
/// with what a tap does under its title, and the eye and arrow beside a file. A tap reads a PDF or a picture, saves
/// any other file, and opens a link.
Future<void> showResourcesSheet(
  BuildContext context, {
  required WorkspaceLesson lesson,
  required ResourceActions actions,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => _ResourcesSheet(lesson: lesson, actions: actions, outer: context),
  );
}

class _ResourcesSheet extends StatefulWidget {
  const _ResourcesSheet({required this.lesson, required this.actions, required this.outer});

  final WorkspaceLesson lesson;
  final ResourceActions actions;

  /// The page under the sheet, which stays when the sheet closes.
  final BuildContext outer;

  @override
  State<_ResourcesSheet> createState() => _ResourcesSheetState();
}

class _ResourcesSheetState extends State<_ResourcesSheet> {
  String? _busy;
  String? _failed;

  void _view(LessonResource r) {
    Navigator.of(context).pop();
    widget.actions.view(widget.outer, r);
  }

  Future<void> _download(LessonResource r) async {
    // A second tap while it is being fetched or saved starts nothing more.
    if (_busy == r.id) return;
    setState(() {
      _busy = r.id;
      _failed = null;
    });
    try {
      final saved = await widget.actions.save(r);
      if (saved && mounted) _saved(context, r);
    } catch (_) {
      if (mounted) setState(() => _failed = r.id);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _tap(LessonResource r) {
    final own = isOwnFile(r.url);
    if (own && viewableTypeOf(r.url, r.mimeType) != null) return _view(r);
    if (!own) {
      Navigator.of(context).pop();
      widget.actions.openLink(widget.outer, r);
      return;
    }
    _download(r);
  }

  @override
  Widget build(BuildContext context) {
    final resources = widget.lesson.resources;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Semantics(
                header: true,
                label: LessonWords.resourcesFor(widget.lesson.title),
                child: ExcludeSemantics(child: Text(LessonWords.resources, style: LessonStyle.sectionHeading)),
              ),
            ),
            LessonStyle.rule,
            for (final r in resources) ...[_row(r), LessonStyle.rule],
          ],
        ),
      ),
    );
  }

  Widget _row(LessonResource r) {
    final own = isOwnFile(r.url);
    final viewable = own && viewableTypeOf(r.url, r.mimeType) != null;
    final busy = _busy == r.id;
    final failed = _failed == r.id;
    final secondary = busy
        ? LessonWords.downloading
        : failed
        ? LessonWords.couldNotDownloadShort
        : viewable
        ? LessonWords.viewOrDownload
        : own
        ? LessonWords.download
        : LessonWords.opensOutside;
    return InkWell(
      key: ValueKey('lesson-row-resource-${r.id}'),
      onTap: () => _tap(r),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(own ? Icons.description_outlined : Icons.open_in_new, size: 20, color: AppColors.icon),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.title, style: LessonStyle.rowTitle),
                  Text(secondary, style: LessonStyle.small.copyWith(color: failed ? AppColors.error : null)),
                ],
              ),
            ),
            if (own) ...[
              if (viewable)
                IconButton(
                  key: ValueKey('lesson-row-resource-view-${r.id}'),
                  tooltip: LessonWords.viewNamed(r.title),
                  onPressed: () => _view(r),
                  icon: const Icon(Icons.visibility_outlined, size: 20, color: AppColors.icon),
                ),
              IconButton(
                key: ValueKey('lesson-row-resource-download-${r.id}'),
                tooltip: LessonWords.downloadNamed(r.title),
                onPressed: busy ? null : () => _download(r),
                icon: busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.file_download_outlined, size: 20, color: AppColors.icon),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
