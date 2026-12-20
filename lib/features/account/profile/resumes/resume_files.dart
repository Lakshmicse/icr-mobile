import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../../core/util/links.dart' show showMessage;
import '../../../library/library_models.dart' show DocumentBytes, PreviewKind, previewKindFor;
import '../../../library/widgets/document_viewer_screen.dart';
import '../../account_models.dart';
import '../../account_repository.dart';
import '../../account_rules.dart';

/// Chooses a résumé file on the phone; null when the person backs out. The profile takes one in its constructor so
/// a test can hand in a file without a platform picker.
typedef ResumePicker = Future<PickedPhoto?> Function();

/// Opens one of the person's own résumés from its `/uploads/...` path; [title] names the file the viewer saves.
typedef ResumeOpener = Future<void> Function(BuildContext context, String url, String title);

/// The phone's own file chooser, limited to what a résumé may be (a PDF, a Word document or a picture). Nothing is
/// shrunk: the API compresses what it keeps, and the apply sheet sends its files the same way.
Future<PickedPhoto?> pickResumeFromDevice() async {
  final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: resumeExtensions);
  if (file == null) return null;
  return PickedPhoto(bytes: await file.readAsBytes(), name: file.name);
}

/// Opens one of the person's own résumés in the app, as the website's `PrivateFileViewer` does. A résumé is a
/// PRIVATE upload: the API sends it only to its owner, so a link handed to the phone's browser, which has no
/// session, is refused. The bytes are read with the session and drawn in the app's document viewer, named after
/// the résumé's [title] so Download and Share keep each one's own name.
Future<void> openMyResume(BuildContext context, AccountRepository repository, String url, {String? title}) async {
  final List<int> bytes;
  try {
    bytes = await repository.fileBytes(url);
  } on UnsupportedError {
    if (context.mounted) showMessage(context, 'Résumés open in the app once you sign in.');
    return;
  } catch (_) {
    if (context.mounted) showMessage(context, 'Unable to open the résumé. Try again.');
    return;
  }
  if (!context.mounted) return;
  final name = resumeFileNameOf(url, title: title);
  final kind = previewKindFor('', name);
  if (kind == PreviewKind.none) {
    showMessage(context, "This résumé's file type cannot be displayed in the app.");
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => DocumentViewerScreen(
        file: DocumentBytes(bytes: Uint8List.fromList(bytes), fileName: name, mimeType: ''),
        kind: kind,
      ),
    ),
  );
}

/// "Operations CV 2026.pdf": the résumé's [title] with its file's extension, as the website names a downloaded
/// résumé (`${title}.${ext}`). The viewer reads the file's kind from the extension, and Download and Share use the
/// name. Characters a file name may not hold are dropped; with no title, or nothing left of it, it is "resume".
String resumeFileNameOf(String url, {String? title}) {
  final path = Uri.tryParse(url)?.path ?? url;
  final ext = RegExp(r'\.([a-z0-9]+)$', caseSensitive: false).firstMatch(path)?.group(1)?.toLowerCase();
  return '${safeResumeFileStem(title)}.${ext ?? 'pdf'}';
}

/// [title] fit to be a file's name: no `\ / : * ? " < > |` or control characters, spaces closed up, no dots or
/// spaces at either end; "resume" when nothing is left.
String safeResumeFileStem(String? title) {
  final stem = (title ?? '')
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F\x7F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s.]+|[\s.]+$'), '');
  return stem.isEmpty ? 'resume' : stem;
}
