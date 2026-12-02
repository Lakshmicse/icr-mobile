import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/util/links.dart' show showMessage;
import '../../forum/widgets/forum_sheets.dart' show confirm;
import '../data/timeline_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'module_look.dart';

/// "Groups you may like" between the timeline's posts (after the seventh, HOME_TIMELINE.md §1.7), drawn as LinkedIn
/// draws a module of pages to follow (spec §4.1): a group's square logo, its name, "1,204 members • Public group", why
/// it is suggested, and a Join pill centred on the logo. A row opens the group's page on the website (the app has no
/// group page yet, a known hand-off); "Show all" opens the website's group directory.
class GroupsModule extends StatelessWidget {
  const GroupsModule({super.key});

  /// The website's "See all" (`/groups?tab=discover`).
  static const directoryPath = '/groups?tab=discover';

  @override
  Widget build(BuildContext context) {
    final groups = context.select<TimelineController, List<GroupSuggestion>>((c) => c.groups);
    if (groups.isEmpty) return const SizedBox.shrink();
    final kind = TimelineModuleKind.groups.name;
    return ModuleCard(
      kind: kind,
      title: 'Groups you may like',
      onShowAll: () => context.read<TimelineNav>().openPath(context, directoryPath),
      rows: [for (final group in groups) GroupRow(group: group, kind: kind)],
    );
  }
}

/// One suggested group (the Recommended row of spec §4.1, with Join for Follow).
class GroupRow extends StatelessWidget {
  const GroupRow({super.key, required this.group, required this.kind});

  final GroupSuggestion group;
  final String kind;

  /// The reason's glyph: LinkedIn's trend line for "Popular on ICR" (its "Popular on LinkedIn"), two people for the
  /// reader's connections, none for a topic.
  static LiGlyph? reasonGlyph(GroupSignal signal) => switch (signal) {
    GroupSignal.connections => LiGlyph.connections,
    GroupSignal.popular || GroupSignal.unknown => LiGlyph.trending,
    GroupSignal.topic => null,
  };

  @override
  Widget build(BuildContext context) {
    final facts = '${group.membersLine} • ${group.typeLine}';
    return ModuleRow(
      key: ValueKey('module-row:$kind:${group.id}'),
      semanticLabel: '${group.name}, $facts',
      onTap: () => context.read<TimelineNav>().openPath(context, group.sitePath),
      picture: ModulePicture(picture: group.logo, name: group.name, radius: LiLook.logoRadius),
      lines: [
        LiTextBox(group.name, style: LiType.moduleName, firstLine: ModuleLook.nameLine),
        LiTextBox(facts, style: LiType.moduleDescription, firstLine: ModuleLook.descriptionLine),
        LiReasonLine(group.reasonLine, glyph: reasonGlyph(group.signal)),
      ],
      placement: PillPlacement.centred,
      action: JoinPill(group: group, kind: kind),
    );
  }
}

/// "Join" (`POST /groups/:slug/join`): a group that lets anyone in reads "Joined"; one whose managers decide first
/// asks for a note (the website's "Ask to join" dialog) and reads "Requested". Either state offers to undo it
/// (`POST /groups/:slug/leave`), as the website's button does.
class JoinPill extends StatelessWidget {
  const JoinPill({super.key, required this.group, required this.kind});

  final GroupSuggestion group;
  final String kind;

  Future<void> _join(BuildContext context) async {
    final controller = context.read<TimelineController>();
    String? note;
    if (group.joinApproval == GroupJoinApproval.admin) {
      note = await askToJoinNote(context, group.name);
      if (note == null || !context.mounted) return;
    }
    final error = await controller.joinGroup(group, note: note == null || note.isEmpty ? null : note);
    if (error != null && context.mounted) showMessage(context, error);
  }

  Future<void> _leave(BuildContext context) async {
    final controller = context.read<TimelineController>();
    final requested = group.state == GroupJoinState.requested;
    final sure = await confirm(
      context,
      title: requested ? 'Withdraw your request?' : 'Leave ${group.name}?',
      body: requested
          ? "The group's managers will no longer see your request to join ${group.name}."
          : 'You will no longer see its posts or take part in it.',
      action: requested ? 'Withdraw' : 'Leave',
    );
    if (!sure || !context.mounted) return;
    final error = await controller.leaveGroup(group);
    if (error != null && context.mounted) showMessage(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final key = ValueKey('module-action:$kind:${group.id}');
    return switch (group.state) {
      GroupJoinState.none => LiPill(
        key: key,
        label: 'Join',
        semanticLabel: 'Join ${group.name} group',
        onTap: () => _join(context),
      ),
      GroupJoinState.requested => LiPill(
        key: key,
        label: 'Requested',
        glyph: LiGlyph.clock,
        grey: true,
        semanticLabel: 'Request to join ${group.name} sent. Withdraw it',
        onTap: () => _leave(context),
      ),
      GroupJoinState.joined => LiPill(
        key: key,
        label: 'Joined',
        glyph: LiGlyph.check,
        grey: true,
        semanticLabel: 'Joined ${group.name}. Leave it',
        onTap: () => _leave(context),
      ),
    };
  }
}

/// The website's "Ask to join {name}" dialog for a group whose managers decide who joins: an optional note for them
/// (300 characters, the API's limit). The note ('' for none), or null when the reader cancels.
Future<String?> askToJoinNote(BuildContext context, String groupName) {
  return showDialog<String>(
    context: context,
    builder: (dialog) => _AskToJoinDialog(groupName: groupName),
  );
}

class _AskToJoinDialog extends StatefulWidget {
  const _AskToJoinDialog({required this.groupName});

  final String groupName;

  @override
  State<_AskToJoinDialog> createState() => _AskToJoinDialogState();
}

class _AskToJoinDialogState extends State<_AskToJoinDialog> {
  final _note = TextEditingController();

  /// `GROUP_LIMITS` on the API: a join note of at most 300 characters.
  static const _maxNote = 300;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: LiLook.white,
      title: Text('Ask to join ${widget.groupName}', style: LiType.sendTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "This group's managers decide who joins. You can tell them a little about yourself.",
            style: LiType.body,
            textHeightBehavior: liParagraph,
          ),
          const SizedBox(height: LiLook.side),
          TextField(
            key: const ValueKey('group-join-note'),
            controller: _note,
            maxLength: _maxNote,
            minLines: 2,
            maxLines: 4,
            style: LiType.fieldInput,
            decoration: InputDecoration(
              hintText: 'A note for the managers (optional)',
              hintStyle: LiType.commentHint,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('group-join-cancel'),
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: LiType.menuRow),
        ),
        TextButton(
          key: const ValueKey('group-join-send'),
          onPressed: () => Navigator.pop(context, _note.text.trim()),
          child: Text('Send request', style: LiType.undo),
        ),
      ],
    );
  }
}
