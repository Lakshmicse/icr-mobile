import 'mentorship_models.dart';

/// Where the Mentorship screens get their mentors: the API, or the designs'
/// sample content.
///
/// [facets], [suggestMentors], [places] and [matched] have working defaults, so a source written before Find Mentors
/// gained its suggestions, City sheet and "Matched to My Goals" can extend this class unchanged. (A class that `implements` it must still write them:
/// Dart lends no bodies to an interface.)
abstract class MentorshipRepository {
  /// The landing at rest, its mentor shelves scoped to [category] when one is
  /// selected.
  Future<MentorshipOverview> overview({String? category});

  /// Every competency domain a listed mentor has, most mentors first: the
  /// category chips of Find Mentors.
  Future<List<MentorCategory>> categories();

  /// The directory narrowed by the filters; `total` counts every match.
  Future<MentorPage> search(MentorFilters filters, {int page = 1});

  Future<void> setSaved(Mentor mentor, bool saved);

  Future<int> unreadNotifications();

  /// The mentor's page on the website.
  Uri link(Mentor mentor);

  /// The domains, cities and employers listed mentors hold, most mentors first (`GET /mentorship/mentors/facets`):
  /// Find Mentors' category chips, its Domain and Company suggestions and its City sheet. By default, the domains
  /// alone.
  Future<MentorFacets> facets() async => MentorFacets(competencies: await categories());

  /// Up to four mentors whose name, employer, city or topic holds [words] (`GET /mentorship/mentors?search=&limit=4`):
  /// the Mentor suggestions under the search box. By default, the first four of the directory's own search.
  Future<List<Mentor>> suggestMentors(String words) async =>
      (await search(MentorFilters(search: words.trim()))).mentors.take(4).toList();

  /// Places anywhere for [query] (`GET /locations/search?q=`, from two letters: ICR's own city list, and from three
  /// letters Google's places too, which the API decides): the City sheet's "Other Places". By default, none.
  Future<List<CityChoice>> places(String query) async => const [];

  /// Up to four mentors ranked against the member's goals (`GET /mentorship/mentors/recommended`, a Career Pro
  /// benefit), or locked when their plan does not carry it: Find Mentors' "Matched to My Goals". By default, none and
  /// not locked, so nothing is drawn.
  Future<MatchedMentors> matched() async => const MatchedMentors();
}
