import 'package:flutter/foundation.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../mentor_desk/mentor_desk_controller.dart';
import '../../mentor_desk/mentor_desk_models.dart';
import '../../mentor_desk/mentor_desk_repository.dart';
import '../../mentorship/mentorship_models.dart' show Mentor;
import '../loader.dart';
import '../mentee_side/mentee_sessions_controller.dart';
import '../mentor_side/mentor_asks.dart';
import '../mentoring_clock.dart';
import '../mentoring_models.dart';
import '../mentoring_repository.dart';
import '../my_mentoring_controller.dart';
import 'overview_model.dart';

/// A featured placement for the mentor (`GET /promotions/quote?sku=FEATURED_MENTOR`): its price for a month, and
/// until when a running one lasts.
class FeaturedQuote {
  const FeaturedQuote({required this.listPaisa, this.runningUntil});

  final int listPaisa;
  final DateTime? runningUntil;
}

/// The Overview's reads the app had no call for, each as the website makes it.
class OverviewReads {
  OverviewReads(this.repository);

  final MentoringRepository repository;

  ApiClient get _api => repository.api;

  /// Times a mentor proposed that wait on the member's answer (`GET /mentorship/sessions/awaiting-me`).
  Future<List<PairingSession>> awaitingMe() async {
    try {
      final res = await _api.dio.get<dynamic>('/mentorship/sessions/awaiting-me');
      final data = res.data;
      final rows = data is Map ? asMaps(data['data']) : asMaps(data);
      return [for (final s in rows) repository.sessionFrom(s)];
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// The group sessions the mentor hosts, drafts included (`GET /mentorship/group-sessions?mine=true&limit=50`, the
  /// website's Group Sessions card; the app's `hostedGroupSessions` leaves drafts out).
  Future<List<GroupSession>> hostedWithDrafts() async {
    try {
      final res = await _api.dio.get<dynamic>(
        '/mentorship/group-sessions',
        queryParameters: {'mine': true, 'limit': 50},
      );
      final data = res.data;
      return [for (final g in asMaps(data is Map ? data['data'] : data)) repository.groupFrom(g)];
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// The mentors the matching engine recommends (`GET /mentorship/mentors/recommended`, the website's
  /// `useRecommendedMentors`): each as the rail's row and as the directory's card the first visit draws, from one read.
  /// A plan without smart matching is refused, and the cards then fall back to the saved mentors.
  Future<List<RecommendedCard>> recommendedCards() async {
    try {
      final res = await _api.dio.get<dynamic>('/mentorship/mentors/recommended');
      final data = res.data;
      return [
        for (final m in asMaps(data is Map ? data['data'] : data))
          if (m['id'] is String)
            RecommendedCard(
              row: RecommendedMentor(
                mentorProfileId: m['id'] as String,
                person: repository.personFrom(_map(m['user']), subline: _text(m['headline'])),
                matchScore: (m['matchScore'] as num?)?.toDouble(),
              ),
              card: mentorCardFrom(m),
            ),
      ];
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// A mentor card of the API (`MentorCardDto`) as the directory's card reads one, as the directory's own repository
  /// maps it: the current role ("Title @ Organisation"), the cover (an upload, or a ready-made one by its id), the
  /// competencies, the company on the account else on the role.
  Mentor mentorCardFrom(Map<String, dynamic> json) {
    final user = _map(json['user']) ?? const <String, dynamic>{};
    final company = _map(user['company']);
    final current = _map(_map(json['career'])?['currentRole']);
    final cover = _text(json['coverImage']);
    final uploaded = cover != null && cover.startsWith('/uploads/');
    final accountCompany = _text(company?['name']);
    final roleTitle = _text(current?['title']);
    final roleCompany = _text(current?['organisation']);
    return Mentor(
      id: json['id'] as String,
      userId: _text(user['id']),
      name: '${user['firstName'] ?? ''} ${user['lastName'] ?? ''}'.trim(),
      headline: _text(json['headline']),
      role: roleTitle == null && roleCompany == null ? null : [?roleTitle, ?roleCompany].join(' @ '),
      avatar: repository.picture(_text(user['avatarUrl'])),
      cover: uploaded ? repository.picture(cover) : null,
      coverPreset: cover != null && !uploaded ? cover : null,
      expertise: [for (final c in json['competencies'] as List? ?? const []) c.toString()],
      approved: json['status'] == 'APPROVED',
      topMentor: json['isTopMentor'] == true,
      featured: json['featured'] == true,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      yearsExperience: (json['yearsExperience'] as num?)?.toInt(),
      companyName: accountCompany ?? roleCompany,
      companyLogo: repository.picture(_text(company?['logoUrl'])),
      companyOnAccount: accountCompany != null,
    );
  }

  static Map<String, dynamic>? _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;

  static String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  /// The featured placement's quote, or null when the mentor has nothing to promote (the website then draws no card).
  Future<FeaturedQuote?> featuredQuote() async {
    try {
      final res = await _api.dio.get<dynamic>(
        '/promotions/quote',
        queryParameters: {'sku': 'FEATURED_MENTOR', 'months': 1},
      );
      final data = res.data;
      if (data is! Map || data['listPaisa'] is! num) return null;
      return FeaturedQuote(
        listPaisa: (data['listPaisa'] as num).toInt(),
        runningUntil: parseDate(data['runningUntil']),
      );
    } catch (_) {
      return null;
    }
  }
}

/// What My Mentoring's Overview reads, for whichever sides the member holds: the mentor's through the Mentor
/// Dashboard's controller (its dashboard, mentees, sales and terms, listing and reviews), the mentee's through "My
/// mentoring"'s controller (pairings, requests, goals, saved mentors, quota, the goals form), both diaries, and the
/// few reads only the Overview makes. Each side loads when the member holds it; a read that fails leaves its card out,
/// and only the pairings of a mentee who does not mentor stop the page (a mentor's dashboard that fails is a line with
/// Try Again, [dashboardError]).
///
/// My Mentoring makes it once and keeps it for the page's life (OV-3), reading through the controllers its other tabs
/// read through: Mentoring Sessions' (`sessions`, whose member-side controller is the mentor side's too) and the Mentor
/// Dashboard's (`desk`). A list two tabs show is then read once, and a member who comes back to the tab sees it at once
/// ([revisit]). Given neither, it makes its own and disposes them with itself.
class OverviewController extends ChangeNotifier {
  OverviewController({
    required this.api,
    required bool mentor,
    required bool mentee,
    this.viewerId,
    DateTime Function()? now,
    MenteeSessionsController? sessions,
    MentorDeskController? desk,
  }) : repository = sessions?.repository ?? MentoringRepository(api: api),
       _now = now,
       _mentor = mentor,
       _mentee = mentee,
       _sessions = sessions,
       _sharedDesk = desk {
    reads = OverviewReads(repository);
    my = sessions?.my ?? MyMentoringController(repository);
    _source.addListener(_notify);
    awaiting = Loader(reads.awaitingMe, _notify);
    openBought = Loader(() => repository.purchasesWhere(seller: false, scope: 'open'), _notify);
    sessionRequests =
        sessions?.sessionRequests ??
        Loader(() => repository.purchasesWhere(seller: false, scope: 'all', requests: 'only'), _notify);
    terms = my.book.terms;
    recommended = Loader(reads.recommendedCards, _notify);
    facts = sessions?.matching ?? Loader(repository.matchingFacts, _notify);
    paid = Loader(() {
      final w = paidWindow(this.now);
      return repository.bookingsBetween(w.from, w.to);
    }, _notify);
    month = Loader(() {
      final w = monthWindow(this.now);
      return repository.sessionsBetween(w.from, w.to);
    }, _notify);
    notes = Loader(() {
      final w = notesWindow(this.now);
      return repository.sessionsBetween(w.from, w.to);
    }, _notify);
    hosted = Loader(reads.hostedWithDrafts, _notify);
    featured = Loader(reads.featuredQuote, _notify);
  }

  /// How long what the Overview read stays as it is: a member back on the tab within it sees it with no read; after
  /// it, the cards stay while everything is read again behind them (OV-3).
  static const freshFor = Duration(minutes: 1);

  final ApiClient api;
  final MentoringRepository repository;

  /// The signed-in member's id: a missed session both people missed waits on them only when someone else reported it.
  final String? viewerId;
  final DateTime Function()? _now;

  /// Mentoring Sessions' controller, when the page shares it: [my], the 1:1 sessions asked for and the matching facts
  /// are its own. The recommended mentors are the Overview's own read, which keeps the directory's cards as well.
  final MenteeSessionsController? _sessions;

  /// The Mentor Dashboard's controller, when the page shares it ([desk] once the member mentors).
  final MentorDeskController? _sharedDesk;

  bool _mentor;
  bool _mentee;
  bool _disposed = false;
  bool _mentorStarted = false;
  bool _menteeStarted = false;
  bool _started = false;

  /// The dashboard has answered once (data or a refusal): read again, it keeps the cards rather than a spinner.
  bool _dashboardAnswered = false;

  /// When the Overview last read everything ([start], [refresh]).
  DateTime? _readAt;

  late final OverviewReads reads;

  /// The member-side controller: pairings, requests sent, the sessions ahead, quota, the goals form, goals, saved.
  late final MyMentoringController my;

  /// The Mentor Dashboard's controller, there once the member mentors.
  MentorDeskController? desk;

  late final Loader<List<PairingSession>> awaiting;
  late final Loader<List<ServicePurchase>> openBought;
  late final Loader<List<ServicePurchase>> sessionRequests;

  /// The plans the member bought ([my]'s purchases book: Mentoring Sessions shows the same).
  late final Loader<List<PlanTerm>> terms;

  /// The mentors recommended, each as the rail's row and the first visit's card ([recommendedRows] for the rail).
  late final Loader<List<RecommendedCard>> recommended;
  late final Loader<MatchingFacts> facts;
  late final Loader<List<RangeBooking>> paid;
  late final Loader<List<PairingSession>> month;
  late final Loader<List<PairingSession>> notes;
  late final Loader<List<GroupSession>> hosted;
  late final Loader<FeaturedQuote?> featured;

  DateTime get now => (_now ?? mentoringNow)();
  bool get mentor => _mentor;
  bool get mentee => _mentee;

  /// What the controller listens to for [my]'s lists: Mentoring Sessions' controller when shared, else [my].
  Listenable get _source => _sessions ?? my;

  // --- reading -----------------------------------------------------------------------------------------------------

  /// The first reads, once. A list the page already read (the dashboard, the pairings, the requests sent, a list
  /// another tab showed) is not read again.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _readAt = now;
    _notify();
    await Future.wait([my.upcoming.ensure(), paid.ensure(), if (_mentor) _startMentor(), if (_mentee) _startMentee()]);
  }

  /// The member is on the tab again: what was read stays drawn, and everything is read again only once it is
  /// [freshFor] old (the first visit reads it all, [start]).
  Future<void> revisit() {
    if (!_started) return start();
    final at = _readAt;
    if (at != null && now.difference(at) < freshFor) return Future.value();
    return refresh();
  }

  /// What the Overview shows changed elsewhere (the member's mentor profile was edited or submitted): the next
  /// [revisit] reads everything again, however recent the last read (SH-2).
  void markStale() => _readAt = null;

  /// The member's sides changed while the page was open: reads the side they took up.
  Future<void> setSides({required bool mentor, required bool mentee}) async {
    if (mentor == _mentor && mentee == _mentee) return;
    _mentor = mentor;
    _mentee = mentee;
    final reads = <Future<void>>[if (_started && mentor) _startMentor(), if (_started && mentee) _startMentee()];
    _notify();
    await Future.wait(reads);
  }

  /// Everything the Overview shows, read again (pull to refresh, or [revisit] after [freshFor]).
  Future<void> refresh() async {
    _started = true;
    _readAt = now;
    await Future.wait([
      my.upcoming.load(),
      paid.load(),
      if (_mentor) _mentorStarted ? _mentorReads(fresh: true) : _startMentor(),
      if (_mentee) _menteeStarted ? _menteeReads(fresh: true) : _startMentee(),
    ]);
  }

  Future<void> _startMentor() {
    if (_mentorStarted) return Future.value();
    _mentorStarted = true;
    final d =
        _sharedDesk ??
        MentorDeskController(
          MentorDeskRepository(api: api),
          viewerId: viewerId,
          nowFn: _now,
        );
    desk = d..addListener(_notify);
    _noteDashboard();
    return _mentorReads(fresh: false);
  }

  /// The mentor's lists: the dashboard, the mentees, the listing's end, what waits on them (requests, sales, sold
  /// terms), the group sessions they host, the notes window, this month's sessions and the featured placement.
  Future<void> _mentorReads({required bool fresh}) {
    final d = desk!;
    return Future.wait([
      for (final l in <Loader<Object?>>[
        d.dashboard,
        d.roster,
        d.listedUntil,
        d.mentoring.received,
        d.sold,
        d.terms,
        hosted,
        notes,
        month,
        featured,
      ])
        fresh ? l.load() : l.ensure(),
    ]);
  }

  Future<void> _startMentee() {
    if (_menteeStarted) return Future.value();
    _menteeStarted = true;
    return _menteeReads(fresh: false);
  }

  Future<void> _menteeReads({required bool fresh}) => Future.wait([
    for (final l in <Loader<Object?>>[
      my.pairings,
      my.sent,
      my.quota,
      my.intent,
      my.goals,
      my.saved,
      awaiting,
      openBought,
      sessionRequests,
      terms,
      recommended,
      facts,
    ])
      fresh ? l.load() : l.ensure(),
  ]);

  /// A meeting link was added or changed: the two diaries again, and the sales a paid call's link lives on.
  Future<void> reloadDiary() => Future.wait([my.upcoming.load(), paid.load(), if (desk != null) desk!.sold.load()]);

  /// A group session was created: the mentor's hosted list again.
  Future<void> reloadHosted() => hosted.load();

  // --- what the cards read -----------------------------------------------------------------------------------------

  static bool _settled(Loader<Object?> l) => l.loaded || l.error != null;

  DeskDashboard? get dashboard => desk?.dashboard.data;
  DeskProfile? get profile => dashboard?.hasProfile == true ? dashboard?.profile : null;

  /// A mentor with a profile: their listing, reputation and figures show.
  bool get mentorSide => _mentor && profile != null;

  /// The recommended mentors as the rail's rows.
  List<RecommendedMentor> get recommendedRows => [for (final r in recommended.data ?? const <RecommendedCard>[]) r.row];

  /// The two reads the matching card is drawn from have answered (the goals form, the mobile number): before, a
  /// complete member's number still reads as missing, and the card would be drawn and then go (RL-2).
  bool get matchingKnown => _settled(my.intent) && _settled(facts);

  /// The mentee's live pairings (theirs as the mentee, active or paused).
  List<Pairing> get pairings => _mentee ? menteePairings(my.pairings.data) : const [];
  bool get hasMentors => pairings.isNotEmpty;
  bool get dual => _mentor && _mentee;

  /// Still reading what the page cannot stand without: anything at all before the first read; a mentor's dashboard
  /// until it first answers (read again, the cards stay); a mentee's pairings.
  bool get loading {
    if (!_started) return true;
    if (_mentor) return desk == null || !_dashboardAnswered;
    if (_mentee) return my.pairings.data == null && my.pairings.error == null;
    return false;
  }

  /// Why the page could not be read: the pairings' refusal for a mentee who does not mentor.
  String? get error => !_mentor && _mentee && my.pairings.data == null ? my.pairings.error : null;

  /// The mentor's dashboard could not be read: the figures, the listing and the reputation stay out and one line says
  /// so, with Try Again ([retryDashboard]); every other card stands (OV-5, as the website's Overview draws without it).
  String? get dashboardError {
    final d = desk?.dashboard;
    return _mentor && d != null && d.data == null ? d.error : null;
  }

  /// Reads the mentor's dashboard again (the line's Try Again).
  Future<void> retryDashboard() => desk?.dashboard.load() ?? Future.value();

  /// What waits on the mentor in My Mentor Engagements, once its four reads have settled (a failed one counts as
  /// empty, as it does there); null while any is read.
  MentorRequestsModel? get asks {
    final d = desk;
    if (d == null) return null;
    if (!_settled(d.mentoring.received) || !_settled(d.sold) || !_settled(d.terms) || !_settled(hosted)) return null;
    return buildMentorRequests(
      incoming: d.mentoring.received.data ?? const [],
      sold: d.sold.data ?? const [],
      terms: d.terms.data ?? const [],
      hosted: hosted.data ?? const [],
      now: now,
      viewerId: viewerId,
    );
  }

  NeedsList get mentorNeedsList {
    if (!_mentor) return const NeedsList();
    final model = asks;
    return mentorNeeds(
      asks: model,
      window: notes.data,
      pendingRequests: dashboard?.requestsPending ?? 0,
      loading: model == null || !_settled(notes),
    );
  }

  NeedsList get menteeNeedsList {
    if (!_mentee) return const NeedsList();
    return menteeNeeds(
      proposed: awaiting.data,
      open: openBought.loaded ? openBought.data : null,
      terms: terms.loaded ? terms.data : null,
      sent: my.sent.data,
      now: now,
      viewerId: viewerId,
    );
  }

  /// Both sides' rows as one list.
  List<OverviewNeed> get needs => mergeNeeds([...mentorNeedsList.items, ...menteeNeedsList.items]);

  /// Both diaries, soonest first, on the sides the member holds.
  List<UpNextEntry> get upNext => upNextRows(
    sessions: my.upcoming.data ?? const [],
    bookings: paid.data ?? const [],
    mentor: _mentor,
    mentee: _mentee,
    now: now,
  );

  bool get upNextLoading => my.upcoming.data == null && my.upcoming.error == null;

  int get pendingOutgoing => pendingOutgoingOf(my.sent.data, sessionRequests.data);

  /// The oldest request to be mentored still waiting on the mentor.
  DateTime? get oldestRequestAt {
    final pending = [
      for (final r in desk?.mentoring.received.data ?? const <MentoringRequest>[])
        if (r.status == RequestStatus.pending) r.createdAt,
    ]..sort();
    return pending.firstOrNull;
  }

  List<OverviewKpi> get kpis {
    final d = dashboard;
    final p = profile;
    return overviewKpis(
      mentor: mentorSide,
      mentee: _mentee && hasMentors,
      figures: d == null
          ? null
          : MentorFigures(
              menteesActive: d.menteesActive,
              menteesCompleted: d.menteesCompleted,
              requestsPending: d.requestsPending,
              rating: p?.rating ?? 0,
              ratingCount: p?.ratingCount ?? 0,
              oldestRequestAt: oldestRequestAt,
            ),
      pairings: pairings,
      pendingOutgoing: pendingOutgoing,
      upNext: upNext,
      month: month.data,
      goals: my.goals.data,
      now: now,
    );
  }

  /// The goals worked on with the member's mentors.
  List<PairingGoal> get menteeGoals {
    final ids = {for (final p in pairings) p.id};
    return [
      for (final g in my.goals.data ?? const <PairingGoal>[])
        if (ids.contains(g.mentorshipId)) g,
    ];
  }

  // --- acting ------------------------------------------------------------------------------------------------------

  /// Opens the reviews the mentor received (the Mentor Dashboard's Reviews tab).
  Future<void> ensureReviews() => desk?.ensureTab(DeskTab.reviews) ?? Future.value();

  void _noteDashboard() {
    final d = desk?.dashboard;
    if (d != null && (d.data != null || d.error != null)) _dashboardAnswered = true;
  }

  void _notify() {
    _noteDashboard();
    if (!_disposed) notifyListeners();
  }

  /// Leaves alone what the page shares ([my] and [desk] are then its own to dispose).
  @override
  void dispose() {
    _disposed = true;
    _source.removeListener(_notify);
    if (_sessions == null) my.dispose();
    desk?.removeListener(_notify);
    if (_sharedDesk == null) desk?.dispose();
    super.dispose();
  }
}
