import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/buttons.dart';
import '../../catalog/catalog_models.dart' show CatalogCategory;
import '../widgets/forms.dart' show fieldDecoration;
import '../widgets/kit.dart';

/// The most expertise areas a mentor may hold: the API refuses more (`expertiseKeys`, `@ArrayMaxSize(20)`).
const maxExpertiseAreas = 20;

/// One area a mentor may pick: a sub-category of the service taxonomy, under its top category (the website's
/// `categoryOptionsFromTree`, which offers only the second level).
typedef ExpertiseOption = ({String key, String label, String group});

/// The second level of [tops], in the tree's order, so each top category's areas stay together.
List<ExpertiseOption> expertiseOptions(List<CatalogCategory> tops) => [
  for (final top in tops)
    for (final c in top.children) (key: c.key, label: c.name, group: top.name),
];

/// The options whose name, or whose top category's name, holds every word of [query] (any case).
List<ExpertiseOption> filterExpertise(List<ExpertiseOption> options, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return options;
  return [
    for (final o in options)
      if (words.every((w) => o.label.toLowerCase().contains(w) || o.group.toLowerCase().contains(w))) o,
  ];
}

/// "Expertise Areas": the website's searchable multi-select (`CategorySelectDb multiple kind="SERVICE"`) as a sheet.
/// The keys chosen, in the order they were picked (the ones already held first), or null when it was closed.
Future<List<String>?> showExpertiseSheet(
  BuildContext context, {
  required List<CatalogCategory> tree,
  required List<String> chosen,
}) => showModalBottomSheet<List<String>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: Colors.white,
  builder: (_) => ExpertiseSheet(tree: tree, chosen: chosen),
);

class ExpertiseSheet extends StatefulWidget {
  const ExpertiseSheet({super.key, required this.tree, required this.chosen});

  final List<CatalogCategory> tree;
  final List<String> chosen;

  @override
  State<ExpertiseSheet> createState() => _ExpertiseSheetState();
}

class _ExpertiseSheetState extends State<ExpertiseSheet> {
  final _search = TextEditingController();
  late final List<String> _chosen = [...widget.chosen];
  late final List<ExpertiseOption> _options = expertiseOptions(widget.tree);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _full => _chosen.length >= maxExpertiseAreas;

  /// Ticks or unticks [key]; with [maxExpertiseAreas] chosen, another is ticked only once one is unticked.
  void _toggle(String key) => setState(() {
    if (_chosen.contains(key)) {
      _chosen.remove(key);
    } else if (!_full) {
      _chosen.add(key);
    }
  });

  @override
  Widget build(BuildContext context) {
    final shown = filterExpertise(_options, _search.text);
    // Headers and rows in one list, read lazily: the taxonomy holds some 350 areas.
    final rows = <Object>[];
    String? group;
    for (final o in shown) {
      if (o.group != group) {
        group = o.group;
        rows.add(o.group);
      }
      rows.add(o);
    }
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Expertise Areas', style: MentoringText.formTitle),
            const SizedBox(height: 4),
            Text(
              'The taxonomy behind matching. Mentees searching these areas rank you higher.',
              style: MentoringText.formHelp,
            ),
            const SizedBox(height: 2),
            Text('Choose up to $maxExpertiseAreas areas.', style: MentoringText.formHelp),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('expertise-search'),
              controller: _search,
              style: MentoringText.formInput,
              decoration: fieldDecoration(
                'Search areas',
              ).copyWith(prefixIcon: const Icon(LucideIcons.search, size: 18, color: AppColors.outline)),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: rows.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        _options.isEmpty ? 'No areas to choose from yet.' : 'No area matches that search.',
                        style: MentoringText.body,
                      ),
                    )
                  : ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, i) {
                        final row = rows[i];
                        if (row is String) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 12, bottom: 2),
                            child: Text(row, style: MentoringText.meta),
                          );
                        }
                        final o = row as ExpertiseOption;
                        final on = _chosen.contains(o.key);
                        // With the most chosen, the others wait (greyed) until one is unticked.
                        final open = on || !_full;
                        return InkWell(
                          key: ValueKey('expertise-option-${o.key}'),
                          onTap: open ? () => _toggle(o.key) : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                ExcludeFocus(
                                  child: Checkbox(value: on, onChanged: open ? (_) => _toggle(o.key) : null),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    o.label,
                                    style: open
                                        ? MentoringText.bodyStrong
                                        : MentoringText.bodyStrong.copyWith(color: AppColors.outline),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(label: 'Done', onPressed: () => Navigator.pop(context, _chosen)),
          ],
        ),
      ),
    );
  }
}
