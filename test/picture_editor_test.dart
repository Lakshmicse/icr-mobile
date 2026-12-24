/// The shared picture editor (owner, 24 Dec 2026: "Every image Upload the crop adjustment editing needs to be there in
/// all the image upload options"): `editPicture` opens the group form's editor for any upload, fitted to a
/// [PictureFrame], and hands back the edited PNG, the file as chosen when it is no picture the editor can redraw, or
/// null when the member backs out.
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/account/widgets/photo_picker.dart' show editIfPicture, editPicturesIn;
import 'package:icr_mobile/features/picture_editor/edit_picture.dart';
import 'package:icr_mobile/features/picture_editor/image_render.dart' show premultiplyRgba;

import 'helpers/picture_editor_steps.dart';

/// A one-colour PNG of [width] × [height]. Run inside `runAsync`.
Future<Uint8List> _png(int width, int height) async {
  final rgba = Uint8List(width * height * 4);
  for (var i = 0; i < rgba.length; i += 4) {
    rgba.setRange(i, i + 4, const [30, 120, 200, 255]);
  }
  premultiplyRgba(rgba);
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, width, height, ui.PixelFormat.rgba8888, done.complete);
  final image = await done.future;
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// A picture file's size. Run inside `runAsync`.
Future<Size> _sizeOf(Uint8List file) async {
  final codec = await ui.instantiateImageCodec(file);
  final frame = await codec.getNextFrame();
  codec.dispose();
  final size = Size(frame.image.width.toDouble(), frame.image.height.toDouble());
  frame.image.dispose();
  return size;
}

/// The editor has decoded its picture and drawn it on the stage.
bool _editorReady() => find
    .descendant(of: find.byKey(const ValueKey('editor-stage')), matching: find.byType(RawImage))
    .evaluate()
    .isNotEmpty;

/// A page with one button that sends [bytes] named [name] through `editPicture` for [frame]; [result] holds the answer
/// once it comes (a record, so a null answer is told apart from none yet).
class _Harness {
  ({EditedPicture? picture})? result;

  Future<void> pump(
    WidgetTester tester, {
    required Uint8List bytes,
    required String name,
    required PictureFrame frame,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey('pick'),
              onPressed: () async {
                final picture = await editPicture(context, bytes: bytes, name: name, frame: frame);
                result = (picture: picture);
              },
              child: const Text('Pick'),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A file of an upload's own type, as the console sheets, the chat and the attachment lists hold one.
class _File {
  const _File(this.bytes, this.name);

  final List<int> bytes;
  final String name;
}

/// A page with one button that runs [run] in the page's context; [result] holds its answer once it comes.
class _Runner {
  ({Object? value})? result;

  Future<void> pump(WidgetTester tester, Future<Object?> Function(BuildContext context) run) => tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey('run'),
              onPressed: () async => result = (value: await run(context)),
              child: const Text('Run'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('which files the editor takes', () {
    test('a PNG, a JPEG or a WebP; not a GIF, a PDF or nothing', () {
      expect(canEditPicture([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0]), isTrue);
      expect(canEditPicture([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0]), isTrue);
      expect(canEditPicture('RIFF\x00\x00\x00\x00WEBPVP8 '.codeUnits), isTrue);
      expect(canEditPicture('GIF89a\x00\x00'.codeUnits), isFalse, reason: 'a GIF would lose its animation');
      expect(canEditPicture('%PDF-1.7\n'.codeUnits), isFalse);
      expect(canEditPicture(const []), isFalse);
    });

    test("an edited picture is named as the editor's PNG", () {
      expect(editedPictureName('me.jpg'), 'me.png');
      expect(editedPictureName('IMG_2024.HEIC'), 'IMG_2024.png');
      expect(editedPictureName('scan.final.webp'), 'scan.final.png');
      expect(editedPictureName('folder/logo.png'), 'logo.png');
      expect(editedPictureName('noextension'), 'noextension.png');
      expect(editedPictureName(''), 'photo.png');
      expect(editedPictureName('.jpg'), 'photo.png');
    });

    test('the frames: the website\'s fields and the app\'s shapes', () {
      expect(PictureFrame.avatar.title, 'Edit photo');
      expect(PictureFrame.avatar.round, isTrue);
      expect((PictureFrame.avatar.aspect, PictureFrame.avatar.maxWidth), (1.0, 800));
      expect(PictureFrame.logo.title, 'Edit logo');
      expect((PictureFrame.logo.aspect, PictureFrame.logo.maxWidth), (1.0, 1024));
      expect(PictureFrame.groupCover.title, 'Edit banner image');
      expect((PictureFrame.groupCover.aspect, PictureFrame.groupCover.maxWidth), (4.0, 1776));
      expect(PictureFrame.ownShape.followsPicture, isTrue);
      expect(PictureFrame.ownShape.maxWidth, 2400);
      expect(PictureFrame.logo.followsPicture, isFalse);
      expect(PictureFrame.cover(16 / 9), PictureFrame.cover(16 / 9));
    });

    test("the website's shapes for the app's other pictures", () {
      // A company's logo (`LogoDropzone`, the Identity tab) and a person's background photo (`CoverDialog`).
      expect((PictureFrame.companyLogo.title, PictureFrame.companyLogo.aspect), ('Edit logo', 1.0));
      expect(PictureFrame.companyLogo.maxWidth, 800);
      expect((PictureFrame.profileCover.aspect, PictureFrame.profileCover.maxWidth), (4.0, 1584));
      // A chapter's banner and its round picture (`ChapterImageDialog`), a gallery photo (`GalleryUploadField`).
      expect((PictureFrame.chapterCover.aspect, PictureFrame.chapterCover.maxWidth), (4.0, 2400));
      expect(PictureFrame.chapterLogo.round, isTrue);
      expect((PictureFrame.chapterLogo.aspect, PictureFrame.chapterLogo.maxWidth), (1.0, 800));
      expect(PictureFrame.galleryPhoto.aspect, closeTo(4 / 3, 1e-9));
      // A product's photo (`ProductPhotoField`, 4:3) and a mentor's offering cover (`CoverImageField aspect={2}`).
      expect((PictureFrame.productPhoto.title, PictureFrame.productPhoto.aspect), ('Edit photo', 4 / 3));
      expect((PictureFrame.offeringCover.title, PictureFrame.offeringCover.aspect), ('Edit banner image', 2.0));
    });
  });

  group('editPicture', () {
    testWidgets('a file that is no picture it can redraw goes on as chosen, with no editor', (tester) async {
      final harness = _Harness();
      final pdf = Uint8List.fromList('%PDF-1.7\n%âãÏÓ\n'.codeUnits);
      await harness.pump(tester, bytes: pdf, name: 'certificate.pdf', frame: PictureFrame.ownShape);
      await tester.tap(find.byKey(const ValueKey('pick')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('image-editor')), findsNothing);
      final picture = harness.result!.picture!;
      expect(picture.bytes, same(pdf));
      expect(picture.name, 'certificate.pdf');
      expect(picture.edited, isFalse);
      expect(picture.mimeType, isNull);
    });

    testWidgets("a person's photo: Edit photo, a round frame, and Apply gives the square PNG", (tester) async {
      final harness = _Harness();
      final source = (await tester.runAsync(() => _png(600, 400)))!;
      await harness.pump(tester, bytes: source, name: 'me.jpg', frame: PictureFrame.avatar);
      await tester.tap(find.byKey(const ValueKey('pick')));
      await tester.pump();
      await settleReal(tester, _editorReady);
      expect(find.text('Edit photo'), findsOneWidget);
      expect(find.text('Crop'), findsOneWidget);
      expect(find.text('Filter'), findsOneWidget);
      expect(find.text('Adjust'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('editor-apply')));
      await settleReal(tester, () => harness.result != null);
      final picture = harness.result!.picture!;
      expect(picture.edited, isTrue);
      expect(picture.name, 'me.png');
      expect(picture.mimeType, 'image/png');
      final size = (await tester.runAsync(() => _sizeOf(picture.bytes)))!;
      expect(size.width, size.height, reason: 'the round frame saves the whole square');
      expect(size.width, lessThanOrEqualTo(800));
      expect(find.byKey(const ValueKey('image-editor')), findsNothing, reason: 'the editor closes on Apply');
    });

    testWidgets('a picture at its own shape keeps it: a 2:1 photo comes back 2:1', (tester) async {
      final harness = _Harness();
      final source = (await tester.runAsync(() => _png(300, 150)))!;
      await harness.pump(tester, bytes: source, name: 'site.png', frame: PictureFrame.ownShape);
      await tester.tap(find.byKey(const ValueKey('pick')));
      await tester.pump();
      await settleReal(tester, _editorReady);
      expect(find.text('Edit photo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('editor-apply')));
      await settleReal(tester, () => harness.result != null);
      final size = (await tester.runAsync(() => _sizeOf(harness.result!.picture!.bytes)))!;
      expect(size.width / size.height, closeTo(2, 0.02));
    });

    testWidgets('a logo opens as Edit logo; Back hands back nothing, and nothing goes on', (tester) async {
      final harness = _Harness();
      final source = (await tester.runAsync(() => _png(200, 200)))!;
      await harness.pump(tester, bytes: source, name: 'logo.png', frame: PictureFrame.logo);
      await tester.tap(find.byKey(const ValueKey('pick')));
      await tester.pump();
      await settleReal(tester, _editorReady);
      expect(find.text('Edit logo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('editor-back')));
      await settleReal(tester, () => harness.result != null);
      expect(harness.result!.picture, isNull);
    });

    testWidgets('a banner opens as Edit banner image; the close X hands back nothing too', (tester) async {
      final harness = _Harness();
      final source = (await tester.runAsync(() => _png(800, 200)))!;
      await harness.pump(tester, bytes: source, name: 'cover.png', frame: PictureFrame.banner);
      await tester.tap(find.byKey(const ValueKey('pick')));
      await tester.pump();
      await settleReal(tester, _editorReady);
      expect(find.text('Edit banner image'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('editor-close')));
      await settleReal(tester, () => harness.result != null);
      expect(harness.result!.picture, isNull);
    });
  });

  group('editIfPicture: any upload of a picture', () {
    testWidgets('a PDF goes on as the very file chosen, with no editor', (tester) async {
      final runner = _Runner();
      const pdf = _File([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x37], 'scan.pdf');
      await runner.pump(
        tester,
        (context) =>
            editIfPicture(context, pdf, bytes: pdf.bytes, name: pdf.name, rebuild: (bytes, name) => _File(bytes, name)),
      );
      await tester.tap(find.byKey(const ValueKey('run')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('image-editor')), findsNothing);
      expect(runner.result!.value, same(pdf));
    });

    testWidgets("a picture opens the editor; Apply hands back the upload's own type, a PNG named after it", (
      tester,
    ) async {
      final runner = _Runner();
      final source = (await tester.runAsync(() => _png(400, 300)))!;
      final chosen = _File(source, 'IMG_0042.jpg');
      await runner.pump(
        tester,
        (context) => editIfPicture(
          context,
          chosen,
          bytes: chosen.bytes,
          name: chosen.name,
          frame: PictureFrame.productPhoto,
          rebuild: (bytes, name) => _File(bytes, name),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('run')));
      await tester.pump();
      await settleReal(tester, _editorReady);
      expect(find.text('Edit photo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('editor-apply')));
      await settleReal(tester, () => runner.result != null);
      final edited = runner.result!.value! as _File;
      expect(edited, isNot(same(chosen)));
      expect(edited.name, 'IMG_0042.png');
      expect(edited.bytes.take(4), [0x89, 0x50, 0x4E, 0x47], reason: 'a PNG');
      final size = (await tester.runAsync(() => _sizeOf(Uint8List.fromList(edited.bytes))))!;
      expect(size.width / size.height, closeTo(4 / 3, 0.02), reason: "the product photo's 4:3");
    });

    testWidgets('backing out of the editor hands back nothing, so nothing is uploaded', (tester) async {
      final runner = _Runner();
      final source = (await tester.runAsync(() => _png(200, 200)))!;
      final chosen = _File(source, 'logo.png');
      await runner.pump(
        tester,
        (context) => editIfPicture(
          context,
          chosen,
          bytes: chosen.bytes,
          name: chosen.name,
          rebuild: (bytes, name) => _File(bytes, name),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('run')));
      await tester.pump();
      await settleReal(tester, _editorReady);
      await tester.tap(find.byKey(const ValueKey('editor-back')));
      await settleReal(tester, () => runner.result != null);
      expect(runner.result!.value, isNull);
    });
  });

  group('editPicturesIn: files chosen together', () {
    testWidgets('each picture in turn; one backed out of is left out, a document and the rest go on, in order', (
      tester,
    ) async {
      final runner = _Runner();
      final first = (await tester.runAsync(() => _png(300, 200)))!;
      final second = (await tester.runAsync(() => _png(200, 300)))!;
      const pdf = _File([0x25, 0x50, 0x44, 0x46, 0x2D], 'quotation.pdf');
      final files = [pdf, _File(first, 'site-1.jpg'), _File(second, 'site-2.webp')];
      await runner.pump(
        tester,
        (context) => editPicturesIn<_File>(
          context,
          files,
          bytesOf: (f) => f.bytes,
          nameOf: (f) => f.name,
          rebuild: (f, bytes, name) => _File(bytes, name),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('run')));
      await tester.pump();
      // The first picture: backed out of.
      await settleReal(tester, pictureEditorReady);
      await tester.tap(find.byKey(const ValueKey('editor-back')));
      await tester.pump();
      // The second: applied.
      await settleReal(tester, pictureEditorReady);
      await tester.tap(find.byKey(const ValueKey('editor-apply')));
      await settleReal(tester, () => runner.result != null);
      final kept = (runner.result!.value! as List).cast<_File>();
      expect(kept.map((f) => f.name), ['quotation.pdf', 'site-2.png']);
      expect(kept.first, same(pdf));
      expect(find.byKey(const ValueKey('image-editor')), findsNothing);
    });
  });
}
