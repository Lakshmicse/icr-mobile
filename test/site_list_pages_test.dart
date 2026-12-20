import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart' show inAppSiteRoute;
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/links.dart';
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:icr_mobile/features/mentor_desk/offerings/group_form.dart' show GroupSessionComposer;
import 'package:icr_mobile/features/mentorship_my/group_sessions_screen.dart' show GroupSessionScreen;
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart' show HubPlace, HubTab;
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart' show MyMentoringPage;
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'mentor_offerings_fakes.dart';
import 'mentoring_fakes.dart';

/// The website's own pages that sit where the app's router reads a record's id (the router fix left over from the
/// 15 Dec 2026 fixes): `/events/icr`, `/events/partners` and `/events/mine` are the events board's lists of ICR's
/// events, partners' events and the member's own, which the app's board does not have, so a link to one opens the
/// website's page in the web view, never an event sheet for an event called "mine"; `/mentorship/groups/new` is the
/// website's "Host a group session", the app's own composer, never a group session called "new". An event and a group
/// session still open their own screens.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => mentoringNow = () => offeringsNow);
  tearDown(() {
    mentoringNow = DateTime.now;
    SiteRoutes.resolver = null;
    SiteRoutes.webView = null;
  });

  final viewer = DemoFeedRepository.me;
  SiteRouteOpener? route(String path, {BuildContext? shell}) =>
      inAppSiteRoute(Uri.parse('https://icr.org.in$path'), viewer: viewer, shell: shell);

  /// The app with [api] provided above it, as the signed-in app provides one, and a button that opens [path] as a link
  /// inside the app does (`openSitePage`, through the app's router), then lets the fake API answer.
  Future<List<Uri>> openLink(WidgetTester tester, String path, {required FakeApi api}) async {
    phone(tester, height: 16000);
    final web = <Uri>[];
    SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: viewer);
    SiteRoutes.webView = (ctx, uri) async => web.add(uri);
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: api.client(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: TextButton(onPressed: () => openSitePage(ctx, path), child: const Text('Open the link')),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open the link'));
    // The session to copy, the storefront, then the composer's own reads.
    for (var i = 0; i < 4; i++) {
      await settle(tester);
    }
    return web;
  }

  String fieldText(WidgetTester tester, String key) =>
      tester.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;

  group('the events board’s lists', () {
    testWidgets('are not events: the router leaves them to the web view, with the shell or without it', (tester) async {
      await tester.pumpWidget(const SizedBox());
      final shell = tester.element(find.byType(SizedBox));
      for (final path in [
        '/events/icr',
        '/events/partners',
        '/events/mine',
        '/events/mine/',
        '/events/mine?when=past',
      ]) {
        expect(route(path), isNull, reason: path);
        expect(route(path, shell: shell), isNull, reason: '$path, with the shell');
      }
      for (final path in ['/events/fm-summit', '/events/icr-annual-meet', '/events/mine-safety-day']) {
        expect(route(path), isNotNull, reason: '$path is an event’s page');
      }
    });

    testWidgets('a link inside the app to one opens the website’s page in the web view', (tester) async {
      final api = OfferingsWorld(sessions: []).api();
      final web = await openLink(tester, '/events/mine?when=past', api: api);
      expect(web.map((u) => '${u.path}?${u.query}'), ['/events/mine?when=past']);
      expect(api.calls, isEmpty, reason: 'no event called "mine" was read');
    });
  });

  group('Host a group session (`/mentorship/groups/new`)', () {
    testWidgets('opens the app’s own composer, the storefront read first, never a session called "new"', (
      tester,
    ) async {
      final api = OfferingsWorld(sessions: []).api();
      final web = await openLink(tester, '/mentorship/groups/new', api: api);
      expect(find.byType(GroupSessionComposer), findsOneWidget);
      expect(find.text('Host a Group Session'), findsOneWidget);
      expect(fieldText(tester, 'group-title'), isEmpty);
      expect(api.calls, contains('GET /mentor-services/mine'));
      expect(api.calls.where((c) => c.startsWith('GET /mentorship/group-sessions/new')), isEmpty);
      expect(find.byType(GroupSessionScreen), findsNothing);
      expect(web, isEmpty);
    });

    testWidgets('while the storefront is closed it still opens and says why a seat cannot be priced', (tester) async {
      await openLink(tester, '/mentorship/groups/new', api: OfferingsWorld(sessions: [], accepted: null).api());
      expect(find.byType(GroupSessionComposer), findsOneWidget);
      expect(
        find.text(
          'Accept the seller terms to open your storefront. '
          'Charging for seats needs the same seller terms as the rest of your storefront.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('`?copy=<id>` (the website’s "Run it again") starts from that session, its dates left blank', (
      tester,
    ) async {
      final world = OfferingsWorld(
        sessions: [
          hostedJson(
            'grp-past',
            title: 'Reading an SLA',
            status: 'COMPLETED',
            at: offeringsNow.subtract(const Duration(days: 12)),
          ),
        ],
      );
      final api = world.api();
      await openLink(tester, '/mentorship/groups/new?copy=grp-past', api: api);
      expect(find.byType(GroupSessionComposer), findsOneWidget);
      expect(fieldText(tester, 'group-title'), 'Reading an SLA');
      expect(
        find.byKey(const ValueKey('date-undated-0')),
        findsOneWidget,
        reason: 'the day is copied without its date',
      );
      expect(api.calls, contains('GET /mentorship/group-sessions/grp-past'));
    });

    testWidgets('a session to copy that cannot be read says the API’s sentence and opens nothing', (tester) async {
      final api = OfferingsWorld(sessions: []).api(
        extra: {'GET /mentorship/group-sessions/grp-gone': (_) => refuse('This session was removed.', status: 404)},
      );
      await openLink(tester, '/mentorship/groups/new?copy=grp-gone', api: api);
      expect(find.text('This session was removed.'), findsOneWidget);
      expect(find.byType(GroupSessionComposer), findsNothing);
    });

    testWidgets('a session saved there says so and opens its own page, as the website’s composer does (review, 18 Dec '
        '2026)', (tester) async {
      final world = OfferingsWorld(sessions: []);
      // No cover on the page it opens: a picture would need the image cache's folder, which a test has none of.
      final api = world.api(
        extra: {
          'GET /mentorship/group-sessions/newg-1': (_) => {...world.sessions.last, 'coverUrl': null},
        },
      );
      await openLink(tester, '/mentorship/groups/new', api: api);
      await typeKey(tester, 'group-title', 'From site to portfolio: an open clinic');
      await tapKey(tester, 'cal-2026-10-27');
      await submit(tester, 'Save as Draft');
      for (var i = 0; i < 3; i++) {
        await settle(tester);
      }
      expect(api.count('POST /mentorship/group-sessions'), 1);
      expect(find.byType(GroupSessionComposer), findsNothing, reason: 'the composer closed');
      expect(find.text('Saved.'), findsOneWidget);
      expect(tester.widget<GroupSessionScreen>(find.byType(GroupSessionScreen)).id, 'newg-1');
      expect(api.calls, contains('GET /mentorship/group-sessions/newg-1'));
    });

    testWidgets('separate sessions saved there say so and open My Mentoring’s group sessions, where they are listed', (
      tester,
    ) async {
      final world = OfferingsWorld(sessions: []);
      final api = world.api();
      await openLink(tester, '/mentorship/groups/new', api: api);
      await typeKey(tester, 'group-title', 'Thursday office hours');
      await tapKey(tester, 'cal-2026-10-29');
      await tapKey(tester, 'cal-2026-11-05');
      await tapKey(tester, 'registration-separate');
      await submit(tester, 'Save 2 Drafts');
      for (var i = 0; i < 3; i++) {
        await settle(tester);
      }
      expect(world.batched, hasLength(2));
      expect(find.byType(GroupSessionComposer), findsNothing);
      expect(find.text('Saved.'), findsOneWidget);
      expect(find.byType(GroupSessionScreen), findsNothing, reason: 'two sessions: no one page is theirs');
      expect(
        tester.widget<MyMentoringPage>(find.byType(MyMentoringPage)).place,
        const HubPlace(tab: HubTab.services, section: 'groups'),
      );
      // What My Mentoring opened reads on; take it all down so nothing is left running.
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    });

    testWidgets('closing the composer without saving opens nothing and says nothing', (tester) async {
      final api = OfferingsWorld(sessions: []).api();
      await openLink(tester, '/mentorship/groups/new', api: api);
      expect(find.byType(GroupSessionComposer), findsOneWidget);
      Navigator.of(tester.element(find.byType(GroupSessionComposer))).pop();
      await settle(tester);
      expect(find.byType(GroupSessionComposer), findsNothing);
      expect(find.text('Saved.'), findsNothing);
      expect(find.byType(GroupSessionScreen), findsNothing);
      expect(find.byType(MyMentoringPage), findsNothing);
      expect(find.text('Open the link'), findsOneWidget, reason: 'back where the link was');
    });

    testWidgets('a group session’s own page still opens that session', (tester) async {
      // No cover: a picture would need the image cache's folder, which a test has none of.
      final api = OfferingsWorld(
        sessions: [
          {...hostedJson('grp-clinic'), 'coverUrl': null},
        ],
      ).api();
      await openLink(tester, '/mentorship/groups/grp-clinic', api: api);
      expect(find.byType(GroupSessionComposer), findsNothing);
      expect(tester.widget<GroupSessionScreen>(find.byType(GroupSessionScreen)).id, 'grp-clinic');
      expect(api.calls, contains('GET /mentorship/group-sessions/grp-clinic'));
    });
  });
}
