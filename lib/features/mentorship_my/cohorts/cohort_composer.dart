import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../become_mentor/become_mentor_models.dart' show competencyDomains;
import '../../become_mentor/become_mentor_widgets.dart' show TextChipEditor;
import '../../forum/rich_document.dart';
import '../../forum/rich_text_controller.dart';
import '../../forum/widgets/rich_editor.dart';
import '../../mentor_desk/offerings/composer_kit.dart';
import '../../mentor_desk/offerings/group_schedule_view.dart' show SelectBox;
import '../mentoring_clock.dart';
import '../mentoring_format.dart' show weekdayDay;
import 'cohort_models.dart';
import 'cohort_repository.dart';

/// Opens the form over [context] for a cohort being changed (the manage page's Edit). True once it saved.
Future<bool> editCohort(BuildContext context, CohortDetail existing, {CohortOrganiserRepository? repository}) =>
    pushComposer(context, (_) => CohortComposerScreen(existing: existing, repository: repository));

/// The website's cohort form (`ProgrammeComposer`), full screen: a new cohort is saved as a draft (publishing it is
/// a separate step on its page), and an existing one is saved whole. The fields are the website's, in its order;
/// what the form does not show (the cover, the chapter or council a cohort belongs to) goes back as it came.
class CohortComposerScreen extends StatefulWidget {
  const CohortComposerScreen({super.key, this.existing, this.repository, this.onCreated});

  /// The cohort being edited; null for a new one.
  final CohortDetail? existing;
  final CohortOrganiserRepository? repository;

  /// Where a new cohort goes once saved, by its slug (the opener puts its page in the form's place). Without one,
  /// the form closes with true.
  final void Function(BuildContext context, String slug)? onCreated;

  @override
  State<CohortComposerScreen> createState() => _CohortComposerScreenState();
}

class _CohortComposerScreenState extends State<CohortComposerScreen> {
  late final CohortOrganiserRepository _repo;
  late final TextEditingController _name;
  late final TextEditingController _summary;
  late final TextEditingController _menteePlaces;
  late final TextEditingController _mentorPlaces;
  late final RichTextController _about;

  /// The description as the editor first wrote it: unchanged, the stored HTML goes back as it came.
  late final String _aboutAsOpened;

  DateTime? _opens;
  DateTime? _closes;
  DateTime? _starts;
  DateTime? _ends;
  late List<String> _competencies;
  late List<String> _focusAreas;

  bool _attempted = false;
  bool _busy = false;
  String? _problem;

  CohortDetail? get _existing => widget.existing;

  @override
  void initState() {
    super.initState();
    final e = _existing;
    _repo = widget.repository ?? CohortOrganiserRepository(api: context.read<ApiClient>());
    _name = TextEditingController(text: e?.name ?? '')..addListener(_changed);
    _summary = TextEditingController(text: e?.summary ?? '');
    _menteePlaces = TextEditingController(text: e?.menteeCapacity?.toString() ?? '')..addListener(_changed);
    _mentorPlaces = TextEditingController(text: e?.mentorCapacity?.toString() ?? '')..addListener(_changed);
    final html = e?.detailHtml;
    _about = RichTextController(doc: html == null ? null : RichDoc.fromHtml(html), maxChars: 20000);
    _aboutAsOpened = _about.doc.toHtml();
    _opens = _day(e?.applicationsOpenAt);
    _closes = _day(e?.applicationsCloseAt);
    _starts = _day(e?.startsAt);
    _ends = _day(e?.endsAt);
    _competencies = [...?e?.competencies];
    _focusAreas = [...?e?.focusAreas];
  }

  @override
  void dispose() {
    _name.dispose();
    _summary.dispose();
    _menteePlaces.dispose();
    _mentorPlaces.dispose();
    _about.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// The day a stored moment falls on, on the phone's clock (the website read the UTC day, a day early in India).
  static DateTime? _day(DateTime? at) => at == null ? null : cohortDay(at.toLocal());

  // --- what holds the save -------------------------------------------------------------------------------------

  String? get _nameProblem => _name.text.trim().length < 3 ? 'Enter a name of at least 3 characters.' : null;

  String? get _closeProblem => _opens != null && _closes != null && _closes!.isBefore(_opens!)
      ? 'Applications must close on or after the day they open.'
      : null;

  String? get _endProblem => _starts != null && _ends != null && _ends!.isBefore(_starts!)
      ? 'The cohort must end on or after the day it starts.'
      : null;

  static String? _placesProblem(TextEditingController c) {
    final t = c.text.trim();
    if (t.isEmpty) return null;
    final n = int.tryParse(t);
    return n == null || n < 1 ? 'Enter a whole number of places, 1 or more, or leave it blank.' : null;
  }

  String? get _blocker =>
      _nameProblem ?? _closeProblem ?? _endProblem ?? _placesProblem(_menteePlaces) ?? _placesProblem(_mentorPlaces);

  // --- saving -------------------------------------------------------------------------------------------------

  /// A day sent back: the stored moment while the day is the one it showed, else the day's local midnight.
  static DateTime? _keep(DateTime? day, DateTime? stored) =>
      day != null && stored != null && day == _day(stored) ? stored : day;

  String? get _aboutHtml {
    final now = _about.doc.toHtml();
    final stored = _existing?.detailHtml;
    if (stored != null && now == _aboutAsOpened) return stored;
    return _about.plainLength == 0 ? null : now;
  }

  Map<String, dynamic> get _body {
    final e = _existing;
    return cohortBody(
      name: _name.text,
      summary: _summary.text,
      detailHtml: _aboutHtml,
      coverUrl: e?.coverUrl,
      chapterId: e?.chapterId,
      councilId: e?.councilId,
      applicationsOpenAt: _keep(_opens, e?.applicationsOpenAt),
      applicationsCloseAt: _keep(_closes, e?.applicationsCloseAt),
      startsAt: _keep(_starts, e?.startsAt),
      endsAt: _keep(_ends, e?.endsAt),
      menteeCapacity: int.tryParse(_menteePlaces.text.trim()),
      mentorCapacity: int.tryParse(_mentorPlaces.text.trim()),
      focusAreas: _focusAreas,
      competencies: _competencies,
    );
  }

  Future<void> _save() async {
    if (_blocker != null) {
      setState(() => _attempted = true);
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final existing = _existing;
    try {
      if (existing != null) {
        await _repo.update(existing.id, _body);
        if (mounted) Navigator.of(context).pop(true);
        return;
      }
      final slug = await _repo.create(_body);
      if (!mounted) return;
      final onCreated = widget.onCreated;
      if (onCreated != null) {
        onCreated(context, slug);
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = ApiError.from(e).message;
      });
    }
  }

  // --- the form -------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final editing = _existing != null;
    return ComposerPage(
      title: editing ? 'Edit Cohort' : 'Open a Cohort',
      lead: editing
          ? 'Changes are live the moment you save.'
          : 'A cohort is a structured programme with defined start and end dates. '
                'You can run up to $cohortMaxLive at a time.',
      saveLabel: editing ? 'Save Changes' : 'Create Draft',
      busy: _busy,
      onSave: _save,
      blocker: _blocker,
      problem: _problem,
      footnote: editing
          ? null
          : 'Saved as a draft. It will not be visible to others until you publish it on the next screen.',
      sections: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ComposerField(
                label: 'Name',
                required: true,
                error: _attempted ? _nameProblem : null,
                child: TextField(
                  key: const ValueKey('cohort-name'),
                  controller: _name,
                  maxLength: 160,
                  textCapitalization: TextCapitalization.words,
                  style: ComposerText.body,
                  decoration: composerDecoration(
                    'Bengaluru Graduate Mentoring — 2027 intake',
                    error: _attempted && _nameProblem != null,
                  ),
                ),
              ),
              ComposerField(
                label: 'One-Line Summary',
                help: 'Displayed on the listing card. Briefly describe who the cohort is for.',
                child: TextField(
                  key: const ValueKey('cohort-summary'),
                  controller: _summary,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  style: ComposerText.body,
                  decoration: composerDecoration(''),
                ),
              ),
              ComposerField(
                label: 'About This Cohort',
                child: Semantics(
                  label: 'Cohort description',
                  child: RichEditor(controller: _about, placeholder: '', fieldKey: const ValueKey('cohort-about')),
                ),
              ),
              _dateField('cohort-opens', 'Applications Open', _opens, (d) => _opens = d),
              _dateField(
                'cohort-closes',
                'Applications Close',
                _closes,
                (d) => _closes = d,
                near: _opens,
                error: _closeProblem,
              ),
              _dateField('cohort-starts', 'Cohort Start Date', _starts, (d) => _starts = d, near: _closes ?? _opens),
              _dateField('cohort-ends', 'Cohort End Date', _ends, (d) => _ends = d, near: _starts, error: _endProblem),
              _placesField('cohort-mentee-places', 'Number of Mentee Places', _menteePlaces),
              _placesField('cohort-mentor-places', 'Number of Mentor Places', _mentorPlaces),
              ComposerField(
                label: 'Competencies',
                help: 'Used to match mentors and mentees when you pair the cohort.',
                child: TextChipEditor(
                  fieldKey: const ValueKey('cohort-competencies'),
                  items: _competencies,
                  max: 20,
                  suggestions: competencyDomains,
                  hint: 'Type a competency and select Add',
                  onChanged: (v) => setState(() => _competencies = v),
                ),
              ),
              ComposerField(
                label: 'Focus Areas',
                help: 'Press Enter or select Add after each entry.',
                child: TextChipEditor(
                  fieldKey: const ValueKey('cohort-focus'),
                  items: _focusAreas,
                  max: 20,
                  hint: 'Type a focus area and select Add',
                  onChanged: (v) => setState(() => _focusAreas = v),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// A day, picked on the phone's calendar, with Clear beside the label once one is set (the website's date input
  /// can be emptied too). [near] is where the calendar opens when the field is empty.
  Widget _dateField(
    String key,
    String label,
    DateTime? value,
    void Function(DateTime? day) set, {
    DateTime? near,
    String? error,
  }) {
    return ComposerField(
      label: label,
      error: error,
      trailing: value == null
          ? null
          : InkWell(
              key: ValueKey('$key-clear'),
              borderRadius: BorderRadius.circular(6),
              onTap: _busy ? null : () => setState(() => set(null)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text('Clear', style: ComposerText.link),
              ),
            ),
      child: SelectBox(
        key: ValueKey(key),
        text: value == null ? 'Select a date' : weekdayDay(value),
        icon: LucideIcons.calendarDays,
        muted: value == null,
        enabled: !_busy,
        onTap: () => _pick(value ?? near, set),
      ),
    );
  }

  Future<void> _pick(DateTime? around, void Function(DateTime? day) set) async {
    final today = cohortDay(mentoringNow());
    final first = DateTime(today.year - 5);
    final last = DateTime(today.year + 5, 12, 31);
    var initial = around ?? today;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last);
    if (picked == null || !mounted) return;
    setState(() => set(cohortDay(picked)));
  }

  Widget _placesField(String key, String label, TextEditingController c) {
    final problem = _placesProblem(c);
    return ComposerField(
      label: label,
      help: 'Leave blank for unlimited places.',
      error: problem,
      child: TextField(
        key: ValueKey(key),
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: ComposerText.body,
        decoration: composerDecoration('', error: problem != null),
      ),
    );
  }
}
