import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/api/api_error.dart';
import '../group_sessions_screen.dart' show openGroupSession;
import '../mentoring_format.dart';
import '../mentoring_links.dart';
import '../mentoring_models.dart';
import '../mentoring_repository.dart';
import '../pairing_controller.dart';
import '../pairing_sessions.dart' show openSessionForm;
import '../programmes_screen.dart' show openProgramme;
import '../purchases_controller.dart';
import '../purchases_flows.dart';
import '../sessions/purchase_sheet.dart';
import '../sessions/session_item_tile.dart';
import '../sessions/session_items.dart';
import '../sessions/sides.dart';
import '../widgets/forms.dart' show showTextSheet;
import '../widgets/intent_form.dart';
import '../widgets/kit.dart';
import 'mentee_purchase_rows.dart' show MenteePurchaseRow;
import 'mentee_purchases.dart';
import 'mentee_sessions_controller.dart';

/// Wraps a button's action, so the same buttons can sit on a row and inside the purchase sheet (where the sheet
/// closes first).
typedef ActionWrapper = VoidCallback Function(VoidCallback action);

VoidCallback _same(VoidCallback action) => action;

/// Everything a row of My Mentoring Sessions can do (contract §4.3–§4.7): each flow is today's (`purchases_flows.dart`,
/// the purchases book, the pairing's own sheets), followed by a read of whatever it moved and the sentence today's
/// screens say. Messages go through the screen's message bar, which outlives a row that a reload takes away.
class MenteeActions {
  MenteeActions({
    required this.controller,
    required this.links,
    required this.openPairing,
    required this.show,
    this.clock,
  });

  final MenteeSessionsController controller;
  final MentorshipLinks links;

  /// Opens a pairing's page and reads again what it may have changed.
  final Future<void> Function(BuildContext context, String mentorshipId) openPairing;

  /// Selects a tab and rings the row of [focusId] there.
  final void Function(MenteeTab tab, {String? focusId}) show;

  /// "Now" for a Join button; the mentoring clock when null.
  final DateTime Function()? clock;

  PurchasesBook get book => controller.my.book;
  MentoringRepository get repository => controller.repository;
  DateTime get now => controller.now;

  // --- running a flow ---------------------------------------------------------------------------------------------

  void _say(ScaffoldMessengerState? messenger, String text) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// Runs an action that answers a refusal or null, reads again what a purchase may have moved, then says [done] (or
  /// the refusal).
  Future<void> _run(
    BuildContext context,
    Future<String?> Function() action, {
    String? done,
    Future<void> Function()? reload,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final refusal = await action();
    if (refusal == null) await (reload ?? controller.afterPurchase)();
    if (refusal != null) {
      _say(messenger, refusal);
    } else if (done != null) {
      _say(messenger, done);
    }
  }

  /// Runs a sheet that resolves true once it went through, then reads again (and says [done]).
  Future<bool> _sheet(
    BuildContext context,
    Future<bool> Function() flow, {
    String? done,
    Future<void> Function()? reload,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final sent = await flow();
    if (sent) {
      await (reload ?? controller.afterPurchase)();
      if (done != null) _say(messenger, done);
    }
    return sent;
  }

  // --- a 1:1 asked for ---------------------------------------------------------------------------------------------

  /// Takes the time the mentor set: booked at once when it is free or a credit pays for it, else it waits under
  /// Mentors › Action Needed to be paid for.
  Future<void> acceptTime(BuildContext context, ServicePurchase p) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final done = await showAcceptTimeSheet(context, book, p);
    if (!done) return;
    await controller.afterPurchase();
    final booked = controller.openPurchases.data?.where((x) => x.id == p.id).firstOrNull;
    _say(
      messenger,
      booked?.status == PurchaseStatus.paid ? 'Booked on both calendars.' : 'Accepted. Pay to confirm it.',
    );
  }

  Future<void> askAnotherTime(BuildContext context, ServicePurchase p) =>
      _sheet(context, () => showAskAnotherTimeSheet(context, book, p));

  /// "Withdraw" asks first (owner, 7 Nov 2026: a tap by mistake must not take the request back).
  Future<void> withdrawSessionRequest(BuildContext context, ServicePurchase p) async {
    final ok = await confirmWithdraw(
      context,
      body: '${p.mentor?.firstName ?? 'The mentor'} is notified and the request is closed. You can ask again later.',
    );
    if (ok && context.mounted) await _run(context, () => book.withdrawRequest(p), done: 'Request withdrawn.');
  }

  Future<void> pay(BuildContext context, ServicePurchase p) =>
      _sheet(context, () => showPaySessionSheet(context, book, p, links));

  // --- a booked call -----------------------------------------------------------------------------------------------

  Future<void> cancel(BuildContext context, ServicePurchase p) =>
      _sheet(context, () => showCancelBookingSheet(context, book, p));

  Future<void> acceptMove(BuildContext context, ServicePurchase p) =>
      _run(context, () => book.answerMove(p, accept: true), done: 'Moved to the new time.');

  Future<void> keepBookedTime(BuildContext context, ServicePurchase p) =>
      _sheet(context, () => showKeepTimeSheet(context, book, p));

  /// Takes back the member's own ask to move a call.
  Future<void> withdrawMove(BuildContext context, ServicePurchase p) =>
      _run(context, () => book.answerMove(p, accept: false), done: 'Request withdrawn.');

  Future<void> askToMove(BuildContext context, ServicePurchase p) =>
      _sheet(context, () => showProposeMoveSheet(context, book, p));

  // --- after it took place ---------------------------------------------------------------------------------------

  Future<void> review(BuildContext context, ServicePurchase p) => _sheet(
    context,
    () => showReviewPurchaseSheet(context, book, p),
    done: 'Thank you. Your review is on ${p.mentor?.firstName ?? 'the mentor'}\'s profile.',
  );

  Future<void> reportProblem(BuildContext context, ServicePurchase p) =>
      _sheet(context, () => showReportIssueSheet(context, book, p), done: 'Sent. ICR will review it.');

  /// "Withdraw Report" asks first, as every Withdraw does (owner, 7 Nov 2026); the mentor is notified.
  Future<void> withdrawReport(BuildContext context, ServicePurchase p) async {
    final ok = await confirmWithdraw(
      context,
      title: 'Withdraw This Report?',
      body: '${p.mentor?.firstName ?? 'The mentor'} is notified, and the ICR team stops reviewing it.',
    );
    if (ok && context.mounted) await _run(context, () => book.withdrawIssue(p), done: 'Report withdrawn.');
  }

  /// A written consultation answered after its deadline: keep the answer (the refund is cancelled) or the refund (the
  /// website's words for each).
  Future<void> decideLateAnswer(BuildContext context, ServicePurchase p, {required bool accept}) => _run(
    context,
    () => book.decideLateAnswer(p, accept: accept),
    done: accept ? 'You accepted the late answer.' : 'You kept the refund.',
  );

  /// The private file, read with the session's token and handed to the share sheet.
  Future<void> download(BuildContext context, ServicePurchase p) =>
      links.download(context, () => book.download(p), _fileName(p));

  static String _fileName(ServicePurchase p) {
    final name = p.fileName ?? p.title;
    final url = p.downloadUrl ?? '';
    final dot = url.lastIndexOf('.');
    final ext = dot > url.lastIndexOf('/') ? url.substring(dot) : '';
    return name.contains('.') ? name : '$name$ext';
  }

  Future<void> messagePurchase(BuildContext context, String purchaseId) =>
      links.messagePurchase(context, repository, purchaseId);

  Future<void> messagePairing(BuildContext context, String mentorshipId) =>
      links.messagePairing(context, repository, mentorshipId);

  // --- programmes and plans --------------------------------------------------------------------------------------

  Future<void> payTerm(BuildContext context, PlanTerm t) =>
      _sheet(context, () => showPayTermSheet(context, book, t, links));

  Future<void> withdrawTerm(BuildContext context, PlanTerm t) async {
    final ok = await confirmWithdraw(context, body: 'The plan request is withdrawn, and the mentor is notified.');
    if (ok && context.mounted) await _run(context, () => book.cancelTerm(t), done: 'Request withdrawn.');
  }

  Future<void> doNotRenew(BuildContext context, PlanTerm t) =>
      _run(context, () => book.cancelTerm(t), done: 'It will not renew.');

  // --- seats and cohort places ----------------------------------------------------------------------------------

  Future<void> openSession(BuildContext context, String groupSessionId) async {
    await openGroupSession(context, groupSessionId, links: links);
    await Future.wait([book.seats.load(), controller.openPurchases.load()]);
  }

  Future<void> giveUpSeat(BuildContext context, GroupSession s) =>
      _run(context, () => book.leaveSeat(s), done: 'You gave up your seat.', reload: () => book.seats.load());

  Future<void> openCohort(BuildContext context, String slug) async {
    await openProgramme(context, slug, links: links);
    await book.enrolments.load();
  }

  Future<void> withdrawEnrolment(BuildContext context, ProgrammeEnrolment e) async {
    final ok = await confirmWithdraw(
      context,
      title: 'Withdraw This Application?',
      body: 'Your place in the programme is released, and the mentor is notified.',
    );
    if (ok && context.mounted) {
      await _run(
        context,
        () => book.withdrawEnrolment(e),
        done: 'Application withdrawn.',
        reload: () => book.enrolments.load(),
      );
    }
  }

  // --- requests to be mentored -----------------------------------------------------------------------------------

  /// Today's dialog: "Withdraw This Request?" / Keep It / Withdraw.
  Future<void> withdrawMentoringRequest(BuildContext context, MentoringRequest r) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        key: const ValueKey('withdraw-request-confirm'),
        title: const Text('Withdraw This Request?'),
        content: Text('${r.mentor.firstName} will no longer see it. You can ask again later.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Keep It')),
          TextButton(
            key: const ValueKey('withdraw-request-yes'),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final refusal = await controller.my.withdrawRequest(r);
    _say(messenger, refusal ?? 'Request withdrawn.');
  }

  /// Find Mentors on [areas]' first domain, or the directory with none.
  Future<void> findMentorsOn(BuildContext context, List<String> areas) async {
    final area = areas.where((a) => a.trim().isNotEmpty).firstOrNull;
    if (area == null) {
      links.directory(context);
      return;
    }
    await links.openSite(context, Uri(path: '/mentorship/mentors', queryParameters: {'category': area}).toString());
  }

  // --- the member's mentoring intent -----------------------------------------------------------------------------

  /// Today's intent sheet (career stage, mentoring goals, objective, target certification, how and how often to meet,
  /// whether mentors may find the member); a missing line of My Matching Profile opens it at its [focus] field.
  Future<void> editIntent(BuildContext context, {IntentField? focus}) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final my = controller.my;
    await my.focusOptions.ensure();
    if (!context.mounted) return;
    final saved = await showIntentSheet(
      context,
      current: my.intent.data,
      focusOptions: my.focusOptions.data ?? const [],
      onSave: my.saveIntent,
      focus: focus,
    );
    if (!saved) return;
    await controller.matching.load();
    _say(messenger, 'Saved. Mentors will read this before they answer.');
  }

  // --- a session in a mentorship ---------------------------------------------------------------------------------

  Pairing? _pairing(String? id) => controller.my.pairings.data?.where((p) => p.id == id).firstOrNull;

  /// "Move Session": a new time inside the mentorship; it moves at once and the mentor is notified.
  Future<void> moveSession(BuildContext context, PairingSession s) async {
    final pairing = _pairing(s.mentorshipId);
    if (pairing == null) return;
    final c = PairingController(repository, s.mentorshipId);
    try {
      await openSessionForm(context, c, pairing, session: s);
    } finally {
      c.dispose();
    }
    await controller.feed.refresh();
  }

  Future<void> cancelSession(BuildContext context, PairingSession s) async {
    final c = PairingController(repository, s.mentorshipId);
    try {
      await showTextSheet(
        context,
        title: 'Cancel This Session?',
        subtitle: '${whenLabel(s.scheduledAt, now: now)}. The other person is notified, with your reason.',
        label: 'Reason',
        hint: 'Something came up at work',
        submitLabel: 'Cancel Session',
        minLength: 3,
        danger: true,
        onSend: (reason) => c.cancel(s, reason),
      );
    } finally {
      c.dispose();
    }
    await controller.feed.refresh();
  }

  /// Takes back a time the member asked for in a mentorship (asks first).
  Future<void> withdrawSessionAsk(BuildContext context, PairingSession s) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await confirmWithdraw(context, body: 'The request is withdrawn, and the mentor is notified.');
    if (!ok) return;
    final c = PairingController(repository, s.mentorshipId);
    final refusal = await c.cancel(s, 'Withdrawn by the mentee.');
    c.dispose();
    if (refusal == null) await controller.feed.refresh();
    _say(messenger, refusal ?? 'Request withdrawn.');
  }

  // --- a row of Upcoming or Past ----------------------------------------------------------------------------------

  /// One session row (contract §4.4, §4.5; the approved design, 08 and 09).
  Widget sessionTile(BuildContext context, SessionItem item, {required bool past}) {
    final at = now;
    return SessionItemTile(
      item: item,
      now: at,
      buttons: sessionButtons(context, item, past: past),
      menu: past ? const [] : sessionMenu(context, item),
      onTap: () => openItem(context, item, past: past),
    );
  }

  /// A row's buttons, by kind and state; [wrap] runs each inside the purchase sheet.
  List<Widget> sessionButtons(
    BuildContext context,
    SessionItem item, {
    required bool past,
    ActionWrapper wrap = _same,
  }) {
    final message = QuietButton(
      label: 'Message',
      icon: LucideIcons.messageSquare,
      onPressed: wrap(() {
        if (item.kind == SessionKind.mentoring && item.mentorshipId != null) {
          messagePairing(context, item.mentorshipId!);
        } else if (item.purchaseId != null) {
          messagePurchase(context, item.purchaseId!);
        }
      }),
    );
    final join = past ? null : sessionJoinButton(item, now, clock: clock);
    switch (item.kind) {
      case SessionKind.mentoring:
        if (past) {
          if (item.needsNotes && item.mentorshipId != null) {
            return [
              QuietButton(
                label: 'Add Notes',
                icon: LucideIcons.notebookPen,
                onPressed: wrap(() => openPairing(context, item.mentorshipId!)),
              ),
              message,
            ];
          }
          return [message];
        }
        return switch (item.state) {
          SessionState.awaitingYou => [
            SolidButton(label: 'Review Request', onPressed: wrap(() => openPairing(context, item.mentorshipId!))),
          ],
          SessionState.scheduled || SessionState.inProgress => [?join, message],
          _ => [message],
        };
      case SessionKind.call:
        final p = item.purchase;
        if (past) return [message];
        if (item.held && p != null) {
          return [
            SolidButton(
              label: 'Review Request',
              onPressed: wrap(() => show(MenteeTab.requests, focusId: p.id)),
            ),
            message,
          ];
        }
        // A move the mentor asked for comes first, paid or still to pay for, as the pill says ("Awaiting My Reply"):
        // its purchase under Mentors holds the answers and the Pay button.
        if (item.moveWaitsOnMe == true && item.purchaseId != null) {
          return [
            SolidButton(
              label: 'Review the Move',
              onPressed: wrap(() => show(MenteeTab.mentors, focusId: item.purchaseId)),
            ),
            message,
          ];
        }
        if (item.payment == SessionPayment.due && p != null && !item.ended(now)) {
          return [
            SolidButton(
              label: 'Pay ${moneyLabel(p.duePaisa)}',
              icon: LucideIcons.indianRupee,
              onPressed: wrap(() => pay(context, p)),
            ),
            message,
          ];
        }
        return [?join, message];
      case SessionKind.group:
        return const [];
    }
  }

  /// A row's ⋯ (R4: "Move Session" in a mentorship, "Ask to Move" for a booked call, paid or still to pay for).
  List<SessionItemMenu> sessionMenu(BuildContext context, SessionItem item) {
    final over = item.ended(now);
    switch (item.kind) {
      case SessionKind.mentoring:
        final s = item.session;
        final id = item.mentorshipId;
        if (s == null || id == null) return const [];
        final openMentorship = SessionItemMenu('Open Mentorship', () => openPairing(context, id));
        final pairing = _pairing(id);
        return switch (item.state) {
          SessionState.scheduled || SessionState.inProgress => [
            if (!over && pairing?.status == PairingStatus.active)
              SessionItemMenu('Move Session', () => moveSession(context, s)),
            if (!over) SessionItemMenu('Cancel Session', () => cancelSession(context, s), danger: true),
            openMentorship,
          ],
          SessionState.awaitingYou => [openMentorship],
          SessionState.awaitingOther => [
            SessionItemMenu('Withdraw Request', () => withdrawSessionAsk(context, s), danger: true),
            openMentorship,
          ],
          _ => const [],
        };
      case SessionKind.call:
        final p = item.purchase;
        if (p == null || item.held) return const [];
        // A paid call may be reported before, during or after it (the website offers it on every such card).
        final report = canReportProblem(p)
            ? SessionItemMenu('Report a Problem', () => reportProblem(context, p))
            : null;
        if (over) return [?report];
        // One still to pay for offers the same moves (the API takes a move on it, as the website's card knows); its
        // Cancel Session is the row's Cancel, which releases the booking with nothing owed.
        final cancelCall = SessionItemMenu('Cancel Session', () => cancel(context, p), danger: true);
        return switch (item.state) {
          SessionState.newTimeProposed => [
            if (movePendingOnThem(p)) SessionItemMenu('Withdraw Request', () => withdrawMove(context, p), danger: true),
            cancelCall,
            ?report,
          ],
          SessionState.scheduled || SessionState.inProgress => [
            if (canAskToMove(p, now: now)) SessionItemMenu('Ask to Move', () => askToMove(context, p)),
            cancelCall,
            ?report,
          ],
          _ => [?report],
        };
      case SessionKind.group:
        return const [];
    }
  }

  /// A tap: a mentoring session opens its mentorship; a call its purchase in full, read when no list holds it. From
  /// Upcoming the sheet has the row's buttons (its ⋯ has the rest); from Past, everything the purchase offers, as its
  /// row under Mentors does: Leave a Review on a held call not reviewed, Message, Report a Problem.
  Future<void> openItem(BuildContext context, SessionItem item, {required bool past}) async {
    if (item.kind == SessionKind.mentoring && item.mentorshipId != null) {
      await openPairing(context, item.mentorshipId!);
      return;
    }
    if (item.kind != SessionKind.call || item.purchaseId == null) return;
    final id = item.purchaseId!;
    final p = item.purchase ?? controller.purchaseById(id) ?? await _readPurchase(context, id);
    if (p == null || !context.mounted) return;
    await showPurchaseSheet(
      context,
      purchase: p,
      side: MentoringSide.mentee,
      notes: menteeSheetNotes(p, now: now),
      actions: past
          ? MenteePurchaseRow(purchase: p, actions: this).sheetActions(context)
          : sessionButtons(context, item, past: false, wrap: inSheet(context)),
    );
  }

  Future<ServicePurchase?> _readPurchase(BuildContext context, String id) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      return await repository.purchase(id);
    } catch (e) {
      _say(messenger, ApiError.from(e).message);
      return null;
    }
  }

  /// Runs an action from inside the purchase sheet: the sheet closes first.
  ActionWrapper inSheet(BuildContext context) =>
      (action) => () {
        Navigator.of(context).pop();
        action();
      };
}
