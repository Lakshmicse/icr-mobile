import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/detail_sheet.dart';
import '../../account/widgets/account_kit.dart' show AccountText;
import '../mentorship_models.dart';
import '../mentorship_styles.dart';

/// What the City sheet decided: a city to narrow the directory to, or none ([city] null: the field's ×, which lifts
/// the city at once). The sheet answers nothing at all when it is closed without a choice.
class CityPick {
  const CityPick(this.city);

  final String? city;
}

/// Opens the City sheet (design 13) over Find Mentors: the cities listed mentors are in ([cities], the facets', with
/// their counts), then — from two letters — places anywhere ([places], `GET /locations/search`). [current] is the city
/// in force, ticked. Answers the member's choice, or null when the sheet was closed without one.
Future<CityPick?> showMentorCitySheet(
  BuildContext context, {
  required List<MentorCategory> cities,
  required Future<List<CityChoice>> Function(String query) places,
  String? current,
  Duration delay = MentorCitySheet.placesDelay,
}) => showModalBottomSheet<CityPick>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
  builder: (_) => MentorCitySheet(cities: cities, places: places, current: current, delay: delay),
);

/// The City sheet, in the head-office picker's look (create company): its handle, "City" (no ×: the handle, the scrim
/// and Back close it unchanged), an outlined field ("Search city", with a × "Clear City"), then two lists.
///
/// **Cities With Mentors**: with the field empty, the eight cities most mentors are in; as the member types, those
/// that hold the words, those starting with them first, then the busiest, six at most; each with its count.
/// **Other Places**: from two letters, 300 ms after typing pauses, the places the search finds that the first list
/// does not already hold, six at most, each with its state and country under it (an answer to older words is
/// dropped).
///
/// A row sets its city and closes: a listed city in the directory's own spelling, a place by its bare city ("Dubai"
/// for "Dubai, United Arab Emirates", which finds mentors who stored either). The keyboard's Search sets the typed
/// words, in the directory's spelling when it holds that city. The field's × lifts the city in force at once.
class MentorCitySheet extends StatefulWidget {
  const MentorCitySheet({
    super.key,
    required this.cities,
    required this.places,
    this.current,
    this.delay = placesDelay,
  });

  /// How long typing pauses before places are asked for (the website's City box: 300 ms).
  static const placesDelay = Duration(milliseconds: 300);

  /// Rows per list: the busiest at rest, and while typing.
  static const atRest = 8;
  static const perList = 6;

  final List<MentorCategory> cities;
  final Future<List<CityChoice>> Function(String query) places;
  final String? current;
  final Duration delay;

  @override
  State<MentorCitySheet> createState() => _MentorCitySheetState();
}

class _MentorCitySheetState extends State<MentorCitySheet> {
  final _field = TextEditingController();
  Timer? _timer;
  int _generation = 0;
  List<CityChoice> _places = const [];

  @override
  void dispose() {
    _timer?.cancel();
    _field.dispose();
    super.dispose();
  }

  String get _words => _field.text.trim();

  void _typed(String value) {
    _timer?.cancel();
    final generation = ++_generation;
    final q = value.trim();
    // The places last found stay until the answer for these words comes (the website keeps its last answer too).
    setState(() {
      if (q.length < 2) _places = const [];
    });
    if (q.length < 2) return;
    _timer = Timer(widget.delay, () async {
      List<CityChoice> found;
      try {
        found = await widget.places(q);
      } catch (_) {
        // A suggestion list: the cities with mentors are still there, and Search still takes the words.
        found = const [];
      }
      if (!mounted || generation != _generation) return;
      setState(() => _places = found);
    });
  }

  /// The words as the directory spells the city, when it holds it ("pune" is "Pune").
  String _asListed(String words) {
    final w = words.trim().toLowerCase();
    for (final c in widget.cities) {
      if (c.label.trim().toLowerCase() == w) return c.label;
    }
    return words.trim();
  }

  void _searched(String words) {
    final w = words.trim();
    Navigator.of(context).pop(CityPick(w.isEmpty ? null : _asListed(w)));
  }

  void _clear() {
    _field.clear();
    _typed('');
    if (widget.current != null) Navigator.of(context).pop(const CityPick(null));
  }

  List<MentorCategory> get _known =>
      rankFacets(widget.cities, _words, take: _words.isEmpty ? MentorCitySheet.atRest : MentorCitySheet.perList);

  List<CityChoice> get _others {
    if (_words.length < 2) return const [];
    final known = {for (final c in widget.cities) c.label.trim().toLowerCase()};
    final seen = <String>{};
    return [
      for (final p in _places)
        if (!known.contains(p.city.trim().toLowerCase()) &&
            !known.contains(p.label.trim().toLowerCase()) &&
            seen.add(p.label.trim().toLowerCase()))
          p,
    ].take(MentorCitySheet.perList).toList();
  }

  bool _isCurrent(String city) => city.trim().toLowerCase() == widget.current?.trim().toLowerCase();

  @override
  Widget build(BuildContext context) {
    final known = _known;
    final others = _others;
    final clearable = _field.text.isNotEmpty || widget.current != null;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(rule: false, height: 24, top: 10),
            // The head-office picker's title (design 13): no ×; the handle, the scrim and Back close the sheet.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Text('City', style: AccountText.cardTitle),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SizedBox(
                height: 48,
                child: TextField(
                  key: const ValueKey('city-field'),
                  controller: _field,
                  onChanged: _typed,
                  onSubmitted: _searched,
                  textInputAction: TextInputAction.search,
                  textAlignVertical: TextAlignVertical.center,
                  style: AccountText.input,
                  decoration: InputDecoration(
                    hintText: 'Search city',
                    hintStyle: AccountText.hint,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    prefixIcon: const Icon(Icons.search_rounded, color: AppColors.slate400),
                    suffixIcon: clearable
                        ? IconButton(
                            key: const ValueKey('city-clear'),
                            tooltip: 'Clear City',
                            onPressed: _clear,
                            icon: const Icon(LucideIcons.x, size: 18, color: AppColors.slate500),
                          )
                        : null,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.slate300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.primary, width: 2),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  if (known.isNotEmpty) ...[
                    const _ListHeading('Cities With Mentors', top: 12),
                    for (final (i, c) in known.indexed) ...[
                      if (i > 0) const _Rule(),
                      _CityRow(
                        key: ValueKey('city-known-${c.label}'),
                        label: c.label,
                        count: c.count,
                        chosen: _isCurrent(c.label),
                        onTap: () => Navigator.of(context).pop(CityPick(c.label)),
                      ),
                    ],
                  ],
                  if (others.isNotEmpty) ...[
                    _ListHeading('Other Places', top: known.isEmpty ? 12 : 16),
                    for (final (i, p) in others.indexed) ...[
                      if (i > 0) const _Rule(),
                      _CityRow(
                        key: ValueKey('city-place-${p.label}'),
                        label: p.label,
                        hint: p.hint,
                        chosen: _isCurrent(p.city),
                        onTap: () => Navigator.of(context).pop(CityPick(p.city)),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListHeading extends StatelessWidget {
  const _ListHeading(this.text, {required this.top});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, top, 16, 4),
    child: Semantics(header: true, child: Text(text, style: MentorshipText.sheetSection)),
  );
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: AppColors.outlineVariant);
}

/// A row of either list: the name (a place's state and country under it), a listed city's count at the right
/// ("9 mentors", "1 mentor"), and the head-office picker's blue tick on the city in force.
class _CityRow extends StatelessWidget {
  const _CityRow({super.key, required this.label, required this.onTap, this.hint, this.count, this.chosen = false});

  final String label;
  final String? hint;
  final int? count;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: chosen,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: AccountText.input, maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (hint != null)
                        Text(hint!, style: AccountText.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 8),
                  Text(count == 1 ? '1 mentor' : '$count mentors', style: AccountText.meta),
                ],
                if (chosen) ...[const SizedBox(width: 8), const Icon(Icons.check_rounded, color: AppColors.primary)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
