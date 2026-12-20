/// Manage my network (NETWORK.md D9): LinkedIn's page of rows (its More tab, capture `n18`, whose row model it
/// follows) holding the website's "Network overview" figures (`ManageNetworkCard`, `GET /network/summary`), each row
/// opening its page in the app. No count tiles (owner, 12 Nov 2026).
///
/// Measured on `n18-more-tab.png` (1080 x 2400 px, 2.625 px per dp) beyond the kit's `MnNavRow` (48 dp, the 24 dp
/// glyph at x 45 px, the words 14 sp 600 at x 129 px, the count and the chevron at the end): the glyphs and the words
/// are #1A1A1A, the chevron #666666; the Events calendar is drawn in `mn_place_glyphs.dart` from its own measures. The
/// boxes n18 draws around its rows are hairlines here (the owner's rule: hairlines, not boxes), as the kit draws them.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/util/links.dart';
import '../../../timeline/look/li_group_kit.dart';
import '../../../timeline/look/li_icons.dart';
import '../../../timeline/look/li_look.dart';
import '../../connections/connection_models.dart';
import '../../connections/connection_words.dart' show followingCount;
import '../look/mn_kit.dart';
import '../my_network_controller.dart';
import '../my_network_nav.dart';
import '../my_network_words.dart' show mnManageMyNetwork;
import 'mn_place_glyphs.dart';

/// The rows of Manage my network, in their order: the reader's lists (their connections, whom they follow and who
/// follows them, the invitations they sent), then the places they belong to (n18's Groups then Events, then ICR's
/// Chapters and Councils).
enum MnManageRow {
  connections('Connections', null),
  following('Following & followers', null),
  invitesSent('Invites sent', null),
  groups('Groups', '/groups'),
  events('Events', '/events'),
  chapters('Chapters', '/chapters'),
  councils('Councils', '/councils');

  const MnManageRow(this.label, this.path);

  /// LinkedIn's words for the row (its Manage my network's "Following & followers"; the website's for the rest:
  /// "Invites sent" is the first figure of its Network overview, `ManageNetworkCard.invitesSent`, and pairs with
  /// LinkedIn's "Invites received" on the landing).
  final String label;

  /// The website page a place's row opens (the app's own screen for it, through `openSitePage`); null for the
  /// reader's lists, which open through `MyNetworkNav`.
  final String? path;

  /// The row's figure in [summary]; null when the API did not send it (an older API), and the row is left out.
  int? figureOf(MnNetworkSummary summary) => switch (this) {
    MnManageRow.connections => summary.connections,
    // LinkedIn's Following figure (people followed outside one's connections), the website's overview's.
    MnManageRow.following => summary.following,
    // Open invitations the reader sent (PENDING or IGNORED: the sender is never told which), the website's.
    MnManageRow.invitesSent => summary.invitationsSent,
    MnManageRow.groups => summary.groups,
    MnManageRow.events => summary.events,
    MnManageRow.chapters => summary.chapters,
    MnManageRow.councils => summary.councils,
  };
}

/// The summary could not be read.
const mnCouldNotLoadNetwork = 'We could not load your network.';

/// Manage my network: "Manage my network" and a row for each list and place with its figure (Connections, Following
/// & followers, Invites sent, Groups, Events, Chapters, Councils), each opening its page. The figures are the
/// session's `MyNetworkController` summary, read when the page opens (at most once a minute) and on a pull; a place
/// whose figure the API does not send is left out. Before the first answer the three lists stand without figures
/// over a spinner; a failed read says so with Try again. What a screen reader hears for a row is what the row shows.
///
/// Keys: `mn-manage:<connections|following|invitesSent|groups|events|chapters|councils>`, and the kit's
/// `mn-loading`, `mn-error`, `mn-error-retry`.
class ManageMyNetworkScreen extends StatefulWidget {
  const ManageMyNetworkScreen({super.key, this.onOpen, this.onBack});

  /// A row's tap; when null, Connections, Following & followers and Invites sent (the Invitation manager on Sent)
  /// open through `MyNetworkNav` and a place opens its page (`openSitePage(row.path)`: the app's Groups, Events,
  /// Chapters and Councils screens).
  final void Function(BuildContext context, MnManageRow row)? onOpen;

  /// The toolbar's back; `Navigator.maybePop` when null.
  final VoidCallback? onBack;

  @override
  State<ManageMyNetworkScreen> createState() => _ManageMyNetworkScreenState();
}

class _ManageMyNetworkScreenState extends State<ManageMyNetworkScreen> {
  MyNetworkController? _network;
  bool _started = false;
  bool _reading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _network = MyNetworkController.of(context);
    unawaited(_read(opening: true));
  }

  /// Reads the summary (at most once a minute unless [force]); the page knows a read is on its way to draw the
  /// spinner rather than the failure. [opening]: called while the page is first built, when no rebuild is asked.
  Future<void> _read({bool force = false, bool opening = false}) async {
    final network = _network;
    if (network == null) return;
    if (opening) {
      _reading = true;
    } else {
      setState(() => _reading = true);
    }
    try {
      await network.refreshSummary(force: force);
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  void _open(MnManageRow row) {
    final open = widget.onOpen;
    if (open != null) return open(context, row);
    switch (row) {
      case MnManageRow.connections:
        unawaited(MyNetworkNav.openConnections(context));
      case MnManageRow.following:
        unawaited(MyNetworkNav.openFollowing(context));
      case MnManageRow.invitesSent:
        unawaited(MyNetworkNav.openInvitationManager(context, sent: true));
      case MnManageRow.groups:
      case MnManageRow.events:
      case MnManageRow.chapters:
      case MnManageRow.councils:
        unawaited(openSitePage(context, row.path!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final network = _network;
    return Scaffold(
      backgroundColor: LiLook.white,
      appBar: LiToolbar(title: mnManageMyNetwork, onLeading: widget.onBack),
      body: LiToolbarShadow.over(
        network == null ? _rows(null) : ListenableBuilder(listenable: network, builder: (_, _) => _rows(network)),
      ),
    );
  }

  Widget _rows(MyNetworkController? network) {
    final summary = network?.summary;
    final rows = [
      for (final row in MnManageRow.values)
        if (summary == null ? row.path == null : row.figureOf(summary) != null) row,
    ];
    final Widget? state = summary != null || network == null
        ? null
        : _reading
        ? const MnLoadingRow()
        : MnErrorRow(message: mnCouldNotLoadNetwork, onRetry: () => unawaited(_read(force: true)));
    return RefreshIndicator(
      color: LiLook.blue,
      onRefresh: () => _read(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          for (var i = 0; i < rows.length; i++)
            MnNavRow(
              key: ValueKey('mn-manage:${rows[i].name}'),
              label: rows[i].label,
              count: summary == null ? null : rows[i].figureOf(summary),
              glyph: _glyph(rows[i]),
              semanticLabel: _sentence(rows[i], summary),
              onTap: () => _open(rows[i]),
              divider: i < rows.length - 1,
            ),
          ?state,
        ],
      ),
    );
  }

  /// What a screen reader says for a row: what the row shows, its words and its figure (the kit's sentence), and for
  /// Following & followers what its one figure counts ("8 following"), since the row's name holds two lists. The
  /// followers' own figure is shown, and so heard, on the page's Followers tab ("12 people follow you"), never only
  /// spoken here.
  static String? _sentence(MnManageRow row, MnNetworkSummary? summary) {
    if (summary == null || row != MnManageRow.following) return null;
    return '${row.label}, ${followingCount(summary.following)}';
  }

  /// The row's 24 dp glyph in n18's #1A1A1A: LinkedIn's people for the lists and groups, its paper plane (`send`,
  /// the kit's own sample of this row) for the invitations sent, the places' own for the rest.
  static Widget _glyph(MnManageRow row) => switch (row) {
    MnManageRow.connections => const LiIcon(LiGlyph.connections, color: LiLook.text),
    MnManageRow.following => const LiIcon(LiGlyph.followers, color: LiLook.text),
    MnManageRow.invitesSent => const LiIcon(LiGlyph.send, color: LiLook.text),
    MnManageRow.groups => const LiIcon(LiGlyph.groupPeople, color: LiLook.text),
    MnManageRow.events => const MnPlaceIcon(MnPlaceGlyph.calendar),
    MnManageRow.chapters => const MnPlaceIcon(MnPlaceGlyph.chapter),
    MnManageRow.councils => const MnPlaceIcon(MnPlaceGlyph.council),
  };
}
