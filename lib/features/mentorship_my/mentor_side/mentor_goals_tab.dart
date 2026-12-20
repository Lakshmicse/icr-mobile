import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../mentoring_models.dart';
import '../sessions/add_goal.dart';
import '../sessions/side_rows.dart';
import '../widgets/kit.dart';
import 'mentor_engagements_controller.dart';
import 'mentor_row_actions.dart';

/// The goals agreed with the people the member mentors, in the order Goals lists them: the open ones by target date
/// (none last), then, folded, the achieved ones (newest first) and the dropped ones. A goal of the member's own, with
/// their own mentor, is the other side's and is left out.
({List<PairingGoal> open, List<PairingGoal> closed}) mentorGoals(List<PairingGoal> goals, Set<String> mentorPairings) {
  final mine = [
    for (final g in goals)
      if (mentorPairings.contains(g.mentorshipId)) g,
  ];
  final open =
      [
        for (final g in mine)
          if (g.status == GoalStatus.open) g,
      ]..sort((a, b) {
        final at = a.targetDate;
        final bt = b.targetDate;
        if (at != null && bt != null && at != bt) return at.compareTo(bt);
        if (at != null && bt == null) return -1;
        if (at == null && bt != null) return 1;
        return a.title.compareTo(b.title);
      });
  final achieved = [
    for (final g in mine)
      if (g.status == GoalStatus.achieved) g,
  ]..sort((a, b) => (b.achievedAt ?? DateTime(0)).compareTo(a.achievedAt ?? DateTime(0)));
  final dropped = [
    for (final g in mine)
      if (g.status == GoalStatus.dropped) g,
  ];
  return (open: open, closed: [...achieved, ...dropped]);
}

/// Goals (the approved design, 06): the summary line with Add Goal at its right (the line the mentee side's Goals
/// reads, `goalsSummaryLine`), the open goals, and the finished or dropped ones folded under them. A goal opens its
/// pairing, where goals are added, progressed and closed.
class MentorGoalsTab extends StatelessWidget {
  const MentorGoalsTab({super.key, required this.controller, required this.actions});

  final MentorEngagementsController controller;
  final MentorRowActions actions;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final goals = c.desk.mentoring.goals;
    final loading = !goals.loaded && goals.error == null;
    final failed = goals.loaded ? null : goals.error;
    final live = c.liveMentees;
    final mentorPairings = {
      for (final p in live) p.id,
      for (final p in c.desk.mentoring.pairings.data ?? const <Pairing>[])
        if (p.viewerIsMentor) p.id,
    };
    final (:open, :closed) = mentorGoals(goals.data ?? const [], mentorPairings);
    Future<void> addGoal() async {
      final added = await showAddGoalFlow(
        context,
        repository: c.repository.mentoring,
        pairings: [
          for (final p in live)
            if (p.status.live) p,
        ],
        chooseTitle: 'Choose a Mentee',
      );
      if (added) await goals.load();
    }

    final canAdd = live.any((p) => p.status.live);
    Widget row(PairingGoal g) => GoalProgressRow(
      key: ValueKey('goal-${g.id}'),
      goal: g,
      onTap: () async {
        await actions.openMentorship(context, g.mentorshipId);
        await goals.load();
      },
    );
    final children = <Widget>[
      if (open.isEmpty && closed.isEmpty)
        EmptyNote(
          icon: LucideIcons.target,
          title: 'No Goals Yet',
          // The words lead to the button under them; with no mentee to add one with, they say where a goal is set.
          body: canAdd
              ? 'Add one with a mentee, and its progress will appear here.'
              : 'A goal is set with a mentee on the mentorship page, and its progress will appear here.',
          // The summary line's own quiet "+ Add Goal" (PNG 06), so the button reads the same with goals or none.
          action: canAdd ? 'Add Goal' : null,
          actionIcon: LucideIcons.plus,
          onAction: canAdd ? addGoal : null,
        )
      else ...[
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 2),
          child: Row(
            children: [
              Expanded(child: Text(goalsSummaryLine([...open, ...closed]) ?? '', style: MentoringText.meta)),
              if (canAdd)
                QuietButton(
                  key: const ValueKey('add-goal'),
                  label: 'Add Goal',
                  icon: LucideIcons.plus,
                  onPressed: addGoal,
                ),
            ],
          ),
        ),
        for (final g in open) row(g),
        if (closed.isNotEmpty)
          FoldLine('Finished or Dropped', closed.length, children: [for (final g in closed) row(g)]),
      ],
    ];
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Goals',
      onRefresh: c.refreshGoals,
      children: loading || failed != null ? const [] : children,
    );
  }
}
