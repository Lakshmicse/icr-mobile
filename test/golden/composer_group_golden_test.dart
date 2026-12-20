@Tags(['golden'])
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/groups_nav.dart' show GroupsNav;
import 'package:icr_mobile/features/timeline/composer/post_composer.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:provider/provider.dart';

import '../helpers/feed_fixtures.dart';
import '../helpers/fonts.dart';
import '../helpers/li_phone.dart';
import '../helpers/timeline_harness.dart' show HandTimers;

/// The post box and where a post goes (GROUPS.md §2.21), on LinkedIn's reference phone (1080 x 2400 px at 2.625 px
/// per dp, with Android's 24 dp status bar and gesture area): the box a group page's compose button opens (the group's
/// name in the head, its logo on the reader's photo, the group box's question, the managers' line), and Home's box with
/// the settings sheet on "Post to a group". The sample's own invented groups and pictures.
/// Refresh with `flutter test --update-goldens --tags golden test/golden/composer_group_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);
  tearDown(ComposerDrafts.clearAll);

  const frame = ValueKey('frame');
  final now = DateTime(2026, 12, 1, 9, 5);

  /// Pune Site Heads, with a square logo (a bundled sample picture) so the badge's art shows.
  const pune = FeedGroupRef(
    id: 'demo-pune',
    slug: 'pune-site-heads',
    name: 'Pune Site Heads',
    logo: FeedPicture.asset('assets/images/demo/jobs/logo_green.png'),
  );

  /// The places the sample member may post to: two of their groups (one private), a chapter and two councils.
  final places = _Places(const [
    FeedGroupRef(id: 'demo-chapter-blr', slug: 'bengaluru', name: 'Bengaluru Chapter', kind: FeedGroupKind.chapter),
    FeedGroupRef(
      id: 'demo-council-sust',
      slug: 'sustainability',
      name: 'Sustainability Council',
      kind: FeedGroupKind.council,
    ),
    FeedGroupRef(id: 'demo-council-smart', slug: 'smart', name: 'Smart Buildings Council', kind: FeedGroupKind.council),
    FeedGroupRef(
      id: 'demo-group-4',
      slug: 'facility-heads-bengaluru',
      name: 'Facility Heads Bengaluru',
      isPrivate: true,
    ),
    pune,
  ]);

  /// The phone, the timeline's scope and an opener (the session's places above it); [open] opens the box from it.
  Future<void> pump(WidgetTester tester, {required Future<void> Function(BuildContext context) open}) async {
    useLinkedInPhone(tester);
    tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
    tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
    final api = FakeForum({
      ...timelineQuietRoutes(),
      'GET /timeline': (_) => timelinePage(const []),
      'GET /forum/me': (_) => {'reputation': 0, 'level': 'NEW', 'requiresApproval': false, 'canModerate': false},
    });
    final controller = TimelineController(timelineRepositoryOn(api), timers: HandTimers(), clock: () => now);
    addTearDown(controller.dispose);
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
              child: Provider<PostPlaces>.value(
                value: places,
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
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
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

  testWidgets("a group page's box: the group in the head, its logo on the photo, the question, the managers' line", (
    tester,
  ) async {
    await pump(
      tester,
      open: (context) => openPostComposer(context, place: pune, placeNotice: GroupsNav.heldHint),
    );
    await precacheAll(tester);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_group.png'));
  });

  testWidgets('Post settings on "Post to a group": My groups, My chapters, My councils; the chosen one ticked', (
    tester,
  ) async {
    await pump(tester, open: openPostComposer);
    await tapKey(tester, 'composer-settings-open');
    await tapKey(tester, 'composer-audience:group');
    await tapKey(tester, 'composer-place:demo-pune');
    await tapKey(tester, 'composer-audience:group');
    await expectLater(await shot(tester), matchesGoldenFile('goldens/timeline_composer_places.png'));
  });
}

/// The places as the session would give them, with each member group's logo as the place carries it.
class _Places implements PostPlaces {
  _Places(this.places);

  final List<FeedGroupRef> places;

  @override
  Future<List<FeedGroupRef>> load() async => places;

  @override
  Future<FeedPicture?> logoOf(FeedGroupRef place) async => place.logo;
}
