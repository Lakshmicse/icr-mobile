@Tags(['golden'])
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/forum/forum_models.dart' show ForumReactor;
import 'package:icr_mobile/features/timeline/data/demo_timeline_repository.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/sheets/comments/comments_view.dart' show commentsClock;
import 'package:icr_mobile/features/timeline/sheets/comments_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/post_menu_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/reactions_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/repost_sheet.dart';
import 'package:icr_mobile/features/timeline/sheets/send_sheet.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';

import '../helpers/fonts.dart';
import '../helpers/li_phone.dart';

/// The timeline's sheets on LinkedIn's reference phone (1080 x 2400 px at 2.625 px per dp, a 24 dp status bar and a
/// 24 dp gesture bar), so each golden lies over the capture it was built to (`li/menu-post.png`, `sheet-repost.png`,
/// `sheet-send.png`, `comments-open.png`, `reactors.png`) pixel for pixel; the people are invented, their photos the
/// app's demo pictures. Refresh with
/// `flutter test --update-goldens --tags golden test/golden/timeline_sheets_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  final now = DateTime.utc(2026, 12, 1, 9);
  const frame = ValueKey('frame');

  setUp(() => commentsClock = () => now);
  tearDown(() => commentsClock = DateTime.now);

  /// The capture's frame: its status bar and gesture bar are the view's padding (63 px each).
  void phone(WidgetTester tester) {
    useLinkedInPhone(tester);
    tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
    tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
  }

  /// A white page under the sheet (the scrim makes it LinkedIn's #666666), inside the timeline's scope; the sheet is
  /// opened by [open] from the page's context.
  Future<void> openOn(
    WidgetTester tester,
    TimelineController controller,
    Future<void> Function(BuildContext context) open,
  ) async {
    phone(tester);
    late BuildContext page;
    await tester.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: TimelineScope(
            controller: controller,
            nav: _nav,
            observeLifecycle: false,
            child: Scaffold(
              backgroundColor: LiLook.white,
              body: Builder(
                builder: (context) {
                  page = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
    unawaited(open(page));
    await tester.pumpAndSettle();
    // The relations' 10 ms window (degrees) and the people read when a sheet opens.
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
  }

  Future<ui.Image> shot(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    late ui.Image image;
    await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
    return image;
  }

  Future<TimelineController> controllerOn(WidgetTester tester, _GoldenTimeline repository) async {
    final controller = TimelineController(repository, clock: () => now, timers: _QuietTimers(), seen: SeenPosts());
    addTearDown(controller.dispose);
    await tester.runAsync(controller.start);
    return controller;
  }

  testWidgets("the post's ⋮ on someone else's post (menu-post.png)", (tester) async {
    final controller = await controllerOn(tester, _GoldenTimeline(now: now));
    await openOn(tester, controller, (context) => showTimelinePostMenu(context, _post(now)));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_sheet_menu.png'));
  });

  testWidgets('the repost sheet (sheet-repost.png)', (tester) async {
    final controller = await controllerOn(tester, _GoldenTimeline(now: now));
    await openOn(tester, controller, (context) => showRepostSheet(context, _post(now)));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_sheet_repost.png'));
  });

  testWidgets('the send sheet with no connections yet (sheet-send.png)', (tester) async {
    final controller = await controllerOn(tester, _GoldenTimeline(now: now, connected: const []));
    await openOn(tester, controller, (context) => showSendSheet(context, _post(now)));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_sheet_send.png'));
  });

  testWidgets('the send sheet with connections, two ticked', (tester) async {
    final controller = await controllerOn(tester, _GoldenTimeline(now: now));
    await openOn(tester, controller, (context) => showSendSheet(context, _post(now)));
    await tester.tap(find.byKey(const ValueKey('send-person:demo-asha')));
    await tester.tap(find.byKey(const ValueKey('send-person:demo-kiran')));
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_sheet_send_people.png'));
  });

  testWidgets('the comments sheet (comments-open.png)', (tester) async {
    // A post by someone the reader follows, as in the capture: their own answer offers no Follow.
    const author = DemoTimelineRepository.kiran;
    final controller = await controllerOn(tester, _GoldenTimeline(now: now, postAuthor: author));
    await openOn(tester, controller, (context) => showTimelineComments(context, _post(now, author: author)));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_sheet_comments.png'));
  });

  testWidgets('the reactions sheet (reactors.png)', (tester) async {
    final controller = await controllerOn(tester, _GoldenTimeline(now: now));
    await openOn(tester, controller, (context) => showReactionsSheet(context, _post(now)));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_sheet_reactions.png'));
  });

  testWidgets("a comment's ⋮ over the comments sheet, and the reply box", (tester) async {
    const author = DemoTimelineRepository.kiran;
    final controller = await controllerOn(tester, _GoldenTimeline(now: now, postAuthor: author));
    await openOn(tester, controller, (context) => showTimelineComments(context, _post(now, author: author)));
    await tester.tap(find.byKey(const ValueKey('comment-reply:c1')));
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_sheet_comments_reply.png'));
    await tester.tap(find.byKey(const ValueKey('comment-more:c1')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_sheet_comment_menu.png'));
  });

  testWidgets('"Who can comment on this post?" on the reader\'s own post', (tester) async {
    final controller = await controllerOn(tester, _GoldenTimeline(now: now));
    final own = _post(now, author: DemoTimelineRepository.me);
    await openOn(tester, controller, (context) => showTimelinePostMenu(context, own));
    await tester.tap(find.byKey(const ValueKey('menu:who-can-comment')));
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_sheet_who_can_comment.png'));
  });
}

final _nav = TimelineNav(
  openProfile: (_, _) async {},
  openCompany: (_, _) async {},
  openPath: (_, _) async {},
  openLink: (_, _) async {},
  openMessages: (_, {userId}) async {},
  openVideo: (_, _) async {},
  openNotifications: (_) async {},
  openSearch: (_) async {},
  openAccount: (_) async {},
  openRailTab: (_, _) {},
  report: (_, _, {reply}) async => false,
  confirmBlock: (_, _) async => false,
  share: (_, _, _) async {},
  copyLink: (_, _) async {},
);

/// The new-posts check and the signals' flush never fire in a golden.
class _QuietTimers extends TimelineTimers {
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

const _demo = 'assets/images/demo';

/// Invented people with the app's demo photos, their headlines long enough to be cut as LinkedIn cuts them.
const _poster = FeedAuthor(
  id: 'demo-nadia',
  name: 'Nadia Qureshi',
  headline: 'Head of Procurement · Meridian Properties',
  photo: FeedPicture.asset('$_demo/mentorship/avatar_sophia.jpg'),
);
const _commenterA = FeedAuthor(
  id: 'demo-vikram',
  name: 'Vikram Desai',
  headline: 'Head of Operations | Lakeview Tech Park | Facilities, energy and workplace services',
  photo: FeedPicture.asset('$_demo/avatar_arvind.jpg'),
);
const _commenterB = FeedAuthor(
  id: 'demo-daniel',
  name: 'Daniel Brooks',
  headline: 'Smart Buildings Architect | Bluestone FM | BMS, IoT and analytics for portfolios',
  photo: FeedPicture.asset('$_demo/mentorship/avatar_james.jpg'),
);
const _commenterC = FeedAuthor(
  id: 'demo-farah',
  name: 'Farah Iqbal',
  headline: 'Sustainability Consultant | ESG reporting, Scope 3 and supplier engagement',
  photo: FeedPicture.asset('$_demo/mentorship/avatar_lisa.jpg'),
);

/// The post every sheet opens on: someone else's, open to anyone, with LinkedIn's reaction counts (94: 88 Like,
/// 4 Insightful, 2 Love) and three comments.
FeedPost _post(DateTime now, {FeedAuthor author = _poster}) => FeedPost(
  id: 'golden-post',
  slug: 'golden-post',
  kind: ThreadKind.post,
  author: author,
  createdAt: now.subtract(const Duration(hours: 23)),
  title: 'Chiller handover',
  body: 'What goes into a chiller handover checklist?',
  bodyHtml: '<p>What goes into a chiller handover checklist?</p>',
  reactions: 94,
  reactionCounts: const {ReactionKind.like: 88, ReactionKind.insightful: 4, ReactionKind.love: 2},
  comments: 6,
  shares: 15,
  showFollow: author == _poster,
);

/// The demo timeline with the comments, reactors and connections each golden needs.
class _GoldenTimeline extends DemoTimelineRepository {
  _GoldenTimeline({required DateTime now, this.connected = _connections, this.postAuthor = _poster}) : super(now: now);

  final List<FeedAuthor> connected;

  /// Who wrote the post (their answer carries the Author chip).
  final FeedAuthor postAuthor;

  static const _connections = [DemoTimelineRepository.asha, DemoTimelineRepository.kiran, DemoTimelineRepository.tomas];

  FeedReply _reply(
    String id,
    FeedAuthor author,
    String text, {
    required Duration age,
    int likes = 0,
    String? parent,
    List<FeedReply> children = const [],
  }) => FeedReply(
    id: id,
    author: author,
    body: text,
    bodyHtml: '<p>$text</p>',
    createdAt: now.subtract(age),
    likes: likes,
    reactionCounts: likes == 0 ? const {} : {ReactionKind.like: likes},
    parentId: parent,
    children: children,
  );

  @override
  Future<ReplyPage> replies(String slug, {ReplySort? sort, int page = 1, int limit = 10}) async {
    final comments = [
      _reply(
        'c1',
        _commenterA,
        'one important check is the refrigerant log: an operator must fill it in even after a night trip, such as '
            'the restart after a power cut',
        age: const Duration(hours: 21),
        likes: 2,
        children: [
          _reply('c1a', _commenterC, 'Agreed, we keep it on paper too.', age: const Duration(hours: 20), parent: 'c1'),
        ],
      ),
      _reply(
        'c2',
        _commenterB,
        'Night runs never get logged.\n\nKeep the log beside the panel with its own pen.\n\nCheck it at handover, '
            'not at the audit.',
        age: const Duration(hours: 30),
        likes: 1,
        children: [_reply('c2a', _commenterA, 'Same at our site.', age: const Duration(hours: 26), parent: 'c2')],
      ),
      _reply(
        'c3',
        _commenterC,
        'Spares need care too. If a pump fails in the middle of a changeover, the plant can stop halfway, so a '
            'spares list with lead times keeps the handover honest when a part is missing.',
        age: const Duration(hours: 28),
        likes: 1,
        children: [
          _reply(
            'c3a',
            postAuthor,
            'Agreed, Farah. A lead-time list protects the handover if a part runs out halfway. For the one pump '
                'that must keep running, we hold a spare on site.',
            age: const Duration(hours: 18),
            parent: 'c3',
          ),
        ],
      ),
    ];
    return ReplyPage(replies: page == 1 ? comments : const [], page: page, total: comments.length);
  }

  @override
  Future<ReactorsPage> reactors(String threadId, {ReactionKind? kind, int page = 1, int limit = 20}) async {
    final people = [
      DemoTimelineRepository.leela,
      DemoTimelineRepository.nadia,
      DemoTimelineRepository.vikram,
      DemoTimelineRepository.farah,
      DemoTimelineRepository.daniel,
      DemoTimelineRepository.ritu,
      DemoTimelineRepository.tomas,
      DemoTimelineRepository.meera,
      DemoTimelineRepository.sameer,
    ];
    final rows = [
      for (final (i, p) in people.indexed)
        ForumReactor(
          person: p,
          reaction: ReactionKind.like,
          at: now.subtract(Duration(minutes: 5 * i + 1)),
        ),
    ];
    return ReactorsPage(reactors: page == 1 ? rows : const [], page: page, total: 94, hasMore: false);
  }

  @override
  Future<ConnectionsPage> connections({String? search, int page = 1, int limit = 20}) async =>
      ConnectionsPage(people: page == 1 ? connected : const [], total: connected.length);
}
