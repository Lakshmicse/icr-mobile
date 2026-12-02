@Tags(['golden'])
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/forum/forum_models.dart' show ForumAttachment;
import 'package:icr_mobile/features/timeline/composer/composer_environment.dart';
import 'package:icr_mobile/features/timeline/composer/post_composer.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:provider/provider.dart';

import '../helpers/feed_fixtures.dart';
import '../helpers/fonts.dart';
import '../helpers/li_phone.dart';

/// The post box on LinkedIn's reference phone (1080 x 2400 px at 2.625 px per dp, with Android's 24 dp status bar and
/// 24 dp gesture area), so the empty box lines up pixel for pixel with `li/composer.png` (spec §6.2): the head, the
/// placeholder and the round buttons. The other frames show the box holding things, and its sheets and steps.
/// Refresh with `flutter test --update-goldens --tags golden test/golden/timeline_composer_golden_test.dart`.
///
/// On this test host the words' first line sits 2.2 dp (6 px) lower than on the phone (HOME_TIMELINE.md §6: Roboto's
/// Windows metrics move a paragraph's first ascent); everything else lines up with the capture.
void main() {
  setUpAll(loadAppFonts);
  tearDown(ComposerDrafts.clearAll);

  const frame = ValueKey('frame');
  const demo = 'assets/images/demo';
  // A fixed clock: the schedule's words and the poll's closing time never move with the day the test runs.
  final now = DateTime(2026, 12, 1, 9, 5);

  Future<Uint8List> bytesOf(String name) async => (await rootBundle.load('$demo/$name')).buffer.asUint8List();

  /// The phone, the timeline's scope and an opener; [open] opens the box from the opener's context.
  Future<TimelineController> pump(
    WidgetTester tester, {
    required Future<void> Function(BuildContext context) open,
    bool linkedinPass = true,
  }) async {
    useLinkedInPhone(tester);
    // Android's bars: the 24 dp status bar (63 px) and the 24 dp gesture area under the app.
    tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
    tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
    final api = FakeForum({
      ...timelineQuietRoutes(),
      if (!linkedinPass) 'GET /network/relations': (_) => (404, '{"statusCode":404,"message":"Not found"}'),
      'GET /timeline': (_) => timelinePage(const []),
      'GET /forum/me': (_) => {'reputation': 0, 'level': 'NEW', 'requiresApproval': false, 'canModerate': false},
      'GET /timeline/hashtags': (_) => {
        'following': ['facilitymanagement'],
        'trending': [
          {'tag': 'facilities', 'posts': 9, 'following': false},
        ],
      },
      'GET /forum/scheduled-posts': (_) => [
        {
          ...timelineCard('s1', author: member(timelineViewerId, 'Vivek Vendor'), words: 'Friday walkthrough notes.')
            ..remove('timeline'),
          'bodyHtml': '<p>Friday walkthrough notes.</p>',
          'scheduledFor': DateTime(2026, 12, 4, 9).toUtc().toIso8601String(),
        },
      ],
    });
    final controller = TimelineController(timelineRepositoryOn(api), timers: _IdleTimers(), clock: () => now);
    addTearDown(controller.dispose);
    // The fake forum answers through Dio, which needs real time: a widget test's clock is fake.
    await tester.runAsync(controller.start);
    final env = ComposerEnvironment(
      viewer: const FeedAuthor(id: timelineViewerId, name: 'Vivek Vendor'),
      now: () => now,
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: Provider<ComposerEnvironment>.value(
          value: env,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: TimelineScope(
              controller: controller,
              nav: TimelineNav.app(),
              observeLifecycle: false,
              child: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      key: const ValueKey('open'),
                      onPressed: () => open(context),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> precacheAll(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
  }

  /// The whole phone at the reference density (1080 x 2400 px), so the file can be laid over a capture.
  Future<ui.Image> shot(WidgetTester tester) async {
    // No caret: LinkedIn's capture shows the box between blinks.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    late ui.Image image;
    await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
    return image;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  testWidgets("the empty box, laid over LinkedIn's composer (li/composer.png)", (tester) async {
    await pump(tester, open: (context) => openPostComposer(context));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_empty.png'));
  }, timeout: _limit);

  testWidgets('words with a tagged person and a #topic, three photos (one described), Followers', (tester) async {
    ComposerDrafts.write(
      timelineViewerId,
      ComposerDraft(
        text:
            'Two weeks into the chiller retrofit with @Priya Nambiar and the plant team. Energy use on the '
            'central plant is down a fifth.\n\nNext: the cooling towers. #facilities #energy',
        mentions: const [Mention(id: 'u-priya', name: 'Priya Nambiar')],
        photos: [
          ComposerPhoto(key: 1, name: 'a.jpg', uploadId: 'a.jpg', bytes: await bytesOf('post_rooftop_hvac.jpg')),
          ComposerPhoto(
            key: 2,
            name: 'b.jpg',
            uploadId: 'b.jpg',
            bytes: await bytesOf('post_control_room.jpg'),
            alt: 'The plant room',
          ),
          ComposerPhoto(key: 3, name: 'c.jpg', uploadId: 'c.jpg', bytes: await bytesOf('post_green_tower.jpg')),
        ],
        audience: PostAudience.followers,
        commentScope: CommentScope.connections,
      ),
    );
    await pump(tester, open: (context) => openPostComposer(context));
    await precacheAll(tester);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_filled.png'));
  }, timeout: _limit);

  testWidgets('one photo at its own shape, scheduled; the foot says when', (tester) async {
    ComposerDrafts.write(
      timelineViewerId,
      ComposerDraft(
        text: 'The new lobby opens on Monday.',
        photos: [ComposerPhoto(key: 1, name: 'a.jpg', uploadId: 'a.jpg', bytes: await bytesOf('post_green_tower.jpg'))],
      ),
    );
    await pump(tester, open: (context) => openPostComposer(context));
    await tapKey(tester, 'composer-schedule');
    await tapKey(tester, 'composer-schedule-confirm');
    await precacheAll(tester);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_photo_scheduled.png'));
  }, timeout: _limit);

  testWidgets('a poll card, and the count near the limit', (tester) async {
    ComposerDrafts.write(
      timelineViewerId,
      ComposerDraft(
        text: 'Help me settle a debate. ${'We are choosing a CAFM for twelve sites. ' * 66}',
        poll: const ComposerPoll(question: 'Which CAFM do you run?', options: ['Planon', 'Archibus', 'TRIRIGA']),
      ),
    );
    await pump(tester, open: (context) => openPostComposer(context));
    await tester.drag(find.byKey(const ValueKey('composer-scroll')), const Offset(0, -2000));
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_poll.png'));
  }, timeout: _limit);

  testWidgets('a document strip and a video tile', (tester) async {
    ComposerDrafts.write(
      timelineViewerId,
      const ComposerDraft(
        text: 'The audit checklist we use on every site.',
        document: ComposerDocument(
          name: 'Site audit checklist.pdf',
          size: 1258291,
          attachment: ForumAttachment(uploadId: 'f.pdf', fileName: 'Site audit checklist.pdf', fileSize: 1258291),
        ),
      ),
    );
    await pump(tester, open: (context) => openPostComposer(context));
    final document = await shot(tester);
    await expectLater(document, matchesGoldenFile('goldens/timeline_composer_document.png'));
  }, timeout: _limit);

  testWidgets('a video', (tester) async {
    ComposerDrafts.write(
      timelineViewerId,
      const ComposerDraft(
        text: 'Ninety seconds on the new BMS dashboard.',
        video: ComposerVideo(name: 'bms-walkthrough.mp4', uploadId: 'v.mp4', size: 9000000),
      ),
    );
    await pump(tester, open: (context) => openPostComposer(context));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_video.png'));
  }, timeout: _limit);

  testWidgets('a repost with thoughts: the original boxed under the words, no media buttons', (tester) async {
    final original = FeedPost(
      id: 'orig',
      slug: 'orig',
      author: const FeedAuthor(id: 'u-asha', name: 'Asha Rao', headline: 'Head of Facilities, Meridian Parks'),
      createdAt: now.subtract(const Duration(days: 1)),
      title: 'Chiller upgrade',
      body:
          'We replaced two chillers and cut plant energy by a fifth. The payback came in under three years, and '
          'the plant is quieter too. Here is what we would do differently next time, in order of cost.',
      kind: ThreadKind.post,
      images: const [FeedPicture.asset('$demo/post_rooftop_hvac.jpg')],
    );
    await pump(tester, open: (context) => openPostComposer(context, repostOf: original));
    await tester.enterText(
      find.byKey(const ValueKey('composer-field')),
      'Worth a read for anyone planning a retrofit.',
    );
    await precacheAll(tester);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_repost.png'));
  }, timeout: _limit);

  testWidgets('on portal main: no clock', (tester) async {
    await pump(tester, open: (context) => openPostComposer(context), linkedinPass: false);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_main.png'));
  }, timeout: _limit);

  testWidgets('Post settings', (tester) async {
    await pump(tester, open: (context) => openPostComposer(context));
    await tapKey(tester, 'composer-settings-open');
    await tapKey(tester, 'composer-audience:connections');
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_settings.png'));
  }, timeout: _limit);

  testWidgets('the "+" sheet', (tester) async {
    await pump(tester, open: (context) => openPostComposer(context));
    await tapKey(tester, 'composer-more');
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_more.png'));
  }, timeout: _limit);

  testWidgets('Schedule post, and the Scheduled list', (tester) async {
    await pump(tester, open: (context) => openPostComposer(context));
    await tapKey(tester, 'composer-schedule');
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_schedule.png'));
    await tapKey(tester, 'composer-scheduled-tab');
    await tapKey(tester, 'composer-reschedule:s1');
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_scheduled.png'));
  }, timeout: _limit);

  testWidgets('Create a poll', (tester) async {
    await pump(tester, open: (context) => openPostComposer(context, start: ComposerStart.poll));
    await tester.enterText(find.byKey(const ValueKey('composer-poll-question')), 'Which CAFM do you run?');
    await tester.enterText(find.byKey(const ValueKey('composer-poll-option:0')), 'Planon');
    await tester.enterText(find.byKey(const ValueKey('composer-poll-option:1')), 'Archibus');
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_poll_page.png'));
  }, timeout: _limit);

  testWidgets('leaving with words: Save this post as a draft?', (tester) async {
    await pump(tester, open: (context) => openPostComposer(context));
    await tester.enterText(find.byKey(const ValueKey('composer-field')), 'A thought for later');
    await tester.pumpAndSettle();
    await tapKey(tester, 'composer-close');
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_leave.png'));
  }, timeout: _limit);

  testWidgets('the "#" list under the words', (tester) async {
    await pump(tester, open: (context) => openPostComposer(context));
    await tester.enterText(find.byKey(const ValueKey('composer-field')), 'Notes from the site visit #fac');
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    late ui.Image image;
    await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
    await expectLater(image, matchesGoldenFile('goldens/timeline_composer_hashtags.png'));
  }, timeout: _limit);
}

const _limit = Timeout(Duration(seconds: 90));

/// The controller's 5 s and 60 s clocks never tick in a golden.
class _IdleTimers extends TimelineTimers {
  @override
  Timer periodic(Duration every, void Function() tick) => _Idle();

  @override
  Timer once(Duration after, void Function() fire) => _Idle();
}

class _Idle implements Timer {
  @override
  void cancel() {}

  @override
  bool get isActive => false;

  @override
  int get tick => 0;
}
