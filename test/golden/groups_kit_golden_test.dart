@Tags(['golden'])
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_nav.dart';
import 'package:icr_mobile/features/groups/sheets/group_sheets.dart';
import 'package:icr_mobile/features/timeline/look/li_group_art.dart';
import 'package:icr_mobile/features/timeline/look/li_group_kit.dart';
import 'package:icr_mobile/features/timeline/look/li_icons.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:provider/provider.dart';

import '../helpers/fonts.dart';
import '../helpers/groups_harness.dart';
import '../helpers/li_phone.dart';
import '../helpers/timeline_harness.dart' show NavSpy;

/// The group screens' kit (docs/groups/GROUPS.md §6.4-6.5) on LinkedIn's reference phone (1080 x 2400 px at 2.625 px
/// per dp, a 24 dp status bar and a 24 dp gesture bar), so each golden lies over the group capture it was built to
/// (`li/groups/g02-mygroups.png` for the Groups page's head and empty state, `m16-left.png` for the toast,
/// `m15-leave-confirm.png` for the dialog, `m04-member-more.png` / `g10-post-menu.png` for the sheet's shell and rows,
/// `g05` / `m03` for the top card's buttons). The words are ICR's; nothing of the captures' people or groups is used.
/// Refresh with `flutter test --update-goldens --tags golden test/golden/groups_kit_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  shadowedGolden('the toolbar in its placements, its shadow over a cover and a page, and the rows under it', (
    tester,
  ) async {
    await pumpStrip(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The Groups page (g02): back at y 52, "Groups", "Create" flush right.
          _screenTop(
            LiToolbar(
              title: 'Groups',
              actions: [LiToolbarAction(label: 'Create', semanticLabel: 'Create a new group', onTap: () {})],
            ),
            const SizedBox(height: 40),
          ),
          _gap,
          // The group page (g05, m03): back at y 48.2, the field look-alike in the middle (a stand-in of the page's
          // own), the toolbar's shadow over the cover.
          _screenTop(const LiToolbar(groupPlacement: true, middle: _FieldStandIn()), const GroupCoverArt()),
          _gap,
          // About and the group page's cards on their grounds (LI-OUT §4.3, §6.2, §8).
          _screenTop(
            const LiToolbar(groupPlacement: true, title: 'About this group'),
            ColoredBox(
              color: LiLook.groupGap,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LiCardSection(
                    title: 'About this group',
                    footer: LiFooterLink(
                      label: 'Show all',
                      semanticLabel: 'Show all information about this group',
                      onTap: () {},
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(LiLook.groupSide, 0, LiLook.groupSide, LiLook.groupSide),
                      child: Text(
                        'Site heads across Pune compare notes on HVAC upkeep, audits and the vendors who keep our '
                        'buildings running. Bring a question, leave with three answers and a contact who has '
                        'solved it before.',
                        style: LiType.aboutText,
                        maxLines: LiLook.groupAboutLines,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(height: LiLook.groupSectionGap),
                  LiCardSection(
                    title: 'Group admins',
                    footer: LiFooterLink(
                      label: 'Show 3 more admins',
                      glyph: LiGlyph.chevronDown,
                      semanticLabel: 'Show 3 more admins that manage this group',
                      onTap: () {},
                    ),
                    child: const SizedBox(height: 8),
                  ),
                  const SizedBox(height: LiLook.groupSectionGap),
                  LiCardSection(
                    title: 'Groups you might be interested in',
                    lastHeader: true,
                    child: const SizedBox(height: 16),
                  ),
                ],
              ),
            ),
          ),
          _gap,
          // Manage (GROUPS.md §2.13) and the group page's waiting rows (§2.2.3).
          _screenTop(
            LiToolbar(title: 'Manage group', onLeading: () {}),
            ColoredBox(
              color: LiLook.window,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LiCardSection(
                    title: 'Membership',
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LiChevronRow(glyph: LiGlyph.groupPeople, label: 'Members', count: 1204, onTap: () {}),
                        LiChevronRow(glyph: LiGlyph.starFilled, label: 'Admins', onTap: () {}),
                        LiChevronRow(glyph: LiGlyph.personPlus, label: 'Requests', count: 2, onTap: () {}),
                        LiChevronRow(
                          glyph: LiGlyph.settings,
                          label: 'Automatic member approval',
                          sub: 'Select members who can join this group without admin approval.',
                          onTap: () {},
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  const SizedBox(height: LiLook.groupSectionGap),
                  ColoredBox(
                    color: LiLook.white,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const LiDivider(),
                        LiChevronRow(label: 'Requests to join', count: 2, onTap: () {}),
                        LiChevronRow(label: 'Pending posts', count: 1, onTap: () {}),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _gap,
          // The create form (LI-OUT §12.1): the close 4.2 dp in, "Create" disabled; editing, "Save" enabled.
          _screenTop(
            const LiToolbar(
              leading: LiToolbarLeading.formClose,
              title: 'Create a new group',
              actions: [LiToolbarAction(label: 'Create', form: true, semanticLabel: 'Create group')],
            ),
            const SizedBox(height: 16),
          ),
          _screenTop(
            LiToolbar(
              leading: LiToolbarLeading.formClose,
              title: 'Edit group',
              actions: [LiToolbarAction(label: 'Save', form: true, onTap: () {})],
            ),
            const SizedBox(height: 16),
          ),
          _gap,
          // The welcome screen's and the invite page's close (LI-MEM §1.1).
          _screenTop(const LiToolbar(leading: LiToolbarLeading.close), const SizedBox(height: 16)),
        ],
      ),
      tall: 1600,
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_toolbar.png'));
  });

  shadowedGolden("the Groups page's tabs, and the lists' search rows", (tester) async {
    final typed = TextEditingController(text: 'hvac');
    addTearDown(typed.dispose);
    final empty = TextEditingController();
    addTearDown(empty.dispose);
    final members = TextEditingController();
    addTearDown(members.dispose);
    await pumpStrip(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // g02's top: the toolbar, the tabs with "My groups" chosen, the shadow over them.
          _screenTop(_groupsToolbar(), _tabsUnder(0, const SizedBox(height: 40))),
          _gap,
          // Discover chosen, its search row (empty, then typed).
          _screenTop(
            _groupsToolbar(),
            _tabsUnder(
              2,
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LiListSearchRow(hint: 'Search groups', controller: empty),
                  const SizedBox(height: 16),
                  LiListSearchRow(hint: 'Search groups', controller: typed),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          _gap,
          // The members page's top (m07): the title, the 1.9 dp strip of the window under the shadow, the search.
          _screenTop(
            const LiToolbar(title: '1,204 members'),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(
                  height: LiLook.groupSearchStrip,
                  child: ColoredBox(color: LiLook.window),
                ),
                LiListSearchRow(hint: 'Search members', controller: members),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
      tall: 900,
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_tabs.png'));
  });

  shadowedGolden("every pill look, the round buttons, the chips and marks, and the create form's controls", (
    tester,
  ) async {
    final filled = TextEditingController(text: 'Pune Site Heads');
    addTearDown(filled.dispose);
    final short = TextEditingController(text: 'Pu');
    addTearDown(short.dispose);
    final about = TextEditingController(
      text:
          'Site heads across Pune compare notes on HVAC upkeep, audits and the vendors who keep our buildings running.',
    );
    addTearDown(about.dispose);
    void none() {}
    Widget row(List<Widget> children, {double left = LiLook.groupSide}) => Padding(
      padding: EdgeInsets.only(left: left),
      child: Row(children: children),
    );
    const gap = SizedBox(width: LiLook.groupPillGap);
    const beforeMore = SizedBox(
      width: LiLook.groupMoreCircleBoxLeft - LiLook.groupSide - 2 * LiLook.groupPillHalf - 32 * LiLook.refPx,
    );
    const beforeMoreWide = SizedBox(width: LiLook.groupMoreCircleBoxLeft - LiLook.groupSide - LiLook.groupPillWide);
    final more = LiRoundButton(glyph: LiGlyph.moreHorizontal, onTap: none, semanticLabel: 'More options');
    await pumpStrip(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          // The top card's buttons per reader (GROUPS.md §2.2.3; g05, m03).
          row([
            LiGroupPill(
              label: 'Join',
              look: LiPillLook.filled,
              glyph: LiGlyph.plus,
              width: LiLook.groupPillWide,
              semanticLabel: 'Join group',
              onTap: none,
            ),
            beforeMoreWide,
            more,
          ]),
          row([
            LiGroupPill(label: 'Invite', look: LiPillLook.filled, width: LiLook.groupPillHalf, onTap: none),
            gap,
            LiGroupPill(label: 'Share', look: LiPillLook.primary, width: LiLook.groupPillHalf, onTap: none),
            beforeMore,
            more,
          ]),
          row([
            LiGroupPill(
              label: 'Requested',
              look: LiPillLook.secondary,
              glyph: LiGlyph.clock,
              width: LiLook.groupPillWide,
              onTap: none,
            ),
            beforeMoreWide,
            more,
          ]),
          row([
            LiGroupPill(label: 'Accept', look: LiPillLook.filled, width: LiLook.groupPillHalf, onTap: none),
            gap,
            LiGroupPill(label: 'Ignore', look: LiPillLook.secondary, width: LiLook.groupPillHalf, onTap: none),
            beforeMore,
            more,
          ]),
          row([
            LiGroupPill(label: 'Manage', look: LiPillLook.filled, width: LiLook.groupPillHalf, onTap: none),
            gap,
            LiGroupPill(label: 'Share', look: LiPillLook.primary, width: LiLook.groupPillHalf, onTap: none),
            beforeMore,
            more,
          ]),
          // "All" / "Recommended" (LI-OUT §4.4), and while a membership call is on its way.
          row([
            LiGroupPill(label: 'All', look: LiPillLook.choiceOn, onTap: none),
            const SizedBox(width: 8),
            LiGroupPill(label: 'Recommended', look: LiPillLook.choice, onTap: none),
            const SizedBox(width: 24),
            const LiGroupPill(label: 'Join', look: LiPillLook.filled, glyph: LiGlyph.plus, width: 120),
          ]),
          // A Discover card's pill in each standing (165.3 dp), a suggestion's and the empty state's (88 dp), the
          // guest footer's Join with its stronger shadow.
          row([
            LiGroupPill(label: 'Join', look: LiPillLook.primary, width: LiLook.groupPillHalf, onTap: none),
            gap,
            LiGroupPill(
              label: 'Requested',
              look: LiPillLook.secondary,
              glyph: LiGlyph.clock,
              width: LiLook.groupPillHalf,
              onTap: none,
            ),
          ]),
          row([
            LiGroupPill(
              label: 'Joined',
              look: LiPillLook.secondary,
              glyph: LiGlyph.check,
              width: LiLook.groupPillHalf,
              onTap: none,
            ),
            gap,
            LiGroupPill(label: 'Accept', look: LiPillLook.primary, width: LiLook.groupPillHalf, onTap: none),
          ]),
          row([
            LiGroupPill(
              label: 'Join',
              look: LiPillLook.secondary,
              glyph: LiGlyph.plus,
              width: LiLook.groupRowJoinWidth,
              onTap: none,
            ),
            gap,
            LiGroupPill(label: 'Discover', look: LiPillLook.primary, width: LiLook.groupEmptyPillWidth, onTap: none),
            gap,
            LiGroupPill(
              label: 'Join',
              look: LiPillLook.filled,
              glyph: LiGlyph.plus,
              width: LiLook.groupRowJoinWidth,
              strongShadow: true,
              semanticLabel: 'Join group',
              onTap: none,
            ),
          ]),
          // Text buttons and the hugging pills of the lists.
          row([
            LiGroupPill(label: 'Ignore', look: LiPillLook.textGrey, onTap: none),
            const SizedBox(width: 8),
            LiGroupPill(label: 'Accept', look: LiPillLook.primary, onTap: none),
            const SizedBox(width: 16),
            LiGroupPill(label: 'Withdraw', look: LiPillLook.secondary, onTap: none),
            const SizedBox(width: 8),
            LiGroupPill(label: 'Reset', look: LiPillLook.textDark, onTap: none),
          ]),
          // Filters (a trailing caret) and the form's "Add Industry +"; "Pin this post" while a pin is on its way.
          row([
            LiGroupPill(label: 'Locations', look: LiPillLook.choice, trailing: LiGlyph.caretDown, onTap: none),
            const SizedBox(width: 8),
            LiGroupPill(label: 'Locations (2)', look: LiPillLook.choiceOn, trailing: LiGlyph.caretDown, onTap: none),
          ]),
          row([
            LiGroupPill(label: 'Add Industry', look: LiPillLook.choice, trailing: LiGlyph.plus, onTap: none),
            const SizedBox(width: 8),
            const LiGroupPill(label: 'Pin this post', look: LiPillLook.choice),
          ]),
          // Chips, the round buttons, the marks and the spinner.
          const SizedBox(height: 8),
          row([
            const RoleChip('Owner'),
            const SizedBox(width: 8),
            const RoleChip('Manager'),
            const SizedBox(width: 8),
            const RoleChip('Active Group'),
            const SizedBox(width: 16),
            LiRoundButton(glyph: LiGlyph.send, onTap: none, semanticLabel: 'Message'),
            more,
          ]),
          const SizedBox(height: 8),
          row([
            const GroupRadioMark(selected: false),
            const SizedBox(width: 12),
            const GroupRadioMark(selected: true),
            const SizedBox(width: 24),
            const LiCheckbox(value: false),
            const SizedBox(width: 12),
            const LiCheckbox(value: true),
            const SizedBox(width: 12),
            const LiCheckbox(value: true, enabled: false),
            const SizedBox(width: 12),
            const LiCheckbox(value: false, enabled: false),
            const SizedBox(width: 24),
            const LiSpinner(),
          ]),
          const SizedBox(height: 16),
          const LiDivider(),
          // The create form's controls at its 24 dp margins (LI-OUT §12.3-12.7).
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupFormSide),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LiUnderlineField(label: 'Group name *', helper: 'Name your group', maxLength: 100),
                const SizedBox(height: LiLook.groupFieldPitch - LiLook.groupFieldBlock),
                LiUnderlineField(label: 'Group name *', helper: 'Name your group', maxLength: 100, controller: filled),
                const SizedBox(height: LiLook.groupFieldPitch - LiLook.groupFieldBlock),
                LiUnderlineField(
                  label: 'Group name *',
                  helper: 'Name your group',
                  error: 'Use at least 3 characters.',
                  maxLength: 100,
                  controller: short,
                ),
                const SizedBox(height: LiLook.groupFieldPitch - LiLook.groupFieldBlock),
                LiUnderlineField(
                  label: 'About this group *',
                  helper: 'What is the purpose of your group?',
                  maxLength: 2000,
                  maxLines: null,
                  controller: about,
                ),
                const SizedBox(height: 16),
                const LiUnderlineField(
                  hint: 'E.g., Welcome! Introduce yourself and tell us which sites you look after.',
                  maxLength: 1000,
                  maxLines: null,
                  minLines: 2,
                ),
                const SizedBox(height: 24),
                Text('Group type *', style: LiType.formSection),
                LiRadioOption(
                  label: 'Public',
                  hint:
                      'Anyone, on or off ICR, can see posts in the group. The group appears in search results and '
                      'suggestions, and anyone can join at once.',
                  selected: true,
                  onTap: none,
                ),
                const SizedBox(height: 24),
                LiRadioOption(
                  label: 'Private',
                  hint: 'Only group members can see posts in the group. People ask to join, or are invited.',
                  selected: false,
                  onTap: none,
                ),
                const SizedBox(height: 24),
                const LiRadioOption(label: 'Listed', selected: true, enabled: false),
                const LiRadioOption(label: 'Unlisted', selected: false, enabled: false),
                const SizedBox(height: 24),
                Text('Permissions', style: LiType.formSection),
                LiCheckOption(
                  label: 'Allow members to invite people',
                  hint:
                      'Group members can invite anyone on ICR to the group. When off, only owners and managers can '
                      'invite.',
                  value: true,
                  onChanged: (_) {},
                ),
                const SizedBox(height: 24),
                LiCheckOption(
                  label: 'Require new posts to be reviewed by admins',
                  hint:
                      'Members’ posts will require admin approval within 14 days before they become visible to others.',
                  value: false,
                  onChanged: (_) {},
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
          const LiNoticeBlock('The picture could not be uploaded. Try again.'),
          const SizedBox(height: 16),
        ],
      ),
      tall: 2400,
      settle: false,
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_pills.png'));
  });

  shadowedGolden("the groups sheet's shell and its rows: a title, choices, page rows and post-menu rows", (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const _EmptyGroupsPage(),
      open: (context) => showGroupSheet<void>(
        context,
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const GroupSheetTitle('Manage notifications about Pune Site Heads'),
            GroupChoiceRow(glyph: LiGlyph.bellRinging, label: 'All', selected: true, onTap: () {}),
            GroupChoiceRow(
              glyph: LiGlyph.bellOff,
              label: 'Off',
              sub: 'No notifications about new posts.',
              selected: false,
              onTap: () {},
            ),
            GroupSheetRow(glyph: LiGlyph.forward, label: 'Share this group', onTap: () {}),
            GroupSheetRow(glyph: LiGlyph.bell, label: 'Manage group notifications', onTap: () {}),
            GroupSheetRow(glyph: LiGlyph.leave, label: 'Leave this group', onTap: () {}),
            GroupSheetRow(label: 'Connect', onTap: () {}),
            GroupSheetRow(
              glyph: LiGlyph.settings,
              label: 'Locations',
              trailing: Text('2', style: LiType.countBadge),
              onTap: () {},
            ),
            GroupMenuRow(glyph: LiGlyph.bookmark, label: 'Save', onTap: () {}),
            GroupMenuRow(glyph: LiGlyph.share, label: 'Share via', onTap: () {}),
            GroupMenuRow(glyph: LiGlyph.pin, label: 'Pin to top of group', enabled: false, onTap: () {}),
            const SizedBox(height: LiLook.groupMenuPad),
          ],
        ),
      ),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_sheet.png'));
  });

  shadowedGolden("the bell sheet: LinkedIn's sheet with ICR's two choices, All chosen (m06-bell)", (tester) async {
    // The flows builder's (GROUPS.md §2.9.2): the real sheet over the session's controller, the group read as a member.
    final api = groupsApi({
      'GET /groups/$puneSlug': (_) => {...groupsMap('group-member-public.json'), 'name': _demoName},
    });
    final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
    await tester.runAsync(() => groups.loadGroup(puneSlug));
    await pumpScreen(
      tester,
      const _EmptyGroupsPage(),
      around: (app) => ChangeNotifierProvider<GroupsController>.value(value: groups, child: app),
      open: (context) => showGroupBellSheet(context, puneSlug),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_bell.png'));
  });

  shadowedGolden('the share sheet: the four ways to share a group (m10-share)', (tester) async {
    // The flows builder's (GROUPS.md §2.9.3): LinkedIn's three rows and the website's Copy link.
    final group = const GroupJson(
      apiBase: 'http://api.test/api/v1',
    ).summary({...groupsMap('group-member-public.json'), 'name': _demoName});
    await pumpScreen(
      tester,
      const _EmptyGroupsPage(),
      around: (app) => MultiProvider(
        providers: [
          Provider<GroupsNav>.value(value: GroupsNavSpy().nav),
          Provider<TimelineNav>.value(value: NavSpy().nav),
        ],
        child: app,
      ),
      open: (context) => showGroupShareSheet(context, group),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_share.png'));
  });

  shadowedGolden("the toast over the Groups page after leaving (m16-left)", (tester) async {
    await pumpScreen(
      tester,
      const _EmptyGroupsPage(),
      open: (context) async => showGroupToast(context, 'You have left the group.'),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_toast.png'));
  });

  shadowedGolden('the leave dialog (m15-leave-confirm)', (tester) async {
    await pumpScreen(
      tester,
      const _EmptyGroupsPage(),
      open: (context) => showLiDialog(
        context,
        title: 'Leave Pune Site Heads?',
        message: 'You will no longer receive updates from this group. Would you still like to leave this group?',
        action: 'Leave',
      ),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_dialog.png'));
  });

  shadowedGolden("the Groups page's empty state (g02-mygroups)", (tester) async {
    await pumpScreen(tester, const _EmptyGroupsPage());
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_empty.png'));
  });

  shadowedGolden('the default cover and logo, pictures fitted, the seven illustrations, faces', (tester) async {
    const asset = FeedPicture.asset('assets/images/demo/councils/cover_sustainability.png');
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(text, style: LiType.navLabel),
    );
    await pumpStrip(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The page's cover (4:1) with the logo over it, as the top card (LI-OUT §4.2).
          SizedBox(
            height: LiLook.groupLogo + LiLook.groupLogoOverCover + 8,
            child: Stack(
              children: [
                const Positioned(left: 0, right: 0, top: 0, child: GroupCoverArt()),
                Positioned(
                  left: LiLook.groupSide,
                  top: liPhoneSize.width / LiLook.groupCoverAspect - LiLook.groupLogoOverCover,
                  child: const GroupLogoArt(size: LiLook.groupLogo),
                ),
              ],
            ),
          ),
          // A picture as the cover (cropped to fill) and as the logo (letterboxed on white), and the form's framed
          // logo over its cover.
          SizedBox(
            height: LiLook.groupLogo + LiLook.groupLogoOverCover + 8,
            child: Stack(
              children: [
                const Positioned(left: 0, right: 0, top: 0, child: GroupCoverArt(cover: asset)),
                Positioned(
                  left: LiLook.groupSide,
                  top: liPhoneSize.width / LiLook.groupCoverAspect - LiLook.groupLogoOverCover,
                  child: const GroupLogoArt(logo: asset, size: LiLook.groupLogo),
                ),
                Positioned(
                  left: LiLook.groupFormSide + LiLook.groupLogo + 24,
                  top: liPhoneSize.width / LiLook.groupCoverAspect - LiLook.groupLogoOverCover,
                  child: const GroupLogoArt(size: LiLook.groupLogo, frame: 5 * LiLook.refPx),
                ),
              ],
            ),
          ),
          // The Discover card's strip (3:1, the default cut evenly from both sides) and its 96 dp logo; the rows'
          // 48 dp and the footer's 32 dp logos.
          Padding(
            padding: const EdgeInsets.all(LiLook.groupSide),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: LiLook.groupDiscoverCardWidth,
                  height: LiLook.groupDiscoverCover + 64,
                  child: Stack(
                    children: [
                      const GroupCoverArt(height: LiLook.groupDiscoverCover),
                      Positioned(
                        left: (LiLook.groupDiscoverCardWidth - LiLook.groupDiscoverLogo) / 2,
                        top: LiLook.groupSide,
                        child: const GroupLogoArt(size: LiLook.groupDiscoverLogo),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  children: [
                    GroupLogoArt(size: LiLook.modulePicture),
                    SizedBox(height: 8),
                    GroupLogoArt(size: 32),
                  ],
                ),
                const SizedBox(width: 12),
                const Column(
                  children: [
                    GroupLogoArt(logo: asset, size: LiLook.modulePicture),
                    SizedBox(height: 8),
                    GroupLogoArt(logo: asset, size: 32),
                  ],
                ),
              ],
            ),
          ),
          // The seven illustrations, in LinkedIn's 128 dp box (decision 68).
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final kind in GroupArtKind.values)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(color: LiLook.divider, width: LiLook.refPx),
                        ),
                        child: GroupIllustration(kind),
                      ),
                      label(kind.name),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // The members row's faces (LI-MEM §2.4): LinkedIn's ghost for every face without a photo, before the people
          // come and after, whatever their initials (a photo is drawn as itself).
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: LiLook.groupSide),
            child: Row(
              children: [
                LiFacePile(photos: [null, null, null], initials: ['', '', '']),
                SizedBox(width: 24),
                LiFacePile(photos: [null, null, null], initials: ['AM', 'KR', 'LN']),
                SizedBox(width: 24),
                LiFacePile(photos: [null], initials: ['TF']),
                SizedBox(width: 24),
                LiGhostAvatar(size: LiLook.groupMemberPhoto),
                SizedBox(width: 12),
                LiGhostAvatar(size: LiLook.avatar),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
      tall: 1300,
      precache: true,
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_art.png'));
  });

  shadowedGolden("the group screens' glyphs at the sizes and inks they are drawn", (tester) async {
    await pumpStrip(
      tester,
      Padding(
        padding: const EdgeInsets.all(8),
        child: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final (glyph, size, colour) in _groupGlyphs) _GlyphCell(glyph: glyph, size: size, colour: colour),
          ],
        ),
      ),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/groups_kit_glyphs.png'));
  });
}

// --- Shared by this file's goldens (and the flows builder's bell and share sheets) ----------------------------------

const _frame = ValueKey('frame');

/// A golden drawn with real shadows. flutter_test draws every shadow as a hard-edged offset shape
/// (`debugDisableShadows`), which hides the soft ones of LinkedIn's group screens (the toast's, the dialog's, a filled
/// pill's); each test here draws them blurred and puts the flag back before it ends, as the framework checks.
void shadowedGolden(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

/// The capture's frame: its status bar and gesture bar are the view's padding (63 px each).
void groupsPhone(WidgetTester tester) {
  useLinkedInPhone(tester);
  tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
  tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
}

/// A specimen strip as wide as the reference phone, on [background], at the reference density; [tall] (dp)
/// stretches the surface for a strip longer than a screen (the shot is the strip's own height). With [precache], the
/// strip's asset pictures are decoded before the shot. A strip that never settles (a spinner) is drawn [settle] false:
/// 300 ms after it is built, the same frame every run.
Future<void> pumpStrip(
  WidgetTester tester,
  Widget child, {
  Color background = LiLook.white,
  double? tall,
  bool precache = false,
  bool settle = true,
}) async {
  useLinkedInPhone(tester);
  if (tall != null) tester.view.physicalSize = Size(liPhonePixels.width, tall * LiLook.refDpr);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: Scaffold(
        backgroundColor: background,
        body: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: _frame,
            // The frame paints its own background: a boundary's image holds only what is painted inside it.
            child: ColoredBox(
              color: background,
              child: SizedBox(width: liPhoneSize.width, child: child),
            ),
          ),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 300));
  }
  if (precache) await _precache(tester);
}

/// A whole screen: [page] as the app's home on the reference phone (its status and gesture bars), the frame around
/// the whole app so a sheet, a dialog or a toast opened by [open] from the page's context is in the shot. [around]
/// wraps the app (providers a sheet reads).
Future<void> pumpScreen(
  WidgetTester tester,
  Widget page, {
  Future<void> Function(BuildContext context)? open,
  Widget Function(Widget app)? around,
}) async {
  groupsPhone(tester);
  late BuildContext pageContext;
  final app = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    home: Builder(
      builder: (context) {
        pageContext = context;
        return page;
      },
    ),
  );
  await tester.pumpWidget(RepaintBoundary(key: _frame, child: around == null ? app : around(app)));
  await tester.pumpAndSettle();
  final opener = open;
  if (opener != null) {
    unawaited(opener(pageContext));
    await tester.pumpAndSettle();
  }
  await _precache(tester);
}

Future<void> _precache(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pumpAndSettle();
}

/// The frame at the reference density (1080 px wide), so the file can be laid over a capture.
Future<ui.Image> shot(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_frame));
  late ui.Image image;
  await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
  return image;
}

/// 16 dp of grey between two specimens of a strip.
const _gap = SizedBox(height: 16, child: ColoredBox(color: Color(0xFFBDBDBD)));

/// The invented group the bell and share sheets are drawn for (the samples' own name ends "(preview)").
const _demoName = 'Pune Site Heads';

/// A screen's top as a strip: the status bar (24 dp) and [toolbar], then [under] with the toolbar's shadow over it.
Widget _screenTop(Widget toolbar, Widget under) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(padding: const EdgeInsets.only(top: LiLook.statusBar)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [toolbar, LiToolbarShadow.over(under)],
    ),
  ),
);

LiToolbar _groupsToolbar() => LiToolbar(
  title: 'Groups',
  actions: [LiToolbarAction(label: 'Create', semanticLabel: 'Create a new group', onTap: () {})],
);

/// The Groups page's tabs under its toolbar (its shadow falls on them), then [rest].
Widget _tabsUnder(int index, Widget rest) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    LiTabRow(tabs: const ['My groups', 'Requested', 'Discover'], index: index, onTap: (_) {}),
    rest,
  ],
);

/// The Groups page with nobody's groups (g02): the toolbar, the tabs under its shadow, LinkedIn's empty state in the
/// white page, the window's #F4F2EE in the gesture area.
class _EmptyGroupsPage extends StatelessWidget {
  const _EmptyGroupsPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: LiLook.window,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _groupsToolbar(),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
            child: LiToolbarShadow.over(
              ColoredBox(
                color: LiLook.white,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LiTabRow(tabs: const ['My groups', 'Requested', 'Discover'], index: 0, onTap: (_) {}),
                    Expanded(
                      child: LiEmptyState(
                        art: GroupArtKind.members,
                        title: 'Discover groups',
                        body: 'Discover trusted groups that share and support your goals.',
                        action: LiGroupPill(
                          label: 'Discover',
                          look: LiPillLook.primary,
                          width: LiLook.groupEmptyPillWidth,
                          onTap: () {},
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A stand-in for the group page's search look-alike (the page builder's own, GROUPS.md §2.2.2), drawn here only to
/// show the toolbar's group placement: the magnifier at x 76.2, the dark words at x 101 on a 53.7 dp baseline, the
/// #666666 underline from x 72 to 403.4 at 67.4.
class _FieldStandIn extends StatelessWidget {
  const _FieldStandIn();

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned(
        left: 76.2 - LiLook.groupToolbar,
        top: 35.4 - LiLook.statusBar,
        width: 24,
        height: 24,
        child: OverflowBox(
          maxWidth: LiLook.groupSearchGlyph,
          maxHeight: LiLook.groupSearchGlyph,
          child: LiIcon(LiGlyph.search, size: LiLook.groupSearchGlyph, color: LiLook.secondary),
        ),
      ),
      Positioned(
        left: 101.0 - LiLook.groupToolbar,
        right: 8,
        top: 0,
        child: Baseline(
          baseline: 53.7 - LiLook.statusBar,
          baselineType: TextBaseline.alphabetic,
          child: Text(
            'Search for posts in Pune Site Heads',
            style: LiType.groupField,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      const Positioned(
        left: 72 - LiLook.groupToolbar,
        right: 411.43 - 403.4,
        top: 67.4 - LiLook.statusBar,
        height: LiLook.hairline,
        child: ColoredBox(color: LiLook.secondary),
      ),
    ],
  );
}

/// Every glyph the group screens draw, at its size and ink there (GROUPS.md §6.3): the 15 new ones, then the
/// toolbar's (its back is LinkedIn's toolbar arrow, the 16th) and the lists' reused ones.
final _groupGlyphs = <(LiGlyph, double, Color)>[
  (LiGlyph.groupPeople, 16, LiLook.icon),
  (LiGlyph.groupPeople, 24, LiLook.secondary),
  (LiGlyph.groupPeople, 16, LiLook.slate),
  (LiGlyph.pin, 24, LiLook.secondary),
  (LiGlyph.starFilled, 16, LiLook.slate),
  (LiGlyph.info, 24, LiLook.icon),
  (LiGlyph.info, 24, LiLook.secondary),
  (LiGlyph.infoFilled, 16, LiLook.slate),
  (LiGlyph.bellRinging, 24, LiLook.icon),
  (LiGlyph.bellOff, 24, LiLook.icon),
  (LiGlyph.chevronRight, 24, LiLook.icon),
  (LiGlyph.chevronDown, 24, LiLook.blue),
  (LiGlyph.forward, 24, LiLook.icon),
  (LiGlyph.settings, 24, LiLook.icon),
  (LiGlyph.leave, 24, LiLook.icon),
  (LiGlyph.filters, 24, LiLook.icon),
  (LiGlyph.lock, 11, LiLook.secondary),
  (LiGlyph.pencil, 16, LiLook.blue),
  (LiGlyph.toolbarBack, 24, LiLook.secondary),
  (LiGlyph.close, LiLook.groupCloseGlyph, LiLook.secondary),
  (LiGlyph.close, LiLook.groupFormCloseGlyph, LiLook.secondary),
  (LiGlyph.search, LiLook.groupSearchGlyph, LiLook.secondary),
  (LiGlyph.bell, 24, LiLook.icon),
  (LiGlyph.more, 16, LiLook.icon),
  (LiGlyph.moreHorizontal, 16, LiLook.icon),
  (LiGlyph.send, 16, LiLook.icon),
  (LiGlyph.arrowRight, 16, LiLook.blue),
  (LiGlyph.clock, 16, LiLook.icon),
  (LiGlyph.check, 16, LiLook.icon),
  (LiGlyph.plus, 16, LiLook.blue),
  (LiGlyph.globe, LiLook.groupAudienceGlyph * 16 / 13.71, LiLook.secondary),
  (LiGlyph.edit, 24, LiLook.white),
];

/// One glyph inside a hairline square showing its box (on blue for a white one), its name and size under it.
class _GlyphCell extends StatelessWidget {
  const _GlyphCell({required this.glyph, required this.size, required this.colour});

  final LiGlyph glyph;
  final double size;
  final Color colour;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 95,
    height: 48,
    child: Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colour == LiLook.white ? LiLook.blue : null,
            border: Border.all(color: LiLook.divider, width: LiLook.refPx),
          ),
          child: LiIcon(glyph, size: size, color: colour),
        ),
        const Spacer(),
        Text('${glyph.name} ${size.toStringAsFixed(size % 1 == 0 ? 0 : 1)}', style: LiType.navLabel, maxLines: 1),
      ],
    ),
  );
}
