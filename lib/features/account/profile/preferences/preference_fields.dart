import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/detail_sheet.dart' show SheetHandle;
import '../../widgets/account_kit.dart';

/// The job preferences sheet's fields: several free-text values with suggestions (roles, cities), a set of chips to
/// tick (work mode, job types) and a list to pick several from up to a limit (industries, functions). Every key
/// starts with the field's [keyPrefix], so one sheet can hold several of a kind.

/// Several values, each typed or taken from the suggestions [load] reads the first time the box is used: the chosen
/// ones as removable chips, the box, and the suggestions that match what is typed.
class TagSearchField extends StatefulWidget {
  const TagSearchField({
    super.key,
    required this.keyPrefix,
    required this.label,
    required this.hint,
    required this.items,
    required this.onChanged,
    required this.load,
    required this.max,
    required this.maxLength,
  });

  final String keyPrefix;
  final String label;
  final String hint;
  final List<String> items;
  final ValueChanged<List<String>> onChanged;

  /// The suggestions (job titles, city names), read once; a failure leaves typing as the only way in.
  final Future<List<String>> Function() load;
  final int max;
  final int maxLength;

  @override
  State<TagSearchField> createState() => _TagSearchFieldState();
}

class _TagSearchFieldState extends State<TagSearchField> {
  final _text = TextEditingController();
  List<String>? _suggestions;
  bool _reading = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    if (_suggestions != null || _reading) return;
    _reading = true;
    try {
      final all = await widget.load();
      if (mounted) setState(() => _suggestions = all);
    } catch (_) {
      if (mounted) setState(() => _suggestions = const []);
    } finally {
      _reading = false;
    }
  }

  bool _has(String s) => widget.items.any((i) => i.toLowerCase() == s.toLowerCase());

  void _add(String raw) {
    final s = raw.trim();
    if (s.isEmpty || _has(s) || widget.items.length >= widget.max) return;
    widget.onChanged([...widget.items, s]);
    _text.clear();
    setState(() {});
  }

  void _remove(String s) => widget.onChanged([
    for (final i in widget.items)
      if (i != s) i,
  ]);

  @override
  Widget build(BuildContext context) {
    final p = widget.keyPrefix;
    final full = widget.items.length >= widget.max;
    final q = _text.text.trim().toLowerCase();
    final offered = q.isEmpty
        ? const <String>[]
        : [
            for (final s in _suggestions ?? const <String>[])
              if (!_has(s) && s.toLowerCase().contains(q)) s,
          ].take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AccountField(
          fieldKey: Key('$p.input'),
          label: widget.label,
          controller: _text,
          hint: full ? 'Maximum number added' : widget.hint,
          enabled: !full,
          maxLength: widget.maxLength,
          helper: '${widget.items.length} of ${widget.max}',
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            _read();
            setState(() {});
          },
          onSubmitted: _add,
          suffix: IconButton(
            key: Key('$p.add'),
            tooltip: 'Add',
            onPressed: full || _text.text.trim().isEmpty ? null : () => _add(_text.text),
            icon: const Icon(Icons.add_circle_rounded, color: AppColors.primary),
          ),
        ),
        if (offered.isNotEmpty && !full)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in offered)
                  ActionChip(
                    key: Key('$p.suggest.$s'),
                    label: Text('+ $s', style: AccountText.chip),
                    onPressed: () => _add(s),
                    backgroundColor: AppColors.slate50,
                    side: const BorderSide(color: AppColors.slate200),
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
        if (widget.items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in widget.items)
                  InputChip(
                    key: Key('$p.chip.$s'),
                    label: Text(s, style: AccountText.chip.copyWith(fontWeight: FontWeight.w600)),
                    onDeleted: () => _remove(s),
                    deleteButtonTooltipMessage: 'Remove $s',
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.slate300),
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A label over chips to tick, any number of them; [emptyText] under them while none is ticked ("No Preference").
class MultiChoiceChips extends StatelessWidget {
  const MultiChoiceChips({
    super.key,
    required this.keyPrefix,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
    required this.emptyText,
  });

  final String keyPrefix;
  final String label;

  /// (key, label), in the order shown.
  final List<(String, String)> options;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: AccountText.label),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (key, name) in options)
                FilterChip(
                  key: Key('$keyPrefix.$key'),
                  label: Text(name, style: AccountText.chip),
                  selected: selected.contains(key),
                  onSelected: (on) => onChanged([
                    for (final (k, _) in options)
                      if (k == key ? on : selected.contains(k)) k,
                  ]),
                  backgroundColor: Colors.white,
                  selectedColor: const Color(0xFFE7EEFF),
                  checkmarkColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.slate300),
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          if (selected.isEmpty) ...[const SizedBox(height: 5), Text(emptyText, style: AccountText.meta)],
        ],
      ),
    );
  }
}

/// Up to [max] of a long list (industries, job functions): the names chosen in a field that opens the list, where
/// each is ticked; [emptyText] stands in the field while none is chosen ("Any industry").
class PickManyField extends StatelessWidget {
  const PickManyField({
    super.key,
    required this.keyPrefix,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
    required this.max,
    required this.emptyText,
    this.loading = false,
  });

  final String keyPrefix;
  final String label;

  /// (key, name), in the order offered.
  final List<(String, String)> options;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;
  final int max;
  final String emptyText;

  /// The list is still being read: the field waits.
  final bool loading;

  String _nameOf(String key) {
    for (final (k, name) in options) {
      if (k == key) return name;
    }
    return key;
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => _PickManySheet(keyPrefix: keyPrefix, title: label, options: options, initial: selected, max: max),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return AccountSelectField(
      key: Key(keyPrefix),
      label: label,
      hint: emptyText,
      value: selected.isEmpty ? null : selected.map(_nameOf).join(', '),
      helper: 'Up to $max.',
      onTap: loading ? null : () => _open(context),
      onClear: () => onChanged(const []),
    );
  }
}

class _PickManySheet extends StatefulWidget {
  const _PickManySheet({
    required this.keyPrefix,
    required this.title,
    required this.options,
    required this.initial,
    required this.max,
  });

  final String keyPrefix;
  final String title;
  final List<(String, String)> options;
  final List<String> initial;
  final int max;

  @override
  State<_PickManySheet> createState() => _PickManySheetState();
}

class _PickManySheetState extends State<_PickManySheet> {
  late final List<String> _picked = [...widget.initial];

  @override
  Widget build(BuildContext context) {
    final full = _picked.length >= widget.max;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(rule: false, height: 24, top: 10),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
            child: Row(
              children: [
                Expanded(child: Text(widget.title, style: AccountText.cardTitle)),
                Text('${_picked.length} of ${widget.max}', style: AccountText.meta),
                const SizedBox(width: 8),
                TextButton(
                  key: Key('${widget.keyPrefix}.done'),
                  onPressed: () => Navigator.of(context).pop([
                    for (final (k, _) in widget.options)
                      if (_picked.contains(k)) k,
                    // A key Master Data no longer lists stays chosen until it is cleared.
                    for (final k in _picked)
                      if (!widget.options.any((o) => o.$1 == k)) k,
                  ]),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: AppColors.slate100),
          Expanded(
            child: ListView(
              children: [
                for (final (key, name) in widget.options)
                  CheckboxListTile(
                    key: Key('${widget.keyPrefix}.option.$key'),
                    value: _picked.contains(key),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(name, style: AccountText.input),
                    dense: true,
                    onChanged: !_picked.contains(key) && full
                        ? null
                        : (on) => setState(() => on == true ? _picked.add(key) : _picked.remove(key)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
