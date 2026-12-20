import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/app_actions.dart';
import 'package:icr_mobile/core/widgets/workspace_embed.dart';
import 'package:icr_mobile/features/feed/feed_models.dart' show FeedPicture, ReactionKind;
import 'package:icr_mobile/features/feed/widgets/feed_avatar.dart';
import 'package:icr_mobile/features/feed/widgets/home_header.dart';
import 'package:icr_mobile/features/timeline/look/li_group_art.dart';
import 'package:icr_mobile/features/timeline/look/li_group_kit.dart';
import 'package:icr_mobile/features/timeline/look/li_icons.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/look/reaction_art.dart';

import 'helpers/fonts.dart';
import 'helpers/li_phone.dart';

/// The timeline's look kit (`lib/features/timeline/look/`) and the top bar, held to LinkedIn's Android spec
/// (`docs/timeline/linkedin_android_spec.md`). The pixels themselves are compared in
/// `test/golden/li_look_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  /// Every text role, and whether it is a paragraph role (1.25 pitch) or a single line.
  final roles = <String, (TextStyle, bool)>{
    'searchHint': (LiType.searchHint, false),
    'moduleTitle': (LiType.moduleTitle, false),
    'moduleName': (LiType.moduleName, false),
    'moduleDescription': (LiType.moduleDescription, true),
    'moduleReason': (LiType.moduleReason, false),
    'showMore': (LiType.showMore, false),
    'showAll': (LiType.showAll, false),
    'pill': (LiType.pill, false),
    'authorName': (LiType.authorName, false),
    'degree': (LiType.degree, false),
    'headline': (LiType.headline, false),
    'cta': (LiType.cta, false),
    'time': (LiType.time, false),
    'contextName': (LiType.contextName, false),
    'contextText': (LiType.contextText, false),
    'body': (LiType.body, true),
    'bodyTitle': (LiType.bodyTitle, true),
    'bodyMore': (LiType.bodyMore, true),
    'bodyLink': (LiType.bodyLink, true),
    'bodyBold': (LiType.bodyBold, true),
    'actionCount': (LiType.actionCount, false),
    'impressions': (LiType.impressions, false),
    'navLabel': (LiType.navLabel, false),
    'navLabelSelected': (LiType.navLabelSelected, false),
    'menuRow': (LiType.menuRow, false),
    'panel': (LiType.panel, false),
    'undo': (LiType.undo, false),
    'repostOutlined': (LiType.repostOutlined, false),
    'repostFilled': (LiType.repostFilled, false),
    'sendTitle': (LiType.sendTitle, false),
    'fieldHint': (LiType.fieldHint, false),
    'fieldInput': (LiType.fieldInput, false),
    'shareTile': (LiType.shareTile, false),
    'commentsSort': (LiType.commentsSort, false),
    'commentName': (LiType.commentName, false),
    'commentMeta': (LiType.commentMeta, false),
    'commentHeadline': (LiType.commentHeadline, false),
    'commentFollow': (LiType.commentFollow, false),
    'commentBody': (LiType.commentBody, true),
    'commentCount': (LiType.commentCount, false),
    'repliesNotice': (LiType.repliesNotice, true),
    'repliesNoticeBold': (LiType.repliesNoticeBold, true),
    'authorChip': (LiType.authorChip, false),
    'commentHint': (LiType.commentHint, false),
    'commentInput': (LiType.commentInput, true),
    'reactionsTitle': (LiType.reactionsTitle, false),
    'reactionsTab': (LiType.reactionsTab, false),
    'reactionsTabSelected': (LiType.reactionsTabSelected, false),
    'reactionsName': (LiType.reactionsName, false),
    'reactionsHeadline': (LiType.reactionsHeadline, true),
    'reactionsAction': (LiType.reactionsAction, false),
    'composerHint': (LiType.composerHint, false),
    'composerInput': (LiType.composerInput, true),
    'composerAudience': (LiType.composerAudience, false),
    'composerSubline': (LiType.composerSubline, false),
    'postButton': (LiType.postButton, false),
    'postButtonDisabled': (LiType.postButtonDisabled, false),
  };

  group('LiType: LinkedIn\'s Android type (spec §7)', () {
    test(
      'every role is Roboto at 400, 600 or 700, untracked but at 14 sp, and inherits nothing from the ambient style',
      () {
        for (final MapEntry(key: role, value: (style, _)) in roles.entries) {
          expect(style.inherit, isFalse, reason: role);
          expect(style.fontFamily, 'Roboto', reason: role);
          expect([FontWeight.w400, FontWeight.w600, FontWeight.w700], contains(style.fontWeight), reason: role);
          // At 14 sp the bundled Roboto drew the same words wider than LinkedIn's on the same phone: 600 by about
          // 2.5 %, 400 by 1.3 % (device check, 1 Dec 2026); a 700 run keeps the 400 paragraph's spacing it sits in.
          final tracking = style.fontSize != 14
              ? 0
              : style.fontWeight == FontWeight.w600
              ? -0.17
              : -0.08;
          expect(style.letterSpacing, tracking, reason: role);
          expect(style.color, isNotNull, reason: role);
        }
        expect(
          LiType.body.letterSpacing,
          LiType.bodyLink.letterSpacing,
          reason: 'a link keeps its paragraph\'s spacing',
        );
        expect(LiType.authorName.letterSpacing, 0);
        expect(LiType.menuRow.letterSpacing, LiType.tracking14SemiBold);
      },
    );

    testWidgets("14 sp words take back the width the bundled Roboto added over LinkedIn's (device check)", (
      tester,
    ) async {
      // The width the same words take untracked and tracked, as drawn here: LinkedIn's were 1 to 7 px narrower on the
      // reference phone (14 sp 600: Save 77 → 76, Share via 148 → 145, Not interested 230 → 223, Report post 189 →
      // 184; 400: Most relevant 218 → 215, Add a comment... 285 → 282).
      double width(String text, TextStyle style) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
        )..layout();
        final w = painter.width;
        painter.dispose();
        return w;
      }

      double narrower(String text, TextStyle style) =>
          (width(text, style.copyWith(letterSpacing: 0)) - width(text, style)) * LiLook.refDpr;

      expect(narrower('Not interested', LiType.menuRow), inInclusiveRange(5, 8));
      expect(narrower('Report post', LiType.menuRow), inInclusiveRange(4, 6));
      expect(narrower('Share via', LiType.menuRow), inInclusiveRange(2, 4.5));
      expect(narrower('Most relevant', LiType.commentsSort), inInclusiveRange(2, 3.5));
      expect(narrower('Add a comment...', LiType.commentHint), inInclusiveRange(2.5, 4));
      expect(narrower('Send as message', LiType.sendTitle), 0, reason: '16 sp already matched');
    });

    test("a single line keeps Roboto's Android line box, a paragraph a 1.25 pitch", () {
      expect(LiType.robotoLine, closeTo(1.1719, 0.0001));
      for (final MapEntry(key: role, value: (style, paragraph)) in roles.entries) {
        expect(style.height, paragraph ? 1.25 : LiType.robotoLine, reason: role);
      }
      expect(liParagraph.applyHeightToFirstAscent, isFalse);
      expect(liParagraph.applyHeightToLastDescent, isFalse);
    });

    test('the measured roles: sizes, weights and colours', () {
      void role(TextStyle style, double size, FontWeight weight, Color color) {
        expect((style.fontSize, style.fontWeight, style.color), (size, weight, color), reason: style.debugLabel);
      }

      role(LiType.searchHint, 16, FontWeight.w400, const Color(0xFF666666));
      role(LiType.moduleTitle, 14, FontWeight.w600, const Color(0xFF1A1A1A));
      role(LiType.authorName, 16, FontWeight.w600, const Color(0xFF1A1A1A));
      role(LiType.headline, 12, FontWeight.w400, const Color(0xFF666666));
      role(LiType.body, 14, FontWeight.w400, const Color(0xFF1A1A1A));
      role(LiType.bodyMore, 14, FontWeight.w400, const Color(0xFF666666));
      role(LiType.bodyLink, 14, FontWeight.w700, const Color(0xFF0A66C2));
      role(LiType.actionCount, 14, FontWeight.w600, const Color(0xFF404040));
      role(LiType.menuRow, 14, FontWeight.w600, const Color(0xFF404040));
      role(LiType.panel, 14, FontWeight.w600, const Color(0xFF1A1A1A));
      role(LiType.undo, 14, FontWeight.w600, const Color(0xFF0A66C2));
      role(LiType.repostFilled, 16, FontWeight.w600, const Color(0xFFFFFFFF));
      role(LiType.fieldHint, 14, FontWeight.w400, const Color(0xFF616161));
      role(LiType.authorChip, 14, FontWeight.w400, const Color(0xFF3A3A3A));
      role(LiType.reactionsTitle, 20, FontWeight.w600, const Color(0xFF1A1A1A));
      role(LiType.reactionsTabSelected, 16, FontWeight.w600, const Color(0xFF01754F));
      role(LiType.reactionsHeadline, 12, FontWeight.w400, const Color(0xFF1A1A1A));
      role(LiType.composerHint, 18, FontWeight.w400, const Color(0xFF666666));
      role(LiType.postButtonDisabled, 14, FontWeight.w600, const Color(0xFFA3A3A3));
    });

    // Flutter rounds every line's height to a whole dp (SkParagraph), where Android rounds to whole pixels: Roboto's
    // 18.75 dp line at 16 sp is drawn 19 dp tall, its 14.06 dp line at 12 sp 14 dp. What the roles guarantee is
    // Android's box before that rounding, whatever the host's font metrics (a desktop test host's would make 21 dp).
    testWidgets("inside a Material 3 page a single line is Roboto's Android box, rounded as Flutter rounds lines", (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Priya Nambiar', style: LiType.authorName),
                Text('Priya Nambiar', style: LiType.headline),
              ],
            ),
          ),
        ),
      );
      expect(tester.getSize(find.text('Priya Nambiar').first).height, (16 * LiType.robotoLine).roundToDouble());
      expect(tester.getSize(find.text('Priya Nambiar').last).height, (12 * LiType.robotoLine).roundToDouble());
    });

    // LinkedIn's 17.5 dp pitch becomes 18 dp in Flutter for the same reason: each line's height is rounded.
    testWidgets('a paragraph steps 1.25 em a line, rounded, and pads neither its first ascent nor its last descent', (
      tester,
    ) async {
      double height(String text, {TextHeightBehavior? behaviour, TextStyle? style}) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style ?? LiType.body),
          textDirection: TextDirection.ltr,
          textHeightBehavior: behaviour,
        )..layout(maxWidth: 400);
        return painter.height;
      }

      final one = height('One line', behaviour: liParagraph);
      final three = height('One line\nTwo\nThree', behaviour: liParagraph);
      expect(three - one, 2 * (14 * 1.25).roundToDouble(), reason: 'two more lines, a rounded 17.5 dp apart');
      // One line with neither end padded is the font's own ascent and descent.
      final natural = height('One line', style: const TextStyle(inherit: false, fontFamily: 'Roboto', fontSize: 14));
      expect(one, closeTo(natural, 0.01));
    });
  });

  group('LiLook: lengths Android rounds to whole pixels at 420 dpi stay whole', () {
    test('the bar, its buttons, the gap, the hairline and the shadow are the capture\'s pixels', () {
      double px(double dp) => dp * LiLook.refDpr;
      expect(px(LiLook.topBar), closeTo(116, 1e-9));
      expect(px(LiLook.meButton), closeTo(158, 1e-9));
      expect(px(LiLook.barButton), closeTo(116, 1e-9));
      expect(px(LiLook.pillGap), closeTo(10, 1e-9));
      expect(px(LiLook.gap), closeTo(11, 1e-9));
      expect(px(LiLook.hairline), closeTo(3, 1e-9));
      expect(px(LiLook.statusShadow), closeTo(16, 1e-9));
      expect(px(LiLook.barGlyphInset), closeTo(27, 1e-9));
      expect(LiLook.statusShadowAlphas, hasLength(16));
    });

    test("LinkedIn's bar adds up to the screen, and ICR's bell takes 44.2 dp off the pill", () {
      const linkedInPill = 659 / LiLook.refDpr; // 251.05 dp, measured on home-00
      const fixed = LiLook.meButton + LiLook.pillGap + LiLook.barButton * 2 + LiLook.barEndMargin;
      expect(fixed + linkedInPill, closeTo(liPhoneSize.width, 1e-9));
      expect(liPhoneSize.width - fixed - LiLook.barButton, closeTo(linkedInPill - LiLook.barButton, 1e-9));
    });
  });

  group('LiIcon', () {
    test('SVG path data: absolute and relative commands, implicit linetos, arcs and smooth curves', () {
      expect(liTightBounds(liReadSvgPath('M2 2h4v4H2z')), const Rect.fromLTRB(2, 2, 6, 6));
      // After a moveto, more pairs are linetos (relative after a relative moveto).
      expect(liTightBounds(liReadSvgPath('m1 1 2 0 0 2')), const Rect.fromLTRB(1, 1, 3, 3));
      // Two arcs make a circle; the curve's own extent, not its control points.
      final circle = liTightBounds(liReadSvgPath('M0 5 A5 5 0 1 0 10 5 A5 5 0 1 0 0 5Z'));
      expect(circle.left, closeTo(0, 0.01));
      expect(circle.top, closeTo(0, 0.01));
      expect(circle.right, closeTo(10, 0.01));
      expect(circle.bottom, closeTo(10, 0.01));
      // S reflects the last control point: the curve dips below 0 and rises above it.
      final wave = liTightBounds(liReadSvgPath('M0 0C0 4 4 4 4 0S8 -4 8 0'));
      expect(wave.top, lessThan(-2.9));
      expect(wave.bottom, greaterThan(2.9));
      // Packed numbers (".5.5", "7.54.54") read as SVG reads them.
      expect(liTightBounds(liReadSvgPath('M0 0l.5.5')).bottomRight, const Offset(.5, .5));
      expect(() => liReadSvgPath('M0'), throwsFormatException);
      expect(() => liReadSvgPath('Z 1 2'), throwsFormatException);
    });

    testWidgets('every glyph paints at every size the timeline uses', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            children: [
              for (final size in [16.0, 20.0, 24.0])
                for (final glyph in LiGlyph.values) LiIcon(glyph, size: size),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(LiIcon), findsNWidgets(LiGlyph.values.length * 3));
      expect(tester.getSize(find.byType(LiIcon).first), const Size(16, 16));
    });

    testWidgets('it is left out of semantics unless it is given a label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              LiIcon(LiGlyph.globe, size: 16),
              LiIcon(LiGlyph.connections, size: 16, semanticLabel: 'Connections only'),
            ],
          ),
        ),
      );
      expect(find.bySemanticsLabel('Connections only'), findsOneWidget);
      handle.dispose();
    });

    /// The glyph drawn alone at the reference density, its ink box in device pixels: pixels at least 30 % inked, as
    /// the capture was measured (Android leaves a faint 12 % halo beside every edge, Flutter a partial pixel).
    Future<Size> inkPixels(WidgetTester tester, LiGlyph glyph, double size) async {
      final ink = await _glyphInk(tester, glyph, size);
      var left = 1 << 30, top = 1 << 30, right = -1, bottom = -1;
      for (final (x, y) in ink) {
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
      return Size((right - left + 1).toDouble(), (bottom - top + 1).toDouble());
    }

    /// The glyph's horizontal bands of ink, top to bottom: each run of pixel rows holding any ink, as (first, last).
    Future<List<(int, int)>> inkBands(WidgetTester tester, LiGlyph glyph, double size) async {
      final rows = {for (final (_, y) in await _glyphInk(tester, glyph, size)) y}.toList()..sort();
      final bands = <(int, int)>[];
      for (final y in rows) {
        if (bands.isNotEmpty && bands.last.$2 == y - 1) {
          bands.last = (bands.last.$1, y);
        } else {
          bands.add((y, y));
        }
      }
      return bands;
    }

    // LinkedIn's glyphs measured in its captures, in px at 420 dpi (spec §1.2, §3.1, §3.5; home-00 and home-01).
    final measured = <(LiGlyph, double), Size>{
      (LiGlyph.like, 20): const Size(44, 49),
      (LiGlyph.comment, 20): const Size(49, 45),
      (LiGlyph.repost, 20): const Size(41, 49),
      (LiGlyph.send, 20): const Size(47, 48),
      (LiGlyph.more, 16): const Size(8, 34),
      (LiGlyph.close, 16): const Size(30, 30),
      (LiGlyph.globe, 16): const Size(36, 36),
      (LiGlyph.search, 16): const Size(35, 35),
      (LiGlyph.create, 24): const Size(47, 47),
      (LiGlyph.messaging, 24): const Size(53, 50),
      (LiGlyph.trending, 16): const Size(39, 25),
      (LiGlyph.clock, 16): const Size(34, 34),
      (LiGlyph.arrowRight, 16): const Size(33, 26),
      (LiGlyph.caretDown, 16): const Size(24, 13),
      (LiGlyph.plus, 16): const Size(34, 34),
      (LiGlyph.bookmark, 24): const Size(43, 55),
      (LiGlyph.flag, 24): const Size(43, 48),
      (LiGlyph.thumbsDown, 24): const Size(48, 53),
      (LiGlyph.edit, 24): const Size(49, 49),
    };
    for (final MapEntry(key: (glyph, size), value: expected) in measured.entries) {
      testWidgets('${glyph.name} at $size dp covers LinkedIn\'s ${expected.width.toInt()} x '
          '${expected.height.toInt()} px', (tester) async {
        final ink = await inkPixels(tester, glyph, size);
        expect(ink.width, closeTo(expected.width, 1), reason: 'width');
        expect(ink.height, closeTo(expected.height, 1), reason: 'height');
      });
    }

    testWidgets('the photo viewer\'s "•••" is the ⋮ on its side: the same three dots, in a row', (tester) async {
      final upright = await inkPixels(tester, LiGlyph.more, 16);
      final row = await inkPixels(tester, LiGlyph.moreHorizontal, 16);
      expect(row.width, closeTo(upright.height, 1));
      expect(row.height, closeTo(upright.width, 1));
      expect(row.width, greaterThan(row.height * 3));
    });

    // The group screens' glyphs (docs/groups/GROUPS.md §6.3), each at the size it is drawn, against the ink LinkedIn's
    // group captures measured (LI-OUT §13, LI-MEM §13 and its check), in px at 420 dpi.
    final groupMeasured = <(LiGlyph, double), Size>{
      (LiGlyph.groupPeople, 16): const Size(42, 26),
      (LiGlyph.pin, 24): const Size(45, 56),
      (LiGlyph.starFilled, 16): const Size(40, 38),
      (LiGlyph.info, 24): const Size(47, 47),
      (LiGlyph.infoFilled, 16): const Size(31, 31),
      (LiGlyph.bellRinging, 24): const Size(57, 53),
      (LiGlyph.bellOff, 24): const Size(51, 51),
      (LiGlyph.chevronRight, 24): const Size(18, 34),
      (LiGlyph.chevronDown, 24): const Size(45, 23),
      (LiGlyph.leave, 24): const Size(53, 53),
      // LinkedIn's two sliders at 30 % ink on m09-invite (17.9 x 16.4 dp).
      (LiGlyph.filters, 24): const Size(47, 43),
      (LiGlyph.lock, 11): const Size(20, 24),
      (LiGlyph.pencil, 16): const Size(32, 32),
      // LinkedIn's toolbar arrow at 30 % ink on g02 / m07 / m13 (16.4 x 12.6 dp).
      (LiGlyph.toolbarBack, 24): const Size(43, 33),
    };
    for (final MapEntry(key: (glyph, size), value: expected) in groupMeasured.entries) {
      testWidgets('group glyph ${glyph.name} at $size dp covers LinkedIn\'s ${expected.width.toInt()} x '
          '${expected.height.toInt()} px', (tester) async {
        final ink = await inkPixels(tester, glyph, size);
        expect(ink.width, closeTo(expected.width, 1), reason: 'width');
        expect(ink.height, closeTo(expected.height, 1), reason: 'height');
      });
    }

    // "Share this group" is LinkedIn's own arrow, traced from g06-group-more and m14-row-more: a hollow outline whose
    // tail curves down to the lower left, about as tall as it is wide (51 x 53 px at 30 % ink), where Lucide's flat
    // forward arrow was a third shorter.
    testWidgets("group glyph forward is LinkedIn's hollow curved arrow, 51 x 53 px", (tester) async {
      final ink = await inkPixels(tester, LiGlyph.forward, 24);
      expect(ink.width, closeTo(51, 1), reason: 'width');
      expect(ink.height, closeTo(53, 1), reason: 'height');
    });

    // The invite page's filters are LinkedIn's two sliders (m09-invite): two lines, each with a round knob on it, where
    // Lucide's sliders drew three rows of short ticks. A band is a line and its knob: the knob's 2.73 dp radius and its
    // 1.5 dp ring make it 7 dp (18-19 px) tall, where a tick row was 4 dp.
    testWidgets("group glyph filters is LinkedIn's two sliders: two bands of ink, each a line with its knob", (
      tester,
    ) async {
      final bands = await inkBands(tester, LiGlyph.filters, 24);
      expect(bands, hasLength(2), reason: 'two sliders, not three rows of ticks: $bands');
      for (final (top, bottom) in bands) {
        expect(bottom - top + 1, inInclusiveRange(17, 20), reason: 'a knob across its line: $bands');
      }
    });

    // Lucide's cog has six teeth (LinkedIn's eight-tooth one is square); it keeps its proportion and takes LinkedIn's
    // size on its longer side.
    testWidgets('group glyph settings keeps Lucide\'s proportion at LinkedIn\'s 53 px height', (tester) async {
      final ink = await inkPixels(tester, LiGlyph.settings, 24);
      expect(ink.height, closeTo(53, 1), reason: 'height');
      expect(ink.width, inInclusiveRange(48, 50), reason: 'a six-tooth cog is narrower than tall');
    });
  });

  group('HomeHeader: LinkedIn\'s top bar with ICR\'s bell (spec §1.2, HOME_TIMELINE.md §1.4)', () {
    var avatar = 0, bell = 0, search = 0, compose = 0, messages = 0;
    setUp(() => avatar = bell = search = compose = messages = 0);

    Widget header({int unread = 0, bool callbacks = true}) => HomeHeader(
      photo: null,
      initials: 'AR',
      unread: unread,
      onAvatarTap: () => avatar++,
      onBellTap: () => bell++,
      onSearchTap: callbacks ? () => search++ : null,
      onCompose: callbacks ? () => compose++ : null,
      onMessages: callbacks ? () => messages++ : null,
    );

    Future<void> pump(WidgetTester tester, Widget child) async {
      useLinkedInPhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(alignment: Alignment.topLeft, child: child),
          ),
        ),
      );
    }

    Rect rect(WidgetTester tester, String key) => tester.getRect(find.byKey(ValueKey(key)));

    testWidgets('every piece sits where LinkedIn\'s does; the pill gives the bell its 44.2 dp', (tester) async {
      await pump(tester, header());
      expect(tester.getSize(find.byType(HomeHeader)), Size(liPhoneSize.width, HomeHeader.height));
      expect(HomeHeader.height, LiLook.topBar);
      const box = LiLook.barButton;
      expect(rect(tester, 'home-avatar'), rectMoreOrLessEquals(const Rect.fromLTWH(0, 0, LiLook.meButton, box)));
      final pill = rect(tester, 'home-search');
      expect(pill.left, closeTo(LiLook.meButton, 1e-6));
      expect(pill.height, LiLook.pillHeight);
      expect(pill.top, closeTo((box - LiLook.pillHeight) / 2, 1e-6));
      // The buttons, right to left from the 8 dp margin.
      final right = liPhoneSize.width - LiLook.barEndMargin;
      expect(rect(tester, 'home-bell'), rectMoreOrLessEquals(Rect.fromLTWH(right - box, 0, box, box)));
      expect(rect(tester, 'home-messages'), rectMoreOrLessEquals(Rect.fromLTWH(right - 2 * box, 0, box, box)));
      expect(rect(tester, 'home-compose'), rectMoreOrLessEquals(Rect.fromLTWH(right - 3 * box, 0, box, box)));
      expect(rect(tester, 'home-compose').left - pill.right, closeTo(LiLook.pillGap, 1e-6));
      // The photo shows 22.9 dp, centred in the "me" button.
      expect(tester.widget<FeedAvatar>(find.byType(FeedAvatar)).size, LiLook.meAvatar);
      expect(tester.getCenter(find.byType(FeedAvatar)), const Offset(LiLook.meButton / 2, box / 2));
      // No divider, no shadow under it.
      expect(find.byType(Divider), findsNothing);
      final material = find.descendant(of: find.byType(HomeHeader), matching: find.byType(Material)).first;
      expect(tester.widget<Material>(material).elevation, 0);
      expect(tester.widget<Material>(material).color, LiLook.white);
    });

    testWidgets('the hint and the glyphs: LinkedIn\'s sizes and inks', (tester) async {
      await pump(tester, header());
      final hint = tester.widget<Text>(find.text('Search'));
      expect(hint.style, LiType.searchHint);
      final glyphs = tester.widgetList<LiIcon>(find.byType(LiIcon)).toList();
      expect([for (final g in glyphs) g.glyph], [LiGlyph.search, LiGlyph.create, LiGlyph.messaging, LiGlyph.bell]);
      expect([for (final g in glyphs) g.size], [16, 24, 24, 24]);
      expect([for (final g in glyphs) g.color], [LiLook.icon, LiLook.secondary, LiLook.secondary, LiLook.secondary]);
      // The search glyph 11.8 dp inside the pill, the hint 8 dp after its box.
      final pill = rect(tester, 'home-search');
      final magnifier = tester.getRect(find.byType(LiIcon).first);
      expect(magnifier.left - pill.left, closeTo(LiLook.pillGlyphInset, 1e-6));
      expect(tester.getTopLeft(find.text('Search')).dx - magnifier.right, closeTo(LiLook.pillHintGap, 1e-6));
    });

    testWidgets('each piece is a named button that does its own thing', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, header(unread: 3));
      for (final label in ['Your account', 'Search ICR', 'Start a post', 'Messages', 'Notifications, 3 unread']) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
      for (final key in ['home-avatar', 'home-search', 'home-compose', 'home-messages', 'home-bell']) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect((avatar, search, compose, messages, bell), (1, 1, 1, 1, 1));
      handle.dispose();
    });

    testWidgets('without callbacks the search, + and Messages fall back to the app\'s actions', (tester) async {
      final opened = <String>[];
      AppActions.openSearch = (context, {query}) async => opened.add('search');
      AppActions.composePost = (context) async => opened.add('compose');
      AppActions.openMessages = (context) async => opened.add('messages');
      addTearDown(() {
        AppActions.openSearch = null;
        AppActions.composePost = null;
        AppActions.openMessages = null;
      });
      await pump(tester, header(callbacks: false));
      for (final key in ['home-search', 'home-compose', 'home-messages']) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(opened, ['search', 'compose', 'messages']);
    });

    testWidgets('the bell wears the red dot only while something is unread', (tester) async {
      Finder dot() => find.descendant(
        of: find.byKey(const ValueKey('home-bell')),
        matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration),
      );
      await pump(tester, header());
      expect(dot(), findsNothing);
      await pump(tester, header(unread: 2));
      expect(dot(), findsOneWidget);
    });

    testWidgets('inside a workspace only the pill stays, in the same height', (tester) async {
      await pump(tester, WorkspaceEmbed(child: header()));
      expect(tester.getSize(find.byType(HomeHeader)).height, HomeHeader.height);
      expect(find.byKey(const ValueKey('home-search')), findsOneWidget);
      for (final key in ['home-avatar', 'home-compose', 'home-messages', 'home-bell']) {
        expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
      }
    });

    testWidgets('as a floating app bar it scrolls away with the list and comes back on any upward scroll', (
      tester,
    ) async {
      useLinkedInPhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                SliverAppBar(
                  floating: true,
                  primary: false,
                  automaticallyImplyLeading: false,
                  toolbarHeight: HomeHeader.height,
                  titleSpacing: 0,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  backgroundColor: LiLook.white,
                  surfaceTintColor: Colors.transparent,
                  title: header(),
                ),
                SliverList.builder(
                  itemCount: 40,
                  itemBuilder: (context, i) => SizedBox(height: 100, child: Text('Row $i')),
                ),
              ],
            ),
          ),
        ),
      );
      final bar = find.byType(HomeHeader);
      expect(tester.getRect(bar), Rect.fromLTWH(0, 0, liPhoneSize.width, HomeHeader.height));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(bar, findsNothing, reason: 'scrolled away going down');
      // A finger moving down the screen over a few frames, as a person scrolls back up.
      await tester.timedDrag(find.byType(CustomScrollView), const Offset(0, 100), const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(tester.getRect(bar).top, closeTo(0, 0.01), reason: 'back on an upward scroll, mid-list');
      expect(find.text('Row 0'), findsNothing, reason: 'the list did not go back to its top');
    });

    testWidgets('the status bar\'s shadow is a 6 dp ramp of black that ignores touches', (tester) async {
      await pump(tester, const SizedBox(width: 200, child: LiStatusShadow()));
      expect(tester.getSize(find.byType(LiStatusShadow)), const Size(200, LiLook.statusShadow));
      expect(find.descendant(of: find.byType(LiStatusShadow), matching: find.byType(IgnorePointer)), findsOneWidget);
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(LiStatusShadow), matching: find.byType(DecoratedBox)),
      );
      final ramp = (box.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(ramp.colors.first, const Color(0x18000000), reason: '#E7E7E7 over white');
      expect(ramp.colors.last.a, 0);
      expect(ramp.begin, Alignment.topCenter);
    });
  });

  group('ReactionArt: the website\'s six (HOME_TIMELINE.md §1.9)', () {
    test('each reaction keeps the website\'s glyph, gradient and ink', () {
      final expected = {
        ReactionKind.like: (Icons.thumb_up_rounded, 0xFF5AA6F0, 0xFF0A66C2, 0xFF0A66C2),
        ReactionKind.celebrate: (Icons.sign_language_rounded, 0xFF8BC86B, 0xFF44712E, 0xFF44712E),
        ReactionKind.support: (Icons.volunteer_activism_rounded, 0xFFC9B3EC, 0xFF8A6BBE, 0xFF715E86),
        ReactionKind.love: (Icons.favorite_rounded, 0xFFF59A7B, 0xFFDF4D2A, 0xFFB24020),
        ReactionKind.insightful: (Icons.emoji_objects_rounded, 0xFFF8CB6E, 0xFFE7A33E, 0xFF915907),
        ReactionKind.funny: (Icons.sentiment_very_satisfied_rounded, 0xFF6FD3E3, 0xFF1A9AB0, 0xFF1A707E),
      };
      expect(expected.keys, ReactionKind.values, reason: 'all six, in LinkedIn\'s order');
      for (final MapEntry(key: kind, value: (glyph, from, to, ink)) in expected.entries) {
        final art = ReactionArt.of(kind);
        expect((art.glyph, art.from, art.to, art.ink), (glyph, Color(from), Color(to), Color(ink)), reason: kind.name);
        expect(reactionInk(kind), Color(ink));
      }
    });

    testWidgets('a badge is a top-left to bottom-right gradient disc, its white glyph 60 % of it', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [ReactionArt.badge(ReactionKind.love, 20), ReactionArt.badge(ReactionKind.funny, 16, ring: true)],
          ),
        ),
      );
      final plain = find.byType(ReactionBadge).first;
      expect(tester.getSize(plain), const Size(20, 20));
      final disc = tester.widget<DecoratedBox>(find.descendant(of: plain, matching: find.byType(DecoratedBox)));
      final gradient = (disc.decoration as BoxDecoration).gradient! as LinearGradient;
      expect((gradient.begin, gradient.end), (Alignment.topLeft, Alignment.bottomRight));
      expect(tester.widget<Icon>(find.descendant(of: plain, matching: find.byType(Icon))).size, 12);
      expect(tester.widget<Icon>(find.descendant(of: plain, matching: find.byType(Icon))).color, LiLook.white);
      // A ringed face: 16 dp with a 0.75 dp white ring, so the disc is the 14.5 dp LinkedIn shows.
      final ringed = find.byType(ReactionBadge).last;
      expect(tester.getSize(ringed), const Size(16, 16));
      final icon = tester.widget<Icon>(find.descendant(of: ringed, matching: find.byType(Icon)));
      expect(icon.size, closeTo(14.5 * 0.6, 1e-9));
    });

    test('the faces show the most used kinds first, LinkedIn\'s order on a tie, at most three', () {
      expect(topReactionKinds({ReactionKind.love: 2, ReactionKind.like: 88, ReactionKind.insightful: 4}), [
        ReactionKind.like,
        ReactionKind.insightful,
        ReactionKind.love,
      ]);
      expect(topReactionKinds({ReactionKind.funny: 3, ReactionKind.celebrate: 3, ReactionKind.support: 0}), [
        ReactionKind.celebrate,
        ReactionKind.funny,
      ]);
      expect(topReactionKinds({for (final kind in ReactionKind.values) kind: 5}), [
        ReactionKind.like,
        ReactionKind.celebrate,
        ReactionKind.support,
      ]);
      expect(topReactionKinds({}), isEmpty);
    });

    testWidgets('faces are 16 dp, 12 dp apart, each over the one before, three at most', (tester) async {
      expect(
        [
          for (final n in [0, 1, 2, 3, 4]) ReactionFaces.widthFor(n),
        ],
        [0, 16, 28, 40, 40],
      );
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: ReactionFaces(
              kinds: [ReactionKind.like, ReactionKind.insightful, ReactionKind.love, ReactionKind.funny],
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(ReactionFaces)), const Size(40, 16));
      final faces = tester.widgetList<ReactionBadge>(find.byType(ReactionBadge)).toList();
      expect([for (final f in faces) f.kind], [ReactionKind.like, ReactionKind.insightful, ReactionKind.love]);
      expect(faces.every((f) => f.ring && f.size == LiLook.face), isTrue);
      expect([for (var i = 0; i < 3; i++) tester.getTopLeft(find.byType(ReactionBadge).at(i)).dx], [0, 12, 24]);
      // A Stack paints its children in order: the later face is the later child, drawn on top.
      final stack = tester.widget<Stack>(find.descendant(of: find.byType(ReactionFaces), matching: find.byType(Stack)));
      expect(
        [for (final child in stack.children) ((child as Positioned).child as ReactionBadge).kind],
        [ReactionKind.like, ReactionKind.insightful, ReactionKind.love],
      );
    });
  });

  group("LiType: the group screens' roles (GROUPS.md §6.2)", () {
    const w4 = FontWeight.w400, w5 = FontWeight.w500, w6 = FontWeight.w600, w7 = FontWeight.w700;

    /// Each role: its size, weight, colour, and its measured pitch (null for a single line on Roboto's own box).
    final groupRoles = <String, (TextStyle, double, FontWeight, int, double?)>{
      // 20.4 sp: on the phone LinkedIn's titles are 2 % larger than a 20 sp Roboto Medium (device check, 4 Dec 2026).
      'toolbarTitle': (LiType.toolbarTitle, 20.4, w5, 0xFF191919, null),
      'toolbarAction': (LiType.toolbarAction, 16, w5, 0xFF404040, null),
      'formAction': (LiType.formAction, 14, w5, 0xFF0A66C2, null),
      'formActionOff': (LiType.formActionOff, 14, w5, 0xFFB3B3B3, null),
      'inviteAction': (LiType.inviteAction, 16, w5, 0xFF0A66C2, null),
      'inviteActionOff': (LiType.inviteActionOff, 16, w5, 0xFF8D8D8D, null),
      'groupField': (LiType.groupField, 16, w4, 0xFF191919, null),
      'groupFieldHint': (LiType.groupFieldHint, 16, w4, 0xFF666666, null),
      'inviteField': (LiType.inviteField, 18, w4, 0xFF191919, null),
      'inviteHint': (LiType.inviteHint, 18, w4, 0xFF666666, null),
      'listSearch': (LiType.listSearch, 14, w4, 0xFF191919, null),
      'listSearchHint': (LiType.listSearchHint, 14, w4, 0xFF666666, null),
      'tab': (LiType.tab, 14, w5, 0xFF404040, null),
      'tabSelected': (LiType.tabSelected, 14, w5, 0xFF01754F, null),
      'emptyTitle': (LiType.emptyTitle, 24, w7, 0xFF191919, 28.13),
      'emptyBody': (LiType.emptyBody, 14, w4, 0xFF666666, 16.38),
      'emptySmallTitle': (LiType.emptySmallTitle, 16, w5, 0xFF191919, null),
      'groupName': (LiType.groupName, 24, w7, 0xFF191919, 28.19),
      'typeKind': (LiType.typeKind, 14, w5, 0xFF191919, null),
      'typeCount': (LiType.typeCount, 14, w4, 0xFF191919, null),
      'membersCount': (LiType.membersCount, 14, w4, 0xFF1A1A1A, null),
      'cardHeader': (LiType.cardHeader, 20, w7, 0xFF191919, null),
      'aboutText': (LiType.aboutText, 14, w4, 0xFF1A1A1A, 16.38),
      'footerLink': (LiType.footerLink, 16, w5, 0xFF0A66C2, null),
      'pillFilled': (LiType.pillFilled, 16, w5, 0xFFFFFFFF, null),
      'pillPrimary': (LiType.pillPrimary, 16, w5, 0xFF0A66C2, null),
      'pillSecondary': (LiType.pillSecondary, 16, w5, 0xFF404040, null),
      'textButtonGrey': (LiType.textButtonGrey, 16, w5, 0xFF666666, null),
      'personName': (LiType.personName, 16, w5, 0xFF000000, null),
      'personLine': (LiType.personLine, 14, w4, 0xFF000000, 16.38),
      'personMeta': (LiType.personMeta, 12, w4, 0xFF666666, null),
      'personStanding': (LiType.personStanding, 12, w5, 0xFF666666, null),
      'roleChip': (LiType.roleChip, 14, w5, 0xFF171717, null),
      'discoverName': (LiType.discoverName, 16, w5, 0xFF1A1A1A, null),
      'discoverCount': (LiType.discoverCount, 12, w4, 0xFF666666, null),
      'activityText': (LiType.activityText, 14, w4, 0xFF191919, null),
      'detailLabel': (LiType.detailLabel, 14, w4, 0xFF1A1A1A, null),
      'detailValue': (LiType.detailValue, 14, w4, 0xFF666666, null),
      'sheetTitle': (LiType.sheetTitle, 18, w5, 0xFF191919, null),
      'sheetRowText': (LiType.sheetRowText, 14, w5, 0xFF666666, null),
      'choiceLabel': (LiType.choiceLabel, 16, w5, 0xFF404040, null),
      'choiceSub': (LiType.choiceSub, 12, w4, 0xFF666666, null),
      'dialogTitle': (LiType.dialogTitle, 20, w5, 0xFF191919, 23.44),
      'dialogText': (LiType.dialogText, 16, w4, 0xFF191919, 18.75),
      'dialogButton': (LiType.dialogButton, 14, w5, 0xFF666666, null),
      'toast': (LiType.toast, 14, w4, 0xFF191919, null),
      'welcomeTitle': (LiType.welcomeTitle, 16, w7, 0xFF191919, 18.75),
      'welcomeSub': (LiType.welcomeSub, 16, w4, 0xFF666666, null),
      'noteSender': (LiType.noteSender, 14, w5, 0xFF1A1A1A, null),
      'noteText': (LiType.noteText, 14, w4, 0xFF191919, 16.4),
      'welcomeCardTitle': (LiType.welcomeCardTitle, 16, w7, 0xFF191919, 18.75),
      'welcomeCardText': (LiType.welcomeCardText, 16, w4, 0xFF1A1A1A, 18.7),
      'countBadge': (LiType.countBadge, 14, w5, 0xFF0A66C2, null),
      'groupAuthor': (LiType.groupAuthor, 16, w7, 0xFF404040, null),
      'adminBadge': (LiType.adminBadge, 12, w7, 0xFF56687A, null),
      'followLink': (LiType.followLink, 16, w5, 0xFF0A66C2, null),
      'pinnedText': (LiType.pinnedText, 14, w4, 0xFF1A1A1A, null),
      'pinPrompt': (LiType.pinPrompt, 14, w4, 0xFF666666, 16.38),
      'groupBody': (LiType.groupBody, 14, w4, 0xFF1A1A1A, 18.29),
      'groupBodyTitle': (LiType.groupBodyTitle, 14, w6, 0xFF1A1A1A, 18.29),
      'groupBodyMore': (LiType.groupBodyMore, 14, w4, 0xFF666666, 18.29),
      'groupBodyLink': (LiType.groupBodyLink, 14, w7, 0xFF0A66C2, 18.29),
      'groupBodyBold': (LiType.groupBodyBold, 14, w7, 0xFF1A1A1A, 18.29),
      'countsText': (LiType.countsText, 14, w4, 0xFF666666, null),
      'actionWord': (LiType.actionWord, 12, w5, 0xFF404040, null),
      'actionWordOff': (LiType.actionWordOff, 12, w5, 0xFFC6C6C6, null),
      'previewName': (LiType.previewName, 14, w5, 0xFF1A1A1A, null),
      'previewText': (LiType.previewText, 14, w4, 0xFF1A1A1A, 16.4),
      'previewAction': (LiType.previewAction, 12, w5, 0xFF666666, null),
      'guestFooter': (LiType.guestFooter, 14, w4, 0xFF1A1A1A, 16.38),
      'suggestTitle': (LiType.suggestTitle, 14, w5, 0xFF191919, null),
      'suggestSub': (LiType.suggestSub, 12, w4, 0xFF3E3F3F, null),
      'searchAllLink': (LiType.searchAllLink, 14, w5, 0xFF0A66C2, null),
      'footerSentence': (LiType.footerSentence, 14, w4, 0xFF191919, 16.4),
      'footerSentenceLink': (LiType.footerSentenceLink, 14, w7, 0xFF0A66C2, 16.4),
      'formLabelFloat': (LiType.formLabelFloat, 12, w4, 0xFF666666, null),
      'formHelper': (LiType.formHelper, 12, w4, 0xFF666666, null),
      'formError': (LiType.formError, 12, w4, 0xFFCC1016, null),
      'formSection': (LiType.formSection, 14, w4, 0xFF666666, null),
      'formStrong': (LiType.formStrong, 14, w4, 0xFF1A1A1A, null),
      'formOptionHint': (LiType.formOptionHint, 12, w4, 0xFF666666, 14.48),
      'formSentence': (LiType.formSentence, 14, w4, 0xFF191919, 16.38),
      'callout': (LiType.callout, 14, w4, 0xFF56687A, 16.38),
      'calloutLink': (LiType.calloutLink, 14, w7, 0xFF56687A, 16.38),
      'figure': (LiType.figure, 24, w7, 0xFF191919, null),
      'figureLabel': (LiType.figureLabel, 14, w4, 0xFF666666, null),
      'chartLabel': (LiType.chartLabel, 12, w4, 0xFF666666, null),
      'noticeText': (LiType.noticeText, 12, w4, 0xFF616161, 14.48),
    };

    test(
      'every role is Roboto, inherits nothing, and has the size, weight, colour and pitch the contract measured',
      () {
        for (final MapEntry(key: role, value: (style, size, weight, colour, pitch)) in groupRoles.entries) {
          expect(style.inherit, isFalse, reason: role);
          expect(style.fontFamily, 'Roboto', reason: role);
          expect((style.fontSize, style.fontWeight, style.color), (size, weight, Color(colour)), reason: role);
          expect(style.height, closeTo(pitch == null ? LiType.robotoLine : pitch / size, 1e-9), reason: role);
        }
      },
    );

    // The device check (4 Dec 2026) found the 500 words it measured ("Create", the tabs) within 1 % of LinkedIn's
    // width: 500 stays untracked (decision 29, settled).
    test('a 500 role is untracked; the rest keep the 14 sp rule; two set their own', () {
      for (final MapEntry(key: role, value: (style, size, weight, _, _)) in groupRoles.entries) {
        final tracking = switch (role) {
          // LinkedIn's dialog buttons are tracked 0.09 em, and its toast sets its words 0.2 dp tight (LI-MEM).
          'dialogButton' => 1.26,
          'toast' => -0.2,
          _ when weight == FontWeight.w500 => 0.0,
          _ when size != 14 => 0.0,
          _ when weight == FontWeight.w600 => LiType.tracking14SemiBold,
          _ => LiType.tracking14,
        };
        expect(style.letterSpacing, tracking, reason: role);
      }
      expect(LiType.tracking500, 0);
      // No Home role is 500, so the new rule moves none of them.
      expect(LiType.menuRow.letterSpacing, LiType.tracking14SemiBold);
      expect(LiType.body.letterSpacing, LiType.tracking14);
    });
  });

  group("LiLook: the group screens' lengths and colours (GROUPS.md §6.1)", () {
    test('the toolbar shadow is the capture\'s 17 rows: each grey is its black alpha over white', () {
      expect(LiLook.toolbarShadow, hasLength(17));
      expect(LiLook.toolbarShadowAlphas, hasLength(17));
      for (var i = 0; i < 17; i++) {
        final grey = (LiLook.toolbarShadow[i].r * 255).round();
        expect(255 - grey, LiLook.toolbarShadowAlphas[i], reason: 'row $i');
      }
      expect(LiLook.groupToolbarShadow * LiLook.refDpr, closeTo(17, 1e-9));
    });

    test('lengths Android drew in whole pixels stay whole at 420 dpi', () {
      double px(double dp) => dp * LiLook.refDpr;
      for (final (name, dp, pixels) in [
        ('groupSide', LiLook.groupSide, 32.0),
        ('groupSectionGap', LiLook.groupSectionGap, 21.0),
        ('groupPostGap', LiLook.groupPostGap, 20.0),
        ('groupLogo', LiLook.groupLogo, 215.0),
        ('groupBodyPitch', LiLook.groupBodyPitch, 48.0),
        ('groupPillHalf', LiLook.groupPillHalf, 434.0),
        ('groupDialogWidth', LiLook.groupDialogWidth, 940.0),
        ('groupToastHeight', LiLook.groupToastHeight, 127.0),
        ('groupDiscoverCardWidth', LiLook.groupDiscoverCardWidth, 498.0),
        ('groupMineRow', LiLook.groupMineRow, 200.0),
      ]) {
        expect(px(dp), closeTo(pixels, 1e-9), reason: name);
      }
      // The top card's two pills end where LinkedIn's Share does (355.0 dp), and the round "•••" (its 32 dp ring
      // centred in its 48 dp box) ends 12.2 dp from the right edge.
      expect(LiLook.groupSide + 2 * LiLook.groupPillHalf + LiLook.groupPillGap, closeTo(355.0, 0.1));
      expect(
        LiLook.groupMoreCircleBoxLeft + (48 + LiLook.groupMoreCircle) / 2 + LiLook.groupSide,
        closeTo(liPhoneSize.width, 0.01),
      );
    });
  });

  group('The group kit (GROUPS.md §6.4): what each piece does', () {
    Future<BuildContext> pumpPage(WidgetTester tester, Widget page) async {
      useLinkedInPhone(tester);
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) {
                context = c;
                return page;
              },
            ),
          ),
        ),
      );
      return context;
    }

    testWidgets(
      'the toast says its words for 4 s, one at a time, closes on its X and stays over a page pushed after it',
      (tester) async {
        final context = await pumpPage(tester, const SizedBox.expand());
        showGroupToast(context, 'Group successfully joined.');
        await tester.pump();
        expect(find.text('Group successfully joined.'), findsOneWidget);
        // A new toast replaces the one on screen.
        showGroupToast(context, 'You have left the group.');
        await tester.pump();
        expect(find.byKey(const ValueKey('li-toast')), findsOneWidget);
        expect(find.text('Group successfully joined.'), findsNothing);
        // It sits 8 dp from the sides and the foot, 48.4 dp tall.
        final card = tester.getRect(find.byKey(const ValueKey('li-toast')));
        expect(card.left, closeTo(LiLook.groupToastSide, 0.01));
        expect(card.right, closeTo(liPhoneSize.width - LiLook.groupToastSide, 0.01));
        expect(card.bottom, closeTo(liPhoneSize.height - LiLook.groupToastBottom, 0.01));
        expect(card.height, closeTo(LiLook.groupToastHeight, 0.01));
        // A page pushed while it shows goes under it.
        unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())));
        await tester.pumpAndSettle();
        expect(find.text('You have left the group.').hitTestable(), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        expect(find.byKey(const ValueKey('li-toast')), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        expect(find.byKey(const ValueKey('li-toast')), findsNothing, reason: 'gone after 4 s');
        showGroupToast(context, 'Invitation ignored.');
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('li-toast-close')));
        await tester.pump();
        expect(find.byKey(const ValueKey('li-toast')), findsNothing, reason: 'closed by its X');
      },
    );

    testWidgets('the dialog answers true for its action and false for Cancel or the scrim', (tester) async {
      final context = await pumpPage(tester, const SizedBox.expand());
      Future<bool> ask() =>
          showLiDialog(context, title: 'Leave Pune Site Heads?', message: 'You will no longer …', action: 'Leave');
      var answer = ask();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('li-dialog')), findsOneWidget);
      expect(tester.getSize(find.byKey(const ValueKey('li-dialog'))).width, closeTo(LiLook.groupDialogWidth, 0.01));
      await tester.tap(find.byKey(const ValueKey('li-dialog-confirm')));
      await tester.pumpAndSettle();
      expect(await answer, isTrue);
      answer = ask();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('li-dialog-cancel')));
      await tester.pumpAndSettle();
      expect(await answer, isFalse);
      answer = ask();
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(await answer, isFalse);
    });

    testWidgets("the groups sheet opens its rows; a disabled menu row does nothing; it ends above the gesture area", (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
      tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
      final context = await pumpPage(tester, const SizedBox.expand());
      final taps = <String>[];
      unawaited(
        showGroupSheet<void>(
          context,
          builder: (_) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GroupSheetRow(glyph: LiGlyph.leave, label: 'Leave this group', onTap: () => taps.add('leave')),
              GroupMenuRow(
                glyph: LiGlyph.pin,
                label: 'Pin to top of group',
                enabled: false,
                onTap: () => taps.add('pin'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final sheet = tester.getRect(find.byKey(const ValueKey('group-sheet')));
      expect(
        sheet.bottom,
        closeTo(liPhoneSize.height - LiLook.statusBar, 0.01),
        reason: 'above the 24 dp gesture area',
      );
      expect(sheet.height, closeTo(LiLook.groupGripBar + 2 * LiLook.groupSheetRow + LiLook.groupSheetFoot, 0.01));
      await tester.tap(find.text('Pin to top of group'));
      await tester.tap(find.text('Leave this group'));
      expect(taps, ['leave']);
    });

    testWidgets('a pill answers anywhere in its 48 dp box, not when disabled, and names itself', (tester) async {
      final handle = tester.ensureSemantics();
      var joins = 0;
      await pumpPage(
        tester,
        Column(
          children: [
            LiGroupPill(
              key: const ValueKey('join'),
              label: 'Join',
              look: LiPillLook.filled,
              glyph: LiGlyph.plus,
              width: LiLook.groupPillWide,
              semanticLabel: 'Join group',
              onTap: () => joins++,
            ),
            const LiGroupPill(key: ValueKey('off'), label: 'Join', look: LiPillLook.filled, width: 120),
          ],
        ),
      );
      final box = tester.getRect(find.byKey(const ValueKey('join')));
      expect(box.height, 48);
      await tester.tapAt(box.topCenter + const Offset(0, 3));
      await tester.tap(find.byKey(const ValueKey('join')));
      expect(joins, 2, reason: 'above the drawn pill and on it');
      await tester.tap(find.byKey(const ValueKey('off')));
      expect(joins, 2);
      expect(find.bySemanticsLabel('Join group'), findsOneWidget);
      handle.dispose();
    });

    testWidgets("the toolbar's leading button pops the page, or does what it is given", (tester) async {
      final context = await pumpPage(tester, const SizedBox.expand());
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(appBar: LiToolbar(title: 'Groups')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Groups'), findsOneWidget);
      expect(tester.getSize(find.byKey(const ValueKey('li-toolbar'))).height, LiLook.groupToolbar);
      await tester.tap(find.byKey(const ValueKey('li-toolbar-back')));
      await tester.pumpAndSettle();
      expect(find.text('Groups'), findsNothing);
      var closed = 0;
      await pumpPage(tester, LiToolbar(leading: LiToolbarLeading.close, onLeading: () => closed++));
      await tester.tap(find.byKey(const ValueKey('li-toolbar-close')));
      expect(closed, 1);
    });

    // The device check (4 Dec 2026, the ICR app beside LinkedIn on the same emulator): LinkedIn's "Groups" is 169 px
    // wide where a 20 sp title was 164 (cap 38 px against 37), and its letters stand 2 px higher (ink foot 156 px
    // against 158); "Create a new group" the same 2 px (foot 155), its "C" from 192 px where ICR's started at 194.
    // SkParagraph draws the words on their ascent rounded to a whole dp; 18.6 dp rounds up 0.4 dp at 20 sp, 19.0 dp
    // under 0.1 dp at 20.4 sp. So 20.4 sp sets the words 1 px higher on the same baseline, the baselines move 1 px
    // (95 to 94 px, the form's 94 to 93) and the feet land on LinkedIn's; this host drew the 20 sp foot where the phone
    // did (158 px).
    testWidgets("the toolbar's title: 20.4 sp from x 72, its baseline 94 px under the bar's top (the form's 93 px)", (
      tester,
    ) async {
      await pumpPage(
        tester,
        const Column(
          children: [
            LiToolbar(title: 'Groups'),
            LiToolbar(leading: LiToolbarLeading.formClose, title: 'Create a new group'),
          ],
        ),
      );
      final bars = find.byKey(const ValueKey('li-toolbar'));
      for (final (i, words, baselinePx) in [(0, 'Groups', 94), (1, 'Create a new group', 93)]) {
        // The bar's own 56 dp, under whatever status bar the page gives it.
        final barTop = tester.getBottomLeft(bars.at(i)).dy - LiLook.groupToolbar;
        final text = find.text(words);
        expect(tester.widget<Text>(text).style!.fontSize, 20.4, reason: words);
        expect(_baselineOf(tester, text) - barTop, closeTo(baselinePx * LiLook.refPx, 0.01), reason: words);
        expect(tester.getTopLeft(text).dx, closeTo(LiLook.groupToolbarTitleLeft, 0.01), reason: words);
      }
    });

    testWidgets("the toolbar's titles ink where LinkedIn's do: the first letter from x 192 px, its foot on g02's and "
        "g12's rows", (tester) async {
      useLinkedInPhone(tester);
      for (final (title, form, foot) in [('Groups', false, 156), ('Create a new group', true, 155)]) {
        const key = ValueKey('bar');
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(padding: EdgeInsets.only(top: LiLook.statusBar)),
              child: Align(
                alignment: Alignment.topLeft,
                child: RepaintBoundary(
                  key: key,
                  child: SizedBox(
                    width: liPhoneSize.width,
                    child: LiToolbar(leading: form ? LiToolbarLeading.formClose : LiToolbarLeading.back, title: title),
                  ),
                ),
              ),
            ),
          ),
        );
        // The first letter ("G", "C"): its pixels at least half inked (#191919 / #1A1A1A over white).
        final letter = await _inkBox(tester, find.byKey(key), const Rect.fromLTWH(180, 63, 46, 147), 140);
        expect(letter.left, 192, reason: title);
        expect(letter.bottom, foot, reason: title);
      }
    });

    // LinkedIn's toolbar arrow (g02, m07, m13; g05, m03, g07, g11 on the group page) is flatter than the timeline's
    // back: its arms reach 6 dp from the point, not 7, and its shaft runs on to x 20. Measured where it is drawn, under
    // a 24 dp status bar: 43 x 33 px of #666666 at 30 % ink, x 52-94, y 120-152 (110-142 on the group page).
    testWidgets("the toolbar's back is LinkedIn's arrow, in LinkedIn's pixels, in both placements", (tester) async {
      useLinkedInPhone(tester);
      for (final (groupPlacement, top) in [(false, 120), (true, 110)]) {
        const key = ValueKey('bar');
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(padding: EdgeInsets.only(top: LiLook.statusBar)),
              child: Align(
                alignment: Alignment.topLeft,
                child: RepaintBoundary(
                  key: key,
                  child: SizedBox(
                    width: liPhoneSize.width,
                    child: LiToolbar(groupPlacement: groupPlacement, title: 'Groups'),
                  ),
                ),
              ),
            ),
          ),
        );
        final arrow = tester.widget<LiIcon>(
          find.descendant(of: find.byKey(const ValueKey('li-toolbar-back')), matching: find.byType(LiIcon)),
        );
        expect((arrow.glyph, arrow.size, arrow.color), (LiGlyph.toolbarBack, 24, LiLook.secondary));
        final ink = await _inkBox(tester, find.byKey(key), const Rect.fromLTWH(0, 0, 147, 210), 209);
        final where = groupPlacement ? 'the group page' : 'the Groups page';
        expect(ink.left, closeTo(52, 1), reason: where);
        expect(ink.right, closeTo(94, 1), reason: where);
        expect(ink.top, closeTo(top, 1), reason: where);
        expect(ink.bottom, closeTo(top + 32, 1), reason: where);
      }
    });

    // LI-MEM §2.4: a face with no photo is LinkedIn's ghost, never a monogram, which the 11.8 dp each later face
    // covers would cut ("BB" read "BE").
    testWidgets('a face pile draws every photo-less face as the ghost, whatever its initials; a photo as itself', (
      tester,
    ) async {
      const picture = FeedPicture.asset('assets/images/demo/councils/cover_cxo.png');
      await pumpPage(
        tester,
        const Column(
          children: [
            LiFacePile(photos: [null, null, null], initials: ['BB', 'VV', 'AM']),
            LiFacePile(photos: [picture, null], initials: ['KR', 'LN']),
          ],
        ),
      );
      final first = find.byType(LiFacePile).first, second = find.byType(LiFacePile).last;
      expect(find.descendant(of: first, matching: find.byType(LiGhostAvatar)), findsNWidgets(3));
      expect(find.descendant(of: first, matching: find.byType(FeedAvatar)), findsNothing);
      expect(find.descendant(of: second, matching: find.byType(FeedAvatar)), findsOneWidget);
      expect(find.descendant(of: second, matching: find.byType(LiGhostAvatar)), findsOneWidget);
      expect(find.text('BB'), findsNothing);
    });

    testWidgets('every button the kit names for a screen reader can be pressed by one', (tester) async {
      final handle = tester.ensureSemantics();
      final pressed = <String>[];
      final context = await pumpPage(
        tester,
        Column(
          children: [
            LiToolbar(
              title: 'Groups',
              onLeading: () => pressed.add('back'),
              actions: [LiToolbarAction(label: 'Create', semanticLabel: 'Create a new group', onTap: () {})],
            ),
            LiTabRow(tabs: const ['My groups', 'Requested'], index: 0, onTap: (i) => pressed.add('tab $i')),
            LiFooterLink(label: 'Show all', onTap: () => pressed.add('show all')),
            LiChevronRow(label: 'Pending posts', count: 1, onTap: () => pressed.add('pending')),
            GroupMenuRow(glyph: LiGlyph.bookmark, label: 'Save', onTap: () => pressed.add('save')),
          ],
        ),
      );
      Matcher pressable(String label) => isSemantics(label: label, isButton: true, hasTapAction: true);
      // The node a widget's own Semantics makes (a widget whose top render object sits above it answers its parent's).
      SemanticsNode nodeIn(Finder widget) =>
          tester.getSemantics(find.descendant(of: widget, matching: find.byType(Semantics)).first);
      expect(tester.getSemantics(find.byKey(const ValueKey('li-toolbar-back'))), pressable('Back'));
      expect(nodeIn(find.byType(LiToolbarAction)), pressable('Create a new group'));
      expect(tester.getSemantics(find.byKey(const ValueKey('li-tab:1'))), pressable('Requested, Tab 2 of 2'));
      expect(nodeIn(find.byType(LiFooterLink)), pressable('Show all'));
      expect(nodeIn(find.byType(LiChevronRow)), pressable('Pending posts, 1'));
      expect(nodeIn(find.byType(GroupMenuRow)), pressable('Save'));
      tester.semantics.tap(find.semantics.byLabel('Back'));
      tester.semantics.tap(find.semantics.byLabel('Requested, Tab 2 of 2'));
      tester.semantics.tap(find.semantics.byLabel('Save'));
      expect(pressed, ['back', 'tab 1', 'save']);
      unawaited(showLiDialog(context, title: 'Leave?', message: 'Sure?', action: 'Leave'));
      showGroupToast(context, 'Request withdrawn.');
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.byKey(const ValueKey('li-dialog-confirm'))), pressable('Leave'));
      expect(tester.getSemantics(find.byKey(const ValueKey('li-toast-close'))), pressable('Close'));
      handle.dispose();
    });

    testWidgets('the tabs say which they are and report a tap', (tester) async {
      final handle = tester.ensureSemantics();
      final tapped = <int>[];
      await pumpPage(tester, LiTabRow(tabs: const ['My groups', 'Requested', 'Discover'], index: 0, onTap: tapped.add));
      expect(find.bySemanticsLabel('My groups, Tab 1 of 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Discover, Tab 3 of 3'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('li-tab:2')));
      expect(tapped, [2]);
      expect(tester.getSize(find.byType(LiTabRow)).height, closeTo(LiLook.groupTabRow + LiLook.hairline, 0.01));
      handle.dispose();
    });

    testWidgets('a field cuts its words at its limit, counts them, and puts a problem in its helper\'s place', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpPage(
        tester,
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              LiUnderlineField(
                label: 'Group name *',
                helper: 'Name your group',
                maxLength: 100,
                controller: controller,
              ),
              const LiUnderlineField(
                label: 'Topics (up to 5)',
                helper: 'Up to 5, separated by commas.',
                error: 'Choose up to 5 topics.',
              ),
            ],
          ),
        ),
      );
      expect(find.text('0/100'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'x' * 1200);
      await tester.pump();
      expect(controller.text.length, 100);
      expect(find.text('100/100'), findsOneWidget);
      expect(find.text('Choose up to 5 topics.'), findsOneWidget);
      expect(find.text('Up to 5, separated by commas.'), findsNothing);
    });

    testWidgets("a list's search clears its words with its X", (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final changes = <String>[];
      var cleared = 0;
      await pumpPage(
        tester,
        LiListSearchRow(
          hint: 'Search groups',
          controller: controller,
          onChanged: changes.add,
          onClear: () => cleared++,
          fieldKey: const ValueKey('field'),
          clearKey: const ValueKey('clear'),
        ),
      );
      expect(find.byKey(const ValueKey('clear')), findsNothing);
      expect(tester.getSize(find.byType(LiListSearchRow)).height, closeTo(LiLook.groupSearchRow, 0.01));
      await tester.enterText(find.byKey(const ValueKey('field')), 'hvac');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('clear')));
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(changes, ['hvac', '']);
      expect(cleared, 1);
      expect(find.byKey(const ValueKey('clear')), findsNothing);
    });

    testWidgets('a chevron row shows its count only above 0, grouped, and opens on a tap', (tester) async {
      var opened = 0;
      await pumpPage(
        tester,
        Column(
          children: [
            LiChevronRow(glyph: LiGlyph.groupPeople, label: 'Members', count: 1204, onTap: () => opened++),
            LiChevronRow(label: 'Pending posts', count: 0, onTap: () => opened++),
          ],
        ),
      );
      expect(find.text('1,204'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      await tester.tap(find.text('Pending posts'));
      expect(opened, 1);
    });

    testWidgets('a sub-line is one line cut with "…"; with subLines it runs on, the row a line taller per line', (
      tester,
    ) async {
      const sentence =
          'People who match your industries, job titles or skills join at once. Everyone else asks to join.';
      await pumpPage(
        tester,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LiChevronRow(key: const ValueKey('cut'), glyph: LiGlyph.settings, label: 'A', sub: sentence, onTap: () {}),
            LiChevronRow(
              key: const ValueKey('whole'),
              glyph: LiGlyph.settings,
              label: 'B',
              sub: sentence,
              subLines: 2,
              onTap: () {},
            ),
            LiChevronRow(
              key: const ValueKey('short'),
              glyph: LiGlyph.messaging,
              label: 'C',
              sub: 'Off',
              subLines: 2,
              onTap: () {},
            ),
          ],
        ),
      );
      RenderParagraph words(String row) => tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.descendant(of: find.byKey(ValueKey(row)), matching: find.text(row == 'short' ? 'Off' : sentence)),
          matching: find.byType(RichText),
          matchRoot: true,
        ),
      );
      double height(String row) => tester.getSize(find.byKey(ValueKey(row))).height;
      expect(words('cut').didExceedMaxLines, isTrue, reason: 'one line, cut');
      expect(height('cut'), closeTo(LiLook.groupChoiceRow, 0.01));
      expect(words('whole').didExceedMaxLines, isFalse, reason: 'whole on two lines');
      final line = words('cut').size.height;
      expect(words('whole').size.height, closeTo(2 * line, 0.01));
      expect(height('whole'), closeTo(LiLook.groupChoiceRow + line, 0.01));
      // A short sub-line keeps the row's 54.1 dp; the glyph and the chevron stay on the taller row's middle.
      expect(height('short'), closeTo(LiLook.groupChoiceRow, 0.01));
      final row = tester.getRect(find.byKey(const ValueKey('whole')));
      for (final glyph in [LiGlyph.settings, LiGlyph.chevronRight]) {
        final icon = find.descendant(
          of: find.byKey(const ValueKey('whole')),
          matching: find.byWidgetPredicate((w) => w is LiIcon && w.glyph == glyph),
        );
        expect(tester.getCenter(icon).dy, closeTo(row.center.dy, 0.01), reason: glyph.name);
      }
    });

    testWidgets("a filled pill casts Join's shadow unless it is told not to (the welcome screen's Continue)", (
      tester,
    ) async {
      await pumpPage(
        tester,
        Column(
          children: [
            LiGroupPill(key: const ValueKey('raised'), label: 'Join', look: LiPillLook.filled, onTap: () {}),
            LiGroupPill(
              key: const ValueKey('flat'),
              label: 'Continue to group',
              look: LiPillLook.filled,
              shadow: false,
              onTap: () {},
            ),
          ],
        ),
      );
      ShapeDecoration face(String key) =>
          tester
                  .widget<DecoratedBox>(
                    find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(DecoratedBox)).first,
                  )
                  .decoration
              as ShapeDecoration;
      expect(face('raised').shadows, isNotEmpty);
      expect(face('flat').shadows ?? const <BoxShadow>[], isEmpty);
      expect(face('flat').color, LiLook.blue);
    });

    testWidgets("the empty state carries its keys, and the art and logo draw LinkedIn's stand-ins", (tester) async {
      await pumpPage(
        tester,
        Column(
          children: [
            Expanded(
              child: LiEmptyState(
                art: GroupArtKind.posts,
                title: 'No posts to show',
                body: 'Be the first to post in this group.',
                action: LiGroupPill(label: 'Discover', look: LiPillLook.primary, onTap: () {}),
              ),
            ),
            const GroupLogoArt(size: 48),
            const SizedBox(width: 120, child: GroupCoverArt()),
            const GroupLogoArt(logo: FeedPicture.asset('assets/images/demo/councils/cover_cxo.png'), size: 48),
          ],
        ),
      );
      expect(find.byKey(const ValueKey('li-empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('li-empty-action')), findsOneWidget);
      expect(find.byType(GroupIllustration), findsOneWidget);
      expect(find.byType(DefaultGroupLogo), findsOneWidget, reason: 'no logo: the grey tile with the groups mark');
      expect(find.byType(DefaultGroupCover), findsOneWidget);
      expect(tester.getSize(find.byType(GroupCoverArt)), const Size(120, 30), reason: '4:1');
    });
  });
}

/// The ink pixels of [glyph] drawn alone at [size] at the reference density, black on white: those at least 30 %
/// inked, as the captures were measured (Android leaves a faint 12 % halo beside every edge, Flutter a partial pixel).
Future<List<(int, int)>> _glyphInk(WidgetTester tester, LiGlyph glyph, double size) async {
  useLinkedInPhone(tester);
  const key = ValueKey('glyph');
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: key,
          child: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: Padding(
              // 8 dp = 21 px: the glyph's box starts on a pixel, as Android's do.
              padding: const EdgeInsets.all(8),
              child: LiIcon(glyph, size: size, color: const Color(0xFF000000)),
            ),
          ),
        ),
      ),
    ),
  );
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  late ByteData bytes;
  late int width;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: LiLook.refDpr);
    width = image.width;
    bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  });
  return [
    for (var i = 0; i < bytes.lengthInBytes; i += 4)
      // A clipped half pixel at the frame's edge is transparent, not ink.
      if (bytes.getUint8(i + 3) == 255 && bytes.getUint8(i) <= 178) ((i ~/ 4) % width, (i ~/ 4) ~/ width),
  ];
}

/// A one-line text's baseline on the screen: its paragraph's alphabetic baseline under the paragraph's top.
double _baselineOf(WidgetTester tester, Finder text) {
  final rich = find.descendant(of: text, matching: find.byType(RichText), matchRoot: true);
  final paragraph = tester.renderObject<RenderParagraph>(rich);
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    maxLines: paragraph.maxLines,
  )..layout(maxWidth: paragraph.size.width);
  final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  painter.dispose();
  return tester.getTopLeft(rich).dy + baseline;
}

/// The ink box, in device pixels at the reference density, of what [boundary] (a `RepaintBoundary`) draws inside
/// [region] (pixels): the pixels whose red is at most [darkest], as the captures were measured (30 % of #666666 over
/// white is 209). Its edges are the first and last inked pixels' indices.
Future<Rect> _inkBox(WidgetTester tester, Finder boundary, Rect region, int darkest) async {
  final render = tester.renderObject<RenderRepaintBoundary>(boundary);
  late ByteData bytes;
  late int width;
  await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: LiLook.refDpr);
    width = image.width;
    bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  });
  var left = 1 << 30, top = 1 << 30, right = -1, bottom = -1;
  for (var i = 0; i < bytes.lengthInBytes; i += 4) {
    final x = (i ~/ 4) % width, y = (i ~/ 4) ~/ width;
    if (!region.contains(Offset(x.toDouble(), y.toDouble()))) continue;
    if (bytes.getUint8(i + 3) < 255 || bytes.getUint8(i) > darkest) continue;
    if (x < left) left = x;
    if (x > right) right = x;
    if (y < top) top = y;
    if (y > bottom) bottom = y;
  }
  return Rect.fromLTRB(left.toDouble(), top.toDouble(), right.toDouble(), bottom.toDouble());
}
