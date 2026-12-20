import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/api/api_error.dart';
import '../../../core/util/links.dart' show showMessage;
import '../../mentor_desk/desk_forms.dart';
import '../../mentor_desk/mentor_desk_controller.dart';
import '../../mentor_desk/mentor_desk_models.dart';
import '../../messaging/messaging_launcher.dart';
import '../mentoring_format.dart';
import '../mentoring_links.dart';
import '../mentoring_models.dart';
import '../mentoring_repository.dart';
import '../my_mentoring_tabs.dart' show respondToRequest;
import '../pairing_controller.dart';
import '../pairing_screen.dart' show openPairing;
import '../pairing_sessions.dart' show openSessionForm;
import '../sessions/hosted_session.dart';
import '../sessions/purchase_sheet.dart';
import '../sessions/session_item_tile.dart';
import '../sessions/session_items.dart';
import '../sessions/side_rows.dart' show revealOnce;
import '../sessions/sides.dart';
import '../widgets/forms.dart';
import '../widgets/kit.dart';
import 'mentor_asks.dart';
import 'mentor_engagements_controller.dart';

/// The row a notice or a link named, if any, and the fold it sits in: the tabs draw it on the blue tint and bring it
/// into view once (C11).
class MentorRing {
  const MentorRing({this.id, required this.key, this.fold});

  /// The record's id (or an ask's own key, `move:<id>`); none when nothing was named.
  final String? id;
  final GlobalKey key;
  final MentorFold? fold;

  /// [child], keyed so it can be brought into view, brought into view once.
  Widget wrap(Widget child) {
    revealOnce(key);
    return KeyedSubtree(key: key, child: child);
  }
}

/// One button of a row: drawn solid or quiet, or red when it takes something back.
class _Act {
  const _Act(this.label, this.run, {this.icon, this.solid = false, this.danger = false});

  final String label;
  final VoidCallback run;
  final IconData? icon;
  final bool solid;
  final bool danger;
}

/// What each row of My Mentor Engagements offers and does: its buttons and ⋯, the tap that opens it, and the two
/// sheets of their own (Refund This Term, Answer This Report, C14). Every action goes through the Desk's methods or a
/// sheet the app already has, then reads again what it changed; a refusal is shown as the API words it.
class MentorRowActions {
  MentorRowActions({required this.controller, required this.links, required this.onFocus});

  final MentorEngagementsController controller;
  final MentorshipLinks links;

  /// Selects [tab] and rings [focusId] there ("Review the Move" rings the move on Requests).
  final void Function(MentorTab tab, String focusId) onFocus;

  MentorDeskController get _desk => controller.desk;
  MentoringRepository get _mentoring => controller.repository.mentoring;

  // --- buttons ----------------------------------------------------------------------------------------------------

  List<Widget> _buttons(List<_Act> acts, {bool closeSheet = false}) => [for (final a in acts) _button(a, closeSheet)];

  Widget _button(_Act a, bool closeSheet) {
    Widget draw(VoidCallback onPressed) => a.solid
        ? SolidButton(label: a.label, icon: a.icon, onPressed: onPressed)
        : QuietButton(label: a.label, icon: a.icon, danger: a.danger, onPressed: onPressed);
    if (!closeSheet) return draw(a.run);
    // In a row's sheet, a button closes the sheet before it acts on the row.
    return Builder(
      builder: (sheet) => draw(() {
        Navigator.of(sheet).pop();
        a.run();
      }),
    );
  }

  _Act _message(VoidCallback run) => _Act('Message', run, icon: LucideIcons.messageSquare);

  _Act _messagePurchase(BuildContext context, String purchaseId) =>
      _message(() => links.messagePurchase(context, _mentoring, purchaseId));

  _Act _messagePairing(BuildContext context, String mentorshipId) =>
      _message(() => links.messagePairing(context, _mentoring, mentorshipId));

  /// Runs a write: the API's refusal as a sentence, or null.
  Future<String?> _run(Future<void> Function() write) async {
    try {
      await write();
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// Shows [done], or the refusal, once a Desk action that answers one has run; then reads again what it changed. The
  /// Desk action has already read the sales again (or the terms, for a [term] action), so they are not read twice.
  Future<void> _report(BuildContext context, Future<String?> action, String done, {bool term = false}) async {
    final refusal = await action;
    if (context.mounted) showMessage(context, refusal ?? done);
    if (refusal == null) await controller.afterAction(soldRead: !term, termsRead: term);
  }

  // --- opening things -----------------------------------------------------------------------------------------------

  /// The pairing's page; everything is read again when the mentor comes back.
  Future<void> openMentorship(BuildContext context, String mentorshipId) async {
    await openPairing(context, mentorshipId, links: links);
    await controller.start();
  }

  /// The host's own sheet for a group session they run (days, roster, Record Attendance).
  Future<void> openGroup(BuildContext context, String groupSessionId) async {
    await openHostedGroupSession(context, groupSessionId, api: controller.repository.api);
    await Future.wait([controller.hosted.load(), controller.feed.refresh()]);
  }

  /// A member's profile on the website.
  void openMember(BuildContext context, Person person) => links.openSite(context, '/members/${person.id}');

  /// A pairing's controller, read, for the booking sheet (which asks whose side the member is on, and the programme's
  /// open steps). Says why when it cannot be read.
  Future<PairingController?> _pairingReady(BuildContext context, String mentorshipId) async {
    final c = PairingController(_mentoring, mentorshipId);
    await c.load();
    if (c.pairing != null) return c;
    if (context.mounted) showMessage(context, c.error ?? 'Unable to open this mentorship. Try again.');
    c.dispose();
    return null;
  }

  /// "Book a Session" (a new one) or "Move Session" ([session]) in a pairing: the pairing's own form; a mentor's
  /// booking is set at once.
  Future<void> bookSession(BuildContext context, String mentorshipId, {PairingSession? session}) async {
    final c = await _pairingReady(context, mentorshipId);
    if (c == null) return;
    try {
      if (context.mounted) await openSessionForm(context, c, c.pairing!, session: session);
    } finally {
      c.dispose();
    }
    await controller.afterAction();
  }

  /// "Cancel Session" on a session in a pairing: a reason, then the pairing cancels it.
  Future<void> cancelPairingSession(BuildContext context, PairingSession s) async {
    final c = PairingController(_mentoring, s.mentorshipId);
    final bool sent;
    try {
      sent = await showTextSheet(
        context,
        title: 'Cancel This Session?',
        subtitle: '${whenLabel(s.scheduledAt)}. The other person is notified, with your reason.',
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
    if (sent) await controller.afterAction();
  }

  // --- the session rows (Upcoming and Past) ---------------------------------------------------------------------------

  /// A session row's buttons (contract §3.4, §3.5): Join on its day, Review Request or Review the Move where the move
  /// is the member's, Add Notes on a held session with none, Message, Open Session on a group date. [closeSheet] draws
  /// them for the row's sheet, where each closes the sheet first.
  List<Widget> sessionButtons(BuildContext context, SessionItem item, {required bool past, bool closeSheet = false}) {
    final join = past ? null : sessionJoinButton(item, controller.now, clock: () => controller.now);
    return [?join, ..._buttons(_sessionActs(context, item, past: past), closeSheet: closeSheet)];
  }

  List<_Act> _sessionActs(BuildContext context, SessionItem item, {required bool past}) {
    switch (item.kind) {
      case SessionKind.group:
        return [_Act('Open Session', () => openGroup(context, item.groupSessionId!))];
      case SessionKind.mentoring:
        final id = item.mentorshipId!;
        if (!past && item.state == SessionState.awaitingYou) {
          return [_Act('Review Request', () => openMentorship(context, id), solid: true)];
        }
        return [
          if (past && item.needsNotes)
            _Act('Add Notes', () => openMentorship(context, id), icon: LucideIcons.notebookPen),
          _messagePairing(context, id),
        ];
      case SessionKind.call:
        final pid = item.purchaseId!;
        return [
          if (!past && !item.held && item.moveWaitsOnMe == true)
            _Act('Review the Move', () => onFocus(MentorTab.requests, 'move:$pid'), solid: true),
          _messagePurchase(context, pid),
        ];
    }
  }

  /// A session row's ⋯ on Upcoming (Past has none): each kind's own way to move it (R4: "Move Session" in a pairing,
  /// "Propose a New Time" on a paid call not yet started), marking a call that has started as held, a booked call's own
  /// meeting link, cancelling it, taking back a time or a move the mentor offered, and the pairing's page.
  List<SessionItemMenu> sessionMenu(BuildContext context, SessionItem item) {
    switch (item.kind) {
      case SessionKind.group:
        return const [];
      case SessionKind.mentoring:
        final s = item.session!;
        final open = SessionItemMenu('Open Mentorship', () => openMentorship(context, s.mentorshipId));
        final cancel = SessionItemMenu('Cancel Session', () => cancelPairingSession(context, s), danger: true);
        // A paused mentorship is resumed on its page before a session in it moves, as the pairing page has it.
        final paused = controller.liveMentees.any((p) => p.id == s.mentorshipId && p.status == PairingStatus.paused);
        return switch (item.state) {
          SessionState.scheduled || SessionState.inProgress => [
            if (!paused) SessionItemMenu('Move Session', () => bookSession(context, s.mentorshipId, session: s)),
            cancel,
            open,
          ],
          SessionState.awaitingYou => [open],
          SessionState.awaitingOther => [cancel, open],
          _ => const [],
        };
      case SessionKind.call:
        final row = controller.soldRow(item.purchaseId);
        if (row == null) return const [];
        if (item.held) {
          return [
            if (row.purchase.status == PurchaseStatus.accepted)
              SessionItemMenu('Withdraw the Time', () => withdrawHeld(context, row), danger: true),
          ];
        }
        final booked = switch (item.state) {
          SessionState.scheduled || SessionState.inProgress || SessionState.newTimeProposed => true,
          _ => false,
        };
        if (!booked) return const [];
        final link = _linkLabel(row);
        final setLink = link == null ? null : SessionItemMenu(link, () => setCallLink(context, row));
        final cancel = SessionItemMenu('Cancel Session', () => cancelCall(context, row), danger: true);
        // A call that has started is marked held or cancelled, never moved: the API refuses a new time once it has
        // started, and allows Mark as Held from then (the website's ended-or-live branch). A move the mentee asked for
        // is answered first, on Requests.
        if (!controller.now.isBefore(item.at) && !row.moveAskedByBuyer) {
          return [SessionItemMenu('Mark as Held', () => markHeld(context, row)), ?setLink, cancel];
        }
        return switch (item.state) {
          SessionState.newTimeProposed => [
            if (row.moveAskedByMentor)
              SessionItemMenu('Withdraw the Time', () => withdrawMove(context, row), danger: true),
            ?setLink,
            cancel,
          ],
          _ => [SessionItemMenu('Propose a New Time', () => proposeMove(context, row)), ?setLink, cancel],
        };
    }
  }

  /// The entry that sets a booked call's own link: the website's "Add meeting link", or "Change meeting link" once it
  /// has one. None for a time only held, or a call already held or cancelled (the API sets a link only on a booking
  /// still scheduled).
  String? _linkLabel(SoldRow row) {
    if (!row.bookedCall) return null;
    return meetingUri(row.purchase.booking!.meetingLink) == null ? 'Add Meeting Link' : 'Change Meeting Link';
  }

  /// A tap on a session row: the pairing, the call's sheet (with the row's buttons, and a booked call's own meeting
  /// link), or the host's group sheet.
  Future<void> openSessionRow(BuildContext context, SessionItem item, {required bool past}) async {
    switch (item.kind) {
      case SessionKind.mentoring:
        await openMentorship(context, item.mentorshipId!);
      case SessionKind.group:
        await openGroup(context, item.groupSessionId!);
      case SessionKind.call:
        final purchase = item.purchase ?? await _readPurchase(context, item.purchaseId!);
        if (purchase == null || !context.mounted) return;
        final row = past || item.held ? null : controller.soldRow(item.purchaseId);
        final link = row == null ? null : _linkLabel(row);
        await showPurchaseSheet(
          context,
          purchase: purchase,
          side: MentoringSide.mentor,
          actions: [
            ...sessionButtons(context, item, past: past, closeSheet: true),
            if (link != null) _button(_Act(link, () => setCallLink(context, row!), icon: LucideIcons.link), true),
          ],
        );
    }
  }

  Future<ServicePurchase?> _readPurchase(BuildContext context, String id) async {
    try {
      return await _mentoring.purchase(id);
    } catch (e) {
      if (context.mounted) showMessage(context, ApiError.from(e).message);
      return null;
    }
  }

  /// A closed sale's sheet: what was sold, to whom, when, the amount and what happened, with the row's Message.
  Future<void> openClosedSale(BuildContext context, ServicePurchase p) => showPurchaseSheet(
    context,
    purchase: p,
    side: MentoringSide.mentor,
    actions: closedSaleButtons(context, p, closeSheet: true),
  );

  // --- the Desk's actions on a sale -----------------------------------------------------------------------------------

  /// "Propose a New Time" / "Offer Another Time": the Desk's free-times sheet; the call stays booked until they accept.
  Future<void> proposeMove(BuildContext context, SoldRow row) async {
    final sent = await showFormSheet(context, (_) => ProposeMoveForm(controller: _desk, row: row));
    if (sent && context.mounted) showMessage(context, 'Sent. The call stays as booked until they accept.');
    if (sent) await controller.afterAction(soldRead: true);
  }

  /// "Mark as Held" on a call that has started (the API refuses one that has not): it closes the sale.
  Future<void> markHeld(BuildContext context, SoldRow row) =>
      _report(context, _desk.completeCall(row), 'Marked as held.');

  /// "Add Meeting Link" / "Change Meeting Link" on a booked call: the Desk's link sheet, which shows a refusal in place
  /// and keeps what was typed. Left empty, the call uses the mentor's standing link.
  Future<void> setCallLink(BuildContext context, SoldRow row) async {
    final sent = await showFormSheet(context, (_) => CallLinkForm(controller: _desk, row: row));
    if (sent && context.mounted) showMessage(context, 'Link saved.');
    if (sent) await controller.afterAction(soldRead: true);
  }

  /// "Cancel Session" on a paid call: a reason the mentee reads, in the words of every other cancel sheet ("Cancel This
  /// Session?"); the Desk cancels the call.
  Future<void> cancelCall(BuildContext context, SoldRow row) async {
    final sent = await showTextSheet(
      context,
      title: 'Cancel This Session?',
      subtitle: '${whenLabel(row.purchase.booking!.scheduledAt)}. ${buyerName(row)} is notified, with your reason.',
      label: 'Reason',
      hint: 'Something came up at work',
      submitLabel: 'Cancel Session',
      minLength: 5,
      maxLength: 500,
      danger: true,
      onSend: (reason) => _desk.cancelCall(row, reason),
    );
    if (sent) await controller.afterAction(soldRead: true);
  }

  /// Takes back a time the mentor set that the mentee has not taken; asks first.
  Future<void> withdrawHeld(BuildContext context, SoldRow row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        key: const ValueKey('withdraw-time-confirm'),
        title: const Text('Withdraw This Time?'),
        content: Text(
          'The request is cancelled and ${buyerName(row)} is notified. '
          'The time you held is free again, and they can ask again.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Keep It')),
          TextButton(
            key: const ValueKey('withdraw-time-yes'),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _report(context, _desk.withdrawHeld(row), 'Request withdrawn.');
  }

  /// Takes back a new time the mentor offered for a booked call; the call keeps its time.
  Future<void> withdrawMove(BuildContext context, SoldRow row) =>
      _report(context, _desk.answerMove(row, accept: false), 'Offer withdrawn.');

  // --- Requests ---------------------------------------------------------------------------------------------------------

  /// An Action Needed row's buttons (contract §3.6).
  List<Widget> askButtons(BuildContext context, MentorAsk ask) => _buttons(_askActs(context, ask));

  List<_Act> _askActs(BuildContext context, MentorAsk ask) {
    final row = ask.sold;
    switch (ask.kind) {
      case MentorAskKind.mentoringRequest:
        final r = ask.request!;
        return [
          _Act('Accept', () => answerRequest(context, r, accept: true), icon: LucideIcons.check, solid: true),
          _Act('Decline', () => answerRequest(context, r, accept: false), danger: true),
          _Act('View Profile', () => openMember(context, r.mentee)),
        ];
      case MentorAskKind.sessionRequest:
        return [
          _Act('Accept and Set Time', () => acceptSession(context, row!), icon: LucideIcons.calendarCheck, solid: true),
          _Act('Decline', () => declineSession(context, row!), danger: true),
          _messagePurchase(context, row!.id),
        ];
      case MentorAskKind.programmeRequest:
        final t = ask.term!;
        return [
          _Act('Accept', () => acceptTerm(context, t), icon: LucideIcons.check, solid: true),
          _Act('Decline', () => declineTerm(context, t), danger: true),
        ];
      case MentorAskKind.moveRequested:
        return [
          _Act(
            'Accept New Time',
            () => _report(context, _desk.answerMove(row!, accept: true), 'Moved to the new time.'),
            icon: LucideIcons.check,
            solid: true,
          ),
          _Act('Offer Another Time', () => proposeMove(context, row!)),
          _Act(
            'Keep the Booked Time',
            () => _report(context, _desk.answerMove(row!, accept: false), 'Kept the booked time.'),
          ),
        ];
      case MentorAskKind.problemReported:
        return [
          _Act(row!.issueRespondedAt != null ? 'Reply Again' : 'Reply', () => replyToIssue(context, row), solid: true),
          _messagePurchase(context, row.id),
        ];
      case MentorAskKind.callToClose:
        return [
          _Act('Mark as Held', () => markHeld(context, row!), icon: LucideIcons.circleCheck, solid: true),
          _Act('Cancel Session', () => cancelCall(context, row!), danger: true),
          _messagePurchase(context, row!.id),
        ];
      case MentorAskKind.attendanceToRecord:
        return [_Act('Record Attendance', () => openGroup(context, ask.group!.id), solid: true)];
      case MentorAskKind.missedSessionReported:
        return [
          _Act('Open to Answer', () => answerReport(context, row!), solid: true),
          _messagePurchase(context, row!.id),
        ];
    }
  }

  /// An Awaiting Their Reply row's buttons.
  List<Widget> waitButtons(BuildContext context, MentorWait wait) {
    final row = wait.sold;
    return _buttons(switch (wait.kind) {
      MentorWaitKind.heldTime => [
        _messagePurchase(context, row!.id),
        // Only a time not yet being paid for can be taken back (the website's rule).
        if (row.purchase.status == PurchaseStatus.accepted)
          _Act('Withdraw This Time', () => withdrawHeld(context, row), danger: true),
      ],
      MentorWaitKind.movedByMe => [
        _messagePurchase(context, row!.id),
        _Act('Withdraw the Time', () => withdrawMove(context, row), danger: true),
      ],
      MentorWaitKind.paymentDue => [_messagePurchase(context, row!.id)],
      MentorWaitKind.unpaidTerm => [
        if (wait.term?.counterpart != null)
          _message(() => MessagingLauncher.withPerson(context, wait.term!.counterpart!.id)),
      ],
    });
  }

  /// A request to be mentored, accepted (with a meeting frequency) or declined (with a note); an accepted mentee joins
  /// Mentees.
  Future<void> answerRequest(BuildContext context, MentoringRequest r, {required bool accept}) async {
    await respondToRequest(context, _desk.mentoring, r, accept: accept);
    await Future.wait([_desk.roster.load(), controller.feed.refresh()]);
  }

  /// "Accept and Set Time": the Desk's sheet of suggested times.
  Future<void> acceptSession(BuildContext context, SoldRow row) async {
    final sent = await showFormSheet(context, (_) => AcceptSessionForm(controller: _desk, row: row));
    if (sent && context.mounted) {
      showMessage(
        context,
        row.purchase.duePaisa == 0
            ? 'Booked. ${buyerName(row)} has been notified.'
            : 'Time set. ${buyerName(row)} confirms it and pays.',
      );
    }
    if (sent) await controller.afterAction(soldRead: true);
  }

  Future<void> declineSession(BuildContext context, SoldRow row) async {
    final sent = await showTextSheet(
      context,
      title: 'Decline This Request?',
      subtitle: '${buyerName(row)} reads your reason as written.',
      label: 'Reason',
      hint: 'I am not taking new sessions this month',
      submitLabel: 'Decline Request',
      minLength: minDeclineReason,
      maxLength: maxDeclineReason,
      danger: true,
      onSend: (reason) => _desk.declineSession(row, reason),
    );
    if (sent) await controller.afterAction(soldRead: true);
  }

  Future<void> acceptTerm(BuildContext context, PlanTerm t) =>
      _report(context, _desk.decideTerm(t, accept: true), 'Accepted. They can now pay to start.', term: true);

  Future<void> declineTerm(BuildContext context, PlanTerm t) async {
    final sent = await showTextSheet(
      context,
      title: 'Decline This Request?',
      subtitle: 'They read your reason as written. A kind note helps, as they may consider another of your offerings.',
      label: 'Reason',
      hint: 'My programme places are full until the new year',
      submitLabel: 'Decline Request',
      minLength: 5,
      maxLength: 400,
      danger: true,
      onSend: (reason) => _desk.decideTerm(t, accept: false, reason: reason),
    );
    if (sent) await controller.afterAction(termsRead: true);
  }

  /// The mentor's reply to a problem the buyer reported; the buyer and ICR read it.
  Future<void> replyToIssue(BuildContext context, SoldRow row) async {
    final sent = await showTextSheet(
      context,
      title: 'Reply to ${buyerName(row)}',
      subtitle: 'Both ${buyerName(row)} and ICR read it.',
      label: 'My Reply',
      hint: 'I am sorry about that. I have moved the call to...',
      submitLabel: 'Send Reply',
      minLength: minIssueReply,
      maxLength: maxIssueReply,
      lines: 4,
      onSend: (note) => _desk.respondIssue(row, note),
    );
    if (sent) await controller.afterAction(soldRead: true);
  }

  /// "Open to Answer" on a missed-session report made against the mentor (C14): their account, which the other person
  /// reads and ICR decides on.
  Future<void> answerReport(BuildContext context, SoldRow row) async {
    final sent = await showTextSheet(
      context,
      title: 'Answer This Report',
      subtitle: 'The other person sees your answer, and ICR decides. Nothing settles until it has.',
      label: 'What Happened',
      hint: 'I joined on time and waited for 20 minutes',
      submitLabel: 'Send Answer',
      minLength: 5,
      maxLength: 500,
      onSend: (note) => _run(() => _mentoring.objectNoShow(row.id, note)),
    );
    if (sent && context.mounted) showMessage(context, 'Answer sent.');
    if (sent) await controller.afterAction();
  }

  // --- Mentees ------------------------------------------------------------------------------------------------------------

  /// A live mentee's ⋯: "Book a Session" and, with a running term, "Refund This Term" (a paused pairing has none).
  List<SessionItemMenu> menteeMenu(BuildContext context, Pairing pairing, PlanTerm? term) {
    if (pairing.status != PairingStatus.active) return const [];
    return [
      SessionItemMenu('Book a Session', () => bookSession(context, pairing.id)),
      if (term != null && term.status == 'ACTIVE')
        SessionItemMenu('Refund This Term', () => refundTerm(context, term), danger: true),
    ];
  }

  /// A closed plan's buttons under Past Plans (the website's `TermRow`): Message, in the pair's own thread when the
  /// plan had a pairing and else to the member, and Open, the pairing's page, when there is one.
  List<Widget> closedTermButtons(BuildContext context, PlanTerm t) {
    final pairing = t.mentorshipId;
    final who = t.counterpart;
    return _buttons([
      if (pairing != null)
        _messagePairing(context, pairing)
      else if (who != null)
        _message(() => MessagingLauncher.withPerson(context, who.id)),
      if (pairing != null) _Act('Open', () => openMentorship(context, pairing), solid: true),
    ]);
  }

  /// A closed sale's buttons under Past Engagements (the website's `HistoryRow`): Message, in the purchase's own
  /// thread, which needs only the purchase (T3-5).
  List<Widget> closedSaleButtons(BuildContext context, ServicePurchase p, {bool closeSheet = false}) =>
      _buttons([_messagePurchase(context, p.id)], closeSheet: closeSheet);

  /// A closed plan's ⋯: "Refund This Term" on a plan that was paid for and ran its course (the website refunds an
  /// active, completed or expired term; an active one is refunded from its mentee's row).
  List<SessionItemMenu> closedTermMenu(BuildContext context, PlanTerm t) => [
    if (t.status == 'COMPLETED' || t.status == 'EXPIRED')
      SessionItemMenu('Refund This Term', () => refundTerm(context, t), danger: true),
  ];

  /// "Refund This Term" (C14): the running term ends today, the mentor's earnings for it are reversed, and ICR
  /// processes the refund.
  Future<void> refundTerm(BuildContext context, PlanTerm t) async {
    final who = t.counterpart;
    final sent = await showTextSheet(
      context,
      title: 'Refund This Term',
      subtitle:
          'This ends the term today, reverses your earnings for it and notifies ${who?.name ?? 'the mentee'}. '
          'Sessions already held are not affected. The ICR team processes the refund.',
      label: 'Reason (Optional)',
      hint: 'We agreed to end the plan early',
      submitLabel: 'Refund Term',
      optional: true,
      maxLength: 500,
      danger: true,
      onSend: (reason) => _run(() => _mentoring.refundPlanTerm(t.id, reason: reason)),
    );
    if (sent && context.mounted) {
      showMessage(context, 'Refunded. ${who?.firstName ?? 'The mentee'} has been notified.');
    }
    if (sent) await Future.wait([_desk.terms.load(), controller.feed.refresh()]);
  }
}
