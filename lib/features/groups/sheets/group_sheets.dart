import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../../timeline/timeline_nav.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_nav.dart';
import '../join/join_flows.dart' show GroupToastAnchor;

/// "Manage notifications about" the group (GROUPS.md §2.9.2): All or Off. Reads the group first when the controller
/// has not, and always when [fresh] (a My groups row: the page the session holds may be hours old, and the bell may
/// have been turned on the website since).
///
/// LinkedIn's groups sheet (LI-MEM §5, `group-bell-sheet`) with ICR's two choices, never LinkedIn's "Most relevant"
/// (decision 9): "All" (`group-bell:all`, be told of each new post) and "Off" (`group-bell:off`), the chosen one the
/// group's `viewer.postNotices`. The other choice sends `PUT /groups/:slug/notifications { posts }`; once answered the
/// sheet closes, the page's bell follows (the controller keeps the answer) and a toast says it. The chosen one only
/// closes the sheet. A refusal leaves the sheet open and says the API's sentence. Opened from a list's row, whose card
/// says nothing of the bell, the sheet shows a spinner row until `GET /groups/:slug` answers; the choices are drawn
/// only then, so a choice held from an older read is never shown, nor tapped.
Future<void> showGroupBellSheet(BuildContext context, String slug, {bool fresh = false}) async {
  final groups = context.read<GroupsController>();
  final anchor = GroupToastAnchor(context);
  final reading = fresh || groups.viewOf(slug).group == null ? groups.loadGroup(slug, quietly: true) : null;
  await showGroupSheet<void>(
    context,
    builder: (_) => _BellSheet(groups: groups, slug: slug, reading: reading, anchor: anchor),
  );
}

/// Share the group (GROUPS.md §2.9.3): in a post, in a private message, via the phone's sheet, or its link.
///
/// LinkedIn's groups sheet (LI-MEM §8, `group-share-sheet`), its rows (`group-share:<id>`) the website's three jobs
/// and LinkedIn's "Share via…": "Share in a post" opens the post box on the group's name and address
/// ([GroupsNav.shareInPost]); "Send in a private message" the New message sheet, the address waiting in the
/// conversation it starts ([GroupsNav.sendInMessage]); "Share via…" the phone's share sheet with the address; "Copy
/// link" copies the address with the website's share tags ([GroupSummary.copyLink]) and says so. A private unlisted
/// group is found only by its link, so every reader of one, its members too, gets "Share via…" and "Copy link" alone
/// (the website's rule, decision 53). The sheet closes before the chosen way opens.
Future<void> showGroupShareSheet(BuildContext context, GroupSummary group) async {
  final nav = context.read<GroupsNav>();
  final timelineNav = context.read<TimelineNav>();
  final anchor = GroupToastAnchor(context);
  final inside = !group.isPrivate || group.listed;

  /// Closes the sheet, then opens [way] from the page the sheet was opened on, while it is still there.
  void open(BuildContext sheet, Future<void> Function(BuildContext page) way) {
    Navigator.of(sheet).pop();
    if (context.mounted) unawaited(way(context));
  }

  Future<void> copy(BuildContext sheet) async {
    Navigator.of(sheet).pop();
    try {
      await timelineNav.copyLink(context, group.copyLink);
      anchor.toast(_linkCopied);
    } catch (_) {
      anchor.toast(_copyFailed);
    }
  }

  await showGroupSheet<void>(
    context,
    builder: (sheet) => Column(
      key: const ValueKey('group-share-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (inside) ...[
          GroupSheetRow(
            key: const ValueKey('group-share:post'),
            glyph: LiGlyph.edit,
            label: 'Share in a post',
            onTap: () => open(sheet, (page) => nav.shareInPost(page, '${group.name}\n${group.address}')),
          ),
          GroupSheetRow(
            key: const ValueKey('group-share:message'),
            glyph: LiGlyph.send,
            // LI-MEM §8: the plane inks 19.8 dp; drawn at 24 it would ink 21.0.
            glyphSize: 22.6,
            label: 'Send in a private message',
            onTap: () => open(sheet, (page) => nav.sendInMessage(page, group.address)),
          ),
        ],
        GroupSheetRow(
          key: const ValueKey('group-share:via'),
          glyph: LiGlyph.share,
          label: 'Share via…',
          onTap: () => open(sheet, (page) => timelineNav.share(page, group.name, group.address)),
        ),
        GroupSheetRow(
          key: const ValueKey('group-share:copy'),
          glyph: LiGlyph.link,
          label: 'Copy link',
          onTap: () => unawaited(copy(sheet)),
        ),
      ],
    ),
  );
}

const _linkCopied = 'Link copied to the clipboard.';
const _copyFailed = 'The link could not be copied.';

/// The bell sheet's rows over the session's groups controller: the title, then a spinner row while the group is read,
/// why it could not be, or the two choices.
class _BellSheet extends StatefulWidget {
  const _BellSheet({required this.groups, required this.slug, required this.reading, required this.anchor});

  final GroupsController groups;
  final String slug;

  /// The group's read, when the sheet had to ask for it.
  final Future<void>? reading;
  final GroupToastAnchor anchor;

  @override
  State<_BellSheet> createState() => _BellSheetState();
}

class _BellSheetState extends State<_BellSheet> {
  static const _turnedOn = 'You will be told of new posts in this group.';
  static const _turnedOff = 'You will no longer be told of new posts in this group.';

  /// The page's own words for a group that cannot be found (GROUPS.md §2.2.8).
  static const _notAvailable = 'This group is not available';

  late Future<void>? _reading = widget.reading;

  GroupsController get _groups => widget.groups;
  String get _slug => widget.slug;

  /// The name of the group as any list or page of the session holds it (the title draws before the group is read).
  String? _knownName() {
    final shown = _groups.viewOf(_slug).shown;
    if (shown != null) return shown.name;
    for (final g in [..._groups.mine, ..._groups.requested, ..._groups.discover]) {
      if (g.slug == _slug) return g.name;
    }
    return _groups.invitationFor(_slug)?.group.name;
  }

  void _readAgain() {
    final reading = _groups.loadGroup(_slug, quietly: true);
    setState(() {
      _reading = reading;
    });
  }

  /// The chosen row only closes; the other is sent, and the sheet closes once the answer comes.
  Future<void> _choose(GroupDetail group, bool posts) async {
    if (posts == group.viewer.postNotices) {
      Navigator.of(context).pop();
      return;
    }
    if (_groups.busy(_slug)) return;
    final error = await _groups.setPostNotices(group, posts);
    if (error != null) {
      // The sheet stays open, the API's sentence over it.
      if (mounted) {
        showGroupToast(context, error);
      } else {
        widget.anchor.toast(error);
      }
      return;
    }
    // The sheet closes when it is still the page on top (a reader who closed it meanwhile has had it closed).
    if (mounted) {
      final sheet = ModalRoute.of(context);
      if (sheet != null && sheet.isCurrent) Navigator.of(context).pop();
    }
    widget.anchor.toast(posts ? _turnedOn : _turnedOff);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _groups,
    builder: (context, _) => FutureBuilder<void>(
      future: _reading,
      builder: (context, read) {
        final view = _groups.viewOf(_slug);
        final group = view.group;
        final name = group?.name ?? _knownName();
        // Not found, or the API's refusal once the sheet's own read has answered; until then the group is on its way
        // (a read the controller dropped for a newer one of the same group included).
        final reading = _reading != null && read.connectionState != ConnectionState.done;
        final failed = view.notFound || (view.error != null && !reading);
        return Column(
          key: const ValueKey('group-bell-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (name != null) GroupSheetTitle('Manage notifications about $name'),
            if (group != null && !reading) ...[
              GroupChoiceRow(
                key: const ValueKey('group-bell:all'),
                glyph: LiGlyph.bellRinging,
                label: 'All',
                sub: 'Be told when someone posts in this group.',
                selected: group.viewer.postNotices,
                onTap: () => unawaited(_choose(group, true)),
              ),
              GroupChoiceRow(
                key: const ValueKey('group-bell:off'),
                glyph: LiGlyph.bellOff,
                label: 'Off',
                sub: 'No notifications about new posts.',
                selected: !group.viewer.postNotices,
                onTap: () => unawaited(_choose(group, false)),
              ),
            ] else if (failed)
              _ReadFailed(
                text: view.notFound ? _notAvailable : view.error ?? _notAvailable,
                onRetry: view.notFound ? null : _readAgain,
              )
            else
              const SizedBox(
                height: LiLook.groupSheetRow,
                child: Center(child: LiSpinner()),
              ),
          ],
        );
      },
    ),
  );
}

/// The bell sheet's group could not be read: the reason 14/400 #666666 at the rows' margin and, unless the group is
/// gone, "Try again" (an outlined blue pill) under it, as the group screens' failures read (GROUPS.md §2.1.1).
class _ReadFailed extends StatelessWidget {
  const _ReadFailed({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final retry = onRetry;
    return Padding(
      padding: const EdgeInsets.fromLTRB(LiLook.groupSheetGlyphLeft, 12, LiLook.groupSheetGlyphLeft, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, key: const ValueKey('group-bell-failed'), style: LiType.emptyBody),
          if (retry != null) ...[
            const SizedBox(height: 4),
            LiGroupPill(
              key: const ValueKey('group-bell-retry'),
              label: 'Try again',
              look: LiPillLook.primary,
              onTap: retry,
            ),
          ],
        ],
      ),
    );
  }
}
