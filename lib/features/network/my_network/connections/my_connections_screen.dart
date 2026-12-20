/// The reader's own Connections (NETWORK.md D7), as LinkedIn Android's Connections page (capture `n02`) holding the
/// website's list (`ConnectionsPanel`, `GET /network/connections`).
///
/// Measured on `n02` (1080 x 2400 px, 2.625 px per dp, a 24 dp status bar), beyond what the kits already hold:
/// - The toolbar is the groups' `LiToolbar`: the back arrow, "Connections" at x 190 px (72.4 dp), the bar's foot at
///   y 210 px (24 + 56 dp), its shadow ramp from #E5E5E5 at y 210 to white at y 227 (`LiToolbarShadow`). The title is
///   LinkedIn's grey one (`MnToolbarTitle`, as the Invitation manager's): ink #666666, rows 115-154 px, its baseline
///   154 px, 91 px under the bar's top, where a Groups title is #191919 on 94 px.
/// - The count line is the kit's `MnListHeader` (133 px, its 3 px #E8E8E8 hairline at y 343-345, the magnifier and
///   the sliders at the end).
/// - Under the list, 105 px (40 dp) of white ([_footHeight]), then LinkedIn's warm #E9E5DF (`MnLook.band`) to the
///   screen's foot (y 451 onwards): the page's ground below whatever the list holds.
/// The rows are the kit's `MnPersonRow` (n19's people rows): photo, name, headline, "Connected 2 weeks ago", a
/// Message pill and LinkedIn's ⋮. LinkedIn's empty Connections (n02, "0 connections") draws nothing under the line;
/// the app says why and offers the suggestions (web_behaviour.md §15.16).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/util/links.dart';
import '../../../messaging/messaging_launcher.dart';
import '../../../timeline/look/li_group_kit.dart';
import '../../../timeline/look/li_icons.dart';
import '../../../timeline/look/li_look.dart';
import '../../connections/connection_models.dart';
import '../../connections/connection_words.dart' show connectionsCount, removeBody;
import '../../connections/connections_repository.dart';
import '../look/mn_kit.dart';
import '../mn_toolbar_title.dart';
import '../my_network_controller.dart';
import '../my_network_nav.dart';
import 'my_connections_controller.dart';
import 'my_connections_words.dart';

/// How dim the old rows are while a new order or search is on its way (the website's 60 %).
const _reloadingOpacity = 0.6;

/// The white strip under the list (n02: 105 px), where the next page's spinner or its Try again sits.
const _footHeight = 105 * LiLook.refPx;

/// Where the next page is asked for: this close (dp) to the list's end.
const _nearEnd = 600.0;

/// The reader's Connections: "Connections", the "`N` connections" line with search and sort, the rows (each opening
/// the member, with Message and ⋮ → Remove connection, asked first), read 20 at a time as the list scrolls.
///
/// Keys: `mn-connections-list`, `mn-connection:<id>`, `mn-connection-message:<id>`, `mn-connections-search`,
/// `mn-connections-search-clear`, `mn-connections-none-found`, `mn-sort:<recent|name|lastName>`,
/// `mn-remove-connection`, and the kit's `mn-loading`, `mn-error`, `mn-error-retry`, `mn-empty`, `mn-empty-action`.
class MyConnectionsScreen extends StatefulWidget {
  const MyConnectionsScreen({
    super.key,
    this.repository,
    this.onOpenMember,
    this.onMessage,
    this.onFindPeople,
    this.onBack,
    this.clock,
  });

  /// Where the list comes from; the session's [MyNetworkController.repository] (else `connectionsRepositoryOf`) when
  /// null.
  final ConnectionsRepository? repository;

  /// A row's tap; the member's page (`/members/<slug or id>`) when null.
  final ValueChanged<ConnectionPerson>? onOpenMember;

  /// A row's Message; the app's conversation with them (`MessagingLauncher.withPerson`) when null.
  final ValueChanged<ConnectionPerson>? onMessage;

  /// The empty list's button; the My Network tab (`MyNetworkNav.selectTab`) when null.
  final VoidCallback? onFindPeople;

  /// The toolbar's back; `Navigator.maybePop` when null.
  final VoidCallback? onBack;

  /// Now, for "Connected 2 weeks ago" (tests fix it).
  final DateTime Function()? clock;

  @override
  State<MyConnectionsScreen> createState() => _MyConnectionsScreenState();
}

class _MyConnectionsScreenState extends State<MyConnectionsScreen> {
  MnConnectionsController? _c;
  MyNetworkController? _network;
  final _scroll = ScrollController();
  final _words = TextEditingController();
  final _focus = FocusNode();
  Timer? _settle;
  bool _searching = false;
  bool _footCheckQueued = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c == null) _start();
  }

  /// The list's controller over the session's repository, and its first read. Without a repository (a screen with
  /// no session above it) the page says it could not load, and Try again looks again.
  void _start() {
    _network = MyNetworkController.of(context);
    final repository = widget.repository ?? _network?.repository ?? connectionsRepositoryOf(context);
    if (repository == null) return;
    final c = MnConnectionsController(repository: repository, network: _network, clock: widget.clock);
    _c = c;
    unawaited(c.load());
  }

  @override
  void dispose() {
    _settle?.cancel();
    _c?.dispose();
    _scroll.dispose();
    _words.dispose();
    _focus.dispose();
    super.dispose();
  }

  DateTime _now() => (widget.clock ?? DateTime.now)();

  // --- Search ----------------------------------------------------------------------------------------------------------

  void _openSearch() => setState(() => _searching = true);

  void _closeSearch() {
    _settle?.cancel();
    _words.clear();
    _focus.unfocus();
    setState(() => _searching = false);
    _c?.setSearch('');
  }

  /// The words settle 300 ms after the last key, as the website's field does.
  void _typed(String text) {
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _c?.setSearch(text);
    });
  }

  // --- Sort ------------------------------------------------------------------------------------------------------------

  Future<void> _chooseSort() async {
    final c = _c;
    if (c == null) return;
    final chosen = await showGroupSheet<MnConnectionSort>(
      context,
      builder: (sheet) => _SortSheet(current: c.sort, onPick: (s) => Navigator.of(sheet).pop(s)),
    );
    if (chosen != null && mounted) c.setSort(chosen);
  }

  // --- A row's actions --------------------------------------------------------------------------------------------------

  void _openMember(ConnectionPerson person) {
    final open = widget.onOpenMember;
    if (open != null) return open(person);
    unawaited(openSitePage(context, '/members/${person.openKey}'));
  }

  void _message(ConnectionPerson person) {
    final send = widget.onMessage;
    if (send != null) return send(person);
    unawaited(MessagingLauncher.withPerson(context, person.id));
  }

  void _findPeople() {
    final find = widget.onFindPeople;
    if (find != null) return find();
    MyNetworkNav.selectTab(context);
  }

  Future<void> _more(ConnectionPerson person) async {
    final remove = await showGroupSheet<bool>(
      context,
      builder: (sheet) => GroupSheetRow(
        key: const ValueKey('mn-remove-connection'),
        glyph: LiGlyph.personMinus,
        label: mnRemoveConnection,
        onTap: () => Navigator.of(sheet).pop(true),
      ),
    );
    if (remove != true || !mounted) return;
    final yes = await showLiDialog(
      context,
      title: mnRemoveTitle(person.fullName),
      message: removeBody(person.first),
      action: mnRemove,
    );
    final c = _c;
    if (!yes || !mounted || c == null) return;
    final refused = await c.remove(person);
    if (!mounted) return;
    showGroupToast(context, refused ?? mnRemovedToast(person.fullName));
  }

  Future<void> _refresh() async {
    final c = _c;
    if (c == null) return;
    unawaited(_network?.refreshSummary(force: true));
    final refused = await c.refresh();
    if (refused != null && mounted) showGroupToast(context, refused);
  }

  // --- Paging ----------------------------------------------------------------------------------------------------------

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < _nearEnd) _loadMore();
    return false;
  }

  void _loadMore() {
    final c = _c;
    if (c == null || !c.hasNext || c.loadingMore || c.moreFailed) return;
    unawaited(c.loadMore());
  }

  /// After a page is drawn, the next is asked for at once while the list's end is still near (a short page, a tall
  /// phone), as the website's observer does.
  void _queueFootCheck() {
    if (_footCheckQueued) return;
    _footCheckQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _footCheckQueued = false;
      if (!mounted || !_scroll.hasClients) return;
      if (_scroll.position.extentAfter < _nearEnd) _loadMore();
    });
  }

  // --- The page ----------------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final network = _network;
    return PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _searching) _closeSearch();
      },
      child: Scaffold(
        backgroundColor: MnLook.band,
        appBar: LiToolbar(
          middle: const MnToolbarTitle(mnConnectionsTitle),
          onLeading: () {
            if (_searching) return _closeSearch();
            final back = widget.onBack;
            if (back != null) return back();
            unawaited(Navigator.of(context).maybePop());
          },
        ),
        body: LiToolbarShadow.over(
          c == null
              ? Align(
                  alignment: Alignment.topCenter,
                  child: ColoredBox(
                    color: LiLook.white,
                    child: MnErrorRow(message: mnCouldNotLoadConnections, onRetry: () => setState(_start)),
                  ),
                )
              : ListenableBuilder(
                  listenable: network == null ? c : Listenable.merge([c, network]),
                  builder: (context, _) => _list(c),
                ),
        ),
      ),
    );
  }

  Widget _list(MnConnectionsController c) {
    if (c.hasNext && !c.loadingMore && !c.moreFailed && !c.loading && !c.reloading) _queueFootCheck();
    final rows = c.rows;
    return RefreshIndicator(
      color: LiLook.blue,
      onRefresh: _refresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: CustomScrollView(
          key: const ValueKey('mn-connections-list'),
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _head(c)),
            if (rows.isNotEmpty)
              SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (context, i) => _row(c, rows[i], last: i == rows.length - 1),
              ),
            SliverToBoxAdapter(child: _foot(c)),
          ],
        ),
      ),
    );
  }

  Widget _head(MnConnectionsController c) {
    if (_searching) {
      return LiListSearchRow(
        hint: mnSearchByName,
        controller: _words,
        focusNode: _focus,
        autofocus: true,
        onChanged: _typed,
        onClear: _closeSearch,
        onSubmitted: (text) {
          _settle?.cancel();
          c.setSearch(text);
        },
        fieldKey: const ValueKey('mn-connections-search'),
        clearKey: const ValueKey('mn-connections-search-clear'),
      );
    }
    final count = c.headerCount;
    return ColoredBox(
      color: LiLook.white,
      child: MnListHeader(
        text: count == null ? '' : connectionsCount(count),
        onSearch: _openSearch,
        onSort: _chooseSort,
        searchSemanticLabel: mnSearchConnections,
        sortSemanticLabel: mnSortByValue(c.sort.label),
      ),
    );
  }

  Widget _row(MnConnectionsController c, ConnectionPerson p, {required bool last}) {
    final line = p.line.trim();
    Widget row = MnPersonRow(
      key: ValueKey('mn-connection:${p.id}'),
      name: p.fullName,
      headline: line.isEmpty ? null : line,
      subLine: mnConnectedAgo(p.connectedAt, now: _now()),
      photoUrl: p.avatarUrl,
      trailing: MnPill(
        key: ValueKey('mn-connection-message:${p.id}'),
        kind: MnPillKind.message,
        semanticLabel: MnSuggestionCard.pillSentence(MnPillKind.message, p.fullName),
        onTap: () => _message(p),
      ),
      onMore: () => unawaited(_more(p)),
      onTap: () => _openMember(p),
      divider: !last,
    );
    if (c.isRemoving(p.id)) {
      row = IgnorePointer(
        child: Opacity(opacity: MnLook.busyOpacity, child: row),
      );
    }
    if (c.reloading) row = Opacity(opacity: _reloadingOpacity, child: row);
    return row;
  }

  /// Under the rows: the first page's spinner, its Try again or the empty state; the next page's spinner or Try again;
  /// else the 40 dp of white n02 leaves under its list.
  Widget _foot(MnConnectionsController c) {
    final Widget content;
    if (c.loading) {
      content = const MnLoadingRow();
    } else if (c.failed) {
      content = MnErrorRow(message: mnCouldNotLoadConnections, onRetry: () => unawaited(c.load()));
    } else if (c.loaded && c.rows.isEmpty && !c.reloading) {
      content = c.search.isEmpty
          ? Padding(
              padding: const EdgeInsets.only(bottom: _footHeight),
              child: MnEmptyState(
                title: mnNoConnectionsYet,
                body: mnNoConnectionsBody,
                // A hugging pill cannot cut its words: at a large text size it shrinks rather than overflow.
                action: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: MnPill(kind: MnPillKind.connect, label: mnFindPeople, onTap: _findPeople),
                ),
              ),
            )
          : Padding(
              key: const ValueKey('mn-connections-none-found'),
              padding: const EdgeInsets.fromLTRB(MnLook.listSide, 24, MnLook.listSide, 24),
              child: Text(mnNoneFound(c.search), style: MnType.error, textAlign: TextAlign.center),
            );
    } else if (c.moreFailed) {
      content = MnErrorRow(message: mnCouldNotLoadConnections, onRetry: () => unawaited(c.loadMore()));
    } else if (c.loadingMore) {
      content = const MnLoadingRow(height: _footHeight);
    } else {
      content = const SizedBox(height: _footHeight);
    }
    return ColoredBox(color: LiLook.white, child: content);
  }
}

/// The sort sheet (LinkedIn's "Sort by", with the website's three orders): the title, then a row per order with the
/// groups' radio at its end, the order in use chosen.
class _SortSheet extends StatelessWidget {
  const _SortSheet({required this.current, required this.onPick});

  final MnConnectionSort current;
  final ValueChanged<MnConnectionSort> onPick;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const GroupSheetTitle(mnSortBy),
      const SizedBox(height: 8),
      for (final sort in MnConnectionSort.values)
        _SortChoice(
          key: ValueKey('mn-sort:${sort.api}'),
          label: sort.label,
          selected: sort == current,
          onTap: () => onPick(sort),
        ),
    ],
  );
}

/// A choice of the sort sheet: the bell sheet's choice row (`GroupChoiceRow`) without a glyph, the words at the
/// sheet's 24 dp margin, the radio at its end.
class _SortChoice extends StatelessWidget {
  const _SortChoice({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    inMutuallyExclusiveGroup: true,
    checked: selected,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: LiLook.groupSheetRow,
        child: Stack(
          children: [
            Positioned(
              left: LiLook.groupSheetGlyphLeft,
              right: LiLook.groupSheetGlyphLeft + LiLook.groupRadioView + 8,
              top: 0,
              child: Baseline(
                baseline: LiLook.groupChoiceBaseline,
                baselineType: TextBaseline.alphabetic,
                child: Text(label, style: LiType.choiceLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            Positioned(
              right: LiLook.groupSheetGlyphLeft,
              top: (LiLook.groupSheetRow - LiLook.groupRadioView) / 2,
              width: LiLook.groupRadioView,
              height: LiLook.groupRadioView,
              child: Center(child: GroupRadioMark(selected: selected)),
            ),
          ],
        ),
      ),
    ),
  );
}
