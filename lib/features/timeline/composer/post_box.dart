import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../core/api/api_error.dart';
import '../../feed/feed_models.dart';
import '../../feed/forum_json.dart';
import '../../forum/forum_models.dart' show ForumAttachment, ForumFile;
import '../../forum/mentions/mention_controller.dart';
import '../../forum/mentions/mention_text.dart' show mentionedHtml;
import '../../groups/data/post_places.dart' show PostPlaces;
import '../data/timeline_models.dart';
import '../timeline_controller.dart';
import 'composer_environment.dart';
import 'composer_rules.dart';
import 'composer_text.dart';
import 'post_markup.dart';

/// What saving the box did, for the line the timeline shows once it closes.
enum PostBoxSaved {
  /// A new post went up (or waits for a moderator: [FeedPost.pending]).
  posted,

  /// A new post waits for its time.
  scheduled,

  /// The reader's own post changed.
  edited,

  /// A scheduled post changed and still waits for its time.
  scheduledEdited,

  /// A scheduled post was put up now.
  postedNow,
}

/// The answer to "Post": the post as saved and what happened, or the API's sentence.
class PostBoxOutcome {
  const PostBoxOutcome.saved(FeedPost this.post, this.saved) : error = null;
  const PostBoxOutcome.failed(String this.error) : post = null, saved = null;

  final FeedPost? post;
  final PostBoxSaved? saved;
  final String? error;
}

/// The post box's state and rules (HOME_TIMELINE.md §1.12; the website's `PostComposer`): the words with their "@"
/// and "#" lists, what the post carries (photos, one video, one document or a poll, one kind at a time, as the API
/// takes them), who may see and comment on it, when it goes up, and the save. The screen draws it and asks it; every
/// rule the API would refuse is held here first, in the API's own words.
///
/// A new post, an edit of the reader's own ([editing], read whole; its words are written back into the markup it was
/// stored with, [PostMarkup], and not sent at all while they are as they were, [keepsBody]), or a repost with thoughts
/// ([carried]). Only the reader's own blank box keeps a draft ([keepsDraft]), as on the website.
///
/// Where the post goes (GROUPS.md §2.21): the timeline, or a [place] (one of the reader's member groups, chapters or
/// councils). A box opened on a place ([place], a group page's compose button) or on a post written to one (an edit)
/// keeps it ([placeFixed]); in Home's box the reader may choose one under "Post to … Group" ([setPlace], from
/// [placeChoices], which [places] gives) and takes it back by choosing who may see the post ([setAudience]).
class PostBox extends ChangeNotifier {
  PostBox({
    required this.timeline,
    required this.memberId,
    this.editing,
    this.scheduledAt,
    this.carried,
    FeedGroupRef? place,
    this.places,
    String? initialText,
    ComposerDraft? draft,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       placeFixed = editing?.group != null || (editing == null && place != null),
       seeded = editing == null && carried == null && initialText != null {
    final edit = editing;
    final start = edit == null && carried == null && !seeded ? draft : null;
    final stored = edit?.bodyHtml;
    _markup = stored == null ? null : PostMarkup.parse(stored);
    final opened = edit == null ? (seeded ? initialText! : '') : _markup?.text ?? ForumJson.htmlToText(edit.body);
    _openedWords = opened;
    words = ComposerTextController(text: start?.text ?? opened, tagged: () => mentions.picked);
    mentions = MentionController(
      search: (q) => timeline.repository.forum.mentionable(q),
      initial: start?.mentions ?? (edit == null ? const [] : _mentionsOf(edit)),
    );
    if (edit != null) {
      photos = [
        for (final (i, p) in edit.images.indexed)
          ComposerPhoto(
            key: _nextKey++,
            name: _storedName(p) ?? 'photo-$i',
            uploadId: _storedName(p) ?? 'photo-$i',
            picture: p,
            alt: i < edit.imageAlts.length ? edit.imageAlts[i] : '',
          ),
      ];
      _openedPhotos = [for (final photo in photos) photo.uploadId!];
      final clip = edit.videos.isEmpty ? null : _storedNameOf(edit.videos.first);
      video = clip == null ? null : ComposerVideo(name: clip, uploadId: clip);
      final file = edit.file;
      document = file == null
          ? null
          : ComposerDocument(
              name: file.name,
              size: file.fileSize,
              attachment: ForumAttachment(
                uploadId: file.uploadId,
                fileName: file.fileName,
                fileSize: file.fileSize,
                url: file.url,
              ),
            );
      postedPoll = edit.poll;
      audience = edit.audience ?? PostAudience.anyone;
      commentScope = edit.commentScope;
      scheduleAt = scheduledAt;
      _keptTags = [
        for (final t in edit.tags.map(_bare))
          if (!hashtagsIn(opened).contains(t)) t,
      ];
    } else {
      photos = [...?start?.photos];
      video = start?.video;
      document = start?.document;
      poll = start?.poll;
      audience = start?.audience ?? PostAudience.anyone;
      commentScope = start?.commentScope ?? CommentScope.anyone;
      _keptTags = carried == null ? const [] : [for (final t in carried!.tags) _bare(t)];
    }
    // An edit keeps the place its post was written to; a new box its starting place, else the place its draft chose.
    _place = edit != null ? edit.group : (place ?? start?.place);
    if (_place != null && edit == null) audience = PostAudience.anyone;
    placeLogo = _place?.logo;
    _opened = _signature();
    words.addListener(_wordsChanged);
    unawaited(loadPlaces());
    final at = _place;
    if (at != null && at.kind == FeedGroupKind.group) unawaited(_readLogo(at));
  }

  final TimelineController timeline;

  /// Whose drafts this box keeps (the reader's id).
  final String memberId;

  /// The reader's own post being changed, read whole (`GET /forum/threads/:slug`).
  final FeedPost? editing;

  /// When the post being changed is scheduled to go up (it waits on the reader's Scheduled list).
  final DateTime? scheduledAt;

  /// "Repost with thoughts": the post this one carries under its words.
  final FeedPost? carried;

  /// What the reader may post to besides the timeline (GROUPS.md §2.21), read from the context the box was opened
  /// from; null offers no "Post to … Group" (a test, a context outside the session).
  final PostPlaces? places;

  /// The box keeps its [place] whatever is chosen: an edit of a post written to one, or a box opened on one (a group
  /// page's compose button). Only then is "Who can see" left out of the settings and [setAudience] refused.
  final bool placeFixed;

  /// The box opened on words handed to it (`initialText`, a group's "Share in a post"): no draft is read or kept.
  final bool seeded;

  final DateTime Function() _now;

  late final ComposerTextController words;
  late final MentionController mentions;

  List<ComposerPhoto> photos = const [];
  ComposerVideo? video;
  ComposerDocument? document;

  /// A poll written in this box; [postedPoll] is the one an edited post was posted with, which stays as it is.
  ComposerPoll? poll;
  FeedPoll? postedPoll;
  PostAudience audience = PostAudience.anyone;
  CommentScope commentScope = CommentScope.anyone;

  /// When the post goes up; null posts it now.
  DateTime? scheduleAt;

  /// "Post" is on its way.
  bool busy = false;

  /// The API's sentence for the last refused save, shown above the words until the next try.
  String? error;

  /// Told the box's passing sentences (a refused photo, a file too large): the screen shows them as a snackbar.
  ValueChanged<String>? onNotice;

  late List<String> _keptTags;
  late String _opened;

  /// An edited post's stored body, taken apart so edited words are written back into its markup.
  late final PostMarkup? _markup;

  /// The words an edit opened with.
  late final String _openedWords;

  /// The photos an edit opened with, by their stored name, in their order.
  List<String> _openedPhotos = const [];

  /// Whether the photos are still the ones the edit opened with, in the same order.
  bool get _photosAsOpened {
    final now = [for (final photo in photos) photo.uploadId];
    if (now.length != _openedPhotos.length) return false;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != _openedPhotos[i]) return false;
    }
    return true;
  }

  /// [html] without the pictures set inline in it (`<img>`) and the paragraphs left empty by them. A post written by
  /// an older app build keeps its photos inline in its body; once the reader changes the photos, they travel only as
  /// `imageIds`, or a photo taken off would come back from the stored body (verification REG-1, 2 Dec 2026).
  static String _withoutInlinePictures(String html) => html
      .replaceAll(RegExp(r'<img\b[^>]*>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<p>(\s|<br\s*/?>)*</p>', caseSensitive: false), '');

  static int _nextKey = 0;
  bool _disposed = false;

  // --- what the "#" list offers ---------------------------------------------------------------------------------------

  TimelineHashtags? _hashtags;
  bool _hashtagsAsked = false;
  HashtagQuery? _hashQuery;
  int? _hashDismissedAt;

  /// A list ("@" or "#") is drawn under the words.
  bool get listing => mentions.open || hashtagChoicesNow.isNotEmpty;

  /// The "#" being typed, when its list is showing: never while the words do not have the keyboard.
  HashtagQuery? get hashtagQuery {
    final q = _hashQuery;
    if (q == null || q.start == _hashDismissedAt || !(_focus?.hasFocus ?? true)) return null;
    return q;
  }

  FocusNode? _focus;

  /// Watches the words' [focus] (the "@" and "#" lists show only while the words are being typed into), and hands it to
  /// the "@" list.
  void attachFocus(FocusNode focus) {
    _focus?.removeListener(_notify);
    _focus = focus..addListener(_notify);
    mentions.attach(words, focus);
  }

  /// The tags the "#" list offers now (empty while the reader's hashtags are on their way).
  List<String> get hashtagChoicesNow {
    final q = hashtagQuery;
    final tags = _hashtags;
    if (q == null || tags == null) return const [];
    return hashtagChoices(following: tags.following, trending: [for (final t in tags.trending) t.tag], partial: q.text);
  }

  void _wordsChanged() {
    final selection = words.selection;
    final query = selection.isValid && selection.isCollapsed ? hashtagQueryAt(words.text, selection.baseOffset) : null;
    if (query?.start != _hashDismissedAt) _hashDismissedAt = null;
    if (query != null && !_hashtagsAsked) {
      _hashtagsAsked = true;
      unawaited(_loadHashtags());
    }
    _hashQuery = query;
    _notify();
  }

  Future<void> _loadHashtags() async {
    try {
      _hashtags = await timeline.repository.hashtags();
    } catch (_) {
      // No list: a tag is simply typed on.
      _hashtags = const TimelineHashtags();
    }
    _notify();
  }

  /// Writes "#tag " in place of the "#partial" being typed.
  void pickHashtag(String tag) {
    final q = _hashQuery;
    if (q == null) return;
    final selection = words.selection;
    final done = insertHashtag(words.text, q, selection.isValid ? selection.baseOffset : q.end, tag);
    words.value = TextEditingValue(
      text: done.text,
      selection: TextSelection.collapsed(offset: done.caret),
    );
  }

  /// Closes the "#" list for the "#" being typed.
  void dismissHashtags() {
    _hashDismissedAt = _hashQuery?.start;
    _notify();
  }

  // --- the words --------------------------------------------------------------------------------------------------------

  /// The words' length as the API counts it (plain text, trimmed).
  int get length => words.text.trim().length;

  /// The count shows from 2,700 characters (90 %).
  bool get showCount => length > PostLimits.countFrom;
  int get charsLeft => PostLimits.chars - length;
  bool get tooLong => length > PostLimits.chars;

  // --- what the post carries ----------------------------------------------------------------------------------------

  bool get uploading => photos.any((p) => p.uploading) || (video?.uploading ?? false) || (document?.uploading ?? false);
  bool get hasVisual => photos.isNotEmpty || video != null;
  bool get hasMedia => hasVisual || document != null;
  bool get isEdit => editing != null;
  bool get isRepost => carried != null;

  /// A repost with thoughts carries the original and the reader's words, nothing else (the website's box offers it
  /// no media).
  bool get takesMedia => !isRepost;

  /// The clock: a new post of the reader's own (not a repost) on a server that holds scheduled posts, or a scheduled
  /// one being changed (HOME_TIMELINE.md §1.14: portal `main` would post it at once).
  bool get canSchedule => timeline.capabilities.linkedinPass && !isRepost && (!isEdit || scheduledAt != null);

  /// Connections only (who may see, who may comment) exists only with the LinkedIn pass.
  bool get offersConnections => timeline.capabilities.linkedinPass;

  FeedGroupRef? _place;

  /// Where the post goes: one of the reader's member groups, chapters or councils, or null for the timeline. A placed
  /// post's audience is Anyone (the API forces it there; who reads it is the place's to decide).
  FeedGroupRef? get place => _place;

  /// The places "Post to … Group" lists, once [places] answered (`GET /forum/groups/mine`), in the API's order.
  List<FeedGroupRef> placeChoices = const [];

  /// The logo the badge on the reader's photo draws for a member group ([PostPlaces.logoOf]); null draws the default
  /// logo art, while it is read or when the group has none.
  FeedPicture? placeLogo;

  /// The reader's photo carries the place's logo badge: the place is a member group (LI-MEM §9.1).
  bool get showsBadge => _place?.kind == FeedGroupKind.group;

  /// "Post to … Group" is offered: a new post of the reader's own (not an edit, a repost or a box fixed to a place)
  /// with places to post to.
  bool get offersPlaces => !placeFixed && !isEdit && !isRepost && placeChoices.isNotEmpty;

  /// Why photos cannot be added now, or null.
  String? get photoRefusal {
    if (poll != null || postedPoll != null) return ComposerWords.pollTakesNoMedia;
    if (video != null || document != null) return ComposerWords.oneKind;
    if (photos.length >= PostLimits.photos) return ComposerWords.tooManyPhotos;
    return null;
  }

  /// Why a video cannot be added now, or null (a second video replaces the first).
  String? get videoRefusal {
    if (poll != null || postedPoll != null) return ComposerWords.pollTakesNoMedia;
    if (photos.isNotEmpty || document != null) return ComposerWords.oneKind;
    return null;
  }

  /// Why a document cannot be added now, or null (a second document replaces the first).
  String? get documentRefusal {
    if (poll != null || postedPoll != null) return ComposerWords.pollTakesNoMedia;
    if (hasVisual) return ComposerWords.oneKind;
    return null;
  }

  /// Why a poll cannot be written now, or null: a posted poll stays as it is, and a poll carries no media.
  String? get pollRefusal {
    if (isEdit) return ComposerWords.pollFixed;
    if (hasMedia) return ComposerWords.pollTakesNoMedia;
    return null;
  }

  /// Stores the photos picked, after those already in the post: ten at most, each a picture of 10 MB at most; each
  /// shows at once (from its bytes) and is stored in the background. A refused or failed one leaves, saying why.
  Future<void> addPhotos(List<ForumFile> files) async {
    if (files.isEmpty) return;
    final refused = photoRefusal;
    if (refused != null) return _say(refused);
    final pictures = [
      for (final f in files)
        if (composerPhotoExtensions.contains(extensionOf(f.name))) f,
    ];
    if (pictures.length < files.length) _say(ComposerWords.wrongType);
    final fitting = [
      for (final f in pictures)
        if (f.bytes.length <= PostLimits.pictureBytes) f,
    ];
    if (fitting.length < pictures.length) _say(ComposerWords.fileTooBig);
    final room = PostLimits.photos - photos.length;
    if (fitting.length > room) _say(ComposerWords.tooManyPhotos);
    final taken = fitting.take(room).toList();
    if (taken.isEmpty) return;
    final added = [
      for (final f in taken)
        ComposerPhoto(
          key: _nextKey++,
          name: f.name,
          bytes: f.bytes is Uint8List ? f.bytes as Uint8List : Uint8List.fromList(f.bytes),
        ),
    ];
    photos = [...photos, ...added];
    _notify();
    await Future.wait([for (final (i, p) in added.indexed) _storePhoto(p, taken[i])]);
  }

  Future<void> _storePhoto(ComposerPhoto photo, ForumFile file) async {
    try {
      final stored = await timeline.repository.forum.upload(file);
      if (_disposed) return;
      photos = [
        for (final p in photos)
          if (p.key == photo.key) p.copyWith(uploadId: stored.uploadId) else p,
      ];
    } catch (e) {
      if (_disposed) return;
      photos = [
        for (final p in photos)
          if (p.key != photo.key) p,
      ];
      _say(_uploadSentence(e, file.name));
    }
    _notify();
  }

  /// Stores the post's one video (MP4, WebM or MOV, 50 MB at most), in place of any it had.
  Future<void> setVideoFile(ForumFile file) async {
    final refused = videoRefusal;
    if (refused != null) return _say(refused);
    if (!composerVideoExtensions.contains(extensionOf(file.name))) return _say(ComposerWords.wrongType);
    if (file.bytes.length > PostLimits.videoBytes) return _say(ComposerWords.videoTooBig);
    final pending = ComposerVideo(name: file.name, size: file.bytes.length);
    video = pending;
    _notify();
    try {
      final stored = await timeline.repository.forum.upload(file);
      if (_disposed || !identical(video, pending)) return;
      video = ComposerVideo(name: file.name, size: file.bytes.length, uploadId: stored.uploadId);
    } catch (e) {
      if (_disposed || !identical(video, pending)) return;
      video = null;
      _say(_uploadSentence(e, file.name));
    }
    _notify();
  }

  /// Stores the post's document (PDF, Word or Excel, 10 MB at most), in place of any it had. The chooser offers only
  /// those types; anything else is the API's to refuse, in its words.
  Future<void> setDocumentFile(ForumFile file) async {
    final refused = documentRefusal;
    if (refused != null) return _say(refused);
    if (file.bytes.length > PostLimits.pictureBytes) return _say(ComposerWords.fileTooBig);
    final pending = ComposerDocument(name: file.name, size: file.bytes.length);
    document = pending;
    _notify();
    try {
      final stored = await timeline.repository.forum.upload(file);
      if (_disposed || !identical(document, pending)) return;
      document = ComposerDocument(name: file.name, size: stored.fileSize ?? file.bytes.length, attachment: stored);
    } catch (e) {
      if (_disposed || !identical(document, pending)) return;
      document = null;
      _say(_uploadSentence(e, file.name));
    }
    _notify();
  }

  /// The API's own words for a refusal (a file too large, a type it does not take); "Could not upload … Try again."
  /// when the API did not answer.
  static String _uploadSentence(Object error, String name) {
    final e = ApiError.from(error);
    final status = e.statusCode;
    if (status == null || status >= 500) return ComposerWords.uploadFailed(name);
    return e.message;
  }

  /// Puts [edited], the photo as the picture editor drew it, in [photo]'s place, keeping its ALT text, and stores it
  /// as [addPhotos] stores a new one. The photo comes back as it was when the edited one cannot be stored.
  Future<void> replacePhoto(ComposerPhoto photo, ForumFile edited) async {
    final at = photos.indexWhere((p) => p.key == photo.key);
    if (at < 0) return;
    if (edited.bytes.length > PostLimits.pictureBytes) return _say(ComposerWords.fileTooBig);
    final next = ComposerPhoto(
      key: _nextKey++,
      name: edited.name,
      bytes: edited.bytes is Uint8List ? edited.bytes as Uint8List : Uint8List.fromList(edited.bytes),
      alt: photo.alt,
    );
    photos = [
      for (final p in photos)
        if (p.key == photo.key) next else p,
    ];
    _notify();
    try {
      final stored = await timeline.repository.forum.upload(edited);
      if (_disposed) return;
      photos = [
        for (final p in photos)
          if (p.key == next.key) p.copyWith(uploadId: stored.uploadId) else p,
      ];
    } catch (e) {
      if (_disposed) return;
      photos = [
        for (final p in photos)
          if (p.key == next.key) photo else p,
      ];
      _say(_uploadSentence(e, edited.name));
    }
    _notify();
  }

  void removePhoto(int key) {
    photos = [
      for (final p in photos)
        if (p.key != key) p,
    ];
    _notify();
  }

  /// A photo's ALT text (1,000 characters at most).
  void setAlt(int key, String alt) {
    final text = alt.trim();
    photos = [
      for (final p in photos)
        if (p.key == key)
          p.copyWith(alt: text.length > PostLimits.altChars ? text.substring(0, PostLimits.altChars) : text)
        else
          p,
    ];
    _notify();
  }

  void removeVideo() {
    video = null;
    _notify();
  }

  void removeDocument() {
    document = null;
    _notify();
  }

  void setPoll(ComposerPoll value) {
    poll = value;
    _notify();
  }

  void removePoll() {
    poll = null;
    _notify();
  }

  /// Who may see the post. Choosing it takes a chosen place back (the post goes to the timeline again); a box fixed to
  /// a place keeps the place and its audience.
  void setAudience(PostAudience value) {
    if (placeFixed) return;
    _place = null;
    placeLogo = null;
    audience = value;
    _notify();
  }

  /// "Post to … Group": the post goes to [value], its audience Anyone (who reads it is the place's to decide), or back
  /// to the timeline with null. A box fixed to a place keeps it.
  void setPlace(FeedGroupRef? value) {
    if (placeFixed) return;
    _place = value;
    placeLogo = value?.logo;
    if (value != null) audience = PostAudience.anyone;
    _notify();
    if (value != null && value.kind == FeedGroupKind.group) unawaited(_readLogo(value));
  }

  /// Reads the reader's places for "Post to … Group" (a new post of the reader's own only, as the website's box reads
  /// them when it opens); none when [places] is out of reach or cannot be read.
  Future<void> loadPlaces() async {
    final source = places;
    if (source == null || placeFixed || isEdit || isRepost) return;
    List<FeedGroupRef> read;
    try {
      read = await source.load();
    } catch (_) {
      read = const [];
    }
    if (_disposed) return;
    placeChoices = read;
    _notify();
  }

  /// The badge's logo for [at] (a member group), once [places] answers; kept only while [at] is still the place.
  Future<void> _readLogo(FeedGroupRef at) async {
    final source = places;
    if (source == null) return;
    FeedPicture? logo;
    try {
      logo = await source.logoOf(at);
    } catch (_) {
      return;
    }
    if (_disposed || logo == null || _place?.id != at.id) return;
    placeLogo = logo;
    _notify();
  }

  void setCommentScope(CommentScope value) {
    commentScope = value;
    _notify();
  }

  void setSchedule(DateTime? at) {
    scheduleAt = at;
    _notify();
  }

  /// Why the chosen time can no longer be used (it came too close while the box was open), or null.
  ScheduleProblem? get scheduleProblem {
    final at = scheduleAt;
    if (at == null || at == scheduledAt) return null;
    return ScheduleWindow.problem(at, _now());
  }

  // --- the save ------------------------------------------------------------------------------------------------------

  /// Something to post, and nothing holding it back (the website's `canPost`): words, media, a poll, the post a
  /// repost carries, or the article an edited post announces; no upload on its way; no more than 3,000 characters.
  bool get canPost =>
      !busy &&
      !uploading &&
      !tooLong &&
      (length > 0 || hasMedia || poll != null || postedPoll != null || isRepost || editing?.article != null);

  /// The pill's word: Post / Schedule, Save on an edit (Post once a scheduled post's time is cleared), and
  /// "…ing" while it is on its way.
  String get postLabel {
    if (isEdit) {
      if (busy) return ComposerWords.saving;
      return scheduledAt != null && scheduleAt == null ? ComposerWords.post : ComposerWords.save;
    }
    if (busy) return scheduleAt != null ? ComposerWords.scheduling : ComposerWords.posting;
    return scheduleAt != null ? ComposerWords.schedule : ComposerWords.post;
  }

  /// An edit that leaves the words and the video as the post had them: Save sends no body, so the forum keeps the
  /// stored one exactly (its bold, links, mentions of people and companies, any picture set in it), as the forum
  /// composer's `bodyUnchanged` does. Changing who may see or comment, or taking a document off, must not touch the
  /// words.
  bool get keepsBody {
    final edit = editing;
    if (edit == null || words.text != _openedWords || !_photosAsOpened) return false;
    final clip = edit.videos.isEmpty ? null : _storedNameOf(edit.videos.first);
    return video?.uploadId == clip;
  }

  /// What the box would send now. An edit's words are written back into the post's stored markup ([PostMarkup]).
  PostDraft draft() {
    final text = words.text;
    final tagged = mentions.mentionsIn(text);
    final tags = <String>[];
    for (final t in [...hashtagsIn(text), ..._keptTags]) {
      if (!tags.contains(t)) tags.add(t);
    }
    final p = poll;
    final repost = carried;
    final make = keepsBody ? _KeptBodyDraft.new : PostDraft.new;
    return make(
      bodyHtml: _photosAsOpened
          ? _markup?.rebuild(text, tagged) ?? mentionedHtml(text, tagged)
          : _withoutInlinePictures(_markup?.rebuild(text, tagged) ?? mentionedHtml(text, tagged)),
      tags: tags.take(PostLimits.tags).toList(),
      imageIds: [for (final photo in photos) photo.uploadId!],
      imageAlts: [for (final photo in photos) photo.alt],
      videoId: video?.uploadId,
      document: document?.attachment,
      audience: audience,
      commentScope: commentScope,
      scheduledFor: isEdit ? null : scheduleAt,
      pollQuestion: p?.question,
      pollOptions: p?.options ?? const [],
      pollClosesAt: p == null ? null : _now().add(Duration(days: p.days)),
      repostOfId: repost?.id,
      topicCategory: repost?.categoryKey,
      topicSubcategory: repost?.categoryKey == null ? null : repost?.subcategoryKey,
      place: _place,
    );
  }

  /// Writes the post (`TimelineController.createPost` / `updatePost`): the post as saved, or the API's sentence,
  /// which stays above the words with everything typed kept.
  Future<PostBoxOutcome> submit() async {
    if (!canPost) return const PostBoxOutcome.failed(ComposerWords.couldNotPost);
    busy = true;
    error = null;
    _notify();
    final outcome = await _save();
    if (_disposed) return outcome;
    busy = false;
    error = outcome.error;
    _notify();
    return outcome;
  }

  Future<PostBoxOutcome> _save() async {
    final edit = editing;
    if (edit == null) {
      final made = await timeline.createPost(draft());
      final post = made.post;
      if (post == null) return PostBoxOutcome.failed(made.error ?? ComposerWords.couldNotPost);
      // The draft it was written from is posted; a repost never touches the reader's own draft.
      if (keepsDraft) ComposerDrafts.clear(memberId, placeId: _draftPlace);
      return PostBoxOutcome.saved(post, scheduleAt == null ? PostBoxSaved.posted : PostBoxSaved.scheduled);
    }
    final had = edit.file != null;
    final saved = await timeline.updatePost(edit, draft(), removeDocument: had && document == null);
    final post = saved.post;
    if (post == null) return PostBoxOutcome.failed(saved.error ?? ComposerWords.couldNotPost);
    final held = scheduledAt;
    if (held == null) return PostBoxOutcome.saved(post, PostBoxSaved.edited);
    if (scheduleAt == held) return PostBoxOutcome.saved(post, PostBoxSaved.scheduledEdited);
    try {
      await timeline.repository.reschedule(edit.id, scheduleAt);
    } catch (e) {
      return PostBoxOutcome.failed(ApiError.from(e).message);
    }
    if (scheduleAt != null) return PostBoxOutcome.saved(post, PostBoxSaved.scheduledEdited);
    timeline.insertOwnPost(post);
    return PostBoxOutcome.saved(post, PostBoxSaved.postedNow);
  }

  // --- leaving -------------------------------------------------------------------------------------------------------

  /// Only the reader's own blank box keeps a draft: not an edit, not a repost, not a box opened on words handed to it
  /// (the website's rule: its `initialBody` and `repostOf` keep none).
  bool get keepsDraft => !isEdit && !isRepost && !seeded;

  /// The place a fixed box keeps its draft under (one per place, as the website's group box); Home's box keeps its own,
  /// with any place it chose inside it.
  String? get _draftPlace => placeFixed ? _place?.id : null;

  /// What "Save as draft" keeps: what is typed and stored, never a photo still uploading.
  ComposerDraft snapshot() => ComposerDraft(
    text: words.text,
    mentions: mentions.mentionsIn(words.text),
    photos: [
      for (final p in photos)
        if (!p.uploading) p,
    ],
    video: video?.uploading == true ? null : video,
    document: document?.uploading == true ? null : document,
    poll: poll,
    audience: audience,
    commentScope: commentScope,
    place: placeFixed ? null : _place,
  );

  /// Closing would lose something: for a new box, its words or what it carries changed since it opened (who may see
  /// it alone does not count); for an edit, anything that changed.
  bool get dirty => _signature() != _opened;

  String _signature() {
    final carriedNow = [
      for (final p in photos) '${p.uploadId ?? 'k${p.key}'}:${p.alt}',
      'v:${video?.uploadId ?? video?.name}',
      'd:${document?.attachment?.uploadId ?? document?.name}',
      'p:${poll == null ? '' : '${poll!.question}|${poll!.options.join('|')}|${poll!.days}'}',
    ].join(',');
    final settings = isEdit ? '|${audience.name}|${commentScope.name}|${scheduleAt?.toIso8601String()}' : '';
    return '${words.text.trim()}\u0000$carriedNow$settings';
  }

  /// Keeps the box as a draft, or forgets the draft when nothing is left in it.
  void keepDraft() => ComposerDrafts.write(memberId, snapshot(), placeId: _draftPlace);

  void discardDraft() => ComposerDrafts.clear(memberId, placeId: _draftPlace);

  void _say(String sentence) => onNotice?.call(sentence);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    words.removeListener(_wordsChanged);
    _focus?.removeListener(_notify);
    mentions.dispose();
    words.dispose();
    super.dispose();
  }

  static String _bare(String tag) => tag.replaceFirst('#', '').trim().toLowerCase();

  static List<Mention> _mentionsOf(FeedPost post) =>
      post.mentions.isNotEmpty ? post.mentions : ForumJson.mentionsIn(post.bodyHtml);

  /// The stored file a picture is served from (`…/uploads/<file>?w=…` → `<file>`), which an edit sends back as its id.
  static String? _storedName(FeedPicture picture) {
    final url = picture.url;
    if (url != null) return _storedNameOf(url);
    final asset = picture.asset;
    return asset?.split('/').last;
  }

  static String? _storedNameOf(String url) {
    final uri = Uri.tryParse(url);
    final segments = uri?.pathSegments.where((s) => s.isNotEmpty).toList() ?? const [];
    return segments.isEmpty ? null : segments.last;
  }

  @visibleForTesting
  static void resetKeys() => _nextKey = 0;
}

/// The save of an edit that keeps its words ([PostBox.keepsBody]): the `PATCH` without `bodyHtml`, which the forum
/// reads as "keep the body" (it overwrites the body whenever one is sent). The draft still carries the words, for a
/// source that builds the post from it (the demo's).
class _KeptBodyDraft extends PostDraft {
  const _KeptBodyDraft({
    super.bodyHtml,
    super.tags,
    super.imageIds,
    super.imageAlts,
    super.videoId,
    super.document,
    super.audience,
    super.commentScope,
    super.scheduledFor,
    super.pollQuestion,
    super.pollOptions,
    super.pollClosesAt,
    super.repostOfId,
    super.topicCategory,
    super.topicSubcategory,
    super.place,
  });

  @override
  Map<String, Object?> toUpdateJson({required bool linkedinPass, bool removeDocument = false}) =>
      super.toUpdateJson(linkedinPass: linkedinPass, removeDocument: removeDocument)..remove('bodyHtml');
}
