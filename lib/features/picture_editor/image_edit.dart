/// The picture editor's model (GROUPS.md §2.19, §4.6; decision 15): a line-for-line port of the website's
/// `frontend/src/lib/imageEdit.ts`, the same names in Dart case and **the same numbers**, so what the member sees in
/// the editor is what is saved, as on the website.
///
/// An edit is a frame laid over the picture (zoomed, turned a quarter at a time and straightened by a few degrees,
/// mirrored either way), one of seven filters, and four adjustments. The editor previews it
/// (`picture_editor_screen.dart`); `image_render.dart` turns the same numbers into the file that is uploaded.
///
/// Everything here is pure and takes plain numbers, so it is tested without a picture (`test/image_edit_test.dart`,
/// every case of the website's `imageEdit.spec.ts`). Where the website hands the browser CSS (the preview's transform,
/// filters and vignette), the port hands Flutter the same steps ([cropperTransform], [colorMatrixOf],
/// [vignetteBackground]).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';
import 'package:flutter/rendering.dart' show Matrix4;

/// The picture as the cropper shows it: its size on screen at zoom 1, and its own size (in pixels).
@immutable
class MediaSize {
  const MediaSize({required this.width, required this.height, required this.naturalWidth, required this.naturalHeight});

  final double width;
  final double height;
  final double naturalWidth;
  final double naturalHeight;

  /// Its size on screen at zoom 1.
  Size get size => Size(width, height);

  @override
  bool operator ==(Object other) =>
      other is MediaSize &&
      other.width == width &&
      other.height == height &&
      other.naturalWidth == naturalWidth &&
      other.naturalHeight == naturalHeight;

  @override
  int get hashCode => Object.hash(width, height, naturalWidth, naturalHeight);

  @override
  String toString() => 'MediaSize($width x $height of $naturalWidth x $naturalHeight)';
}

/// A region in pixels.
@immutable
class PixelArea {
  const PixelArea({required this.x, required this.y, required this.width, required this.height});

  final double x;
  final double y;
  final double width;
  final double height;

  @override
  bool operator ==(Object other) =>
      other is PixelArea && other.x == x && other.y == y && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(x, y, width, height);

  @override
  String toString() => 'PixelArea(x: $x, y: $y, width: $width, height: $height)';
}

double _toRadians(double degrees) => (degrees * math.pi) / 180;
double _clamp(double value, double min, double max) => math.min(max, math.max(min, value));

/// JavaScript's `value || 0`: no negative zero (and no NaN), so a still picture reads as {0, 0}.
double _noNegativeZero(double value) => value == 0 || value.isNaN ? 0 : value;

// ---- The frame ------------------------------------------------------------------------------------------------------

/// The box a picture of this size fills when turned by [degrees].
Size rotatedSize(double width, double height, double degrees) {
  final r = _toRadians(degrees);
  final c = math.cos(r).abs();
  final s = math.sin(r).abs();
  return Size(c * width + s * height, s * width + c * height);
}

/// The frame's size on screen: as large as the turned picture and the editor allow, in the shape asked for. It
/// follows the quarter turns only, never the straightening, so the frame stays still while the picture is
/// straightened.
Size frameSize(Size media, Size container, double aspect, double quarterDegrees) {
  final turned = rotatedSize(media.width, media.height, quarterDegrees);
  final width = math.min(turned.width, container.width);
  final height = math.min(turned.height, container.height);
  return width > height * aspect ? Size(height * aspect, height) : Size(width, width / aspect);
}

/// The angle the picture's outline stands at on screen. A mirror turns a straightened outline the other way, so with
/// one mirror on it is the rotation's opposite; with both, a half turn, which a rectangle does not see.
double outlineDegrees(double rotation, bool flipH, bool flipV) => flipH != flipV ? -rotation : rotation;

/// The least zoom at which the turned picture still covers the whole frame: straightening a picture opens empty
/// corners unless it is enlarged, so the zoom never goes below this.
double minZoomFor(Size media, Size frame, double degrees) {
  final r = _toRadians(degrees);
  final c = math.cos(r).abs();
  final s = math.sin(r).abs();
  if (media.width <= 0 || media.height <= 0) return 1;
  return math.max(
    1,
    math.max((frame.width * c + frame.height * s) / media.width, (frame.width * s + frame.height * c) / media.height),
  );
}

/// Keeps the frame inside the picture. [offset] is how far the picture has been moved from the centre (the
/// cropper's `crop`); the answer is the nearest offset at which no part of the frame falls off the turned picture.
Offset clampOffset(Offset offset, Size media, Size frame, double zoom, double degrees) {
  final r = _toRadians(degrees);
  final cos = math.cos(r);
  final sin = math.sin(r);
  final c = cos.abs();
  final s = sin.abs();
  // Half the frame, measured along the picture's own (unturned) sides.
  final halfU = (frame.width / 2) * c + (frame.height / 2) * s;
  final halfV = (frame.width / 2) * s + (frame.height / 2) * c;
  final maxU = math.max(0.0, (media.width * zoom) / 2 - halfU);
  final maxV = math.max(0.0, (media.height * zoom) / 2 - halfV);
  // The frame's centre seen from the picture's centre, in the picture's own axes.
  final dx = -offset.dx;
  final dy = -offset.dy;
  final u = _clamp(cos * dx + sin * dy, -maxU, maxU);
  final v = _clamp(-sin * dx + cos * dy, -maxV, maxV);
  final x = -(cos * u - sin * v);
  final y = -(sin * u + cos * v);
  return Offset(_noNegativeZero(x), _noNegativeZero(y));
}

/// The part of the turned picture under the frame, in the picture's own pixels, measured in the box the turned
/// picture fills (what `renderEdit` draws into).
PixelArea editArea(Offset offset, double zoom, MediaSize media, Size frame, double rotation) {
  final box = rotatedSize(media.naturalWidth, media.naturalHeight, rotation);
  // Screen pixels to the picture's own, at this zoom.
  final k = media.width > 0 ? media.naturalWidth / media.width / zoom : 1.0;
  final width = frame.width * k;
  final height = frame.height * k;
  return PixelArea(
    x: box.width / 2 - offset.dx * k - width / 2,
    y: box.height / 2 - offset.dy * k - height / 2,
    width: width,
    height: height,
  );
}

/// The transform that shows the edit, the same steps `renderEdit` draws: move, mirror, turn, zoom (the website's CSS
/// `translate(…) scale(±1, ±1) rotate(…deg) scale(zoom)`), applied about the picture's centre.
Matrix4 cropperTransform(Offset offset, double zoom, double rotation, bool flipH, bool flipV) => Matrix4.identity()
  ..translateByDouble(offset.dx, offset.dy, 0, 1)
  ..scaleByDouble(flipH ? -1 : 1, flipV ? -1 : 1, 1, 1)
  ..rotateZ(_toRadians(rotation))
  ..scaleByDouble(zoom, zoom, 1, 1);

/// The picture's size on the stage at zoom 1, as the website's cropper (react-easy-crop, `objectFit="contain"`) lays
/// it out: a picture larger than the stage either way is fitted inside it; a smaller one is shown at its own size
/// (one of its pixels to one logical pixel), never enlarged.
MediaSize mediaSizeOf(double naturalWidth, double naturalHeight, Size stage) {
  final scaledDown = naturalWidth > stage.width || naturalHeight > stage.height;
  if (!scaledDown || naturalWidth <= 0 || naturalHeight <= 0 || stage.isEmpty) {
    return MediaSize(
      width: naturalWidth,
      height: naturalHeight,
      naturalWidth: naturalWidth,
      naturalHeight: naturalHeight,
    );
  }
  final stageAspect = stage.width / stage.height;
  final mediaAspect = naturalWidth / naturalHeight;
  return stageAspect > mediaAspect
      ? MediaSize(
          width: stage.height * mediaAspect,
          height: stage.height,
          naturalWidth: naturalWidth,
          naturalHeight: naturalHeight,
        )
      : MediaSize(
          width: stage.width,
          height: stage.width / mediaAspect,
          naturalWidth: naturalWidth,
          naturalHeight: naturalHeight,
        );
}

// ---- The editor's settings ------------------------------------------------------------------------------------------

/// What the member has set on the Crop tab. The turns are the picture's own (what [cropperTransform] and `renderEdit`
/// apply); the mirrors act on the screen, after the turn. [offset] is where the picture was moved to, in screen pixels
/// from the frame's centre.
@immutable
class EditorView {
  const EditorView({
    this.offset = Offset.zero,
    this.zoom = 1,
    this.quarter = 0,
    this.straighten = 0,
    this.flipH = false,
    this.flipV = false,
  });

  final Offset offset;

  /// The zoom the member chose; straightening may show more ([layoutView]).
  final double zoom;

  /// Quarter turns: 0, 90, 180 or 270.
  final double quarter;

  /// Degrees, from −[straightenMax] to [straightenMax].
  final double straighten;
  final bool flipH;
  final bool flipV;

  EditorView copyWith({Offset? offset, double? zoom, double? quarter, double? straighten, bool? flipH, bool? flipV}) =>
      EditorView(
        offset: offset ?? this.offset,
        zoom: zoom ?? this.zoom,
        quarter: quarter ?? this.quarter,
        straighten: straighten ?? this.straighten,
        flipH: flipH ?? this.flipH,
        flipV: flipV ?? this.flipV,
      );

  @override
  bool operator ==(Object other) =>
      other is EditorView &&
      other.offset == offset &&
      other.zoom == zoom &&
      other.quarter == quarter &&
      other.straighten == straighten &&
      other.flipH == flipH &&
      other.flipV == flipV;

  @override
  int get hashCode => Object.hash(offset, zoom, quarter, straighten, flipH, flipV);

  @override
  String toString() =>
      'EditorView(offset: $offset, zoom: $zoom, quarter: $quarter, straighten: $straighten, '
      'flipH: $flipH, flipV: $flipV)';
}

/// A new edit: centred, zoom 1, upright, not mirrored (`START_VIEW`).
const startView = EditorView();

/// The most the member may zoom in, unless straightening already needs more.
const maxZoom = 4.0;

/// How far Straighten turns the picture either way.
const straightenMax = 45.0;

/// What the editor shows for an [EditorView] on a stage of some size ([layoutView]).
@immutable
class ViewLayout {
  const ViewLayout({
    required this.rotation,
    required this.frame,
    required this.zoom,
    required this.minZoom,
    required this.maxZoom,
    required this.offset,
  });

  /// The picture's whole turn, in degrees.
  final double rotation;

  /// Unknown until the picture and the stage have been measured.
  final Size? frame;
  final double zoom;
  final double minZoom;
  final double maxZoom;
  final Offset offset;
}

/// What the editor shows for these settings on a stage of this size: the frame (as large as fits, [margin] clear of
/// the stage's edges), the zoom held between the least that covers the frame and the most allowed, and the picture
/// held so the frame never leaves it. The member's own zoom is kept, so straightening back undoes the zoom
/// straightening needed.
ViewLayout layoutView(EditorView view, MediaSize? media, Size? stage, double aspect, {double margin = 0}) {
  final rotation = view.quarter + view.straighten;
  if (media == null || stage == null || media.width <= 0 || media.height <= 0) {
    return ViewLayout(
      rotation: rotation,
      frame: null,
      zoom: _clamp(view.zoom, 1, maxZoom),
      minZoom: 1,
      maxZoom: maxZoom,
      offset: view.offset,
    );
  }
  final room = Size(math.max(1, stage.width - 2 * margin), math.max(1, stage.height - 2 * margin));
  final frame = frameSize(media.size, room, aspect, view.quarter);
  final minZoom = minZoomFor(media.size, frame, rotation);
  final most = math.max(maxZoom, minZoom * 2);
  final zoom = _clamp(view.zoom, minZoom, most);
  final offset = clampOffset(view.offset, media.size, frame, zoom, outlineDegrees(rotation, view.flipH, view.flipV));
  return ViewLayout(rotation: rotation, frame: frame, zoom: zoom, minZoom: minZoom, maxZoom: most, offset: offset);
}

/// −1 while exactly one mirror is on: a turn of the picture then reads the other way on screen.
double _mirrorSign(EditorView view) => view.flipH != view.flipV ? -1 : 1;

/// Turns the picture a quarter on screen, about the frame's centre, so the part in the frame stays in it.
EditorView turnView(EditorView view, bool clockwise) {
  final step = (clockwise ? 90 : -90) * _mirrorSign(view);
  final x = view.offset.dx;
  final y = view.offset.dy;
  final offset = clockwise ? Offset(_noNegativeZero(-y), x) : Offset(y, _noNegativeZero(-x));
  return view.copyWith(quarter: (((view.quarter + step) % 360) + 360) % 360, offset: offset);
}

/// Which way a mirror acts on the screen.
enum FlipAxis { horizontal, vertical }

/// Mirrors what is on screen, about the frame's centre. The turn is left as it is, so the picture mirrors and nothing
/// else.
EditorView flipView(EditorView view, FlipAxis axis) => switch (axis) {
  FlipAxis.horizontal => view.copyWith(
    flipH: !view.flipH,
    offset: Offset(_noNegativeZero(-view.offset.dx), view.offset.dy),
  ),
  FlipAxis.vertical => view.copyWith(
    flipV: !view.flipV,
    offset: Offset(view.offset.dx, _noNegativeZero(-view.offset.dy)),
  ),
};

/// The straightening as the screen shows it: above 0 is clockwise, whichever mirrors are on.
double screenStraighten(EditorView view) => _noNegativeZero(_mirrorSign(view) * view.straighten);

/// Straightens to [degrees] on screen, about the frame's centre.
EditorView straightenView(EditorView view, double degrees) {
  final target = _clamp(degrees, -straightenMax, straightenMax);
  final turn = _toRadians(target - screenStraighten(view));
  final c = math.cos(turn);
  final s = math.sin(turn);
  final x = view.offset.dx;
  final y = view.offset.dy;
  return view.copyWith(
    straighten: _noNegativeZero(_mirrorSign(view) * target),
    offset: Offset(c * x - s * y, s * x + c * y),
  );
}

// ---- Colour ---------------------------------------------------------------------------------------------------------

/// One step of colour, as CSS's filter functions define it.
enum ColorOpKind { brightness, contrast, saturate, grayscale, sepia }

/// One colour step. Amounts are CSS's: 1 changes nothing for the first three.
@immutable
class ColorOp {
  const ColorOp(this.kind, this.amount);

  final ColorOpKind kind;
  final double amount;

  @override
  bool operator ==(Object other) => other is ColorOp && other.kind == kind && other.amount == amount;

  @override
  int get hashCode => Object.hash(kind, amount);

  @override
  String toString() => '${kind.name}($amount)';
}

/// The filters, in the order the editor offers them (`IMAGE_FILTERS`).
enum ImageFilterId { original, studio, spotlight, prime, classic, edge, luminate }

/// What a filter does: its colour steps, and darker corners from 0 to 1.
@immutable
class FilterRecipe {
  const FilterRecipe({this.ops = const [], this.vignette});

  final List<ColorOp> ops;
  final double? vignette;
}

/// What each filter does. ICR's own recipes (`FILTER_RECIPES`).
const filterRecipes = <ImageFilterId, FilterRecipe>{
  ImageFilterId.original: FilterRecipe(),
  // Warm and soft.
  ImageFilterId.studio: FilterRecipe(
    ops: [ColorOp(ColorOpKind.sepia, 0.3), ColorOp(ColorOpKind.brightness, 1.08), ColorOp(ColorOpKind.contrast, 0.92)],
  ),
  // A lit centre: more contrast, darker corners.
  ImageFilterId.spotlight: FilterRecipe(
    ops: [ColorOp(ColorOpKind.contrast, 1.15), ColorOp(ColorOpKind.brightness, 1.06)],
    vignette: 0.45,
  ),
  // Muted colour, crisp.
  ImageFilterId.prime: FilterRecipe(
    ops: [
      ColorOp(ColorOpKind.saturate, 0.55),
      ColorOp(ColorOpKind.contrast, 1.12),
      ColorOp(ColorOpKind.brightness, 0.97),
    ],
  ),
  // Black and white.
  ImageFilterId.classic: FilterRecipe(ops: [ColorOp(ColorOpKind.grayscale, 1), ColorOp(ColorOpKind.contrast, 1.12)]),
  // Strong contrast and colour.
  ImageFilterId.edge: FilterRecipe(
    ops: [
      ColorOp(ColorOpKind.contrast, 1.35),
      ColorOp(ColorOpKind.saturate, 1.3),
      ColorOp(ColorOpKind.brightness, 0.96),
    ],
  ),
  // Bright and lively.
  ImageFilterId.luminate: FilterRecipe(
    ops: [
      ColorOp(ColorOpKind.brightness, 1.14),
      ColorOp(ColorOpKind.saturate, 1.2),
      ColorOp(ColorOpKind.contrast, 1.04),
    ],
  ),
};

/// The member's own adjustments (`IMAGE_ADJUSTMENTS`), in the order the editor offers them.
enum ImageAdjustment { brightness, contrast, saturation, vignette }

/// The member's own adjustments, each from [adjustmentMin] to [adjustmentMax], 0 changing nothing.
@immutable
class ImageAdjustments {
  const ImageAdjustments({this.brightness = 0, this.contrast = 0, this.saturation = 0, this.vignette = 0});

  final double brightness;
  final double contrast;
  final double saturation;
  final double vignette;

  /// The value of one adjustment.
  double of(ImageAdjustment adjustment) => switch (adjustment) {
    ImageAdjustment.brightness => brightness,
    ImageAdjustment.contrast => contrast,
    ImageAdjustment.saturation => saturation,
    ImageAdjustment.vignette => vignette,
  };

  /// These adjustments with [adjustment] set to [value] (`{ ...adjust, [key]: value }`).
  ImageAdjustments withValue(ImageAdjustment adjustment, double value) => ImageAdjustments(
    brightness: adjustment == ImageAdjustment.brightness ? value : brightness,
    contrast: adjustment == ImageAdjustment.contrast ? value : contrast,
    saturation: adjustment == ImageAdjustment.saturation ? value : saturation,
    vignette: adjustment == ImageAdjustment.vignette ? value : vignette,
  );

  @override
  bool operator ==(Object other) =>
      other is ImageAdjustments &&
      other.brightness == brightness &&
      other.contrast == contrast &&
      other.saturation == saturation &&
      other.vignette == vignette;

  @override
  int get hashCode => Object.hash(brightness, contrast, saturation, vignette);
}

/// No adjustment at all (`NO_ADJUSTMENTS`).
const noAdjustments = ImageAdjustments();
const adjustmentMin = -100.0;
const adjustmentMax = 100.0;

/// The colour steps an edit applies, in order: the filter's, then the member's own.
List<ColorOp> colorOps(ImageFilterId filter, ImageAdjustments adjust) {
  final ops = [...filterRecipes[filter]!.ops];
  // Brightness and contrast reach half and one and a half times; saturation from none to double.
  if (adjust.brightness != 0) ops.add(ColorOp(ColorOpKind.brightness, 1 + adjust.brightness / 200));
  if (adjust.contrast != 0) ops.add(ColorOp(ColorOpKind.contrast, 1 + adjust.contrast / 200));
  if (adjust.saturation != 0) ops.add(ColorOp(ColorOpKind.saturate, 1 + adjust.saturation / 100));
  return ops;
}

/// How dark (above 0) or light (below 0) the corners go, from −1 to 1: the filter's and the member's together.
double vignetteOf(ImageFilterId filter, ImageAdjustments adjust) =>
    _clamp((filterRecipes[filter]!.vignette ?? 0) + adjust.vignette / 100, -1, 1);

double _roundTo(double value, [int places = 3]) {
  final scale = math.pow(10, places);
  // JavaScript's Math.round: halves go up.
  return (value * scale + 0.5).floorToDouble() / scale;
}

/// A number as JavaScript writes it in a string: `1`, `0.3`, `1.08`.
String _jsNumber(double value) => value == value.roundToDouble() ? value.toInt().toString() : value.toString();

/// The colour steps as the website's CSS `filter` writes them: "none", or "sepia(0.3) brightness(1.08) …". The
/// preview draws the same steps one [ColorFilter] each ([colorMatrixOf]); this names them (an edit's description).
String cssFilter(List<ColorOp> ops) =>
    ops.isEmpty ? 'none' : ops.map((op) => '${op.kind.name}(${_jsNumber(_roundTo(op.amount))})').join(' ');

/// Where the vignette starts, as a share of the way from the centre to a corner, and how opaque it gets there.
const vignetteStart = 0.45;
const vignetteMaxAlpha = 0.8;

/// The vignette as the preview lays it over the frame, the same curve [applyVignette] draws: black (above 0) or white
/// (below 0) from clear at [vignetteStart] of the way to a corner to `|strength| × 0.8` at the corner, along an
/// ellipse through the frame's corners (the website's CSS `radial-gradient(ellipse farthest-corner at center, …)`).
/// Null for none.
RadialGradient? vignetteBackground(double strength) {
  if (strength == 0) return null;
  final alpha = _roundTo(strength.abs() * vignetteMaxAlpha);
  final rgb = strength > 0 ? 0 : 255;
  return RadialGradient(
    // A fraction of the box's shorter side; [_FarthestCornerEllipse] stretches it along the longer one.
    radius: math.sqrt1_2,
    colors: [Color.fromRGBO(rgb, rgb, rgb, 0), Color.fromRGBO(rgb, rgb, rgb, alpha)],
    stops: const [vignetteStart, 1],
    transform: const _FarthestCornerEllipse(),
  );
}

/// Stretches a centred circle into the ellipse with the box's own proportions, so a radius of √½ of the shorter side
/// reaches every corner (CSS's `ellipse farthest-corner`).
class _FarthestCornerEllipse extends GradientTransform {
  const _FarthestCornerEllipse();

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final shorter = math.min(bounds.width, bounds.height);
    if (shorter <= 0) return Matrix4.identity();
    final centre = bounds.center;
    return Matrix4.identity()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..scaleByDouble(bounds.width / shorter, bounds.height / shorter, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
  }

  @override
  bool operator ==(Object other) => other is _FarthestCornerEllipse;

  @override
  int get hashCode => (_FarthestCornerEllipse).hashCode;
}

/// The 3×3 colour matrix of saturate, grayscale or sepia, as the Filter Effects spec writes them (row-major).
List<double> matrixOf(ColorOpKind kind, double amount) {
  if (kind == ColorOpKind.saturate) {
    final s = amount;
    return [
      0.213 + 0.787 * s, 0.715 - 0.715 * s, 0.072 - 0.072 * s, //
      0.213 - 0.213 * s, 0.715 + 0.285 * s, 0.072 - 0.072 * s, //
      0.213 - 0.213 * s, 0.715 - 0.715 * s, 0.072 + 0.928 * s,
    ];
  }
  final a = 1 - _clamp(amount, 0, 1);
  if (kind == ColorOpKind.grayscale) {
    return [
      0.2126 + 0.7874 * a, 0.7152 - 0.7152 * a, 0.0722 - 0.0722 * a, //
      0.2126 - 0.2126 * a, 0.7152 + 0.2848 * a, 0.0722 - 0.0722 * a, //
      0.2126 - 0.2126 * a, 0.7152 - 0.7152 * a, 0.0722 + 0.9278 * a,
    ];
  }
  if (kind == ColorOpKind.sepia) {
    return [
      0.393 + 0.607 * a, 0.769 - 0.769 * a, 0.189 - 0.189 * a, //
      0.349 - 0.349 * a, 0.686 + 0.314 * a, 0.168 - 0.168 * a, //
      0.272 - 0.272 * a, 0.534 - 0.534 * a, 0.131 + 0.869 * a,
    ];
  }
  throw ArgumentError.value(kind, 'kind', 'brightness and contrast are lines, not matrices');
}

/// One colour step as the preview's `ColorFilter.matrix` (4 × 5, row-major, the last column in 0–255): a line for
/// brightness and contrast, [matrixOf] for the rest. Each step is a layer of its own, which holds its colours to 0–1
/// as CSS does between filter functions.
List<double> colorMatrixOf(ColorOp op) {
  final ColorOp(:kind, :amount) = op;
  if (kind == ColorOpKind.brightness || kind == ColorOpKind.contrast) {
    final slope = amount;
    final intercept = kind == ColorOpKind.contrast ? (0.5 - 0.5 * amount) * 255 : 0.0;
    return [
      slope, 0, 0, 0, intercept, //
      0, slope, 0, 0, intercept, //
      0, 0, slope, 0, intercept, //
      0, 0, 0, 1, 0,
    ];
  }
  final m = matrixOf(kind, amount);
  return [
    m[0], m[1], m[2], 0, 0, //
    m[3], m[4], m[5], 0, 0, //
    m[6], m[7], m[8], 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

double _unit(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// A number stored into a byte as a `Uint8ClampedArray` stores it (ECMAScript's ToUint8Clamp): held to 0–255, then
/// rounded to the nearest whole, a half to the even one.
int _byte(double value) {
  if (value.isNaN || value <= 0) return 0;
  if (value >= 255) return 255;
  final f = value.floor();
  final rest = value - f;
  if (rest > 0.5) return f + 1;
  if (rest < 0.5) return f;
  return f.isOdd ? f + 1 : f;
}

/// Apply the colour steps to RGBA pixels (straight alpha) in place, one after another and each held to 0–1, as CSS
/// applies a list of filter functions. Alpha is untouched.
void applyColorOps(Uint8List data, List<ColorOp> ops) {
  if (ops.isEmpty) return;
  // One colour step ready to run: a straight line for brightness and contrast, a matrix for the rest.
  final steps = [
    for (final op in ops)
      switch (op.kind) {
        ColorOpKind.brightness => (line: true, slope: op.amount, intercept: 0.0, matrix: const <double>[]),
        ColorOpKind.contrast => (
          line: true,
          slope: op.amount,
          intercept: 0.5 - 0.5 * op.amount,
          matrix: const <double>[],
        ),
        _ => (line: false, slope: 0.0, intercept: 0.0, matrix: matrixOf(op.kind, op.amount)),
      },
  ];
  for (var i = 0; i + 3 < data.length; i += 4) {
    var r = data[i] / 255;
    var g = data[i + 1] / 255;
    var b = data[i + 2] / 255;
    for (final step in steps) {
      if (!step.line) {
        final m = step.matrix;
        final nr = m[0] * r + m[1] * g + m[2] * b;
        final ng = m[3] * r + m[4] * g + m[5] * b;
        final nb = m[6] * r + m[7] * g + m[8] * b;
        r = _unit(nr);
        g = _unit(ng);
        b = _unit(nb);
      } else {
        r = _unit(r * step.slope + step.intercept);
        g = _unit(g * step.slope + step.intercept);
        b = _unit(b * step.slope + step.intercept);
      }
    }
    data[i] = _byte(r * 255);
    data[i + 1] = _byte(g * 255);
    data[i + 2] = _byte(b * 255);
  }
}

/// Darken (above 0) or lighten (below 0) the corners of RGBA pixels in place, along the same ellipse as
/// [vignetteBackground]: nothing up to [vignetteStart] of the way to a corner, then rising evenly to the corner.
void applyVignette(Uint8List data, int width, int height, double strength) {
  if (strength == 0 || width <= 0 || height <= 0) return;
  final target = strength > 0 ? 0 : 255;
  final most = _clamp(strength, -1, 1).abs() * vignetteMaxAlpha;
  final halfW = width / 2;
  final halfH = height / 2;
  for (var y = 0; y < height; y++) {
    final ny = (y + 0.5 - halfH) / halfH;
    for (var x = 0; x < width; x++) {
      final nx = (x + 0.5 - halfW) / halfW;
      final reach = math.sqrt(nx * nx + ny * ny) / math.sqrt2;
      final t = (reach - vignetteStart) / (1 - vignetteStart);
      if (t <= 0) continue;
      final a = most * (t > 1 ? 1 : t);
      final i = (y * width + x) * 4;
      data[i] = _byte(data[i] * (1 - a) + target * a);
      data[i + 1] = _byte(data[i + 1] * (1 - a) + target * a);
      data[i + 2] = _byte(data[i + 2] * (1 - a) + target * a);
    }
  }
}

// ---- The file -------------------------------------------------------------------------------------------------------

/// Everything an edit is, in the picture's own pixels.
@immutable
class ImageEdit {
  const ImageEdit({
    required this.area,
    required this.rotation,
    this.flipH = false,
    this.flipV = false,
    this.filter = ImageFilterId.original,
    this.adjust = noAdjustments,
  });

  /// The frame, in the box the turned picture fills ([editArea]).
  final PixelArea area;

  /// Degrees, clockwise: the quarter turns and the straightening together.
  final double rotation;
  final bool flipH;
  final bool flipV;
  final ImageFilterId filter;
  final ImageAdjustments adjust;

  @override
  String toString() =>
      'ImageEdit($area, rotation: $rotation, flipH: $flipH, flipV: $flipV, '
      'filter: ${cssFilter(colorOps(filter, adjust))}, vignette: ${vignetteOf(filter, adjust)})';
}

final _editableType = RegExp(r'^image/(png|jpe?g|webp)$', caseSensitive: false);

/// Types the editor takes: a GIF would lose its animation, an SVG its vectors.
bool isEditableImage(String type) => _editableType.hasMatch(type);

bool _ascii(Uint8List bytes, int from, String text) {
  if (bytes.length < from + text.length) return false;
  for (var i = 0; i < text.length; i++) {
    if (bytes[from + i] != text.codeUnitAt(i)) return false;
  }
  return true;
}

/// The type a picture's first bytes say it is (PNG, JPEG or WebP; null for anything else), whatever its name or the
/// server called it.
String? sniffImageType(Uint8List head) {
  if (head.length >= 8 &&
      _ascii(head, 1, 'PNG') &&
      head[0] == 0x89 &&
      head[4] == 0x0d &&
      head[5] == 0x0a &&
      head[6] == 0x1a &&
      head[7] == 0x0a) {
    return 'image/png';
  }
  if (head.length >= 3 && head[0] == 0xff && head[1] == 0xd8 && head[2] == 0xff) return 'image/jpeg';
  if (head.length >= 12 && _ascii(head, 0, 'RIFF') && _ascii(head, 8, 'WEBP')) return 'image/webp';
  return null;
}
