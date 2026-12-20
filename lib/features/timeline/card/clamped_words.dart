import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../look/li_look.dart';
import 'post_text.dart';

/// The text styles a block of words is drawn in: LinkedIn's on a card ([LiWordsStyle.card]) or on a group's card
/// ([LiWordsStyle.group]), white ones over the photo viewer's dark page.
class LiWordsStyle {
  const LiWordsStyle({
    required this.plain,
    required this.bold,
    required this.title,
    required this.link,
    required this.more,
    this.ellipsis,
  });

  /// A card's words (spec §3.3): 14 sp #1A1A1A, bold runs 700, a discussion's title 600, links 700 #0A66C2, and
  /// "more" #666666; the "…" before "more" keeps the words' ink.
  static final card = LiWordsStyle(
    plain: LiType.body,
    bold: LiType.bodyBold,
    title: LiType.bodyTitle,
    link: LiType.bodyLink,
    more: LiType.bodyMore,
  );

  /// A group card's words (GROUPS.md §2.3.4, LI-OUT §5.3): the same inks on LinkedIn's 18.29 dp pitch, and both "…"
  /// and "more" #666666 (Home keeps the "…" dark).
  static final group = LiWordsStyle(
    plain: LiType.groupBody,
    bold: LiType.groupBodyBold,
    title: LiType.groupBodyTitle,
    link: LiType.groupBodyLink,
    more: LiType.groupBodyMore,
    ellipsis: LiType.groupBodyMore,
  );

  final TextStyle plain;
  final TextStyle bold;
  final TextStyle title;
  final TextStyle link;
  final TextStyle more;

  /// The "…" that ends cut words; the words' own ink ([plain]) when none is given.
  final TextStyle? ellipsis;

  TextStyle of(PostRun run) => run.link != null
      ? link
      : run.title
      ? title
      : run.bold
      ? bold
      : plain;
}

/// A post's words, cut as LinkedIn cuts them in the feed (spec §3.3): at most [maxRows] rows, a blank row counting,
/// a blank last row dropped; the last row shown ends in "…" + U+00A0 + "more", whole words giving way until it
/// fits, the "…" added even where a paragraph ended naturally. Words that fit are drawn whole, unless they are only
/// an excerpt ([incomplete]): then "… more" follows them anyway, since the rest is still to read.
///
/// [expanded] draws every row (LinkedIn opens the words in place and offers no "less"). A tap is not handled here:
/// the card wraps the words in one tap target that opens them, while the links keep their own taps ([onLink]).
class ClampedWords extends StatefulWidget {
  const ClampedWords({
    super.key,
    required this.runs,
    required this.style,
    this.expanded = false,
    this.incomplete = false,
    this.maxRows = LiLook.bodyRows,
    this.onLink,
    this.clampedKey,
  });

  final List<PostRun> runs;
  final LiWordsStyle style;
  final bool expanded;
  final bool incomplete;
  final int maxRows;

  /// A link, a mention or a hashtag was tapped.
  final ValueChanged<PostLink>? onLink;

  /// Given to the words while they are cut (the tests find "more" by it).
  final Key? clampedKey;

  /// The words that end a cut row.
  static const ellipsis = '…';
  static const more = '\u00A0more';

  @override
  State<ClampedWords> createState() => _ClampedWordsState();
}

class _ClampedWordsState extends State<ClampedWords> {
  final _taps = <TapGestureRecognizer>[];

  // The last layout, kept while nothing it was made from changes: a card rebuilt by every change on the timeline
  // does not lay its words out again.
  List<PostRun>? _cutRuns;
  double? _cutWidth;
  TextScaler? _cutScaler;
  bool? _cutIncomplete;
  _Layout? _cut;

  @override
  void dispose() {
    _clearTaps();
    super.dispose();
  }

  void _clearTaps() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  /// [runs] as spans; with [tappable], each link a tap.
  List<InlineSpan> _spans(List<PostRun> runs, {bool tappable = false}) {
    final style = widget.style;
    return [
      for (final run in runs)
        TextSpan(
          text: run.text,
          style: style.of(run),
          recognizer: tappable && run.link != null && widget.onLink != null ? _tap(run.link!) : null,
        ),
    ];
  }

  TapGestureRecognizer _tap(PostLink link) {
    final tap = TapGestureRecognizer()..onTap = () => widget.onLink?.call(link);
    _taps.add(tap);
    return tap;
  }

  List<InlineSpan> get _tail => [
    TextSpan(text: ClampedWords.ellipsis, style: widget.style.ellipsis ?? widget.style.plain),
    TextSpan(text: ClampedWords.more, style: widget.style.more),
  ];

  @override
  Widget build(BuildContext context) {
    _clearTaps();
    final runs = widget.runs;
    if (runs.isEmpty) return const SizedBox.shrink();
    if (widget.expanded) return _text(_spans(runs, tappable: true));
    return LayoutBuilder(
      builder: (context, constraints) {
        _clearTaps();
        final scaler = MediaQuery.textScalerOf(context);
        final layout = _layoutFor(runs, constraints.maxWidth, scaler);
        final head = layout.head;
        final text = head == null
            ? _text(_spans(runs, tappable: true))
            : _text([..._spans(head, tappable: true), ..._tail], key: widget.clampedKey);
        return _PitchTrim(trim: layout.trim, child: text);
      },
    );
  }

  Widget _text(List<InlineSpan> spans, {Key? key}) => Text.rich(
    TextSpan(children: spans),
    key: key,
    textHeightBehavior: liParagraph,
    textAlign: TextAlign.start,
  );

  _Layout _layoutFor(List<PostRun> runs, double width, TextScaler scaler) {
    final cached = _cut;
    if (cached != null && (identical(runs, _cutRuns) || _listEquals(runs, _cutRuns))) {
      if (width == _cutWidth && scaler == _cutScaler && widget.incomplete == _cutIncomplete) return cached;
    }
    _cutRuns = runs;
    _cutWidth = width;
    _cutScaler = scaler;
    _cutIncomplete = widget.incomplete;
    return _cut = _measure(runs, width, scaler);
  }

  /// How much taller Flutter draws [lines] than LinkedIn's 1.25 pitch: SkParagraph rounds every line to a whole dp
  /// (18 dp at 14 sp where Android steps 17.5, HOME_TIMELINE.md §6), so three rows end 1 dp lower than LinkedIn's
  /// and push the photo or the bar under them down by it. The block gives that back below its last line (the
  /// words are drawn as laid out; the space under them is 1 dp shorter), so the card keeps LinkedIn's height.
  double _trimOf(List<LineMetrics> lines, TextScaler scaler) {
    if (lines.length < 2) return 0;
    final style = widget.style.plain;
    final pitch = scaler.scale(style.fontSize ?? 14) * (style.height ?? 1.25);
    final drawn = lines.last.baseline - lines.first.baseline;
    return drawn - pitch * (lines.length - 1);
  }

  TextPainter _paint(List<InlineSpan> spans, double width, TextScaler scaler) => TextPainter(
    text: TextSpan(children: spans),
    textDirection: Directionality.of(context),
    textScaler: scaler,
    textHeightBehavior: liParagraph,
  )..layout(maxWidth: width);

  /// Where the words are cut (no head: drawn whole), and how much of their rounding to give back.
  _Layout _measure(List<PostRun> runs, double width, TextScaler scaler) {
    var source = runs;
    if (widget.incomplete) source = _withoutTrailingEllipsis(source);
    final text = plainOf(source);
    final whole = _paint(_spans(source), width, scaler);
    final lines = _lineRanges(whole, text);
    final metrics = whole.computeLineMetrics();
    final rowCount = metrics.length;
    whole.dispose();
    if (rowCount <= widget.maxRows && !widget.incomplete) return _Layout(trim: _trimOf(metrics, scaler));

    var rows = math.min(widget.maxRows, lines.length);
    // A blank last row is dropped: the cut ends on the row before it.
    while (rows > 1 && text.substring(lines[rows - 1].start, lines[rows - 1].end).trim().isEmpty) {
      rows--;
    }
    final row = lines[rows - 1];
    var cut = row.end;
    while (true) {
      cut = _outsideLinks(source, cut);
      final head = _headOf(source, cut);
      final painter = _paint([..._spans(head), ..._tail], width, scaler);
      final drawn = painter.computeLineMetrics();
      painter.dispose();
      if (drawn.length <= rows || cut <= row.start) return _Layout(head: head, trim: _trimOf(drawn, scaler));
      cut = _previousBreak(text, cut, row.start);
    }
  }

  /// The runs up to [end] (a character offset), the spaces before it trimmed.
  static List<PostRun> _headOf(List<PostRun> runs, int end) {
    final out = <PostRun>[];
    var at = 0;
    for (final run in runs) {
      if (at >= end) break;
      final take = math.min(run.text.length, end - at);
      out.add(take == run.text.length ? run : run.withText(run.text.substring(0, take)));
      at += run.text.length;
    }
    while (out.isNotEmpty) {
      final trimmed = out.last.text.trimRight();
      if (trimmed.isNotEmpty) {
        out[out.length - 1] = out.last.withText(trimmed);
        break;
      }
      out.removeLast();
    }
    return out;
  }

  /// A cut inside a link moves to the link's start: half an address, or half a name, is never drawn.
  static int _outsideLinks(List<PostRun> runs, int cut) {
    var at = 0;
    for (final run in runs) {
      final end = at + run.text.length;
      if (run.link != null && cut > at && cut < end) return at;
      at = end;
    }
    return cut;
  }

  /// The word break before [cut] on its row (a whole word gives way), else one character back.
  static int _previousBreak(String text, int cut, int rowStart) {
    var i = cut - 1;
    // Past the spaces the cut is on, then back to the space before the word.
    while (i > rowStart && text[i - 1] == ' ') {
      i--;
    }
    final space = text.lastIndexOf(' ', i - 1);
    if (space > rowStart) return space;
    return math.max(rowStart, cut - 1);
  }

  /// An excerpt ends in the API's own "…"; the cut adds LinkedIn's.
  static List<PostRun> _withoutTrailingEllipsis(List<PostRun> runs) {
    if (runs.isEmpty) return runs;
    final last = runs.last;
    final trimmed = last.text.trimRight();
    if (!trimmed.endsWith('…')) return runs;
    final words = trimmed.substring(0, trimmed.length - 1).trimRight();
    return [...runs.take(runs.length - 1), if (words.isNotEmpty) last.withText(words)];
  }

  /// Each row's range of characters, in order (a blank row is an empty range).
  static List<TextRange> _lineRanges(TextPainter painter, String text) {
    final out = <TextRange>[];
    var at = 0;
    for (var guard = 0; guard < 10000; guard++) {
      final range = painter.getLineBoundary(TextPosition(offset: at));
      out.add(range);
      var next = range.end;
      if (next < text.length && text[next] == '\n') next++;
      if (next >= text.length || next <= at) {
        // Words ending in a line break leave one empty row after it.
        if (next == text.length && next > at && text.endsWith('\n')) out.add(TextRange.collapsed(next));
        break;
      }
      at = next;
    }
    return out;
  }

  static bool _listEquals(List<PostRun> a, List<PostRun>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The words as laid out: the runs drawn before "… more" (null when drawn whole), and how much shorter than the
/// drawn rows the block is (LinkedIn's pitch, [_ClampedWordsState._trimOf]).
class _Layout {
  const _Layout({this.head, this.trim = 0});

  final List<PostRun>? head;
  final double trim;
}

/// Its child, reported [trim] shorter than it is (or taller, when [trim] is negative) and painted whole: the words of
/// a clamped post keep LinkedIn's height without a row being clipped.
class _PitchTrim extends SingleChildRenderObjectWidget {
  const _PitchTrim({required this.trim, super.child});

  final double trim;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPitchTrim(trim);

  @override
  void updateRenderObject(BuildContext context, _RenderPitchTrim renderObject) => renderObject.trim = trim;
}

class _RenderPitchTrim extends RenderProxyBox {
  _RenderPitchTrim(this._trim);

  double _trim;

  set trim(double value) {
    if (value == _trim) return;
    _trim = value;
    markNeedsLayout();
  }

  double _height(double child) => math.max(0, child - _trim);

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(Size(child.size.width, _height(child.size.height)));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child!.getDryLayout(constraints);
    return constraints.constrain(Size(child.width, _height(child.height)));
  }

  @override
  double computeMinIntrinsicHeight(double width) => _height(super.computeMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) => _height(super.computeMaxIntrinsicHeight(width));
}
