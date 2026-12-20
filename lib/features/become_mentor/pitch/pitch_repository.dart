import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import 'pitch_models.dart';

/// The three public reads of the "Become a Mentor" pitch page. Each throws an [ApiError], as `BecomeMentorRepository`
/// does; the page hides the section a failed read would have filled.
class MentorPitchRepository {
  MentorPitchRepository({required this.api});

  final ApiClient api;

  /// The programme's live figures (`GET /mentorship/public-stats`).
  Future<PitchStats> stats() async => PitchStats.fromJson(await _map('/mentorship/public-stats'));

  /// The published quotes, in the order ICR set (`GET /mentorship/testimonials`).
  Future<List<PitchTestimonial>> testimonials() async => [
    for (final row in await _list('/mentorship/testimonials')) PitchTestimonial.fromJson(row),
  ];

  /// The six best-rated listed mentors, as the website asks for them.
  Future<List<PitchMentor>> topMentors() async => [
    for (final row in await _list('/mentorship/mentors', {'limit': 6, 'sortBy': 'rating', 'sortDir': 'desc'}))
      PitchMentor.fromJson(row),
  ];

  Future<Map<String, dynamic>> _map(String path) async {
    try {
      final data = (await api.dio.get<dynamic>(path)).data;
      return data is Map<String, dynamic> ? data : const {};
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// A bare list, or the `{data: [...]}` envelope of a paged answer.
  Future<List<Map<String, dynamic>>> _list(String path, [Map<String, dynamic>? query]) async {
    try {
      final data = (await api.dio.get<dynamic>(path, queryParameters: query)).data;
      final rows = data is List ? data : (data is Map && data['data'] is List ? data['data'] as List : const []);
      return rows.whereType<Map<String, dynamic>>().toList();
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}
