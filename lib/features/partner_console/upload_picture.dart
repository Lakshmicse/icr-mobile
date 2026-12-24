import 'package:flutter/widgets.dart' show BuildContext;

import '../account/widgets/photo_picker.dart' show PictureFrame, editIfPicture;
import 'partner_console_models.dart' show UploadFile;

export '../picture_editor/picture_frame.dart';

/// [file], a picture the member just chose in a console sheet (a course's cover, a chapter's or a council's), through
/// the picture editor for [frame] first (owner, 24 Dec 2026: every picture the app uploads can be cropped, filtered
/// and adjusted), then shrunk to [maxBytes] as the sheets' pickers do. [file] as it is when the editor cannot redraw it;
/// null when the member backs out of the editor.
Future<UploadFile?> editUploadPicture(
  BuildContext context,
  UploadFile file,
  PictureFrame frame, {
  required int maxBytes,
}) => editIfPicture(
  context,
  file,
  bytes: file.bytes,
  name: file.name,
  frame: frame,
  max: maxBytes,
  rebuild: (bytes, name) => UploadFile(name: name, bytes: bytes, mimeType: 'image/png'),
);
