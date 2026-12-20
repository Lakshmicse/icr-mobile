import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../account/account_labels.dart' show industries, industryLabel;
import '../../account/account_models.dart' show CityOption;
import '../../feed/feed_models.dart';
import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_nav.dart';
import '../groups_scope.dart';
import '../manage/manage_kit.dart' show ClosesWhenGroupDeleted, deleteGroupFlow;
import 'group_form_environment.dart';
import 'image_editor_screen.dart';

export 'group_form_environment.dart' show GroupFormEnvironment, GroupPictureFile;

/// Create a new group, or Edit group ([editing]) (GROUPS.md §2.18; LI-OUT §12; WEB §11): LinkedIn's "Create a new
/// group" form with the website's fields, limits and words.
///
/// Creating sends `POST /groups` and the form gives way to the new group's page (`GroupsNav.openGroup(…, replace:
/// true)`), so this answers null; an edit sends `PATCH /groups/:slug` with only what changed (never `visibility`, never
/// null), says "Group saved." and answers the group as saved. Closing never asks and answers null. An edit by an
/// owner or ICR staff ends with "Delete this group" (the website's), which runs Manage's dialog and delete; the form
/// then closes, answering null, as every other page of the group does.
///
/// A cover or a logo goes through the picture editor and is uploaded as it is chosen. The phone's picture chooser comes
/// from a [GroupFormEnvironment] above [context] when a test gives one, else the phone's own.
Future<GroupDetail?> openGroupForm(BuildContext context, {GroupDetail? editing}) {
  final environment = context.read<GroupFormEnvironment?>() ?? const GroupFormEnvironment();
  return GroupsScope.push<GroupDetail>(
    context,
    (_) => GroupFormScreen(editing: editing, environment: environment),
    fullscreenDialog: true,
  );
}

/// The words of the form (LinkedIn's where they are true for ICR, the website's otherwise: decision 52).
abstract final class _Words {
  static const createTitle = 'Create a new group';
  static const editTitle = 'Edit group';
  static const create = 'Create';
  static const createSemantics = 'Create group';
  static const save = 'Save';
  static const background = 'Group background';
  static const uploadBackground = 'Upload a background image';
  static const logoNotSet = 'Group logo image is not set';
  static const logoSet = 'Group logo image';
  static const uploadLogo = 'Upload a group logo';
  static const indicatesRequired = '* Indicates required';
  static const editPicture = 'Edit picture';
  static const changePicture = 'Change picture';
  static const removePicture = 'Remove picture';
  static const pictureFailed = 'The picture could not be uploaded. Try again.';
  static const nameLabel = 'Group name *';
  static const nameHelper = 'Name your group';
  static const nameShort = 'Use at least 3 characters.';
  static const descriptionLabel = 'About this group *';
  static const descriptionHelper = 'What is the purpose of your group?';
  static const descriptionRequired = 'Say what the group is for.';
  static const industryUpTo = 'Industry (up to 3)';
  static const addIndustry = 'Add Industry';
  static String removeIndustry(String name) => 'Remove $name';
  static const location = 'Location';
  static const locationHelper = 'Add a location to your group';
  static const rules = 'Rules';
  static const rulesHelper = 'Set the tone and expectations of your group';
  static const groupType = 'Group type *';
  static const groupTypeSemantics = 'Group type required';
  static const public = 'Public';
  static const publicHint =
      'Anyone, on or off ICR, can see posts in the group. The group appears in search results and suggestions, and '
      'anyone can join at once.';
  static const private = 'Private';
  static const privateHint = 'Only group members can see posts in the group. People ask to join, or are invited.';
  static const typeFixed = 'Group type can’t be changed once it’s created.';
  static const discoverability = 'Discoverability';
  static const discoverabilityRequired = 'Discoverability *';
  static const discoverabilitySemantics = 'Group discoverability required';
  static const publicListed = 'Public groups always appear in search results and suggestions.';
  static const listed = 'Listed';
  static const listedHint = 'The group appears in search results and suggestions, for members and non-members alike.';
  static const unlisted = 'Unlisted';
  static const unlistedHint =
      'The group does not appear in search results or suggestions for people who are not members. Only people with '
      'the link or an invitation can find it.';
  static const permissions = 'Permissions';
  static const memberInvites = 'Allow members to invite people';
  static const memberInvitesHint =
      'Group members can invite anyone on ICR to the group. When off, only owners and managers can invite.';
  static const memberInvitesPrivateHint =
      "Group members can invite anyone on ICR to the group. All requests to join will still require a manager's "
      'approval.';
  static const postApproval = 'Require new posts to be reviewed by admins';
  static const postApprovalHint =
      'Members’ posts will require admin approval within 14 days before they become visible to others.';
  static const topics = 'Topics (up to 5)';
  static const topicsHint = 'Up to 5, separated by commas. For example: hvac, esg, workplace.';
  static const topicsTooMany = 'Choose up to 5 topics.';
  static const deleteGroup = 'Delete this group';
  static const saved = 'Group saved.';
  static const failed = 'The group could not be saved. Try again.';
}

/// The website's limits (`GROUP_LIMITS`, API §9.1).
abstract final class _Limits {
  static const nameMin = 3;
  static const nameMax = 100;
  static const descriptionMax = 2000;
  static const locationMax = 120;
  static const rulesMax = 4000;
  static const industries = 3;
  static const topics = 5;

  /// City suggestions under the location while typing (decision 70).
  static const cities = 5;
}

/// The form's vertical rhythm, as LinkedIn's form measures it (LI-OUT §12, its dumps): 20.2 dp between field blocks
/// (one every 97.9), 24 dp before a section and between options, 16 dp from a section's label to its first option, a
/// 14 sp label in a 19.4 dp box with its baseline 15.2 dp down, 12.2 dp from the Private option to the callout, 8 dp
/// from "Industry (up to 3)" to its chips.
abstract final class _Rhythm {
  static const fieldGap = 53 * LiLook.refPx;
  static const sectionGap = 24.0;
  static const labelGap = 16.0;
  static const optionGap = 24.0;
  static const calloutGap = 32 * LiLook.refPx;
  static const chipsGap = 21 * LiLook.refPx;
  static const labelBox = 51 * LiLook.refPx;
  static const labelBaseline = 40 * LiLook.refPx;

  /// The pictures (80-240 on the phone): the logo stands 41.2 dp over the cover's foot, its pencil 66.3 dp under the
  /// logo's top, "* Indicates required" on a baseline 23.2 dp under the cover, 24.7 dp from the right edge; the fields
  /// start 57.1 dp under the cover.
  static const logoOverCover = 108 * LiLook.refPx;
  static const logoPencilTop = 174 * LiLook.refPx;
  static const requiredBaseline = 61 * LiLook.refPx;
  static const requiredRight = 65 * LiLook.refPx;
  static const picturesFoot = 150 * LiLook.refPx;
  static const logoFrame = 5 * LiLook.refPx;

  /// The cover's pencil circle: 24 dp in from the right, 24 dp down the cover; the logo's: on the logo's lower right
  /// corner. Each is a 32 dp circle in a 48 dp touch box.
  static const pencilInset = 24.0;

  /// Edit group's "Delete this group" (the website's; LinkedIn's form has none): its 48 dp touch box this far under
  /// the topics' block.
  static const deleteGap = 24.0;
}

/// One of the form's two pictures: the stored path that is sent, and what draws it (its bytes once edited here, else
/// the group's own picture).
@immutable
class _Picture {
  const _Picture({this.path, this.picture, this.bytes, this.name, this.busy = false});

  /// As stored (`/uploads/x.png`); null or empty for none.
  final String? path;

  /// The group's own picture (an edit's start).
  final FeedPicture? picture;

  /// The PNG edited and uploaded in this form, drawn from memory.
  final Uint8List? bytes;

  /// Its file's name (what "Edit picture" hands the editor).
  final String? name;

  /// Being read back or uploaded: its pencil spins.
  final bool busy;

  bool get isSet => (path ?? '').trim().isNotEmpty;

  _Picture busyAs(bool busy) => _Picture(path: path, picture: picture, bytes: bytes, name: name, busy: busy);
}

enum _PictureAction { edit, change, remove }

/// The form's page. Open it with [openGroupForm]; [environment] is provided under it, so the picture editor it opens
/// finds the same chooser.
class GroupFormScreen extends StatelessWidget {
  const GroupFormScreen({super.key, this.editing, this.environment = const GroupFormEnvironment()});

  final GroupDetail? editing;
  final GroupFormEnvironment environment;

  @override
  Widget build(BuildContext context) => Provider<GroupFormEnvironment>.value(
    value: environment,
    child: _GroupForm(editing: editing, environment: environment),
  );
}

class _GroupForm extends StatefulWidget {
  const _GroupForm({required this.editing, required this.environment});

  final GroupDetail? editing;
  final GroupFormEnvironment environment;

  @override
  State<_GroupForm> createState() => _GroupFormState();
}

class _GroupFormState extends State<_GroupForm> with ClosesWhenGroupDeleted {
  late final GroupDraft _start = widget.editing == null ? const GroupDraft() : GroupDraft.of(widget.editing!);
  late final _name = TextEditingController(text: _start.name);
  late final _description = TextEditingController(text: _start.description);
  late final _location = TextEditingController(text: _start.location ?? '');
  late final _rules = TextEditingController(text: _start.rules ?? '');
  late final _topics = TextEditingController(text: _start.topics.join(', '));
  final _nameFocus = FocusNode();
  final _descriptionFocus = FocusNode();
  final _locationFocus = FocusNode();
  late GroupVisibility _visibility = _start.visibility;
  late bool _listed = _start.listed;
  late bool _postApproval = _start.postApproval;
  late bool _memberInvites = _start.memberInvites;
  late List<String> _industries = [..._start.industries];
  late final Map<GroupPicturePurpose, _Picture> _pictures = {
    GroupPicturePurpose.cover: _Picture(path: _start.coverPath, picture: widget.editing?.cover),
    GroupPicturePurpose.logo: _Picture(path: _start.logoPath, picture: widget.editing?.logo),
  };
  List<CityOption> _cities = const [];

  /// The name or the description lost the focus once: their problems show from then on.
  bool _nameLeft = false;
  bool _descriptionLeft = false;
  bool _saving = false;

  /// "Delete this group" was confirmed and its call is on its way (or done: the form is closing).
  bool _deleting = false;

  /// The notice at the top: the API's refusal or a picture that could not be uploaded.
  String? _problem;

  bool get _editing => widget.editing != null;

  /// The group edited (none on Create): once the reader deletes it, the form closes like every page of it.
  @override
  String get groupSlug => widget.editing?.slug ?? '';

  /// The edit offers "Delete this group": the reader is an owner or ICR staff (`viewer.canAdminister`, as Manage's
  /// row and the website's form).
  bool get _canDelete => widget.editing?.viewer.canAdminister ?? false;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus && !_nameLeft) setState(() => _nameLeft = true);
    });
    _descriptionFocus.addListener(() {
      if (!_descriptionFocus.hasFocus && !_descriptionLeft) setState(() => _descriptionLeft = true);
    });
    _locationFocus.addListener(() => setState(() {}));
    unawaited(_readCities());
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _location, _rules, _topics]) {
      c.dispose();
    }
    for (final f in [_nameFocus, _descriptionFocus, _locationFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  /// ICR's cities, read once for the form (`GET /locations/cities`, kept by the controller for the session).
  Future<void> _readCities() async {
    final cities = await context.read<GroupsController>().cities();
    if (mounted) setState(() => _cities = cities);
  }

  // --- the draft and the rules -----------------------------------------------------------------------------------

  GroupDraft get _draft => GroupDraft(
    name: _name.text,
    description: _description.text,
    rules: _rules.text,
    location: _location.text,
    logoPath: _pictures[GroupPicturePurpose.logo]!.path,
    coverPath: _pictures[GroupPicturePurpose.cover]!.path,
    visibility: _visibility,
    listed: _listed,
    postApproval: _postApproval,
    memberInvites: _memberInvites,
    industries: _industries,
    topics: _topics.text.split(','),
  );

  int get _typedTopics => _topics.text.split(',').where((t) => t.trim().isNotEmpty).length;
  bool get _tooManyTopics => _typedTopics > _Limits.topics;

  String? get _nameProblem {
    final length = _name.text.trim().length;
    return _nameLeft && length > 0 && length < _Limits.nameMin ? _Words.nameShort : null;
  }

  String? get _descriptionProblem =>
      _descriptionLeft && _description.text.trim().isEmpty ? _Words.descriptionRequired : null;

  bool get _uploading => _pictures.values.any((p) => p.busy);

  /// Create: a name of 3 or more, a description, five topics at most, nothing on its way; Save: and something changed.
  bool get _canSubmit {
    if (_saving || _deleting || _uploading || _tooManyTopics) return false;
    if (_name.text.trim().length < _Limits.nameMin || _description.text.trim().isEmpty) return false;
    final editing = widget.editing;
    return editing == null || _draft.changesFrom(editing).isNotEmpty;
  }

  /// The cities holding the typed words, those that start with them first, while the location is being typed.
  List<CityOption> get _citySuggestions {
    final typed = _location.text.trim().toLowerCase();
    if (typed.isEmpty || !_locationFocus.hasFocus) return const [];
    final first = <CityOption>[];
    final then = <CityOption>[];
    for (final city in _cities) {
      final label = city.label.toLowerCase();
      if (label == typed) return const [];
      if (city.name.toLowerCase().startsWith(typed) || label.startsWith(typed)) {
        first.add(city);
      } else if (label.contains(typed)) {
        then.add(city);
      }
    }
    return [...first, ...then].take(_Limits.cities).toList();
  }

  // --- actions ---------------------------------------------------------------------------------------------------

  void _changed([Object? _]) => setState(() {});

  void _pickCity(CityOption city) {
    final label = city.label.length > _Limits.locationMax ? city.label.substring(0, _Limits.locationMax) : city.label;
    _location.value = TextEditingValue(
      text: label,
      selection: TextSelection.collapsed(offset: label.length),
    );
    _locationFocus.unfocus();
    setState(() {});
  }

  Future<void> _addIndustry() async {
    final options = [
      for (final (key, label) in industries)
        if (!_industries.contains(key)) (key, label),
    ];
    final picked = await showGroupSheet<String>(
      context,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        children: [
          for (final (key, label) in options)
            GroupSheetRow(
              key: ValueKey('form-industry-option:$key'),
              label: label,
              onTap: () => Navigator.of(sheet).pop(key),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (_industries.length < _Limits.industries && !_industries.contains(picked)) {
        _industries = [..._industries, picked];
      }
    });
  }

  void _removeIndustry(String key) => setState(() => _industries = [..._industries]..remove(key));

  void _setVisibility(GroupVisibility visibility) => setState(() => _visibility = visibility);

  /// A pencil: with no picture the phone's chooser, then the editor; with one, the sheet of what to do with it.
  Future<void> _picturePressed(GroupPicturePurpose purpose) async {
    final current = _pictures[purpose]!;
    if (current.busy || _saving || _deleting) return;
    if (!current.isSet) return _pickAndEdit(purpose);
    final action = await showGroupSheet<_PictureAction>(
      context,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GroupSheetRow(
            key: const ValueKey('picture-sheet:edit'),
            glyph: LiGlyph.edit,
            label: _Words.editPicture,
            onTap: () => Navigator.of(sheet).pop(_PictureAction.edit),
          ),
          GroupSheetRow(
            key: const ValueKey('picture-sheet:change'),
            glyph: LiGlyph.image,
            label: _Words.changePicture,
            onTap: () => Navigator.of(sheet).pop(_PictureAction.change),
          ),
          GroupSheetRow(
            key: const ValueKey('picture-sheet:remove'),
            glyph: LiGlyph.trash,
            label: _Words.removePicture,
            onTap: () => Navigator.of(sheet).pop(_PictureAction.remove),
          ),
        ],
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _PictureAction.edit:
        await _editCurrent(purpose);
      case _PictureAction.change:
        await _pickAndEdit(purpose);
      case _PictureAction.remove:
        setState(() => _pictures[purpose] = const _Picture());
    }
  }

  Future<void> _pickAndEdit(GroupPicturePurpose purpose) async {
    final file = await widget.environment.pickPicture();
    if (file == null || !mounted) return;
    await _edit(purpose, file.bytes, file.name);
  }

  /// "Edit picture": the editor on the picture there now (read back when it came with the group).
  Future<void> _editCurrent(GroupPicturePurpose purpose) async {
    final current = _pictures[purpose]!;
    final name = current.name ?? _storedName(current.path) ?? '${purpose.purpose}.png';
    var bytes = current.bytes;
    final picture = current.picture;
    if (bytes == null && picture != null) {
      setState(() => _pictures[purpose] = current.busyAs(true));
      bytes = await widget.environment.loadPicture(context, picture);
      if (!mounted) return;
      setState(() => _pictures[purpose] = _pictures[purpose]!.busyAs(false));
    }
    // A picture that cannot be read opens the editor on nothing, which says so and offers Change photo.
    await _edit(purpose, bytes ?? Uint8List(0), name);
  }

  /// The editor on [bytes]; Apply's PNG is uploaded at once and shown.
  Future<void> _edit(GroupPicturePurpose purpose, Uint8List bytes, String name) async {
    final png = await openGroupPictureEditor(context, source: bytes, fileName: name, purpose: purpose);
    if (png == null || !mounted) return;
    final groups = context.read<GroupsController>();
    final fileName = _pngName(name, purpose);
    setState(() {
      _pictures[purpose] = _pictures[purpose]!.busyAs(true);
      _problem = null;
    });
    final uploaded = await groups.uploadPicture(png, fileName, purpose);
    if (!mounted) return;
    setState(() {
      final path = uploaded.path;
      if (path == null) {
        _pictures[purpose] = _pictures[purpose]!.busyAs(false);
        final error = uploaded.error?.trim() ?? '';
        _problem = error.isEmpty ? _Words.pictureFailed : error;
      } else {
        _pictures[purpose] = _Picture(path: path, bytes: png, name: fileName);
      }
    });
  }

  /// The name an edited picture is uploaded under: its own, as a PNG.
  static String _pngName(String name, GroupPicturePurpose purpose) {
    final slash = name.lastIndexOf('/');
    final base = slash < 0 ? name : name.substring(slash + 1);
    final dot = base.lastIndexOf('.');
    final stem = (dot < 0 ? base : base.substring(0, dot)).trim();
    return '${stem.isEmpty ? purpose.purpose : stem}.png';
  }

  /// The file name of a stored picture (`/uploads/x.png` → `x.png`).
  static String? _storedName(String? path) {
    final p = path?.trim() ?? '';
    if (p.isEmpty) return null;
    final name = p.split('?').first.split('/').last;
    return name.isEmpty ? null : name;
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final groups = context.read<GroupsController>();
    final nav = context.read<GroupsNav>();
    final draft = _draft;
    setState(() {
      _saving = true;
      _problem = null;
    });
    final editing = widget.editing;
    if (editing == null) {
      final made = await groups.create(draft);
      if (!mounted) return;
      final group = made.group;
      if (group == null) {
        setState(() {
          _saving = false;
          _problem = _sentence(made.error);
        });
        return;
      }
      // The new group's page takes the form's place; the form's own future completes with null.
      unawaited(nav.openGroup(context, group.slug, seed: group.summary, replace: true));
      return;
    }
    final saved = await groups.update(editing, draft.changesFrom(editing));
    if (!mounted) return;
    final group = saved.group;
    if (group == null) {
      setState(() {
        _saving = false;
        _problem = _sentence(saved.error);
      });
      return;
    }
    showGroupToast(context, _Words.saved);
    Navigator.of(context).pop(group);
  }

  static String _sentence(String? error) {
    final words = error?.trim() ?? '';
    return words.isEmpty ? _Words.failed : words;
  }

  /// "Delete this group": Manage's dialog and delete ([deleteGroupFlow]). Deleted, the group's view is marked so and
  /// this form closes ([closeIfDeleted]), then each page of the group under it; refused, the API's sentence is toasted
  /// and the form stays.
  Future<void> _delete() async {
    final group = widget.editing;
    if (group == null || _deleting || _saving) return;
    await deleteGroupFlow(
      context,
      group,
      busy: (on) {
        if (mounted) setState(() => _deleting = on);
      },
    );
  }

  // --- the page --------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // The group edited was deleted (from this form's foot): the form closes, then each page of the group under it.
    if (_editing) closeIfDeleted(context);
    final problem = _problem;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      key: const ValueKey('group-form'),
      backgroundColor: LiLook.white,
      appBar: LiToolbar(
        leading: LiToolbarLeading.formClose,
        leadingKey: const ValueKey('form-close'),
        title: _editing ? _Words.editTitle : _Words.createTitle,
        onLeading: () => Navigator.of(context).maybePop(),
        actions: [
          KeyedSubtree(
            key: const ValueKey('form-submit'),
            child: LiToolbarAction(
              label: _editing ? _Words.save : _Words.create,
              form: true,
              semanticLabel: _editing ? _Words.save : _Words.createSemantics,
              onTap: _canSubmit ? _submit : null,
            ),
          ),
        ],
      ),
      body: LiToolbarShadow.over(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (problem != null) KeyedSubtree(key: const ValueKey('form-error'), child: LiNoticeBlock(problem)),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: _Rhythm.sectionGap + bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LayoutBuilder(builder: (context, box) => _picturesBlock(box.maxWidth)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: LiLook.groupFormSide),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [..._mainFields(), ..._settings()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- the pictures (LI-OUT §12.2) -------------------------------------------------------------------------------

  Widget _picturesBlock(double width) {
    final coverHeight = width / LiLook.groupCoverAspect;
    final logoTop = coverHeight - _Rhythm.logoOverCover;
    final cover = _pictures[GroupPicturePurpose.cover]!;
    final logo = _pictures[GroupPicturePurpose.logo]!;
    const touch = (48 - LiLook.groupPencilCircle) / 2;
    return SizedBox(
      height: coverHeight + _Rhythm.picturesFoot,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(left: 0, right: 0, top: 0, height: coverHeight, child: _coverView(cover, coverHeight)),
          Positioned(
            right: _Rhythm.pencilInset - touch,
            top: _Rhythm.pencilInset - touch,
            child: _PencilButton(
              key: const ValueKey('form-cover-edit'),
              label: _Words.uploadBackground,
              busy: cover.busy,
              onTap: () => _picturePressed(GroupPicturePurpose.cover),
            ),
          ),
          Positioned(left: LiLook.groupFormSide, top: logoTop, child: _logoView(logo)),
          Positioned(
            left: LiLook.groupFormSide + LiLook.groupLogo - LiLook.groupPencilCircle / 2 - touch,
            top: logoTop + _Rhythm.logoPencilTop - touch,
            child: _PencilButton(
              key: const ValueKey('form-logo-edit'),
              label: _Words.uploadLogo,
              busy: logo.busy,
              onTap: () => _picturePressed(GroupPicturePurpose.logo),
            ),
          ),
          Positioned(
            right: _Rhythm.requiredRight,
            top: coverHeight,
            child: Baseline(
              baseline: _Rhythm.requiredBaseline,
              baselineType: TextBaseline.alphabetic,
              child: Text(_Words.indicatesRequired, style: LiType.formStrong),
            ),
          ),
        ],
      ),
    );
  }

  Widget _coverView(_Picture cover, double height) {
    final bytes = cover.bytes;
    final Widget art = bytes != null
        ? Image.memory(bytes, fit: BoxFit.cover, width: double.infinity, height: height, gaplessPlayback: true)
        : GroupCoverArt(cover: cover.isSet ? cover.picture : null, height: height);
    return Semantics(
      key: const ValueKey('form-cover'),
      container: true,
      image: true,
      label: _Words.background,
      excludeSemantics: true,
      child: art,
    );
  }

  Widget _logoView(_Picture logo) {
    final bytes = logo.bytes;
    final Widget art = bytes != null
        ? SizedBox.square(
            dimension: LiLook.groupLogo,
            child: ColoredBox(
              color: LiLook.white,
              child: Padding(
                padding: const EdgeInsets.all(_Rhythm.logoFrame),
                child: Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true),
              ),
            ),
          )
        : GroupLogoArt(logo: logo.isSet ? logo.picture : null, size: LiLook.groupLogo, frame: _Rhythm.logoFrame);
    final VoidCallback? press = logo.busy ? null : () => _picturePressed(GroupPicturePurpose.logo);
    return Semantics(
      key: const ValueKey('form-logo'),
      container: true,
      button: true,
      label: logo.isSet ? _Words.logoSet : _Words.logoNotSet,
      onTap: press,
      excludeSemantics: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: press, child: art),
    );
  }

  // --- the fields (LI-OUT §12.3-12.4) ----------------------------------------------------------------------------

  List<Widget> _mainFields() {
    final cities = _citySuggestions;
    return [
      const SizedBox(height: _Rhythm.fieldGap),
      _block(
        LiUnderlineField(
          key: const ValueKey('form-name'),
          label: _Words.nameLabel,
          helper: _Words.nameHelper,
          error: _nameProblem,
          controller: _name,
          focusNode: _nameFocus,
          maxLength: _Limits.nameMax,
          textCapitalization: TextCapitalization.sentences,
          onChanged: _changed,
        ),
      ),
      const SizedBox(height: _Rhythm.fieldGap),
      _block(
        LiUnderlineField(
          key: const ValueKey('form-description'),
          label: _Words.descriptionLabel,
          helper: _Words.descriptionHelper,
          error: _descriptionProblem,
          controller: _description,
          focusNode: _descriptionFocus,
          maxLength: _Limits.descriptionMax,
          maxLines: null,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          onChanged: _changed,
        ),
      ),
      const SizedBox(height: _Rhythm.fieldGap),
      _label(_Words.industryUpTo, style: LiType.formStrong),
      const SizedBox(height: _Rhythm.chipsGap),
      Wrap(
        spacing: 8,
        children: [
          for (final key in _industries)
            LiGroupPill(
              key: ValueKey('form-industry:$key'),
              label: industryLabel(key) ?? key,
              look: LiPillLook.choiceOn,
              trailing: LiGlyph.close,
              semanticLabel: _Words.removeIndustry(industryLabel(key) ?? key),
              onTap: () => _removeIndustry(key),
            ),
          if (_industries.length < _Limits.industries)
            LiGroupPill(
              key: const ValueKey('form-industry-add'),
              label: _Words.addIndustry,
              look: LiPillLook.choice,
              trailing: LiGlyph.plus,
              onTap: _addIndustry,
            ),
        ],
      ),
      const SizedBox(height: _Rhythm.fieldGap),
      _block(
        LiUnderlineField(
          key: const ValueKey('form-location'),
          label: _Words.location,
          helper: _Words.locationHelper,
          controller: _location,
          focusNode: _locationFocus,
          maxLength: _Limits.locationMax,
          textCapitalization: TextCapitalization.words,
          onChanged: _changed,
        ),
      ),
      for (var i = 0; i < cities.length; i++)
        _CityRow(key: ValueKey('form-location-option:$i'), label: cities[i].label, onTap: () => _pickCity(cities[i])),
      const SizedBox(height: _Rhythm.fieldGap),
      _block(
        LiUnderlineField(
          key: const ValueKey('form-rules'),
          label: _Words.rules,
          helper: _Words.rulesHelper,
          controller: _rules,
          maxLength: _Limits.rulesMax,
          maxLines: null,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          onChanged: _changed,
        ),
      ),
    ];
  }

  // --- type, discoverability, permissions, topics (LI-OUT §12.5-12.7) ---------------------------------------------

  List<Widget> _settings() {
    final fixed = _editing;
    final public = _visibility == GroupVisibility.public;
    return [
      const SizedBox(height: _Rhythm.sectionGap),
      _label(_Words.groupType, semantics: _Words.groupTypeSemantics),
      const SizedBox(height: _Rhythm.labelGap),
      LiRadioOption(
        key: const ValueKey('form-type:public'),
        label: _Words.public,
        hint: _Words.publicHint,
        selected: public,
        enabled: !fixed,
        onTap: () => _setVisibility(GroupVisibility.public),
      ),
      const SizedBox(height: _Rhythm.optionGap),
      LiRadioOption(
        key: const ValueKey('form-type:private'),
        label: _Words.private,
        hint: _Words.privateHint,
        selected: !public,
        enabled: !fixed,
        onTap: () => _setVisibility(GroupVisibility.private),
      ),
      const SizedBox(height: _Rhythm.calloutGap),
      const _TypeCallout(key: ValueKey('form-type-fixed')),
      const SizedBox(height: _Rhythm.sectionGap),
      if (public) ...[
        _label(_Words.discoverability),
        const SizedBox(height: _Rhythm.labelGap),
        Baseline(
          baseline: _Rhythm.labelBaseline,
          baselineType: TextBaseline.alphabetic,
          child: Text(_Words.publicListed, style: LiType.formSentence, textHeightBehavior: liParagraph),
        ),
      ] else ...[
        _label(_Words.discoverabilityRequired, semantics: _Words.discoverabilitySemantics),
        const SizedBox(height: _Rhythm.labelGap),
        LiRadioOption(
          key: const ValueKey('form-listed:listed'),
          label: _Words.listed,
          hint: _Words.listedHint,
          selected: _listed,
          onTap: () => setState(() => _listed = true),
        ),
        const SizedBox(height: _Rhythm.optionGap),
        LiRadioOption(
          key: const ValueKey('form-listed:unlisted'),
          label: _Words.unlisted,
          hint: _Words.unlistedHint,
          selected: !_listed,
          onTap: () => setState(() => _listed = false),
        ),
      ],
      const SizedBox(height: _Rhythm.sectionGap),
      _label(_Words.permissions),
      const SizedBox(height: _Rhythm.labelGap),
      LiCheckOption(
        key: const ValueKey('form-member-invites'),
        label: _Words.memberInvites,
        hint: public ? _Words.memberInvitesHint : _Words.memberInvitesPrivateHint,
        value: _memberInvites,
        onChanged: (on) => setState(() => _memberInvites = on),
      ),
      const SizedBox(height: _Rhythm.optionGap),
      LiCheckOption(
        key: const ValueKey('form-post-approval'),
        label: _Words.postApproval,
        hint: _Words.postApprovalHint,
        value: _postApproval,
        onChanged: (on) => setState(() => _postApproval = on),
      ),
      const SizedBox(height: _Rhythm.fieldGap),
      _block(
        LiUnderlineField(
          key: const ValueKey('form-topics'),
          label: _Words.topics,
          helper: _Words.topicsHint,
          error: _tooManyTopics ? _Words.topicsTooMany : null,
          controller: _topics,
          onChanged: _changed,
        ),
      ),
      if (_canDelete) ...[
        const SizedBox(height: _Rhythm.deleteGap),
        Align(
          alignment: Alignment.centerLeft,
          child: Transform.translate(
            // The words at the form's margin, as its other plain words; the text button's own 12 dp sit outside it.
            offset: const Offset(-LiLook.pillButtonPad, 0),
            child: LiGroupPill(
              key: const ValueKey('form-delete'),
              label: _Words.deleteGroup,
              look: LiPillLook.textGrey,
              enabled: !_deleting && !_saving,
              onTap: () => unawaited(_delete()),
            ),
          ),
        ),
      ],
    ];
  }

  /// A field's block, at least LinkedIn's 77.7 dp (to its helper line's foot), so the blocks fall every 97.9 dp; a
  /// field of several lines grows it.
  static Widget _block(Widget field) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: LiLook.groupFieldBlock),
    child: field,
  );

  /// A section's label ("Group type *", "Permissions", "Industry (up to 3)"): one 14 sp line in a 19.4 dp box, its
  /// baseline 15.2 dp down; [semantics] in place of its words for a screen reader.
  static Widget _label(String text, {TextStyle? style, String? semantics}) => SizedBox(
    height: _Rhythm.labelBox,
    child: Align(
      alignment: Alignment.topLeft,
      child: Baseline(
        baseline: _Rhythm.labelBaseline,
        baselineType: TextBaseline.alphabetic,
        child: Semantics(
          label: semantics,
          excludeSemantics: semantics != null,
          child: Text(text, style: style ?? LiType.formSection, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    ),
  );
}

/// A picture's pencil (LI-OUT §12.2): a 32 dp white circle with a faint 1 dp #F4F2EE edge around LinkedIn's bare
/// blue pencil, in a 48 dp touch box; a 16 dp spinner in its place while the picture is read or uploaded.
class _PencilButton extends StatelessWidget {
  const _PencilButton({super.key, required this.label, required this.busy, required this.onTap});

  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? press = busy ? null : onTap;
    return Semantics(
      container: true,
      button: true,
      enabled: !busy,
      label: label,
      onTap: press,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: press,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: DecoratedBox(
              decoration: const ShapeDecoration(
                color: LiLook.white,
                shape: CircleBorder(side: BorderSide(color: LiLook.window)),
              ),
              child: SizedBox.square(
                dimension: LiLook.groupPencilCircle,
                child: Center(
                  child: busy
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: LiLook.blue),
                        )
                      : const LiIcon(LiGlyph.pencil, size: 16, color: LiLook.blue),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The note under the group type (LI-OUT §12.5): #F9FAFB, 7.4 dp corners, at least 51.8 dp tall; the filled info
/// glyph (#56687A) and "Group type can’t be changed once it’s created." 14/400 #56687A. LinkedIn's "Learn more" is
/// dropped (decision 52).
class _TypeCallout extends StatelessWidget {
  const _TypeCallout({super.key});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: LiLook.groupCallout),
    alignment: Alignment.centerLeft,
    decoration: const BoxDecoration(
      color: LiLook.callout,
      borderRadius: BorderRadius.all(Radius.circular(LiLook.groupCalloutRadius)),
    ),
    // The glyph's 16 dp box at x 40.2 (its ink 42.3-54.1), the words from x 60.6 to 375.2.
    padding: const EdgeInsets.fromLTRB(16.2, 8, 12.2, 8),
    child: Row(
      children: [
        const LiIcon(LiGlyph.infoFilled, size: 16, color: LiLook.slate),
        const SizedBox(width: 4.4),
        Expanded(
          child: Text(_Words.typeFixed, style: LiType.callout, textHeightBehavior: liParagraph),
        ),
      ],
    ),
  );
}

/// One of ICR's cities under the location while it is typed: a 48 dp row, the city 14/400 #191919 where the field's
/// words start.
class _CityRow extends StatelessWidget {
  const _CityRow({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LiLook.groupFieldInset),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(label, style: LiType.listSearch, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    ),
  );
}
