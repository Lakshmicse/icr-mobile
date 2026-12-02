@Tags(['golden'])
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/timeline/card/li_post_card.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';

import '../helpers/feed_fixtures.dart';
import '../helpers/fonts.dart';
import '../helpers/li_phone.dart';
import '../helpers/offline_feed.dart';

/// The post card at LinkedIn's reference frame (1080 px wide at 2.625 px per dp), so each golden can be laid over the
/// capture it copies: a person's post with a clamped body and one 1.91:1 photo (home-01's second card, invented
/// words and people), a text-only post with four-digit counts (home-18), the hidden panel (hide-panel.png), and the
/// card's other forms (the line above a post, a repost with words, a wordless repost, a poll, a document, the own
/// post with its impressions). Refresh with
/// `flutter test --update-goldens --tags golden test/golden/timeline_card_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  const frame = ValueKey('frame');

  /// home-01's photo is 1080 x 566 px; the bundle serves a picture of that shape under this name.
  const photoAsset = 'assets/images/demo/li_card_photo_1080x566.png';
  const assets = {
    'author.jpg': 'avatar_nikhil.jpg',
    'actor.jpg': 'avatar_sarah.jpg',
    'photo.png': 'li_card_photo_1080x566.png',
    'tower.jpg': 'post_green_tower.jpg',
    'hvac.jpg': 'post_rooftop_hvac.jpg',
  };

  Map<String, Object?> person(String id, String name, {String? headline, String? photo}) => {
    ...member(id, name, headline: headline),
    'avatarUrl': photo == null ? null : '/uploads/$photo',
  };

  final author = person(
    'u-author',
    'Ravi Shankaran',
    headline: 'Senior Facilities Engineer | Smart Buildings & Energy Management | IoT and BMS integration',
    photo: 'author.jpg',
  );

  late Uint8List photoBytes;

  setUpAll(() async {
    // A 1080 x 566 picture (home-01's photo's shape): a dark navy field with a few lighter blocks.
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 1080, 566), Paint()..color = const Color(0xFF0B1B2A));
    canvas.drawRect(const Rect.fromLTWH(48, 150, 360, 220), Paint()..color = const Color(0xFF1B3A5C));
    canvas.drawRect(const Rect.fromLTWH(600, 60, 260, 440), Paint()..color = const Color(0xFF24476E));
    final image = await recorder.endRecording().toImage(1080, 566);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    photoBytes = png!.buffer.asUint8List();
  });

  Future<TimelineController> controllerWith(WidgetTester tester, List<Map<String, Object?>> cards) async {
    final api = FakeForum({
      ...timelineQuietRoutes(),
      'GET /timeline': (_) => timelinePage(cards),
      'POST /timeline/hides': (_) => {'success': true},
      'POST /timeline/mutes': (_) => {'success': true},
    });
    final controller = TimelineController(
      OfflineTimeline(timelineRepositoryOn(api), assets: assets),
      timers: const _QuietTimers(),
    );
    addTearDown(controller.dispose);
    await tester.runAsync(controller.start);
    return controller;
  }

  Future<void> pumpCards(WidgetTester tester, TimelineController controller, {List<String>? ids}) async {
    useLinkedInPhone(tester);
    final posts = [
      for (final p in controller.posts)
        if (ids == null || ids.contains(p.id)) p,
    ];
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _PhotoBundle({photoAsset: photoBytes}),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: Scaffold(
            backgroundColor: LiLook.canvas,
            body: TimelineScope(
              controller: controller,
              nav: _nav(),
              observeLifecycle: false,
              child: SingleChildScrollView(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: RepaintBoundary(
                    key: frame,
                    child: ColoredBox(
                      color: LiLook.canvas,
                      child: SizedBox(
                        width: liPhoneSize.width,
                        child: Column(
                          children: [
                            for (final p in posts) ...[const SizedBox(height: LiLook.gap), LiPostCard(post: p)],
                            const SizedBox(height: LiLook.gap),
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
    // The degrees beside the names are read in one batch 10 ms after the cards ask.
    await tester.pump(const Duration(milliseconds: 20));
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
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

  final kasun = timelineCard(
    'photo',
    author: author,
    words: '',
    likes: 30,
    reactions: const {'LIKE': 20, 'CELEBRATE': 6, 'LOVE': 4},
    replyCount: 3,
    repostCount: 2,
    images: const ['photo.png'],
    age: const Duration(hours: 20, minutes: 5),
    extra: {
      'postHtml':
          '<p><strong>Introducing our chiller plant handover checklist for site teams</strong></p>'
          '<p>As a facilities engineer, have you ever wondered how your building handovers would go with one shared '
          'list? Which checks do your teams run first, and which do they leave for the last week on site?</p>',
    },
  );

  final textOnly = timelineCard(
    'text',
    author: person('u-text', 'Meera Iyer', headline: 'Head of Workplace Services, India', photo: 'actor.jpg'),
    words: '',
    likes: 1606,
    reactions: const {'LIKE': 1200, 'LOVE': 300, 'INSIGHTFUL': 106},
    replyCount: 64,
    repostCount: 21,
    age: const Duration(days: 2, hours: 1),
    extra: {
      'postHtml':
          '<p>Our last audit in one list:</p><p>- Fire doors propped open</p><p>- Expired extinguisher tags</p>'
          '<p>- Blocked riser rooms</p><p>- Missing permit logs</p>',
    },
  );

  testWidgets("a person's post with a photo, against home-01's second card", (tester) async {
    final controller = await controllerWith(tester, [kasun]);
    await pumpCards(tester, controller);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_card_photo.png'));
  });

  testWidgets('a text-only post with four-digit counts, against home-18', (tester) async {
    final controller = await controllerWith(tester, [textOnly]);
    await pumpCards(tester, controller);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_card_text.png'));
  });

  testWidgets('the hidden panel in the post\'s place, against hide-panel.png', (tester) async {
    final controller = await controllerWith(tester, [textOnly]);
    await tester.runAsync(() => controller.hide(controller.posts.single));
    await pumpCards(tester, controller);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_card_hidden.png'));
  });

  testWidgets('the muted and reported panels', (tester) async {
    final controller = await controllerWith(tester, [
      kasun,
      timelineCard('reported', author: person('u-r', 'Arjun Mehta')),
    ]);
    await tester.runAsync(() => controller.mute(controller.posts.first));
    controller.markReported(controller.posts.last);
    await pumpCards(tester, controller);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_card_panels.png'));
  });

  testWidgets('the line above a post, a repost with words, a poll, a document and two photos', (tester) async {
    final controller = await controllerWith(tester, [
      timelineCard(
        'liked',
        author: person('u-l', 'Kavya Raman', headline: 'Energy Manager at a campus of six towers'),
        words: 'Night-time setpoints saved us 9% on the chillers this quarter. #energy',
        likes: 12,
        reactions: const {'LIKE': 12},
        reason: _reason(
          'NETWORK',
          actor: person('u-a', 'Priya Nambiar', photo: 'actor.jpg'),
          action: 'REACTED',
        ),
        images: const ['tower.jpg', 'hvac.jpg'],
      ),
      timelineCard(
        'repost',
        author: person('u-p', 'Sanjay Kulkarni', headline: 'Procurement Lead'),
        words: 'Worth a read before your next tender.',
        reason: _reason('MUTUAL', followedBy: person('u-f', 'Anita Desai')),
        extra: {
          'repostOf': {
            'id': 'orig',
            'slug': 'orig',
            'title': 'How we cut our tender cycle to three weeks',
            'kind': 'POST',
            'excerpt': 'We moved every clarification into one shared thread and stopped re-issuing the RFQ.',
            'author': person('u-o', 'Deepa Nair', headline: 'Category Manager, Facilities'),
            'createdAt': fixtureNow.subtract(const Duration(days: 3)).toIso8601String(),
          },
        },
      ),
      timelineCard(
        'poll',
        author: person('u-q', 'Rahul Verma', headline: 'Site Head, Pune'),
        words: 'Quick one for the FM crowd.',
        reason: _reason('HASHTAG', topic: 'facilities'),
        extra: {
          'poll': {
            'id': 'poll-1',
            'question': 'Which check do you run first at handover?',
            'totalVotes': 42,
            'options': [
              {'id': 'o1', 'label': 'Fire systems', 'votes': 20},
              {'id': 'o2', 'label': 'HVAC', 'votes': 12},
              {'id': 'o3', 'label': 'Lifts', 'votes': 10},
            ],
            'myOptionId': null,
            'myOptionIds': const <String>[],
            'allowMultiple': false,
            'closesAt': fixtureNow.add(const Duration(days: 6)).toIso8601String(),
            'closed': false,
            'anonymous': false,
            'resultsHidden': false,
          },
        },
      ),
      timelineCard(
        'doc',
        author: person(timelineViewerId, 'Vivek Vendor', headline: 'Hard services and vendor management'),
        words: 'The checklist we use, as a PDF.',
        source: 'OWN',
        extra: {
          'file': {'uploadId': 'b1.pdf', 'fileName': 'audit-checklist.pdf', 'fileSize': 1258291},
          'impressions': 58,
        },
      ),
    ]);
    await pumpCards(tester, controller);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_card_forms.png'));
  });

  testWidgets('a wordless repost: the original under "<name> reposted this"', (tester) async {
    final original = timelineCard(
      'orig2',
      author: person('u-o2', 'Deepa Nair', headline: 'Category Manager, Facilities'),
      words: 'Three things every service contract should say about response times.',
      likes: 5,
      reactions: const {'CELEBRATE': 3, 'LIKE': 2},
      myReaction: 'CELEBRATE',
      replyCount: 1,
    );
    final controller = await controllerWith(tester, [
      timelineCard(
        'wordless',
        author: person('u-w', 'Sanjay Kulkarni'),
        words: '',
        extra: {'postHtml': '', 'original': original},
      ),
    ]);
    await pumpCards(tester, controller);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_card_wordless_repost.png'));
  });
}

Map<String, Object?> _reason(
  String source, {
  Map<String, Object?>? actor,
  String? action,
  Map<String, Object?>? followedBy,
  String? topic,
}) => {
  'source': source,
  'actor': actor,
  'action': action,
  'topic': topic,
  'group': null,
  'inGroup': false,
  'degree': null,
  'mutualCount': 0,
  'reaction': null,
  'followedBy': followedBy,
};

/// Timers that never fire: the goldens need no signals flush and no new-posts check. Relations still gather in a
/// real 10 ms window.
class _QuietTimers extends TimelineTimers {
  const _QuietTimers();

  @override
  Timer periodic(Duration every, void Function() tick) => Timer(const Duration(days: 365), () {});
}

TimelineNav _nav() => TimelineNav(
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

/// The app's assets, and pictures of given shapes under names of their own (a test cannot add a file to the bundle).
class _PhotoBundle extends CachingAssetBundle {
  _PhotoBundle(this.extra);

  final Map<String, Uint8List> extra;

  @override
  Future<ByteData> load(String key) async {
    final bytes = extra[key];
    if (bytes != null) return ByteData.sublistView(bytes);
    return rootBundle.load(key);
  }

  @override
  Future<ui.ImmutableBuffer> loadBuffer(String key) async {
    final bytes = extra[key];
    if (bytes != null) return ui.ImmutableBuffer.fromUint8List(bytes);
    return rootBundle.loadBuffer(key);
  }
}
