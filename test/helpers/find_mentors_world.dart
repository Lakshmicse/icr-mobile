/// Find Mentors over the mentoring design's cast (SCR §12–§14): the local test personas as listed mentors, invented
/// facility-management employers, and the directory's facets and places in the shapes the API answers. Used by the
/// Find Mentors search, City and Filtered By tests and their goldens.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/mentorship/find_mentors_screen.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';
import 'package:icr_mobile/features/mentorship/mentorship_repository.dart';
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart';
import 'package:icr_mobile/features/shell/shell_page.dart';
import 'package:provider/provider.dart';

Mentor _mentor(
  String key,
  String name, {
  required String title,
  required String company,
  required List<String> expertise,
  required int years,
  String? cover,
}) => Mentor(
  id: 'mp-$key',
  userId: 'u-$key',
  name: name,
  headline: '$title · $company',
  role: '$title @ $company',
  expertise: expertise,
  coverPreset: cover,
  rating: 4.8,
  ratingCount: 12,
  yearsExperience: years,
  companyName: company,
  companyOnAccount: true,
);

/// The cast as the directory lists them (Top Rated): Aarav and Chetan lead, as design 13's first cards.
final castMentors = <Mentor>[
  _mentor(
    'aarav',
    'Aarav Khanna',
    title: 'Head of Facilities & Sustainability',
    company: 'Greenleaf Facility Services',
    expertise: ['Energy Management', 'Sustainability & ESG', 'Facility Management'],
    years: 16,
  ),
  _mentor(
    'chetan',
    'Chetan CompanyAdmin',
    title: 'Director, Portfolio Operations',
    company: 'Silverline Corporate Realty',
    expertise: ['Facility Management', 'Vendor Management'],
    years: 18,
    cover: 'blueprint',
  ),
  _mentor(
    'vivek',
    'Vivek Vendor',
    title: 'Chiller Plant Services Manager',
    company: 'Enervale Building Services',
    expertise: ['Energy Management', 'Engineering & Maintenance', 'Building Operations'],
    years: 12,
    cover: 'teal',
  ),
  _mentor(
    'bina',
    'Bina BranchAdmin',
    title: 'Branch Facilities Head',
    company: 'Orchid Integrated FM',
    expertise: ['Building Operations', 'Energy Management', 'Health, Safety & Risk'],
    years: 11,
    cover: 'skyline',
  ),
  _mentor(
    'rahul',
    'Rahul Recruiter',
    title: 'Talent Acquisition Lead, FM',
    company: 'Kestrel Workplace Solutions',
    expertise: ['Workplace Strategy', 'Facility Management'],
    years: 9,
    cover: 'brand',
  ),
  _mentor(
    'hema',
    'Hema HiringManager',
    title: 'Facilities Manager, Critical Environments',
    company: 'Harbourline Data Parks',
    expertise: ['Health, Safety & Risk', 'Building Operations'],
    years: 10,
    cover: 'marble',
  ),
  _mentor(
    'bhavna',
    'Bhavna Buyer',
    title: 'Head of Procurement',
    company: 'Kestrel Workplace Solutions',
    expertise: ['Vendor Management', 'Workplace Strategy'],
    years: 14,
    cover: 'ink',
  ),
];

/// Where each works from (the cast's cities).
const castCities = <String, String>{
  'mp-aarav': 'Pune',
  'mp-chetan': 'Mumbai',
  'mp-vivek': 'Pune',
  'mp-bina': 'Pune',
  'mp-rahul': 'Hyderabad',
  'mp-hema': 'Chennai',
  'mp-bhavna': 'Bengaluru',
};

/// What else the directory's search matches them by (their topics).
const castTopics = <String, String>{
  'mp-aarav': 'energy audits, chiller optimisation, campus operations',
  'mp-vivek': 'chiller plant maintenance, building services',
  'mp-bina': 'chiller retrofits, branch operations',
  'mp-chetan': 'portfolio budgets, lease administration',
};

/// The directory's facets, most mentors first (`GET /mentorship/mentors/facets`), over the design's 48 mentors.
const castFacets = MentorFacets(
  competencies: [
    MentorCategory(label: 'Facility Management', count: 21),
    MentorCategory(label: 'Sustainability & ESG', count: 14),
    MentorCategory(label: 'Energy Management', count: 9),
    MentorCategory(label: 'Building Operations', count: 8),
    MentorCategory(label: 'Vendor Management', count: 6),
    MentorCategory(label: 'Engineering & Maintenance', count: 5),
    MentorCategory(label: 'Health, Safety & Risk', count: 4),
    MentorCategory(label: 'Workplace Strategy', count: 3),
  ],
  cities: [
    MentorCategory(label: 'Pune', count: 9),
    MentorCategory(label: 'Mumbai', count: 7),
    MentorCategory(label: 'Bengaluru', count: 6),
    MentorCategory(label: 'Hyderabad', count: 4),
    MentorCategory(label: 'Chennai', count: 3),
    MentorCategory(label: 'Jaipur', count: 2),
    MentorCategory(label: 'Nagpur', count: 2),
    MentorCategory(label: 'Puducherry', count: 1),
    MentorCategory(label: 'Kanpur', count: 1),
    MentorCategory(label: 'Kochi', count: 1),
  ],
  companies: [
    MentorCategory(label: 'Greenleaf Facility Services', count: 3),
    MentorCategory(label: 'Kestrel Workplace Solutions', count: 3),
    MentorCategory(label: 'Enervale Building Services', count: 2),
    MentorCategory(label: 'Orchid Integrated FM', count: 2),
    MentorCategory(label: 'Silverline Corporate Realty', count: 2),
    MentorCategory(label: 'Meridian Campus Services', count: 1),
    MentorCategory(label: 'Harbourline Data Parks', count: 1),
  ],
);

CityChoice _india(String name, String state) => CityChoice(label: name, city: name, hint: '$state, India');

/// Places as `GET /locations/search` finds them (its city list matches the start of a name), the directory's own
/// cities among them.
final castPlaces = <CityChoice>[
  _india('Pune', 'Maharashtra'),
  _india('Puducherry', 'Puducherry'),
  _india('Pudukkottai', 'Tamil Nadu'),
  _india('Puri', 'Odisha'),
  _india('Purnia', 'Bihar'),
  _india('Pusad', 'Maharashtra'),
  _india('Patna', 'Bihar'),
  _india('Panaji', 'Goa'),
  _india('Pathankot', 'Punjab'),
  _india('Palakkad', 'Kerala'),
  _india('Panipat', 'Haryana'),
  _india('Parbhani', 'Maharashtra'),
  _india('Palghar', 'Maharashtra'),
  const CityChoice(label: 'Dubai, United Arab Emirates', city: 'Dubai'),
];

/// A directory of the cast, recording what Find Mentors asks it. Its search narrows by the words (name, headline,
/// domains, topics), the domain, the city, the company and the years; unfiltered it is the design's "48 matches".
/// With [holdSuggestions] or [holdPlaces] each answer waits until the test completes it, so answers can come back
/// in any order.
class CastDirectory extends MentorshipRepository {
  CastDirectory({this.holdSuggestions = false, this.holdPlaces = false, this.facetsAnswer = castFacets});

  final bool holdSuggestions;
  final bool holdPlaces;
  final MentorFacets facetsAnswer;

  final searches = <(MentorFilters, int)>[];
  final suggestionsAsked = <String>[];
  final placesAsked = <String>[];
  final heldSuggestions = <Completer<List<Mentor>>>[];
  final heldPlaces = <Completer<List<CityChoice>>>[];

  MentorFilters get lastFilters => searches.last.$1;

  static bool _holds(Mentor m, String q) =>
      [m.name, m.headline ?? '', ...m.expertise, castTopics[m.id] ?? ''].any((s) => s.toLowerCase().contains(q));

  /// What the search finds for [words] (any case), in the directory's order.
  static List<Mentor> matching(String words) {
    final q = words.trim().toLowerCase();
    return [
      for (final m in castMentors)
        if (q.isEmpty || _holds(m, q)) m,
    ];
  }

  @override
  Future<MentorPage> search(MentorFilters filters, {int page = 1}) async {
    searches.add((filters, page));
    final city = filters.city?.toLowerCase();
    final company = filters.company?.toLowerCase();
    final rows = [
      for (final m in matching(filters.search))
        if ((filters.category == null || m.expertise.contains(filters.category)) &&
            (city == null || (castCities[m.id] ?? '').toLowerCase().contains(city)) &&
            (company == null || m.companyName?.toLowerCase() == company) &&
            (filters.minExperience == null || (m.yearsExperience ?? 0) >= filters.minExperience!))
          m,
    ];
    final narrowed = filters.count > 0 || filters.search.isNotEmpty;
    return MentorPage(mentors: rows, total: narrowed ? rows.length : 48, hasMore: false);
  }

  @override
  Future<MentorFacets> facets() async => facetsAnswer;

  @override
  Future<List<MentorCategory>> categories() async => facetsAnswer.competencies;

  @override
  Future<List<Mentor>> suggestMentors(String words) {
    suggestionsAsked.add(words);
    if (!holdSuggestions) return Future.value(matching(words));
    final held = Completer<List<Mentor>>();
    heldSuggestions.add(held);
    return held.future;
  }

  @override
  Future<List<CityChoice>> places(String query) {
    placesAsked.add(query);
    final q = query.trim().toLowerCase();
    if (!holdPlaces) {
      return Future.value([
        for (final p in castPlaces)
          if (p.label.toLowerCase().startsWith(q)) p,
      ]);
    }
    final held = Completer<List<CityChoice>>();
    heldPlaces.add(held);
    return held.future;
  }

  @override
  Future<MentorshipOverview> overview({String? category}) async =>
      MentorshipOverview(categories: facetsAnswer.competencies, domainsBadge: '');

  @override
  Future<void> setSaved(Mentor mentor, bool saved) async {}

  @override
  Future<int> unreadNotifications() async => 1;

  @override
  Uri link(Mentor mentor) => Uri.parse('https://icr.test/mentorship/mentors/${mentor.id}');
}

/// The screen's outward calls.
class FindCalls {
  final opened = <String>[];
  final sites = <String>[];
  var backs = 0;

  void openMentor(BuildContext context, String id) => opened.add(id);

  Future<void> openSite(BuildContext context, String path) async => sites.add(path);
}

/// The design's phone: 411 × 914 dp at 2× (the contract's frame).
void designPhone(WidgetTester tester, {double width = 411, double height = 914}) {
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// Find Mentors as the tab pushes it: the tab's controller above it, and (with [shell]) the bottom bar under it,
/// Mentorship lit. With [controller] the caller's started controller is drawn instead of the screen's own.
Future<void> pumpFindMentors(
  WidgetTester tester,
  CastDirectory repo,
  FindCalls calls, {
  String? category,
  String search = '',
  String? company,
  bool companyOnAccount = false,
  String? city,
  FindMentorsController? controller,
  bool shell = false,
  double width = 411,
  double height = 914,
}) async {
  designPhone(tester, width: width, height: height);
  // A ready-made cover's art comes from the website, which a test cannot reach: the colour band stands alone.
  CoverBand.loadArt = false;
  addTearDown(() => CoverBand.loadArt = true);
  Widget screen = FindMentorsScreen(
    onBack: () => calls.backs++,
    onOpenMentor: calls.openMentor,
    category: category,
    search: search,
    company: company,
    companyOnAccount: companyOnAccount,
    city: city,
    controller: controller,
    openSite: calls.openSite,
    autoLoad: false,
  );
  if (shell) screen = ShellPage(tab: AppTab.mentorship, child: screen);
  await tester.pumpWidget(
    // The whole app in one frame, so a golden takes in a sheet opened over the screen.
    RepaintBoundary(
      key: findMentorsFrame,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: ChangeNotifierProvider.value(value: MentorshipController(repo), child: screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The frame [pumpFindMentors] draws the app in.
const findMentorsFrame = ValueKey('find-mentors-frame');

/// The search box's field.
Finder get mentorSearchBox =>
    find.descendant(of: find.byKey(const ValueKey('find-mentors-search')), matching: find.byType(TextField));

/// The words in the search box.
String searchBoxText(WidgetTester tester) => tester.widget<TextField>(mentorSearchBox).controller!.text;
