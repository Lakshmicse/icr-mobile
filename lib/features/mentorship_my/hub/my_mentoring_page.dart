import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session_user.dart';
import '../../../core/util/screen_trail.dart' show SitePlace;
import '../../account/widgets/account_session.dart' show maybeAuth, watchAuth;
import '../../become_mentor/pitch/become_mentor_pitch_screen.dart' show BecomeMentorPitchScreen;
import '../../become_mentor/pitch/pitch_repository.dart' show MentorPitchRepository;
import '../../mentor_desk/desk_overview_tab.dart' show mentorProfilePath;
import '../../mentor_desk/desk_people_tabs.dart' show DeskEarningsTab;
import '../../mentor_desk/mentor_desk_controller.dart' show DeskTab;
import '../../mentor_desk/mentor_desk_repository.dart';
import '../../mentor_desk/offerings/offerings_panel.dart';
import '../../mentorship/mentorship_controller.dart';
import '../../messaging/messaging_launcher.dart';
import '../../notifications/notification_router.dart' show NotificationRouter;
import '../../workspaces/workspaces.dart' show actsAsMentor;
import '../mentee_side/mentee_sessions_screen.dart';
import '../mentor_side/mentor_engagements_screen.dart';
import '../mentoring_links.dart';
import '../mentoring_models.dart';
import '../my_mentoring_controller.dart' show MyTab;
import '../my_mentoring_tabs.dart' show ReportsTab, SavedTab;
import '../pairing_screen.dart' show openPairing;
import '../sessions/mentoring_calendar.dart';
import '../sessions/more_pages.dart' show openCertificatesPage;
import '../sessions/side_frame.dart' show SideMoreButton, SideMoreEntry;
import '../sessions/sides.dart';
import '../widgets/kit.dart';
import 'hub_cohorts.dart';
import 'hub_controller.dart';
import 'hub_header.dart';
import 'hub_model.dart';
import 'hub_tab_row.dart';
import 'overview_tab.dart';
import 'settings_controller.dart' show MentorSettingsRepository;
import 'settings_tab.dart';

/// Pushes My Mentoring on [place] (Overview when none is named).
///
/// The page is pushed on the app's one navigator, so it sits above the signed-in app's providers (`lib/app.dart` makes
/// them inside the navigator's home). What it needs of them is read here, before the push and once (a drawer's context
/// is gone once the drawer has closed): the links, and the Mentorship tab's controller, which Find a Mentor opens the
/// directory with. They are read from [context], else from [providers] (a context below those providers: a notice's
/// opener hands its `shell`), else from the signed-in app's own ([mentorshipContextOf]), and the page is pushed inside
/// them, so Find a Mentor opens the directory over it and never closes it (SH-1, LB-1).
Future<void> openMyMentoring(
  BuildContext context, [
  HubPlace place = const HubPlace(),
  MentorshipLinks? links,
  BuildContext? providers,
]) {
  final from = mentorshipContextOf(context, providers: providers);
  final resolved = MentorshipLinks.resolve(from ?? context, links);
  final mentorship = from?.read<MentorshipController>();
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) {
        final page = Provider<MentorshipLinks>.value(
          value: resolved,
          child: MyMentoringPage(place: place, links: resolved),
        );
        return mentorship == null
            ? page
            : ChangeNotifierProvider<MentorshipController>.value(value: mentorship, child: page);
      },
    ),
  );
}

/// A context that reaches the signed-in app's providers (the Mentorship tab's controller among them): [context] when
/// it does, else [providers], else the signed-in app's own, below its providers (`NotificationRouter.home`, which the
/// app's inbox host sets), whichever is still mounted. Null when none does (a test with no app around it).
BuildContext? mentorshipContextOf(BuildContext context, {BuildContext? providers}) {
  for (final c in [context, providers, NotificationRouter.current?.home]) {
    if (c == null || !c.mounted) continue;
    try {
      c.read<MentorshipController>();
      return c;
    } on ProviderNotFoundException {
      continue;
    }
  }
  return null;
}

/// My Mentoring on Mentor Engagements: on [tab], or on the sub-tab that lists [focusId] with its row ringed, else on
/// Requests while anything waits on the mentor and Mentees when nothing does. [providers] as [openMyMentoring]'s.
Future<void> openMentorEngagements(
  BuildContext context, {
  MentorTab? tab,
  String? focusId,
  MentorshipLinks? links,
  BuildContext? providers,
}) => openMyMentoring(context, HubPlace(tab: HubTab.work, mentorSub: tab, focusId: focusId), links, providers);

/// My Mentoring on Mentoring Sessions: on [tab], or on the sub-tab that lists [focusPurchaseId] (once the lists have
/// answered) with its row ringed. [providers] as [openMyMentoring]'s.
Future<void> openMenteeSessions(
  BuildContext context, {
  MenteeTab? tab,
  String? focusPurchaseId,
  MentorshipLinks? links,
  BuildContext? providers,
}) => openMyMentoring(
  context,
  HubPlace(tab: HubTab.purchases, menteeSub: tab, purchaseId: focusPurchaseId),
  links,
  providers,
);

/// My Mentoring, the one mentoring page (owner, 10 Dec 2026, the website's `/mentorship/my`; contract
/// `docs/mentoring/MENTORING_SIDES.md` §10): a header card for whichever sides of mentoring the member holds, one row
/// of tabs pinned under the title bar while the content scrolls, and the open tab below. The tabs are the website's
/// ([HubTab]): Overview, Mentor Engagements and Mentoring Sessions (the two sides, each its five sub-tabs), Offerings,
/// Cohorts, Calendar, Saved Mentors, Earnings, Settings and Reports, each only while the member's sides hold it
/// ([visibleHubTabs]) and never taken away while the page is open. ⋯ holds Certificates. Overview is the website's
/// `MentoringOverview` ([MentoringOverviewTab], its reads kept for the page's life) and Settings its `MentorSettings`
/// ([MentorSettingsTab]); a link on either opens another tab of this page.
class MyMentoringPage extends StatefulWidget {
  const MyMentoringPage({
    super.key,
    this.place = const HubPlace(),
    this.onBack,
    this.links,
    this.repository,
    this.now,
    this.user,
    this.onBecomeMentor,
  });

  /// The tab a link, a notice or a menu row opens, and what it names on it.
  final HubPlace place;
  final VoidCallback? onBack;
  final MentorshipLinks? links;

  /// A seam for tests; `MentorDeskRepository(api)` by default.
  final MentorDeskRepository? repository;

  /// A seam for tests; the mentoring clock by default.
  final DateTime Function()? now;

  /// A seam for tests; the signed-in session's member by default.
  final SessionUser? user;

  /// Edit Mentor Profile and Create My Mentor Profile: the website's `/mentorship/become-a-mentor` through [links] by
  /// default. The page reads the member's mentoring again once it answers (the member is back).
  final Future<void> Function(BuildContext context)? onBecomeMentor;

  @override
  State<MyMentoringPage> createState() => _MyMentoringPageState();
}

class _MyMentoringPageState extends State<MyMentoringPage> {
  /// The links the page was given, or found above it.
  late final MentorshipLinks _base = MentorshipLinks.resolve(context, widget.links);

  /// [_base], with this page's own way to a page of the website laid over it ([_openSite]): every tab and screen of the
  /// page opens through these.
  late final MentorshipLinks _links = MentorshipLinks.resolve(context, _base, onOpenWebsite: _openSite);
  late final MyMentoringHubController _c;
  SessionUser? _user;

  /// The open tab, and what its body was given when it was built (one-off pointers are dropped when the member moves
  /// on).
  late HubTab _tab;
  MentorTab? _mentorSub;
  String? _focusId;
  MenteeTab? _menteeSub;
  String? _purchaseId;

  /// The sub-tab each side shows now, or was left on: a side comes back there when the member chooses its tab again
  /// (the website keeps a tab's `sub`, `KEPT_VIEW_PARAMS`). Null: the side's own first tab.
  MentorTab? _mentorSubNow;
  MenteeTab? _menteeSubNow;
  String? _concernId;
  GlobalKey? _concernKey;
  String? _section;
  MentoringSide? _calendarSide;

  /// Bumped on every move, so the open tab's body is built afresh on what it was told.
  int _visit = 0;

  /// Bumped each time a section is asked for on Settings or Offerings while that tab is open: the tab, kept as it is
  /// with what was typed, scrolls to the section again (S4).
  int _sectionRequest = 0;

  /// Settings' reads and writes, on the page's API.
  late final _settingsRepository = MentorSettingsRepository(api: _c.repository.api);

  @override
  void initState() {
    super.initState();
    _user = widget.user ?? maybeAuth(context)?.user;
    final repo = widget.repository ?? MentorDeskRepository(api: context.read<ApiClient>());
    final user = _user;
    _c = MyMentoringHubController(
      repo,
      now: widget.now,
      viewerId: user?.id ?? MessagingLauncher.viewerIdOf(context),
      sessionMentor: user != null && actsAsMentor(user),
      sessionMentorsSomeone: user?.mentorsSomeone ?? false,
    );
    _take(widget.place);
    _c.start(named: widget.place.tab);
    _ensureShown();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _take(HubPlace p) {
    _tab = p.opens;
    // A side opened on [p] shows what it names; the other side keeps where it was left.
    _mentorSub = _tab == HubTab.work ? p.mentorSub : _mentorSubNow;
    _menteeSub = _tab == HubTab.purchases ? p.menteeSub : _menteeSubNow;
    if (_tab == HubTab.work) _mentorSubNow = p.mentorSub;
    if (_tab == HubTab.purchases) _menteeSubNow = p.menteeSub;
    _focusId = p.focusId;
    _purchaseId = p.purchaseId;
    _concernId = p.concernId;
    _concernKey = p.concernId == null ? null : GlobalKey(debugLabel: 'concern-${p.concernId}');
    _section = p.section;
    _calendarSide = p.calendarSide;
  }

  /// Opens [place]: its tab joins the row (it stays there), and the tab's body is built on what [place] names. Settings
  /// or Offerings already open is kept as it is, with anything typed, and only told the section again (S4).
  void _open(HubPlace place) {
    if (place.opens == _tab && (_tab == HubTab.settings || _tab == HubTab.services)) {
      setState(() {
        _section = place.section;
        _sectionRequest++;
      });
      return;
    }
    setState(() {
      _take(place);
      _visit++;
    });
    if (place.tab != null) _c.keep(place.tab!);
    _ensureShown();
  }

  /// A tab chosen in the row: it opens as the member left it (the side's sub-tab), without the record a link named.
  void _select(HubTab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _mentorSub = _mentorSubNow;
      _menteeSub = _menteeSubNow;
      _focusId = null;
      _purchaseId = null;
      _concernId = null;
      _concernKey = null;
      _section = null;
      _calendarSide = null;
      _visit++;
    });
    _ensureShown();
  }

  /// What the open tab reads the first time it is shown (after the frame: a read tells the listeners at once).
  void _ensureShown() {
    final tab = _tab;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (tab) {
        case HubTab.saved:
          _c.my.ensureTab(MyTab.saved);
        case HubTab.reports:
          _c.my.ensureTab(MyTab.reports);
        case HubTab.sales:
          _c.ensureDesk();
          _c.desk.ensureTab(DeskTab.earnings);
        case HubTab.settings:
          _c.ensureDesk();
        case HubTab.services:
          _c.ensureDesk();
        case HubTab.cohorts:
          _c.ensureDesk();
          _c.my.book.enrolments.ensure();
        case HubTab.work:
          if (!_c.mentorsSomeone) _c.ensureDesk();
        // Overview reads through its own controller once it is shown; the two sides' tabs and the Calendar read their own.
        case HubTab.active || HubTab.purchases || HubTab.calendar:
          break;
      }
    });
  }

  /// The member's mentor profile (Edit Mentor Profile, Create My Mentor Profile): the form, and the page read again
  /// once they are back ([_openSite] does that for every way in).
  Future<void> _becomeMentor(BuildContext context) async {
    final open = widget.onBecomeMentor;
    if (open == null) return _links.openSite(context, mentorProfilePath);
    await open(context);
    await _afterProfile();
  }

  /// What Is Involved: the app's own page about mentoring on ICR (the website's `/become-a-mentor`, P01), not the
  /// profile form, which Create My Mentor Profile opens. The page reads through this page's own API, and its Become a
  /// Mentor opens the form as Create My Mentor Profile does; this page reads again on the way back.
  Future<void> _whatIsInvolved(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BecomeMentorPitchScreen(
          repository: MentorPitchRepository(api: _c.repository.api),
          links: _links,
          onBecomeMentor: (pitch) => unawaited(_becomeMentor(pitch)),
        ),
      ),
    );
    await _afterProfile();
  }

  /// Back from the member's mentor profile, where they may have edited, created or submitted it: the hub reads the
  /// summary, the dashboard and what decides the row again, and the Overview, when it is the open tab, its own reads
  /// (SH-2). The website's saves invalidate the same.
  Future<void> _afterProfile() async {
    if (!mounted) return;
    await _c.reread();
    if (mounted && _tab == HubTab.active && _c.sidesKnown) await _c.overview.revisit();
  }

  @override
  Widget build(BuildContext context) {
    // The website page it stands for, so the app comes back on this tab after Android ends it in the background (LB-4):
    // the tab and its side's sub-tab, as the website's address keeps them, never a record a link named.
    final address = hubPath(
      HubPlace(
        tab: _tab,
        mentorSub: _tab == HubTab.work ? _mentorSubNow : null,
        menteeSub: _tab == HubTab.purchases ? _menteeSubNow : null,
      ),
    );
    return SitePlace(path: address, child: _page(context));
  }

  Widget _page(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final certificates = _c.my.certificates.data?.length ?? 0;
        return MentoringPage(
          title: 'My Mentoring',
          onBack: widget.onBack,
          onBell: () => _links.notifications(context),
          actions: [
            SideMoreButton(
              entries: [
                SideMoreEntry(
                  'Certificates',
                  count: certificates == 0 ? null : certificates,
                  key: 'certificates',
                  onTap: () => openCertificatesPage(context, controller: _c.my, links: _links),
                ),
              ],
            ),
          ],
          body: NestedScrollView(
            headerSliverBuilder: (context, _) => [SliverToBoxAdapter(child: _header(context))],
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HubTabRow(
                  key: const ValueKey('hub-tabs'),
                  tabs: _c.tabs,
                  selected: _tab,
                  onSelect: _select,
                  badgeOf: _c.badgeOf,
                ),
                Expanded(
                  child: SharesPageScroll(
                    child: KeyedSubtree(key: ValueKey('hub-body-${_tab.key}-$_visit'), child: _body(context)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context) {
    // The session as it is now: submitting a profile can give the member a first photo (the website's header reads
    // `useAuth().user`).
    final user = widget.user ?? watchAuth(context)?.user ?? _user;
    final d = _c.desk.dashboard.data;
    final profile = d?.profile;
    final mentor = _c.mentor && d != null && d.hasProfile && profile != null
        ? HubHeaderMentor(status: profile.status, isListed: d.isListed)
        : null;
    final facts = hubHeaderFacts(mentor: mentor, mentee: _c.mentee, mentorCount: _c.mentorCount);
    final person = Person(
      id: user?.id ?? '',
      firstName: user?.firstName ?? '',
      lastName: user?.lastName ?? '',
      photo: _c.repository.mentoring.picture(user?.avatarUrl),
    );
    final onGoals = _tab == HubTab.purchases && _menteeSubNow == MenteeTab.goals;
    return HubHeaderCard(
      person: person,
      facts: facts,
      onFindMentor: () => _links.directory(context),
      onEditMentorProfile: () => _becomeMentor(context),
      onManageAvailability: () => _open(const HubPlace(tab: HubTab.settings, section: 'availability')),
      onEditGoals: onGoals ? null : () => _open(const HubPlace(tab: HubTab.purchases, menteeSub: MenteeTab.goals)),
    );
  }

  Widget _body(BuildContext context) {
    switch (_tab) {
      case HubTab.active:
        // Mounted once the member's sides are known, so it is never drawn for one side and then narrowed (OV-4).
        if (!_c.sidesKnown) return LoadedList(loading: true, error: null, onRefresh: () async {}, children: const []);
        return Provider<MentorshipLinks>.value(
          value: _links,
          child: MentoringOverviewTab(
            controller: _c.overview,
            actsAsMentor: _c.mentor,
            actsAsMentee: _c.mentee,
            onOpenTab: _openTab,
          ),
        );
      case HubTab.work:
        final body = MentorEngagementsScreen(
          embedded: true,
          controller: _c.engagements,
          initialTab: _mentorSub,
          focusId: _focusId,
          links: _links,
          now: widget.now,
          // A sub-tab chosen, or the one a named record placed: the side comes back to it, and the address keeps it.
          onTabChanged: (t) {
            if (mounted) setState(() => _mentorSubNow = t);
          },
        );
        // Engagements open for anyone who mentors, whatever their profile's state (decision 12); for anyone else the
        // dashboard says whether they have a profile.
        return _c.mentorsSomeone ? body : _mentorBody(context, () => body);
      case HubTab.purchases:
        return MenteeSessionsScreen(
          embedded: true,
          controller: _c.sessions,
          initialTab: _menteeSub,
          focusPurchaseId: _purchaseId,
          links: _links,
          now: widget.now,
          // As Mentor Engagements'; the header's Edit Goals is not drawn while the side is on Goals.
          onTabChanged: (t) {
            if (mounted) setState(() => _menteeSubNow = t);
          },
        );
      case HubTab.services:
        return _mentorBody(
          context,
          () => OfferingsPanel(
            api: _c.repository.api,
            links: _links,
            section: _section,
            focusRequest: _sectionRequest,
            onChanged: _c.desk.refresh,
            onOpenSettings: () => _open(const HubPlace(tab: HubTab.settings)),
          ),
        );
      case HubTab.cohorts:
        return _mentorBody(
          context,
          () => CohortsBody(
            organising: _c.organising.data ?? const [],
            places: _c.my.book.enrolments.data ?? const [],
            loading: !_c.organising.loaded && _c.organising.error == null,
            error: _c.organising.loaded ? null : _c.organising.error,
            onRefresh: () => Future.wait([_c.organising.load(), _c.my.book.enrolments.load()]),
            links: _links,
          ),
        );
      case HubTab.calendar:
        // Mounted once the member's sides are known: the chips are for a member on both (SH-4), so they are never
        // drawn and then taken away, and a link that names a side opens on it.
        if (!_c.sidesKnown) return LoadedList(loading: true, error: null, onRefresh: () async {}, children: const []);
        return MentoringCalendarScreen(
          embedded: true,
          side: _calendarSide,
          sides: _c.sides,
          links: _links,
          repository: _c.repository.mentoring,
          now: widget.now,
          onOpenOwnCall: _openBooking,
        );
      case HubTab.saved:
        return SavedTab(controller: _c.my, links: _links);
      case HubTab.sales:
        // The website's note above the statement while sold items wait on the mentor: Mentor Engagements' count.
        return _mentorBody(
          context,
          () => DeskEarningsTab(
            controller: _c.desk,
            needsYou: _c.engagementsBadge,
            onOpenEngagements: () => _open(const HubPlace(tab: HubTab.work)),
          ),
        );
      case HubTab.settings:
        return _mentorBody(
          context,
          () => MentorSettingsTab(
            focusSection: _section,
            focusRequest: _sectionRequest,
            repository: _settingsRepository,
            links: _links,
            onOpenTab: _openTab,
            // The header's dashboard: the tab reads it again after each save, so the header changes with it.
            desk: _c.desk,
            onChanged: _c.afterSettings,
          ),
        );
      case HubTab.reports:
        return ReportsTab(
          controller: _c.my,
          focusId: _concernId,
          focusKey: _concernKey,
          onOpenPairing: (id) => openPairing(context, id, links: _links),
        );
    }
  }

  /// Open Booking on the Calendar: the side's tab with the call's row rung (a sale on Mentor Engagements, a purchase on
  /// Mentoring Sessions).
  void _openBooking(CalendarItem item) {
    final id = item.purchaseId;
    if (id == null || !mounted) return;
    _open(
      item.side == MentoringSide.mentor
          ? HubPlace(tab: HubTab.work, focusId: id)
          : HubPlace(tab: HubTab.purchases, purchaseId: id),
    );
  }

  /// A page of the website, opened from anywhere on this page. My Mentoring's own addresses (`/mentorship/my` and the
  /// mentor's dashboard, `/mentorship/mentor`, with their `?tab=`) open that tab here, as the website's links do, never
  /// a second My Mentoring over this one (LB-2: Mentees' Open Offerings). Only the exact addresses: a pairing
  /// (`/mentorship/my/<id>`) or a cohort's page (`/mentorship/mentor/programmes/…`) opens as it always did, and so does
  /// any address while a screen is pushed over the page (it must not switch the tab hidden under it). Everything else
  /// goes to the links the page was given.
  Future<void> _openSite(BuildContext context, String path) {
    final uri = Uri.tryParse(path);
    final at = uri == null
        ? path
        : uri.path.length > 1 && uri.path.endsWith('/')
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;
    // The member's mentor profile, from any tab (the Overview's Finish and Edit Public Profile, Settings' My Mentor
    // Profile and its missing lines): read again once they are back.
    if (at == mentorProfilePath || at == '/become-a-mentor') {
      return _base.openSite(context, path).then((_) => _afterProfile());
    }
    final shown = mounted && (ModalRoute.of(this.context)?.isCurrent ?? true);
    if (uri != null && shown) {
      final place = switch (at) {
        '/mentorship/my' => mentoringPlaceOf(uri.queryParameters),
        '/mentorship/mentor' => deskPlaceOf(uri.queryParameters),
        _ => null,
      };
      switch (place) {
        case HubPlace():
          _open(place);
          return Future.value();
        case CertificatesPlace():
          return openCertificatesPage(context, controller: _c.my, links: _links);
        case null:
          break;
      }
    }
    // Never `_links.openSite`: that is this method.
    return _base.openSite(context, path);
  }

  /// A link on Overview or Settings: the website's tab word with its sub-tab, section or record, opened in this page as
  /// a sent link opens it ([mentoringPlaceOf]): a record rung on the side's tab that lists it, an old `requests` or
  /// `goals` on Mentoring Sessions' sub-tab, `plans` and `mentoring` on Offerings' section.
  void _openTab(String tab, {String? sub, String? section, String? focus}) {
    if (!mounted) return;
    final place = mentoringPlaceOf({
      'tab': tab,
      'sub': ?sub,
      'section': ?section,
      // A record: each side's tab reads its own word for it.
      'focus': ?focus,
      'purchase': ?focus,
      'concern': ?focus,
    });
    switch (place) {
      case HubPlace():
        _open(place);
      case CertificatesPlace():
        openCertificatesPage(context, controller: _c.my, links: _links);
    }
  }

  /// A mentor's tab (the website's `mentorBody`): it needs the dashboard, and a profile to show; without one it says
  /// the member is not listed yet and offers to create a profile.
  Widget _mentorBody(BuildContext context, Widget Function() build) {
    final dash = _c.desk.dashboard;
    if (!dash.loaded) {
      return LoadedList(
        loading: dash.error == null,
        error: dash.error,
        errorTitle: 'Unable to Load My Mentor Profile',
        onRefresh: _c.desk.refresh,
        children: const [],
      );
    }
    if (!dash.data!.hasProfile) {
      return NotListedBody(
        // The summary too: a profile submitted on the website lists at once, and the mentor's tabs follow (SH-2).
        onRefresh: _c.reread,
        onCreate: () => _becomeMentor(context),
        onWhatIsInvolved: () => _whatIsInvolved(context),
      );
    }
    return build();
  }
}

/// A mentor's tab for a member with no mentor profile (the website's "You're not listed as a mentor yet").
class NotListedBody extends StatelessWidget {
  const NotListedBody({super.key, required this.onRefresh, required this.onCreate, required this.onWhatIsInvolved});

  final Future<void> Function() onRefresh;
  final VoidCallback onCreate;
  final VoidCallback onWhatIsInvolved;

  @override
  Widget build(BuildContext context) {
    return LoadedList(
      loading: false,
      error: null,
      onRefresh: onRefresh,
      children: [
        const EmptyNote(
          icon: LucideIcons.handshake,
          title: 'You\'re Not Listed as a Mentor Yet',
          body: 'Build a profile and it is listed as soon as you submit it. Most take about ten minutes to write.',
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            SolidButton(
              key: const ValueKey('hub-create-mentor-profile'),
              label: 'Create My Mentor Profile',
              onPressed: onCreate,
            ),
            QuietButton(
              key: const ValueKey('hub-what-is-involved'),
              label: 'What Is Involved',
              onPressed: onWhatIsInvolved,
            ),
          ],
        ),
      ],
    );
  }
}
