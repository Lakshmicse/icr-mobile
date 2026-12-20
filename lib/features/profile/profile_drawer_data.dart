import '../account/widgets/account_kit.dart' show isProfileCover;
import 'package:flutter/foundation.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/config.dart';
import '../account/account_models.dart';
import '../mentorship_my/mentor_side/mentor_asks.dart' show countMentorAsks;
import '../mentorship_my/mentoring_models.dart' show MentoringSummary;
import '../mentorship_my/mentoring_repository.dart';
import '../workspaces/workspaces.dart' as workspaces show actsAsMentor;

/// What the profile drawer shows. The live loader fills it from several
/// endpoints; the demo one holds the design's sample content.
class ProfileDrawerData {
  const ProfileDrawerData({
    required this.name,
    this.headline,
    this.location,
    this.connections,
    this.photoUrl,
    this.photoAsset,
    this.coverUrl,
    this.coverAsset,
    this.cover,
    this.verified = false,
    this.profileViews,
    this.postImpressions,
    this.chapterCode,
    this.chapterCities = const [],
    this.councilNames = const [],
    this.cpdHours,
    this.profilePath = '/profile',
    this.liveRfqs,
    this.openJobs,
    this.savedItems,
    this.mentorAsks,
    this.showMentoringSessions = true,
  });

  final String name;
  final String? headline;
  final String? location;

  /// The member's connections, as My Network counts them (its summary, `GET /network/summary`, NETWORK.md D16): the
  /// menu lays the session's figure over this one, which only the demo and a seed set. "500+" from 500 on.
  final int? connections;
  final String? photoUrl;
  final String? photoAsset;
  final String? coverUrl;
  final String? coverAsset;

  /// The banner as the person set it on their profile (`User.coverImage`): a ready-made cover's id or their own
  /// `/uploads/...` picture, drawn through the profile's own `CoverBand` so the menu shows what the profile shows.
  final String? cover;
  final bool verified;
  final int? profileViews;
  final int? postImpressions;

  /// The member's first chapter, as a short code ("BLR").
  final String? chapterCode;

  /// The cities of the chapters the member belongs to, in the order they joined.
  final List<String> chapterCities;
  final List<String> councilNames;

  /// CPD hours earned to date (the ledger's `totalHours`), for the Volunteer row's "+12 CPD" pill.
  final double? cpdHours;

  /// The member's page on the website.
  final String profilePath;

  /// Requirements open for quotes on the board (`GET /rfq`): the Marketplace row's "LIVE RFQS" while there are any.
  final int? liveRfqs;

  /// Live jobs on the board (`GET /jobs`): the Jobs row's count.
  final int? openJobs;

  /// Everything the member has bookmarked — jobs, mentors, suppliers, councils and discussions: the Saved Items count.
  final int? savedItems;

  /// What waits on a member who mentors (`countMentorAsks`): the Requests badge of My Mentor Engagements, drawn beside
  /// that page of the Mentorship row (R2, owner 7 Dec 2026). Null until read, and for a member who mentors nobody.
  final int? mentorAsks;

  /// Whether the Mentorship row lists My Mentoring Sessions: false only once it is known that the member mentors and
  /// is mentored by nobody, asked nobody and bought nothing ([menteeSideShown]).
  final bool showMentoringSessions;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return '${parts.first[0]}${parts.length > 1 ? parts.last[0] : ''}'.toUpperCase();
  }

  String? get connectionsLabel {
    final n = connections;
    if (n == null) return null;
    final count = n >= 500 ? '500+' : '$n';
    return n == 1 ? '1 Connection' : '$count Connections';
  }

  /// Whether a place is saved. The header's pin leads a place only, never the connections on their own.
  bool get hasPlace => location?.trim().isNotEmpty ?? false;

  /// "Bengaluru, Karnataka · 500+ Connections"
  String? get locationLine {
    final parts = [if (hasPlace) location!.trim(), ?connectionsLabel];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// The Regional Chapters row's second line, as the design writes it ("Bengaluru, Mumbai, Delhi & more"): the
  /// cities of up to three chapters, then "& more" when there are others. Null when the member has no chapter.
  String? get chaptersLine {
    final cities = <String>[];
    for (final c in chapterCities) {
      final city = c.trim();
      if (city.isNotEmpty && !cities.contains(city)) cities.add(city);
    }
    if (cities.isEmpty) return null;
    return cities.length > 3 ? '${cities.take(3).join(', ')} & more' : cities.join(', ');
  }

  /// The Working Councils row's second line: the first council by its short name ("Sustainability, ESG &
  /// Net-Zero", the word Council dropped), and how many others there are ("+2"). Null with no council.
  String? get councilsLine {
    final names = [
      for (final n in councilNames)
        if (n.trim().isNotEmpty) n.trim().replaceFirst(RegExp(r'\s+Council$'), ''),
    ];
    if (names.isEmpty) return null;
    return names.length == 1 ? names.first : '${names.first} +${names.length - 1}';
  }

  /// The pill on the Volunteer row ("+12 CPD", "+8.5 CPD"); null while there is nothing to show.
  String? get cpdLabel {
    final hours = cpdHours;
    if (hours == null || hours <= 0) return null;
    final n = hours == hours.roundToDouble() ? hours.toInt().toString() : hours.toStringAsFixed(1);
    return '+$n CPD';
  }

  ProfileDrawerData copyWith({
    String? headline,
    String? location,
    int? connections,
    String? photoUrl,
    String? coverUrl,
    String? cover,
    bool clearCover = false,
    bool? verified,
    int? profileViews,
    int? postImpressions,
    String? chapterCode,
    List<String>? chapterCities,
    List<String>? councilNames,
    double? cpdHours,
    String? profilePath,
    int? liveRfqs,
    int? openJobs,
    int? savedItems,
    int? mentorAsks,
    bool clearMentorAsks = false,
    bool? showMentoringSessions,
  }) => ProfileDrawerData(
    name: name,
    headline: headline ?? this.headline,
    location: location ?? this.location,
    connections: connections ?? this.connections,
    photoUrl: photoUrl ?? this.photoUrl,
    photoAsset: photoAsset,
    coverUrl: clearCover ? null : (coverUrl ?? this.coverUrl),
    coverAsset: coverAsset,
    cover: clearCover ? null : (cover ?? this.cover),
    verified: verified ?? this.verified,
    profileViews: profileViews ?? this.profileViews,
    postImpressions: postImpressions ?? this.postImpressions,
    chapterCode: chapterCode ?? this.chapterCode,
    chapterCities: chapterCities ?? this.chapterCities,
    councilNames: councilNames ?? this.councilNames,
    cpdHours: cpdHours ?? this.cpdHours,
    profilePath: profilePath ?? this.profilePath,
    liveRfqs: liveRfqs ?? this.liveRfqs,
    openJobs: openJobs ?? this.openJobs,
    savedItems: savedItems ?? this.savedItems,
    mentorAsks: clearMentorAsks ? null : (mentorAsks ?? this.mentorAsks),
    showMentoringSessions: showMentoringSessions ?? this.showMentoringSessions,
  );

  /// The design's sample member.
  static const demo = ProfileDrawerData(
    name: 'Nikhil Majjagi',
    headline: 'Lead Operations Manager at TechCorp',
    location: 'Bengaluru, Karnataka',
    connections: 500,
    photoAsset: 'assets/images/demo/avatar_me.jpg',
    coverAsset: 'assets/images/demo/cover_town.jpg',
    verified: true,
    profileViews: 42,
    postImpressions: 1204,
    chapterCode: 'BLR',
    chapterCities: ['Bengaluru', 'Mumbai', 'Delhi', 'Hyderabad'],
    councilNames: ['Sustainability, ESG & Smart PropTech Council'],
    cpdHours: 12,
    profilePath: '/members/nikhil-majjagi',
    liveRfqs: 8,
    openJobs: 124,
    savedItems: 14,
  );
}

/// Short codes for the chapter badge, airport-style, as the design shows "BLR".
const _cityCodes = {
  'bengaluru': 'BLR',
  'bangalore': 'BLR',
  'mumbai': 'BOM',
  'delhi': 'DEL',
  'new delhi': 'DEL',
  'gurugram': 'GGN',
  'gurgaon': 'GGN',
  'noida': 'NOI',
  'hyderabad': 'HYD',
  'chennai': 'MAA',
  'pune': 'PNQ',
  'kolkata': 'CCU',
  'ahmedabad': 'AMD',
  'kochi': 'COK',
  'jaipur': 'JAI',
  'chandigarh': 'IXC',
};

String chapterCodeFor(String city) {
  final key = city.trim().toLowerCase();
  final code = _cityCodes[key];
  if (code != null) return code;
  final letters = key.replaceAll(RegExp(r'[^a-z]'), '');
  return letters.length >= 3 ? letters.substring(0, 3).toUpperCase() : letters.toUpperCase();
}

/// Whether the Mentorship row lists My Mentoring Sessions (contract §6.1, decision 2): always for a member who does
/// not act as a mentor (a mentee, a buyer, or someone with neither); for one who does, only while they are a mentee too
/// (a live mentor or a request sent, in [summary]) or bought something from a mentor ([bought], owner 7 Nov 2026). A
/// [summary] not read yet (null) is not known, and the page stays.
bool menteeSideShown({required bool actsAsMentor, MentoringSummary? summary, bool bought = false}) {
  if (!actsAsMentor || summary == null) return true;
  return summary.activeAsMentee > 0 || summary.pendingOutgoing > 0 || bought;
}

/// Loads the drawer for the signed-in member. Each endpoint fails on its own:
/// a line the API cannot fill stays empty rather than hiding the drawer.
class ProfileDrawerController extends ChangeNotifier {
  /// [session] is the signed-in session: whenever it is read anew (a new photo, name or headline saved on the profile
  /// page, `AuthController.refreshUser`, or a change `AuthController.freshen` found as the menu opened) the menu reads
  /// what it shows again, so it never keeps the old photo or the old mentor's count.
  ///
  /// [actsAsMentor] asks whether the member mentors someone or is listed (the session's `actsAsMentor`), at every read:
  /// while it says so the menu also reads what waits on them (My Mentor Engagements' count) and whether they are a
  /// mentee too (My Mentoring Sessions). Unset, the member mentors nobody.
  ProfileDrawerController.live({
    required this.api,
    required this.userId,
    required ProfileDrawerData seed,
    Listenable? session,
    bool Function()? actsAsMentor,
  }) : _actsAsMentor = actsAsMentor,
       _data = seed,
       _demo = false,
       _session = session {
    session?.addListener(_sessionChanged);
  }

  /// The menu of the member [auth] holds, as the app makes it (`_Home`): it reads again whenever the session is read
  /// anew, and asks the session at every read whether the member mentors, so a profile listed or withdrawn while the
  /// app is open shows on the next open, not after a restart.
  factory ProfileDrawerController.forSession({required ApiClient api, required AuthController auth}) {
    final user = auth.user;
    return ProfileDrawerController.live(
      api: api,
      session: auth,
      userId: user?.id ?? '',
      actsAsMentor: () {
        final now = auth.user;
        return now != null && workspaces.actsAsMentor(now);
      },
      seed: ProfileDrawerData(
        name: user?.fullName ?? 'You',
        photoUrl: AppConfig.absoluteUrl(user?.avatarUrl),
        verified: user?.emailVerified ?? false,
      ),
    );
  }

  ProfileDrawerController.demo()
    : api = null,
      userId = null,
      _actsAsMentor = null,
      _data = ProfileDrawerData.demo,
      _demo = true,
      _loaded = true;

  final ApiClient? api;
  final String? userId;

  final bool Function()? _actsAsMentor;

  /// The member mentors someone, or is a listed or paused mentor, as the session says now.
  bool get actsAsMentor => _actsAsMentor?.call() ?? false;
  final bool _demo;
  Listenable? _session;
  ProfileDrawerData _data;
  bool _loaded = false;
  bool _loading = false;
  bool _disposed = false;

  /// The session was read anew while the menu was being read, so that read may have asked as the member was before (a
  /// mentor listed while it ran would get no count): the menu reads again once it ends.
  bool _readAgain = false;

  void _sessionChanged() {
    if (_loading) {
      _readAgain = true;
      return;
    }
    // Not read yet: opening the menu reads it.
    if (_loaded) refresh();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session?.removeListener(_sessionChanged);
    _session = null;
    super.dispose();
  }

  ProfileDrawerData get data => _data;
  bool get loaded => _loaded;

  /// "My companies" as the menu last read it. The menu's body is built afresh each time it opens, so this is
  /// what it shows at once, while it reads the list again.
  MyCompanies? cachedCompanies;

  Future<void> ensureLoaded() {
    if (_loaded || _loading) return Future.value();
    return refresh();
  }

  /// Reads My Mentor Engagements' count again, each time the menu opens after its first read, so the drawer and the
  /// Requests badge agree after the member answered something there. Nothing for a member who mentors nobody.
  Future<void> freshenMentorAsks() {
    if (_demo || api == null || !_loaded || _loading) return Future.value();
    if (!actsAsMentor) {
      _leaveMentorSide();
      return Future.value();
    }
    return _mentorAsks();
  }

  /// A member who no longer mentors (a profile withdrawn with no mentee left): no count, and My Mentoring Sessions
  /// listed again, as for anyone with neither side (contract §6.1, decision 2).
  void _leaveMentorSide() {
    if (_data.mentorAsks == null && _data.showMentoringSessions) return;
    _data = _data.copyWith(clearMentorAsks: true, showMentoringSessions: true);
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_demo || api == null) return;
    _loading = true;
    // A read that starts now asks as the session is now.
    _readAgain = false;
    final mentors = actsAsMentor;
    if (!mentors) _leaveMentorSide();
    try {
      await Future.wait([
        _profile(),
        _member(),
        _performance(),
        _impressions(),
        _cpd(),
        _liveRfqs(),
        _openJobs(),
        _saved(),
        if (mentors) ...[_mentorAsks(), _menteeSide()],
      ]);
      _loaded = true;
    } finally {
      _loading = false;
      notifyListeners();
    }
    if (_readAgain && !_disposed) await refresh();
  }

  Future<Map<String, dynamic>?> _get(String path, [Map<String, dynamic>? query]) async {
    final data = await _read(path, query);
    return data is Map<String, dynamic> ? data : null;
  }

  Future<Object?> _read(String path, [Map<String, dynamic>? query]) async {
    try {
      final res = await api!.dio.get<Object?>(path, queryParameters: query);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  /// A list's `meta.total`, or the rows of an answer that is a bare list; null when it could not be read.
  Future<int?> _total(String path, [Map<String, dynamic>? query]) async {
    final data = await _read(path, query);
    if (data is List) return data.length;
    if (data is! Map) return null;
    final meta = data['meta'];
    final total = meta is Map ? meta['total'] : null;
    if (total is num) return total.toInt();
    final rows = data['data'];
    return rows is List ? rows.length : null;
  }

  /// `GET /users/me/profile`: the headline on file, the cover, the company.
  Future<void> _profile() async {
    final json = await _get('/users/me/profile');
    if (json == null) return;
    final user = json['user'] as Map<String, dynamic>? ?? const {};
    final company = json['company'] as Map<String, dynamic>?;
    final resume = json['resume'] as Map<String, dynamic>?;
    final designation = (user['designation'] as String?)?.trim();
    final companyName = (company?['name'] as String?)?.trim();
    final headline = designation != null && designation.isNotEmpty
        ? (companyName != null && companyName.isNotEmpty && !designation.contains(companyName)
              ? '$designation at $companyName'
              : designation)
        : null;
    final base = api!.dio.options.baseUrl;
    _data = _data.copyWith(
      headline: headline,
      photoUrl: AppConfig.absoluteUrl(user['avatarUrl'] as String?, apiBase: base),
      // A ready-made cover is a name ("skyline"), not an address: kept as it is, and drawn by `CoverBand`.
      cover: isProfileCover(user['coverImage'] as String?) ? user['coverImage'] as String : null,
      clearCover: !isProfileCover(user['coverImage'] as String?),
      location: _data.location ?? (resume?['location'] as String?) ?? (company?['city'] as String?),
      profilePath: user['profileSlug'] is String ? '/members/${user['profileSlug']}' : null,
    );
    notifyListeners();
  }

  /// `GET /members/:id`: the current role's city, chapters and councils. The connections are not counted here (they
  /// were followers plus following until My Network came): the menu shows My Network's own count.
  Future<void> _member() async {
    final json = await _get('/members/$userId');
    if (json == null) return;
    final chapters = (json['chapters'] as List? ?? const []).cast<Map<String, dynamic>>();
    final councils = (json['councils'] as List? ?? const []).cast<Map<String, dynamic>>();
    final city = json['city'] as String?;
    final headline = (json['headline'] as String?)?.replaceFirst(' · ', ' at ');
    _data = _data.copyWith(
      headline: _data.headline ?? headline,
      location: city ?? _data.location,
      chapterCode: chapters.isEmpty ? null : chapterCodeFor(chapters.first['city'] as String? ?? ''),
      chapterCities: chapters.map((c) => c['city'] as String? ?? '').where((n) => n.isNotEmpty).toList(),
      councilNames: councils.map((c) => c['name'] as String? ?? '').where((n) => n.isNotEmpty).toList(),
      profilePath: json['profileSlug'] is String ? '/members/${json['profileSlug']}' : null,
    );
    notifyListeners();
  }

  /// `GET /users/me/profile-performance`: how many recruiters opened the profile.
  Future<void> _performance() async {
    final json = await _get('/users/me/profile-performance');
    final views = (json?['profileViewsTotal'] as num?)?.toInt();
    if (views == null) return;
    _data = _data.copyWith(profileViews: views);
    notifyListeners();
  }

  /// Post impressions: how often the member's discussions were opened.
  Future<void> _impressions() async {
    final json = await _get('/forum/threads', {'authorId': userId, 'limit': 100});
    final rows = (json?['data'] as List?)?.cast<Map<String, dynamic>>();
    if (rows == null) return;
    _data = _data.copyWith(postImpressions: rows.fold<int>(0, (n, t) => n + ((t['viewCount'] as num?)?.toInt() ?? 0)));
    notifyListeners();
  }

  /// `GET /mentorship/cpd/summary`: the CPD hours the member has earned to date (`totalHours`; the Events board
  /// reads the same ledger for its year, `hoursThisYear`).
  Future<void> _cpd() async {
    final json = await _get('/mentorship/cpd/summary');
    final hours = (json?['totalHours'] as num?)?.toDouble();
    if (hours == null) return;
    _data = _data.copyWith(cpdHours: hours);
    notifyListeners();
  }

  /// `GET /rfq`: how many requirements the board holds open (its total; the board lists only live ones).
  Future<void> _liveRfqs() async {
    final n = await _total('/rfq', {'limit': 1});
    if (n == null) return;
    _data = _data.copyWith(liveRfqs: n);
    notifyListeners();
  }

  /// `GET /jobs`: how many live jobs the board holds. Asked for a page past the end, so the answer carries the total
  /// and no rows: the board counts an impression for every promoted job it serves, and a count is not one.
  Future<void> _openJobs() async {
    final n = await _total('/jobs', {'limit': 1, 'page': 100000});
    if (n == null) return;
    _data = _data.copyWith(openJobs: n);
    notifyListeners();
  }

  /// What waits on the member as a mentor: the same four reads and the same count as My Mentor Engagements' Requests
  /// badge (`countMentorAsks`, which never throws: a read that fails counts as nothing, as on the screen).
  Future<void> _mentorAsks() async {
    final n = await countMentorAsks(api!, viewerId: userId);
    // The session may have changed sides while this was read.
    if (!actsAsMentor) return;
    _data = _data.copyWith(mentorAsks: n);
    notifyListeners();
  }

  /// Whether a member who mentors is a mentee too (contract §6.1): `GET /mentorship/summary` (a live mentor, or a
  /// request sent), else anything bought (a purchase, a plan term, a cohort place, a seat). Only an answer from every
  /// read hides My Mentoring Sessions; a read that fails leaves it listed.
  Future<void> _menteeSide() async {
    final repo = MentoringRepository(api: api!);
    final MentoringSummary summary;
    try {
      summary = await repo.summary();
    } catch (_) {
      return;
    }
    if (menteeSideShown(actsAsMentor: actsAsMentor, summary: summary)) {
      // A mentee too (or no longer a mentor): the page is listed, whatever an earlier read said.
      if (!_data.showMentoringSessions) {
        _data = _data.copyWith(showMentoringSessions: true);
        notifyListeners();
      }
      return;
    }
    final bought = await Future.wait<bool?>([
      _quietly(() async {
        final page = await repo.purchasesPage(seller: false, limit: 1);
        return page.total > 0 || page.items.isNotEmpty;
      }),
      _quietly(() async => (await repo.planTerms()).isNotEmpty),
      _quietly(() async => (await repo.myProgrammes()).isNotEmpty),
      _quietly(() async => (await repo.groupSeats()).isNotEmpty),
    ]);
    if (bought.contains(null)) return;
    _data = _data.copyWith(
      showMentoringSessions: menteeSideShown(
        actsAsMentor: actsAsMentor,
        summary: summary,
        bought: bought.contains(true),
      ),
    );
    notifyListeners();
  }

  static Future<bool?> _quietly(Future<bool> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  /// What the member has bookmarked, every kind added up (the Saved Items screen's chips). A kind the account may not
  /// hold (a 403) counts nothing; nothing read at all leaves the count out.
  Future<void> _saved() async {
    final counts = await Future.wait([
      _total('/jobs/saved', {'limit': 1}),
      _total('/mentorship/mentors/saved', {'limit': 1}),
      _total('/vendors/saved', {'limit': 1}),
      _total('/councils/saves/mine'),
      _total('/forum/saves/mine', {'limit': 1}),
    ]);
    final read = counts.whereType<int>();
    if (read.isEmpty) return;
    _data = _data.copyWith(savedItems: read.fold<int>(0, (a, b) => a + b));
    notifyListeners();
  }
}
