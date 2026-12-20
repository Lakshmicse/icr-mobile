import 'package:flutter/material.dart';

import '../mentoring_models.dart';
import 'forms.dart';
import 'kit.dart';

/// A field of the intent sheet that a line of My Matching Profile opens it at.
enum IntentField { careerStage, mentoringGoals, objective, certification, frequency }

/// "What do you want out of mentoring?": the mentee profile a request needs
/// first (`PUT /mentorship/mentees/me`). Only the career stage is required;
/// the rest is what mentors read before they answer. Resolves true once saved;
/// stays open, with what was typed, when the API refuses. With [focus], the
/// sheet opens scrolled to that field.
Future<bool> showIntentSheet(
  BuildContext context, {
  required MenteeIntent? current,
  required List<String> focusOptions,
  required Future<String?> Function(MenteeIntent intent) onSave,
  IntentField? focus,
}) => showFormSheet(
  context,
  (_) => IntentForm(current: current, focusOptions: focusOptions, onSave: onSave, focus: focus),
);

class IntentForm extends StatefulWidget {
  const IntentForm({super.key, required this.current, required this.focusOptions, required this.onSave, this.focus});

  final MenteeIntent? current;
  final List<String> focusOptions;
  final Future<String?> Function(MenteeIntent intent) onSave;
  final IntentField? focus;

  @override
  State<IntentForm> createState() => _IntentFormState();
}

class _IntentFormState extends State<IntentForm> {
  static const _maxFocus = 12;
  late final TextEditingController _goal = TextEditingController(text: widget.current?.goalSummary ?? '');
  late String? _stage = widget.current?.careerStage;
  late final Set<String> _focus = {...?widget.current?.focusAreas};
  late final Set<String> _modes = {...?widget.current?.preferredModes};
  late String? _cadence = widget.current?.cadence;
  late bool _discoverable = widget.current?.discoverable ?? true;

  /// One of ICR's codes, as the website's goals form allows; a value the website saved that the list does not hold
  /// is kept as it is (and offered beside the list) until the member chooses another.
  late String? _certification = widget.current?.targetCertification;
  late final String? _unlistedCertification = switch (widget.current?.targetCertification) {
    final saved? when !icrCertifications.containsKey(saved) => saved,
    _ => null,
  };
  final _blocks = {for (final f in IntentField.values) f: GlobalKey()};
  String? _problem;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final focus = widget.focus;
    if (focus != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _blocks[focus]?.currentContext;
        if (!mounted || target == null) return;
        Scrollable.ensureVisible(target, alignment: 0.1, duration: const Duration(milliseconds: 300));
      });
    }
  }

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  List<String> get _focusChoices => {...widget.focusOptions.take(24), ..._focus}.toList();

  Future<void> _submit() async {
    if (_stage == null) {
      setState(() => _problem = 'Select your career stage first.');
      return;
    }
    if (_goal.text.trim().length > 2000) {
      setState(() => _problem = 'Keep what you want from mentoring under 2,000 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final refusal = await widget.onSave(
      MenteeIntent(
        careerStage: _stage!,
        focusAreas: _focus.toList(),
        goalSummary: _goal.text.trim().isEmpty ? null : _goal.text.trim(),
        preferredModes: _modes.toList(),
        cadence: _cadence,
        timezone: widget.current?.timezone ?? 'Asia/Kolkata',
        discoverable: _discoverable,
        targetCertification: _certification,
      ),
    );
    if (!mounted) return;
    if (refusal != null) {
      setState(() {
        _busy = false;
        _problem = refusal;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return MentoringForm(
      title: 'What You Want from Mentoring',
      subtitle: 'Mentors read this before they answer your request.',
      submitLabel: 'Save',
      busy: _busy,
      problem: _problem,
      onSubmit: _submit,
      children: [
        FieldBlock(
          key: _blocks[IntentField.careerStage],
          label: 'Career Stage',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final MapEntry(key: key, value: label) in careerStages.entries)
                ChoiceChip(
                  label: Text(label),
                  selected: _stage == key,
                  onSelected: (_) => setState(() => _stage = key),
                ),
            ],
          ),
        ),
        FieldBlock(
          key: _blocks[IntentField.mentoringGoals],
          label: 'Mentoring Goals',
          help: _focus.length >= _maxFocus ? 'You have selected the maximum ($_maxFocus).' : 'Select up to $_maxFocus.',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in _focusChoices)
                FilterChip(
                  label: Text(f),
                  selected: _focus.contains(f),
                  onSelected: (on) => setState(() {
                    if (on) {
                      if (_focus.length < _maxFocus) _focus.add(f);
                    } else {
                      _focus.remove(f);
                    }
                  }),
                ),
            ],
          ),
        ),
        FieldBlock(
          key: _blocks[IntentField.objective],
          label: 'My Objective (Optional)',
          child: TextField(
            key: const ValueKey('intent-goal'),
            controller: _goal,
            minLines: 3,
            maxLines: 6,
            maxLength: 2000,
            style: MentoringText.formInput,
            decoration: fieldDecoration('The next step I want to take, and what is in the way'),
          ),
        ),
        // The website's goals form asks it too, from ICR's codes only; mentors who hold it are matched first.
        FieldBlock(
          key: _blocks[IntentField.certification],
          label: 'Target Certification (Optional)',
          help: 'We prioritise mentors who already hold it.',
          child: DropdownButtonFormField<String?>(
            key: const ValueKey('intent-certification'),
            initialValue: _certification,
            isExpanded: true,
            style: MentoringText.formInput,
            decoration: fieldDecoration('None'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('None')),
              if (_unlistedCertification case final saved?)
                DropdownMenuItem<String?>(
                  value: saved,
                  child: Text(saved, overflow: TextOverflow.ellipsis),
                ),
              for (final MapEntry(key: code, value: name) in icrCertifications.entries)
                DropdownMenuItem<String?>(
                  value: code,
                  child: Text('$code · $name', overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => _certification = v),
          ),
        ),
        FieldBlock(
          label: 'Meeting Mode',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final MapEntry(key: key, value: label) in meetingModes.entries)
                FilterChip(
                  label: Text(label),
                  selected: _modes.contains(key),
                  onSelected: (on) => setState(() => on ? _modes.add(key) : _modes.remove(key)),
                ),
            ],
          ),
        ),
        FieldBlock(
          key: _blocks[IntentField.frequency],
          label: 'Meeting Frequency',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final MapEntry(key: key, value: label) in cadences.entries)
                ChoiceChip(
                  label: Text(label),
                  selected: _cadence == key,
                  onSelected: (on) => setState(() => _cadence = on ? key : null),
                ),
            ],
          ),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: _discoverable,
          onChanged: (v) => setState(() => _discoverable = v),
          title: Text('Let Mentors Find Me', style: MentoringText.formLabel),
          subtitle: Text(
            'Mentors can offer you help from their recommendations. Turn it off any time.',
            style: MentoringText.meta,
          ),
        ),
      ],
    );
  }
}
