/// The picture editor's one renderer (GROUPS.md §4.6, decisions 15 and 69): the website's `renderEdit`
/// (`frontend/src/lib/imageEdit.ts`) drawn with `dart:ui`, so the file uploaded is what the editor showed.
///
/// The steps are the website's: the frame's part of the turned, mirrored picture is drawn at most `maxWidth` wide (a
/// JPEG on white), then the filter's and the member's colour steps and the vignette run on its pixels, read with
/// straight alpha as the canvas's `getImageData` hands them over. The file is a PNG, the one format `dart:ui` writes.
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'image_edit.dart';

/// The widest a picture is decoded to for editing: a phone's twelve-megapixel photo is held at 2,400 pixels across,
/// more than either output needs ([coverOutputWidth], [logoOutputWidth]), in a twentieth of the memory.
const editSourceMaxWidth = 2400;

/// The widest a saved cover (4:1) and a saved logo (1:1) may be, as the website's form asks (`GroupFormDialog.tsx`).
const coverOutputWidth = 1776;
const logoOutputWidth = 1024;

/// [source] decoded for editing: as it is, or [maxWidth] wide (its proportions kept) when it is wider. The editor
/// measures this picture and `renderEdit` draws it, so an edit's numbers mean the same pixels in both. Throws when the
/// bytes are not a picture the phone can decode.
Future<ui.Image> decodeEditSource(Uint8List source, {int maxWidth = editSourceMaxWidth}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(source);
  ui.ImageDescriptor? descriptor;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final codec = await descriptor.instantiateCodec(targetWidth: descriptor.width > maxWidth ? maxWidth : null);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  } finally {
    descriptor?.dispose();
    buffer.dispose();
  }
}

/// Draws [edit] of [source] (PNG, JPEG or WebP) and hands back the PNG to upload: the frame's part of the turned,
/// mirrored picture, at most [maxWidth] wide, with the filter, the adjustments and the vignette applied. A JPEG is
/// drawn on white, as the website draws one; a PNG or WebP keeps its transparency. [edit]'s area is in the pixels of
/// the picture as [decodeEditSource] decodes it. Throws when the picture cannot be read or written.
Future<Uint8List> renderEdit(Uint8List source, ImageEdit edit, {required int maxWidth}) async {
  final type = sniffImageType(source);
  if (type == null || !isEditableImage(type)) throw const FormatException('Not a PNG, JPEG or WebP picture.');
  final image = await decodeEditSource(source);
  try {
    return await renderEditedImage(image, edit, maxWidth: maxWidth, onWhite: type == 'image/jpeg');
  } finally {
    image.dispose();
  }
}

/// [renderEdit] of a picture already decoded ([decodeEditSource]); [onWhite] for a JPEG.
Future<Uint8List> renderEditedImage(
  ui.Image image,
  ImageEdit edit, {
  required int maxWidth,
  bool onWhite = false,
}) async {
  final area = edit.area;
  final scale = math.min(1.0, maxWidth / area.width);
  final width = math.max(1, (area.width * scale).round());
  final height = math.max(1, (area.height * scale).round());

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  if (onWhite) {
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
  }
  // Straight into the output: the frame's corner to the origin, then the turned picture drawn about the centre of the
  // box it fills. The same steps as the preview's [cropperTransform].
  final box = rotatedSize(image.width.toDouble(), image.height.toDouble(), edit.rotation);
  canvas.scale(width / area.width, height / area.height);
  canvas.translate(-area.x, -area.y);
  canvas.translate(box.width / 2, box.height / 2);
  canvas.scale(edit.flipH ? -1 : 1, edit.flipV ? -1 : 1);
  canvas.rotate(edit.rotation * math.pi / 180);
  canvas.drawImage(
    image,
    ui.Offset(-image.width / 2, -image.height / 2),
    // Linear sampling over mipmaps: a shrunk picture stays smooth, and one drawn at its own size and a quarter turn
    // copies its pixels exactly.
    ui.Paint()
      ..filterQuality = ui.FilterQuality.medium
      ..isAntiAlias = true,
  );
  final picture = recorder.endRecording();
  final drawn = await picture.toImage(width, height);
  picture.dispose();

  ui.Image? coloured;
  try {
    final ops = colorOps(edit.filter, edit.adjust);
    final vignette = vignetteOf(edit.filter, edit.adjust);
    if (ops.isNotEmpty || vignette != 0) {
      // Straight alpha, as the website's `getImageData`: premultiplied pixels would move a see-through edge's colour.
      final data = await drawn.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
      if (data == null) throw StateError('The picture could not be read back.');
      final straight = Uint8List.fromList(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      final premultiplied = await _colourAway(straight, width, height, ops, vignette);
      coloured = await _imageOf(premultiplied, width, height);
    }
    final png = await (coloured ?? drawn).toByteData(format: ui.ImageByteFormat.png);
    if (png == null) throw StateError('The picture could not be written.');
    return Uint8List.fromList(png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));
  } finally {
    coloured?.dispose();
    drawn.dispose();
  }
}

/// The colour steps and the vignette on another isolate (a megapixel of arithmetic would hold up the screen), handed
/// back premultiplied for [_imageOf].
Future<Uint8List> _colourAway(Uint8List pixels, int width, int height, List<ColorOp> ops, double vignette) =>
    Isolate.run(() => colourPixels(pixels, width, height, ops, vignette));

/// What the website does to the drawn pixels before it writes the file: [applyColorOps], [applyVignette], then
/// [premultiplyRgba] (the browser's `putImageData` premultiplies into its canvas as `dart:ui`'s `rgba8888` expects).
Uint8List colourPixels(Uint8List pixels, int width, int height, List<ColorOp> ops, double vignette) {
  applyColorOps(pixels, ops);
  applyVignette(pixels, width, height, vignette);
  premultiplyRgba(pixels);
  return pixels;
}

/// Straight-alpha RGBA made premultiplied in place, each channel `round(c × a ÷ 255)` as Skia rounds it: the form
/// `decodeImageFromPixels` takes `PixelFormat.rgba8888` in. An opaque pixel is unchanged.
void premultiplyRgba(Uint8List data) {
  for (var i = 0; i + 3 < data.length; i += 4) {
    final a = data[i + 3];
    if (a == 255) continue;
    for (var c = i; c < i + 3; c++) {
      final product = data[c] * a + 128;
      data[c] = (product + (product >> 8)) >> 8;
    }
  }
}

Future<ui.Image> _imageOf(Uint8List premultiplied, int width, int height) {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(premultiplied, width, height, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}
