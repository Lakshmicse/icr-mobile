import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart' show BuildContext;

import '../../picture_editor/edit_picture.dart';
import '../account_models.dart';

export '../../picture_editor/picture_frame.dart';

/// Chooses a picture (or, for a credential's evidence, a scan) on the phone.
/// Null when the person backs out. Screens take one of these in their
/// constructor so a test can hand in a file without a platform picker.
typedef PhotoPicker = Future<PickedPhoto?> Function();

/// The most a picture may weigh, as the website's uploader: 5 MB.
const maxPhotoBytes = 5 * 1024 * 1024;

/// What the API accepts for a credential's evidence: a PDF or a picture, 10 MB.
const maxEvidenceBytes = 10 * 1024 * 1024;

/// The sentence for a file that is too heavy, or null when it is fine.
String? photoProblem(PickedPhoto file, {int max = maxPhotoBytes}) {
  if (file.bytes.length <= max) return null;
  final mb = max ~/ (1024 * 1024);
  return 'The file is too large. Choose one under $mb MB.';
}

/// The longest side, in pixels, a picture is kept to when it has to be shrunk to be sent.
const photoMaxSide = 1600;

/// The types the API takes for a picture, by extension.
const _uploadableTypes = {'png', 'jpg', 'jpeg', 'webp'};

/// [file] as it should be sent. A picture already within [max] bytes, in a type the API takes, goes as it is. A
/// camera's picture is often 5 to 15 MB, and one from an iPhone may be HEIC, which the API refuses; the website's
/// uploader crops and shrinks before it sends, so the app does the same rather than turn a photo away for its weight:
/// the picture is decoded at no more than [side] pixels on its longer side and sent as a PNG, a little smaller each
/// time until it is within [max]. A file that cannot be read as a picture comes back unchanged (and is refused by
/// [photoProblem] if it is too heavy).
Future<PickedPhoto> fitForUpload(PickedPhoto file, {int max = maxPhotoBytes, int side = photoMaxSide}) async {
  final dot = file.name.lastIndexOf('.');
  final ext = dot < 0 ? '' : file.name.substring(dot + 1).toLowerCase();
  if (file.bytes.length <= max && _uploadableTypes.contains(ext)) return file;
  try {
    final source = file.bytes is Uint8List ? file.bytes as Uint8List : Uint8List.fromList(file.bytes);
    final buffer = await ui.ImmutableBuffer.fromUint8List(source);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final wide = descriptor.width >= descriptor.height;
      var longest = math.min(side, math.max(descriptor.width, descriptor.height));
      for (var attempt = 0; attempt < 5 && longest >= 200; attempt++) {
        // One dimension only, so the picture keeps its proportions whatever its orientation.
        final codec = await descriptor.instantiateCodec(
          targetWidth: wide ? longest : null,
          targetHeight: wide ? null : longest,
        );
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
        frame.image.dispose();
        codec.dispose();
        if (data == null) break;
        final png = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        if (png.length <= max) {
          final stem = dot < 0 ? file.name : file.name.substring(0, dot);
          return PickedPhoto(bytes: png, name: '${stem.isEmpty ? 'photo' : stem}.png', mimeType: 'image/png');
        }
        longest = (longest * 0.75).round();
      }
    } finally {
      descriptor.dispose();
      buffer.dispose();
    }
  } catch (_) {
    // Not a picture the phone can decode: sent (or refused for its weight) as chosen.
  }
  return file;
}

/// The phone's own picture chooser (the `file_picker` package, the system photo
/// picker on Android and iOS). A picture too heavy for the API, or in a format it
/// does not take, is shrunk first ([fitForUpload]).
Future<PickedPhoto?> pickImageFromDevice() async {
  final file = await FilePicker.pickFile(type: FileType.image);
  if (file == null) return null;
  return fitForUpload(PickedPhoto(bytes: await file.readAsBytes(), name: file.name));
}

/// Opens the picture editor on [photo], a picture the member just chose, fitted to [frame] (owner, 24 Dec 2026: every
/// picture the app uploads can be cropped, filtered and adjusted first, as the website's `usePictureEditor` does between
/// the choice and the upload). The edited picture, made fit to send within [max] ([fitForUpload]); [photo] as it is
/// when the editor cannot redraw it (a PDF, a GIF); null when the member backs out of the editor.
Future<PickedPhoto?> editPickedPhoto(
  BuildContext context,
  PickedPhoto photo,
  PictureFrame frame, {
  int max = maxPhotoBytes,
}) async {
  final bytes = photo.bytes is Uint8List ? photo.bytes as Uint8List : Uint8List.fromList(photo.bytes);
  final edited = await editPicture(context, bytes: bytes, name: photo.name, frame: frame);
  if (edited == null) return null;
  if (!edited.edited) return photo;
  return fitForUpload(
    PickedPhoto(bytes: edited.bytes, name: edited.name, mimeType: 'image/png'),
    max: max,
  );
}

/// A picture chosen with [pick] (the phone's chooser, [pickImageFromDevice], when null), then edited for [frame]
/// ([editPickedPhoto]); null when the member backs out of either.
Future<PickedPhoto?> pickAndEditPhoto(
  BuildContext context,
  PictureFrame frame, {
  PhotoPicker? pick,
  int max = maxPhotoBytes,
}) async {
  final photo = await (pick ?? pickImageFromDevice)();
  if (photo == null || !context.mounted) return null;
  return editPickedPhoto(context, photo, frame, max: max);
}

/// [file], any file the member just chose to upload (a message's attachment, a scan, a product photo), through the
/// picture editor at [frame] when it is a picture the editor can redraw ([canEditPicture]: PNG, JPEG or WebP), as
/// every picture the app uploads is (owner, 24 Dec 2026). [file] as it is when it is not one, or when the member
/// leaves it as it was; null when they back out of the editor, as from the chooser. [rebuild] makes the file's own
/// type from the edited picture: a PNG named after the file, made fit within [max] ([fitForUpload]).
Future<T?> editIfPicture<T>(
  BuildContext context,
  T file, {
  required List<int> bytes,
  required String name,
  required T Function(Uint8List bytes, String name) rebuild,
  PictureFrame frame = PictureFrame.ownShape,
  int max = maxPhotoBytes,
}) async {
  if (!canEditPicture(bytes)) return file;
  final chosen = PickedPhoto(bytes: bytes, name: name);
  final edited = await editPickedPhoto(context, chosen, frame, max: max);
  if (edited == null) return null;
  if (identical(edited, chosen)) return file;
  final out = edited.bytes;
  return rebuild(out is Uint8List ? out : Uint8List.fromList(out), edited.name);
}

/// [files] chosen together (a requirement's attachments, a ticket's, a library's documents), each picture among them
/// through the picture editor in turn ([editIfPicture]), in the order chosen. A picture the member backs out of is left
/// out and the others go on, as backing out of one picture's editor uploads nothing.
Future<List<T>> editPicturesIn<T>(
  BuildContext context,
  List<T> files, {
  required List<int> Function(T file) bytesOf,
  required String Function(T file) nameOf,
  required T Function(T file, Uint8List bytes, String name) rebuild,
  PictureFrame frame = PictureFrame.ownShape,
  int max = maxPhotoBytes,
}) async {
  final kept = <T>[];
  for (final file in files) {
    if (!context.mounted) return kept;
    final edited = await editIfPicture(
      context,
      file,
      bytes: bytesOf(file),
      name: nameOf(file),
      frame: frame,
      max: max,
      rebuild: (bytes, name) => rebuild(file, bytes, name),
    );
    if (edited != null) kept.add(edited);
  }
  return kept;
}

/// A PDF or a picture of a certificate.
Future<PickedPhoto?> pickEvidenceFromDevice() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg', 'webp'],
  );
  if (file == null) return null;
  return PickedPhoto(bytes: await file.readAsBytes(), name: file.name);
}
