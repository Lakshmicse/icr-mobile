import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/util/join_window.dart' show joinShown;
import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../sessions/purchase_sheet.dart';
import '../sessions/side_rows.dart' show AllowanceSegments;
import '../sessions/sides.dart';
import '../widgets/kit.dart';
import 'mentee_purchases.dart';
import 'mentee_row_actions.dart';

/// The rows of My Mentoring Sessions › Mentors that are not people (the approved design, 07): a purchase, a plan or
/// programme term, a group seat and a cohort place. Copied from the old Purchases tab and drawn as the design draws
/// them: rows on white closed by a hairline, the title with its pill, the facts as lines, what is asked of the member
/// in a callout with its answers inside it, then the row's buttons.

/// A row's padding: a row right under a section's heading sits closer to it (the design's 4 dp).
EdgeInsets _rowPadding({required bool first, required bool focused}) =>
    EdgeInsets.fromLTRB(14, first && !focused ? 4 : 14, 14, 14);

PillTone purchaseTone(PurchaseStatus s) => switch (s) {
  PurchaseStatus.paid || PurchaseStatus.fulfilled => PillTone.mint,
  PurchaseStatus.accepted || PurchaseStatus.pendingPayment || PurchaseStatus.confirmed => PillTone.amber,
  PurchaseStatus.declined || PurchaseStatus.refundDue => PillTone.red,
  _ => PillTone.grey,
};

IconData _kindIcon(ServiceType t) => switch (t) {
  ServiceType.resource => LucideIcons.fileText,
  ServiceType.groupSession => LucideIcons.users,
  _ => LucideIcons.user,
};

/// A title with its pill at the right.
class _Head extends StatelessWidget {
  const _Head({required this.title, required this.pill});

  final String title;
  final Widget pill;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: MentoringText.cardTitle)),
        const SizedBox(width: 8),
        pill,
      ],
    );
  }
}

/// A purchase still running or waiting on the member (contract §4.3): a booked call, one to pay for, a move to answer,
/// a held 1:1 to review, a file, a seat bought. A tap opens it in full.
class MenteePurchaseRow extends StatelessWidget {
  const MenteePurchaseRow({
    super.key,
    required this.purchase,
    required this.actions,
    this.focused = false,
    this.first = false,
  });

  final ServicePurchase purchase;
  final MenteeActions actions;
  final bool focused;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final p = purchase;
    final now = actions.now;
    final b = p.booking;
    final booked = b != null && b.scheduled && p.status == PurchaseStatus.paid;
    final reply = issueReplyLine(p);
    return MentoringCard(
      key: ValueKey('purchase-${p.id}'),
      tint: focused ? MentoringColors.focus : null,
      padding: _rowPadding(first: first, focused: focused),
      onTap: () => showPurchaseSheet(
        context,
        purchase: p,
        side: MentoringSide.mentee,
        notes: menteeSheetNotes(p, now: now),
        actions: sheetActions(context),
      ),
      // Stretched, so a callout spans the row as the design draws it.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Head(
            title: p.title,
            pill: StatusPill(p.status.label, tone: purchaseTone(p.status)),
          ),
          MetaLine(icon: _kindIcon(p.type), text: purchaseLine(p)),
          if (booked)
            MetaLine(
              icon: LucideIcons.calendarClock,
              text: bookedLine(b, now: now),
            ),
          if (awaitsReview(p))
            MetaLine(
              icon: LucideIcons.circleCheck,
              text: heldOnLine(p, now: now),
            ),
          if (p.status == PurchaseStatus.confirmed)
            Callout(
              tone: PillTone.amber,
              text: paymentDueLine(p, now: now),
            ),
          if (movePendingOnMe(p))
            Callout(
              key: ValueKey('move-on-me-${p.id}'),
              tone: PillTone.amber,
              text: moveOnMeLine(p, now: now),
              actions: answers(context, (a) => a),
            ),
          if (movePendingOnThem(p))
            Callout(
              key: ValueKey('move-on-them-${p.id}'),
              tone: PillTone.grey,
              text: moveOnThemLine(p, now: now),
              actions: answers(context, (a) => a),
            ),
          if (p.lateAnswerPending)
            Callout(
              key: ValueKey('late-answer-${p.id}'),
              tone: PillTone.amber,
              text: lateAnswerLine(p, now: now),
              actions: lateAnswers(context, (a) => a),
            )
          // While the member decides on a late answer, nothing is being refunded yet.
          else if (p.status == PurchaseStatus.refundDue)
            const MetaLine(
              icon: LucideIcons.info,
              text: 'A refund is due to you. ICR is processing it.',
              color: AppColors.amber800,
            ),
          if (p.issueOpen)
            Callout(
              key: ValueKey('issue-${p.id}'),
              tone: PillTone.grey,
              text: issueLine(p, now: now),
              actions: issueAnswers(context, (a) => a),
            ),
          if (reply != null) MetaLine(icon: LucideIcons.messageSquare, text: reply),
          ActionWrap(children: buttons(context, (a) => a)),
        ],
      ),
    );
  }

  /// Everything the purchase offers, for its sheet (each button closes the sheet first): the answers its callouts hold,
  /// the row's own buttons, then what only the sheet offers, so the row stays as the design draws it: Ask to Move on a
  /// call booked however far ahead, paid or still to pay for (on one still to pay for it stands before the row's
  /// Cancel, so the red button is last), Cancel Session on a paid one, and Report a Problem, as Upcoming's ⋯ offers
  /// them. A call opened from Past shows the same.
  List<Widget> sheetActions(BuildContext context) {
    final p = purchase;
    final now = actions.now;
    final inSheet = actions.inSheet(context);
    final move = canAskToMove(p, now: now)
        ? QuietButton(
            label: 'Ask to Move',
            icon: LucideIcons.calendarClock,
            onPressed: inSheet(() => actions.askToMove(context, p)),
          )
        : null;
    final due = p.status == PurchaseStatus.confirmed;
    return [
      ...lateAnswers(context, inSheet),
      ...answers(context, inSheet),
      ...issueAnswers(context, inSheet),
      ...buttons(context, inSheet, move: due ? move : null),
      if (!due) ?move,
      if (canCancelCall(p, now: now))
        QuietButton(label: 'Cancel Session', danger: true, onPressed: inSheet(() => actions.cancel(context, p))),
      if (canReportProblem(p))
        QuietButton(
          label: 'Report a Problem',
          icon: LucideIcons.flag,
          onPressed: inSheet(() => actions.reportProblem(context, p)),
        ),
    ];
  }

  /// The answers to a late answer, in its callout: keep the answer (the refund is cancelled) or keep the refund.
  List<Widget> lateAnswers(BuildContext context, ActionWrapper wrap) {
    final p = purchase;
    if (!p.lateAnswerPending) return const [];
    return [
      SolidButton(
        label: 'Accept the Answer',
        icon: LucideIcons.check,
        onPressed: wrap(() => actions.decideLateAnswer(context, p, accept: true)),
      ),
      QuietButton(label: 'Keep the Refund', onPressed: wrap(() => actions.decideLateAnswer(context, p, accept: false))),
    ];
  }

  /// A report still open is the member's to take back.
  List<Widget> issueAnswers(BuildContext context, ActionWrapper wrap) {
    final p = purchase;
    if (!p.issueOpen) return const [];
    return [
      QuietButton(label: 'Withdraw Report', danger: true, onPressed: wrap(() => actions.withdrawReport(context, p))),
    ];
  }

  /// The answers to a move, which sit in its callout: the mentor's ask (accept it, or keep the booked time), or the
  /// member's own (take it back).
  List<Widget> answers(BuildContext context, ActionWrapper wrap) {
    final p = purchase;
    if (movePendingOnMe(p)) {
      return [
        SolidButton(
          label: 'Accept New Time',
          icon: LucideIcons.check,
          onPressed: wrap(() => actions.acceptMove(context, p)),
        ),
        QuietButton(label: 'Keep the Booked Time', onPressed: wrap(() => actions.keepBookedTime(context, p))),
      ];
    }
    if (movePendingOnThem(p)) {
      return [
        QuietButton(label: 'Withdraw Request', danger: true, onPressed: wrap(() => actions.withdrawMove(context, p))),
      ];
    }
    return const [];
  }

  /// The row's own buttons, by state (contract §4.3's table). The sheet passes [move] (Ask to Move) for a booking still
  /// to pay for: it stands between Pay and Cancel.
  List<Widget> buttons(BuildContext context, ActionWrapper wrap, {Widget? move}) {
    final p = purchase;
    final message = QuietButton(
      label: 'Message',
      icon: LucideIcons.messageSquare,
      onPressed: wrap(() => actions.messagePurchase(context, p.id)),
    );
    if (p.status == PurchaseStatus.confirmed) {
      return [
        SolidButton(
          label: 'Pay ${moneyLabel(p.duePaisa)}',
          icon: LucideIcons.indianRupee,
          onPressed: wrap(() => actions.pay(context, p)),
        ),
        ?move,
        // Only a booking still to come can be cancelled (the API refuses the rest, as the website's card knows): a call
        // already held keeps only its payment.
        if (p.booking?.scheduled ?? false)
          QuietButton(label: 'Cancel', danger: true, onPressed: wrap(() => actions.cancel(context, p))),
      ];
    }
    if (awaitsReview(p)) {
      return [
        SolidButton(label: 'Leave a Review', icon: LucideIcons.star, onPressed: wrap(() => actions.review(context, p))),
        if (p.mentor != null) message,
      ];
    }
    if (p.status == PurchaseStatus.pendingPayment) {
      return [
        SolidButton(
          label: 'Pay to Confirm',
          icon: LucideIcons.indianRupee,
          onPressed: wrap(() => actions.pay(context, p)),
        ),
      ];
    }
    final b = p.booking;
    if (b != null && b.scheduled && p.status == PurchaseStatus.paid) return [?_join(b), message];
    return switch (p.type) {
      ServiceType.resource => [
        if (p.downloadUrl != null)
          SolidButton(
            label: 'Download',
            icon: LucideIcons.download,
            onPressed: wrap(() => actions.download(context, p)),
          ),
        if (p.mentor != null) message,
      ],
      ServiceType.groupSession => [
        if (p.groupSessionId != null)
          QuietButton(label: 'Open Session', onPressed: wrap(() => actions.openSession(context, p.groupSessionId!))),
      ],
      _ => [if (p.mentor != null) message],
    };
  }

  /// Join, on the call's own day while its room is open or about to be.
  Widget? _join(PurchaseBooking b) {
    final link = meetingUri(b.meetingLink);
    if (link == null) return null;
    final now = actions.now;
    final at = b.scheduledAt.toLocal();
    final today = now.toLocal();
    if (at.year != today.year || at.month != today.month || at.day != today.day) return null;
    if (!joinShown(b.scheduledAt, b.durationMin, now)) return null;
    return JoinButton(link: link, startsAt: b.scheduledAt, durationMin: b.durationMin, clock: actions.clock);
  }
}

/// A programme or an ongoing plan the member asked for or holds (contract §4.3): waiting on the mentor, accepted and
/// to pay for, or running (when no mentor row above already carries it).
class MenteeTermRow extends StatelessWidget {
  const MenteeTermRow({super.key, required this.term, required this.actions, this.focused = false, this.first = false});

  final PlanTerm term;
  final MenteeActions actions;
  final bool focused;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final t = term;
    final active = t.status == 'ACTIVE';
    final callout = termCallout(t);
    final step = active && t.programme ? nextStepLine(t) : null;
    return MentoringCard(
      key: ValueKey('term-${t.id}'),
      tint: focused ? MentoringColors.focus : null,
      padding: _rowPadding(first: first, focused: focused),
      onTap: t.mentorshipId == null ? null : () => actions.openPairing(context, t.mentorshipId!),
      // Stretched, so a callout spans the row as the design draws it.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Head(
            title: t.title,
            pill: StatusPill(t.statusLabel, tone: termTone(t)),
          ),
          MetaLine(icon: t.programme ? LucideIcons.layers : LucideIcons.repeat, text: termLine(t)),
          if (callout != null)
            Callout(tone: t.status == 'PENDING_PAYMENT' ? PillTone.amber : PillTone.grey, text: callout),
          if (active && t.sessionsAllowance > 0) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                termAllowanceLine(t, now: actions.now),
                key: ValueKey('term-left-${t.id}'),
                style: MentoringText.bodyStrong,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: AllowanceSegments(used: t.sessionsUsed, allowance: t.sessionsAllowance),
            ),
          ],
          if (step != null) MetaLine(icon: LucideIcons.listChecks, text: step),
          if (t.cancelAtPeriodEnd) const MetaLine(icon: LucideIcons.info, text: 'It will not renew.'),
          ActionWrap(children: _buttons(context)),
        ],
      ),
    );
  }

  List<Widget> _buttons(BuildContext context) {
    final t = term;
    final active = t.status == 'ACTIVE';
    final pairing = t.mentorshipId;
    return [
      if (t.status == 'PENDING_PAYMENT')
        SolidButton(
          label: 'Pay ${moneyLabel(t.totalPaisa)}',
          icon: LucideIcons.indianRupee,
          onPressed: () => actions.payTerm(context, t),
        ),
      if (t.status == 'PENDING_MENTOR' || t.status == 'PENDING_PAYMENT')
        QuietButton(label: 'Withdraw', danger: true, onPressed: () => actions.withdrawTerm(context, t)),
      if (active && pairing != null && t.sessionsLeft > 0)
        SolidButton(label: 'Schedule a Session', onPressed: () => actions.openPairing(context, pairing)),
      if (active && pairing != null && t.sessionsLeft == 0)
        QuietButton(label: 'Open Mentorship', onPressed: () => actions.openPairing(context, pairing)),
      if (active && !t.programme && !t.cancelAtPeriodEnd)
        QuietButton(label: 'Do Not Renew', onPressed: () => actions.doNotRenew(context, t)),
    ];
  }
}

/// A seat the member holds at a group session (contract §4.3): who hosts it, how long, and its next day. A seat bought
/// is listed here once, as its seat.
class MenteeSeatRow extends StatelessWidget {
  const MenteeSeatRow({
    super.key,
    required this.session,
    required this.actions,
    this.first = false,
    this.focused = false,
  });

  final GroupSession session;
  final MenteeActions actions;
  final bool first;

  /// A link named the seat's purchase.
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final waitlisted = s.myStatus == 'WAITLISTED';
    return MentoringCard(
      key: ValueKey('seat-${s.id}'),
      tint: focused ? MentoringColors.focus : null,
      padding: _rowPadding(first: first, focused: focused),
      onTap: () => actions.openSession(context, s.id),
      // Stretched, so a callout spans the row as the design draws it.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Head(
            title: s.title,
            pill: StatusPill(
              waitlisted ? 'Waitlisted' : 'Seat Held',
              tone: waitlisted ? PillTone.amber : PillTone.mint,
            ),
          ),
          MetaLine(icon: LucideIcons.users, text: seatLine(s)),
          MetaLine(
            icon: LucideIcons.calendarClock,
            text: seatWhenLine(s, now: actions.now),
          ),
          ActionWrap(
            children: [
              QuietButton(label: 'Open Session', onPressed: () => actions.openSession(context, s.id)),
              if (!s.paid)
                QuietButton(label: 'Give Up Seat', danger: true, onPressed: () => actions.giveUpSeat(context, s)),
            ],
          ),
        ],
      ),
    );
  }
}

/// A place the member applied for in a cohort programme (contract §4.3).
class MenteeEnrolmentRow extends StatelessWidget {
  const MenteeEnrolmentRow({super.key, required this.enrolment, required this.actions, this.first = false});

  final ProgrammeEnrolment enrolment;
  final MenteeActions actions;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final e = enrolment;
    final p = e.programme;
    final note = e.decisionNote?.trim();
    return MentoringCard(
      key: ValueKey('enrolment-${e.id}'),
      padding: _rowPadding(first: first, focused: false),
      onTap: p == null ? null : () => actions.openCohort(context, p.slug),
      // Stretched, so a callout spans the row as the design draws it.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Head(
            title: p?.name ?? 'Cohort Programme',
            pill: StatusPill(
              e.statusLabel,
              tone: switch (e.status) {
                'ACCEPTED' || 'MATCHED' => PillTone.mint,
                'APPLIED' => PillTone.amber,
                _ => PillTone.grey,
              },
            ),
          ),
          MetaLine(icon: LucideIcons.users, text: 'Cohort Programme · Applied as ${e.role.label}'),
          if (note != null && note.isNotEmpty) MetaLine(icon: LucideIcons.info, text: note),
          ActionWrap(
            children: [
              if (p != null) QuietButton(label: 'Open Programme', onPressed: () => actions.openCohort(context, p.slug)),
              if (e.status == 'APPLIED' || e.status == 'ACCEPTED')
                QuietButton(label: 'Withdraw', danger: true, onPressed: () => actions.withdrawEnrolment(context, e)),
            ],
          ),
        ],
      ),
    );
  }
}
