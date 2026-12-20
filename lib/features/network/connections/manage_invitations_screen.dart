// The Invitation manager, measured on LinkedIn's captures n19 (Received, nothing waiting) and n20 (Sent, nothing sent)
// of 15 Dec 2026 and their view dumps: 1080 x 2400 px, 2.625 px per dp, a 24 dp (63 px) status bar. "px" is a capture
// pixel; screen y counts from the top of the capture.
//
// * Toolbar: LinkedIn's group toolbar (`LiToolbar`): 56 dp under the status bar, white; the back arrow's 24 dp box at
//   (16.4, 40.4) dp, its centre 28.4 dp in and 28.4 dp under the bar's top; the bar's shadow a 17 px ramp from #E4E4E4
//   at 210 px (80.0 dp) to white at 227 px (`LiToolbarShadow`, drawn over the tabs' top).
// * Title "Invitation Manager" (LinkedIn's capitals; sentence case here, D6): its box at x 72.4 dp; ink 438 px wide,
//   capitals 38 px tall, #666666 (not the Groups titles' #191919). Roboto Medium at 20 sp is 436 px wide, at 20.4 sp
//   444 px; capitals 38 px tall are the 20.4 sp of `LiType.toolbarTitle` (the device check of 4 Dec found LinkedIn's
//   toolbar titles 2 % over a 20 sp Roboto). Its foot (the last row of ink) at 153 px: baseline 154 px, 91 px under
//   the bar's top (63 px), three px higher than a Groups title's 94 px. Drawn by `MnToolbarTitle`, which the
//   Connections page shares (n02's title is the same grey on the same baseline). Here it runs up to the gear's box
//   (`besideActions`), and is drawn smaller only where it would not fit whole (a 320 dp phone with large text).
// * Gear (`_GearButton`): the website's "Notification settings" gear (`InvitationsPanel`, beside its title), drawn at
//   the toolbar's right in a 48 dp box, the settings glyph 24 dp in #404040. n19 has a gear too ("Invitation
//   settings", a 48 dp box at [954,211][1080,336] px), at the right of the tabs row rather than in the toolbar.
// * Tabs (`MnTabs`, the kit's numbers): the row 80.4 to 128 dp; "Received" at x 11.8 dp in a tab at least 236 px wide,
//   #01754F over a 5 px underline when chosen, #404040 over the 3 px #E0E0E0 track when not; a 3 px #E8E8E8 hairline at
//   128 dp. n19's "Focused 0" chip is not drawn: ICR has no such filter (D6).
// * Empty (`MnEmptyState`, measured on n20): the picture 117 px under the tabs, "No sent invitations" 24 sp 600.
// * Under "No new invitations" (n19): the title's baseline at 1018 px, then 68 px down a band of 21 px (8 dp) of
//   #F4F2EE (`LiLook.window`) from 1086 px; then "Suggestions for you": LinkedIn's 18 sp (Roboto Medium 419 px against
//   421 px of ink), drawn at the kit's `MnType.sectionTitle` (16 sp 600 since 20 Dec 2026, the owner's), #1A1A1A, at
//   x 16.4 dp (43 px), its baseline 85 px under the band's foot (1107 px; its flat letters end on 1191 px), in a block
//   120 px tall (the first row's photo at 1259 px, 12.4 dp under the row's top).
// * Rows (`MnPersonRow`, the kit's numbers): photo 72 dp at x 16, words at x 100.2 dp, a row every 96.8 dp; n19's
//   suggestion rows have no hairline between them; the invitations keep the website's hairlines. Connect 75.4 x 32 dp
//   at x 320 dp ("Invite <name> to connect").

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/util/links.dart';
import '../../../core/util/screen_trail.dart';
import '../../messaging/messaging_launcher.dart';
import '../../notifications/notification_router.dart';
import '../../notifications/notification_seen.dart';
import '../../notifications/notifications_controller.dart' show NotificationsTab;
import '../../notifications/notifications_screen.dart' show openNotifications;
import '../../notifications/unread_counts.dart';
import '../../shell/app_shell.dart';
import '../../timeline/look/li_group_art.dart' show GroupArtKind, GroupIllustration;
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../my_network/look/mn_kit.dart';
import '../my_network/mn_toolbar_title.dart';
import '../my_network/my_network_controller.dart' show MnTileState;
import '../my_network/my_network_words.dart';
import 'connection_models.dart';
import 'connection_words.dart';
import 'connections_repository.dart';
import 'invitations_controller.dart';
import 'widgets/invitation_row.dart';

/// The website page this screen stands for (`/network?tab=invitations`, `&direction=sent`, `&focus=<id>`).
String manageInvitationsPath({InvitationDirection direction = InvitationDirection.received, String? focusId}) {
  final query = [
    'tab=invitations',
    if (direction == InvitationDirection.sent) 'direction=sent',
    if (focusId != null) 'focus=${Uri.encodeQueryComponent(focusId)}',
  ];
  return '/network?${query.join('&')}';
}

/// The Invitation manager as a pushed route, standing for its website page.
Widget manageInvitationsRoute(
  BuildContext context, {
  InvitationDirection direction = InvitationDirection.received,
  String? focusId,
}) => SitePlace(
  path: manageInvitationsPath(direction: direction, focusId: focusId),
  child: ManageInvitationsScreen(direction: direction, focusId: focusId),
);

/// Opens the Invitation manager; [focusId] is the invitation a notification named, which the list opens on.
Future<void> openManageInvitations(
  BuildContext context, {
  InvitationDirection direction = InvitationDirection.received,
  String? focusId,
}) => AppShell.push<void>(context, (c) => manageInvitationsRoute(c, direction: direction, focusId: focusId));

/// LinkedIn's Invitation manager (n19, n20; NETWORK.md D6) over the website's Manage invitations
/// (`InvitationsPanel`): the toolbar titled "Invitation manager" with the website's gear at its right, which opens the
/// notification settings ([onSettings]), LinkedIn's Received | Sent tabs (no chip), and the list a page at a time. A
/// received row is answered with LinkedIn's circled Ignore and Accept (an accepted one stays, saying so, with
/// Message); a sent one is withdrawn after a question. The next 20 are read as the list nears its end, and a next page
/// that fails says so with Try again; each tab keeps its list once read. A notification's invitation ([focusId]) is
/// brought into view in LinkedIn's unread tint, the list reading on a few pages when the first does not hold it, and
/// its notice is read. Under Received, once its list has ended, "Suggestions for you" (LinkedIn's n19, the website's
/// `SuggestionsForYou`): up to 20 people, each with a Connect that sends at once.
///
/// Accept and Ignore move the My Network tab's badge and its preview at once: the repository tells `NetworkEvents`,
/// which they hear. The list is read again when the bell's count changes, as the website's follows the bell.
///
/// Keys: `invitations.settings`, `invitations.received`, `invitations.sent`, `invitations.list.<received|sent>`, the
/// rows' (`InvitationRow`), `invitations.suggestions`, `invitations.suggestion.<userId>` and the kit's `mn-empty`,
/// `mn-error`, `mn-error-retry`, `mn-loading`.
class ManageInvitationsScreen extends StatefulWidget {
  const ManageInvitationsScreen({
    super.key,
    this.repository,
    this.direction = InvitationDirection.received,
    this.focusId,
    this.onBack,
    this.onOpenMember,
    this.onSettings,
    this.onMessage,
    this.markSeen,
    this.now,
    this.withSuggestions = true,
  });

  /// The source; the app's (`connectionsRepositoryOf`) when none is given.
  final ConnectionsRepository? repository;
  final InvitationDirection direction;
  final String? focusId;
  final VoidCallback? onBack;

  /// Opens a member's page by their slug or id; the website's `/members/<x>` when none is given.
  final ValueChanged<String>? onOpenMember;

  /// The gear; the notifications' Preferences tab when none is given.
  final VoidCallback? onSettings;

  /// Message on an accepted row, by the member's account id; the app's conversation with them when none is given.
  final ValueChanged<String>? onMessage;

  /// Reads the notices about the focused invitation; `PATCH /notifications/seen` when none is given.
  final ValueChanged<String>? markSeen;
  final DateTime? now;

  /// "Suggestions for you" under Received (LinkedIn's and the website's).
  final bool withSuggestions;

  @override
  State<ManageInvitationsScreen> createState() => _ManageInvitationsScreenState();
}

class _ManageInvitationsScreenState extends State<ManageInvitationsScreen> {
  InvitationsController? _c;
  UnreadCounts? _counts;
  final _focusKey = GlobalKey();
  final _scroll = ScrollController();
  bool _focusShown = false;
  bool _chasingFocus = false;

  /// How many frames the list may be moved towards the focused row before it gives up.
  static const _focusTries = 40;

  /// How many more received pages the list reads by itself to find a notification's invitation that the pages read so
  /// far do not hold (newer invitations came after it). Past them the invitation is taken to be gone (answered, or
  /// withdrawn by its sender) and nothing more is read for it, since every page read is read again when the bell's
  /// count changes ([InvitationsController.refresh]). The reader's own scrolling still reads on.
  static const _focusPagesMax = 5;

  /// The pages read so far to find the focused invitation.
  int _focusPagesRead = 0;

  /// How near the end of the list the next page is read, in dp.
  static const _moreWithin = 600.0;

  @override
  void initState() {
    super.initState();
    final repository = widget.repository ?? connectionsRepositoryOf(context);
    if (repository != null) {
      _c = InvitationsController(
        repository: repository,
        direction: widget.direction,
        withSuggestions: widget.withSuggestions,
      )..addListener(_bringFocusIntoView);
      unawaited(_c!.load());
    }
    _counts = UnreadCounts.current?..addListener(_bellChanged);
    final focus = widget.focusId;
    if (focus != null) {
      final markSeen = widget.markSeen ?? (id) => unawaited(markNotificationsSeen(context, 'network', id));
      markSeen(focus);
    }
  }

  @override
  void dispose() {
    _counts?.removeListener(_bellChanged);
    _c?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _bellChanged() => unawaited(_c?.refresh());

  void _bringFocusIntoView() {
    final c = _c;
    if (_focusShown || _chasingFocus || widget.focusId == null || c == null || c.loading) return;
    if (c.direction != InvitationDirection.received) return;
    if (!c.rows.any((r) => r.id == widget.focusId)) {
      // Not on the pages read so far: the next received page, then this is asked again when it lands. The website
      // scrolls only to a row already loaded; the app reads on, up to [_focusPagesMax] pages.
      if (c.hasNext && !c.loadingMore && !c.moreFailed && _focusPagesRead < _focusPagesMax) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _readOnForFocus(c));
      }
      return;
    }
    _chasingFocus = true;
    _chaseFocus(_focusTries);
  }

  /// The next received page for the focused invitation, unless the list moved on meanwhile: Sent opened, the row
  /// shown, a page on its way or failed (a failed one waits for the reader, as [InvitationsController.loadMore] says).
  void _readOnForFocus(InvitationsController c) {
    if (!mounted || _focusShown || c.direction != InvitationDirection.received) return;
    if (!c.hasNext || c.loading || c.loadingMore || c.moreFailed || _focusPagesRead >= _focusPagesMax) return;
    _focusPagesRead++;
    unawaited(c.loadMore());
  }

  /// The list builds only the rows near the screen, so a focused row further down page 1 does not exist yet: the list
  /// is moved down a screen at a time until it does, then the row is brought into view (`useScrollToFocus` scrolls to
  /// any row already loaded). Done only once it is shown.
  void _chaseFocus(int triesLeft) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = _c;
      final target = _focusKey.currentContext;
      if (target != null && target.mounted) {
        _focusShown = true;
        _chasingFocus = false;
        unawaited(Scrollable.ensureVisible(target, alignment: 0.2, duration: const Duration(milliseconds: 250)));
        return;
      }
      final stillThere =
          c != null && c.direction == InvitationDirection.received && c.rows.any((r) => r.id == widget.focusId);
      if (!stillThere) {
        // Sent is open, or the row went: tried again when it is back.
        _chasingFocus = false;
        return;
      }
      if (triesLeft <= 0) return _gaveUpOnFocus();
      if (_scroll.hasClients) {
        final position = _scroll.position;
        // At the end and still not built: it is not in the list after all.
        if (position.pixels >= position.maxScrollExtent) return _gaveUpOnFocus();
        _scroll.jumpTo(math.min(position.pixels + position.viewportDimension * 0.8, position.maxScrollExtent));
      }
      WidgetsBinding.instance.scheduleFrame();
      _chaseFocus(triesLeft - 1);
    });
  }

  /// Tried and not found: the list is left where the reader has it, and not moved again on a later read.
  void _gaveUpOnFocus() {
    _chasingFocus = false;
    _focusShown = true;
  }

  void _say(String? text) {
    if (text != null && mounted) showGroupToast(context, text);
  }

  void _openMember(ConnectionPerson person) {
    final open = widget.onOpenMember;
    if (open != null) return open(person.openKey);
    unawaited(openSitePage(context, '/members/${person.openKey}'));
  }

  void _message(ConnectionPerson person) {
    final send = widget.onMessage;
    if (send != null) return send(person.id);
    unawaited(MessagingLauncher.withPerson(context, person.id));
  }

  /// The gear: [ManageInvitationsScreen.onSettings], else Notifications on its Preferences tab, opened where the bell's
  /// counts are ([_withBell]), so a notice read there moves every bell.
  void _settings() {
    final open = widget.onSettings;
    if (open != null) return open();
    unawaited(openNotifications(_withBell(), tab: NotificationsTab.preferences));
  }

  /// This page's context when the bell's counts are above it, else the signed-in app's own (`NotificationRouter.home`,
  /// under the bell's host). The app pushes this page over itself, outside the host, so a list opened from the page's
  /// own context held no counts, and a notice read in it moved no bell until the next poll (until 18 Dec 2026).
  BuildContext _withBell() {
    for (final c in [context, NotificationRouter.current?.home]) {
      if (c != null && c.mounted && Provider.of<UnreadCounts?>(c, listen: false) != null) return c;
    }
    return context;
  }

  Future<bool> _confirmWithdraw(String firstName) => showLiDialog(
    context,
    title: withdrawTitle,
    message: withdrawBody(firstName, NetworkLimits.reinviteDays),
    action: withdrawWord,
    cancel: cancelWord,
  );

  Future<void> _withdraw(ConnectionInvitation invitation) async {
    final c = _c;
    if (c == null) return;
    final yes = await _confirmWithdraw(invitation.person.first);
    if (!yes || !mounted) return;
    _say(await c.withdraw(invitation));
  }

  /// A suggestion's Pending: the same question; the website says nothing when it went through.
  Future<void> _withdrawSuggestion(MnSuggestion suggestion) async {
    final c = _c;
    if (c == null) return;
    final yes = await _confirmWithdraw(suggestion.person.first);
    if (!yes || !mounted) return;
    _say(await c.withdrawSuggestion(suggestion.id));
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      backgroundColor: LiLook.white,
      appBar: LiToolbar(
        middle: const MnToolbarTitle(mnInvitationManager, besideActions: true),
        onLeading: widget.onBack,
        actions: [_GearButton(onTap: _settings)],
      ),
      body: LiToolbarShadow.over(
        c == null
            ? const _Unavailable()
            : ListenableBuilder(
                listenable: c,
                builder: (context, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MnTabs(
                      labels: const [receivedTab, sentTab],
                      index: c.direction == InvitationDirection.received ? 0 : 1,
                      tabKeys: const [Key('invitations.received'), Key('invitations.sent')],
                      onTap: (i) =>
                          unawaited(c.setDirection(i == 0 ? InvitationDirection.received : InvitationDirection.sent)),
                    ),
                    Expanded(child: _list(c)),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _list(InvitationsController c) {
    if (c.loading) return ListView(children: const [MnLoadingRow(height: 120)]);
    if (c.failed) {
      return ListView(
        children: [
          MnErrorRow(message: couldNotLoadInvitations, retryLabel: tryAgainWord, onRetry: () => unawaited(c.load())),
        ],
      );
    }
    final rows = c.rows;
    final received = c.direction == InvitationDirection.received;
    // A notice's invitation is one received; the Sent tab tints nothing.
    final focus = received ? widget.focusId : null;
    final ended = !c.hasNext;
    final suggestions = received && ended ? c.suggestions : const <MnSuggestion>[];
    // The next page as the list nears its end, and at once when a page does not fill the screen. A next page that
    // failed waits for the reader's next drag (`retryMore`) or Try again, so a failing read is not repeated frame
    // after frame. Received's suggestions are read once its list has ended.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (received && ended) unawaited(c.loadSuggestions());
      if (c.hasNext && !c.moreFailed && _scroll.hasClients && _scroll.position.extentAfter < _moreWithin) {
        unawaited(c.loadMore());
      }
    });
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is ScrollStartNotification && n.dragDetails != null) c.retryMore();
        if (c.hasNext && n.metrics.extentAfter < _moreWithin) unawaited(c.loadMore());
        return false;
      },
      child: RefreshIndicator(
        color: LiLook.blue,
        onRefresh: c.refresh,
        child: ListView(
          key: Key('invitations.list.${c.direction.api}'),
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (rows.isEmpty) ...[
              MnEmptyState(
                title: received ? noNewInvitations : noSentInvitations,
                art: GroupIllustration(received ? GroupArtKind.requests : GroupArtKind.invited, size: MnLook.emptyArt),
              ),
              if (suggestions.isNotEmpty) const _AfterEmptyTitle(),
            ] else
              for (var i = 0; i < rows.length; i++)
                KeyedSubtree(
                  key: rows[i].id == focus ? _focusKey : null,
                  child: InvitationRow(
                    invitation: rows[i],
                    focused: rows[i].id == focus,
                    busy: c.isBusy(rows[i].id),
                    now: widget.now,
                    divider: i < rows.length - 1,
                    onOpen: () => _openMember(rows[i].person),
                    onAccept: () => unawaited(c.accept(rows[i]).then(_say)),
                    onIgnore: () => unawaited(c.ignore(rows[i]).then(_say)),
                    onWithdraw: () => unawaited(_withdraw(rows[i])),
                    onMessage: () => _message(rows[i].person),
                  ),
                ),
            if (c.loadingMore) const MnLoadingRow(),
            if (c.moreFailed && c.hasNext)
              MnErrorRow(
                message: couldNotLoadInvitations,
                retryLabel: tryAgainWord,
                onRetry: () {
                  c.retryMore();
                  unawaited(c.loadMore());
                },
              ),
            if (suggestions.isNotEmpty) ...[
              const MnBand(color: LiLook.window),
              const _SuggestionsTitle(),
              for (var i = 0; i < suggestions.length; i++)
                _suggestionRow(c, suggestions[i], last: i == suggestions.length - 1),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _suggestionRow(InvitationsController c, MnSuggestion s, {required bool last}) {
    final name = s.person.fullName;
    final busy = c.isSuggestionBusy(s.id);
    final pill = switch (c.tileStateOf(s.id)) {
      MnTileState.connect => MnPill(
        key: Key('invitations.suggestion.connect.${s.id}'),
        kind: MnPillKind.connect,
        semanticLabel: mnConnectName(name),
        busy: busy,
        onTap: () => unawaited(c.connect(s.id).then(_say)),
      ),
      MnTileState.pending => MnPill(
        key: Key('invitations.suggestion.pending.${s.id}'),
        kind: MnPillKind.pending,
        semanticLabel: mnPendingName(name),
        busy: busy,
        onTap: () => unawaited(_withdrawSuggestion(s)),
      ),
      MnTileState.connected => MnPill(
        key: Key('invitations.suggestion.connected.${s.id}'),
        kind: MnPillKind.connected,
        semanticLabel: MnSuggestionCard.pillSentence(MnPillKind.connected, name),
      ),
    };
    return MnPersonRow(
      key: Key('invitations.suggestion.${s.id}'),
      name: name,
      headline: s.line,
      // In words: no place mark sits beside a row's line, so a bare place name would read as the person's own.
      subLine: s.whyWords,
      photoUrl: s.person.avatarUrl,
      trailing: pill,
      onTap: () => _openMember(s.person),
      // LinkedIn's suggestion rows run with no hairline between them (n19).
      divider: false,
    );
  }
}

/// What lies between "No new invitations" and the band under it (n19): the band starts 68 px under the title's
/// baseline, the empty state ending where the title's line does.
class _AfterEmptyTitle extends StatelessWidget {
  const _AfterEmptyTitle();

  static const _bandBelowBaseline = 68 * LiLook.refPx;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final descent = _descentOf(MnType.emptyTitle, scaler);
    return SizedBox(height: math.max(0, _bandBelowBaseline - descent));
  }
}

/// "Suggestions for you" over the rows (n19): 16 sp 600 #1A1A1A (LinkedIn's 18 sp; owner, 20 Dec 2026), 16 dp in,
/// its baseline 85 px under the band, in a block 120 px tall (it grows with the reader's text size).
class _SuggestionsTitle extends StatelessWidget {
  const _SuggestionsTitle();

  static const _block = 120 * LiLook.refPx;
  static const _baseline = 85 * LiLook.refPx;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = MnType.sectionTitle;
    final size = style.fontSize ?? 16;
    final baseline = _baseline * scaler.scale(size) / size;
    final below = math.max(0.0, _block - _baseline - _descentOf(style, scaler));
    return Padding(
      key: const Key('invitations.suggestions'),
      padding: EdgeInsets.fromLTRB(MnLook.listSide, 0, MnLook.listSide, below),
      child: Baseline(
        baseline: baseline,
        baselineType: TextBaseline.alphabetic,
        child: Semantics(
          header: true,
          child: Text(mnSuggestionsForYou, style: style, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }
}

/// How far [style]'s line reaches below its baseline, as this host lays it out.
double _descentOf(TextStyle style, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: 'Hg', style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  final descent = painter.height - painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  painter.dispose();
  return descent;
}

/// The gear at the bar's right: the notification settings, as the website's gear on this page (`InvitationsPanel`).
/// The kit's cog, an outline with an open ring in the middle as n19's gear is (Material Symbols' settings glyph fills
/// it), in n19's #404040. Named in the website's words, and pressable by a screen reader too: its [Semantics] hides
/// the [InkResponse]'s own tap, so it carries the tap itself.
class _GearButton extends StatelessWidget {
  const _GearButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: 'Notification settings',
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      key: const Key('invitations.settings'),
      onTap: onTap,
      radius: 24,
      child: const SizedBox.square(
        dimension: 48,
        child: Center(child: LiIcon(LiGlyph.settings, size: 24, color: LiLook.icon)),
      ),
    ),
  );
}

/// No source to read (a screen shown with no API client): the sentence, nothing to retry.
class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(MnLook.listSide, 24, MnLook.listSide, 24),
    child: Text(couldNotLoadInvitations, style: MnType.error),
  );
}
