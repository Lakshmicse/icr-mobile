import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../account/account_labels.dart' show industryLabel;
import '../../timeline/data/timeline_models.dart' show groupedNumber;
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../groups_controller.dart';
import '../groups_scope.dart';
import 'analytics_chart.dart';
import 'group_analytics_controller.dart';
import 'manage_kit.dart';

/// Growth or Engagement (GROUPS.md §2.15): Manage's two Analytics rows, and a notice's `?tab=analytics` /
/// `?tab=engagement`.
Future<void> openGroupAnalytics(BuildContext context, String slug, {required bool growth}) => GroupsScope.push<void>(
  context,
  (_) => GroupAnalyticsScreen(slug: slug, growth: growth),
  place: '/groups/$slug/manage?tab=${growth ? 'analytics' : 'engagement'}',
);

/// A group's Growth or Engagement over the last 15, 30 or 90 days (WEB §16.7), as white cards on #F4F2EE: the range
/// pills and the period's days; the two figures; the day-by-day chart with a tick box per line; and, for Growth,
/// Member demographics as ranked bars.
class GroupAnalyticsScreen extends StatefulWidget {
  const GroupAnalyticsScreen({super.key, required this.slug, required this.growth, this.timeZone});

  final String slug;
  final bool growth;

  /// The zone the days are counted in (`viewerTimeZone()` when none is given: a test's fixed one).
  final String? Function()? timeZone;

  @override
  State<GroupAnalyticsScreen> createState() => _GroupAnalyticsScreenState();
}

class _GroupAnalyticsScreenState extends State<GroupAnalyticsScreen> with ClosesWhenGroupDeleted {
  late final GroupAnalyticsController _analytics;
  late final Set<GroupFigure> _shown;

  @override
  String get groupSlug => widget.slug;

  @override
  void initState() {
    super.initState();
    final groups = context.read<GroupsController>();
    _analytics = GroupAnalyticsController(groups, widget.slug, growth: widget.growth, timeZone: widget.timeZone)
      ..addListener(_changed);
    _shown = {..._analytics.figures};
    // The shares of Member demographics are of the group's member count.
    if (groups.viewOf(widget.slug).group == null) unawaited(groups.loadGroup(widget.slug, quietly: true));
    unawaited(_analytics.load(GroupAnalyticsController.ranges.first));
    if (widget.growth) unawaited(_analytics.loadFacets());
  }

  @override
  void dispose() {
    _analytics
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    closeIfDeleted(context);
    // The member count may change under the page (a quiet re-read).
    context.select<GroupsController, int?>((g) => g.viewOf(widget.slug).group?.memberCount);
    final growth = widget.growth;
    return ManagePageFrame(
      key: ValueKey('analytics-page:${growth ? 'growth' : 'engagement'}'),
      title: growth ? 'Growth' : 'Engagement',
      body: ListView(
        padding: EdgeInsets.only(bottom: ManagePageFrame.bottomInset(context)),
        children: [
          _RangeCard(analytics: _analytics),
          const SizedBox(height: LiLook.groupSectionGap),
          _FiguresCard(analytics: _analytics),
          const SizedBox(height: LiLook.groupSectionGap),
          ..._details(context),
        ],
      ),
    );
  }

  List<Widget> _details(BuildContext context) {
    if (_analytics.loading) {
      return const [
        ColoredBox(
          color: LiLook.white,
          child: SizedBox(height: 96, child: Center(child: LiSpinner())),
        ),
      ];
    }
    if (_analytics.error != null || _analytics.analytics == null) {
      return [
        ColoredBox(
          key: const ValueKey('analytics-error'),
          color: LiLook.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: ManageFailure(
              message: 'The analytics could not be loaded. Try again.',
              onRetry: () => unawaited(_analytics.load(_analytics.days)),
            ),
          ),
        ),
      ];
    }
    return [
      _ChartCard(
        analytics: _analytics,
        shown: _shown,
        onToggle: (figure) => setState(() {
          if (!_shown.remove(figure)) _shown.add(figure);
        }),
      ),
      if (widget.growth) ...[const SizedBox(height: LiLook.groupSectionGap), _DemographicsCard(analytics: _analytics)],
    ];
  }
}

/// The range card: three pills in the All / Recommended look ("Last 15 days" first and chosen at the start), the
/// chosen one filled #01754F; under them the period's first and last days and the zone they were counted in.
class _RangeCard extends StatelessWidget {
  const _RangeCard({required this.analytics});

  final GroupAnalyticsController analytics;

  @override
  Widget build(BuildContext context) {
    final read = analytics.analytics;
    final series = read?.series ?? const [];
    final dates = read == null || series.isEmpty
        ? ''
        : '${webDay(series.first.day)} - ${webDay(series.last.day)} · ${read.timeZone}';
    return ColoredBox(
      color: LiLook.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(LiLook.groupSide, 4, LiLook.groupSide, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (i, days) in GroupAnalyticsController.ranges.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    LiGroupPill(
                      key: ValueKey('analytics-range:$days'),
                      label: 'Last $days days',
                      look: days == analytics.days ? LiPillLook.choiceOn : LiPillLook.choice,
                      onTap: () {
                        if (days != analytics.days || analytics.error != null) unawaited(analytics.load(days));
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(dates, key: const ValueKey('analytics-dates'), style: LiType.chartLabel),
          ],
        ),
      ),
    );
  }
}

/// The two figures, side by side in bordered tiles: the number 24/700 ("–" while it is read) over its label and a
/// 16 dp info button that opens its help.
class _FiguresCard extends StatelessWidget {
  const _FiguresCard({required this.analytics});

  final GroupAnalyticsController analytics;

  @override
  Widget build(BuildContext context) {
    final totals = analytics.analytics?.totals;
    final figures = analytics.figures;
    return ColoredBox(
      color: LiLook.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, figure) in figures.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: DecoratedBox(
                  key: ValueKey('analytics-figure:${figure.name}'),
                  decoration: BoxDecoration(
                    border: Border.all(color: LiLook.divider, width: LiLook.hairline),
                    borderRadius: const BorderRadius.all(Radius.circular(LiLook.groupLinkBoxRadius)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(totals == null ? '–' : groupedNumber(figure.of(totals)), style: LiType.figure),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                figure.label,
                                style: LiType.figureLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 4),
                            _HelpButton(key: ValueKey('analytics-help:${figure.name}'), help: figure.help),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Growth details" / "Engagement details": the chart (280 dp) and, under it, a tick box per line that shows or
/// hides it; "No data available" in the chart's place when nothing happened, with no tick boxes.
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.analytics, required this.shown, required this.onToggle});

  final GroupAnalyticsController analytics;
  final Set<GroupFigure> shown;
  final ValueChanged<GroupFigure> onToggle;

  @override
  Widget build(BuildContext context) {
    final growth = analytics.growth;
    final title = growth ? 'Growth details' : 'Engagement details';
    final read = analytics.analytics!;
    final empty = analytics.noData;
    final visible = [
      for (final f in analytics.figures)
        if (shown.contains(f)) f,
    ];
    final Widget plot;
    if (empty) {
      plot = Center(
        key: const ValueKey('analytics-no-data'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('No data available', style: LiType.emptySmallTitle, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text('Nothing happened in the group in these days.', style: LiType.emptyBody, textAlign: TextAlign.center),
          ],
        ),
      );
    } else if (visible.isEmpty) {
      plot = Center(
        child: Text('Tick a line below to show it.', style: LiType.emptyBody, textAlign: TextAlign.center),
      );
    } else {
      plot = GroupAnalyticsChart(
        key: const ValueKey('analytics-chart'),
        semanticLabel: title,
        days: [for (final d in read.series) d.day],
        lines: [
          for (final f in visible)
            ChartLine(values: [for (final d in read.series) f.of(d.figures)], colour: f.colour, dashed: f.dashed),
        ],
      );
    }
    return ColoredBox(
      color: LiLook.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            title: title,
            help: growth
                ? 'New members joining, and members taking part, day by day.'
                : 'Posts written in the group and how often they were seen, day by day.',
            helpKey: const ValueKey('analytics-help:chart'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
            child: SizedBox(height: 280, child: plot),
          ),
          if (!empty)
            for (final f in analytics.figures)
              _LegendRow(figure: f, shown: shown.contains(f), onTap: () => onToggle(f)),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// A line's tick box: the box, 18 dp of the line in its colour and dash, and its name 14/400 #191919.
class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.figure, required this.shown, required this.onTap});

  final GroupFigure figure;
  final bool shown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    checked: shown,
    label: figure.label,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      key: ValueKey('analytics-line:${figure.name}'),
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
          child: Row(
            children: [
              LiCheckbox(value: shown),
              const SizedBox(width: 12),
              ChartLineSample(colour: figure.colour, dashed: figure.dashed),
              const SizedBox(width: 8),
              Expanded(
                child: Text(figure.label, style: LiType.activityText, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Member demographics (Growth): "Show members by: Job title ▾" opening the choice, then the top ten values, each
/// with "{N} members · {share}%" and a 6 dp bar of its share of the group.
class _DemographicsCard extends StatelessWidget {
  const _DemographicsCard({required this.analytics});

  final GroupAnalyticsController analytics;

  Future<void> _choose(BuildContext context) => showGroupSheet<void>(
    context,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final choice in analytics.facetChoices)
          Semantics(
            inMutuallyExclusiveGroup: true,
            checked: choice == analytics.facet,
            child: GroupSheetRow(
              key: ValueKey('analytics-by:${choice.name}'),
              label: choice.label,
              trailing: SizedBox.square(
                dimension: LiLook.groupRadioView,
                child: Center(child: GroupRadioMark(selected: choice == analytics.facet)),
              ),
              onTap: () {
                Navigator.of(sheet).pop();
                analytics.setFacet(choice);
              },
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final facet = analytics.facet;
    final rows = analytics.demographics;
    final of = analytics.memberCount;
    final Widget list;
    if (analytics.facets == null) {
      list = const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: LiSpinner()),
      );
    } else if (rows.isEmpty) {
      list = Padding(
        padding: const EdgeInsets.fromLTRB(LiLook.groupSide, 4, LiLook.groupSide, 0),
        child: Text('Members have not said this on their profiles yet.', style: LiType.emptyBody),
      );
    } else {
      list = Padding(
        padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              _DemographicRow(
                key: ValueKey('analytics-demo-row:$i'),
                value: facet == GroupDemographic.industry ? (industryLabel(row.value) ?? row.value) : row.value,
                count: row.count,
                of: of,
              ),
            ],
          ],
        ),
      );
    }
    return ColoredBox(
      key: const ValueKey('analytics-demographics'),
      color: LiLook.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardHeader(
            title: 'Member demographics',
            help:
                "Where the group's members are, where they work, their industry and their school, from their profiles. "
                'Each member counts once.',
            helpKey: ValueKey('analytics-help:demographics'),
          ),
          Semantics(
            container: true,
            button: true,
            label: 'Show members by: ${facet.label}',
            onTap: () => unawaited(_choose(context)),
            excludeSemantics: true,
            child: InkWell(
              key: const ValueKey('analytics-by'),
              onTap: () => unawaited(_choose(context)),
              child: SizedBox(
                height: 48,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Show members by: ${facet.label}',
                          style: LiType.tab,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const LiIcon(LiGlyph.caretDown, size: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
          list,
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// One value of Member demographics: the value 14/400 #191919, "{N} members · {share}%" 12/400 #666666 at the right,
/// and under them a 6 dp bar (track #E8E8E8, fill #0A66C2, radius 3) of its share of the group.
class _DemographicRow extends StatelessWidget {
  const _DemographicRow({super.key, required this.value, required this.count, required this.of});

  final String value;
  final int count;

  /// The group's member count (at least 1).
  final int of;

  @override
  Widget build(BuildContext context) {
    final share = (count / of * 100).round();
    final fraction = (count / of).clamp(0.0, 1.0);
    final members = '${groupedNumber(count)} ${count == 1 ? 'member' : 'members'} · $share%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(value, style: LiType.activityText)),
            const SizedBox(width: 8),
            Text(members, style: LiType.chartLabel),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(3)),
          child: SizedBox(
            height: 6,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: LiLook.divider),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: fraction,
                  child: const ColoredBox(color: LiLook.blue),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A card's header with an info button after the title: 20/700 #191919 at x 12.2 with its baseline 33.9 dp down in a
/// 51.4 dp box (as [LiCardSection]'s), the 16 dp button level with the title's capitals.
class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.title, required this.help, required this.helpKey});

  final String title;
  final String help;
  final Key helpKey;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: LiLook.groupHeaderBox),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: Baseline(
              baseline: LiLook.groupHeaderBaseline,
              baselineType: TextBaseline.alphabetic,
              child: Semantics(header: true, child: Text(title, style: LiType.cardHeader)),
            ),
          ),
          const SizedBox(width: 4),
          Padding(
            // The 24 dp box's middle on the 20 sp capitals' middle (Roboto's caps are 1456 of 2048 units).
            padding: const EdgeInsets.only(top: LiLook.groupHeaderBaseline - 20 * 1456 / 2048 / 2 - 12),
            child: _HelpButton(key: helpKey, help: help),
          ),
        ],
      ),
    ),
  );
}

/// A 16 dp info button (#404040) in a 24 dp box: its help sentence in a groups sheet (14/400 #191919).
class _HelpButton extends StatelessWidget {
  const _HelpButton({super.key, required this.help});

  final String help;

  void _open(BuildContext context) => unawaited(
    showGroupSheet<void>(
      context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(LiLook.groupFormSide, 4, LiLook.groupFormSide, 8),
        child: Text(help, style: LiType.formSentence),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: help,
    onTap: () => _open(context),
    excludeSemantics: true,
    child: InkResponse(
      onTap: () => _open(context),
      radius: 16,
      child: const SizedBox.square(dimension: 24, child: Center(child: LiIcon(LiGlyph.info, size: 16))),
    ),
  );
}
