import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../timeline/data/timeline_models.dart' show groupedNumber;
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_scope.dart';
import 'manage_kit.dart';

/// Welcome new members, the welcome note editor (GROUPS.md §2.17): the group as saved, or null when left without
/// saving. Manage's row and the group page's setup tip open it.
Future<GroupDetail?> openGroupWelcomeEditor(BuildContext context, GroupDetail group) => GroupsScope.push<GroupDetail>(
  context,
  (_) => GroupWelcomeEditorScreen(group: group),
  place: '/groups/${group.slug}/manage',
);

/// The longest welcome note (`GROUP_LIMITS.welcomeNoteMax`).
const welcomeNoteMax = 1000;

/// The note each new member is sent when they join (WEB §14), written by those who run the group: a white page with
/// 24 dp margins, one underlined field of at least five lines (cut at 1,000 characters) with its count under it;
/// "Save" in the toolbar once the trimmed words differ from the saved note, and "Remove note" at the foot while a note
/// is saved. Either answers with a toast and closes the page.
class GroupWelcomeEditorScreen extends StatefulWidget {
  const GroupWelcomeEditorScreen({super.key, required this.group, this.autofocus = true});

  final GroupDetail group;

  /// The field takes the focus as the page opens (the keyboard comes up); a test's still picture may leave it.
  final bool autofocus;

  @override
  State<GroupWelcomeEditorScreen> createState() => _GroupWelcomeEditorScreenState();
}

class _GroupWelcomeEditorScreenState extends State<GroupWelcomeEditorScreen> with ClosesWhenGroupDeleted {
  late final TextEditingController _words;
  late final String _saved;
  bool _saving = false;
  String? _notice;

  @override
  String get groupSlug => widget.group.slug;

  @override
  void initState() {
    super.initState();
    final group = context.read<GroupsController>().viewOf(widget.group.slug).group ?? widget.group;
    _saved = (group.welcomeNote ?? '').trim();
    _words = TextEditingController(text: group.welcomeNote ?? '')..addListener(_changed);
  }

  @override
  void dispose() {
    _words
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  bool get _canSave {
    final typed = _words.text.trim();
    return !_saving && typed.isNotEmpty && typed != _saved;
  }

  Future<void> _write(String note) async {
    FocusScope.of(context).unfocus();
    final groups = context.read<GroupsController>();
    setState(() {
      _saving = true;
      _notice = null;
    });
    final error = await groups.setWelcomeNote(widget.group, note);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _notice = groups.lastRefusalCode != null ? error : 'The note could not be saved. Try again.';
      });
      return;
    }
    Navigator.of(context).pop(groups.viewOf(widget.group.slug).group);
    showGroupToast(
      context,
      note.isEmpty ? 'Welcome note removed.' : 'Welcome note saved. New members will receive it when they join.',
    );
  }

  @override
  Widget build(BuildContext context) {
    closeIfDeleted(context);
    final notice = _notice;
    final used = _words.text.characters.length;
    return ManagePageFrame(
      key: const ValueKey('welcome-editor'),
      title: 'Welcome new members',
      ground: LiLook.white,
      actions: [
        LiToolbarAction(
          key: const ValueKey('welcome-save'),
          label: 'Save',
          form: true,
          onTap: _canSave ? () => unawaited(_write(_words.text.trim())) : null,
        ),
      ],
      body: ListView(
        padding: EdgeInsets.only(bottom: ManagePageFrame.bottomInset(context) + 24),
        children: [
          if (notice != null) LiNoticeBlock(notice),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupFormSide),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                Text(
                  'Each new member of ${widget.group.name} receives this note when they join.',
                  style: LiType.formSection,
                ),
                const SizedBox(height: 8),
                LiUnderlineField(
                  key: const ValueKey('welcome-field'),
                  controller: _words,
                  hint: 'E.g., Welcome! Introduce yourself and tell us which sites you look after.',
                  maxLength: welcomeNoteMax,
                  maxLines: null,
                  minLines: 5,
                  counter: false,
                  autofocus: widget.autofocus,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${groupedNumber(used)}/${groupedNumber(welcomeNoteMax)}',
                    key: const ValueKey('welcome-count'),
                    style: LiType.formHelper,
                  ),
                ),
                if (_saved.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Transform.translate(
                      // The words line up with the page's margin; the text button's own 12 dp sit outside it.
                      offset: const Offset(-LiLook.pillButtonPad, 0),
                      child: LiGroupPill(
                        key: const ValueKey('welcome-remove'),
                        label: 'Remove note',
                        look: LiPillLook.textGrey,
                        enabled: !_saving,
                        onTap: () => unawaited(_write('')),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
