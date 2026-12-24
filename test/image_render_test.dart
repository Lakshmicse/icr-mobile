// The picture editor's renderer (GROUPS.md §4.6, decisions 15 and 69): small pictures of known pixels drawn through
// crop, quarter turns, mirrors, each filter, the adjustments and the vignette, compared pixel by pixel with the
// website's arithmetic (`applyColorOps`, `applyVignette`, the port of `imageEdit.ts`); a half-transparent pixel pins
// the straight-alpha read and the premultiplied write (review finding 15). No picture leaves the test.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/picture_editor/image_edit.dart';
import 'package:icr_mobile/features/picture_editor/image_render.dart';

/// A PNG of [width] × [height] straight-alpha [rgba] pixels.
Future<Uint8List> pngOf(int width, int height, List<int> rgba) async {
  final pixels = Uint8List.fromList(rgba);
  premultiplyRgba(pixels);
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(pixels, width, height, ui.PixelFormat.rgba8888, done.complete);
  final image = await done.future;
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

/// A picture file's size and straight-alpha pixels, as a reader of the uploaded file sees them.
Future<({int width, int height, Uint8List rgba})> pixelsOf(Uint8List file) async {
  final codec = await ui.instantiateImageCodec(file);
  final frame = await codec.getNextFrame();
  codec.dispose();
  final image = frame.image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  final out = (width: image.width, height: image.height, rgba: data!.buffer.asUint8List());
  image.dispose();
  return out;
}

List<int> at(({int width, int height, Uint8List rgba}) p, int x, int y) {
  final i = (y * p.width + x) * 4;
  return p.rgba.sublist(i, i + 4);
}

/// Eight opaque colours in a 4 × 2 picture, each pixel its own.
const _colours = [
  [230, 25, 75],
  [60, 180, 75],
  [255, 225, 25],
  [0, 130, 200],
  [245, 130, 48],
  [145, 30, 180],
  [70, 240, 240],
  [240, 50, 230],
];
final _eight = [
  for (final c in _colours) ...[...c, 255],
];

/// The whole of a [width] × [height] picture, upright.
ImageEdit whole(int width, int height, {ImageFilterId filter = ImageFilterId.original, ImageAdjustments? adjust}) =>
    ImageEdit(
      area: PixelArea(x: 0, y: 0, width: width.toDouble(), height: height.toDouble()),
      rotation: 0,
      filter: filter,
      adjust: adjust ?? noAdjustments,
    );

/// An 8 × 8 JPEG of one colour (#C82828), made for this test.
final _jpeg = base64Decode(
  '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAIBAQEBAQIBAQECAgICAgQDAgICAgUEBAMEBgUGBgYFBgYGBwkIBgcJBwYGCAsICQoKCgoKBggLDA'
  'sKDAkKCgr/2wBDAQICAgICAgUDAwUKBwYHCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgr/wAARCAAI'
  'AAgDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJx'
  'FDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWW'
  'l5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAEC'
  'AwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2'
  'Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU'
  '1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD5fooor8TP9QD/2Q==',
);

void expectClose(List<int> got, List<int> want, {int within = 1, String? reason}) {
  expect(got.length, want.length, reason: reason);
  for (var i = 0; i < got.length; i++) {
    expect((got[i] - want[i]).abs(), lessThanOrEqualTo(within), reason: '${reason ?? ''} channel $i: $got vs $want');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('writes a PNG', () async {
    final out = await renderEdit(await pngOf(4, 2, _eight), whole(4, 2), maxWidth: 1024);
    expect(sniffImageType(out), 'image/png');
  });

  test("crops to the frame's part of the picture, pixel for pixel", () async {
    final source = await pngOf(4, 2, _eight);
    final out = await pixelsOf(
      await renderEdit(
        source,
        const ImageEdit(area: PixelArea(x: 1, y: 0, width: 2, height: 2), rotation: 0),
        maxWidth: 1024,
      ),
    );
    expect((out.width, out.height), (2, 2));
    expect(at(out, 0, 0), [..._colours[1], 255]);
    expect(at(out, 1, 0), [..._colours[2], 255]);
    expect(at(out, 0, 1), [..._colours[5], 255]);
    expect(at(out, 1, 1), [..._colours[6], 255]);
  });

  test('turns a quarter: the frame is measured in the turned box', () async {
    final source = await pngOf(4, 2, _eight);
    // Turned clockwise the 4 × 2 picture fills a 2 × 4 box; output (x, y) shows source (y, 1 − x).
    final out = await pixelsOf(
      await renderEdit(
        source,
        const ImageEdit(area: PixelArea(x: 0, y: 0, width: 2, height: 4), rotation: 90),
        maxWidth: 1024,
      ),
    );
    expect((out.width, out.height), (2, 4));
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 2; x++) {
        expect(at(out, x, y), [..._colours[(1 - x) * 4 + y], 255], reason: '($x, $y)');
      }
    }
  });

  test('mirrors either way', () async {
    final source = await pngOf(4, 2, _eight);
    final across = await pixelsOf(
      await renderEdit(
        source,
        const ImageEdit(area: PixelArea(x: 0, y: 0, width: 4, height: 2), rotation: 0, flipH: true),
        maxWidth: 1024,
      ),
    );
    final down = await pixelsOf(
      await renderEdit(
        source,
        const ImageEdit(area: PixelArea(x: 0, y: 0, width: 4, height: 2), rotation: 0, flipV: true),
        maxWidth: 1024,
      ),
    );
    for (var y = 0; y < 2; y++) {
      for (var x = 0; x < 4; x++) {
        expect(at(across, x, y), [..._colours[y * 4 + 3 - x], 255], reason: 'across ($x, $y)');
        expect(at(down, x, y), [..._colours[(1 - y) * 4 + x], 255], reason: 'down ($x, $y)');
      }
    }
  });

  test("runs each filter's colour steps (and Spotlight's vignette) as the website's arithmetic does", () async {
    final source = await pngOf(4, 2, _eight);
    for (final filter in ImageFilterId.values) {
      final out = await pixelsOf(await renderEdit(source, whole(4, 2, filter: filter), maxWidth: 1024));
      final want = Uint8List.fromList(_eight);
      applyColorOps(want, colorOps(filter, noAdjustments));
      applyVignette(want, 4, 2, vignetteOf(filter, noAdjustments));
      expect(out.rgba, want, reason: filter.name);
    }
  });

  test("runs the member's brightness, contrast, saturation and vignette after the filter", () async {
    final source = await pngOf(4, 2, _eight);
    const adjust = ImageAdjustments(brightness: 30, contrast: -20, saturation: 45, vignette: -60);
    final out = await pixelsOf(
      await renderEdit(source, whole(4, 2, filter: ImageFilterId.luminate, adjust: adjust), maxWidth: 1024),
    );
    final want = Uint8List.fromList(_eight);
    applyColorOps(want, colorOps(ImageFilterId.luminate, adjust));
    applyVignette(want, 4, 2, vignetteOf(ImageFilterId.luminate, adjust));
    expect(out.rgba, want);
  });

  test('darkens the corners of a white picture as applyVignette does', () async {
    final white = List<int>.filled(9 * 9 * 4, 255);
    final out = await pixelsOf(
      await renderEdit(
        await pngOf(9, 9, white),
        whole(9, 9, adjust: noAdjustments.withValue(ImageAdjustment.vignette, 100)),
        maxWidth: 1024,
      ),
    );
    final want = Uint8List.fromList(white);
    applyVignette(want, 9, 9, 1);
    expect(out.rgba, want);
    expect(at(out, 4, 4), [255, 255, 255, 255]);
    expect(at(out, 0, 0)[0], lessThan(128));
  });

  test('keeps a half-transparent pixel half-transparent, its colour filtered as the website filters it', () async {
    // What the file holds after the round trip through PNG is the colour the website would read.
    final source = await pngOf(1, 1, [200, 100, 50, 128]);
    final read = at(await pixelsOf(source), 0, 0);
    expect(read[3], 128);
    final want = Uint8List.fromList(read);
    applyColorOps(want, colorOps(ImageFilterId.classic, noAdjustments));
    final out = at(
      await pixelsOf(await renderEdit(source, whole(1, 1, filter: ImageFilterId.classic), maxWidth: 1024)),
      0,
      0,
    );
    expect(out[3], 128);
    // A premultiplied read or write would put this pixel near twice (or half) the colour: about 90 or 230, not 117.
    expectClose(out, want, within: 2);
  });

  test('draws a JPEG on white and keeps a PNG see-through outside the picture', () async {
    // A frame reaching 4 px left of the picture's edge: those columns are outside it.
    const edit = ImageEdit(area: PixelArea(x: -4, y: 0, width: 8, height: 8), rotation: 0);
    final jpeg = await pixelsOf(await renderEdit(_jpeg, edit, maxWidth: 1024));
    expect(at(jpeg, 0, 3), [255, 255, 255, 255]);
    expectClose(at(jpeg, 6, 3).sublist(0, 3), const [200, 40, 40], within: 3);
    final png = await pixelsOf(await renderEdit(await pngOf(8, 8, List<int>.filled(256, 255)), edit, maxWidth: 1024));
    expect(at(png, 0, 3)[3], 0);
    expect(at(png, 6, 3), [255, 255, 255, 255]);
  });

  test('is at most the width asked for, its shape kept', () async {
    final source = await pngOf(40, 10, List<int>.filled(40 * 10 * 4, 200));
    final out = await pixelsOf(await renderEdit(source, whole(40, 10), maxWidth: 20));
    expect((out.width, out.height), (20, 5));
    // Never enlarged.
    final small = await pixelsOf(await renderEdit(source, whole(40, 10), maxWidth: logoOutputWidth));
    expect((small.width, small.height), (40, 10));
  });

  test('decodes a picture for editing at most 2,400 pixels wide', () async {
    final wide = await pngOf(2600, 26, List<int>.filled(2600 * 26 * 4, 90));
    final image = await decodeEditSource(wide);
    expect((image.width, image.height), (editSourceMaxWidth, 24));
    image.dispose();
    final narrow = await decodeEditSource(await pngOf(4, 2, _eight));
    expect((narrow.width, narrow.height), (4, 2));
    narrow.dispose();
  });

  test('refuses what is not a PNG, JPEG or WebP picture', () async {
    final gif = Uint8List.fromList([...'GIF89a'.codeUnits, 1, 0, 1, 0, 0, 0]);
    await expectLater(renderEdit(gif, whole(1, 1), maxWidth: 1024), throwsFormatException);
  });

  test('premultiplies as Skia rounds, leaving an opaque pixel as it is', () {
    final pixels = Uint8List.fromList([200, 100, 50, 128, 10, 20, 30, 255, 255, 255, 255, 0]);
    premultiplyRgba(pixels);
    expect(pixels, [100, 50, 25, 128, 10, 20, 30, 255, 0, 0, 0, 0]);
  });
}
