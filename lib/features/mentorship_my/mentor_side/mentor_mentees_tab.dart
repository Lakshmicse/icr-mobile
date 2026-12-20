import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../sessions/session_items.dart';
import '../sessions/side_rows.dart';
import '../sessions/sides.dart' show MentoringSide;
import '../widgets/kit.dart';
import 'mentor_asks.dart';
import 'mentor_engagements_controller.dart';
import 'mentor_row_actions.dart';

/// One person the member mentors, with the words their row draws (the approved design, 03): a free mentorship, an
/// ongoing plan or a programme, each read from the pairing, the sold term on it and its next session.
class MenteeRowData {
  const MenteeRowData({required this.pairing, required this.now, this.term, this.next, this.finished = false});

  final Pairing pairing;

  /// The sold term ACTIVE on the pairing (a live row), or its latest sold term (a finished row).
  final PlanTerm? term;

  /// The earliest booked session of the pairing on the mentor side's Upcoming.
  final SessionItem? next;
  final bool finished;
  final DateTime now;

  Person get person => pairing.mentee;

  String get statusLabel => pairing.status.label;

  PillTone get statusTone => switch (pairing.status) {
    PairingStatus.active => PillTone.mint,
    PairingStatus.paused => PillTone.amber,
    PairingStatus.completed => PillTone.blue,
    PairingStatus.endedEarly => PillTone.grey,
  };

  /// "Free Mentorship · Every Two Weeks · Since 14 Sep", "Monthly Mentoring Plan · Ongoing Plan · ₹2,500/month",
  /// "Chiller Plant Reliability Programme · Programme · 6 sessions in order".
  String get kindLine {
    final t = term;
    if (t == null) {
      final cadence = mentoringCadences[pairing.cadence];
      return ['Free Mentorship', ?cadence, 'Since ${dayLabel(pairing.startedAt, now: now)}'].join(' · ');
    }
    if (t.programme) {
      final n = t.steps.isNotEmpty ? t.steps.length : t.sessionsAllowance;
      return '${t.title} · Programme · ${countLabel(n, 'session')} in order';
    }
    return '${t.title} · Ongoing Plan · ${planPriceWords(t)}';
  }

  IconData get kindIcon => switch (term) {
    null => LucideIcons.handshake,
    final PlanTerm t when t.programme => LucideIcons.layers,
    _ => LucideIcons.repeat,
  };

  int? get allowance => (term?.sessionsAllowance ?? 0) > 0 ? term!.sessionsAllowance : null;
  int? get allowanceUsed => allowance == null ? null : term!.sessionsUsed;

  /// "1 of 2 sessions left · ends 31 Dec".
  String? get allowanceText {
    final t = term;
    if (allowance == null || t == null) return null;
    final end = t.periodEnd == null ? '' : ' · ends ${dayLabel(t.periodEnd!, now: now)}';
    return '${sessionsLeft(t.sessionsLeft, t.sessionsAllowance)}$end';
  }

  /// "Next step: Step 4 of 6 · Condenser Water Treatment": the programme's first step not yet held.
  String? get nextStep {
    final t = term;
    if (finished || t == null || !t.programme || t.steps.isEmpty) return null;
    final steps = [...t.steps]..sort((a, b) => a.position.compareTo(b.position));
    for (var i = 0; i < steps.length; i++) {
      if (!steps[i].done) return 'Next step: Step ${i + 1} of ${steps.length} · ${steps[i].title}';
    }
    return null;
  }

  /// "Next: Mon 7 Dec, 6:00 PM (today)".
  String? get nextLine {
    final n = next;
    if (finished || n == null) return null;
    return 'Next: ${whenLabel(n.at, now: now)} (${daysFromNow(n.at, now: now)})';
  }

  /// "5 sessions held · 5 hr" on a free mentorship (a plan's allowance says it there).
  String? get heldLine {
    if (term != null) return null;
    final p = pairing;
    return p.sessionsCount == 0
        ? 'No sessions held yet'
        : '${countLabel(p.sessionsCount, 'session')} held · ${minutesLabel(p.totalMinutes)}';
  }
}

/// The mentor's mentees, live and finished.
class MenteeRows {
  const MenteeRows({this.live = const [], this.finished = const []});

  final List<MenteeRowData> live;
  final List<MenteeRowData> finished;

  /// "3 Active · 1 Paused" (a part with none left out), in Title Case as the Overview's Mentees heading counts them
  /// ("1 Active", R2-4); null with no live mentee.
  String? get countLine {
    if (live.isEmpty) return null;
    final active = live.where((r) => r.pairing.status == PairingStatus.active).length;
    final paused = live.length - active;
    return [if (active > 0) '$active Active', if (paused > 0) '$paused Paused'].join(' · ');
  }
}

/// The rows of Mentees (contract §3.3): the live pairings as mentor ([roster]), each with the sold term ACTIVE on it,
/// the soonest session first (none last, then by name); then the finished pairings as mentor from [pairings], each with
/// its latest sold term, the most recently ended first. [nextOf] is the pairing's next session on Upcoming.
MenteeRows buildMenteeRows({
  required List<Pairing> roster,
  required List<Pairing> pairings,
  required List<PlanTerm> terms,
  required SessionItem? Function(String mentorshipId) nextOf,
  required DateTime now,
}) {
  PlanTerm? activeTerm(String id) => terms.where((t) => t.mentorshipId == id && t.status == 'ACTIVE').firstOrNull;
  PlanTerm? latestTerm(String id) =>
      ([...terms.where((t) => t.mentorshipId == id)]..sort((a, b) => b.createdAt.compareTo(a.createdAt))).firstOrNull;

  final live =
      [
        for (final p in roster)
          if (p.status.live) MenteeRowData(pairing: p, term: activeTerm(p.id), next: nextOf(p.id), now: now),
      ]..sort((a, b) {
        final an = a.next?.at;
        final bn = b.next?.at;
        if (an != null && bn != null && an != bn) return an.compareTo(bn);
        if (an != null && bn == null) return -1;
        if (an == null && bn != null) return 1;
        return a.person.name.toLowerCase().compareTo(b.person.name.toLowerCase());
      });
  final liveIds = {for (final r in live) r.pairing.id};
  final finished =
      [
        for (final p in pairings)
          if (p.viewerIsMentor && !p.status.live && !liveIds.contains(p.id))
            MenteeRowData(pairing: p, term: latestTerm(p.id), finished: true, now: now),
      ]..sort(
        (a, b) =>
            (b.pairing.completedAt ?? b.pairing.startedAt).compareTo(a.pairing.completedAt ?? a.pairing.startedAt),
      );
  return MenteeRows(live: live, finished: finished);
}

/// Mentees (the approved design, 03): everyone the member mentors, free mentorships and paid plans together, the
/// soonest session first, with the finished ones folded under them; then, as the website's My Mentees has them
/// (`WorkWorkspace.tsx`, device check 10 Dec 2026), the plans that have closed, paid for or not, folded under Past
/// Plans in the order the API sends them (the newest first).
class MentorMenteesTab extends StatelessWidget {
  const MentorMenteesTab({super.key, required this.controller, required this.actions, required this.ring});

  final MentorEngagementsController controller;
  final MentorRowActions actions;
  final MentorRing ring;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final d = c.desk;
    final loading = !d.roster.loaded && d.roster.error == null;
    final failed = d.roster.loaded ? null : d.roster.error;
    final sources = c.sources;
    final rows = buildMenteeRows(
      roster: d.roster.data ?? const [],
      pairings: d.mentoring.pairings.data ?? const [],
      terms: d.terms.data ?? const [],
      nextOf: (id) => c.feed.nextScheduled(sources, mentorshipId: id),
      now: c.now,
    );
    final past = [...?d.terms.data?.where(isClosedTerm)];
    // A closed plan a notice or a link names is rung in Past Plans, not as the finished pairing it was sold on.
    final pastRinged = ring.id != null && past.any((t) => t.id == ring.id);
    bool named(MenteeRowData r) =>
        ring.id != null && (r.pairing.id == ring.id || (!pastRinged && r.term != null && r.term!.id == ring.id));
    final ringed = rows.live.where(named).firstOrNull ?? rows.finished.where(named).firstOrNull;
    Widget row(MenteeRowData r) {
      final focused = identical(r, ringed);
      final p = r.pairing;
      final drawn = PairingPlanRow(
        key: ValueKey('mentee-${p.id}'),
        person: r.person,
        statusLabel: r.statusLabel,
        statusTone: r.statusTone,
        kindLine: r.kindLine,
        kindIcon: r.kindIcon,
        allowanceUsed: r.allowanceUsed,
        allowance: r.allowance,
        allowanceText: r.allowanceText,
        nextStep: r.nextStep,
        nextLine: r.nextLine,
        heldLine: r.heldLine,
        onOpen: () => actions.openMentorship(context, p.id),
        onMessage: r.finished ? null : () => actions.links.messagePairing(context, c.repository.mentoring, p.id),
        onPerson: () => actions.openMember(context, r.person),
        menu: r.finished ? const [] : actions.menteeMenu(context, p, r.term),
        focused: focused,
      );
      return focused ? ring.wrap(drawn) : drawn;
    }

    Widget pastPlan(PlanTerm t) {
      final focused = pastRinged && t.id == ring.id;
      final who = t.counterpart;
      final drawn = ClosedRow(
        key: ValueKey('closed-${t.id}'),
        data: closedTerm(t, MentoringSide.mentor),
        onTap: t.mentorshipId == null ? null : () => actions.openMentorship(context, t.mentorshipId!),
        // The mentee's face opens their profile, as on a Mentees row (R2-6).
        onPerson: who == null ? null : () => actions.openMember(context, who),
        buttons: actions.closedTermButtons(context, t),
        menu: actions.closedTermMenu(context, t),
        focused: focused,
      );
      return focused ? ring.wrap(drawn) : drawn;
    }

    final count = rows.countLine;
    final children = <Widget>[
      if (rows.live.isEmpty)
        EmptyNote(
          icon: LucideIcons.users,
          compact: rows.finished.isNotEmpty || past.isNotEmpty,
          title: 'No Mentees Yet',
          body:
              'When you accept a request or a member pays for a plan, your mentee will appear here, with their '
              'sessions, goals and notes.',
          action: 'Open Offerings',
          onAction: () => actions.links.openSite(context, '/mentorship/mentor?tab=services'),
        )
      else ...[
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 2),
          child: Row(
            children: [
              Expanded(child: Text(count!, style: MentoringText.meta)),
              Text('Soonest Session First', style: MentoringText.meta),
            ],
          ),
        ),
        for (final r in rows.live) row(r),
      ],
      // Each fold keeps its own open or closed state when the other comes or goes.
      if (rows.finished.isNotEmpty)
        FoldLine(
          'Finished',
          rows.finished.length,
          key: const ValueKey('mentees-finished'),
          initiallyOpen: (ring.fold == MentorFold.finished && !pastRinged) || (ringed != null && ringed.finished),
          children: [for (final r in rows.finished) row(r)],
        ),
      if (past.isNotEmpty)
        FoldLine(
          'Past Plans',
          past.length,
          key: const ValueKey('mentees-past-plans'),
          initiallyOpen: pastRinged,
          children: [for (final t in past) pastPlan(t)],
        ),
    ];
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Mentees',
      onRefresh: c.refreshMentees,
      cacheExtent: 4000,
      children: loading || failed != null ? const [] : children,
    );
  }
}
