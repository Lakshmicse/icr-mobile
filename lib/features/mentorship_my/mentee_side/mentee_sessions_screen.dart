import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../mentoring_links.dart';
import '../mentoring_repository.dart';
import '../pairing_screen.dart' show PairingScreen;
import '../sessions/mentoring_calendar.dart';
import '../sessions/more_pages.dart';
import '../sessions/side_frame.dart';
import '../sessions/sides.dart';
import '../widgets/kit.dart' show LoadedList;
import 'mentee_goals_tab.dart';
import 'mentee_mentors_tab.dart';
import 'mentee_requests_tab.dart';
import 'mentee_row_actions.dart';
import 'mentee_sessions_controller.dart';
import 'mentee_sessions_tabs.dart';

/// My Mentoring Sessions (contract §4; the approved design, 07–11; since 10 Dec 2026 the Mentoring Sessions tab of My
/// Mentoring, [embedded], which `openMenteeSessions` opens): the mentors the member learns from, with five fixed
/// tabs (Mentors · Upcoming · Past · Requests · Goals), the calendar on its Mentee filter and a ⋯ holding Saved
/// Mentors, Certificates and Reports. It opens on Mentors unless a tab or a purchase is named, and is never gated on
/// the member's sides: a link may open it for anyone.
class MenteeSessionsScreen extends StatefulWidget {
  const MenteeSessionsScreen({
    super.key,
    this.initialTab,
    this.focusPurchaseId,
    this.onBack,
    this.links,
    this.repository,
    this.now,
    this.embedded = false,
    this.controller,
    this.onTabChanged,
  });

  final MenteeTab? initialTab;

  /// A purchase a notice or a link named: its tab opens (unless [initialTab] says which) and its row is ringed.
  final String? focusPurchaseId;
  final VoidCallback? onBack;
  final MentorshipLinks? links;

  /// A seam for tests; `MentoringRepository(api)` by default.
  final MentoringRepository? repository;
  final DateTime Function()? now;

  /// A tab of My Mentoring (owner, 10 Dec 2026): the caption, the five tabs and the open tab, with no title bar.
  final bool embedded;

  /// The page's controller, kept while the member looks at its other tabs (started here if it has not been); this
  /// screen makes and disposes its own when none is given.
  final MenteeSessionsController? controller;

  /// The member chose [MenteeTab]: My Mentoring opens it again when they come back.
  final ValueChanged<MenteeTab>? onTabChanged;

  @override
  State<MenteeSessionsScreen> createState() => _MenteeSessionsScreenState();
}

class _MenteeSessionsScreenState extends State<MenteeSessionsScreen> {
  late final MentorshipLinks _links;
  late final MenteeSessionsController _c;

  /// The tab shown; null while a named purchase waits for the lists to say where it is.
  MenteeTab? _tab;

  /// A named purchase whose tab is chosen once the lists have answered.
  String? _placing;

  /// The purchase whose row is ringed, and the key that brings it into view (new for each ring, so each is revealed).
  String? _focusId;
  GlobalKey? _focusKey;

  @override
  void initState() {
    super.initState();
    _links = MentorshipLinks.resolve(context, widget.links);
    _c =
        widget.controller ??
        MenteeSessionsController(
          widget.repository ?? MentoringRepository(api: context.read<ApiClient>()),
          now: widget.now,
        );
    final focus = widget.focusPurchaseId;
    _tab = widget.initialTab ?? (focus == null ? MenteeTab.mentors : null);
    if (focus != null) {
      _ring(focus);
      if (_tab == null) _placing = focus;
    }
    if (widget.controller == null) {
      _begin();
    } else {
      // My Mentoring's controller tells the page too, which is building this frame: the reads start after the frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _begin();
      });
    }
  }

  void _begin() {
    _c.start();
    if (_tab != null) _c.ensureTab(_tab!);
  }

  @override
  void dispose() {
    if (widget.controller == null) _c.dispose();
    super.dispose();
  }

  void _ring(String id) {
    _focusId = id;
    _focusKey = GlobalKey(debugLabel: 'focus-$id');
  }

  /// Once the lists have answered, opens the tab that lists the named purchase (its row is rung there): the website's
  /// way, by the list that holds it, never by its status alone (contract §4.2). Runs inside a build, so it changes no
  /// state anyone listens to; the tab's own reads start after the frame, when [onTabChanged] is told the tab too (My
  /// Mentoring comes back to it there).
  void _place() {
    final id = _placing;
    if (id == null || !_c.purchasesSettled) return;
    _placing = null;
    final tab = _c.tabListing(id);
    _tab = tab;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _c.ensureTab(tab);
      widget.onTabChanged?.call(tab);
    });
  }

  /// Rings purchase [id] on the tab that lists it ([MenteeSessionsController.tabListing]): a call opened from the
  /// calendar is placed as a notice about it is, since the website's calendar and notices both open the purchase. A
  /// booked call is under Mentors, near or far, where its answers, its moves and its report are; Upcoming lists it too.
  void _focusPurchase(String id) {
    if (_c.purchasesSettled) {
      _show(_c.tabListing(id), focusId: id);
      return;
    }
    setState(() {
      _tab = null;
      _placing = id;
      _ring(id);
    });
  }

  /// Selects [tab]; with [focusId], rings that row there. A tab chosen while a named purchase waits for the lists
  /// stands.
  void _show(MenteeTab tab, {String? focusId}) {
    setState(() {
      _tab = tab;
      _placing = null;
      if (focusId == null) {
        _focusId = null;
        _focusKey = null;
      } else {
        _ring(focusId);
      }
    });
    _c.ensureTab(tab);
    widget.onTabChanged?.call(tab);
  }

  Future<void> _openPairing(BuildContext context, String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PairingScreen(id: id, links: _links, repository: _c.repository),
      ),
    );
    if (mounted) await _c.afterPairing();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        _place();
        final actions = MenteeActions(
          controller: _c,
          links: _links,
          openPairing: _openPairing,
          show: _show,
          clock: widget.now,
        );
        final tab = _tab;
        final my = _c.my;
        return MentoringSideFrame(
          title: menteeSideTitle,
          caption: menteeSideCaption,
          tabs: [for (final t in MenteeTab.values) t.label],
          selected: tab == null ? -1 : tab.index,
          onSelect: (i) => _show(MenteeTab.values[i]),
          badges: [for (final t in MenteeTab.values) t == MenteeTab.requests ? _c.requestsBadge : 0],
          onCalendar: () => openMentoringCalendar(
            context,
            side: MentoringSide.mentee,
            links: _links,
            repository: _c.repository,
            onOpenOwnCall: (item) {
              final id = item.purchaseId;
              if (id != null) _focusPurchase(id);
            },
          ),
          more: [
            SideMoreEntry(
              'Saved Mentors',
              count: _count(my.saved.data?.length),
              onTap: () => openSavedMentorsPage(context, controller: my, links: _links),
              key: 'saved',
            ),
            SideMoreEntry(
              'Certificates',
              count: _count(my.certificates.data?.length),
              onTap: () => openCertificatesPage(context, controller: my, links: _links),
              key: 'certificates',
            ),
            if (my.concerns.data?.isNotEmpty ?? false)
              SideMoreEntry(
                'Reports',
                count: my.concerns.data!.length,
                onTap: () => openReportsPage(context, controller: my, links: _links),
                key: 'reports',
              ),
          ],
          onBell: () => _links.notifications(context),
          onBack: widget.onBack,
          embedded: widget.embedded,
          body: switch (tab) {
            null => LoadedList(loading: true, error: null, onRefresh: () async {}, children: const []),
            MenteeTab.mentors => MenteeMentorsTab(actions: actions, focusId: _focusId, focusKey: _focusKey),
            MenteeTab.upcoming => MenteeUpcomingTab(actions: actions),
            MenteeTab.past => MenteePastTab(actions: actions, focusId: _focusId, focusKey: _focusKey),
            MenteeTab.requests => MenteeRequestsTab(actions: actions, focusId: _focusId, focusKey: _focusKey),
            MenteeTab.goals => MenteeGoalsTab(actions: actions),
          },
        );
      },
    );
  }

  /// A count in the ⋯ menu: none until read, none for nothing.
  static int? _count(int? n) => n == null || n == 0 ? null : n;
}
