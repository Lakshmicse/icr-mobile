import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../timeline/look/li_group_kit.dart';
import '../timeline/look/li_icons.dart';
import '../timeline/look/li_look.dart';
import 'image_edit.dart';
import 'image_render.dart';
import 'picture_frame.dart';

/// Asks the phone for another picture's bytes; null when the member backs out.
typedef PictureBytesPicker = Future<Uint8List?> Function();

/// The phone's picture chooser (the system photo picker on Android and iOS), for "Change photo".
Future<Uint8List?> pickPictureBytes() async {
  final file = await FilePicker.pickFile(type: FileType.image);
  return file == null ? null : await file.readAsBytes();
}

/// The picture editor (GROUPS.md §2.19; decisions 15 and 69; every upload since 24 Dec 2026): the website's "Edit
/// logo" / "Edit banner image" / "Edit photo" (`components/forms/ImageEditorDialog.tsx`) on its own page. The member
/// fits [source] to [frame] (zoom, straighten, quarter turns, mirrors), picks one of seven filters and sets brightness,
/// contrast, saturation and vignette; Apply answers the PNG to upload (at most [PictureFrame.maxWidth] wide), drawn by
/// the same numbers the preview shows (`image_edit.dart`, `image_render.dart`). Back, the close X and the phone's back
/// answer null.
///
/// It opens on the app's top navigator, over any sheet and the tab bar. "Change photo" asks [pickAnother] (the phone's
/// chooser when none is given); a picture the editor cannot redraw (not PNG, JPEG or WebP) is refused with the
/// website's words.
Future<Uint8List?> openPictureEditor(
  BuildContext context, {
  required Uint8List source,
  required String fileName,
  required PictureFrame frame,
  PictureBytesPicker? pickAnother,
}) => Navigator.of(context, rootNavigator: true).push<Uint8List>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => PictureEditorScreen(source: source, fileName: fileName, frame: frame, pickAnother: pickAnother),
  ),
);

/// The words of the editor (the website's `forms.ImageEditorDialog`).
abstract final class _Words {
  static const close = 'Close';
  static const tabs = ['Crop', 'Filter', 'Adjust'];
  static const rotateLeft = 'Rotate left';
  static const rotateRight = 'Rotate right';
  static const flipHorizontal = 'Flip horizontally';
  static const flipVertical = 'Flip vertically';
  static const zoom = 'Zoom';
  static const zoomOut = 'Zoom out';
  static const zoomIn = 'Zoom in';
  static const straighten = 'Straighten';
  static String degrees(int value) => '$value°';
  static const filters = {
    ImageFilterId.original: 'Original',
    ImageFilterId.studio: 'Studio',
    ImageFilterId.spotlight: 'Spotlight',
    ImageFilterId.prime: 'Prime',
    ImageFilterId.classic: 'Classic',
    ImageFilterId.edge: 'Edge',
    ImageFilterId.luminate: 'Luminate',
  };
  static const adjustments = {
    ImageAdjustment.brightness: 'Brightness',
    ImageAdjustment.contrast: 'Contrast',
    ImageAdjustment.saturation: 'Saturation',
    ImageAdjustment.vignette: 'Vignette',
  };
  static const opening = 'Opening the picture…';
  static const openFailed = 'This picture could not be opened. Choose another with Change photo.';
  static const wrongType = 'Choose a PNG, JPEG or WebP picture.';
  static const failed = 'This picture could not be saved. Try again, or choose another.';
  static const changePhoto = 'Change photo';
  static const apply = 'Apply';
  static const applying = 'Applying…';
}

/// What went wrong, in the website's three sentences.
enum _Problem { open, type, failed }

/// The editor's page. Open it with [openPictureEditor].
class PictureEditorScreen extends StatefulWidget {
  const PictureEditorScreen({
    super.key,
    required this.source,
    required this.fileName,
    required this.frame,
    this.pickAnother,
  });

  final Uint8List source;
  final String fileName;

  /// The place the picture is fitted to: the title, the frame's shape, the widest it is saved, a round frame.
  final PictureFrame frame;

  /// "Change photo"; the phone's picture chooser ([pickPictureBytes]) when null.
  final PictureBytesPicker? pickAnother;

  @override
  State<PictureEditorScreen> createState() => _PictureEditorScreenState();
}

class _PictureEditorScreenState extends State<PictureEditorScreen> {
  /// The stage's clearance around the frame on a phone (the website's `margin`).
  static const _margin = 16.0;

  /// One press of − or + beside the zoom (the website's `ZOOM_STEP`).
  static const _zoomStep = 0.1;

  late Uint8List _source = widget.source;
  ui.Image? _image;
  bool _opening = false;
  _Problem? _problem;
  bool _busy = false;
  int _tab = 0;
  EditorView _view = startView;
  ImageFilterId _filter = ImageFilterId.original;
  ImageAdjustments _adjust = noAdjustments;

  /// The stage as last laid out (what a drag and the tools fit the picture to).
  Size? _stage;

  /// The zoom when a pinch began.
  double _pinchZoom = 1;

  /// Drops an older picture's answer when another was asked for since.
  int _reading = 0;

  /// The frame's shape: the frame's own, or the picture's for [PictureFrame.ownShape].
  double get _aspect {
    if (!widget.frame.followsPicture) return widget.frame.aspect;
    final image = _image;
    return image == null || image.height == 0 ? 1 : image.width / image.height;
  }

  int get _maxWidth => widget.frame.maxWidth;

  @override
  void initState() {
    super.initState();
    if (_editable(widget.source)) {
      _opening = true;
      unawaited(_decode(widget.source));
    } else {
      // A file named as another kind of picture (a GIF, a HEIC) is the wrong type; one that says it is a PNG, JPEG or
      // WebP but is not could not be opened.
      _problem = _namedAsEditable(widget.fileName) ? _Problem.open : _Problem.type;
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  static bool _editable(Uint8List bytes) => isEditableImage(sniffImageType(bytes) ?? '');

  static bool _namedAsEditable(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0) return true;
    return const {'png', 'jpg', 'jpeg', 'webp'}.contains(name.substring(dot + 1).toLowerCase());
  }

  /// [bytes] decoded and shown; a new picture starts a new edit.
  Future<void> _decode(Uint8List bytes) async {
    final reading = ++_reading;
    try {
      final image = await decodeEditSource(bytes);
      if (!mounted || reading != _reading) {
        image.dispose();
        return;
      }
      setState(() {
        _image?.dispose();
        _image = image;
        _source = bytes;
        _view = startView;
        _filter = ImageFilterId.original;
        _adjust = noAdjustments;
        _opening = false;
        _problem = null;
      });
    } catch (_) {
      if (!mounted || reading != _reading) return;
      setState(() {
        _opening = false;
        _problem = _Problem.open;
      });
    }
  }

  Future<void> _changePhoto() async {
    if (_busy) return;
    final picked = await (widget.pickAnother ?? pickPictureBytes)();
    if (picked == null || !mounted) return;
    if (!_editable(picked)) {
      setState(() => _problem = _Problem.type);
      return;
    }
    setState(() {
      _problem = null;
      _opening = _image == null;
    });
    await _decode(picked);
  }

  MediaSize? _mediaOn(Size stage) {
    final image = _image;
    if (image == null) return null;
    return mediaSizeOf(image.width.toDouble(), image.height.toDouble(), stage);
  }

  ViewLayout _layout(EditorView view) {
    final stage = _stage;
    return layoutView(view, stage == null ? null : _mediaOn(stage), stage, _aspect, margin: _margin);
  }

  /// A setting is stored as it is shown, so the picture never rests off the frame (the website's `fitted`).
  void _change(EditorView Function(EditorView view) step) {
    setState(() {
      final next = step(_view);
      _view = next.copyWith(offset: _layout(next).offset);
    });
  }

  void _leave() {
    if (_busy) return;
    Navigator.of(context).maybePop();
  }

  Future<void> _apply() async {
    final image = _image;
    final stage = _stage;
    if (image == null || stage == null || _busy) return;
    final media = _mediaOn(stage)!;
    final shown = _layout(_view);
    final frame = shown.frame;
    if (frame == null) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final edit = ImageEdit(
        area: editArea(shown.offset, shown.zoom, media, frame, shown.rotation),
        rotation: shown.rotation,
        flipH: _view.flipH,
        flipV: _view.flipV,
        filter: _filter,
        adjust: _adjust,
      );
      final png = await renderEditedImage(
        image,
        edit,
        maxWidth: _maxWidth,
        onWhite: sniffImageType(_source) == 'image/jpeg',
      );
      if (!mounted) return;
      Navigator.of(context).pop(png);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = _Problem.failed;
      });
    }
  }

  String? get _problemText => switch (_problem) {
    _Problem.open => _Words.openFailed,
    _Problem.type => _Words.wrongType,
    _Problem.failed => _Words.failed,
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final stageHeight = _aspect >= 2 ? 200.0 : math.min(MediaQuery.sizeOf(context).height * 0.48, 420.0);
    final problem = _problemText;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        key: const ValueKey('image-editor'),
        backgroundColor: LiLook.white,
        appBar: LiToolbar(
          title: widget.frame.title,
          onLeading: _leave,
          leadingKey: const ValueKey('editor-back'),
          actions: [_CloseAction(onTap: _leave)],
        ),
        body: LiToolbarShadow.over(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                key: const ValueKey('editor-stage'),
                height: stageHeight,
                child: LayoutBuilder(builder: (context, box) => _stageView(Size(box.maxWidth, stageHeight))),
              ),
              LiTabRow(
                tabs: _Words.tabs,
                index: _tab,
                onTap: (i) => setState(() => _tab = i),
                tabKeys: const [
                  ValueKey('editor-tab:crop'),
                  ValueKey('editor-tab:filter'),
                  ValueKey('editor-tab:adjust'),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: switch (_tab) {
                    0 => _cropTools(),
                    1 => _filters(),
                    _ => _adjustments(),
                  },
                ),
              ),
              if (problem != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(problem, key: const ValueKey('editor-problem'), style: LiType.formError),
                ),
              const SizedBox(
                height: LiLook.hairline,
                child: ColoredBox(color: LiLook.divider),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 4 + bottom),
                // Each pill keeps its own width, shrunk only when large words would not leave room for both.
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: LiGroupPill(
                          key: const ValueKey('editor-change'),
                          label: _Words.changePhoto,
                          look: LiPillLook.secondary,
                          onTap: _busy ? null : _changePhoto,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: LiGroupPill(
                          key: const ValueKey('editor-apply'),
                          label: _busy ? _Words.applying : _Words.apply,
                          look: LiPillLook.filled,
                          onTap: _image == null || _busy ? null : _apply,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- the stage ----------------------------------------------------------------------------------------------------

  Widget _stageView(Size stage) {
    _stage = stage;
    final image = _image;
    final media = _mediaOn(stage);
    if (image == null || media == null) {
      return ColoredBox(
        color: LiLook.editorStage,
        child: Center(
          child: _opening
              ? Semantics(
                  label: _Words.opening,
                  child: const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFE0E0E0)),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      );
    }
    final shown = layoutView(_view, media, stage, _aspect, margin: _margin);
    final frame = shown.frame!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: (_) => _pinchZoom = shown.zoom,
      onScaleUpdate: (details) => _change((view) {
        final now = _layout(view);
        final pinched = details.pointerCount > 1
            ? (_pinchZoom * details.scale).clamp(now.minZoom, now.maxZoom).toDouble()
            : null;
        return view.copyWith(offset: now.offset + details.focalPointDelta, zoom: pinched);
      }),
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: LiLook.editorStage),
            Center(
              child: Transform(
                alignment: Alignment.center,
                transform: cropperTransform(shown.offset, shown.zoom, shown.rotation, _view.flipH, _view.flipV),
                child: SizedBox(
                  width: media.width,
                  height: media.height,
                  child: _coloured(RawImage(image: image, fit: BoxFit.fill), colorOps(_filter, _adjust)),
                ),
              ),
            ),
            IgnorePointer(
              child: CustomPaint(
                painter: _FramePainter(
                  frame: frame,
                  grid: _tab == 0,
                  vignette: vignetteBackground(vignetteOf(_filter, _adjust)),
                  round: widget.frame.round,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [child] with the colour steps as nested layers, one per step (each holds its colours to 0–1, as CSS does).
  static Widget _coloured(Widget child, List<ColorOp> ops) {
    var out = child;
    for (final op in ops) {
      out = ColorFiltered(colorFilter: ColorFilter.matrix(colorMatrixOf(op)), child: out);
    }
    return out;
  }

  // --- the Crop tab -------------------------------------------------------------------------------------------------

  Widget _cropTools() {
    final shown = _layout(_view);
    final straighten = screenStraighten(_view).clamp(-straightenMax, straightenMax).toDouble();
    final ready = _image != null && shown.frame != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _ToolButton(
              key: const ValueKey('editor-rotate-left'),
              label: _Words.rotateLeft,
              icon: Icons.rotate_90_degrees_ccw_outlined,
              onTap: ready ? () => _change((v) => turnView(v, false)) : null,
            ),
            _ToolButton(
              key: const ValueKey('editor-rotate-right'),
              label: _Words.rotateRight,
              icon: Icons.rotate_90_degrees_cw_outlined,
              onTap: ready ? () => _change((v) => turnView(v, true)) : null,
            ),
            _ToolButton(
              key: const ValueKey('editor-flip-h'),
              label: _Words.flipHorizontal,
              icon: Icons.flip_rounded,
              mirror: true,
              pressed: _view.flipH,
              onTap: ready ? () => _change((v) => flipView(v, FlipAxis.horizontal)) : null,
            ),
            _ToolButton(
              key: const ValueKey('editor-flip-v'),
              label: _Words.flipVertical,
              icon: Icons.flip_rounded,
              mirror: true,
              turned: true,
              pressed: _view.flipV,
              onTap: ready ? () => _change((v) => flipView(v, FlipAxis.vertical)) : null,
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SliderRow(
          label: _Words.zoom,
          start: _StepButton(
            key: const ValueKey('editor-zoom-out'),
            label: _Words.zoomOut,
            icon: Icons.remove_rounded,
            onTap: ready && shown.zoom > shown.minZoom
                ? () => _change((v) => v.copyWith(zoom: math.max(shown.minZoom, shown.zoom - _zoomStep)))
                : null,
          ),
          end: _StepButton(
            key: const ValueKey('editor-zoom-in'),
            label: _Words.zoomIn,
            icon: Icons.add_rounded,
            onTap: ready && shown.zoom < shown.maxZoom
                ? () => _change((v) => v.copyWith(zoom: math.min(shown.maxZoom, shown.zoom + _zoomStep)))
                : null,
          ),
          slider: _EditorSlider(
            key: const ValueKey('editor-zoom'),
            label: _Words.zoom,
            value: shown.zoom,
            min: shown.minZoom,
            max: shown.maxZoom,
            onChanged: ready ? (zoom) => _change((v) => v.copyWith(zoom: zoom)) : null,
          ),
        ),
        const SizedBox(height: 8),
        _SliderRow(
          label: _Words.straighten,
          reading: _Words.degrees(straighten.round()),
          slider: _EditorSlider(
            key: const ValueKey('editor-straighten'),
            label: _Words.straighten,
            value: straighten,
            min: -straightenMax,
            max: straightenMax,
            divisions: (2 * straightenMax).round(),
            centred: true,
            onChanged: ready ? (degrees) => _change((v) => straightenView(v, degrees)) : null,
          ),
        ),
      ],
    );
  }

  // --- the Filter tab -----------------------------------------------------------------------------------------------

  Widget _filters() {
    final image = _image;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final id in ImageFilterId.values) ...[
            if (id != ImageFilterId.values.first) const SizedBox(width: 8),
            _FilterSample(
              key: ValueKey('editor-filter:${id.name}'),
              label: _Words.filters[id]!,
              image: image,
              ops: colorOps(id, noAdjustments),
              vignette: vignetteOf(id, noAdjustments),
              view: _view,
              chosen: id == _filter,
              onTap: () => setState(() => _filter = id),
            ),
          ],
        ],
      ),
    );
  }

  // --- the Adjust tab -----------------------------------------------------------------------------------------------

  Widget _adjustments() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final adjustment in ImageAdjustment.values) ...[
        if (adjustment != ImageAdjustment.values.first) const SizedBox(height: 8),
        _SliderRow(
          label: _Words.adjustments[adjustment]!,
          reading: '${_adjust.of(adjustment).round()}',
          slider: _EditorSlider(
            key: ValueKey('editor-adjust:${adjustment.name}'),
            label: _Words.adjustments[adjustment]!,
            value: _adjust.of(adjustment),
            min: adjustmentMin,
            max: adjustmentMax,
            divisions: (adjustmentMax - adjustmentMin).round(),
            centred: true,
            onChanged: _image == null
                ? null
                : (value) => setState(() => _adjust = _adjust.withValue(adjustment, value.roundToDouble())),
          ),
        ),
      ],
    ],
  );
}

/// The close X at the toolbar's right: a 56 dp box, LinkedIn's 15.6 dp X in #666666.
class _CloseAction extends StatelessWidget {
  const _CloseAction({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: _Words.close,
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      key: const ValueKey('editor-close'),
      onTap: onTap,
      radius: 24,
      child: const SizedBox.square(
        dimension: LiLook.groupToolbar,
        child: Center(
          child: LiIcon(LiGlyph.close, size: LiLook.groupCloseGlyph, color: LiLook.secondary),
        ),
      ),
    ),
  );
}

/// The frame over the stage: the picture outside it dimmed as the website's cropper dims it, the vignette inside it,
/// the 3 × 3 grid (white 30 %) while on Crop, and its 1 dp white outline. A [round] frame (a person's photo, shown in a
/// circle) dims and outlines the circle inside the square instead, as the website's round cropper; the saved picture
/// is still the whole square.
class _FramePainter extends CustomPainter {
  const _FramePainter({required this.frame, required this.grid, required this.vignette, this.round = false});

  final Size frame;
  final bool grid;
  final Gradient? vignette;
  final bool round;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(center: size.center(Offset.zero), width: frame.width, height: frame.height);
    final window = Path();
    if (round) {
      window.addOval(rect);
    } else {
      window.addRect(rect);
    }
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addPath(window, Offset.zero),
      Paint()..color = const Color(0x80000000),
    );
    final shade = vignette;
    if (shade != null) canvas.drawRect(rect, Paint()..shader = shade.createShader(rect));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    if (grid) {
      line.color = const Color(0x4DFFFFFF);
      canvas.save();
      if (round) canvas.clipPath(window);
      for (var i = 1; i < 3; i++) {
        final x = rect.left + rect.width * i / 3;
        final y = rect.top + rect.height * i / 3;
        canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), line);
        canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), line);
      }
      canvas.restore();
    }
    line.color = LiLook.white;
    if (round) {
      canvas.drawOval(rect.deflate(0.5), line);
    } else {
      canvas.drawRect(rect.deflate(0.5), line);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.frame != frame || old.grid != grid || old.vignette != vignette || old.round != round;
}

/// One Crop tool: a 40 dp circle with a 1 dp #404040 outline and a #404040 glyph in a 48 dp touch box; a mirror that
/// is on ([pressed]) is filled #01754F with a white glyph. [turned] stands the glyph on its side (Flip vertically).
class _ToolButton extends StatelessWidget {
  const _ToolButton({
    super.key,
    required this.label,
    required this.icon,
    this.mirror = false,
    this.pressed = false,
    this.turned = false,
    required this.onTap,
  });

  final String label;
  final IconData icon;

  /// A mirror, which reads as pressed while it is on.
  final bool mirror;
  final bool pressed;
  final bool turned;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(icon, size: 20, color: pressed ? LiLook.white : LiLook.icon);
    Widget circle = DecoratedBox(
      decoration: ShapeDecoration(
        color: pressed ? LiLook.green : LiLook.white,
        shape: CircleBorder(side: pressed ? BorderSide.none : const BorderSide(color: LiLook.icon)),
      ),
      child: SizedBox.square(
        dimension: 40,
        child: Center(
          child: turned ? Transform.rotate(angle: math.pi / 2, child: glyph) : glyph,
        ),
      ),
    );
    if (onTap == null) circle = Opacity(opacity: LiLook.groupDisabledOpacity, child: circle);
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      toggled: mirror ? pressed : null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox.square(dimension: 48, child: Center(child: circle)),
      ),
    );
  }
}

/// − or + beside the zoom: a 20 dp #404040 glyph in a 40 dp touch box; #B3B3B3 at either end of the zoom.
class _StepButton extends StatelessWidget {
  const _StepButton({super.key, required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: 20,
      child: SizedBox.square(
        dimension: 40,
        child: Center(child: Icon(icon, size: 20, color: onTap == null ? LiLook.disabledLabel : LiLook.icon)),
      ),
    ),
  );
}

/// A slider under its name, with its value read out beside the name when it has one worth reading.
class _SliderRow extends StatelessWidget {
  const _SliderRow({required this.label, this.reading, required this.slider, this.start, this.end});

  final String label;
  final String? reading;
  final Widget slider;
  final Widget? start;
  final Widget? end;

  /// The slider's name (14 sp, 500, #191919) and its reading (14 sp, 400, #666666).
  static final _labelStyle = LiType.suggestTitle;
  static final _readingStyle = LiType.countsText;

  @override
  Widget build(BuildContext context) {
    final value = reading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: ExcludeSemantics(child: Text(label, style: _labelStyle)),
            ),
            if (value != null) Text(value, style: _readingStyle),
          ],
        ),
        Row(
          children: [
            ?start,
            Expanded(child: slider),
            ?end,
          ],
        ),
      ],
    );
  }
}

/// The editor's slider: #01754F with an #E8E8E8 rail. A [centred] one (Straighten, the adjustments) runs either way
/// from 0, so it has no filled track and a mark at its middle, as the website's.
class _EditorSlider extends StatelessWidget {
  const _EditorSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.centred = false,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final bool centred;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final slider = SliderTheme(
      data: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: centred ? LiLook.divider : LiLook.green,
        inactiveTrackColor: LiLook.divider,
        disabledActiveTrackColor: LiLook.divider,
        disabledInactiveTrackColor: LiLook.divider,
        thumbColor: LiLook.green,
        disabledThumbColor: LiLook.disabledLabel,
        overlayColor: LiLook.green.withValues(alpha: 0.12),
        trackShape: const RoundedRectSliderTrackShape(),
        // Flat, as the website's slider thumb.
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8, elevation: 0, pressedElevation: 0),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
        tickMarkShape: SliderTickMarkShape.noTickMark,
        showValueIndicator: ShowValueIndicator.never,
      ),
      child: Slider(
        value: value.clamp(min, max).toDouble(),
        min: min,
        max: max,
        divisions: divisions,
        label: label,
        onChanged: onChanged,
      ),
    );
    if (!centred) return slider;
    return Stack(
      alignment: Alignment.center,
      children: [
        slider,
        const IgnorePointer(
          child: SizedBox.square(
            dimension: 2,
            child: DecoratedBox(
              decoration: BoxDecoration(color: LiLook.green, shape: BoxShape.circle),
            ),
          ),
        ),
      ],
    );
  }
}

/// One filter's sample: the picture filtered in a 60 dp square (turned and mirrored as the stage shows it, on the
/// stage's colour), its name under it; the chosen one with a 2 dp #01754F outline 2 dp off it and its name bold.
class _FilterSample extends StatelessWidget {
  const _FilterSample({
    super.key,
    required this.label,
    required this.image,
    required this.ops,
    required this.vignette,
    required this.view,
    required this.chosen,
    required this.onTap,
  });

  final String label;
  final ui.Image? image;
  final List<ColorOp> ops;
  final double vignette;
  final EditorView view;
  final bool chosen;
  final VoidCallback onTap;

  /// A filter's name: 12 sp, 400, #404040; the chosen one 700.
  static final _style = LiType.personMeta.copyWith(color: LiLook.icon);
  static final _chosenStyle = _style.copyWith(fontWeight: FontWeight.w700);

  @override
  Widget build(BuildContext context) {
    final picture = image;
    final shade = vignetteBackground(vignette);
    final sample = ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(4)),
      child: SizedBox.square(
        dimension: 60,
        child: ColoredBox(
          color: LiLook.editorStage,
          child: picture == null
              ? null
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..scaleByDouble(view.flipH ? -1 : 1, view.flipV ? -1 : 1, 1, 1)
                        ..rotateZ(view.quarter * math.pi / 180),
                      child: _PictureEditorScreenState._coloured(RawImage(image: picture, fit: BoxFit.cover), ops),
                    ),
                    if (shade != null) DecoratedBox(decoration: BoxDecoration(gradient: shade)),
                  ],
                ),
        ),
      ),
    );
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: chosen,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 68,
              child: Stack(
                children: [
                  if (chosen)
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.fromBorderSide(BorderSide(color: LiLook.green, width: 2)),
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                        ),
                      ),
                    ),
                  Center(child: sample),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(label, style: chosen ? _chosenStyle : _style),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}
