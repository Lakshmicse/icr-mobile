import 'applicants_controller.dart' show stageMoves;
import 'hiring_models.dart';

/// What the filled button on an applicant's Next Step card does. Named for the employer side: the seeker's tracker
/// has its own `NextStep` and `nextStepOf` (career/application_logic.dart), about what a candidate waits on.
enum ApplicantNextStepKind {
  /// Moves the application on to [ApplicantNextStep.stage]: Applied to Screening, Screening to Interview.
  move,

  /// Books an interview round (the interview sheet).
  schedule,

  /// Makes an offer (the offer sheet).
  offer,

  /// Marks the applicant as hired: a move to Hired.
  hire,

  /// Nothing waits on the hiring team: no button is filled.
  none,
}

/// The one next step for an application: the button the Next Step card fills and puts first.
class ApplicantNextStep {
  const ApplicantNextStep._(this.kind, [this.stage]);

  /// A move forward to [stage].
  const ApplicantNextStep.move(String stage) : this._(ApplicantNextStepKind.move, stage);

  static const schedule = ApplicantNextStep._(ApplicantNextStepKind.schedule);
  static const offer = ApplicantNextStep._(ApplicantNextStepKind.offer);
  static const hire = ApplicantNextStep._(ApplicantNextStepKind.hire, 'HIRED');
  static const none = ApplicantNextStep._(ApplicantNextStepKind.none);

  final ApplicantNextStepKind kind;

  /// The stage a [ApplicantNextStepKind.move] or [ApplicantNextStepKind.hire] sends the application to; null for the
  /// others.
  final String? stage;

  @override
  bool operator ==(Object other) => other is ApplicantNextStep && other.kind == kind && other.stage == stage;

  @override
  int get hashCode => Object.hash(kind, stage);

  @override
  String toString() => stage == null ? 'ApplicantNextStep.${kind.name}' : 'ApplicantNextStep.${kind.name}($stage)';
}

/// The offer statuses that stop another offer being made (the API's `OfferStatus`): one live offer at a time, drafted,
/// sent or accepted. A declined, withdrawn or expired offer leaves room for a new one.
const liveOfferStatuses = {'DRAFT', 'SENT', 'ACCEPTED'};

/// Whether [offers] holds a drafted, sent or accepted offer.
bool hasLiveOffer(List<TeamOffer> offers) => offers.any((o) => liveOfferStatuses.contains(o.status));

/// A round already held: marked done (COMPLETED), or still SCHEDULED with a scorecard in. The API never marks a round
/// done by itself: a scorecard leaves it SCHEDULED, and one can be filed only once the round has started. So the Hire
/// screens (`shownStatus` in hire/hire_rules.dart) and the website's interviews page read a scored SCHEDULED round as
/// Completed, and so does this (only SCHEDULED, as there: a RESCHEDULED round was booked again after its scorecard).
bool roundHeld(TeamInterview iv) => iv.status == 'COMPLETED' || (iv.status == 'SCHEDULED' && iv.feedback.isNotEmpty);

/// A round booked and not yet held: SCHEDULED or RESCHEDULED with no scorecard making it held (a cancelled or no-show
/// round is not booked). One whose time has passed with no scorecard stays booked until someone marks it done or a
/// no-show, on the round's own card.
bool roundBooked(TeamInterview iv) => iv.live && !roundHeld(iv);

/// When the application moved into Interview: the latest STAGE_CHANGE to INTERVIEW in the team's timeline ([events],
/// `GET /applications/:id/events`), whether the move was made on the page, from the pipeline or in bulk. Null when the
/// timeline read holds none. The API's stages only move forward, so an application enters Interview once.
DateTime? interviewStageSince(Iterable<ActivityEvent> events) {
  DateTime? since;
  for (final e in events) {
    if (e.type != 'STAGE_CHANGE' || e.toStage != 'INTERVIEW') continue;
    if (since == null || e.at.isAfter(since)) since = e.at;
  }
  return since;
}

/// A round held in the Interview stage: [roundHeld], and set for no earlier than the move into Interview ([since], from
/// [interviewStageSince]). The API books a round at Applied and Screening too and never moves the stage for it, so a
/// round held before the move was that stage's round (review, 18 Dec 2026). One booked at Screening for a time after
/// the move counts once held. With no move read ([since] null), every held round counts.
bool roundHeldAtInterview(TeamInterview iv, DateTime? since) =>
    roundHeld(iv) && (since == null || !iv.scheduledAt.isBefore(since));

/// The one next step for an application at [stage], given its rounds and offers as the applicant's page reads them
/// (`GET /applications/:id`), and its timeline ([events]) for when it moved into Interview; [interviews] and [offers]
/// are null until that page has been read.
///
/// The owner's call of 14 Dec 2026 ("after clicking move to interview … the next option should be 'schedule
/// interview'"), in the app only: the website still fills the next stage. The booked-round, held-round and Offer-stage
/// rules are the lead's recommended extension of those words (15 Dec 2026; the owner may change them). Round statuses
/// are the API's `InterviewStatus`, offer statuses its `OfferStatus`.
/// - Applied → Move to Screening; Screening → Move to Interview (the first move forward in [stageMoves]); with a
///   drafted offer → none, as at Interview: sending it moves the application straight to Offer, and the offer's card
///   carries Send Offer, the one filled button (review, 15 Dec 2026).
/// - Interview with no round booked and none held → Schedule Interview. A cancelled or no-show round counts as not
///   booked.
/// - Interview with a round booked and not yet held → none: the team waits for the round.
/// - Interview with a round held in the Interview stage ([roundHeldAtInterview]: marked done, or scored, and not set
///   before the move into Interview) and none booked → Make an Offer. A round held at Screening leaves Schedule
///   Interview the next step after the move, as the owner's words ask.
/// - Interview with a live offer (in practice a draft: sending one moves the application to Offer) → none: the
///   offer's card carries Send Offer.
/// - Offer with no live offer → Make an Offer; an ACCEPTED offer → Mark as Hired; a DRAFT or SENT one → none.
/// - Hired, Rejected and Withdrawn → none: nothing leads out of them.
/// - Interview or Offer before the rounds and offers are read → none, so the card never fills a guess (and never an
///   offer, which needs the offers read).
ApplicantNextStep applicantNextStepOf(
  String stage,
  List<TeamInterview>? interviews,
  List<TeamOffer>? offers, {
  Iterable<ActivityEvent>? events,
}) {
  final since = interviewStageSince(events ?? const []);
  return _nextStep(
    stage,
    booked: interviews?.any(roundBooked),
    held: interviews?.any((iv) => roundHeldAtInterview(iv, since)),
    offerStatuses: offers?.map((o) => o.status),
  );
}

/// The same rule for a pipeline row, from what the list reads with each row: the next round still to come
/// (`nextInterview`: booked, and not yet started) and the latest offer's status. A row cannot see a round already
/// held, so it never says Make an Offer at Interview; the applicant's page, which reads every round, may.
ApplicantNextStep applicantRowNextStep(Applicant a) => _nextStep(
  a.stage,
  booked: a.nextInterviewAt != null,
  held: false,
  offerStatuses: [if (a.offerStatus != null) a.offerStatus!],
);

/// [booked], [held] and [offerStatuses] are null while unknown (the page not read yet).
ApplicantNextStep _nextStep(
  String stage, {
  required bool? booked,
  required bool? held,
  required Iterable<String>? offerStatuses,
}) {
  final liveOffer = offerStatuses?.any(liveOfferStatuses.contains) ?? false;
  switch (stage) {
    case 'INTERVIEW':
      if (booked == null || held == null || offerStatuses == null) return ApplicantNextStep.none;
      if (liveOffer) return ApplicantNextStep.none;
      if (booked) return ApplicantNextStep.none;
      if (held) return ApplicantNextStep.offer;
      return ApplicantNextStep.schedule;
    case 'OFFER':
      if (offerStatuses == null) return ApplicantNextStep.none;
      if (offerStatuses.contains('ACCEPTED')) return ApplicantNextStep.hire;
      if (liveOffer) return ApplicantNextStep.none;
      return ApplicantNextStep.offer;
  }
  if (liveOffer) return ApplicantNextStep.none;
  for (final to in stageMoves[stage] ?? const <String>[]) {
    if (to != 'REJECTED') return ApplicantNextStep.move(to);
  }
  return ApplicantNextStep.none;
}

/// Among the Next Step buttons, the interview sheet; any action that is not one of the two sheets is a stage to move
/// to (stages are upper case).
const scheduleSheetAction = 'sheet:schedule';

/// Among the Next Step buttons, the offer sheet.
const offerSheetAction = 'sheet:offer';

/// The Next Step buttons before Message (and Reject), in order, and which one is filled: [step] first and filled when
/// the screen offers it; then the other moves forward, Schedule Interview ([canSchedule]) and Make an Offer
/// ([canOffer]). At Interview with nothing filled, Schedule Interview still leads, for another round. The applicant's
/// page draws them as buttons; a pipeline row's ⋮ lists the same, less Make an Offer, then Reject last.
({List<String> order, String? filled}) applicantNextStepButtons(
  String stage,
  ApplicantNextStep step, {
  required bool canSchedule,
  required bool canOffer,
}) {
  final rest = [
    for (final to in stageMoves[stage] ?? const <String>[])
      if (to != 'REJECTED') to,
    if (canSchedule) scheduleSheetAction,
    if (canOffer) offerSheetAction,
  ];
  final wanted = switch (step.kind) {
    ApplicantNextStepKind.move || ApplicantNextStepKind.hire => step.stage,
    ApplicantNextStepKind.schedule => scheduleSheetAction,
    ApplicantNextStepKind.offer => offerSheetAction,
    ApplicantNextStepKind.none => null,
  };
  final filled = rest.contains(wanted) ? wanted : null;
  final lead = filled ?? (stage == 'INTERVIEW' && canSchedule ? scheduleSheetAction : null);
  return (
    order: [
      ?lead,
      for (final id in rest)
        if (id != lead) id,
    ],
    filled: filled,
  );
}
