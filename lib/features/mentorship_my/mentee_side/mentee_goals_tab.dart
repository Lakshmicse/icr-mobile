import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../mentoring_format.dart' show keyWords;
import '../mentoring_models.dart';
import '../sessions/add_goal.dart';
import '../sessions/side_rows.dart' show FoldLine, GoalProgressRow, goalsSummaryLine;
import '../sessions/sides.dart';
import '../widgets/intent_form.dart' show IntentField;
import '../widgets/kit.dart';
import 'mentee_purchases.dart';
import 'mentee_row_actions.dart';

/// My Mentoring Sessions › Goals (contract §4.7; the approved design, 11): the goals agreed with the member's own
/// mentors, then what they want from mentoring (what mentors read and match on), then their matching profile, which
/// names only what is still missing.
class MenteeGoalsTab extends StatelessWidget {
  const MenteeGoalsTab({super.key, required this.actions});

  final MenteeActions actions;

  @override
  Widget build(BuildContext context) {
    final c = actions.controller;
    final my = c.my;
    final loading = (!my.goals.loaded && my.goals.loading) || (!my.intent.loaded && my.intent.loading);
    final failed = !my.goals.loaded && !my.intent.loaded ? (my.goals.error ?? my.intent.error) : null;
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Goals',
      onRefresh: () => c.refreshTab(MenteeTab.goals),
      children: loading || failed != null ? const [] : _rows(context),
    );
  }

  List<Widget> _rows(BuildContext context) {
    final c = actions.controller;
    final my = c.my;
    // Goals with the member's own mentors only: a goal they agreed as someone's mentor is on the other side.
    final mine = {
      for (final p in my.pairings.data ?? const <Pairing>[])
        if (!p.viewerIsMentor) p.id,
    };
    final goals = [
      for (final g in my.goals.data ?? const <PairingGoal>[])
        if (mine.contains(g.mentorshipId)) g,
    ];
    final open = openGoals(goals);
    final finished = finishedGoals(goals);
    final summary = goalsSummaryLine(goals);
    final mentors = c.mentors;
    final criteria = matchingCriteria(my.intent.data, c.matching.data);
    final missing = criteria.where((m) => !m.met).toList();
    final goalsFailed = my.goals.loaded ? null : my.goals.error;
    return [
      const SectionTitle(title: 'Development Goals', top: 0),
      if (goalsFailed != null)
        EmptyNote(
          icon: LucideIcons.cloudOff,
          compact: true,
          title: 'Unable to Load My Goals',
          body: goalsFailed,
          action: 'Try Again',
          onAction: my.goals.load,
        )
      else if (goals.isEmpty)
        EmptyNote(
          icon: LucideIcons.target,
          compact: true,
          title: 'No Goals Yet',
          // The words lead to the button under them; with no mentor to add one with, they say where a goal is set.
          body: mentors.isEmpty
              ? 'Open a mentorship and add one. A goal is what you both work towards.'
              : 'Add one with a mentor. A goal is what you both work towards.',
          // The summary line's own quiet "+ Add Goal" (PNGs 06 and 11), so the button reads the same with goals or none.
          action: mentors.isEmpty ? null : 'Add Goal',
          actionIcon: LucideIcons.plus,
          onAction: mentors.isEmpty ? null : () => _addGoal(context),
        )
      else
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(child: Text(summary ?? '', style: MentoringText.meta)),
              if (mentors.isNotEmpty)
                QuietButton(
                  key: const ValueKey('add-goal'),
                  label: 'Add Goal',
                  icon: LucideIcons.plus,
                  onPressed: () => _addGoal(context),
                ),
            ],
          ),
        ),
      for (final g in open)
        GoalProgressRow(
          key: ValueKey('goal-${g.id}'),
          goal: g,
          onTap: () => actions.openPairing(context, g.mentorshipId),
        ),
      if (finished.isNotEmpty)
        FoldLine(
          'Finished or Dropped',
          finished.length,
          children: [
            for (final g in finished)
              GoalProgressRow(
                key: ValueKey('goal-${g.id}'),
                goal: g,
                onTap: () => actions.openPairing(context, g.mentorshipId),
              ),
          ],
        ),
      if (goals.isNotEmpty) const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
      _IntentCard(intent: my.intent.data, onEdit: () => actions.editIntent(context)),
      const SectionTitle(title: 'My Matching Profile'),
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          '${criteria.length - missing.length} of ${criteria.length} mentor matching criteria completed',
          key: const ValueKey('matching-count'),
          style: MentoringText.meta,
        ),
      ),
      if (missing.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('All mentor matching criteria are complete.', style: MentoringText.body),
        ),
      for (final m in missing) _MissingLine(criterion: m, onTap: () => _fix(context, m)),
      ActionWrap(
        children: [
          SolidButton(
            label: 'Find Matching Mentors',
            icon: LucideIcons.search,
            onPressed: () => actions.findMentorsOn(context, my.intent.data?.focusAreas ?? const []),
          ),
        ],
      ),
    ];
  }

  /// A missing line opens the sheet that sets it: the mobile number is the profile's; the rest are the intent sheet's,
  /// opened at that field (the approved design, 11 (d)).
  Future<void> _fix(BuildContext context, MatchingCriterion m) async {
    if (m.label == 'Mobile Number') {
      await actions.links.openSite(context, '/profile');
      await actions.controller.matching.load();
      return;
    }
    await actions.editIntent(
      context,
      focus: switch (m.label) {
        'Career Stage' => IntentField.careerStage,
        'Mentoring Goals' => IntentField.mentoringGoals,
        'Target Certification' => IntentField.certification,
        'Meeting Frequency' => IntentField.frequency,
        'My Objective' => IntentField.objective,
        _ => null,
      },
    );
  }

  Future<void> _addGoal(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final c = actions.controller;
    final added = await showAddGoalFlow(
      context,
      repository: c.repository,
      pairings: c.mentors,
      chooseTitle: 'Choose a Mentor',
    );
    if (!added) return;
    await c.my.goals.load();
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Goal added.')));
  }
}

/// A matching criterion still missing: an open circle, its name, "Not Added" in amber and a chevron, a tap from the
/// sheet that sets it.
class _MissingLine extends StatelessWidget {
  const _MissingLine({required this.criterion, required this.onTap});

  final MatchingCriterion criterion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          child: InkWell(
            key: ValueKey('missing-${criterion.label}'),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  const Icon(LucideIcons.circle, size: 18, color: AppColors.outline),
                  const SizedBox(width: 10),
                  Expanded(child: Text(criterion.label, style: MentoringText.bodyStrong)),
                  Text(criterion.value, style: MentoringText.meta.copyWith(color: AppColors.amber800)),
                  const SizedBox(width: 6),
                  const Icon(LucideIcons.chevronRight, size: 15, color: AppColors.outlineVariant),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
      ],
    );
  }
}

/// "What You Want from Mentoring": the member's own intent, which mentors read before they answer (copied from My
/// Mentoring's Goals tab); with none yet, the callout that asks for it.
class _IntentCard extends StatelessWidget {
  const _IntentCard({required this.intent, required this.onEdit});

  final MenteeIntent? intent;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final i = intent;
    if (i == null) {
      return Callout(
        key: const ValueKey('intent-set-up'),
        text:
            'Tell mentors what you want from mentoring. A request needs your career stage first. A few '
            'lines about your next step help it get answered.',
        actions: [SolidButton(label: 'Set Up', icon: LucideIcons.pencil, onPressed: onEdit)],
      );
    }
    final objective = i.goalSummary?.trim();
    return MentoringCard(
      key: const ValueKey('intent-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('What You Want from Mentoring', style: MentoringText.cardTitle)),
              StatusPill(
                i.discoverable ? 'Visible to Mentors' : 'Hidden',
                tone: i.discoverable ? PillTone.mint : PillTone.grey,
              ),
            ],
          ),
          MetaLine(icon: LucideIcons.briefcase, text: careerStages[i.careerStage] ?? i.careerStage),
          if (objective != null && objective.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('“$objective”', style: MentoringText.quote),
            ),
          if (i.focusAreas.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final f in i.focusAreas) StatusPill(keyWords(f), tone: PillTone.blue)],
              ),
            ),
          if (i.preferredModes.isNotEmpty || i.cadence != null)
            MetaLine(
              icon: LucideIcons.video,
              text: [
                if (i.preferredModes.isNotEmpty) i.preferredModes.map((m) => meetingModes[m] ?? m).join(', '),
                if (i.cadence != null) cadences[i.cadence] ?? i.cadence!,
              ].join(' · '),
            ),
          ActionWrap(
            children: [QuietButton(label: 'Edit', icon: LucideIcons.pencil, onPressed: onEdit)],
          ),
        ],
      ),
    );
  }
}
