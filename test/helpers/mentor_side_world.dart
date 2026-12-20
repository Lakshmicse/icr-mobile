/// The design world of My Mentor Engagements (SCR §02 to §06, the approved PNGs 02 to 06): Aarav Khanna mentors Rahul
/// (free), Bina (an ongoing plan), Vivek (a programme) and Hema (paused); Hema asked to move a call, Bina asked for a
/// 1:1, Pooja asked to be mentored; Aarav set Vivek a time and accepted Rahul's programme, which waits for payment; he
/// hosts a two-day group session; three sales closed; four open goals and one achieved. Aarav is mentored too (by
/// Bhavna, on the other side), so the feeds carry rows of both sides and the side filter is exercised.
///
/// Built on `mentoring_cast.dart`. Only ICR's local test personas and invented facility-management content.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'mentoring_cast.dart';

export 'mentoring_cast.dart';

// --- the people's pairings ---------------------------------------------------------------------------------------------

Map<String, Object?> _pairing(
  String id,
  CastMember mentee, {
  String status = 'ACTIVE',
  String cadence = 'MONTHLY',
  required DateTime startedAt,
  int sessions = 0,
  int minutes = 0,
  DateTime? completedAt,
}) => pairingJson2(
  id,
  mentee: mentee,
  status: status,
  cadence: cadence,
  startedAt: startedAt,
  sessions: sessions,
  minutes: minutes,
  completedAt: completedAt,
);

/// What the API holds for Aarav. A test changes a list to change what the next read answers.
class MentorWorld {
  MentorWorld();

  // Requests to be mentored: Pooja's, waiting; three answered.
  List<Map<String, Object?>> incoming = [
    incomingRequestJson(
      'req-pooja',
      message:
          'I lead soft services for a 1,200-seat campus and want to move into an integrated FM role next year. '
          'I would value your view on energy and vendor management.',
      createdAt: designDay(5, 9),
      expiresAt: designDay(26, 10),
    ),
    incomingRequestJson(
      'req-rahul',
      status: 'ACCEPTED',
      mentee: Cast.rahul,
      message: 'I want to learn how to run a vendor review for soft services on my own.',
      focusAreas: const ['Vendor Management'],
      careerStage: 'EARLY_CAREER',
      createdAt: DateTime(2026, 9, 10, 10),
      respondedAt: DateTime(2026, 9, 14, 10),
      responseNote: 'Happy to help. Bring your last vendor scorecard.',
    ),
    incomingRequestJson(
      'req-hema',
      status: 'ACCEPTED',
      mentee: Cast.hema,
      message: 'I would like help preparing for an FM credential exam alongside a data centre role.',
      focusAreas: const ['Critical Environments'],
      careerStage: 'MID_CAREER',
      createdAt: DateTime(2026, 9, 28, 10),
      respondedAt: DateTime(2026, 10, 2, 10),
    ),
    incomingRequestJson(
      'req-chetan',
      status: 'DECLINED',
      mentee: Cast.chetan,
      message: 'I am looking for help with portfolio space planning across three cities.',
      focusAreas: const ['Space Planning'],
      careerStage: 'SENIOR',
      createdAt: DateTime(2026, 11, 20, 10),
      respondedAt: DateTime(2026, 11, 22, 10),
      responseNote: 'My mentoring places are full until January.',
    ),
  ];

  // The open sales: Hema's move, Bina's session request, the time held for Vivek.
  List<Map<String, Object?>> sold = [
    purchaseJson(
      'p-roster',
      title: '24x7 Shift Roster Review',
      buyer: Cast.hema,
      paidAt: designDay(1, 10),
      createdAt: designDay(1, 9),
      netPaisa: 119920,
      booking: bookingJson(
        id: 'bk-roster',
        at: designDay(9, 16),
        proposedAt: designDay(11, 17),
        proposedBy: 'BUYER',
        proposedNote: 'Our data hall cutover moved to Wednesday.',
      ),
    ),
    purchaseJson(
      'p-lease',
      title: 'Lease Exit Dilapidations Checklist',
      status: 'REQUESTED',
      pricePaisa: 199900,
      buyer: Cast.bina,
      createdAt: designDay(6, 13),
      request: sessionRequestJson(
        topic:
            'Our Pune branch lease ends in March. I need a checklist for the dilapidations survey and the landlord '
            'walk-through.',
        preferredTimes: 'Mon 14 Dec or Wed 16 Dec, after 6 PM',
        minutes: 60,
        listPricePaisa: 199900,
      ),
    ),
    purchaseJson(
      'p-chiller',
      status: 'ACCEPTED',
      buyer: Cast.vivek,
      createdAt: designDay(4, 10),
      request: sessionRequestJson(
        topic: 'A review of our chiller plant efficiency before the summer peak.',
        minutes: 45,
        scheduledAt: designDay(10, 19),
        payBy: designDay(9, 9),
        listPricePaisa: 149900,
      ),
    ),
  ];

  // The sales that closed, newest first.
  List<Map<String, Object?>> closed = [
    purchaseJson(
      'p-scorecard',
      title: 'Vendor Scorecard Design',
      status: 'FULFILLED',
      buyer: Cast.hema,
      createdAt: DateTime(2026, 11, 15, 10),
      paidAt: DateTime(2026, 11, 15, 10),
      fulfilledAt: DateTime(2026, 11, 20, 18),
      booking: bookingJson(id: 'bk-scorecard', at: DateTime(2026, 11, 20, 17), status: 'COMPLETED'),
    ),
    purchaseJson(
      'p-kpi',
      type: 'RESOURCE',
      title: 'FM Contract KPI Templates',
      status: 'FULFILLED',
      pricePaisa: 49900,
      buyer: Cast.rahul,
      createdAt: DateTime(2026, 11, 12, 10),
      paidAt: DateTime(2026, 11, 12, 10),
      fulfilledAt: DateTime(2026, 11, 12, 10),
    ),
    purchaseJson(
      'p-water',
      title: 'Water Treatment Contract Review',
      status: 'REFUNDED',
      buyer: Cast.vivek,
      createdAt: DateTime(2026, 10, 20, 10),
      paidAt: DateTime(2026, 10, 20, 10),
      refundedAt: DateTime(2026, 10, 26, 10),
      cancelReason: 'The call clashed with a plant shutdown.',
      booking: bookingJson(id: 'bk-water', at: DateTime(2026, 10, 24, 17), status: 'CANCELLED'),
    ),
  ];

  // The terms sold: Rahul's programme waiting for payment, Bina's plan, Vivek's programme, Chetan's plan that ended.
  List<Map<String, Object?>> terms = [
    termJson(
      't-fasttrack',
      title: 'Facility Manager Fast Track',
      status: 'PENDING_PAYMENT',
      counterpart: Cast.rahul,
      createdAt: designDay(2, 10),
      decidedAt: designDay(4, 11),
    ),
    termJson(
      't-bina',
      title: 'Monthly Mentoring Plan',
      kind: 'RECURRING',
      totalPaisa: 250000,
      counterpart: Cast.bina,
      mentorshipId: 'pair-bina',
      allowance: 2,
      used: 1,
      currentPeriodEnd: DateTime(2026, 12, 31, 18),
      createdAt: DateTime(2026, 12, 1, 10),
    ),
    termJson(
      't-vivek',
      counterpart: Cast.vivek,
      mentorshipId: 'pair-vivek',
      allowance: 6,
      used: 3,
      currentPeriodEnd: DateTime(2027, 2, 15, 18),
      createdAt: DateTime(2026, 10, 20, 10),
      steps: [
        stepJson(
          'st-1',
          position: 1,
          title: 'Chiller Plant Walkdown',
          sessionId: 's-v1',
          completedAt: DateTime(2026, 10, 27),
        ),
        stepJson(
          'st-2',
          position: 2,
          title: 'Refrigerant and Oil Analysis',
          sessionId: 's-v2',
          completedAt: DateTime(2026, 11, 3),
        ),
        stepJson(
          'st-3',
          position: 3,
          title: 'Cooling Tower Maintenance',
          sessionId: 's-v3',
          completedAt: DateTime(2026, 11, 17),
        ),
        stepJson('st-4', position: 4, title: 'Condenser Water Treatment', sessionId: 's-vivek-4'),
        stepJson('st-5', position: 5, title: 'Part-Load Efficiency Tuning', isNext: true),
        stepJson('st-6', position: 6, title: 'Building the Annual Maintenance Plan'),
      ],
    ),
    termJson(
      't-chetan',
      title: 'Monthly Mentoring Plan',
      kind: 'RECURRING',
      status: 'EXPIRED',
      totalPaisa: 250000,
      counterpart: Cast.chetan,
      mentorshipId: 'pair-chetan-plan',
      allowance: 2,
      used: 2,
      currentPeriodEnd: DateTime(2026, 8, 31, 18),
      createdAt: DateTime(2026, 8, 1, 10),
    ),
  ];

  // The live mentees.
  List<Map<String, Object?>> roster = [
    _pairing(
      'pair-rahul',
      Cast.rahul,
      cadence: 'FORTNIGHTLY',
      startedAt: DateTime(2026, 9, 14, 10),
      sessions: 5,
      minutes: 300,
    ),
    _pairing('pair-bina', Cast.bina, startedAt: DateTime(2026, 10, 1, 10), sessions: 3, minutes: 180),
    _pairing(
      'pair-vivek',
      Cast.vivek,
      cadence: 'WEEKLY',
      startedAt: DateTime(2026, 10, 20, 10),
      sessions: 3,
      minutes: 180,
    ),
    _pairing('pair-hema', Cast.hema, status: 'PAUSED', startedAt: DateTime(2026, 10, 2, 10), sessions: 2, minutes: 90),
  ];

  /// Every pairing, either side: the live ones, the finished ones, and Aarav's own with his mentor.
  List<Map<String, Object?>> get pairings => [
    ...roster,
    _pairing(
      'pair-chetan-free',
      Cast.chetan,
      status: 'COMPLETED',
      startedAt: DateTime(2026, 4, 1, 10),
      sessions: 6,
      minutes: 360,
      completedAt: DateTime(2026, 9, 30, 10),
    ),
    _pairing(
      'pair-chetan-plan',
      Cast.chetan,
      status: 'ENDED_EARLY',
      startedAt: DateTime(2026, 8, 1, 10),
      sessions: 2,
      minutes: 120,
      completedAt: DateTime(2026, 8, 31, 10),
    ),
    _pairing(
      'pair-pooja-old',
      Cast.pooja,
      status: 'COMPLETED',
      startedAt: DateTime(2026, 3, 1, 10),
      sessions: 4,
      minutes: 240,
      completedAt: DateTime(2026, 7, 15, 10),
    ),
    pairingJson2('pair-aarav-own', side: 'MENTEE', mentor: Cast.bhavna, mentee: Cast.aarav),
  ];

  // Sessions of both sides, the API's `side` on each.
  List<Map<String, Object?>> sessions = [
    rangeSessionJson('s-rahul-1', at: designDay(7, 18), mentorshipId: 'pair-rahul'),
    rangeSessionJson('s-bina-15', at: designDay(15, 18), mentorshipId: 'pair-bina', counterpart: Cast.bina),
    rangeSessionJson('s-vivek-4', at: designDay(17, 18, 30), mentorshipId: 'pair-vivek', counterpart: Cast.vivek),
    rangeSessionJson('s-rahul-2', at: designDay(21, 18), mentorshipId: 'pair-rahul'),
    rangeSessionJson(
      's-bina-3',
      at: designDay(3, 18),
      status: 'COMPLETED',
      mentorshipId: 'pair-bina',
      counterpart: Cast.bina,
    ),
    rangeSessionJson(
      's-rahul-nov23',
      at: designDay(23, 18, 0, 11),
      status: 'COMPLETED',
      mentorshipId: 'pair-rahul',
      notes: 'Reviewed the vendor scorecard draft.',
    ),
    rangeSessionJson(
      's-v3',
      at: designDay(17, 18, 30, 11),
      status: 'COMPLETED',
      mentorshipId: 'pair-vivek',
      counterpart: Cast.vivek,
      notes: 'Cooling tower logbook agreed.',
    ),
    rangeSessionJson('s-rahul-nov9', at: designDay(9, 18, 0, 11), status: 'CANCELLED', mentorshipId: 'pair-rahul'),
    rangeSessionJson(
      's-hema-oct15',
      at: designDay(15, 17, 0, 10),
      status: 'COMPLETED',
      mentorshipId: 'pair-hema',
      counterpart: Cast.hema,
      minutes: 45,
      notes: 'Exam plan set.',
    ),
    rangeSessionJson(
      's-hema-oct29',
      at: designDay(29, 17, 0, 10),
      status: 'COMPLETED',
      mentorshipId: 'pair-hema',
      counterpart: Cast.hema,
      minutes: 45,
      notes: 'Practice questions reviewed.',
    ),
    // Aarav's own session with his mentor: the other side, never on this screen.
    rangeSessionJson(
      's-aarav-own',
      at: designDay(7, 19, 30),
      side: 'MENTEE',
      mentorshipId: 'pair-aarav-own',
      counterpart: Cast.bhavna,
    ),
  ];

  // Paid calls of both sides.
  List<Map<String, Object?>> bookings = [
    rangeBookingJson(
      'b-roster',
      purchaseId: 'p-roster',
      at: designDay(9, 16),
      title: '24x7 Shift Roster Review',
      proposedAt: designDay(11, 17),
      counterpart: Cast.hema,
    ),
    rangeBookingJson(
      'b-scorecard',
      purchaseId: 'p-scorecard',
      at: DateTime(2026, 11, 20, 17),
      title: 'Vendor Scorecard Design',
      status: 'COMPLETED',
      counterpart: Cast.hema,
    ),
    rangeBookingJson(
      'b-water',
      purchaseId: 'p-water',
      at: DateTime(2026, 10, 24, 17),
      title: 'Water Treatment Contract Review',
      status: 'CANCELLED',
    ),
    // A call Aarav bought from his own mentor: the other side.
    rangeBookingJson(
      'b-aarav-bought',
      purchaseId: 'p-aarav-bought',
      at: designDay(8, 17),
      title: 'Lease Abstract Review',
      side: 'MENTEE',
      counterpart: Cast.bhavna,
    ),
  ];

  // The group sessions Aarav hosts.
  List<Map<String, Object?>> hosted = [
    hostedGroupJson(
      'g-energy',
      pricePaisa: 49900,
      occurrences: [
        occurrenceJson('o-energy-1', seq: 1, at: designDay(5, 10), status: 'COMPLETED'),
        occurrenceJson('o-energy-2', seq: 2, at: designDay(12, 10)),
      ],
    ),
    hostedGroupJson(
      'g-space',
      title: 'Space Utilisation Basics',
      status: 'COMPLETED',
      capacity: 25,
      seatsTaken: 18,
      occurrences: [occurrenceJson('o-space-1', seq: 1, at: designDay(14, 10, 0, 11), status: 'COMPLETED')],
    ),
  ];

  // Goals of both sides: four open with the mentees, one achieved, and Aarav's own with his mentor.
  List<Map<String, Object?>> goals = [
    goalJson2('goal-1', mentorshipId: 'pair-rahul', progress: 80, targetDate: DateTime(2027, 1, 15)),
    goalJson2(
      'goal-2',
      mentorshipId: 'pair-bina',
      title: 'Build a 12-month PPM calendar for our three-tower campus',
      progress: 60,
      targetDate: DateTime(2027, 1, 31),
      counterpart: Cast.bina,
    ),
    goalJson2(
      'goal-3',
      mentorshipId: 'pair-vivek',
      title: 'Cut chiller plant energy use per TR by 8%',
      progress: 35,
      targetDate: DateTime(2027, 3, 31),
      counterpart: Cast.vivek,
    ),
    goalJson2(
      'goal-4',
      mentorshipId: 'pair-hema',
      title: 'Prepare for an FM credential exam',
      progress: 20,
      targetDate: DateTime(2027, 4, 30),
      counterpart: Cast.hema,
    ),
    goalJson2(
      'goal-5',
      mentorshipId: 'pair-rahul',
      title: 'Draft a business case for occupancy sensors',
      status: 'ACHIEVED',
      progress: 100,
      achievedAt: DateTime(2026, 11, 20, 10),
    ),
    goalJson2(
      'goal-own',
      mentorshipId: 'pair-aarav-own',
      title: 'Publish a net-zero roadmap for the portfolio',
      progress: 50,
      targetDate: DateTime(2027, 6, 30),
      counterpart: Cast.bhavna,
    ),
  ];

  List<Map<String, Object?>> certificates = [
    _certificate('cert-chetan', 'Chetan CompanyAdmin', 'pair-chetan-free'),
    _certificate('cert-pooja', 'Pooja Professional', 'pair-pooja-old'),
  ];

  List<Map<String, Object?>> concerns = [];

  /// The mentor profile's state: APPROVED, PAUSED, DRAFT, PENDING, REJECTED.
  String profileStatus = 'APPROVED';

  /// What Aarav bought as a mentee (`purchases/mine?side=BUYER`): nothing, by default.
  List<Map<String, Object?>> bought = [];

  /// The cohorts Aarav runs (`programmes/organising`): none, by default.
  List<Map<String, Object?>> organising = [];

  /// The summary My Mentoring reads first: Aarav mentors his live mentees and is mentored by Bhavna.
  Map<String, Object?> get summary => {
    'activeAsMentor': roster.where((p) => p['status'] == 'ACTIVE' || p['status'] == 'PAUSED').length,
    'activeAsMentee': 1,
    'activeTotal': roster.length + 1,
    'pendingIncoming': incoming.where((r) => r['status'] == 'PENDING').length,
    'pendingOutgoing': 0,
    'isMentor': true,
    'mentorStatus': profileStatus,
    'menteesHelped': 14,
  };

  static Map<String, Object?> _certificate(String id, String counterpart, String mentorshipId) => {
    'id': id,
    'certificateId': 'ICR-MENTOR-2026-${id.toUpperCase()}',
    'kind': 'MENTOR',
    'title': 'Awarded for mentoring',
    'counterpartName': counterpart,
    'programName': null,
    'sessionsCount': 4,
    'hours': 4.0,
    'goalsAchieved': 1,
    'issuedAt': iso(DateTime(2026, 9, 30, 10)),
    'completedAt': iso(DateTime(2026, 9, 30, 10)),
    'mentorshipId': mentorshipId,
    'programId': null,
  };

  /// A page of the closed sales, as `purchases/mine?scope=closed` answers it.
  Map<String, Object?> closedPage(int page, int limit) {
    final from = (page - 1) * limit;
    final rows = closed.skip(from).take(limit).toList();
    return pageOf(rows, page: page, limit: limit, hasNext: from + rows.length < closed.length, total: closed.length);
  }

  /// The reads the screen makes, answered from what the world holds.
  Map<String, Reply> get routes => {
    'GET /mentorship/mentors/me/dashboard': (_) => {
      'hasProfile': true,
      'profile': {
        'id': Cast.aarav.mentorProfileId,
        'status': profileStatus,
        'headline': Cast.aarav.headline,
        'discoverable': true,
        'rating': 4.9,
        'ratingCount': 23,
        'menteesHelped': 14,
      },
      // As the API answers it: below 100, what keeps the profile from it (an empty list only at 100).
      'completeness': {
        'score': 85,
        'missing': const ['List your certifications'],
      },
      'requests': {'pending': 1},
      'mentees': {'active': 3, 'completed': 3},
      'isListed': profileStatus == 'APPROVED',
      'recentActivity': const <Object>[],
    },
    'GET /mentorship/requests/incoming': (_) => pageOf(incoming),
    'GET /mentorship/sessions/upcoming': (_) => const <Object>[],
    'GET /mentor-services/purchases/mine': (o) => o.queryParameters['side'] == 'BUYER'
        ? pageOf(bought, limit: 50)
        : o.queryParameters['scope'] == 'closed'
        ? closedPage(int.parse('${o.queryParameters['page'] ?? 1}'), int.parse('${o.queryParameters['limit'] ?? 20}'))
        : pageOf(sold, limit: 100),
    'GET /mentorship/summary': (_) => summary,
    'GET /mentorship/programmes/organising': (_) => organising,
    'GET /mentorship/requests/mine': (_) => pageOf(const [], limit: 50),
    'GET /mentorship/mentees/me': (_) => <String, Object?>{},
    'GET /mentor-plans/subscriptions/sold': (_) => terms,
    'GET /mentorship/mentors/me/roster': (_) => roster,
    'GET /mentorship/mine': (_) => pageOf(pairings, limit: 50),
    'GET /mentorship/group-sessions': (o) => o.queryParameters['mine'] == true ? pageOf(hosted) : pageOf(const []),
    'GET /mentorship/sessions': (_) => sessions,
    'GET /mentor-services/bookings/range': (_) => bookings,
    'GET /mentorship/mine/certificates': (_) => certificates,
    'GET /mentorship/concerns/mine': (_) => concerns,
    'GET /mentorship/goals/mine': (_) => goals,
    for (final p in [...sold, ...closed]) 'GET /mentor-services/purchases/${p['id']}': (_) => p,
  };
}

/// The whole app, sheets and menus included: what a golden captures.
const engagementsFrame = ValueKey('engagements-frame');

/// The design's phone, tall enough by default to hold a long tab whole.
void designPhone(WidgetTester tester, {double height = 914}) {
  tester.view.physicalSize = Size(822, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// Aarav as his session says he is: a mentor whose profile is in [MentorWorld.profileStatus], who mentors.
SessionUser aaravSession(MentorWorld world) => SessionUser(
  id: Cast.aarav.id,
  email: 'aarav@example.test',
  firstName: Cast.aarav.firstName,
  lastName: Cast.aarav.lastName,
  role: 'PROFESSIONAL',
  mentorStatus: world.profileStatus,
  mentorsSomeone: true,
);

/// Pumps My Mentoring on Mentor Engagements (owner, 10 Dec 2026: the side is a tab of the one page) over [world] (with
/// [extra] routes laid over it), on [tab] or for [focusId], on the design's clock, signed in as Aarav, with the API
/// provided above it so the screens it pushes (a pairing) can read too.
Future<(FakeApi, LinkRecorder)> pumpEngagements(
  WidgetTester tester, {
  MentorWorld? world,
  MentorTab? tab,
  String? focusId,
  Map<String, Reply> extra = const {},
  double height = 2400,
  List<SingleChildWidget> providers = const [],
}) async {
  designPhone(tester, height: height);
  final w = world ?? MentorWorld();
  final api = FakeApi({...w.routes, ...extra});
  final client = api.client();
  final rec = LinkRecorder();
  // A screen pumped before in the same test goes first: its route would otherwise keep the old screen.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: client),
        ...providers,
      ],
      child: RepaintBoundary(
        key: engagementsFrame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: MyMentoringPage(
            place: HubPlace(tab: HubTab.work, mentorSub: tab, focusId: focusId),
            repository: MentorDeskRepository(api: client),
            links: rec.links,
            now: () => designNow,
            user: aaravSession(w),
          ),
        ),
      ),
    ),
  );
  await settle(tester);
  await settle(tester);
  return (api, rec);
}
