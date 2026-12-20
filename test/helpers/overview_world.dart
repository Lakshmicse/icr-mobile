/// My Mentoring's Overview over a fake API (owner, 10 Dec 2026): the worlds its widget test and golden read (a mentor,
/// a mentee, someone on both sides), in the shapes the API answers with, and the harness that pumps the tab under the
/// providers the page gives it. Only ICR's local test personas and invented facility-management content.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/features/mentorship_my/hub/overview_model.dart' show TabTarget;
import 'package:icr_mobile/features/mentorship_my/hub/overview_tab.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_links.dart';
import 'package:provider/provider.dart';

import 'mentoring_cast.dart';

/// What the API holds for the member. Aarav Khanna mentors Rahul Recruiter and Hema HiringManager; as a mentee (the
/// both-sides world) Chetan CompanyAdmin mentors him. Pooja Professional is the mentee-only member, mentored by Aarav.
class OverviewWorld {
  OverviewWorld({this.mentor = false, this.mentee = false});

  final bool mentor;
  final bool mentee;

  // The mentor's side.
  bool dashboardDown = false;
  String status = 'APPROVED';
  bool discoverable = true;
  List<Map<String, Object?>> roster = [];
  List<Map<String, Object?>> incoming = [];
  List<Map<String, Object?>> sold = [];
  List<Map<String, Object?>> soldTerms = [];
  List<Map<String, Object?>> hosted = [];
  List<Map<String, Object?>> window = [];
  Map<String, Object?>? quote = {'listPaisa': 99900, 'runningUntil': null};

  /// What the dashboard says the mentor profile still lacks, in the API's order.
  List<String> missing = ['List your certifications'];

  // The mentee's side.
  bool pairingsDown = false;
  List<Map<String, Object?>> pairings = [];
  List<Map<String, Object?>> sent = [];
  List<Map<String, Object?>> awaiting = [];
  List<Map<String, Object?>> bought = [];
  List<Map<String, Object?>> asked = [];
  List<Map<String, Object?>> terms = [];
  List<Map<String, Object?>> goals = [];
  List<Map<String, Object?>> saved = [];
  List<Map<String, Object?>> recommended = [];
  Map<String, Object?> intent = {'careerStage': null};
  Map<String, Object?> access = {'pendingRequests': 0, 'pendingRequestLimit': 2, 'canRequest': true, 'tier': 'FREE'};

  // Both diaries.
  List<Map<String, Object?>> upcoming = [];
  List<Map<String, Object?>> paid = [];

  Map<String, Object?> get dashboard => {
    'hasProfile': true,
    'profile': {
      'id': Cast.aarav.mentorProfileId,
      'headline': Cast.aarav.headline,
      'status': status,
      'discoverable': discoverable,
      'reviewNote': status == 'REJECTED' ? 'Please add a second reference.' : null,
      'rating': 4.8,
      'ratingCount': 12,
      'menteesHelped': 5,
    },
    'completeness': {
      'score': 80,
      'missing': missing,
    },
    'capacity': {'total': 4, 'active': roster.length, 'open': 4 - roster.length},
    'requests': {'pending': incoming.length, 'answeredThisMonth': 2, 'acceptedThisMonth': 1, 'acceptRateThisMonth': 50},
    'mentees': {'active': roster.length, 'completed': 1},
    'isListed': status == 'APPROVED' && discoverable,
    'recentActivity': const <Object>[],
  };

  Map<String, Reply> routes() => {
    'GET /mentorship/mentors/me/dashboard': (_) =>
        dashboardDown ? refuse('The dashboard is down.', status: 500) : dashboard,
    'GET /mentorship/mentors/me/roster': (_) => roster,
    'GET /mentorship/mentors/me/readiness': (_) => {
      'profileComplete': true,
      'conductAccepted': true,
      'trainingComplete': true,
      'canSubmit': true,
      'blockers': <String>[],
      'approvalExpiresAt': null,
      'renewalDue': false,
    },
    'GET /mentorship/requests/incoming': (_) => pageOf(incoming),
    'GET /mentor-services/purchases/mine': (o) {
      final q = o.queryParameters;
      if (q['side'] == 'SELLER') return pageOf(sold);
      return pageOf(q['requests'] == 'only' ? asked : bought);
    },
    'GET /mentor-plans/subscriptions/sold': (_) => soldTerms,
    'GET /mentorship/group-sessions': (_) => pageOf(hosted),
    'GET /mentorship/sessions': (_) => window,
    'GET /promotions/quote': (_) => quote ?? refuse('Nothing to promote.', status: 404),
    'GET /mentorship/mine': (_) => pairingsDown ? refuse('Pairings are down.', status: 500) : pageOf(pairings),
    'GET /mentorship/requests/mine': (_) => pageOf(sent),
    'GET /mentorship/mentees/me/access': (_) => access,
    'GET /mentorship/mentees/me': (_) => intent,
    'GET /users/me/profile': (_) => {
      'user': {'phone': null},
    },
    'GET /mentorship/goals/mine': (_) => goals,
    'GET /mentorship/mentors/saved': (_) => pageOf(saved),
    'GET /mentorship/sessions/awaiting-me': (_) => awaiting,
    'GET /mentor-plans/subscriptions/mine': (_) => terms,
    'GET /mentorship/mentors/recommended': (_) => recommended,
    'GET /mentorship/sessions/upcoming': (_) => upcoming,
    'GET /mentor-services/bookings/range': (_) => paid,
    'POST /mentorship/pair-chetan/conversation': (_) => {'conversationId': 'conv-chetan'},
    'POST /mentorship/pair-aarav/conversation': (_) => {'conversationId': 'conv-aarav'},
  };
}

/// Aarav's mentor side: two mentees, a request from Bina BranchAdmin, a problem a buyer reported, a paid call and a
/// session without a link, a session held without notes, a group session and a draft.
void overviewMentorSide(OverviewWorld w) {
  w.roster = [
    pairingJson2('pair-rahul', mentee: Cast.rahul, startedAt: DateTime(2026, 9, 14, 10)),
    pairingJson2('pair-hema', mentee: Cast.hema, sessions: 0, minutes: 0, startedAt: DateTime(2026, 11, 2, 10)),
  ];
  w.incoming = [
    incomingRequestJson('r-bina', mentee: Cast.bina, createdAt: designDay(4, 9), expiresAt: designDay(12, 10)),
  ];
  w.sold = [
    purchaseJson(
      'p-issue',
      type: 'RESOURCE',
      title: 'FM Interview Question Bank',
      status: 'FULFILLED',
      buyer: Cast.vivek,
      issueNote: 'The file would not open on my phone.',
      issueReportedAt: designDay(6, 9),
    ),
  ];
  w.soldTerms = [termJson('t-rahul', mentorshipId: 'pair-rahul', counterpart: Cast.rahul, allowance: 6, used: 2)];
  w.hosted = [
    hostedGroupJson('g-energy', occurrences: [occurrenceJson('g-energy-1', seq: 1, at: designDay(12, 15))]),
    hostedGroupJson(
      'g-draft',
      title: 'Soft Services Contracts Clinic',
      status: 'DRAFT',
      seatsTaken: 0,
      occurrences: [occurrenceJson('g-draft-1', seq: 1, at: designDay(15, 15))],
    ),
  ];
  w.window = [
    rangeSessionJson(
      's-held',
      at: designDay(3, 11),
      mentorshipId: 'pair-rahul',
      status: 'COMPLETED',
      counterpart: Cast.rahul,
      notes: null,
    ),
  ];
  w.upcoming = [
    ...w.upcoming,
    rangeSessionJson('s-rahul', at: designDay(8, 11), mentorshipId: 'pair-rahul', counterpart: Cast.rahul, link: null),
  ];
  w.paid = [
    ...w.paid,
    rangeBookingJson('bk-vivek', purchaseId: 'p-vivek', at: designDay(10, 17), counterpart: Cast.vivek),
  ];
}

/// A mentee's side: [mentorOf] mentors [member], a time proposed, a programme ending with sessions left, a request
/// waiting on Rahul Recruiter, two goals, a saved and a recommended mentor.
void overviewMenteeSide(
  OverviewWorld w, {
  required CastMember member,
  required CastMember mentorOf,
  required String pairing,
}) {
  w.pairings = [pairingJson2(pairing, side: 'MENTEE', mentor: mentorOf, mentee: member, sessions: 3, minutes: 180)];
  w.sent = [incomingRequestJson('r-out', mentee: member, mentor: Cast.rahul)];
  w.awaiting = [
    rangeSessionJson(
      's-proposed',
      at: designDay(10, 11),
      mentorshipId: pairing,
      side: 'MENTEE',
      status: 'REQUESTED',
      counterpart: mentorOf,
    ),
  ];
  w.terms = [
    termJson(
      't-mine',
      title: 'Vendor Governance Programme',
      mentorshipId: pairing,
      counterpart: mentorOf,
      allowance: 6,
      used: 2,
      currentPeriodEnd: designDay(20, 18),
    ),
  ];
  w.goals = [
    goalJson2('g-open', mentorshipId: pairing, counterpart: mentorOf, progress: 40, targetDate: designDay(30, 10)),
    goalJson2(
      'g-done',
      mentorshipId: pairing,
      title: 'Draft a soft-services SLA',
      status: 'ACHIEVED',
      progress: 100,
      achievedAt: designDay(1, 10),
      counterpart: mentorOf,
    ),
  ];
  w.saved = [
    {'id': Cast.bhavna.mentorProfileId, 'user': castPerson(Cast.bhavna), 'headline': Cast.bhavna.headline},
  ];
  w.recommended = [
    {
      'id': Cast.rahul.mentorProfileId,
      'user': castPerson(Cast.rahul),
      'headline': Cast.rahul.headline,
      'matchScore': 91,
    },
  ];
  w.intent = {
    'careerStage': 'MID_CAREER',
    'focusAreas': ['Vendor Management'],
    'goalSummary': 'Lead vendor reviews on my own.',
    'preferredModes': ['VIDEO'],
    'cadence': 'FORTNIGHTLY',
    'discoverable': true,
  };
  w.upcoming = [
    ...w.upcoming,
    rangeSessionJson('s-mine', at: designDay(9, 16), mentorshipId: pairing, side: 'MENTEE', counterpart: mentorOf),
  ];
}

OverviewWorld menteeOverviewWorld() =>
    OverviewWorld(mentee: true)
      ..also((w) => overviewMenteeSide(w, member: Cast.pooja, mentorOf: Cast.aarav, pairing: 'pair-aarav'));

OverviewWorld mentorOverviewWorld() => OverviewWorld(mentor: true)..also(overviewMentorSide);

OverviewWorld bothOverviewWorld() => OverviewWorld(mentor: true, mentee: true)
  ..also(overviewMentorSide)
  ..also((w) => overviewMenteeSide(w, member: Cast.aarav, mentorOf: Cast.chetan, pairing: 'pair-chetan'))
  ..also((w) {
    // A paid call with Chetan that is confirmed and waits on the payment.
    w.bought = [
      purchaseJson(
        'p-pay',
        side: 'BUYER',
        status: 'CONFIRMED',
        mentor: Cast.chetan,
        buyer: Cast.aarav,
        booking: bookingJson(at: designDay(8, 15)),
      ),
    ];
  });

extension OverviewWorldAlso on OverviewWorld {
  void also(void Function(OverviewWorld w) f) => f(this);
}

/// The frame the Overview is drawn in, for a golden to shoot.
const overviewFrame = ValueKey('overview-frame');

/// What a pumped Overview did: the fake API, the links it opened and the tabs it asked for (`tab:work/mentees#id`).
class OverviewHarness {
  OverviewHarness(this.api, this.links);

  final FakeApi api;
  final LinkRecorder links;
  final tabs = <String>[];
}

/// Pumps the Overview over [w] under the providers the page gives it, recording the tabs it opens. A test reads it on a
/// phone tall enough for every card; [designHeight] puts it on the design's phone (411 dp wide) that tall instead.
/// [settled] false leaves the first reads unanswered, for the spinner.
Future<OverviewHarness> pumpOverview(
  WidgetTester tester,
  OverviewWorld w, {
  bool settled = true,
  double? designHeight,
}) async {
  if (designHeight == null) {
    phone(tester, height: 14000);
  } else {
    tester.view.physicalSize = Size(822, designHeight * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }
  final o = OverviewHarness(FakeApi(w.routes()), LinkRecorder());
  final page = Provider<ApiClient>.value(
    value: o.api.client(),
    child: Provider<MentorshipLinks>.value(
      value: o.links.links,
      child: RepaintBoundary(
        key: overviewFrame,
        child: Scaffold(
          body: MentoringOverviewTab(
            actsAsMentor: w.mentor,
            actsAsMentee: w.mentee,
            onOpenTab: (tab, {sub, section, focus}) =>
                o.tabs.add(TabTarget(tab, sub: sub, section: section, focus: focus).toString()),
          ),
        ),
      ),
    ),
  );
  if (settled) {
    await pumpApp(tester, page);
  } else {
    await tester.pumpWidget(MaterialApp(home: page));
  }
  return o;
}
