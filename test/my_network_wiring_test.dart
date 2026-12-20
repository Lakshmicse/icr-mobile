// My Network wired into the rest of the app (docs/network/NETWORK.md, the wiring's decisions): the website's `/network`
// links and the network notices open My Network's pages (D12, D13), the tab's badge is read again when the tab shows
// and when a notice arrives (D11), the menu's Connections figure is My Network's and opens its Connections (D16), the
// app search finds people through My Network's search with the degree, the shared connections and a Connect pill
// (D3, D5), and Home's timeline, the member page and the search follow a connection changed anywhere (D10).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_network.dart';
import 'package:icr_mobile/app_notifications.dart';
import 'package:icr_mobile/app_screens.dart' show inAppSiteRoute;
import 'package:icr_mobile/app_search.dart' show appSearchEnvironment, personNetworkAction;
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/members/member_profile_controller.dart';
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/connections_repository.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/manage_invitations_screen.dart';
import 'package:icr_mobile/features/network/my_network/connections/my_connections_screen.dart';
import 'package:icr_mobile/features/network/my_network/follow/my_follow_screen.dart';
import 'package:icr_mobile/features/network/my_network/landing/my_network_screen.dart';
import 'package:icr_mobile/features/network/my_network/look/mn_kit.dart' show MnCircleButton, MnCircleKind;
import 'package:icr_mobile/features/network/my_network/my_network_controller.dart';
import 'package:icr_mobile/features/network/my_network/my_network_nav.dart';
import 'package:icr_mobile/features/network/network_events.dart';
import 'package:icr_mobile/features/notifications/notification_target.dart';
import 'package:icr_mobile/features/notifications/unread_counts.dart';
import 'package:icr_mobile/features/profile/profile_drawer.dart';
import 'package:icr_mobile/features/profile/profile_drawer_data.dart';
import 'package:icr_mobile/features/search/feature_catalogue.dart';
import 'package:icr_mobile/features/search/repository_sources.dart' show PeopleSource;
import 'package:icr_mobile/features/search/search_models.dart';
import 'package:icr_mobile/features/search/search_widgets.dart';
import 'package:icr_mobile/features/shell/app_shell.dart';
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:provider/provider.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'helpers/timeline_harness.dart';
import 'live/live.dart' show MemoryTokens;

/// The session's controller over the sample network, counting the two moments the badge is read again.
class _CountingNetwork extends MyNetworkController {
  _CountingNetwork(ConnectionsRepository repository) : super(repository: repository);

  int shown = 0;
  int notices = 0;

  @override
  void tabShown() => shown++;

  @override
  void noteNetworkNotice() => notices++;
}

/// The bell's counts with the test's numbers behind them: a read answers [unread] notifications (and fails while
/// [fails]) and [messageCount] messages.
class _BellSource implements UnreadSource {
  int unread = 0;
  bool fails = false;
  int messageCount = 0;

  @override
  Future<int> notifications() async => fails ? throw StateError('offline') : unread;

  @override
  Future<int> messages() async => messageCount;
}

void main() {
  final viewer = DemoFeedRepository.me;

  // The app's fonts, so a line is as long as on a phone: the menu's place line holds its connections only then (the
  // test font's square glyphs push them past the ellipsis).
  setUpAll(loadAppFonts);
  tearDown(() => MyNetworkController.current = null);

  /// A page with the session's controller above it, its context handed to [onContext].
  Future<void> pumpHost(WidgetTester tester, MyNetworkController network, void Function(BuildContext) onContext) =>
      tester.pumpWidget(
        ChangeNotifierProvider<MyNetworkController>.value(
          value: network,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: Builder(
                builder: (ctx) {
                  onContext(ctx);
                  return const Center(child: Text('the page'));
                },
              ),
            ),
          ),
        ),
      );

  /// A few frames, for pages whose spinners never settle.
  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Lets a toast's four seconds run out, so no timer is left when the test ends.
  Future<void> toastsGone(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
  }

  // --- the website's /network links (D13) ----------------------------------------------------------------------------

  group('the website\'s /network links (D13)', () {
    test('every My Network address is the app\'s own, with or without the host and a trailing slash', () {
      for (final url in [
        '/network',
        'https://icr.org.in/network/',
        '/network?tab=grow',
        '/network?tab=invitations&direction=sent&focus=i1',
        '/network?tab=connections',
        '/network?tab=following&list=followers',
        '/network?tab=manage',
      ]) {
        expect(MyNetworkNav.isMyNetworkUri(Uri.parse(url)), isTrue, reason: url);
        expect(inAppSiteRoute(Uri.parse(url), viewer: viewer), isNotNull, reason: url);
      }
      expect(MyNetworkNav.isMyNetworkUri(Uri.parse('/networking')), isFalse);
    });

    testWidgets('each tab opens its page, with the session\'s controller above it', (tester) async {
      final network = _CountingNetwork(DemoConnectionsRepository());
      addTearDown(network.dispose);
      late BuildContext ctx;
      Future<void> open(String url) async {
        await inAppSiteRoute(Uri.parse(url), viewer: viewer)!(ctx);
      }

      await pumpHost(tester, network, (c) => ctx = c);

      unawaited(open('/network?tab=connections'));
      await frames(tester);
      expect(find.byType(MyConnectionsScreen), findsOneWidget);
      expect(
        Provider.of<MyNetworkController>(tester.element(find.byType(MyConnectionsScreen)), listen: false),
        same(network),
      );
      Navigator.of(ctx).popUntil((r) => r.isFirst);
      await frames(tester);

      unawaited(open('/network?tab=following&list=followers'));
      await frames(tester);
      expect(tester.widget<MyFollowScreen>(find.byType(MyFollowScreen)).followers, isTrue);
      Navigator.of(ctx).popUntil((r) => r.isFirst);
      await frames(tester);

      unawaited(open('/network?tab=invitations&direction=sent&focus=i1'));
      await frames(tester);
      final manager = tester.widget<ManageInvitationsScreen>(find.byType(ManageInvitationsScreen));
      expect(manager.direction, InvitationDirection.sent);
      expect(manager.focusId, 'i1');
      Navigator.of(ctx).popUntil((r) => r.isFirst);
      await frames(tester);

      // Outside the shell (a page mounted alone) the tab's landing is pushed.
      unawaited(open('/network?tab=grow'));
      await frames(tester);
      expect(find.byType(MyNetworkScreen), findsOneWidget);
      Navigator.of(ctx).popUntil((r) => r.isFirst);
      await tester.pumpWidget(const SizedBox());
      await toastsGone(tester);
    });
  });

  // --- notifications (D11, D12) --------------------------------------------------------------------------------------

  group('network notices (D11, D12)', () {
    test('a notice\'s address keeps its tab, its invitation, its direction and its list', () {
      final invitation = NotificationTarget.parse('/network?tab=invitations&direction=sent&focus=i7');
      expect(invitation.kind, NotificationKinds.network);
      expect(invitation['invitationId'], 'i7');
      expect(invitation['direction'], 'sent');
      final followers = NotificationTarget.parse('/network?tab=following&list=followers');
      expect(followers.kind, NotificationKinds.network);
      expect(followers['tab'], 'following');
      expect(followers['list'], 'followers');
    });

    testWidgets(
      'an invitation notice opens the Invitation manager on it; another opens its tab; each reads the badge',
      (tester) async {
        final network = _CountingNetwork(DemoConnectionsRepository());
        addTearDown(network.dispose);
        MyNetworkController.current = network;
        late BuildContext ctx;
        await pumpHost(tester, network, (c) => ctx = c);
        final open = appNotificationOpeners(shell: ctx, viewer: viewer)[NotificationKinds.network]!;

        expect(open(ctx, NotificationTarget.parse('/network?tab=invitations&focus=i1')), isTrue);
        await frames(tester);
        final manager = tester.widget<ManageInvitationsScreen>(find.byType(ManageInvitationsScreen));
        expect(manager.direction, InvitationDirection.received);
        expect(manager.focusId, 'i1');
        expect(network.notices, 1, reason: 'the badge and the invitations are read again');
        Navigator.of(ctx).popUntil((r) => r.isFirst);
        await frames(tester);

        expect(open(ctx, NotificationTarget.parse('/network?tab=connections')), isTrue);
        await frames(tester);
        expect(find.byType(MyConnectionsScreen), findsOneWidget);
        expect(network.notices, 2);
        Navigator.of(ctx).popUntil((r) => r.isFirst);
        await tester.pumpWidget(const SizedBox());
        await toastsGone(tester);
      },
    );
  });

  // --- the badge read again (D11) ------------------------------------------------------------------------------------

  group('the badge is read again (D11)', () {
    testWidgets('each time the My Network tab comes on screen, and not while it stays', (tester) async {
      final network = _CountingNetwork(DemoConnectionsRepository());
      addTearDown(network.dispose);
      late BuildContext home;
      await tester.pumpWidget(
        ChangeNotifierProvider<MyNetworkController>.value(
          value: network,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: AppShell(
              networkBadge: network.badge,
              home: Scaffold(
                body: Builder(
                  builder: (c) {
                    home = c;
                    return const Center(child: Text('the feed'));
                  },
                ),
              ),
              network: const MyNetworkTabHost(
                child: Scaffold(body: Center(child: Text('my network page'))),
              ),
            ),
          ),
        ),
      );
      expect(network.shown, 0, reason: 'not before the tab shows');

      AppShell.goToTab(home, AppTab.network);
      await tester.pumpAndSettle();
      expect(find.text('my network page'), findsOneWidget);
      expect(network.shown, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(network.shown, 1, reason: 'staying on the tab asks nothing more');

      AppShell.goToTab(home, AppTab.home);
      await tester.pumpAndSettle();
      AppShell.goToTab(home, AppTab.network);
      await tester.pumpAndSettle();
      expect(network.shown, 2);
    });

    /// The notice hook over [counts], under the session's [network].
    Future<void> pumpHook(WidgetTester tester, MyNetworkController network, UnreadCounts counts) => tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MyNetworkController>.value(value: network),
          ChangeNotifierProvider<UnreadCounts>.value(value: counts),
        ],
        child: const MaterialApp(home: MyNetworkNoticeHook(child: Text('the shell'))),
      ),
    );

    testWidgets('whenever the bell\'s count moves: up (a notice came) and down (one taken back or read)', (
      tester,
    ) async {
      final network = _CountingNetwork(DemoConnectionsRepository());
      addTearDown(network.dispose);
      final counts = UnreadCounts(_BellSource());
      addTearDown(counts.dispose);
      await pumpHook(tester, network, counts);
      counts.setNotifications(2);
      expect(network.notices, 0, reason: 'the count\'s first answer is where the bell starts, not a new notice');
      counts.setNotifications(3);
      expect(network.notices, 1);
      counts.setNotifications(2);
      expect(
        network.notices,
        2,
        reason: 'an invitation withdrawn by its sender or answered on another device takes its notice back (MN-R1)',
      );
      counts.setNotifications(2);
      expect(network.notices, 2, reason: 'the same count');
      counts.setNotifications(4);
      expect(network.notices, 3);
    });

    testWidgets('not at the counts\' first read, whatever it finds, nor after a read that failed; a rise after it', (
      tester,
    ) async {
      // Signing in with unread notices, with none and no messages (the first read changes no number, so only its being
      // the first answer tells the hook), and offline at first (the messages' count moves before any answer).
      for (final (atStart, offlineFirst) in [(5, false), (0, false), (2, true)]) {
        final network = _CountingNetwork(DemoConnectionsRepository());
        final source = _BellSource()
          ..unread = atStart
          ..fails = offlineFirst
          ..messageCount = offlineFirst ? 1 : 0;
        final counts = UnreadCounts(source);
        await pumpHook(tester, network, counts);
        await counts.refresh();
        if (offlineFirst) {
          expect(counts.hasRead, isFalse, reason: 'a failed read answers nothing (the messages\' count moved)');
          source.fails = false;
          await counts.refresh();
        }
        expect(network.notices, 0, reason: 'the $atStart unread a session starts with are not new');
        await counts.refresh();
        expect(network.notices, 0, reason: 'the same count read again');
        source.unread = atStart + 1;
        await counts.refresh();
        expect(network.notices, 1, reason: 'a notice arrived after the first read (from $atStart)');
        await tester.pumpWidget(const SizedBox());
        counts.dispose();
        network.dispose();
      }
    });

    testWidgets('counts read before the hook came start it where they are', (tester) async {
      final network = _CountingNetwork(DemoConnectionsRepository());
      addTearDown(network.dispose);
      final counts = UnreadCounts(_BellSource())..setNotifications(2);
      addTearDown(counts.dispose);
      await pumpHook(tester, network, counts);
      counts.setNotifications(3);
      expect(network.notices, 1);
    });
  });

  // --- the menu's Connections (D16) ----------------------------------------------------------------------------------

  group('the menu\'s Connections (D16)', () {
    testWidgets('the figure is My Network\'s count, and a tap on it opens Connections; the place opens the profile', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final repository = DemoConnectionsRepository();
      final network = MyNetworkController(repository: repository);
      addTearDown(network.dispose);
      final tokens = MemoryTokens()
        ..access = 'access'
        ..refresh = 'refresh';
      final auth = AuthController(
        api: ApiClient(tokens: tokens, baseUrl: 'http://api.test/api/v1')..dio.httpClientAdapter = FakeForum({}),
        tokens: tokens,
      );
      final scaffold = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: ProfileDrawerController.demo()),
            ChangeNotifierProvider<MyNetworkController>.value(value: network),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              key: scaffold,
              drawer: ProfileDrawer(screens: {'/profile': (_) => const Scaffold(body: Text('my profile screen'))}),
              body: const Center(child: Text('the page')),
            ),
          ),
        ),
      );
      scaffold.currentState!.openDrawer();
      await tester.pumpAndSettle();
      // Before My Network has read its summary, the menu's own figure (the demo's 500+).
      expect(find.text('Bengaluru, Karnataka · 500+ Connections'), findsOneWidget);

      await tester.runAsync(() => network.refreshSummary(force: true));
      await tester.pump();
      final count = network.summary!.connections;
      final words = '$count Connections';
      expect(find.text('Bengaluru, Karnataka · $words'), findsOneWidget);

      // A screen reader is offered the same link as the profile button's second action.
      final button = tester.getSemantics(find.bySemanticsLabel(RegExp('^Open your profile')));
      final actions = [
        for (final id in button.getSemanticsData().customSemanticsActionIds ?? const <int>[])
          CustomSemanticsAction.getAction(id)!.label,
      ];
      expect(actions, ['Open your connections, $words']);

      // The connections' words, where they are drawn.
      final line = find.byKey(const ValueKey('drawer-connections'));
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: line, matching: find.byType(RichText)),
      );
      final text = paragraph.text.toPlainText();
      final start = text.indexOf(words);
      final from = paragraph.getOffsetForCaret(TextPosition(offset: start), Rect.zero);
      final to = paragraph.getOffsetForCaret(TextPosition(offset: start + words.length), Rect.zero);
      await tester.tapAt(paragraph.localToGlobal(Offset((from.dx + to.dx) / 2, paragraph.size.height / 2)));
      await frames(tester);
      expect(find.byType(MyConnectionsScreen), findsOneWidget);
      expect(find.byType(ProfileDrawer), findsNothing, reason: 'the menu closes behind it');
      Navigator.of(tester.element(find.byType(MyConnectionsScreen))).pop();
      await frames(tester);

      scaffold.currentState!.openDrawer();
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(line) + const Offset(12, 6));
      await tester.pumpAndSettle();
      expect(find.text('my profile screen'), findsOneWidget, reason: 'the place is the profile\'s, as before');
      await tester.pumpWidget(const SizedBox());
      await toastsGone(tester);
    });

    test('the menu\'s own reads no longer count followers and following as connections', () {
      const data = ProfileDrawerData(name: 'Member P01', location: 'Pune');
      expect(data.connections, isNull);
      expect(data.locationLine, 'Pune');
    });
  });

  // --- the app search's people (D3, D5) ------------------------------------------------------------------------------

  group('the app search\'s people (D3, D5)', () {
    late DemoConnectionsRepository repository;

    setUp(() => repository = DemoConnectionsRepository());

    Future<MnPersonResult> found(WidgetTester tester, String query, {String? id}) async {
      late PeoplePage<MnPersonResult> page;
      await tester.runAsync(() async => page = await repository.searchPeople(query));
      return page.rows.firstWhere((r) => id == null || r.id == id);
    }

    Future<void> pumpPill(WidgetTester tester, MnPersonResult result) => tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (ctx) => MyNetworkSearchPill(result: result, repository: repository, host: ctx),
            ),
          ),
        ),
      ),
    );

    Finder pill(String id, String word) =>
        find.descendant(of: find.byKey(Key('search.network.$id')), matching: find.text(word));

    Finder toast(String text) => find.descendant(of: find.byKey(const ValueKey('li-toast')), matching: find.text(text));

    testWidgets('Connect asks for a note, sends, and reads Pending; the result remembers it', (tester) async {
      final result = await found(tester, DemoConnectionsRepository.sampleCompany);
      expect(result.relation.state, LinkState.none);
      final id = result.id;
      await pumpPill(tester, result);
      expect(pill(id, 'Connect'), findsOneWidget);
      expect(find.bySemanticsLabel('Invite ${result.person.fullName} to connect'), findsOneWidget);

      await tester.tap(find.byKey(Key('search.network.$id')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('connect.inviteSheet')), findsOneWidget, reason: 'a note first (D5)');
      await tester.tap(find.byKey(const Key('connect.send')));
      await tester.pumpAndSettle();
      expect(repository.calls, contains('invite:$id'));
      expect(pill(id, 'Pending'), findsOneWidget);
      expect(toast('Invitation sent to ${result.person.first}.'), findsOneWidget);

      // Scrolled away and back: the same result says the same.
      await tester.pumpWidget(const SizedBox());
      await pumpPill(tester, result);
      expect(pill(id, 'Pending'), findsOneWidget);
      await toastsGone(tester);
    });

    testWidgets('Pending asks before withdrawing; they invited the reader: Accept; a connection: Message', (
      tester,
    ) async {
      final sent = await found(tester, 'Vikram', id: 'u-vikram');
      expect(sent.relation.state, LinkState.invitedByMe);
      await pumpPill(tester, sent);
      await tester.tap(find.byKey(Key('search.network.${sent.id}')));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw invitation?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('li-dialog-confirm')));
      await tester.pumpAndSettle();
      expect(pill(sent.id, 'Connect'), findsOneWidget);
      expect(toast('Invitation withdrawn.'), findsOneWidget);
      await toastsGone(tester);

      final theirs = await found(tester, 'Kavya', id: 'u-kavya');
      expect(theirs.relation.state, LinkState.invitedMe);
      await pumpPill(tester, theirs);
      // Accept is the invitation card's blue circle, as on My Network's landing and in its Invitation manager.
      expect(
        tester.widget(find.byKey(Key('search.network.${theirs.id}'))),
        isA<MnCircleButton>().having((b) => b.kind, 'kind', MnCircleKind.accept),
      );
      expect(find.bySemanticsLabel("Accept ${theirs.person.fullName}'s invitation"), findsOneWidget);
      await tester.tap(find.byKey(Key('search.network.${theirs.id}')));
      await tester.pumpAndSettle();
      expect(pill(theirs.id, 'Message'), findsOneWidget);
      expect(toast('You and Kavya are now connected.'), findsOneWidget);
      await toastsGone(tester);
    });

    testWidgets('they invited the reader: Ignore before Accept; Ignore answers in place', (tester) async {
      final theirs = await found(tester, 'Kavya', id: 'u-kavya');
      final invitationId = theirs.relation.invitationId!;
      await pumpPill(tester, theirs);
      final ignore = find.byKey(Key('search.network.ignore.${theirs.id}'));
      final accept = find.byKey(Key('search.network.${theirs.id}'));
      expect(ignore, findsOneWidget);
      expect(
        tester.getRect(ignore).right,
        lessThanOrEqualTo(tester.getRect(accept).left),
        reason: 'Ignore, then Accept, as the website\'s search row and the invitations card have them',
      );
      expect(find.bySemanticsLabel("Ignore ${theirs.person.fullName}'s invitation"), findsOneWidget);

      await tester.tap(ignore);
      await tester.pumpAndSettle();
      expect(repository.calls, contains('ignore:$invitationId'));
      expect(toast('Invitation ignored.'), findsOneWidget);
      expect(pill(theirs.id, 'Connect'), findsOneWidget, reason: 'the row may invite them now');
      await toastsGone(tester);
    });

    testWidgets('the two circles take 104 dp and still fit a 320 dp phone with text at 1.3', (tester) async {
      tester.view.physicalSize = const Size(960, 1920);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      // The row as the app's people search builds it.
      late SourcePage results;
      await tester.runAsync(() async => results = await PeopleSource(repository).search('Kavya'));
      final hit = results.hits.firstWhere((h) => h.id == 'u-kavya');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => HitRow(
                hit: hit,
                onTap: () {},
                trailing: MyNetworkSearchPill(
                  result: hit.payload! as MnPersonResult,
                  repository: repository,
                  host: ctx,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: 'nothing overflows');
      final ignore = tester.getRect(find.byKey(Key('search.network.ignore.${hit.id}')));
      final accept = tester.getRect(find.byKey(Key('search.network.${hit.id}')));
      expect(accept.right - ignore.left, 104);
      expect(accept.right, lessThanOrEqualTo(320));
      expect(find.text(hit.title), findsOneWidget, reason: 'the name stays beside them');
    });

    testWidgets('a change made elsewhere moves the pill; a refusal says the API\'s sentence', (tester) async {
      final result = await found(tester, DemoConnectionsRepository.sampleCompany);
      await pumpPill(tester, result);
      NetworkEvents.accepted(result.id);
      await tester.pump();
      expect(pill(result.id, 'Message'), findsOneWidget);
      NetworkEvents.removed(result.id);
      await tester.pump();
      expect(pill(result.id, 'Connect'), findsOneWidget);

      repository
        ..failActions = true
        ..refuseWith = ApiError(
          'Make your profile public before you invite people to connect.',
          statusCode: 403,
          code: 'NETWORK.PROFILE_PRIVATE',
        );
      await tester.tap(find.byKey(Key('search.network.${result.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('connect.send')));
      await tester.pumpAndSettle();
      expect(toast('Make your profile public before you invite people to connect.'), findsOneWidget);
      expect(pill(result.id, 'Connect'), findsOneWidget);
      await toastsGone(tester);
    });

    testWidgets('a person row carries the pill, the degree and the shared connections; other rows do not', (
      tester,
    ) async {
      const person = ConnectionPerson(id: 'u-p01', firstName: 'Member', lastName: 'P01', headline: 'Site Lead');
      const result = MnPersonResult(
        person: person,
        relation: MemberRelation(state: LinkState.none, degree: 2, mutualCount: 1),
      );
      final client = ApiClient(tokens: MemoryTokens(), baseUrl: 'http://api.test/api/v1')
        ..dio.httpClientAdapter = FakeForum({});
      Widget withClient(Widget child) => Provider<ApiClient>.value(
        value: client,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: child),
        ),
      );
      late BuildContext ctx;
      await tester.pumpWidget(
        withClient(
          Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      );
      const hit = SearchHit(
        kind: SearchKind.person,
        id: 'u-p01',
        title: 'Member P01',
        subtitle: 'Site Lead',
        badge: '2nd',
        detail: '1 mutual connection',
        payload: result,
      );
      expect(personNetworkAction(ctx, hit), isA<MyNetworkSearchPill>());
      expect(personNetworkAction(ctx, const SearchHit(kind: SearchKind.person, id: 'x', title: 'X')), isNull);
      expect(appSearchEnvironment(viewer: viewer).rowActions[SearchKind.person], isNotNull);

      await tester.pumpWidget(
        withClient(
          Builder(
            builder: (c) => HitRow(hit: hit, onTap: () {}, trailing: personNetworkAction(c, hit)),
          ),
        ),
      );
      expect(find.text(' · 2nd'), findsOneWidget);
      expect(find.text('Site Lead'), findsOneWidget);
      expect(find.text('1 mutual connection'), findsOneWidget);
      expect(pill('u-p01', 'Connect'), findsOneWidget);
    });

    test('the search\'s places: My Network, its Invitation manager and Connections', () {
      final features = appSearchEnvironment(viewer: viewer).features;
      expect(features.keys, containsAll(['my_network', 'invitations', 'connections']));
      expect(matchFeatures('my network').first.feature.id, 'my_network');
      expect(matchFeatures('invitations').first.feature.id, 'invitations');
      expect(matchFeatures('connections').first.feature.id, 'connections');
    });
  });

  // --- Home's timeline and the member page follow (D10) --------------------------------------------------------------

  group('Home\'s timeline follows a connection changed elsewhere (D10)', () {
    Map<String, Object?> relationJson(String state, {int? degree, int mutualCount = 0, String? invitationId}) => {
      'state': state,
      'degree': degree,
      'mutualCount': mutualCount,
      'mutuals': const <Object>[],
      'invitationId': invitationId,
      'connections': 12,
    };

    late FakeForum api;
    late HandTimers timers;
    late TimelineController controller;

    Future<void> start(WidgetTester tester) async {
      api = FakeForum({
        ...timelineQuietRoutes(),
        'GET /timeline': (_) => timelinePage([timelineCard('t1')]),
        'GET /network/suggestions': (_) => [
          for (var i = 0; i < 4; i++) suggestionJson('p$i', 'Member P0$i', headline: 'Site Lead'),
        ],
        'GET /network/relations': (o) => {
          'relations': {
            for (final id in (o.queryParameters['ids'] as String).split(','))
              id: relationJson(id == timelineViewerId ? 'SELF' : 'NONE', degree: 2, mutualCount: 3),
          },
        },
        'GET /network/relation/m1': (_) => relationJson('NONE', degree: 2, mutualCount: 3),
        'POST /network/invitations': (o) => {
          'outcome': 'SENT',
          'relation': relationJson('INVITED_BY_ME', invitationId: 'inv-${(o.data as Map)['userId']}'),
        },
      });
      timers = HandTimers();
      controller = await startedTimeline(tester, timelineRepositoryOn(api), timers: timers);
    }

    /// Reads [id]'s relation on the real event loop: the batch's window is ticked by hand and its read awaited there
    /// (a read begun in the test's fake time would wait for a pump that never comes).
    Future<void> readRelation(WidgetTester tester, String id) => tester.runAsync(() async {
      final read = controller.loadRelation(id);
      timers.tick(TimelineController.relationWindow);
      await read;
    });

    testWidgets('the people module\'s pills and the degrees move in place', (tester) async {
      await start(tester);
      expect([for (final p in controller.people) p.id], ['p0', 'p1', 'p2', 'p3']);
      await readRelation(tester, 'm1');
      expect(controller.relationOf('m1')?.degree, 2);

      NetworkEvents.invited('p1', invitationId: 'inv-9');
      final p1 = controller.people.firstWhere((p) => p.id == 'p1');
      expect(p1.state, ConnectState.pending);
      expect(p1.invitationId, 'inv-9');

      NetworkEvents.withdrawn('p1', invitationId: 'inv-9');
      expect(controller.people.firstWhere((p) => p.id == 'p1').state, ConnectState.none);

      NetworkEvents.dismissed('p2');
      expect(controller.people.map((p) => p.id), isNot(contains('p2')));

      NetworkEvents.accepted('m1');
      expect(controller.relationOf('m1')?.state, RelationState.connected);
      expect(controller.relationOf('m1')?.degree, 1);
      expect(controller.relationOf('m1')?.mutualCount, 3, reason: 'what was known is kept');

      NetworkEvents.removed('m1');
      expect(controller.relationOf('m1'), isNull, reason: 'forgotten, and read again');
      expect(controller.relationPending('m1'), isTrue);
    });

    testWidgets('its own Connect tells the rest of the app, once, as itself', (tester) async {
      await start(tester);
      final heard = <NetworkChange>[];
      final listening = NetworkEvents.stream.listen(heard.add);
      addTearDown(listening.cancel);

      expect(await tester.runAsync(() => controller.connect('p0')), isNull);
      expect(heard, hasLength(1));
      expect(heard.single.kind, NetworkChangeKind.invited);
      expect(heard.single.userId, 'p0');
      expect(heard.single.invitationId, 'inv-p0');
      expect(heard.single.source, same(controller));
      expect(controller.people.first.state, ConnectState.pending);
    });
  });

  group('the member page follows a connection changed elsewhere (D10)', () {
    const member = MemberProfile(
      id: 'm-p01',
      firstName: 'Member',
      lastName: 'P01',
      profileSlug: 'member-p01',
      signedIn: true,
    );

    test('connected or removed elsewhere, the member is read again; an invitation alone reads nothing', () async {
      final repository = DemoAccountRepository()..members = {member.id: member};
      final page = MemberProfileController(repository, member.id);
      addTearDown(page.dispose);
      await page.load();
      int reads() => repository.calls.where((c) => c == 'member:${member.id}').length;
      expect(reads(), 1);

      NetworkEvents.invited(member.id, invitationId: 'inv-1');
      await Future<void>.delayed(Duration.zero);
      expect(reads(), 1);

      NetworkEvents.accepted(member.id);
      await Future<void>.delayed(Duration.zero);
      expect(reads(), 2);

      NetworkEvents.removed(member.id);
      await Future<void>.delayed(Duration.zero);
      expect(reads(), 3);

      NetworkEvents.accepted('someone-else');
      await Future<void>.delayed(Duration.zero);
      expect(reads(), 3);
    });
  });
}
