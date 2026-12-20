import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../groups/data/group_models.dart' show GroupSummary;
import '../../groups/groups_controller.dart';
import '../../groups/groups_nav.dart';
import '../../groups/join/join_flows.dart';
import '../data/timeline_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'module_look.dart';

/// "Groups you may like" between the timeline's posts (after the seventh, HOME_TIMELINE.md §1.7), drawn as LinkedIn
/// draws a module of pages to follow (spec §4.1): a group's square logo, its name, "1,204 members • Public group", why
/// it is suggested, and a Join pill centred on the logo. A row opens the group's page (`/groups/<slug>`, the app's own
/// through the site router). There is no "Show all" and no title arrow (GROUPS.md decision 58): the Groups page is
/// the drawer's "Groups" row.
class GroupsModule extends StatelessWidget {
  const GroupsModule({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = context.select<TimelineController, List<GroupSuggestion>>((c) => c.groups);
    if (groups.isEmpty) return const SizedBox.shrink();
    final kind = TimelineModuleKind.groups.name;
    return ModuleCard(
      kind: kind,
      title: 'Groups you may like',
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

/// "Join", "Requested" or "Joined", running the groups feature's flows (GROUPS.md settlement S2), so a join from Home
/// is the join of every other place: a group whose managers decide first asks for a note ([askToJoinNote]); a join that
/// lets the reader in says "Group successfully joined." (or opens the group's welcome note); "Requested" offers to
/// withdraw the request and "Joined" to leave, each in LinkedIn's dialog. Nothing is optimistic: while the call is on
/// its way the pill waits, its words kept ([GroupsController.busy]); the row then reads what the groups feature told
/// the timeline (`GroupEvents`). Without the groups feature in reach (a test's tree) the pill only shows the state.
class JoinPill extends StatelessWidget {
  const JoinPill({super.key, required this.group, required this.kind});

  final GroupSuggestion group;
  final String kind;

  /// The flow for the row's state, on the group as the groups feature names it.
  Future<void> _run(BuildContext context) async {
    try {
      context.read<GroupsController>();
      context.read<GroupsNav>();
    } on ProviderNotFoundException {
      return;
    }
    final summary = GroupSummary.fromSuggestion(group);
    switch (group.state) {
      case GroupJoinState.none:
        await joinGroupFlow(context, summary, fromList: true);
      case GroupJoinState.requested:
        await withdrawRequestFlow(context, summary);
      case GroupJoinState.joined:
        await leaveGroupFlow(context, summary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = ValueKey('module-action:$kind:${group.id}');
    final (reach, busy) = context.select<GroupsController?, (bool, bool)>(
      (c) => (c != null, c?.busy(group.slug) ?? false),
    );
    final onTap = reach && !busy ? () => unawaited(_run(context)) : null;
    final pill = switch (group.state) {
      GroupJoinState.none => LiPill(key: key, label: 'Join', semanticLabel: 'Join ${group.name} group', onTap: onTap),
      GroupJoinState.requested => LiPill(
        key: key,
        label: 'Requested',
        glyph: LiGlyph.clock,
        grey: true,
        semanticLabel: 'Request to join ${group.name} sent. Withdraw it',
        onTap: onTap,
      ),
      GroupJoinState.joined => LiPill(
        key: key,
        label: 'Joined',
        glyph: LiGlyph.check,
        grey: true,
        semanticLabel: 'Joined ${group.name}. Leave it',
        onTap: onTap,
      ),
    };
    if (!busy) return pill;
    // While its call is on its way the pill keeps a tap on it to itself, so it never falls through to the row (which
    // would open the group's page).
    return GestureDetector(behavior: HitTestBehavior.opaque, excludeFromSemantics: true, onTap: () {}, child: pill);
  }
}

/// The website's "Ask to join {name}" dialog for a group whose managers decide who joins: an optional note for them
/// (300 characters, the API's limit) in an underlined field (the owner's no-border rule). The note ('' for none), or
/// null when the reader cancels.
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

  /// The field's line: 1 dp #404040 at rest, 2 dp #0A66C2 while typing in it (GROUPS.md §2.22).
  static const _line = UnderlineInputBorder(borderSide: BorderSide(color: LiLook.icon));
  static const _focusedLine = UnderlineInputBorder(borderSide: BorderSide(color: LiLook.blue, width: 2));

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
            cursorColor: LiLook.blue,
            decoration: InputDecoration(
              hintText: 'A note for the managers (optional)',
              hintStyle: LiType.commentHint,
              border: _line,
              enabledBorder: _line,
              focusedBorder: _focusedLine,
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
