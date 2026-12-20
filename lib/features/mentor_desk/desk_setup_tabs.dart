import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart';
import '../mentorship_my/hub/settings_time_zone.dart' show isTimeZone, timeZones;
import '../mentorship_my/mentoring_format.dart';
import '../mentorship_my/mentoring_models.dart';
import '../mentorship_my/widgets/forms.dart';
import '../mentorship_my/widgets/kit.dart';
import 'mentor_desk_controller.dart';
import 'mentor_desk_models.dart';

/// The API's limits (`MAX_AVAILABILITY_BLOCKS`, `MAX_MENTOR_CAPACITY`, the profile DTO).
const maxAvailabilityBlocks = 21;
const maxAvailabilityNote = 280;
const maxBio = 20000;
const maxTimezone = 64;

/// Why a set of weekly windows would be refused, in the API's words (or ours for the cap), or null when fine.
String? hoursProblem(List<WeeklyBlock> blocks) {
  if (blocks.length > maxAvailabilityBlocks) return 'You can keep at most $maxAvailabilityBlocks windows.';
  for (final b in blocks) {
    if (b.endMin <= b.startMin) return 'Each window must end after it starts.';
  }
  final byDay = <int, List<WeeklyBlock>>{};
  for (final b in blocks) {
    byDay.putIfAbsent(b.weekday, () => []).add(b);
  }
  for (final list in byDay.values) {
    list.sort((a, b) => a.startMin.compareTo(b.startMin));
    for (var i = 1; i < list.length; i++) {
      if (list[i].startMin < list[i - 1].endMin) return 'Windows on the same day must not overlap.';
    }
  }
  return null;
}

/// The week as it reads on a phone, Monday first; the API's 0 is Sunday.
const weekOrder = [1, 2, 3, 4, 5, 6, 0];

/// Windows in the week's order: by day, then by start.
int compareBlocks(WeeklyBlock a, WeeklyBlock b) {
  final d = a.weekday.compareTo(b.weekday);
  return d != 0 ? d : a.startMin.compareTo(b.startMin);
}

/// Whether two weeks hold the same windows, in any order.
bool sameWeek(List<WeeklyBlock> a, List<WeeklyBlock> b) {
  if (a.length != b.length) return false;
  final x = [...a]..sort(compareBlocks);
  final y = [...b]..sort(compareBlocks);
  for (var i = 0; i < x.length; i++) {
    if (x[i] != y[i]) return false;
  }
  return true;
}

/// "Add Hours" (the website's words for the button that opens it): the sheet that adds one window on one or several
/// days, checked against [existing]. The windows to add, or null when the member closed it.
Future<List<WeeklyBlock>?> showAddWindowSheet(BuildContext context, List<WeeklyBlock> existing) =>
    showModalBottomSheet<List<WeeklyBlock>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => AddWindowForm(existing: existing),
    );

/// The weekly hours the mentor takes calls in. Edit a day, then save: the API replaces them all at once.
class DeskHoursTab extends StatefulWidget {
  const DeskHoursTab({super.key, required this.controller});

  final MentorDeskController controller;

  @override
  State<DeskHoursTab> createState() => _DeskHoursTabState();
}

class _DeskHoursTabState extends State<DeskHoursTab> {
  List<WeeklyBlock>? _blocks;
  bool _busy = false;
  String? _problem;

  List<WeeklyBlock> get _saved => widget.controller.settings.data?.blocks ?? const [];

  List<WeeklyBlock> get _working => _blocks ?? _saved;

  bool get _dirty => !sameWeek(_working, _saved);

  Future<void> _addWindows() async {
    final result = await showAddWindowSheet(context, _working);
    if (result == null || result.isEmpty || !mounted) return;
    setState(() {
      _blocks = [..._working, ...result]..sort(compareBlocks);
      _problem = null;
    });
  }

  Future<void> _save() async {
    final blocks = _working;
    final bad = hoursProblem(blocks);
    if (bad != null) {
      setState(() => _problem = bad);
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final refusal = await widget.controller.saveHours(blocks);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (refusal == null) {
        _blocks = null;
      } else {
        _problem = refusal;
      }
    });
    if (refusal == null) showMessage(context, 'Hours saved.');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.settings.data;
    final loading = s == null && c.settings.loading;
    final failed = s == null ? c.settings.error : null;
    final blocks = _working;
    final children = <Widget>[
      if (s != null) ...[
        Callout(
          tone: PillTone.blue,
          text:
              'Members book calls with you within these windows, in ${s.timezone}. '
              'Your phone may be in another time zone. The times here are shown as you set them.',
        ),
        const SizedBox(height: 4),
        for (final day in weekOrder)
          HoursDayRow(
            day: day,
            blocks: [
              for (final b in blocks)
                if (b.weekday == day) b,
            ]..sort(compareBlocks),
            onRemove: (b) => setState(() {
              _blocks = [
                for (final x in blocks)
                  if (x != b) x,
              ];
              _problem = null;
            }),
          ),
        if (blocks.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'No hours set. Members can still ask you for a time, and you select it.',
              style: MentoringText.body,
            ),
          ),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_problem!, style: MentoringText.error),
          ),
        ActionWrap(
          top: 14,
          children: [
            QuietButton(
              key: const ValueKey('add-window'),
              label: 'Add Hours',
              icon: LucideIcons.plus,
              onPressed: _addWindows,
            ),
            SolidButton(label: 'Save Hours', busy: _busy, onPressed: _dirty ? _save : null),
            if (_dirty) QuietButton(label: 'Discard', onPressed: () => setState(() => _blocks = null)),
          ],
        ),
      ],
    ];
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Hours',
      onRefresh: () async {
        setState(() => _blocks = null);
        await c.refreshTab(DeskTab.availability);
      },
      children: loading || failed != null ? const [] : children,
    );
  }
}

/// One day of the week: its name, then its windows as chips the member removes, or "Not available"; a hairline under
/// it. The Mentor Dashboard's Availability and My Mentoring's Settings both draw the week with it.
class HoursDayRow extends StatelessWidget {
  const HoursDayRow({super.key, required this.day, required this.blocks, required this.onRemove});

  final int day;
  final List<WeeklyBlock> blocks;
  final ValueChanged<WeeklyBlock> onRemove;

  @override
  Widget build(BuildContext context) {
    // A day is a row closed by a hairline, never an outlined box (the owner's rule, Nov 2026).
    return Column(
      key: ValueKey('day-$day'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 96, child: Text(weekdayNames[day], style: MentoringText.bodyStrong)),
              Expanded(
                child: blocks.isEmpty
                    ? Text('Not available', style: MentoringText.meta)
                    : Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final b in blocks)
                            InputChip(
                              key: ValueKey('window-$day-${b.startMin}-${b.endMin}'),
                              label: Text(b.span),
                              onDeleted: () => onRemove(b),
                              deleteButtonTooltipMessage: 'Remove ${weekdayNames[day]} ${b.span}',
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
      ],
    );
  }
}

/// Adds one window, on one or several days ([showAddWindowSheet]).
class AddWindowForm extends StatefulWidget {
  const AddWindowForm({super.key, required this.existing});

  final List<WeeklyBlock> existing;

  @override
  State<AddWindowForm> createState() => _AddWindowFormState();
}

class _AddWindowFormState extends State<AddWindowForm> {
  final _days = <int>{};
  int _start = 18 * 60;
  int _end = 20 * 60;
  String? _problem;

  Future<void> _pick(bool start) async {
    final cur = start ? _start : _end;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
    );
    if (t == null || !mounted) return;
    setState(() {
      if (start) {
        _start = t.hour * 60 + t.minute;
      } else {
        _end = t.hour * 60 + t.minute;
      }
      _problem = null;
    });
  }

  void _add() {
    if (_days.isEmpty) {
      setState(() => _problem = 'Select at least one day.');
      return;
    }
    final added = [for (final d in _days) WeeklyBlock(weekday: d, startMin: _start, endMin: _end)];
    final bad = hoursProblem([...widget.existing, ...added]);
    if (bad != null) {
      setState(() => _problem = bad);
      return;
    }
    Navigator.pop(context, added);
  }

  @override
  Widget build(BuildContext context) {
    return MentoringForm(
      title: 'Add Hours',
      subtitle: 'The hours you take calls, on the days you select.',
      submitLabel: 'Add Window',
      problem: _problem,
      onSubmit: _add,
      children: [
        FieldBlock(
          label: 'Days',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final d in weekOrder)
                FilterChip(
                  key: ValueKey('pick-day-$d'),
                  label: Text(weekdayNames[d].substring(0, 3)),
                  selected: _days.contains(d),
                  onSelected: (on) => setState(() {
                    on ? _days.add(d) : _days.remove(d);
                    _problem = null;
                  }),
                ),
            ],
          ),
        ),
        FieldBlock(
          label: 'From and To',
          child: Row(
            children: [
              Expanded(
                child: QuietButton(
                  key: const ValueKey('window-start'),
                  label: hm(_start),
                  icon: LucideIcons.clock,
                  onPressed: () => _pick(true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: QuietButton(
                  key: const ValueKey('window-end'),
                  label: hm(_end),
                  icon: LucideIcons.clock,
                  onPressed: () => _pick(false),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

/// Why a time zone would be refused, or null when fine: blank, or a name the API cannot read as a zone. The API turns
/// the weekly hours into bookable times with that zone and fails on a name it does not know, so a mentor saved with
/// one could not be booked by anyone. The names it reads are [timeZones] and their old spellings ([isTimeZone]).
String? timezoneProblem(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return 'Enter your time zone, for example Asia/Kolkata.';
  return isTimeZone(t) ? null : 'Choose a time zone from the list, for example Asia/Kolkata.';
}

/// Why the note on the mentor's availability would be refused (longer than the API keeps), or null when fine.
String? availabilityNoteProblem(String raw) => raw.trim().length > maxAvailabilityNote
    ? 'Keep the note on your availability under $maxAvailabilityNote characters.'
    : null;

/// Plain text to the `<p>` paragraphs the API keeps (a blank line or a line break starts a paragraph).
String bioToHtml(String text) {
  final paragraphs = text.split(RegExp(r'\n+')).map((p) => p.trim()).where((p) => p.isNotEmpty);
  String esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
  return paragraphs.map((p) => '<p>${esc(p)}</p>').join();
}

/// How the mentor meets and how much they take on: modes, rhythm, places, timezone, standing link, note, bio.
/// Only what changed is sent, and a bio is sent only when it was edited (the editor here is plain text, so an
/// untouched rich bio keeps its formatting).
class DeskSettingsTab extends StatefulWidget {
  const DeskSettingsTab({super.key, required this.controller});

  final MentorDeskController controller;

  @override
  State<DeskSettingsTab> createState() => _DeskSettingsTabState();
}

class _DeskSettingsTabState extends State<DeskSettingsTab> {
  final _timezone = TextEditingController();
  final _link = TextEditingController();
  final _note = TextEditingController();
  final _bio = TextEditingController();
  Set<String> _modes = {};
  String? _cadence;
  DeskSettings? _loadedFor;
  String? _problem;
  bool _busy = false;

  @override
  void dispose() {
    _timezone.dispose();
    _link.dispose();
    _note.dispose();
    _bio.dispose();
    super.dispose();
  }

  /// Fills the form from the API's copy, once per copy (a save or a refresh brings a new one).
  void _fill(DeskSettings s) {
    if (identical(_loadedFor, s)) return;
    _loadedFor = s;
    _timezone.text = s.timezone;
    _link.text = s.meetingLink;
    _note.text = s.availabilityNote;
    _bio.text = plainText(s.bioHtml);
    _modes = {...s.preferredModes};
    _cadence = s.cadence;
  }

  Map<String, dynamic> _changes(DeskSettings s) => {
    if (!_sameSet(_modes, s.preferredModes.toSet())) 'preferredModes': _modes.toList(),
    if (_cadence != null && _cadence != s.cadence) 'cadence': _cadence,
    if (_timezone.text.trim() != s.timezone) 'timezone': _timezone.text.trim(),
    if (_link.text.trim() != s.meetingLink) 'meetingLink': _link.text.trim().isEmpty ? '' : normaliseLink(_link.text),
    if (_note.text.trim() != s.availabilityNote.trim()) 'availabilityNote': _note.text.trim(),
    if (_bio.text.trim() != plainText(s.bioHtml).trim()) 'bioHtml': bioToHtml(_bio.text),
  };

  static bool _sameSet(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

  Future<void> _save(DeskSettings s) async {
    final changes = _changes(s);
    if (changes.isEmpty) return;
    if (_modes.isEmpty) {
      setState(() => _problem = 'Select at least one meeting mode.');
      return;
    }
    final zone = timezoneProblem(_timezone.text);
    if (zone != null) {
      setState(() => _problem = zone);
      return;
    }
    final bad = linkProblem(_link.text);
    if (bad != null) {
      setState(() => _problem = bad);
      return;
    }
    final note = availabilityNoteProblem(_note.text);
    if (note != null) {
      setState(() => _problem = note);
      return;
    }
    if (bioToHtml(_bio.text).length > maxBio) {
      setState(() => _problem = 'Your bio is too long. Keep it under $maxBio characters.');
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final refusal = await widget.controller.saveSettings(changes);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = refusal;
    });
    if (refusal == null) showMessage(context, 'Saved.');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.settings.data;
    final loading = s == null && c.settings.loading;
    final failed = s == null ? c.settings.error : null;
    if (s != null) _fill(s);
    final children = <Widget>[
      if (s != null) ...[
        FieldBlock(
          label: 'Meeting Modes',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final MapEntry(key: key, value: label) in meetingModes.entries)
                FilterChip(
                  key: ValueKey('mode-$key'),
                  label: Text(label),
                  selected: _modes.contains(key),
                  onSelected: (on) => setState(() {
                    on ? _modes.add(key) : _modes.remove(key);
                    _problem = null;
                  }),
                ),
            ],
          ),
        ),
        FieldBlock(
          label: 'Usual Meeting Frequency',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final MapEntry(key: key, value: label) in cadences.entries)
                ChoiceChip(
                  key: ValueKey('cadence-$key'),
                  label: Text(label),
                  selected: _cadence == key,
                  onSelected: (_) => setState(() => _cadence = key),
                ),
            ],
          ),
        ),
        FieldBlock(
          label: 'My Time Zone',
          help: 'Your weekly hours use this time zone.',
          child: TextField(
            key: const ValueKey('timezone'),
            controller: _timezone,
            maxLength: maxTimezone,
            style: MentoringText.formInput,
            decoration: fieldDecoration('Asia/Kolkata'),
          ),
        ),
        FieldBlock(
          label: 'My Standing Meeting Link',
          help: 'Used for sessions that have no link of their own. Leave it empty to clear it.',
          child: TextField(
            key: const ValueKey('standing-link'),
            controller: _link,
            keyboardType: TextInputType.url,
            style: MentoringText.formInput,
            decoration: fieldDecoration('https://meet.google.com/abc-defg-hij'),
          ),
        ),
        FieldBlock(
          label: 'Availability Note',
          child: TextField(
            key: const ValueKey('availability-note'),
            controller: _note,
            minLines: 2,
            maxLines: 3,
            maxLength: maxAvailabilityNote,
            style: MentoringText.formInput,
            decoration: fieldDecoration('Weekday evenings after 7 pm IST'),
          ),
        ),
        FieldBlock(
          label: 'How You Mentor',
          help: 'Shown on your profile. A blank line starts a new paragraph.',
          child: TextField(
            key: const ValueKey('bio'),
            controller: _bio,
            minLines: 5,
            maxLines: 12,
            style: MentoringText.formInput,
            decoration: fieldDecoration('What you help with, and how'),
          ),
        ),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_problem!, style: MentoringText.error),
          ),
        SolidButton(label: 'Save Settings', busy: _busy, onPressed: () => _save(s)),
      ],
    ];
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Settings',
      onRefresh: () async {
        _loadedFor = null;
        await c.refreshTab(DeskTab.settings);
      },
      children: loading || failed != null ? const [] : children,
    );
  }
}
