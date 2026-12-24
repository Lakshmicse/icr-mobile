// The picture editor's rules (GROUPS.md §4.6): every case of the website's `frontend/src/lib/imageEdit.spec.ts`,
// ported line for line, so the app's editor keeps the website's numbers. Where the website hands the browser CSS (the
// preview's transform, filter and vignette), the case checks the Flutter form of the same steps.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/picture_editor/image_edit.dart';

double rad(double deg) => (deg * math.pi) / 180;

/// Is the frame, centred on the stage, wholly on the turned picture moved to [offset]?
bool frameInside(Offset offset, Size media, Size frame, double zoom, double degrees) {
  final c = math.cos(rad(degrees));
  final s = math.sin(rad(degrees));
  final halfW = (media.width * zoom) / 2 + 1e-6;
  final halfH = (media.height * zoom) / 2 + 1e-6;
  for (final (fx, fy) in [(-1, -1), (1, -1), (1, 1), (-1, 1)]) {
    // A frame corner, seen from the picture's centre, in the picture's own axes.
    final dx = (fx * frame.width) / 2 - offset.dx;
    final dy = (fy * frame.height) / 2 - offset.dy;
    final u = c * dx + s * dy;
    final v = -s * dx + c * dy;
    if (u.abs() > halfW || v.abs() > halfH) return false;
  }
  return true;
}

/// A 2×2 matrix as [a, b, c, d] = [[a, b], [c, d]].
typedef M2 = (double, double, double, double);
M2 mul(M2 p, M2 q) =>
    (p.$1 * q.$1 + p.$2 * q.$3, p.$1 * q.$2 + p.$2 * q.$4, p.$3 * q.$1 + p.$4 * q.$3, p.$3 * q.$2 + p.$4 * q.$4);
M2 rot(double deg) => (math.cos(rad(deg)), -math.sin(rad(deg)), math.sin(rad(deg)), math.cos(rad(deg)));
const M2 mirrorH = (-1, 0, 0, 1);
const M2 mirrorV = (1, 0, 0, -1);

/// What the screen shows of the picture: mirrors after the turn, as `cropperTransform` writes it.
M2 shownMatrix(EditorView v) => mul((v.flipH ? -1 : 1, 0, 0, v.flipV ? -1 : 1), rot(v.quarter + v.straighten));
Offset apply(M2 m, Offset p) => Offset(m.$1 * p.dx + m.$2 * p.dy, m.$3 * p.dx + m.$4 * p.dy);

void expectMatrix(M2 got, M2 want) {
  expect(got.$1, closeTo(want.$1, 1e-9));
  expect(got.$2, closeTo(want.$2, 1e-9));
  expect(got.$3, closeTo(want.$3, 1e-9));
  expect(got.$4, closeTo(want.$4, 1e-9));
}

void expectPoint(Offset got, Offset want) {
  expect(got.dx, closeTo(want.dx, 1e-9));
  expect(got.dy, closeTo(want.dy, 1e-9));
}

const mirrors = [
  (flipH: false, flipV: false),
  (flipH: true, flipV: false),
  (flipH: false, flipV: true),
  (flipH: true, flipV: true),
];

void main() {
  group('the frame', () {
    test('turns a size', () {
      expect(rotatedSize(400, 200, 0), const Size(400, 200));
      final quarter = rotatedSize(400, 200, 90);
      expect(quarter.width, closeTo(200, 1e-9));
      expect(quarter.height, closeTo(400, 1e-9));
      final eighth = rotatedSize(100, 100, 45);
      expect(eighth.width, closeTo(100 * math.sqrt2, 1e-9));
    });

    test('is as large as the turned picture and the room allow, in the shape asked for', () {
      const media = Size(400, 200);
      expect(frameSize(media, const Size(1000, 1000), 1, 0), const Size(200, 200));
      expect(frameSize(media, const Size(1000, 1000), 4, 0), const Size(400, 100));
      final turned = frameSize(media, const Size(1000, 1000), 4, 90);
      expect(turned.width, closeTo(200, 1e-9));
      expect(turned.height, closeTo(50, 1e-9));
      expect(frameSize(media, const Size(300, 300), 4, 0), const Size(300, 75));
    });

    test('reads the outline the other way under one mirror', () {
      expect(outlineDegrees(10, false, false), 10);
      expect(outlineDegrees(10, true, false), -10);
      expect(outlineDegrees(10, false, true), -10);
      expect(outlineDegrees(10, true, true), 10);
    });

    test('zooms in as far as straightening needs to cover the frame', () {
      expect(minZoomFor(const Size(400, 200), const Size(200, 200), 0), 1);
      expect(minZoomFor(const Size(100, 100), const Size(100, 100), 45), closeTo(math.sqrt2, 1e-9));
      expect(minZoomFor(const Size(100, 100), const Size(50, 50), 45), 1);
      // A quarter turn needs nothing more: the frame was made from the turned picture.
      final turnedFrame = frameSize(const Size(400, 200), const Size(1000, 1000), 4, 90);
      expect(minZoomFor(const Size(400, 200), turnedFrame, 90), closeTo(1, 1e-9));
    });

    test('keeps the frame on an upright picture', () {
      const media = Size(200, 100);
      const frame = Size(100, 100);
      expect(clampOffset(const Offset(80, 30), media, frame, 1, 0), const Offset(50, 0));
      expect(clampOffset(const Offset(-80, 0), media, frame, 1, 0), const Offset(-50, 0));
      expect(clampOffset(const Offset(20, 0), media, frame, 1, 0), const Offset(20, 0));
      final turned = clampOffset(const Offset(30, 80), media, frame, 1, 90);
      expectPoint(turned, const Offset(0, 50));
      // No negative zero: a still picture reads as {0, 0}.
      final still = clampOffset(const Offset(-0.0, -0.0), media, frame, 1, 0);
      expect(still.dx.isNegative || still.dy.isNegative, isFalse);
    });

    test('keeps the frame on a straightened picture, wherever it is dragged', () {
      const media = Size(300, 200);
      const frame = Size(160, 160);
      for (final degrees in [-45.0, -30.0, -7.0, 0.0, 12.0, 33.0, 45.0, 90.0, 135.0]) {
        final zoom = minZoomFor(media, frame, degrees) * 1.3;
        for (var i = 0; i < 40; i++) {
          final asked = Offset(math.sin(i * 12.9898) * 400, math.cos(i * 78.233) * 400);
          final held = clampOffset(asked, media, frame, zoom, degrees);
          expect(frameInside(held, media, frame, zoom, degrees), isTrue);
          // A position already allowed is left where it is.
          expectPoint(clampOffset(held, media, frame, zoom, degrees), held);
        }
      }
    });

    test('measures the framed part in the picture’s own pixels', () {
      // Shown at a fifth of its size: 2000×1000 drawn 400×200.
      const media = MediaSize(width: 400, height: 200, naturalWidth: 2000, naturalHeight: 1000);
      const frame = Size(200, 200);
      expect(editArea(Offset.zero, 1, media, frame, 0), const PixelArea(x: 500, y: 0, width: 1000, height: 1000));
      // Moved right, the frame sees the picture's left.
      expect(
        editArea(const Offset(100, 0), 1, media, frame, 0),
        const PixelArea(x: 0, y: 0, width: 1000, height: 1000),
      );
      expect(editArea(Offset.zero, 2, media, frame, 0), const PixelArea(x: 750, y: 250, width: 500, height: 500));
      // Turned a quarter, it is measured in the turned picture's box, 1000×2000.
      final turned = editArea(Offset.zero, 1, media, frame, 90);
      expect(turned.x, closeTo(0, 1e-9));
      expect(turned.y, closeTo(500, 1e-9));
    });

    test('writes the transform in the order the canvas draws it', () {
      // The website writes `translate(3px, -4px) scale(-1, 1) rotate(90deg) scale(1.5)`: the same four steps, in that
      // order, as one matrix about the picture's centre.
      final m = cropperTransform(const Offset(3, -4), 1.5, 90, true, false);
      final want = Matrix4.translationValues(3, -4, 0)
        ..multiply(Matrix4.diagonal3Values(-1, 1, 1))
        ..multiply(Matrix4.rotationZ(rad(90)))
        ..multiply(Matrix4.diagonal3Values(1.5, 1.5, 1));
      for (var i = 0; i < 16; i++) {
        expect(m.storage[i], closeTo(want.storage[i], 1e-9));
      }
      // A point one to the right of the centre: zoomed to 1.5, turned to 1.5 down, mirrored (it stays), moved.
      expectPoint(MatrixUtils.transformPoint(m, const Offset(1, 0)), const Offset(3, -2.5));
      // Mirrored before the turn instead, it would land on the left.
      final other = Matrix4.translationValues(3, -4, 0)
        ..multiply(Matrix4.rotationZ(rad(90)))
        ..multiply(Matrix4.diagonal3Values(-1, 1, 1))
        ..multiply(Matrix4.diagonal3Values(1.5, 1.5, 1));
      expect(MatrixUtils.transformPoint(other, const Offset(1, 0)).dy, closeTo(-5.5, 1e-9));
    });
  });

  group('the Crop tab', () {
    test('lays out nothing until the picture and the stage are measured', () {
      final shown = layoutView(startView.copyWith(zoom: 9), null, null, 1);
      expect(shown.frame, isNull);
      expect(shown.zoom, maxZoom);
    });

    test('zooms in for a straightened picture and back out when it is straight again', () {
      const media = MediaSize(width: 400, height: 300, naturalWidth: 1600, naturalHeight: 1200);
      const stage = Size(448, 348);
      final upright = layoutView(startView, media, stage, 1, margin: 24);
      expect(upright.frame, const Size(300, 300));
      expect(upright.zoom, 1);

      final tilted = straightenView(startView, 30);
      final shown = layoutView(tilted, media, stage, 1, margin: 24);
      expect(shown.zoom, greaterThan(1));
      expect(shown.zoom, closeTo(shown.minZoom, 1e-9));
      // The member's own zoom is kept, so straightening back undoes it.
      expect(tilted.zoom, 1);
      expect(layoutView(straightenView(tilted, 0), media, stage, 1, margin: 24).zoom, 1);
    });

    test('turns clockwise on screen, whichever mirrors are on', () {
      for (final m in mirrors) {
        final before = startView.copyWith(
          flipH: m.flipH,
          flipV: m.flipV,
          quarter: 90,
          straighten: 12,
          offset: const Offset(10, 4),
        );
        final after = turnView(before, true);
        expectMatrix(shownMatrix(after), mul(rot(90), shownMatrix(before)));
        // About the frame's centre: where the picture was moved to turns with it.
        expectPoint(after.offset, apply(rot(90), before.offset));
        expect(after.quarter % 90, 0);
        final back = turnView(after, false);
        expectMatrix(shownMatrix(back), shownMatrix(before));
        expectPoint(back.offset, before.offset);
      }
    });

    test('comes back after four turns', () {
      var view = startView.copyWith(offset: const Offset(7, -3));
      for (var i = 0; i < 4; i++) {
        view = turnView(view, true);
      }
      expect(view.quarter, 0);
      expectPoint(view.offset, const Offset(7, -3));
    });

    test('mirrors what is on screen and nothing else', () {
      for (final m in mirrors) {
        final before = startView.copyWith(
          flipH: m.flipH,
          flipV: m.flipV,
          quarter: 270,
          straighten: -20,
          offset: const Offset(10, 4),
        );
        final h = flipView(before, FlipAxis.horizontal);
        expectMatrix(shownMatrix(h), mul(mirrorH, shownMatrix(before)));
        expectPoint(h.offset, const Offset(-10, 4));
        final v = flipView(before, FlipAxis.vertical);
        expectMatrix(shownMatrix(v), mul(mirrorV, shownMatrix(before)));
        expectPoint(v.offset, const Offset(10, -4));
        expect(flipView(h, FlipAxis.horizontal), before);
      }
    });

    test('straightens clockwise on screen, whichever mirrors are on', () {
      for (final m in mirrors) {
        final before = startView.copyWith(flipH: m.flipH, flipV: m.flipV, quarter: 90, offset: const Offset(10, 0));
        final after = straightenView(before, 30);
        expect(screenStraighten(after), closeTo(30, 1e-9));
        expectMatrix(shownMatrix(after), mul(rot(30), shownMatrix(before)));
        expectPoint(after.offset, apply(rot(30), before.offset));
      }
    });

    test('reads a mirrored tilt as the screen shows it', () {
      final tilted = straightenView(startView, 10);
      expect(screenStraighten(flipView(tilted, FlipAxis.horizontal)), closeTo(-10, 1e-9));
      expect(screenStraighten(flipView(flipView(tilted, FlipAxis.horizontal), FlipAxis.vertical)), closeTo(10, 1e-9));
    });

    test('straightens no further than the slider goes', () {
      expect(screenStraighten(straightenView(startView, 80)), straightenMax);
      expect(screenStraighten(straightenView(startView, -80)), -straightenMax);
    });
  });

  group('colour', () {
    test('changes nothing for the original with no adjustments', () {
      expect(colorOps(ImageFilterId.original, noAdjustments), isEmpty);
      expect(cssFilter(const []), 'none');
      expect(vignetteOf(ImageFilterId.original, noAdjustments), 0);
      expect(vignetteBackground(0), isNull);
    });

    test('runs the filter, then the member’s adjustments', () {
      final ops = colorOps(
        ImageFilterId.studio,
        noAdjustments.withValue(ImageAdjustment.brightness, 50).withValue(ImageAdjustment.saturation, -100),
      );
      final recipe = filterRecipes[ImageFilterId.studio]!.ops;
      expect(ops.sublist(0, recipe.length), recipe);
      expect(ops.sublist(ops.length - 2), const [
        ColorOp(ColorOpKind.brightness, 1.25),
        ColorOp(ColorOpKind.saturate, 0),
      ]);
      expect(cssFilter(recipe), 'sepia(0.3) brightness(1.08) contrast(0.92)');
    });

    test('offers every filter, each with a recipe', () {
      for (final id in ImageFilterId.values) {
        expect(filterRecipes[id], isNotNull);
      }
      expect(ImageFilterId.values.first, ImageFilterId.original);
      expect(ImageFilterId.values.map((f) => f.name), [
        'original',
        'studio',
        'spotlight',
        'prime',
        'classic',
        'edge',
        'luminate',
      ]);
    });

    test('adds the vignette of the filter and of the slider, within −1 and 1', () {
      expect(vignetteOf(ImageFilterId.spotlight, noAdjustments), closeTo(0.45, 1e-9));
      expect(vignetteOf(ImageFilterId.spotlight, noAdjustments.withValue(ImageAdjustment.vignette, 100)), 1);
      expect(
        vignetteOf(ImageFilterId.original, noAdjustments.withValue(ImageAdjustment.vignette, -40)),
        closeTo(-0.4, 1e-9),
      );
      // `radial-gradient(ellipse farthest-corner at center, rgba(0, 0, 0, 0) 45%, rgba(0, 0, 0, 0.4) 100%)`.
      final background = vignetteBackground(0.5)!;
      expect(background.colors.last, const Color.fromRGBO(0, 0, 0, 0.4));
      expect(background.stops, const [0.45, 1]);
      expect(background.colors.first, const Color.fromRGBO(0, 0, 0, 0));
      expect(vignetteBackground(-0.5)!.colors.last, const Color.fromRGBO(255, 255, 255, 0.4));
      // Along an ellipse through the corners: a 4:1 frame's corner and the middle of its long and short sides.
      const box = Rect.fromLTWH(0, 0, 400, 100);
      final shader = background.transform!.transform(box)!;
      final radius = background.radius * box.shortestSide;
      for (final corner in [box.topLeft, box.bottomRight]) {
        final local = Matrix4.inverted(shader);
        final p = MatrixUtils.transformPoint(local, corner) - box.center;
        expect(p.distance, closeTo(radius, 1e-9));
      }
    });

    test('computes the pixels as the CSS functions do', () {
      List<int> pixel(List<int> rgba, List<ColorOp> ops) {
        final data = Uint8List.fromList(rgba);
        applyColorOps(data, ops);
        return data;
      }

      // grayscale(1) is luminance.
      expect(pixel([255, 0, 0, 200], const [ColorOp(ColorOpKind.grayscale, 1)]), [54, 54, 54, 200]);
      expect(pixel([100, 50, 10, 255], const [ColorOp(ColorOpKind.brightness, 2)]), [200, 100, 20, 255]);
      // contrast(0) is mid grey.
      expect(pixel([10, 240, 90, 255], const [ColorOp(ColorOpKind.contrast, 0)]), [128, 128, 128, 255]);
      expect(pixel([30, 160, 220, 255], const [ColorOp(ColorOpKind.saturate, 1)]), [30, 160, 220, 255]);
      // sepia(1) on white, each channel held to 1 on the way.
      expect(pixel([255, 255, 255, 255], const [ColorOp(ColorOpKind.sepia, 1)]), [255, 255, 239, 255]);
      // Each step is held to 0–1 before the next: brightness(2) clips white, so the contrast after cannot bring it
      // back.
      expect(
        pixel([200, 200, 200, 255], const [ColorOp(ColorOpKind.brightness, 2), ColorOp(ColorOpKind.contrast, 0.5)]),
        [191, 191, 191, 255],
      );
    });

    test('darkens the corners and leaves the centre', () {
      const size = 9;
      final white = Uint8List(size * size * 4)..fillRange(0, size * size * 4, 255);
      applyVignette(white, size, size, 1);
      int at(int x, int y) => white[(y * size + x) * 4];
      expect(at(4, 4), 255);
      expect(at(0, 0), lessThan(128));
      expect(white[3], 255);

      final black = Uint8List(size * size * 4);
      applyVignette(black, size, size, -1);
      expect(black[0], greaterThan(128));
      expect(black[(4 * size + 4) * 4], 0);
    });
  });

  test('edits only pictures it can redraw', () {
    for (final type in ['image/png', 'image/jpeg', 'image/jpg', 'image/webp']) {
      expect(isEditableImage(type), isTrue, reason: type);
    }
    for (final type in ['image/gif', 'image/svg+xml', 'application/pdf', '']) {
      expect(isEditableImage(type), isFalse, reason: type);
    }
  });

  test('tells a picture by its bytes, not by what the server called it', () {
    Uint8List bytes(List<Object> parts) =>
        Uint8List.fromList([for (final p in parts) ...(p is String ? p.codeUnits : p as List<int>)]);
    expect(
      sniffImageType(
        bytes([
          [0x89],
          'PNG',
          [0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 13],
        ]),
      ),
      'image/png',
    );
    expect(
      sniffImageType(
        bytes([
          [0xff, 0xd8, 0xff, 0xe0],
        ]),
      ),
      'image/jpeg',
    );
    expect(
      sniffImageType(
        bytes([
          'RIFF',
          [0x24, 0, 0, 0],
          'WEBP',
        ]),
      ),
      'image/webp',
    );
    expect(
      sniffImageType(
        bytes([
          'GIF89a',
          [1, 0, 1, 0, 0, 0],
        ]),
      ),
      isNull,
    );
    expect(sniffImageType(bytes(['<svg xmlns="'])), isNull);
    expect(
      sniffImageType(
        bytes([
          [0x89],
          'PN',
        ]),
      ),
      isNull,
    );
    expect(sniffImageType(Uint8List(0)), isNull);
  });

  group("the app's own forms of the website's steps", () {
    test('each colour step as the preview draws it does what the pixel arithmetic does', () {
      // The preview's `ColorFilter.matrix` for one step, run by hand on a colour, against [applyColorOps] on the same.
      List<int> byMatrix(List<int> rgb, ColorOp op) {
        final m = colorMatrixOf(op);
        int channel(int row) {
          final v = m[row * 5] * rgb[0] + m[row * 5 + 1] * rgb[1] + m[row * 5 + 2] * rgb[2] + m[row * 5 + 4];
          return v.clamp(0, 255).round();
        }

        return [channel(0), channel(1), channel(2)];
      }

      for (final recipe in filterRecipes.values) {
        for (final op in recipe.ops) {
          for (final rgb in [
            [200, 100, 50],
            [12, 240, 130],
            [255, 255, 255],
            [0, 0, 0],
          ]) {
            final pixel = Uint8List.fromList([...rgb, 255]);
            applyColorOps(pixel, [op]);
            final want = pixel.sublist(0, 3);
            final got = byMatrix(rgb, op);
            for (var c = 0; c < 3; c++) {
              expect((got[c] - want[c]).abs(), lessThanOrEqualTo(1), reason: '$op on $rgb');
            }
          }
        }
      }
      // The alpha row leaves alpha as it is.
      expect(colorMatrixOf(const ColorOp(ColorOpKind.sepia, 0.3)).sublist(15), [0, 0, 0, 1, 0]);
    });

    test("lays the picture out as the website's cropper does: fitted when larger, never enlarged", () {
      const stage = Size(411.4, 200);
      // A photo wider than the stage's shape fills its width; a taller one its height.
      expect(
        mediaSizeOf(2400, 1600, stage),
        const MediaSize(width: 300, height: 200, naturalWidth: 2400, naturalHeight: 1600),
      );
      final wide = mediaSizeOf(2400, 400, stage);
      expect(wide.width, closeTo(411.4, 1e-9));
      expect(wide.height, closeTo(411.4 / 6, 1e-9));
      // A small logo stays its own size.
      expect(
        mediaSizeOf(120, 90, stage),
        const MediaSize(width: 120, height: 90, naturalWidth: 120, naturalHeight: 90),
      );
    });
  });
}
