import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../mentor_desk/mentor_desk_controller.dart';
import '../../mentor_desk/mentor_desk_repository.dart';
import '../loader.dart';
import '../mentee_side/mentee_purchases.dart' show groupSessionRequests;
import '../mentee_side/mentee_sessions_controller.dart';
import '../mentor_side/mentor_engagements_controller.dart';
import '../mentoring_models.dart';
import '../my_mentoring_controller.dart';
import 'hub_cohorts.dart';
import 'hub_model.dart';
import 'overview_controller.dart';

/// What My Mentoring reads (owner, 10 Dec 2026; `docs/mentoring/MENTORING_SIDES.md` §10): the member's sides, which
/// decide the tab row; the counts on its two side tabs; what its header card says; and the controllers its tabs draw
/// from, kept for the page's life so a tab the member comes back to is as they left it.
///
/// The sides are the drawer's (§6.1): the mentor's side for a listed or paused mentor or one the session says mentors
/// someone ([sessionMentor]), or the summary says mentors ([MyMentoringController.actsAsMentor]); the mentee's side for
/// everyone else, and for a mentor who is mentored, asked a mentor or bought something from one. A read that fails
/// leaves a side shown, never hidden.
class MyMentoringHubController extends ChangeNotifier {
  MyMentoringHubController(
    MentorDeskRepository repository, {
    DateTime Function()? now,
    String? viewerId,
    bool sessionMentor = false,
    bool sessionMentorsSomeone = false,
  }) : this._(
         repository,
         MentorEngagementsController(repository, now: now, viewerId: viewerId),
         now: now,
         viewerId: viewerId,
         sessionMentor: sessionMentor,
         sessionMentorsSomeone: sessionMentorsSomeone,
       );

  /// Both sides read the member's mentoring (pairings, requests, goals, certificates, concerns) through one controller,
  /// the mentor side's ([desk]'s), so each is read once and both sides show the same.
  MyMentoringHubController._(
    this.repository,
    this.engagements, {
    DateTime Function()? now,
    this.viewerId,
    required this.sessionMentor,
    required this.sessionMentorsSomeone,
  }) : _now = now,
       sessions = MenteeSessionsController(repository.mentoring, now: now, shared: engagements.desk.mentoring) {
    organising = Loader(() => readOrganisedCohorts(repository.api), _notify);
    bought = Loader(_readBought, _notify);
    engagements.addListener(_notify);
    sessions.addListener(_notify);
  }

  final MentorDeskRepository repository;

  /// The signed-in member's id.
  final String? viewerId;
  final DateTime Function()? _now;

  /// The signed-in session says the member mentors (a listed or paused profile, or someone they mentor).
  final bool sessionMentor;

  /// The session says the member mentors someone now.
  final bool sessionMentorsSomeone;

  /// Mentor Engagements, and through its Desk controller ([desk]) the mentor's dashboard, offerings, earnings and
  /// settings.
  final MentorEngagementsController engagements;

  /// Mentoring Sessions, and through its controller ([my], the mentor side's too) the summary, the goals, saved mentors,
  /// certificates and reports.
  final MenteeSessionsController sessions;

  /// The cohorts the member runs.
  late final Loader<List<OrganisedCohort>> organising;

  /// Whether a mentor who is not mentored bought something from a mentor (null: a read failed).
  late final Loader<bool?> bought;

  MentorDeskController get desk => engagements.desk;
  MyMentoringController get my => sessions.my;

  /// The Overview's reads, made when the tab is first shown and kept for the page's life, so a member who comes back
  /// to it sees it at once (OV-3). It reads through [sessions] and [desk], so a list the Overview and another tab show
  /// is read once; it is made on the sides known then and told of any change by the tab.
  OverviewController get overview => _overview ??= OverviewController(
    api: repository.api,
    mentor: mentor,
    mentee: mentee,
    viewerId: viewerId,
    now: _now,
    sessions: sessions,
    desk: desk,
  );
  OverviewController? _overview;

  HubTab? _named;
  bool _started = false;
  bool _deskStarted = false;
  bool _menteeStarted = false;
  bool _everSettled = false;
  bool _disposed = false;

  /// The tabs drawn so far: once shown, a tab stays for the page's life.
  final _shown = <HubTab>{};

  /// Reads what decides the tab row: the summary and the reports always, the dashboard and the cohorts run for a
  /// mentor (or for a mentor's tab a link names), what waits on a mentor ([engagementsBadge]), the bought facts for a
  /// mentor the summary does not call a mentee, then the mentee's side. [named] is the tab a link opened, always in the
  /// row.
  Future<void> start({HubTab? named}) async {
    if (_started) return;
    _started = true;
    _named = named;
    if (named != null) _shown.add(named);
    await Future.wait([
      my.summary.load(),
      my.concerns.ensure(),
      my.certificates.ensure(),
      if (sessionMentor || named?.holder == HubHolder.mentor) _startDesk(),
    ]);
    if (_disposed) return;
    if (mentor) await _startDesk();
    // Mentor Engagements' count is what waits on the mentor, the number the drawer shows: read now, wherever the page
    // opens, unless it opens on that tab, which reads the same lists itself.
    if (mentor && named != HubTab.work) desk.glance.ensure();
    final s = my.summary.data;
    final menteeBySummary = !mentor || s == null || s.activeAsMentee > 0 || s.pendingOutgoing > 0;
    if (!menteeBySummary) await bought.load();
    if (_disposed) return;
    // A summary a later read replaced is not known here yet: the mentee's reads start as before.
    if (mentee || my.summary.data == null) _startMentee();
    _notify();
  }

  /// The member is back from their mentor profile, where they may have edited, created or submitted it (the website's
  /// saves invalidate the summary and the dashboard; SH-2): the summary again; the dashboard for a mentor, and for anyone
  /// whose dashboard was read (a draft, or a profile held for ICR, leaves [mentor] false yet shows its state on a
  /// mentor's tab); for a mentor what decides the row (the cohorts, and the bought facts when the summary does not say
  /// they are a mentee) and the count beside Mentor Engagements, as [start] reads them; then the mentee's side when they
  /// hold it. The Overview, once made, takes the sides and reads everything again on its next show.
  Future<void> reread() async {
    await my.summary.load();
    if (_disposed) return;
    final s = my.summary.data;
    final dashboardRead = _deskStarted;
    if (mentor) _deskStarted = true;
    await Future.wait([
      if (mentor || dashboardRead) desk.dashboard.load(),
      if (mentor) organising.load(),
      if (mentor && s != null && s.activeAsMentee == 0 && s.pendingOutgoing == 0) bought.load(),
    ]);
    if (_disposed) return;
    if (mentor) desk.glance.ensure();
    if (mentee) _startMentee();
    final overview = _overview;
    if (overview != null) {
      overview.markStale();
      unawaited(overview.setSides(mentor: mentor, mentee: mentee));
    }
    _notify();
  }

  /// Reads the mentor's dashboard and cohorts, once: a mentor's tab opened by a member the page did not know mentors.
  Future<void> ensureDesk() => _startDesk();

  /// Settings saved something. The tab shares [desk]'s dashboard and has read it again with its own save (the header's
  /// chip, the Overview's figures and listing), so only the listing's end is left, once it was read.
  Future<void> afterSettings() async {
    if (desk.listedUntil.loaded || desk.listedUntil.loading) await desk.listedUntil.load();
  }

  /// The mentor's dashboard (the header's chip, and whether the mentor's tabs have a profile to show) and the cohorts
  /// they run. The Overview reads the rest of the dashboard's figures when it opens.
  Future<void> _startDesk() async {
    if (_deskStarted) return;
    _deskStarted = true;
    await Future.wait([desk.dashboard.load(), organising.load()]);
  }

  /// What the header and the Mentoring Sessions count need of the mentee's side: the pairings (their mentors), the
  /// requests sent and the 1:1 sessions asked for. The tab reads the rest when it opens
  /// ([MenteeSessionsController.start]). The goals mentors are matched on are not read here: the header no longer shows
  /// them (owner, 15 Dec 2026), so they wait for the Goals tab ([MenteeSessionsController.ensureTab]) or the Overview,
  /// which each read them.
  void _startMentee() {
    if (_menteeStarted) return;
    _menteeStarted = true;
    my.pairings.ensure();
    my.sent.ensure();
    sessions.sessionRequests.ensure();
  }

  /// The same four reads the drawer asks (§6.1): a purchase, a plan term, a cohort place or a group seat.
  Future<bool?> _readBought() async {
    final m = repository.mentoring;
    Future<bool?> quietly(Future<bool> Function() read) async {
      try {
        return await read();
      } catch (_) {
        return null;
      }
    }

    final answers = await Future.wait([
      quietly(() async {
        final page = await m.purchasesPage(seller: false, limit: 1);
        return page.total > 0 || page.items.isNotEmpty;
      }),
      quietly(() async => (await m.planTerms()).isNotEmpty),
      quietly(() async => (await m.myProgrammes()).isNotEmpty),
      quietly(() async => (await m.groupSeats()).isNotEmpty),
    ]);
    if (answers.contains(true)) return true;
    return answers.contains(null) ? null : false;
  }

  // --- sides ---------------------------------------------------------------------------------------------------------

  /// The mentor's side: the session's word, or the summary's.
  bool get mentor => sessionMentor || my.actsAsMentor;

  /// The mentee's side: everyone who does not mentor; a mentor while they are mentored or asked a mentor, or once a
  /// read says they bought something. For a mentor a read still on its way leaves only the mentor's side, as the
  /// website's first reading does (`useMentoringSides`), so the header never offers Find a Mentor and then takes it back
  /// (SH-5); a read that failed keeps the mentee's side.
  bool get mentee {
    if (!mentor) return true;
    final s = my.summary.data;
    if (s == null) return my.summary.error != null;
    if (s.activeAsMentee > 0 || s.pendingOutgoing > 0) return true;
    if (!_answered(bought)) return false;
    return bought.data != false;
  }

  /// The sides the member holds, as the website's `useMentoringSides` lists them: the Calendar offers its All · Mentor ·
  /// Mentee chips only to a member on both.
  Set<MentoringSide> get sides => {if (mentor) MentoringSide.mentor, if (mentee) MentoringSide.mentee};

  /// Someone the member mentors now (Mentor Engagements opens for them whatever their profile's state, decision 12).
  bool get mentorsSomeone {
    final s = my.summary.data;
    return sessionMentorsSomeone || (s != null && (s.activeAsMentor > 0 || s.pendingIncoming > 0));
  }

  static bool _answered(Loader<Object?> l) => l.loaded || (!l.loading && l.error != null);

  /// The member's sides were known once ([settled]): a list that decides them read again later does not take the page
  /// back to waiting.
  bool get sidesKnown => settled || _everSettled;

  /// Everything that decides the tab row has answered (or failed).
  bool get settled {
    if (!_started || !_answered(my.summary) || !_answered(my.concerns)) return false;
    if (mentor && !_answered(organising)) return false;
    final s = my.summary.data;
    final needsBought = mentor && s != null && s.activeAsMentee == 0 && s.pendingOutgoing == 0;
    return !needsBought || _answered(bought);
  }

  /// The tab row: nothing until [settled], then every tab the member's sides show ([visibleHubTabs]), the named one
  /// and any shown before. A tab never goes while the page is open.
  List<HubTab> get tabs {
    if (settled) {
      _everSettled = true;
      _shown.addAll(
        visibleHubTabs(
          mentor: mentor,
          mentee: mentee,
          organising: organising.data?.isNotEmpty ?? false,
          hasReports: my.concerns.data?.isNotEmpty ?? false,
          named: _named,
        ),
      );
    } else if (!_everSettled) {
      return const [];
    }
    return [
      for (final t in HubTab.values)
        if (_shown.contains(t)) t,
    ];
  }

  /// A tab the page opened: in the row from now on.
  void keep(HubTab tab) {
    if (_shown.add(tab)) _notify();
  }

  // --- counts ------------------------------------------------------------------------------------------------------

  /// Mentor Engagements' count: what waits on the mentor, the number its Requests tab shows once read, the same count
  /// read at [start] until then (the drawer's), else, while that read is on its way, the summary's requests to be
  /// mentored.
  int get engagementsBadge {
    if (engagements.started && engagements.settled) return engagements.requests.count;
    return desk.glance.data?.asks ?? my.summary.data?.pendingIncoming ?? 0;
  }

  /// Mentoring Sessions' count (the website's `pendingOutgoing`): requests to be mentored nobody has answered, and the
  /// 1:1 sessions asked for that wait on a mentor or on the member.
  int get sessionsBadge {
    final groups = groupSessionRequests(sessions.sessionRequests.data ?? const <ServicePurchase>[]);
    return my.pendingSent.length + groups.timeSet.length + groups.waiting.length;
  }

  int badgeOf(HubTab tab) => switch (tab) {
    HubTab.work => engagementsBadge,
    HubTab.purchases => sessionsBadge,
    _ => 0,
  };

  // --- the header ----------------------------------------------------------------------------------------------------

  /// The member's mentors now (the header's "Mentee · N Mentors").
  int get mentorCount => sessions.mentors.length;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    // The Overview first: it listens to the two side controllers below.
    _overview?.dispose();
    engagements.removeListener(_notify);
    sessions.removeListener(_notify);
    // The sessions' side first: the mentoring controller it reads through is the mentor side's, disposed with it.
    sessions.dispose();
    engagements.dispose();
    super.dispose();
  }
}
