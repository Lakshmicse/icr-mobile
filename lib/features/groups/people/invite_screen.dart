import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../timeline/data/timeline_models.dart' show groupedNumber;
import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_scope.dart';
import '../manage/manage_kit.dart' show ClosesWhenGroupDeleted;
import 'invite_picker_controller.dart';
import 'people_filters.dart';
import 'person_row.dart';

/// Invite people (GROUPS.md §2.12), opened only from places gated on `viewer.canInvite`: a full page over the one it
/// was opened from, closed by its X or once every ticked invitation went out.
Future<void> openGroupInvite(BuildContext context, GroupDetail group) =>
    GroupsScope.push<void>(context, (_) => GroupInviteScreen(group: group), fullscreenDialog: true);

/// LinkedIn's "Invite connections" (LI-MEM §7, m09) with ICR's words and candidates (decision 51; WEB §12): an 80 dp
/// bar (the X, "Invite people", "Invite" grey until someone is ticked), the search by name with the filters button,
/// the lines that apply (how many are ticked, a member's approval note, the 50 limit), then the people the reader may
/// invite, connections first, 20 a page, each row ticked by a tap. "Invite" sends one invitation per ticked person, in
/// the list's order; the page closes only when every one went out, else it names the failures together.
class GroupInviteScreen extends StatefulWidget {
  const GroupInviteScreen({super.key, required this.group});

  final GroupDetail group;

  @override
  State<GroupInviteScreen> createState() => _GroupInviteScreenState();
}

class _GroupInviteScreenState extends State<GroupInviteScreen> with ClosesWhenGroupDeleted {
  late final InvitePickerController _picker = InvitePickerController(context.read<GroupsController>(), widget.group);

  @override
  String get groupSlug => widget.group.slug;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _typing;

  /// The search waits this long after the last key.
  static const typingPause = Duration(milliseconds: 300);

  /// The next page is asked when the list is this close to its end.
  static const nearEnd = 600.0;

  /// LinkedIn's invite order of the filters (m09; the website's `INVITE_FILTERS`).
  static const filterOrder = [
    GroupPeopleFilter.location,
    GroupPeopleFilter.company,
    GroupPeopleFilter.school,
    GroupPeopleFilter.industry,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_picker.start());
    });
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    _scroll.dispose();
    _picker.dispose();
    super.dispose();
  }

  void _typed(String words) {
    _typing?.cancel();
    _typing = Timer(typingPause, () => unawaited(_picker.setSearch(words)));
  }

  /// The filters button: the groups shell titled "Filters", one row per filter with how many of its values are
  /// ticked, each opening that filter's values.
  Future<void> _openFilters() async {
    final filter = await showGroupSheet<GroupPeopleFilter>(
      context,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const GroupSheetTitle('Filters'),
          const SizedBox(height: 8),
          for (final f in filterOrder)
            GroupSheetRow(
              key: ValueKey('invite-filter:${f.key}'),
              label: f.label,
              trailing: _picker.valuesOf(f).isEmpty
                  ? null
                  : Text(groupedNumber(_picker.valuesOf(f).length), style: LiType.countBadge),
              onTap: () => Navigator.of(sheet).pop(f),
            ),
        ],
      ),
    );
    if (filter == null || !mounted) return;
    final picked = await showGroupFilterSheet(
      context,
      filter: filter,
      source: _picker,
      chosen: _picker.valuesOf(filter),
    );
    if (picked == null || !mounted) return;
    await _picker.setFilter(filter, picked);
  }

  Future<void> _send() async {
    final result = await _picker.send();
    if (!mounted) return;
    final sent = result.sent;
    final words = sent == 1 ? 'Invitation sent to 1 person.' : 'Invitations sent to ${groupedNumber(sent)} people.';
    if (result.allSent && sent > 0) {
      showGroupToast(context, words);
      _close();
      return;
    }
    if (sent > 0) showGroupToast(context, words);
  }

  /// Closes this page, even under a sheet opened while the invitations went out.
  void _close() {
    final route = ModalRoute.of(context);
    if (route == null) return;
    final navigator = Navigator.of(context);
    if (route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  bool _nearEnd(ScrollNotification note) {
    if (note.metrics.axis == Axis.vertical && note.metrics.extentAfter < nearEnd) unawaited(_picker.loadMore());
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // The group was deleted from Manage: every page of it closes once it is on top (GROUPS.md §2.13).
    closeIfDeleted(context);
    return _page();
  }

  Widget _page() => ListenableBuilder(
    listenable: _picker,
    builder: (context, _) => Scaffold(
      key: const ValueKey('invite-page'),
      backgroundColor: LiLook.window,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _InviteBar(
            sending: _picker.sending,
            ready: _picker.selectedCount > 0,
            onClose: () => Navigator.of(context).maybePop(),
            onInvite: () => unawaited(_send()),
          ),
          Expanded(
            child: LiToolbarShadow.over(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SearchRow(
                    controller: _search,
                    onChanged: _typed,
                    applied: _picker.filtersApplied,
                    onFilters: () => unawaited(_openFilters()),
                  ),
                  ..._lines(),
                  Expanded(child: _list()),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// The lines under the search, each only when it applies (12/400 #666666 at x 16, 8 dp of padding).
  List<Widget> _lines() {
    final count = _picker.selectedCount;
    final note = _picker.manages
        ? null
        : switch (widget.group.joinApproval) {
            GroupJoinApproval.admin => 'People you invite join once a manager approves.',
            GroupJoinApproval.criteria =>
              "People you invite who do not meet this group's join rules join once a manager approves.",
            GroupJoinApproval.anyone => null,
          };
    return [
      if (count > 0)
        _Line(
          key: const ValueKey('invite-selected'),
          trailing: Semantics(
            container: true,
            button: true,
            label: 'Unselect all',
            onTap: _picker.sending ? null : _picker.unselectAll,
            excludeSemantics: true,
            child: InkWell(
              key: const ValueKey('invite-unselect-all'),
              onTap: _picker.sending ? null : _picker.unselectAll,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text('Unselect all', style: LiType.searchAllLink),
              ),
            ),
          ),
          child: Text('${groupedNumber(count)} selected', style: LiType.formOptionHint),
        ),
      if (note != null)
        _Line(
          key: const ValueKey('invite-approval-note'),
          child: Text(note, style: LiType.formOptionHint),
        ),
      if (_picker.full)
        _Line(
          key: const ValueKey('invite-limit'),
          child: Text(
            'You can invite up to ${InvitePickerController.batchMax} people at a time.',
            style: LiType.formOptionHint,
          ),
        ),
    ];
  }

  Widget _list() {
    if (!_picker.loadedOnce) {
      final error = _picker.error;
      if (error != null && !_picker.loading) {
        return _WhiteArea(
          child: _Failure(message: error, onRetry: () => unawaited(_picker.refresh())),
        );
      }
      return const _WhiteArea(child: Center(child: LiSpinner()));
    }
    final people = _picker.candidates;
    final failures = _picker.failures;
    // Everyone held was let in before the next page came, and more wait (GROUPS.md §2.12): the controller reads on, so
    // the empty words would be false. A read that failed (a next page, or page 1 for new words or filters) says so,
    // with "Try again", under whatever the list holds: a list too short to scroll has no other way to ask again. Every
    // read clears the sentence as it starts, so it is never drawn beside a read on its way.
    final readingOn = _picker.drained;
    final failed = _picker.moreError;
    void retry() => unawaited(_picker.retryMore());
    if (people.isEmpty && failures.isEmpty && (readingOn || failed != null)) {
      return _WhiteArea(
        child: failed != null ? _Failure(message: failed, onRetry: retry) : const Center(child: LiSpinner()),
      );
    }
    if (people.isEmpty && failures.isEmpty) {
      final search = _picker.search;
      final title = search.isNotEmpty
          ? 'No one matches "$search".'
          : _picker.filtersApplied > 0
          ? 'No one matches these filters.'
          : 'There is no one else on ICR to invite yet.';
      return _WhiteArea(
        child: KeyedSubtree(
          key: const ValueKey('invite-empty'),
          child: LiEmptyState(art: GroupArtKind.invited, title: title),
        ),
      );
    }
    if (_picker.hasMore) {
      // A short first page cannot be scrolled: ask for the next one as soon as it is drawn.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients && _scroll.position.extentAfter < nearEnd) unawaited(_picker.loadMore());
      });
    }
    final rows = <Widget>[
      if (failures.isNotEmpty)
        KeyedSubtree(
          key: const ValueKey('invite-failures'),
          child: LiNoticeBlock([for (final (person, reason) in failures) '${person.name}: $reason'].join('\n')),
        ),
      for (final c in people) _row(c),
      if (failed != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: _Failure(message: failed, onRetry: retry),
        )
      else if (_picker.loadingMore || readingOn)
        const SizedBox(height: 48, child: Center(child: LiSpinner())),
    ];
    return NotificationListener<ScrollNotification>(
      onNotification: _nearEnd,
      child: ListView.builder(
        key: const ValueKey('invite-list'),
        controller: _scroll,
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        itemCount: rows.length,
        itemBuilder: (context, i) => rows[i],
      ),
    );
  }

  Widget _row(GroupInviteCandidate c) {
    final invited = InvitePickerController.invitedAlready(c);
    final ticked = invited || _picker.isSelected(c.id);
    final dimmed = _picker.dimmed(c);
    final can = _picker.canToggle(c);
    final standing = switch (c.standing) {
      GroupInviteStanding.invited => 'Invited',
      GroupInviteStanding.requested => 'Asked to join',
      GroupInviteStanding.none => null,
    };
    return GroupPersonRow(
      key: ValueKey('invite-row:${c.id}'),
      name: c.name,
      photo: c.avatar,
      line: c.line,
      degree: c.connected ? '1st' : null,
      standing: standing,
      end: Padding(
        padding: const EdgeInsets.only(top: (GroupPersonRow.nameView - LiLook.groupCheckbox) / 2),
        child: KeyedSubtree(
          key: ValueKey('invite-check:${c.id}'),
          // Ticked and inert rows keep LinkedIn's green: the row's 60 % says they cannot change. An unticked row
          // the 50 limit stops is drawn as a form's disabled box.
          child: LiCheckbox(value: ticked, enabled: !(_picker.full && !ticked && !dimmed)),
        ),
      ),
      endInset: GroupPersonRow.checkInset,
      semanticLabel: [c.name, if (c.connected) '1st', ?c.line, ?standing].join(', '),
      semanticChecked: ticked,
      onTap: can ? () => _picker.toggle(c) : null,
      dimmed: dimmed,
    );
  }
}

/// The invite page's bar (LI-MEM §7): 80 dp under the status bar with its controls in its lower 56: the X (15.6 dp
/// of #666666 ink) centred at (28, 76), "Invite people" 20.4/500 #191919 at x 72, its "I" inking over rows 182-219 px
/// as on m09 (drawn on a 220 px, 83.8 dp, baseline), and "Invite" 16/500 at the right, its ink ending at x 395.0 on a
/// 81.9 dp baseline: #8D8D8D (inert) until someone is ticked,
/// #0A66C2 then, "Inviting…" (inert) while the invitations go out.
class _InviteBar extends StatelessWidget {
  const _InviteBar({required this.sending, required this.ready, required this.onClose, required this.onInvite});

  final bool sending;
  final bool ready;
  final VoidCallback onClose;
  final VoidCallback onInvite;

  /// The controls' row starts 24 dp down the bar.
  static const _controlsTop = LiLook.groupInviteBar - LiLook.groupToolbar;

  /// The title's and the action's baselines under the bar's top, set so their ink lands where m09's does (ending at
  /// 84.2 and 81.9 dp).
  /// (220 px: SkParagraph draws the words on their ascent rounded to a whole dp; 18.6 dp rounds up 0.4 dp at 20 sp,
  /// 19.0 dp under 0.1 dp at 20.4 sp, so the baseline that kept the ink on m09's foot at 20 sp is 1 px higher now.)
  static const _titleBaseline = 220 * LiLook.refPx - LiLook.statusBar;
  static const _actionBaseline = 81.9 - LiLook.statusBar;

  /// The action's words end this far from the right edge, so its ink ends at x 395.0 as m09's does.
  static const _actionRight = 16.2;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final active = ready && !sending;
    final style = active ? LiType.inviteAction : LiType.inviteActionOff;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Material(
        color: LiLook.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: top),
            SizedBox(
              height: LiLook.groupInviteBar,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: _controlsTop,
                    width: LiLook.groupToolbar,
                    height: LiLook.groupToolbar,
                    child: Semantics(
                      container: true,
                      button: true,
                      label: 'Close',
                      onTap: onClose,
                      excludeSemantics: true,
                      child: InkResponse(
                        key: const ValueKey('invite-close'),
                        onTap: onClose,
                        radius: 24,
                        child: const Center(
                          child: LiIcon(LiGlyph.close, size: LiLook.groupCloseGlyph, color: LiLook.secondary),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: LiLook.groupToolbarTitleLeft,
                    right: 120,
                    top: 0,
                    child: Baseline(
                      baseline: _titleBaseline,
                      baselineType: TextBaseline.alphabetic,
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Invite people',
                          style: LiType.toolbarTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: _controlsTop + 4,
                    height: 48,
                    child: Semantics(
                      container: true,
                      button: true,
                      enabled: active,
                      label: sending ? 'Inviting…' : 'Invite',
                      onTap: active ? onInvite : null,
                      excludeSemantics: true,
                      child: InkWell(
                        key: const ValueKey('invite-send'),
                        onTap: active ? onInvite : null,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 16, right: _actionRight),
                          child: Baseline(
                            baseline: _actionBaseline - _controlsTop - 4,
                            baselineType: TextBaseline.alphabetic,
                            child: Text(sending ? 'Inviting…' : 'Invite', style: style, maxLines: 1),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The search row (LI-MEM §7: 104-152 dp): a field with no border, "Search by name" 18/400 #666666 at x 16.8 on a
/// 31.2 dp baseline (the words 18/400 #191919); the filters button, a 48 dp box centred at x 379.4 (`LiGlyph.filters`,
/// 17.9 x 16.4 dp of #404040 ink, LinkedIn's two sliders), with a 12/600 #0A66C2 count at the glyph's top right while
/// filters are set; then a full-width 1 dp #E8E8E8 line.
class _SearchRow extends StatelessWidget {
  const _SearchRow({required this.controller, required this.onChanged, required this.applied, required this.onFilters});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final int applied;
  final VoidCallback onFilters;

  static const _row = 48.0;

  /// The hint's baseline under the row's top (m09: its ink ends at 135.2 dp, a pixel under the baseline) and its
  /// box's left (its ink starts at x 16.8, the "S"'s side bearing before it).
  static const _baseline = 81 * LiLook.refPx;
  static const _hintLeft = 42 * LiLook.refPx;

  /// The filters button's 48 dp box ends this far from the right edge (its glyph centred at x 379.4).
  static const _buttonRight = 411.43 - LiLook.groupMessageCentreX - 24;

  static final _countStyle = LiType.personMeta.copyWith(fontWeight: FontWeight.w600, color: LiLook.blue);

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final (ascent, _) = lineMetrics(LiType.inviteField, scaler);
    return Material(
      color: LiLook.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _row,
            child: Stack(
              children: [
                Positioned(
                  left: _hintLeft,
                  right: _buttonRight + 48 + 8,
                  top: math.max(0, _baseline - ascent),
                  child: TextField(
                    key: const ValueKey('invite-search'),
                    controller: controller,
                    style: LiType.inviteField,
                    cursorColor: LiLook.blue,
                    cursorWidth: 2,
                    maxLines: 1,
                    textInputAction: TextInputAction.search,
                    onChanged: onChanged,
                    decoration: InputDecoration.collapsed(hintText: 'Search by name', hintStyle: LiType.inviteHint),
                  ),
                ),
                Positioned(
                  right: _buttonRight,
                  top: 0,
                  width: 48,
                  height: 48,
                  child: Semantics(
                    container: true,
                    button: true,
                    label: 'Invitee Suggestions Filters, $applied filters applied',
                    onTap: onFilters,
                    excludeSemantics: true,
                    child: InkResponse(
                      key: const ValueKey('invite-filters'),
                      onTap: onFilters,
                      radius: 24,
                      child: Stack(
                        children: [
                          const Center(child: LiIcon(LiGlyph.filters)),
                          if (applied > 0)
                            Positioned(left: 34, top: 2, child: Text(groupedNumber(applied), style: _countStyle)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const LiDivider(),
        ],
      ),
    );
  }
}

/// A line under the search: 16 dp in, 8 dp above and below, on white; [trailing] at its right.
class _Line extends StatelessWidget {
  const _Line({super.key, required this.child, this.trailing});

  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: LiLook.white,
    child: Padding(
      padding: EdgeInsets.fromLTRB(16, trailing == null ? 8 : 4, trailing == null ? 16 : 12, trailing == null ? 8 : 4),
      child: Row(
        children: [
          Expanded(child: child),
          ?trailing,
        ],
      ),
    ),
  );
}

/// A read that failed: the API's sentence 14/400 #666666 centred and "Try again" under it (page 1 on its own, or under
/// the people held: a next page, or page 1 for new words or filters).
class _Failure extends StatelessWidget {
  const _Failure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        key: const ValueKey('invite-error'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, style: LiType.emptyBody, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          LiGroupPill(
            key: const ValueKey('invite-retry'),
            label: 'Try again',
            look: LiPillLook.primary,
            onTap: onRetry,
          ),
        ],
      ),
    ),
  );
}

/// A state of the list drawn on white down to the gesture area, where the window shows.
class _WhiteArea extends StatelessWidget {
  const _WhiteArea({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
    child: ColoredBox(
      color: LiLook.white,
      child: SizedBox.expand(child: child),
    ),
  );
}
