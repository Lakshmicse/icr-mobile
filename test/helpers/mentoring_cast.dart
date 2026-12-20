/// The cast and the clock of the mentoring design (SCR "Cast", 7 Dec 2026), and JSON in the shapes the API answers
/// for the two sides' reads: sessions and paid calls by period, purchases and sales with their booking and request,
/// plan terms with their steps, hosted group sessions with their days, goals, requests, pairings and pages. Built on
/// `test/mentoring_fakes.dart` (its `FakeApi`, `LinkRecorder`, `phone`, `pumpApp`, `settle` and `iso`), so a test or
/// a side's own world (`mentor_side_world.dart`, `mentee_side_world.dart`) composes its routes from these.
///
/// Only ICR's local test personas and invented facility-management content: never a real person.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';

import '../mentoring_fakes.dart';

export '../mentoring_fakes.dart'
    show FakeApi, LinkRecorder, Reply, iso, phone, pumpApp, refuse, repoOf, settle, NoTokens, launches;

// --- the cast ---------------------------------------------------------------------------------------------------

/// One of the eight personas, with the headline, city and mentor profile id the design gives them.
class CastMember {
  const CastMember(this.key, this.firstName, this.lastName, this.role, this.company, this.city);

  final String key;
  final String firstName;
  final String lastName;

  /// "Head of Facilities & Sustainability".
  final String role;

  /// "Greenleaf Facility Services".
  final String company;
  final String city;

  String get id => 'u-$key';
  String get mentorProfileId => 'mp-$key';
  String get name => '$firstName $lastName';

  /// "Head of Facilities & Sustainability · Greenleaf Facility Services".
  String get headline => '$role · $company';
}

/// The design's people (SCR "Cast"). Bina and Bhavna share "BB": a screen never shows both tiles.
abstract final class Cast {
  static const aarav = CastMember(
    'aarav',
    'Aarav',
    'Khanna',
    'Head of Facilities & Sustainability',
    'Greenleaf Facility Services',
    'Pune',
  );
  static const pooja = CastMember(
    'pooja',
    'Pooja',
    'Professional',
    'Soft Services Manager',
    'Meridian Campus Services',
    'Bengaluru',
  );
  static const rahul = CastMember(
    'rahul',
    'Rahul',
    'Recruiter',
    'Talent Acquisition Lead, FM',
    'Kestrel Workplace Solutions',
    'Hyderabad',
  );
  static const bina = CastMember(
    'bina',
    'Bina',
    'BranchAdmin',
    'Branch Facilities Head',
    'Orchid Integrated FM',
    'Pune',
  );
  static const hema = CastMember(
    'hema',
    'Hema',
    'HiringManager',
    'Facilities Manager, Critical Environments',
    'Harbourline Data Parks',
    'Chennai',
  );
  static const vivek = CastMember(
    'vivek',
    'Vivek',
    'Vendor',
    'Chiller Plant Services Manager',
    'Enervale Building Services',
    'Pune',
  );
  static const chetan = CastMember(
    'chetan',
    'Chetan',
    'CompanyAdmin',
    'Director, Portfolio Operations',
    'Silverline Corporate Realty',
    'Mumbai',
  );
  static const bhavna = CastMember(
    'bhavna',
    'Bhavna',
    'Buyer',
    'Head of Procurement',
    'Kestrel Workplace Solutions',
    'Bengaluru',
  );

  static const all = [aarav, pooja, rahul, bina, hema, vivek, chetan, bhavna];
}

/// A persona as the API sends a person. [card] is the shape a session, a paid call or a calendar row carries
/// (`CardPersonDto`: the role as `designation` and the company, no headline), which reads "Name · Role" on a row;
/// otherwise the fuller shape of a pairing, a request or a purchase, whose line is the headline.
Map<String, Object?> castPerson(CastMember m, {bool card = false}) => card
    ? {
        'id': m.id,
        'firstName': m.firstName,
        'lastName': m.lastName,
        'avatarUrl': null,
        'designation': m.role,
        'companyName': m.company,
      }
    : {
        'id': m.id,
        'firstName': m.firstName,
        'lastName': m.lastName,
        'avatarUrl': null,
        'title': null,
        'company': null,
        'headline': m.headline,
        'designation': m.role,
        'companyName': m.company,
        'city': m.city,
        'mentorProfileId': m.mentorProfileId,
      };

// --- the clock --------------------------------------------------------------------------------------------------

/// The design's clock: Monday 7 December 2026, 10:30 AM.
final designNow = DateTime(2026, 12, 7, 10, 30);

/// A day and time on the design's calendar, local ("Wed 9 Dec, 4:00 PM" is `designDay(9, 16)`).
DateTime designDay(int day, int hour, [int minute = 0, int month = 12, int year = 2026]) =>
    DateTime(year, month, day, hour, minute);

void pinDesignClock() => mentoringNow = () => designNow;

void unpinClock() => mentoringNow = DateTime.now;

/// Pins the design's clock for every test of the file (or group) and lets it go after each.
void useDesignClock() {
  setUp(pinDesignClock);
  tearDown(unpinClock);
}

// --- sessions and paid calls by period ----------------------------------------------------------------------------

/// One row of `GET /mentorship/sessions` (`MentorshipSessionDto`), with the caller's [side] and, while REQUESTED,
/// whose answer it [awaiting].
Map<String, Object?> rangeSessionJson(
  String id, {
  required DateTime at,
  String mentorshipId = 'pair-1',
  String status = 'SCHEDULED',
  String? side = 'MENTOR',
  String? awaiting,
  CastMember? counterpart = Cast.rahul,
  String? notes,
  int minutes = 60,
  String mode = 'VIDEO',
  String? link = 'https://meet.google.com/icr-mentoring',
  String? agenda,
  String? cancelReason,
}) => {
  'id': id,
  'mentorshipId': mentorshipId,
  'scheduledAt': iso(at),
  'durationMin': minutes,
  'mode': mode,
  'agenda': agenda,
  'meetingLink': link,
  'status': status,
  'awaiting': awaiting,
  'completedAt': null,
  'cancelledAt': null,
  'cancelReason': cancelReason,
  'createdBy': {'id': 'u-someone', 'firstName': 'Someone', 'lastName': 'Else'},
  'counterpart': counterpart == null ? null : castPerson(counterpart, card: true),
  'side': side,
  'notes': notes,
  'recordingUrl': null,
  'summary': null,
  'createdAt': iso(designNow.subtract(const Duration(days: 20))),
};

/// One row of `GET /mentor-services/bookings/range` (`ServiceBookingCalendarDto`).
Map<String, Object?> rangeBookingJson(
  String id, {
  required String purchaseId,
  required DateTime at,
  String title = 'Chiller Plant Efficiency Review',
  String side = 'MENTOR',
  String status = 'SCHEDULED',
  DateTime? proposedAt,
  CastMember? counterpart = Cast.vivek,
  int minutes = 45,
  String mode = 'VIDEO',
  String? link = 'https://meet.google.com/icr-call',
}) => {
  'id': id,
  'purchaseId': purchaseId,
  'source': 'MARKETPLACE',
  'title': title,
  'scheduledAt': iso(at),
  'durationMin': minutes,
  'mode': mode,
  'meetingLink': link,
  'status': status,
  'proposedScheduledAt': proposedAt == null ? null : iso(proposedAt),
  'side': side,
  'counterpart': counterpart == null ? null : castPerson(counterpart, card: true),
};

// --- purchases, terms, group sessions ------------------------------------------------------------------------------

/// A purchase's `booking` (a booked 1:1), with a pending move and a reported missed session when given.
Map<String, Object?> bookingJson({
  String id = 'bk-1',
  required DateTime at,
  int minutes = 45,
  String mode = 'VIDEO',
  String status = 'SCHEDULED',
  String? link = 'https://meet.google.com/icr-call',
  DateTime? proposedAt,
  String? proposedBy,
  String? proposedNote,
  String? noShowBy,
  String? noShowReportedById,
  String? noShowNote,
  DateTime? noShowReportedAt,
  DateTime? noShowObjectedAt,
  DateTime? noShowResolvedAt,
}) => {
  'id': id,
  'scheduledAt': iso(at),
  'durationMin': minutes,
  'mode': mode,
  'meetingLink': link,
  'status': status,
  'proposedScheduledAt': proposedAt == null ? null : iso(proposedAt),
  'proposedBy': proposedBy,
  'proposedAt': proposedAt == null ? null : iso(designNow),
  'proposedNote': proposedNote,
  'rescheduleCount': proposedAt == null ? 0 : 1,
  'noShowBy': noShowBy,
  'noShowReportedById': noShowReportedById,
  'noShowNote': noShowNote,
  'noShowReportedAt': noShowReportedAt == null ? null : iso(noShowReportedAt),
  'noShowObjectedAt': noShowObjectedAt == null ? null : iso(noShowObjectedAt),
  'noShowResolvedAt': noShowResolvedAt == null ? null : iso(noShowResolvedAt),
};

/// A purchase's `request` (a 1:1 asked for), with the time the mentor set once they did.
Map<String, Object?> sessionRequestJson({
  String topic = 'A checklist for the dilapidations survey and the landlord walk-through.',
  String? preferredTimes,
  String mode = 'VIDEO',
  int minutes = 45,
  DateTime? scheduledAt,
  DateTime? payBy,
  int listPricePaisa = 149900,
  String? declineReason,
  int timeDeclineCount = 0,
  String? timeDeclineNote,
  DateTime? timeDeclinedAt,
}) => {
  'topic': topic,
  'preferredTimes': preferredTimes,
  'preferredTimeKeys': const <String>[],
  'mode': mode,
  'durationMin': minutes,
  'scheduledAt': scheduledAt == null ? null : iso(scheduledAt),
  'decidedAt': scheduledAt == null ? null : iso(designNow.subtract(const Duration(days: 1))),
  'declineReason': declineReason,
  'payBy': payBy == null ? null : iso(payBy),
  'timeDeclinedAt': timeDeclinedAt == null ? null : iso(timeDeclinedAt),
  'timeDeclineNote': timeDeclineNote,
  'timeDeclineCount': timeDeclineCount,
  'listPricePaisa': listPricePaisa,
};

/// One purchase (`ServicePurchaseDto`), sold ([side] SELLER) or bought (BUYER). Its buyer and mentor come as the
/// API sends them, card-shaped (the role as `designation`), the mentor with their profile id.
Map<String, Object?> purchaseJson(
  String id, {
  String type = 'ONE_ON_ONE',
  String title = 'Chiller Plant Efficiency Review',
  int pricePaisa = 149900,
  String status = 'PAID',
  String side = 'SELLER',
  CastMember? buyer = Cast.vivek,
  CastMember? mentor = Cast.aarav,
  Map<String, Object?>? booking,
  Map<String, Object?>? request,
  DateTime? createdAt,
  DateTime? paidAt,
  DateTime? fulfilledAt,
  DateTime? refundedAt,
  String? cancelReason,
  int? netPaisa,
  bool hasReview = false,
  String? downloadUrl,
  String? fileName,
  String? groupSessionId,
  String? issueNote,
  DateTime? issueReportedAt,
}) => {
  'id': id,
  'type': type,
  'titleSnapshot': title,
  'pricePaisa': pricePaisa,
  'currency': 'INR',
  'status': status,
  'serviceId': 'svc-$id',
  'side': side,
  'buyer': buyer == null ? null : castPerson(buyer, card: true),
  'mentor': mentor == null ? null : {...castPerson(mentor, card: true), 'mentorProfileId': mentor.mentorProfileId},
  'paidAt': paidAt == null ? null : iso(paidAt),
  'fulfilledAt': fulfilledAt == null ? null : iso(fulfilledAt),
  'refundedAt': refundedAt == null ? null : iso(refundedAt),
  'cancelReason': cancelReason,
  'conversationId': null,
  'booking': booking,
  'request': request,
  'groupSessionId': groupSessionId,
  'groupSessionTitle': null,
  'groupSessionAt': null,
  'downloadUrl': downloadUrl,
  'fileName': fileName,
  'issueReportedAt': issueReportedAt == null ? null : iso(issueReportedAt),
  'issueNote': issueNote,
  'hasReview': hasReview,
  'netPaisa': netPaisa,
  'createdAt': iso(createdAt ?? designNow.subtract(const Duration(days: 3))),
};

/// One syllabus step of a term, with the session booked against it.
Map<String, Object?> stepJson(
  String id, {
  required int position,
  required String title,
  String? sessionId,
  DateTime? completedAt,
  bool isNext = false,
  int durationMin = 60,
}) => {
  'id': id,
  'position': position,
  'title': title,
  'outline': null,
  'durationMin': durationMin,
  'sessionId': sessionId,
  'completedAt': completedAt == null ? null : iso(completedAt),
  'isNext': isNext,
};

/// A programme (CURRICULUM) or ongoing plan (RECURRING) term (`MentorPlanSubscriptionDto`), either side.
Map<String, Object?> termJson(
  String id, {
  String title = 'Chiller Plant Reliability Programme',
  String status = 'ACTIVE',
  String kind = 'CURRICULUM',
  int totalPaisa = 1499900,
  CastMember? counterpart = Cast.vivek,
  String? mentorshipId,
  int allowance = 6,
  int used = 0,
  List<Map<String, Object?>> steps = const [],
  DateTime? decidedAt,
  DateTime? currentPeriodEnd,
  DateTime? createdAt,
  String? declineReason,
  String? cancelReason,
  int billingPeriodMonths = 1,
  bool cancelAtPeriodEnd = false,
}) => {
  'id': id,
  'planId': 'plan-$id',
  'titleSnapshot': title,
  'status': status,
  'pricePaisa': totalPaisa,
  'discountPaisa': 0,
  'taxPaisa': 0,
  'totalPaisa': totalPaisa,
  'currency': 'INR',
  'billingPeriodMonths': billingPeriodMonths,
  'currentPeriodStart': null,
  'currentPeriodEnd': currentPeriodEnd == null ? null : iso(currentPeriodEnd),
  'sessionsAllowance': allowance,
  'sessionsUsed': used,
  'cancelAtPeriodEnd': cancelAtPeriodEnd,
  'cancelledAt': null,
  'cancelReason': cancelReason,
  'refundedAt': null,
  'mentorshipId': mentorshipId,
  'createdAt': iso(createdAt ?? designNow.subtract(const Duration(days: 30))),
  'counterpart': counterpart == null ? null : castPerson(counterpart),
  'kind': kind,
  'steps': steps,
  'decidedAt': decidedAt == null ? null : iso(decidedAt),
  'declineReason': declineReason,
};

/// One day of a group session (`GroupSessionOccurrenceDto`).
Map<String, Object?> occurrenceJson(
  String id, {
  required int seq,
  required DateTime at,
  int minutes = 120,
  String status = 'SCHEDULED',
}) => {'id': id, 'seq': seq, 'title': null, 'scheduledAt': iso(at), 'durationMin': minutes, 'status': status};

/// A group session as a listing sends it (`GroupSessionCardDto`), every day in [occurrences].
Map<String, Object?> hostedGroupJson(
  String id, {
  String title = 'Energy Audits for Mid-Size Offices',
  String status = 'SCHEDULED',
  required List<Map<String, Object?>> occurrences,
  int? capacity = 20,
  int seatsTaken = 14,
  int? pricePaisa,
  CastMember host = Cast.aarav,
  String mode = 'VIDEO',
  String? myStatus,
}) => {
  'id': id,
  'title': title,
  'summary': null,
  'coverUrl': null,
  'scheduledAt': occurrences.isEmpty ? iso(designNow) : occurrences.first['scheduledAt'],
  'durationMin': occurrences.isEmpty ? 120 : occurrences.first['durationMin'],
  'occurrences': occurrences,
  'occurrenceCount': occurrences.isEmpty ? 1 : occurrences.length,
  'mode': mode,
  'location': null,
  'timezone': 'Asia/Kolkata',
  'status': status,
  'capacity': capacity,
  'seatsTaken': seatsTaken,
  'seatsLeft': capacity == null ? null : capacity - seatsTaken,
  'waitlistCount': 0,
  'focusAreas': const <String>[],
  'competencies': const <String>[],
  'host': castPerson(host, card: true),
  'programId': null,
  'programName': null,
  'myStatus': myStatus,
  'pricePaisa': pricePaisa,
  'serviceId': null,
};

// --- goals, requests, pairings, pages --------------------------------------------------------------------------

/// A goal on `GET /mentorship/goals/mine` (`MentorshipGoalDto` with the other person).
Map<String, Object?> goalJson2(
  String id, {
  String mentorshipId = 'pair-1',
  String title = 'Lead a soft-services vendor review on my own',
  String status = 'OPEN',
  int progress = 40,
  DateTime? targetDate,
  DateTime? achievedAt,
  CastMember? counterpart = Cast.rahul,
}) => {
  'id': id,
  'mentorshipId': mentorshipId,
  'title': title,
  'detail': null,
  'competency': null,
  'targetDate': targetDate == null ? null : iso(targetDate),
  'status': status,
  'achievedAt': achievedAt == null ? null : iso(achievedAt),
  'progress': progress,
  'lastProgressAt': null,
  'createdBy': {'id': Cast.aarav.id, 'firstName': Cast.aarav.firstName, 'lastName': Cast.aarav.lastName},
  'createdAt': iso(designNow.subtract(const Duration(days: 30))),
  'counterpart': counterpart == null
      ? null
      : {'id': counterpart.id, 'firstName': counterpart.firstName, 'lastName': counterpart.lastName},
};

/// A request to be mentored (`MentorshipRequestDto`), received or sent.
Map<String, Object?> incomingRequestJson(
  String id, {
  String status = 'PENDING',
  CastMember mentee = Cast.pooja,
  CastMember mentor = Cast.aarav,
  String message =
      'I lead soft services for a 1,200-seat campus and want to move into an integrated FM role next year.',
  List<String> focusAreas = const ['Facility Management', 'Energy Management', 'Vendor Management'],
  int? matchScore = 86,
  String? careerStage = 'MID_CAREER',
  DateTime? createdAt,
  DateTime? expiresAt,
  DateTime? respondedAt,
  String? responseNote,
}) => {
  'id': id,
  'status': status,
  'message': message,
  'focusAreas': focusAreas,
  'matchScore': matchScore,
  'signals': const <Object>[],
  'responseNote': responseNote,
  'respondedAt': respondedAt == null ? null : iso(respondedAt),
  'expiresAt': iso(expiresAt ?? designDay(26, 10)),
  'createdAt': iso(createdAt ?? designDay(5, 9)),
  'mentor': castPerson(mentor),
  'mentee': {...castPerson(mentee), 'careerStage': careerStage},
};

/// A pairing (`MentorshipDto`) from the caller's [side].
Map<String, Object?> pairingJson2(
  String id, {
  String status = 'ACTIVE',
  String side = 'MENTOR',
  CastMember mentor = Cast.aarav,
  CastMember mentee = Cast.rahul,
  String cadence = 'FORTNIGHTLY',
  DateTime? startedAt,
  int sessions = 5,
  int minutes = 300,
  DateTime? completedAt,
}) => {
  'id': id,
  'status': status,
  'viewerSide': side,
  'counterpartPhone': null,
  'cadence': cadence,
  'startedAt': iso(startedAt ?? DateTime(2026, 9, 14, 10)),
  'endsAt': null,
  'completedAt': completedAt == null ? null : iso(completedAt),
  'endedReason': null,
  'sessionsCount': sessions,
  'totalMinutes': minutes,
  'conversationId': null,
  'mentor': castPerson(mentor),
  'mentee': castPerson(mentee),
};

/// A page of rows (`{ data, meta }`) as the API pages a list.
Map<String, Object?> pageOf(List<Object?> rows, {int page = 1, int limit = 20, bool hasNext = false, int? total}) => {
  'data': rows,
  'meta': {
    'page': page,
    'limit': limit,
    'total': total ?? rows.length,
    'totalPages': hasNext ? page + 1 : page,
    'hasNext': hasNext,
    'hasPrev': page > 1,
  },
};
