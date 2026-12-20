// The Home timeline's sheets (HOME_TIMELINE.md §1.10, linkedin_android_spec.md §5): the post's ⋮ menu (LinkedIn's
// Compose sheet) and its "Who can comment" choice, the Repost sheet, the Send sheet and the Reactions sheet. Every
// row acts through the TimelineController (checked by the API calls it makes over FakeForum) or the TimelineNav
// (recorded); the shells are checked against the spec's measures.
//
// The harness at the top (SheetBench, NavLog, QuietTimers, commentJson) is shared with timeline_comments_test.dart
// and timeline_post_screen_test.dart, which import this file.
import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/post/post_page_scope.dart';
import 'package:icr_mobile/features/timeline/sheets/post_menu_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/reactions_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/repost_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/send_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/sheet_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'helpers/li_phone.dart';

// --- the harness (shared) ----------------------------------------------------------------------------------------

/// The new-posts check and the signals' flush never tick in a widget test; the relations' 10 ms window does.
class QuietTimers extends TimelineTimers {
  @override
  Timer periodic(Duration every, void Function() tick) => _IdleTimer();
}

class _IdleTimer implements Timer {
  @override
  void cancel() {}

  @override
  bool get isActive => false;

  @override
  int get tick => 0;
}

/// Every way out of the timeline to the rest of the app, recorded in order as `what:detail`.
class NavLog {
  final calls = <String>[];

  /// What the report form answers (sent or not).
  bool reportSent = true;

  late final TimelineNav nav = TimelineNav(
    openProfile: (_, id) async => calls.add('profile:$id'),
    openCompany: (_, id) async => calls.add('company:$id'),
    openPath: (_, path) async => calls.add('path:$path'),
    openLink: (_, href) async => calls.add('link:$href'),
    openMessages: (_, {userId}) async => calls.add('messages:$userId'),
    openVideo: (_, url) async => calls.add('video:$url'),
    openNotifications: (_) async => calls.add('notifications'),
    openSearch: (_) async => calls.add('search'),
    openAccount: (_) async => calls.add('account'),
    openRailTab: (_, kind) => calls.add('tab:${kind.name}'),
    report: (_, post, {reply}) async {
      calls.add('report:${post.id}${reply == null ? '' : ':${reply.id}'}');
      return reportSent;
    },
    confirmBlock: (_, member) async {
      calls.add('block:${member.id}');
      return true;
    },
    share: (_, text, link) async => calls.add('share:$link'),
    copyLink: (_, link) async => calls.add('copy:$link'),
  );
}

/// Records the routes pushed (a sheet, the post box, a page) so a test can say one opened.
class PushLog extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushed.add(route);
}

/// The timeline over [FakeForum], started (the server probe, page 1), with a white page inside its scope to open
/// sheets from ([page]). [routes] add to or replace [timelineQuietRoutes]; without [linkedinPass] the batch relations
/// route answers 404, which is how the controller tells portal `main`. [clock] stands in for the controller's (its
/// waits after a failed read).
class SheetBench {
  SheetBench(Map<String, Handler> routes, {this.viewerId = timelineViewerId, bool linkedinPass = true, this.clock})
    : api = FakeForum({...timelineQuietRoutes(), ...routes}) {
    if (!linkedinPass) api.routes.remove('GET /network/relations');
  }

  final FakeForum api;
  final String viewerId;
  final DateTime Function()? clock;
  final log = NavLog();
  final pushes = PushLog();
  late final TimelineController controller;
  late BuildContext page;

  /// Starts the controller and pumps the page on LinkedIn's reference phone. [wrap] puts something around the page
  /// (the post page's scope).
  Future<void> open(WidgetTester tester, {Widget Function(Widget page)? wrap}) async {
    useLinkedInPhone(tester);
    controller = TimelineController(
      timelineRepositoryOn(api, viewerId: viewerId),
      clock: clock,
      timers: QuietTimers(),
      seen: SeenPosts(),
    );
    addTearDown(controller.dispose);
    await tester.runAsync(controller.start);
    final body = Builder(
      builder: (context) {
        page = context;
        return const SizedBox.expand();
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        navigatorObservers: [pushes],
        home: TimelineScope(
          controller: controller,
          nav: log.nav,
          observeLifecycle: false,
          child: Scaffold(body: wrap == null ? body : wrap(body)),
        ),
      ),
    );
  }

  /// The post [id] as the feed holds it.
  FeedPost post(String id) => controller.postById(id)!;

  /// Lets the requests a tap made answer, then draws what they changed; the degrees asked for by what was drawn
  /// (the relations' 10 ms window) are read too, so no timer is left behind.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
    await tester.pump(TimelineController.relationWindow * 2);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pumpAndSettle();
  }

  /// The calls to one route.
  List<RequestOptions> calls(String method, String path) => api.to(method, path);
}

/// A comment as `GET /forum/threads/:slug/replies` sends it (`ForumReplyDto`).
Map<String, Object?> commentJson(
  String id, {
  String by = 'Asha Menon',
  String? authorId,
  String? headline = 'Facilities Director',
  String body = 'A comment.',
  Duration age = const Duration(hours: 2),
  int likes = 0,
  String? myReaction,
  Map<String, Object?>? reactions,
  bool canEdit = false,
  String? parentId,
  DateTime? editedAt,
  bool hiddenByMe = false,
  Map<String, Object?>? attachment,
  List<Map<String, Object?>> children = const [],
}) {
  final at = fixtureNow.subtract(age).toIso8601String();
  return {
    'id': id,
    'threadId': 'p1',
    'parentId': parentId,
    'bodyHtml': body.isEmpty ? '' : '<p>$body</p>',
    'moderation': 'APPROVED',
    'author': member(authorId ?? 'u-$id', by, headline: headline),
    'score': likes,
    'likes': likes,
    'accepted': false,
    'attachment': attachment,
    'myVote': myReaction == null ? null : 1,
    'myReaction': myReaction,
    'reactions': reactions ?? (likes > 0 ? {'LIKE': likes} : <String, Object?>{}),
    'canEdit': canEdit,
    'createdAt': at,
    'updatedAt': at,
    'editedAt': editedAt?.toUtc().toIso8601String(),
    if (hiddenByMe) 'hiddenByMe': true,
    'children': children,
  };
}

/// An API refusal in the shape the portal sends.
(int, String) refusal(int status, String message, {String? code}) =>
    (status, jsonEncode({'statusCode': status, 'message': message, 'code': ?code}));

/// The feed's page 1 holding [cards].
Map<String, Handler> feedOf(List<Map<String, Object?>> cards) => {'GET /timeline': (_) => timelinePage(cards)};

/// Whether the widget [finder] finds is marked selected for the screen reader.
bool selected(WidgetTester tester, Finder finder) =>
    tester.getSemantics(finder).flagsCollection.isSelected == Tristate.isTrue;

/// The members the reader follows.
Map<String, Handler> following(List<String> ids) => {
  'GET /members/me/following': (_) => page([for (final id in ids) member(id, 'Followed $id')]),
};

void main() {
  setUpAll(loadAppFonts);

  Future<void> openMenu(WidgetTester tester, SheetBench bench, String id) async {
    unawaited(showTimelinePostMenu(bench.page, bench.post(id)));
    await tester.pumpAndSettle();
  }

  List<String> rowsShown() => [
    for (final item in PostMenuItem.values)
      if (find.byKey(ValueKey(item.key)).evaluate().isNotEmpty) item.key,
  ];

  group("the post's ⋮ (LinkedIn's Compose sheet)", () {
    testWidgets("someone else's post: LinkedIn's rows in its order, with Follow and Block", (tester) async {
      final bench = SheetBench(feedOf([timelineCard('p1', author: member('u-asha', 'Asha Menon'))]));
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Share via'), findsOneWidget);
      expect(find.text('Follow Asha'), findsOneWidget);
      expect(find.text('Hide posts by Asha Menon'), findsOneWidget);
      expect(find.text('Not interested'), findsOneWidget);
      expect(find.text('Report post'), findsOneWidget);
      expect(find.text('Block Asha Menon'), findsOneWidget);
      const order = [
        'menu:save',
        'menu:share-via',
        'menu:follow',
        'menu:hide-posts-by',
        'menu:not-interested',
        'menu:report',
        'menu:block',
      ];
      expect(rowsShown().toSet(), order.toSet());
      final ys = [for (final key in order) tester.getTopLeft(find.byKey(ValueKey(key))).dy];
      expect(ys, [...ys]..sort(), reason: 'the rows run in that order');
    });

    testWidgets('a member the reader follows: Unfollow, and no "Hide posts by"', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1', author: member('u-asha', 'Asha Menon'))]),
        ...following(['u-asha']),
      });
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      expect(find.text('Unfollow Asha'), findsOneWidget);
      expect(find.byKey(const ValueKey('menu:hide-posts-by')), findsNothing);
    });

    testWidgets('portal main (no LinkedIn pass): no "Hide posts by"', (tester) async {
      final bench = SheetBench(feedOf([timelineCard('p1')]), linkedinPass: false);
      await bench.open(tester);
      expect(bench.controller.capabilities.linkedinPass, isFalse);
      await openMenu(tester, bench, 'p1');
      expect(find.byKey(const ValueKey('menu:hide-posts-by')), findsNothing);
      expect(find.byKey(const ValueKey('menu:not-interested')), findsOneWidget);
    });

    testWidgets("the reader's own post: Save, Share via, Edit post, Who can comment, Delete post", (tester) async {
      final bench = SheetBench(feedOf([timelineCard('p1', author: member(timelineViewerId, 'Vendor Admin'))]));
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      expect(rowsShown(), ['menu:save', 'menu:share-via', 'menu:edit', 'menu:who-can-comment', 'menu:delete']);
      expect(find.text('Edit post'), findsOneWidget);
      expect(find.text('Who can comment on this post?'), findsOneWidget);
      expect(find.text('Delete post'), findsOneWidget);
    });

    testWidgets('own discussion on portal main: no Edit post (a discussion), no Who can comment', (tester) async {
      final bench = SheetBench(
        feedOf([timelineCard('p1', kind: 'DISCUSSION', author: member(timelineViewerId, 'Vendor Admin'))]),
        linkedinPass: false,
      );
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      expect(rowsShown(), ['menu:save', 'menu:share-via', 'menu:delete']);
    });

    testWidgets('on the post page the rows that take a post off the timeline are left out', (tester) async {
      final bench = SheetBench(feedOf([timelineCard('p1')]));
      await bench.open(
        tester,
        wrap: (page) => TimelinePostPageScope(postId: 'p1', onDeleted: () {}, onComment: () {}, child: page),
      );
      await openMenu(tester, bench, 'p1');
      expect(find.byKey(const ValueKey('menu:not-interested')), findsNothing);
      expect(find.byKey(const ValueKey('menu:hide-posts-by')), findsNothing);
      expect(find.byKey(const ValueKey('menu:report')), findsOneWidget);
    });

    testWidgets('Save saves the post and says "Post saved"; on a saved post the row is Unsave', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        'POST /forum/threads/p1/save': (_) => {'saved': true},
        'DELETE /forum/threads/p1/save': (_) => {'saved': false},
      });
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:save')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/forum/threads/p1/save'), hasLength(1));
      expect(find.text('Post saved'), findsOneWidget);
      expect(bench.post('p1').saved, isTrue);
      await openMenu(tester, bench, 'p1');
      expect(find.text('Unsave'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('menu:unsave')));
      await bench.settle(tester);
      expect(bench.calls('DELETE', '/forum/threads/p1/save'), hasLength(1));
      expect(find.text('Removed from saved posts'), findsOneWidget);
    });

    testWidgets("a discussion saved says so; a refused save says the API's sentence and is put back", (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1', kind: 'DISCUSSION'), timelineCard('p2')]),
        'POST /forum/threads/p1/save': (_) => {'saved': true},
        'POST /forum/threads/p2/save': (_) => refusal(404, 'Discussion not found'),
      });
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:save')));
      await bench.settle(tester);
      expect(find.text('Discussion saved'), findsOneWidget);
      await openMenu(tester, bench, 'p2');
      await tester.tap(find.byKey(const ValueKey('menu:save')));
      await bench.settle(tester);
      expect(find.text('Discussion not found'), findsOneWidget);
      expect(bench.post('p2').saved, isFalse);
    });

    testWidgets("Share via hands the post's address, tagged as a native share, to the phone's sheet", (tester) async {
      final bench = SheetBench(feedOf([timelineCard('p1')]));
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:share-via')));
      await bench.settle(tester);
      expect(bench.log.calls.single, startsWith('share:'));
      final link = Uri.parse(bench.log.calls.single.substring('share:'.length));
      expect(link.path, '/community/slug-p1');
      expect(link.queryParameters, {'utm_source': 'share_via', 'utm_medium': 'native', 'utm_content': 'discussion'});
    });

    testWidgets('Follow and Unfollow the author', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1', author: member('u-asha', 'Asha Menon'))]),
        'POST /members/u-asha/follow': (_) => {'followers': 1},
        'DELETE /members/u-asha/follow': (_) => {'followers': 0},
      });
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:follow')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/members/u-asha/follow'), hasLength(1));
      await openMenu(tester, bench, 'p1');
      expect(find.text('Unfollow Asha'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('menu:unfollow')));
      await bench.settle(tester);
      expect(bench.calls('DELETE', '/members/u-asha/follow'), hasLength(1));
    });

    testWidgets('Hide posts by mutes the author; Not interested hides the post', (tester) async {
      final bench = SheetBench({
        ...feedOf([
          timelineCard('p1', author: member('u-asha', 'Asha Menon')),
          timelineCard('p2', author: member('u-kiran', 'Kiran Rao')),
        ]),
        'POST /timeline/mutes': (_) => {'muted': true},
        'POST /timeline/hides': (_) => {'hidden': true},
      });
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:hide-posts-by')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/timeline/mutes').single.data, {'authorId': 'u-asha'});
      expect(bench.controller.panelOf(bench.post('p1')), PostPanel.muted);
      await openMenu(tester, bench, 'p2');
      await tester.tap(find.byKey(const ValueKey('menu:not-interested')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/timeline/hides').single.data, {'threadId': 'p2'});
      expect(bench.controller.panelOf(bench.post('p2')), PostPanel.hidden);
    });

    testWidgets('a failed hide says the timeline\'s sentence', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        'POST /timeline/hides': (_) => refusal(500, 'Server error'),
      });
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:not-interested')));
      await bench.settle(tester);
      expect(find.text(TimelineController.hideFailed), findsOneWidget);
      expect(bench.controller.panelOf(bench.post('p1')), isNull);
    });

    testWidgets('Report post opens the report form; Block asks the app', (tester) async {
      final bench = SheetBench(feedOf([timelineCard('p1', author: member('u-asha', 'Asha Menon'))]));
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:report')));
      await bench.settle(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:block')));
      await bench.settle(tester);
      expect(bench.log.calls, ['report:p1', 'block:u-asha']);
    });

    testWidgets('Edit post opens the post box', (tester) async {
      final bench = SheetBench(feedOf([timelineCard('p1', author: member(timelineViewerId, 'Vendor Admin'))]));
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      final before = bench.pushes.pushed.length;
      await tester.tap(find.byKey(const ValueKey('menu:edit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(bench.pushes.pushed.length, before + 1);
      expect(bench.pushes.pushed.last, isA<PageRoute<FeedPost>>());
    });

    testWidgets('Who can comment: the three choices; Save sends the scope and says so', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1', author: member(timelineViewerId, 'Vendor Admin'))]),
        'PATCH /forum/threads/p1': (_) => {'id': 'p1'},
      });
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:who-can-comment')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('scope-title')), findsOneWidget);
      expect(find.text('Anyone'), findsOneWidget);
      expect(find.text('Connections only'), findsOneWidget);
      expect(find.text('No one'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scope:nobody')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('scope-save')));
      await bench.settle(tester);
      expect(bench.calls('PATCH', '/forum/threads/p1').single.data, {'commentScope': 'NOBODY', 'commentsOff': true});
      expect(find.text('Comments are now off for this post.'), findsOneWidget);
      expect(bench.post('p1').commentScope, CommentScope.nobody);
    });

    testWidgets('Who can comment with the choice unchanged sends nothing', (tester) async {
      final bench = SheetBench(feedOf([timelineCard('p1', author: member(timelineViewerId, 'Vendor Admin'))]));
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:who-can-comment')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('scope-save')));
      await bench.settle(tester);
      expect(bench.calls('PATCH', '/forum/threads/p1'), isEmpty);
    });

    testWidgets('Delete post asks first, then deletes it: "Post deleted."', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1', author: member(timelineViewerId, 'Vendor Admin')), timelineCard('p2')]),
        'DELETE /forum/threads/p1': (_) => {'success': true},
      });
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:delete')));
      await tester.pumpAndSettle();
      expect(find.text('Delete post?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('confirm-yes')));
      await bench.settle(tester);
      expect(bench.calls('DELETE', '/forum/threads/p1'), hasLength(1));
      expect(find.text('Post deleted.'), findsOneWidget);
      expect(bench.controller.postById('p1'), isNull);
    });

    testWidgets('deleting from the post page closes the page', (tester) async {
      var left = 0;
      final bench = SheetBench({
        ...feedOf([timelineCard('p1', author: member(timelineViewerId, 'Vendor Admin'))]),
        'DELETE /forum/threads/p1': (_) => {'success': true},
      });
      await bench.open(
        tester,
        wrap: (page) => TimelinePostPageScope(postId: 'p1', onDeleted: () => left++, onComment: () {}, child: page),
      );
      await openMenu(tester, bench, 'p1');
      await tester.tap(find.byKey(const ValueKey('menu:delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-yes')));
      await bench.settle(tester);
      expect(left, 1);
    });

    testWidgets('the shell: 28 dp corners, 48.4 dp rows under the 24 dp bar, the words at x 48', (tester) async {
      final bench = SheetBench(feedOf([timelineCard('p1')]));
      await bench.open(tester);
      await openMenu(tester, bench, 'p1');
      final sheet = find.byKey(const ValueKey('li-sheet:menu'));
      final shape = tester.widget<Material>(sheet).shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, const BorderRadius.vertical(top: Radius.circular(LiLook.menuSheetRadius)));
      final top = tester.getTopLeft(sheet).dy;
      final save = tester.getRect(find.byKey(const ValueKey('menu:save')));
      expect(save.top - top, closeTo(LiLook.sheetHandleBar, 0.01));
      expect(save.height, closeTo(LiLook.menuRow, 0.01));
      expect(save.width, closeTo(liPhoneSize.width, 0.01));
      final share = tester.getRect(find.byKey(const ValueKey('menu:share-via')));
      expect(share.top - save.top, closeTo(LiLook.menuRow, 0.01));
      expect(tester.getTopLeft(find.text('Save')).dx, closeTo(LiLook.menuText, 0.01));
      expect(tester.getBottomLeft(sheet).dy, closeTo(liPhoneSize.height, 0.01), reason: 'it runs to the foot');
    });
  });

  group('the Repost sheet', () {
    testWidgets('two pills: Repost with thoughts (outlined) over Repost instantly (filled), 8 dp apart', (
      tester,
    ) async {
      final bench = SheetBench(feedOf([timelineCard('p1')]));
      await bench.open(tester);
      unawaited(showRepostSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      final thoughts = tester.getRect(find.byKey(const ValueKey('repost-thoughts')));
      final instant = tester.getRect(find.byKey(const ValueKey('repost-instant')));
      expect(thoughts.left, closeTo(16, 0.01));
      expect(thoughts.right, closeTo(liPhoneSize.width - 16, 0.01));
      expect(thoughts.height, closeTo(LiLook.sheetButton, 0.01));
      expect(instant.top - thoughts.bottom, closeTo(LiLook.sheetButtonGap, 0.01));
      final sheet = tester.getRect(find.byKey(const ValueKey('li-sheet:action')));
      expect(thoughts.top - sheet.top, closeTo(LiLook.sheetHandleBar + LiLook.sheetPad, 0.01));
      expect(sheet.bottom - instant.bottom, closeTo(LiLook.sheetPad, 0.01));
      expect(find.text('Repost with thoughts'), findsOneWidget);
      expect(find.text('Repost instantly'), findsOneWidget);
      expect(find.byKey(const ValueKey('repost-undo')), findsNothing);
    });

    testWidgets('Repost instantly writes a wordless repost and says so', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        'POST /forum/threads': (_) => timelineCard('r1', author: member(timelineViewerId, 'Vendor Admin')),
      });
      await bench.open(tester);
      unawaited(showRepostSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('repost-instant')));
      await bench.settle(tester);
      final sent = bench.calls('POST', '/forum/threads').single.data as Map;
      expect(sent['kind'], 'POST');
      expect(sent['bodyHtml'], '');
      expect(sent['repostOfId'], 'p1');
      expect(find.text('Reposted. Your followers will see it on their timelines.'), findsOneWidget);
      expect(bench.post('p1').myRepostId, 'r1');
    });

    testWidgets('a post the reader reposted offers Undo repost, which deletes that repost', (tester) async {
      final bench = SheetBench({
        ...feedOf([
          timelineCard('p1', repostCount: 3, extra: const {'myRepostId': 'r9'}),
        ]),
        'DELETE /forum/threads/r9': (_) => {'success': true},
      });
      await bench.open(tester);
      unawaited(showRepostSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('repost-instant')), findsNothing);
      expect(find.text('Undo repost'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('repost-undo')));
      await bench.settle(tester);
      expect(bench.calls('DELETE', '/forum/threads/r9'), hasLength(1));
      expect(find.text('Your repost was removed.'), findsOneWidget);
      expect(bench.post('p1').myRepostId, isNull);
      expect(bench.post('p1').shares, 2);
    });

    testWidgets("a refused repost says the API's sentence", (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        'POST /forum/threads': (_) => refusal(400, 'Add something to the body before posting.'),
      });
      await bench.open(tester);
      unawaited(showRepostSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('repost-instant')));
      await bench.settle(tester);
      expect(find.text('Add something to the body before posting.'), findsOneWidget);
    });

    testWidgets('Repost with thoughts opens the post box and sends nothing itself', (tester) async {
      final bench = SheetBench(feedOf([timelineCard('p1')]));
      await bench.open(tester);
      unawaited(showRepostSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      final before = bench.pushes.pushed.length;
      await tester.tap(find.byKey(const ValueKey('repost-thoughts')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(bench.pushes.pushed.length, before + 1);
      expect(bench.pushes.pushed.last, isA<PageRoute<FeedPost>>());
      expect(bench.calls('POST', '/forum/threads'), isEmpty);
    });

    // A list the controller does not hold (the Forums screens, tester report B3, 11 Dec 2026) reads itself again only
    // when the sheet changed something, so the sheet says whether it did.
    testWidgets('it answers true once Repost instantly, then Undo repost, went through', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        'POST /forum/threads': (_) => timelineCard('r1', author: member(timelineViewerId, 'Vendor Admin')),
        'DELETE /forum/threads/r1': (_) => {'success': true},
      });
      await bench.open(tester);
      final reposted = showRepostSheet(bench.page, bench.post('p1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('repost-instant')));
      await bench.settle(tester);
      expect(await reposted, isTrue);
      expect(bench.post('p1').myRepostId, 'r1');

      final undone = showRepostSheet(bench.page, bench.post('p1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('repost-undo')));
      await bench.settle(tester);
      expect(await undone, isTrue);
      expect(bench.calls('DELETE', '/forum/threads/r1'), hasLength(1));
      expect(bench.post('p1').myRepostId, isNull);
    });

    testWidgets('it answers false when closed with no choice, and when the API refuses the repost', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        'POST /forum/threads': (_) => refusal(400, 'Add something to the body before posting.'),
      });
      await bench.open(tester);
      final dismissed = showRepostSheet(bench.page, bench.post('p1'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('li-sheet:action')), findsNothing);
      expect(await dismissed, isFalse);
      expect(bench.calls('POST', '/forum/threads'), isEmpty);

      final refused = showRepostSheet(bench.page, bench.post('p1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('repost-instant')));
      await bench.settle(tester);
      expect(find.text('Add something to the body before posting.'), findsOneWidget);
      expect(await refused, isFalse);
      expect(bench.post('p1').myRepostId, isNull);
    });

    testWidgets('Repost with thoughts answers true once the box sent the repost, false when the box is left', (
      tester,
    ) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        'POST /forum/threads': (_) => timelineCard('r2', author: member(timelineViewerId, 'Vendor Admin')),
      });
      await bench.open(tester);
      Future<void> openBox() async {
        await tester.tap(find.byKey(const ValueKey('repost-thoughts')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await bench.settle(tester);
      }

      final left = showRepostSheet(bench.page, bench.post('p1'));
      await tester.pumpAndSettle();
      await openBox();
      await tester.tap(find.byKey(const ValueKey('composer-close')));
      await bench.settle(tester);
      expect(find.byKey(const ValueKey('composer-post')), findsNothing, reason: 'the box closed');
      expect(await left, isFalse);
      expect(bench.calls('POST', '/forum/threads'), isEmpty);

      final sent = showRepostSheet(bench.page, bench.post('p1'));
      await tester.pumpAndSettle();
      await openBox();
      await tester.tap(find.byKey(const ValueKey('composer-post')));
      await bench.settle(tester);
      expect(find.byKey(const ValueKey('composer-post')), findsNothing, reason: 'the box closed');
      expect((bench.calls('POST', '/forum/threads').single.data as Map)['repostOfId'], 'p1');
      expect(await sent, isTrue);
    });
  });

  group('the Send sheet', () {
    Map<String, Handler> connections(List<Map<String, Object?>> people) => {
      'GET /network/connections': (o) {
        final q = (o.queryParameters['search'] as String? ?? '').toLowerCase();
        return page([
          for (final p in people)
            if (q.isEmpty || '${p['firstName']} ${p['lastName']}'.toLowerCase().contains(q)) p,
        ]);
      },
    };

    final asha = member('u-asha', 'Asha Menon', headline: 'Facilities Director');
    final kiran = member('u-kiran', 'Kiran Rao', headline: 'Energy Manager');

    testWidgets("LinkedIn's sheet: the title, the 32 dp field, the line, the share tiles", (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        ...connections(const []),
      });
      await bench.open(tester);
      unawaited(showSendSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      expect(find.text('Send as message'), findsOneWidget);
      expect(find.text('Search'), findsOneWidget);
      expect(find.text('Share via'), findsOneWidget);
      expect(find.text('Copy link'), findsOneWidget);
      final sheet = tester.getRect(find.byKey(const ValueKey('li-sheet:action')));
      final field = tester.getRect(
        find.ancestor(of: find.byKey(const ValueKey('send-search')), matching: find.byType(DecoratedBox)).first,
      );
      expect(field.height, closeTo(LiLook.fieldHeight, 0.01));
      expect(field.left, closeTo(16, 0.01));
      expect(field.top - sheet.top, closeTo(LiLook.sheetHandleBar + SheetLook.sendFieldTop, 0.01));
      final via = tester.getRect(find.byKey(const ValueKey('share-via')));
      expect(via.width, closeTo(LiLook.shareTileWidth, 0.01));
      final copy = tester.getRect(find.byKey(const ValueKey('copy-link')));
      expect(copy.left - via.right, closeTo(LiLook.shareTileGap, 0.01));
      final asked = bench.calls('GET', '/network/connections').single.queryParameters;
      expect(asked['sort'], 'recent');
      expect(asked['page'], 1);
    });

    testWidgets('tick two connections, add a note, Send: one message each, then "Sent to 2 people."', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        ...connections([asha, kiran]),
        'POST /messaging/conversations': (_) => {'id': 'c1'},
      });
      await bench.open(tester);
      unawaited(showSendSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('send-go')), findsNothing, reason: 'nothing ticked yet');
      await tester.tap(find.byKey(const ValueKey('send-person:u-asha')));
      await tester.tap(find.byKey(const ValueKey('send-person:u-kiran')));
      await tester.pump();
      expect(find.text('2 people selected'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('send-message')), 'Worth a look');
      await tester.tap(find.byKey(const ValueKey('send-go')));
      await bench.settle(tester);
      final sent = bench.calls('POST', '/messaging/conversations');
      expect(
        [for (final o in sent) (o.data as Map)['participantIds']],
        [
          ['u-asha'],
          ['u-kiran'],
        ],
      );
      final message = (sent.first.data as Map)['message'] as String;
      expect(message.split('\n').first, 'Worth a look');
      expect(Uri.parse(message.split('\n').last).path, '/community/slug-p1');
      expect(find.text('Sent to 2 people.'), findsOneWidget);
      expect(find.byKey(const ValueKey('li-sheet:action')), findsNothing, reason: 'the sheet closed');
    });

    testWidgets('a search narrows the connections after a pause, and says when nobody matches', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        ...connections([asha, kiran]),
      });
      await bench.open(tester);
      unawaited(showSendSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('send-search')), 'kir');
      await tester.pump(const Duration(milliseconds: 300));
      await bench.settle(tester);
      expect(bench.calls('GET', '/network/connections').last.queryParameters['search'], 'kir');
      expect(find.byKey(const ValueKey('send-person:u-kiran')), findsOneWidget);
      expect(find.byKey(const ValueKey('send-person:u-asha')), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('send-search')), 'zed');
      await tester.pump(const Duration(milliseconds: 300));
      await bench.settle(tester);
      expect(find.text('No connections match “zed”.'), findsOneWidget);
    });

    testWidgets('at most 15 people: the sixteenth cannot be ticked', (tester) async {
      final people = [for (var i = 0; i < 16; i++) member('u-$i', 'Person $i')];
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        ...connections(people),
      });
      await bench.open(tester);
      unawaited(showSendSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 16; i++) {
        final row = find.byKey(ValueKey('send-person:u-$i'));
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pump();
      }
      expect(find.text('15 people selected'), findsOneWidget);
      expect(selected(tester, find.byKey(const ValueKey('send-person:u-15'))), isFalse);
    });

    testWidgets('someone it could not reach stays ticked, the others untick, and the sheet says so', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        ...connections([asha, kiran]),
        'POST /messaging/conversations': (o) => ((o.data as Map)['participantIds'] as List).first == 'u-kiran'
            ? refusal(403, "You can't message this member.")
            : {'id': 'c1'},
      });
      await bench.open(tester);
      unawaited(showSendSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send-person:u-asha')));
      await tester.tap(find.byKey(const ValueKey('send-person:u-kiran')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('send-go')));
      await bench.settle(tester);
      expect(
        find.text('It could not be sent to everyone. The people it did not reach are still selected; try again.'),
        findsOneWidget,
      );
      expect(find.text('1 person selected'), findsOneWidget);
      expect(selected(tester, find.byKey(const ValueKey('send-person:u-kiran'))), isTrue);
    });

    testWidgets('Copy link copies the tagged address and says "Link copied"; Share via shares', (tester) async {
      final bench = SheetBench({
        ...feedOf([timelineCard('p1')]),
        ...connections(const []),
      });
      await bench.open(tester);
      unawaited(showSendSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('copy-link')));
      await bench.settle(tester);
      expect(find.text('Link copied'), findsOneWidget);
      expect(Uri.parse(bench.log.calls.single.substring('copy:'.length)).queryParameters['utm_medium'], 'copy_link');
      unawaited(showSendSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('share-via')));
      await bench.settle(tester);
      expect(bench.log.calls.last, startsWith('share:'));
    });
  });

  group('the Reactions sheet', () {
    Map<String, Object?> reactor(String id, String name, String reaction, {String? headline}) => {
      'user': member(id, name, headline: headline),
      'reaction': reaction,
      'reactedAt': fixtureNow.toIso8601String(),
    };

    Map<String, Object?> reactorsPage(List<Map<String, Object?>> rows, {int pageNo = 1, bool hasNext = false}) => {
      'data': rows,
      'meta': {'page': pageNo, 'limit': 20, 'total': 94, 'totalPages': 2, 'hasNext': hasNext, 'hasPrev': false},
    };

    final post = timelineCard('p1', likes: 94, reactions: const {'LIKE': 88, 'INSIGHTFUL': 4, 'LOVE': 2});

    testWidgets('"Reactions", "All 94" and a tab per reaction given, the most given first', (tester) async {
      final bench = SheetBench({
        ...feedOf([post]),
        'GET /forum/threads/p1/reactions': (_) => reactorsPage([reactor('u-a', 'Asha Menon', 'LIKE')]),
      });
      await bench.open(tester);
      unawaited(showReactionsSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      expect(find.text('Reactions'), findsOneWidget);
      expect(find.text('All 94'), findsOneWidget);
      final tabs = [
        for (final key in ['all', 'LIKE', 'INSIGHTFUL', 'LOVE'])
          tester.getRect(find.byKey(ValueKey('reactions-tab:$key'))),
      ];
      for (var i = 0; i < tabs.length; i++) {
        expect(tabs[i].left, closeTo(i * LiLook.tabWidth, 0.01));
        expect(tabs[i].height, closeTo(LiLook.tabRow, 0.01));
      }
      expect(find.text('88'), findsOneWidget);
      final asked = bench.calls('GET', '/forum/threads/p1/reactions').single.queryParameters;
      expect(asked['page'], 1);
      expect(asked['limit'], 20);
      expect(asked.containsKey('reaction'), isFalse);
      // No status bar on the test's phone: the sheet's top is LinkedIn's 73.1 dp less the 24 dp bar.
      final sheet = tester.getRect(find.byKey(const ValueKey('li-sheet:list')));
      expect(sheet.top, closeTo(LiLook.listSheetTop - LiLook.statusBar, 0.01));
    });

    testWidgets('a tab reads that reaction only and turns green', (tester) async {
      final bench = SheetBench({
        ...feedOf([post]),
        'GET /forum/threads/p1/reactions': (o) => o.queryParameters['reaction'] == 'INSIGHTFUL'
            ? reactorsPage([reactor('u-k', 'Kiran Rao', 'INSIGHTFUL')])
            : reactorsPage([reactor('u-a', 'Asha Menon', 'LIKE')]),
      });
      await bench.open(tester);
      unawaited(showReactionsSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reactions-tab:INSIGHTFUL')));
      await bench.settle(tester);
      expect(bench.calls('GET', '/forum/threads/p1/reactions').last.queryParameters['reaction'], 'INSIGHTFUL');
      expect(find.text('Kiran Rao'), findsOneWidget);
      expect(find.text('Asha Menon'), findsNothing);
      expect(tester.widget<Text>(find.text('4')).style!.color, LiLook.green);
      expect(selected(tester, find.byKey(const ValueKey('reactions-tab:INSIGHTFUL'))), isTrue);
    });

    testWidgets('it opens on the tab asked for', (tester) async {
      final bench = SheetBench({
        ...feedOf([post]),
        'GET /forum/threads/p1/reactions': (_) => reactorsPage([reactor('u-l', 'Leela Varghese', 'LOVE')]),
      });
      await bench.open(tester);
      unawaited(showReactionsSheet(bench.page, bench.post('p1'), tab: ReactionKind.love));
      await tester.pumpAndSettle();
      expect(bench.calls('GET', '/forum/threads/p1/reactions').single.queryParameters['reaction'], 'LOVE');
    });

    testWidgets('a row: the degree, the headline; Follow for someone not followed, then Following', (tester) async {
      final bench = SheetBench({
        ...feedOf([post]),
        'GET /forum/threads/p1/reactions': (_) =>
            reactorsPage([reactor('u-a', 'Asha Menon', 'LIKE', headline: 'Facilities Director')]),
        'POST /members/u-a/follow': (_) => {'followers': 1},
      });
      await bench.open(tester);
      unawaited(showReactionsSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 50));
      await bench.settle(tester);
      expect(find.text(' • 3rd+'), findsOneWidget);
      expect(find.text('Facilities Director'), findsOneWidget);
      final row = tester.getRect(find.byKey(const ValueKey('reactor:u-a')));
      expect(row.height, closeTo(LiLook.reactorRow + LiLook.hairline, 0.01));
      expect(tester.getTopLeft(find.text('Asha Menon')).dx, closeTo(LiLook.reactorText, 0.01));
      await tester.tap(find.byKey(const ValueKey('reactor-action:u-a')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/members/u-a/follow'), hasLength(1));
      expect(find.text('Following'), findsOneWidget);
    });

    testWidgets('someone followed but not connected: Connect, then Pending', (tester) async {
      final bench = SheetBench({
        ...feedOf([post]),
        ...following(['u-a']),
        'GET /forum/threads/p1/reactions': (_) => reactorsPage([reactor('u-a', 'Asha Menon', 'LIKE')]),
        'POST /network/invitations': (_) => {'outcome': 'SENT'},
      });
      await bench.open(tester);
      unawaited(showReactionsSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 50));
      await bench.settle(tester);
      expect(find.text('Connect'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reactor-action:u-a')));
      await bench.settle(tester);
      expect(bench.calls('POST', '/network/invitations').single.data, {'userId': 'u-a'});
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Invitation sent to Asha Menon.'), findsOneWidget);
    });

    testWidgets('the next page is read when the list nears its end', (tester) async {
      final bench = SheetBench({
        ...feedOf([post]),
        'GET /forum/threads/p1/reactions': (o) => o.queryParameters['page'] == 1
            ? reactorsPage([for (var i = 0; i < 20; i++) reactor('u-$i', 'Person $i', 'LIKE')], hasNext: true)
            : reactorsPage([reactor('u-last', 'Last Person', 'LIKE')], pageNo: 2),
      });
      await bench.open(tester);
      unawaited(showReactionsSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      await tester.drag(find.byKey(const ValueKey('reactions-list')), const Offset(0, -2000));
      await bench.settle(tester);
      expect(bench.calls('GET', '/forum/threads/p1/reactions').map((o) => o.queryParameters['page']), [1, 2]);
      await tester.drag(find.byKey(const ValueKey('reactions-list')), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text('Last Person'), findsOneWidget);
    });

    testWidgets('on a real phone the sheet starts at 192 px and ends above the gesture bar', (tester) async {
      final bench = SheetBench({
        ...feedOf([post]),
        'GET /forum/threads/p1/reactions': (_) => reactorsPage(const []),
      });
      await bench.open(tester);
      tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
      tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
      await tester.pump();
      unawaited(showReactionsSheet(bench.page, bench.post('p1')));
      await tester.pumpAndSettle();
      final sheet = tester.getRect(find.byKey(const ValueKey('li-sheet:list')));
      expect(sheet.top * LiLook.refDpr, closeTo(192, 0.5), reason: 'reactors.png');
      expect(sheet.bottom * LiLook.refDpr, closeTo(2400 - 63, 0.5));
      expect(find.text('No reactions here yet.'), findsOneWidget);
    });

    test("reactionTabs: the most given first, LinkedIn's order on a tie, none for a kind not given", () {
      expect(
        reactionTabs(const {
          ReactionKind.love: 2,
          ReactionKind.like: 88,
          ReactionKind.insightful: 2,
          ReactionKind.funny: 0,
        }),
        [ReactionKind.like, ReactionKind.love, ReactionKind.insightful],
      );
    });
  });

  test('the sentences a save says', () {
    final post = FeedPost(
      id: 'p',
      slug: 'p',
      author: const FeedAuthor(id: 'a', name: 'A'),
      createdAt: DateTime(2026),
      title: '',
      body: '',
      kind: ThreadKind.post,
    );
    expect(savedSentence(post, saved: true), 'Post saved');
    expect(savedSentence(post, saved: false), 'Removed from saved posts');
    expect(commentScopeSaved(CommentScope.anyone), 'Anyone can comment on this post now.');
    expect(commentScopeSaved(CommentScope.connections), 'Only your connections can comment on this post now.');
  });
}
