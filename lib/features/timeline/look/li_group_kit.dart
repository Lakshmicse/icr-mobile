import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../data/timeline_models.dart' show groupedNumber;
import 'li_group_art.dart';
import 'li_icons.dart';
import 'li_look.dart';

/// The group screens' kit (docs/groups/GROUPS.md §6.4): LinkedIn's toolbar, tabs, pills, sheets, rows, toast, dialog,
/// fields and empty state as its group screens draw them (LI-OUT, LI-MEM), so every builder draws the same ones. It
/// lives beside the timeline's kit so the post card can draw the group look without importing the groups feature;
/// none of it reads a provider, and every word it shows is handed in by its caller.

/// Where a line of a style puts its first baseline below its top, and how tall the line is, as this host lays text
/// out (the test host measures Roboto on other metrics than a phone, HOME_TIMELINE.md §6). Text is placed by its
/// baselines, as LinkedIn's were measured.
abstract final class _Lines {
  static final _cache = <(TextStyle, double), (double, double)>{};

  static (double, double) _of(TextStyle style, TextScaler scaler) {
    final size = scaler.scale(style.fontSize ?? 14);
    return _cache.putIfAbsent((style, size), () {
      final painter = TextPainter(
        text: TextSpan(text: 'Hg', style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final ascent = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      final height = painter.height;
      painter.dispose();
      return (ascent, height);
    });
  }

  /// The first baseline's distance below a line's top.
  static double ascent(TextStyle style, TextScaler scaler) => _of(style, scaler).$1;

  /// The part of a line below its baseline.
  static double descent(TextStyle style, TextScaler scaler) {
    final (ascent, height) = _of(style, scaler);
    return height - ascent;
  }

  /// The space between a line of [above] and a line of [below] that puts their baselines [step] apart.
  static double gap(TextStyle above, TextStyle below, double step, TextScaler scaler) =>
      math.max(0, step - descent(above, scaler) - ascent(below, scaler));
}

/// The width [text] takes in [style] on one line.
double _widthOf(String text, TextStyle style, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// The height [text] in [style] takes laid out in [width] on at most [maxLines] lines, cut with "…" as a `Text` is.
double _heightOf(String text, TextStyle style, double width, int maxLines, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: maxLines,
    ellipsis: '…',
  )..layout(maxWidth: width);
  final height = painter.height;
  painter.dispose();
  return height;
}

// --- The toolbar (GROUPS.md §2.0; LI-OUT §2.2) ----------------------------------------------------------------------

/// What sits at a toolbar's left.
enum LiToolbarLeading {
  /// A back arrow, #666666 (`li-toolbar-back`, "Back").
  back,

  /// A close X, #666666, drawn to LinkedIn's 15.6 dp (`li-toolbar-close`, "Close").
  close,

  /// The create form's close: its box 4.2 dp in, a 14.9 dp X; the title takes LinkedIn's #1A1A1A, 0.4 dp higher.
  formClose,

  /// Nothing; [LiToolbar.middle] starts at the left edge, a title stays at x 72.
  none,
}

/// LinkedIn's group toolbar: white behind the status bar, then a 56 dp bar that never hides, with a leading button
/// (its glyph centred at x 28, y 28 under the bar's top, or 24.2 with [groupPlacement]: the group page, About, the
/// group search; the back is [LiGlyph.toolbarBack], LinkedIn's flatter arrow), a 20.4/500 #191919 title at x 72 with
/// its baseline 35.8 dp down, or a [middle] in its place (the group page's search look-alike), and [actions] at the
/// right ([LiToolbarAction]).
///
/// Its shadow is drawn over what lies under it, so a page puts [LiToolbarShadow] over its body's top
/// ([LiToolbarShadow.over]). As a `Scaffold.appBar` it is 56 dp plus the status bar, as an `AppBar` is.
class LiToolbar extends StatelessWidget implements PreferredSizeWidget {
  const LiToolbar({
    super.key,
    this.leading = LiToolbarLeading.back,
    this.groupPlacement = false,
    this.title,
    this.middle,
    this.actions = const [],
    this.onLeading,
    this.leadingKey,
  });

  final LiToolbarLeading leading;

  /// A page's own key for the leading button (GROUPS.md §7: `form-close`, `editor-back`), set around it; the button
  /// keeps the kit's `li-toolbar-back` / `li-toolbar-close` inside.
  final Key? leadingKey;

  /// The group page's placement of the leading glyph (centre 24.2 dp under the bar's top, screen y 48.2).
  final bool groupPlacement;

  final String? title;

  /// In place of the title: from the leading button's right edge (x 56) to the actions, the bar's full height.
  final Widget? middle;

  final List<Widget> actions;

  /// The leading button; `Navigator.maybePop` when none is given.
  final VoidCallback? onLeading;

  @override
  Size get preferredSize => const Size.fromHeight(LiLook.groupToolbar);

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final form = leading == LiToolbarLeading.formClose;
    final slot = switch (leading) {
      LiToolbarLeading.none => 0.0,
      LiToolbarLeading.formClose => LiLook.groupFormCloseInset + LiLook.groupToolbar,
      _ => LiLook.groupToolbar,
    };
    final text = title;
    final Widget centre =
        middle ??
        (text == null
            ? const SizedBox.shrink()
            : Padding(
                padding: EdgeInsets.only(
                  left: math.max(0, (form ? LiLook.groupFormTitleLeft : LiLook.groupToolbarTitleLeft) - slot),
                  right: actions.isEmpty ? 16 : 0,
                ),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Baseline(
                    baseline: form ? LiLook.groupFormTitleBaseline : LiLook.groupToolbarTitleBaseline,
                    baselineType: TextBaseline.alphabetic,
                    child: Semantics(
                      header: true,
                      child: Text(
                        text,
                        style: form ? LiType.toolbarTitle.copyWith(color: LiLook.text) : LiType.toolbarTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Material(
        key: const ValueKey('li-toolbar'),
        color: LiLook.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: top),
            SizedBox(
              height: LiLook.groupToolbar,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (leading != LiToolbarLeading.none)
                    KeyedSubtree(
                      key: leadingKey,
                      child: _LeadingButton(kind: leading, groupPlacement: groupPlacement, onTap: onLeading),
                    ),
                  Expanded(child: centre),
                  ...actions,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeadingButton extends StatelessWidget {
  const _LeadingButton({required this.kind, required this.groupPlacement, required this.onTap});

  final LiToolbarLeading kind;
  final bool groupPlacement;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final back = kind == LiToolbarLeading.back;
    final form = kind == LiToolbarLeading.formClose;
    // LinkedIn's toolbar arrow at 24 dp (16.4 x 12.6 dp of ink); the X drawn so its ink is LinkedIn's (15.6 dp, the
    // form's 14.9).
    final size = back ? 24.0 : (form ? LiLook.groupFormCloseGlyph : LiLook.groupCloseGlyph);
    final centreY = groupPlacement ? LiLook.groupPageToolbarGlyphY : LiLook.groupToolbarGlyphY;
    final VoidCallback press = onTap ?? () => Navigator.of(context).maybePop();
    return Padding(
      padding: EdgeInsets.only(left: form ? LiLook.groupFormCloseInset : 0),
      child: Semantics(
        container: true,
        button: true,
        label: back ? 'Back' : 'Close',
        onTap: press,
        excludeSemantics: true,
        child: InkResponse(
          key: ValueKey(back ? 'li-toolbar-back' : 'li-toolbar-close'),
          onTap: press,
          radius: 24,
          child: SizedBox(
            width: LiLook.groupToolbar,
            height: LiLook.groupToolbar,
            child: Stack(
              children: [
                Positioned(
                  left: LiLook.groupToolbarGlyphX - size / 2,
                  top: centreY - size / 2,
                  child: LiIcon(back ? LiGlyph.toolbarBack : LiGlyph.close, size: size, color: LiLook.secondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The toolbar's shadow: 17 px (6.5 dp) of black from 10 % to 0.4 %, one stop per pixel row (LI-OUT §2.2), drawn
/// over whatever lies under the bar (a cover darkens the same way). It ignores touches.
class LiToolbarShadow extends StatelessWidget {
  const LiToolbarShadow({super.key});

  static const height = LiLook.groupToolbarShadow;

  static final _ramp = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [for (final alpha in LiLook.toolbarShadowAlphas) Color.fromARGB(alpha, 0, 0, 0), const Color(0x00000000)],
    stops: [
      for (var i = 0; i < LiLook.toolbarShadowAlphas.length; i++) (i + 0.5) / LiLook.toolbarShadowAlphas.length,
      1,
    ],
  );

  /// [child] (a page's body, under its [LiToolbar]) with the shadow drawn over its top edge.
  static Widget over(Widget child) => Stack(
    fit: StackFit.passthrough,
    children: [
      child,
      const Positioned(top: 0, left: 0, right: 0, child: LiToolbarShadow()),
    ],
  );

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: DecoratedBox(decoration: BoxDecoration(gradient: _ramp)),
    ),
  );
}

/// A text action at a toolbar's right (LI-OUT §2.2, §3.1, §12.1): an 88 x 48 dp box. The Groups page's ("Create")
/// is 16/500 #404040, flush with the edge; the form's ([form]: "Create", "Save") 14/500 #0A66C2, #B3B3B3 while it
/// cannot be pressed (no [onTap]), 8.4 dp in. The words' caps are centred on the bar.
class LiToolbarAction extends StatelessWidget {
  const LiToolbarAction({super.key, required this.label, this.onTap, this.form = false, this.semanticLabel});

  final String label;
  final VoidCallback? onTap;
  final bool form;

  /// What a screen reader says ("Create a new group", "Create group"); the words when none is given.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final style = form ? (enabled ? LiType.formAction : LiType.formActionOff) : LiType.toolbarAction;
    return Padding(
      padding: EdgeInsets.only(right: form ? LiLook.groupFormActionRight : 0),
      child: Semantics(
        container: true,
        button: true,
        enabled: enabled,
        label: semanticLabel ?? label,
        onTap: onTap,
        excludeSemantics: true,
        child: Center(
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: LiLook.groupToolbarActionWidth),
              child: SizedBox(
                height: LiLook.groupToolbar - 2 * 4,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: LiLook.pillButtonPad),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Baseline(
                      // The 48 dp box sits 4 dp down the bar.
                      baseline: (form ? LiLook.groupFormActionBaseline : LiLook.groupToolbarActionBaseline) - 4,
                      baselineType: TextBaseline.alphabetic,
                      child: Text(label, style: style, maxLines: 1),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --- Tabs (GROUPS.md §2.1; LI-OUT §3.2) -------------------------------------------------------------------------------

/// LinkedIn's Groups-page tabs: left-aligned, each as wide as its words plus 12.2 dp a side, 14/500 #404040 and the
/// chosen one #01754F with a 2 dp #01754F underline its whole width, then a 1 dp #DFDEDA line across the screen. A
/// tab says "`<tab>`, Tab i of n" (`li-tab:<i>`). Too many for the width, they scroll sideways.
class LiTabRow extends StatelessWidget {
  const LiTabRow({super.key, required this.tabs, required this.index, required this.onTap, this.tabKeys});

  final List<String> tabs;
  final int index;
  final ValueChanged<int> onTap;

  /// A page's own key per tab, in order (GROUPS.md §7: `groups-tab:<name>`, `editor-tab:<id>`), set around each tab;
  /// the tab keeps the kit's `li-tab:<i>` inside.
  final List<Key>? tabKeys;

  @override
  Widget build(BuildContext context) => Material(
    color: LiLook.white,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: LiLook.groupTabRow,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < tabs.length; i++)
                  KeyedSubtree(
                    key: (tabKeys != null && i < tabKeys!.length) ? tabKeys![i] : null,
                    child: _Tab(
                      key: ValueKey('li-tab:$i'),
                      label: tabs[i],
                      chosen: i == index,
                      semanticLabel: '${tabs[i]}, Tab ${i + 1} of ${tabs.length}',
                      onTap: () => onTap(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(
          height: LiLook.hairline,
          child: ColoredBox(color: LiLook.tabDivider),
        ),
      ],
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({super.key, required this.label, required this.chosen, required this.semanticLabel, required this.onTap});

  final String label;
  final bool chosen;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: chosen,
    label: semanticLabel,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupTabPad),
            child: Baseline(
              baseline: LiLook.groupTabBaseline,
              baselineType: TextBaseline.alphabetic,
              child: Text(label, style: chosen ? LiType.tabSelected : LiType.tab, maxLines: 1),
            ),
          ),
          if (chosen)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: LiLook.groupTabUnderline,
              child: ColoredBox(color: LiLook.green),
            ),
        ],
      ),
    ),
  );
}

// --- Pills and round buttons (GROUPS.md §2.2.3, §6.4; LI-OUT §4.2, §4.4, §6.3, §14) -------------------------------

/// The looks of a group pill.
enum LiPillLook {
  /// #0A66C2 with white words and Join's ~2 dp shadow: Join, Invite, Manage, Accept on the page; Continue to group
  /// without the shadow ([LiGroupPill.shadow]).
  filled,

  /// White, a 1 dp #0A66C2 outline, blue words: Discover, Share, View note, Approve, Accept in a list, Try again.
  primary,

  /// White, a 1 dp #404040 outline, #404040 words: Requested, Joined, Withdraw, Unblock, a suggestion's "+ Join".
  secondary,

  /// White, a 1 dp #B2B2B2 outline, #404040 words: Recommended, a filter not set, Pin this post, Add Industry.
  choice,

  /// [choice] chosen: #01754F with white words (All, a set filter, the chosen range).
  choiceOn,

  /// A text button, 16/500 #666666: Ignore, Decline, Remove note.
  textGrey,

  /// A text button, 16/500 #404040: Reset.
  textDark,
}

/// A LinkedIn pill: 32 dp drawn in a 48 dp touch box (at least 48 wide), fully rounded, 16/500 words 12 dp in from
/// its ends, the words' baseline 22.3 dp down. With a [glyph] (16 dp, the words' colour) 4 dp before the words: a pill
/// as wide as its words centres the pair; a given [width] much wider than them centres the pair 2 dp left of the
/// middle (the top card's Join) and a tight one keeps the glyph at its padding with the words centred after it (the
/// guest footer's and a suggestion's Join). A [trailing] glyph sits 4 dp after the words, the three centred (a filter's
/// "Locations ▾", the form's "Add Industry +"). Without [onTap], or not [enabled], it is drawn at 40 % and inert.
class LiGroupPill extends StatelessWidget {
  const LiGroupPill({
    super.key,
    required this.label,
    required this.look,
    this.glyph,
    this.width,
    this.onTap,
    this.enabled = true,
    this.semanticLabel,
    this.strongShadow = false,
    this.shadow = true,
    this.trailing,
  });

  final String label;
  final LiPillLook look;
  final LiGlyph? glyph;

  /// A glyph after the words ([LiGlyph.caretDown] on a filter pill, [LiGlyph.plus] on "Add Industry").
  final LiGlyph? trailing;

  /// The drawn pill's width; its words' when none is given.
  final double? width;
  final VoidCallback? onTap;
  final bool enabled;

  /// What a screen reader says ("Join group"); the words when none is given.
  final String? semanticLabel;

  /// The guest footer's Join: a [LiPillLook.filled] pill with LinkedIn's stronger shadow (LI-OUT §4.6).
  final bool strongShadow;

  /// Whether a [LiPillLook.filled] pill casts its shadow. The welcome screen's "Continue to group" does not: LinkedIn's
  /// is flat on white (m02-welcome-end, LI-MEM §1.4), where its Join and Invite are raised.
  final bool shadow;

  /// The words' baseline below the drawn pill's top (LI-OUT §3.3: 22.1-22.5 dp on every pill measured).
  static const baseline = 58.5 * LiLook.refPx;

  static TextStyle styleOf(LiPillLook look) => switch (look) {
    LiPillLook.filled || LiPillLook.choiceOn => LiType.pillFilled,
    LiPillLook.primary => LiType.pillPrimary,
    LiPillLook.secondary || LiPillLook.choice || LiPillLook.textDark => LiType.pillSecondary,
    LiPillLook.textGrey => LiType.textButtonGrey,
  };

  @override
  Widget build(BuildContext context) {
    final active = enabled && onTap != null;
    final style = styleOf(look);
    final ink = style.color!;
    final mark = glyph;
    final scaler = MediaQuery.textScalerOf(context);
    const pad = LiLook.pillButtonPad;
    final after = trailing;
    final words = _widthOf(label, style, scaler);
    const glyphRoom = LiLook.groupPillGlyph + LiLook.groupPillGlyphGap;
    final content = words + (mark == null ? 0 : glyphRoom) + (after == null ? 0 : glyphRoom);
    final pillWidth = width ?? content + 2 * pad;
    final text = Baseline(
      baseline: baseline,
      baselineType: TextBaseline.alphabetic,
      child: Text(label, style: style, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false),
    );
    Widget icon(LiGlyph g) => Padding(
      padding: const EdgeInsets.only(top: (LiLook.groupPill - LiLook.groupPillGlyph) / 2),
      child: LiIcon(g, size: LiLook.groupPillGlyph, color: ink),
    );
    final Widget inside;
    if (after != null) {
      inside = Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: pad),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (mark != null) ...[icon(mark), const SizedBox(width: LiLook.groupPillGlyphGap)],
              Flexible(child: text),
              const SizedBox(width: LiLook.groupPillGlyphGap),
              icon(after),
            ],
          ),
        ),
      );
    } else if (mark == null) {
      inside = Padding(
        padding: const EdgeInsets.symmetric(horizontal: pad),
        child: Align(alignment: Alignment.topCenter, child: text),
      );
    } else if (width != null && width! - 2 * pad - content < 24) {
      inside = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: pad),
          icon(mark),
          const SizedBox(width: LiLook.groupPillGlyphGap),
          Expanded(
            child: Align(alignment: Alignment.topCenter, child: text),
          ),
          const SizedBox(width: pad),
        ],
      );
    } else {
      inside = Align(
        alignment: Alignment.topCenter,
        child: Transform.translate(
          offset: Offset(width == null ? 0 : -LiLook.groupPillGlyphShift, 0),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: pad),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                icon(mark),
                const SizedBox(width: LiLook.groupPillGlyphGap),
                Flexible(child: text),
              ],
            ),
          ),
        ),
      );
    }
    final (fill, side) = switch (look) {
      LiPillLook.filled => (LiLook.blue, BorderSide.none),
      LiPillLook.primary => (LiLook.white, const BorderSide(color: LiLook.blue, width: LiLook.hairline)),
      LiPillLook.secondary => (LiLook.white, const BorderSide(color: LiLook.icon, width: LiLook.hairline)),
      LiPillLook.choice => (LiLook.white, const BorderSide(color: LiLook.pillBorder, width: LiLook.hairline)),
      LiPillLook.choiceOn => (LiLook.green, BorderSide.none),
      LiPillLook.textGrey || LiPillLook.textDark => (const Color(0x00000000), BorderSide.none),
    };
    final shadows = shadow && look == LiPillLook.filled ? (strongShadow ? _strongPillShadow : _pillShadow) : null;
    Widget pill = DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: StadiumBorder(side: side),
        shadows: shadows,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: active ? onTap : null,
          child: SizedBox(width: pillWidth, height: LiLook.groupPill, child: inside),
        ),
      ),
    );
    if (!active) pill = Opacity(opacity: LiLook.groupDisabledOpacity, child: pill);
    return Semantics(
      container: true,
      button: true,
      enabled: active,
      label: semanticLabel ?? label,
      onTap: active ? onTap : null,
      excludeSemantics: true,
      child: _TouchBox(onTap: active ? onTap : null, width: math.max(48, pillWidth), child: pill),
    );
  }
}

/// A filled pill's shadow, fitted to LinkedIn's Join (`g05`) and Invite (`m03`): 20 % black, σ 1.5 dp, 1 dp down.
/// LinkedIn's lean with Android's light (darker on the left of a pill at the left, on the right of one at the right);
/// a fixed shadow takes their middle.
const _pillShadow = [BoxShadow(offset: Offset(0, 1), blurRadius: 1.73, color: Color(0x33000000))];

/// The guest footer's Join, raised further (`g09-feed-1`): 22 %, σ 2 dp, 3 dp down, 0.5 dp in.
const _strongPillShadow = [
  BoxShadow(offset: Offset(0, 3), blurRadius: 2.6, spreadRadius: -0.5, color: Color(0x38000000)),
];

/// A 48 dp-tall touch box around a smaller drawn control: a tap anywhere in it counts, the control's own ink shows
/// where the control is drawn.
class _TouchBox extends StatelessWidget {
  const _TouchBox({required this.onTap, required this.width, required this.child});

  final VoidCallback? onTap;
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: SizedBox(
      width: width,
      height: 48,
      child: Center(child: child),
    ),
  );
}

/// The round button of the top card's "•••" and the people rows' Message (LI-OUT §4.2, LI-MEM §6.3): a 32 dp white
/// circle with a 1 dp #404040 ring around a #404040 glyph (16 dp: the dots' 13 x 3 dp, the plane's 14.9 dp), in a
/// 48 dp touch box.
class LiRoundButton extends StatelessWidget {
  const LiRoundButton({
    super.key,
    required this.glyph,
    required this.onTap,
    required this.semanticLabel,
    this.glyphSize = 16,
  });

  final LiGlyph glyph;
  final VoidCallback onTap;
  final String semanticLabel;
  final double glyphSize;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: semanticLabel,
    onTap: onTap,
    excludeSemantics: true,
    child: _TouchBox(
      onTap: onTap,
      width: 48,
      child: DecoratedBox(
        decoration: const ShapeDecoration(
          color: LiLook.white,
          shape: CircleBorder(
            side: BorderSide(color: LiLook.icon, width: LiLook.hairline),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(
              dimension: LiLook.groupMoreCircle,
              child: Center(child: LiIcon(glyph, size: glyphSize)),
            ),
          ),
        ),
      ),
    ),
  );
}

// --- Sheets (GROUPS.md §2.0, §2.9; LI-MEM §3.1, §5; LI-OUT §2.5, §10) ----------------------------------------------

/// Opens [builder]'s rows in LinkedIn's groups sheet on the root navigator: white, 16 dp top corners, a 48 dp grip
/// bar with a 48 x 6 dp #191919 handle 21 dp down, then the rows, then 24 dp of white; it ends above the gesture area
/// (or the keyboard), where the 60 % scrim shows (`group-sheet`). It provides nothing: a builder that needs the
/// groups' or the timeline's providers wraps its rows itself (`GroupsScope.wrap`). Rows that may outgrow the screen
/// scroll inside it. Answers what the sheet was popped with.
Future<T?> showGroupSheet<T>(BuildContext context, {required WidgetBuilder builder}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  barrierColor: LiLook.scrim,
  elevation: 0,
  // Material 3 caps a sheet at 640 dp wide; LinkedIn's run edge to edge.
  constraints: const BoxConstraints(),
  builder: (_) => _GroupSheetFrame(child: Builder(builder: builder)),
);

class _GroupSheetFrame extends StatelessWidget {
  const _GroupSheetFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final foot = math.max(media.viewPadding.bottom, media.viewInsets.bottom);
    // The status bar is read from the view: a modal sheet's own media query has had its top padding taken away.
    final view = View.of(context);
    final statusBar = view.viewPadding.top / view.devicePixelRatio;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: math.max(0, media.size.height - statusBar - foot)),
          child: Material(
            key: const ValueKey('group-sheet'),
            color: LiLook.white,
            clipBehavior: Clip.antiAlias,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(LiLook.groupSheetRadius)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _GripBar(),
                Flexible(child: child),
                const SizedBox(height: LiLook.groupSheetFoot),
              ],
            ),
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).maybePop(),
          child: SizedBox(height: foot),
        ),
      ],
    );
  }
}

class _GripBar extends StatelessWidget {
  const _GripBar();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: LiLook.groupGripBar,
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(top: LiLook.groupHandleTop),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: LiLook.title,
            borderRadius: BorderRadius.all(Radius.circular(LiLook.groupHandleHeight / 2)),
          ),
          child: SizedBox(width: LiLook.groupHandleWidth, height: LiLook.groupHandleHeight),
        ),
      ),
    ),
  );
}

/// A page row of a groups sheet (the more, share and bell sheets, a My groups row's ⋮): 48 dp, a 24 dp #404040
/// [glyph] at x 24 and the words 14/500 #666666 at x 56 (at x 24 with no glyph), their baseline 29.3 dp down; a
/// [trailing] widget 24 dp from the right edge. [glyphSize] draws the glyph smaller, centred in its 24 dp box, where
/// LinkedIn's ink is smaller than the glyph's at 24 (the share sheet's paper plane, LI-MEM §8: 19.8 dp).
class GroupSheetRow extends StatelessWidget {
  const GroupSheetRow({super.key, this.glyph, required this.label, this.onTap, this.trailing, this.glyphSize = 24});

  final LiGlyph? glyph;
  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;
  final double glyphSize;

  @override
  Widget build(BuildContext context) {
    final mark = glyph;
    final end = trailing;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: LiLook.groupSheetRow,
            child: Row(
              children: [
                const SizedBox(width: LiLook.groupSheetGlyphLeft),
                if (mark != null) ...[
                  SizedBox.square(
                    dimension: 24,
                    child: Center(child: LiIcon(mark, size: glyphSize)),
                  ),
                  const SizedBox(width: LiLook.groupSheetTextLeft - LiLook.groupSheetGlyphLeft - 24),
                ],
                Expanded(
                  child: SizedBox(
                    height: LiLook.groupSheetRow,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Baseline(
                        baseline: LiLook.groupSheetRowBaseline,
                        baselineType: TextBaseline.alphabetic,
                        child: Text(label, style: LiType.sheetRowText, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                ),
                if (end != null) ...[const SizedBox(width: 8), end],
                const SizedBox(width: LiLook.groupSheetGlyphLeft),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of a group post's menu (LI-OUT §10): 48 dp, the 24 dp #404040 glyph centred in a 48 dp box at x 0, the
/// words 14/500 #666666 at x 48. Not [enabled] (a pin on its way), it is drawn at 40 % and inert. The menu adds 8 dp
/// of list padding ([LiLook.groupMenuPad]) under its last row.
class GroupMenuRow extends StatelessWidget {
  const GroupMenuRow({super.key, required this.glyph, required this.label, this.onTap, this.enabled = true});

  final LiGlyph glyph;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final active = enabled && onTap != null;
    Widget row = SizedBox(
      height: LiLook.groupSheetRow,
      child: Row(
        children: [
          SizedBox.square(
            dimension: LiLook.groupMenuGlyphBox,
            child: Center(child: LiIcon(glyph)),
          ),
          Expanded(
            child: SizedBox(
              height: LiLook.groupSheetRow,
              child: Align(
                alignment: Alignment.topLeft,
                child: Baseline(
                  baseline: LiLook.groupSheetRowBaseline,
                  baselineType: TextBaseline.alphabetic,
                  child: Text(label, style: LiType.sheetRowText, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ),
          const SizedBox(width: LiLook.groupSheetGlyphLeft),
        ],
      ),
    );
    if (!enabled) row = Opacity(opacity: LiLook.groupDisabledOpacity, child: row);
    return Semantics(
      container: true,
      button: true,
      enabled: active,
      label: label,
      onTap: active ? onTap : null,
      excludeSemantics: true,
      child: InkWell(onTap: active ? onTap : null, child: row),
    );
  }
}

/// A groups sheet's title (LI-MEM §5): 18/500 #191919 at x 24, one line with "…", on a 24 dp line right under the
/// grip bar (its baseline 19.4 dp down).
class GroupSheetTitle extends StatelessWidget {
  const GroupSheetTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: LiLook.groupSheetTitleRow,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSheetGlyphLeft),
      child: Align(
        alignment: Alignment.topLeft,
        child: Baseline(
          baseline: LiLook.groupSheetTitleBaseline,
          baselineType: TextBaseline.alphabetic,
          child: Semantics(
            header: true,
            child: Text(text, style: LiType.sheetTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
    ),
  );
}

/// A choice of the bell sheet (LI-MEM §5): the whole row is the radio. 48 dp (54.1 with a [sub] line), a 24 dp
/// #404040 glyph at x 24, the label 16/500 #404040 at x 64 with the sub-line 12/400 #666666 right under it, and
/// [GroupRadioMark] centred at x 371.4 in a 32 dp view 24 dp from the right edge.
class GroupChoiceRow extends StatelessWidget {
  const GroupChoiceRow({
    super.key,
    required this.glyph,
    required this.label,
    this.sub,
    required this.selected,
    required this.onTap,
  });

  final LiGlyph glyph;
  final String label;
  final String? sub;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final line = sub;
    final height = line == null ? LiLook.groupSheetRow : LiLook.groupChoiceRow;
    const textRight = LiLook.groupSheetGlyphLeft + LiLook.groupRadioView + 8;
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: line == null ? label : '$label, $line',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned(left: LiLook.groupSheetGlyphLeft, top: (height - 24) / 2, child: LiIcon(glyph)),
              Positioned(
                left: LiLook.groupChoiceTextLeft,
                right: textRight,
                top: 0,
                child: Baseline(
                  baseline: line == null ? LiLook.groupChoiceBaseline : LiLook.groupChoiceLabelBaseline,
                  baselineType: TextBaseline.alphabetic,
                  child: Text(label, style: LiType.choiceLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              if (line != null)
                Positioned(
                  left: LiLook.groupChoiceTextLeft,
                  right: textRight,
                  top: 0,
                  child: Baseline(
                    baseline: LiLook.groupChoiceSubBaseline,
                    baselineType: TextBaseline.alphabetic,
                    child: Text(line, style: LiType.choiceSub, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              Positioned(
                right: LiLook.groupSheetGlyphLeft,
                top: (height - LiLook.groupRadioView) / 2,
                width: LiLook.groupRadioView,
                height: LiLook.groupRadioView,
                child: Center(child: GroupRadioMark(selected: selected)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The bell sheet's radio (LI-MEM §5): a 20 dp ring of 2 dp, #404040; chosen, the ring #01754F around a 10 dp
/// #01754F dot with 3 dp of white between.
class GroupRadioMark extends StatelessWidget {
  const GroupRadioMark({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: LiLook.groupRadio,
    child: CustomPaint(
      painter: _RadioPainter(
        diameter: LiLook.groupRadio,
        stroke: LiLook.groupRadioStroke,
        dot: selected ? LiLook.groupRadioDot : 0,
        colour: selected ? LiLook.green : LiLook.icon,
      ),
    ),
  );
}

class _RadioPainter extends CustomPainter {
  const _RadioPainter({required this.diameter, required this.stroke, required this.dot, required this.colour});

  final double diameter;
  final double stroke;
  final double dot;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    canvas.drawCircle(
      centre,
      (diameter - stroke) / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = colour
        ..isAntiAlias = true,
    );
    if (dot > 0) {
      canvas.drawCircle(
        centre,
        dot / 2,
        Paint()
          ..color = colour
          ..isAntiAlias = true,
      );
    }
  }

  @override
  bool shouldRepaint(_RadioPainter old) =>
      old.diameter != diameter || old.stroke != stroke || old.dot != dot || old.colour != colour;
}

// --- The create form's controls (GROUPS.md §2.18; LI-OUT §12.5, §12.7) ------------------------------------------------

/// A radio option of the create form, set at the form's 24 dp margin (LI-OUT §12.5): a 20.6 dp ring of 1.9 dp
/// centred 16 dp in and 24 dp down (#404040; chosen, #01754F around a 9.5 dp dot; not [enabled], both #B3B3B3), the
/// label 14/400 #1A1A1A 56 dp in with its baseline 15.2 dp down and the [hint] 12/400 #666666 under it (its first
/// baseline 40.35 dp down, 14.48 dp a line); at least 48 dp tall. Alone, the label is centred on the ring.
class LiRadioOption extends StatelessWidget {
  const LiRadioOption({
    super.key,
    required this.label,
    this.hint,
    required this.selected,
    this.enabled = true,
    this.onTap,
  });

  final String label;
  final String? hint;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colour = !enabled ? LiLook.disabledLabel : (selected ? LiLook.green : LiLook.icon);
    final active = enabled && onTap != null;
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: active,
      label: hint == null ? label : '$label, $hint',
      onTap: active ? onTap : null,
      excludeSemantics: true,
      child: InkWell(
        onTap: active ? onTap : null,
        child: _FormOption(
          mark: CustomPaint(
            size: const Size.square(LiLook.groupRadioRing),
            painter: _RadioPainter(
              diameter: LiLook.groupRadioRing,
              stroke: LiLook.groupRadioRingStroke,
              dot: selected ? LiLook.groupRadioDotForm : 0,
              colour: colour,
            ),
          ),
          markSize: LiLook.groupRadioRing,
          markCentreX: LiLook.groupRadioRingCentreX - LiLook.groupFormSide,
          label: label,
          hint: hint,
        ),
      ),
    );
  }
}

/// A checkbox option of the create form (LI-OUT §12.7): [LiCheckbox] centred 24 dp in and 24 dp down, the label and
/// hint as [LiRadioOption]'s. The whole option toggles.
class LiCheckOption extends StatelessWidget {
  const LiCheckOption({
    super.key,
    required this.label,
    this.hint,
    required this.value,
    this.enabled = true,
    this.onChanged,
  });

  final String label;
  final String? hint;
  final bool value;
  final bool enabled;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    final active = enabled && change != null;
    final VoidCallback? toggle = active ? () => change(!value) : null;
    return Semantics(
      container: true,
      checked: value,
      enabled: active,
      label: hint == null ? label : '$label, $hint',
      onTap: toggle,
      excludeSemantics: true,
      child: InkWell(
        onTap: toggle,
        child: _FormOption(
          mark: LiCheckbox(value: value, enabled: enabled),
          markSize: LiLook.groupCheckbox,
          markCentreX: LiLook.groupCheckboxCentreX - LiLook.groupFormSide,
          label: label,
          hint: hint,
        ),
      ),
    );
  }
}

/// The layout the form's radio and checkbox options share: the mark centred [markCentreX] in and 24 dp down, the
/// words 56 dp in.
class _FormOption extends StatelessWidget {
  const _FormOption({
    required this.mark,
    required this.markSize,
    required this.markCentreX,
    required this.label,
    required this.hint,
  });

  final Widget mark;
  final double markSize;
  final double markCentreX;
  final String label;
  final String? hint;

  /// The hint's last line ends 3.5 dp under its baseline (LI-OUT §12.5: a three-line hint makes a 72.8 dp option).
  static const _foot = 3.5;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final line = hint;
    final labelBaseline = line == null
        ? LiLook.groupOptionMin / 2 + _capHalf(LiType.formStrong)
        : LiLook.groupOptionLabelBaseline;
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: math.max(0, labelBaseline - _Lines.ascent(LiType.formStrong, scaler))),
          child: Text(label, style: LiType.formStrong),
        ),
        if (line != null) ...[
          Padding(
            padding: EdgeInsets.only(
              top: _Lines.gap(
                LiType.formStrong,
                LiType.formOptionHint,
                LiLook.groupOptionHintBaseline - LiLook.groupOptionLabelBaseline,
                scaler,
              ),
            ),
            child: Text(line, style: LiType.formOptionHint),
          ),
          SizedBox(height: math.max(0, _foot - _Lines.descent(LiType.formOptionHint, scaler))),
        ],
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: LiLook.groupOptionMin),
      child: Stack(
        children: [
          Positioned(left: markCentreX - markSize / 2, top: LiLook.groupOptionMin / 2 - markSize / 2, child: mark),
          Padding(
            padding: const EdgeInsets.only(left: LiLook.groupOptionTextLeft - LiLook.groupFormSide),
            child: words,
          ),
        ],
      ),
    );
  }
}

/// Half a capital's height of [style] (Roboto's caps are 1456 of 2048 units), plus the fifth of a dp LinkedIn's centred
/// words sit lower by: where a single line's baseline goes to centre its caps on a row.
double _capHalf(TextStyle style) => (style.fontSize ?? 14) * 1456 / 2048 / 2 + 0.2;

/// The form's checkbox (LI-OUT §12.7): 18.3 dp, 2 dp corners; ticked, #01754F with a white tick; not, a 1.9 dp
/// #404040 outline; not [enabled], #B3B3B3. With [onChanged] a tap on it toggles; most rows toggle on their own tap
/// and leave it without one.
class LiCheckbox extends StatelessWidget {
  const LiCheckbox({super.key, required this.value, this.onChanged, this.enabled = true});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    final VoidCallback? toggle = enabled && change != null ? () => change(!value) : null;
    final box = SizedBox.square(
      dimension: LiLook.groupCheckbox,
      child: CustomPaint(
        painter: _CheckboxPainter(
          checked: value,
          colour: enabled ? LiLook.green : LiLook.disabledLabel,
          enabled: enabled,
        ),
      ),
    );
    if (toggle == null) return box;
    return Semantics(
      container: true,
      checked: value,
      enabled: true,
      onTap: toggle,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: toggle, child: box),
    );
  }
}

class _CheckboxPainter extends CustomPainter {
  const _CheckboxPainter({required this.checked, required this.colour, required this.enabled});

  final bool checked;
  final Color colour;
  final bool enabled;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = Radius.circular(LiLook.groupCheckboxRadius);
    if (checked) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, radius),
        Paint()
          ..color = colour
          ..isAntiAlias = true,
      );
      final s = size.width / 18.29;
      canvas.drawPath(
        Path()
          ..moveTo(4.2 * s, 9.4 * s)
          ..lineTo(7.6 * s, 12.7 * s)
          ..lineTo(14.2 * s, 5.9 * s),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.square
          ..color = LiLook.white
          ..isAntiAlias = true,
      );
    } else {
      const half = LiLook.groupRadioRingStroke / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius((Offset.zero & size).deflate(half), radius),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = LiLook.groupRadioRingStroke
          ..color = enabled ? LiLook.icon : LiLook.disabledLabel
          ..isAntiAlias = true,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckboxPainter old) => old.checked != checked || old.colour != colour || old.enabled != enabled;
}

// --- The toast (GROUPS.md §2.10.6, decision 40; LI-MEM §1.5) ---------------------------------------------------------

/// Says [text] in LinkedIn's toast (`li-toast`): a floating white card 8 dp from the sides and 8 dp above the gesture
/// area (or the keyboard), 48.4 dp tall (a second line grows it), a 1 dp #EBEBEB edge, 8 dp corners and a soft drop
/// shadow; the info glyph (#666666) 16 dp in, the words 14/400 #191919 48 dp in, set 0.2 dp tight, and a close X
/// (`li-toast-close`, "Close") 16 dp from its right. It stays 4 s; a new toast replaces the one on screen. It is laid
/// over every page on the root overlay, so it shows on whatever page is on top when the flow ends, and a page pushed
/// or popped while it shows leaves it on top.
void showGroupToast(BuildContext context, String text) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _Toasts.show(overlay, text);
}

/// The one toast on screen.
abstract final class _Toasts {
  static _ToastEntry? _current;

  static const duration = Duration(seconds: 4);

  static void show(OverlayState overlay, String text) {
    _current?.remove();
    late final _ToastEntry toast;
    toast = _ToastEntry(
      OverlayEntry(
        builder: (_) => _GroupToast(text: text, onClose: () => toast.remove()),
      ),
    );
    _current = toast;
    overlay.insert(toast.entry);
  }
}

class _ToastEntry {
  _ToastEntry(this.entry);

  final OverlayEntry entry;
  bool _removed = false;

  void remove() {
    if (_removed) return;
    _removed = true;
    if (_Toasts._current == this) _Toasts._current = null;
    // An overlay already torn down (a test's end, the app's) has let the entry go; removing it then is a no-op.
    entry.remove();
    entry.dispose();
  }
}

class _GroupToast extends StatefulWidget {
  const _GroupToast({required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  State<_GroupToast> createState() => _GroupToastState();
}

class _GroupToastState extends State<_GroupToast> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_Toasts.duration, widget.onClose);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final foot = math.max(media.viewPadding.bottom, media.viewInsets.bottom);
    return Positioned(
      left: LiLook.groupToastSide,
      right: LiLook.groupToastSide,
      bottom: foot + LiLook.groupToastBottom,
      child: Semantics(
        liveRegion: true,
        container: true,
        child: DecoratedBox(
          key: const ValueKey('li-toast'),
          // One white box with its edge and its shadow: a shadow under a box with no colour shows through it.
          decoration: BoxDecoration(
            color: LiLook.white,
            border: Border.all(color: LiLook.toastEdge, width: LiLook.hairline),
            borderRadius: const BorderRadius.all(Radius.circular(LiLook.groupToastRadius)),
            boxShadow: _toastShadow,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: LiLook.groupToastHeight),
              child: Row(
                children: [
                  const SizedBox(width: LiLook.groupToastGlyphLeft),
                  const LiIcon(LiGlyph.info, color: LiLook.secondary),
                  const SizedBox(width: LiLook.groupToastTextLeft - LiLook.groupToastGlyphLeft - 24),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(widget.text, style: LiType.toast),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    container: true,
                    button: true,
                    label: 'Close',
                    onTap: widget.onClose,
                    excludeSemantics: true,
                    child: InkResponse(
                      key: const ValueKey('li-toast-close'),
                      onTap: widget.onClose,
                      radius: 20,
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Center(child: LiIcon(LiGlyph.close, size: 16, color: LiLook.secondary)),
                      ),
                    ),
                  ),
                  // The close glyph's 16 dp box ends 16 dp inside the card.
                  const SizedBox(width: LiLook.groupToastCloseRight - 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The toast's soft drop shadow (LI-MEM §1.5: #C9C9C9 at its foot fading over ~20 dp, ~8 dp at the sides): a faint
/// close one all round (6 %, σ 1.5 dp) and a soft one 10 dp down (20 %, σ 6 dp), fitted to `m16-left.png`'s rows and
/// columns of shadow (every sample within 3 levels).
const _toastShadow = [
  BoxShadow(blurRadius: 1.73, color: Color(0x0F000000)),
  BoxShadow(offset: Offset(0, 10), blurRadius: 9.53, color: Color(0x33000000)),
];

// --- The dialog (GROUPS.md §2.10.7, decision 41; LI-MEM §11.3) --------------------------------------------------------

/// Asks LinkedIn's way (`li-dialog`): over a 60 % scrim, a white box 358.1 dp wide (26.7 dp from the sides on the
/// reference phone), 8 dp corners, a soft shadow; [title] 20/500 #191919 24 dp in, its baseline 39.2 dp down; 8 dp;
/// [message] 16/400 #191919 at 18.75 dp; a 56.4 dp row of two text buttons, [cancel] (`li-dialog-cancel`) then
/// [action] (`li-dialog-confirm`) 8 dp after it, both 14/500 #666666 tracked 1.26, sentence case, the last 12.2 dp
/// inside the right edge. The action is never coloured. Answers true for the action, false otherwise.
Future<bool> showLiDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  String cancel = 'Cancel',
}) async {
  final answer = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierColor: LiLook.scrim,
    builder: (_) => _LiDialog(title: title, message: message, action: action, cancel: cancel),
  );
  return answer ?? false;
}

class _LiDialog extends StatelessWidget {
  const _LiDialog({required this.title, required this.message, required this.action, required this.cancel});

  final String title;
  final String message;
  final String action;
  final String cancel;

  /// The buttons' row starts 4.4 dp under the message's last baseline, its 48 dp buttons 4.1 dp down it.
  static const _rowAfterBaseline = 11.5 * LiLook.refPx;
  static const _buttonTop = 10.8 * LiLook.refPx;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final width = math.min(
      LiLook.groupDialogWidth,
      math.max(0.0, MediaQuery.sizeOf(context).width - 2 * LiLook.groupDialogMargin),
    );
    return Center(
      child: SizedBox(
        width: width,
        child: DecoratedBox(
          key: const ValueKey('li-dialog'),
          decoration: const BoxDecoration(
            color: LiLook.white,
            borderRadius: BorderRadius.all(Radius.circular(LiLook.groupDialogRadius)),
            boxShadow: _dialogShadow,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    LiLook.groupDialogPad,
                    math.max(0, LiLook.groupDialogTitleBaseline - _Lines.ascent(LiType.dialogTitle, scaler)),
                    LiLook.groupDialogPad,
                    0,
                  ),
                  child: Semantics(header: true, child: Text(title, style: LiType.dialogTitle)),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    LiLook.groupDialogPad,
                    _Lines.gap(
                      LiType.dialogTitle,
                      LiType.dialogText,
                      LiLook.groupDialogTextBaseline - LiLook.groupDialogTitleBaseline,
                      scaler,
                    ),
                    LiLook.groupDialogPad,
                    0,
                  ),
                  child: Text(message, style: LiType.dialogText),
                ),
                SizedBox(height: math.max(0, _rowAfterBaseline - _Lines.descent(LiType.dialogText, scaler))),
                SizedBox(
                  height: LiLook.groupDialogButtons,
                  child: Padding(
                    padding: const EdgeInsets.only(top: _buttonTop, right: LiLook.groupDialogButtonsRight),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _DialogButton(
                          key: const ValueKey('li-dialog-cancel'),
                          label: cancel,
                          onTap: () => Navigator.of(context).pop(false),
                        ),
                        const SizedBox(width: LiLook.groupDialogButtonPad),
                        _DialogButton(
                          key: const ValueKey('li-dialog-confirm'),
                          label: action,
                          onTap: () => Navigator.of(context).pop(true),
                        ),
                      ],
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

/// The dialog's soft shadow over the scrim, fitted to `m15-leave-confirm.png` (every sample within 2 levels): a faint
/// one all round (4 %, σ 4 dp) and a wide one 16 dp down and 2 dp in (20 %, σ 14 dp).
const _dialogShadow = [
  BoxShadow(blurRadius: 6.06, color: Color(0x0A000000)),
  BoxShadow(offset: Offset(0, 16), blurRadius: 23.38, spreadRadius: -2, color: Color(0x33000000)),
];

class _DialogButton extends StatelessWidget {
  const _DialogButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(4)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: LiLook.groupDialogButtonMin),
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupDialogButtonPad),
            child: Align(
              alignment: Alignment.topCenter,
              widthFactor: 1,
              child: Baseline(
                baseline: LiLook.groupDialogButtonBaseline,
                baselineType: TextBaseline.alphabetic,
                child: Text(label, style: LiType.dialogButton, maxLines: 1),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// --- Fields (GROUPS.md §2.1.3, §2.11, §2.18; LI-OUT §12.3; LI-MEM §6.2) ------------------------------------------------

/// The create form's field (LI-OUT §12.3), set at the form's 24 dp margin: the [label] 16/400 #666666 where the words
/// go (its baseline 40.75 dp down) until the field has the focus or words, then 12/400 above them; the words 16/400
/// #191919; a 2 px #404040 line 48.4 dp down under one line (2 dp #0A66C2 with the focus, #CC1016 with a problem);
/// under it the [helper] 12/400 #666666 (its baseline 74.3 dp down), or the [error] in its place in #CC1016, with
/// "{used}/{max}" at its right when there is a [maxLength] and [counter] is on. Words past [maxLength] are cut. A
/// [hint] is a placeholder shown while the field is empty and its label (if any) has floated.
class LiUnderlineField extends StatefulWidget {
  const LiUnderlineField({
    super.key,
    this.label,
    this.helper,
    this.error,
    this.controller,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    this.keyboardType,
    this.onChanged,
    this.counter = true,
    this.hint,
    this.focusNode,
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
    this.inputFormatters,
    this.enabled = true,
    this.textCapitalization = TextCapitalization.none,
  });

  final String? label;
  final String? helper;
  final String? error;
  final TextEditingController? controller;
  final int? maxLength;

  /// Null grows with the words (a description, rules).
  final int? maxLines;
  final int? minLines;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  /// "{used}/{max}" at the helper line's right while there is a [maxLength].
  final bool counter;
  final String? hint;
  final FocusNode? focusNode;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;
  final TextCapitalization textCapitalization;

  @override
  State<LiUnderlineField> createState() => _LiUnderlineFieldState();
}

class _LiUnderlineFieldState extends State<LiUnderlineField> {
  TextEditingController? _ownController;
  FocusNode? _ownFocus;

  TextEditingController get _controller => widget.controller ?? (_ownController ??= TextEditingController());
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
    _focus.addListener(_changed);
  }

  @override
  void didUpdateWidget(LiUnderlineField old) {
    super.didUpdateWidget(old);
    final oldController = old.controller ?? _ownController;
    if (oldController != _controller) {
      oldController?.removeListener(_changed);
      _controller.addListener(_changed);
    }
    final oldFocus = old.focusNode ?? _ownFocus;
    if (oldFocus != _focus) {
      oldFocus?.removeListener(_changed);
      _focus.addListener(_changed);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    _focus.removeListener(_changed);
    _ownController?.dispose();
    _ownFocus?.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final focused = _focus.hasFocus;
    final filled = _controller.text.isNotEmpty;
    final label = widget.label;
    final problem = widget.error;
    final floated = label == null || focused || filled;
    final max = widget.maxLength;
    final wordsTop = math.max(0.0, LiLook.groupFieldLabelBaseline - _Lines.ascent(LiType.groupField, scaler));
    // The line sits 48.4 dp down under one line of words, and moves down with every further line.
    final lineGap = math.max(
      0.0,
      LiLook.groupFieldUnderline - LiLook.groupFieldLabelBaseline - _Lines.descent(LiType.groupField, scaler),
    );
    final lineColour = problem != null ? LiLook.error : (focused ? LiLook.blue : LiLook.icon);
    final lineWidth = focused ? LiLook.groupUnderlineFocused : LiLook.groupUnderline;
    final placeholder = widget.hint;
    final field = TextField(
      controller: _controller,
      focusNode: _focus,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      style: LiType.groupField,
      cursorColor: LiLook.blue,
      cursorWidth: 2,
      maxLines: widget.maxLines,
      minLines: widget.minLines,
      keyboardType: widget.keyboardType ?? (widget.maxLines == 1 ? TextInputType.text : TextInputType.multiline),
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      inputFormatters: [...?widget.inputFormatters, if (max != null) LengthLimitingTextInputFormatter(max)],
      decoration: InputDecoration.collapsed(
        hintText: floated && !filled ? placeholder : null,
        hintStyle: LiType.groupFieldHint,
      ),
    );
    final helperText = problem ?? widget.helper;
    final counterText = widget.counter && max != null
        ? '${groupedNumber(_controller.text.characters.length)}/${groupedNumber(max)}'
        : null;
    return Semantics(
      label: label,
      hint: widget.helper,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupFieldInset),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: wordsTop, bottom: lineGap),
                  child: field,
                ),
                if (label != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: IgnorePointer(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: floated ? 1 : 0),
                        duration: const Duration(milliseconds: 150),
                        curve: Curves.easeOut,
                        builder: (context, t, _) => Baseline(
                          baseline:
                              LiLook.groupFieldLabelBaseline +
                              (LiLook.groupFieldFloatBaseline - LiLook.groupFieldLabelBaseline) * t,
                          baselineType: TextBaseline.alphabetic,
                          child: Text(
                            label,
                            style: TextStyle.lerp(LiType.groupFieldHint, LiType.formLabelFloat, t),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupFieldInset),
            child: SizedBox(
              height: lineWidth,
              child: ColoredBox(color: lineColour),
            ),
          ),
          if (helperText != null || counterText != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                LiLook.groupFieldHelperInset,
                math.max(
                  0,
                  LiLook.groupFieldHelperBaseline -
                      LiLook.groupFieldUnderline -
                      lineWidth -
                      _Lines.ascent(LiType.formHelper, scaler),
                ),
                LiLook.groupFieldHelperInset,
                0,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: helperText == null
                        ? const SizedBox.shrink()
                        : Text(helperText, style: problem != null ? LiType.formError : LiType.formHelper),
                  ),
                  if (counterText != null) ...[const SizedBox(width: 8), Text(counterText, style: LiType.formHelper)],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The search row of a list (the Discover tab, the people pages; LI-MEM §6.2): 48.4 dp with its full-width 1 dp
/// #E8E8E8 line at the foot; the magnifier (#666666, a 19.8 dp ink) in a 24 dp box at x 12.2; an underlined field
/// from x 52.2 to 3.8 dp short of the right edge, its words 14/400 #191919 8 dp in (the [hint] 14/400 #666666), their
/// baseline 29.7 dp down, the 2 px #404040 line 37.3 dp down; a 16 dp X (#666666) at the right while words are typed,
/// which clears them ([onChanged] with "" and [onClear]).
class LiListSearchRow extends StatefulWidget {
  const LiListSearchRow({
    super.key,
    required this.hint,
    required this.controller,
    this.onChanged,
    this.onClear,
    this.focusNode,
    this.autofocus = false,
    this.onSubmitted,
    this.fieldKey,
    this.clearKey,
  });

  final String hint;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final FocusNode? focusNode;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;

  /// Keys for the field and the X (`groups-search`, `groups-search-clear`; `people-search`).
  final Key? fieldKey;
  final Key? clearKey;

  @override
  State<LiListSearchRow> createState() => _LiListSearchRowState();
}

class _LiListSearchRowState extends State<LiListSearchRow> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(LiListSearchRow old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged?.call('');
    widget.onClear?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final typed = widget.controller.text.isNotEmpty;
    final top = math.max(0.0, LiLook.groupSearchBaseline - _Lines.ascent(LiType.listSearch, scaler));
    const rowWithoutLine = LiLook.groupSearchRow - LiLook.hairline;
    const fieldRight = LiLook.groupFieldInset;
    return Material(
      color: LiLook.white,
      child: SizedBox(
        height: LiLook.groupSearchRow,
        child: Stack(
          children: [
            Positioned(
              left: LiLook.groupSide,
              top: (rowWithoutLine - 24) / 2,
              width: 24,
              height: 24,
              child: const OverflowBox(
                maxWidth: LiLook.groupSearchGlyph,
                maxHeight: LiLook.groupSearchGlyph,
                child: LiIcon(LiGlyph.search, size: LiLook.groupSearchGlyph, color: LiLook.secondary),
              ),
            ),
            Positioned(
              left: LiLook.groupSearchTextLeft,
              right: fieldRight + (typed ? 40 : 8),
              top: top,
              child: TextField(
                key: widget.fieldKey,
                controller: widget.controller,
                focusNode: widget.focusNode,
                autofocus: widget.autofocus,
                style: LiType.listSearch,
                cursorColor: LiLook.blue,
                cursorWidth: 2,
                maxLines: 1,
                textInputAction: TextInputAction.search,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                decoration: InputDecoration.collapsed(hintText: widget.hint, hintStyle: LiType.listSearchHint),
              ),
            ),
            Positioned(
              left: LiLook.groupSearchFieldLeft,
              right: fieldRight,
              top: LiLook.groupSearchUnderline,
              height: LiLook.groupUnderline,
              child: const ColoredBox(color: LiLook.icon),
            ),
            if (typed)
              Positioned(
                right: fieldRight,
                top: LiLook.groupSearchBaseline - 4.98 - 20,
                width: 40,
                height: 40,
                child: Semantics(
                  container: true,
                  button: true,
                  label: 'Clear',
                  onTap: _clear,
                  excludeSemantics: true,
                  child: InkResponse(
                    key: widget.clearKey,
                    onTap: _clear,
                    radius: 20,
                    child: const Center(child: LiIcon(LiGlyph.close, size: 16, color: LiLook.secondary)),
                  ),
                ),
              ),
            const Positioned(
              left: 0,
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

/// A notice over a list or a form (`li-notice`): a #F2F2F2 block, 12 dp of padding, the info glyph #3D3D3D, the
/// [text] 12/400 #616161 at 14.48 dp ("Ana Rao: This person cannot be invited.", the API's sentence on a refusal).
class LiNoticeBlock extends StatelessWidget {
  const LiNoticeBlock(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => ColoredBox(
    key: const ValueKey('li-notice'),
    color: LiLook.fieldFill,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LiIcon(LiGlyph.info, size: 16, color: LiLook.fieldIcon),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: LiType.noticeText)),
        ],
      ),
    ),
  );
}

// --- Cards and rows on a group's pages (GROUPS.md §2.2, §2.7, §2.13; LI-OUT §4.3, §6) -------------------------------

/// A white card on a group page's ground: the [title] 20/700 #191919 at x 12.2 with its baseline 33.9 dp under the
/// card's top in a 51.4 dp header (39.2 dp for the page's last card, [lastHeader]), then [child], then a [footer]
/// ([LiFooterLink]) after a full-width 1 dp #E8E8E8 line.
class LiCardSection extends StatelessWidget {
  const LiCardSection({super.key, this.title, required this.child, this.footer, this.lastHeader = false});

  final String? title;
  final Widget child;
  final Widget? footer;
  final bool lastHeader;

  @override
  Widget build(BuildContext context) {
    final heading = title;
    final foot = footer;
    return ColoredBox(
      color: LiLook.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (heading != null)
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: lastHeader ? LiLook.groupHeaderBoxLast : LiLook.groupHeaderBox),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Baseline(
                    baseline: LiLook.groupHeaderBaseline,
                    baselineType: TextBaseline.alphabetic,
                    child: Semantics(header: true, child: Text(heading, style: LiType.cardHeader)),
                  ),
                ),
              ),
            ),
          child,
          if (foot != null) ...[const LiDivider(), foot],
        ],
      ),
    );
  }
}

/// A 1 dp (3 px) #E8E8E8 line, full width or from [left] to [right] dp short of the edges.
class LiDivider extends StatelessWidget {
  const LiDivider({super.key, this.left = 0, this.right = 0, this.color = LiLook.divider});

  final double left;
  final double right;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: left, right: right),
    child: SizedBox(
      height: LiLook.hairline,
      width: double.infinity,
      child: ColoredBox(color: color),
    ),
  );
}

/// A card's footer (LI-OUT §4.3, §6.2): a 48 dp row of 16/500 #0A66C2 words centred on the screen with their
/// [glyph] hanging after them in the same blue ("Show all" →, 7.2 dp after; "Show N more admins" ⌄, 8 dp after),
/// the words' baseline 30.1 dp down.
class LiFooterLink extends StatelessWidget {
  const LiFooterLink({
    super.key,
    required this.label,
    this.glyph = LiGlyph.arrowRight,
    required this.onTap,
    this.semanticLabel,
  });

  final String label;

  /// [LiGlyph.arrowRight] (drawn at 16 dp) or [LiGlyph.chevronDown] (24 dp).
  final LiGlyph glyph;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final chevron = glyph == LiGlyph.chevronDown;
    final size = chevron ? 24.0 : 16.0;
    // From the words' box to the glyph's: the measured gap between the inks, less the glyph's own inset in its box
    // and the ~1.5 dp the words' box runs past their last letter's ink (measured against g05's "Show all").
    const trailing = 1.5;
    final gap = chevron ? LiLook.groupFooterChevronGap - 3.45 - trailing : LiLook.groupFooterArrowGap - 1.71 - trailing;
    // The glyph's middle level with the words' caps.
    final glyphTop = LiLook.groupFooterBaseline - _capHalf(LiType.footerLink) - size / 2 + 0.2;
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel ?? label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: LiLook.groupFooterRow,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // As wide as what hangs after the words, so the words themselves sit in the middle.
              SizedBox(width: gap + size),
              Flexible(
                child: Baseline(
                  baseline: LiLook.groupFooterBaseline,
                  baselineType: TextBaseline.alphabetic,
                  child: Text(label, style: LiType.footerLink, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              SizedBox(width: gap),
              Padding(
                padding: EdgeInsets.only(top: glyphTop),
                child: LiIcon(glyph, size: size, color: LiLook.blue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The members row's faces (LI-MEM §2.4): up to the given photos, 32 dp each, each 20.2 dp after the one before and
/// drawn over it, with no ring. A face with a photo draws it; one without is LinkedIn's ghost ([LiGhostAvatar]),
/// whether the person is read yet or not, as LinkedIn's pile has no letters for the next face to cut (each covers
/// 11.8 dp of the one before). [initials] are only what a photo that fails to load falls back to.
class LiFacePile extends StatelessWidget {
  const LiFacePile({
    super.key,
    required this.photos,
    required this.initials,
    this.size = LiLook.groupFace,
    this.step = LiLook.groupFaceStep,
  });

  final List<FeedPicture?> photos;
  final List<String> initials;
  final double size;
  final double step;

  /// The pile's width for [count] faces.
  static double widthFor(int count, {double size = LiLook.groupFace, double step = LiLook.groupFaceStep}) =>
      count <= 0 ? 0 : size + step * (count - 1);

  @override
  Widget build(BuildContext context) {
    final count = photos.length;
    return ExcludeSemantics(
      child: SizedBox(
        width: widthFor(count, size: size, step: step),
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < count; i++)
              Positioned(left: i * step, top: 0, child: _face(photos[i], i < initials.length ? initials[i] : '')),
          ],
        ),
      ),
    );
  }

  Widget _face(FeedPicture? photo, String letters) {
    if (photo == null) return LiGhostAvatar(size: size);
    return FeedAvatar(photo: photo, initials: letters, size: size);
  }
}

/// LinkedIn's photo-less member (LI-OUT §6.2, the home spec's ghost): a #E6E3DD disc with a #778FA5 head over
/// #9DB3C7 shoulders. The group screens draw it for every person without a photo (a face pile's, an admin's, a
/// member's row), as LinkedIn does, and for a face not read yet.
class LiGhostAvatar extends StatelessWidget {
  const LiGhostAvatar({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const CustomPaint(painter: _GhostPainter()),
  );
}

class _GhostPainter extends CustomPainter {
  const _GhostPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final centre = size.center(Offset.zero);
    final disc = Path()..addOval(Rect.fromCircle(center: centre, radius: r));
    canvas.save();
    canvas.clipPath(disc);
    canvas.drawPath(disc, Paint()..color = LiLook.ghostDisc);
    canvas.drawOval(
      Rect.fromCenter(center: centre + Offset(0, r * 0.98), width: r * 1.36, height: r * 1.2),
      Paint()..color = LiLook.ghostBody,
    );
    canvas.drawCircle(centre + Offset(0, -r * 0.14), r * 0.38, Paint()..color = LiLook.ghostHead);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GhostPainter old) => false;
}

/// A row that opens a page, with a [LiGlyph.chevronRight] (6.9 x 13 dp of #404040 ink, its right edge 16 dp from the
/// screen's) and a [count] 14/500 #0A66C2 8 dp before it when above 0. Without a [glyph] it is the group page's
/// waiting row (GROUPS.md §2.2.3): 48 dp, the words 14/400 #1A1A1A at x 12.2. With one it is a Manage row (§2.13):
/// 48 dp (54.1 with a [sub] line), the 24 dp #404040 glyph at x 24, the words 16/500 #404040 at x 64, the sub-line
/// 12/400 #666666 under them, on one line cut with "…", or on up to [subLines] lines, the row a 12 sp line taller for
/// each it takes beyond the first (the glyph and the chevron stay on the row's middle).
class LiChevronRow extends StatelessWidget {
  const LiChevronRow({
    super.key,
    required this.label,
    this.count,
    required this.onTap,
    this.glyph,
    this.sub,
    this.subLines = 1,
  });

  final String label;
  final int? count;
  final VoidCallback onTap;
  final LiGlyph? glyph;
  final String? sub;

  /// The most lines [sub] may take: Manage's "Automatic member approval" says its setting's sentence whole on up to
  /// four (two on the 411 dp reference phone; up to three on a 360 dp one or with text at 130 %; four on a 320 dp one
  /// with text at 110 %).
  final int subLines;

  /// The chevron's 24 dp box ends 7.45 dp from the right edge, so its ink (8.55 dp inside the box's right) ends 16 dp
  /// from it; the count ends 8 dp before the ink.
  static const _chevronRight = 16 - 8.55;
  static const _countGap = 8 - 8.55 + 24 - 15.45;

  /// The sub-line stops this far from the row's right edge, before the chevron.
  static const _subRight = 56.0;

  @override
  Widget build(BuildContext context) {
    final line = glyph == null ? null : sub;
    if (line == null || subLines <= 1) return _row(LiLook.groupChoiceRow);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - LiLook.groupChoiceTextLeft - _subRight;
        final grown = width.isFinite && width > 0
            ? _heightOf(line, LiType.choiceSub, width, subLines, scaler) -
                  _heightOf(line, LiType.choiceSub, width, 1, scaler)
            : 0.0;
        return _row(LiLook.groupChoiceRow + math.max(0, grown));
      },
    );
  }

  /// The row, [subHeight] tall when it has a sub-line.
  Widget _row(double subHeight) {
    final mark = glyph;
    final line = mark == null ? null : sub;
    final height = line == null ? LiLook.groupSheetRow : subHeight;
    final shown = count != null && count! > 0 ? groupedNumber(count!) : null;
    final words = mark == null
        ? Baseline(
            baseline: LiLook.groupSheetRowBaseline,
            baselineType: TextBaseline.alphabetic,
            child: Text(label, style: LiType.detailLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Baseline(
                baseline: line == null ? LiLook.groupChoiceBaseline : LiLook.groupChoiceLabelBaseline,
                baselineType: TextBaseline.alphabetic,
                child: Text(label, style: LiType.choiceLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          );
    return Semantics(
      container: true,
      button: true,
      label: [label, ?shown, ?line].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              if (mark != null)
                Positioned(left: LiLook.groupSheetGlyphLeft, top: (height - 24) / 2, child: LiIcon(mark)),
              Positioned.fill(
                left: mark == null ? LiLook.groupSide : LiLook.groupChoiceTextLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Align(alignment: Alignment.topLeft, child: words),
                    ),
                    if (shown != null)
                      Align(
                        alignment: Alignment.topLeft,
                        child: Baseline(
                          baseline: line == null
                              ? (mark == null ? LiLook.groupSheetRowBaseline : LiLook.groupChoiceBaseline)
                              : LiLook.groupChoiceLabelBaseline,
                          baselineType: TextBaseline.alphabetic,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 8, right: _countGap),
                            child: Text(shown, style: LiType.countBadge),
                          ),
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.only(top: (height - 24) / 2),
                      child: const LiIcon(LiGlyph.chevronRight),
                    ),
                    const SizedBox(width: _chevronRight),
                  ],
                ),
              ),
              if (line != null)
                Positioned(
                  left: LiLook.groupChoiceTextLeft,
                  right: _subRight,
                  top: 0,
                  child: Baseline(
                    baseline: LiLook.groupChoiceSubBaseline,
                    baselineType: TextBaseline.alphabetic,
                    child: Text(
                      line,
                      style: LiType.choiceSub,
                      maxLines: math.max(1, subLines),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "Owner" / "Manager" chip (LI-OUT §6.2), also the "Active Group" badge: a #E8E8E8 fill, 4 dp corners, 19.4 dp
/// tall, 4.5 dp of padding, 14/500 #171717. Set it in a baseline row to sit on the name's baseline.
class RoleChip extends StatelessWidget {
  const RoleChip(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    height: LiLook.groupChipHeight,
    padding: const EdgeInsets.symmetric(horizontal: LiLook.groupChipPad),
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: LiLook.divider,
      borderRadius: BorderRadius.all(Radius.circular(LiLook.groupChipRadius)),
    ),
    child: Text(text, style: LiType.roleChip, maxLines: 1),
  );
}

// --- Empty state and spinner (GROUPS.md §2.1.1; LI-OUT §3.3) ---------------------------------------------------------

/// LinkedIn's empty state (`li-empty`): [art] (128 dp), the [title] 24/700 #191919 centred with its baseline 41.9 dp
/// under the art, the [body] 14/400 #666666 centred in 304 dp (its first baseline 37.7 dp under the title's), and an
/// [action] (`li-empty-action`, an 88 x 32 outlined pill in its 48 dp box) whose box starts 20.2 dp under the body's
/// last baseline. Given a bounded height it centres itself there, 12 dp above the middle, as LinkedIn's does;
/// otherwise it is as tall as it is.
class LiEmptyState extends StatelessWidget {
  const LiEmptyState({super.key, required this.art, required this.title, this.body, this.action});

  final GroupArtKind art;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final words = body;
    final button = action;
    final block = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GroupIllustration(art),
        Padding(
          padding: EdgeInsets.only(
            top: math.max(0, LiLook.groupEmptyTitleBaseline - _Lines.ascent(LiType.emptyTitle, scaler)),
          ),
          child: Semantics(
            header: true,
            child: Text(title, style: LiType.emptyTitle, textAlign: TextAlign.center),
          ),
        ),
        if (words != null)
          Padding(
            padding: EdgeInsets.only(
              top: _Lines.gap(LiType.emptyTitle, LiType.emptyBody, LiLook.groupEmptyBodyBaseline, scaler),
            ),
            child: Text(words, style: LiType.emptyBody, textAlign: TextAlign.center),
          ),
        if (button != null)
          Padding(
            padding: EdgeInsets.only(
              top: math.max(
                0,
                LiLook.groupEmptyActionGap -
                    _Lines.descent(words != null ? LiType.emptyBody : LiType.emptyTitle, scaler),
              ),
            ),
            child: KeyedSubtree(key: const ValueKey('li-empty-action'), child: button),
          ),
      ],
    );
    return KeyedSubtree(
      key: const ValueKey('li-empty'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(LiLook.groupEmptyText, math.max(0.0, constraints.maxWidth - 32));
          final sized = Center(
            heightFactor: 1,
            child: SizedBox(width: width, child: block),
          );
          if (!constraints.hasBoundedHeight) return sized;
          return Center(
            child: Padding(padding: const EdgeInsets.only(bottom: 24), child: sized),
          );
        },
      ),
    );
  }
}

/// A list's or a page's progress (`li-spinner`): 24 dp, #0A66C2, a 2 dp line.
class LiSpinner extends StatelessWidget {
  const LiSpinner({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    key: ValueKey('li-spinner'),
    dimension: 24,
    child: CircularProgressIndicator(strokeWidth: 2, color: LiLook.blue),
  );
}
