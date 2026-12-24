import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';

import '../../../../core/api/api_error.dart';
import '../../../feed/feed_models.dart';
import '../../../forum/follow_events.dart';
import '../../../forum/forum_models.dart' show ForumAttachment, ForumFile;
import '../../../forum/mentions/mention_controller.dart';
import '../../composer/composer_rules.dart' show composerPhotoExtensions;
import '../../timeline_controller.dart';

/// Asks the phone for one picture for a comment; null when the reader backed out.
typedef CommentPhotoPicker = Future<ForumFile?> Function();

/// The pictures a comment may carry: the API's `forum-attachment` pictures, the post box's list (api_contract §1.3).
/// No GIF: the upload refuses one whatever the website's comment box offers.
const commentPhotoExtensions = composerPhotoExtensions;

Future<ForumFile?> _pickFromPhone() async {
  final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: commentPhotoExtensions);
  if (file == null) return null;
  return ForumFile(bytes: await file.readAsBytes(), name: file.name);
}

/// Where the comment box's photo button gets a picture. A test stands in for the phone's chooser here.
@visibleForTesting
CommentPhotoPicker pickCommentPhoto = _pickFromPhone;

/// The state one comments sheet or post page keeps beside the timeline's controller, which holds the comments
/// themselves (HOME_TIMELINE.md §5.1): the box's words and the people tagged in them (`MentionController`, the
/// forum's "@" picker), whom a reply is to or which comment is being edited, the picture added, which comments' words
/// are open, and whom the reader follows (the rows' "Follow").
///
/// It tells its listeners (the rows) only of changes the rows draw. The box's typing and focus are not among those,
/// so a keystroke never rebuilds or re-measures the comments above the box; the box itself listens to [boxChanges].
class CommentsSession extends ChangeNotifier {
  CommentsSession({required this.controller, required this.item}) {
    mentions = MentionController(search: (q) => controller.repository.forum.mentionable(q))..attach(text, focus);
    _follows = FollowEvents.stream.listen((change) {
      final known = _following;
      if (known == null) return;
      change.follows ? known.add(change.memberId) : known.remove(change.memberId);
      notifyListeners();
    });
    unawaited(_loadFollowing());
  }

  final TimelineController controller;

  /// The post as the feed listed it (the controller acts on a wordless repost's original).
  final FeedPost item;

  final text = TextEditingController();
  final focus = FocusNode(debugLabel: 'comment-box');

  /// What the box redraws on: this session, and also every keystroke and focus change, which only the box shows.
  late final Listenable boxChanges = Listenable.merge([this, text, focus]);
  late final MentionController mentions;
  late final StreamSubscription<FollowChange> _follows;
  bool _disposed = false;

  FeedReply? _replyingTo;
  FeedReply? _editing;
  ForumAttachment? _photo;
  bool _uploading = false;
  bool _sending = false;
  Set<String>? _following;
  final Set<String> _expanded = {};
  final Set<String> _hiding = {};

  /// The comment the box answers (`Replying to <name>`); null for a new comment.
  FeedReply? get replyingTo => _replyingTo;

  /// The reader's comment the box is changing.
  FeedReply? get editing => _editing;

  /// The picture the comment carries.
  ForumAttachment? get photo => _photo;
  bool get uploading => _uploading;
  bool get sending => _sending;

  /// The box holds something (its tools stay out while it does, a picture waiting alone included).
  bool get hasContent => text.text.trim().isNotEmpty || _photo != null;

  /// What the server will take: words, or a picture alone where the server allows one
  /// ([TimelineController.offersPictureOnlyComments], the LinkedIn pass). Portal `main` refuses a comment with no
  /// words ("Write something before posting.", api_contract §5.6), so there Send waits for words.
  bool get canSend => text.text.trim().isNotEmpty || (_photo != null && controller.offersPictureOnlyComments);

  /// The box offers its photo button: on the LinkedIn pass, as the website's comment box does there. The website's
  /// box on portal `main` has none, and `main` refuses a comment that is only a picture.
  bool get offersPhoto => controller.offersPictureOnlyComments;

  /// Whether [reply]'s words are open in full.
  bool isExpanded(FeedReply reply) => _expanded.contains(reply.id);

  /// A hide or its Undo for [reply] is on its way.
  bool isHiding(FeedReply reply) => _hiding.contains(reply.id);

  /// LinkedIn's "Follow" beside a comment's time: someone else, whom the reader does not follow. Nothing until the
  /// reader's follows are known (offering Follow on someone already followed would be wrong).
  bool offersFollow(FeedAuthor author) {
    final known = _following;
    return known != null && author.id.isNotEmpty && author.id != controller.viewerId && !known.contains(author.id);
  }

  Future<void> _loadFollowing() async {
    try {
      final ids = await controller.repository.followingIds();
      if (_disposed) return;
      _following = {...ids};
      notifyListeners();
    } catch (_) {
      // Without the list no comment offers Follow.
    }
  }

  /// "Follow" on a comment: it goes at once; a refusal brings it back and is answered.
  Future<String?> follow(FeedAuthor author) async {
    _following?.add(author.id);
    notifyListeners();
    final error = await controller.setFollowing(author, true);
    if (error != null && !_disposed) {
      _following?.remove(author.id);
      notifyListeners();
    }
    return error;
  }

  /// Once per opening, after the first frame (never from build): on a Connections-only post whose author's relation
  /// read failed before (the card's degree, offline or a busy server), asks once more, so the box or LinkedIn's
  /// sentence can be right again once the phone is back. The controller still waits after a failure before it sends
  /// anything, and a relation never read is the bar's own first ask ([TimelineController.canComment]).
  void askWhoMayComment() {
    final post = controller.postById(item.actionTarget.id) ?? item.actionTarget;
    if (post.commentScope != CommentScope.connections || post.author.id == controller.viewerId) return;
    if (controller.relationFailed(post.author.id)) unawaited(controller.loadRelation(post.author.id));
  }

  /// "… more" on a comment.
  void expand(FeedReply reply) {
    if (_expanded.add(reply.id)) notifyListeners();
  }

  /// Reply: the box answers [reply] and takes the focus.
  void replyTo(FeedReply reply) {
    if (_editing != null) _clearWords();
    _editing = null;
    _replyingTo = reply;
    notifyListeners();
    focus.requestFocus();
  }

  /// Edit: the box holds [reply]'s words (its tagged people kept) until it is saved or cancelled.
  void edit(FeedReply reply) {
    _replyingTo = null;
    _editing = reply;
    _photo = null;
    text.text = reply.body;
    text.selection = TextSelection.collapsed(offset: reply.body.length);
    mentions.seed(reply.mentions);
    notifyListeners();
    focus.requestFocus();
  }

  /// The box's X: back to a new comment (an edit's words leave with it).
  void cancel() {
    if (_editing != null) _clearWords();
    _editing = null;
    _replyingTo = null;
    notifyListeners();
  }

  void _clearWords() {
    text.clear();
    mentions.reset();
  }

  /// The photo button: a picture from the phone, through [edit] (the picture editor, owner 24 Dec 2026) when given,
  /// uploaded through the forum. Null when it went (or the reader backed out of either), else what went wrong.
  Future<String?> attachPhoto({Future<ForumFile?> Function(ForumFile file)? edit}) async {
    if (_uploading || _sending) return null;
    ForumFile? file;
    try {
      file = await pickCommentPhoto();
    } catch (_) {
      return 'Could not open your photos. Try again.';
    }
    if (file == null || _disposed) return null;
    if (edit != null) {
      file = await edit(file);
      if (file == null || _disposed) return null;
    }
    final dot = file.name.lastIndexOf('.');
    final ext = dot < 0 ? '' : file.name.substring(dot + 1).toLowerCase();
    if (!commentPhotoExtensions.contains(ext)) return 'Choose a picture: PNG, JPG or WebP.';
    _uploading = true;
    notifyListeners();
    try {
      final stored = await controller.repository.forum.upload(file);
      if (_disposed) return null;
      _photo = stored;
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    } finally {
      _uploading = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Takes the added picture off.
  void removePhoto() {
    _photo = null;
    notifyListeners();
  }

  /// Sends the box: a new comment, a reply, or the edit. Null when it went (the box empties), else the API's sentence
  /// (a 403 about who may comment included, which the controller also settles on the card).
  Future<String?> send() async {
    if (!canSend || _sending) return null;
    final words = text.text.trim();
    final tagged = mentions.mentionsIn(words);
    _sending = true;
    notifyListeners();
    final editing = _editing;
    final String? error;
    if (editing != null) {
      error = await controller.editReply(item, editing, words, mentions: tagged);
    } else {
      error = await controller.sendReply(item, words, parentId: _replyingTo?.id, mentions: tagged, photo: _photo);
    }
    if (_disposed) return error;
    _sending = false;
    if (error == null) {
      _clearWords();
      _photo = null;
      _editing = null;
      _replyingTo = null;
      focus.unfocus();
    }
    notifyListeners();
    return error;
  }

  /// "I don’t want to see this" ([hidden]) and its Undo.
  Future<String?> hide(FeedReply reply, {bool hidden = true}) async {
    if (!_hiding.add(reply.id)) return null;
    notifyListeners();
    final error = await controller.hideReply(item, reply, hidden: hidden);
    _hiding.remove(reply.id);
    if (!_disposed) notifyListeners();
    return error;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_follows.cancel());
    mentions.dispose();
    text.dispose();
    focus.dispose();
    super.dispose();
  }
}
