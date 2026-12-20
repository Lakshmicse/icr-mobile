import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'core/api/api_error.dart';
import 'features/messaging/messaging_launcher.dart';
import 'features/network/connections/connect_controller.dart' show ConnectController;
import 'features/network/connections/connection_models.dart';
import 'features/network/connections/connection_words.dart';
import 'features/network/connections/connections_repository.dart';
import 'features/network/connections/invite_sheet.dart';
import 'features/network/my_network/landing/my_network_screen.dart';
import 'features/network/my_network/look/mn_kit.dart'
    show MnCircleButton, MnCircleKind, MnLook, MnPill, MnPillKind, MnSuggestionCard;
import 'features/network/my_network/my_network_controller.dart';
import 'features/network/network_events.dart';
import 'features/notifications/unread_counts.dart';
import 'features/shell/app_shell.dart';
import 'features/shell/icr_bottom_nav.dart' show AppTab;
import 'features/timeline/look/li_group_kit.dart' show showGroupToast, showLiDialog;

/// How the signed-in app holds My Network (docs/network/NETWORK.md, D1, D11): one [MyNetworkController] per session,
/// the tab's screen, and the two moments the badge is read again besides sign-in and the app coming back (which the
/// controller hears itself): the tab coming on screen ([MyNetworkTabHost]) and a new notification arriving
/// ([MyNetworkNoticeHook]). `lib/app.dart` puts them together.

/// The session's controller, started: the summary (and with it the tab's badge) is read now, and again when the app
/// comes back (at most once a minute). Its source is the app's connections source ([connectionsRepositoryOf]: the
/// sample network in demo mode, D18, else the API through the session's client, always provided above it).
/// `_Home` is keyed on the member and the company, so a sign-out or a company switch disposes it (which stops it) and
/// the next session makes its own.
MyNetworkController startMyNetwork(BuildContext context) =>
    MyNetworkController(repository: connectionsRepositoryOf(context)!)..start();

/// The My Network tab: the landing, which the controller reads the first time the tab shows, and whose summary (the
/// badge) it reads again, at most once a minute, each time the tab comes back on screen (D11). The shell keeps the
/// tab alive while another shows (its stack), so what was read stays.
class MyNetworkTabHost extends StatefulWidget {
  const MyNetworkTabHost({super.key, this.child = const MyNetworkScreen()});

  /// The landing (a stand-in in tests).
  final Widget child;

  @override
  State<MyNetworkTabHost> createState() => _MyNetworkTabHostState();
}

class _MyNetworkTabHostState extends State<MyNetworkTabHost> {
  ValueListenable<AppTab?>? _shown;
  AppTab? _last;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = AppShell.shownTab(context);
    if (!identical(shown, _shown)) {
      _shown?.removeListener(_changed);
      _shown = shown?..addListener(_changed);
      _last = null;
      _changed();
    }
  }

  @override
  void dispose() {
    _shown?.removeListener(_changed);
    super.dispose();
  }

  /// Told the tab on screen (null while the drawer or Discover covers it): coming to My Network asks the controller,
  /// after this frame, since telling its listeners rebuilds widgets.
  void _changed() {
    final now = _shown?.value;
    final arrived = now == AppTab.network && _last != AppTab.network;
    _last = now;
    if (!arrived) return;
    _afterFrame(() {
      if (mounted) MyNetworkController.of(context)?.tabShown();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Reads My Network again when the bell's count of notices moves (D11): the count ([UnreadCounts], read every minute
/// and on resume) going up may be a new invitation, and going down may be one settled elsewhere (the API takes the
/// recipient's notice back when its sender withdraws it or it is answered on another device), so the badge and the
/// invitations are read again ([MyNetworkController.noteNetworkNotice]), as the website does on every
/// `notifications:changed`. The count cannot say which notice moved, so any change asks, notices read in the bell
/// included (one summary read, which is cheaper than reading the notices to find out). The counts' first answer at
/// sign-in or app start asks nothing ([UnreadCounts.hasRead]): the unread notices a session starts with are not new,
/// and the controller reads the summary at its start anyway. Sits above the shell, below the bell's host and the
/// session's controller.
class MyNetworkNoticeHook extends StatefulWidget {
  const MyNetworkNoticeHook({super.key, required this.child});

  final Widget child;

  @override
  State<MyNetworkNoticeHook> createState() => _MyNetworkNoticeHookState();
}

class _MyNetworkNoticeHookState extends State<MyNetworkNoticeHook> {
  UnreadCounts? _counts;

  /// The bell's count as last heard; null until the counts have answered once, whose answer is the baseline.
  int? _seen;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final counts = _countsOf(context);
    if (!identical(counts, _counts)) {
      _counts?.removeListener(_changed);
      _counts = counts?..addListener(_changed);
      _seen = counts != null && counts.hasRead ? counts.notifications : null;
    }
  }

  static UnreadCounts? _countsOf(BuildContext context) {
    try {
      return Provider.of<UnreadCounts>(context, listen: false);
    } on ProviderNotFoundException {
      return UnreadCounts.current;
    }
  }

  @override
  void dispose() {
    _counts?.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final counts = _counts;
    // Before the first answer the count is the 0 it starts at (a change then is the messages' count).
    if (counts == null || !counts.hasRead) return;
    final n = counts.notifications;
    final before = _seen;
    _seen = n;
    if (before != null && n != before) MyNetworkController.of(context)?.noteNetworkNotice();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A people-search result's network pill (NETWORK.md D3, D5), as LinkedIn's search draws one at the end of a row:
/// Connect (asks for a note first, [showInviteSheet]), Pending (asks before withdrawing), Ignore and Accept (they
/// invited the reader) or Message (a connection). Ignore and Accept are the invitation card's two circles, Ignore
/// first, as the website's search row has them (`ConnectButton.tsx`) and as My Network's invitations draw them. It
/// starts from the relation the search read, follows a change made anywhere else in the app through [NetworkEvents]
/// (D10), and keeps what it learnt on the result itself, so a row scrolled away and back says the same. A refusal
/// shows the API's sentence; a stale page (already invited, already connected, already answered) reads the relation
/// again and says nothing.
///
/// [host] is the context the search was opened from: Message opens the conversation from there, where the bell's
/// scope is in reach. Keys: `search.network.<id>` on the pill and on Accept, `search.network.ignore.<id>` on Ignore.
class MyNetworkSearchPill extends StatefulWidget {
  const MyNetworkSearchPill({
    super.key,
    required this.result,
    required this.repository,
    required this.host,
    this.toast = showGroupToast,
  });

  final MnPersonResult result;
  final ConnectionsRepository repository;
  final BuildContext host;

  /// Shows a step's sentence.
  final void Function(BuildContext context, String text) toast;

  @override
  State<MyNetworkSearchPill> createState() => _MyNetworkSearchPillState();
}

class _MyNetworkSearchPillState extends State<MyNetworkSearchPill> {
  /// What each result's pill learnt, held on the result the search read (a new search reads new results).
  static final _kept = Expando<MemberRelation>('myNetwork.search');

  late MemberRelation _relation;
  late final StreamSubscription<NetworkChange> _changes;
  bool _busy = false;

  ConnectionPerson get _person => widget.result.person;

  @override
  void initState() {
    super.initState();
    _relation = _kept[widget.result] ?? widget.result.relation;
    _changes = NetworkEvents.stream.listen(_onNetwork);
  }

  @override
  void didUpdateWidget(MyNetworkSearchPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A search read again hands the row a new result, read after any step taken here: it says where things stand.
    if (!identical(oldWidget.result, widget.result)) _relation = _kept[widget.result] ?? widget.result.relation;
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  void _set(MemberRelation next) {
    _kept[widget.result] = next;
    if (mounted) setState(() => _relation = next);
  }

  /// A change made elsewhere (the member's page opened from this row, the Invitation manager); this pill's own steps
  /// set the relation themselves.
  void _onNetwork(NetworkChange change) {
    if (_busy || change.userId != _person.id) return;
    final r = _relation;
    switch (change.kind) {
      case NetworkChangeKind.invited:
        _set(r.copyWith(state: LinkState.invitedByMe, invitationId: change.invitationId));
      case NetworkChangeKind.withdrawn:
      case NetworkChangeKind.ignored:
      case NetworkChangeKind.removed:
        _set(r.copyWith(state: LinkState.none, clearInvitation: true));
      case NetworkChangeKind.accepted:
        _set(_connected(r));
      case NetworkChangeKind.dismissed:
        break;
    }
  }

  static MemberRelation _connected(MemberRelation r) => MemberRelation(
    state: LinkState.connected,
    degree: 1,
    mutualCount: r.mutualCount,
    mutuals: r.mutuals,
    connections: r.connections,
  );

  Future<void> _step(Future<String?> Function() body) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? say;
    try {
      say = await body();
    } on ApiError catch (e) {
      await _reread();
      if (!ConnectController.staleCodes.contains(e.code)) say = e.message.trim().isEmpty ? failedSentence : e.message;
    } catch (_) {
      await _reread();
      say = failedSentence;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (say != null) widget.toast(context, say);
  }

  Future<void> _reread() async {
    try {
      final read = await widget.repository.relation(_person.id);
      if (read != null) _set(read);
    } catch (_) {
      // Keep the pill as drawn.
    }
  }

  Future<void> _connect() async {
    final note = await showInviteSheet(context, _person.first);
    if (note == null || !mounted) return;
    await _step(() async {
      final result = await widget.repository.invite(_person.id, note: note);
      final connected = result.outcome == InviteOutcome.connected;
      _set(result.relation ?? (connected ? _connected(_relation) : _relation.copyWith(state: LinkState.invitedByMe)));
      return connected ? nowConnectedToast(_person.first) : invitationSentToast(_person.first);
    });
  }

  Future<void> _withdraw(String invitationId) async {
    final yes = await showLiDialog(
      context,
      title: withdrawTitle,
      message: withdrawBody(_person.first, NetworkLimits.reinviteDays),
      action: withdrawWord,
      cancel: cancelWord,
    );
    if (!yes || !mounted) return;
    await _step(() async {
      await widget.repository.withdraw(invitationId);
      _set(_relation.copyWith(state: LinkState.none, clearInvitation: true));
      return profileWithdrawnToast;
    });
  }

  Future<void> _accept(String invitationId) => _step(() async {
    await widget.repository.accept(invitationId);
    _set(_connected(_relation));
    return nowConnectedToast(_person.first);
  });

  /// Ignoring asks nothing first, as on the website and in the Invitation manager; the sender is never told, and the
  /// row may then invite them.
  Future<void> _ignore(String invitationId) => _step(() async {
    await widget.repository.ignore(invitationId);
    _set(_relation.copyWith(state: LinkState.none, clearInvitation: true));
    return ignoredToast;
  });

  void _message() {
    unawaited(MessagingLauncher.withPerson(widget.host.mounted ? widget.host : context, _person.id));
  }

  @override
  Widget build(BuildContext context) {
    final name = _person.fullName;
    final id = _relation.invitationId;
    MnPill pill(MnPillKind kind, VoidCallback? onTap) => MnPill(
      key: Key('search.network.${_person.id}'),
      kind: kind,
      semanticLabel: MnSuggestionCard.pillSentence(kind, name),
      busy: _busy,
      onTap: onTap,
    );
    return switch (_relation.state) {
      LinkState.self => const SizedBox.shrink(),
      LinkState.none => pill(MnPillKind.connect, _connect),
      LinkState.invitedByMe => pill(MnPillKind.pending, id == null ? null : () => _withdraw(id)),
      LinkState.invitedMe when id != null => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MnCircleButton(
            key: Key('search.network.ignore.${_person.id}'),
            kind: MnCircleKind.ignore,
            semanticLabel: ignoreName(name),
            busy: _busy,
            onTap: () => _ignore(id),
          ),
          const SizedBox(width: MnLook.circleGap),
          MnCircleButton(
            key: Key('search.network.${_person.id}'),
            kind: MnCircleKind.accept,
            semanticLabel: acceptName(name),
            busy: _busy,
            onTap: () => _accept(id),
          ),
        ],
      ),
      LinkState.invitedMe => const SizedBox.shrink(),
      LinkState.connected => pill(MnPillKind.message, _message),
    };
  }
}

/// [run] after the next frame, which is asked for (the tab may change between frames, with nothing to draw).
void _afterFrame(VoidCallback run) {
  WidgetsBinding.instance
    ..addPostFrameCallback((_) => run())
    ..scheduleFrame();
}
