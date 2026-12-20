// Every way into the groups feature (GROUPS.md §5.4, §5.5, §2.20, §2.22): the drawer's "Groups" row, a `/groups…` page
// of the website (a link, a message's link, a post's place line, Home's "Groups you may like" row, a search hit, the
// search's "Groups" place) and the group notifications. Each goes through the app's own routers (`SiteRoutes`,
// `inAppSiteRoute`, `appSitePage`, `NotificationTarget.parse`, `appNotificationOpeners`) to the groups feature's nav,
// recorded by `GroupsNavSpy`; nothing here talks to an API.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_notifications.dart';
import 'package:icr_mobile/app_screens.dart' show inAppSiteRoute;
import 'package:icr_mobile/app_search.dart' show appSearchEnvironment;
import 'package:icr_mobile/app_site_pages.dart' show appSitePage;
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/links.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/groups_nav.dart';
import 'package:icr_mobile/features/notifications/notification_router.dart';
import 'package:icr_mobile/features/notifications/notification_target.dart';
import 'package:icr_mobile/features/profile/profile_drawer.dart';
import 'package:icr_mobile/features/profile/profile_drawer_data.dart';
import 'package:icr_mobile/features/search/search_models.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/workspaces/role_workspaces.dart';
import 'package:lucide_icons_flutter/lucide_icons_500.dart';
import 'package:provider/provider.dart';

import 'helpers/feed_fixtures.dart' show FakeForum;
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart' show GroupsNavSpy;
import 'live/live.dart' show MemoryTokens;

const _viewer = FeedAuthor(id: 'u1', name: 'Bharat Buyer');

const _member = SessionUser(
  id: 'u1',
  email: 'bharat@icr.test',
  firstName: 'Bharat',
  lastName: 'Buyer',
  role: 'PROFESSIONAL',
);

/// What `GroupsNavSpy` records for the Groups page.
({GroupsTab tab, String? search, bool showInvitations, bool replace}) _groupsCall(
  GroupsTab tab, {
  String? search,
  bool showInvitations = false,
}) => (tab: tab, search: search, showInvitations: showInvitations, replace: false);

/// What it records for a group's page.
({String slug, GroupSummary? seed, GroupLegacyTab? tab, bool replace}) _groupCall(String slug, {GroupLegacyTab? tab}) =>
    (slug: slug, seed: null, tab: tab, replace: false);

void main() {
  setUpAll(loadAppFonts);
  tearDown(() {
    SiteRoutes.resolver = null;
    SiteRoutes.webView = null;
  });

  late GroupsNavSpy spy;

  /// A shell as `app.dart` builds one: a context below the groups' nav (its other providers are not read on these
  /// paths), the site router bound to it, and [body] under it. Answers the shell's context.
  Future<BuildContext> pumpShell(WidgetTester tester, {bool groups = true, Widget body = const SizedBox()}) async {
    spy = GroupsNavSpy();
    late BuildContext shell;
    final app = MaterialApp(
      theme: buildAppTheme(),
      home: Builder(
        builder: (context) {
          shell = context;
          SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: _viewer, shell: context);
          return Scaffold(body: body);
        },
      ),
    );
    await tester.pumpWidget(groups ? Provider<GroupsNav>.value(value: spy.nav, child: app) : app);
    await tester.pump();
    return shell;
  }

  // --- the drawer -------------------------------------------------------------------------------------------------

  group("the drawer's Groups row (decision 59)", () {
    /// The drawer as the signed-in app builds it (the owner's design, with the last block), over a shell.
    Future<void> pumpDrawer(WidgetTester tester, {SessionUser user = _member}) async {
      tester.view.physicalSize = const Size(393 * 2.75, 4400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      spy = GroupsNavSpy();
      final tokens = MemoryTokens()
        ..access = 'access'
        ..refresh = 'refresh';
      final api = ApiClient(tokens: tokens, baseUrl: 'http://api.test/api/v1')..dio.httpClientAdapter = FakeForum({});
      final scaffold = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
              value: AuthController(api: api, tokens: tokens),
            ),
            ChangeNotifierProvider.value(value: ProfileDrawerController.demo()),
            Provider<GroupsNav>.value(value: spy.nav),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Builder(
              builder: (shell) {
                SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: _viewer, shell: shell);
                return Scaffold(
                  key: scaffold,
                  drawer: ProfileDrawer(
                    workspaces: workspacesFor(user, opens: (_) => true),
                    doors: startDoorsFor(user),
                    account: accountMenuFor(user),
                    mentorStatus: user.mentorStatus,
                    onOpenSection: (_, _) {},
                  ),
                  body: const Center(child: Text('the page')),
                );
              },
            ),
          ),
        ),
      );
      scaffold.currentState!.openDrawer();
      await tester.pumpAndSettle();
    }

    testWidgets('it sits after My Forum and before Settings, with the rounded users glyph', (tester) async {
      await pumpDrawer(tester);
      final forum = tester.getRect(find.byKey(const ValueKey('account-forum')));
      final groups = tester.getRect(find.byKey(const ValueKey('account-groups')));
      final settings = tester.getRect(find.byKey(const ValueKey('account-settings')));
      expect(groups.top, closeTo(forum.bottom, 0.01));
      expect(settings.top, closeTo(groups.bottom, 0.01));
      expect(
        find.descendant(of: find.byKey(const ValueKey('account-groups')), matching: find.text('Groups')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('account-groups')),
          matching: find.byIcon(LucideIcons500.usersRound),
        ),
        findsOneWidget,
      );
    });

    testWidgets('one tap: the menu closes and the Groups page opens on My groups, through the site router', (
      tester,
    ) async {
      await pumpDrawer(tester);
      await tester.tap(find.byKey(const ValueKey('account-groups')));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileDrawer), findsNothing, reason: 'the menu closes behind it');
      expect(spy.of('groups'), [_groupsCall(GroupsTab.mine)]);
    });

    testWidgets('staff get it too: the last block is drawn for every signed-in account', (tester) async {
      const staff = SessionUser(
        id: 's1',
        email: 'admin@icr.test',
        firstName: 'Sam',
        lastName: 'Staff',
        role: 'SUPER_ADMIN',
      );
      await pumpDrawer(tester, user: staff);
      expect(find.byKey(const ValueKey('account-groups')), findsOneWidget);
    });
  });

  // --- the website's pages --------------------------------------------------------------------------------------------

  group('a /groups… page opens the groups feature (§5.4)', () {
    /// [path] opened as any link to the website is (`openSitePage`, the site router, `appSitePage`).
    Future<void> follow(WidgetTester tester, BuildContext shell, String path) async {
      await openSitePage(shell, path);
      await tester.pump();
    }

    testWidgets('the Groups page, on the tab the address names', (tester) async {
      final shell = await pumpShell(tester);
      for (final (path, call) in [
        ('/groups', _groupsCall(GroupsTab.mine)),
        ('/groups?tab=mine', _groupsCall(GroupsTab.mine)),
        ('/groups?tab=requested', _groupsCall(GroupsTab.requested)),
        ('/groups?tab=discover', _groupsCall(GroupsTab.discover)),
        ('/groups?tab=invitations', _groupsCall(GroupsTab.mine, showInvitations: true)),
        ('/groups?q=chiller%20plant', _groupsCall(GroupsTab.discover, search: 'chiller plant')),
        ('/groups?tab=discover&q=audits', _groupsCall(GroupsTab.discover, search: 'audits')),
        ('/groups?tab=mine&q=hvac', _groupsCall(GroupsTab.discover, search: 'hvac')),
      ]) {
        spy.calls.clear();
        await follow(tester, shell, path);
        expect(spy.calls, [('groups', call)], reason: path);
      }
    });

    testWidgets("a group's page, and the older ?tab= links over it", (tester) async {
      final shell = await pumpShell(tester);
      for (final (path, call) in [
        ('/groups/pune-site-heads', _groupCall('pune-site-heads')),
        ('/groups/pune-site-heads?tab=posts', _groupCall('pune-site-heads')),
        ('/groups/pune-site-heads?tab=about', _groupCall('pune-site-heads', tab: GroupLegacyTab.about)),
        ('/groups/pune-site-heads?tab=manage', _groupCall('pune-site-heads', tab: GroupLegacyTab.manage)),
        ('/groups/pune-site-heads?tab=members', _groupCall('pune-site-heads', tab: GroupLegacyTab.members)),
      ]) {
        spy.calls.clear();
        await follow(tester, shell, path);
        expect(spy.calls, [('group', call)], reason: path);
      }
    });

    testWidgets('its people page and its Manage page, on the section named', (tester) async {
      final shell = await pumpShell(tester);
      spy.calls.clear();
      await follow(tester, shell, '/groups/pune-site-heads/members');
      expect(spy.calls, [('people', (slug: 'pune-site-heads', list: GroupPeopleList.members))]);
      for (final (path, section) in [
        ('/groups/pune-site-heads/manage', null),
        ('/groups/pune-site-heads/manage?tab=requests', GroupManageSection.requests),
        ('/groups/pune-site-heads/manage?tab=pending', GroupManageSection.pending),
        ('/groups/pune-site-heads/manage?tab=members', GroupManageSection.members),
        ('/groups/pune-site-heads/manage?tab=analytics', GroupManageSection.analytics),
        ('/groups/pune-site-heads/manage?tab=engagement', GroupManageSection.engagement),
        ('/groups/pune-site-heads/manage?tab=unknown', null),
      ]) {
        spy.calls.clear();
        await follow(tester, shell, path);
        expect(spy.calls, [('manage', (slug: 'pune-site-heads', section: section))], reason: path);
      }
    });

    testWidgets('a page under /groups the app does not know, and any /groups page without the shell, is not taken', (
      tester,
    ) async {
      final shell = await pumpShell(tester);
      Uri site(String path) => AppConfig.sitePage(path);
      expect(inAppSiteRoute(site('/groups/pune-site-heads/settings'), viewer: _viewer, shell: shell), isNull);
      for (final path in ['/groups', '/groups/pune-site-heads', '/groups/pune-site-heads/manage']) {
        final uri = site(path);
        expect(appSitePage(uri, uri.path, viewer: _viewer), isNull, reason: '$path without a shell');
        expect(inAppSiteRoute(uri, viewer: _viewer), isNull, reason: '$path: the web view takes it then');
      }
      // A mentoring group session is still the mentoring screen's, matched before any /groups path.
      expect(inAppSiteRoute(site('/mentorship/groups/g1'), viewer: _viewer, shell: shell), isNotNull);
      expect(spy.calls, isEmpty);
    });

    testWidgets("the post's place line, Home's suggested-group row and a link in a message reach the group's page", (
      tester,
    ) async {
      final shell = await pumpShell(tester);
      const place = FeedGroupRef(id: 'g1', slug: 'chiller-plant-operators', name: 'Chiller Plant Operators');
      // The card's " • in <group>" and Home's row both call the timeline's `openPath` with the group's site path.
      await TimelineNav.app().openPath(shell, place.sitePath);
      await tester.pump();
      // A link in a message or a post's words is the whole address.
      await openUrl(shell, AppConfig.sitePage('/groups/net-zero-buildings?tab=about'));
      await tester.pump();
      expect(spy.calls, [
        ('group', _groupCall('chiller-plant-operators')),
        ('group', _groupCall('net-zero-buildings', tab: GroupLegacyTab.about)),
      ]);
    });

    testWidgets("the global search's hit and its Groups place open through the site router", (tester) async {
      final shell = await pumpShell(tester);
      final env = appSearchEnvironment(viewer: _viewer);
      const hit = SearchHit(kind: SearchKind.group, id: 'g1', slug: 'chiller-plant-operators', title: 'Chiller');
      await env.openers[SearchKind.group]!(shell, hit);
      await tester.pump();
      await env.features['groups']!(shell);
      await tester.pump();
      expect(spy.calls, [('group', _groupCall('chiller-plant-operators')), ('groups', _groupsCall(GroupsTab.mine))]);
    });
  });

  // --- notifications ----------------------------------------------------------------------------------------------

  group('a group notification opens its screen (§5.5)', () {
    /// Each notice type the API sends about groups, the page it stores, and what the app opens.
    final notices = <(String, String, String, (String, Object?))>[
      (
        'group_join_request',
        '/groups/pune-site-heads/manage?tab=requests',
        NotificationKinds.groupManage,
        ('manage', (slug: 'pune-site-heads', section: GroupManageSection.requests)),
      ),
      (
        'group_join_decision',
        '/groups/pune-site-heads',
        NotificationKinds.group,
        ('group', _groupCall('pune-site-heads')),
      ),
      (
        'group_invited',
        '/groups?tab=invitations',
        NotificationKinds.groups,
        ('groups', _groupsCall(GroupsTab.mine, showInvitations: true)),
      ),
      (
        'group_invitation_accepted',
        '/groups/pune-site-heads/members',
        NotificationKinds.groupMembers,
        ('people', (slug: 'pune-site-heads', list: GroupPeopleList.members)),
      ),
      (
        'group_role_changed',
        '/groups/pune-site-heads',
        NotificationKinds.group,
        ('group', _groupCall('pune-site-heads')),
      ),
      (
        'group_post_held',
        '/groups/pune-site-heads/manage?tab=pending',
        NotificationKinds.groupManage,
        ('manage', (slug: 'pune-site-heads', section: GroupManageSection.pending)),
      ),
      (
        'group_post_rejected',
        '/groups/pune-site-heads',
        NotificationKinds.group,
        ('group', _groupCall('pune-site-heads')),
      ),
      ('group_welcome', '/groups/pune-site-heads', NotificationKinds.group, ('group', _groupCall('pune-site-heads'))),
      (
        'a group page with ?tab=about',
        '/groups/pune-site-heads?tab=about',
        NotificationKinds.group,
        ('group', _groupCall('pune-site-heads', tab: GroupLegacyTab.about)),
      ),
      (
        'the Groups page on Discover',
        '/groups?tab=discover',
        NotificationKinds.groups,
        ('groups', _groupsCall(GroupsTab.discover)),
      ),
    ];

    test('each page reads back as its kind, with the slug the screens open by', () {
      for (final (type, href, kind, _) in notices) {
        final target = NotificationTarget.parse(href);
        expect(target.kind, kind, reason: type);
        if (kind != NotificationKinds.groups) expect(target.recordId, 'pune-site-heads', reason: type);
      }
      expect(NotificationTarget.parse('/groups/pune-site-heads/manage?tab=pending')['tab'], 'pending');
      expect(NotificationTarget.parse('/groups?tab=invitations')['tab'], 'invitations');
      expect(NotificationTarget.parse('/groups?q=audits')['q'], 'audits');
      // A post released or new in a group links to the post itself, which the forum's kind opens.
      expect(NotificationTarget.parse('/community/night-shift-notes').kind, NotificationKinds.forumThread);
      // Anything else under /groups stays a plain page.
      expect(NotificationTarget.parse('/groups/pune-site-heads/settings').kind, NotificationKinds.path);
      for (final kind in [
        NotificationKinds.group,
        NotificationKinds.groupManage,
        NotificationKinds.groupMembers,
        NotificationKinds.groups,
      ]) {
        expect(NotificationKinds.all, contains(kind));
        expect(appNotificationKinds, contains(kind));
      }
    });

    testWidgets("a tap on each opens the groups feature's screen through the shell, never the web view", (
      tester,
    ) async {
      final shell = await pumpShell(tester);
      final sites = <String>[];
      final router = NotificationRouter(
        openers: appNotificationOpeners(shell: shell, viewer: _viewer),
        openSite: (context, path) async => sites.add(path),
      );
      for (final (type, href, _, call) in notices) {
        spy.calls.clear();
        await router.open(shell, NotificationTarget.parse(href));
        await tester.pump();
        expect(spy.calls, [call], reason: type);
      }
      expect(sites, isEmpty);
    });

    testWidgets('the openers are built without the groups feature in the shell: its nav is read when one opens', (
      tester,
    ) async {
      final shell = await pumpShell(tester, groups: false);
      final openers = appNotificationOpeners(shell: shell, viewer: _viewer);
      expect(openers.keys, containsAll([NotificationKinds.group, NotificationKinds.groups]));
      expect(spy.calls, isEmpty);
    });
  });
}
