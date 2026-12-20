import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import 'page_text.dart';
import 'page_words.dart';

/// What the top card's controls do: the group page's handlers (null leaves a control inert).
class GroupTopCardActions {
  const GroupTopCardActions({
    this.onCover,
    this.onLogo,
    this.onInfo,
    this.onBell,
    this.onType,
    this.onBadge,
    this.onMembers,
    this.onJoin,
    this.onWithdraw,
    this.onAccept,
    this.onIgnore,
    this.onInvite,
    this.onShare,
    this.onManage,
    this.onMore,
    this.onRequests,
    this.onPending,
  });

  final VoidCallback? onCover;
  final VoidCallback? onLogo;
  final VoidCallback? onInfo;
  final VoidCallback? onBell;
  final VoidCallback? onType;
  final VoidCallback? onBadge;
  final VoidCallback? onMembers;
  final VoidCallback? onJoin;
  final VoidCallback? onWithdraw;
  final VoidCallback? onAccept;
  final VoidCallback? onIgnore;
  final VoidCallback? onInvite;
  final VoidCallback? onShare;
  final VoidCallback? onManage;
  final VoidCallback? onMore;
  final VoidCallback? onRequests;
  final VoidCallback? onPending;
}

/// A group page's top card (GROUPS.md §2.2.3; LI-OUT §4.2, LI-MEM §2.2-§2.5), drawn by the reader's standing:
///
/// - the cover (the width ÷ 4, full bleed) and the 81.9 dp logo over its foot, both opening the picture;
/// - for an ACTIVE member, "View group info" and the bell under the cover's right end;
/// - the name (24/700), and the type line ("Public group", "Private Listed", "Private Unlisted", with " • N members"
///   for whoever cannot open the member list) opening About;
/// - the Active Group badge once earned, or "Earn an Active Group badge" for those who run the group;
/// - the members row (faces, "N members", chevron) for whoever may see the members;
/// - the buttons: Join, Requested, Accept and Ignore, Invite and Share, Manage and Share, or Share alone, and the round
///   "•••";
/// - the waiting sentences of a requested or invited reader of a private group, and for those who run it the rows
///   "Requests to join" and "Pending posts" with their counts.
///
/// Drawn from a list's card ([group] null) it shows the cover, logo, name and type line only, until the page is read.
/// Every line is set by its baseline where LinkedIn's was measured. While a membership call is on its way ([busy])
/// every button waits.
class GroupTopCard extends StatelessWidget {
  const GroupTopCard({
    super.key,
    required this.shown,
    this.group,
    this.faces,
    this.invitation,
    this.busy = false,
    this.actions = const GroupTopCardActions(),
    this.buttonsKey,
  });

  /// What to draw: the page as read, or the card it was opened from.
  final GroupSummary shown;

  /// The page as read; null while only the list's card is known.
  final GroupDetail? group;

  /// The first three members (the members row), once read.
  final List<GroupMember>? faces;

  /// The invitation waiting for the reader, when one is known (an INVITED reader's "Accepting sends a request…").
  final GroupInvitation? invitation;
  final bool busy;
  final GroupTopCardActions actions;

  /// Put on the buttons row, so the page can tell when it has scrolled under the toolbar (the guest footer).
  final Key? buttonsKey;

  /// The type line's view: its baseline 15.21 dp under its top, 19.4 dp tall (LI-OUT §4.2).
  static const _typeBox = 51 * LiLook.refPx;
  static const _typeBaseline = 15.21;

  /// The name's first baseline under the logo's (or the icon row's) foot: 8 dp to its view, 25.52 dp into it.
  static const _nameBaseline = LiLook.groupNameGap + 25.52;

  /// The waiting sentence's first baseline under the buttons row.
  static const _waitingBaseline = 18.0;

  /// The more button's 48 dp box ends 4.2 dp before the screen's right edge less its 12.2 dp margin (x 359.2 on the
  /// reference phone); the wide pill stops 4.5 dp short of it, two pills 4.2 dp.
  static const _moreBoxFromRight = 52.23;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final scaler = MediaQuery.textScalerOf(context);
      final read = group;
      final viewer = read?.viewer;
      final member = viewer?.status == GroupStanding.active;
      final coverHeight = width / LiLook.groupCoverAspect;
      final logoTop = coverHeight - LiLook.groupLogoOverCover;
      final headHeight = member ? coverHeight + LiLook.groupIconRow : logoTop + LiLook.groupLogo;
      final nameWidth = width - 2 * LiLook.groupSide;
      final name = LineFacts.of(TextSpan(text: shown.name, style: LiType.groupName), nameWidth, scaler);
      // The type line's view sits so its baseline is 26.3 dp under the name's last one.
      final typeGap = math.max(0.0, name.last + LiLook.groupTypeBaselineGap - _typeBaseline - name.height);
      final badge = read?.activity;
      final showBadge = badge != null && (badge.earned || (viewer?.canManage ?? false));
      final showMembers = viewer?.canSeeMembers ?? false;
      final waitingSentence = read != null && !read.viewer.canReadPosts
          ? switch (read.viewer.status) {
              GroupStanding.requested => GroupPageWords.lockedRequested,
              GroupStanding.invited => GroupPageWords.lockedInvited,
              _ => null,
            }
          : null;
      final asks = read?.viewer.status == GroupStanding.invited && (invitation?.needsApproval ?? false);
      final waiting = read?.waiting;
      final managerRows =
          member && (viewer?.canManage ?? false) && waiting != null && (waiting.requests > 0 || waiting.heldPosts > 0);

      return ColoredBox(
        color: LiLook.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: headHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: coverHeight,
                    child: _Picture(
                      key: const ValueKey('group-cover'),
                      label: GroupPageWords.coverImage(shown.name),
                      onTap: shown.cover == null ? null : actions.onCover,
                      child: GroupCoverArt(cover: shown.cover, height: coverHeight),
                    ),
                  ),
                  Positioned(
                    left: LiLook.groupSide,
                    top: logoTop,
                    width: LiLook.groupLogo,
                    height: LiLook.groupLogo,
                    child: _Picture(
                      key: const ValueKey('group-logo'),
                      label: GroupPageWords.logoImage(shown.name),
                      onTap: shown.logo == null ? null : actions.onLogo,
                      child: GroupLogoArt(logo: shown.logo, size: LiLook.groupLogo),
                    ),
                  ),
                  if (member) ...[
                    Positioned(
                      right: LiLook.groupSide + LiLook.groupIconRow,
                      top: coverHeight,
                      child: _IconButton(
                        key: const ValueKey('group-info'),
                        glyph: LiGlyph.info,
                        label: GroupPageWords.viewInfo,
                        onTap: actions.onInfo,
                      ),
                    ),
                    Positioned(
                      right: LiLook.groupSide,
                      top: coverHeight,
                      child: _IconButton(
                        key: const ValueKey('group-bell'),
                        glyph: viewer?.postNotices ?? false ? LiGlyph.bell : LiGlyph.bellOff,
                        label: GroupPageWords.notifications,
                        onTap: actions.onBell,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
              child: Baseline(
                baseline: _nameBaseline,
                baselineType: TextBaseline.alphabetic,
                child: Semantics(
                  header: true,
                  child: Text(shown.name, key: const ValueKey('group-name'), style: LiType.groupName),
                ),
              ),
            ),
            SizedBox(height: typeGap),
            _TypeLine(group: shown, withCount: !showMembers, onTap: read == null ? null : actions.onType),
            const SizedBox(height: LiLook.groupGuide),
            if (showBadge) _BadgeLine(badge: badge, onTap: actions.onBadge),
            if (showMembers) ...[
              const SizedBox(height: LiLook.groupGuide),
              _MembersRow(group: shown, faces: faces, onTap: actions.onMembers),
              const SizedBox(height: LiLook.groupGuide),
            ] else if (showBadge)
              const SizedBox(height: LiLook.groupGuide),
            if (read != null)
              SizedBox(
                key: buttonsKey,
                height: LiLook.groupButtonsRow,
                child: _Buttons(group: read, width: width, busy: busy, actions: actions),
              ),
            if (waitingSentence != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
                child: Baseline(
                  baseline: _waitingBaseline,
                  baselineType: TextBaseline.alphabetic,
                  child: Text(waitingSentence, key: const ValueKey('group-waiting-line'), style: LiType.emptyBody),
                ),
              ),
              if (asks)
                Padding(
                  padding: const EdgeInsets.fromLTRB(LiLook.groupSide, 4, LiLook.groupSide, 0),
                  child: Text(
                    GroupPageWords.acceptingAsks,
                    key: const ValueKey('group-invite-line'),
                    style: LiType.formOptionHint,
                  ),
                ),
              const SizedBox(height: LiLook.groupSide),
            ] else
              const SizedBox(height: LiLook.groupCardFoot),
            if (managerRows) ...[
              const LiDivider(),
              if (waiting.requests > 0)
                LiChevronRow(
                  key: const ValueKey('group-waiting-requests'),
                  label: GroupPageWords.requestsToJoin,
                  count: waiting.requests,
                  onTap: actions.onRequests ?? () {},
                ),
              if (waiting.heldPosts > 0)
                LiChevronRow(
                  key: const ValueKey('group-waiting-pending'),
                  label: GroupPageWords.pendingPosts,
                  count: waiting.heldPosts,
                  onTap: actions.onPending ?? () {},
                ),
            ],
          ],
        ),
      );
    },
  );
}

/// The cover or the logo: a picture that opens full screen when there is one to open.
class _Picture extends StatelessWidget {
  const _Picture({super.key, required this.label, required this.onTap, required this.child});

  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    button: onTap != null,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
  );
}

/// "View group info" or the bell: a 24 dp #404040 glyph in a 48 dp button under the cover (LI-MEM §2.2).
class _IconButton extends StatelessWidget {
  const _IconButton({super.key, required this.glyph, required this.label, required this.onTap});

  final LiGlyph glyph;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: 24,
      child: SizedBox.square(
        dimension: LiLook.groupIconRow,
        child: Center(child: LiIcon(glyph)),
      ),
    ),
  );
}

/// The type line (LI-OUT §4.2): the three heads (16 dp, #404040) at x 12.2, 4 dp, the type 14/500 #191919 and, for
/// whoever cannot open the member list, " • N members" 14/400; its 19.4 dp view a button opening About.
class _TypeLine extends StatelessWidget {
  const _TypeLine({required this.group, required this.withCount, required this.onTap});

  final GroupSummary group;
  final bool withCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final words = [group.typeLine, if (withCount) ' • ${group.membersLine}'].join();
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The heads' 9.9 dp of ink sit on the view's middle.
        const Padding(
          padding: EdgeInsets.only(top: (GroupTopCard._typeBox - 16) / 2),
          child: LiIcon(LiGlyph.groupPeople, size: 16),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Baseline(
            baseline: GroupTopCard._typeBaseline,
            baselineType: TextBaseline.alphabetic,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: group.typeLine, style: LiType.typeKind),
                  if (withCount) TextSpan(text: ' • ${group.membersLine}', style: LiType.typeCount),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
    return SizedBox(
      height: GroupTopCard._typeBox,
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: LiLook.groupSide),
          // The button is as wide as its words (LinkedIn's view hugs them).
          child: Semantics(
            key: const ValueKey('group-type'),
            container: true,
            button: onTap != null,
            label: words,
            onTap: onTap,
            excludeSemantics: true,
            child: InkWell(onTap: onTap, child: line),
          ),
        ),
      ),
    );
  }
}

/// The Active Group badge's line (GROUPS.md §2.2.3, WEB §8.5): 24 dp; once earned the "Active Group" chip and a 16 dp
/// info glyph, both opening the badge sheet; until then, for those who run the group, the blue words "Earn an Active
/// Group badge".
class _BadgeLine extends StatelessWidget {
  const _BadgeLine({required this.badge, required this.onTap});

  final GroupActivityBadge badge;
  final VoidCallback? onTap;

  static const _height = 24.0;

  @override
  Widget build(BuildContext context) {
    if (badge.earned) {
      return SizedBox(
        height: _height,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: LiLook.groupSide),
            child: Semantics(
              container: true,
              button: true,
              label: GroupPageWords.aboutBadge,
              onTap: onTap,
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('group-badge'),
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [RoleChip(GroupPageWords.activeGroup), SizedBox(width: 4), LiIcon(LiGlyph.info, size: 16)],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: _height,
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: LiLook.groupSide),
          child: Semantics(
            container: true,
            button: true,
            label: GroupPageWords.earnBadge,
            onTap: onTap,
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('group-earn-badge'),
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Baseline(
                baseline: _height / 2 + capHalfOf(LiType.countBadge),
                baselineType: TextBaseline.alphabetic,
                child: Text(GroupPageWords.earnBadge, style: LiType.countBadge),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The members row (LI-MEM §2.4): the first three members' faces (32 dp, 20.2 dp apart, later on top; ghosts until
/// they are read), "N members" 14/400 #1A1A1A 8 dp after them, a chevron at the right; one button opening the
/// members page.
class _MembersRow extends StatelessWidget {
  const _MembersRow({required this.group, required this.faces, required this.onTap});

  final GroupSummary group;
  final List<GroupMember>? faces;
  final VoidCallback? onTap;

  /// "N members" sits on the row's middle (LI-MEM: baseline 29.4 dp into the 48 dp row).
  static const _countBaseline = 29.4;

  /// The chevron's 24 dp box ends 7.45 dp from the edge, so its ink ends at x 395.4 (LI-MEM §2.4).
  static const _chevronRight = 16 - 8.55;

  @override
  Widget build(BuildContext context) {
    final read = faces;
    final photos = <FeedPicture?>[];
    final initials = <String>[];
    if (read == null) {
      for (var i = 0; i < math.min(3, math.max(1, group.memberCount)); i++) {
        photos.add(null);
        initials.add('');
      }
    } else {
      for (final m in read.take(3)) {
        photos.add(m.avatar);
        initials.add(m.initials);
      }
    }
    final pile = LiFacePile.widthFor(photos.length);
    return Semantics(
      container: true,
      button: true,
      label: group.membersLine,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('group-members-row'),
        onTap: onTap,
        child: SizedBox(
          height: LiLook.groupMembersRow,
          child: Stack(
            children: [
              Positioned(
                left: LiLook.groupSide,
                top: (LiLook.groupMembersRow - LiLook.groupFace) / 2,
                child: LiFacePile(photos: photos, initials: initials),
              ),
              Positioned(
                left: LiLook.groupSide + pile + (pile > 0 ? 8 : 0),
                right: 40,
                top: 0,
                child: BaselineLine(
                  height: LiLook.groupMembersRow,
                  baseline: _countBaseline,
                  child: Text(group.membersLine, style: LiType.membersCount, maxLines: 1),
                ),
              ),
              const Positioned(
                right: _chevronRight,
                top: (LiLook.groupMembersRow - 24) / 2,
                child: LiIcon(LiGlyph.chevronRight),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The buttons row (GROUPS.md §2.2.3): by the reader's standing, one wide pill or two, then the round "•••".
class _Buttons extends StatelessWidget {
  const _Buttons({required this.group, required this.width, required this.busy, required this.actions});

  final GroupDetail group;
  final double width;
  final bool busy;
  final GroupTopCardActions actions;

  @override
  Widget build(BuildContext context) {
    final viewer = group.viewer;
    final moreLeft = width - GroupTopCard._moreBoxFromRight;
    // One pill from x 12.2 to 4.5 dp before the more button; two 12.2 dp apart, ending 4.2 dp before it.
    final wide = moreLeft - 4.5 - LiLook.groupSide;
    final half = (moreLeft - 4.2 - LiLook.groupSide - LiLook.groupPillGap) / 2;
    final enabled = !busy;

    LiGroupPill pill(
      String key,
      String label,
      LiPillLook look, {
      required double width,
      LiGlyph? glyph,
      String? semantics,
      VoidCallback? onTap,
    }) => LiGroupPill(
      key: ValueKey(key),
      label: label,
      look: look,
      glyph: glyph,
      width: width,
      enabled: enabled,
      semanticLabel: semantics,
      onTap: onTap ?? () {},
    );

    final pills = <Widget>[];
    switch (viewer.status) {
      case GroupStanding.requested:
        pills.add(
          pill(
            'group-requested',
            GroupPageWords.requested,
            LiPillLook.secondary,
            width: wide,
            glyph: LiGlyph.clock,
            onTap: actions.onWithdraw,
          ),
        );
      case GroupStanding.invited:
        pills
          ..add(pill('group-accept', GroupPageWords.accept, LiPillLook.filled, width: half, onTap: actions.onAccept))
          ..add(
            pill('group-ignore', GroupPageWords.ignore, LiPillLook.secondary, width: half, onTap: actions.onIgnore),
          );
      case GroupStanding.active:
        if (viewer.canManage) {
          pills.add(
            pill('group-manage', GroupPageWords.manage, LiPillLook.filled, width: half, onTap: actions.onManage),
          );
        } else if (viewer.canInvite) {
          pills.add(
            pill(
              'group-invite',
              GroupPageWords.invite,
              LiPillLook.filled,
              width: half,
              semantics: GroupPageWords.inviteMembers,
              onTap: actions.onInvite,
            ),
          );
        }
        pills.add(
          pill(
            'group-share',
            GroupPageWords.share,
            LiPillLook.primary,
            width: pills.isEmpty ? wide : half,
            semantics: GroupPageWords.shareGroup,
            onTap: actions.onShare,
          ),
        );
      case GroupStanding.blocked || null:
        pills.add(
          pill(
            'group-join',
            GroupPageWords.join,
            LiPillLook.filled,
            width: wide,
            glyph: LiGlyph.plus,
            semantics: GroupPageWords.joinGroup,
            onTap: actions.onJoin,
          ),
        );
    }
    return Stack(
      children: [
        for (final (i, p) in pills.indexed)
          Positioned(left: LiLook.groupSide + i * (half + LiLook.groupPillGap), top: 0, child: p),
        Positioned(
          left: moreLeft,
          top: 0,
          child: LiRoundButton(
            key: const ValueKey('group-more'),
            glyph: LiGlyph.moreHorizontal,
            semanticLabel: GroupPageWords.moreOptions,
            onTap: actions.onMore ?? () {},
          ),
        ),
      ],
    );
  }
}

/// A face a list draws for a person: their photo, else LinkedIn's ghost (GROUPS.md §2.7.1: "ghost when none").
class GroupPersonPhoto extends StatelessWidget {
  const GroupPersonPhoto({super.key, required this.person, required this.size});

  final GroupPerson person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final photo = person.avatar;
    if (photo == null) return LiGhostAvatar(size: size);
    return FeedAvatar(photo: photo, initials: person.initials, size: size);
  }
}
