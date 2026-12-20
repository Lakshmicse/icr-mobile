/// What the "Become a Mentor" pitch page reads (the website's `/become-a-mentor`): the programme's live figures, the
/// mentors' own quotes and the six best-rated mentors. Every field tolerates a missing value, so an older or partial
/// answer draws less rather than failing the page.
library;

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

double _double(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

List<String> _strings(Object? v) => v is List ? [for (final e in v) ?_text(e)] : const [];

/// `GET /mentorship/public-stats`. The page shows the band only while [listedMentors] is above 0, as the website does.
class PitchStats {
  const PitchStats({
    this.listedMentors = 0,
    this.competencies = 0,
    this.cities = 0,
    this.mentorshipsCompleted = 0,
    this.chapters = 0,
    this.councils = 0,
  });

  factory PitchStats.fromJson(Map<String, dynamic> json) => PitchStats(
    listedMentors: _int(json['listedMentors']),
    competencies: _int(json['competencies']),
    cities: _int(json['cities']),
    mentorshipsCompleted: _int(json['mentorshipsCompleted']),
    chapters: _int(json['chapters']),
    councils: _int(json['councils']),
  );

  final int listedMentors;
  final int competencies;
  final int cities;
  final int mentorshipsCompleted;
  final int chapters;
  final int councils;
}

/// One published quote (`GET /mentorship/testimonials`).
class PitchTestimonial {
  const PitchTestimonial({
    required this.id,
    required this.authorName,
    required this.quote,
    this.authorTitle,
    this.avatarUrl,
    this.mentorProfileId,
  });

  factory PitchTestimonial.fromJson(Map<String, dynamic> json) => PitchTestimonial(
    id: '${json['id'] ?? ''}',
    authorName: _text(json['authorName']) ?? '',
    quote: _text(json['quote']) ?? '',
    authorTitle: _text(json['authorTitle']),
    avatarUrl: _text(json['avatarUrl']),
    mentorProfileId: _text(json['mentorProfileId']),
  );

  final String id;
  final String authorName;
  final String quote;
  final String? authorTitle;
  final String? avatarUrl;
  final String? mentorProfileId;
}

/// One card of `GET /mentorship/mentors` (`MentorCardDto`), only the fields the pitch page draws.
class PitchMentor {
  const PitchMentor({
    required this.id,
    this.firstName = '',
    this.lastName = '',
    this.avatarUrl,
    this.headline,
    this.competencies = const [],
    this.certifications = const [],
    this.city,
    this.rating = 0,
    this.ratingCount = 0,
  });

  factory PitchMentor.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map<String, dynamic> ? json['user'] as Map<String, dynamic> : const {};
    return PitchMentor(
      id: '${json['id'] ?? ''}',
      firstName: _text(user['firstName']) ?? '',
      lastName: _text(user['lastName']) ?? '',
      avatarUrl: _text(user['avatarUrl']),
      headline: _text(json['headline']),
      competencies: _strings(json['competencies']),
      certifications: _strings(json['certifications']),
      city: _text(json['city']),
      rating: _double(json['rating']),
      ratingCount: _int(json['ratingCount']),
    );
  }

  final String id;
  final String firstName;
  final String lastName;
  final String? avatarUrl;
  final String? headline;
  final List<String> competencies;
  final List<String> certifications;
  final String? city;
  final double rating;
  final int ratingCount;

  String get name => '$firstName $lastName'.trim();
}
