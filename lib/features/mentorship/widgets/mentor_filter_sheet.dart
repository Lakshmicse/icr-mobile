import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/chips.dart';
import '../../../core/widgets/section_heading.dart';
import '../mentor_filter_labels.dart';
import '../mentorship_models.dart';
import '../mentorship_styles.dart';

/// Find Mentors' Filters sheet, the website's filter column (`FilterSidebar.tsx`) in its order: Top Mentors,
/// Mentorship Offered To, Budget (Per Month), Experience, Companies, Certifications, Mentoring Format and Language. The
/// domain stays in the screen's chip row and the city in its pill, as the website keeps them beside the search.
///
/// The sheet edits a draft: Show Mentors answers it, to be searched as one; Clear Filters answers
/// [MentorFilters.cleared] (the words and the sort stay). Closing it any other way answers null. The search box lets
/// go of the keyboard first, so closing the sheet does not open it again.
Future<MentorFilters?> showMentorFilterSheet(
  BuildContext context, {
  required MentorFilters initial,
  required MentorFacets facets,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<MentorFilters>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
    builder: (sheet) => MentorFilterSheet(initial: initial, facets: facets),
  );
}

/// How many of the facet's companies get a tick row (the website's `topCompanies`).
const filterSheetTopCompanies = 4;

/// How many certifications the field suggests at once.
const filterSheetCertificationSuggestions = 5;

class MentorFilterSheet extends StatefulWidget {
  const MentorFilterSheet({super.key, required this.initial, required this.facets});

  final MentorFilters initial;
  final MentorFacets facets;

  @override
  State<MentorFilterSheet> createState() => _MentorFilterSheetState();
}

class _MentorFilterSheetState extends State<MentorFilterSheet> {
  late var _draft = widget.initial;
  final _company = TextEditingController();
  final _companyFocus = FocusNode();
  final _certification = TextEditingController();

  static const _years = [null, 5, 10, 15];

  @override
  void initState() {
    super.initState();
    _certification.addListener(() => setState(() {}));
    // A name typed into Companies is taken when the field is left, as the website's field takes it on blur
    // (`autoSelect`), not only on the keyboard's Done.
    _companyFocus.addListener(() {
      if (!_companyFocus.hasFocus && mounted) _addCompany(_company.text);
    });
  }

  @override
  void dispose() {
    _company.dispose();
    _companyFocus.dispose();
    _certification.dispose();
    super.dispose();
  }

  void _edit(MentorFilters next) => setState(() => _draft = next);

  /// A name typed into Companies: added once, whatever its case, beside the ones already chosen.
  void _addCompany(String typed) {
    final name = typed.trim();
    _company.clear();
    if (name.isEmpty) return;
    final known = _draft.companies.any((c) => c.toLowerCase() == name.toLowerCase());
    if (!known) _edit(_draft.copyWith(companies: [..._draft.companies, name]));
  }

  void _toggleCompany(String name) {
    final on = _draft.companies.contains(name);
    _edit(_draft.copyWith(companies: on ? [..._draft.companies.where((c) => c != name)] : [..._draft.companies, name]));
  }

  void _addCertification(String label) {
    _certification.clear();
    if (_draft.certifications.contains(label)) return;
    _edit(_draft.copyWith(certifications: [..._draft.certifications, label]));
  }

  void _removeCertification(String label) =>
      _edit(_draft.copyWith(certifications: [..._draft.certifications.where((c) => c != label)]));

  /// What the Certifications field offers for the words typed: the facet's certifications only (the website's
  /// Autocomplete takes nothing else), those already chosen left out.
  List<String> get _certificationMatches {
    final words = _certification.text.trim().toLowerCase();
    if (words.isEmpty) return const [];
    return [
      for (final c in widget.facets.certifications)
        if (c.label.toLowerCase().contains(words) && !_draft.certifications.contains(c.label)) c.label,
    ].take(filterSheetCertificationSuggestions).toList();
  }

  @override
  Widget build(BuildContext context) {
    final facets = widget.facets;
    final f = _draft;
    final audiences = facets.audiences;
    final languages = facets.languages;
    final showCompanies = facets.companies.isNotEmpty || f.companies.isNotEmpty;
    final showCertifications = facets.certifications.isNotEmpty || f.certifications.isNotEmpty;
    final sections = <Widget>[
      _TopMentors(
        on: f.topOnly,
        onChanged: (on) => _edit(f.copyWith(topOnly: on)),
      ),
      if (audiences.isNotEmpty)
        _Section(
          title: 'Mentorship Offered To',
          child: _Choices(
            children: [
              _Choice(
                key: const ValueKey('filter-audience-any'),
                label: 'Anyone',
                on: f.audience == null,
                onTap: () => _edit(f.copyWith(clearAudience: true)),
              ),
              for (final a in audiences)
                _Choice(
                  key: ValueKey('filter-audience-${a.label}'),
                  label: audienceLabel(a.label),
                  on: f.audience == a.label,
                  onTap: () => _edit(f.copyWith(audience: a.label)),
                ),
            ],
          ),
        ),
      _Section(
        title: 'Budget (Per Month)',
        child: _Choices(
          children: [
            for (final band in budgetBands)
              _Choice(
                key: ValueKey('filter-budget-${band.id}'),
                label: band.label,
                on: _isLit(band, f),
                // Only one band is lit; the lit one, tapped, lifts the budget (the website's).
                onTap: () => _edit(
                  _isLit(band, f)
                      ? f.copyWith(clearBudget: true)
                      : f
                            .copyWith(clearBudget: true)
                            .copyWith(freeOnly: band.freeOnly, maxPlanPaisa: band.maxPlanPaisa),
                ),
              ),
          ],
        ),
      ),
      _Section(
        title: 'Experience',
        child: _Choices(
          children: [
            for (final y in _years)
              _Choice(
                key: ValueKey('filter-experience-${y ?? 'any'}'),
                label: y == null ? 'Any' : '$y+ Years',
                on: f.minExperience == y,
                onTap: () => _edit(y == null ? f.copyWith(clearExperience: true) : f.copyWith(minExperience: y)),
              ),
          ],
        ),
      ),
      if (showCompanies)
        _Section(
          title: 'Companies',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SheetField(
                key: const ValueKey('filter-company-field'),
                controller: _company,
                focusNode: _companyFocus,
                hint: 'e.g., CBRE, JLL, Arup',
                onSubmitted: _addCompany,
              ),
              const SizedBox(height: 4),
              for (final name in {
                ...facets.companies.take(filterSheetTopCompanies).map((c) => c.label),
                ...f.companies,
              })
                _TickRow(
                  key: ValueKey('filter-company-$name'),
                  label: name,
                  on: f.companies.contains(name),
                  onTap: () => _toggleCompany(name),
                ),
            ],
          ),
        ),
      if (showCertifications)
        _Section(
          title: 'Certifications',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SheetField(
                key: const ValueKey('filter-certification-field'),
                controller: _certification,
                hint: 'e.g., LEED, PMP, BIM',
                // The keyboard's Done takes the first suggestion; words no certification matches add nothing.
                onSubmitted: (_) {
                  final first = _certificationMatches.firstOrNull;
                  if (first != null) {
                    _addCertification(first);
                  } else {
                    _certification.clear();
                  }
                },
              ),
              for (final label in _certificationMatches)
                _SuggestionRow(
                  key: ValueKey('filter-certification-suggestion-$label'),
                  label: label,
                  onTap: () => _addCertification(label),
                ),
              if (f.certifications.isNotEmpty) ...[
                const SizedBox(height: 10),
                _Choices(
                  children: [
                    for (final c in f.certifications)
                      IcrChip(
                        key: ValueKey('filter-certification-$c'),
                        label: c,
                        tone: ChipTone.primary,
                        height: 32,
                        padding: const EdgeInsets.only(left: 14, right: 10),
                        textStyle: MentorshipText.filterChip,
                        trailing: Semantics(
                          label: 'Remove $c',
                          child: const Icon(Icons.close_rounded, size: 15, color: Colors.white),
                        ),
                        trailingGap: 4,
                        onTap: () => _removeCertification(c),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      _Section(
        title: 'Mentoring Format',
        child: _Choices(
          children: [
            _Choice(
              key: const ValueKey('filter-mode-any'),
              label: 'Any Format',
              on: f.mode == null,
              onTap: () => _edit(f.copyWith(clearMode: true)),
            ),
            for (final entry in mentorModeLabels.entries)
              _Choice(
                key: ValueKey('filter-mode-${entry.key}'),
                label: entry.value,
                on: f.mode == entry.key,
                onTap: () => _edit(f.copyWith(mode: entry.key)),
              ),
          ],
        ),
      ),
      if (languages.isNotEmpty)
        _Section(
          title: 'Language',
          child: _Choices(
            children: [
              _Choice(
                key: const ValueKey('filter-language-any'),
                label: 'Any',
                on: f.language == null,
                onTap: () => _edit(f.copyWith(clearLanguage: true)),
              ),
              for (final l in languages)
                _Choice(
                  key: ValueKey('filter-language-${l.label}'),
                  label: l.label,
                  on: f.language == l.label,
                  onTap: () => _edit(f.copyWith(language: l.label)),
                ),
            ],
          ),
        ),
    ];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text('Filters', style: MentorshipText.formTitle),
            ),
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('filter-sheet-scroll'),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < sections.length; i++) ...[
                      if (i > 0) const Hairline(color: AppColors.blockRule),
                      sections[i],
                    ],
                  ],
                ),
              ),
            ),
            const Hairline(color: AppColors.blockRule),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  TextButton(
                    // Every filter the "Filters (n)" chip counts; the words and the sort order are the member's own
                    // and stay. "Clear Filters" (design 14, the website's column button), not the Filtered By row's
                    // "Clear All", which also takes the words off.
                    onPressed: () => Navigator.pop(context, _draft.cleared()),
                    child: const Text('Clear Filters'),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary, shape: const StadiumBorder()),
                    // A company still in its field, never confirmed with Done, goes too (the website's field takes
                    // a typed name when it is left).
                    onPressed: () {
                      _addCompany(_company.text);
                      Navigator.pop(context, _draft);
                    },
                    child: const Text('Show Mentors'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A band is lit when it is the budget in force: "Free Programme" for `freeOnly`, an "Under" band for its exact
  /// ceiling. A link's odd amount lights none (its chip still shows in Filtered By).
  static bool _isLit(BudgetBand band, MentorFilters f) =>
      band.freeOnly ? f.freeOnly : !f.freeOnly && f.maxPlanPaisa == band.maxPlanPaisa;
}

/// A section: its heading, then its controls. The sheet draws a hairline between sections; there are no boxes.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: MentorshipText.sheetSection),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Top Mentors: the website's switch with its star, first in the column (owner's call on the website, 6 Nov 2026).
class _TopMentors extends StatelessWidget {
  const _TopMentors({required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SwitchListTile(
        key: const ValueKey('filter-top'),
        contentPadding: EdgeInsets.zero,
        dense: true,
        secondary: const Icon(Icons.star_rounded, size: 20, color: Color(0xFF10B981)),
        title: Text('Top Mentors', style: MentorshipText.sheetSection),
        value: on,
        activeTrackColor: AppColors.primary,
        onChanged: onChanged,
      ),
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: children);
}

/// A choice chip: primary blue when on, white with a hairline when not.
class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IcrChip(
      label: label,
      tone: on ? ChipTone.primary : ChipTone.outlined,
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: MentorshipText.filterChip,
      onTap: onTap,
    );
  }
}

/// A 40 dp pill with a hairline, for a typed company or a certification to find.
class _SheetField extends StatelessWidget {
  const _SheetField({
    super.key,
    required this.controller,
    this.focusNode,
    required this.hint,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        style: MentorshipText.option,
        textInputAction: TextInputAction.done,
        textAlignVertical: TextAlignVertical.center,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: MentorshipText.option.copyWith(color: MentorshipColors.hint),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: const BorderSide(color: AppColors.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: const BorderSide(color: AppColors.primary),
          ),
        ),
      ),
    );
  }
}

/// A company with its tick: the facet's most common ones, then any already chosen.
class _TickRow extends StatelessWidget {
  const _TickRow({super.key, required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: on,
      onChanged: (_) => onTap(),
      dense: true,
      contentPadding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: AppColors.primary,
      title: Text(label, style: MentorshipText.option, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

/// A certification the field suggests for the words typed.
class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Text(label, style: MentorshipText.option, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
