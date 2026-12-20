// A group's post card (GROUPS.md §2.3), its menu (§2.4) and the post page's group row (§2.5): the group look of
// LiPostCard under a GroupCardContext, each control checked by the API call it makes through the TimelineController,
// or by what it opens (the sheets' openers recorded through CardSheets, the timeline's ways out through NavSpy, the
// pin through GroupCardContext.onPin). Settlement S1: comments, their count and the preview follow the API's rule for
// every reader. Home's card is untouched: the same post drawn without the group look keeps Home's parts.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/widgets/post_photo_viewer.dart' show PostPhotoViewer;
import 'package:icr_mobile/features/timeline/card/card_sheets.dart';
import 'package:icr_mobile/features/timeline/card/group_card_context.dart';
import 'package:icr_mobile/features/timeline/card/li_post_card.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/look/reaction_art.dart';
import 'package:icr_mobile/features/timeline/post/timeline_post_screen.dart';
import 'package:icr_mobile/features/timeline/sheets/comments_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/post_menu_sheet.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:provider/provider.dart';

import 'helpers/account_harness.dart' show ApiHandler, ApiReply, FakeApi;
import 'helpers/feed_fixtures.dart' show fixtureNow, timelineCard;
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart';
import 'helpers/li_phone.dart';
import 'helpers/offline_feed.dart';
import 'helpers/timeline_harness.dart' show HandTimers, NavSpy;

void main() {
  setUpAll(loadAppFonts);

  Finder key(String name) => find.byKey(ValueKey(name));

  group('the head (§2.3.3)', () {
    testWidgets('name, " • 3rd+" on its baseline, the headline cut at a word with " …", the third line', (
      tester,
    ) async {
      final bench = _Bench([_post('p1', author: _asha)]);
      await bench.open(tester);
      expect(find.text('Asha Menon'), findsOneWidget);
      expect(find.text('\u00A0• 3rd+'), findsOneWidget);
      final headline = tester.widget<Text>(find.textContaining('Facilities Director'));
      expect(headline.data, endsWith(' …'));
      expect(headline.data!.length, lessThan((_asha['headline']! as String).length));
      expect(find.text('3d • '), findsOneWidget);
      // The name and the degree share a baseline (Home lifts the degree 1.66 dp).
      expect(
        _baselineOf(tester, find.text('Asha Menon')),
        closeTo(_baselineOf(tester, find.text('\u00A0• 3rd+')), 0.01),
      );
      // The name's baseline 14.86 dp under the photo's top, the headline's 31.62, the third line's 48.0.
      final photoTop = tester.getTopLeft(key('li-author:p1')).dy + 32 * LiLook.refPx;
      expect(_baselineOf(tester, find.text('Asha Menon')) - photoTop, closeTo(LiLook.groupNameBaseline, 0.01));
      expect(
        _baselineOf(tester, find.textContaining('Facilities Director')) - photoTop,
        closeTo(LiLook.groupHeadlineBaseline, 0.01),
      );
      expect(_baselineOf(tester, find.text('3d • ')) - photoTop, closeTo(LiLook.groupThirdBaseline, 0.01));
    });

    testWidgets('"★ Admin" once for the group\'s owners and managers, none for anyone else', (tester) async {
      final bench = _Bench(
        [_post('admin', author: _asha), _post('plain', author: _kiran)],
        admins: {'u-asha'},
      );
      await bench.open(tester);
      expect(key('li-admin:admin'), findsOneWidget);
      expect(key('li-admin:plain'), findsNothing);
      expect(find.text('Admin'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp(r'^Admin • 3 days ago • Visible to anyone on or off ICR$')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^3 days ago • Visible to anyone on or off ICR$')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets("a private group's post: the padlock, read as visible to the group's members only", (tester) async {
      final bench = _Bench([_post('p1', author: _asha, private: true)], private: true);
      await bench.open(tester);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp(r'Visible to group members only$')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('no X, no line above the post, no " • in <group>"', (tester) async {
      final bench = _Bench([_post('p1', author: _asha)]);
      await bench.open(tester);
      expect(key('li-hide:p1'), findsNothing);
      expect(key('li-context:p1'), findsNothing);
      expect(key('li-group:p1'), findsNothing);
      expect(find.textContaining('in Pune Site Heads'), findsNothing);
    });

    testWidgets('"+ Follow" follows the author and leaves; never on the reader\'s own post', (tester) async {
      final bench = _Bench(
        [_post('p1', author: _asha), _post('own', author: _me)],
        routes: {
          'POST /members/u-asha/follow': (_) => {'followers': 1},
        },
      );
      await bench.open(tester);
      expect(key('li-follow:p1'), findsOneWidget);
      expect(key('li-follow:own'), findsNothing);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel('Follow Asha Menon'), findsOneWidget);
      semantics.dispose();
      await tester.tap(key('li-follow:p1'));
      await bench.settle(tester);
      expect(bench.api.count('POST /members/u-asha/follow'), 1);
      expect(key('li-follow:p1'), findsNothing);
    });

    testWidgets('a refused follow comes back with the API\'s sentence in the group toast', (tester) async {
      final bench = _Bench(
        [_post('p1', author: _asha)],
        routes: {'POST /members/u-asha/follow': (_) => ApiReply.refusal(403, 'You cannot follow this member.')},
      );
      await bench.open(tester);
      await tester.tap(key('li-follow:p1'));
      await bench.settle(tester);
      expect(key('li-follow:p1'), findsOneWidget);
      expect(key('li-toast'), findsOneWidget);
      expect(find.text('You cannot follow this member.'), findsOneWidget);
      await _closeToast(tester);
    });

    testWidgets('the ⋮ opens the menu; the photo and the name open the profile', (tester) async {
      final bench = _Bench([_post('p1', author: _asha)]);
      await bench.open(tester);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel('Post options'), findsOneWidget);
      semantics.dispose();
      await tester.tap(key('li-more:p1'));
      await tester.pump();
      expect(bench.opened, [('menu', 'p1')]);
      await tester.tap(find.text('Asha Menon'));
      await tester.pump();
      expect(bench.nav.of('profile'), ['u-asha']);
    });

    testWidgets("the reader's own waiting post says so on its third line", (tester) async {
      final bench = _Bench([_post('held', author: _me, held: true), _post('pending', author: _me, pending: true)]);
      await bench.open(tester);
      expect(find.text(' • Waiting for the group’s managers'), findsOneWidget);
      expect(find.text(' • Awaiting review'), findsOneWidget);
    });
  });

  group('"Pinned by admin" and the "Pin this post" strip (§2.3.1, §2.3.2)', () {
    testWidgets('the pinned post: the row holds the ⋮, the 64 dp head none, "+ Follow" at the right edge', (
      tester,
    ) async {
      final bench = _Bench([_post('p1', author: _asha, pinned: true)]);
      await bench.open(tester);
      expect(key('li-pinned:p1'), findsOneWidget);
      expect(find.text('Pinned by admin'), findsOneWidget);
      expect(key('li-more:p1'), findsOneWidget);
      final row = tester.getRect(key('li-pinned:p1'));
      final more = tester.getRect(key('li-more:p1'));
      expect(more.top, greaterThanOrEqualTo(row.top));
      expect(more.bottom, lessThanOrEqualTo(row.bottom));
      expect(tester.getSize(key('li-author:p1')).height, closeTo(LiLook.groupPostHeaderPinned, 0.01));
      expect(tester.getTopRight(key('li-follow:p1')).dx, closeTo(liPhoneSize.width, 0.01));
      await tester.tap(key('li-more:p1'));
      await tester.pump();
      expect(bench.opened, [('menu', 'p1')]);
    });

    testWidgets('the strip on the offered post, for the people who run the group; its pill pins it', (tester) async {
      final bench = _Bench(
        [_post('p1', author: _asha), _post('p2', author: _kiran)],
        manager: true,
        offerPin: 'p1',
      );
      await bench.open(tester);
      expect(key('li-pin-strip:p1'), findsOneWidget);
      expect(key('li-pin-strip:p2'), findsNothing);
      expect(find.text('Highlight this post by pinning it at the top.'), findsOneWidget);
      expect(tester.getSize(key('li-author:p1')).height, closeTo(LiLook.groupPostHeader, 0.01));
      await tester.tap(key('li-pin-this:p1'));
      await tester.pump();
      expect(bench.pins, [('p1', true)]);
    });

    testWidgets('no strip for a reader who does not run the group, nor on a held or pinned post', (tester) async {
      for (final (rows, manager) in [
        ([_post('p1', author: _asha)], false),
        ([_post('p1', author: _me, held: true)], true),
        ([_post('p1', author: _asha, pinned: true)], true),
      ]) {
        final bench = _Bench(rows, manager: manager, offerPin: 'p1');
        await bench.open(tester);
        expect(key('li-pin-strip:p1'), findsNothing);
      }
    });

    testWidgets('while a pin is on its way the strip\'s pill waits at 40 %', (tester) async {
      final bench = _Bench([_post('p1', author: _asha)], manager: true, offerPin: 'p1', pinning: true);
      await bench.open(tester);
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: find.text('Pin this post'), matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, LiLook.groupDisabledOpacity);
      await tester.tap(key('li-pin-this:p1'));
      await tester.pump();
      expect(bench.pins, isEmpty);
    });
  });

  group('the words (§2.3.4)', () {
    testWidgets('three rows at the 18.29 dp pitch, "…" and "more" both #666666; a tap opens them, no signal', (
      tester,
    ) async {
      final bench = _Bench([_post('p1', author: _asha, html: _longHtml)]);
      await bench.open(tester);
      final cut = tester.widget<RichText>(find.descendant(of: key('li-body-more:p1'), matching: find.byType(RichText)));
      final spans = <TextSpan>[];
      cut.text.visitChildren((span) {
        if (span is TextSpan && span.text != null) spans.add(span);
        return true;
      });
      final ellipsis = spans.firstWhere((s) => s.text == '…');
      final more = spans.firstWhere((s) => s.text == '\u00A0more');
      expect(ellipsis.style!.color, LiLook.secondary);
      expect(more.style!.color, LiLook.secondary);
      expect(spans.first.style!.height! * 14, closeTo(18.29, 0.001));
      await tester.tap(key('li-body:p1'));
      await tester.pump();
      expect(key('li-body-more:p1'), findsNothing);
      await tester.runAsync(bench.controller.flushSignals);
      expect(bench.api.count('POST /timeline/signals'), 0);
    });

    testWidgets("the words' block starts at the head's foot, its first baseline 19.43 dp down", (tester) async {
      final bench = _Bench([_post('p1', author: _asha, html: '<p>One line of words.</p>')]);
      await bench.open(tester);
      final head = tester.getRect(key('li-author:p1'));
      final words = find.descendant(of: key('li-body:p1'), matching: find.byType(RichText));
      final top = tester.getTopLeft(words).dy;
      final first = _firstBaselineOf(tester, words);
      // Within 0.05 dp: a one-line block's own ascent is 0.04 dp shorter than the measured paragraph's.
      expect(top + first - head.bottom, closeTo(LiLook.groupBodyFirstBaseline, 0.05));
      expect(tester.getTopLeft(words).dx, closeTo(LiLook.groupSide, 0.01));
    });

    testWidgets('a photo opens full screen without telling the timeline', (tester) async {
      final bench = _Bench([
        _post('p1', author: _asha, images: const ['room.jpg']),
      ], spySheets: false);
      await bench.open(tester);
      await tester.tap(key('li-photo:p1:0'));
      await tester.pumpAndSettle();
      expect(find.byType(PostPhotoViewer), findsOneWidget);
      await tester.runAsync(bench.controller.flushSignals);
      expect(bench.api.count('POST /timeline/signals'), 0);
    });
  });

  group('the counts line (§2.3.5)', () {
    testWidgets('faces and the total at the left, "3 comments • 1 repost" at the right, for every reader', (
      tester,
    ) async {
      for (final member in [true, false]) {
        final bench = _Bench([
          _post('p1', author: _asha, likes: 1204, reactions: const {'LIKE': 1000, 'LOVE': 204}, replies: 3, reposts: 1),
        ], member: member);
        await bench.open(tester);
        expect(key('li-counts:p1'), findsOneWidget);
        expect(find.text('1,204'), findsOneWidget);
        expect(find.text('3 comments'), findsOneWidget);
        expect(find.text('1 repost'), findsOneWidget);
        expect(find.byType(ReactionFaces), findsOneWidget);
      }
    });

    testWidgets('one of each in the singular; the parts that are 0 left out', (tester) async {
      final bench = _Bench([
        _post('a', author: _asha, replies: 1),
        _post('b', author: _kiran, reposts: 9),
        _post('c', author: _leela, likes: 1, reactions: const {'LIKE': 1}),
      ]);
      await bench.open(tester);
      expect(find.text('1 comment'), findsOneWidget);
      expect(find.text('9 reposts'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(key('li-counts-comments:b'), findsNothing);
      expect(key('li-counts-reactions:a'), findsNothing);
    });

    testWidgets('no counts line (and no line under it) for a post with nothing to count', (tester) async {
      final bench = _Bench([_post('p1', author: _asha)]);
      await bench.open(tester);
      expect(key('li-counts:p1'), findsNothing);
      // The bar starts 8.4 dp under the words' last baseline.
      final words = find.descendant(of: key('li-body:p1'), matching: find.byType(RichText));
      final bar = tester.getRect(key('li-like:p1'));
      final last = tester.getTopLeft(words).dy + _lastBaselineOf(tester, words);
      expect(bar.top - last, closeTo(LiLook.groupBodyToCounts, 1.0));
    });

    testWidgets('the total opens who reacted; the comments part the comments', (tester) async {
      final bench = _Bench([
        _post('p1', author: _asha, likes: 4, reactions: const {'LIKE': 4}, replies: 2),
      ]);
      await bench.open(tester);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel('4 reactions'), findsOneWidget);
      semantics.dispose();
      await tester.tap(key('li-counts-reactions:p1'));
      await tester.tap(key('li-counts-comments:p1'));
      await tester.pump();
      expect(bench.opened, [('reactions', 'p1'), ('comments', 'p1')]);
    });
  });

  group('the bar (§2.3.6)', () {
    testWidgets('four equal columns, each a 16 dp glyph over its word', (tester) async {
      final bench = _Bench([_post('p1', author: _asha)]);
      await bench.open(tester);
      final width = liPhoneSize.width / 4;
      for (final (i, name) in ['li-like:p1', 'li-comment:p1', 'li-repost:p1', 'li-send:p1'].indexed) {
        final rect = tester.getRect(key(name));
        expect(rect.left, closeTo(i * width, 0.01));
        expect(rect.width, closeTo(width, 0.01));
        expect(rect.height, closeTo(LiLook.groupActionBar, 0.01));
      }
      for (final word in ['Like', 'Comment', 'Repost', 'Send']) {
        expect(find.text(word), findsOneWidget);
      }
    });

    testWidgets('Like likes; a reaction shows its face and its name in its ink', (tester) async {
      final bench = _Bench(
        [_post('p1', author: _asha), _post('p2', author: _kiran, myReaction: 'CELEBRATE', likes: 1)],
        routes: {
          'POST /forum/threads/p1/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
        },
      );
      await bench.open(tester);
      await tester.tap(key('li-like:p1'));
      await bench.settle(tester);
      expect(bench.api.last('POST /forum/threads/p1/vote').json['reaction'], 'LIKE');
      final celebrate = tester.widget<Text>(find.descendant(of: key('li-like:p2'), matching: find.text('Celebrate')));
      expect(celebrate.style!.color, reactionInk(ReactionKind.celebrate));
    });

    testWidgets("Comment follows the API's rule for every reader: live where the post admits anyone (S1)", (
      tester,
    ) async {
      final bench = _Bench([_post('p1', author: _asha)], member: false);
      await bench.open(tester);
      await tester.tap(key('li-comment:p1'));
      await tester.pump();
      expect(bench.opened, [('comments', 'p1')]);
    });

    testWidgets('Comment greyed and inert where comments are off; Repost greyed on a private group\'s post', (
      tester,
    ) async {
      final bench = _Bench([
        _post('off', author: _asha, commentScope: 'NOBODY'),
        _post('private', author: _kiran, private: true),
      ]);
      await bench.open(tester);
      final off = tester.widget<Text>(find.descendant(of: key('li-comment:off'), matching: find.text('Comment')));
      expect(off.style!.color, LiLook.disabledAction);
      final repost = tester.widget<Text>(find.descendant(of: key('li-repost:private'), matching: find.text('Repost')));
      expect(repost.style!.color, LiLook.disabledAction);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel('Comment, unavailable'), findsOneWidget);
      semantics.dispose();
      await tester.tap(key('li-comment:off'));
      await tester.tap(key('li-repost:private'));
      await tester.pump();
      expect(bench.opened, isEmpty);
    });

    testWidgets('a held post cannot be reposted; Repost and Send open their sheets otherwise', (tester) async {
      final bench = _Bench([_post('held', author: _me, held: true), _post('p1', author: _asha)]);
      await bench.open(tester);
      await tester.tap(key('li-repost:held'));
      await tester.tap(key('li-repost:p1'));
      await tester.tap(key('li-send:p1'));
      await tester.pump();
      expect(bench.opened, [('repost', 'p1'), ('send', 'p1')]);
    });

    testWidgets("the reader's own post keeps Home's impressions row", (tester) async {
      final bench = _Bench([_post('own', author: _me, impressions: 58)]);
      await bench.open(tester);
      expect(key('li-impressions:own'), findsOneWidget);
      expect(find.text('58 impressions'), findsOneWidget);
    });
  });

  group('the previewed comment (§2.3.7, decision 36)', () {
    for (final (target, what) in [
      ('li-preview:p1', 'the preview'),
      ('li-preview-like:p1', 'its "Like"'),
      ('li-preview-reply:p1', 'its "Reply"'),
    ]) {
      testWidgets('the newest comment under the bar for every reader: $what opens the sheet at it', (tester) async {
        final bench = _Bench(
          [_post('p1', author: _asha, replies: 3, latest: _reply('r9', _tomas, 'Spot on. #energy'))],
          member: false,
          routes: {'GET /forum/threads/slug-p1/replies': (_) => groupsPageJson(const [], limit: 10)},
        );
        await bench.open(tester);
        expect(key('li-preview:p1'), findsOneWidget);
        expect(find.text('Tomas Fernandes'), findsOneWidget);
        expect(find.text('Like'), findsNWidgets(2));
        expect(find.text('Reply'), findsOneWidget);
        expect(find.byType(TimelineCommentsSheet), findsNothing);
        await tester.tap(key(target));
        await bench.settle(tester);
        final sheet = tester.widget<TimelineCommentsSheet>(find.byType(TimelineCommentsSheet));
        expect(sheet.replyId, 'r9');
        expect(sheet.post.id, 'p1');
        expect(bench.api.count('GET /forum/threads/slug-p1/replies'), 1);
      });
    }

    testWidgets('no preview for a post without a comment', (tester) async {
      final bench = _Bench([_post('p1', author: _asha)]);
      await bench.open(tester);
      expect(key('li-preview:p1'), findsNothing);
    });

    testWidgets('the words of a three-line comment end a 48 dp row 160 dp under the bar, as measured', (tester) async {
      final bench = _Bench([
        _post(
          'p1',
          author: _asha,
          latest: _reply(
            'r1',
            _tomas,
            'Spot on. We saw the same in our towers once the lobbies had their own loop, and the AHUs ran far less at '
                'night. #energy #chillers',
          ),
        ),
      ]);
      await bench.open(tester);
      expect(tester.getSize(key('li-preview:p1')).height, closeTo(160, 0.5));
    });
  });

  group('a repost with words (§2.3.4)', () {
    testWidgets("the original in the group's box, with its own \"+ Follow\" that follows its author", (tester) async {
      final bench = _Bench(
        [_post('p1', author: _asha, repostOf: _original())],
        routes: {
          'POST /members/u-leela/follow': (_) => {'followers': 1},
        },
      );
      await bench.open(tester);
      expect(key('li-repost-of:p1'), findsOneWidget);
      expect(find.text('Leela Pillai'), findsOneWidget);
      await tester.tap(key('li-repost-follow:p1'));
      await bench.settle(tester);
      expect(bench.api.count('POST /members/u-leela/follow'), 1);
      expect(key('li-repost-follow:p1'), findsNothing);
    });

    testWidgets("a repost of something gone keeps Home's sentence", (tester) async {
      final bench = _Bench([_post('p1', author: _asha, repostGone: true)]);
      await bench.open(tester);
      expect(find.text('The post this shared is no longer available.'), findsOneWidget);
    });
  });

  group('the group post menu (§2.4)', () {
    Future<_Bench> openMenu(
      WidgetTester tester,
      Map<String, Object?> post, {
      bool member = true,
      bool manager = false,
      bool pinning = false,
      Map<String, ApiHandler> routes = const {},
      TimelineNav? nav,
      void Function(BuildContext)? onReported,
    }) async {
      final bench = _Bench(
        [post],
        member: member,
        manager: manager,
        pinning: pinning,
        routes: routes,
        spySheets: false,
        nav: nav,
        onReported: onReported,
      );
      await bench.open(tester);
      await tester.tap(key('li-more:${post['id']}'));
      await tester.pumpAndSettle();
      return bench;
    }

    List<String> rows(WidgetTester tester) {
      final shown = [
        for (final item in PostMenuItem.values)
          if (find.byKey(ValueKey(item.key)).evaluate().isNotEmpty) item.key,
      ];
      shown.sort((a, b) => tester.getTopLeft(key(a)).dy.compareTo(tester.getTopLeft(key(b)).dy));
      return shown;
    }

    testWidgets("an outsider: Save, Share via, Report post, Block <name>, in the groups shell", (tester) async {
      await openMenu(tester, _post('p1', author: _asha), member: false);
      expect(key('group-sheet'), findsOneWidget);
      expect(key('li-sheet:menu'), findsNothing);
      expect(rows(tester), ['menu:save', 'menu:share-via', 'menu:report', 'menu:block']);
      expect(find.text('Block Asha Menon'), findsOneWidget);
    });

    testWidgets('a member adds "Copy link to post"; owners and managers "Pin to top of group"', (tester) async {
      await openMenu(tester, _post('p1', author: _asha));
      expect(rows(tester), ['menu:save', 'menu:share-via', 'menu:copy-link', 'menu:report', 'menu:block']);
      Navigator.of(tester.element(key('group-sheet'))).pop();
      await tester.pumpAndSettle();
      await openMenu(tester, _post('p1', author: _asha), manager: true);
      expect(rows(tester), ['menu:save', 'menu:share-via', 'menu:copy-link', 'menu:pin', 'menu:report', 'menu:block']);
      expect(find.text('Pin to top of group'), findsOneWidget);
    });

    testWidgets("the reader's own post: Edit post, Who can comment on this post?, Delete post", (tester) async {
      await openMenu(tester, _post('own', author: _me));
      expect(rows(tester), [
        'menu:save',
        'menu:share-via',
        'menu:copy-link',
        'menu:edit',
        'menu:who-can-comment',
        'menu:delete',
      ]);
    });

    testWidgets('no pin row on a post waiting for review', (tester) async {
      await openMenu(tester, _post('held', author: _me, held: true), manager: true);
      expect(key('menu:pin'), findsNothing);
      expect(key('menu:unpin'), findsNothing);
    });

    testWidgets('Pin hands the post to the page; on a pinned post it is "Unpin from top of group"', (tester) async {
      var bench = await openMenu(tester, _post('p1', author: _asha), manager: true);
      await tester.tap(key('menu:pin'));
      await tester.pumpAndSettle();
      expect(bench.pins, [('p1', true)]);
      bench = await openMenu(tester, _post('p2', author: _asha, pinned: true), manager: true);
      expect(find.text('Unpin from top of group'), findsOneWidget);
      await tester.tap(key('menu:unpin'));
      await tester.pumpAndSettle();
      expect(bench.pins, [('p2', false)]);
    });

    testWidgets('while a pin is on its way Pin waits at 40 % and does nothing', (tester) async {
      final bench = await openMenu(tester, _post('p1', author: _asha), manager: true, pinning: true);
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: find.text('Pin to top of group'), matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, LiLook.groupDisabledOpacity);
      await tester.tap(key('menu:pin'));
      await tester.pumpAndSettle();
      expect(bench.pins, isEmpty);
    });

    testWidgets('Save saves and says so in the group toast', (tester) async {
      final bench = await openMenu(
        tester,
        _post('p1', author: _asha),
        routes: {
          'POST /forum/threads/p1/save': (_) => {'saved': true},
        },
      );
      await tester.tap(key('menu:save'));
      await bench.settle(tester);
      expect(bench.api.count('POST /forum/threads/p1/save'), 1);
      expect(key('li-toast'), findsOneWidget);
      expect(find.text('Post saved'), findsOneWidget);
      await _closeToast(tester);
    });

    testWidgets('Copy link to post copies the tagged address and says "Link copied"', (tester) async {
      final bench = await openMenu(tester, _post('p1', author: _asha));
      await tester.tap(key('menu:copy-link'));
      await bench.settle(tester);
      expect(bench.nav.of('copy').single, contains('/community/slug-p1'));
      expect(bench.nav.of('copy').single, contains('utm_medium=copy_link'));
      expect(find.text('Link copied'), findsOneWidget);
      await _closeToast(tester);
    });

    testWidgets("Share via shares the native-tagged address (Home's branch)", (tester) async {
      final bench = await openMenu(tester, _post('p1', author: _asha));
      await tester.tap(key('menu:share-via'));
      await bench.settle(tester);
      expect(bench.nav.of('share').single, contains('utm_medium=native'));
    });

    testWidgets("Report post: the card stays and the page says the website's notice", (tester) async {
      final reported = <String>[];
      final spy = NavSpy();
      final nav = TimelineNav(
        openProfile: spy.nav.openProfile,
        openCompany: spy.nav.openCompany,
        openPath: spy.nav.openPath,
        openLink: spy.nav.openLink,
        openMessages: spy.nav.openMessages,
        openVideo: spy.nav.openVideo,
        openNotifications: spy.nav.openNotifications,
        openSearch: spy.nav.openSearch,
        openAccount: spy.nav.openAccount,
        openRailTab: spy.nav.openRailTab,
        report: (context, post, {reply}) async {
          reported.add(post.id);
          return true;
        },
        confirmBlock: spy.nav.confirmBlock,
        share: spy.nav.share,
        copyLink: spy.nav.copyLink,
      );
      var notices = 0;
      await openMenu(
        tester,
        _post('p1', author: _asha),
        nav: nav,
        onReported: (_) => notices++,
      );
      await tester.tap(key('menu:report'));
      await tester.pumpAndSettle();
      expect(reported, ['p1']);
      expect(notices, 1);
      expect(key('li-card:p1'), findsOneWidget);
      expect(groupReportedSentence, 'Thanks. A moderator will look at your report.');
    });

    testWidgets('without a page notice the toast says it', (tester) async {
      final spy = NavSpy();
      final nav = TimelineNav(
        openProfile: spy.nav.openProfile,
        openCompany: spy.nav.openCompany,
        openPath: spy.nav.openPath,
        openLink: spy.nav.openLink,
        openMessages: spy.nav.openMessages,
        openVideo: spy.nav.openVideo,
        openNotifications: spy.nav.openNotifications,
        openSearch: spy.nav.openSearch,
        openAccount: spy.nav.openAccount,
        openRailTab: spy.nav.openRailTab,
        report: (context, post, {reply}) async => true,
        confirmBlock: spy.nav.confirmBlock,
        share: spy.nav.share,
        copyLink: spy.nav.copyLink,
      );
      await openMenu(tester, _post('p1', author: _asha), nav: nav);
      await tester.tap(key('menu:report'));
      await tester.pumpAndSettle();
      expect(find.text('Thanks. A moderator will look at your report.'), findsOneWidget);
      await _closeToast(tester);
    });

    testWidgets('Delete post asks, deletes, and the toast says so', (tester) async {
      final bench = await openMenu(
        tester,
        _post('own', author: _me),
        routes: {
          'DELETE /forum/threads/own': (_) => {'success': true},
        },
      );
      await tester.tap(key('menu:delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete post?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Delete').last);
      await bench.settle(tester);
      expect(bench.api.count('DELETE /forum/threads/own'), 1);
      expect(find.text('Post deleted.'), findsOneWidget);
      await _closeToast(tester);
    });

    testWidgets('Block <name> asks through the timeline\'s nav', (tester) async {
      final bench = await openMenu(tester, _post('p1', author: _asha));
      await tester.tap(key('menu:block'));
      await tester.pumpAndSettle();
      expect(bench.nav.of('block'), ['u-asha']);
    });

    testWidgets("Home's menu is unchanged outside a group's list", (tester) async {
      final bench = _Bench([_post('p1', author: _asha)], spySheets: false, groupScope: false);
      await bench.open(tester, look: PostCardLook.home);
      await tester.tap(key('li-more:p1'));
      await tester.pumpAndSettle();
      expect(key('li-sheet:menu'), findsOneWidget);
      expect(key('group-sheet'), findsNothing);
      expect(key('menu:copy-link'), findsNothing);
      expect(key('menu:not-interested'), findsOneWidget);
    });
  });

  group("Home's card is not the group's", () {
    testWidgets('the same post in Home\'s look keeps Home\'s parts and none of the group\'s', (tester) async {
      final bench = _Bench([
        _post(
          'p1',
          author: _asha,
          pinned: true,
          likes: 3,
          reactions: const {'LIKE': 3},
          latest: _reply('r', _tomas, 'Hi'),
        ),
      ], groupScope: false);
      await bench.open(tester, look: PostCardLook.home);
      expect(key('li-pinned:p1'), findsNothing);
      expect(key('li-counts:p1'), findsNothing);
      expect(key('li-preview:p1'), findsNothing);
      expect(key('li-follow:p1'), findsNothing);
      expect(key('li-faces:p1'), findsOneWidget);
      expect(find.textContaining('in Pune Site Heads'), findsOneWidget);
    });
  });

  group("the post page's group row (§2.5)", () {
    Future<NavSpy> openPage(WidgetTester tester, Map<String, Object?> post) async {
      final bench = _Bench(
        [post],
        routes: {
          'GET /forum/threads/slug-${post['id']}/replies': (_) => groupsPageJson(const [], limit: 10),
          'POST /forum/threads/${post['id']}/view': (_) => {'recorded': true},
        },
      );
      await bench.load(tester);
      useLinkedInPhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: TimelineScope(
            controller: bench.controller,
            nav: bench.nav.nav,
            observeLifecycle: false,
            child: TimelinePostScreen(post: bench.posts.single),
          ),
        ),
      );
      await bench.settle(tester);
      return bench.nav;
    }

    testWidgets('a member group\'s post: the row names the group and opens it; the card says no "in <group>"', (
      tester,
    ) async {
      final nav = await openPage(tester, _post('p1', author: _asha));
      expect(key('li-group-row:p1'), findsOneWidget);
      expect(find.text('Pune Site Heads'), findsOneWidget);
      expect(find.textContaining('in Pune Site Heads'), findsNothing);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel('Pune Site Heads'), findsOneWidget);
      semantics.dispose();
      await tester.tap(key('li-group-row:p1'));
      await tester.pump();
      expect(nav.of('path'), ['/groups/pune-site-heads']);
      // The row: 40 dp, with its line under it, above the card.
      final row = tester.getRect(key('li-group-row:p1'));
      expect(row.height, closeTo(105 * LiLook.refPx + LiLook.hairline, 0.01));
      expect(row.bottom, lessThanOrEqualTo(tester.getTopLeft(key('li-card:p1')).dy + 0.01));
    });

    testWidgets("a chapter's post keeps the card's place line and gets no row", (tester) async {
      await openPage(tester, _post('p1', author: _asha, place: 'CHAPTER'));
      expect(key('li-group-row:p1'), findsNothing);
      expect(find.textContaining('in Pune Site Heads'), findsOneWidget);
    });
  });
}

// --- the bench ---------------------------------------------------------------------------------------------------------

/// A group's list on LinkedIn's phone: [rows] answered by `GET /forum/threads?groupSlug=`, read through the groups
/// source and kept by a started timeline controller ([TimelineController.adopt]), drawn in the group look under a
/// [GroupCardContext]. The sheets a card opens are recorded ([opened]) unless [spySheets] is off; the pins asked of
/// the page are recorded ([pins]).
class _Bench {
  _Bench(
    this.rows, {
    this.member = true,
    this.manager = false,
    this.private = false,
    this.pinning = false,
    this.offerPin,
    this.admins = const {},
    this.routes = const {},
    this.spySheets = true,
    this.groupScope = true,
    TimelineNav? nav,
    this.onReported,
  }) : customNav = nav;

  final List<Map<String, Object?>> rows;
  final bool member;
  final bool manager;
  final bool private;
  final bool pinning;
  final String? offerPin;
  final Set<String> admins;
  final Map<String, ApiHandler> routes;
  final bool spySheets;
  final bool groupScope;
  final TimelineNav? customNav;
  final void Function(BuildContext context)? onReported;

  final nav = NavSpy();
  final timers = HandTimers();
  final opened = <(String, String)>[];
  final pins = <(String, bool)>[];

  late final FakeApi api = groupsApi({'GET /forum/threads': (_) => groupsPageJson(rows, limit: 10), ...routes});
  late TimelineController controller;
  late List<FeedPost> posts;

  CardSheets get _sheets => CardSheets(
    menu: (context, item) async => opened.add(('menu', item.id)),
    comments: (context, item) async => opened.add(('comments', item.id)),
    repost: (context, item) async => opened.add(('repost', item.id)),
    send: (context, item) async => opened.add(('send', item.id)),
    reactions: (context, item) async => opened.add(('reactions', item.id)),
    photos: (context, item, index) async => opened.add(('photos', item.id)),
  );

  /// The controller started (the LinkedIn pass found) and the group's list adopted.
  Future<void> load(WidgetTester tester) async {
    controller = TimelineController(groupsTimelineOn(api), timers: timers, seen: SeenPosts());
    addTearDown(controller.dispose);
    await tester.runAsync(() async {
      await controller.start();
      posts = [
        for (final p in (await groupsRepositoryOn(api).posts('pune-site-heads')).items)
          const OfflinePictures({'room.jpg': 'post_control_room.jpg'}).post(p),
      ];
    });
    controller.adopt(posts);
  }

  Future<void> open(WidgetTester tester, {PostCardLook look = PostCardLook.group}) async {
    await load(tester);
    useLinkedInPhone(tester);
    Widget list = ListView(
      children: [for (final p in posts) LiPostCard(post: p, look: look)],
    );
    if (groupScope) {
      list = GroupCardContext(
        groupId: 'g-pune',
        slug: 'pune-site-heads',
        member: member,
        manager: manager,
        privateGroup: private,
        isAdminAuthor: admins.contains,
        offerPinPostId: offerPin,
        pinning: pinning,
        onPin: (context, post, {required pin}) async => pins.add((post.id, pin)),
        onReported: onReported,
        child: list,
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: Scaffold(
          body: TimelineScope(
            controller: controller,
            nav: customNav ?? nav.nav,
            observeLifecycle: false,
            child: Provider<CardSheets?>.value(value: spySheets ? _sheets : null, child: list),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  /// Lets the fake API's answers arrive (the degrees' batch is asked once its window is ticked), then draws.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    timers.tick(TimelineController.relationWindow);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }
}

/// Closes the group toast on screen (its 4 s timer is not left running when the test ends).
Future<void> _closeToast(WidgetTester tester) async {
  if (find.byKey(const ValueKey('li-toast-close')).evaluate().isEmpty) return;
  await tester.tap(find.byKey(const ValueKey('li-toast-close')));
  await tester.pumpAndSettle();
}

/// A one-line text's baseline on the screen, as the layout aligns it (`Baseline`, a baseline `Row`): the paragraph's
/// alphabetic baseline, which on this host differs from its line metrics by the line's rounding.
double _baselineOf(WidgetTester tester, Finder text) {
  final rich = find.descendant(of: text, matching: find.byType(RichText), matchRoot: true);
  final paragraph = tester.renderObject<RenderParagraph>(rich);
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    maxLines: paragraph.maxLines,
    textHeightBehavior: paragraph.textHeightBehavior,
  )..layout(maxWidth: paragraph.size.width);
  final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  painter.dispose();
  return tester.getTopLeft(rich).dy + baseline;
}

double _firstBaselineOf(WidgetTester tester, Finder words) =>
    _lineBaselines(tester.renderObject<RenderParagraph>(words)).first;

double _lastBaselineOf(WidgetTester tester, Finder words) =>
    _lineBaselines(tester.renderObject<RenderParagraph>(words)).last;

/// The baselines of [paragraph]'s lines, from a painter laid out as it is.
List<double> _lineBaselines(RenderParagraph paragraph) {
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    maxLines: paragraph.maxLines,
    textHeightBehavior: paragraph.textHeightBehavior,
  )..layout(maxWidth: paragraph.size.width);
  final baselines = [for (final line in painter.computeLineMetrics()) line.baseline];
  painter.dispose();
  return baselines;
}

// --- the posts (invented people and words) -----------------------------------------------------------------------------

const _longHtml =
    '<p>Night-time setpoints on the chillers</p><p></p>'
    '<p>We moved the plant to a 26 °C night setpoint across three towers and kept the lobbies on a separate loop. '
    'The first month saved us 9% on the chiller bill.</p>';

Map<String, Object?> _person(String id, String name, String headline) {
  final parts = name.split(' ');
  return {
    'id': id,
    'firstName': parts.first,
    'lastName': parts.skip(1).join(' '),
    'avatarUrl': null,
    'headline': headline,
    'reputation': 0,
  };
}

final _asha = _person(
  'u-asha',
  'Asha Menon',
  'Facilities Director, Workplace Strategy and Hard Services across forty sites in western India',
);
final _kiran = _person('u-kiran', 'Kiran Rao', 'Chief Engineer, Pune campus');
final _leela = _person('u-leela', 'Leela Pillai', 'Energy Manager');
final _tomas = _person('u-tomas', 'Tomas Fernandes', 'Soft services lead');
final _me = _person(groupsViewerId, 'Bhavna Buyer', 'Procurement Lead');

Map<String, Object?> _reply(String id, Map<String, Object?> author, String excerpt) => {
  'id': id,
  'author': author,
  'excerpt': excerpt,
  'createdAt': fixtureNow.subtract(const Duration(hours: 5)).toIso8601String(),
};

Map<String, Object?> _original() => {
  'id': 'orig',
  'slug': 'orig',
  'title': 'Three checks we run before every energy audit',
  'kind': 'POST',
  'excerpt': 'Three checks we run before every energy audit.',
  'author': _leela,
  'createdAt': fixtureNow.subtract(const Duration(days: 95)).toIso8601String(),
};

/// A post as a group's list sends it (`GET /forum/threads?groupSlug=`), in the group Pune Site Heads.
Map<String, Object?> _post(
  String id, {
  required Map<String, Object?> author,
  String? html,
  bool private = false,
  bool pinned = false,
  bool held = false,
  bool pending = false,
  int likes = 0,
  Map<String, Object?> reactions = const {},
  String? myReaction,
  int replies = 0,
  int reposts = 0,
  Map<String, Object?>? latest,
  String commentScope = 'ANYONE',
  List<String> images = const [],
  Map<String, Object?>? repostOf,
  bool repostGone = false,
  int? impressions,
  String place = 'GROUP',
}) => timelineCard(
  id,
  author: author,
  likes: likes,
  reactions: reactions,
  myReaction: myReaction,
  replyCount: replies,
  repostCount: reposts,
  age: const Duration(days: 3),
  extra: {
    'timeline': null,
    'postHtml': html ?? '<p>A post of a few words.</p>',
    'images': images,
    'group': {'kind': place, 'id': 'g-pune', 'name': 'Pune Site Heads', 'slug': 'pune-site-heads', 'private': private},
    'groupPinned': ?(pinned ? true : null),
    'heldForGroup': ?(held ? true : null),
    'moderation': pending ? 'PENDING' : 'APPROVED',
    'latestReply': latest,
    'commentScope': commentScope,
    'commentsOff': commentScope == 'NOBODY',
    'repostOf': repostOf,
    'repostGone': repostGone,
    'impressions': impressions,
  },
);
