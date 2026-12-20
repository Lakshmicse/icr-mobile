import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import '../timeline_scope.dart';
import 'sheet_look.dart';

/// LinkedIn's three bottom-sheet shells (spec §5, HOME_TIMELINE.md §1.10). Each opens with a 24 dp control bar holding
/// a 48 x 4 dp handle, over a black scrim at 60 %:
enum LiSheetShell {
  /// The post's ⋮ menu (Android's "Compose" sheet): 28 dp corners, a #1A1A1A handle 12.2 dp down, white down to the
  /// screen's foot (it covers the gesture area), as tall as its rows.
  menu,

  /// Repost and Send (Android's View-based sheet): 16 dp corners, a #191919 handle 9.9 dp down; it ends above the
  /// gesture area, where the scrim shows.
  action,

  /// Comments and Reactions: 8 dp corners, its top fixed at 73.1 dp on the reference phone (the status bar plus
  /// 49.1 dp), a #1A1A1A handle 12.2 dp down, ending above the gesture area (or the keyboard).
  list,
}

/// Opens [builder]'s content in [shell] on the root navigator, inside the same [TimelineController] and
/// [TimelineNav] as [context] (a sheet is built above the scope that provides them, HOME_TIMELINE.md §3). Answers what
/// the sheet was popped with.
///
/// The two are read before the sheet opens, never again from [context]: the card that opened a sheet may be gone by
/// the time the sheet rebuilds (a keyboard, a hide), and its context with it.
Future<T?> showLiSheet<T>(BuildContext context, {required LiSheetShell shell, required WidgetBuilder builder}) {
  final controller = context.read<TimelineController>();
  final nav = context.read<TimelineNav>();
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: LiLook.scrim,
    elevation: 0,
    // Material 3 caps a sheet at 640 dp wide; LinkedIn's run edge to edge on any phone.
    constraints: const BoxConstraints(),
    builder: (_) => TimelineScope(
      controller: controller,
      nav: nav,
      observeLifecycle: false,
      child: LiSheetFrame(
        shell: shell,
        child: Builder(builder: builder),
      ),
    ),
  );
}

/// The white surface, the corners and the handle of [shell] around [child] (see [LiSheetShell]). A [Material], so
/// the rows' ink shows on the sheet's white.
class LiSheetFrame extends StatelessWidget {
  const LiSheetFrame({super.key, required this.shell, required this.child});

  final LiSheetShell shell;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return switch (shell) {
      LiSheetShell.menu => Material(
        key: const ValueKey('li-sheet:menu'),
        color: LiLook.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(LiLook.menuSheetRadius)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const LiSheetHandle(top: LiLook.menuHandleTop, color: LiLook.text),
            child,
            const SizedBox(height: SheetLook.menuFootSpacer),
            // White under the gesture bar: the menu sheet covers it (spec §5, menu-post.png).
            SizedBox(height: media.viewPadding.bottom),
          ],
        ),
      ),
      LiSheetShell.action => _BelowSheet(
        // Above the keyboard while one is open (the Send sheet's search), else above the gesture area.
        foot: math.max(media.viewPadding.bottom, media.viewInsets.bottom),
        child: Material(
          key: const ValueKey('li-sheet:action'),
          color: LiLook.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(LiLook.actionSheetRadius)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LiSheetHandle(top: LiLook.actionHandleTop, color: LiLook.navInk),
              child,
            ],
          ),
        ),
      ),
      LiSheetShell.list => _ListFrame(child: child),
    };
  }
}

/// The comments' and reactions' shell: the sheet's top is fixed (spec §5.4: 73.1 dp on the reference phone, whose
/// status bar is 24 dp, so on any phone it is the status bar plus 49.1 dp), it ends above the gesture area or the
/// keyboard, and it keeps a messenger of its own so what it says shows over it, not under the scrim.
class _ListFrame extends StatelessWidget {
  const _ListFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final top = listSheetTopOf(context);
    final foot = math.max(media.viewPadding.bottom, media.viewInsets.bottom);
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // The frame sizes itself to the keyboard (the box rides on it); a Scaffold that resized too would do it twice.
        resizeToAvoidBottomInset: false,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Dismiss(height: top),
            Expanded(
              child: Material(
                key: const ValueKey('li-sheet:list'),
                color: LiLook.white,
                clipBehavior: Clip.antiAlias,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(LiLook.listSheetRadius)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const LiSheetHandle(top: LiLook.menuHandleTop, color: LiLook.text),
                    Expanded(child: child),
                  ],
                ),
              ),
            ),
            _Dismiss(height: foot),
          ],
        ),
      ),
    );
  }
}

/// Where a list sheet's top sits on this phone: 73.1 dp on the reference phone, i.e. its 24 dp status bar plus
/// 49.1 dp. The status bar is read from the view itself: a modal sheet's own media query has had its top padding
/// taken away.
double listSheetTopOf(BuildContext context) {
  final view = View.of(context);
  return LiLook.listSheetTop - LiLook.statusBar + view.viewPadding.top / view.devicePixelRatio;
}

/// [child] with a band of [foot] under it where the scrim shows (the gesture area, or the keyboard's room).
class _BelowSheet extends StatelessWidget {
  const _BelowSheet({required this.foot, required this.child});

  final double foot;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      child,
      _Dismiss(height: foot),
    ],
  );
}

/// A see-through band of the sheet's route that closes it, as the scrim around a sheet does.
class _Dismiss extends StatelessWidget {
  const _Dismiss({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => Navigator.of(context).maybePop(),
    child: SizedBox(height: height),
  );
}

/// The 24 dp control bar at a sheet's top with its 48 x 4 dp handle [top] below the sheet's edge (12.2 dp on the
/// menu, comments and reactions sheets, 9.9 dp on Repost and Send), in [color].
class LiSheetHandle extends StatelessWidget {
  const LiSheetHandle({super.key, required this.top, required this.color});

  final double top;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: LiLook.sheetHandleBar,
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: DecoratedBox(
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(SheetLook.handleRadius)),
          child: const SizedBox(width: LiLook.handleWidth, height: LiLook.handleHeight),
        ),
      ),
    ),
  );
}

/// A row of the post's ⋮ sheet and of the sheets drawn like it (spec §5.1): 48.4 dp, full width, a 24 dp glyph at
/// x 16, the words at x 48 in 14 sp 600 #404040, one line. [trailing] sits 16 dp from the right edge (a chosen
/// option's mark).
class LiMenuRow extends StatelessWidget {
  const LiMenuRow({super.key, required this.glyph, required this.label, required this.onTap, this.trailing});

  final LiGlyph glyph;
  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final end = trailing;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: LiLook.menuRow,
          child: Row(
            children: [
              const SizedBox(width: LiLook.menuIconLeft),
              LiIcon(glyph, size: LiLook.menuIcon),
              const SizedBox(width: LiLook.menuText - LiLook.menuIconLeft - LiLook.menuIcon),
              Expanded(
                child: Text(label, style: LiType.menuRow, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              ?end,
              const SizedBox(width: LiLook.sheetPad),
            ],
          ),
        ),
      ),
    );
  }
}

/// A full-width pill button of the Repost sheet (spec §5.2): 48.4 dp, fully rounded, a 24 dp glyph 4.2 dp before
/// 16 sp 600 words, the pair centred. [filled] is LinkedIn's blue with white words; otherwise a 1 dp blue outline on
/// white with blue words.
class LiSheetPill extends StatelessWidget {
  const LiSheetPill({
    super.key,
    required this.label,
    required this.onTap,
    this.glyph,
    this.filled = false,
    this.busy = false,
  });

  final String label;
  final LiGlyph? glyph;
  final bool filled;

  /// A request is on its way: a small spinner in place of the glyph, and no second tap.
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ink = filled ? LiLook.white : LiLook.blue;
    final mark = glyph;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: filled ? LiLook.blue : LiLook.white,
        shape: StadiumBorder(
          side: filled ? BorderSide.none : const BorderSide(color: LiLook.blue, width: LiLook.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy ? null : onTap,
          child: SizedBox(
            height: LiLook.sheetButton,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  SizedBox.square(
                    dimension: LiLook.menuIcon,
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: CircularProgressIndicator(strokeWidth: 2, color: ink),
                    ),
                  )
                else if (mark != null)
                  LiIcon(mark, size: LiLook.menuIcon, color: ink),
                if (busy || mark != null) const SizedBox(width: SheetLook.pillGlyphGap),
                Flexible(
                  child: Text(
                    label,
                    style: filled ? LiType.repostFilled : LiType.repostOutlined,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

/// Says [text] briefly at the foot of the screen (LinkedIn's confirmations: "Post saved", "Link copied"). [messenger]
/// is read before a sheet closes, so the words land on the page under it.
void liToast(ScaffoldMessengerState? messenger, String text) {
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 3)));
}
