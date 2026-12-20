import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/util/links.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';
import 'connection_models.dart';
import 'connection_words.dart';
import 'connections_repository.dart';
import 'widgets/invitation_row.dart' show connectionPicture;

/// Which people a [ConnectionPeopleScreen] lists.
enum ConnectionPeopleKind { connections, mutual }

/// A list of people a member's profile opens, as the website's dialogs list them (`ProfileNetwork`'s
/// `MemberConnectionList`, `MutualConnections`): a connection's own connections, or the connections the reader shares
/// with a member. Each row is the photo, the name and the headline (`PersonRow`), and opens that member's page; the
/// next 20 are read as the list nears its end. The website has no sentence for an empty list (it opens only from a
/// count above nought), so an empty one draws the title alone.
///
/// Keys: `people.list`, `people.<id>`, `people.retry`.
class ConnectionPeopleScreen extends StatefulWidget {
  const ConnectionPeopleScreen({
    super.key,
    required this.kind,
    required this.userId,
    required this.title,
    this.repository,
    this.onOpenMember,
    this.onBack,
  });

  /// "128 Connections": a connection's connections, by their account id.
  const ConnectionPeopleScreen.memberConnections({
    super.key,
    required this.userId,
    required this.title,
    this.repository,
    this.onOpenMember,
    this.onBack,
  }) : kind = ConnectionPeopleKind.connections;

  /// "3 Mutual Connections": the connections the reader shares with the member.
  const ConnectionPeopleScreen.mutual({
    super.key,
    required this.userId,
    required this.title,
    this.repository,
    this.onOpenMember,
    this.onBack,
  }) : kind = ConnectionPeopleKind.mutual;

  final ConnectionPeopleKind kind;

  /// The member's account id.
  final String userId;
  final String title;
  final ConnectionsRepository? repository;

  /// Opens a member's page by their slug or id; the website's `/members/<x>` when none is given.
  final ValueChanged<String>? onOpenMember;
  final VoidCallback? onBack;

  @override
  State<ConnectionPeopleScreen> createState() => _ConnectionPeopleScreenState();
}

class _ConnectionPeopleScreenState extends State<ConnectionPeopleScreen> {
  ConnectionsRepository? _repository;
  final List<ConnectionPerson> _rows = [];
  int _page = 0;
  bool _hasNext = false;
  bool _loading = true;
  bool _more = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? connectionsRepositoryOf(context);
    unawaited(_load(quiet: true));
  }

  Future<PeoplePage<ConnectionPerson>> _read(ConnectionsRepository r, int page) =>
      widget.kind == ConnectionPeopleKind.mutual
      ? r.mutual(widget.userId, page: page)
      : r.memberConnections(widget.userId, page: page);

  /// Reads the first page; [quiet] while the screen is being built (it starts in its wait).
  Future<void> _load({bool quiet = false}) async {
    final r = _repository;
    if (!quiet) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    if (r == null) {
      _loading = false;
      _failed = true;
      if (!quiet) setState(() {});
      return;
    }
    try {
      final page = await _read(r, 1);
      if (!mounted) return;
      setState(() {
        _rows
          ..clear()
          ..addAll(page.rows);
        _page = page.page;
        _hasNext = page.hasNext;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _showMore() async {
    final r = _repository;
    if (r == null || _more || !_hasNext) return;
    setState(() => _more = true);
    try {
      final page = await _read(r, _page + 1);
      if (!mounted) return;
      final seen = {for (final p in _rows) p.id};
      setState(() {
        _rows.addAll(page.rows.where((p) => !seen.contains(p.id)));
        _page = page.page;
        _hasNext = page.hasNext;
      });
    } catch (_) {
      // The button stays; a second press tries again.
    }
    if (mounted) setState(() => _more = false);
  }

  void _open(ConnectionPerson person) {
    final open = widget.onOpenMember;
    if (open != null) return open(person.openKey);
    unawaited(openSitePage(context, '/members/${person.openKey}'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: LiLook.white,
    appBar: LiToolbar(title: widget.title, onLeading: widget.onBack),
    body: LiToolbarShadow.over(_body()),
  );

  Widget _body() {
    if (_loading) return const Center(child: LiSpinner());
    if (_failed) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          Text(couldNotLoadList, style: LiType.moduleDescription.copyWith(color: LiLook.secondary)),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: LiGroupPill(
              key: const Key('people.retry'),
              label: 'Try Again',
              look: LiPillLook.primary,
              onTap: () => unawaited(_load()),
            ),
          ),
        ],
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (_hasNext && n.metrics.extentAfter < 600) unawaited(_showMore());
        return false;
      },
      child: ListView(
        key: const Key('people.list'),
        children: [
          for (var i = 0; i < _rows.length; i++) ...[
            if (i > 0) const LiDivider(),
            ConnectionPersonRow(person: _rows[i], onTap: () => _open(_rows[i])),
          ],
          if (_more)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: LiSpinner()),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// One person in a network list (`PersonRow`): the photo, the name and the headline (the company when there is none),
/// the whole row opening their page.
class ConnectionPersonRow extends StatelessWidget {
  const ConnectionPersonRow({super.key, required this.person, this.onTap, this.photoSize = 48});

  final ConnectionPerson person;
  final VoidCallback? onTap;
  final double photoSize;

  @override
  Widget build(BuildContext context) {
    final line = person.line;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          key: Key('people.${person.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                FeedAvatar(photo: connectionPicture(person.avatarUrl), initials: person.initials, size: photoSize),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(person.fullName, style: LiType.moduleName, maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (line.isNotEmpty)
                        Text(
                          line,
                          style: LiType.moduleDescription.copyWith(color: LiLook.secondary),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
