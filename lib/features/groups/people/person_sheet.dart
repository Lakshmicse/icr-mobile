import 'dart:async';

import 'package:flutter/material.dart';

import '../../timeline/data/timeline_models.dart' show Relation, RelationState;
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/timeline_controller.dart';
import '../data/group_models.dart';

/// A row of a person's ⋮ sheet on the people page (GROUPS.md §2.11, decision 12): the network's first, then what an
/// owner or ICR staff may change, then what someone who outranks the person may do. [id] makes its key
/// (`person-sheet-row:<id>`).
enum PersonAction {
  connect('connect', 'Connect'),
  withdrawInvitation('withdraw-invitation', 'Withdraw invitation'),
  makeOwner('make-owner', 'Make owner'),
  makeManager('make-manager', 'Make manager'),
  makeMember('make-member', 'Make member'),
  remove('remove', 'Remove from group'),
  block('block', 'Remove and block');

  const PersonAction(this.id, this.label);

  final String id;
  final String label;

  /// The role a "Make …" row gives; null for the other rows.
  GroupRole? get role => switch (this) {
    makeOwner => GroupRole.owner,
    makeManager => GroupRole.manager,
    makeMember => GroupRole.member,
    _ => null,
  };

  static PersonAction _make(GroupRole role) => switch (role) {
    GroupRole.owner => makeOwner,
    GroupRole.manager => makeManager,
    GroupRole.member => makeMember,
  };
}

/// Whether [viewer] outranks [member] (`decideRemoval`): OWNER 3 > MANAGER 2 > MEMBER 1 for those who run the group;
/// ICR staff outrank everyone, whatever role they also hold in the group (the API lets staff remove anyone). An owner
/// never removes a co-owner, a manager never another manager.
///
/// `viewer` does not say who is staff, but it shows: `canAdminister` is an owner's or staff's (`viewerOf`), so a
/// reader who may administer with no role, or with a role other than OWNER, is staff. A staffer who holds OWNER looks
/// like any owner and is ranked as one.
bool outranks(GroupViewer viewer, GroupMember member) {
  final mine = viewer.role;
  if (mine == null || (viewer.canAdminister && mine != GroupRole.owner)) return viewer.canAdminister;
  return viewer.canManage && mine.rank > (member.role ?? GroupRole.member).rank;
}

/// The rows of [member]'s ⋮ for [viewer], in order (GROUPS.md §2.11): "Connect" while nothing is open between the
/// two, "Withdraw invitation" while the reader's invitation waits (nothing once they are connected), from [relation];
/// then, for an owner or staff (`viewer.canAdminister`), one "Make …" per role the person does not hold; then, when
/// the reader outranks them, "Remove from group" and "Remove and block". Empty: the row draws no ⋮.
List<PersonAction> personActions(GroupViewer viewer, GroupMember member, Relation? relation) => [
  if (relation != null && relation.canConnect) PersonAction.connect,
  if (relation?.state == RelationState.invitedByMe) PersonAction.withdrawInvitation,
  if (viewer.canAdminister)
    for (final role in GroupRole.values)
      if (role != (member.role ?? GroupRole.member)) PersonAction._make(role),
  if (outranks(viewer, member)) ...[PersonAction.remove, PersonAction.block],
];

/// [member]'s ⋮ sheet: the groups shell with page rows without glyphs, the words at x 24 (LI-MEM m08). The network's
/// rows follow the reader's relation to the person, asked when the sheet opens (cached; the single route on a server
/// without the batch). Answers the row pressed, or null.
Future<PersonAction?> showPersonSheet(
  BuildContext context, {
  required GroupViewer viewer,
  required GroupMember member,
  required TimelineController timeline,
}) => showGroupSheet<PersonAction>(
  context,
  builder: (_) => _PersonSheet(viewer: viewer, member: member, timeline: timeline),
);

class _PersonSheet extends StatefulWidget {
  const _PersonSheet({required this.viewer, required this.member, required this.timeline});

  final GroupViewer viewer;
  final GroupMember member;
  final TimelineController timeline;

  @override
  State<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends State<_PersonSheet> {
  late Relation? _relation = widget.timeline.relationOf(widget.member.id);

  @override
  void initState() {
    super.initState();
    if (_relation == null) unawaited(_ask());
  }

  Future<void> _ask() async {
    final relation = await widget.timeline.loadRelation(widget.member.id);
    if (mounted && relation != null) setState(() => _relation = relation);
  }

  @override
  Widget build(BuildContext context) {
    final rows = personActions(widget.viewer, widget.member, _relation);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows)
          GroupSheetRow(
            key: ValueKey('person-sheet-row:${row.id}'),
            label: row.label,
            onTap: () => Navigator.of(context).pop(row),
          ),
      ],
    );
  }
}
