import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship/api_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/demo_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/find_mentors_screen.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';
import 'package:provider/provider.dart';

/// Shared by the `mentor_directory_*` tests: a recording repository over the demo cast, an API that answers from a
/// route table, and a way to pump Find Mentors.

class _Tokens extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => null;
}

/// Answers each route (`'GET /path'`) from a table and records the calls; a handler may answer `(status, body)`, or a
/// Future of either (to hold an answer back).
class DirectoryApi implements HttpClientAdapter {
  DirectoryApi(this.routes);

  final Map<String, Object Function(RequestOptions options)> routes;
  final List<RequestOptions> calls = [];

  /// The query of the last call to [route] (`'GET /mentorship/mentors'`), or null when it was never asked.
  Map<String, dynamic>? queryOf(String route) =>
      calls.lastWhereOrNull((c) => '${c.method} ${c.path}' == route)?.queryParameters;

  /// Every query sent to [route], in order.
  List<Map<String, dynamic>> queriesOf(String route) => [
    for (final c in calls)
      if ('${c.method} ${c.path}' == route) c.queryParameters,
  ];

  bool asked(String route) => calls.any((c) => '${c.method} ${c.path}' == route);

  /// Whether any call's path starts with [prefix].
  bool askedUnder(String prefix) => calls.any((c) => c.path.startsWith(prefix));

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    final handler = routes['${options.method} ${options.path}'];
    if (handler == null) return ResponseBody.fromString('{"message":"Not found"}', 404, headers: _json);
    var result = handler(options);
    if (result is Future) result = await result;
    if (result is (int, String)) return ResponseBody.fromString(result.$2, result.$1, headers: _json);
    return ResponseBody.fromString(jsonEncode(result), 200, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

extension<T> on List<T> {
  T? lastWhereOrNull(bool Function(T) test) {
    for (var i = length - 1; i >= 0; i--) {
      if (test(this[i])) return this[i];
    }
    return null;
  }
}

ApiMentorshipRepository directoryRepo(DirectoryApi api) {
  final client = ApiClient(tokens: _Tokens(), baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return ApiMentorshipRepository(api: client);
}

/// One `MentorCardDto` as the directory sends it.
Map<String, dynamic> mentorRow(
  String id,
  String first,
  String last, {
  bool featured = false,
  bool topMentor = false,
  double rating = 4.8,
  int ratingCount = 12,
  int sessionsCompleted = 18,
  int menteesHelped = 6,
}) => {
  'id': id,
  'user': {'id': 'u-$id', 'firstName': first, 'lastName': last},
  'headline': 'Facilities lead',
  'competencies': ['Facility Management'],
  'status': 'APPROVED',
  'isTopMentor': topMentor,
  'featured': featured,
  'rating': rating,
  'ratingCount': ratingCount,
  'sessionsCompleted': sessionsCompleted,
  'menteesHelped': menteesHelped,
  'yearsExperience': 14,
};

/// Every facet the Filters sheet reads, most first.
const fullFacets = MentorFacets(
  competencies: [
    MentorCategory(label: 'Facility Management', count: 9),
    MentorCategory(label: 'Energy Management', count: 6),
  ],
  cities: [MentorCategory(label: 'Pune', count: 4)],
  companies: [
    MentorCategory(label: 'CBRE', count: 9),
    MentorCategory(label: 'JLL', count: 7),
    MentorCategory(label: 'Arup', count: 5),
    MentorCategory(label: 'Infosys', count: 4),
    MentorCategory(label: 'Cushman & Wakefield', count: 2),
  ],
  certifications: [
    MentorCategory(label: 'LEED AP', count: 6),
    MentorCategory(label: 'PMP', count: 4),
    MentorCategory(label: 'BIM', count: 2),
    MentorCategory(label: 'IFMA FMP', count: 1),
  ],
  languages: [
    MentorCategory(label: 'English', count: 9),
    MentorCategory(label: 'Hindi', count: 5),
  ],
  audiences: [
    MentorCategory(label: 'EARLY_CAREER', count: 4),
    MentorCategory(label: 'PEOPLE_LEADER', count: 2),
  ],
);

/// The demo cast, recording each search and save. [facetsAnswer] stands in for the facets (all of them by default),
/// [matchedAnswer] for "Matched to My Goals", [pageAnswer] for the directory's pages (the demo cast's otherwise), and
/// [saveError] makes every save fail with it.
class RecordingDirectory extends DemoMentorshipRepository {
  RecordingDirectory({this.facetsAnswer = fullFacets, this.matchedAnswer, this.pageAnswer, this.saveError});

  final MentorFacets facetsAnswer;
  final MatchedMentors? matchedAnswer;
  final MentorPage Function(MentorFilters filters, int page)? pageAnswer;
  final Object? saveError;

  final searches = <MentorFilters>[];
  final saves = <(String, bool)>[];

  /// The page number of each search, in order.
  final pages = <int>[];

  MentorFilters get last => searches.last;

  @override
  Future<MentorPage> search(MentorFilters filters, {int page = 1}) async {
    searches.add(filters);
    pages.add(page);
    final answer = pageAnswer;
    return answer == null ? super.search(filters, page: page) : answer(filters, page);
  }

  @override
  Future<MentorFacets> facets() async => facetsAnswer;

  @override
  Future<MatchedMentors> matched() async => matchedAnswer ?? super.matched();

  @override
  Future<void> setSaved(Mentor mentor, bool saved) async {
    saves.add((mentor.id, saved));
    if (saveError != null) throw saveError!;
    return super.setSaved(mentor, saved);
  }
}

/// The screens' outward calls, recorded.
class SiteCalls {
  final mentors = <String>[];
  final sites = <String>[];

  void openMentor(BuildContext context, String id) => mentors.add(id);

  Future<void> openSite(BuildContext context, String path) async => sites.add(path);
}

/// Sets the test window to [size] logical pixels (at 2x).
void windowOf(WidgetTester tester, Size size) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// Find Mentors as a pushed screen has it, the tab's controller above it, on [filters] (what a link carries).
Future<void> pumpDirectory(
  WidgetTester tester,
  RecordingDirectory repo,
  SiteCalls calls, {
  MentorFilters? filters,
  String? category,
  Size size = const Size(390, 2400),
}) async {
  windowOf(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: ChangeNotifierProvider.value(
        value: MentorshipController(repo),
        child: FindMentorsScreen(
          onBack: () {},
          onOpenMentor: calls.openMentor,
          filters: filters,
          category: category,
          openSite: calls.openSite,
          autoLoad: false,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
