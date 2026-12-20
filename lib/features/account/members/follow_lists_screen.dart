import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/api/api_error.dart';
import '../../../core/util/links.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../../network/connections/connection_models.dart';
import '../../network/connections/connection_words.dart';
import '../../network/connections/connections_repository.dart';
import '../../network/connections/widgets/invitation_row.dart' show connectionPicture;
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';

/// Which list a member's follow counts open.
enum FollowListKind { followers, following }

/// A member's followers and whom they follow, as the website's `FollowLists` opens them from a profile's
/// "41 followers · 12 following": "Network" with Followers and Following side by side as tabs, each a list of photo,
/// name and headline opening that member's page, with Follow or Following for a signed-in reader (never on
/// themselves; it changes at once, and back with the API's sentence if refused). Each tab keeps its own list, the
/// next 20 read as it nears its end.
///
/// Keys: `follow.followers`, `follow.following` (the tabs), `follow.list.<followers|following>`, `follow.row.<id>`,
/// `follow.button.<id>`, `follow.retry`.
class FollowListsScreen extends StatefulWidget {
  const FollowListsScreen({
    super.key,
    required this.memberId,
    required this.followers,
    required this.following,
    this.initial = FollowListKind.followers,
    this.repository,
    this.signedIn = true,
    this.viewerId,
    this.onOpenMember,
    this.onFollowChanged,
    this.onBack,
  });

  /// The member's account id (or profile slug).
  final String memberId;

  /// The counts the profile showed, for the tabs.
  final int followers;
  final int following;
  final FollowListKind initial;
  final ConnectionsRepository? repository;

  /// Whether the reader is signed in: only then is a row's Follow offered.
  final bool signedIn;

  /// The reader's own account id: their own row has no Follow.
  final String? viewerId;

  /// Opens a member's page by their slug or id; the website's `/members/<x>` when none is given.
  final ValueChanged<String>? onOpenMember;

  /// Called after the reader followed or unfollowed someone here.
  final VoidCallback? onFollowChanged;
  final VoidCallback? onBack;

  @override
  State<FollowListsScreen> createState() => _FollowListsScreenState();
}

class _FollowListsScreenState extends State<FollowListsScreen> {
  late FollowListKind _tab = widget.initial;
  ConnectionsRepository? _repository;
  final Map<FollowListKind, _FollowList> _lists = {};
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? connectionsRepositoryOf(context);
    _open(_tab, first: true);
  }

  /// Reads a tab's list the first time it is shown; [first] while the screen is being built.
  void _open(FollowListKind kind, {bool first = false}) {
    final list = _lists.putIfAbsent(kind, _FollowList.new);
    if (!list.started) unawaited(_load(kind, quiet: first));
  }

  Future<PeoplePage<FollowListPerson>> _read(ConnectionsRepository r, FollowListKind kind, int page) =>
      kind == FollowListKind.followers
      ? r.followers(widget.memberId, page: page)
      : r.following(widget.memberId, page: page);

  Future<void> _load(FollowListKind kind, {bool quiet = false}) async {
    final list = _lists[kind]!;
    final r = _repository;
    list
      ..started = true
      ..loading = true
      ..failed = false;
    if (mounted && !quiet) setState(() {});
    if (r == null) {
      list
        ..loading = false
        ..failed = true;
      if (mounted && !quiet) setState(() {});
      return;
    }
    try {
      final page = await _read(r, kind, 1);
      list
        ..rows = [...page.rows]
        ..page = page.page
        ..hasNext = page.hasNext;
    } catch (_) {
      list.failed = true;
    }
    list.loading = false;
    if (mounted) setState(() {});
  }

  Future<void> _more(FollowListKind kind) async {
    final list = _lists[kind]!;
    final r = _repository;
    if (r == null || list.more || !list.hasNext) return;
    setState(() => list.more = true);
    try {
      final page = await _read(r, kind, list.page + 1);
      final seen = {for (final p in list.rows) p.id};
      list
        ..rows = [...list.rows, ...page.rows.where((p) => !seen.contains(p.id))]
        ..page = page.page
        ..hasNext = page.hasNext;
    } catch (_) {
      // The next scroll towards the end tries again.
    }
    list.more = false;
    if (mounted) setState(() {});
  }

  /// Follow or unfollow from a row: the row changes at once and changes back, with the API's sentence, if the call
  /// is refused.
  Future<void> _toggle(FollowListPerson person) async {
    final r = _repository;
    if (r == null || _busy.contains(person.id)) return;
    final next = !person.viewerFollows;
    _busy.add(person.id);
    _setFollows(person.id, next);
    try {
      final now = next ? await r.follow(person.id) : await r.unfollow(person.id);
      _setFollows(person.id, now.viewerFollows);
      widget.onFollowChanged?.call();
    } catch (e) {
      _setFollows(person.id, !next);
      if (mounted) showGroupToast(context, e is ApiError ? e.message : failedSentence);
    }
    _busy.remove(person.id);
    if (mounted) setState(() {});
  }

  void _setFollows(String id, bool value) {
    for (final l in _lists.values) {
      l.rows = [for (final p in l.rows) p.id == id ? p.withFollows(value) : p];
    }
    if (mounted) setState(() {});
  }

  void _openMember(FollowListPerson person) {
    final open = widget.onOpenMember;
    if (open != null) return open(person.openKey);
    unawaited(openSitePage(context, '/members/${Uri.encodeComponent(person.openKey)}'));
  }

  @override
  Widget build(BuildContext context) {
    final list = _lists[_tab]!;
    return Scaffold(
      backgroundColor: LiLook.white,
      appBar: LiToolbar(title: 'Network', onLeading: widget.onBack),
      body: LiToolbarShadow.over(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LiTabRow(
              tabs: [followersTab(widget.followers), followingTab(widget.following)],
              index: _tab == FollowListKind.followers ? 0 : 1,
              tabKeys: const [Key('follow.followers'), Key('follow.following')],
              onTap: (i) {
                final next = i == 0 ? FollowListKind.followers : FollowListKind.following;
                setState(() => _tab = next);
                _open(next);
              },
            ),
            Expanded(
              child: KeyedSubtree(key: ValueKey(_tab), child: _body(_tab, list)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(FollowListKind kind, _FollowList list) {
    if (list.loading) return const Center(child: LiSpinner());
    if (list.failed) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          Text(couldNotLoadFollowList, style: LiType.moduleDescription.copyWith(color: LiLook.secondary)),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: LiGroupPill(
              key: const Key('follow.retry'),
              label: 'Try Again',
              look: LiPillLook.primary,
              onTap: () => unawaited(_load(kind)),
            ),
          ),
        ],
      );
    }
    if (list.rows.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          Text(
            kind == FollowListKind.followers ? noFollowers : noFollowing,
            style: LiType.moduleDescription.copyWith(color: LiLook.secondary),
          ),
        ],
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (list.hasNext && n.metrics.extentAfter < 600) unawaited(_more(kind));
        return false;
      },
      child: ListView(
        key: Key('follow.list.${kind.name}'),
        children: [
          for (var i = 0; i < list.rows.length; i++) ...[
            if (i > 0) const LiDivider(),
            _row(list.rows[i], busy: _busy.contains(list.rows[i].id)),
          ],
          if (list.more)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: LiSpinner()),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _row(FollowListPerson p, {required bool busy}) {
    final line = p.line;
    final offersFollow = widget.signedIn && p.id != widget.viewerId;
    return Padding(
      key: Key('follow.row.${p.id}'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _openMember(p),
              child: Row(
                children: [
                  FeedAvatar(photo: connectionPicture(p.avatarUrl), initials: p.initials, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.fullName, style: LiType.moduleName, maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (line != null)
                          Text(
                            line,
                            style: LiType.moduleDescription.copyWith(color: LiLook.secondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (offersFollow) ...[
            const SizedBox(width: 8),
            LiGroupPill(
              key: Key('follow.button.${p.id}'),
              label: p.viewerFollows ? 'Following' : 'Follow',
              look: p.viewerFollows ? LiPillLook.secondary : LiPillLook.primary,
              enabled: !busy,
              onTap: () => unawaited(_toggle(p)),
            ),
          ],
        ],
      ),
    );
  }
}

class _FollowList {
  List<FollowListPerson> rows = const [];
  int page = 0;
  bool hasNext = false;
  bool started = false;
  bool loading = true;
  bool more = false;
  bool failed = false;
}
