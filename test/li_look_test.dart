import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/app_actions.dart';
import 'package:icr_mobile/core/widgets/workspace_embed.dart';
import 'package:icr_mobile/features/feed/feed_models.dart' show ReactionKind;
import 'package:icr_mobile/features/feed/widgets/feed_avatar.dart';
import 'package:icr_mobile/features/feed/widgets/home_header.dart';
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
      var left = 1 << 30, top = 1 << 30, right = -1, bottom = -1;
      for (var i = 0; i < bytes.lengthInBytes; i += 4) {
        // A clipped half pixel at the frame's edge is transparent, not ink.
        if (bytes.getUint8(i + 3) < 255 || bytes.getUint8(i) > 178) continue;
        final x = (i ~/ 4) % width, y = (i ~/ 4) ~/ width;
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
      return Size((right - left + 1).toDouble(), (bottom - top + 1).toDouble());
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
}
