import 'mentor_profile_models.dart';

/// Where the Mentor Profile screens get a mentor: the API, or the designs'
/// sample content.
abstract class MentorProfileRepository {
  Future<MentorProfile> profile(String mentorId);

  /// Everything the mentor sells: programmes, 1:1 sessions, resources and upcoming group sessions, in that order. An
  /// ongoing (`RECURRING`) plan is no longer offered on the profile, as on the website since 22 Oct 2026: group
  /// sessions took its place.
  Future<List<MentorOffering>> offerings(MentorProfile mentor);

  /// Named testimonials first, then anonymous mentee feedback.
  Future<List<MentorReview>> reviews(MentorProfile mentor);

  Future<int> unreadNotifications();

  /// Whether the member has a phone on file; a request shares it with the mentor.
  Future<bool> hasPhone();

  /// The free mentoring request (`POST /mentorship/requests`).
  Future<void> requestMentoring(MentorProfile mentor, {required String message, String? phone});

  /// The thread of a live pairing; its conversation id.
  Future<String?> openConversation(MentorProfile mentor);

  /// Asks for a single 1:1 session; the mentor sets the time. Returns the
  /// purchase id of the request.
  Future<String?> requestSession(
    MentorOffering offering, {
    required String topic,
    required String mode,
    String? preferredTimes,
    String? phone,
  });

  /// Buys or asks for anything else: a resource, a plan, a programme, a seat.
  Future<CheckoutOutcome> buy(MentorProfile mentor, MentorOffering offering, {String? phone});

  Uri link(MentorProfile mentor);

  /// Up to four mentors in the same field (`GET /mentorship/mentors/:id/similar`); empty when there are none or the
  /// list cannot be read.
  Future<List<SimilarMentor>> similar(MentorProfile mentor);

  /// Whether the member has saved this mentor (`GET /mentorship/mentors/saved/ids`); false when it cannot be read.
  Future<bool> isSaved(MentorProfile mentor);

  /// Saves the mentor, or removes the save (`POST` / `DELETE /mentorship/mentors/:id/save`); throws the
  /// API's refusal.
  Future<void> setSaved(MentorProfile mentor, bool saved);
}
