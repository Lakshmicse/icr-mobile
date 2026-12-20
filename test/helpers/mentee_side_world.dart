/// The world of the approved design's mentee side (SCR §07–§11, 7 Dec 2026), as a stateful fake API: Pooja
/// Professional learns from Chetan CompanyAdmin (a free mentorship) and Bhavna Buyer (a programme); she bought calls
/// from Vivek Vendor and Chetan, holds a seat at Aarav Khanna's group session, asked Bhavna and Hema for 1:1 sessions
/// (and Vivek earlier, who declined), asked Aarav (pending) and Bina (expired) to mentor her, and has goals, an
/// intent and her matching facts. `GET /mentor-services/purchases/mine` answers by its `scope`, `requests`, `page` and
/// `limit` queries as the API does; `GET /mentorship/sessions` and `/mentor-services/bookings/range` by their window.
/// A write changes what the next read says; the [FakeApi] records what was sent.
///
/// Only ICR's local test personas and invented facility-management content.
library;

import 'package:flutter/widgets.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';

import 'mentoring_cast.dart';

export 'mentoring_cast.dart';

/// A purchase on the buyer's side: Pooja bought it.
Map<String, Object?> boughtJson(
  String id, {
  required String title,
  required CastMember mentor,
  String type = 'ONE_ON_ONE',
  int pricePaisa = 99900,
  String status = 'PAID',
  Map<String, Object?>? booking,
  Map<String, Object?>? request,
  DateTime? createdAt,
  DateTime? paidAt,
  DateTime? fulfilledAt,
  DateTime? refundedAt,
  String? cancelReason,
  bool hasReview = false,
  String? downloadUrl,
  String? fileName,
  String? groupSessionId,
}) => purchaseJson(
  id,
  type: type,
  title: title,
  pricePaisa: pricePaisa,
  status: status,
  side: 'BUYER',
  buyer: Cast.pooja,
  mentor: mentor,
  booking: booking,
  request: request,
  createdAt: createdAt,
  paidAt: paidAt,
  fulfilledAt: fulfilledAt,
  refundedAt: refundedAt,
  cancelReason: cancelReason,
  hasReview: hasReview,
  downloadUrl: downloadUrl,
  fileName: fileName,
  groupSessionId: groupSessionId,
);

/// A request to be mentored that Pooja sent, its mentor's line their role (as the design's rows read it).
Map<String, Object?> sentRequestJson(
  String id, {
  required CastMember mentor,
  String status = 'PENDING',
  required String message,
  List<String> focusAreas = const [],
  required DateTime createdAt,
  DateTime? expiresAt,
}) {
  final json = incomingRequestJson(
    id,
    status: status,
    mentee: Cast.pooja,
    mentor: mentor,
    message: message,
    focusAreas: focusAreas,
    createdAt: createdAt,
    expiresAt: expiresAt,
    matchScore: null,
  );
  return {
    ...json,
    'mentor': {...(json['mentor']! as Map<String, Object?>), 'headline': mentor.role},
  };
}

class MenteeSideWorld {
  MenteeSideWorld({this.live = false}) {
    pairings = [
      pairingJson2(
        'pair-chetan',
        side: 'MENTEE',
        mentor: Cast.chetan,
        mentee: Cast.pooja,
        cadence: 'MONTHLY',
        startedAt: DateTime(2026, 10, 6, 10),
        sessions: 2,
        minutes: 120,
      ),
      pairingJson2(
        'pair-bhavna',
        side: 'MENTEE',
        mentor: Cast.bhavna,
        mentee: Cast.pooja,
        cadence: 'FORTNIGHTLY',
        startedAt: DateTime(2026, 10, 28, 10),
        sessions: 2,
        minutes: 120,
      ),
      pairingJson2(
        'pair-vivek-done',
        status: 'COMPLETED',
        side: 'MENTEE',
        mentor: Cast.vivek,
        mentee: Cast.pooja,
        cadence: 'MONTHLY',
        startedAt: DateTime(2026, 6, 2, 10),
        completedAt: DateTime(2026, 9, 30, 10),
        sessions: 4,
        minutes: 240,
      ),
    ];
    sessions = [
      rangeSessionJson(
        's-chetan-today',
        at: designDay(7, 19, 30),
        mentorshipId: 'pair-chetan',
        side: 'MENTEE',
        counterpart: Cast.chetan,
      ),
      rangeSessionJson(
        's-bhavna-3',
        at: designDay(15, 18, 30),
        mentorshipId: 'pair-bhavna',
        side: 'MENTEE',
        counterpart: Cast.bhavna,
      ),
      rangeSessionJson(
        's-chetan-jan',
        at: designDay(4, 19, 30, 1, 2027),
        mentorshipId: 'pair-chetan',
        side: 'MENTEE',
        status: 'REQUESTED',
        awaiting: 'MENTOR',
        counterpart: Cast.chetan,
      ),
      rangeSessionJson(
        's-bhavna-2',
        at: designDay(3, 18, 30),
        mentorshipId: 'pair-bhavna',
        side: 'MENTEE',
        status: 'COMPLETED',
        counterpart: Cast.bhavna,
      ),
      rangeSessionJson(
        's-chetan-nov',
        at: designDay(9, 19, 30, 11),
        mentorshipId: 'pair-chetan',
        side: 'MENTEE',
        status: 'COMPLETED',
        notes: 'Walked through the lease exit options.',
        counterpart: Cast.chetan,
      ),
      rangeSessionJson(
        's-bhavna-1',
        at: designDay(5, 18, 30, 11),
        mentorshipId: 'pair-bhavna',
        side: 'MENTEE',
        status: 'COMPLETED',
        notes: 'Spend cube built.',
        counterpart: Cast.bhavna,
      ),
      rangeSessionJson(
        's-chetan-oct',
        at: designDay(14, 19, 30, 10),
        mentorshipId: 'pair-chetan',
        side: 'MENTEE',
        status: 'COMPLETED',
        notes: 'Set the goals.',
        counterpart: Cast.chetan,
      ),
      // Pooja mentors nobody in the design, but the feed answers both sides: the mentor's row stays off her lists.
      rangeSessionJson(
        's-other-side',
        at: designDay(8, 18),
        mentorshipId: 'pair-other',
        side: 'MENTOR',
        counterpart: Cast.rahul,
      ),
    ];
    bookings = [
      rangeBookingJson(
        'b-chiller',
        purchaseId: 'p-chiller',
        at: designDay(9, 17),
        title: 'Chiller Plant Basics for New FM Leads',
        side: 'MENTEE',
        proposedAt: designDay(11, 18),
        counterpart: Cast.vivek,
        minutes: 45,
      ),
      rangeBookingJson(
        'b-lease',
        purchaseId: 'p-lease',
        at: designDay(11, 17),
        title: 'Lease Abstract Review',
        side: 'MENTEE',
        counterpart: Cast.chetan,
        minutes: 30,
      ),
      rangeBookingJson(
        'b-handover',
        purchaseId: 'p-handover',
        at: designDay(23, 17, 0, 10),
        title: 'Building Handover Checklist Review',
        side: 'MENTEE',
        status: 'CANCELLED',
        counterpart: Cast.vivek,
        minutes: 45,
      ),
    ];
    purchases = [
      boughtJson(
        'p-chiller',
        title: 'Chiller Plant Basics for New FM Leads',
        mentor: Cast.vivek,
        pricePaisa: 149900,
        createdAt: designDay(2, 10),
        paidAt: designDay(2, 10),
        booking: bookingJson(
          id: 'b-chiller',
          at: designDay(9, 17),
          minutes: 45,
          proposedAt: designDay(11, 18),
          proposedBy: 'MENTOR',
          proposedNote: 'A plant shutdown moved to Wednesday.',
        ),
      ),
      boughtJson(
        'p-lease',
        title: 'Lease Abstract Review',
        mentor: Cast.chetan,
        status: 'CONFIRMED',
        pricePaisa: 99900,
        createdAt: designDay(1, 10),
        booking: bookingJson(id: 'b-lease', at: designDay(11, 17), minutes: 30),
        request: sessionRequestJson(
          topic: 'Abstracting the break clauses of a portfolio of leases.',
          scheduledAt: designDay(11, 17),
          minutes: 30,
          listPricePaisa: 99900,
        ),
      ),
      boughtJson(
        'p-energy-seat',
        type: 'GROUP_SESSION',
        title: 'Energy Audits for Mid-Size Offices',
        mentor: Cast.aarav,
        pricePaisa: 49900,
        createdAt: designDay(25, 10, 0, 11),
        paidAt: designDay(25, 10, 0, 11),
        groupSessionId: 'g-energy',
      ),
      boughtJson(
        'p-contract',
        title: 'Contract Renewal Negotiation Basics',
        mentor: Cast.bhavna,
        status: 'ACCEPTED',
        pricePaisa: 99900,
        createdAt: designDay(4, 10),
        request: sessionRequestJson(
          topic: 'Preparing to renegotiate a soft-services contract at renewal.',
          scheduledAt: designDay(10, 18, 30),
          payBy: designDay(9, 9),
          minutes: 30,
          listPricePaisa: 99900,
        ),
      ),
      boughtJson(
        'p-interview',
        title: 'Interview Preparation for FM Roles',
        mentor: Cast.hema,
        status: 'REQUESTED',
        pricePaisa: 129900,
        createdAt: designDay(5, 10),
        request: sessionRequestJson(
          topic: 'Interviews for an integrated FM role.',
          preferredTimes: 'Weekday evenings after 7 PM',
          minutes: 45,
          listPricePaisa: 129900,
        ),
      ),
      boughtJson(
        'p-audit',
        title: 'Vendor Audit Walkthrough',
        mentor: Cast.vivek,
        status: 'DECLINED',
        pricePaisa: 99900,
        createdAt: designDay(20, 10, 0, 11),
        request: sessionRequestJson(
          topic: 'Walking through a vendor audit.',
          declineReason: 'Fully booked until January.',
          listPricePaisa: 99900,
        ),
      ),
      boughtJson(
        'p-tracker',
        type: 'RESOURCE',
        title: 'Portfolio Lease Tracker Template',
        mentor: Cast.chetan,
        status: 'FULFILLED',
        pricePaisa: 49900,
        createdAt: designDay(18, 9, 0, 11),
        paidAt: designDay(18, 9, 0, 11),
        fulfilledAt: designDay(18, 9, 0, 11),
        downloadUrl: '/uploads/lease-tracker.xlsx',
        fileName: 'lease-tracker',
      ),
      boughtJson(
        'p-space',
        type: 'GROUP_SESSION',
        title: 'Space Utilisation Basics',
        mentor: Cast.aarav,
        status: 'FULFILLED',
        pricePaisa: 49900,
        createdAt: designDay(10, 9, 0, 11),
        paidAt: designDay(10, 9, 0, 11),
        fulfilledAt: designDay(14, 12, 0, 11),
        groupSessionId: 'g-space',
      ),
      boughtJson(
        'p-handover',
        title: 'Building Handover Checklist Review',
        mentor: Cast.vivek,
        status: 'REFUNDED',
        pricePaisa: 99900,
        createdAt: designDay(15, 9, 0, 10),
        paidAt: designDay(15, 9, 0, 10),
        refundedAt: designDay(23, 12, 0, 10),
        cancelReason: 'The mentor cancelled because of a plant shutdown.',
        booking: bookingJson(id: 'b-handover', at: designDay(23, 17, 0, 10), status: 'CANCELLED'),
      ),
    ];
    terms = [
      termJson(
        't-bhavna',
        title: 'FM Procurement Essentials',
        counterpart: Cast.bhavna,
        mentorshipId: 'pair-bhavna',
        allowance: 4,
        used: 2,
        totalPaisa: 799900,
        currentPeriodEnd: designDay(31, 23, 0, 1, 2027),
        steps: [
          stepJson(
            'st-1',
            position: 1,
            title: 'Mapping FM Spend by Category',
            sessionId: 's-bhavna-1',
            completedAt: designDay(5, 19, 30, 11),
          ),
          stepJson(
            'st-2',
            position: 2,
            title: 'Scoring Vendor Bids',
            sessionId: 's-bhavna-2',
            completedAt: designDay(3, 19, 30),
          ),
          stepJson('st-3', position: 3, title: 'Writing an SLA Schedule', sessionId: 's-bhavna-3'),
          stepJson('st-4', position: 4, title: 'Negotiating the Renewal', isNext: true),
        ],
      ),
      termJson(
        't-portfolio',
        title: 'Portfolio Strategy Programme',
        status: 'PENDING_MENTOR',
        counterpart: Cast.chetan,
        allowance: 4,
        totalPaisa: 999900,
      ),
    ];
    seats = [
      hostedGroupJson(
        'g-energy',
        occurrences: [
          occurrenceJson('o-energy-1', seq: 1, at: designDay(5, 10), status: 'COMPLETED'),
          occurrenceJson('o-energy-2', seq: 2, at: designDay(12, 10)),
        ],
        pricePaisa: 49900,
        myStatus: 'REGISTERED',
      ),
    ];
    sent = [
      sentRequestJson(
        'req-aarav',
        mentor: Cast.aarav,
        message:
            'I lead soft services for a 1,200-seat campus and want to move into an integrated FM role next year. '
            'I would value your view on energy and vendor management.',
        focusAreas: const ['Facility Management', 'Energy Management', 'Vendor Management'],
        createdAt: designDay(5, 9),
        expiresAt: designDay(26, 10),
      ),
      sentRequestJson(
        'req-bina',
        mentor: Cast.bina,
        status: 'EXPIRED',
        message: 'I want to learn how a branch runs its PPM calendar and its safety audits.',
        createdAt: designDay(12, 9, 0, 10),
        expiresAt: designDay(2, 9, 0, 11),
      ),
    ];
    goals = [
      goalJson2(
        'g-sla',
        mentorshipId: 'pair-bhavna',
        title: 'Write an SLA schedule for our cleaning contract',
        progress: 50,
        targetDate: designDay(15, 10, 0, 1, 2027),
        counterpart: Cast.bhavna,
      ),
      goalJson2(
        'g-lease',
        mentorshipId: 'pair-chetan',
        title: 'Present a three-year lease exit plan to my manager',
        progress: 30,
        targetDate: designDay(28, 10, 0, 2, 2027),
        counterpart: Cast.chetan,
      ),
      goalJson2(
        'g-spend',
        mentorshipId: 'pair-bhavna',
        title: 'Map our FM spend by category',
        status: 'ACHIEVED',
        progress: 100,
        achievedAt: designDay(5, 20, 0, 11),
        counterpart: Cast.bhavna,
      ),
      // A goal Pooja agreed as somebody's mentor: the other side's.
      goalJson2('g-mentor-side', mentorshipId: 'pair-other', title: 'Run a vendor review', counterpart: Cast.rahul),
    ];
    recommended = [
      {
        'id': Cast.hema.mentorProfileId,
        'user': castPerson(Cast.hema),
        'headline': Cast.hema.headline,
        'matchScore': 88,
      },
      {
        'id': Cast.rahul.mentorProfileId,
        'user': castPerson(Cast.rahul),
        'headline': Cast.rahul.headline,
        'matchScore': 74,
      },
    ];
    saved = [
      for (final m in [Cast.hema, Cast.rahul, Cast.aarav])
        {
          'id': m.mentorProfileId,
          'user': castPerson(m),
          'headline': m.headline,
          'rating': 4.7,
          'ratingCount': 9,
          'openSlots': 2,
          'city': m.city,
        },
    ];
    certificates = [
      {
        'id': 'cert-1',
        'certificateId': 'ICR-MENTEE-2026-POOJAP',
        'kind': 'MENTEE',
        'title': 'Mentoring Certificate',
        'counterpartName': 'Vivek Vendor',
        'sessionsCount': 4,
        'hours': 4,
        'issuedAt': iso(designDay(30, 10, 0, 9)),
        'mentorshipId': 'pair-vivek-done',
      },
    ];
  }

  /// The gateway is the real one (PayU's form comes back) or simulated (the API completes a payment itself).
  final bool live;

  List<Map<String, Object?>> pairings = [];
  List<Map<String, Object?>> sessions = [];
  List<Map<String, Object?>> bookings = [];
  List<Map<String, Object?>> purchases = [];
  List<Map<String, Object?>> terms = [];
  List<Map<String, Object?>> seats = [];
  List<Map<String, Object?>> enrolments = [];
  List<Map<String, Object?>> sent = [];
  List<Map<String, Object?>> goals = [];
  List<Map<String, Object?>> recommended = [];
  List<Map<String, Object?>> saved = [];
  List<Map<String, Object?>> certificates = [];
  List<Map<String, Object?>> concerns = [];
  Map<String, Object?> quota = {
    'tier': 'FREE',
    'capabilities': <String, Object?>{},
    'pendingRequests': 1,
    'pendingRequestLimit': 3,
    'activeMentorships': 2,
    'activeMentorshipLimit': null,
    'canRequest': true,
  };
  Map<String, Object?>? intent = {
    'careerStage': 'MID_CAREER',
    'focusAreas': ['Facility Management', 'Energy Management', 'Vendor Management'],
    'goalSummary':
        'Move from soft services into an integrated FM role, with energy and vendor management on my record.',
    'preferredModes': ['VIDEO'],
    'cadence': 'MONTHLY',
    'timezone': 'Asia/Kolkata',
    'discoverable': true,
    'targetCertification': null,
  };
  String? phone = '+919800000001';
  Map<String, Object?> discounts = {
    'services': {'bps': 0, 'planName': null},
    'plans': {'bps': 0, 'planName': null},
    'sessionCredits': null,
  };

  /// The summary My Mentoring reads first: Pooja is mentored and mentors nobody.
  Map<String, Object?> get summary {
    final mentors = pairings.where((p) => p['status'] == 'ACTIVE' || p['status'] == 'PAUSED').length;
    return {
      'activeAsMentor': 0,
      'activeAsMentee': mentors,
      'activeTotal': mentors,
      'pendingIncoming': 0,
      'pendingOutgoing': sent.where((r) => r['status'] == 'PENDING').length,
      'isMentor': false,
      'mentorStatus': null,
      'menteesHelped': 0,
    };
  }

  Map<String, Object?> purchase(String id) => purchases.firstWhere((p) => p['id'] == id);
  Map<String, Object?> term(String id) => terms.firstWhere((t) => t['id'] == id);

  // --- the API's purchase scopes ------------------------------------------------------------------------------------

  /// A 1:1 asked for and neither booked nor paid (`unbookedRequestWhere`).
  static bool isRequest(Map<String, Object?> p) => p['request'] != null && p['paidAt'] == null && p['booking'] == null;

  /// Still open, as the API's `openPurchaseWhere` says: paid; a 1:1 asked for and not settled; a late answer waiting
  /// on the buyer; a written consultation that lapsed unanswered and is still inside the late-answer window (7 days,
  /// `LATE_ANSWER_WINDOW_DAYS`); and anything with a problem report still open (unless refunded).
  static bool isOpen(Map<String, Object?> p) {
    final status = p['status'];
    if (status == 'PAID' || status == 'REQUESTED' || status == 'ACCEPTED' || status == 'CONFIRMED') return true;
    if (status == 'PENDING_PAYMENT' && p['request'] != null) return true;
    if (status == 'REFUND_DUE' && p['answeredAt'] != null && p['lateAnswerDecision'] == null) return true;
    final deadline = p['slaDeadlineAt'] as String?;
    if (status == 'REFUND_DUE' &&
        p['type'] == 'QUERY' &&
        p['answeredAt'] == null &&
        deadline != null &&
        !DateTime.parse(deadline).isBefore(designNow.subtract(const Duration(days: 7)))) {
      return true;
    }
    return p['issueReportedAt'] != null && p['issueResolvedAt'] == null && status != 'REFUNDED';
  }

  Map<String, Object?> purchasesPage(Map<String, dynamic> q) {
    final scope = q['scope'] as String? ?? 'all';
    final requests = q['requests'] as String?;
    final rows = [
      for (final p in purchases)
        if (p['status'] != 'EXPIRED')
          if (scope != 'open' || isOpen(p))
            if (scope != 'closed' || !isOpen(p))
              if (requests != 'only' || isRequest(p))
                if (requests != 'exclude' || !isRequest(p)) p,
    ]..sort((a, b) => (b['createdAt']! as String).compareTo(a['createdAt']! as String));
    final page = (q['page'] as int?) ?? 1;
    final limit = (q['limit'] as int?) ?? 50;
    final from = (page - 1) * limit;
    final slice = rows.skip(from).take(limit).toList();
    return pageOf(slice, page: page, limit: limit, hasNext: from + limit < rows.length, total: rows.length);
  }

  List<Map<String, Object?>> inWindow(List<Map<String, Object?>> rows, Map<String, dynamic> q) {
    final from = DateTime.parse(q['from'] as String);
    final to = DateTime.parse(q['to'] as String);
    return [
      for (final r in rows)
        if (!DateTime.parse(r['scheduledAt']! as String).isBefore(from) &&
            DateTime.parse(r['scheduledAt']! as String).isBefore(to))
          r,
    ];
  }

  // --- routes -------------------------------------------------------------------------------------------------------

  Map<String, Reply> routes() => {
    'GET /mentorship/summary': (_) => summary,
    'GET /mentorship/mine': (_) => pageOf(pairings, limit: 50),
    'GET /mentorship/requests/mine': (_) => pageOf(sent, limit: 50),
    'GET /mentorship/mentees/me/access': (_) => quota,
    'GET /mentor-plans/subscriptions/mine': (_) => terms,
    'GET /mentorship/group-sessions/mine/upcoming': (_) => seats,
    'GET /mentorship/programmes/mine': (_) => enrolments,
    'GET /mentor-services/purchases/mine': (o) => purchasesPage(o.queryParameters),
    'GET /mentorship/sessions': (o) => inWindow(sessions, o.queryParameters),
    'GET /mentor-services/bookings/range': (o) => inWindow(bookings, o.queryParameters),
    'GET /mentorship/mentors/recommended': (_) => recommended,
    'GET /mentorship/mentors/saved': (_) => pageOf(saved, limit: 50),
    'GET /mentorship/mine/certificates': (_) => certificates,
    'GET /mentorship/concerns/mine': (_) => concerns,
    'GET /mentorship/goals/mine': (_) => goals,
    'GET /mentorship/mentees/me': (_) => intent ?? <String, Object?>{},
    'GET /mentorship/mentors/facets': (_) => {
      'competencies': [
        for (final label in ['Facility Management', 'Energy Management', 'Vendor Management', 'Space Planning'])
          {'label': label, 'count': 3},
      ],
    },
    'GET /users/me/profile': (_) => {
      'user': {'id': Cast.pooja.id, 'phone': phone},
    },
    'GET /payments/mode': (_) => {'mode': live ? 'live' : 'simulated', 'configured': true},
    'GET /mentor-services/member-discounts': (_) => discounts,
    'GET /mentorship/mentors/mp-vivek/slots': (_) => {
      'slots': [iso(designDay(10, 18)), iso(designDay(10, 19))],
    },
    'GET /mentorship/mentors/mp-vivek': (_) => {
      'id': 'mp-vivek',
      'preferredModes': ['VIDEO'],
    },
    'GET http://api.test/uploads/lease-tracker.xlsx': (_) => [80, 75, 3, 4],
    'PUT /mentorship/mentees/me': (o) {
      intent = {...?intent, ...(o.data as Map<String, dynamic>)};
      return intent!;
    },
  };

  /// What a write to each purchase, term, request and session does to the next read.
  Map<String, Reply> writes() {
    final out = <String, Reply>{};
    for (final p in purchases) {
      final id = p['id']! as String;
      String path(String tail) => '/mentor-services/purchases/$id$tail';
      out['GET ${path('')}'] = (_) => purchase(id);
      out['POST ${path('/withdraw')}'] = (_) {
        purchase(id)['status'] = 'CANCELLED';
        return {'ok': true};
      };
      out['POST ${path('/accept-time')}'] = (o) {
        final row = purchase(id);
        final req = row['request']! as Map<String, Object?>;
        final body = o.data as Map<String, dynamic>;
        final free = (req['listPricePaisa']! as int) == 0 || body['useCredit'] == true;
        row['status'] = free ? 'PAID' : 'CONFIRMED';
        if (free) row['paidAt'] = iso(designNow);
        row['booking'] = bookingJson(id: 'bk-$id', at: DateTime.parse(req['scheduledAt']! as String));
        return {'ok': true};
      };
      out['POST ${path('/decline-time')}'] = (o) {
        final row = purchase(id);
        row['status'] = 'REQUESTED';
        final req = row['request']! as Map<String, Object?>;
        row['request'] = {
          ...req,
          'scheduledAt': null,
          'timeDeclineNote': (o.data as Map<String, dynamic>)['note'],
          'timeDeclineCount': (req['timeDeclineCount']! as int) + 1,
        };
        return {'ok': true};
      };
      out['POST ${path('/pay')}'] = (o) {
        if (live) {
          return {
            'devActivated': false,
            'action': 'https://test.payu.in/_payment',
            'fields': {'txnid': id},
          };
        }
        purchase(id)
          ..['status'] = 'PAID'
          ..['paidAt'] = iso(designNow);
        return {'devActivated': true, 'purchaseId': id};
      };
      out['POST ${path('/cancel')}'] = (o) {
        purchase(id)
          ..['status'] = 'CANCELLED'
          ..['cancelReason'] = (o.data as Map<String, dynamic>)['reason'];
        return {'ok': true};
      };
      out['POST ${path('/reschedule')}'] = (o) {
        final body = o.data as Map<String, dynamic>;
        final b = purchase(id)['booking']! as Map<String, Object?>;
        b['proposedScheduledAt'] = body['scheduledAt'];
        b['proposedBy'] = 'BUYER';
        b['proposedAt'] = iso(designNow);
        b['proposedNote'] = body['note'];
        return {'ok': true};
      };
      out['POST ${path('/reschedule/accept')}'] = (_) {
        final b = purchase(id)['booking']! as Map<String, Object?>;
        b['scheduledAt'] = b['proposedScheduledAt'];
        b['proposedScheduledAt'] = null;
        b['proposedAt'] = null;
        b['proposedBy'] = null;
        return {'ok': true};
      };
      out['POST ${path('/reschedule/decline')}'] = (_) {
        final b = purchase(id)['booking']! as Map<String, Object?>;
        b['proposedScheduledAt'] = null;
        b['proposedAt'] = null;
        b['proposedBy'] = null;
        return {'ok': true};
      };
      out['POST ${path('/review')}'] = (_) {
        purchase(id)['hasReview'] = true;
        return {'ok': true};
      };
      // A report keeps the purchase open until it is withdrawn or resolved (`openPurchaseWhere`).
      out['POST ${path('/report-issue')}'] = (o) {
        purchase(id)
          ..['issueReportedAt'] = iso(designNow)
          ..['issueNote'] = (o.data as Map<String, dynamic>)['note']
          ..['issueResponseNote'] = null
          ..['issueResolvedAt'] = null;
        return {'status': 'reported'};
      };
      out['POST ${path('/withdraw-issue')}'] = (_) {
        purchase(id)
          ..['issueResolvedAt'] = iso(designNow)
          ..['issueResolvedBy'] = 'BUYER';
        return {'ok': true};
      };
      // ACCEPT settles the late answer as an on-time delivery; REFUND leaves the refund due, for ICR.
      out['POST ${path('/late-answer')}'] = (o) {
        final accept = (o.data as Map<String, dynamic>)['decision'] == 'ACCEPT';
        final row = purchase(id);
        row['lateAnswerDecision'] = accept ? 'ACCEPTED' : 'REFUND';
        if (accept) {
          row
            ..['status'] = 'FULFILLED'
            ..['fulfilledAt'] = iso(designNow)
            ..['cancelReason'] = null;
        }
        return row;
      };
      out['POST ${path('/conversation')}'] = (_) => {'conversationId': 'conv-$id'};
    }
    for (final t in terms) {
      final id = t['id']! as String;
      out['POST /mentor-plans/subscriptions/$id/cancel'] = (_) {
        final row = term(id);
        if (row['kind'] == 'RECURRING') {
          row['cancelAtPeriodEnd'] = true;
        } else {
          terms = [
            for (final x in terms)
              if (x['id'] != id) x,
          ];
        }
        return {'ok': true};
      };
      out['POST /mentor-plans/subscriptions/$id/pay'] = (_) {
        term(id)['status'] = 'ACTIVE';
        return {'devActivated': true, 'subscriptionId': id};
      };
    }
    for (final r in sent) {
      final id = r['id']! as String;
      out['POST /mentorship/requests/$id/withdraw'] = (_) {
        sent = [
          for (final x in sent)
            if (x['id'] == id) {...x, 'status': 'WITHDRAWN'} else x,
        ];
        quota = {...quota, 'pendingRequests': 0};
        return {'ok': true};
      };
    }
    for (final s in sessions) {
      final id = s['id']! as String;
      final pairing = s['mentorshipId']! as String;
      out['POST /mentorship/$pairing/sessions/$id/cancel'] = (o) {
        s['status'] = 'CANCELLED';
        s['cancelReason'] = (o.data as Map<String, dynamic>?)?['reason'];
        return {'ok': true};
      };
    }
    for (final g in seats) {
      final id = g['id']! as String;
      out['DELETE /mentorship/group-sessions/$id/register'] = (_) {
        seats = [
          for (final x in seats)
            if (x['id'] != id) x,
        ];
        return {'ok': true};
      };
    }
    for (final e in enrolments) {
      final id = e['id']! as String;
      out['POST /mentorship/programmes/enrolments/$id/withdraw'] = (_) {
        enrolments = [
          for (final x in enrolments)
            if (x['id'] == id) {...x, 'status': 'WITHDRAWN'} else x,
        ];
        return {'ok': true};
      };
    }
    for (final p in pairings) {
      final id = p['id']! as String;
      out['POST /mentorship/$id/conversation'] = (_) => {'conversationId': 'conv-$id'};
      out['GET /mentorship/$id'] = (_) => pairings.firstWhere((x) => x['id'] == id);
      out['GET /mentorship/$id/sessions'] = (_) => [
        for (final s in sessions)
          if (s['mentorshipId'] == id) s,
      ];
      out['GET /mentorship/$id/goals'] = (_) => [
        for (final g in goals)
          if (g['mentorshipId'] == id) g,
      ];
      out['GET /mentorship/$id/tasks'] = (_) => const <Object>[];
    }
    return out;
  }

  FakeApi api({Map<String, Reply> extra = const {}}) => FakeApi({...routes(), ...writes(), ...extra});

  /// A written consultation Vivek answered after its deadline (not in the design's drawn rows): the refund became due
  /// on 4 Dec, his answer came on 5 Dec, and Pooja decides by 10 Dec whether to keep the answer or the refund. The
  /// API keeps it open (`openPurchaseWhere`) until she does.
  static Map<String, Object?> lateAnswerJson(String id, {String? decision}) => {
    ...boughtJson(
      id,
      type: 'QUERY',
      title: 'Cooling Tower Water Treatment Question',
      mentor: Cast.vivek,
      status: 'REFUND_DUE',
      pricePaisa: 79900,
      createdAt: designDay(1, 9),
      paidAt: designDay(1, 9),
      cancelReason: 'The mentor did not answer by the deadline.',
    ),
    'slaDeadlineAt': iso(designDay(4, 9)),
    'answeredAt': iso(designDay(5, 18)),
    'lateAnswerDecisionDueAt': iso(designDay(10, 18)),
    'lateAnswerDecision': decision,
  };

  /// A cohort place Pooja applied for (not in the design's drawn rows).
  static Map<String, Object?> enrolmentJson(String id, {String status = 'APPLIED', String role = 'MENTEE'}) => {
    'id': id,
    'programId': 'prog-circle',
    'role': role,
    'status': status,
    'createdAt': iso(designDay(1, 10)),
    'decidedAt': null,
    'motivation': 'A steadier rhythm of mentoring.',
    'decisionNote': null,
    'program': {
      'id': 'prog-circle',
      'slug': 'soft-services-circle',
      'name': 'Soft Services Leaders Circle',
      'summary': 'Twelve weeks with peers who run soft services.',
      'coverUrl': null,
      'status': 'OPEN',
      'organiser': castPerson(Cast.aarav, card: true),
      'focusAreas': const <String>[],
      'competencies': const <String>[],
      'enrolmentCount': 4,
      'createdAt': iso(designDay(1, 10, 0, 11)),
    },
  };
}

/// A purchase the API maps, for the pure tests.
ServicePurchase boughtOf(Map<String, Object?> json) => repoOf(FakeApi({})).purchaseFrom(json);

/// Pooja as her session says she is: a member who mentors nobody.
const poojaSession = SessionUser(
  id: 'u-pooja',
  email: 'pooja@example.test',
  firstName: 'Pooja',
  lastName: 'Professional',
  role: 'PROFESSIONAL',
);

/// My Mentoring on Mentoring Sessions (owner, 10 Dec 2026: the side is a tab of the one page), signed in as Pooja, on
/// the design's clock: on [tab], or on the tab that lists the purchase [focus] with its row rung.
Widget menteeSessionsPage(FakeApi api, LinkRecorder rec, {MenteeTab? tab, String? focus, Key? key}) => MyMentoringPage(
  key: key,
  place: HubPlace(tab: HubTab.purchases, menteeSub: tab, purchaseId: focus),
  repository: MentorDeskRepository(api: api.client()),
  links: rec.links,
  now: () => designNow,
  user: poojaSession,
);
