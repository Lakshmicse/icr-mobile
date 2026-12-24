import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_controller.dart';
import '../../account/account_models.dart' show PickedPhoto;
import '../../account/widgets/photo_picker.dart' show PictureFrame, editPickedPhoto, maxPhotoBytes;
import '../../feed/feed_models.dart';
import '../../feed/session_viewer.dart' show viewerOf;
import '../../feed/widgets/feed_avatar.dart';
import '../../forum/forum_models.dart' show ForumFile;
import '../../groups/data/post_places.dart' show PostPlaces;
import '../data/timeline_models.dart';
import '../look/li_group_art.dart' show GroupLogoArt;
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../post/timeline_post_screen.dart' show openTimelinePost;
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import '../timeline_scope.dart';
import 'composer_environment.dart';
import 'composer_look.dart';
import 'composer_media.dart';
import 'composer_rules.dart';
import 'composer_sheets.dart';
import 'composer_suggestions.dart';
import 'poll_page.dart';
import 'post_box.dart';
import 'post_settings_sheet.dart';
import 'schedule_sheet.dart';

export 'composer_environment.dart' show ComposerDrafts, ComposerEnvironment;

/// What the post box opens on (HOME_TIMELINE.md §1.12): the words, or straight into adding a photo, a video, a
/// document or a poll.
enum ComposerStart { text, photo, video, document, poll }

/// The post box, full screen (HOME_TIMELINE.md §1.12, spec §6.2, web_behaviour §3.2): a new post, an edit of the
/// reader's own ([editing]: its words, media, audience and comment choice; Save sends `PATCH`) or a repost with
/// thoughts ([repostOf]: the original drawn boxed under the words; it may go with no words). Answers the post as
/// saved, or null when nothing was posted; once it is up the timeline shows a line saying so ("Your post is on the
/// timeline." with "View post", or that a moderator holds it).
///
/// It reads the [TimelineController] and [TimelineNav] above [context] (it is pushed inside the same scope) and, for
/// a test, a [ComposerEnvironment] (the file choosers, the pickers, the clock, the person writing).
///
/// Where the post goes (GROUPS.md §2.21): [place] fixes it to one of the reader's member groups, chapters or councils
/// (a group page's compose button): the head names the place, the reader's photo carries a member group's logo, the
/// placeholder is the website's group box's, the draft is kept for that place, and the box says nothing once it is
/// posted (the page that opened it does). [placeNotice] is a line under the head (a group whose managers review its
/// posts). [initialText] is the words the box opens with (a group's "Share in a post"); no draft is read or kept for
/// them. A new post of Home's box may be sent to a place under "Post to … Group", from the [PostPlaces] above
/// [context]: the box is pushed above the session's providers, so they are read here, before the push, and handed on
/// (none in reach, a test: no "Group" row).
Future<FeedPost?> openPostComposer(
  BuildContext context, {
  FeedPost? editing,
  FeedPost? repostOf,
  ComposerStart start = ComposerStart.text,
  FeedGroupRef? place,
  String? placeNotice,
  String? initialText,
}) {
  final environment = context.read<ComposerEnvironment?>() ?? const ComposerEnvironment();
  final viewer = environment.viewer ?? viewerOf(context.read<AuthController?>()?.user);
  // A repost goes to no place; an edit keeps its own, and asks only for a member group's logo.
  final places = repostOf == null ? context.read<PostPlaces?>() : null;
  return TimelineScope.push<FeedPost>(
    context,
    (_) => PostComposerScreen(
      editing: editing,
      // A wordless repost's card is its original; a repost with words carries the post it carried.
      carried: repostOf == null ? null : _carriedBy(repostOf.actionTarget),
      start: start,
      environment: environment,
      viewer: viewer,
      opener: context,
      place: editing == null ? place : null,
      placeNotice: placeNotice,
      initialText: initialText,
      places: places,
    ),
    fullscreenDialog: true,
  );
}

/// What "Repost with thoughts" on [card] carries under the words: the website's `originalOf` (the post a repost with
/// words carried, else the card itself), which "Repost instantly" reposts too. The forum follows only a wordless repost
/// back to its original (`repostable`), so sending the card itself would repost the repost: its author told, its count
/// raised, the post it carried nowhere in the box. The repost is filed under the card's own topic and tags, as the
/// website's `repostKeepsOf(thread)` files it.
FeedPost _carriedBy(FeedPost card) {
  final first = card.repostOf;
  if (first == null) return card;
  return FeedPost(
    id: first.id,
    slug: first.slug,
    author: first.author,
    createdAt: first.createdAt,
    title: first.title,
    body: first.excerpt,
    kind: first.kind,
    images: first.images,
    imageAlts: first.imageAlts,
    videos: first.videos,
    article: first.article,
    categoryKey: card.categoryKey,
    subcategoryKey: card.subcategoryKey,
    tags: card.tags,
  );
}

/// The post box's page. Open it with [openPostComposer].
class PostComposerScreen extends StatefulWidget {
  const PostComposerScreen({
    super.key,
    required this.environment,
    required this.viewer,
    this.editing,
    this.scheduledAt,
    this.carried,
    this.start = ComposerStart.text,
    this.opener,
    this.place,
    this.placeNotice,
    this.initialText,
    this.places,
  });

  final FeedPost? editing;

  /// When [editing] is a scheduled post (opened from the Scheduled list), the time it holds.
  final DateTime? scheduledAt;
  final FeedPost? carried;
  final ComposerStart start;
  final ComposerEnvironment environment;
  final FeedAuthor viewer;

  /// The screen the box was opened from: where the line after posting shows, and "View post" opens the post.
  final BuildContext? opener;

  /// The place a new post is fixed to (a group page's compose button), GROUPS.md §2.21.
  final FeedGroupRef? place;

  /// A line under the head (a group whose managers review its posts).
  final String? placeNotice;

  /// The words the box opens with (a group's "Share in a post"); no draft is read or kept for them.
  final String? initialText;

  /// The places "Post to … Group" offers, read from the opener's context before the box was pushed.
  final PostPlaces? places;

  @override
  State<PostComposerScreen> createState() => _PostComposerScreenState();
}

class _PostComposerScreenState extends State<PostComposerScreen> {
  final _focus = FocusNode(debugLabel: 'composer-words');
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  PostBox? _box;
  bool _openFailed = false;
  bool _reviewed = false;
  bool _closing = false;

  TimelineController get _timeline => context.read<TimelineController>();

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    if (editing == null || editing.detailLoaded) {
      _make(editing);
    } else {
      unawaited(_readWhole(editing));
    }
    if (editing == null) unawaited(_readAccess());
  }

  /// An edit starts from the post read whole (`GET /forum/threads/:slug`): a card has only part of it on portal
  /// `main`, and an edit saved from that would cut the words.
  Future<void> _readWhole(FeedPost editing) async {
    final whole = await _timeline.fullPost(editing);
    if (!mounted) return;
    if (whole == null && !editing.hasWholeText) {
      setState(() => _openFailed = true);
      return;
    }
    setState(() => _make(whole ?? editing));
  }

  /// The reader's first posts wait for a moderator (`GET /forum/me`): the box says so before they write.
  Future<void> _readAccess() async {
    try {
      final access = await _timeline.repository.forum.access();
      if (mounted && access.requiresApproval) setState(() => _reviewed = true);
    } catch (_) {
      // Nothing said: the line after posting says so if it is held.
    }
  }

  void _make(FeedPost? editing) {
    final timeline = _timeline;
    final memberId = timeline.viewerId ?? widget.viewer.id;
    final place = widget.place;
    final box = PostBox(
      timeline: timeline,
      memberId: memberId,
      editing: editing,
      scheduledAt: widget.scheduledAt,
      carried: widget.carried,
      place: place,
      places: widget.places,
      initialText: widget.initialText,
      // A box fixed to a place keeps its draft under that place; words handed to the box read none.
      draft: widget.initialText != null ? null : ComposerDrafts.read(memberId, placeId: place?.id),
      now: widget.environment.now,
    )..onNotice = _notice;
    box.attachFocus(_focus);
    _box = box;
    if (editing == null && widget.carried == null && widget.start != ComposerStart.text) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        switch (widget.start) {
          case ComposerStart.photo:
            unawaited(_addPhotos());
          case ComposerStart.video:
            unawaited(_addVideo());
          case ComposerStart.document:
            unawaited(_addDocument());
          case ComposerStart.poll:
            unawaited(_openPoll());
          case ComposerStart.text:
            break;
        }
      });
    }
  }

  @override
  void dispose() {
    _box?.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// A passing sentence (a refused photo, a file too large), floating above the foot so the round buttons stay free.
  void _notice(String sentence) {
    final messenger = _messenger.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('composer-notice'),
          content: Text(sentence),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(LiLook.sheetPad, 0, LiLook.sheetPad, ComposerLook.foot + 8),
        ),
      );
  }

  // --- adding to the post ---------------------------------------------------------------------------------------------

  /// What the phone's chooser answered; nothing when it could not open (a refused permission), as when the reader
  /// backs out of it.
  static Future<T?> _ask<T>(Future<T> Function() pick) async {
    try {
      return await pick();
    } on Exception {
      return null;
    }
  }

  Future<void> _addPhotos() async {
    final box = _box!;
    final refused = box.photoRefusal;
    if (refused != null) return _notice(refused);
    final files = await _ask(widget.environment.pickPhotos);
    if (files == null || !mounted) return;
    await box.addPhotos(files);
  }

  Future<void> _addVideo() async {
    final box = _box!;
    final refused = box.videoRefusal;
    if (refused != null) return _notice(refused);
    final file = await _ask(widget.environment.pickVideo);
    if (file == null || !mounted) return;
    await box.setVideoFile(file);
  }

  Future<void> _addDocument() async {
    final box = _box!;
    final refused = box.documentRefusal;
    if (refused != null) return _notice(refused);
    final file = await _ask(widget.environment.pickDocument);
    if (file == null || !mounted) return;
    await box.setDocumentFile(file);
  }

  Future<void> _openPoll() async {
    final box = _box!;
    final refused = box.pollRefusal;
    if (refused != null) return _notice(refused);
    final poll = await openPollPage(context, initial: box.poll);
    if (poll != null && mounted) box.setPoll(poll);
  }

  Future<void> _more() async {
    final box = _box!;
    final add = await showAddSheet(context, offersPoll: !box.isEdit, hasPoll: box.poll != null);
    if (!mounted) return;
    switch (add) {
      case ComposerAdd.photo:
        await _addPhotos();
      case ComposerAdd.video:
        await _addVideo();
      case ComposerAdd.document:
        await _addDocument();
      case ComposerAdd.poll:
        await _openPoll();
      case null:
        break;
    }
  }

  Future<void> _editAlt(ComposerPhoto photo) async {
    final box = _box!;
    final index = box.photos.indexWhere((p) => p.key == photo.key);
    final alt = await showAltSheet(context, initial: photo.alt, index: index < 0 ? 0 : index);
    if (alt != null && mounted) box.setAlt(photo.key, alt);
  }

  /// The pencil on a photo: the picture editor at the photo's own shape (the website's `MediaEditor` → Edit), and the
  /// edited photo in its place, ALT text kept. Nothing changes when the reader backs out or leaves it as it was.
  Future<void> _editPhoto(ComposerPhoto photo) async {
    final bytes = photo.bytes;
    if (bytes == null) return;
    final chosen = PickedPhoto(bytes: bytes, name: photo.name);
    final edited = await editPickedPhoto(context, chosen, PictureFrame.ownShape, max: maxPhotoBytes);
    if (edited == null || identical(edited, chosen) || !mounted) return;
    await _box!.replacePhoto(photo, ForumFile(bytes: edited.bytes, name: edited.name));
  }

  Future<void> _schedule() => showScheduleSheet(
    context,
    box: _box!,
    environment: widget.environment,
    onEdit: _editScheduled,
    onNotice: _notice,
  );

  /// "Edit post" on the Scheduled list: the box takes that post up in place of what it held. A new post of the
  /// reader's own is kept as a draft first (as closing would keep it); other changes are theirs to let go.
  Future<void> _editScheduled(ScheduledPost scheduled) async {
    final box = _box!;
    if (box.dirty) {
      if (box.keepsDraft) {
        box.keepDraft();
      } else {
        final choice = await showLeaveSheet(context, draft: false, edit: box.isEdit);
        if (choice != LeaveChoice.discard || !mounted) return;
      }
    }
    if (!mounted) return;
    final controller = context.read<TimelineController>();
    final nav = context.read<TimelineNav>();
    _closing = true;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<FeedPost>(
        fullscreenDialog: true,
        builder: (_) => TimelineScope(
          controller: controller,
          nav: nav,
          observeLifecycle: false,
          child: PostComposerScreen(
            editing: scheduled.post,
            scheduledAt: scheduled.at,
            environment: widget.environment,
            viewer: widget.viewer,
            opener: widget.opener,
            places: widget.places,
          ),
        ),
      ),
    );
  }

  Future<void> _settings() => showPostSettings(context, _box!);

  // --- posting and leaving -------------------------------------------------------------------------------------------

  Future<void> _post() async {
    final box = _box!;
    if (!box.canPost) return;
    // A time that came too close while the box stayed open is chosen again, the reason shown.
    final problem = box.scheduleProblem;
    if (problem != null) {
      _notice(ScheduleWindow.sentence(problem));
      return _schedule();
    }
    final outcome = await box.submit();
    final post = outcome.post;
    if (post == null || !mounted) return;
    final saved = outcome.saved!;
    _say(post, saved);
    _closing = true;
    // A box fixed to a place answers the post its page puts first in its list; a post scheduled there is in no list
    // until its time, so that page is answered nothing and the box says when it goes up.
    Navigator.of(context).pop(box.placeFixed && saved == PostBoxSaved.scheduled ? null : post);
  }

  /// The line the timeline shows once the box has closed.
  void _say(FeedPost post, PostBoxSaved saved) {
    final opener = widget.opener;
    final messenger = opener != null && opener.mounted ? ScaffoldMessenger.maybeOf(opener) : null;
    if (messenger == null) return;
    final box = _box!;
    final String text;
    var view = false;
    switch (saved) {
      case PostBoxSaved.posted:
        // A box fixed to a place (a group page's compose button) says nothing: the page that opened it says where the
        // post went (GROUPS.md §2.2.7).
        if (box.placeFixed) return;
        if (post.pending) {
          text = ComposerWords.postHeld;
        } else if (post.heldForGroup) {
          text = ComposerWords.postHeldForGroup;
        } else if (box.isRepost) {
          text = ComposerWords.reposted;
        } else if (box.place?.kind == FeedGroupKind.group) {
          // Sent to one of the reader's groups from "Post to … Group" (a chapter or a council keeps Home's line).
          text = ComposerWords.postedToGroup;
          view = true;
        } else {
          text = ComposerWords.postLive;
          view = true;
        }
      case PostBoxSaved.scheduled:
        text = ComposerWords.scheduledAt(scheduleLabel(box.scheduleAt!, widget.environment.now()));
      case PostBoxSaved.scheduledEdited:
        text = ComposerWords.scheduledSaved;
      case PostBoxSaved.postedNow:
        text = ComposerWords.postedNow;
        view = true;
      case PostBoxSaved.edited:
        return;
    }
    messenger.showSnackBar(
      SnackBar(
        key: const ValueKey('composer-done'),
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        // The website's toast goes after 5 s (ShareUpdateCard). Since Flutter 3.38 a bar with an action stays until
        // it is pressed unless it says otherwise (tester report B1, 11 Dec 2026).
        duration: const Duration(seconds: 5),
        persist: false,
        action: view && opener != null
            ? SnackBarAction(
                label: ComposerWords.viewPost,
                onPressed: () {
                  if (opener.mounted) unawaited(openTimelinePost(opener, post));
                },
              )
            : null,
      ),
    );
  }

  /// The X and the phone's back: a box that holds something asks first (keep it as a draft, or let it go).
  Future<void> _close() async {
    final box = _box;
    if (_closing) return;
    if (box == null) return _leave();
    if (box.busy) return;
    if (!box.dirty) return _leave();
    if (box.keepsDraft && box.snapshot().isEmpty) {
      box.discardDraft();
      return _leave();
    }
    final choice = await showLeaveSheet(context, draft: box.keepsDraft, edit: box.isEdit);
    if (!mounted) return;
    switch (choice) {
      case LeaveChoice.keepEditing:
        return;
      case LeaveChoice.saveDraft:
        box.keepDraft();
      case LeaveChoice.discard:
        if (box.keepsDraft) box.discardDraft();
    }
    _leave();
  }

  void _leave() {
    _closing = true;
    Navigator.of(context).pop();
  }

  // --- the page ------------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final box = _box;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: const Color(0x00000000)),
        child: ScaffoldMessenger(
          key: _messenger,
          child: Scaffold(
            key: const ValueKey('composer'),
            backgroundColor: LiLook.white,
            body: SafeArea(
              child: box == null
                  ? _Opening(failed: _openFailed, onClose: _leave)
                  : ListenableBuilder(listenable: box, builder: (context, _) => _page(box)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(PostBox box) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(
          box: box,
          viewer: widget.viewer,
          onClose: _close,
          onSettings: _settings,
          onSchedule: _schedule,
          onPost: _post,
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: _body(box)),
              Positioned(left: 0, right: 0, bottom: 0, child: ComposerSuggestions(box: box)),
            ],
          ),
        ),
        _Foot(box: box, now: widget.environment.now, onPhoto: _addPhotos, onMore: _more, onSchedule: _schedule),
      ],
    );
  }

  Widget _body(PostBox box) {
    final carried = box.carried;
    final media = <Widget>[
      if (box.photos.isNotEmpty)
        ComposerPhotos(
          photos: box.photos,
          onRemove: (p) => box.removePhoto(p.key),
          onAlt: _editAlt,
          onEdit: _editPhoto,
        ),
      if (box.video != null) ComposerVideoTile(video: box.video!, onRemove: box.removeVideo),
      if (box.document != null) ComposerDocumentStrip(document: box.document!, onRemove: box.removeDocument),
      if (box.poll != null)
        ComposerPollCard(
          key: const ValueKey('composer-poll'),
          question: box.poll!.question,
          options: box.poll!.options,
          foot: ComposerWords.pollRuns(box.poll!.days),
          onEdit: _openPoll,
          onRemove: box.removePoll,
        ),
      if (box.postedPoll != null)
        ComposerPollCard(
          key: const ValueKey('composer-poll-posted'),
          // Only the poll's own question, as the card draws it: a post's title is its opening line, which on portal
          // `main` (no poll question) is the question already in the words, or "Shared a post".
          question: box.postedPoll!.question ?? '',
          options: [for (final o in box.postedPoll!.options) o.label],
          foot: ComposerWords.pollFixed,
        ),
      if (carried != null) ComposerRepostBox(post: carried),
    ];
    return GestureDetector(
      // A tap in the empty page below the words puts the caret in them, as LinkedIn's whole page is its field.
      behavior: HitTestBehavior.translucent,
      onTap: () => _focus.requestFocus(),
      child: SingleChildScrollView(
        key: const ValueKey('composer-scroll'),
        // Room under the words for the "@" or "#" list docked over the foot of the page, so the line being typed can
        // scroll above it.
        padding: EdgeInsets.only(bottom: box.listing ? ComposerSuggestions.maxHeight : LiLook.sheetPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.placeNotice != null && !box.isEdit) _PlaceNotice(text: widget.placeNotice!),
            if (box.error != null)
              _Line(key: const ValueKey('composer-error'), text: box.error!, color: ComposerLook.danger),
            if (_reviewed && !box.isEdit)
              const _Line(
                key: ValueKey('composer-reviewed'),
                text: ComposerWords.firstPostsReviewed,
                color: LiLook.secondary,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ComposerLook.wordsLeft,
                ComposerLook.wordsTop,
                ComposerLook.wordsRight,
                0,
              ),
              // The words take LinkedIn's 48 dp field until something follows them, then only what they need (the
              // website's box does the same).
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: media.isEmpty ? ComposerLook.wordsMinHeight : 0),
                child: _Words(box: box, focus: _focus, autofocus: widget.start == ComposerStart.text),
              ),
            ),
            for (final m in media)
              Padding(padding: const EdgeInsets.fromLTRB(LiLook.side, ComposerLook.mediaTop, LiLook.side, 0), child: m),
          ],
        ),
      ),
    );
  }
}

/// While an edit's post is read whole: the X, and a spinner or the reason it could not be opened.
class _Opening extends StatelessWidget {
  const _Opening({required this.failed, required this.onClose});

  final bool failed;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: ComposerLook.head,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: _CloseButton(onTap: onClose),
        ),
      ),
      Expanded(
        child: Center(
          child: failed
              ? Padding(
                  padding: const EdgeInsets.all(LiLook.sheetPad),
                  child: Text(
                    ComposerWords.couldNotOpen,
                    key: const ValueKey('composer-open-failed'),
                    style: LiType.commentHint,
                    textAlign: TextAlign.center,
                  ),
                )
              : const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2, color: LiLook.blue),
                ),
        ),
      ),
    ],
  );
}

/// A sentence above the words: the API's refusal of the last save, or that the reader's first posts are read first.
class _Line extends StatelessWidget {
  const _Line({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(ComposerLook.wordsLeft, 12, ComposerLook.wordsRight, 0),
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: LiType.repliesNotice.copyWith(color: color),
        textHeightBehavior: liParagraph,
      ),
    ),
  );
}

/// The line under the head of a box fixed to a place that says how the place treats a post (GROUPS.md §2.21: the
/// website's caption under a group's box, "Posts in this group are reviewed by its managers before the group sees
/// them."): 12 sp 400 #666666, at the words' left edge.
class _PlaceNotice extends StatelessWidget {
  const _PlaceNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(ComposerLook.wordsLeft, 0, ComposerLook.wordsRight, 0),
    child: Text(
      text,
      key: const ValueKey('composer-place-notice'),
      style: LiType.composerSubline.copyWith(height: 1.25),
      textHeightBehavior: liParagraph,
    ),
  );
}

/// The reader's 40 dp photo, carrying the place's logo when the post goes to a member group (LI-MEM §9.1): a 17.9 dp
/// white square over the photo's lower right, overhanging it 2.3 dp right and 3.8 dp down, holding the logo fitted
/// (the default logo art while it is read, or when the group has none).
class _Photo extends StatelessWidget {
  const _Photo({required this.box, required this.viewer});

  final PostBox box;
  final FeedAuthor viewer;

  /// The badge's side and how far it overhangs the photo (LI-MEM §9.1).
  static const _badge = 17.9;
  static const _overhangRight = 2.3;
  static const _overhangDown = 3.8;

  /// The white frame around the logo inside the badge: the website's 2 px of its 32 px badge, here 3 px (1.14 dp).
  static const _frame = 3 * LiLook.refPx;

  @override
  Widget build(BuildContext context) {
    final photo = FeedAvatar(
      photo: viewer.photo,
      initials: viewer.initials,
      size: LiLook.composerPhoto,
      label: viewer.name,
    );
    if (!box.showsBadge) return photo;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        photo,
        Positioned(
          right: -_overhangRight,
          bottom: -_overhangDown,
          child: KeyedSubtree(
            key: const ValueKey('composer-place-badge'),
            child: GroupLogoArt(logo: box.placeLogo, size: _badge, frame: _frame),
          ),
        ),
      ],
    );
  }
}

/// The head (spec §6.2, `li/composer.xml`): the X in its 48.4 dp box at the left edge, the reader's 40 dp photo, then
/// "Anyone ▾" over "Comments: Anyone" (both open Post settings), and at the right the clock's 32 dp disc and the
/// 57.9 x 32 dp Post pill, 8 dp apart and 16 dp from the edge. Everything is centred on the band's middle.
class _Head extends StatelessWidget {
  const _Head({
    required this.box,
    required this.viewer,
    required this.onClose,
    required this.onSettings,
    required this.onSchedule,
    required this.onPost,
  });

  final PostBox box;
  final FeedAuthor viewer;
  final VoidCallback onClose;
  final VoidCallback onSettings;
  final VoidCallback onSchedule;
  final VoidCallback onPost;

  @override
  Widget build(BuildContext context) {
    final audience = box.place?.name ?? ComposerWords.audience(box.audience);
    final subline = ComposerWords.comments(box.commentScope);
    // Each control sits at its own whole-pixel top, as Android placed it (centring would put the X and the photo half
    // a pixel higher).
    return SizedBox(
      height: ComposerLook.head,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: ComposerLook.closeTop),
            child: _CloseButton(onTap: onClose),
          ),
          const SizedBox(width: ComposerLook.closeToPhoto),
          Padding(
            padding: const EdgeInsets.only(top: ComposerLook.photoTop),
            child: KeyedSubtree(
              key: const ValueKey('composer-photo'),
              child: _Photo(box: box, viewer: viewer),
            ),
          ),
          const SizedBox(width: ComposerLook.photoToText),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: ComposerLook.textTop),
              child: Semantics(
                button: true,
                label: 'Post settings: $audience, $subline',
                excludeSemantics: true,
                child: GestureDetector(
                  key: const ValueKey('composer-settings-open'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onSettings,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        key: const ValueKey('composer-audience'),
                        height: ComposerLook.audienceRow,
                        // The word's line from the row's top, as LinkedIn's (its baseline 34 px down the 43 px row).
                        child: Align(
                          alignment: AlignmentDirectional.topStart,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  audience,
                                  style: LiType.composerAudience,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: ComposerLook.caretGap),
                              Transform.translate(
                                offset: const Offset(0, ComposerLook.caretDrop),
                                child: const LiIcon(LiGlyph.caretDown, size: 16, color: LiLook.text),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(
                        height: ComposerLook.sublineRow,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            subline,
                            key: const ValueKey('composer-subline'),
                            style: LiType.composerSubline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (box.canSchedule) ...[
            Padding(
              padding: const EdgeInsets.only(top: ComposerLook.closeTop),
              child: _Disc(
                key: const ValueKey('composer-schedule'),
                label: ComposerWords.schedulePost,
                onTap: box.busy ? null : onSchedule,
                child: LiIcon(
                  LiGlyph.clock,
                  size: ComposerLook.clockGlyph,
                  color: box.scheduleAt != null ? LiLook.blue : ComposerLook.onDisc,
                ),
              ),
            ),
            const SizedBox(width: ComposerLook.discGap),
          ],
          Padding(
            padding: const EdgeInsets.only(top: ComposerLook.closeTop),
            child: _PostPill(label: box.postLabel, enabled: box.canPost, onTap: onPost),
          ),
          const SizedBox(width: ComposerLook.headRight),
        ],
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: ComposerWords.close,
    excludeSemantics: true,
    child: InkResponse(
      key: const ValueKey('composer-close'),
      onTap: onTap,
      radius: ComposerLook.closeBox / 2,
      child: const SizedBox.square(
        dimension: ComposerLook.closeBox,
        child: Center(child: LiIcon(LiGlyph.close, size: ComposerLook.closeGlyph)),
      ),
    ),
  );
}

/// "Post" (spec §6.2): a 57.9 x 32 dp pill, #E8E8E8 with #A3A3A3 words until there is something to post, then
/// #0A66C2 with white ones; "Schedule" once a time is set, "Save" on an edit, and "Posting…" on its way.
class _PostPill extends StatelessWidget {
  const _PostPill({required this.label, required this.enabled, required this.onTap});

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: enabled,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      key: const ValueKey('composer-post'),
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: SizedBox(
        height: _touch,
        child: Center(
          child: Container(
            constraints: const BoxConstraints(minWidth: LiLook.postPillWidth),
            height: ComposerLook.disc,
            padding: const EdgeInsets.symmetric(horizontal: ComposerLook.postPad),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: enabled ? LiLook.blue : LiLook.divider,
              borderRadius: BorderRadius.circular(LiLook.roundButton / 2),
            ),
            child: Text(label, style: enabled ? LiType.postButton : LiType.postButtonDisabled, maxLines: 1),
          ),
        ),
      ),
    ),
  );
}

/// The round buttons' and the pill's touch height (the dump's 48 dp boxes around them, 126 px).
const _touch = 126 * LiLook.refPx;

/// A 32 dp round #E8E8E8 button (the clock, the photo, the "+"), 48 dp tall to the touch.
class _Disc extends StatelessWidget {
  const _Disc({super.key, required this.label, required this.onTap, required this.child});

  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: ComposerLook.disc,
        height: _touch,
        child: Center(
          child: Container(
            width: ComposerLook.disc,
            height: ComposerLook.disc,
            decoration: const BoxDecoration(color: LiLook.divider, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// The words: LinkedIn's "Share your thoughts ..." (18 sp #666666) at 12.2 dp, or "What do you want to talk about?" in a
/// box fixed to a place; what is typed in 18 sp #1A1A1A on the 1.25 pitch, mentions and `#topics` drawn as links; as
/// many lines as it takes.
class _Words extends StatelessWidget {
  const _Words({required this.box, required this.focus, required this.autofocus});

  final PostBox box;
  final FocusNode focus;
  final bool autofocus;

  /// Escape on a hardware keyboard closes the "@" or "#" list being shown, not the box.
  KeyEventResult _escape(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
    if (box.mentions.open) {
      box.mentions.dismiss();
      return KeyEventResult.handled;
    }
    if (box.hashtagQuery != null) {
      box.dismissHashtags();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _escape,
    child: DefaultTextHeightBehavior(
      textHeightBehavior: liParagraph,
      child: TextField(
        key: const ValueKey('composer-field'),
        controller: box.words,
        focusNode: focus,
        autofocus: autofocus,
        style: LiType.composerInput,
        cursorColor: LiLook.text,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        maxLines: null,
        // The caret's line stays clear of the "@" or "#" list while one is showing.
        scrollPadding: EdgeInsets.fromLTRB(20, 20, 20, box.listing ? ComposerSuggestions.maxHeight + 20 : 20),
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          // A box fixed to a place asks as the website's group box does (ICR has no per-group prompt).
          hintText: box.placeFixed ? ComposerWords.groupPlaceholder : ComposerWords.placeholder,
          hintStyle: LiType.composerHint,
        ),
      ),
    ),
  );
}

/// The foot (spec §6.2): the character count and the scheduled time at the left, and at the right the 32 dp photo
/// and "+" discs, 8 dp apart and 12.2 dp from the edge, in the middle of a 64 dp band above the keyboard (or the
/// gesture area). A repost with thoughts carries nothing else, so it has no discs.
class _Foot extends StatelessWidget {
  const _Foot({
    required this.box,
    required this.now,
    required this.onPhoto,
    required this.onMore,
    required this.onSchedule,
  });

  final PostBox box;
  final DateTime Function() now;
  final VoidCallback onPhoto;
  final VoidCallback onMore;
  final VoidCallback onSchedule;

  @override
  Widget build(BuildContext context) {
    final at = box.scheduleAt;
    return SizedBox(
      height: ComposerLook.foot,
      child: Row(
        children: [
          const SizedBox(width: ComposerLook.footSide),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (at != null && box.canSchedule) _ScheduledLine(box: box, at: at, now: now(), onChange: onSchedule),
                if (box.showCount)
                  Text(
                    ComposerWords.charsLeft(box.charsLeft),
                    key: const ValueKey('composer-count'),
                    style: box.tooLong
                        ? LiType.composerSubline.copyWith(color: ComposerLook.danger)
                        : LiType.composerSubline,
                  ),
              ],
            ),
          ),
          if (box.takesMedia) ...[
            _Disc(
              key: const ValueKey('composer-media'),
              label: ComposerWords.addPhoto,
              onTap: onPhoto,
              child: const LiIcon(LiGlyph.image, size: ComposerLook.imageGlyph, color: ComposerLook.onDisc),
            ),
            const SizedBox(width: ComposerLook.discGap),
            _Disc(
              key: const ValueKey('composer-more'),
              label: ComposerWords.more,
              onTap: onMore,
              child: const LiIcon(LiGlyph.plus, size: ComposerLook.plusGlyph, color: ComposerLook.onDisc),
            ),
          ],
          const SizedBox(width: ComposerLook.footSide),
        ],
      ),
    );
  }
}

/// "Scheduled for Wed, 25 Nov, 3:15 pm  Change  X" (the website's foot line).
class _ScheduledLine extends StatelessWidget {
  const _ScheduledLine({required this.box, required this.at, required this.now, required this.onChange});

  final PostBox box;
  final DateTime at;
  final DateTime now;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final when = scheduleLabel(at, now);
    return Row(
      key: const ValueKey('composer-scheduled-line'),
      children: [
        const LiIcon(LiGlyph.clock, size: 16, color: LiLook.secondary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            ComposerWords.scheduledFor(when),
            style: LiType.composerSubline,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Semantics(
          button: true,
          label: ComposerWords.changeTime,
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('composer-schedule-change'),
            behavior: HitTestBehavior.opaque,
            onTap: box.busy ? null : onChange,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Text(ComposerWords.changeTime, style: LiType.cta),
            ),
          ),
        ),
        Semantics(
          button: true,
          label: ComposerWords.clearTime,
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('composer-schedule-clear'),
            behavior: HitTestBehavior.opaque,
            onTap: box.busy ? null : () => box.setSchedule(null),
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: LiIcon(LiGlyph.close, size: 16, color: LiLook.secondary),
            ),
          ),
        ),
      ],
    );
  }
}
