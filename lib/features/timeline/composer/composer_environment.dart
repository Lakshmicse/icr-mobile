import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';

import '../../feed/feed_models.dart';
import '../../forum/forum_models.dart' show ForumAttachment, ForumFile;
import '../look/li_look.dart';
import 'composer_rules.dart';

/// Asks the phone for files; empty (or null) when the reader backed out.
typedef ComposerPickMany = Future<List<ForumFile>> Function();

/// Asks the phone for one file; null when the reader backed out.
typedef ComposerPickOne = Future<ForumFile?> Function();

/// Asks for a day between two days, and a time of day.
typedef ComposerPickDate =
    Future<DateTime?> Function(
      BuildContext context, {
      required DateTime initial,
      required DateTime first,
      required DateTime last,
    });

/// Asks for a time of day.
typedef ComposerPickTime = Future<TimeOfDay?> Function(BuildContext context, {required TimeOfDay initial});

/// What the post box takes from outside the timeline: the person writing (when the session's is not wanted), the
/// phone's file choosers, its date and time pickers, and the clock. The app provides none of it, and the box uses the
/// session, the phone and the wall clock; a test puts a `Provider<ComposerEnvironment>` above the screen that opens
/// the box (`openPostComposer` reads it from there), as `NewThreadScreen.pickFile` lets the forum's tests stand in for
/// the chooser.
class ComposerEnvironment {
  const ComposerEnvironment({
    this.viewer,
    this.pickPhotos = pickComposerPhotos,
    this.pickVideo = pickComposerVideo,
    this.pickDocument = pickComposerDocument,
    this.pickDate = pickComposerDate,
    this.pickTime = pickComposerTime,
    this.now = DateTime.now,
  });

  /// Who is writing; the signed-in member when null.
  final FeedAuthor? viewer;
  final ComposerPickMany pickPhotos;
  final ComposerPickOne pickVideo;
  final ComposerPickOne pickDocument;
  final ComposerPickDate pickDate;
  final ComposerPickTime pickTime;
  final DateTime Function() now;
}

/// Photos: PNG, JPEG or WebP, several at once.
Future<List<ForumFile>> pickComposerPhotos() async {
  final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: composerPhotoExtensions);
  return [for (final f in picked) ForumFile(bytes: await f.readAsBytes(), name: f.name)];
}

/// One video: MP4, WebM or MOV.
Future<ForumFile?> pickComposerVideo() => _pickOne(composerVideoExtensions);

/// One document: PDF, Word or Excel (the website's "PDF, Word or Excel").
Future<ForumFile?> pickComposerDocument() => _pickOne(composerDocumentExtensions);

Future<ForumFile?> _pickOne(List<String> extensions) async {
  final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: extensions);
  if (file == null) return null;
  return ForumFile(bytes: await file.readAsBytes(), name: file.name);
}

/// The phone's calendar, in LinkedIn's blue.
Future<DateTime?> pickComposerDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) => showDatePicker(
  context: context,
  initialDate: initial,
  firstDate: first,
  lastDate: last,
  builder: (context, child) => _blue(context, child),
);

/// The phone's clock face, in LinkedIn's blue.
Future<TimeOfDay?> pickComposerTime(BuildContext context, {required TimeOfDay initial}) =>
    showTimePicker(context: context, initialTime: initial, builder: (context, child) => _blue(context, child));

Widget _blue(BuildContext context, Widget? child) {
  final theme = Theme.of(context);
  return Theme(
    data: theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(primary: LiLook.blue, onPrimary: LiLook.white),
    ),
    child: child ?? const SizedBox.shrink(),
  );
}

// --- drafts --------------------------------------------------------------------------------------------------------

/// A photo the post carries: its stored file once uploaded, the bytes it was picked with (its picture until then, and
/// in a draft), the picture of one already on the post (an edit), and its ALT text.
@immutable
class ComposerPhoto {
  const ComposerPhoto({required this.key, required this.name, this.uploadId, this.bytes, this.picture, this.alt = ''});

  /// Tells the photos apart while one is being uploaded (it has no [uploadId] yet).
  final int key;
  final String name;
  final String? uploadId;

  /// The picked file's bytes, one list for the photo's life, so its picture is decoded once.
  final Uint8List? bytes;
  final FeedPicture? picture;
  final String alt;

  bool get uploading => uploadId == null;

  ComposerPhoto copyWith({String? uploadId, String? alt}) => ComposerPhoto(
    key: key,
    name: name,
    uploadId: uploadId ?? this.uploadId,
    bytes: bytes,
    picture: picture,
    alt: alt ?? this.alt,
  );
}

/// The post's one video: its stored file once uploaded, and its name.
@immutable
class ComposerVideo {
  const ComposerVideo({required this.name, this.uploadId, this.size});

  final String name;
  final String? uploadId;
  final int? size;

  bool get uploading => uploadId == null;
}

/// The post's document: its stored file once uploaded ([attachment]), its name and size.
@immutable
class ComposerDocument {
  const ComposerDocument({required this.name, this.size, this.attachment});

  final String name;
  final int? size;
  final ForumAttachment? attachment;

  bool get uploading => attachment == null;

  /// "PDF", "DOCX": the badge's word.
  String get extension => extensionOf(name).toUpperCase();

  /// "1.2 MB", "299 KB" (the card's strip, `FeedFile.sizeLabel`).
  String? get sizeLabel => size == null ? null : FeedFile(uploadId: name, fileSize: size).sizeLabel;
}

/// A poll written in the box: its question, two to four options and how many days it runs.
@immutable
class ComposerPoll {
  const ComposerPoll({required this.question, required this.options, this.days = PostLimits.pollDefaultDays});

  final String question;
  final List<String> options;
  final int days;
}

/// A post the reader started and kept with "Save as draft" (the website's `PostDraft`): it is back in the box the
/// next time they open it. The app has no `shared_preferences`, so drafts live in memory for this run of the app
/// ([ComposerDrafts]); the website keeps them in the browser.
@immutable
class ComposerDraft {
  const ComposerDraft({
    required this.text,
    this.mentions = const [],
    this.photos = const [],
    this.video,
    this.document,
    this.poll,
    this.audience = PostAudience.anyone,
    this.commentScope = CommentScope.anyone,
    this.place,
  });

  final String text;
  final List<Mention> mentions;

  /// Only photos already stored: one still uploading when the box closed is not kept.
  final List<ComposerPhoto> photos;
  final ComposerVideo? video;
  final ComposerDocument? document;
  final ComposerPoll? poll;
  final PostAudience audience;
  final CommentScope commentScope;

  /// The group, chapter or council chosen under "Post to … Group" in Home's box (GROUPS.md §2.21), as the website's
  /// draft keeps it in its audience; null for the timeline. A box fixed to a place keeps its draft under that place
  /// instead ([ComposerDrafts]).
  final FeedGroupRef? place;

  /// Nothing worth keeping: no words, no media, no document and no poll.
  bool get isEmpty => text.trim().isEmpty && photos.isEmpty && video == null && document == null && poll == null;
}

/// The member's drafts, for as long as the app runs (HOME_TIMELINE.md §1.12: kept on the phone; with no
/// `shared_preferences` in the app they are not kept across a restart): one for Home's box, and one per place a box is
/// fixed to (a group's own box, GROUPS.md §2.21), as the website keeps one per member and one per group's box
/// (`postDraftKey`). Home's is kept under the member's id alone, as before; a place's under `<member>@<place id>`.
abstract final class ComposerDrafts {
  static final _kept = <String, ComposerDraft>{};

  /// Where the draft of [memberId]'s box (fixed to [placeId], when one is given) is kept.
  static String keyOf(String memberId, {String? placeId}) =>
      placeId == null || placeId.isEmpty ? memberId : '$memberId@$placeId';

  static ComposerDraft? read(String memberId, {String? placeId}) => _kept[keyOf(memberId, placeId: placeId)];

  static void write(String memberId, ComposerDraft draft, {String? placeId}) {
    final key = keyOf(memberId, placeId: placeId);
    if (draft.isEmpty) {
      _kept.remove(key);
    } else {
      _kept[key] = draft;
    }
  }

  static void clear(String memberId, {String? placeId}) => _kept.remove(keyOf(memberId, placeId: placeId));

  /// Forgets every draft (a test's tear-down; signing out).
  static void clearAll() => _kept.clear();
}
