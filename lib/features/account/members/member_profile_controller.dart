import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_error.dart';
import '../../network/connections/connect_controller.dart';
import '../../network/connections/connections_repository.dart';
import '../../network/network_events.dart';
import '../account_models.dart';
import '../account_repository.dart';
import 'member_extras_repository.dart';
import 'member_preview.dart';

/// Another member's public page: their profile, their latest discussions, and
/// the two things a visitor does to them, follow and message.
///
/// [preview] is what the opener holds of the member (My Profile's own, `MemberPreview.mine`). It is kept only when it
/// names this page's member, and served only while the page is first read (B4, 11 Dec 2026).
///
/// With [connections] the page also reads how the reader stands to the member ([connect]: the degree, the connection
/// counts, an invitation either way); with [extras], a mentor's offerings and more profiles to follow. Neither read
/// fails the page, and neither is made without its repository, so a page given neither is the page as it was.
class MemberProfileController extends ChangeNotifier {
  MemberProfileController(this.repository, this.idOrSlug, {MemberPreview? preview, this.connections, this.extras})
    : _preview = preview != null && preview.matches(idOrSlug) ? preview : null {
    _networkChanges = NetworkEvents.stream.listen(_onNetwork);
  }

  late final StreamSubscription<NetworkChange> _networkChanges;

  final AccountRepository repository;

  /// The network's calls (P08); null leaves the network's parts off the page.
  final ConnectionsRepository? connections;

  /// The side cards' calls (P08); null leaves Mentor Offerings and More Profiles for You off the page.
  final MemberExtrasRepository? extras;

  /// The member's id or profile slug (`/members/<slug>`).
  final String idOrSlug;

  MemberProfile? member;
  bool loading = true;

  /// What to draw while the page is first read. The first answer, the page or a refusal, drops it for good, so Try
  /// Again opens on the outline; nothing of it is ever kept in [member].
  MemberPreview? get preview => member == null && loading ? _preview : null;
  MemberPreview? _preview;

  /// Why the page could not be read, and the status the API gave (404: hidden or gone).
  String? loadError;
  int? loadStatus;

  List<ForumPost> posts = const [];
  bool postsFailed = false;

  /// A follow or unfollow is on its way.
  bool following = false;

  /// A message thread is being opened.
  bool messaging = false;

  /// What the last follow, unfollow or message was refused with.
  String? actionError;

  /// How the reader stands to the member, and the Connect button's steps; built once the page is read, when there is
  /// a [connections] repository. Its changes are passed on to this page's listeners.
  ConnectController? get connect => _connect;
  ConnectController? _connect;

  /// What the mentor has on sale; none for a member who does not mentor, before it is read, or when it fails.
  MemberOfferings offerings = MemberOfferings.none;

  /// People the reader might follow (signed in only); empty before it is read or when it fails.
  List<MemberSuggestion> suggestions = const [];

  /// The website shows five; two more are asked for, so that leaving out the member being read and the reader still
  /// leaves five.
  static const suggestionsAsked = 7;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    unawaited(_networkChanges.cancel());
    _connect?.removeListener(_notify);
    _connect?.dispose();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Reads the page, and draws it as soon as the profile is in; the discussions are read after it and fill in under
  /// it. The returned future (a pull to refresh) completes once both are back.
  Future<void> load({bool refresh = false}) async {
    if (!refresh || member == null) {
      loading = true;
      loadError = null;
      loadStatus = null;
      _notify();
    }
    final MemberProfile m;
    try {
      m = await repository.member(idOrSlug);
    } catch (e) {
      final error = ApiError.from(e);
      if (member == null || !refresh) {
        loadError = error.message;
        loadStatus = error.statusCode;
      } else {
        actionError = error.message;
      }
      _preview = null;
      loading = false;
      _notify();
      return;
    }
    member = m;
    _preview = null;
    loadError = null;
    loadStatus = null;
    loading = false;
    final firstRead = _connect == null;
    _startConnect(m);
    _notify();
    // The relation and the side cards are read beside the discussions; each tells the page itself when it is in.
    final side = Future.wait([if (!firstRead) _refreshConnect(), _loadExtras(m)]);
    // The page does not wait for the discussions, and does not fail with them.
    await _loadPosts(m.id);
    _notify();
    await side;
  }

  /// Builds the relation's controller once, for the member's account id (the page may be opened by slug).
  void _startConnect(MemberProfile m) {
    final repo = connections;
    if (repo == null || _connect != null) return;
    final c = ConnectController(repository: repo, userId: m.id, onTieChanged: rereadMember);
    c.addListener(_notify);
    _connect = c;
    c.load();
  }

  Future<void> _refreshConnect() async => _connect?.refresh();

  Future<void> _loadExtras(MemberProfile m) async {
    final repo = extras;
    if (repo == null) return;
    final mentor = m.mentorProfileId;
    await Future.wait([
      if (mentor != null)
        repo
            .offerings(mentor, m.id)
            .then((o) => offerings = o, onError: (Object _) => offerings = MemberOfferings.none),
      if (m.signedIn)
        repo
            .suggestions(limit: suggestionsAsked)
            .then((p) => suggestions = p, onError: (Object _) => suggestions = const []),
    ]);
    _notify();
  }

  /// The two connected or stopped being connected elsewhere in the app (My Network, the search, Home's people; NETWORK.md
  /// D10): the member's counts and follows changed, so the page reads them again. [connect] moves its own buttons, and
  /// a step of its own reads the member itself ([ConnectController.onTieChanged]).
  void _onNetwork(NetworkChange change) {
    final m = member;
    if (_disposed || m == null || change.userId != m.id || (_connect?.busy ?? false)) return;
    final tie = change.kind == NetworkChangeKind.accepted || change.kind == NetworkChangeKind.removed;
    if (tie) unawaited(rereadMember());
  }

  /// Reads the member again without a wait or a spinner: after a connection is made or ended (both follows change),
  /// or after the follower lists were open. A failure keeps the page as it is.
  Future<void> rereadMember() async {
    if (member == null) return;
    try {
      final m = await repository.member(idOrSlug);
      if (_disposed) return;
      member = m;
      _notify();
    } catch (_) {
      // The page stays as drawn.
    }
  }

  Future<void> _loadPosts(String id) async {
    try {
      posts = await repository.memberPosts(id);
      postsFailed = false;
    } catch (_) {
      postsFailed = true;
    }
  }

  void dismissError() {
    if (actionError == null) return;
    actionError = null;
    _notify();
  }

  /// Follows or unfollows. The button changes at once and goes back, with the
  /// API's sentence, when it is refused. Returns whether it worked.
  Future<bool> toggleFollow() async {
    final m = member;
    if (m == null || following || m.isOwner) return false;
    following = true;
    actionError = null;
    final was = m.follow;
    member = m.withFollow(
      was.copyWith(viewerFollows: !was.viewerFollows, followers: was.followers + (was.viewerFollows ? -1 : 1)),
    );
    _notify();
    try {
      final next = was.viewerFollows ? await repository.unfollow(m.id) : await repository.follow(m.id);
      member = member!.withFollow(next);
      return true;
    } catch (e) {
      member = member!.withFollow(was);
      actionError = ApiError.from(e).message;
      return false;
    } finally {
      following = false;
      _notify();
    }
  }

  /// Opens (or finds) the plain thread with this member; its id, or null with
  /// the sentence in [actionError].
  Future<String?> openConversation() async {
    final m = member;
    if (m == null || messaging || m.isOwner) return null;
    messaging = true;
    actionError = null;
    _notify();
    try {
      return await repository.startConversation(m.id);
    } catch (e) {
      actionError = ApiError.from(e).message;
      return null;
    } finally {
      messaging = false;
      _notify();
    }
  }

  /// Marks the page as blocked or not after the block sheet did it (`confirmBlock` / `confirmUnblock`).
  void markBlocked(bool value) {
    final m = member;
    if (m == null) return;
    member = m.withBlocked(value);
    _notify();
  }
}
