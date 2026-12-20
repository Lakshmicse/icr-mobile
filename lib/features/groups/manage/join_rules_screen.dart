import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../account/account_labels.dart' show industries, industryLabel;
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_scope.dart';
import 'manage_kit.dart';

/// Automatic approval, how members join (GROUPS.md §2.16): the group as saved, or null when left without saving.
/// Manage's row and the group page's setup tip open it.
Future<GroupDetail?> openGroupJoinRules(BuildContext context, GroupDetail group) => GroupsScope.push<GroupDetail>(
  context,
  (_) => GroupJoinRulesScreen(group: group),
  place: '/groups/${group.slug}/manage',
);

/// The limits of the join rules (`GROUP_JOIN_LIMITS`, API §12).
abstract final class JoinRuleLimits {
  static const industries = 10;
  static const jobTitles = 20;
  static const jobTitle = 100;
  static const skills = 20;
  static const skill = 60;
  static const minConnections = 500;
  static const maxGroups = 100;

  /// What a limit starts at when it is first ticked.
  static const defaultMinConnections = 10;
  static const defaultMaxGroups = 20;
}

/// Words typed as job titles or skills, as the API keeps them (`cleanJoinRuleWords`): trimmed, single-spaced, cut to
/// [max] characters, each once (ignoring case), at most [count].
List<String> cleanJoinWords(Iterable<String> raw, {required int count, required int max}) {
  final seen = <String>{};
  final out = <String>[];
  for (final value in raw) {
    var word = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (word.length > max) word = word.substring(0, max);
    final key = joinWordKey(word);
    if (key.isEmpty || !seen.add(key)) continue;
    out.add(word);
    if (out.length >= count) break;
  }
  return out;
}

/// A typed word as compared (`joinRuleKey`): lower case, single spaces.
String joinWordKey(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// A typed number held to `0..max` (an empty or unreadable box is 0: the website's `whole`).
int wholeNumber(String typed, int max) {
  final n = int.tryParse(typed.trim()) ?? 0;
  return n < 0 ? 0 : (n > max ? max : n);
}

/// LinkedIn's "Select how members join this group", for those who run the group (WEB §13): anyone at once, only those
/// who meet the criteria (industries, job titles, skill keywords), or every request by an owner's or a manager's
/// approval; for the first two, the profile limits (a photo, enough connections, not too many groups). A white page
/// in the create form's vocabulary; "Save" sends the setting (`PUT /groups/:slug/join-rules`), which the API cleans
/// and checks again.
class GroupJoinRulesScreen extends StatefulWidget {
  const GroupJoinRulesScreen({super.key, required this.group});

  final GroupDetail group;

  @override
  State<GroupJoinRulesScreen> createState() => _GroupJoinRulesScreenState();
}

class _GroupJoinRulesScreenState extends State<GroupJoinRulesScreen> with ClosesWhenGroupDeleted {
  late GroupJoinApproval _approval;
  late List<String> _industries;
  late List<String> _titles;
  late List<String> _skills;
  late bool _photo;
  late bool _limitConnections;
  late bool _limitGroups;
  late final TextEditingController _connections;
  late final TextEditingController _groups;
  bool _saving = false;
  String? _notice;

  @override
  String get groupSlug => widget.group.slug;

  @override
  void initState() {
    super.initState();
    // The rules as saved: the page as read when the controller holds a newer one.
    final group = context.read<GroupsController>().viewOf(widget.group.slug).group ?? widget.group;
    final rules = group.joinRules ?? GroupJoinRules(approval: group.joinApproval);
    _approval = rules.approval;
    _industries = [...rules.industries];
    _titles = [...rules.jobTitles];
    _skills = [...rules.skills];
    _photo = rules.needsPhoto;
    _limitConnections = rules.minConnections != null;
    _limitGroups = rules.maxGroups != null;
    _connections = TextEditingController(text: '${rules.minConnections ?? JoinRuleLimits.defaultMinConnections}');
    _groups = TextEditingController(text: '${rules.maxGroups ?? JoinRuleLimits.defaultMaxGroups}');
  }

  @override
  void dispose() {
    _connections.dispose();
    _groups.dispose();
    super.dispose();
  }

  bool get _hasCriteria => _industries.isNotEmpty || _titles.isNotEmpty || _skills.isNotEmpty;

  bool get _canSave => !_saving && (_approval != GroupJoinApproval.criteria || _hasCriteria);

  GroupJoinRules get _rules => GroupJoinRules(
    approval: _approval,
    industries: _industries,
    jobTitles: _titles,
    skills: _skills,
    needsPhoto: _photo,
    minConnections: _limitConnections ? wholeNumber(_connections.text, JoinRuleLimits.minConnections) : null,
    maxGroups: _limitGroups ? wholeNumber(_groups.text, JoinRuleLimits.maxGroups) : null,
  );

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final groups = context.read<GroupsController>();
    setState(() {
      _saving = true;
      _notice = null;
    });
    final approval = _approval;
    final answer = await groups.setJoinRules(widget.group, _rules);
    if (!mounted) return;
    final error = answer.error;
    if (error != null) {
      setState(() {
        _saving = false;
        // The API's own refusal (NO_CRITERIA) says what to do; a lost connection is the page's sentence.
        _notice = groups.lastRefusalCode != null ? error : 'Your changes could not be saved. Try again.';
      });
      return;
    }
    Navigator.of(context).pop(answer.group);
    showGroupToast(context, switch (approval) {
      GroupJoinApproval.anyone => 'Anyone can now join the group without approval.',
      GroupJoinApproval.criteria => 'Members who meet your criteria now join without approval.',
      GroupJoinApproval.admin => 'Requests to join now wait for an admin.',
    });
  }

  @override
  Widget build(BuildContext context) {
    closeIfDeleted(context);
    final notice = _notice;
    return ManagePageFrame(
      key: const ValueKey('rules-page'),
      title: 'Automatic approval',
      ground: LiLook.white,
      actions: [
        LiToolbarAction(
          key: const ValueKey('rules-save'),
          label: 'Save',
          form: true,
          onTap: _canSave ? () => unawaited(_save()) : null,
        ),
      ],
      body: ListView(
        padding: EdgeInsets.only(bottom: ManagePageFrame.bottomInset(context) + 24),
        children: [
          if (notice != null) KeyedSubtree(key: const ValueKey('rules-error'), child: LiNoticeBlock(notice)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupFormSide),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                Text('Select how members join this group', style: LiType.formSection),
                const SizedBox(height: 16),
                ..._options(),
                if (_approval == GroupJoinApproval.criteria) ..._criteria(),
                if (_approval != GroupJoinApproval.admin) ..._limits(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _options() {
    Widget option(GroupJoinApproval approval, String label, String hint) => LiRadioOption(
      key: ValueKey('rules-option:${approval.name}'),
      label: label,
      hint: hint,
      selected: _approval == approval,
      enabled: !_saving,
      onTap: () => setState(() {
        _approval = approval;
        _notice = null;
      }),
    );
    return [
      option(GroupJoinApproval.anyone, 'Anyone can join without approval', 'People join as soon as they press Join.'),
      const SizedBox(height: 24),
      option(
        GroupJoinApproval.criteria,
        'Only members who meet the criteria',
        'People who match the industries, job titles or skills you choose join at once. Everyone else asks to join.',
      ),
      const SizedBox(height: 24),
      option(
        GroupJoinApproval.admin,
        'Members require admin approval',
        'Every request to join waits for an owner or a manager to approve it.',
      ),
    ];
  }

  List<Widget> _criteria() => [
    const SizedBox(height: 24),
    Text('Criteria', style: LiType.formSection),
    const SizedBox(height: 4),
    Text(
      'Members who meet any of these criteria are approved automatically. Everyone else asks to join, and an admin '
      'decides.',
      style: LiType.formOptionHint,
    ),
    const SizedBox(height: 16),
    _CriteriaBlock(
      key: const ValueKey('rules-industries'),
      label: 'Industries',
      hint: 'Members who work in one of these industries. Up to 10.',
      chips: [
        for (final key in _industries)
          _ValueChip(
            key: ValueKey('rules-industry:$key'),
            label: industryLabel(key) ?? key,
            onRemove: () => setState(() => _industries = _without(_industries, key)),
          ),
      ],
      add: _industries.length < JoinRuleLimits.industries
          ? _AddChip(key: const ValueKey('rules-add-industry'), label: 'Add industry', onTap: _addIndustries)
          : null,
    ),
    const SizedBox(height: 24),
    _CriteriaBlock(
      key: const ValueKey('rules-titles'),
      label: 'Job titles',
      hint: 'Members whose current job title includes one of these.',
      chips: [
        for (final (i, title) in _titles.indexed)
          _ValueChip(
            key: ValueKey('rules-title:$i'),
            label: title,
            onRemove: () => setState(() => _titles = [..._titles]..removeAt(i)),
          ),
      ],
      add: _titles.length < JoinRuleLimits.jobTitles
          ? _AddChip(key: const ValueKey('rules-add-title'), label: 'Add job title', onTap: _addTitle)
          : null,
    ),
    const SizedBox(height: 24),
    _CriteriaBlock(
      key: const ValueKey('rules-skills'),
      label: 'Skill keywords',
      hint: 'Members with a skill that includes one of these words.',
      chips: [
        for (final (i, skill) in _skills.indexed)
          _ValueChip(
            key: ValueKey('rules-skill:$i'),
            label: skill,
            onRemove: () => setState(() => _skills = [..._skills]..removeAt(i)),
          ),
      ],
      add: _skills.length < JoinRuleLimits.skills
          ? _AddChip(key: const ValueKey('rules-add-skill'), label: 'Add skill', onTap: _addSkill)
          : null,
    ),
    if (!_hasCriteria) ...[
      const SizedBox(height: 16),
      Text('Add at least one industry, job title or skill keyword.', style: LiType.formOptionHint),
    ],
  ];

  List<Widget> _limits() => [
    const SizedBox(height: 24),
    Text('Profile limits', style: LiType.formSection),
    const SizedBox(height: 4),
    Text('Members must also meet these to join without approval.', style: LiType.formOptionHint),
    const SizedBox(height: 16),
    LiCheckOption(
      key: const ValueKey('rules-photo'),
      label: 'Profile photo',
      hint: 'They have a profile photo.',
      value: _photo,
      enabled: !_saving,
      onChanged: (on) => setState(() => _photo = on),
    ),
    const SizedBox(height: 24),
    _LimitOption(
      key: const ValueKey('rules-connections'),
      label: 'Minimum number of connections',
      before: 'At least ',
      after: ' connections',
      value: _limitConnections,
      enabled: !_saving,
      onChanged: (on) => setState(() => _limitConnections = on),
      field: _NumberField(
        key: const ValueKey('rules-connections-field'),
        controller: _connections,
        enabled: _limitConnections && !_saving,
        label: 'Minimum number of connections',
      ),
    ),
    const SizedBox(height: 24),
    _LimitOption(
      key: const ValueKey('rules-groups'),
      label: 'Limited number of group memberships',
      before: 'In no more than ',
      after: ' groups',
      value: _limitGroups,
      enabled: !_saving,
      onChanged: (on) => setState(() => _limitGroups = on),
      field: _NumberField(
        key: const ValueKey('rules-groups-field'),
        controller: _groups,
        enabled: _limitGroups && !_saving,
        label: 'Limited number of group memberships',
      ),
    ),
  ];

  static List<String> _without(List<String> list, String value) => [
    for (final v in list)
      if (v != value) v,
  ];

  // --- the sheets that add criteria --------------------------------------------------------------------------------

  /// "Add industry": the 16 industries with tick boxes (at most 10 ticked); a tick shows on the page at once.
  void _addIndustries() => unawaited(
    showGroupSheet<void>(
      context,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          void toggle(String key) {
            final on = _industries.contains(key);
            if (!on && _industries.length >= JoinRuleLimits.industries) return;
            setState(() => _industries = on ? _without(_industries, key) : [..._industries, key]);
            setSheet(() {});
          }

          final full = _industries.length >= JoinRuleLimits.industries;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const GroupSheetTitle('Industries'),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final (key, label) in industries)
                      _TickRow(
                        key: ValueKey('rules-industry-option:$key'),
                        label: label,
                        value: _industries.contains(key),
                        enabled: _industries.contains(key) || !full,
                        onTap: () => toggle(key),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  /// "Add job title": a field and the suggested titles holding the typed words; a pick or Enter adds one.
  void _addTitle() {
    // Read once a session by the controller; the sheet draws them once they come.
    final titles = context.read<GroupsController>().jobTitles();
    unawaited(showGroupSheet<void>(context, builder: (sheet) => _titleSheet(titles)));
  }

  Widget _titleSheet(Future<List<String>> titles) => _WordSheet(
    title: 'Job titles',
    hint: 'Type a job title',
    max: JoinRuleLimits.jobTitle,
    fieldKey: const ValueKey('rules-title-field'),
    suggestions: titles,
    taken: {for (final t in _titles) joinWordKey(t)},
    onAdd: (words) => setState(
      () =>
          _titles = cleanJoinWords([..._titles, words], count: JoinRuleLimits.jobTitles, max: JoinRuleLimits.jobTitle),
    ),
  );

  /// "Add skill": a field; Enter adds the words as typed.
  void _addSkill() => unawaited(
    showGroupSheet<void>(
      context,
      builder: (sheet) => _WordSheet(
        title: 'Skill keywords',
        hint: 'Type a skill and press Enter',
        max: JoinRuleLimits.skill,
        fieldKey: const ValueKey('rules-skill-field'),
        taken: {for (final s in _skills) joinWordKey(s)},
        onAdd: (words) => setState(
          () => _skills = cleanJoinWords([..._skills, words], count: JoinRuleLimits.skills, max: JoinRuleLimits.skill),
        ),
      ),
    ),
  );
}

/// One list of criteria: its label 14/400 #1A1A1A, its hint 12/400 #666666, then the chosen values as chips and the
/// "Add …" chip.
class _CriteriaBlock extends StatelessWidget {
  const _CriteriaBlock({super.key, required this.label, required this.hint, required this.chips, this.add});

  final String label;
  final String hint;
  final List<Widget> chips;
  final Widget? add;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: LiType.formStrong),
      const SizedBox(height: 2),
      Text(hint, style: LiType.formOptionHint),
      const SizedBox(height: 4),
      Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [...chips, ?add]),
    ],
  );
}

/// A chosen value: a #01754F pill (32 dp in a 48 dp touch box) with the value 16/500 white and a white 12 dp X; a tap
/// removes it ("Remove `value`").
class _ValueChip extends StatelessWidget {
  const _ValueChip({super.key, required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: 'Remove $label',
    onTap: onRemove,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onRemove,
      child: SizedBox(
        height: 48,
        child: Center(
          widthFactor: 1,
          child: Container(
            height: LiLook.groupPill,
            padding: const EdgeInsets.only(left: LiLook.pillButtonPad, right: 10),
            decoration: const ShapeDecoration(color: LiLook.green, shape: StadiumBorder()),
            // The words on the pill's baseline (22.3 dp down, as every pill's), the X on its middle.
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: Baseline(
                    baseline: LiGroupPill.baseline,
                    baselineType: TextBaseline.alphabetic,
                    child: Text(label, style: LiType.pillFilled, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(width: 6),
                const Padding(
                  padding: EdgeInsets.only(top: (LiLook.groupPill - 12) / 2),
                  child: LiIcon(LiGlyph.close, size: 12, color: LiLook.white),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// "Add …": the create form's "Add Industry +" chip (white, 1 dp #B2B2B2, 16/500 #404040 and a trailing plus).
class _AddChip extends StatelessWidget {
  const _AddChip({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      LiGroupPill(label: label, look: LiPillLook.choice, trailing: LiGlyph.plus, onTap: onTap);
}

/// A row of a ticking sheet: the tick box at x 24, the words 14/400 #191919 at x 64, 48 dp; inert at 40 % when it may
/// not be ticked.
class _TickRow extends StatelessWidget {
  const _TickRow({super.key, required this.label, required this.value, required this.onTap, this.enabled = true});

  final String label;
  final bool value;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget row = SizedBox(
      height: LiLook.groupSheetRow,
      child: Row(
        children: [
          const SizedBox(width: LiLook.groupSheetGlyphLeft),
          LiCheckbox(value: value),
          const SizedBox(width: LiLook.groupChoiceTextLeft - LiLook.groupSheetGlyphLeft - LiLook.groupCheckbox),
          Expanded(
            child: Text(label, style: LiType.activityText, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: LiLook.groupSheetGlyphLeft),
        ],
      ),
    );
    if (!enabled) row = Opacity(opacity: LiLook.groupDisabledOpacity, child: row);
    return Semantics(
      container: true,
      checked: value,
      enabled: enabled,
      label: label,
      onTap: enabled ? onTap : null,
      excludeSemantics: true,
      child: InkWell(onTap: enabled ? onTap : null, child: row),
    );
  }
}

/// A sheet that adds one typed value (a job title, a skill): an underlined field, and the [suggestions] holding the
/// typed words (job titles); Enter keeps the words as typed, a suggestion is taken as it is; either closes the sheet.
class _WordSheet extends StatefulWidget {
  const _WordSheet({
    required this.title,
    required this.hint,
    required this.max,
    required this.fieldKey,
    required this.taken,
    required this.onAdd,
    this.suggestions,
  });

  final String title;
  final String hint;
  final int max;
  final Key fieldKey;

  /// The values already chosen (compared as typed words are): not suggested again.
  final Set<String> taken;
  final ValueChanged<String> onAdd;
  final Future<List<String>>? suggestions;

  @override
  State<_WordSheet> createState() => _WordSheetState();
}

class _WordSheetState extends State<_WordSheet> {
  final _words = TextEditingController();
  List<String> _all = const [];

  @override
  void initState() {
    super.initState();
    _words.addListener(() => setState(() {}));
    widget.suggestions?.then((titles) {
      if (mounted) setState(() => _all = titles);
    });
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  void _add(String words) {
    if (words.trim().isEmpty) return;
    widget.onAdd(words);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final typed = joinWordKey(_words.text);
    final matches = [
      for (final s in _all)
        if (!widget.taken.contains(joinWordKey(s)) && s.toLowerCase().contains(typed)) s,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupSheetTitle(widget.title),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.groupFormSide),
          child: LiUnderlineField(
            key: widget.fieldKey,
            hint: widget.hint,
            controller: _words,
            maxLength: widget.max,
            counter: false,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: _add,
          ),
        ),
        if (matches.isNotEmpty)
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final (i, title) in matches.indexed)
                  GroupSheetRow(key: ValueKey('rules-title-option:$i'), label: title, onTap: () => _add(title)),
              ],
            ),
          ),
      ],
    );
  }
}

/// A profile limit with its number inside the sentence ("At least `10` connections"): the form's tick box option
/// (the box centred 24 dp in and 24 dp down, the label 14/400 #1A1A1A 56 dp in), and under the label the sentence
/// 12/400 #666666 around a 56 dp underlined number box. The whole option ticks; the box takes its own taps.
class _LimitOption extends StatelessWidget {
  const _LimitOption({
    super.key,
    required this.label,
    required this.before,
    required this.after,
    required this.value,
    required this.onChanged,
    required this.field,
    this.enabled = true,
  });

  final String label;
  final String before;
  final String after;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final Widget field;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? toggle = enabled ? () => onChanged(!value) : null;
    const markLeft = LiLook.groupCheckboxCentreX - LiLook.groupFormSide - LiLook.groupCheckbox / 2;
    const wordsLeft = LiLook.groupOptionTextLeft - LiLook.groupFormSide;
    return Semantics(
      container: true,
      checked: value,
      enabled: enabled,
      label: label,
      onTap: toggle,
      child: InkWell(
        onTap: toggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: LiLook.groupOptionMin),
          child: Stack(
            children: [
              Positioned(
                left: markLeft,
                top: LiLook.groupOptionMin / 2 - LiLook.groupCheckbox / 2,
                child: LiCheckbox(value: value, enabled: enabled),
              ),
              Padding(
                padding: const EdgeInsets.only(left: wordsLeft),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Baseline(
                      baseline: LiLook.groupOptionLabelBaseline,
                      baselineType: TextBaseline.alphabetic,
                      child: ExcludeSemantics(child: Text(label, style: LiType.formStrong)),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(before, style: LiType.formOptionHint),
                        SizedBox(width: 56, child: field),
                        Text(after, style: LiType.formOptionHint),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The number box inside a limit's sentence: digits only, three at most, an underline (#404040, #0A66C2 with the
/// focus, #B3B3B3 while the limit is not ticked).
class _NumberField extends StatelessWidget {
  const _NumberField({super.key, required this.controller, required this.enabled, required this.label});

  final TextEditingController controller;
  final bool enabled;
  final String label;

  @override
  Widget build(BuildContext context) {
    InputBorder line(Color colour, double width) => UnderlineInputBorder(
      borderSide: BorderSide(color: colour, width: width),
    );
    return Semantics(
      label: label,
      child: TextField(
        controller: controller,
        enabled: enabled,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        style: LiType.formOptionHint.copyWith(color: enabled ? LiLook.title : LiLook.disabledLabel),
        cursorColor: LiLook.blue,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.only(top: 6, bottom: 4),
          border: line(LiLook.icon, LiLook.groupUnderline),
          enabledBorder: line(LiLook.icon, LiLook.groupUnderline),
          focusedBorder: line(LiLook.blue, LiLook.groupUnderlineFocused),
          disabledBorder: line(LiLook.disabledLabel, LiLook.groupUnderline),
        ),
      ),
    );
  }
}
