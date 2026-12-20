import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../mentoring_models.dart';
import '../sessions/session_items.dart' show SessionItem;
import '../sessions/sessions_list.dart' show SessionsList;
import '../sessions/side_rows.dart';
import '../sessions/sides.dart';
import '../widgets/kit.dart';
import 'mentee_purchase_rows.dart';
import 'mentee_purchases.dart';
import 'mentee_row_actions.dart';

/// My Mentoring Sessions › Mentors (contract §4.3; the approved design, 07): what waits on the member first (Action
/// Needed), then their mentors with each plan's allowance and next session (soonest first), the finished ones folded,
/// a way to find another, what they bought that still runs (Active), and mentors the API recommends.
class MenteeMentorsTab extends StatelessWidget {
  const MenteeMentorsTab({super.key, required this.actions, this.focusId, this.focusKey});

  final MenteeActions actions;

  /// The purchase a notice, a link or another tab named: drawn on the blue tint and brought into view once.
  final String? focusId;
  final GlobalKey? focusKey;

  @override
  Widget build(BuildContext context) {
    final c = actions.controller;
    final my = c.my;
    final book = my.book;
    final firstRead = [my.pairings, c.openPurchases, book.terms];
    final loading = firstRead.any((l) => !l.loaded && l.loading);
    final failed = !my.pairings.loaded
        ? my.pairings.error
        : !c.openPurchases.loaded
        ? c.openPurchases.error
        : null;
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Mentoring',
      onRefresh: () => c.refreshTab(MenteeTab.mentors),
      cacheExtent: SessionsList.builtAhead,
      children: loading || failed != null ? const [] : _rows(context),
    );
  }

  List<Widget> _rows(BuildContext context) {
    final c = actions.controller;
    final my = c.my;
    final book = my.book;
    final now = actions.now;
    final sources = c.sources;
    final terms = book.terms.data ?? const <PlanTerm>[];
    final mentors = c.mentors;
    final carried = {for (final p in mentors) p.id};
    final open = c.openPurchases.data ?? const <ServicePurchase>[];
    final seats = book.seats.data ?? const <GroupSession>[];
    // A seat bought is listed once, as its seat (the seat says its next day); a link to the purchase rings the seat.
    final seatIds = {for (final s in seats) s.id};
    final seatPurchase = <String, String>{
      for (final p in open)
        if (p.type == ServiceType.groupSession && p.groupSessionId != null && seatIds.contains(p.groupSessionId))
          p.groupSessionId!: p.id,
    };

    // --- Action Needed: a programme to pay for, a booking to pay for, a move to answer, a held 1:1 to review.
    final needs = <Widget>[];
    void need(Widget Function(bool first) row) => needs.add(row(needs.isEmpty));
    for (final t in terms) {
      if (termHomeOf(t) == MenteeHome.needs) {
        need((first) => _ring(t.id, MenteeTermRow(term: t, actions: actions, first: first, focused: t.id == focusId)));
      }
    }
    for (final p in [...open, ...c.toReview]) {
      if (menteeHomeOf(p) == MenteeHome.needs) {
        need((first) => _ring(p.id, _purchase(p, first)));
      }
    }

    // --- Active: what was booked first (by its date), then what waits on the mentor or runs, then cohort places.
    final dated = <(DateTime?, int, Widget Function(bool first))>[];
    for (final p in open) {
      if (menteeHomeOf(p) == MenteeHome.needs) continue;
      if (p.type == ServiceType.groupSession && seatIds.contains(p.groupSessionId)) continue;
      dated.add((
        p.booking?.scheduledAt ?? p.groupSessionAt,
        dated.length,
        (first) => _ring(p.id, _purchase(p, first)),
      ));
    }
    for (final s in seats) {
      final bought = seatPurchase[s.id];
      dated.add((
        _nextDay(s, now),
        dated.length,
        (first) => _ring(
          bought ?? s.id,
          MenteeSeatRow(session: s, actions: actions, first: first, focused: bought != null && bought == focusId),
        ),
      ));
    }
    dated.sort((a, b) {
      final x = a.$1;
      final y = b.$1;
      if (x != null && y != null && x != y) return x.compareTo(y);
      if (x != null && y == null) return -1;
      if (x == null && y != null) return 1;
      return a.$2.compareTo(b.$2);
    });
    final activeTerms = [
      for (final t in terms)
        // A running plan already on its mentor's row above is not repeated here.
        if (termHomeOf(t) == MenteeHome.active && !(t.status == 'ACTIVE' && carried.contains(t.mentorshipId))) t,
    ]..sort((a, b) => a.status == b.status ? 0 : (a.status == 'ACTIVE' ? -1 : 1));
    final enrolments = [
      for (final e in book.enrolments.data ?? const <ProgrammeEnrolment>[])
        if (e.live) e,
    ];
    final active = <Widget>[];
    for (final (_, _, row) in dated) {
      active.add(row(active.isEmpty));
    }
    for (final t in activeTerms) {
      active.add(
        _ring(t.id, MenteeTermRow(term: t, actions: actions, first: active.isEmpty, focused: t.id == focusId)),
      );
    }
    for (final e in enrolments) {
      active.add(MenteeEnrolmentRow(enrolment: e, actions: actions, first: active.isEmpty));
    }

    // --- My Mentors, soonest session first.
    SessionItem? next(Pairing p) => c.feed.nextScheduled(sources, mentorshipId: p.id);
    final rows = soonestFirst(mentors, (p) => next(p)?.at);
    final finished = c.finishedMentors;
    final recommended = (c.recommended.data ?? const <RecommendedMentor>[]).take(3).toList();

    final first = needs.isEmpty;
    return [
      if (needs.isNotEmpty) ...[const SectionTitle(title: 'Action Needed', top: 0), ...needs],
      if (rows.isNotEmpty) ...[
        SectionTitle(title: 'My Mentors', note: 'Soonest Session First', top: first ? 0 : 18),
        for (final p in rows) _mentorRow(context, p, terms, next(p)),
      ] else
        EmptyNote(
          icon: LucideIcons.handshake,
          title: 'No Mentors Yet',
          body: 'Once a mentor accepts your request, they will appear here with your next session.',
          action: 'Find a Mentor',
          onAction: () => actions.links.directory(context),
          compact: needs.isNotEmpty || active.isNotEmpty,
        ),
      if (finished.isNotEmpty)
        FoldLine('Finished', finished.length, children: [for (final p in finished) _finishedRow(context, p, terms)]),
      if (rows.isNotEmpty) LinkLine(label: 'Find Another Mentor', onTap: () => actions.links.directory(context)),
      if (active.isNotEmpty) ...[const SectionTitle(title: 'Active'), ...active],
      if (recommended.isNotEmpty) ...[
        SectionTitle(
          title: 'Recommended for You',
          action: 'Browse All Mentors',
          onAction: () => actions.links.directory(context),
        ),
        for (final m in recommended) _recommendedRow(context, m),
      ],
    ];
  }

  Widget _purchase(ServicePurchase p, bool first) =>
      MenteePurchaseRow(purchase: p, actions: actions, first: first, focused: p.id == focusId);

  /// Wraps the focused row so it can be brought into view once.
  Widget _ring(String id, Widget row) {
    final key = focusKey;
    if (id != focusId || key == null) return row;
    revealOnce(key);
    return KeyedSubtree(key: key, child: row);
  }

  static DateTime? _nextDay(GroupSession s, DateTime now) {
    final days = [...s.occurrences]..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    for (final o in days) {
      if (o.status != 'CANCELLED' && o.scheduledAt.add(Duration(minutes: o.durationMin)).isAfter(now)) {
        return o.scheduledAt;
      }
    }
    return days.isEmpty ? s.scheduledAt : days.last.scheduledAt;
  }

  /// The plan behind a mentorship: the term on the same pairing, running first, else the latest. A term this side
  /// shows nowhere (one cancelled before it was paid) is no plan of it.
  static PlanTerm? _termOf(Pairing p, List<PlanTerm> terms, {bool runningOnly = false}) {
    final mine = [
      for (final t in terms)
        if (t.mentorshipId == p.id && termHomeOf(t) != null) t,
    ];
    final running = mine.where((t) => t.status == 'ACTIVE').firstOrNull;
    if (running != null || runningOnly) return running;
    mine.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return mine.firstOrNull;
  }

  /// A mentor (the approved design, 07): who they are, the kind of mentoring, what is left of the plan, the next step
  /// and session, what was held, then Message and Open. No ⋯ on this side.
  Widget _mentorRow(BuildContext context, Pairing p, List<PlanTerm> terms, SessionItem? next) {
    final now = actions.now;
    final t = _termOf(p, terms, runningOnly: true);
    final allowance = t?.sessionsAllowance ?? 0;
    return PairingPlanRow(
      key: ValueKey('mentor-${p.id}'),
      person: p.mentor,
      subline: mentorRoleLine(title: p.mentor.title, company: p.mentor.company, headline: p.mentor.subline),
      statusLabel: p.status.label,
      statusTone: p.status == PairingStatus.paused ? PillTone.amber : PillTone.mint,
      kindLine: mentorKindLine(p, t, now: now),
      kindIcon: t == null ? LucideIcons.handshake : (t.programme ? LucideIcons.layers : LucideIcons.repeat),
      allowanceUsed: t?.sessionsUsed,
      allowance: allowance > 0 ? allowance : null,
      allowanceText: t != null && allowance > 0 ? termAllowanceLine(t, now: now) : null,
      nextStep: t != null && t.programme ? nextStepLine(t) : null,
      nextLine: next == null ? null : nextSessionLine(next.at, now: now),
      // A plan's allowance says how far through it the member is; a free mentorship counts what was held.
      heldLine: allowance > 0 ? null : heldLine(p),
      onMessage: () => actions.messagePairing(context, p.id),
      onOpen: () => actions.openPairing(context, p.id),
      onPerson: p.mentorProfileId.isEmpty ? null : () => actions.links.mentor(context, p.mentorProfileId),
    );
  }

  /// A mentorship that ended: its pill ("Completed", "Ended") and Open only.
  Widget _finishedRow(BuildContext context, Pairing p, List<PlanTerm> terms) {
    final t = _termOf(p, terms);
    return PairingPlanRow(
      key: ValueKey('mentor-${p.id}'),
      person: p.mentor,
      subline: mentorRoleLine(title: p.mentor.title, company: p.mentor.company, headline: p.mentor.subline),
      statusLabel: p.status.label,
      statusTone: p.status == PairingStatus.completed ? PillTone.blue : PillTone.grey,
      kindLine: mentorKindLine(p, t, now: actions.now),
      kindIcon: t == null ? LucideIcons.handshake : (t.programme ? LucideIcons.layers : LucideIcons.repeat),
      heldLine: heldLine(p),
      onOpen: () => actions.openPairing(context, p.id),
      onPerson: p.mentorProfileId.isEmpty ? null : () => actions.links.mentor(context, p.mentorProfileId),
    );
  }

  /// A mentor the API suggests, with its match.
  Widget _recommendedRow(BuildContext context, RecommendedMentor m) {
    return MentoringCard(
      key: ValueKey('recommended-${m.mentorProfileId}'),
      onTap: () => actions.links.mentor(context, m.mentorProfileId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PersonRow(person: m.person),
          if (m.matchScore != null) MetaLine(icon: LucideIcons.sparkles, text: 'Match score ${m.matchScore!.round()}%'),
        ],
      ),
    );
  }
}
