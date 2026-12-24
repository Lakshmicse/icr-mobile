import 'package:flutter/foundation.dart' show immutable;

import '../timeline/look/li_look.dart';
import 'image_render.dart' show coverOutputWidth, logoOutputWidth;

/// What a picture is edited as, which names the editor (the website's `ImageEditorOptions.kind`).
enum PictureKind {
  logo('Edit logo'),
  banner('Edit banner image'),
  photo('Edit photo');

  const PictureKind(this.title);

  /// The editor's title.
  final String title;
}

/// The place a picture is fitted to in the editor (the website's `usePictureEditor` options): its [kind], the frame's
/// [aspect] (width over height), the widest the saved picture may be ([maxWidth]) and, for a picture shown in a
/// circle, a [round] frame (the saved picture stays square, as on the website).
///
/// Owner, 24 Dec 2026: every picture the app uploads can be cropped, filtered and adjusted first. The presets are the
/// website's own fields where it has one; the others follow the shape the app shows the picture in.
@immutable
class PictureFrame {
  const PictureFrame({required this.kind, required this.aspect, required this.maxWidth, this.round = false});

  final PictureKind kind;
  final double aspect;
  final int maxWidth;
  final bool round;

  /// The editor's title: "Edit logo", "Edit banner image" or "Edit photo".
  String get title => kind.title;

  /// A person's photo, shown in a circle (the website's profile photo: square, 800 px, a round frame).
  static const avatar = PictureFrame(kind: PictureKind.photo, aspect: 1, maxWidth: 800, round: true);

  /// A group's square logo (1,024 px).
  static const logo = PictureFrame(kind: PictureKind.logo, aspect: 1, maxWidth: logoOutputWidth);

  /// A company's square logo, 800 px (the website's `LogoDropzone` and Identity tab).
  static const companyLogo = PictureFrame(kind: PictureKind.logo, aspect: 1, maxWidth: 800);

  /// A group's 4:1 cover (1,776 px).
  static const groupCover = PictureFrame(
    kind: PictureKind.banner,
    aspect: LiLook.groupCoverAspect,
    maxWidth: coverOutputWidth,
  );

  /// A 4:1 banner, as LinkedIn's background photo: a company page's.
  static const banner = PictureFrame(kind: PictureKind.banner, aspect: 4, maxWidth: coverOutputWidth);

  /// A person's 4:1 background photo, 1,584 px (the website's `CoverDialog`, LinkedIn's own size).
  static const profileCover = PictureFrame(kind: PictureKind.banner, aspect: 4, maxWidth: 1584);

  /// A chapter's or a council's 4:1 cover, 2,400 px (the website's `ChapterImageDialog`).
  static const chapterCover = PictureFrame(kind: PictureKind.banner, aspect: 4, maxWidth: 2400);

  /// A chapter's logo, shown in a circle, 800 px (the website's `ChapterImageDialog`).
  static const chapterLogo = PictureFrame(kind: PictureKind.logo, aspect: 1, maxWidth: 800, round: true);

  /// An article's 1.91:1 cover (the website's `ARTICLE_COVER_ASPECT`, 1,920 px).
  static const articleCover = PictureFrame(kind: PictureKind.banner, aspect: 1.91, maxWidth: 1920);

  /// A mentor's offering cover, 2:1 (the website's `CoverImageField aspect={2}` on a service, a plan and a group
  /// session), 1,600 px.
  static const offeringCover = PictureFrame(kind: PictureKind.banner, aspect: 2, maxWidth: 1600);

  /// A gallery photo of a chapter or a council, 4:3 (the website's `GalleryUploadField`), 1,600 px.
  static const galleryPhoto = PictureFrame(kind: PictureKind.photo, aspect: 4 / 3, maxWidth: 1600);

  /// A product's or a service's photo, 4:3 (the website's `ProductPhotoField`, which crops to 4:3), 1,600 px.
  static const productPhoto = PictureFrame(kind: PictureKind.photo, aspect: 4 / 3, maxWidth: 1600);

  /// A picture at its own shape (a post's photo, a message's, an attachment), at most 2,400 px wide (the website's post
  /// photos, `EDITED_MAX_WIDTH`): the frame starts on the whole picture, and zooming in crops it.
  static const ownShape = PictureFrame(kind: PictureKind.photo, aspect: 0, maxWidth: 2400);

  /// Whether the frame takes the picture's own shape ([ownShape]) rather than a set [aspect].
  bool get followsPicture => aspect <= 0;

  /// A cover drawn at [aspect] (an event's, a course's): [maxWidth] at most.
  static PictureFrame cover(double aspect, {int maxWidth = 1200}) =>
      PictureFrame(kind: PictureKind.banner, aspect: aspect, maxWidth: maxWidth);

  @override
  bool operator ==(Object other) =>
      other is PictureFrame &&
      other.kind == kind &&
      other.aspect == aspect &&
      other.maxWidth == maxWidth &&
      other.round == round;

  @override
  int get hashCode => Object.hash(kind, aspect, maxWidth, round);

  @override
  String toString() => 'PictureFrame(${kind.name}, $aspect, $maxWidth${round ? ', round' : ''})';
}
