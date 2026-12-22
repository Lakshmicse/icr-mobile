import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/store_rules.dart';
import '../../../core/theme/app_colors.dart';
import '../../mentorship/mentorship_models.dart' show Mentor;
import '../../mentorship/widgets/mentor_card.dart' show MentorCard;
import '../mentee_side/mentee_purchases.dart' show MatchingCriterion, mentorRoleLine, pairingCadences;
import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../my_mentoring_controller.dart' show MentoringSide;
import '../widgets/kit.dart';
import 'overview_cards.dart';
import 'overview_model.dart';

/// Opens a mentor's public profile.
typedef OpenMentor = void Function(String mentorProfileId);

/// How full the matching profile is, 0 to 100: the share of the six signals filled in (the website's `strengthOf`).
int matchingStrength(List<MatchingCriterion> criteria) =>
    criteria.isEmpty ? 0 : (criteria.where((c) => c.met).length * 100 / criteria.length).round();

// --- the mentors mentoring the member -------------------------------------------------------------------------------

/// "My Mentors": each mentor, what the pairing is (a paid programme or plan, or free mentoring), how far through it the
/// member is, and what comes next; with Message and Open.
class OverviewMyMentorsCard extends StatelessWidget {
  const OverviewMyMentorsCard({
    super.key,
    required this.pairings,
    required this.terms,
    required this.upNext,
    required this.go,
    required this.onMentor,
    required this.onMessage,
  });

  final List<Pairing> pairings;

  /// The member's paid terms: a pairing's plan, when it runs under one.
  final List<PlanTerm> terms;

  /// The member's diary, soonest first: each mentor's first entry as the mentee is their next session.
  final List<UpNextEntry> upNext;
  final OverviewGo go;
  final OpenMentor onMentor;
  final void Function(String mentorshipId) onMessage;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('overview-my-mentors'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OverviewHeading(
          title: 'My Mentors',
          note: '${pairings.length} Active',
          action: 'Find Another',
          onAction: () => go(const SiteTarget('/mentorship/mentors')),
        ),
        for (final m in pairings)
          _MentorRow(
            pairing: m,
            term: termOf(m.id, terms),
            next: upNext
                .where(
                  (u) =>
                      u.side == MentoringSide.mentee &&
                      (u.paid ? u.counterpart?.id == m.mentor.id : u.mentorshipId == m.id),
                )
                .firstOrNull,
            go: go,
            onMentor: onMentor,
            onMessage: onMessage,
          ),
      ],
    );
  }
}

class _MentorRow extends StatelessWidget {
  const _MentorRow({
    required this.pairing,
    required this.term,
    required this.next,
    required this.go,
    required this.onMentor,
    required this.onMessage,
  });

  final Pairing pairing;
  final PlanTerm? term;
  final UpNextEntry? next;
  final OverviewGo go;
  final OpenMentor onMentor;
  final void Function(String mentorshipId) onMessage;

  @override
  Widget build(BuildContext context) {
    final m = pairing;
    final t = term;
    final live = t?.status == 'ACTIVE';
    final allowance = live ? t!.sessionsAllowance : 0;
    final used = live ? t!.sessionsUsed.clamp(0, allowance) : 0;
    final step = live ? t!.steps.where((s) => s.isNext).firstOrNull : null;
    final n = next;
    final about = n?.agenda ?? n?.title;
    final String nextLine;
    if (n != null) {
      final when = '${weekdayDay(n.at)}, ${timeLabel(n.at)}';
      nextLine = about == null ? 'Next: $when' : 'Next: $when · $about';
    } else if (step != null) {
      final end = t!.periodEnd;
      nextLine = end == null ? 'Next step: ${step.title}' : 'Next step: ${step.title} · use by ${dayLabel(end)}';
    } else {
      nextLine = 'No session has been booked yet. Open the mentorship to schedule one.';
    }
    final cadence = pairingCadences[m.cadence];
    // Under the name: their title at their company, else the company, else the headline (the website's `mentorPerson`).
    final roleLine = mentorRoleLine(title: m.mentor.title, company: m.mentor.company, headline: m.mentor.subline);
    return MentoringCard(
      key: ValueKey('my-mentor-${m.id}'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (t != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(t.title, style: MentoringText.cardTitle),
            ),
          // A mentor the API sends without a profile id has no page to open: plain words, as the website leaves the
          // name without a link.
          if (m.mentorProfileId.isEmpty)
            PersonRow(person: m.mentor, subline: roleLine)
          else
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => onMentor(m.mentorProfileId),
                child: PersonRow(person: m.mentor, subline: roleLine),
              ),
            ),
          if (t == null || m.status != PairingStatus.active)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (t == null) const StatusPill('Free Mentorship', tone: PillTone.blue),
                  if (t == null && cadence != null) StatusPill(cadence),
                  if (m.status != PairingStatus.active) StatusPill(m.status.label, tone: PillTone.amber),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: allowance > 0
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('Sessions Used', style: MentoringText.meta)),
                          Text('$used of $allowance', style: MentoringText.meta.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 3),
                      OverviewBar(value: used / allowance),
                    ],
                  )
                : Text(
                    '${countLabel(m.sessionsCount, 'session')} · since ${dayLabel(m.startedAt)}',
                    style: MentoringText.meta,
                  ),
          ),
          MetaLine(icon: LucideIcons.calendarClock, text: nextLine, color: n != null ? MentoringColors.green : null),
          ActionWrap(
            top: 10,
            children: [
              QuietButton(
                key: ValueKey('my-mentor-message-${m.id}'),
                label: 'Message',
                icon: LucideIcons.messageSquare,
                onPressed: () => onMessage(m.id),
              ),
              QuietButton(
                key: ValueKey('my-mentor-open-${m.id}'),
                label: 'Open',
                onPressed: () => go(SiteTarget('/mentorship/my/${m.id}')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// --- goals ----------------------------------------------------------------------------------------------------------

/// "Development Goals": what the member and their mentors agreed to work on, open ones first, four of them, each
/// opening its pairing; "Add Goal" opens the first pairing.
class OverviewGoalsCard extends StatelessWidget {
  const OverviewGoalsCard({super.key, required this.goals, required this.go, this.addTarget});

  final List<PairingGoal> goals;
  final OverviewGo go;
  final OverviewTarget? addTarget;

  @override
  Widget build(BuildContext context) {
    final achieved = goals.where((g) => g.status == GoalStatus.achieved).length;
    final indexed = [for (final (i, g) in goals.indexed) (i, g)]
      ..sort((a, b) {
        final ad = a.$2.status == GoalStatus.achieved;
        final bd = b.$2.status == GoalStatus.achieved;
        if (ad != bd) return ad ? 1 : -1;
        return a.$1.compareTo(b.$1);
      });
    final rows = [for (final r in indexed.take(4)) r.$2];
    final add = addTarget;
    return Column(
      key: const ValueKey('overview-goals'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OverviewHeading(
          title: 'Development Goals',
          note: goals.isEmpty ? null : '$achieved of ${goals.length} Achieved',
          action: add == null ? null : 'Add Goal',
          onAction: add == null ? null : () => go(add),
        ),
        if (rows.isEmpty)
          const OverviewQuiet(
            'No goals have been set yet. Goals help you and your mentor focus on specific outcomes. '
            'Set one on any mentorship.',
          )
        else
          for (final g in rows) _GoalRow(goal: g, go: go),
      ],
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({required this.goal, required this.go});

  final PairingGoal goal;
  final OverviewGo go;

  @override
  Widget build(BuildContext context) {
    final g = goal;
    final done = g.status == GoalStatus.achieved;
    final who = (g.counterpartName ?? '').split(RegExp(r'\s+')).first;
    final String line;
    if (done && g.achievedAt != null) {
      line = who.isEmpty ? 'Achieved ${dayLabel(g.achievedAt!)}' : 'With $who · achieved ${dayLabel(g.achievedAt!)}';
    } else if (g.targetDate != null) {
      line = who.isEmpty ? 'Target ${dayLabel(g.targetDate!)}' : 'With $who · Target ${dayLabel(g.targetDate!)}';
    } else {
      line = who.isEmpty ? '' : 'With $who';
    }
    return MentoringCard(
      key: ValueKey('goal-${g.id}'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      onTap: () => go(SiteTarget('/mentorship/my/${g.mentorshipId}')),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? MentoringColors.green : null,
              border: done ? null : Border.all(color: AppColors.outlineVariant, width: 2),
            ),
            child: done ? const Icon(LucideIcons.check, size: 14, color: Colors.white) : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(g.title, style: MentoringText.bodyStrong),
                if (line.isNotEmpty) Text(line, style: MentoringText.meta),
                if (!done) ...[const SizedBox(height: 6), OverviewBar(value: g.progress / 100)],
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (done)
            const StatusPill('Achieved', tone: PillTone.mint)
          else
            Text('${g.progress}%', style: MentoringText.cardTitle.copyWith(color: AppColors.primary)),
        ],
      ),
    );
  }
}

// --- the rail: matching, plans, recommended and saved mentors ---------------------------------------------------------

/// "My Matching Profile": how much of what mentors are matched on is filled in, what is missing, and the way to the
/// goals form (Mentoring Sessions' My Goals). Drawn only while a signal is missing: a card with nothing left to do goes
/// (owner, 14 Nov 2026), and comes back when a signal does. The Overview mounts it once the two reads that decide it
/// have answered ([OverviewFirstVisit.showMatching]), so a complete member never sees it come and go.
class OverviewMatchingCard extends StatelessWidget {
  const OverviewMatchingCard({super.key, required this.criteria, required this.go});

  final List<MatchingCriterion> criteria;
  final OverviewGo go;

  @override
  Widget build(BuildContext context) {
    final strength = matchingStrength(criteria);
    final missing = [
      for (final c in criteria)
        if (!c.met) c,
    ];
    if (missing.isEmpty) return const SizedBox.shrink();
    final done = criteria.length - missing.length;
    return Column(
      key: const ValueKey('overview-matching'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OverviewHeading(title: 'My Matching Profile'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '$strength%',
              key: const ValueKey('matching-strength'),
              style: MentoringText.statValue.copyWith(fontSize: 24, color: AppColors.primary),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text('$done of ${criteria.length} mentor matching criteria completed', style: MentoringText.meta),
            ),
          ],
        ),
        const SizedBox(height: 6),
        OverviewBar(value: strength / 100, color: strength >= 80 ? MentoringColors.green : AppColors.primary),
        const SizedBox(height: 10),
        Text('Missing Information', style: MentoringText.bodyStrong),
        for (final c in missing)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text('• ${c.label}', style: MentoringText.body),
          ),
        ActionWrap(
          top: 10,
          children: [
            QuietButton(
              key: const ValueKey('matching-goals'),
              label: 'Complete in My Goals',
              icon: LucideIcons.arrowRight,
              onPressed: () => go(const TabTarget('purchases', sub: 'goals')),
            ),
          ],
        ),
      ],
    );
  }
}

/// "My Plans": the paid terms running now, the sessions left on each and when they lapse. Nothing without one.
class OverviewPlansCard extends StatelessWidget {
  const OverviewPlansCard({super.key, required this.terms, required this.go});

  final List<PlanTerm> terms;
  final OverviewGo go;

  @override
  Widget build(BuildContext context) {
    final live = [
      for (final t in terms)
        if (t.status == 'ACTIVE') t,
    ];
    if (live.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('overview-plans'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OverviewHeading(title: 'My Plans'),
        for (final t in live)
          MentoringCard(
            key: ValueKey('plan-${t.id}'),
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t.title, style: MentoringText.bodyStrong),
                Text(
                  [
                    'With ${t.counterpart?.name ?? 'your mentor'}',
                    if (t.periodEnd != null) 'use by ${dayLabel(t.periodEnd!)}',
                  ].join(' · '),
                  style: MentoringText.meta,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: Text('Sessions Left', style: MentoringText.meta)),
                    Text(
                      '${t.sessionsLeft} of ${t.sessionsAllowance}',
                      style: MentoringText.meta.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                OverviewBar(value: t.sessionsAllowance == 0 ? 0 : t.sessionsLeft / t.sessionsAllowance),
              ],
            ),
          ),
        OverviewFooterLink(label: 'See Mentoring Sessions', onTap: () => go(const TabTarget('purchases'))),
      ],
    );
  }
}

/// A mentor in a rail card: photo, name, one line, and something at the end; opens their profile.
class _RailMentor extends StatelessWidget {
  const _RailMentor({required this.id, required this.person, required this.onMentor, this.line, this.trailing});

  final String id;
  final Person person;
  final String? line;
  final Widget? trailing;
  final OpenMentor onMentor;

  @override
  Widget build(BuildContext context) {
    return MentoringCard(
      key: ValueKey('rail-mentor-$id'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      onTap: () => onMentor(id),
      child: PersonRow(person: person, subline: line, trailing: trailing),
    );
  }
}

/// "Recommended for You": the mentors the matching engine ranks first, three of them, with how well each matches.
/// Nothing when the plan gives no recommendations.
class OverviewRecommendedCard extends StatelessWidget {
  const OverviewRecommendedCard({super.key, required this.mentors, required this.go, required this.onMentor});

  final List<RecommendedMentor> mentors;
  final OverviewGo go;
  final OpenMentor onMentor;

  @override
  Widget build(BuildContext context) {
    if (mentors.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('overview-recommended'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OverviewHeading(title: 'Recommended for You', titleIcon: LucideIcons.sparkles),
        for (final r in mentors.take(3))
          _RailMentor(
            id: r.mentorProfileId,
            person: r.person,
            onMentor: onMentor,
            trailing: r.matchScore == null ? null : StatusPill('${r.matchScore!.round()}% Match', tone: PillTone.mint),
          ),
        OverviewFooterLink(label: 'Browse All Mentors', onTap: () => go(const SiteTarget('/mentorship/mentors'))),
      ],
    );
  }
}

/// "Saved Mentors": the member's shortlist, three of it, and the way to the whole list. Nothing when it is empty.
class OverviewSavedCard extends StatelessWidget {
  const OverviewSavedCard({super.key, required this.saved, required this.go, required this.onMentor});

  final List<SavedMentor> saved;
  final OverviewGo go;
  final OpenMentor onMentor;

  @override
  Widget build(BuildContext context) {
    if (saved.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('overview-saved'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OverviewHeading(title: 'Saved Mentors', note: '${saved.length}'),
        for (final m in saved.take(3))
          _RailMentor(id: m.mentorProfileId, person: m.person, line: m.headline, onMentor: onMentor),
        OverviewFooterLink(label: 'See All Saved', onTap: () => go(const TabTarget('saved'))),
      ],
    );
  }
}

// --- the first visit ------------------------------------------------------------------------------------------------

enum _StepState { done, now, todo }

/// What a member with no mentor and no mentee sees: four steps to a first mentor, where they are on them, mentors to
/// start from (recommended, else saved, as the directory's cards, as the website's first visit draws them), how full
/// their matching profile is, their free requests, and group sessions for someone not ready for 1:1.
class OverviewFirstVisit extends StatelessWidget {
  const OverviewFirstVisit({
    super.key,
    required this.criteria,
    required this.pendingOutgoing,
    required this.quota,
    required this.recommended,
    required this.saved,
    required this.showMatching,
    required this.go,
    required this.onMentor,
  });

  final List<MatchingCriterion> criteria;

  /// Requests waiting on mentors: step three is done once there is one.
  final int pendingOutgoing;
  final MentoringQuota? quota;
  final List<RecommendedCard> recommended;
  final List<SavedMentor> saved;

  /// The reads behind the matching card have answered: before, a complete member's mobile number still reads as
  /// missing, and the card would show and then go.
  final bool showMatching;
  final OverviewGo go;
  final OpenMentor onMentor;

  @override
  Widget build(BuildContext context) {
    final done = criteria.where((c) => c.met).length;
    // The goals form calls goals done at half the signals; this guide agrees.
    final goalsDone = matchingStrength(criteria) >= 50;
    final asked = pendingOutgoing > 0;
    final states = [
      goalsDone ? _StepState.done : _StepState.now,
      asked
          ? _StepState.done
          : goalsDone
          ? _StepState.now
          : _StepState.todo,
      asked ? _StepState.done : _StepState.todo,
      asked && goalsDone ? _StepState.now : _StepState.todo,
    ];
    final current = states.indexOf(_StepState.now) + 1;
    final limit = quota?.pendingLimit;
    final recs = recommended.take(3).toList();
    return Column(
      key: const ValueKey('overview-first-visit'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OverviewHeading(title: 'Start My Mentoring', note: current > 0 ? 'Step $current of 4' : null),
        _Step(
          n: 1,
          state: states[0],
          title: 'Tell Mentors What You Want',
          body:
              '$done of ${criteria.length} done. Mentors read your goals before they reply, and they decide who you are '
              'matched with.',
          action: states[0] == _StepState.done
              ? null
              : SolidButton(
                  key: const ValueKey('step-goals'),
                  label: 'Finish My Goals',
                  onPressed: () => go(const TabTarget('purchases', sub: 'goals')),
                ),
        ),
        _Step(
          n: 2,
          state: states[1],
          title: 'Find a Mentor Who Has Done It',
          body: 'Browse the directory by expertise and open places. Save the ones you like to compare them later.',
          action: states[1] == _StepState.now
              ? SolidButton(
                  key: const ValueKey('step-browse'),
                  label: 'Browse Mentors',
                  onPressed: () => go(const SiteTarget('/mentorship/mentors')),
                )
              : QuietButton(
                  key: const ValueKey('step-browse'),
                  label: 'Browse Mentors',
                  onPressed: () => go(const SiteTarget('/mentorship/mentors')),
                ),
        ),
        _Step(
          n: 3,
          state: states[2],
          title: 'Send a Request',
          body: limit != null
              ? 'Say what you are working on. You can have ${countLabel(limit, 'request')} waiting at a time on the '
                    'free plan.'
              : 'Say what you are working on. Mentors read it before they answer.',
          action: asked
              ? QuietButton(
                  key: const ValueKey('step-requests'),
                  label: 'See My Requests',
                  onPressed: () => go(const TabTarget('purchases', sub: 'requests')),
                )
              : null,
        ),
        _Step(
          n: 4,
          state: states[3],
          title: 'Meet and Agree Goals',
          body: 'Your first session sets the goals you work towards together. They show up here.',
          last: true,
        ),
        if (recs.isNotEmpty)
          Column(
            key: const ValueKey('overview-recommended'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OverviewHeading(
                title: 'Recommended for You',
                titleIcon: LucideIcons.sparkles,
                action: 'Browse All Mentors',
                onAction: () => go(const SiteTarget('/mentorship/mentors')),
              ),
              _MentorCards(
                mentors: [for (final r in recs) r.card],
                matches: {
                  for (final r in recs)
                    if (r.row.matchScore != null) r.card.id: r.row.matchScore!,
                },
                onMentor: onMentor,
              ),
            ],
          )
        else if (saved.isNotEmpty) ...[
          OverviewHeading(title: 'My Saved Mentors', action: 'See All', onAction: () => go(const TabTarget('saved'))),
          _MentorCards(mentors: [for (final m in saved.take(3)) savedMentorCard(m)], onMentor: onMentor),
        ],
        if (showMatching) OverviewMatchingCard(criteria: criteria, go: go),
        if (limit != null) _QuotaCard(pending: quota!.pending, limit: limit, go: go),
        const OverviewHeading(title: 'Not Ready for 1:1?'),
        Text('Join a group session: one mentor, a few members and one topic.', style: MentoringText.body),
        ActionWrap(
          top: 10,
          children: [
            QuietButton(
              key: const ValueKey('see-group-sessions'),
              label: 'See Group Sessions',
              icon: LucideIcons.users,
              onPressed: () => go(const SiteTarget('/mentorship/groups')),
            ),
          ],
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.n,
    required this.state,
    required this.title,
    required this.body,
    this.action,
    this.last = false,
  });

  final int n;
  final _StepState state;
  final String title;
  final String body;
  final Widget? action;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = switch (state) {
      _StepState.done => (MentoringColors.green, Colors.white),
      _StepState.now => (AppColors.primary, Colors.white),
      _StepState.todo => (AppColors.surfaceContainer, AppColors.outline),
    };
    return Column(
      key: ValueKey('step-$n'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
                child: state == _StepState.done
                    ? Icon(LucideIcons.check, size: 14, color: ink, semanticLabel: 'Done')
                    : Text('$n', style: MentoringText.pill.copyWith(color: ink, fontSize: 11)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: state == _StepState.todo
                          ? MentoringText.cardTitle.copyWith(color: AppColors.onSurfaceVariant)
                          : MentoringText.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(body, style: MentoringText.body),
                    if (action != null) ActionWrap(top: 8, children: [action!]),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!last) const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
      ],
    );
  }
}

/// "Requests": how many of the free plan's waiting requests are in use, and the plan that lifts the limit.
class _QuotaCard extends StatelessWidget {
  const _QuotaCard({required this.pending, required this.limit, required this.go});

  final int pending;
  final int limit;
  final OverviewGo go;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('overview-quota'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OverviewHeading(title: 'Requests'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('$pending', style: MentoringText.statValue.copyWith(fontSize: 24, color: AppColors.primary)),
            const SizedBox(width: 8),
            Expanded(child: Text('of $limit free requests in use', style: MentoringText.meta)),
          ],
        ),
        const SizedBox(height: 6),
        OverviewBar(value: limit == 0 ? 0 : pending / limit),
        const SizedBox(height: 8),
        // Career Plus is a link inside the sentence, as the website's `freeLimitNote` writes it.
        if (StoreRules.offersPlans)
          OverviewLinkText(
            key: const ValueKey('career-plus'),
            before: 'Free members can have ${countLabel(limit, 'request')} waiting at a time. ',
            link: 'Career Plus',
            after: ' removes the limit.',
            onTap: () => go(const SiteTarget('/career/plans')),
          )
        else
          Text(
            'Free members can have ${countLabel(limit, 'request')} waiting at a time.',
            key: const ValueKey('free-limit'),
            style: MentoringText.meta,
          ),
      ],
    );
  }
}

/// A saved mentor as the directory's card draws one: the photo, the name and their line (the saved list carries no
/// cover, role or expertise, so the card shows the brand band and the headline).
Mentor savedMentorCard(SavedMentor m) => Mentor(
  id: m.mentorProfileId,
  userId: m.person.id.isEmpty ? null : m.person.id,
  name: m.person.name,
  headline: m.headline ?? m.person.subline,
  avatar: m.person.photo,
  rating: m.rating,
  ratingCount: m.ratingCount,
);

/// Mentors as the directory draws them, its cards two to a row and as tall as the taller, each opening the profile
/// (the website's first visit draws its directory cards). A recommended mentor's card ends with how well they match,
/// where the directory card's one pill sits (the website's card carries its match ring).
class _MentorCards extends StatelessWidget {
  const _MentorCards({required this.mentors, required this.onMentor, this.matches = const {}});

  final List<Mentor> mentors;

  /// 0 to 100, by mentor profile id; a card without one has no pill.
  final Map<String, double> matches;
  final OpenMentor onMentor;

  /// Under a card's last line, and the room its match pill takes there.
  static const _foot = 8.0;
  static const _pillRoom = 26.0;

  @override
  Widget build(BuildContext context) {
    final rows = (mentors.length + 1) ~/ 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _card(mentors[i * 2])),
                const SizedBox(width: 8),
                Expanded(child: i * 2 + 1 < mentors.length ? _card(mentors[i * 2 + 1]) : const SizedBox.shrink()),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _card(Mentor m) {
    final score = matches[m.id];
    final card = MentorCard(
      key: ValueKey('first-visit-mentor-${m.id}'),
      mentor: m,
      onTap: () => onMentor(m.id),
      bottomPad: score == null ? _foot : _foot + _pillRoom,
    );
    if (score == null) return card;
    return Stack(
      fit: StackFit.expand,
      children: [
        card,
        Positioned(
          left: 0,
          right: 0,
          bottom: _foot + 2,
          // The card itself takes the tap.
          child: IgnorePointer(
            child: Center(child: StatusPill('${score.round()}% Match', tone: PillTone.mint)),
          ),
        ),
      ],
    );
  }
}
