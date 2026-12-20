import 'dart:async';

import 'package:flutter/material.dart';

import '../../feed/feed_models.dart';
import '../look/li_look.dart';
import '../look/reaction_art.dart';

/// LinkedIn's reaction picker: a white pill of the reactions' faces above the Like button, opened by holding Like
/// (HOME_TIMELINE.md §1.8). Not captured on Android, so sized from the brief and the website (`Reactions.tsx`): 40 dp
/// faces 4 dp apart in a pill with 6 dp around them and a soft shadow, start-aligned with the button 8 dp above it;
/// the face under the finger (or the one the reader already gave) lifted and enlarged, its name in a dark label above
/// it. A tap on a face reacts; a tap anywhere else, or Back, closes it.
///
/// The finger that opened it may keep going: sliding across the faces lifts each one in turn ([ReactionPickerSession.
/// move]) and lifting the finger off a face picks it ([ReactionPickerSession.release]), as on LinkedIn; lifted
/// anywhere else, the pill stays open for a tap.
class ReactionPickerSession {
  ReactionPickerSession._(this._feed, this.result, this._close);

  final _PickerFeed _feed;
  final VoidCallback _close;

  /// The reaction picked, or null when the picker closed without one.
  final Future<ReactionKind?> result;

  /// The finger that opened the picker moved to [global] (a point on the screen).
  void move(Offset global) => _feed.move(global);

  /// The finger was lifted at [global]: the face under it is picked.
  void release(Offset global) => _feed.release(global);

  /// Closes the picker without a reaction (the button that opened it is going away).
  void close() => _close();
}

/// The faces' size, the space between them and around them, the gap above the button, the lift and growth of the
/// face under the finger.
abstract final class ReactionPickerLook {
  static const face = 40.0;
  static const gap = 4.0;
  static const pad = 6.0;
  static const above = 8.0;
  static const lift = 6.0;
  static const grow = 1.25;

  /// How far over or under the pill a sliding finger still points at a face.
  static const reach = 6.0;

  /// The website's pill shadow (`0 0 0 1px rgba(0,0,0,.08), 0 4px 16px rgba(0,0,0,.18)`).
  static const shadow = [
    BoxShadow(color: Color(0x14000000), spreadRadius: 1),
    BoxShadow(color: Color(0x2E000000), offset: Offset(0, 4), blurRadius: 16),
  ];

  /// A face's name above it: 12 sp, 600, white on the primary ink.
  static final label = LiType.cta.copyWith(color: LiLook.white);
}

/// Opens the picker over [context], above [anchor] (the Like button's place on the screen). [kinds] are the faces
/// offered, in LinkedIn's order; [current] is the reader's reaction; each face carries the key
/// `<keyPrefix>:<API name>`.
///
/// It is an entry in the screen's overlay, not a route: pushing a route cancels every pointer on the screen
/// (`NavigatorState._cancelActivePointers`), which would cut off the finger still holding Like. Back closes it all
/// the same, by two hooks on the page under it while it is open:
/// * a pop entry that holds Back ([_PickerBack]). Without it Android never hands Back to the app on Home: the shell
///   lets Back leave the app there, so the framework tells the system it does not handle Back, and the system closed
///   the app over the open picker (device check, 1 Dec 2026). Holding it also closes the picker where a page handles
///   Back itself (the Forums tab's shell), which never reaches a local history entry;
/// * a local history entry, so a page whose own Back handler pops the route (the discussion page) closes the picker
///   and stays.
ReactionPickerSession openReactionPicker(
  BuildContext context, {
  required Rect anchor,
  ReactionKind? current,
  Iterable<ReactionKind> kinds = ReactionKind.values,
  String keyPrefix = 'li-reaction',
}) {
  final feed = _PickerFeed();
  final done = Completer<ReactionKind?>();
  final offered = [
    for (final kind in ReactionKind.values)
      if (kinds.contains(kind)) kind,
  ];
  final overlay = Overlay.of(context);
  final page = ModalRoute.of(context);
  LocalHistoryEntry? back;
  _PickerBack? hold;
  late final OverlayEntry entry;
  var open = true;

  void close(ReactionKind? kind, {bool fromBack = false}) {
    if (!open) return;
    open = false;
    entry.remove();
    final history = back;
    if (!fromBack && history != null) page?.removeLocalHistoryEntry(history);
    final held = hold;
    if (held != null) {
      // Back is the app's again at once; the entry leaves the page a moment later, because Back may be walking the
      // page's pop entries right now (a set that must not change under it).
      held.canPopNotifier.value = true;
      scheduleMicrotask(() {
        page?.unregisterPopEntry(held);
        held.canPopNotifier.dispose();
      });
    }
    // The feed may be telling its listeners right now (a finger lifted on a face): it goes once they are told.
    scheduleMicrotask(feed.dispose);
    done.complete(kind);
  }

  entry = OverlayEntry(
    builder: (_) => _Picker(
      anchor: anchor,
      kinds: offered,
      current: current,
      keyPrefix: keyPrefix,
      feed: feed,
      onPick: close,
      onDismiss: () => close(null),
    ),
  );
  overlay.insert(entry);
  if (page != null) {
    back = LocalHistoryEntry(onRemove: () => close(null, fromBack: true));
    page.addLocalHistoryEntry(back);
    page.registerPopEntry(hold = _PickerBack(() => close(null)));
  }
  return ReactionPickerSession._(feed, done.future, () => close(null));
}

/// Holds Back on the page while the picker is open, and closes the picker when Back comes: Android hands Back to the
/// app only while the page has an entry that cannot pop, and every entry on the page hears that Back came (the
/// shell's own handler included).
class _PickerBack extends PopEntry<Object?> {
  _PickerBack(this.onBack);

  final VoidCallback onBack;

  @override
  final ValueNotifier<bool> canPopNotifier = ValueNotifier(false);

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) => onBack();
}

/// The picker for a tap-only caller: the reaction picked, or null.
Future<ReactionKind?> pickReaction(
  BuildContext context, {
  required Rect anchor,
  ReactionKind? current,
  Iterable<ReactionKind> kinds = ReactionKind.values,
  String keyPrefix = 'li-reaction',
}) => openReactionPicker(context, anchor: anchor, current: current, kinds: kinds, keyPrefix: keyPrefix).result;

class _PickerFeed extends ChangeNotifier {
  Offset? hover;
  Offset? released;
  bool _disposed = false;

  void move(Offset global) {
    if (_disposed) return;
    hover = global;
    notifyListeners();
  }

  void release(Offset global) {
    if (_disposed) return;
    hover = null;
    released = global;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _Picker extends StatefulWidget {
  const _Picker({
    required this.anchor,
    required this.kinds,
    required this.current,
    required this.keyPrefix,
    required this.feed,
    required this.onPick,
    required this.onDismiss,
  });

  final Rect anchor;
  final List<ReactionKind> kinds;
  final ReactionKind? current;
  final String keyPrefix;
  final _PickerFeed feed;
  final ValueChanged<ReactionKind> onPick;
  final VoidCallback onDismiss;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> with SingleTickerProviderStateMixin {
  final _faces = <ReactionKind, GlobalKey>{};
  ReactionKind? _hovered;
  late final AnimationController _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 150))
    ..forward();

  _Picker get route => widget;

  @override
  void initState() {
    super.initState();
    for (final kind in route.kinds) {
      _faces[kind] = GlobalKey();
    }
    route.feed.addListener(_onFeed);
  }

  @override
  void dispose() {
    route.feed.removeListener(_onFeed);
    _fade.dispose();
    super.dispose();
  }

  /// The face under [global]: its column across the pill's row, a little over and under it (a finger sliding along
  /// it wanders up and down).
  ReactionKind? _faceAt(Offset global) {
    for (final entry in _faces.entries) {
      final box = entry.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      // The face and the gaps beside it, and a finger's width over and under the pill, but never as far as the
      // button 8 dp away: a finger lifted back on Like picks nothing.
      final column = Rect.fromLTRB(
        rect.left - ReactionPickerLook.gap / 2,
        rect.top - ReactionPickerLook.pad - ReactionPickerLook.reach,
        rect.right + ReactionPickerLook.gap / 2,
        rect.bottom + ReactionPickerLook.pad + ReactionPickerLook.reach,
      );
      if (column.contains(global)) return entry.key;
    }
    return null;
  }

  void _onFeed() {
    final feed = route.feed;
    final released = feed.released;
    if (released != null) {
      feed.released = null;
      final kind = _faceAt(released);
      if (kind != null) return _pick(kind);
      if (_hovered != null) setState(() => _hovered = null);
      return;
    }
    final hover = feed.hover;
    final kind = hover == null ? null : _faceAt(hover);
    if (kind != _hovered) setState(() => _hovered = kind);
  }

  void _pick(ReactionKind kind) {
    if (mounted) widget.onPick(kind);
  }

  @override
  Widget build(BuildContext context) {
    final kinds = route.kinds;
    const face = ReactionPickerLook.face;
    const gap = ReactionPickerLook.gap;
    const pad = ReactionPickerLook.pad;
    final width = kinds.length * face + (kinds.length - 1) * gap + 2 * pad;
    const height = face + 2 * pad;
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final anchor = route.anchor;
    final left = anchor.left.clamp(8.0, (screen.width - width - 8).clamp(8.0, double.infinity));
    var top = anchor.top - ReactionPickerLook.above - height;
    // No room above the button (it is at the top of the screen): under it.
    if (top < padding.top + 8 + face) top = anchor.bottom + ReactionPickerLook.above;
    return FadeTransition(
      opacity: CurvedAnimation(parent: _fade, curve: Curves.easeOut),
      child: Stack(
        children: [
          // Anywhere else closes it.
          Positioned.fill(
            child: Semantics(
              button: true,
              label: 'Close reactions',
              child: GestureDetector(
                key: const ValueKey('li-reaction-barrier'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onDismiss,
              ),
            ),
          ),
          Positioned(
            left: left,
            top: top,
            child: Container(
              key: const ValueKey('li-reaction-picker'),
              width: width,
              height: height,
              padding: const EdgeInsets.all(pad),
              decoration: BoxDecoration(
                color: LiLook.white,
                borderRadius: BorderRadius.circular(height / 2),
                boxShadow: ReactionPickerLook.shadow,
              ),
              child: Row(
                children: [
                  for (final (i, kind) in kinds.indexed) ...[
                    if (i > 0) const SizedBox(width: gap),
                    _Face(
                      key: _faces[kind],
                      kind: kind,
                      // The face under the finger, else the reader's own reaction, stands out.
                      raised: kind == (_hovered ?? route.current),
                      current: kind == route.current,
                      tapKey: ValueKey('${route.keyPrefix}:${reactionKindToApi(kind)}'),
                      onTap: () => _pick(kind),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One face of the pill: the reaction's art, lifted and enlarged with its name above it while the finger is over it.
class _Face extends StatelessWidget {
  const _Face({
    super.key,
    required this.kind,
    required this.raised,
    required this.current,
    required this.tapKey,
    required this.onTap,
  });

  final ReactionKind kind;
  final bool raised;
  final bool current;
  final Key tapKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const face = ReactionPickerLook.face;
    final name = reactionLabels[kind]!;
    return Semantics(
      container: true,
      button: true,
      selected: current,
      label: name,
      excludeSemantics: true,
      child: Tooltip(
        message: name,
        excludeFromSemantics: true,
        child: GestureDetector(
          key: tapKey,
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox.square(
            dimension: face,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                AnimatedSlide(
                  duration: const Duration(milliseconds: 120),
                  offset: Offset(0, raised ? -ReactionPickerLook.lift / face : 0),
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 120),
                    scale: raised ? ReactionPickerLook.grow : 1,
                    child: ReactionArt.badge(kind, face),
                  ),
                ),
                if (raised)
                  Positioned(
                    bottom: face + ReactionPickerLook.lift + 8,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: LiLook.text, borderRadius: BorderRadius.circular(4)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Text(name, style: ReactionPickerLook.label, maxLines: 1, softWrap: false),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
