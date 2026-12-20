// The comments sheet (HOME_TIMELINE.md §1.10, linkedin_android_spec.md §5.4): which comments and answers it draws
// (commentLines), the words (commentRuns, "… more"), the thread line's geometry, LinkedIn's row measures, and every
// control: the order, like and the reactions picker, Reply, the box (mentions, a photo, Send, edit), Follow, the
// faces, the ⋮ menu's rows and what each does, the comment control and the API's refusals.
import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/forum/forum_models.dart' show ForumFile;
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/sheets/comments/comment_bar.dart';
import 'package:icr_mobile/features/timeline/sheets/comments/comment_lines.dart';
import 'package:icr_mobile/features/timeline/sheets/comments/comment_row.dart';
import 'package:icr_mobile/features/timeline/sheets/comments/comment_words.dart';
import 'package:icr_mobile/features/timeline/sheets/comments/comments_session.dart';
import 'package:icr_mobile/features/timeline/sheets/comments/thread_line.dart';
import 'package:icr_mobile/features/timeline/sheets/comments_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/sheet_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart' show TimelineController;

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'timeline_sheets_test.dart' show SheetBench, commentJson, feedOf, following, refusal;

FeedReply _reply(
  String id, {
  String author = 'u-x',
  String name = 'Asha Menon',
  String body = 'Words.',
  int likes = 0,
  bool hidden = false,
  List<FeedReply> children = const [],
}) => FeedReply(
  id: id,
  author: FeedAuthor(id: author, name: name),
  body: body,
  createdAt: DateTime(2026, 12, 1),
  likes: likes,
  hiddenByMe: hidden,
  children: children,
);

/// What `GET /network/relations` answers for [ids]: the reader SELF, each id in [states] as given (null: no answer, as
/// for a profile that is not public), everyone else NONE.
Map<String, Object?> _relations(Iterable<String> ids, {Map<String, String?> states = const {}}) => {
  'relations': {
    for (final id in ids)
      id: states.containsKey(id) && states[id] == null
          ? null
          : {
              'state': id == timelineViewerId ? 'SELF' : states[id] ?? 'NONE',
              'degree': states[id] == 'CONNECTED' ? 1 : null,
              'mutualCount': 0,
              'mutuals': const <Object>[],
              'invitationId': null,
              'connections': 0,
            },
  },
};

/// The ids of each `GET /network/relations` sent so far, in order (the server probe first).
List<List<String>> relationReads(SheetBench bench) => [
  for (final o in bench.calls('GET', '/network/relations')) (o.queryParameters['ids'] as String).split(','),
];

void main() {
  setUpAll(loadAppFonts);
  tearDown(() => pickCommentPhoto = () async => null);

  group('commentLines: what the sheet draws', () {
    test('Most relevant: answers from the post author, the reader or with reactions show; the rest wait', () {
      final comments = [
        _reply(
          'c1',
          children: [
            _reply('a1', author: 'u-other', name: 'Kiran Rao'),
            _reply('a2', author: 'u-author', name: 'Post Author'),
            _reply('a3', author: 'u-me', name: 'Me'),
            _reply('a4', author: 'u-other', name: 'Kiran Rao', likes: 2),
          ],
        ),
      ];
      final lines = commentLines(comments, sort: ReplySort.relevant, postAuthorId: 'u-author', viewerId: 'u-me');
      expect(
        [for (final l in lines) l.runtimeType],
        [CommentRowLine, CommentRowLine, CommentRowLine, CommentRowLine, CommentNoticeLine],
      );
      expect([for (final l in lines) l.reply.id], ['c1', 'a2', 'a3', 'a4', 'c1']);
      expect(
        [for (final l in lines) l.role],
        [ThreadRole.parent, ThreadRole.middle, ThreadRole.middle, ThreadRole.middle, ThreadRole.last],
      );
      expect((lines.first as CommentRowLine).replies, 4);
    });

    test('Most recent: every answer, no notice; a comment with none has no line', () {
      final comments = [
        _reply('c1', children: [_reply('a1', author: 'u-other')]),
        _reply('c2'),
      ];
      final lines = commentLines(comments, sort: ReplySort.recent);
      expect([for (final l in lines) l.reply.id], ['c1', 'a1', 'c2']);
      expect([for (final l in lines) l.role], [ThreadRole.parent, ThreadRole.last, ThreadRole.none]);
      expect((lines[1] as CommentRowLine).indent, isTrue);
    });

    test('an answer is named after the person it answers, unless its words already open on them', () {
      final comments = [
        _reply(
          'c1',
          name: 'Asha Menon',
          children: [
            _reply('a1', body: 'Agreed.'),
            _reply('a2', body: '@Asha Menon agreed.'),
            _reply('a3', body: 'asha menon, agreed'),
          ],
        ),
      ];
      final lines = commentLines(comments, sort: ReplySort.recent).whereType<CommentRowLine>().toList();
      expect(lines[1].lead?.name, 'Asha Menon');
      expect(lines[2].lead, isNull);
      expect(lines[3].lead, isNull);
    });

    test('a comment the reader hid folds whole, its answers with it; a hidden answer folds alone', () {
      final comments = [
        _reply('c1', hidden: true, children: [_reply('a1', likes: 3)]),
        _reply(
          'c2',
          children: [
            _reply('a2', hidden: true, children: [_reply('a3', likes: 1)]),
            _reply('a4', likes: 1),
          ],
        ),
      ];
      final lines = commentLines(comments, sort: ReplySort.relevant);
      expect(
        [for (final l in lines) (l.runtimeType, l.reply.id)],
        [(CommentHiddenLine, 'c1'), (CommentRowLine, 'c2'), (CommentHiddenLine, 'a2'), (CommentRowLine, 'a4')],
      );
      expect((lines[2] as CommentHiddenLine).indent, isTrue);
    });
  });

  group('the words', () {
    test('commentRuns: tagged members and web addresses, in order', () {
      final runs = commentRuns('Ask @Priya Nambiar, see https://icr.org.in/x.', const [
        Mention(id: 'm1', name: 'Priya Nambiar'),
      ]);
      expect(runs, [
        const CommentRun('Ask '),
        const CommentRun('@Priya Nambiar', memberId: 'm1'),
        const CommentRun(', see '),
        CommentRun('https://icr.org.in/x', link: Uri.parse('https://icr.org.in/x')),
        const CommentRun('.'),
      ]);
    });
  });

  group('the thread line (comments-open.png)', () {
    test('a comment with answers: from 48 dp below its top straight down', () {
      final path = const ThreadLinePainter(role: ThreadRole.parent).pathFor(200);
      final bounds = path.getBounds();
      expect(bounds.top, closeTo(SheetLook.threadStart, 0.01));
      expect(bounds.bottom, closeTo(200, 0.01));
      expect(bounds.left, closeTo(SheetLook.threadX, 0.01));
    });

    test('the last answer: down, a 12.1 dp quarter circle, the stub to x 44 dp at its photo\'s centre', () {
      final path = const ThreadLinePainter(role: ThreadRole.last).pathFor(150);
      final bounds = path.getBounds();
      expect(bounds.top, closeTo(0, 0.01));
      expect(bounds.bottom, closeTo(SheetLook.threadAnchor, 0.01), reason: 'it ends at the anchor');
      expect(bounds.right, closeTo(SheetLook.threadEnd, 0.01));
      final metric = path.computeMetrics().single;
      final end = metric.getTangentForOffset(metric.length)!.position;
      expect(end.dx, closeTo(SheetLook.threadEnd, 0.01));
      expect(end.dy, closeTo(SheetLook.threadAnchor, 0.01));
      // Halfway round the turn the line is the radius from the arc's centre.
      final centre = Offset(
        SheetLook.threadX + SheetLook.threadRadius,
        SheetLook.threadAnchor - SheetLook.threadRadius,
      );
      final straight = SheetLook.threadAnchor - SheetLook.threadRadius;
      final arcLength = SheetLook.threadRadius * 3.14159265 / 2;
      final mid = metric.getTangentForOffset(straight + arcLength / 2)!.position;
      expect((mid - centre).distance, closeTo(SheetLook.threadRadius, 0.05));
    });

    test('an answer the line passes: the branch and the line running on down the row', () {
      final path = const ThreadLinePainter(role: ThreadRole.middle).pathFor(180);
      final bounds = path.getBounds();
      expect(bounds.top, closeTo(0, 0.01));
      expect(bounds.bottom, closeTo(180, 0.01));
      expect(bounds.right, closeTo(SheetLook.threadEnd, 0.01));
    });
  });

  group('the sheet', () {
    const author = 'u-author';

    Map<String, Handler> post({String scope = 'ANYONE', String authorId = author}) => feedOf([
      timelineCard(
        'p1',
        author: member(authorId, 'Post Author'),
        replyCount: 3,
        extra: {'commentScope': scope, 'commentsOff': scope == 'NOBODY'},
      ),
    ]);

    Map<String, Handler> comments(List<Map<String, Object?>> rows, {bool hasNext = false}) => {
      'GET /forum/threads/slug-p1/replies': (o) => {
        'data': o.queryParameters['page'] == 1 ? rows : <Object>[],
        'meta': {
          'page': o.queryParameters['page'],
          'limit': 10,
          'total': rows.length,
          'totalPages': 1,
          'hasNext': hasNext && o.queryParameters['page'] == 1,
          'hasPrev': false,
        },
      },
    };

    Future<void> openSheet(WidgetTester tester, SheetBench bench, {String? replyId}) async {
      unawaited(showTimelineComments(bench.page, bench.post('p1'), replyId: replyId));
      await tester.pumpAndSettle();
      await bench.settle(tester);
      // The degrees' 10 ms window, then their answer.
      await tester.pump(const Duration(milliseconds: 20));
      await bench.settle(tester);
    }

    testWidgets('it reads the first page, Most relevant, and draws each comment as LinkedIn does', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...following(['u-b']),
        ...comments([
          commentJson('c1', by: 'Asha Menon', authorId: 'u-a', likes: 2, age: const Duration(hours: 21)),
          commentJson('c2', by: 'Kiran Rao', authorId: 'u-b', editedAt: fixtureNow),
          commentJson('c3', by: 'Post Author', authorId: author),
        ]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      final asked = bench.calls('GET', '/forum/threads/slug-p1/replies').single.queryParameters;
      expect(asked['sort'], 'relevant');
      expect(asked['limit'], 10);
      expect(find.text('Most relevant'), findsOneWidget);
      expect(find.text('Asha Menon'), findsOneWidget);
      expect(find.text(' • 3rd+'), findsNWidgets(2), reason: 'the post author wears the Author chip instead');
      expect(find.text('21h'), findsOneWidget);
      expect(find.byKey(const ValueKey('comment-follow:c1')), findsOneWidget, reason: 'not followed');
      expect(find.byKey(const ValueKey('comment-follow:c2')), findsNothing, reason: 'followed');
      expect(find.text('Author'), findsOneWidget);
      expect(find.textContaining('(edited)'), findsOneWidget);
      expect(find.text('2'), findsOneWidget, reason: 'the like count');
    });

    testWidgets("LinkedIn's measures: the photo, the words' column, an answer 40 dp in, the box", (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([
          commentJson(
            'c1',
            authorId: 'u-a',
            children: [commentJson('a1', by: 'Post Author', authorId: author, parentId: 'c1')],
          ),
        ]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      final row = tester.getRect(find.byKey(const ValueKey('comment:c1')));
      final photo = tester.getRect(
        find.descendant(of: find.byKey(const ValueKey('comment-author:c1')), matching: find.byType(ClipOval)),
      );
      expect(photo.left, closeTo(LiLook.commentPhotoLeft, 0.01));
      expect(photo.top - row.top, closeTo(SheetLook.commentTop, 0.01));
      expect(photo.width, closeTo(LiLook.commentPhoto, 0.01));
      expect(tester.getTopLeft(find.text('Asha Menon')).dx, closeTo(LiLook.commentText, 0.01));
      expect(tester.getTopLeft(find.text('Asha Menon')).dy - row.top, closeTo(SheetLook.commentTop, 0.01));
      final more = tester.getRect(find.byKey(const ValueKey('comment-more:c1')));
      expect(more.left, closeTo(985 * LiLook.refPx, 0.01));
      expect(more.top, closeTo(row.top, 0.01));
      final answer = tester.getRect(
        find.descendant(of: find.byKey(const ValueKey('comment-author:a1')), matching: find.byType(ClipOval)),
      );
      expect(answer.left, closeTo(LiLook.commentPhotoLeft + LiLook.replyIndent, 0.01));
      final box = tester.getRect(
        find.ancestor(of: find.byKey(const ValueKey('comment-box')), matching: find.byType(DecoratedBox)).first,
      );
      expect(box.left, closeTo(SheetLook.boxLeft, 0.01));
      expect(box.height, closeTo(LiLook.commentBox, 0.01));
      expect(find.text('Add a comment...'), findsOneWidget);
    });

    testWidgets('Most recent from the order\'s sheet reads the comments again in that order', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1'), commentJson('c2')]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comments-sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('comments-sort:recent')));
      await bench.settle(tester);
      expect(bench.calls('GET', '/forum/threads/slug-p1/replies').last.queryParameters['sort'], 'recent');
      expect(find.text('Most recent'), findsOneWidget);
    });

    testWidgets('portal main: no sort sent, one page of 100, sorted on the phone (most liked first)', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([
          commentJson('c1', by: 'Asha Menon', authorId: 'u-a'),
          commentJson('c2', by: 'Kiran Rao', authorId: 'u-b', likes: 5),
        ]),
      }, linkedinPass: false);
      await bench.open(tester);
      await openSheet(tester, bench);
      final asked = bench.calls('GET', '/forum/threads/slug-p1/replies').single.queryParameters;
      expect(asked.containsKey('sort'), isFalse);
      expect(asked['limit'], 100);
      expect(tester.getTopLeft(find.text('Kiran Rao')).dy, lessThan(tester.getTopLeft(find.text('Asha Menon')).dy));
      expect(find.text(' • 3rd+'), findsNothing, reason: 'no degrees on portal main');
    });

    testWidgets('Like and taking it back', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1')]),
        'POST /forum/replies/c1/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
        'DELETE /forum/replies/c1/vote': (_) => {'value': 0, 'reaction': null, 'changed': -1},
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-like:c1')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/forum/replies/c1/vote').single.data, {'value': 1, 'reaction': 'LIKE'});
      expect(find.text('1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('comment-like:c1')));
      await bench.settle(tester);
      expect(bench.calls('DELETE', '/forum/replies/c1/vote'), hasLength(1));
      expect(find.text('1'), findsNothing);
    });

    testWidgets('a long press offers the six reactions; Celebrate is sent as such', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1')]),
        'POST /forum/replies/c1/vote': (_) => {'value': 1, 'reaction': 'CELEBRATE', 'changed': 1},
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.longPress(find.byKey(const ValueKey('comment-like:c1')));
      await tester.pumpAndSettle();
      for (final api in ['LIKE', 'CELEBRATE', 'SUPPORT', 'LOVE', 'INSIGHTFUL', 'FUNNY']) {
        expect(find.byKey(ValueKey('li-reaction:$api')), findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('li-reaction:CELEBRATE')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/forum/replies/c1/vote').single.data, {'value': 1, 'reaction': 'CELEBRATE'});
    });

    testWidgets('portal main offers no Love and no Funny', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1')]),
      }, linkedinPass: false);
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.longPress(find.byKey(const ValueKey('comment-like:c1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('li-reaction:LIKE')), findsOneWidget);
      expect(find.byKey(const ValueKey('li-reaction:LOVE')), findsNothing);
      expect(find.byKey(const ValueKey('li-reaction:FUNNY')), findsNothing);
    });

    testWidgets('a new comment is sent from the box and drawn first; the post counts it', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1')]),
        'POST /forum/threads/p1/replies': (o) => commentJson(
          'new',
          by: 'Vendor Admin',
          authorId: timelineViewerId,
          body: 'Thanks for this',
          age: Duration.zero,
        ),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      expect(find.byKey(const ValueKey('comment-send')), findsNothing, reason: 'the tools show once the box is used');
      await tester.enterText(find.byKey(const ValueKey('comment-box')), 'Thanks for this');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('comment-send')));
      await bench.settle(tester);
      final sent = bench.calls('POST', '/forum/threads/p1/replies').single.data as Map;
      expect(sent['bodyHtml'], '<p>Thanks for this</p>');
      expect(sent.containsKey('parentId'), isFalse);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('comment:new'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('comment:c1'))).dy),
      );
      expect(bench.post('p1').comments, 4);
      expect(tester.widget<TextField>(find.byKey(const ValueKey('comment-box'))).controller!.text, isEmpty);
    });

    testWidgets('Reply: "Replying to <name>", the answer goes under that comment', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
        'POST /forum/threads/p1/replies': (o) => commentJson(
          'r1',
          by: 'Vendor Admin',
          authorId: timelineViewerId,
          body: 'Agreed',
          parentId: 'c1',
          age: Duration.zero,
        ),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-reply:c1')));
      await tester.pump();
      expect(find.text('Replying to Asha Menon'), findsOneWidget);
      expect(find.text('Add a reply...'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('comment-box')), 'Agreed');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('comment-send')));
      await bench.settle(tester);
      expect((bench.calls('POST', '/forum/threads/p1/replies').single.data as Map)['parentId'], 'c1');
      expect(find.byKey(const ValueKey('comment:r1')), findsOneWidget);
      expect(find.text('Replying to Asha Menon'), findsNothing);
      // The answer is drawn 40 dp in, named after the person it answers.
      expect(tester.getTopLeft(find.text('Vendor Admin')).dx, closeTo(LiLook.commentText + LiLook.replyIndent, 0.01));
    });

    testWidgets('the X beside "Replying to" goes back to a new comment', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-reply:c1')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('comment-context-close')));
      await tester.pump();
      expect(find.text('Replying to Asha Menon'), findsNothing);
      expect(find.text('Add a comment...'), findsOneWidget);
    });

    testWidgets('"@" offers people; a pick goes out as a link to their profile', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1')]),
        'GET /members/mentionable': (_) => [
          {'id': 'm1', 'firstName': 'Priya', 'lastName': 'Nambiar', 'avatarUrl': null, 'headline': 'Planner'},
        ],
        'POST /forum/threads/p1/replies': (o) => commentJson('new', authorId: timelineViewerId, age: Duration.zero),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.enterText(find.byKey(const ValueKey('comment-box')), 'Ask @Pri');
      await tester.pump(const Duration(milliseconds: 300));
      await bench.settle(tester);
      expect(bench.calls('GET', '/members/mentionable').last.queryParameters['search'], 'Pri');
      await tester.tap(find.byKey(const ValueKey('mention-option:m1')));
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byKey(const ValueKey('comment-box'))).controller!.text,
        'Ask @Priya Nambiar ',
      );
      await tester.tap(find.byKey(const ValueKey('comment-send')));
      await bench.settle(tester);
      expect(
        (bench.calls('POST', '/forum/threads/p1/replies').single.data as Map)['bodyHtml'],
        '<p>Ask <a href="/members/m1">@Priya Nambiar</a></p>',
      );
    });

    testWidgets('the photo button uploads a picture and the comment carries it', (tester) async {
      pickCommentPhoto = () async => const ForumFile(bytes: [1, 2, 3], name: 'plant-room.jpg');
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1')]),
        'POST /uploads': (_) => {'url': '/uploads/abc.jpg', 'name': 'plant-room.jpg', 'size': 3},
        'POST /forum/threads/p1/replies': (o) =>
            commentJson('new', authorId: timelineViewerId, body: '', age: Duration.zero),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-box')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('comment-photo')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/uploads'), hasLength(1));
      expect(find.text('plant-room.jpg'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('comment-send')));
      await bench.settle(tester);
      final sent = bench.calls('POST', '/forum/threads/p1/replies').single.data as Map;
      expect(sent['uploadId'], 'abc.jpg');
      expect(sent['bodyHtml'], '');
    });

    testWidgets('a file that is not a picture is refused before it is sent', (tester) async {
      pickCommentPhoto = () async => const ForumFile(bytes: [1], name: 'notes.pdf');
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1')]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-box')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('comment-photo')));
      await bench.settle(tester);
      expect(find.text('Choose a picture: PNG, JPG or WebP.'), findsOneWidget);
      expect(bench.calls('POST', '/uploads'), isEmpty);
    });

    testWidgets('a GIF is refused before it is sent: the forum upload takes none (api_contract §1.3)', (tester) async {
      expect(commentPhotoExtensions, isNot(contains('gif')), reason: 'the chooser does not offer one');
      pickCommentPhoto = () async => const ForumFile(bytes: [1], name: 'party.gif');
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1')]),
        'POST /uploads': (_) => refusal(400, 'application/octet-stream is not an accepted file type for this upload.'),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-box')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('comment-photo')));
      await bench.settle(tester);
      expect(find.text('Choose a picture: PNG, JPG or WebP.'), findsOneWidget);
      expect(bench.calls('POST', '/uploads'), isEmpty);
    });

    testWidgets("portal main: no photo button (the website's box has none there); a picture alone never sends", (
      tester,
    ) async {
      pickCommentPhoto = () async => const ForumFile(bytes: [1, 2, 3], name: 'plant-room.jpg');
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1')]),
        'POST /uploads': (_) => {'url': '/uploads/abc.jpg', 'name': 'plant-room.jpg', 'size': 3},
        'POST /forum/threads/p1/replies': (o) =>
            commentJson('new', authorId: timelineViewerId, body: 'Our plant room', age: Duration.zero),
      }, linkedinPass: false);
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-box')));
      await tester.pump();
      final send = find.byKey(const ValueKey('comment-send'));
      expect(send, findsOneWidget, reason: 'the box is in use');
      expect(find.byKey(const ValueKey('comment-photo')), findsNothing);
      expect(tester.getSemantics(send).flagsCollection.isEnabled, Tristate.isFalse);
      await tester.enterText(find.byKey(const ValueKey('comment-box')), 'Our plant room');
      await tester.pump();
      expect(tester.getSemantics(send).flagsCollection.isEnabled, Tristate.isTrue);
      await tester.tap(send);
      await bench.settle(tester);
      final sent = bench.calls('POST', '/forum/threads/p1/replies').single.data as Map;
      expect(sent['bodyHtml'], '<p>Our plant room</p>');
      // Underneath: main refuses a comment with no words ("Write something before posting."), so a picture alone
      // never makes Send live there.
      final session = CommentsSession(controller: bench.controller, item: bench.post('p1'));
      addTearDown(session.dispose);
      await tester.runAsync(session.attachPhoto);
      expect(session.photo, isNotNull);
      expect(session.canSend, isFalse);
      session.text.text = 'Our plant room';
      expect(session.canSend, isTrue);
    });

    testWidgets('answers Most relevant leaves out wait behind the notice, whose tap shows Most recent', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([
          commentJson(
            'c1',
            authorId: 'u-a',
            children: [commentJson('a1', by: 'Kiran Rao', authorId: 'u-k', parentId: 'c1')],
          ),
        ]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      expect(find.byKey(const ValueKey('comment:a1')), findsNothing);
      expect(find.byKey(const ValueKey('comments-notice')), findsOneWidget);
      expect(find.text(RepliesNotice.sentence), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('comments-notice')));
      await bench.settle(tester);
      expect(bench.calls('GET', '/forum/threads/slug-p1/replies').last.queryParameters['sort'], 'recent');
      expect(find.byKey(const ValueKey('comment:a1')), findsOneWidget);
      expect(find.byKey(const ValueKey('comments-notice')), findsNothing);
    });

    testWidgets("the ⋮ on someone else's comment: LinkedIn's rows; on the reader's own: Copy link, Edit, Delete", (
      tester,
    ) async {
      final bench = SheetBench({
        ...post(),
        ...comments([
          commentJson('c1', by: 'Asha Menon', authorId: 'u-a'),
          commentJson('c2', by: 'Vendor Admin', authorId: timelineViewerId, canEdit: true),
        ]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-more:c1')));
      await tester.pumpAndSettle();
      await bench.settle(tester);
      for (final text in [
        'Copy link to comment',
        'Message Asha Menon',
        'Connect',
        'Report comment',
        'I don’t want to see this',
        'Block Asha Menon',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Delete'), findsNothing);
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('comment-more:c2')));
      await tester.pumpAndSettle();
      for (final text in ['Copy link to comment', 'Edit', 'Delete']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Report comment'), findsNothing);
    });

    testWidgets("the post's author may delete anyone's comment", (tester) async {
      final bench = SheetBench({
        ...post(authorId: timelineViewerId),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
        'DELETE /forum/replies/c1': (_) => {'success': true},
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-more:c1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('comment-menu:delete')));
      await tester.pumpAndSettle();
      expect(find.text('Delete comment?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('confirm-yes')));
      await bench.settle(tester);
      expect(bench.calls('DELETE', '/forum/replies/c1'), hasLength(1));
      expect(find.byKey(const ValueKey('comment:c1')), findsNothing);
      expect(find.text('Comment deleted.'), findsOneWidget);
      expect(bench.post('p1').comments, 2);
    });

    testWidgets("portal main: no Delete for the post's author on another's comment, no \"I don't want to see this\"", (
      tester,
    ) async {
      final bench = SheetBench({
        ...post(authorId: timelineViewerId),
        ...comments([
          commentJson('c1', by: 'Asha Menon', authorId: 'u-a'),
          commentJson('c2', by: 'Vendor Admin', authorId: timelineViewerId, canEdit: true),
        ]),
      }, linkedinPass: false);
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-more:c1')));
      await tester.pumpAndSettle();
      await bench.settle(tester);
      // main lets only the writer or a moderator delete, and has no route to hide a comment: both would be refused.
      expect(find.byKey(const ValueKey('comment-menu:delete')), findsNothing);
      expect(find.byKey(const ValueKey('comment-menu:hide')), findsNothing);
      expect(find.byKey(const ValueKey('comment-menu:report')), findsOneWidget);
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('comment-more:c2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('comment-menu:delete')), findsOneWidget, reason: 'the writer may, on main too');
    });

    testWidgets('no Reply under the comments where the reader may not comment: off, Connections only, locked', (
      tester,
    ) async {
      for (final (scope, status) in [('NOBODY', 'OPEN'), ('CONNECTIONS', 'OPEN'), ('ANYONE', 'LOCKED')]) {
        final bench = SheetBench({
          ...feedOf([
            timelineCard(
              'p1',
              author: member(author, 'Post Author'),
              replyCount: 1,
              extra: {'commentScope': scope, 'commentsOff': scope == 'NOBODY', 'status': status},
            ),
          ]),
          ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
        });
        await bench.open(tester);
        await openSheet(tester, bench);
        expect(find.byKey(const ValueKey('comment:c1')), findsOneWidget, reason: '$scope $status: the comments stay');
        expect(find.byKey(const ValueKey('comment-like:c1')), findsOneWidget, reason: '$scope $status: reacting stays');
        expect(
          find.byKey(const ValueKey('comment-reply:c1')),
          findsNothing,
          reason: '$scope $status: no box to answer',
        );
        expect(find.byKey(const ValueKey('comment-box')), findsNothing, reason: '$scope $status');
        // The next bench's app would keep this one's sheet on its navigator.
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets("Connections only: the author's connection gets Reply with the box", (tester) async {
      final bench = SheetBench({
        ...post(scope: 'CONNECTIONS'),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
        'GET /network/relations': (o) => {
          'relations': {
            for (final id in (o.queryParameters['ids'] as String).split(','))
              id: {
                'state': id == timelineViewerId ? 'SELF' : (id == author ? 'CONNECTED' : 'NONE'),
                'degree': id == author ? 1 : null,
                'mutualCount': 0,
                'mutuals': const <Object>[],
                'invitationId': null,
                'connections': 0,
              },
          },
        },
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      expect(find.byKey(const ValueKey('comment-box')), findsOneWidget);
      expect(find.byKey(const ValueKey('comment-reply:c1')), findsOneWidget);
    });

    testWidgets('Copy link to comment copies its address and says so; Message, Report and Block go to the app', (
      tester,
    ) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      Future<void> pick(String key) async {
        await tester.tap(find.byKey(const ValueKey('comment-more:c1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await bench.settle(tester);
      }

      await pick('comment-menu:copy-link');
      expect(find.text('Link to this comment copied'), findsOneWidget);
      final link = Uri.parse(bench.log.calls.last.substring('copy:'.length));
      expect(link.fragment, 'reply-c1');
      expect(link.queryParameters['utm_medium'], 'copy_link');
      await pick('comment-menu:message');
      expect(bench.log.calls.last, 'messages:u-a');
      await pick('comment-menu:report');
      expect(bench.log.calls.last, 'report:p1:c1');
      expect(find.text('Thanks. A moderator will look at your report.'), findsOneWidget);
      await pick('comment-menu:block');
      expect(bench.log.calls.last, 'block:u-a');
    });

    testWidgets('Connect invites the writer', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
        'POST /network/invitations': (_) => {'outcome': 'SENT'},
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-more:c1')));
      await tester.pumpAndSettle();
      await bench.settle(tester);
      await tester.tap(find.byKey(const ValueKey('comment-menu:connect')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/network/invitations').single.data, {'userId': 'u-a'});
      expect(find.text('Invitation sent to Asha Menon.'), findsOneWidget);
    });

    testWidgets('"I don’t want to see this" folds the comment for the reader; Undo brings it back', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
        'POST /forum/replies/c1/hide': (_) => {'hidden': true},
        'DELETE /forum/replies/c1/hide': (_) => {'hidden': false},
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-more:c1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('comment-menu:hide')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/forum/replies/c1/hide'), hasLength(1));
      expect(find.text('You won’t see this comment again.'), findsOneWidget);
      expect(find.byKey(const ValueKey('comment:c1')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('comment-undo:c1')));
      await bench.settle(tester);
      expect(bench.calls('DELETE', '/forum/replies/c1/hide'), hasLength(1));
      expect(find.byKey(const ValueKey('comment:c1')), findsOneWidget);
    });

    testWidgets('Edit puts the words in the box; Send saves them and the comment says "(edited)"', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([
          commentJson('c1', by: 'Vendor Admin', authorId: timelineViewerId, canEdit: true, body: 'First words'),
        ]),
        'PATCH /forum/replies/c1': (_) => commentJson(
          'c1',
          by: 'Vendor Admin',
          authorId: timelineViewerId,
          canEdit: true,
          body: 'Better words',
          editedAt: fixtureNow,
        ),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-more:c1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('comment-menu:edit')));
      await tester.pumpAndSettle();
      expect(find.text('Editing your comment'), findsOneWidget);
      final box = find.byKey(const ValueKey('comment-box'));
      expect(tester.widget<TextField>(box).controller!.text, 'First words');
      await tester.enterText(box, 'Better words');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('comment-send')));
      await bench.settle(tester);
      expect(bench.calls('PATCH', '/forum/replies/c1').single.data, {'bodyHtml': '<p>Better words</p>'});
      expect(find.text('Better words'), findsOneWidget);
      expect(find.textContaining('(edited)'), findsOneWidget);
    });

    testWidgets('Follow on a comment follows its writer and leaves the row', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
        'POST /members/u-a/follow': (_) => {'followers': 1},
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-follow:c1')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/members/u-a/follow'), hasLength(1));
      expect(find.byKey(const ValueKey('comment-follow:c1')), findsNothing);
    });

    testWidgets('the faces open who reacted to the comment; a photo or name opens the profile', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a', likes: 2)]),
        'GET /forum/replies/c1/reactions': (_) => page(const []),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.tap(find.byKey(const ValueKey('comment-author:c1')));
      await tester.pump();
      expect(bench.log.calls.last, 'profile:u-a');
      await tester.tap(find.byKey(const ValueKey('comment-faces:c1')));
      await bench.settle(tester);
      expect(bench.calls('GET', '/forum/replies/c1/reactions'), hasLength(1));
      expect(find.text('Reactions'), findsOneWidget);
    });

    testWidgets('long words stop at five lines with "… more"; a tap opens them', (tester) async {
      final long = List.filled(60, 'handover checklist words').join(' ');
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1', body: long)]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      final more = find.byKey(const ValueKey('comment-words-more'));
      expect(more, findsOneWidget);
      final cut = tester.getSize(more).height;
      expect(cut, lessThanOrEqualTo(5 * 18 + 6));
      await tester.tap(more);
      await tester.pump();
      expect(more, findsNothing);
      expect(tester.getSize(find.byKey(const ValueKey('comment-words:c1'))).height, greaterThan(cut * 2));
    });

    testWidgets('comments off: no box; Connections only and not connected: LinkedIn\'s sentence', (tester) async {
      final bench = SheetBench({...post(scope: 'NOBODY'), ...comments(const [])});
      await bench.open(tester);
      await openSheet(tester, bench);
      expect(find.byKey(const ValueKey('comment-box')), findsNothing);
      expect(find.text('No comments yet'), findsOneWidget);
      final other = SheetBench({...post(scope: 'CONNECTIONS'), ...comments(const [])});
      await other.open(tester);
      await openSheet(tester, other);
      expect(find.byKey(const ValueKey('comment-box')), findsNothing);
      expect(find.text(CommentBar.connectionsOnly), findsOneWidget);
    });

    testWidgets("Connections only: the box stands while the author's relation is on its way; NONE then says no", (
      tester,
    ) async {
      final held = Completer<Object?>();
      final bench = SheetBench({
        ...post(scope: 'CONNECTIONS'),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
        'GET /network/relations': (o) {
          final ids = (o.queryParameters['ids'] as String).split(',');
          // The server probe answers at once; the sheet's read waits.
          return ids.contains(author) ? held.future : _relations(ids);
        },
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      expect(bench.controller.relationPending(author), isTrue);
      expect(find.byKey(const ValueKey('comment-box')), findsOneWidget, reason: 'the API decides meanwhile');
      expect(find.text(CommentBar.connectionsOnly), findsNothing, reason: 'never said to a possible connection');
      held.complete(_relations([author, 'u-a']));
      await bench.settle(tester);
      expect(find.byKey(const ValueKey('comment-box')), findsNothing);
      expect(find.text(CommentBar.connectionsOnly), findsOneWidget);
      expect(find.byKey(const ValueKey('comment-reply:c1')), findsNothing);
    });

    testWidgets('Connections only: a failed relation read is not asked again as the sheet rebuilds; the box stands', (
      tester,
    ) async {
      final bench = SheetBench({
        ...post(scope: 'CONNECTIONS'),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
        'GET /network/relations': (o) {
          final ids = (o.queryParameters['ids'] as String).split(',');
          return ids.contains(author) ? refusal(503, 'Service unavailable') : _relations(ids);
        },
        'POST /forum/replies/c1/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
        'DELETE /forum/replies/c1/vote': (_) => {'value': 0, 'reaction': null, 'changed': -1},
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      final asked = relationReads(bench);
      expect(asked.where((ids) => ids.contains(author)), hasLength(1), reason: 'the author was asked about once');
      // Every like rebuilds the sheet and its bar through the controller.
      for (var i = 0; i < 10; i++) {
        await tester.tap(find.byKey(const ValueKey('comment-like:c1')));
        await bench.settle(tester);
      }
      expect(relationReads(bench), asked, reason: 'no read from build after a failure');
      expect(find.byKey(const ValueKey('comment-box')), findsOneWidget, reason: 'not answered: the API decides');
      expect(find.byKey(const ValueKey('comment-reply:c1')), findsOneWidget);
      expect(find.text(CommentBar.connectionsOnly), findsNothing);
    });

    testWidgets('Connections only: no answer for the author (a hidden profile) leaves the box to the API', (
      tester,
    ) async {
      final bench = SheetBench({
        ...post(scope: 'CONNECTIONS'),
        ...comments([commentJson('c1', by: 'Asha Menon', authorId: 'u-a')]),
        'GET /network/relations': (o) =>
            _relations((o.queryParameters['ids'] as String).split(','), states: {author: null}),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      final asked = relationReads(bench);
      for (var i = 0; i < 5; i++) {
        await bench.settle(tester);
      }
      expect(asked.where((ids) => ids.contains(author)), hasLength(1));
      expect(relationReads(bench), asked, reason: 'an answer is kept, even an empty one');
      expect(find.byKey(const ValueKey('comment-box')), findsOneWidget);
      expect(find.byKey(const ValueKey('comment-reply:c1')), findsOneWidget);
      expect(find.text(CommentBar.connectionsOnly), findsNothing);
    });

    testWidgets('a failed read is asked once more when the sheet opens after its wait, not before', (tester) async {
      var now = DateTime(2026, 12, 2, 9);
      var failing = true;
      final bench = SheetBench({
        ...post(scope: 'CONNECTIONS'),
        ...comments(const []),
        'GET /network/relations': (o) {
          final ids = (o.queryParameters['ids'] as String).split(',');
          return failing && ids.contains(author) ? refusal(503, 'Service unavailable') : _relations(ids);
        },
      }, clock: () => now);
      await bench.open(tester);
      await openSheet(tester, bench);
      expect(find.byKey(const ValueKey('comment-box')), findsOneWidget);
      final first = relationReads(bench);
      Future<void> close() async {
        await tester.tapAt(const Offset(200, 20));
        await tester.pumpAndSettle();
      }

      // Opened again within the wait: nothing is asked.
      await close();
      await openSheet(tester, bench);
      expect(relationReads(bench), first);
      // After the wait, the phone back online: one ask as the sheet opens, and the answer says no.
      await close();
      now = now.add(TimelineController.relationRetryAfter * 2);
      failing = false;
      await openSheet(tester, bench);
      expect(relationReads(bench), [
        ...first,
        [author],
      ]);
      expect(find.text(CommentBar.connectionsOnly), findsOneWidget);
      expect(find.byKey(const ValueKey('comment-box')), findsNothing);
    });

    testWidgets("a refusal about who may comment says the API's sentence", (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments(const []),
        'POST /forum/threads/p1/replies': (_) =>
            refusal(403, 'Only connections can comment on this post.', code: 'FORUM.COMMENTS_CONNECTIONS'),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.enterText(find.byKey(const ValueKey('comment-box')), 'Hello');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('comment-send')));
      await bench.settle(tester);
      expect(find.text('Only connections can comment on this post.'), findsOneWidget);
      expect(bench.post('p1').commentScope, CommentScope.connections);
    });

    testWidgets('the next page is read as the list nears its end', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([for (var i = 0; i < 10; i++) commentJson('c$i', body: 'Comment $i')], hasNext: true),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      await tester.drag(find.byKey(const ValueKey('comments-list')), const Offset(0, -3000));
      await bench.settle(tester);
      expect(bench.calls('GET', '/forum/threads/slug-p1/replies').map((o) => o.queryParameters['page']), [1, 2]);
    });

    testWidgets('a comment named by a link is brought into view and tinted', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([for (var i = 0; i < 8; i++) commentJson('c$i', body: 'Comment number $i')]),
      });
      await bench.open(tester);
      await openSheet(tester, bench, replyId: 'c7');
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('comment:c7'));
      expect(row, findsOneWidget);
      final tint = find.descendant(
        of: row,
        matching: find.byWidgetPredicate((w) => w is ColoredBox && w.color == SheetLook.focusFill),
      );
      expect(tint, findsOneWidget);
      final rect = tester.getRect(row);
      expect(rect.top, lessThan(tester.view.physicalSize.height / tester.view.devicePixelRatio));
    });

    testWidgets('typing a comment rebuilds no comment row; only the rows near the screen are built', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([
          for (var i = 0; i < 40; i++)
            commentJson('c$i', by: 'Member $i', authorId: 'u-$i', body: 'Comment number $i on the handover.'),
        ]),
      });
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
        await openSheet(tester, bench);
        expect(find.byKey(const ValueKey('comment:c0')), findsOneWidget);
        expect(built.length, lessThan(20), reason: '${built.length} of the 40 rows were built at once');
        rowBuilds = 0;
        wordBuilds = 0;
        final box = find.byKey(const ValueKey('comment-box'));
        await tester.tap(box);
        await tester.pump();
        for (final words in ['G', 'Go', 'Goo', 'Good', 'Good point', 'Good point.']) {
          await tester.enterText(box, words);
          await tester.pump();
        }
        expect(find.byKey(const ValueKey('comment-send')), findsOneWidget, reason: 'the box itself redrew');
        expect(rowBuilds, 0, reason: 'the focus and six keystrokes rebuilt $rowBuilds comment rows');
        expect(wordBuilds, 0, reason: 'and re-measured the words of $wordBuilds comments');
      } finally {
        debugOnRebuildDirtyWidget = null;
      }
      // Lazy, not cut short: the last comment is built once the list reaches it.
      await tester.drag(find.byKey(const ValueKey('comments-list')), const Offset(0, -6000));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('comment:c39')), findsOneWidget);
    });

    testWidgets('a comment far down a long list is brought into view, though rows are built only near the screen', (
      tester,
    ) async {
      final bench = SheetBench({
        ...post(),
        ...comments([for (var i = 0; i < 40; i++) commentJson('c$i', authorId: 'u-$i', body: 'Comment number $i')]),
      });
      await bench.open(tester);
      await openSheet(tester, bench, replyId: 'c34');
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('comment:c34'));
      expect(row, findsOneWidget);
      final list = tester.getRect(find.byKey(const ValueKey('comments-list')));
      final rect = tester.getRect(row);
      expect(rect.top, greaterThanOrEqualTo(list.top - 0.01));
      expect(rect.top, lessThan(list.bottom));
      final tint = find.descendant(
        of: row,
        matching: find.byWidgetPredicate((w) => w is ColoredBox && w.color == SheetLook.focusFill),
      );
      expect(tint, findsOneWidget);
    });

    testWidgets('a comment sent twice by the server is drawn twice without a clash', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1'), commentJson('c1')]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('comment:c1')), findsNWidgets(2));
    });

    testWidgets('the sheet is LinkedIn\'s list shell: 8 dp corners and the box above the gesture area', (tester) async {
      final bench = SheetBench({
        ...post(),
        ...comments([commentJson('c1')]),
      });
      await bench.open(tester);
      await openSheet(tester, bench);
      final sheet = find.byKey(const ValueKey('li-sheet:list'));
      final shape = tester.widget<Material>(sheet).shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, const BorderRadius.vertical(top: Radius.circular(LiLook.listSheetRadius)));
      final paint = tester.renderObject<RenderBox>(sheet);
      expect(paint.size.width, closeTo(tester.view.physicalSize.width / tester.view.devicePixelRatio, 0.01));
    });
  });
}
