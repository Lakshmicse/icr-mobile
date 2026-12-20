import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../join/join_flows.dart';
import '../sheets/group_sheets.dart';
import 'directory_kit.dart';
import 'directory_words.dart';

/// The Groups page's rows (GROUPS.md §2.1.1-2.1.2): a group the reader is in (LI-MEM §11.1), a group they asked to
/// join, an invitation waiting for them, the footer under My groups, and a row's ⋮ sheet (§2.9.5).

/// The right edge of a My groups row's ⋮ box: 21 px (8 dp) in from the screen's (the box at x 355.4-403.4, LI-MEM §11.1).
const _moreBoxRight = 21 * LiLook.refPx;

/// A list row's logo (LinkedIn's `groups_list_item`): 48 dp square, 16 dp in from the left and 16 dp down; the ⋮ box is
/// 16 dp down too, and an invitation's words end 16 dp short of the right edge.
const _inset = 16.0;
const _logo = 48.0;

/// A My groups row (LI-MEM §11.1, `groups-row:<slug>`): 76.2 dp of white, one tap target ("`<name>, <N> members`")
/// that opens the group; the logo (48 dp square at x 16, 16 dp down, the default art when it has none); the name 16/500
/// #000000 at x 72 on a 33.2 dp baseline, one line with "…", and for those who run it the role chip ("Owner",
/// "Manager") 4.9 dp after it; "`<N> members`" 14/400 #000000 on a 53.0 dp baseline; the ⋮ in a 48 dp box at x 355.4,
/// 16 dp down ("`<name> group more action`", `groups-row-more:<slug>`). A [divider] from x 64 to the right edge under it
/// when another row follows.
class MyGroupRow extends StatelessWidget {
  const MyGroupRow({super.key, required this.group, required this.onOpen, required this.onMore, this.divider = false});

  final GroupSummary group;
  final VoidCallback onOpen;
  final VoidCallback onMore;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final role = group.viewerRole;
    final runs = role == GroupRole.owner || role == GroupRole.manager;
    return _GroupRowFrame(
      group: group,
      onOpen: onOpen,
      role: runs ? role : null,
      textRight: _moreBoxRight + 48,
      divider: divider,
      trailing: Positioned(
        right: _moreBoxRight,
        top: _inset,
        width: 48,
        height: 48,
        child: GroupRowMoreButton(
          key: ValueKey('groups-row-more:${group.slug}'),
          semanticLabel: GroupsPageWords.rowMore(group.name),
          onTap: onMore,
        ),
      ),
    );
  }
}

/// A Requested row (GROUPS.md §2.1.2, `groups-requested-row:<slug>`): a My groups row without a role chip, with
/// "Withdraw" (the grey outlined pill, `groups-withdraw:<slug>`) 16 dp from the right edge and centred on the row in
/// place of the ⋮. The pill waits, disabled, while a call for the group is on its way ([busy]).
class RequestedGroupRow extends StatelessWidget {
  const RequestedGroupRow({
    super.key,
    required this.group,
    required this.onOpen,
    required this.onWithdraw,
    this.busy = false,
    this.divider = false,
  });

  final GroupSummary group;
  final VoidCallback onOpen;
  final VoidCallback onWithdraw;
  final bool busy;
  final bool divider;

  /// The pill's end: 16 dp from the screen's right edge.
  static const _pillRight = 16.0;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final pill =
        DirectoryText.widthOf(GroupsPageWords.withdraw, LiGroupPill.styleOf(LiPillLook.secondary), scaler) +
        2 * LiLook.pillButtonPad;
    return _GroupRowFrame(
      group: group,
      onOpen: onOpen,
      textRight: _pillRight + pill + 8,
      divider: divider,
      trailing: Positioned(
        right: _pillRight,
        top: (LiLook.groupMineRow - 48) / 2,
        height: 48,
        child: LiGroupPill(
          key: ValueKey('groups-withdraw:${group.slug}'),
          label: GroupsPageWords.withdraw,
          look: LiPillLook.secondary,
          enabled: !busy,
          onTap: onWithdraw,
        ),
      ),
    );
  }
}

/// What a My groups row and a Requested row share: the white row, its one tap target, the logo, the name (and a role
/// chip) and the member count placed by their baselines, the [trailing] control over the row, and the divider.
class _GroupRowFrame extends StatelessWidget {
  const _GroupRowFrame({
    required this.group,
    required this.onOpen,
    required this.textRight,
    required this.trailing,
    required this.divider,
    this.role,
  });

  final GroupSummary group;
  final VoidCallback onOpen;

  /// How far from the right edge the words must end (they make room for [trailing]).
  final double textRight;
  final Widget trailing;
  final bool divider;

  /// The reader's role, drawn as a chip after the name (owners and managers).
  final GroupRole? role;

  @override
  Widget build(BuildContext context) {
    final chip = role;
    final members = group.membersLine;
    return SizedBox(
      height: LiLook.groupMineRow,
      child: Material(
        color: LiLook.white,
        child: Stack(
          children: [
            Positioned.fill(
              child: Semantics(
                container: true,
                button: true,
                label: GroupsPageWords.rowLabel(group.name, members),
                onTap: onOpen,
                excludeSemantics: true,
                child: InkWell(
                  onTap: onOpen,
                  child: Stack(
                    children: [
                      Positioned(
                        left: _inset,
                        top: _inset,
                        child: GroupLogoArt(logo: group.logo, size: _logo),
                      ),
                      Positioned(
                        left: LiLook.groupRowTextLeft,
                        right: textRight,
                        top: 0,
                        child: Baseline(
                          baseline: LiLook.groupMineNameBaseline,
                          baselineType: TextBaseline.alphabetic,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: Text(
                                  group.name,
                                  style: LiType.personName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                ),
                              ),
                              if (chip != null) ...[const SizedBox(width: LiLook.groupChipGap), RoleChip(chip.label)],
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: LiLook.groupRowTextLeft,
                        right: textRight,
                        top: 0,
                        child: Baseline(
                          baseline: LiLook.groupMineCountBaseline,
                          baselineType: TextBaseline.alphabetic,
                          child: Text(
                            members,
                            style: LiType.personLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            softWrap: false,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            trailing,
            if (divider)
              const Positioned(
                left: LiLook.groupRowDividerLeft,
                right: 0,
                bottom: 0,
                height: LiLook.hairline,
                child: ColoredBox(color: LiLook.divider),
              ),
          ],
        ),
      ),
    );
  }
}

/// A row's ⋮ (LI-MEM §11.1): a 48 dp button, [LiGlyph.more] drawn to LinkedIn's 4.2 x 17.1 dp ink in #404040.
class GroupRowMoreButton extends StatelessWidget {
  const GroupRowMoreButton({super.key, required this.semanticLabel, required this.onTap});

  final String semanticLabel;
  final VoidCallback onTap;

  /// [LiGlyph.more] inks 12.95 dp in its 16 dp box (34 px at the reference density): this size makes it 17.1 dp.
  static const glyph = 16 * 17.1 / 12.95;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: semanticLabel,
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: 24,
      child: const SizedBox.square(
        dimension: 48,
        child: Center(
          child: OverflowBox(
            maxWidth: glyph,
            maxHeight: glyph,
            child: LiIcon(LiGlyph.more, size: glyph),
          ),
        ),
      ),
    ),
  );
}

// --- Invitations (GROUPS.md §2.1.1 item 1, decision 43) ----------------------------------------------------------------

/// The invitations received, at the top of My groups (`groups-invitations`), drawn only while there is one: the
/// header "Invitations (N)" 20/700 #191919 (a 51.4 dp box, the words at x 12.2 on a 33.9 dp baseline), then one
/// [InvitationRow] per invitation in the API's order (newest first).
class InvitationsSection extends StatelessWidget {
  const InvitationsSection({
    super.key,
    required this.invitations,
    required this.now,
    required this.busy,
    required this.onOpen,
    required this.onIgnore,
    required this.onAccept,
  });

  final List<GroupInvitation> invitations;
  final DateTime now;

  /// A call for that group is on its way: its buttons wait.
  final bool Function(String slug) busy;
  final void Function(GroupSummary group) onOpen;
  final void Function(GroupSummary group) onIgnore;
  final void Function(GroupSummary group) onAccept;

  @override
  Widget build(BuildContext context) => LiCardSection(
    key: const ValueKey('groups-invitations'),
    title: GroupsPageWords.invitations(invitations.length),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < invitations.length; i++)
          InvitationRow(
            key: ValueKey('groups-invitation:${invitations[i].group.slug}'),
            invitation: invitations[i],
            now: now,
            busy: busy(invitations[i].group.slug),
            last: i == invitations.length - 1,
            onOpen: () => onOpen(invitations[i].group),
            onIgnore: () => onIgnore(invitations[i].group),
            onAccept: () => onAccept(invitations[i].group),
          ),
      ],
    ),
  );
}

/// One invitation (GROUPS.md §2.1.1 item 1), built on LinkedIn's suggested-group row (LI-OUT §6.3): the group's logo
/// (48 dp square at x 16, 16 dp down); the words from x 72 to 16 dp short of the right edge:
/// "`<inviter> invited you to join <group>`" (or "`You were invited to join <group>`") 14/400 #000000, the names
/// 14/500, up to three lines at their natural pitch; "`<N members> · <age>`" 12/400 #666666; when accepting only
/// asks, the website's sentence that says so; then, 8 dp under the words, "Ignore" (a grey text button) and 8 dp after
/// it "Accept" (an outlined blue pill), both waiting while a call for the group is on its way; the row ends 16 dp under
/// them. The logo and the group's name open the group. A divider from x 64 under it, the whole width under the [last].
///
/// The words stack as LinkedIn's views do: the first baseline Roboto's top under the logo's top, each line after it
/// a view's bottom and the next view's top further down (Android's font padding).
class InvitationRow extends StatefulWidget {
  const InvitationRow({
    super.key,
    required this.invitation,
    required this.now,
    required this.onOpen,
    required this.onIgnore,
    required this.onAccept,
    this.busy = false,
    this.last = false,
  });

  final GroupInvitation invitation;
  final DateTime now;
  final VoidCallback onOpen;
  final VoidCallback onIgnore;
  final VoidCallback onAccept;
  final bool busy;
  final bool last;

  @override
  State<InvitationRow> createState() => _InvitationRowState();
}

class _InvitationRowState extends State<InvitationRow> {
  late final TapGestureRecognizer _groupName = TapGestureRecognizer()..onTap = _open;

  void _open() => widget.onOpen();

  @override
  void dispose() {
    _groupName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final invitation = widget.invitation;
    final group = invitation.group;
    final inviter = invitation.invitedBy;
    final sentence = LiType.personLine;
    final names = sentence.copyWith(fontWeight: FontWeight.w500, letterSpacing: LiType.tracking500);
    final meta = LiType.personMeta;
    // Android's views: the words' first baseline Roboto's top under the logo's top; then each view's bottom and the
    // next one's top between two lines of different views.
    final firstBaseline = _inset + DirectoryText.androidTop(14);
    final sentenceToMeta = DirectoryText.androidBottom(14) + DirectoryText.androidTop(12);
    final metaToMeta = DirectoryText.androidBottom(12) + DirectoryText.androidTop(12);
    final enabled = !widget.busy;
    return Material(
      color: LiLook.white,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: _inset, right: _inset),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: _inset),
                  child: Semantics(
                    container: true,
                    button: true,
                    label: group.name,
                    onTap: _open,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _open,
                      child: GroupLogoArt(logo: group.logo, size: _logo),
                    ),
                  ),
                ),
                const SizedBox(width: LiLook.groupRowTextLeft - _inset - _logo),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(
                          top: math.max(0, firstBaseline - DirectoryText.ascent(sentence, scaler)),
                        ),
                        child: Text.rich(
                          TextSpan(
                            style: sentence,
                            children: [
                              if (inviter != null) ...[
                                TextSpan(text: inviter.name, style: names),
                                const TextSpan(text: GroupsPageWords.invitedYou),
                              ] else
                                const TextSpan(text: GroupsPageWords.youWereInvited),
                              TextSpan(text: group.name, style: names, recognizer: _groupName),
                            ],
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.only(top: DirectoryText.gap(sentence, meta, sentenceToMeta, scaler)),
                        child: Text(
                          '${group.membersLine} · ${groupsTimeAgo(invitation.invitedAt, widget.now)}',
                          style: meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (invitation.needsApproval)
                        Padding(
                          padding: EdgeInsets.only(top: DirectoryText.gap(meta, meta, metaToMeta, scaler)),
                          child: Text(GroupsPageWords.needsApproval, style: meta),
                        ),
                      // The pills' 48 dp boxes start where the words' last view ends, so the pills are drawn 8 dp
                      // under the words; the row ends 16 dp under the pills.
                      SizedBox(
                        height: math.max(0, DirectoryText.androidBottom(12) - DirectoryText.descent(meta, scaler)),
                      ),
                      Row(
                        children: [
                          LiGroupPill(
                            key: ValueKey('groups-ignore:${group.slug}'),
                            label: GroupsPageWords.ignore,
                            look: LiPillLook.textGrey,
                            enabled: enabled,
                            semanticLabel: GroupsPageWords.ignoreNamed(group.name),
                            onTap: widget.onIgnore,
                          ),
                          const SizedBox(width: 8),
                          LiGroupPill(
                            key: ValueKey('groups-accept:${group.slug}'),
                            label: GroupsPageWords.accept,
                            look: LiPillLook.primary,
                            enabled: enabled,
                            semanticLabel: GroupsPageWords.acceptNamed(group.name),
                            onTap: widget.onAccept,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16 - 8),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: widget.last ? 0 : LiLook.groupRowDividerLeft,
            right: 0,
            bottom: 0,
            height: LiLook.hairline,
            child: const ColoredBox(color: LiLook.divider),
          ),
        ],
      ),
    );
  }
}

// --- The footer under My groups (LI-MEM §11.1) -------------------------------------------------------------------------

/// The footer under the last My groups row (`groups-footer-search`): on the window's #F4F2EE, a full-width button
/// 51.8 dp tall holding "Search" (14/700 #0A66C2) and " other trusted communities that share and support your goals."
/// (14/400 #191919), centred, two lines 16.4 dp apart, the first baseline 23.3 dp down. It opens Discover with its
/// field focused.
class SearchOthersFooter extends StatelessWidget {
  const SearchOthersFooter({super.key, required this.onTap});

  final VoidCallback onTap;

  /// The button's height (136 px) and its first baseline (61 px).
  static const height = 136 * LiLook.refPx;
  static const baseline = 61 * LiLook.refPx;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: '${GroupsPageWords.footerLink}${GroupsPageWords.footerRest}',
    onTap: onTap,
    excludeSemantics: true,
    child: Material(
      color: LiLook.window,
      child: InkWell(
        key: const ValueKey('groups-footer-search'),
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
            child: Align(
              alignment: Alignment.topCenter,
              child: Baseline(
                baseline: baseline,
                baselineType: TextBaseline.alphabetic,
                child: Text.rich(
                  TextSpan(
                    style: LiType.footerSentence,
                    children: [
                      TextSpan(text: GroupsPageWords.footerLink, style: LiType.footerSentenceLink),
                      const TextSpan(text: GroupsPageWords.footerRest),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// --- A My groups row's ⋮ sheet (GROUPS.md §2.9.5, decision 73) ---------------------------------------------------------

/// A My groups row's ⋮: LinkedIn's groups sheet (LI-MEM §11.2) with ICR's three rows: "Share this group" (the share
/// sheet), "Manage group notifications" (the bell sheet, which reads the group first) and "Leave this group" (the
/// leave dialog). LinkedIn's "Report this group" is left out (no route: decision 10). The sheet closes before the
/// chosen way opens from [context], the page the row is on.
Future<void> showGroupRowSheet(BuildContext context, GroupSummary group) => showGroupSheet<void>(
  context,
  builder: (sheet) {
    void then(Future<Object?> Function(BuildContext page) way) {
      Navigator.of(sheet).pop();
      if (context.mounted) unawaited(way(context));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupSheetRow(
          key: const ValueKey('group-sheet-row:share'),
          glyph: LiGlyph.forward,
          label: GroupsPageWords.shareGroup,
          onTap: () => then((page) => showGroupShareSheet(page, group)),
        ),
        GroupSheetRow(
          key: const ValueKey('group-sheet-row:notifications'),
          glyph: LiGlyph.bell,
          label: GroupsPageWords.manageNotifications,
          onTap: () => then((page) => showGroupBellSheet(page, group.slug, fresh: true)),
        ),
        GroupSheetRow(
          key: const ValueKey('group-sheet-row:leave'),
          glyph: LiGlyph.leave,
          label: GroupsPageWords.leaveGroup,
          onTap: () => then((page) => leaveGroupFlow(page, group)),
        ),
      ],
    );
  },
);
