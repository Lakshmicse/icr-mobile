import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'image_edit.dart' show isEditableImage, sniffImageType;
import 'picture_editor_screen.dart';
import 'picture_frame.dart';

export 'picture_frame.dart';

/// A picture as it goes on to be uploaded: the editor's PNG ([edited]) or the file as the member chose it.
@immutable
class EditedPicture {
  const EditedPicture({required this.bytes, required this.name, required this.edited});

  final Uint8List bytes;
  final String name;

  /// Whether the editor redrew it (then a PNG named `<name>.png`).
  final bool edited;

  /// The picture's type when the editor redrew it; null when it is the file as chosen (its sender names it).
  String? get mimeType => edited ? 'image/png' : null;
}

/// Whether the editor can redraw [bytes]: a PNG, JPEG or WebP picture. A GIF (which would lose its animation), a HEIC
/// the phone has not converted, a PDF or a video goes on as it is, as the website's `editImage` hands one back.
bool canEditPicture(List<int> bytes) {
  final head = bytes is Uint8List ? bytes : Uint8List.fromList(bytes.take(16).toList());
  return isEditableImage(sniffImageType(head) ?? '');
}

/// [name] with the editor's extension, `.png` (`photo.png` when it has no stem).
String editedPictureName(String name) {
  final slash = name.lastIndexOf('/');
  final base = slash < 0 ? name : name.substring(slash + 1);
  final dot = base.lastIndexOf('.');
  final stem = dot < 0 ? base : base.substring(0, dot);
  return '${stem.isEmpty ? 'photo' : stem}.png';
}

/// Opens the picture editor on a picture the member chose, fitted to [frame] (owner, 24 Dec 2026: "Every image upload
/// the crop adjustment editing needs to be there in all the image upload options"; the website's `usePictureEditor`
/// opens its editor the same way, between the choice and the upload):
///
/// * a picture the editor cannot redraw ([canEditPicture]) comes back as chosen, [EditedPicture.edited] false;
/// * Apply: the edited PNG, named by [editedPictureName];
/// * Back or the close X: null. The member changed their mind, and nothing is uploaded.
///
/// "Change photo" inside the editor asks [pickAnother], the phone's picture chooser when null.
Future<EditedPicture?> editPicture(
  BuildContext context, {
  required Uint8List bytes,
  required String name,
  required PictureFrame frame,
  PictureBytesPicker? pickAnother,
}) async {
  if (!canEditPicture(bytes)) return EditedPicture(bytes: bytes, name: name, edited: false);
  final png = await openPictureEditor(context, source: bytes, fileName: name, frame: frame, pickAnother: pickAnother);
  if (png == null) return null;
  return EditedPicture(bytes: png, name: editedPictureName(name), edited: true);
}
