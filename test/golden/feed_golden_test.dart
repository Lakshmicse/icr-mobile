@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/feed_styles.dart';
import 'package:icr_mobile/features/feed/widgets/comment_widgets.dart';
import 'package:icr_mobile/features/feed/widgets/reply_widgets.dart';
import 'package:icr_mobile/features/timeline/data/demo_timeline_repository.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_screen.dart';

import '../helpers/fonts.dart';
import '../helpers/li_phone.dart';
import '../helpers/timeline_harness.dart';

/// Home, LinkedIn's timeline, at LinkedIn's reference frame (1080 x 2400 px at 2.625 px per dp, so the files lay over
/// `li/home-00.png` and `li/home-01.png`), and the reply section at the design's frame (`docs/designs/hires/
/// forum-replies.png`). Refresh with `flutter test --update-goldens --tags golden test/golden/feed_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  Future<void> precacheAll(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
  }

  /// Also writes the image to build/screens/, for laying it over a capture.
  Future<void> exportImage(WidgetTester tester, ui.Image image, String name) async {
    await tester.runAsync(() async {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/screens').createSync(recursive: true);
      File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  /// Home at LinkedIn's frame (1080 x 2400 px, a 24 dp status bar), the demo timeline's first screen; and the same
  /// after a scroll down, the bar away and the status bar's shadow under it (`li/home-00.png`, `li/home-01.png`).
  Future<TimelineController> pumpTimeline(WidgetTester tester) async {
    useLinkedInPhone(tester);
    tester.view.padding = const FakeViewPadding(top: LiLook.statusBar * LiLook.refDpr);
    final controller = await startedTimeline(tester, DemoTimelineRepository());
    await tester.pumpWidget(
      timelineApp(
        controller,
        NavSpy().nav,
        RepaintBoundary(
          key: const ValueKey('frame'),
          child: TimelineScreen(viewer: DemoTimelineRepository.me),
        ),
        background: LiLook.canvas,
      ),
    );
    await precacheAll(tester);
    return controller;
  }

  Future<ui.Image> frameShot(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('frame')));
    late ui.Image image;
    await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
    return image;
  }

  testWidgets("Home (the demo timeline) at LinkedIn's frame", (tester) async {
    await pumpTimeline(tester);
    final image = await frameShot(tester);
    await exportImage(tester, image, 'timeline_home_demo');
    await expectLater(image, matchesGoldenFile('goldens/timeline_home_demo.png'));
  });

  testWidgets("Home scrolled down at LinkedIn's frame: the bar away, the status bar's shadow", (tester) async {
    await pumpTimeline(tester);
    // A user's scroll down hides the bar; then the list is set on a whole pixel, as Android draws a scrolled list,
    // so the image lays over a capture without half-pixel edges.
    await tester.drag(find.byKey(const ValueKey('timeline-list')), const Offset(0, -700));
    await tester.pumpAndSettle();
    final list = tester.widget<CustomScrollView>(find.byKey(const ValueKey('timeline-list'))).controller!;
    list.jumpTo((list.offset * LiLook.refDpr).roundToDouble() / LiLook.refDpr);
    await tester.pumpAndSettle();
    await precacheAll(tester);
    final image = await frameShot(tester);
    await exportImage(tester, image, 'timeline_home_scrolled');
    await expectLater(image, matchesGoldenFile('goldens/timeline_home_scrolled.png'));
  });

  testWidgets('comments, drawn as LinkedIn draws them, at 360 × 520', (tester) async {
    tester.view.physicalSize = const Size(1080, 1560);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final now = DateTime(2026, 11, 13, 12);
    FeedReply reply(
      String id,
      String name,
      String headline,
      String photo,
      String body,
      Duration ago, {
      int likes = 0,
    }) => FeedReply(
      id: id,
      author: FeedAuthor(id: id, name: name, headline: headline, photo: FeedPicture.asset(photo)),
      body: body,
      createdAt: now.subtract(ago),
      likes: likes,
    );
    final top = reply(
      'c1',
      'Arvind Swamy',
      'VP Sustainability at Brookfield Properties',
      'assets/images/demo/avatar_arvind.jpg',
      'Niagara framework BACnet/IP telemetry cut vendor lock-in completely across our commercial assets.',
      const Duration(days: 3),
      likes: 9,
    );
    final answers = [
      reply(
        'c2',
        'Priya Nambiar',
        'Head of Facilities at TechCorp',
        'assets/images/demo/avatar_me.jpg',
        'Which supervisor version are you on?',
        const Duration(days: 3),
        likes: 36,
      ),
      reply(
        'c3',
        'Arvind Swamy',
        'VP Sustainability at Brookfield Properties',
        'assets/images/demo/avatar_arvind.jpg',
        'Niagara 4.13, with the analytics pack.',
        const Duration(days: 2),
      ),
    ];
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    Widget tile(FeedReply r, {int replies = 0, String? to, bool follow = false}) => CommentTile(
      reply: r,
      now: now,
      replyCount: replies,
      replyingTo: to,
      onFollow: follow ? () {} : null,
      onLike: () {},
      onReply: () {},
      onMore: () {},
    );
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: Scaffold(
          backgroundColor: Colors.white,
          body: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: const ValueKey('frame'),
              child: ColoredBox(
                color: Colors.white,
                child: SizedBox(
                  width: 360,
                  height: 520,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: CommentDesign.pad),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: CommentSortButton(sort: CommentSort.relevant, onChanged: (_) {}),
                        ),
                        tile(top, replies: 2, follow: true),
                        CommentReplies(
                          children: [
                            tile(answers[0], to: 'Arvind Swamy', follow: true),
                            tile(answers[1], to: 'Priya Nambiar'),
                          ],
                        ),
                        const Spacer(),
                        ReplyBox(
                          look: ReplyLook.home,
                          viewer: const FeedAuthor(
                            id: 'me',
                            name: 'Rahul Mehta',
                            photo: FeedPicture.asset('assets/images/demo/avatar_me.jpg'),
                          ),
                          controller: controller,
                          focusNode: focus,
                          sending: false,
                          hint: 'Add a comment...',
                          onSend: () {},
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await precacheAll(tester);
    await expectLater(find.byKey(const ValueKey('frame')), matchesGoldenFile('goldens/feed_comments.png'));
  });
}
