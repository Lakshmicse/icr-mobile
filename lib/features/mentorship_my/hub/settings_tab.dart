import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/util/links.dart' show showMessage;
import '../../become_mentor/become_mentor_forms.dart' show ConductSheet;
import '../../catalog/catalog_models.dart' show CatalogCategory, categoryLabelOf, placeInTree;
import '../../mentor_desk/desk_overview_tab.dart' show fixPathFor, mentorProfilePath;
import '../../mentor_desk/desk_setup_tabs.dart';
import '../../mentor_desk/mentor_desk_controller.dart' show MentorDeskController;
import '../../mentor_desk/mentor_desk_models.dart' show WeeklyBlock;
import '../../mentor_desk/offerings/offerings_rules.dart'
    show maxGroupSeats, maxSessionMinutes, minGroupSeats, minSessionMinutes;
import '../mentoring_format.dart' show keyWords, linkProblem, normaliseLink;
import '../mentoring_links.dart';
import '../mentoring_models.dart' show cadences, meetingModes;
import '../widgets/forms.dart' show FieldBlock, fieldDecoration, showFormSheet;
import '../widgets/kit.dart';
import 'settings_cards.dart';
import 'settings_controller.dart';
import 'settings_expertise.dart';
import 'settings_models.dart';
import 'settings_time_zone.dart';

/// My Mentoring's Settings tab: the website's `MentorSettings` (`/mentorship/my?tab=settings&section=`) in one
/// column, in its order. The journey strip; the form (How You Mentor, Scheduling Details, Weekly Availability, Group
/// Session Defaults); then My Listing, Profile Strength, Listing and Conduct and How Mentees Find You; and the form's
/// one Save Settings pinned at the foot of the tab, as the website pins it. Taking New Mentees saves on its own, at
/// once; everything else in the form waits for Save Settings, which sends the profile's changes and then the week, on
/// the calls the Mentor Dashboard made.
class MentorSettingsTab extends StatefulWidget {
  const MentorSettingsTab({
    super.key,
    this.focusSection,
    this.focusRequest = 0,
    required this.onOpenTab,
    this.repository,
    this.links,
    this.onChanged,
    this.desk,
  });

  /// The website's `?section=` (for example 'availability'): the tab opens scrolled to it.
  final String? focusSection;

  /// Bumped by the page each time it asks for [focusSection] again (Manage Availability pressed while the tab is
  /// open): the tab scrolls to the section again, keeping what was typed.
  final int focusRequest;

  /// Opens another tab of the page: the website's tab key ('work', 'purchases', 'services', 'calendar', 'sales', ...),
  /// and optionally a sub-tab, a settings section, or a record to ring.
  final void Function(String tab, {String? sub, String? section, String? focus}) onOpenTab;

  /// The reads and writes; built on the app's API client when not given (tests pass a fake).
  final MentorSettingsRepository? repository;

  /// Where My Mentor Profile, the directory and the fixes open; the provided ones, else the in-app links.
  final MentorshipLinks? links;

  /// Told after anything was saved (the page's header reads the listing and the profile too).
  final VoidCallback? onChanged;

  /// The page's mentor dashboard, shared: not read again when the tab opens, and read once after a save for both the
  /// tab and the page's header. The tab reads its own when not given.
  final MentorDeskController? desk;

  @override
  State<MentorSettingsTab> createState() => _MentorSettingsTabState();
}

/// The sections the tab can open on (the website's `?section=`; "hours" is the app's older word for the week).
const _availabilitySections = {'availability', 'hours'};

/// An expertise area's name: the taxonomy's when the tree holds its key; else an older profile's slug in words
/// ("facility-management" reads "Facility Management", T3-2), and a single word capitalised as before.
String _areaLabel(List<CatalogCategory> tree, String key) {
  if (placeInTree(tree, key) != null) return categoryLabelOf(tree, key);
  final words = keyWords(key);
  return words == key ? categoryLabelOf(tree, key) : words;
}

class _MentorSettingsTabState extends State<MentorSettingsTab> {
  late final MentorSettingsController _c;
  final _availabilityKey = GlobalKey();

  // The form. [_base] is the server's copy it was last filled from; a field equal to it is untouched.
  SettingsProfile? _base;

  /// My Time Zone: picked from [timeZones], never typed.
  String _zone = '';
  final _link = TextEditingController();
  final _note = TextEditingController();
  final _seats = TextEditingController();
  final _minutes = TextEditingController();
  List<String> _modes = [];
  String? _cadence;
  bool _waitlist = true;
  List<String> _expertise = [];

  /// The week as edited; null while it is the server's.
  List<WeeklyBlock>? _hours;

  bool _busy = false;
  bool _switching = false;
  bool _saved = false;
  String? _problem;
  bool _focusDone = false;

  @override
  void initState() {
    super.initState();
    _c = MentorSettingsController(
      widget.repository ?? MentorSettingsRepository(api: context.read<ApiClient>()),
      desk: widget.desk,
    );
    _c.addListener(_onChange);
    _c.start();
  }

  @override
  void didUpdateWidget(MentorSettingsTab old) {
    super.didUpdateWidget(old);
    // A new section, or the same one asked for again (Manage Availability pressed while the tab is open): the tab
    // stays as it is, with what was typed, and only scrolls.
    if (old.focusSection != widget.focusSection || old.focusRequest != widget.focusRequest) {
      _focusDone = false;
      _maybeFocus();
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _c.dispose();
    for (final t in [_link, _note, _seats, _minutes]) {
      t.dispose();
    }
    super.dispose();
  }

  void _onChange() {
    if (!mounted) return;
    setState(() {
      final p = _c.profile.data;
      if (p != null) _adopt(p);
    });
    // The section is in view as soon as the form is drawn, as the website scrolls once the profile has loaded: the
    // dashboard, the readiness, the code of conduct and the expertise names are not waited for.
    if (_c.profile.data != null) _maybeFocus();
  }

  static String _whole(int? n) => n?.toString() ?? '';

  static bool _sameSet(List<String> a, List<String> b) => a.length == b.length && a.toSet().containsAll(b);

  /// Lays a new server copy under the form: an untouched field takes the server's value, an edited one keeps what
  /// the member typed (the website owns its fields once filled; a save or a refresh must not wipe an edit).
  void _adopt(SettingsProfile p) {
    final old = _base;
    if (identical(old, p)) return;
    _base = p;
    if (old == null || _sameSet(_modes, old.modes)) _modes = [...p.modes];
    if (old == null || _cadence == old.cadence) _cadence = p.cadence;
    if (old == null || _zone == old.timezone) _zone = p.timezone;
    if (old == null || normaliseLink(_link.text) == old.meetingLink) _link.text = p.meetingLink;
    if (old == null || _note.text.trim() == old.note.trim()) _note.text = p.note;
    if (old == null || _seats.text.trim() == _whole(old.groupSeats)) _seats.text = _whole(p.groupSeats);
    if (old == null || _minutes.text.trim() == _whole(old.groupMinutes)) _minutes.text = _whole(p.groupMinutes);
    if (old == null || _waitlist == old.groupWaitlist) _waitlist = p.groupWaitlist;
    if (old == null || _sameSet(_expertise, old.expertiseKeys)) _expertise = [...p.expertiseKeys];
  }

  // --- what the form holds --------------------------------------------------------------------------------------

  List<WeeklyBlock> get _working => _hours ?? _base?.blocks ?? const [];

  bool get _hoursDirty => _hours != null && _base != null && !sameWeek(_hours!, _base!.blocks);

  ({int? value, bool ok}) get _seatsValue => wholeIn(_seats.text, minGroupSeats, maxGroupSeats);

  ({int? value, bool ok}) get _minutesValue => wholeIn(_minutes.text, minSessionMinutes, maxSessionMinutes);

  /// What changed against [p], as `PUT /mentorship/mentors/me` takes it: only those fields (the Mentor Dashboard's
  /// call). A cleared link goes as '' and a cleared rhythm or group default as null, which the API reads as "none".
  Map<String, dynamic> _changes(SettingsProfile p) {
    final seats = _seatsValue;
    final minutes = _minutesValue;
    final link = normaliseLink(_link.text);
    return {
      if (!_sameSet(_modes, p.modes)) 'preferredModes': [..._modes],
      if (_cadence != p.cadence) 'cadence': _cadence,
      if (_zone != p.timezone) 'timezone': _zone,
      if (link != p.meetingLink) 'meetingLink': link,
      if (_note.text.trim() != p.note.trim()) 'availabilityNote': _note.text.trim(),
      if (!_sameSet(_expertise, p.expertiseKeys)) 'expertiseKeys': [..._expertise],
      if (!seats.ok || seats.value != p.groupSeats) 'defaultGroupSeats': seats.value,
      if (!minutes.ok || minutes.value != p.groupMinutes) 'defaultGroupDurationMin': minutes.value,
      if (_waitlist != p.groupWaitlist) 'defaultGroupWaitlist': _waitlist,
    };
  }

  String? get _linkError => linkProblem(_link.text);
  String? get _zoneError => timezoneProblem(_zone);
  String? get _noteError => availabilityNoteProblem(_note.text);
  String? get _expertiseError =>
      _expertise.length > maxExpertiseAreas ? 'Choose up to $maxExpertiseAreas areas.' : null;
  String? get _seatsError => _seatsValue.ok ? null : 'Enter $minGroupSeats to $maxGroupSeats seats, or leave it empty.';
  String? get _minutesError =>
      _minutesValue.ok ? null : 'Enter $minSessionMinutes to $maxSessionMinutes minutes, or leave it empty.';
  String? get _hoursError => hoursProblem(_working);

  bool get _valid =>
      _linkError == null &&
      _zoneError == null &&
      _noteError == null &&
      _expertiseError == null &&
      _seatsError == null &&
      _minutesError == null &&
      _hoursError == null;

  bool get _dirty {
    final p = _base;
    return p != null && (_changes(p).isNotEmpty || _hoursDirty);
  }

  /// The words beside Save Settings (the website's footer). A field the API cannot take is named even before an edit:
  /// a time zone stored misspelt is to be chosen again before anything saves.
  String get _footer => !_valid
      ? 'Fix the highlighted fields to save.'
      : !_dirty
      ? (_saved ? 'Saved. Mentees see the change immediately.' : 'Everything here is saved.')
      : 'You have unsaved changes.';

  void _edited([VoidCallback? change]) => setState(() {
    change?.call();
    _problem = null;
  });

  // --- the writes -----------------------------------------------------------------------------------------------

  /// Save Settings: the profile's changes first, then the week if it changed. A refusal stops there and is shown;
  /// what went through stays saved, and the rest of the form keeps what was typed.
  Future<void> _save() async {
    final p = _base;
    if (p == null || !_valid) return;
    final changes = _changes(p);
    final week = _hoursDirty ? [..._hours!] : null;
    if (changes.isEmpty && week == null) return;
    setState(() {
      _busy = true;
      _problem = null;
      _saved = false;
    });
    var anything = false;
    String? refusal;
    if (changes.isNotEmpty) {
      refusal = await _c.save(changes);
      if (refusal == null) anything = true;
    }
    if (refusal == null && week != null) {
      refusal = await _c.saveHours(week);
      if (refusal == null) {
        anything = true;
        // The week is the server's again; an edit made while it was sending stays an edit.
        if (_hours != null && sameWeek(_hours!, week)) _hours = null;
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = refusal;
      _saved = refusal == null;
    });
    if (anything) widget.onChanged?.call();
  }

  /// Taking New Mentees: the directory switch, saved on its own and at once.
  Future<void> _setTaking(bool on) async {
    setState(() => _switching = true);
    final refusal = await _c.setVisibility(on);
    if (!mounted) return;
    setState(() => _switching = false);
    showMessage(context, refusal ?? (on ? 'You are taking new mentees.' : 'Hidden. You are not taking new mentees.'));
    if (refusal == null) widget.onChanged?.call();
  }

  /// Re-Accept: the code of conduct, read in full, then "I Agree" (My Mentor Profile's sheet and call).
  Future<void> _reaccept() async {
    await _c.conduct.ensure();
    if (!mounted) return;
    final conduct = _c.conduct.data;
    if (conduct == null || conduct.version.isEmpty) {
      showMessage(context, _c.conduct.error ?? 'The code of conduct has not loaded yet. Try again in a moment.');
      return;
    }
    final agreed = await showFormSheet(
      context,
      (_) => ConductSheet(conduct: conduct, accepted: false, onAgree: _c.acceptConduct),
    );
    if (agreed && mounted) widget.onChanged?.call();
  }

  Future<void> _addWindows() async {
    final added = await showAddWindowSheet(context, _working);
    if (added == null || added.isEmpty || !mounted) return;
    _edited(() => _hours = [..._working, ...added]..sort(compareBlocks));
  }

  Future<void> _chooseExpertise() async {
    await _c.tree.ensure();
    if (!mounted) return;
    final tree = _c.tree.data;
    if (tree == null) {
      showMessage(context, _c.tree.error ?? 'Unable to load the expertise areas. Try again.');
      return;
    }
    final chosen = await showExpertiseSheet(context, tree: tree, chosen: _expertise);
    if (chosen == null || !mounted) return;
    _edited(() => _expertise = chosen);
  }

  Future<void> _chooseZone() async {
    final zone = await showTimeZoneSheet(context, chosen: _zone);
    if (zone == null || !mounted) return;
    _edited(() => _zone = zone);
  }

  /// A page of the website (the app opens its own screen for most). Back from the profile's editor, the tab reads
  /// everything again and tells the page, whose header shows the profile too (its state and its listing).
  Future<void> _open(String path, MentorshipLinks links) async {
    await links.openSite(context, path);
    if (!mounted) return;
    if (path.startsWith(mentorProfilePath) || path.startsWith('/profile')) {
      await _c.refresh();
      if (mounted) widget.onChanged?.call();
    }
  }

  /// `?section=availability`: the week at the top of the screen, once, when it is drawn.
  void _maybeFocus() {
    if (_focusDone || !mounted) return;
    if (!_availabilitySections.contains(widget.focusSection)) {
      _focusDone = true;
      return;
    }
    if (_c.profile.data == null) return;
    _focusDone = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _availabilityKey.currentContext;
      if (ctx != null && mounted) Scrollable.ensureVisible(ctx, alignment: 0);
    });
  }

  // --- drawing --------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final links = MentorshipLinks.resolve(context, widget.links);
    final p = _c.profile.data;
    final settled = _c.settled;
    final children = <Widget>[];
    if (settled && p == null && _c.profile.loaded) {
      children.add(
        EmptyNote(
          icon: LucideIcons.userRoundPlus,
          title: 'No Mentor Profile Yet',
          body: 'Settings appear once you have a mentor profile. Create one first.',
          action: 'Create My Mentor Profile',
          onAction: () => _open(mentorProfilePath, links),
        ),
      );
    } else if (p != null) {
      children.addAll(_content(p, links));
    }
    final list = LoadedList(
      loading: !settled || (p == null && _c.profile.loading),
      error: p == null ? _c.profile.error : null,
      errorTitle: 'Unable to Load My Settings',
      cacheExtent: 6000,
      onRefresh: _c.refresh,
      children: children,
    );
    if (p == null) return list;
    // Save Settings is pinned at the foot of the tab under a hairline, as the website pins it, so it is in view
    // wherever the member is in the form: a change is never left unsaved without a word.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: list),
        const Divider(key: ValueKey('settings-save-rule'), height: 1, thickness: 1, color: AppColors.cardRule),
        _saveBar(),
      ],
    );
  }

  List<Widget> _content(SettingsProfile p, MentorshipLinks links) {
    final d = _c.dashboard.data;
    final r = _c.readiness.data;
    return [
      JourneyStrip(key: const ValueKey('settings-journey'), current: journeyStage(d, r), done: journeyDone(d, r)),
      const SizedBox(height: 4),
      const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
      _howYouMentor(p),
      _scheduling(),
      KeyedSubtree(key: _availabilityKey, child: _availability()),
      _groupDefaults(),
      const SizedBox(height: 6),
      SettingsListingCard(
        key: const ValueKey('settings-listing'),
        isListed: d?.isListed ?? false,
        discoverable: p.discoverable,
        activeMentees: d?.menteesActive,
        onOpenMentees: () => widget.onOpenTab('work', sub: 'mentees'),
      ),
      // Only while an item is missing: a card with nothing left to do goes (owner, 14 Nov 2026).
      if (d != null && d.hasProfile && d.missing.isNotEmpty)
        SettingsStrengthCard(
          key: const ValueKey('settings-strength'),
          score: d.completenessScore,
          missing: d.missing,
          onFix: (m) => _open(fixPathFor(m), links),
          onEdit: () => _open(mentorProfilePath, links),
        ),
      SettingsConductCard(
        key: const ValueKey('settings-conduct'),
        readiness: r,
        currentVersion: _c.conduct.data?.version,
        onReaccept: _reaccept,
        onOpenProfile: () => _open(mentorProfilePath, links),
      ),
      // The last section: no rule of its own, since the pinned Save Settings bar under it draws one.
      SettingsFindCard(
        key: const ValueKey('settings-find'),
        rule: false,
        onSeeDirectory: () => _open('/mentorship/mentors', links),
      ),
    ];
  }

  Widget _howYouMentor(SettingsProfile p) {
    return SettingsSection(
      key: const ValueKey('settings-how'),
      icon: LucideIcons.slidersHorizontal,
      title: 'How You Mentor',
      subtitle: 'Whether you are taking new mentees, how often you meet, and how.',
      children: [
        if (p.approved)
          SwitchRow(
            key: const ValueKey('taking-switch'),
            title: 'Taking New Mentees',
            sentence: p.discoverable
                ? 'Members can find you and ask. Turn it off to stop new requests. Your current mentees are not '
                      'affected. Saves straight away.'
                : 'You are hidden from the directory and no one can ask. Your current mentees are not affected.',
            value: p.discoverable,
            onChanged: _switching ? null : _setTaking,
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: SettingsLabel(text: 'Taking New Mentees', note: 'You can take mentees once your profile is listed.'),
          ),
        const Divider(height: 20, thickness: 1, color: AppColors.cardRule),
        const SettingsLabel(
          text: 'How Often',
          note: 'What you can realistically sustain. Mentees filter the directory on this.',
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final MapEntry(key: key, value: label) in cadences.entries)
              ChoiceChip(
                key: ValueKey('cadence-$key'),
                label: Text(label),
                selected: _cadence == key,
                // The chosen one tapped again means no set rhythm.
                onSelected: (_) => _edited(() => _cadence = _cadence == key ? null : key),
              ),
          ],
        ),
        const Divider(height: 28, thickness: 1, color: AppColors.cardRule),
        const SettingsLabel(text: 'How You Meet'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final MapEntry(key: key, value: label) in meetingModes.entries)
              FilterChip(
                key: ValueKey('mode-$key'),
                label: Text(label),
                selected: _modes.contains(key),
                onSelected: (on) => _edited(() => _modes = on ? [..._modes, key] : ([..._modes]..remove(key))),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Sessions can only be booked in a mode you offer. Leave all off to accept any.',
          style: MentoringText.meta,
        ),
      ],
    );
  }

  Widget _scheduling() {
    final tree = _c.tree.data ?? const [];
    return SettingsSection(
      key: const ValueKey('settings-scheduling'),
      icon: LucideIcons.calendarCheck,
      title: 'Scheduling Details',
      subtitle: 'Shown to your mentees when they book, and used to default every session.',
      children: [
        FieldBlock(
          label: 'Availability',
          help: 'In your own words. Mentees see this when they book.',
          child: TextField(
            key: const ValueKey('availability-note'),
            controller: _note,
            minLines: 1,
            maxLines: 3,
            maxLength: maxAvailabilityNote,
            style: MentoringText.formInput,
            decoration: fieldDecoration('Tuesday and Thursday evenings, 6 to 8 pm IST').copyWith(errorText: _noteError),
            onChanged: (_) => _edited(),
          ),
        ),
        FieldBlock(
          label: 'My Time Zone',
          help: 'Your weekly hours use this time zone. Also used to match you with nearby mentees.',
          // Picked from the zones the API reads (the website's list), never typed: a misspelt zone stops every
          // mentee from booking.
          child: InkWell(
            key: const ValueKey('timezone'),
            onTap: _chooseZone,
            borderRadius: BorderRadius.circular(8),
            child: InputDecorator(
              isEmpty: _zone.isEmpty,
              decoration: fieldDecoration('Asia/Kolkata').copyWith(
                errorText: _zoneError,
                errorMaxLines: 2,
                suffixIcon: const Icon(LucideIcons.chevronDown, size: 18, color: AppColors.outline),
              ),
              child: Text(timeZoneLabel(_zone), style: MentoringText.formInput),
            ),
          ),
        ),
        FieldBlock(
          label: 'My Standing Meeting Link',
          help:
              'Your usual Meet or Zoom room. New sessions use it unless a one-off link is given. Leave it empty to '
              'clear it.',
          child: TextField(
            key: const ValueKey('standing-link'),
            controller: _link,
            keyboardType: TextInputType.url,
            style: MentoringText.formInput,
            decoration: fieldDecoration('https://meet.google.com/your-room').copyWith(errorText: _linkError),
            onChanged: (_) => _edited(),
          ),
        ),
        FieldBlock(
          label: 'Expertise Areas',
          help: 'The taxonomy behind matching. Mentees searching these areas rank you higher.',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final key in _expertise)
                InputChip(
                  key: ValueKey('expertise-$key'),
                  label: Text(_areaLabel(tree, key)),
                  onDeleted: () => _edited(() => _expertise = [..._expertise]..remove(key)),
                  deleteButtonTooltipMessage: 'Remove ${_areaLabel(tree, key)}',
                ),
              QuietButton(
                key: const ValueKey('expertise-choose'),
                label: _expertise.isEmpty ? 'Choose Areas' : 'Change Areas',
                icon: LucideIcons.listChecks,
                onPressed: _chooseExpertise,
              ),
              if (_expertiseError != null) Text(_expertiseError!, style: MentoringText.error),
            ],
          ),
        ),
      ],
    );
  }

  Widget _availability() {
    final blocks = _working;
    final zone = timeZoneLabel(_zone.trim().isEmpty ? 'Asia/Kolkata' : _zone.trim());
    final hoursError = _hoursError;
    return SettingsSection(
      key: const ValueKey('settings-availability'),
      icon: LucideIcons.calendarDays,
      title: 'Weekly Availability',
      subtitle: 'The hours mentees can pick a session from. Leave empty and any time can be requested.',
      children: [
        // An empty week means any time can be asked for, so no day reads "Not available" then (the website draws a
        // row per window, and none for an empty week).
        if (blocks.isNotEmpty)
          for (final day in weekOrder)
            HoursDayRow(
              day: day,
              blocks: [
                for (final b in blocks)
                  if (b.weekday == day) b,
              ]..sort(compareBlocks),
              onRemove: (b) => _edited(
                () => _hours = [
                  for (final x in blocks)
                    if (x != b) x,
                ],
              ),
            ),
        if (blocks.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'No hours set. Members can still ask you for a time, and you select it.',
              style: MentoringText.body,
            ),
          ),
        if (hoursError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(hoursError, style: MentoringText.error),
          ),
        ActionWrap(
          top: 12,
          children: [
            QuietButton(
              key: const ValueKey('add-window'),
              label: 'Add Hours',
              icon: LucideIcons.plus,
              onPressed: blocks.length >= maxAvailabilityBlocks ? null : _addWindows,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Times are in your time zone ($zone). Mentees book from these windows; times already taken are hidden '
          'automatically.',
          style: MentoringText.meta,
        ),
      ],
    );
  }

  Widget _groupDefaults() {
    return SettingsSection(
      key: const ValueKey('settings-group'),
      icon: LucideIcons.usersRound,
      title: 'Group Session Defaults',
      subtitle:
          'Used as the starting point for every new group session you host. Any of it can be changed per session.',
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: FieldBlock(
                label: 'Usual Seats',
                child: TextField(
                  key: const ValueKey('group-seats'),
                  controller: _seats,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: MentoringText.formInput,
                  decoration: fieldDecoration('No preference').copyWith(
                    errorText: _seatsError,
                    errorMaxLines: 3,
                    helperText: 'Blank means no preference.',
                    helperMaxLines: 2,
                  ),
                  onChanged: (_) => _edited(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FieldBlock(
                label: 'Usual Minutes',
                child: TextField(
                  key: const ValueKey('group-minutes'),
                  controller: _minutes,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: MentoringText.formInput,
                  decoration: fieldDecoration('No preference').copyWith(
                    errorText: _minutesError,
                    errorMaxLines: 3,
                    helperText: 'Blank means no preference.',
                    helperMaxLines: 2,
                  ),
                  onChanged: (_) => _edited(),
                ),
              ),
            ),
          ],
        ),
        SwitchRow(
          key: const ValueKey('group-waitlist'),
          title: 'Waitlist',
          sentence: 'Open a waitlist when a group session fills.',
          value: _waitlist,
          onChanged: (v) => _edited(() => _waitlist = v),
        ),
      ],
    );
  }

  /// The website's footer card, pinned at the foot of the tab: what state the form is in, and Save Settings. It saves
  /// the four sections of the form, never the switch, which saved itself.
  Widget _saveBar() {
    return ColoredBox(
      key: const ValueKey('settings-save-bar'),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_problem != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_problem!, style: MentoringText.error),
              ),
            Row(
              children: [
                Expanded(
                  child: Text(_footer, key: const ValueKey('settings-footer'), style: MentoringText.meta),
                ),
                const SizedBox(width: 12),
                SolidButton(
                  key: const ValueKey('settings-save-button'),
                  label: 'Save Settings',
                  busy: _busy,
                  onPressed: _dirty && _valid && !_busy ? _save : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
