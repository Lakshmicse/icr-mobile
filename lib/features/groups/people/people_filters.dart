import 'dart:async';

import 'package:flutter/material.dart';

import '../../account/account_labels.dart' show industryLabel;
import '../../timeline/data/timeline_models.dart' show groupedNumber;
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import 'group_people_controller.dart' show GroupFacetSource, GroupPeopleController;

/// A filter value as it is shown: an industry by its label, anything else as the members wrote it.
String facetLabel(GroupPeopleFilter filter, String value) =>
    filter == GroupPeopleFilter.industry ? (industryLabel(value) ?? value) : value;

/// The people page's filter pills (GROUPS.md §2.11, members and admins): a 48 dp row scrolling sideways from x 12.2,
/// "Locations", "Current company", "Industry", "School" 8 dp apart; an unset pill white with a 1 dp #B2B2B2 outline,
/// 16/500 #404040 and a caret 4 dp after the word; a set one #01754F with white words "Locations (2)" and a white
/// caret; while any is set, "Reset" (16/500 #404040) ends the row. A full-width line under it.
class GroupFilterPills extends StatelessWidget {
  const GroupFilterPills({super.key, required this.valuesOf, required this.onOpen, required this.onReset});

  /// The values set for a filter.
  final List<String> Function(GroupPeopleFilter filter) valuesOf;

  /// A pill was pressed: its value sheet.
  final ValueChanged<GroupPeopleFilter> onOpen;

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final anySet = GroupPeopleFilter.values.any((f) => valuesOf(f).isNotEmpty);
    return ColoredBox(
      color: LiLook.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: LiLook.groupPillsRow,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
              child: Row(
                children: [
                  for (final (i, filter) in GroupPeopleFilter.values.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    _FilterPill(filter: filter, count: valuesOf(filter).length, onTap: () => onOpen(filter)),
                  ],
                  if (anySet) ...[
                    const SizedBox(width: 8),
                    LiGroupPill(
                      key: const ValueKey('people-filter-reset'),
                      label: 'Reset',
                      look: LiPillLook.textDark,
                      onTap: onReset,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const LiDivider(),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.filter, required this.count, required this.onTap});

  final GroupPeopleFilter filter;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final set = count > 0;
    return LiGroupPill(
      key: ValueKey('people-filter:${filter.key}'),
      label: set ? '${filter.label} ($count)' : filter.label,
      look: set ? LiPillLook.choiceOn : LiPillLook.choice,
      trailing: LiGlyph.caretDown,
      onTap: onTap,
    );
  }
}

/// A value sheet lists this many values at most (`GROUP_LIMITS.facetValuesMax`).
const facetValuesMax = 20;

/// [filter]'s value sheet (GROUPS.md §2.11; the invite page's too, §2.12): the groups shell, the filter's name as its
/// title, one 48 dp row per value (at most 20, the commonest first, the API's order) with a check box at x 24 and
/// "Bengaluru (3)" 14/400 #191919 at x 64, at most ten ticked (the rest then inert), or "Nobody in this list has said
/// this yet."; at the foot "Reset" (unticks them here) and "Show results". Answers the values to apply, or null when
/// it was closed. Values not read yet are read now (a spinner row until they come).
Future<List<String>?> showGroupFilterSheet(
  BuildContext context, {
  required GroupPeopleFilter filter,
  required GroupFacetSource source,
  required List<String> chosen,
}) {
  if (source.facets == null && !source.facetsLoading) unawaited(source.loadFacets());
  return showGroupSheet<List<String>>(
    context,
    builder: (_) => _FilterSheet(filter: filter, source: source, chosen: chosen),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.filter, required this.source, required this.chosen});

  final GroupPeopleFilter filter;
  final GroupFacetSource source;
  final List<String> chosen;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late List<String> _picked = [...widget.chosen];

  void _toggle(String value) => setState(() {
    if (_picked.contains(value)) {
      _picked = [
        for (final v in _picked)
          if (v != value) v,
      ];
    } else if (_picked.length < GroupPeopleController.maxFilterValues) {
      _picked = [..._picked, value];
    }
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.source,
    builder: (context, _) {
      final facets = widget.source.facets;
      // At most 20, the commonest first: the API's order and its cap (`GROUP_LIMITS.facetValuesMax`).
      final values = (facets?.of(widget.filter) ?? const <GroupFacetValue>[]).take(facetValuesMax).toList();
      final full = _picked.length >= GroupPeopleController.maxFilterValues;
      final Widget list;
      if (facets == null && widget.source.facetsLoading) {
        list = const SizedBox(height: 48, child: Center(child: LiSpinner()));
      } else if (values.isEmpty) {
        list = Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSheetGlyphLeft, vertical: 16),
          child: Text('Nobody in this list has said this yet.', style: LiType.emptyBody),
        );
      } else {
        list = Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              for (final v in values)
                _ValueRow(
                  key: ValueKey('filter-value:${v.value}'),
                  label: '${facetLabel(widget.filter, v.value)} (${groupedNumber(v.count)})',
                  ticked: _picked.contains(v.value),
                  enabled: _picked.contains(v.value) || !full,
                  onTap: () => _toggle(v.value),
                ),
            ],
          ),
        );
      }
      return Column(
        key: ValueKey('filter-sheet:${widget.filter.key}'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GroupSheetTitle(widget.filter.label),
          const SizedBox(height: 8),
          list,
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: LiLook.groupSheetGlyphLeft),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                LiGroupPill(
                  key: const ValueKey('filter-reset'),
                  label: 'Reset',
                  look: LiPillLook.textDark,
                  onTap: () => setState(() => _picked = []),
                ),
                const SizedBox(width: 8),
                LiGroupPill(
                  key: const ValueKey('filter-show'),
                  label: 'Show results',
                  look: LiPillLook.filled,
                  onTap: () => Navigator.of(context).pop(_picked),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// One value of a filter sheet: a 48 dp row, the check box in a 24 dp box at x 24, the words at x 64.
class _ValueRow extends StatelessWidget {
  const _ValueRow({super.key, required this.label, required this.ticked, required this.enabled, required this.onTap});

  final String label;
  final bool ticked;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    checked: ticked,
    enabled: enabled,
    label: label,
    onTap: enabled ? onTap : null,
    excludeSemantics: true,
    child: InkWell(
      onTap: enabled ? onTap : null,
      child: SizedBox(
        height: LiLook.groupSheetRow,
        child: Row(
          children: [
            const SizedBox(width: LiLook.groupSheetGlyphLeft),
            SizedBox.square(
              dimension: 24,
              child: Center(
                child: LiCheckbox(value: ticked, enabled: enabled),
              ),
            ),
            const SizedBox(width: LiLook.groupChoiceTextLeft - LiLook.groupSheetGlyphLeft - 24),
            Expanded(
              child: SizedBox(
                height: LiLook.groupSheetRow,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Baseline(
                    baseline: LiLook.groupSheetRowBaseline,
                    baselineType: TextBaseline.alphabetic,
                    child: Text(label, style: LiType.activityText, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ),
            ),
            const SizedBox(width: LiLook.groupSheetGlyphLeft),
          ],
        ),
      ),
    ),
  );
}
