import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import 'join_flows.dart';

/// Where a join pill is drawn (GROUPS.md §2.1.3, §2.2.4, §2.20): Discover's card, the suggested-group row, a search
/// hit.
enum GroupPillLook { discover, secondary, search }

/// The pill that joins, asks, accepts, withdraws or leaves, in the reader's standing in [group] (Join, Requested,
/// Joined, Accept), running the flows of `join_flows.dart`.
///
/// The standing is the freshest the session holds: the group's page as last read or as a join or leave answered it
/// ([GroupsController.viewOf]), else [group] as the list drew it, so a search hit or a suggestion reads "Joined" once
/// joined even though its card was drawn before. A card that gives another standing than the page held, drawn after
/// the reader's own last change to the group (a list read since a manager let the reader in, turned their request
/// down, removed or invited them), has the page read again ([GroupsController.settle], not again for the same standing
/// while the page that read kept is held; a read that failed is asked again) and the pill follows the server's answer:
/// the controller settles the cards of its own lists (Discover, the suggestions) when it reads them, the pill those it
/// never reads ([GroupPillLook.search]). The flows are handed the page the pill was drawn from, so a read that lands
/// before the tap and moves the standing on stops them (`join_flows.dart`). By standing (GROUPS.md §2.1.3; the words of
/// the website's `GroupJoinButton` for screen readers):
/// - none: "Join", outlined blue ([GroupPillLook.discover], [GroupPillLook.search]) or "+ Join" in the grey outline
///   with a plus ([GroupPillLook.secondary]) → [joinGroupFlow];
/// - REQUESTED: "Requested", the grey outline with a clock → [withdrawRequestFlow];
/// - ACTIVE: "Joined", the grey outline with a tick → [leaveGroupFlow];
/// - INVITED: "Accept", outlined blue → [joinGroupFlow] (`accept`).
///
/// Every look is a list's, so a join that finds a welcome note opens the group's page from the welcome screen
/// (`fromList`). While a membership call for the group is on its way the pill is disabled with its words kept
/// ([GroupsController.busy]) and keeps a tap on it to itself, so it never falls through to a row around it (a search
/// hit's, a suggestion's), which would open the group's page mid-flow. Drawn as `group-pill:<slug>`; it needs the
/// groups' controller and nav above it.
class GroupJoinPill extends StatefulWidget {
  const GroupJoinPill({super.key, required this.group, this.look = GroupPillLook.discover, this.width});

  final GroupSummary group;
  final GroupPillLook look;

  /// The pill's width; its words' width when null. The suggested-group row's 88 dp (LinkedIn's, the secondary look)
  /// is "+ Join"'s alone: with a standing that pill hugs its words, which would not fit in it ("Joined" and
  /// "Requested" with their glyph, GROUPS.md §2.2.4 item 4).
  final double? width;

  @override
  State<GroupJoinPill> createState() => _GroupJoinPillState();
}

class _GroupJoinPillState extends State<GroupJoinPill> {
  /// [GroupsController.changes] when this card was first drawn: a card drawn before the reader's own last change to
  /// the group is older than the page that change answered.
  late int _drawnAt;

  @override
  void initState() {
    super.initState();
    _drawnAt = context.read<GroupsController>().changes;
  }

  @override
  void didUpdateWidget(GroupJoinPill old) {
    super.didUpdateWidget(old);
    // Another card (a new search's hit): drawn now.
    if (!identical(old.group, widget.group)) _drawnAt = context.read<GroupsController>().changes;
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final look = widget.look;
    final width = widget.width;
    final slug = group.slug;
    final (read, busy) = context.select<GroupsController, (GroupDetail?, bool)>(
      (c) => (c.viewOf(slug).group, c.busy(slug)),
    );
    if (look == GroupPillLook.search && read != null && !GroupsController.sameStanding(read, group)) {
      // A card the session's lists never read that disagrees with the page held: the server settles it.
      final groups = context.read<GroupsController>();
      final drawnAt = _drawnAt;
      WidgetsBinding.instance.addPostFrameCallback((_) => groups.settle(group, readAt: drawnAt));
    }
    final current = read ?? group;
    final name = current.name;
    void run(Future<Object?> Function() flow) => unawaited(flow());
    final (label, pillLook, glyph, semanticLabel, onTap) = switch (current.viewerStatus) {
      GroupStanding.requested => (
        'Requested',
        LiPillLook.secondary,
        LiGlyph.clock,
        'Requested to join $name',
        () => run(() => withdrawRequestFlow(context, current)),
      ),
      GroupStanding.active => (
        'Joined',
        LiPillLook.secondary,
        LiGlyph.check,
        'Joined $name',
        () => run(() => leaveGroupFlow(context, current)),
      ),
      GroupStanding.invited => (
        'Accept',
        LiPillLook.primary,
        null,
        'Accept the invitation to join $name',
        () => run(() => joinGroupFlow(context, current, accept: true, fromList: true)),
      ),
      // No standing (the reader's own is never BLOCKED: the API calls a blocked reader's group not found).
      GroupStanding.blocked || null => (
        'Join',
        look == GroupPillLook.secondary ? LiPillLook.secondary : LiPillLook.primary,
        look == GroupPillLook.secondary ? LiGlyph.plus : null,
        'Join $name group',
        () => run(() => joinGroupFlow(context, current, fromList: true)),
      ),
    };
    final pill = LiGroupPill(
      key: ValueKey('group-pill:$slug'),
      label: label,
      look: pillLook,
      glyph: glyph,
      width: look == GroupPillLook.secondary && current.viewerStatus != null ? null : width,
      enabled: !busy,
      semanticLabel: semanticLabel,
      onTap: onTap,
    );
    if (!busy) return pill;
    // A disabled pill holds no tap of its own: the row's InkWell around it would win the tap.
    return GestureDetector(behavior: HitTestBehavior.opaque, excludeFromSemantics: true, onTap: () {}, child: pill);
  }
}
