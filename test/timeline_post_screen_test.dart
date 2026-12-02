// The post page (HOME_TIMELINE.md §1.11): a white page under a 44 dp back bar, the card with its words open, the
// comments as the comments sheet draws them, the box pinned at the foot; one view counted; a comment named by a link
// brought into view; the box in focus when asked; the card's Comment and the menu's Delete knowing the page; and
// `/community/<slug>` opening this page for a timeline post and the discussion page for anything else.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/forum/thread_screen.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/post/timeline_post_screen.dart';
import 'package:icr_mobile/features/timeline/sheets/comments/comment_row.dart' show LiCommentRow;
import 'package:icr_mobile/features/timeline/sheets/comments/comment_words.dart' show CommentWords;
import 'package:icr_mobile/features/timeline/sheets/comments_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/post_menu_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/sheet_look.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'timeline_sheets_test.dart' show SheetBench, commentJson, feedOf;

void main() {
  setUpAll(loadAppFonts);

  Map<String, Handler> routes({String author = 'u-author', List<Map<String, Object?>>? replies}) => {
    ...feedOf([timelineCard('p1', author: member(author, 'Post Author'), words: 'The post page words.')]),
    'GET /forum/threads/slug-p1/replies': (_) => page(
      replies ??
          [
            commentJson('c1', by: 'Asha Menon', authorId: 'u-a', body: 'First comment'),
            commentJson('c2', by: 'Kiran Rao', authorId: 'u-k', body: 'Second comment'),
          ],
    ),
    'POST /forum/threads/p1/view': (_) => {'success': true},
  };

  Future<void> openPage(WidgetTester tester, SheetBench bench, {String? replyId, bool focusBox = false}) async {
    unawaited(openTimelinePost(bench.page, bench.post('p1'), replyId: replyId, focusBox: focusBox));
    await tester.pumpAndSettle();
    await bench.settle(tester);
  }

  testWidgets('the page: the back bar, the card with its words, the comments, the box at the foot', (tester) async {
    final bench = SheetBench(routes());
    await bench.open(tester);
    await openPage(tester, bench);
    expect(find.byKey(const ValueKey('timeline-post-page')), findsOneWidget);
    final back = tester.getRect(find.byKey(const ValueKey('post-back')));
    expect(back.height, closeTo(LiLook.barButton, 0.01));
    expect(back.top, closeTo(0, 0.01));
    expect(find.byKey(const ValueKey('li-card:p1')), findsOneWidget);
    expect(find.textContaining('The post page words.'), findsWidgets);
    expect(find.byKey(const ValueKey('comment:c1')), findsOneWidget);
    expect(find.byKey(const ValueKey('comment:c2')), findsOneWidget);
    final box = tester.getRect(find.byKey(const ValueKey('comment-box')));
    expect(box.bottom, greaterThan(tester.getRect(find.byKey(const ValueKey('comment:c2'))).bottom));
    expect(bench.calls('POST', '/forum/threads/p1/view'), hasLength(1), reason: 'one view for the author');
    expect(bench.calls('GET', '/forum/threads/slug-p1/replies'), hasLength(1));
  });

  testWidgets("the reader's own post counts no view", (tester) async {
    final bench = SheetBench(routes(author: timelineViewerId));
    await bench.open(tester);
    await openPage(tester, bench);
    expect(bench.calls('POST', '/forum/threads/p1/view'), isEmpty);
  });

  testWidgets('the back arrow leaves the page', (tester) async {
    final bench = SheetBench(routes());
    await bench.open(tester);
    await openPage(tester, bench);
    await tester.tap(find.byKey(const ValueKey('post-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('timeline-post-page')), findsNothing);
  });

  testWidgets('opened to comment: the box has the focus', (tester) async {
    final bench = SheetBench(routes());
    await bench.open(tester);
    await openPage(tester, bench, focusBox: true);
    final field = tester.widget<TextField>(find.byKey(const ValueKey('comment-box')));
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets('a comment named by a link is brought into view and tinted', (tester) async {
    final bench = SheetBench(
      routes(
        replies: [for (var i = 0; i < 9; i++) commentJson('c$i', authorId: 'u-$i', body: 'Comment $i')],
      ),
    );
    await bench.open(tester);
    await openPage(tester, bench, replyId: 'c8');
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('comment:c8'));
    final tint = find.descendant(
      of: row,
      matching: find.byWidgetPredicate((w) => w is ColoredBox && w.color == SheetLook.focusFill),
    );
    expect(tint, findsOneWidget);
    final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(tester.getRect(row).top, lessThan(screen));
    expect(tester.getRect(row).bottom, greaterThan(0));
  });

  testWidgets("the card's Comment on the page puts the page's box in focus instead of a sheet", (tester) async {
    final bench = SheetBench(routes());
    await bench.open(tester);
    await openPage(tester, bench);
    final inside = tester.element(find.byKey(const ValueKey('comment:c1')));
    unawaited(showTimelineComments(inside, bench.post('p1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('li-sheet:list')), findsNothing);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('comment-box'))).focusNode!.hasFocus, isTrue);
  });

  testWidgets("deleting the page's post from its menu closes the page", (tester) async {
    final bench = SheetBench({
      ...routes(author: timelineViewerId),
      'DELETE /forum/threads/p1': (_) => {'success': true},
    });
    await bench.open(tester);
    await openPage(tester, bench);
    final inside = tester.element(find.byKey(const ValueKey('comment:c1')));
    unawaited(showTimelinePostMenu(inside, bench.post('p1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('menu:not-interested')), findsNothing, reason: 'not on the post page');
    await tester.tap(find.byKey(const ValueKey('menu:delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-yes')));
    await bench.settle(tester);
    expect(bench.calls('DELETE', '/forum/threads/p1'), hasLength(1));
    expect(find.byKey(const ValueKey('timeline-post-page')), findsNothing);
  });

  testWidgets('a comment written on the page goes to the post', (tester) async {
    final bench = SheetBench({
      ...routes(),
      'POST /forum/threads/p1/replies': (_) =>
          commentJson('new', by: 'Vendor Admin', authorId: timelineViewerId, body: 'From the page', age: Duration.zero),
    });
    await bench.open(tester);
    await openPage(tester, bench);
    await tester.enterText(find.byKey(const ValueKey('comment-box')), 'From the page');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('comment-send')));
    await bench.settle(tester);
    expect((bench.calls('POST', '/forum/threads/p1/replies').single.data as Map)['bodyHtml'], '<p>From the page</p>');
    expect(find.byKey(const ValueKey('comment:new')), findsOneWidget);
  });

  testWidgets('typing on the page rebuilds no comment row; the rows are built as the page reaches them', (
    tester,
  ) async {
    final bench = SheetBench(
      routes(
        replies: [for (var i = 0; i < 30; i++) commentJson('c$i', authorId: 'u-$i', body: 'Comment $i')],
      ),
    );
    final built = <String>{};
    var rowBuilds = 0;
    var wordBuilds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      final widget = element.widget;
      if (widget is LiCommentRow) {
        built.add(widget.reply.id);
        rowBuilds++;
      }
      if (widget is CommentWords) wordBuilds++;
    };
    try {
      await bench.open(tester);
      await openPage(tester, bench);
      expect(built.length, lessThan(30), reason: '${built.length} of the 30 rows were built at once');
      rowBuilds = 0;
      wordBuilds = 0;
      final box = find.byKey(const ValueKey('comment-box'));
      await tester.tap(box);
      await tester.pump();
      for (final words in ['A', 'As', 'As we', 'As we said']) {
        await tester.enterText(box, words);
        await tester.pump();
      }
      expect(rowBuilds, 0, reason: 'the focus and four keystrokes rebuilt $rowBuilds comment rows');
      expect(wordBuilds, 0);
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
    await tester.drag(find.byKey(const ValueKey('post-page-scroll')), const Offset(0, -6000));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('comment:c29')), findsOneWidget);
  });

  testWidgets('/community/<slug> of a timeline post opens this page', (tester) async {
    final bench = SheetBench({
      ...routes(),
      'GET /forum/threads/slug-p9': (_) => {
        ...timelineCard('p9', words: 'Read by its slug.'),
        'bodyHtml': '<p>Read by its slug.</p>',
      },
      'GET /forum/threads/slug-p9/replies': (_) => page(const []),
      'POST /forum/threads/p9/view': (_) => {'success': true},
    });
    await bench.open(tester);
    unawaited(openTimelinePostBySlug(bench.page, 'slug-p9'));
    await bench.settle(tester);
    expect(find.byKey(const ValueKey('timeline-post-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('li-card:p9')), findsOneWidget);
    expect(find.text('No comments yet'), findsOneWidget);
  });

  testWidgets('/community/<slug> of a discussion keeps the discussion page', (tester) async {
    final bench = SheetBench({
      ...routes(),
      'GET /forum/threads/slug-d1': (_) => {...threadCard('d1', title: 'A discussion'), 'bodyHtml': '<p>Body</p>'},
      'GET /forum/threads/slug-d1/replies': (_) => page(const []),
      'POST /forum/threads/d1/view': (_) => {'success': true},
    });
    await bench.open(tester);
    unawaited(openTimelinePostBySlug(bench.page, 'slug-d1'));
    await bench.settle(tester);
    expect(find.byType(ThreadScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('timeline-post-page')), findsNothing);
  });
}
