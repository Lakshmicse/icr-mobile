import 'package:dio/dio.dart' show Options;

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/config.dart';
import 'mentor_filter_labels.dart';
import 'mentor_saves.dart';
import 'mentorship_format.dart';
import 'mentorship_models.dart';
import 'mentorship_repository.dart';

/// The Mentorship screens from the API: the public directory
/// (`GET /mentorship/mentors` and its `facets`), the public stats, the open
/// cohort programmes, the next group sessions with a seat, the mentors matched
/// to the member's goals, and what is known about the viewer (saved mentors,
/// who they follow, their company and their own focus areas) for "Top Mentors
/// in My Network" and the selected topics.
class ApiMentorshipRepository implements MentorshipRepository {
  ApiMentorshipRepository({required this.api});

  final ApiClient api;

  /// The ids of the mentors the member saved, which paint the hearts (see [_flags]).
  Set<String>? _savedIds;

  /// The read of [_savedIds] on its way, which a second asker joins.
  Future<void>? _savedRead;

  /// Saves and unsaves made while [_savedRead] was on its way: its answer may be older than they are, so they are laid
  /// over it.
  final _savedEdits = <String, bool>{};

  /// Where [MentorSaves] stood when [_savedIds] was read (or, before any read, when this repository was made): a save
  /// made on another screen after it (the mentor's page, My Mentoring) is laid over the ids, so a later page of the
  /// directory draws it too ([_isSaved]). A choice older than that is in what the API answers.
  int _savedMark = MentorSaves.instance.mark;

  /// The directory design shows eight cards a page.
  static const pageSize = 8;

  /// How many category chips the landing offers, and how many topic chips.
  static const _categoryCount = 8;
  static const _topicCount = 9;
  static const _companyCount = 8;
  static const _shelfSize = 8;

  /// Open programmes read for "Cohort Programmes", group sessions for "Featured Sessions" (the website's), and the
  /// matched mentors shown.
  static const _programmeCount = 6;
  static const _sessionReads = 8;
  static const matchedCount = 4;

  @override
  Future<MentorshipOverview> overview({String? category}) async {
    final competencies = _facet((await _get('/mentorship/mentors/facets'))['competencies']);
    final categories = competencies.take(_categoryCount).toList();
    // The design opens with the most-listed domain lit, and the shelves are its.
    final chosen = category ?? categories.firstOrNull?.label;
    final scope = <String, dynamic>{'competencies': ?chosen};
    final results = await Future.wait([
      _rows('/mentorship/mentors', {'limit': 48, 'sortBy': 'rating', 'sortDir': 'desc', ...scope}, required: true),
      _rows('/mentorship/mentors', {
        'limit': 24,
        'sortBy': 'sessionsCompleted',
        'sortDir': 'desc',
        ...scope,
      }, required: true),
      // "New to ICR": an aid, left out when it cannot be read.
      _rows('/mentorship/mentors', {'limit': 24, 'sortBy': 'createdAt', 'sortDir': 'desc', ...scope}),
      _stats(),
      _openCohorts(),
      _featuredSessions(),
      _viewer(),
    ]);
    final rated = (results[0] as List<Map<String, dynamic>>).map(_mentor).toList();
    final busiest = (results[1] as List<Map<String, dynamic>>).map(_mentor).toList();
    final newest = (results[2] as List<Map<String, dynamic>>).map(_mentor).toList();
    final numbers = results[3] as MentorshipNumbers?;
    final cohorts = results[4] as List<MentorCohort>;
    final sessions = results[5] as List<FeaturedSession>;
    final viewer = results[6] as _Viewer;

    final topics = toneTopics(competencies.skip(_categoryCount).take(_topicCount).toList(), viewer.focusAreas);

    // Both grids carry the design's title. The first is the viewer's network
    // (saved, followed, same employer) ahead of the best rated; the second is
    // the most sessions delivered, and the third ("New to ICR") the newest
    // listed, each without repeating a face from an earlier one (the website's
    // `fresh`).
    final first = networkFirst(
      rated,
      saved: _savedIds ?? const {},
      followed: viewer.followedUsers,
      company: viewer.company,
    ).take(_shelfSize).toList();
    final shown = first.map((m) => m.id).toSet();
    final second = busiest.where((m) => !shown.contains(m.id)).take(_shelfSize).toList();
    shown.addAll(second.map((m) => m.id));
    final third = newest.where((m) => !shown.contains(m.id)).take(_shelfSize).toList();

    return MentorshipOverview(
      categories: categories,
      selectedCategory: chosen,
      domainsBadge: domainsBadgeFor(competencies.length),
      domains: competencies,
      companies: groupByEmployer(rated).take(_companyCount).toList(),
      shelves: [
        if (first.isNotEmpty) MentorShelf(key: 'network', title: mentorNetworkTitle, mentors: first),
        if (second.isNotEmpty)
          MentorShelf(key: 'network-2', title: mentorNetworkTitle, mentors: second, sort: MentorSort.sessionsCompleted),
        if (third.isNotEmpty)
          MentorShelf(
            key: 'newest',
            title: newToIcrTitle,
            lead: newToIcrLead,
            mentors: third,
            sort: MentorSort.createdAt,
          ),
      ],
      topics: topics,
      banner: MentorBanner(
        title: 'Become an ICR Mentor & Shape the Next Generation',
        body: bannerBody(numbers?.mentors ?? 0),
        cta: 'Apply as Mentor',
        photo: mentorBannerPhoto,
        // The form, where every "Become a mentor" inside the website goes (`useBecomeMentorHref`); the page about
        // mentoring on ICR, `/become-a-mentor`, is for a link from outside the app.
        link: '/mentorship/become-a-mentor',
      ),
      cohorts: cohorts,
      sessions: sessions,
      numbers: numbers,
    );
  }

  @override
  Future<List<MentorCategory>> categories() async => _facet((await _get('/mentorship/mentors/facets'))['competencies']);

  /// `GET /mentorship/mentors/facets`: the domains, cities, employers, certifications, languages and career stages
  /// (`MentorAudience` values) of the listed directory, each with its mentor count, most first.
  @override
  Future<MentorFacets> facets() async {
    final res = await _get('/mentorship/mentors/facets');
    return MentorFacets(
      competencies: _facet(res['competencies']),
      cities: _facet(res['cities']),
      companies: _facet(res['companies']),
      certifications: _facet(res['certifications']),
      languages: _facet(res['languages']),
      audiences: _facet(res['audiences']),
    );
  }

  /// How many mentors the search box suggests (the website's `SUGGEST_MENTORS`).
  static const suggestedMentors = 4;

  /// `GET /mentorship/mentors?search=<words>&limit=4`, as the website's suggestions ask it (no sort, no page).
  @override
  Future<List<Mentor>> suggestMentors(String words) async {
    final res = await _get('/mentorship/mentors', {'search': words.trim(), 'limit': suggestedMentors});
    final rows = (res['data'] as List? ?? const []).cast<Map<String, dynamic>>();
    return rows.map(_mentor).take(suggestedMentors).toList();
  }

  /// `GET /locations/search?q=`: ICR's city list first, then (from three letters) Google's places, which the API
  /// asks and pays for. A suggestion list: one that cannot be read leaves the directory's own cities.
  @override
  Future<List<CityChoice>> places(String query) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    try {
      final res = await api.dio.get<dynamic>('/locations/search', queryParameters: {'q': q});
      final data = res.data;
      final rows = data is List ? data : (data is Map ? data['data'] as List? : null) ?? const [];
      return [
        for (final r in rows)
          if (r is Map) ?placeChoice(r.cast<String, dynamic>()),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// One `PlaceDto` as the City sheet offers it: the label shown, the bare city filtered on (the label itself when
  /// the place names none), and "State, Country" under a label that is the bare city (the website's `hintOf`).
  static CityChoice? placeChoice(Map<String, dynamic> p) {
    final label = (p['label'] as String?)?.trim();
    if (label == null || label.isEmpty) return null;
    final city = (p['city'] as String?)?.trim();
    final named = city != null && city.isNotEmpty && label != city;
    final where = [
      for (final part in [p['state'], p['country']])
        if (part is String && part.trim().isNotEmpty) part.trim(),
    ].join(', ');
    return CityChoice(
      label: label,
      city: city == null || city.isEmpty ? label : city,
      hint: named || where.isEmpty ? null : where,
    );
  }

  @override
  Future<MentorPage> search(MentorFilters filters, {int page = 1}) async {
    // A first page reads the hearts again; a later page keeps the ones its first page read.
    await _flags(fresh: page == 1);
    final res = await _get('/mentorship/mentors', directoryQuery(filters, page: page));
    final rows = (res['data'] as List? ?? const []).cast<Map<String, dynamic>>();
    final meta = res['meta'] as Map<String, dynamic>? ?? const {};
    return MentorPage(
      mentors: rows.map(_mentor).toList(),
      total: (meta['total'] as num?)?.toInt() ?? rows.length,
      hasMore: meta['hasNext'] == true,
    );
  }

  /// The query of one directory page, each filter under the API's name (`MentorQueryDto`). Every company goes as
  /// `companies` (the API matches the company on a mentor's account or any organisation in their career, since 27 Oct
  /// 2026); the City pill's city as `city`; the free programme as `freeOnly`, which wins over a budget
  /// (`maxPlanPaisa`). `availableOnly` is never sent: every listed mentor takes requests.
  ///
  /// A budget is applied by the API after it reads the page, so with one on `meta.total` counts more than match and a
  /// page can come back short while `hasNext` is true; the list carries on by `hasNext`, as the website's does.
  static Map<String, dynamic> directoryQuery(MentorFilters filters, {int page = 1, int limit = pageSize}) {
    final budget = filters.maxPlanPaisa;
    return {
      'page': page,
      'limit': limit,
      'sortBy': filters.sort.name,
      'sortDir': 'desc',
      if (filters.category != null) 'competencies': filters.category,
      if (filters.search.isNotEmpty) 'search': filters.search,
      if (filters.companies.isNotEmpty) 'companies': filters.companies.join(','),
      'city': ?filters.city,
      if (filters.minExperience != null) 'minExperience': filters.minExperience,
      if (filters.topOnly) 'topOnly': true,
      if (filters.audience != null) 'audiences': filters.audience,
      if (filters.freeOnly) 'freeOnly': true else if (budget != null && budget > 0) 'maxPlanPaisa': budget,
      if (filters.certifications.isNotEmpty) 'certifications': filters.certifications.join(','),
      'mode': ?filters.mode,
      if (filters.language != null) 'languages': filters.language,
    };
  }

  /// `GET /mentorship/mentees/me/access` first: a plan without `mentorshipSmartMatch` is locked, and the ranking is
  /// never asked (the website's `useRecommendedMentors`). With it, `GET /mentorship/mentors/recommended` (a bare
  /// list), the first four, hearts painted from the saved ids; a 403 there (a plan that lapsed a minute ago) is locked
  /// too. Any other failure, of either read, is no shelf and no lock: the directory works without it.
  @override
  Future<MatchedMentors> matched() async {
    try {
      final access = await _get('/mentorship/mentees/me/access');
      final capabilities = access['capabilities'];
      final allowed = capabilities is Map ? capabilities['mentorshipSmartMatch'] : null;
      if (allowed == false) return const MatchedMentors(locked: true);
      if (allowed != true) return const MatchedMentors();
    } catch (_) {
      return const MatchedMentors();
    }
    try {
      await _flags(fresh: true);
      final res = await api.dio.get<dynamic>('/mentorship/mentors/recommended');
      final rows = res.data is List ? res.data as List : const [];
      return MatchedMentors(
        mentors: [
          for (final r in rows.take(matchedCount))
            if (r is Map) _mentor(r.cast<String, dynamic>()),
        ],
      );
    } catch (e) {
      return ApiError.from(e).statusCode == 403 ? const MatchedMentors(locked: true) : const MatchedMentors();
    }
  }

  @override
  Future<void> setSaved(Mentor mentor, bool saved) async {
    await _send(saved ? 'POST' : 'DELETE', '/mentorship/mentors/${mentor.id}/save');
    if (_savedRead != null) _savedEdits[mentor.id] = saved;
    saved ? (_savedIds ??= {}).add(mentor.id) : _savedIds?.remove(mentor.id);
  }

  @override
  Future<int> unreadNotifications() async {
    final res = await _get('/notifications/unread-count');
    return (res['unread'] as num?)?.toInt() ?? 0;
  }

  @override
  Uri link(Mentor mentor) => AppConfig.sitePage('/mentorship/mentors/${mentor.id}');

  // --- mapping -------------------------------------------------------------

  Mentor _mentor(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>? ?? const {};
    final company = user['company'] as Map<String, dynamic>?;
    final career = json['career'] as Map<String, dynamic>?;
    final current = career?['currentRole'] as Map<String, dynamic>?;
    final coverImage = json['coverImage'] as String?;
    final uploaded = coverImage != null && coverImage.startsWith('/uploads/');
    final accountCompany = (company?['name'] as String?)?.trim();
    final roleCompany = (current?['organisation'] as String?)?.trim();
    final companyName = accountCompany?.isNotEmpty == true ? accountCompany : roleCompany;
    return Mentor(
      id: json['id'] as String,
      userId: user['id'] as String?,
      name: '${user['firstName'] ?? ''} ${user['lastName'] ?? ''}'.trim(),
      headline: json['headline'] as String?,
      role: current == null ? null : '${current['title']} @ ${current['organisation']}',
      avatar: _picture(user['avatarUrl'] as String?),
      cover: uploaded ? _picture(coverImage) : null,
      coverPreset: coverImage != null && !uploaded ? coverImage : null,
      expertise: _strings(json['competencies']),
      approved: json['status'] == 'APPROVED',
      topMentor: json['isTopMentor'] == true,
      featured: json['featured'] == true,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      sessionsCompleted: (json['sessionsCompleted'] as num?)?.toInt() ?? 0,
      menteesHelped: (json['menteesHelped'] as num?)?.toInt() ?? 0,
      yearsExperience: (json['yearsExperience'] as num?)?.toInt(),
      companyName: companyName?.isNotEmpty == true ? companyName : null,
      companyLogo: _picture(company?['logoUrl'] as String?),
      companyOnAccount: accountCompany?.isNotEmpty == true,
      saved: _isSaved(json['id']),
    );
  }

  /// A mentor's heart: the member's choice on any screen since the ids were read, else the ids as read.
  bool _isSaved(Object? id) {
    final chosen = id is String ? MentorSaves.instance.chosenSince(id, _savedMark) : null;
    return chosen ?? _savedIds?.contains(id) ?? false;
  }

  /// "Your network": the mentors the viewer saved or follows, or who work at
  /// the viewer's own company, ahead of everyone else; each group keeps its
  /// order (best rated first). ICR has no connections graph, so these are the
  /// ties it does have; with none, the list is the best rated, unchanged.
  static List<Mentor> networkFirst(
    List<Mentor> mentors, {
    Set<String> saved = const {},
    Set<String> followed = const {},
    String? company,
  }) {
    final mine = company?.trim().toLowerCase();
    bool tied(Mentor m) =>
        saved.contains(m.id) ||
        (m.userId != null && followed.contains(m.userId)) ||
        (mine != null && mine.isNotEmpty && m.companyName?.trim().toLowerCase() == mine);
    return [...mentors.where(tied), ...mentors.where((m) => !tied(m))];
  }

  /// Tints the topic chips as the design does: red for the topics the member
  /// selected (their own focus areas when any is among these topics, else the
  /// two most-listed), blue for the two most-listed others, as suggestions.
  /// [topics] come most-listed first.
  static List<MentorTopic> toneTopics(List<MentorCategory> topics, Set<String> focusAreas) {
    final own = focusAreas.map((f) => f.trim().toLowerCase()).toSet();
    var selected = {
      for (final (i, t) in topics.indexed)
        if (own.contains(t.label.toLowerCase())) i,
    };
    if (selected.isEmpty) selected = {for (var i = 0; i < topics.length && i < 2; i++) i};
    final suggested = [
      for (var i = 0; i < topics.length; i++)
        if (!selected.contains(i)) i,
    ].take(2).toSet();
    return [
      for (final (i, t) in topics.indexed)
        MentorTopic(
          t.label,
          tone: selected.contains(i)
              ? TopicTone.red
              : suggested.contains(i)
              ? TopicTone.blue
              : TopicTone.neutral,
        ),
    ];
  }

  /// The employers behind the directory, as the website's landing groups
  /// them: the company on the mentor's account, else the organisation on
  /// their current role; most mentors first.
  static List<MentorCompany> groupByEmployer(List<Mentor> mentors) {
    final map = <String, MentorCompany>{};
    for (final m in mentors) {
      final name = m.companyName;
      if (name == null) continue;
      final key = name.toLowerCase();
      final row = map[key];
      map[key] = MentorCompany(
        name: row?.name ?? name,
        logo: row?.logo ?? m.companyLogo,
        mentors: (row?.mentors ?? 0) + 1,
        onAccount: (row?.onAccount ?? false) || m.companyOnAccount,
      );
    }
    final out = map.values.toList()
      ..sort((a, b) => b.mentors != a.mentors ? b.mentors.compareTo(a.mentors) : a.name.compareTo(b.name));
    return out;
  }

  /// The banner's sentence, the design's own with the live count rounded down:
  /// "Join 60+ senior leaders guiding emerging facility managers and corporate
  /// real estate professionals."
  static String bannerBody(int listedMentors) => listedMentors > 0
      ? 'Join ${plusCount(listedMentors)} senior leaders guiding emerging facility managers and corporate real '
            'estate professionals.'
      : 'Join senior leaders guiding emerging facility managers and corporate real estate professionals.';

  MentorCohort _cohort(Map<String, dynamic> json) {
    final organiser = json['organiser'] as Map<String, dynamic>?;
    final count = (json['enrolmentCount'] as num?)?.toInt() ?? 0;
    final initials = '${_initial(organiser?['firstName'])}${_initial(organiser?['lastName'])}'.toUpperCase();
    final slug = json['slug'] as String?;
    return MentorCohort(
      id: json['id'] as String,
      slug: slug,
      name: json['name'] as String? ?? 'Cohort Programme',
      registeredLabel: '$count Registered',
      // The API does not say who registered: the organiser's circle, then one
      // for everyone else ("+31").
      avatars: [
        if (organiser != null && initials.isNotEmpty)
          CohortAvatar(initials: initials, photo: _picture(organiser['avatarUrl'] as String?)),
        if (count > 1) CohortAvatar(initials: '+${count - 1}'),
      ],
      cover: _picture(json['coverUrl'] as String?),
      link: slug == null ? '/mentorship/programmes' : '/mentorship/programmes/$slug',
    );
  }

  static String _initial(Object? name) => name is String && name.trim().isNotEmpty ? name.trim()[0] : '';

  /// One `GroupSessionCardDto` as a Featured Sessions row; null for a row without an id or a time.
  FeaturedSession? _session(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final at = DateTime.tryParse(json['scheduledAt'] as String? ?? '');
    if (id == null || at == null) return null;
    final host = json['host'] as Map<String, dynamic>? ?? const {};
    final name = '${host['firstName'] ?? ''} ${host['lastName'] ?? ''}'.trim();
    final company = (host['companyName'] as String?)?.trim() ?? '';
    final seatsLeft = (json['seatsLeft'] as num?)?.toInt();
    final price = (json['pricePaisa'] as num?)?.toInt();
    return FeaturedSession(
      id: id,
      title: (json['title'] as String?)?.trim() ?? '',
      kicker: sessionKicker(
        pricePaisa: price,
        focusAreas: _strings(json['focusAreas']),
        competencies: _strings(json['competencies']),
        modeWords: modeLabel(json['mode'] as String? ?? ''),
      ),
      when: sessionWhen(at.toLocal(), seatsLeft: seatsLeft),
      host: [name, company].where((p) => p.isNotEmpty).join(' · '),
      hostPhoto: _picture(host['avatarUrl'] as String?),
      action: sessionAction(myStatus: json['myStatus'] as String?, seatsLeft: seatsLeft, pricePaisa: price),
    );
  }

  static List<MentorCategory> _facet(Object? v) {
    final rows = (v as List? ?? const []).cast<Map<String, dynamic>>();
    final out = [
      for (final r in rows)
        if (r['label'] is String && (r['label'] as String).isNotEmpty)
          MentorCategory(label: r['label'] as String, count: (r['count'] as num?)?.toInt() ?? 0),
    ]..sort((a, b) => b.count.compareTo(a.count));
    return out;
  }

  static List<String> _strings(Object? v) => (v as List? ?? const []).map((e) => e.toString()).toList();

  FeedPicture? _picture(String? path) {
    final url = AppConfig.absoluteUrl(path, apiBase: api.dio.options.baseUrl);
    return url == null ? null : FeedPicture.network(url);
  }

  // --- the pieces around the directory ----------------------------------------

  /// `GET /mentorship/public-stats`: the banner's count and the numbers line. An aid: null when it cannot be read.
  Future<MentorshipNumbers?> _stats() async {
    try {
      final res = await _get('/mentorship/public-stats');
      int n(String key) => (res[key] as num?)?.toInt() ?? 0;
      return MentorshipNumbers(
        mentors: n('listedMentors'),
        mentorshipsCompleted: n('mentorshipsCompleted'),
        domains: n('competencies'),
        cities: n('cities'),
      );
    } catch (_) {
      return null;
    }
  }

  /// The open programmes, up to six (the website's `ProgrammesRail`). An aid.
  Future<List<MentorCohort>> _openCohorts() async {
    final rows = await _rows('/mentorship/programmes', {'status': 'OPEN', 'limit': _programmeCount});
    final out = <MentorCohort>[];
    for (final row in rows.take(_programmeCount)) {
      try {
        out.add(_cohort(row));
      } catch (_) {
        // A row without an id is left out.
      }
    }
    return out;
  }

  /// The next group sessions with a seat, soonest first (the website's landing: `limit=8&availableOnly=true&
  /// sortDir=asc`). An aid.
  Future<List<FeaturedSession>> _featuredSessions() async {
    final rows = await _rows('/mentorship/group-sessions', {
      'limit': _sessionReads,
      'availableOnly': true,
      'sortDir': 'asc',
    });
    final out = <FeaturedSession>[];
    for (final row in rows) {
      try {
        final session = _session(row);
        if (session != null) out.add(session);
      } catch (_) {
        // A row the card cannot read (a time or a title that is not text, a host that is not an object) is left out;
        // the other sessions and the rest of the landing stay.
      }
    }
    return out;
  }

  /// What the API knows of the viewer that the landing uses: the saved mentors
  /// (kept for the screen's life), the members they follow, the company they
  /// act for and the focus areas on their mentee profile. Each read is an aid:
  /// one that fails leaves that signal out.
  Future<_Viewer> _viewer() async {
    final results = await Future.wait([_flags(fresh: true), _followedUsers(), _focusAreas(), _companyName()]);
    return _Viewer(
      followedUsers: results[1] as Set<String>,
      focusAreas: results[2] as Set<String>,
      company: results[3] as String?,
    );
  }

  Future<Set<String>> _followedUsers() async {
    try {
      final res = await _get('/members/me/following', {'limit': 100});
      return {
        for (final r in (res['data'] as List? ?? const []).cast<Map<String, dynamic>>())
          if (r['id'] is String) r['id'] as String,
      };
    } catch (_) {
      return const {};
    }
  }

  /// `GET /mentorship/mentees/me`: answers with an empty body until the member
  /// has made a mentee profile.
  Future<Set<String>> _focusAreas() async {
    try {
      final res = await api.dio.get<dynamic>('/mentorship/mentees/me');
      final body = res.data;
      return body is Map ? _strings(body['focusAreas']).toSet() : const {};
    } catch (_) {
      return const {};
    }
  }

  Future<String?> _companyName() async {
    try {
      final companyId = (await _get('/auth/me'))['companyId'] as String?;
      if (companyId == null || companyId.isEmpty) return null;
      return (await _get('/companies/$companyId'))['name'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// The saved mentors' ids, kept once read. [fresh] reads them again: the landing, a first page of the directory and
  /// "Matched to My Goals" do, so a save or unsave made elsewhere (the mentor's profile, Saved Items, the website) shows
  /// on the next list, as the website's `useSavedMentorIds` is read again. A read already on its way is shared.
  Future<void> _flags({bool fresh = false}) {
    if (!fresh && _savedIds != null) return Future.value();
    return _savedRead ??= _readSavedIds().whenComplete(() {
      _savedRead = null;
      _savedEdits.clear();
    });
  }

  Future<void> _readSavedIds() async {
    final mark = MentorSaves.instance.mark;
    try {
      final res = await _get('/mentorship/mentors/saved/ids');
      final ids = _strings(res['ids']).toSet();
      _savedEdits.forEach((id, saved) => saved ? ids.add(id) : ids.remove(id));
      _savedIds = ids;
      _savedMark = mark;
    } catch (_) {
      // The hearts are an aid: a read that fails keeps the ones known (none, the first time).
      _savedIds ??= {};
    }
  }

  // --- transport -------------------------------------------------------------

  /// The rows of a list. A list the screen cannot do without ([required], the
  /// two mentor grids) lets its failure through, so the landing says it could
  /// not load (and "Try again" works) instead of drawing empty shelves; the
  /// others (New to ICR, the programmes, the sessions) are simply left out.
  /// Any row that is not an object is dropped.
  Future<List<Map<String, dynamic>>> _rows(String path, Map<String, dynamic> query, {bool required = false}) async {
    try {
      final res = await _get(path, query);
      final data = res['data'];
      return [
        if (data is List)
          for (final row in data)
            if (row is Map) row.cast<String, dynamic>(),
      ];
    } catch (_) {
      if (required) rethrow;
      return const [];
    }
  }

  Future<Map<String, dynamic>> _get(String path, [Map<String, dynamic>? query]) async {
    try {
      final res = await api.dio.get<Map<String, dynamic>>(path, queryParameters: query);
      return res.data ?? const {};
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body]) async {
    try {
      final res = await api.dio.request<dynamic>(
        path,
        data: body,
        options: Options(method: method),
      );
      return res.data;
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}

/// What the landing knows about the person looking at it.
class _Viewer {
  const _Viewer({this.followedUsers = const {}, this.focusAreas = const {}, this.company});

  /// Account ids of the members they follow.
  final Set<String> followedUsers;

  /// The competency domains on their mentee profile.
  final Set<String> focusAreas;

  /// The company they act for.
  final String? company;
}
