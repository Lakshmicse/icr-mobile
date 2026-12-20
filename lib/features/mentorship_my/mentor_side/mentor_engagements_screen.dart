import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../mentor_desk/mentor_desk_repository.dart';
import '../../messaging/messaging_launcher.dart';
import '../mentoring_links.dart';
import '../sessions/mentoring_calendar.dart';
import '../sessions/more_pages.dart';
import '../sessions/side_frame.dart';
import '../sessions/sides.dart';
import '../widgets/kit.dart';
import 'mentor_asks.dart';
import 'mentor_engagements_controller.dart';
import 'mentor_goals_tab.dart';
import 'mentor_mentees_tab.dart';
import 'mentor_requests_tab.dart';
import 'mentor_row_actions.dart';
import 'mentor_sessions_tabs.dart';

/// My Mentor Engagements (the website's `/mentorship/my?tab=work`, the approved design 02 to 06; since 10 Dec 2026 the
/// Mentor Engagements tab of My Mentoring, [embedded], which `openMentorEngagements` opens): the people the member mentors, in five fixed tabs (Mentees, Upcoming, Past, Requests with its badge, Goals), with the calendar on
/// the mentor's side and ⋯ for Certificates and Reports (R1). It opens for anyone who mentors, whatever their mentor
/// profile's state (decision 12).
class MentorEngagementsScreen extends StatefulWidget {
  const MentorEngagementsScreen({
    super.key,
    this.initialTab,
    this.focusId,
    this.onBack,
    this.links,
    this.repository,
    this.now,
    this.embedded = false,
    this.controller,
    this.onTabChanged,
  });

  final MentorTab? initialTab;

  /// A notice's or a link's record: the tab that lists it opens with its row ringed.
  final String? focusId;
  final VoidCallback? onBack;
  final MentorshipLinks? links;

  /// A seam for tests; `MentorDeskRepository(api)` by default.
  final MentorDeskRepository? repository;

  /// A seam for tests; the mentoring clock by default.
  final DateTime Function()? now;

  /// A tab of My Mentoring (owner, 10 Dec 2026): the caption, the five tabs and the open tab, with no title bar.
  final bool embedded;

  /// The page's controller, kept while the member looks at its other tabs (started here if it has not been); this
  /// screen makes and disposes its own when none is given.
  final MentorEngagementsController? controller;

  /// The member chose [MentorTab] (a tab, or Review the Move): My Mentoring opens it again when they come back.
  final ValueChanged<MentorTab>? onTabChanged;

  @override
  State<MentorEngagementsScreen> createState() => _MentorEngagementsScreenState();
}

class _MentorEngagementsScreenState extends State<MentorEngagementsScreen> {
  late final MentorshipLinks _links = MentorshipLinks.resolve(context, widget.links);
  late final MentorDeskRepository _repo;
  late final MentorEngagementsController _c;
  late final MentorRowActions _actions = MentorRowActions(
    controller: _c,
    links: _links,
    onFocus: (tab, id) => _focusOn(id, tab: tab),
  );

  /// The tab shown; null until the opening tab is known.
  MentorTab? _tab;
  String? _focus;
  MentorFold? _fold;
  GlobalKey _focusKey = GlobalKey();

  /// The four reads answered and the opening tab was worked out.
  bool _settled = false;

  /// A named record the screen did not hold is being read (a closed sale opens on Past).
  bool _reading = false;

  /// The member chose a tab while a named record was being read: theirs stands.
  bool _chosen = false;

  @override
  void initState() {
    super.initState();
    final given = widget.controller;
    _repo = given?.repository ?? widget.repository ?? MentorDeskRepository(api: context.read<ApiClient>());
    _c = given ?? MentorEngagementsController(_repo, now: widget.now, viewerId: MessagingLauncher.viewerIdOf(context));
    _tab = widget.initialTab;
    _focus = widget.focusId;
    if (given == null) {
      _c.start();
    } else if (!given.started) {
      // My Mentoring's controller tells the page too, which is building this frame: it starts after the frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !given.started) given.start();
      });
    }
  }

  @override
  void dispose() {
    if (widget.controller == null) _c.dispose();
    super.dispose();
  }

  /// Once the four reads have answered: the tab that lists the named record (its fold opened), the given tab, or
  /// Requests while anything waits, else Mentees. Runs inside a build, so it changes no state anyone listens to; the
  /// tab's own reads start after the frame, when the tab a named record placed is told to [onTabChanged] too (My
  /// Mentoring comes back to it there).
  void _settle() {
    if (_settled || !_c.settled) return;
    _settled = true;
    final focus = _focus;
    if (focus != null) {
      final f = mentorFocusOf(focus, _c.snapshot);
      if (f.found) {
        _tab ??= f.tab;
        if (f.tab == _tab) _fold = f.fold;
      } else if (_tab == null) {
        _reading = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _readFocus(focus));
        return;
      }
    }
    _tab ??= defaultMentorTab(_c.requests);
    final tab = _tab!;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _c.ensureTab(tab);
      if (focus != null) widget.onTabChanged?.call(tab);
    });
  }

  /// A record the lists do not hold: a closed sale is on Past (rung when it is on the page read); anything else, or a
  /// read that fails, opens the default tab.
  Future<void> _readFocus(String id) async {
    var tab = defaultMentorTab(_c.requests);
    try {
      final p = await _repo.mentoring.purchase(id);
      if (isClosedSale(p)) tab = MentorTab.past;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _reading = false;
      if (!_chosen) _tab = tab;
    });
    _c.ensureTab(_tab!);
    if (!_chosen) widget.onTabChanged?.call(tab);
  }

  void _select(MentorTab tab) {
    setState(() {
      _tab = tab;
      _chosen = true;
      _reading = false;
    });
    _c.ensureTab(tab);
    widget.onTabChanged?.call(tab);
  }

  /// Rings [id] on [tab] (Review the Move), or on the tab that lists it (a call opened from the calendar).
  void _focusOn(String id, {MentorTab? tab}) {
    final f = mentorFocusOf(id, _c.snapshot);
    final target = tab ?? (f.found ? f.tab : null);
    setState(() {
      _focus = id;
      _focusKey = GlobalKey();
      _fold = target != null && f.tab == target ? f.fold : null;
      if (target != null) {
        _tab = target;
        widget.onTabChanged?.call(target);
      } else {
        // Not on the lists held: read it, as a named record is read when the screen opens.
        _reading = true;
        _chosen = false;
      }
    });
    if (target != null) {
      _c.ensureTab(target);
    } else {
      _readFocus(id);
    }
  }

  void _openCalendar() => openMentoringCalendar(
    context,
    side: MentoringSide.mentor,
    links: _links,
    repository: _repo.mentoring,
    onOpenOwnCall: (item) {
      final id = item.purchaseId;
      if (id != null && mounted) _focusOn(id);
    },
  );

  /// ⋯: Certificates (with its count), and Reports once the member raised a concern (R1).
  List<SideMoreEntry> _more() {
    final certificates = _c.desk.mentoring.certificates.data ?? const [];
    final concerns = _c.desk.mentoring.concerns.data ?? const [];
    return [
      SideMoreEntry(
        'Certificates',
        count: certificates.isEmpty ? null : certificates.length,
        key: 'certificates',
        onTap: () => openCertificatesPage(context, controller: _c.desk.mentoring, links: _links),
      ),
      if (concerns.isNotEmpty)
        SideMoreEntry(
          'Reports',
          count: concerns.length,
          key: 'reports',
          onTap: () => openReportsPage(context, controller: _c.desk.mentoring, links: _links),
        ),
    ];
  }

  Widget _body(MentorTab? tab) {
    if (tab == null || _reading || !_settled) {
      return LoadedList(loading: true, error: null, onRefresh: _c.start, children: const []);
    }
    final ring = MentorRing(id: _focus, key: _focusKey, fold: _fold);
    return switch (tab) {
      MentorTab.mentees => MentorMenteesTab(controller: _c, actions: _actions, ring: ring),
      MentorTab.upcoming => MentorUpcomingTab(controller: _c, actions: _actions, ring: ring),
      MentorTab.past => MentorPastTab(controller: _c, actions: _actions, ring: ring),
      MentorTab.requests => MentorRequestsTab(controller: _c, actions: _actions, ring: ring),
      MentorTab.goals => MentorGoalsTab(controller: _c, actions: _actions),
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        _settle();
        final tab = _reading ? null : _tab;
        return MentoringSideFrame(
          title: mentorSideTitle,
          caption: mentorSideCaption,
          tabs: [for (final t in MentorTab.values) t.label],
          selected: tab?.index ?? -1,
          onSelect: (i) => _select(MentorTab.values[i]),
          badges: [0, 0, 0, _c.requests.count, 0],
          onCalendar: _openCalendar,
          more: _more(),
          onBell: () => _links.notifications(context),
          onBack: widget.onBack,
          body: _body(tab),
          embedded: widget.embedded,
        );
      },
    );
  }
}
