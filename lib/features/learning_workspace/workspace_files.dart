import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/util/links.dart';
import '../learning_player/lesson_rules.dart' show downloadNameFor, viewableTypeOf;
import '../learning_player/lesson_words.dart';
import '../learning_player/resource_viewer_screen.dart';
import '../library/library_device.dart';
import '../library/library_models.dart' show DocumentBytes;
import '../library/pdf_engine.dart';
import '../notifications/notification_router.dart';
import 'workspace_repository.dart';
import 'workspace_rules.dart' show normaliseJoinLink;

/// How the course page reads and keeps a stored file: the phone's PDF renderer and its "Save as" sheet, or a test's.
class WorkspaceFiles {
  const WorkspaceFiles({this.device = const SystemLibraryDevice(), this.pdf = const PlatformPdfEngine()});

  /// Saves a file where the member chooses.
  final LibraryDevice device;

  /// Draws a PDF's pages.
  final PdfEngine pdf;
}

/// Opens a handout or a handed-in file. The website opens a handout as it is, in a new tab, and saves a handed-in
/// file; it shares neither. So a stored file (`/uploads/…`, possibly private) is read with the member's session: a
/// PDF or a picture in the course file viewer (`ResourceViewerScreen`), with Download and no Share, and with no name
/// over it (only a lesson's resource carries one); any other file is saved where the member chooses, as a browser
/// saves what it cannot show. A page of ICR's own site opens in the app; any other web address opens outside it. A
/// failure says so.
Future<void> openWorkspaceFile(
  BuildContext context,
  WorkspaceRepository repository, {
  required String url,
  required String title,
  String? fileName,
  String? mimeType,
  WorkspaceFiles files = const WorkspaceFiles(),
}) async {
  final messenger = ScaffoldMessenger.of(context);
  void say(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  void failed() => say('Unable to open $title. Try again.');

  if (url.startsWith('/uploads/') || url.startsWith('uploads/')) {
    // Saved under the name given (a handed-in file's own) or the title, with the stored file's extension.
    final name = downloadNameFor(fileName ?? title, url);
    final type = viewableTypeOf(url, mimeType) ?? viewableTypeOf(name, null);
    DocumentBytes file(Uint8List bytes) =>
        DocumentBytes(bytes: bytes, fileName: name, mimeType: mimeType ?? type ?? '');
    if (type != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ResourceViewerScreen(
            title: title,
            type: type,
            fileName: name,
            load: () => repository.fileBytes(url),
            save: (bytes) => files.device.save(file(bytes)),
            pdf: files.pdf,
          ),
        ),
      );
      return;
    }
    final Uint8List bytes;
    try {
      bytes = await repository.fileBytes(url);
    } catch (_) {
      failed();
      return;
    }
    if (!context.mounted) return;
    try {
      if (await files.device.save(file(bytes))) say(LessonWords.saved(name));
    } catch (_) {
      // The phone's Save sheet would not take it.
      say(LessonWords.couldNotDownloadFile);
    }
    return;
  }
  final uri = normaliseJoinLink(url);
  if (uri == null) {
    failed();
    return;
  }
  try {
    await openUrl(context, uri);
  } catch (_) {
    failed();
  }
}

/// Opens a page of the website by its path, in the app where it has a screen for it (the router's own mapping).
Future<void> openWorkspaceHref(BuildContext context, String path) =>
    NotificationRouter.of(context).openHref(context, path);
