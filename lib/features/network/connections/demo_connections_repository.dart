import 'dart:async';
import 'dart:math' as math;

import '../../../core/api/api_error.dart';
import '../../account/account_models.dart' show FollowState;
import '../../forum/follow_events.dart';
import '../network_events.dart';
import 'connection_models.dart';
import 'connections_repository.dart';

/// The sample network for demo mode and tests: three invitations received (one with a note, two with mutual
/// connections), two sent, and a relation for any member (second degree with three shared connections, unless the
/// member is [connectedId] or has an invitation open either way). Every call is written to [calls]; the `fail…`
/// switches make a part refuse, as the API would.
///
/// My Network's sample (NETWORK.md "Seams"), fictional people only: [pool], the members ranked for People you may
/// know, whose first page cuts into two sections as the website cuts it ([sampleCompany], five people, and
/// [sampleChapter], seven) and twelve others; [connections] (Priya Menon first); eight people followed outside them
/// and twelve followers. Each write tells [NetworkEvents] (and [FollowEvents] where follows change) as
/// `ApiConnectionsRepository` does, so demo mode behaves as the app on the API.
class DemoConnectionsRepository implements ConnectionsRepository {
  DemoConnectionsRepository({
    DateTime? now,
    this.connectedId = 'u-priya',
    int suggestionCount = 120,
    int connectionCount = 24,
  }) : _now = now ?? DateTime.now() {
    received = [
      ConnectionInvitation(
        id: 'inv-r1',
        direction: InvitationDirection.received,
        person: _meera,
        note: 'We met at the Bengaluru chapter meet. I would like to stay in touch.',
        sentAt: _now.subtract(const Duration(days: 2)),
        mutualCount: 4,
      ),
      ConnectionInvitation(
        id: 'inv-r2',
        direction: InvitationDirection.received,
        person: _rahul,
        sentAt: _now.subtract(const Duration(days: 5)),
      ),
      ConnectionInvitation(
        id: 'inv-r3',
        direction: InvitationDirection.received,
        person: _kavya,
        sentAt: _now.subtract(const Duration(days: 8)),
        mutualCount: 2,
      ),
    ];
    sent = [
      ConnectionInvitation(
        id: 'inv-s1',
        direction: InvitationDirection.sent,
        person: _vikram,
        sentAt: _now.subtract(const Duration(days: 3)),
      ),
      ConnectionInvitation(
        id: 'inv-s2',
        direction: InvitationDirection.sent,
        person: _neha,
        sentAt: _now.subtract(const Duration(days: 10)),
      ),
    ];
    pool = [for (var i = 0; i < suggestionCount; i++) _suggestionAt(i)];
    connections = [
      _withConnectedAt(_priya, _now.subtract(const Duration(days: 1))),
      for (var i = 0; i < connectionCount - 1; i++) _connectionAt(i),
    ];
  }

  /// One network for a demo session, so an answer on one screen holds on the next.
  static final shared = DemoConnectionsRepository();

  final DateTime _now;

  /// The member the reader is already connected to.
  final String connectedId;

  late List<ConnectionInvitation> received;
  late List<ConnectionInvitation> sent;

  /// Members the reader connected to on this visit (accepted, or invited someone who had invited them).
  final Set<String> connectedNow = {};

  /// Who those members are, kept from their invitation, which leaves [received] once answered: without it Connections
  /// would name them "ICR member" and people search would not find them.
  final _acceptedPeople = <String, ConnectionPerson>{};

  /// Members the reader removed on this visit.
  final Set<String> removed = {};

  /// Invitations the reader sent on this visit, by member.
  final Map<String, String> sentTo = {};

  /// Follows changed on this visit, by member.
  final Map<String, bool> follows = {};

  /// Every call, as `<what>:<id>` (an invitation's note after a second colon, a list's page likewise). My Network's:
  /// `summary:me`, `suggestions:<page>`, `cohort:<key>:<page>`, `dismiss:<userId>`, `people:<query>:<page>`,
  /// `myConnections:<sort>:<search>:<page>`, `myFollowing:<outside|all>:<page>`, `myFollowers:<id>:<page>`.
  final List<String> calls = [];

  bool failRelation = false;
  bool failInvitations = false;
  bool failActions = false;
  bool failLists = false;

  /// What a failing part refuses with (a 409 `NETWORK.COOLDOWN`, say); a plain 500 when left null.
  ApiError? refuseWith;

  /// Members hidden from the reader: their relation answers 404.
  final Set<String> hidden = {};

  /// How many people [followers], [following] and [memberConnections] hold.
  int listSize = 3;

  // --- My Network's switches and sample --------------------------------------------------------------------------------

  /// The summary refuses.
  bool failSummary = false;

  /// The suggestions pages that refuse (1 is the landing's first read).
  final Set<int> failSuggestionPages = {};

  /// The cohort pages that refuse, for every cohort.
  final Set<int> failCohortPages = {};

  /// The cohort route answers 404, as an API from before it does.
  bool cohortRouteMissing = false;

  /// Search people refuses.
  bool failSearch = false;

  /// While set, every call waits for it before answering (a request held open, to see what waits meanwhile).
  Completer<void>? gate;

  /// The people ranked for People you may know, strongest first. The ranking leaves out anyone connected, invited
  /// either way, dismissed or hidden, as the API's does.
  late final List<MnSuggestion> pool;

  /// The reader's connections when the visit began, newest first (Priya Menon, then the generated ones).
  late final List<ConnectionPerson> connections;

  /// Suggestions closed on this visit.
  final Set<String> dismissed = {};

  /// The figures the summary sends for the reader's groups, chapters, councils and events; null, as an older API.
  int? groups = 3;
  int? chapters = 2;
  int? councils = 4;
  int? events = 2;

  static const _meera = ConnectionPerson(
    id: 'u-meera',
    profileSlug: 'meera-iyer',
    firstName: 'Meera',
    lastName: 'Iyer',
    headline: 'Facilities Manager · Prestige Group',
  );
  static const _rahul = ConnectionPerson(
    id: 'u-rahul',
    profileSlug: 'rahul-nair',
    firstName: 'Rahul',
    lastName: 'Nair',
    headline: 'Procurement Lead · Tata Projects',
  );
  static const _kavya = ConnectionPerson(id: 'u-kavya', firstName: 'Kavya', lastName: 'Rao', company: 'JLL');
  static const _vikram = ConnectionPerson(
    id: 'u-vikram',
    profileSlug: 'vikram-shah',
    firstName: 'Vikram',
    lastName: 'Shah',
    headline: 'Energy Manager · Schneider Electric',
  );
  static const _neha = ConnectionPerson(
    id: 'u-neha',
    firstName: 'Neha',
    lastName: 'Kulkarni',
    headline: 'Workplace Lead · Infosys',
  );
  static const _priya = ConnectionPerson(
    id: 'u-priya',
    profileSlug: 'priya-menon',
    firstName: 'Priya',
    lastName: 'Menon',
    headline: 'Workplace Experience Lead · Bluebell Estates',
  );

  /// The shared connections a relation names.
  static const mutualPeople = [_meera, _kavya, _rahul];

  /// The company, chapter and college the sample's sections are named after (fictional).
  static const sampleCompany = 'Facility Partners Ltd';
  static const sampleChapter = 'ICR Bengaluru Chapter';
  static const sampleSchool = 'College of Facility Studies';

  static const companyCohort = MnSuggestionCohort.place(MnSignal.company, sampleCompany);
  static const chapterCohort = MnSuggestionCohort.place(MnSignal.group, sampleChapter);
  static const schoolCohort = MnSuggestionCohort.place(MnSignal.school, sampleSchool);

  /// The people followed outside the reader's connections (`u-fo-<n>`).
  static const followingOutsideCount = 8;

  /// The reader's followers (`u-fr-<n>`).
  static const followerCount = 12;

  static const _firsts = [
    'Aarav', 'Diya', 'Kabir', 'Isha', 'Arjun', 'Sneha', 'Rohan', 'Ananya', 'Vivaan', 'Meghna', //
    'Karthik', 'Pooja', 'Nikhil', 'Divya', 'Siddharth', 'Lakshmi', 'Varun', 'Nandini', 'Harish', 'Tara',
  ];
  static const _lasts = [
    'Menon', 'Reddy', 'Pillai', 'Joshi', 'Bhat', 'Gupta', 'Das', 'Kulkarni', //
    'Rao', 'Iyer', 'Shetty', 'Nair', 'Desai', 'Kapoor', 'Hegde', 'Patil',
  ];
  static const _titles = [
    'Facility Manager', 'Workplace Lead', 'Procurement Head', 'Energy Manager', //
    'Soft Services Lead', 'Maintenance Engineer', 'Property Manager', 'Sustainability Lead',
  ];
  static const _orgs = [
    'Bluebell Estates',
    'Northfield Facilities',
    'Greenline Services',
    'Harbour Workplaces',
    'Lotus Property Care',
  ];

  /// What ties suggestion i to the reader: the first page's by hand (two sections and twelve others), then a cycle.
  /// C the company, G the chapter, S the college, M mutual connections, F follows you, Y you follow, A active,
  /// - a member and nothing more.
  static const _firstPage = 'CGSCGMCGSCGMCGFAGMYGA---';
  static const _cycle = 'CGCGSMA-';

  static String _tieOf(int i) => i < _firstPage.length ? _firstPage[i] : _cycle[i % _cycle.length];

  /// Suggestion i's cohorts beyond its reason's: two of the chapter's people also work at the company, and the
  /// company's first is also in the chapter, so a cohort's pages hold people another section drew already.
  static Set<String> _alsoIn(int i) => {if (i == 1 || i == 4) companyCohort.key, if (i == 0) chapterCohort.key};

  MnSuggestion _suggestionAt(int i) {
    final tie = _tieOf(i);
    final first = _firsts[i % _firsts.length];
    final last = _lasts[(i * 7 + 3) % _lasts.length];
    final atCompany = tie == 'C';
    final org = atCompany ? sampleCompany : _orgs[i % _orgs.length];
    // Every sixth of the company's people wrote no headline: their line would repeat the reason, so none is drawn.
    final noHeadline = atCompany && i % 6 == 0;
    final mutual = tie == 'M' ? 2 + i % 4 : (i == 3 ? 1 : 0);
    final reason = switch (tie) {
      'C' => const MnSuggestionReason(signal: MnSignal.company, name: sampleCompany),
      'G' => const MnSuggestionReason(signal: MnSignal.group, name: sampleChapter),
      'S' => const MnSuggestionReason(signal: MnSignal.school, name: sampleSchool),
      'M' => MnSuggestionReason(signal: MnSignal.mutual, count: mutual),
      'F' => const MnSuggestionReason(signal: MnSignal.followsYou),
      'Y' => const MnSuggestionReason(signal: MnSignal.youFollow),
      'A' => const MnSuggestionReason(signal: MnSignal.active),
      _ => MnSuggestionReason.none,
    };
    return MnSuggestion(
      person: ConnectionPerson(
        id: 'u-sg-$i',
        profileSlug: 'sample-${first.toLowerCase()}-${last.toLowerCase()}-$i',
        firstName: first,
        lastName: last,
        headline: noHeadline ? null : '${_titles[i % _titles.length]} · $org',
        company: org,
      ),
      reason: reason,
      score: math.max(1, 100 - i),
      mutualCount: mutual,
      mutuals: mutual > 0 ? const [_priya] : const [],
    );
  }

  ConnectionPerson _connectionAt(int i) {
    final first = _firsts[(i * 3 + 5) % _firsts.length];
    final last = _lasts[(i * 5 + 1) % _lasts.length];
    final org = _orgs[(i + 1) % _orgs.length];
    return ConnectionPerson(
      id: 'u-conn-$i',
      profileSlug: 'connection-${first.toLowerCase()}-${last.toLowerCase()}-$i',
      firstName: first,
      lastName: last,
      headline: i % 4 == 3 ? null : '${_titles[(i + 2) % _titles.length]} · $org',
      company: org,
      connectedAt: _now.subtract(Duration(days: 3 + i * 5)),
    );
  }

  static ConnectionPerson _withConnectedAt(ConnectionPerson p, DateTime at) => ConnectionPerson(
    id: p.id,
    profileSlug: p.profileSlug,
    firstName: p.firstName,
    lastName: p.lastName,
    avatarUrl: p.avatarUrl,
    headline: p.headline,
    company: p.company,
    coverImage: p.coverImage,
    connectedAt: at,
  );

  FollowListPerson _listPerson(String id, int i, {required bool byDefault}) => FollowListPerson(
    id: id,
    firstName: _firsts[(i * 7 + 2) % _firsts.length],
    lastName: _lasts[(i * 3 + 4) % _lasts.length],
    designation: i % 3 == 2 ? null : _titles[(i + 3) % _titles.length],
    companyName: _orgs[(i + 2) % _orgs.length],
    viewerFollows: follows[id] ?? byDefault,
  );

  // --- Plumbing -------------------------------------------------------------------------------------------------------

  Future<T> _run<T>(String what, String id, T Function() body, {bool fails = false}) async {
    calls.add('$what:$id');
    await Future<void>.delayed(Duration.zero);
    final held = gate;
    if (held != null) await held.future;
    if (fails) throw refuseWith ?? ApiError('That did not work. Try again.', statusCode: 500);
    return body();
  }

  ConnectionInvitation? _openWith(String userId, List<ConnectionInvitation> list) {
    for (final i in list) {
      if (i.person.id == userId) return i;
    }
    return null;
  }

  /// Someone the sample knows by id: a suggestion, a connection, or an invitation's person (one answered on this visit
  /// included).
  ConnectionPerson? _known(String userId) {
    final kept = _acceptedPeople[userId];
    if (kept != null) return kept;
    for (final s in pool) {
      if (s.id == userId) return s.person;
    }
    for (final c in connections) {
      if (c.id == userId) return c;
    }
    return _openWith(userId, received)?.person ?? _openWith(userId, sent)?.person;
  }

  bool _isConnected(String userId) =>
      !removed.contains(userId) &&
      (userId == connectedId || connectedNow.contains(userId) || connections.any((c) => c.id == userId));

  /// Where the reader stands to a member, as `GET /network/relation/:userId` answers.
  MemberRelation _relationOf(String userId) {
    if (_isConnected(userId)) {
      return const MemberRelation(
        state: LinkState.connected,
        degree: 1,
        mutualCount: 3,
        mutuals: mutualPeople,
        connections: 240,
      );
    }
    final theirs = _openWith(userId, received);
    final mine = _openWith(userId, sent);
    final sentNow = sentTo[userId];
    return MemberRelation(
      state: theirs != null
          ? LinkState.invitedMe
          : (mine != null || sentNow != null ? LinkState.invitedByMe : LinkState.none),
      degree: 2,
      mutualCount: 3,
      mutuals: mutualPeople,
      invitationId: theirs?.id ?? mine?.id ?? sentNow,
      connections: 128,
    );
  }

  /// The member an invitation is with: the received, the sent and this visit's, else what the app was told.
  String? _withWhom(String invitationId) {
    for (final i in [...received, ...sent]) {
      if (i.id == invitationId) return i.person.id;
    }
    for (final e in sentTo.entries) {
      if (e.value == invitationId) return e.key;
    }
    return NetworkEvents.userOf(invitationId);
  }

  // --- P08's calls ----------------------------------------------------------------------------------------------------

  @override
  Future<MemberRelation?> relation(String userId) => _run('relation', userId, () {
    if (hidden.contains(userId)) return null;
    return _relationOf(userId);
  }, fails: failRelation);

  @override
  Future<PeoplePage<ConnectionInvitation>> invitations(InvitationDirection direction, {int page = 1}) =>
      _run('invitations', direction.api, () {
        final rows = direction == InvitationDirection.received
            ? List.of(received)
            : [
                // This visit's invitations first, newest first, for the people the sample knows.
                for (final e in sentTo.entries.toList().reversed)
                  if (_openWith(e.key, sent) == null && _known(e.key) != null)
                    ConnectionInvitation(
                      id: e.value,
                      direction: InvitationDirection.sent,
                      person: _known(e.key)!,
                      sentAt: _now,
                    ),
                ...sent,
              ];
        return PeoplePage(rows: rows, total: rows.length, page: page);
      }, fails: failInvitations);

  /// Answers with the relation after the step, as the API's `{ outcome, relation }` does.
  @override
  Future<InviteResult> invite(String userId, {String? note}) async {
    final text = note?.trim() ?? '';
    final result = await _run('invite', text.isEmpty ? userId : '$userId:$text', () {
      final theirs = _openWith(userId, received);
      if (theirs != null) {
        _acceptedPeople[userId] = theirs.person;
        received.remove(theirs);
        connectedNow.add(userId);
        removed.remove(userId);
        return InviteResult(outcome: InviteOutcome.connected, relation: _relationOf(userId));
      }
      sentTo[userId] = 'inv-new-$userId';
      return InviteResult(outcome: InviteOutcome.sent, relation: _relationOf(userId));
    }, fails: failActions);
    if (result.outcome == InviteOutcome.connected) {
      NetworkEvents.accepted(userId, source: this);
    } else {
      NetworkEvents.invited(userId, invitationId: result.relation?.invitationId, source: this);
    }
    return result;
  }

  @override
  Future<MemberRelation?> accept(String invitationId) async {
    final userId = _withWhom(invitationId) ?? '';
    final relation = await _run('accept', invitationId, () {
      final i = received.where((r) => r.id == invitationId).firstOrNull;
      if (i == null) {
        throw ApiError('This invitation is no longer open.', statusCode: 409, code: 'NETWORK.INVITATION_CLOSED');
      }
      _acceptedPeople[i.person.id] = i.person;
      received.remove(i);
      connectedNow.add(i.person.id);
      removed.remove(i.person.id);
      return const MemberRelation(state: LinkState.connected, degree: 1);
    }, fails: failActions);
    NetworkEvents.accepted(userId, invitationId: invitationId, source: this);
    return relation;
  }

  @override
  Future<void> ignore(String invitationId) async {
    final userId = _withWhom(invitationId) ?? '';
    await _run('ignore', invitationId, () => received.removeWhere((r) => r.id == invitationId), fails: failActions);
    NetworkEvents.ignored(userId, invitationId: invitationId, source: this);
  }

  @override
  Future<int> withdraw(String invitationId) async {
    final userId = _withWhom(invitationId) ?? '';
    final days = await _run('withdraw', invitationId, () {
      sent.removeWhere((r) => r.id == invitationId);
      sentTo.removeWhere((_, id) => id == invitationId);
      return NetworkLimits.reinviteDays;
    }, fails: failActions);
    NetworkEvents.withdrawn(userId, invitationId: invitationId, source: this);
    return days;
  }

  @override
  Future<void> removeConnection(String userId) async {
    await _run('remove', userId, () {
      connectedNow.remove(userId);
      removed.add(userId);
    }, fails: failActions);
    NetworkEvents.removed(userId, source: this);
  }

  /// One page of [all], [size] at a time, as the API pages a list.
  static PeoplePage<T> _paged<T>(List<T> all, int page, [int size = NetworkLimits.pageSize]) {
    final from = (page - 1) * size;
    final rows = all.skip(from).take(size).toList();
    return PeoplePage(rows: rows, total: all.length, page: page, hasNext: from + rows.length < all.length);
  }

  List<ConnectionPerson> get _people => [
    for (var i = 0; i < listSize; i++)
      ConnectionPerson(
        id: 'u-person-$i',
        firstName: 'Person',
        lastName: '${i + 1}',
        headline: i.isEven ? 'Facility Executive · ICR Member Co.' : null,
        company: 'ICR Member Co.',
      ),
  ];

  @override
  Future<PeoplePage<ConnectionPerson>> memberConnections(String userId, {int page = 1}) =>
      _run('connections', '$userId:$page', () => _paged(_people, page), fails: failLists);

  @override
  Future<PeoplePage<ConnectionPerson>> mutual(String userId, {int page = 1}) =>
      _run('mutual', '$userId:$page', () => _paged(mutualPeople, page), fails: failLists);

  List<FollowListPerson> _followPeople(String prefix, String word) => [
    for (var i = 0; i < listSize; i++)
      FollowListPerson(
        id: '$prefix-$i',
        firstName: word,
        lastName: '${i + 1}',
        designation: i.isEven ? 'Facility Executive' : null,
        companyName: 'ICR Member Co.',
        viewerFollows: follows['$prefix-$i'] ?? i == 0,
      ),
  ];

  @override
  Future<PeoplePage<FollowListPerson>> followers(String idOrSlug, {int page = 1}) => _run(
    'followers',
    '$idOrSlug:$page',
    () => _paged(_followPeople('u-follower', 'Follower'), page),
    fails: failLists,
  );

  @override
  Future<PeoplePage<FollowListPerson>> following(String idOrSlug, {int page = 1}) => _run(
    'following',
    '$idOrSlug:$page',
    () => _paged(_followPeople('u-followed', 'Followed'), page),
    fails: failLists,
  );

  @override
  Future<FollowState> follow(String userId) async {
    final state = await _run('follow', userId, () {
      follows[userId] = true;
      return const FollowState(followers: 1, following: 0, viewerFollows: true);
    }, fails: failActions);
    FollowEvents.note(userId, follows: true);
    return state;
  }

  @override
  Future<FollowState> unfollow(String userId) async {
    final state = await _run('unfollow', userId, () {
      follows[userId] = false;
      return const FollowState(followers: 0, following: 0, viewerFollows: false);
    }, fails: failActions);
    FollowEvents.note(userId, follows: false);
    return state;
  }

  // --- My Network -----------------------------------------------------------------------------------------------------

  /// The reader's connections now, newest first: this visit's first, less those removed.
  List<ConnectionPerson> get _connectedPeople => [
    for (final id in connectedNow.toList().reversed)
      if (!removed.contains(id) && !connections.any((c) => c.id == id))
        _withConnectedAt(_known(id) ?? ConnectionPerson(id: id, firstName: '', lastName: ''), _now),
    ...connections.where((c) => !removed.contains(c.id)),
  ];

  List<FollowListPerson> get _followingOutside => [
    for (var i = 0; i < followingOutsideCount; i++) _listPerson('u-fo-$i', i, byDefault: true),
  ];

  List<FollowListPerson> get _followers => [
    for (var i = 0; i < followerCount; i++) _listPerson('u-fr-$i', i + 20, byDefault: i % 3 == 0),
  ];

  @override
  Future<MnNetworkSummary> summary() => _run('summary', 'me', () {
    final sentNow = sentTo.keys.where((id) => _openWith(id, sent) == null).length;
    return MnNetworkSummary(
      connections: _connectedPeople.length,
      invitationsReceived: received.length,
      invitationsSent: sent.length + sentNow,
      following: _followingOutside.where((p) => p.viewerFollows).length,
      followers: followerCount,
      invitationsLeft: math.max(0, 100 - sentTo.length),
      groups: groups,
      chapters: chapters,
      councils: councils,
      events: events,
    );
  }, fails: failSummary);

  /// Whom the ranking still offers: nobody connected, invited either way, dismissed or hidden.
  bool _offered(MnSuggestion s) =>
      !dismissed.contains(s.id) &&
      !hidden.contains(s.id) &&
      !_isConnected(s.id) &&
      !sentTo.containsKey(s.id) &&
      _openWith(s.id, received) == null &&
      _openWith(s.id, sent) == null;

  /// The cohorts suggestion i belongs to: its reason's, and any it shares besides.
  Set<String> _cohortsOf(int i) => {?pool[i].reason.cohort?.key, ..._alsoIn(i)};

  static MnSuggestionPage _pageOf(List<MnSuggestion> ranked, int page) {
    final from = (page - 1) * MnLimits.suggestionPage;
    final rows = page > MnLimits.suggestionPages
        ? const <MnSuggestion>[]
        : ranked.skip(from).take(MnLimits.suggestionPage);
    return MnSuggestionPage(people: rows.toList(), page: page);
  }

  @override
  Future<MnSuggestionPage> suggestions({int page = 1}) => _run(
    'suggestions',
    '$page',
    () => _pageOf(pool.where(_offered).toList(), page),
    fails: failSuggestionPages.contains(page),
  );

  @override
  Future<MnSuggestionPage> suggestionCohort(MnSuggestionCohort cohort, {int page = 1}) =>
      _run('cohort', '${cohort.key}:$page', () {
        if (cohortRouteMissing) throw ApiError('Cannot GET /api/v1/network/suggestions/cohort', statusCode: 404);
        final ranked = [
          for (var i = 0; i < pool.length; i++)
            if (_offered(pool[i]) && _cohortsOf(i).contains(cohort.key)) pool[i],
        ];
        return _pageOf(ranked, page);
      }, fails: failCohortPages.contains(page));

  @override
  Future<void> dismissSuggestion(String userId) async {
    await _run('dismiss', userId, () => dismissed.add(userId), fails: failActions);
    NetworkEvents.dismissed(userId, source: this);
  }

  /// Under two characters (after trimming) an empty page and no call, as the API repository.
  @override
  Future<PeoplePage<MnPersonResult>> searchPeople(String query, {int page = 1}) async {
    var text = query.trim();
    if (text.length > MnLimits.searchMax) text = text.substring(0, MnLimits.searchMax);
    if (text.length < MnLimits.searchMin) return const PeoplePage(rows: []);
    return _run('people', '$text:$page', () {
      final q = text.toLowerCase();
      final everyone = <String, ConnectionPerson>{
        for (final p in _connectedPeople) p.id: p,
        for (final i in [...received, ...sent]) i.person.id: i.person,
        for (final s in pool) s.id: s.person,
      };
      final found = <MnPersonResult>[];
      for (final p in everyone.values) {
        if (hidden.contains(p.id)) continue;
        final words = '${p.fullName} ${p.headline ?? ''} ${p.company ?? ''}'.toLowerCase();
        if (!words.contains(q)) continue;
        final suggestion = pool.where((s) => s.id == p.id).firstOrNull;
        final known = _relationOf(p.id);
        final relation = known.state == LinkState.none && suggestion != null
            ? MemberRelation(
                state: LinkState.none,
                degree: suggestion.mutualCount > 0 ? 2 : 3,
                mutualCount: suggestion.mutualCount,
                mutuals: suggestion.mutuals,
              )
            : MemberRelation(
                state: known.state,
                degree: known.degree,
                mutualCount: known.mutualCount,
                mutuals: known.mutuals.take(1).toList(),
                invitationId: known.invitationId,
              );
        found.add(MnPersonResult(person: p, relation: relation));
      }
      // Closest first, then by name, as the API orders them.
      found.sort((a, b) {
        final byDegree = (a.relation.degree ?? 9).compareTo(b.relation.degree ?? 9);
        return byDegree != 0 ? byDegree : a.person.fullName.toLowerCase().compareTo(b.person.fullName.toLowerCase());
      });
      return _paged(found, page, MnLimits.searchPage);
    }, fails: failSearch);
  }

  @override
  Future<PeoplePage<ConnectionPerson>> myConnections({
    String? search,
    MnConnectionSort sort = MnConnectionSort.recent,
    int page = 1,
  }) {
    final text = search?.trim() ?? '';
    return _run('myConnections', '${sort.api}:$text:$page', () {
      final q = text.toLowerCase();
      final rows = [
        for (final p in _connectedPeople)
          if (q.isEmpty || p.fullName.toLowerCase().contains(q)) p,
      ];
      int byWord(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());
      switch (sort) {
        case MnConnectionSort.recent:
          rows.sort((a, b) => (b.connectedAt ?? _now).compareTo(a.connectedAt ?? _now));
        case MnConnectionSort.name:
          rows.sort((a, b) {
            final first = byWord(a.firstName, b.firstName);
            return first != 0 ? first : byWord(a.lastName, b.lastName);
          });
        case MnConnectionSort.lastName:
          rows.sort((a, b) {
            final last = byWord(a.lastName, b.lastName);
            return last != 0 ? last : byWord(a.firstName, b.firstName);
          });
      }
      return _paged(rows, page);
    }, fails: failLists);
  }

  @override
  Future<PeoplePage<FollowListPerson>> myFollowing({bool outsideConnections = true, int page = 1}) => _run(
    'myFollowing',
    '${outsideConnections ? 'outside' : 'all'}:$page',
    // Only the people the reader follows, as the API's list: someone unfollowed leaves it at the next read.
    () => _paged([
      for (final p in _followingOutside)
        if (p.viewerFollows) p,
      if (!outsideConnections)
        for (final c in _connectedPeople)
          if (follows[c.id] ?? true)
            FollowListPerson(
              id: c.id,
              profileSlug: c.profileSlug,
              firstName: c.firstName,
              lastName: c.lastName,
              designation: c.headline,
              companyName: c.company,
              viewerFollows: true,
            ),
    ], page),
    fails: failLists,
  );

  @override
  Future<PeoplePage<FollowListPerson>> myFollowers(String myId, {int page = 1}) =>
      _run('myFollowers', '$myId:$page', () => _paged(_followers, page), fails: failLists);
}
