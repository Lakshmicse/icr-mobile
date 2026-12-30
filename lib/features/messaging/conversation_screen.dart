import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../account/account_repository.dart';
import '../account/members/block_member.dart';
import '../../core/api/api_error.dart';
import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart';
import '../../core/widgets/title_bar.dart';
import '../notifications/notification_router.dart';
import '../notifications/notifications_screen.dart' show openNotifications;
import '../notifications/unread_counts.dart';
import 'conversation_controller.dart';
import 'messaging_context.dart';
import 'messaging_format.dart';
import 'messaging_launcher.dart';
import 'messaging_models.dart';
import 'messaging_repository.dart';
import 'messaging_styles.dart';
import 'widgets/composer.dart';
import 'widgets/conversation_tile.dart' show kindIcon;
import 'widgets/join_session_sheet.dart';
import 'widgets/members_sheet.dart';
import 'widgets/message_bubble.dart';
import 'widgets/record_picker.dart';
import 'widgets/share_location_sheet.dart';
import 'widgets/states.dart';
import '../../core/util/screen_trail.dart';

/// Hands a downloaded attachment to the person: the share sheet by default
/// (save it, or open it in another app); a recorder in tests.
typedef AttachmentOpener = Future<void> Function(BuildContext context, ChatMessage message, Uint8List bytes);

Future<void> shareAttachment(BuildContext context, ChatMessage message, Uint8List bytes) async {
  final name = message.attachmentName ?? 'attachment';
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, name: name, mimeType: message.attachmentMime)],
      fileNameOverrides: [name],
    ),
  );
}

/// The emoji the composer's smiley offers.
const _emoji = [
  '😀',
  '😂',
  '🙂',
  '😉',
  '😍',
  '🤔',
  '🙏',
  '👍',
  '👏',
  '🙌',
  '🤝',
  '💡',
  '🎯',
  '✅',
  '❌',
  '⭐',
  '🔥',
  '🎉',
  '📎',
  '📅',
  '📞',
  '💬',
  '👀',
  '🚀',
];

/// One conversation, as the thread design draws it (docs/designs/messaging-thread.png): the "Messages" bar and
/// bell, a card for who it is with (a chevron opens what the thread is about), the newest messages with earlier
/// ones a scroll away, files as cards, the next booked session as a meeting card, and the box below with its
/// pills (attach, RFQ, Meet, emoji). A failed send stays with Retry, "Seen" is a green double tick under your
/// message on a 1:1, and a long-press menu on each message offers reply, copy, delete your own and report
/// someone else's. A draft in the box is kept per conversation. New messages arrive by polling every few
/// seconds while the screen is open: the app has no socket client, so there is no "typing" signal.
class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.conversationId,
    this.asCompanyId,
    this.focusMessageId,
    this.initial,
    this.repository,
    this.controller,
    this.pickAttachment,
    this.loadSessionJoin,
    this.openAttachment = shareAttachment,
    this.poll = true,
    this.pollInterval = const Duration(seconds: 4),
    this.clock,
    this.blockRepository,
  });

  final String conversationId;

  /// Read the thread from this company's inbox.
  final String? asCompanyId;

  /// Scrolls to this message once the thread is open.
  final String? focusMessageId;

  /// The inbox row the thread was opened from: the header fills in at once.
  final Conversation? initial;

  /// Defaults to one provided above, else the API.
  final MessagingRepository? repository;

  /// A controller made outside (tests); the screen then leaves its lifetime and start to its maker.
  final ConversationController? controller;

  /// Picks a file to send; defaults to [MessagingLauncher.attachmentPicker]. Without one there is no paperclip.
  final AttachmentPicker? pickAttachment;

  /// Reads the booked session's call for the Join sheet; defaults to [MessagingLauncher.sessionJoin].
  final SessionJoinLoader? loadSessionJoin;
  final AttachmentOpener openAttachment;
  final bool poll;
  final Duration pollInterval;

  /// The screen's "now" (day separators, "closes in…" lines); pinned by a golden or a test.
  final DateTime Function()? clock;

  /// Where the menu's Block and Unblock go, and who the person blocked is read from; defaults to the account API
  /// ([blockRepositoryIfAny]).
  final AccountRepository? blockRepository;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> with WidgetsBindingObserver {
  late final ConversationController _c;
  late final bool _owns;
  late final MessagingRepository _repository;
  late final AccountRepository? _blocks;
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _keys = <String, GlobalKey>{};
  bool _focused = false;

  /// "What this is about" is open under the contact card.
  bool _aboutOpen = false;

  /// The Location pill is finding the place, or asking about it.
  bool _locating = false;

  /// The draft in the box is written a second after typing stops; "Draft Saved" shows while one is kept.
  Timer? _draftTimer;
  String _lastText = '';
  bool _draftKept = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repository = widget.repository ?? MessagingLauncher.repositoryOf(context);
    final blocks = _blocks = widget.blockRepository ?? blockRepositoryIfAny(context);
    final unread = Provider.of<UnreadCounts?>(context, listen: false);
    _owns = widget.controller == null;
    _c =
        widget.controller ??
        ConversationController(
          _repository,
          conversationId: widget.conversationId,
          asCompanyId: widget.asCompanyId,
          initial: widget.initial,
          viewerId: MessagingLauncher.viewerIdOf(context),
          pollInterval: widget.pollInterval,
          clock: widget.clock,
          onRead: unread == null ? null : () => unawaited(unread.refresh()),
          loadBlockedIds: blocks == null ? null : () async => [for (final m in await blocks.blockedMembers()) m.id],
        );
    final draft = DraftStore.of(widget.conversationId);
    if (draft != null) {
      _text.text = draft;
      _draftKept = true;
    }
    _lastText = _text.text;
    _text.addListener(_draftChanged);
    _scroll.addListener(_maybeLoadOlder);
    if (_owns) {
      unawaited(_c.start());
      if (widget.poll) _c.startPolling();
    }
    _c.addListener(_focusOnce);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.removeListener(_focusOnce);
    // Leaving keeps what was written.
    _draftTimer?.cancel();
    DraftStore.save(widget.conversationId, _text.text);
    _text.removeListener(_draftChanged);
    _scroll.dispose();
    _text.dispose();
    _focus.dispose();
    if (_owns) _c.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _saveDraft();
    if (!_owns || !widget.poll) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(_c.poll());
      _c.startPolling();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _c.stopPolling();
    }
  }

  void _draftChanged() {
    if (_text.text == _lastText) return;
    _lastText = _text.text;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(seconds: 1), _saveDraft);
  }

  void _saveDraft() {
    _draftTimer?.cancel();
    _draftTimer = null;
    DraftStore.save(widget.conversationId, _text.text);
    final kept = DraftStore.has(widget.conversationId);
    if (mounted && kept != _draftKept) setState(() => _draftKept = kept);
  }

  void _maybeLoadOlder() {
    if (!_scroll.hasClients) return;
    // The list is reversed: the far end is the oldest message.
    if (_scroll.position.extentAfter < 300) unawaited(_c.loadOlder());
  }

  /// Scrolls to the message the thread was opened on, once it has loaded. A hit
  /// older than the newest window is paged back to first.
  void _focusOnce() {
    final id = widget.focusMessageId;
    if (_focused || id == null || !_c.loaded) return;
    _focused = true;
    unawaited(() async {
      final found = await _c.ensureLoaded(id);
      if (!mounted) return;
      if (!found) {
        showMessage(context, 'That message is no longer in this conversation.');
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_jumpTo(id, quiet: true)));
    }());
  }

  /// Brings a message into view: scrolls toward it until it has been built, then centres it.
  Future<void> _jumpTo(String id, {bool quiet = false}) async {
    for (var step = 0; step < 40; step++) {
      if (!mounted) return;
      final target = _keys[id]?.currentContext;
      if (target != null && target.mounted) {
        await Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 250), alignment: 0.4);
        return;
      }
      if (!_scroll.hasClients || !mounted) break;
      final items = _c.timeline;
      final at = items.indexWhere((i) => i is MessageItem && i.message.id == id);
      if (at < 0) break;
      // The list is reversed: older messages are further along the scroll extent.
      final p = _scroll.position;
      final next = (p.pixels + p.viewportDimension * 0.8).clamp(0.0, p.maxScrollExtent);
      if (next == p.pixels) break;
      _scroll.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
    }
    if (!quiet && mounted) {
      showMessage(context, 'That message is further back. Scroll up to load earlier messages.');
    }
  }

  // --- actions ---------------------------------------------------------------

  Future<void> _send() async {
    final text = _text.text;
    final problem = _c.problemWith(text);
    if (problem != null) {
      showMessage(context, problem);
      return;
    }
    _text.clear();
    // What was written is sent: nothing is kept as a draft.
    _draftTimer?.cancel();
    _draftTimer = null;
    DraftStore.clear(widget.conversationId);
    if (_draftKept) setState(() => _draftKept = false);
    // A refusal stays in the thread as a failed message with Retry, so nothing typed is lost.
    unawaited(_c.send(text));
    if (_scroll.hasClients) {
      unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut));
    }
  }

  /// "Location": where the phone is, sent as a map link anyone can open (the API has no place message; the website
  /// shows the link). Asks for the permission, and for location services when they are off (owner, 9 Nov 2026).
  /// Nothing goes until the person says so: the point is shown in "Send This Location?", and only its Send sends it
  /// (B9, 11 Dec 2026: one tap used to post it at once). It goes alone: the words, the file and the reply in the box
  /// wait for the person's own Send.
  Future<void> _shareLocation() async {
    // A fix may take 20 s and its notice lasts 4: a tap meanwhile says it again, and asks the phone nothing.
    if (_locating) {
      showMessage(context, 'Finding your location…');
      return;
    }
    _locating = true;
    try {
      final found = await _findLocation();
      if (found == null || !mounted) return;
      // Clears a notice still queued behind the one sliding out (a tap just before the fix), not only the current one.
      ScaffoldMessenger.of(context).clearSnackBars();
      final send = await showShareLocationSheet(
        context,
        found: found,
        onViewMap: () => unawaited(openUrl(context, Uri.parse(found.link))),
      );
      if (!send || !mounted) return;
      unawaited(_c.send(found.message, alone: true));
      if (_scroll.hasClients) {
        unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut));
      }
    } finally {
      _locating = false;
    }
  }

  /// Where the phone is, or null once the person has been told why not: location services off, the permission
  /// refused, or no fix within 20 s.
  Future<FoundLocation?> _findLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (!mounted) return null;
        showMessage(context, 'Turn on location services to share where you are.');
        await Geolocator.openLocationSettings();
        return null;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return null;
        showMessage(context, "Allow ICR to use your location in the phone's settings to share it.");
        await Geolocator.openAppSettings();
        return null;
      }
      if (permission == LocationPermission.denied) {
        if (mounted) showMessage(context, 'ICR needs your location to share it.');
        return null;
      }
      if (mounted) showMessage(context, 'Finding your location…');
      final here = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
      return FoundLocation(
        latitude: here.latitude,
        longitude: here.longitude,
        // Measured only when the phone says so; iOS reports a negative accuracy for none.
        accuracy: here.hasAccuracy && here.accuracy.isFinite && here.accuracy > 0 ? here.accuracy : null,
      );
    } catch (_) {
      if (mounted) showMessage(context, 'Unable to get your location. Try again outdoors or with Wi-Fi on.');
      return null;
    }
  }

  Future<void> _attach() async {
    final pick = widget.pickAttachment ?? MessagingLauncher.attachmentPicker;
    if (pick == null) return;
    final file = await pick(context);
    if (file == null || !mounted) return;
    final problem = await _c.attach(file);
    if (problem != null && mounted) showMessage(context, problem);
  }

  /// "RFQ": the "Share an ICR record" sheet, on Requirements.
  /// The "RFQ" pill is for a thread a company takes part in: a requirement, bid or enquiry thread, or one where a
  /// company is a party (its inbox). A chat between members — one to one, or a group of members only — has none
  /// (owner, 14 Nov 2026: "Individual members, RFQ button should not be there … if the group consists of company then
  /// RFQ is okay, only members then there should not be any RFQ button"). The kind alone cannot tell: the API calls
  /// a chat with a colleague `COMPANY` because the other person belongs to one, and a course batch's room `BATCH`.
  bool get _sharesRecords {
    final conversation = _c.conversation;
    if (conversation == null) return false;
    if (conversation.rfqId != null) return true;
    if ((_c.context?.kind ?? conversation.kind)?.isRequirement ?? false) return true;
    return conversation.parties.isNotEmpty;
  }

  /// The Join sheet: the thread's booked session, with its call (owner, 14 Nov 2026: "Meet" became "Join", and it
  /// must land on a page that has the Join).
  void _openJoin(MeetingFacts f) {
    final about = _c.context;
    final loader = widget.loadSessionJoin ?? MessagingLauncher.sessionJoin;
    final href = f.href;
    unawaited(
      showJoinSessionSheet(
        context,
        facts: f,
        load: about == null || loader == null ? null : () => loader(context, about),
        onJoin: (link) => unawaited(openUrl(context, link)),
        onAddToCalendar: () => _addToCalendar(f),
        onOpenRecord: href == null ? null : () => _openHref(href),
        recordLabel: switch (href) {
          final h? when h.startsWith('/mentorship/groups/') => 'View Group Session',
          final h? when h.startsWith('/mentorship/my/') => 'View Mentorship',
          _ => 'View Booking',
        },
        clock: _c.clock,
      ),
    );
  }

  Future<void> _shareRecord() async {
    final picked = await showRecordPicker(context, _repository, initial: RecordType.requirement);
    if (picked == null || !mounted) return;
    final link = '${AppConfig.siteUrl}${picked.ref.path}';
    final current = _text.text;
    final joined = current.trim().isEmpty ? link : '${current.trimRight()}\n$link';
    _text.value = TextEditingValue(
      text: joined,
      selection: TextSelection.collapsed(offset: joined.length),
    );
    _focus.requestFocus();
  }

  /// The smiley: a small sheet of common emoji; the one chosen goes in at the cursor.
  Future<void> _pickEmoji() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final e in _emoji)
                InkWell(
                  key: ValueKey('emoji-$e'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.of(context).pop(e),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(child: Text(e, style: const TextStyle(fontSize: 26))),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final value = _text.value;
    final at = value.selection.isValid ? value.selection.start : value.text.length;
    final to = value.selection.isValid ? value.selection.end : at;
    _text.value = TextEditingValue(
      text: value.text.replaceRange(at, to, picked),
      selection: TextSelection.collapsed(offset: at + picked.length),
    );
    _focus.requestFocus();
  }

  Future<void> _openAttachment(ChatMessage m) async {
    final url = m.attachmentUrl;
    if (url == null) return;
    try {
      final bytes = await _c.attachmentBytes(url);
      if (bytes.isEmpty) throw StateError('empty');
      if (!mounted) return;
      await widget.openAttachment(context, m, bytes);
    } catch (e) {
      if (mounted) {
        final why = e is StateError ? 'Try again.' : ApiError.from(e).message;
        showMessage(context, 'Unable to open the file. $why');
      }
    }
  }

  /// A link in a message: an ICR page opens in the app (or the website), anything else in the browser.
  void _openLink(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (recordOrigins().contains(uri.origin)) {
      final path = '${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}${uri.hasFragment ? '#${uri.fragment}' : ''}';
      unawaited(NotificationRouter.of(context).openHref(context, path.isEmpty ? '/' : path));
    } else {
      unawaited(openUrl(context, uri));
    }
  }

  void _openHref(String href) => unawaited(NotificationRouter.of(context).openHref(context, href));

  /// Who is in a room: the header of a room (and its menu's View Members) opens it.
  void _showMembers() {
    final conversation = _c.conversation;
    if (conversation == null) return;
    unawaited(
      showConversationMembers(
        context,
        conversation: conversation,
        meId: _c.viewerId,
        hostId: _c.context?.groupSession?.hostId,
        onOpen: _openHref,
      ),
    );
  }

  void _addToCalendar(MeetingFacts f) {
    unawaited(
      openUrl(
        context,
        googleCalendarLink(
          title: f.title,
          start: f.start,
          end: f.end,
          details: 'ICR conversation with ${_c.display.name}',
        ),
      ),
    );
  }

  /// "Join Meeting": the call when the thread carries its link, else the Join sheet, which reads it from the record.
  void _join(MeetingFacts f) {
    final link = f.joinUrl;
    if (link != null) {
      unawaited(openUrl(context, link));
    } else {
      _openJoin(f);
    }
  }

  Future<void> _messageMenu(ChatMessage m) async {
    if (m.deleted) return;
    final mine = _c.isMine(m);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            _SheetRow(icon: LucideIcons.reply, label: 'Reply', value: 'reply'),
            if (m.body.trim().isNotEmpty) _SheetRow(icon: LucideIcons.copy, label: 'Copy Text', value: 'copy'),
            if (mine) _SheetRow(icon: LucideIcons.trash2, label: 'Delete Message', value: 'delete', danger: true),
            if (!mine) _SheetRow(icon: LucideIcons.flag, label: 'Report Message', value: 'report'),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'reply':
        _c.setReplyTo(m);
        _focus.requestFocus();
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.body));
        if (mounted) showMessage(context, 'Copied.');
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete This Message?'),
            content: const Text('It will be removed for everyone in the conversation.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              TextButton(
                key: const ValueKey('confirm-delete'),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
        final error = await _c.delete(m);
        if (error != null && mounted) showMessage(context, error);
      case 'report':
        await _report(m);
    }
  }

  Future<void> _report(ChatMessage m) async {
    final result = await showModalBottomSheet<({String reason, String note})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => const _ReportSheet(),
    );
    if (result == null || !mounted) return;
    final error = await _c.report(m, result.reason, note: result.note);
    if (!mounted) return;
    showMessage(context, error ?? 'Thank you. ICR will review this message.');
  }

  Future<void> _toggle(Future<String?> Function() action) async {
    final error = await action();
    if (error != null && mounted) showMessage(context, error);
  }

  @override
  Widget build(BuildContext context) =>
      SitePlace(path: '/messaging?c=${widget.conversationId}', child: _buildPage(context));

  Widget _buildPage(BuildContext context) {
    final bell = Provider.of<UnreadCounts?>(context)?.notifications ?? 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.white),
      child: Scaffold(
        backgroundColor: ThreadColors.page,
        body: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: _c,
            builder: (context, _) {
              final about = contextStripModel(_c.context, _c.conversation?.title, now: _c.clock());
              // A session still to come: the composer's Join opens it (none, and there is no Join).
              final meeting = meetingOf(_c.context, _c.conversation, now: _c.clock());
              return Stack(
                children: [
                  // The bar is drawn last, so its shadow falls on the contact card as the design's does.
                  Positioned.fill(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: TitleBar.height),
                        _ContactCard(
                          controller: _c,
                          onProfile: _openHref,
                          onMembers: _showMembers,
                          onToggle: _toggle,
                          blocks: _blocks,
                          hasAbout: about != null,
                          aboutOpen: _aboutOpen,
                          onAbout: () => setState(() => _aboutOpen = !_aboutOpen),
                        ),
                        if (_aboutOpen && about != null) _Strip(model: about, controller: _c, onOpen: _openHref),
                        Expanded(
                          child: ColoredBox(color: ThreadColors.page, child: _body()),
                        ),
                        if (_c.loaded && !_c.cannotOpen)
                          Composer(
                            controller: _c,
                            text: _text,
                            focus: _focus,
                            onSend: _send,
                            onAttach: (widget.pickAttachment ?? MessagingLauncher.attachmentPicker) == null
                                ? null
                                : _attach,
                            onShareRecord: _sharesRecords ? _shareRecord : null,
                            onJoin: meeting == null ? null : () => _join(meeting),
                            onShareLocation: _shareLocation,
                            onEmoji: _pickEmoji,
                            asCompany: _c.side == null ? null : _c.myParty?.name,
                            draftSaved: _draftKept,
                          ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: TitleBar(title: 'Messages', unread: bell, onBell: () => openNotifications(context)),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (!_c.loaded) {
      if (_c.error != null) {
        return Center(
          child: SingleChildScrollView(
            child: ChatNotice(
              icon: _c.cannotOpen ? LucideIcons.lock : LucideIcons.cloudOff,
              title: _c.error!,
              body: _c.cannotOpen ? 'It may belong to another account, or you may have left it.' : null,
              action: _c.cannotOpen ? 'Back to Messages' : 'Try Again',
              onAction: _c.cannotOpen ? () => Navigator.maybePop(context) : _c.retry,
            ),
          ),
        );
      }
      return const ChatSpinner();
    }
    final items = _c.timeline;
    if (items.isEmpty) return _Empty(controller: _c, onStarter: _fill);
    final now = _c.clock();
    final display = _c.display;
    final verified = _c.context?.company?.verified == true && display.avatar != AvatarKind.group;
    final meeting = meetingOf(_c.context, _c.conversation, now: now);
    final footer = meeting == null ? 0 : 1;
    // Everything of mine up to the message the other person has read is read.
    DateTime? seenAt;
    final seenId = _c.seenMessageId;
    if (seenId != null) {
      for (final m in _c.messages) {
        if (m.id == seenId) seenAt = m.createdAt;
      }
    }
    final count = footer + items.length + (_c.hasMore ? 1 : 0);
    return ListView.builder(
      key: const ValueKey('thread'),
      controller: _scroll,
      reverse: true,
      cacheExtent: 2000,
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      itemCount: count,
      itemBuilder: (context, i) {
        // The list is reversed: the first row is the newest (the booked session, when there is one).
        if (meeting != null && i == 0) {
          return MeetingCard(
            facts: meeting,
            now: now,
            onAddToCalendar: () => _addToCalendar(meeting),
            onJoin: () => _join(meeting),
          );
        }
        final row = i - footer;
        if (row == items.length) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: _c.loadingOlder
                  ? const ChatSpinner(size: 20)
                  : TextButton(
                      key: const ValueKey('load-earlier'),
                      onPressed: _c.loadOlder,
                      child: Text('Load Earlier Messages', style: ChatText.barAction),
                    ),
            ),
          );
        }
        final at = items.length - 1 - row;
        final item = items[at];
        return switch (item) {
          DayItem() => DayDivider(date: item.date, now: now),
          EventItem() => Builder(
            builder: (context) {
              final line = eventLine(item.event, _c.context);
              return EventLine(
                title: line.title,
                action: line.action,
                onAction: line.href == null ? null : () => _openHref(line.href!),
              );
            },
          ),
          PendingItem() => PendingBubble(
            key: ValueKey(item.pending.localId),
            pending: item.pending,
            onRetry: () => unawaited(_c.retrySend(item.pending)),
            onDiscard: () {
              final body = _c.discard(item.pending);
              if (_text.text.trim().isEmpty) _text.text = body;
            },
          ),
          MessageItem() => KeyedSubtree(
            key: _keys.putIfAbsent(item.message.id, GlobalKey.new),
            child: MessageBubble(
              message: item.message,
              mine: _c.isMine(item.message),
              continued: item.continued,
              endsBlock:
                  !(at + 1 < items.length && items[at + 1] is MessageItem && (items[at + 1] as MessageItem).continued),
              seen: seenAt != null && _c.isMine(item.message) && !item.message.createdAt.isAfter(seenAt),
              verified: verified,
              controller: _c,
              onLongPress: () => _messageMenu(item.message),
              onLink: _openLink,
              onOpenAttachment: _openAttachment,
              onOpenRecord: (ref) => _openHref(ref.path),
              onJumpToReply: (id) => unawaited(_jumpTo(id)),
            ),
          ),
        };
      },
    );
  }

  void _fill(String text) {
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _focus.requestFocus();
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({required this.icon, required this.label, required this.value, this.danger = false});

  final IconData icon;
  final String label;
  final String value;
  final bool danger;

  @override
  Widget build(BuildContext context) => ListTile(
    key: ValueKey('action-$value'),
    leading: Icon(icon, size: 20, color: danger ? AppColors.error : AppColors.slate600),
    title: Text(label, style: ChatText.label.copyWith(fontSize: 14, color: danger ? AppColors.error : null)),
    onTap: () => Navigator.of(context).pop(value),
  );
}

/// The line under a contact's name: the company's role and city when the context gives them, else what the
/// thread is ("Direct · Global Infra"). A room always says what it is and how many are in it ("Batch Group · 1
/// person"): the API names a counterpart company on a batch's group whose other people share one (B10, 11 Dec 2026).
String contactSubline(ConversationController c) {
  final display = c.display;
  final company = display.avatar == AvatarKind.group ? null : c.context?.company;
  final facts = [
    if (company?.industry != null && company!.industry!.trim().isNotEmpty) company.industry!.trim(),
    if (company?.city != null && company!.city!.trim().isNotEmpty) company.city!.trim(),
  ];
  if (facts.isNotEmpty) return facts.join(' • ');
  final conversation = c.conversation;
  final kind = c.context?.kind ?? conversation?.kind;
  return [
    ?kind?.label,
    if (display.secondary != null) display.secondary!,
    if (display.avatar == AvatarKind.group && conversation != null)
      peopleCount(conversation.participants.length)
    else if (display.avatar == AvatarKind.person && display.company != null)
      display.company!.name,
  ].join(' · ');
}

/// The thread's header, as the design's contact card: who it is with (a tap opens their page, or a room's
/// members; a long press the menu), a chevron that opens what the thread is about, and an overflow menu (a room's
/// View Members, Star, Pin, and a company inbox's sorting).
class _ContactCard extends StatefulWidget {
  const _ContactCard({
    required this.controller,
    required this.onProfile,
    required this.onMembers,
    required this.onToggle,
    required this.blocks,
    required this.hasAbout,
    required this.aboutOpen,
    required this.onAbout,
  });

  final ConversationController controller;
  final ValueChanged<String> onProfile;
  final VoidCallback onMembers;
  final Future<void> Function(Future<String?> Function() action) onToggle;

  /// Where the menu's Block and Unblock go (`blockRepositoryOf` when null).
  final AccountRepository? blocks;
  final bool hasAbout;
  final bool aboutOpen;
  final VoidCallback onAbout;

  @override
  State<_ContactCard> createState() => _ContactCardState();
}

class _ContactCardState extends State<_ContactCard> {
  final _menu = GlobalKey<PopupMenuButtonState<String>>();

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final conversation = c.conversation;
    final display = c.display;
    // A room never wears its counterpart company's tick (as `_body` draws its messages).
    final verified = c.context?.company?.verified == true && display.avatar != AvatarKind.group;
    final sub = contactSubline(c);
    final href = switch (display.avatar) {
      AvatarKind.company when display.company != null && display.company!.id.isNotEmpty => companyHref(
        display.company!.id,
      ),
      AvatarKind.person when display.person != null && display.person!.id.isNotEmpty => memberHref(display.person!.id),
      _ => null,
    };
    final party = c.myParty;
    final room = display.avatar == AvatarKind.group && conversation != null;
    return DecoratedBox(
      decoration: const BoxDecoration(
        boxShadow: [BoxShadow(color: Color(0x10000000), blurRadius: 4, offset: Offset(0, 1))],
      ),
      child: Material(
        color: Colors.white,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 62),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const ValueKey('thread-header'),
                  onTap: href != null ? () => widget.onProfile(href) : (room ? widget.onMembers : null),
                  onLongPress: conversation == null ? null : () => _menu.currentState?.showButtonMenu(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 13, 0, 13),
                    child: Row(
                      children: [
                        ThreadAvatar.forDisplay(display, size: 36, verified: verified),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      display.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ChatText.contactName,
                                    ),
                                  ),
                                  if (verified) ...[
                                    const SizedBox(width: 4),
                                    const Icon(Icons.verified, size: 17, color: ThreadColors.deepBlue),
                                  ],
                                ],
                              ),
                              if (sub.isNotEmpty)
                                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: ChatText.contactSub),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.hasAbout)
                IconButton(
                  key: const ValueKey('thread-about'),
                  tooltip: widget.aboutOpen ? 'Hide what this is about' : 'Show what this is about',
                  onPressed: widget.onAbout,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(width: 36, height: 48),
                  icon: Icon(
                    widget.aboutOpen ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                    size: 18,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              if (conversation != null)
                KeyedSubtree(
                  key: const ValueKey('thread-menu'),
                  child: PopupMenuButton<String>(
                    key: _menu,
                    tooltip: 'More',
                    padding: EdgeInsets.zero,
                    onSelected: (v) async {
                      switch (v) {
                        case 'members':
                          widget.onMembers();
                        case 'star':
                          widget.onToggle(c.toggleStar);
                        case 'pin':
                          widget.onToggle(c.togglePin);
                        case 'done':
                          widget.onToggle(() => c.setStatus(ThreadStatus.done));
                        case 'spam':
                          widget.onToggle(() => c.setStatus(ThreadStatus.spam));
                        case 'open':
                          widget.onToggle(() => c.setStatus(ThreadStatus.open));
                        case 'assign':
                          widget.onToggle(c.assignToMe);
                        case 'unassign':
                          widget.onToggle(c.unassign);
                        case 'block':
                          final who = c.blockableMemberId;
                          // After a block the API refuses any message here either way (App Store guideline 1.2).
                          if (who != null &&
                              await confirmBlock(
                                context,
                                memberId: who,
                                name: display.name,
                                repository: widget.blocks,
                              )) {
                            c.markBlocked(true);
                          }
                        case 'unblock':
                          final who = c.blockableMemberId;
                          if (who != null &&
                              await confirmUnblock(
                                context,
                                memberId: who,
                                name: display.name,
                                repository: widget.blocks,
                              )) {
                            c.markBlocked(false);
                            if (context.mounted) showMessage(context, '${display.name} is unblocked.');
                          }
                      }
                    },
                    itemBuilder: (_) => [
                      if (room)
                        const PopupMenuItem(
                          key: ValueKey('thread-menu-members'),
                          value: 'members',
                          child: Text('View Members'),
                        ),
                      PopupMenuItem(
                        value: 'star',
                        child: Text(conversation.starred ? 'Remove Star' : 'Star Conversation'),
                      ),
                      PopupMenuItem(value: 'pin', child: Text(conversation.pinned ? 'Unpin from Top' : 'Pin to Top')),
                      if (party != null) ...[
                        const PopupMenuDivider(),
                        if (party.status == ThreadStatus.open) ...[
                          const PopupMenuItem(value: 'done', child: Text('Mark Done')),
                          const PopupMenuItem(value: 'spam', child: Text('Mark as Spam')),
                        ] else
                          const PopupMenuItem(value: 'open', child: Text('Move Back to Open')),
                        if (party.assignee == null)
                          const PopupMenuItem(value: 'assign', child: Text('Assign to Me'))
                        else
                          const PopupMenuItem(value: 'unassign', child: Text('Unassign')),
                      ],
                      // A conversation between two people, with no company or requirement in it: its member can be
                      // blocked, and once blocked (here or anywhere else in the app) unblocked, as on their profile.
                      if (c.blockableMemberId != null) ...[
                        const PopupMenuDivider(),
                        if (c.blockedByMe)
                          PopupMenuItem(
                            key: const ValueKey('thread-menu-unblock'),
                            value: 'unblock',
                            child: Text('Unblock ${display.name}'),
                          )
                        else
                          PopupMenuItem(
                            key: const ValueKey('thread-menu-block'),
                            value: 'block',
                            child: Text('Block ${display.name}', style: const TextStyle(color: AppColors.rose600)),
                          ),
                      ],
                    ],
                    child: const SizedBox(
                      width: 36,
                      height: 48,
                      child: Icon(LucideIcons.ellipsisVertical, size: 18, color: AppColors.onSurfaceVariant),
                    ),
                  ),
                )
              else
                const SizedBox(width: 8),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the thread is about, one tap from the record (opened by the contact card's chevron).
class _Strip extends StatelessWidget {
  const _Strip({required this.model, required this.controller, required this.onOpen});

  final ContextStripModel model;
  final ConversationController controller;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final lines = model.lines;
    final kind = controller.context?.kind ?? controller.conversation?.kind;
    return Material(
      color: ChatColors.strip,
      child: InkWell(
        key: const ValueKey('context-strip'),
        onTap: model.href == null ? null : () => onOpen(model.href!),
        child: Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: ChatColors.rule)),
          ),
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
                child: Icon(kind == null ? LucideIcons.fileText : kindIcon(kind), size: 15, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (lines.line != null)
                      Text(lines.line!, maxLines: 1, overflow: TextOverflow.ellipsis, style: ChatText.stripKind),
                    Text(lines.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ChatText.stripTitle),
                  ],
                ),
              ),
              if (model.href != null) const Icon(LucideIcons.chevronRight, size: 18, color: AppColors.slate500),
            ],
          ),
        ),
      ),
    );
  }
}

/// An empty thread: who it is with, what to say, and openers for the context.
class _Empty extends StatelessWidget {
  const _Empty({required this.controller, required this.onStarter});

  final ConversationController controller;
  final ValueChanged<String> onStarter;

  @override
  Widget build(BuildContext context) {
    final context0 = controller.context;
    final chips = starters(context0);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ThreadAvatar.forDisplay(controller.display, size: 64),
            const SizedBox(height: 12),
            Text(controller.display.name, textAlign: TextAlign.center, style: ChatText.sheetTitle),
            const SizedBox(height: 6),
            Text(introText(context0), textAlign: TextAlign.center, style: ChatText.rowPreview),
            if (chips.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('Suggested Messages', style: ChatText.hint),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in chips)
                    ActionChip(
                      key: ValueKey('starter-${s.key}'),
                      label: Text(s.text, style: ChatText.label),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.slate200),
                      onPressed: () => onStarter(s.text),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  String? _reason;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Report This Message', style: ChatText.sheetTitle),
            const SizedBox(height: 4),
            Text(
              'ICR reviews reports and may remove the message. The sender is not told who reported it.',
              style: ChatText.hint,
            ),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v),
              child: Column(
                children: [
                  for (final e in messageReportReasons.entries)
                    RadioListTile<String>(
                      key: ValueKey('reason-${e.key}'),
                      value: e.key,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(e.value, style: ChatText.label.copyWith(fontSize: 14)),
                    ),
                ],
              ),
            ),
            TextField(
              controller: _note,
              maxLength: 1000,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(hintText: 'Add a note (Optional)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('send-report'),
                onPressed: _reason == null
                    ? null
                    : () => Navigator.of(context).pop((reason: _reason!, note: _note.text.trim())),
                child: const Text('Report'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
