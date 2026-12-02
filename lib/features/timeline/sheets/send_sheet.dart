import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../data/timeline_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'sheet_look.dart';
import 'sheet_shells.dart';

/// What the Send sheet closed with: a share it leaves to the page, or the people it reached.
sealed class _SendOutcome {
  const _SendOutcome();
}

final class _ShareVia extends _SendOutcome {
  const _ShareVia();
}

final class _CopyLink extends _SendOutcome {
  const _CopyLink();
}

final class _Sent extends _SendOutcome {
  const _Sent(this.count);

  final int count;
}

/// The Send button's sheet (spec §5.3, HOME_TIMELINE.md §1.10): "Send as message" over a search of the reader's
/// connections; tick up to [TimelineController.sendMax] people, add a note if you like, and Send messages the post's
/// address to each of them (`POST /messaging/conversations` per person, as the website's Send does); under them the
/// share tiles "Share via" (the phone's share sheet) and "Copy link" ("Link copied").
///
/// LinkedIn's sheet (the account captured had no connections) is the title, the field, a line and the tiles; the people
/// rows and the note are the website's dialog drawn in LinkedIn's type (`SendPostDialog.tsx`).
Future<void> showSendSheet(BuildContext context, FeedPost post) async {
  final nav = context.read<TimelineNav>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final outcome = await showLiSheet<_SendOutcome>(
    context,
    shell: LiSheetShell.action,
    builder: (_) => SendSheet(post: post),
  );
  if (outcome == null || !context.mounted) return;
  final shown = post.actionTarget;
  switch (outcome) {
    case _ShareVia():
      await nav.share(context, '', postUrl(shown, medium: 'native'));
    case _CopyLink():
      await nav.copyLink(context, postUrl(shown, medium: 'copy_link'));
      liToast(messenger, 'Link copied');
    case _Sent(:final count):
      liToast(messenger, count == 1 ? 'Sent to 1 person.' : 'Sent to $count people.');
  }
}

/// The Send sheet's content (see [showSendSheet]).
class SendSheet extends StatefulWidget {
  const SendSheet({super.key, required this.post});

  final FeedPost post;

  @override
  State<SendSheet> createState() => _SendSheetState();
}

class _SendSheetState extends State<SendSheet> {
  final _search = TextEditingController();
  final _note = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  /// The reader's connections for the current search, a page at a time.
  List<FeedAuthor> _people = const [];
  int _page = 0;
  bool _hasMore = false;
  bool _loading = true;
  String? _loadError;
  int _generation = 0;
  String _query = '';

  /// Who is ticked, in the order ticked, with their faces (they stay ticked across searches).
  final Map<String, FeedAuthor> _picked = {};
  bool _sending = false;
  String? _sendError;

  /// How long typing rests before the search goes (the website's 250 ms).
  static const _searchPause = Duration(milliseconds: 250);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_nearEnd);
    unawaited(_load(reset: true));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _note.dispose();
    _scroll.dispose();
    super.dispose();
  }

  TimelineController get _controller => context.read<TimelineController>();

  void _searchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(_searchPause, () {
      if (!mounted || text.trim() == _query) return;
      _query = text.trim();
      unawaited(_load(reset: true));
    });
  }

  void _nearEnd() {
    if (!_scroll.hasClients || _loading || !_hasMore) return;
    if (_scroll.position.extentAfter < 200) unawaited(_load(reset: false));
  }

  Future<void> _load({required bool reset}) async {
    final generation = reset ? ++_generation : _generation;
    final page = reset ? 1 : _page + 1;
    setState(() {
      _loading = true;
      if (reset) _loadError = null;
    });
    final answer = await _controller.connections(search: _query, page: page);
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      if (answer.error != null) {
        _loadError = answer.error;
        return;
      }
      final held = reset ? <String>{} : {for (final p in _people) p.id};
      _people = [
        if (!reset) ..._people,
        for (final p in answer.people)
          if (held.add(p.id)) p,
      ];
      _page = page;
      _hasMore = answer.hasMore;
    });
  }

  void _toggle(FeedAuthor person) {
    setState(() {
      _sendError = null;
      if (_picked.remove(person.id) == null && _picked.length < TimelineController.sendMax) {
        _picked[person.id] = person;
      }
    });
  }

  Future<void> _send() async {
    if (_picked.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _sendError = null;
    });
    final result = await _controller.send(widget.post, _picked.keys.toList(), note: _note.text);
    if (!mounted) return;
    if (result.allSent) {
      Navigator.of(context).pop(_Sent(result.sent.length));
      return;
    }
    setState(() {
      _sending = false;
      // Only the people it did not reach stay ticked, so Send again tries them alone (the website's rule).
      _picked.removeWhere((id, _) => result.sent.contains(id));
      _sendError = result.sent.isEmpty && result.error != null
          ? result.error
          : 'It could not be sent to everyone. The people it did not reach are still selected; try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // The sheet grows with its people up to the comments sheet's top, then the people scroll.
    final room =
        media.size.height -
        listSheetTopOf(context) -
        math.max(media.viewPadding.bottom, media.viewInsets.bottom) -
        LiLook.sheetHandleBar;
    final full = _picked.length >= TimelineController.sendMax;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: math.max(room, 200)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: SheetLook.sendFieldTop,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(LiLook.sheetPad, SheetLook.sendTitleTop, LiLook.sheetPad, 0),
              child: Text('Send as message', style: LiType.sendTitle, maxLines: 1),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.sheetPad),
            child: _SearchField(controller: _search, onChanged: _searchChanged),
          ),
          const SizedBox(height: SheetLook.sendDividerGap),
          const ColoredBox(
            color: LiLook.divider,
            child: SizedBox(height: LiLook.hairline),
          ),
          Flexible(child: _list(full)),
          if (_picked.isNotEmpty) _form(),
          const SizedBox(height: SheetLook.shareRowTop),
          _ShareRow(
            onShareVia: () => Navigator.of(context).pop(const _ShareVia()),
            onCopyLink: () => Navigator.of(context).pop(const _CopyLink()),
          ),
          const SizedBox(height: SheetLook.shareFoot),
        ],
      ),
    );
  }

  /// The connections, or what stands in for them. With none at all and nothing typed the space is left empty, as
  /// LinkedIn's sheet is for an account with no connections.
  Widget _list(bool full) {
    if (_people.isEmpty) {
      if (_loading) {
        return const Padding(
          padding: EdgeInsets.only(top: 16),
          child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))),
        );
      }
      final note = _loadError ?? (_query.isEmpty ? null : 'No connections match “$_query”.');
      if (note == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(LiLook.sheetPad, 16, LiLook.sheetPad, 0),
        child: Text(note, key: const ValueKey('send-note-empty'), style: LiType.fieldHint),
      );
    }
    return ListView(
      controller: _scroll,
      shrinkWrap: true,
      padding: const EdgeInsets.only(top: LiLook.moduleRowPad),
      children: [
        for (final person in _people)
          _PersonRow(
            key: ValueKey('send-person:${person.id}'),
            person: person,
            picked: _picked.containsKey(person.id),
            enabled: !_sending && (_picked.containsKey(person.id) || !full),
            onTap: () => _toggle(person),
          ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))),
          ),
      ],
    );
  }

  /// "2 people selected", the note and Send, once someone is ticked (the website's dialog).
  Widget _form() {
    final count = _picked.length;
    final error = _sendError;
    return Padding(
      padding: const EdgeInsets.fromLTRB(LiLook.sheetPad, SheetLook.sendFormGap, LiLook.sheetPad, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            count == 1 ? '1 person selected' : '$count people selected',
            key: const ValueKey('send-count'),
            style: LiType.commentMeta,
          ),
          const SizedBox(height: LiLook.sheetButtonGap),
          DecoratedBox(
            decoration: BoxDecoration(color: LiLook.fieldFill, borderRadius: BorderRadius.circular(LiLook.fieldRadius)),
            child: TextField(
              key: const ValueKey('send-message'),
              controller: _note,
              enabled: !_sending,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              style: LiType.commentInput,
              cursorColor: LiLook.text,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                counterText: '',
                hintText: 'Write a message…',
                hintStyle: LiType.fieldHint,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: LiLook.sheetButtonGap),
              child: Text(error, key: const ValueKey('send-error'), style: _errorStyle),
            ),
          const SizedBox(height: SheetLook.sendFormGap),
          LiSheetPill(key: const ValueKey('send-go'), label: 'Send', filled: true, busy: _sending, onTap: _send),
        ],
      ),
    );
  }

  /// A refusal under the note: the comment words' size in a red that reads on white.
  static final _errorStyle = LiType.commentMeta.copyWith(color: const Color(0xFFCC1016));
}

/// The search field (spec §5.3): 32 dp of #F2F2F2 with 4 dp corners and no border, its 16 dp magnifier 12.2 dp in,
/// "Search" in 14 sp 400 at 60 % black over the grey.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: LiLook.fieldHeight,
    child: DecoratedBox(
      decoration: BoxDecoration(color: LiLook.fieldFill, borderRadius: BorderRadius.circular(LiLook.fieldRadius)),
      child: Stack(
        children: [
          const Positioned(
            left: SheetLook.sendGlyphInset,
            top: SheetLook.sendGlyphTop,
            child: LiIcon(LiGlyph.search, size: LiLook.pillGlyph, color: LiLook.fieldIcon),
          ),
          Positioned.fill(
            left: SheetLook.sendHintInset,
            right: 12,
            child: Center(
              child: TextField(
                key: const ValueKey('send-search'),
                controller: controller,
                onChanged: onChanged,
                style: LiType.fieldInput,
                cursorColor: LiLook.text,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: 'Search',
                  hintStyle: LiType.fieldHint,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A connection to tick: their 48 dp photo at x 16, name and headline at x 72, LinkedIn's round tick at the end.
class _PersonRow extends StatelessWidget {
  const _PersonRow({super.key, required this.person, required this.picked, required this.enabled, required this.onTap});

  final FeedAuthor person;
  final bool picked;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final headline = person.headline?.trim();
    return Semantics(
      button: true,
      selected: picked,
      enabled: enabled,
      label: 'Send to ${person.name}',
      excludeSemantics: true,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: SizedBox(
            height: SheetLook.personRow,
            child: Row(
              children: [
                const SizedBox(width: LiLook.moduleLeft),
                FeedAvatar(photo: person.photo, initials: person.initials, size: LiLook.modulePicture),
                const SizedBox(width: LiLook.moduleText - LiLook.moduleLeft - LiLook.modulePicture),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(person.name, style: LiType.moduleName, maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (headline != null && headline.isNotEmpty)
                        Text(headline, style: LiType.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                const SizedBox(width: LiLook.moduleTextGap),
                _Tick(on: picked),
                const SizedBox(width: LiLook.moduleRight),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// LinkedIn's round tick: a grey ring, its green filled in with a white check once ticked.
class _Tick extends StatelessWidget {
  const _Tick({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: SheetLook.tick,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? SheetLook.picked : null,
        border: on ? null : Border.all(color: LiLook.secondary, width: 1.5),
      ),
      child: on ? const Center(child: LiIcon(LiGlyph.check, size: 16, color: LiLook.white, stroke: 2)) : null,
    ),
  );
}

/// The share tiles (spec §5.3): 80 dp wide, 8 dp apart from x 0; a 48 dp #F4F2EE circle 16 dp in with a 24 dp glyph
/// at 75 % black; the label in 12 sp 400 #404040 centred 4.2 dp under it.
class _ShareRow extends StatelessWidget {
  const _ShareRow({required this.onShareVia, required this.onCopyLink});

  final VoidCallback onShareVia;
  final VoidCallback onCopyLink;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _ShareTile(key: const ValueKey('share-via'), glyph: LiGlyph.share, label: 'Share via', onTap: onShareVia),
      const SizedBox(width: LiLook.shareTileGap),
      _ShareTile(key: const ValueKey('copy-link'), glyph: LiGlyph.link, label: 'Copy link', onTap: onCopyLink),
    ],
  );
}

class _ShareTile extends StatelessWidget {
  const _ShareTile({super.key, required this.glyph, required this.label, required this.onTap});

  final LiGlyph glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: LiLook.shareTileWidth,
        child: Column(
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(color: LiLook.tile, shape: BoxShape.circle),
              child: SizedBox.square(
                dimension: LiLook.shareCircle,
                child: Center(
                  child: LiIcon(glyph, size: LiLook.menuIcon, color: LiLook.icon),
                ),
              ),
            ),
            const SizedBox(height: SheetLook.shareLabelGap),
            SizedBox(
              height: SheetLook.shareLabelBox,
              child: Text(label, style: LiType.shareTile, maxLines: 1, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    ),
  );
}
