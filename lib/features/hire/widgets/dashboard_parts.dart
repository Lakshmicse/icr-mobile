import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/store_rules.dart';
import '../../../core/theme/app_colors.dart';
import '../../career/career_format.dart' show groupIndian;
import '../../jobs/employer/applicants_controller.dart' show stageWord;
import '../hire_models.dart';
import '../hire_rules.dart';
import '../hire_words.dart';
import 'hire_kit.dart';

/// The pieces of the Hire dashboard, drawn as the website's workspace frame (`workspace/frame.tsx`) is on a phone:
/// one column, full width, hairlines between rows and sections, no boxes.

/// A section's heading: its title, a small count beside it, and a link at the right.
class HireHeading extends StatelessWidget {
  const HireHeading({super.key, required this.title, this.count, this.link, this.onLink, this.linkKey});

  final String title;

  /// Grey words beside the title ("3 items").
  final String? count;
  final String? link;
  final VoidCallback? onLink;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(title, style: HireText.section),
                if (count != null) Text(count!, style: HireText.meta),
              ],
            ),
          ),
          if (link != null)
            Semantics(
              button: true,
              child: InkWell(
                key: linkKey,
                onTap: onLink,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Text(link!, style: HireText.link),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A centred spinner inside a section.
class SectionSpinner extends StatelessWidget {
  const SectionSpinner({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 18),
    child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
  );
}

/// A grey sentence where a section has nothing to list.
class SectionQuiet extends StatelessWidget {
  const SectionQuiet(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    child: Text(text, style: HireText.body),
  );
}

IconData _needGlyph(HireNeedKind kind) => switch (kind) {
  HireNeedKind.newApplications => LucideIcons.userRoundSearch,
  HireNeedKind.interviewsToday => LucideIcons.calendarClock,
  HireNeedKind.feedbackDue => LucideIcons.messageSquareText,
  HireNeedKind.verifyCompany => LucideIcons.shieldCheck,
};

/// "Needs You": what is waiting, one row each, most urgent first, the first row's button filled. With nothing
/// waiting it says so rather than disappearing, so the page does not jump.
class NeedsSection extends StatelessWidget {
  const NeedsSection({super.key, required this.needs, required this.loading, required this.onAction});

  final List<HireNeed> needs;
  final bool loading;
  final ValueChanged<HireNeed> onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('needs-you'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HireHeading(title: needsYou, count: needs.isEmpty ? null : itemCount(needs.length)),
        const HireRule(),
        if (loading && needs.isEmpty)
          const SectionSpinner()
        else if (needs.isEmpty)
          Padding(
            key: const ValueKey('needs-all-caught-up'),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                const Icon(LucideIcons.circleCheck, size: 20, color: AppColors.success),
                const SizedBox(width: 10),
                Expanded(child: Text(allCaughtUp, style: HireText.body)),
              ],
            ),
          )
        else
          for (final (i, n) in needs.indexed) ...[
            if (i > 0) const HireRule(),
            _NeedRow(need: n, first: i == 0, onAction: () => onAction(n)),
          ],
        const HireRule(),
      ],
    );
  }
}

class _NeedRow extends StatelessWidget {
  const _NeedRow({required this.need, required this.first, required this.onAction});

  final HireNeed need;
  final bool first;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = need.warning
        ? (AppColors.amber100, AppColors.amber800)
        : (AppColors.chipEmphasis, AppColors.primary);
    return Padding(
      key: ValueKey('need-${need.id}'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon: _needGlyph(need.kind), fill: fill, ink: ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(need.text, style: HireText.bodyStrong),
                if (need.meta != null) Text(need.meta!, style: HireText.meta),
                const SizedBox(height: 8),
                HireButton(
                  key: ValueKey('need-action-${need.id}'),
                  label: need.action,
                  filled: first,
                  onPressed: onAction,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the four figures: a label, a value ("–" while it is not in), a note, and where it leads.
class HireFigure {
  const HireFigure({required this.id, required this.label, required this.value, this.note, this.onTap});

  final String id;
  final String label;

  /// The figure, grouped; null while loading or when its source failed, shown as a dash, never a zero.
  final int? value;
  final String? note;
  final VoidCallback? onTap;
}

/// The figures two by two, hairlines between them (My Mentoring's Overview figures).
class FigureGrid extends StatelessWidget {
  const FigureGrid({super.key, required this.figures, this.empty = noFigure});

  final List<HireFigure> figures;

  /// What a figure not in yet reads.
  final String empty;

  @override
  Widget build(BuildContext context) {
    final rows = [for (var i = 0; i < figures.length; i += 2) figures.sublist(i, (i + 2).clamp(0, figures.length))];
    return Column(
      key: const ValueKey('figures'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, f) in row.indexed) ...[
                  if (i > 0) const VerticalDivider(width: 1, thickness: 1, color: AppColors.cardRule),
                  Expanded(
                    child: _FigureCell(figure: f, empty: empty),
                  ),
                ],
                if (row.length == 1) const Expanded(child: SizedBox()),
              ],
            ),
          ),
          const HireRule(),
        ],
      ],
    );
  }
}

class _FigureCell extends StatelessWidget {
  const _FigureCell({required this.figure, required this.empty});

  final HireFigure figure;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final f = figure;
    final v = f.value;
    return InkWell(
      key: ValueKey('figure-${f.id}'),
      onTap: f.onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(f.label, style: HireText.bodyStrong),
            const SizedBox(height: 2),
            Text(v == null ? empty : groupIndian(v), key: ValueKey('figure-${f.id}-value'), style: HireText.figure),
            if (f.note != null) Text(f.note!, style: HireText.meta),
          ],
        ),
      ),
    );
  }
}

/// "How Far Candidates Got": one bar per stage, each scaled to the largest, the count at its end; the plan's lock
/// under the bars when the plan leaves the funnel out.
class FunnelBars extends StatelessWidget {
  const FunnelBars({super.key, required this.steps, required this.loading, this.lock});

  final List<FunnelStep> steps;
  final bool loading;
  final Widget? lock;

  @override
  Widget build(BuildContext context) {
    final max = steps.fold<int>(1, (m, s) => s.count > m ? s.count : m);
    return Column(
      key: const ValueKey('bars-funnel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(funnelTitle, style: HireText.section),
              const SizedBox(height: 2),
              Text(funnelNote, style: HireText.meta),
            ],
          ),
        ),
        if (loading && steps.isEmpty) const SectionSpinner(),
        for (final s in steps)
          Padding(
            key: ValueKey('funnel-${s.stage}'),
            padding: const EdgeInsets.fromLTRB(16, 5, 16, 5),
            child: Row(
              children: [
                Expanded(flex: 2, child: Text(stageWord(s.stage), style: HireText.body)),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 10,
                      child: Stack(
                        children: [
                          const Positioned.fill(child: ColoredBox(color: AppColors.surfaceContainer)),
                          FractionallySizedBox(
                            widthFactor: (s.count / max).clamp(0.0, 1.0),
                            heightFactor: 1,
                            child: const ColoredBox(color: AppColors.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 32),
                  child: Text(
                    groupIndian(s.count),
                    key: ValueKey('funnel-${s.stage}-value'),
                    textAlign: TextAlign.end,
                    style: HireText.bodyStrong,
                  ),
                ),
              ],
            ),
          ),
        ?lock,
        const SizedBox(height: 8),
        const HireRule(),
      ],
    );
  }
}

/// Stands in for figures the viewer's plans leave out: a lock, the heading, the server's sentence and the way to
/// the plans that include them. Hairlines above and below, no box.
class PlanLockStrip extends StatelessWidget {
  const PlanLockStrip({
    super.key,
    required this.title,
    required this.message,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('plan-lock'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        const HireRule(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconTile(icon: LucideIcons.lock),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: HireText.bodyStrong),
                    Text(message, key: const ValueKey('plan-lock-message'), style: HireText.body),
                    // No plan button in the App Store build, which offers no plan (see [StoreRules.offersPlans]).
                    if (StoreRules.offersPlans) ...[
                      const SizedBox(height: 8),
                      HireButton(key: const ValueKey('plan-lock-plans'), label: action, onPressed: onAction),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Busiest Jobs": at most five, each a job's title (which opens its applicants) over its counts.
class TopJobsList extends StatelessWidget {
  const TopJobsList({super.key, required this.jobs, required this.loading, required this.onAll, required this.onJob});

  final List<TopJob> jobs;
  final bool loading;
  final VoidCallback onAll;
  final ValueChanged<TopJob> onJob;

  @override
  Widget build(BuildContext context) {
    final shown = jobs.take(5).toList();
    return Column(
      key: const ValueKey('records-top-jobs'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HireHeading(title: topJobsTitle, link: allMyJobs, onLink: onAll, linkKey: const ValueKey('top-jobs-all')),
        const HireRule(),
        if (loading && shown.isEmpty)
          const SectionSpinner()
        else if (shown.isEmpty)
          const SectionQuiet(topJobsEmpty)
        else
          for (final (i, j) in shown.indexed) ...[
            if (i > 0) const HireRule(),
            InkWell(
              key: ValueKey('top-job-${j.jobId}'),
              onTap: () => onJob(j),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(j.title, style: HireText.bodyStrong),
                    Text(topJobLine(j.applications, j.hires, j.openedAt), style: HireText.meta),
                  ],
                ),
              ),
            ),
          ],
        const HireRule(),
      ],
    );
  }
}

/// One of the quick actions.
class QuickAction {
  const QuickAction({required this.id, required this.label, required this.icon, required this.onTap});

  final String id;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

/// "Quick Actions": the things started most often, each a row with a glyph and a chevron.
class QuickActionRows extends StatelessWidget {
  const QuickActionRows({super.key, required this.actions});

  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('quick-actions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HireHeading(title: quickActions),
        const HireRule(),
        for (final (i, a) in actions.indexed) ...[
          if (i > 0) const HireRule(),
          InkWell(
            key: ValueKey('quick-${a.id}'),
            onTap: a.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 7, 12, 7),
                child: Row(
                  children: [
                    IconTile(icon: a.icon),
                    const SizedBox(width: 12),
                    Expanded(child: Text(a.label, style: HireText.bodyStrong)),
                    const Icon(LucideIcons.chevronRight, size: 18, color: AppColors.outline),
                  ],
                ),
              ),
            ),
          ),
        ],
        const HireRule(),
      ],
    );
  }
}

/// "My Upcoming Interviews": at most four, each its time, the candidate (or the round's title) and the job.
class UpcomingList extends StatelessWidget {
  const UpcomingList({
    super.key,
    required this.interviews,
    required this.loading,
    required this.onOpen,
    required this.onAll,
  });

  final List<PanelInterview> interviews;
  final bool loading;
  final ValueChanged<PanelInterview> onOpen;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final shown = interviews.take(4).toList();
    return Column(
      key: const ValueKey('list-upcoming-interviews'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HireHeading(title: upcomingTitle),
        const HireRule(),
        if (loading && shown.isEmpty)
          const SectionSpinner()
        else if (shown.isEmpty)
          const SectionQuiet(upcomingEmpty)
        else
          for (final (i, iv) in shown.indexed) ...[
            if (i > 0) const HireRule(),
            InkWell(
              key: ValueKey('upcoming-${iv.id}'),
              onTap: () => onOpen(iv),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 112,
                      child: Text(
                        upcomingLead(iv.scheduledAt),
                        style: HireText.meta.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_title(iv), style: HireText.bodyStrong),
                          if (iv.application?.jobTitle != null) Text(iv.application!.jobTitle!, style: HireText.meta),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        const HireRule(),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: TextButton(
              key: const ValueKey('upcoming-all'),
              onPressed: onAll,
              child: Text(allInterviews, style: HireText.link),
            ),
          ),
        ),
      ],
    );
  }

  static String _title(PanelInterview iv) {
    final name = iv.application?.candidateName ?? '';
    if (name.isNotEmpty) return name;
    return iv.title ?? interviewFallback;
  }
}
