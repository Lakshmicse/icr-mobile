import 'package:dio/dio.dart' show Options;
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/config.dart';

/// What a mentor sells, grouped as the website's offerings rail names them (`MentorOfferings`' `KindPill`).
enum OfferingKind {
  /// A single 1:1 session (`ONE_ON_ONE`).
  oneOnOne('1:1 Session'),

  /// 1:1 mentoring in several sessions (a `CURRICULUM` plan).
  program('1:1 Session'),

  /// One of the mentor's upcoming group sessions.
  group('Group Session'),

  /// A file to download (`RESOURCE`).
  resource('Resources');

  const OfferingKind(this.label);

  /// The kind chip's words, in Title Case.
  final String label;
}

/// One offering, enough for a row: its kind, its title and its price (0 is free).
class MemberOffering {
  const MemberOffering({required this.kind, required this.title, required this.pricePaisa});

  final OfferingKind kind;
  final String title;
  final int pricePaisa;
}

/// A mentor's offerings in the website's order: single sessions, programmes, group sessions, then the other services.
class MemberOfferings {
  const MemberOfferings(this.rows);

  static const none = MemberOfferings([]);

  final List<MemberOffering> rows;

  /// How many there are ("3 Available").
  int get count => rows.length;
}

/// Someone the reader might follow (`FollowSuggestionDto`, `GET /members/me/suggestions`).
class MemberSuggestion {
  const MemberSuggestion({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.avatarUrl,
    this.company,
    this.reason,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String? avatarUrl;
  final String? company;

  /// Why they are suggested, in the API's words.
  final String? reason;

  String get fullName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? 'ICR member' : n;
  }

  String get initials {
    final f = firstName.trim().isNotEmpty ? firstName.trim()[0] : '';
    final l = lastName.trim().isNotEmpty ? lastName.trim()[0] : '';
    final both = '$f$l'.toUpperCase();
    return both.isEmpty ? '?' : both;
  }

  static MemberSuggestion? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    return MemberSuggestion(
      id: json['id'] as String,
      firstName: text(json['firstName']) ?? '',
      lastName: text(json['lastName']) ?? '',
      avatarUrl: text(json['avatarUrl']),
      company: text(json['company']),
      reason: text(json['reason']),
    );
  }
}

/// The member page's two side cards: a mentor's offerings, and more profiles to follow.
abstract class MemberExtrasRepository {
  /// What the mentor [mentorProfileId] (account [userId]) has on sale now; none when the storefront is not live.
  Future<MemberOfferings> offerings(String mentorProfileId, String userId);

  /// People the reader might follow, [limit] at most.
  Future<List<MemberSuggestion>> suggestions({int limit = 5});

  /// Follow someone from the suggestions.
  Future<void> follow(String userId);
}

/// The side cards' source for a screen: the sample in demo mode, the API through the app's client, or null where no
/// client is provided (a test), which leaves both cards out.
MemberExtrasRepository? memberExtrasRepositoryOf(BuildContext context) {
  if (AppConfig.demo) return DemoMemberExtrasRepository();
  try {
    return ApiMemberExtrasRepository(api: Provider.of<ApiClient>(context, listen: false));
  } on ProviderNotFoundException {
    return null;
  }
}

/// The side cards from the API, as the website reads them: `GET /mentor-services/mentors/:mentorProfileId` (the live
/// storefront, without the retired written consultations and the hidden group-session seats),
/// `GET /mentor-plans/by-mentor/:id` (its `CURRICULUM` plans), `GET /mentorship/group-sessions?hostId&limit=12&sortDir=asc`
/// (the upcoming ones), `GET /members/me/suggestions?limit` and `POST /members/:id/follow`.
class ApiMemberExtrasRepository implements MemberExtrasRepository {
  ApiMemberExtrasRepository({required this.api});

  final ApiClient api;

  /// Service types the profile never lists (`RETIRED_MENTOR_SERVICE_TYPES`, `HIDDEN_MENTOR_SERVICE_TYPES`).
  static const leftOut = {'QUERY', 'GROUP_SESSION'};

  Future<Object?> _get(String path, [Map<String, dynamic>? query]) async {
    try {
      return (await api.dio.get<dynamic>(path, queryParameters: query)).data;
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// A part that fails is left out, as the website draws what answered.
  Future<Object?> _quiet(String path, [Map<String, dynamic>? query]) async {
    try {
      return await _get(path, query);
    } on ApiError {
      return null;
    }
  }

  static int _price(Object? v) => v is num ? v.toInt() : 0;

  static String? _title(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  @override
  Future<MemberOfferings> offerings(String mentorProfileId, String userId) async {
    final id = Uri.encodeComponent(mentorProfileId);
    final answers = await Future.wait([
      _quiet('/mentor-services/mentors/$id'),
      _quiet('/mentor-plans/by-mentor/$id'),
      _quiet('/mentorship/group-sessions', {'hostId': userId, 'limit': 12, 'sortDir': 'asc'}),
    ]);
    final store = answers[0] is Map ? answers[0] as Map : const {};
    final services = [
      if (store['live'] == true)
        for (final s in (store['services'] as List? ?? const []))
          if (s is Map &&
              s['type'] is String &&
              !leftOut.contains(s['type']) &&
              s['hidden'] != true &&
              _title(s['title']) != null)
            s,
    ];
    final plans = [
      for (final p in (answers[1] is List ? answers[1] as List : const []))
        if (p is Map && p['kind'] == 'CURRICULUM' && _title(p['title']) != null) p,
    ];
    final sessionsJson = answers[2];
    final sessions = [
      for (final g in (sessionsJson is Map ? (sessionsJson['data'] as List? ?? const []) : const []))
        if (g is Map && _title(g['title']) != null) g,
    ];
    MemberOffering service(Map s) => MemberOffering(
      kind: s['type'] == 'RESOURCE' ? OfferingKind.resource : OfferingKind.oneOnOne,
      title: _title(s['title'])!,
      pricePaisa: _price(s['pricePaisa']),
    );
    return MemberOfferings([
      for (final s in services)
        if (s['type'] == 'ONE_ON_ONE') service(s),
      for (final p in plans)
        MemberOffering(kind: OfferingKind.program, title: _title(p['title'])!, pricePaisa: _price(p['pricePaisa'])),
      for (final g in sessions)
        MemberOffering(kind: OfferingKind.group, title: _title(g['title'])!, pricePaisa: _price(g['pricePaisa'])),
      for (final s in services)
        if (s['type'] == 'RESOURCE') service(s),
    ]);
  }

  @override
  Future<List<MemberSuggestion>> suggestions({int limit = 5}) async {
    final rows = await _get('/members/me/suggestions', {'limit': limit});
    return [for (final r in (rows is List ? rows : const [])) ?MemberSuggestion.fromJson(r)];
  }

  @override
  Future<void> follow(String userId) async {
    try {
      await api.dio.request<dynamic>(
        '/members/${Uri.encodeComponent(userId)}/follow',
        options: Options(method: 'POST'),
      );
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}

/// The side cards' sample: three offerings (a free 1:1 session, a paid programme, a group session) and six people.
class DemoMemberExtrasRepository implements MemberExtrasRepository {
  DemoMemberExtrasRepository({List<MemberOffering>? offerings, List<MemberSuggestion>? suggestions})
    : _offerings = offerings ?? demoOfferings,
      _suggestions = suggestions ?? demoSuggestions;

  final List<MemberOffering> _offerings;
  final List<MemberSuggestion> _suggestions;

  bool failOfferings = false;
  bool failSuggestions = false;
  bool failFollow = false;

  /// Every call, as `<what>:<id>`.
  final List<String> calls = [];

  static const demoOfferings = [
    MemberOffering(kind: OfferingKind.oneOnOne, title: 'Career conversation', pricePaisa: 0),
    MemberOffering(kind: OfferingKind.program, title: 'Becoming a facility manager', pricePaisa: 150000),
    MemberOffering(kind: OfferingKind.group, title: 'Energy audits clinic', pricePaisa: 0),
  ];

  static const demoSuggestions = [
    MemberSuggestion(id: 'u-s1', firstName: 'Sana', lastName: 'Kapoor', company: 'CBRE', reason: 'Popular on ICR'),
    MemberSuggestion(id: 'u-s2', firstName: 'Dev', lastName: 'Menon', reason: 'Works in facility management'),
    MemberSuggestion(id: 'u-s3', firstName: 'Ira', lastName: 'Das', company: 'Sodexo', reason: 'Popular on ICR'),
    MemberSuggestion(id: 'u-s4', firstName: 'Kabir', lastName: 'Joshi', company: 'ISS', reason: 'New on ICR'),
    MemberSuggestion(id: 'u-s5', firstName: 'Lata', lastName: 'Pillai', reason: 'Popular on ICR'),
    MemberSuggestion(id: 'u-s6', firstName: 'Omar', lastName: 'Sheikh', company: 'JLL', reason: 'New on ICR'),
  ];

  @override
  Future<MemberOfferings> offerings(String mentorProfileId, String userId) async {
    calls.add('offerings:$mentorProfileId');
    await Future<void>.delayed(Duration.zero);
    if (failOfferings) throw ApiError('That did not work. Try again.', statusCode: 500);
    return MemberOfferings(_offerings);
  }

  @override
  Future<List<MemberSuggestion>> suggestions({int limit = 5}) async {
    calls.add('suggestions:$limit');
    await Future<void>.delayed(Duration.zero);
    if (failSuggestions) throw ApiError('That did not work. Try again.', statusCode: 500);
    return _suggestions.take(limit).toList();
  }

  @override
  Future<void> follow(String userId) async {
    calls.add('follow:$userId');
    await Future<void>.delayed(Duration.zero);
    if (failFollow) throw ApiError('That did not work. Try again.', statusCode: 500);
  }
}
