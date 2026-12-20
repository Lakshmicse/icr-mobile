import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../../timeline/timeline_nav.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import 'group_top_card.dart' show GroupPersonPhoto;
import 'page_text.dart';
import 'page_words.dart';

/// "Group admins" (GROUPS.md §2.7.1; LI-OUT §6.2): the group's owners and managers as LinkedIn's admin rows, three of
/// them, then "Show N more admins" opening the rest in place. When the API sent its six (there may be more) and the
/// reader may see the members, the whole list is read first (`GET /groups/:slug/members?status=ACTIVE&admins=true`).
///
/// [keyPrefix] names its keys: `group` on the group page (`group-admins`, `group-admin:<id>`,
/// `group-admin-message:<id>`, `group-admins-more`), `about` on About.
class GroupAdminsCard extends StatefulWidget {
  const GroupAdminsCard({super.key, required this.group, required this.keyPrefix, this.lastHeader = false});

  final GroupDetail group;
  final String keyPrefix;
  final bool lastHeader;

  /// How many admins the card shows before "Show N more admins".
  static const shownAtFirst = 3;

  /// How many admins a group's page carries at most (`ADMINS_SHOWN`).
  static const sentAtMost = 6;

  @override
  State<GroupAdminsCard> createState() => _GroupAdminsCardState();
}

class _GroupAdminsCardState extends State<GroupAdminsCard> {
  bool _expanded = false;
  List<GroupMember>? _all;

  GroupDetail get _group => widget.group;

  Future<void> _expand() async {
    setState(() => _expanded = true);
    if (_group.admins.length < GroupAdminsCard.sentAtMost || !_group.viewer.canSeeMembers) return;
    final groups = context.read<GroupsController>();
    try {
      final page = await groups.repository.people(
        _group.slug,
        const GroupPeopleQuery(list: GroupPeopleList.admins),
        page: 1,
        limit: 100,
      );
      if (mounted) setState(() => _all = page.items);
    } catch (_) {
      // The six already drawn stay.
    }
  }

  @override
  Widget build(BuildContext context) {
    final admins = _all ?? _group.admins;
    final capped = _group.admins.length >= GroupAdminsCard.sentAtMost;
    final more = admins.length > GroupAdminsCard.shownAtFirst && !_expanded;
    final shown = more ? admins.take(GroupAdminsCard.shownAtFirst).toList() : admins;
    final hidden = capped ? null : admins.length - GroupAdminsCard.shownAtFirst;
    final prefix = widget.keyPrefix;
    final viewerId = context.read<GroupsController>().viewerId;
    return LiCardSection(
      key: ValueKey('$prefix-admins'),
      title: GroupPageWords.groupAdmins,
      lastHeader: widget.lastHeader,
      footer: more
          ? LiFooterLink(
              key: ValueKey('$prefix-admins-more'),
              label: GroupPageWords.showMoreAdmins(hidden),
              glyph: LiGlyph.chevronDown,
              semanticLabel: GroupPageWords.showMoreAdminsSemantics(hidden),
              onTap: () => unawaited(_expand()),
            )
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, admin) in shown.indexed) ...[
            if (i > 0) const LiDivider(left: LiLook.groupAdminTextLeft),
            GroupAdminRow(admin: admin, keyPrefix: prefix, own: admin.id == viewerId),
          ],
        ],
      ),
    );
  }
}

/// One admin (LI-OUT §6.2): 64.4 dp (73.9 with a two-line line), the lockup 4.2 dp down: a 36 dp face in a 40 dp box at
/// x 16 (ghost when none); the name 16/500 black at x 64 with the role chip 4.9 dp after it; "headline · company"
/// 14/400 black under it (two lines at most, to x 343.2); the round Message button at the right (not on the reader's
/// own row). The row opens the profile.
class GroupAdminRow extends StatelessWidget {
  const GroupAdminRow({super.key, required this.admin, required this.keyPrefix, required this.own});

  final GroupMember admin;
  final String keyPrefix;
  final bool own;

  static const _lockup = LiLook.groupGuide;
  static const _nameBaseline = _lockup + 17.5;
  static const _lineBaseline = _nameBaseline + 19.4;
  static const _chipTop = _lockup + 1.2;

  /// The line stops at x 343.2, 68.2 dp short of the right edge.
  static const _lineRight = 411.43 - 343.2;

  /// A row ends 16.4 dp under its last baseline, and is never shorter than 64.4 dp.
  static const _foot = 16.42;

  /// The Message button's 48 dp box, its ring centred at x 379.4 on the reference phone, ends this far from the right
  /// edge.
  static const _messageRight = 411.43 - LiLook.groupMessageCentreX - 24;

  /// "headline · company", or whichever exists.
  static String? lineOf(GroupPerson person) {
    final parts = [
      for (final p in [person.headline, person.company])
        if (p != null && p.trim().isNotEmpty) p.trim(),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final nav = context.read<TimelineNav>();
    final line = lineOf(admin);
    final role = admin.role?.label;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final lineWidth = constraints.maxWidth - LiLook.groupAdminTextLeft - _lineRight;
        final facts = line == null
            ? null
            : LineFacts.of(TextSpan(text: line, style: LiType.personLine), lineWidth, scaler, maxLines: 2);
        final last = facts == null ? _nameBaseline : _lineBaseline + (facts.last - facts.first);
        final height = math.max(LiLook.groupAdminRow, last + _foot);
        void open() => unawaited(nav.openProfile(context, admin.id));
        return Semantics(
          key: ValueKey('$keyPrefix-admin:${admin.id}'),
          container: true,
          button: true,
          label: [admin.name, ?role, ?line].join(', '),
          onTap: open,
          child: InkWell(
            onTap: open,
            child: SizedBox(
              height: height,
              child: Stack(
                children: [
                  Positioned(
                    left: 16 + (LiLook.groupAdminPhotoBox - LiLook.groupAdminPhoto) / 2,
                    top: _lockup + (LiLook.groupAdminPhotoBox - LiLook.groupAdminPhoto) / 2,
                    child: ExcludeSemantics(
                      child: GroupPersonPhoto(person: admin, size: LiLook.groupAdminPhoto),
                    ),
                  ),
                  Positioned(
                    left: LiLook.groupAdminTextLeft,
                    right: _lineRight,
                    top: 0,
                    child: ExcludeSemantics(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: Baseline(
                              baseline: _nameBaseline,
                              baselineType: TextBaseline.alphabetic,
                              child: Text(
                                admin.name,
                                style: LiType.personName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          if (role != null) ...[
                            const SizedBox(width: LiLook.groupChipGap),
                            Padding(
                              padding: const EdgeInsets.only(top: _chipTop),
                              child: RoleChip(role),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (line != null)
                    Positioned(
                      left: LiLook.groupAdminTextLeft,
                      right: _lineRight,
                      top: 0,
                      child: ExcludeSemantics(
                        child: Baseline(
                          baseline: _lineBaseline,
                          baselineType: TextBaseline.alphabetic,
                          child: Text(line, style: LiType.personLine, maxLines: 2, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                  if (!own)
                    Positioned(
                      right: _messageRight,
                      top: _lockup,
                      child: LiRoundButton(
                        key: ValueKey('$keyPrefix-admin-message:${admin.id}'),
                        glyph: LiGlyph.send,
                        semanticLabel: 'Message',
                        onTap: () => unawaited(nav.openMessages(context, userId: admin.id)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
