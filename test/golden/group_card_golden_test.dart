@Tags(['golden'])
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/timeline/card/group_card_context.dart';
import 'package:icr_mobile/features/timeline/card/li_post_card.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/post/timeline_post_screen.dart';
import 'package:icr_mobile/features/timeline/sheets/post_menu_sheet.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';

import '../helpers/account_harness.dart' show FakeApi;
import '../helpers/feed_fixtures.dart' show fixtureNow, timelineCard;
import '../helpers/fonts.dart';
import '../helpers/groups_harness.dart';
import '../helpers/li_phone.dart';
import '../helpers/offline_feed.dart';
import '../helpers/timeline_harness.dart' show NavSpy;

/// A group's post card (GROUPS.md §2.3), its menu (§2.4) and the post page's group row (§2.5) at LinkedIn's frame
/// (1080 px wide at 2.625 px per dp), so each golden can be laid over the capture it copies: the outsider's feed
/// (`g09-feed-1`), the member's (`m12-member-feed-1`, `-2`, `-4`), the post menu (`g10-post-menu`) and the post page
/// (`g10-post-page`). The people, groups and words are invented (the demo's people and pictures); none is LinkedIn's.
/// Refresh with `flutter test --update-goldens --tags golden test/golden/group_card_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  const frame = ValueKey('frame');

  /// A timeline controller over [api], started (the LinkedIn pass found, so degrees show), its timers quiet.
  Future<TimelineController> controllerOn(WidgetTester tester, FakeApi api, {String viewerId = groupsViewerId}) async {
    final controller = TimelineController(
      groupsTimelineOn(api, viewerId: viewerId),
      timers: const _QuietTimers(),
      seen: SeenPosts(),
    );
    addTearDown(controller.dispose);
    await tester.runAsync(controller.start);
    return controller;
  }

  /// The group's list as `GET /forum/threads?groupSlug=` answers it with [rows], read through the groups source and
  /// kept by the timeline ([TimelineController.adopt]), the pictures swapped for bundled ones.
  Future<List<FeedPost>> adopted(WidgetTester tester, TimelineController controller, FakeApi api) async {
    late List<FeedPost> posts;
    await tester.runAsync(() async {
      final page = await groupsRepositoryOn(api).posts(groupCardSlug);
      posts = [for (final p in page.items) const OfflinePictures(groupCardAssets).post(p)];
    });
    controller.adopt(posts);
    return posts;
  }

  Future<void> settle(WidgetTester tester) async {
    // The degrees are read in one batch 10 ms after the cards ask.
    await tester.pump(const Duration(milliseconds: 20));
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pumpAndSettle();
  }

  /// [posts] drawn in the group look on the group page's ground, 7.6 dp of #E9E5DF around each card.
  Future<void> pumpCards(
    WidgetTester tester,
    TimelineController controller,
    List<FeedPost> posts,
    GroupCardContext Function(Widget child) scope,
  ) async {
    useLinkedInPhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: Scaffold(
          backgroundColor: LiLook.groupGap,
          body: TimelineScope(
            controller: controller,
            nav: NavSpy().nav,
            observeLifecycle: false,
            child: SingleChildScrollView(
              child: Align(
                alignment: Alignment.topLeft,
                child: RepaintBoundary(
                  key: frame,
                  child: ColoredBox(
                    color: LiLook.groupGap,
                    child: SizedBox(
                      width: liPhoneSize.width,
                      child: scope(
                        Column(
                          children: [
                            for (final p in posts) ...[
                              const SizedBox(height: LiLook.groupPostGap),
                              LiPostCard(post: p, look: PostCardLook.group),
                            ],
                            const SizedBox(height: LiLook.groupPostGap),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<ui.Image> shot(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    late ui.Image image;
    await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
    return image;
  }

  Future<void> cards(
    WidgetTester tester,
    List<Map<String, Object?>> rows,
    String golden, {
    bool member = true,
    bool manager = false,
    bool private = false,
    String? offerPin,
    String viewerId = groupsViewerId,
  }) async {
    final api = groupCardApi(rows);
    final controller = await controllerOn(tester, api, viewerId: viewerId);
    final posts = await adopted(tester, controller, api);
    await pumpCards(
      tester,
      controller,
      posts,
      (child) => groupCardScope(member: member, manager: manager, private: private, offerPin: offerPin, child: child),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/$golden'));
  }

  testWidgets("a member's view: counts with comments, the bar, one comment previewed (m12-member-feed-2)", (
    tester,
  ) async {
    await cards(tester, [memberPost()], 'group_card_member.png');
  });

  testWidgets("an outsider's view of a public group: Comment live where the post admits anyone, greyed where its "
      'author turned comments off (g09-feed-1; settlement S1)', (tester) async {
    await cards(tester, [outsiderPost(), commentsOffPost()], 'group_card_outsider.png', member: false);
  });

  testWidgets('the pinned post: "Pinned by admin", a 64 dp head, "+ Follow" at the edge (g09-feed-1)', (tester) async {
    await cards(tester, [pinnedPost()], 'group_card_pinned.png');
  });

  testWidgets('the "Pin this post" strip on the first post, for the people who run the group', (tester) async {
    await cards(tester, [memberPost(id: 'strip')], 'group_card_pin_strip.png', manager: true, offerPin: 'strip');
  });

  testWidgets('"★ Admin" once on posts by the group\'s owners and managers, and the reader\'s own post', (
    tester,
  ) async {
    await cards(tester, [adminPost(), ownPost()], 'group_card_admin.png');
  });

  testWidgets("a private group's post: the padlock, and Repost greyed", (tester) async {
    await cards(tester, [privatePost()], 'group_card_private.png', private: true);
  });

  testWidgets('a post with one picture, edge to edge, the counts line at its foot (m12-member-feed-1)', (tester) async {
    await cards(tester, [photoPost()], 'group_card_photo.png');
  });

  testWidgets("a repost with words: the original in LinkedIn's bordered box with its own \"+ Follow\" "
      '(m12-member-feed-4)', (tester) async {
    await cards(tester, [repostPost()], 'group_card_repost.png');
  });

  testWidgets("the reader's reaction: the bar's Like is the face and its name in its ink", (tester) async {
    await cards(tester, [reactedPost()], 'group_card_reacted.png');
  });

  testWidgets("a discussion in a group: its title over its words, at the group's pitch", (tester) async {
    await cards(tester, [discussionPost()], 'group_card_discussion.png');
  });

  testWidgets("the reader's own post waiting for the group's managers: no pin strip on it, Repost greyed", (
    tester,
  ) async {
    await cards(tester, [heldPost()], 'group_card_held.png', private: true, manager: true, offerPin: 'held');
  });

  group('the group post menu (g10-post-menu)', () {
    /// The capture's frame: its status bar and gesture bar are the view's padding (63 px each).
    void phone(WidgetTester tester) {
      useLinkedInPhone(tester);
      tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
      tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
    }

    Future<void> menu(
      WidgetTester tester,
      Map<String, Object?> row,
      String golden, {
      bool member = true,
      bool manager = false,
    }) async {
      final api = groupCardApi([row]);
      final controller = await controllerOn(tester, api);
      final post = (await adopted(tester, controller, api)).single;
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
              nav: NavSpy().nav,
              observeLifecycle: false,
              child: Scaffold(
                backgroundColor: LiLook.white,
                body: groupCardScope(
                  member: member,
                  manager: manager,
                  child: Builder(
                    builder: (context) {
                      page = context;
                      return const SizedBox.expand();
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      unawaited(showTimelinePostMenu(page, post));
      await tester.pumpAndSettle();
      await expectLater(await shot(tester), matchesGoldenFile('goldens/$golden'));
    }

    testWidgets("an outsider: Save, Share via, Report post, Block <name>", (tester) async {
      await menu(tester, outsiderPost(), 'group_menu_outsider.png', member: false);
    });

    testWidgets('a member adds "Copy link to post"', (tester) async {
      await menu(tester, memberPost(), 'group_menu_member.png');
    });

    testWidgets('the owners and managers add "Pin to top of group"', (tester) async {
      await menu(tester, memberPost(), 'group_menu_manager.png', manager: true);
    });

    testWidgets("the reader's own post: Edit post, Who can comment on this post?, Delete post", (tester) async {
      await menu(tester, ownPost(), 'group_menu_author.png');
    });
  });

  testWidgets("the post page's group row above the card (g10-post-page)", (tester) async {
    final api = groupCardApi([adminPost()]);
    final controller = await controllerOn(tester, api);
    final post = (await adopted(tester, controller, api)).single;
    useLinkedInPhone(tester);
    tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
    tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
    await tester.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: TimelineScope(
            controller: controller,
            nav: NavSpy().nav,
            observeLifecycle: false,
            child: TimelinePostScreen(post: post),
          ),
        ),
      ),
    );
    await settle(tester);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/post_page_group_row.png'));
  });
}

/// Timers that never fire: no signals flush and no new-posts check. Relations still gather in a real 10 ms window.
class _QuietTimers extends TimelineTimers {
  const _QuietTimers();

  @override
  Timer periodic(Duration every, void Function() tick) => Timer(const Duration(days: 365), () {});
}

// --- the group and its posts (invented: the app's demo people and pictures) ------------------------------------------

const groupCardSlug = 'pune-site-heads';

/// Upload names the cards use, and the bundled pictures that stand in for them.
const groupCardAssets = {
  'asha.jpg': 'avatar_sarah.jpg',
  'kiran.jpg': 'avatar_david.jpg',
  'leela.jpg': 'avatar_elena.jpg',
  'tomas.jpg': 'avatar_marcus.jpg',
  'ravi.jpg': 'avatar_nikhil.jpg',
  'me.jpg': 'avatar_me.jpg',
  'room.jpg': 'post_control_room.jpg',
};

Map<String, Object?> _person(String id, String name, String headline, String photo) {
  final parts = name.split(' ');
  return {
    'id': id,
    'firstName': parts.first,
    'lastName': parts.skip(1).join(' '),
    'avatarUrl': '/uploads/$photo',
    'headline': headline,
    'reputation': 0,
  };
}

final _asha = _person(
  'u-asha',
  'Asha Menon',
  'Facilities Director, Workplace Strategy and Hard Services across forty sites in western India',
  'asha.jpg',
);
final _kiran = _person('u-kiran', 'Kiran Rao', 'Chief Engineer, Pune campus', 'kiran.jpg');
final _leela = _person(
  'u-leela',
  'Leela Pillai',
  'Energy Manager | Chillers, BMS and night-time setpoints | ISO 50001 lead auditor',
  'leela.jpg',
);
final _tomas = _person('u-tomas', 'Tomas Fernandes', 'Soft services lead at a business park', 'tomas.jpg');
final _ravi = _person('u-ravi', 'Ravi Shankaran', 'Senior Facilities Engineer | Smart Buildings', 'ravi.jpg');
final _me = _person(groupsViewerId, 'Bhavna Buyer', 'Procurement Lead, Bharat Estates', 'me.jpg');

/// The owners and managers among the authors (the list's `group.authorIsAdmin`).
const _admins = {'u-asha', 'u-kiran'};

/// A post as `GET /forum/threads?groupSlug=` lists it: a forum card with the group's `group` and no timeline reason.
Map<String, Object?> _groupPost(
  String id, {
  required Map<String, Object?> author,
  String words = 'A post of a few words.',
  String? html,
  String kind = 'POST',
  String? title,
  bool private = false,
  bool pinned = false,
  int likes = 0,
  Map<String, Object?> reactions = const {},
  String? myReaction,
  int replyCount = 0,
  int repostCount = 0,
  Map<String, Object?>? latestReply,
  String commentScope = 'ANYONE',
  List<String> images = const [],
  Map<String, Object?>? repostOf,
  bool held = false,
  int? impressions,
  Duration age = const Duration(days: 3),
}) => timelineCard(
  id,
  kind: kind,
  words: words,
  author: author,
  images: images,
  likes: likes,
  reactions: reactions,
  myReaction: myReaction,
  replyCount: replyCount,
  repostCount: repostCount,
  age: age,
  extra: {
    'timeline': null,
    'title': ?title,
    'postHtml': ?html,
    'group': {
      'kind': 'GROUP',
      'id': 'g-pune',
      'name': 'Pune Site Heads',
      'slug': groupCardSlug,
      'private': private,
      'authorIsAdmin': _admins.contains(author['id']),
    },
    'groupPinned': ?(pinned ? true : null),
    'latestReply': latestReply,
    'commentScope': commentScope,
    'commentsOff': commentScope == 'NOBODY',
    'repostOf': repostOf,
    'heldForGroup': ?(held ? true : null),
    'impressions': impressions,
  },
);

Map<String, Object?> _reply(String id, Map<String, Object?> author, String excerpt) => {
  'id': id,
  'author': author,
  'excerpt': excerpt,
  'createdAt': fixtureNow.subtract(const Duration(hours: 5)).toIso8601String(),
};

Map<String, Object?> memberPost({String id = 'member'}) => _groupPost(
  id,
  author: _leela,
  html:
      '<p>Night-time setpoints on the chillers</p><p></p>'
      '<p>We moved the plant to a 26 °C night setpoint across three towers and kept the lobbies on a separate loop. '
      'The first month saved us 9% on the chiller bill. Has anyone tried the same in a hospital block?</p>',
  likes: 14,
  reactions: const {'LIKE': 9, 'INSIGHTFUL': 5},
  replyCount: 3,
  repostCount: 1,
  latestReply: _reply(
    'r-member',
    _tomas,
    'Spot on. We saw the same in our towers once the lobbies had their own loop, and the AHUs ran far less at '
        'night. #energy #chillers',
  ),
  age: const Duration(days: 34),
);

Map<String, Object?> outsiderPost() => _groupPost(
  'outsider',
  author: _ravi,
  html:
      '<p>Handover checklist for a new block</p><p></p>'
      '<p>Pre-commissioning tests, the spares list, the AMC terms and the O&amp;M manuals in one folder before the '
      'keys change hands. What else goes in yours?</p>',
  likes: 254,
  reactions: const {'LIKE': 200, 'CELEBRATE': 30, 'LOVE': 24},
  repostCount: 9,
  age: const Duration(days: 700),
);

Map<String, Object?> commentsOffPost() => _groupPost(
  'off',
  author: _tomas,
  html: '<p>Our pantry rota for the festive week is up on the notice board. #softservices</p>',
  likes: 42,
  reactions: const {'LIKE': 30, 'INSIGHTFUL': 12},
  commentScope: 'NOBODY',
  age: const Duration(days: 400),
);

Map<String, Object?> pinnedPost() => _groupPost(
  'pinned',
  author: _asha,
  pinned: true,
  html:
      '<p>Welcome to Pune Site Heads</p><p></p>'
      '<p>Introduce yourself with your site and the one system that keeps you up at night. Please keep vendor pitches '
      'out of the group: post those on the Market Place.</p>',
  likes: 37,
  reactions: const {'LIKE': 37},
  repostCount: 2,
  age: const Duration(days: 60),
);

Map<String, Object?> adminPost() => _groupPost(
  'admin',
  author: _kiran,
  html: '<p>The fire drill for Tower B moves to Friday 10 am. Floor wardens, please confirm on this post.</p>',
  likes: 7,
  reactions: const {'LIKE': 7},
  age: const Duration(days: 30),
);

Map<String, Object?> ownPost() => _groupPost(
  'own',
  author: _me,
  html: '<p>Looking for a BMS integrator who has worked with mixed-use towers in Pune. Recommendations welcome.</p>',
  likes: 3,
  reactions: const {'LIKE': 2, 'SUPPORT': 1},
  replyCount: 1,
  impressions: 58,
  age: const Duration(hours: 21),
);

Map<String, Object?> privatePost() => _groupPost(
  'private',
  author: _leela,
  private: true,
  html: '<p>Draft energy audit template attached in the group files. Comments by Thursday, please.</p>',
  likes: 5,
  reactions: const {'LIKE': 5},
  replyCount: 2,
  age: const Duration(days: 6),
);

Map<String, Object?> photoPost() => _groupPost(
  'photo',
  author: _ravi,
  html:
      '<p>The control room after the night shift</p><p></p>'
      '<p>Handover done, the alarm panel finally cleared and every BMS point back on the trend log. A good week.</p>',
  images: const ['room.jpg'],
  likes: 14,
  reactions: const {'LIKE': 10, 'INSIGHTFUL': 4},
  replyCount: 3,
  repostCount: 1,
  age: const Duration(days: 30),
);

Map<String, Object?> repostPost() => _groupPost(
  'repost',
  author: _asha,
  html: '<p>Before the audit</p><p></p><p>Worth a read for every site lead on my team.</p>',
  repostOf: {
    'id': 'orig',
    'slug': 'orig',
    'title': 'Three checks we run before every energy audit',
    'kind': 'POST',
    'excerpt':
        'Three checks we run before every energy audit. First the sub-meter readings against the utility bills, '
        'then the kW per tonne of the chiller plant at part load, then the lighting schedules on every floor…',
    'author': _leela,
    'createdAt': fixtureNow.subtract(const Duration(days: 95)).toIso8601String(),
    'images': const ['/uploads/room.jpg'],
  },
  likes: 7,
  reactions: const {'LIKE': 7},
  age: const Duration(days: 90),
);

Map<String, Object?> reactedPost() => _groupPost(
  'reacted',
  author: _kiran,
  html: '<p>Tower B passed its fire NOC inspection this morning. Thank you, every floor warden.</p>',
  likes: 21,
  reactions: const {'CELEBRATE': 12, 'LIKE': 8, 'SUPPORT': 1},
  myReaction: 'CELEBRATE',
  replyCount: 4,
  age: const Duration(days: 2),
);

Map<String, Object?> discussionPost() => _groupPost(
  'discussion',
  author: _tomas,
  kind: 'DISCUSSION',
  title: 'Which CAFM tool do your sites run on?',
  words:
      'We are choosing one for the new block and would like to hear what works for teams of twenty to fifty '
      'technicians, and what you would never buy again…',
  likes: 4,
  reactions: const {'LIKE': 4},
  replyCount: 6,
  age: const Duration(days: 9),
);

Map<String, Object?> heldPost() => _groupPost(
  'held',
  author: _me,
  private: true,
  held: true,
  html: '<p>We are choosing a BMS platform for the new block and would like to hear what works for you.</p>',
  impressions: 0,
  age: const Duration(hours: 2),
);

/// The group's list over [rows]: every author a 3rd-degree stranger but Leela (2nd), the reader themselves.
FakeApi groupCardApi(List<Map<String, Object?>> rows) => groupsApi({
  'GET /forum/threads': (_) => groupsPageJson(rows, limit: 10),
  'GET /network/relations': (call) => {
    'relations': {
      for (final id in (call.query['ids'] as String).split(','))
        id: {
          'state': id == groupsViewerId ? 'SELF' : 'NONE',
          'degree': id == 'u-leela' ? 2 : null,
          'mutualCount': 0,
          'mutuals': const <Object>[],
          'invitationId': null,
          'connections': 0,
        },
    },
  },
  'GET /forum/threads/slug-admin/replies': (_) => groupsPageJson(const [], limit: 10),
  'POST /forum/threads/admin/view': (_) => {'recorded': true},
});

/// The group's list's window on the group, as a group page puts it above its cards.
GroupCardContext groupCardScope({
  bool member = true,
  bool manager = false,
  bool private = false,
  String? offerPin,
  required Widget child,
}) => GroupCardContext(
  groupId: 'g-pune',
  slug: groupCardSlug,
  member: member,
  manager: manager,
  privateGroup: private,
  isAdminAuthor: _admins.contains,
  offerPinPostId: offerPin,
  onPin: (context, post, {required pin}) async {},
  child: child,
);
