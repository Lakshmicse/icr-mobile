@Tags(['golden'])
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/group_tips_store.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_scope.dart';
import 'package:icr_mobile/features/groups/page/about_screen.dart';
import 'package:icr_mobile/features/groups/page/group_more_sheet.dart';
import 'package:icr_mobile/features/groups/page/group_page_screen.dart';
import 'package:icr_mobile/features/groups/page/group_search_screen.dart';
import 'package:icr_mobile/features/groups/page/welcome_note_screen.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';

import '../helpers/account_harness.dart';
import '../helpers/fonts.dart';
import '../helpers/groups_harness.dart';
import '../helpers/li_phone.dart';
import '../helpers/timeline_harness.dart' show NavSpy;

/// A group's page, About, its search, the welcome note screen and the page's sheets (GROUPS.md §2.2, §2.7-§2.10.2)
/// on LinkedIn's reference phone (1080 x 2400 px at 2.625 px per dp, a 24 dp status bar and a 24 dp gesture bar), so
/// each lies over the group capture it was built to: `g05`/`g14` (a public group from outside), `g09-feed-*` (the
/// same scrolled), `g15-group3`/`-2` (a private group from outside), `m03` (a member), `m12-*` (a member's feed),
/// `g06`/`m04` (the more sheets), `g07`/`g08` (About), `g11` (the group search), `m01`/`m02` (the welcome note) and
/// `m03`'s welcome card. The groups are the API's samples (`test/fixtures/groups/`) with no pictures (ICR's default
/// art); nothing of the captures' people or groups is used.
///
/// The goldens that show a post (`group_public_outsider`, `group_public_outsider_scrolled`, `group_member`,
/// `group_member_feed`, `group_manager`, `group_staff`, `group_search_results`) are made by the integration step once
/// the card's group look is in (settlement S4). Refresh the others with
/// `flutter test --update-goldens --tags golden test/golden/group_page_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  // --- a private group from outside (no posts) -------------------------------------------------------------------

  _golden('a private group from outside: Activity, About, highlights, admins (g15-group3)', (tester) async {
    await _pumpPage(tester, _fh, _outsiderPrivate());
    await _expectShot(tester, 'group_private_outsider.png');
  });

  _golden('a private group from outside, scrolled: admins, suggestions and the guest footer (g15-group3-2)', (
    tester,
  ) async {
    await _pumpPage(tester, _fh, _outsiderPrivate());
    await _scrollTo(tester, 700);
    await _expectShot(tester, 'group_private_outsider_scrolled.png');
  });

  _golden('a private group the reader asked to join: Requested and the waiting line', (tester) async {
    await _pumpPage(tester, _fh, {
      ..._outsiderPrivate(),
      'GET /groups/$_fh': (_) => _offline(groupsMap('group-requested-private.json')),
    });
    await _expectShot(tester, 'group_requested_private.png');
  });

  _golden('a private group the reader is invited to: Accept, Ignore and the waiting lines', (tester) async {
    await _pumpPage(tester, _fh, {
      ..._outsiderPrivate(),
      'GET /groups/$_fh': (_) => _invitedPrivate(),
      'GET /groups/invitations': (_) => _invitationNeedingApproval(),
    });
    await _expectShot(tester, 'group_invited_private.png');
  });

  // --- the pages that show posts (made by the integration step, S4) --------------------------------------------

  _golden('a public group from outside (g05)', (tester) async {
    await _pumpPage(tester, _pune, _outsiderPublic());
    await _expectShot(tester, 'group_public_outsider.png');
  });

  _golden('a public group from outside, scrolled: the pinned pills and the guest footer (g09-feed-2)', (tester) async {
    await _pumpPage(tester, _pune, _outsiderPublic());
    await _scrollTo(tester, 560);
    await _expectShot(tester, 'group_public_outsider_scrolled.png');
  });

  _golden('a member of a public group (m03)', (tester) async {
    await _pumpPage(tester, _pune, _memberPublic());
    await _expectShot(tester, 'group_member.png');
  });

  _golden("a member's feed, scrolled: the pinned pills, the compose button gone (m12-member-feed-2)", (tester) async {
    await _pumpPage(tester, _pune, {..._memberPublic(), 'GET /forum/threads': (_) => _longFeed()});
    await _dragUp(tester, 520);
    await _expectShot(tester, 'group_member_feed.png');
  });

  _golden('a manager: Manage, the waiting rows, the setup tips, the posts', (tester) async {
    await _pumpPage(tester, _fh, _managerPrivate(posts: true));
    await _expectShot(tester, 'group_manager.png');
  });

  _golden('ICR staff who are not members: Join, the members row, the posts', (tester) async {
    await _pumpPage(tester, _fh, {
      ..._managerPrivate(posts: true),
      'GET /groups/$_fh': (_) => _offline(groupsMap('group-staff-private.json')),
    }, viewerId: groupsPersonas['superadmin@icr.test']);
    await _expectShot(tester, 'group_staff.png');
  });

  // --- not found -------------------------------------------------------------------------------------------------

  _golden('a group that cannot be found', (tester) async {
    await _pumpPage(tester, 'no-such-group-000000', {
      'GET /groups/no-such-group-000000': (_) => ApiReply(404, groupsFixture('group-not-found-404.json')),
    });
    await _expectShot(tester, 'group_not_found.png');
  });

  // --- About (g07, g08) ----------------------------------------------------------------------------------------------

  _golden('About this group: description, details and Activity (g07-about)', (tester) async {
    await _pumpAbout(tester);
    await _expectShot(tester, 'group_about.png');
  });

  _golden('About this group at its end: rules, posts approval and the admins (g08-about-end)', (tester) async {
    await _pumpAbout(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    await _expectShot(tester, 'group_about_end.png');
  });

  // --- the group search (g11) ------------------------------------------------------------------------------------

  _golden('the group search before a search (g11-group-search)', (tester) async {
    await _pumpScreen(tester, _memberPublic(), (group) => GroupSearchScreen(group: group), slug: _pune);
    await _expectShot(tester, 'group_search.png');
  });

  _golden('the group search with results', (tester) async {
    await _pumpScreen(
      tester,
      {..._memberPublic(), 'GET /forum/threads': (_) => _offline(groupsMap('forum-threads-group-search.json'))},
      (group) => GroupSearchScreen(group: group),
      slug: _pune,
    );
    await tester.enterText(find.byKey(const ValueKey('group-search-input')), 'chiller');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await _settle(tester);
    await _expectShot(tester, 'group_search_results.png');
  });

  // --- the welcome note (m01, m02; m03's card) ------------------------------------------------------------------

  _golden('the welcome note screen (m02-welcome-end)', (tester) async {
    await _pumpScreen(
      tester,
      _memberPublic(),
      (group) => GroupWelcomeScreen(
        group: group,
        welcome: GroupWelcome(note: _note, receivedAt: _now.subtract(const Duration(days: 2))),
      ),
      slug: _pune,
    );
    await _expectShot(tester, 'group_welcome.png');
  });

  _golden("a member's page with the welcome card (m03-member-top)", (tester) async {
    await _pumpPage(tester, _pune, _memberPublic(posts: false), tips: _welcomeStored());
    await _expectShot(tester, 'group_welcome_card.png');
  });

  // --- the sheets (g06, m04) -------------------------------------------------------------------------------------

  _golden("a member's more sheet (m04-member-more)", (tester) async {
    final scene = await _pumpPage(tester, _pune, _memberPublic(posts: false), tips: _welcomeDismissed());
    await _open(tester, (context) => showGroupMoreSheet(context, scene.group(_pune)));
    await _expectShot(tester, 'group_more_member.png');
  });

  _golden("an owner's or manager's more sheet", (tester) async {
    final scene = await _pumpPage(tester, _fh, _managerPrivate(posts: false));
    await _open(tester, (context) => showGroupMoreSheet(context, scene.group(_fh)));
    await _expectShot(tester, 'group_more_manager.png');
  });

  _golden("an outsider's more sheet (g06-group-more)", (tester) async {
    final scene = await _pumpPage(tester, _pune, {..._outsiderPublic(), 'GET /forum/threads': (_) => _noPosts()});
    await _open(tester, (context) => showGroupMoreSheet(context, scene.group(_pune)));
    await _expectShot(tester, 'group_more_outsider.png');
  });

  _golden('the Active Group badge sheet, not earned yet (a manager)', (tester) async {
    final scene = await _pumpPage(tester, _fh, _managerPrivate(posts: false));
    await _open(tester, (context) => showGroupBadgeSheet(context, scene.group(_fh)));
    await _expectShot(tester, 'group_badge_sheet.png');
  });
}

// --- the samples ------------------------------------------------------------------------------------------------------

const _fh = facilityHeadsSlug;
const _pune = puneSlug;

/// The moment the controller's clock reads (the welcome note's age).
final _now = DateTime.utc(2026, 12, 4, 6);

const _note =
    'Welcome to Pune Site Heads! Introduce yourself: which sites you look after, and one thing you would like help '
    'with this month.\n\nPlease read the rules before your first post.';

/// A sample with every person's photo taken out (a test has no network to fetch one: ICR's ghost or initials).
Map<String, dynamic> _offline(Map<String, dynamic> json) {
  Object? strip(Object? value) {
    if (value is Map) {
      return {for (final e in value.entries) e.key as String: e.key == 'avatarUrl' ? null : strip(e.value)};
    }
    if (value is List) return [for (final v in value) strip(v)];
    return value;
  }

  return (strip(json) as Map).cast<String, dynamic>();
}

Map<String, Object?> _noPosts() => groupsPageJson(const [], limit: 10);

/// Pune's three posts and a copy of each under a new id (not pinned), so a member's page is long enough to scroll its
/// pills under the toolbar, as m12-member-feed-2's long feed does: with three posts the page ends before they pin.
Map<String, Object?> _longFeed() {
  final page = _offline(groupsMap('forum-threads-group-public-owner.json'));
  final rows = [for (final row in page['data'] as List) (row as Map).cast<String, dynamic>()];
  final copies = [
    for (final row in rows) {...row, 'id': '${row['id']}-2', 'slug': '${row['slug']}-2', 'groupPinned': false},
  ];
  return {
    ...page,
    'data': [...rows, ...copies],
    'meta': {...(page['meta'] as Map).cast<String, dynamic>(), 'total': rows.length * 2},
  };
}

/// Facility Heads seen from outside: the glance with four newcomers (LinkedIn's g15 draws Activity) and its three
/// highlights, two connections in it, the suggestions without it.
Map<String, ApiHandler> _outsiderPrivate() => {
  'GET /groups/$_fh': (_) => {
    ..._offline(groupsMap('group-outsider-private.json')),
    'connections': {
      'count': 2,
      'people': [
        groupPersonJson('cmuwohhe7000gmyasu76joi1p', 'Vivek Vendor', company: 'E2E Test Vendor Co'),
        groupPersonJson('cmuwohhij000hmyas5lcsccm4', 'Bhavna Buyer'),
      ],
    },
  },
  'GET /groups/$_fh/glance': (_) => {...groupsMap('glance-outsider-private.json'), 'newMembers': 4},
  'GET /groups/suggestions': (_) => groupsFixture('suggestions.json'),
};

/// Facility Heads for a reader it invited (`written/group-invited-private.json`).
Map<String, dynamic> _invitedPrivate() => _offline(groupsWritten('group-invited-private.json') as Map<String, dynamic>);

/// The invitation to Facility Heads, one that sends a request the managers decide (`needsApproval`).
List<Object?> _invitationNeedingApproval() => [
  {...(groupsWritten('invitations-two.json') as List).first as Map<String, dynamic>, 'needsApproval': true},
];

/// Pune seen from outside: its three posts, the pinned one first.
Map<String, ApiHandler> _outsiderPublic() => {
  'GET /groups/$_pune': (_) => _offline(groupsMap('group-outsider-public.json')),
  'GET /forum/threads': (_) => _offline(groupsMap('forum-threads-group-public-owner.json')),
};

/// Pune for a member: its posts (or none), its first members' faces.
Map<String, ApiHandler> _memberPublic({bool posts = true}) => {
  'GET /groups/$_pune': (_) => _offline(groupsMap('group-member-public.json')),
  'GET /forum/threads': (_) => posts ? _offline(groupsMap('forum-threads-group-public-owner.json')) : _noPosts(),
  'GET /groups/$_pune/members': (_) => _offline(groupsMap('members.json')),
};

/// Facility Heads for a manager: a request waiting, its posts (or none), its members' faces.
Map<String, ApiHandler> _managerPrivate({required bool posts}) => {
  'GET /groups/$_fh': (_) => _offline(groupsMap('group-manager-private.json')),
  'GET /forum/threads': (_) => posts ? _offline(groupsMap('forum-threads-group.json')) : _noPosts(),
  'GET /groups/$_fh/members': (_) => _offline(groupsMap('members.json')),
};

/// The phone holds Pune's welcome note, received two days ago.
GroupTipsStore _welcomeStored() => MemoryGroupTipsStore(
  GroupTips(
    bySlug: {
      _pune: GroupTipState(
        welcome: GroupWelcome(note: _note, receivedAt: _now.subtract(const Duration(days: 2))),
        welcomeChecked: true,
      ),
    },
  ),
);

/// The phone looked for Pune's welcome note and found none.
GroupTipsStore _welcomeDismissed() =>
    MemoryGroupTipsStore(const GroupTips(bySlug: {_pune: GroupTipState(welcomeChecked: true)}));

// --- the frame ----------------------------------------------------------------------------------------------------------

const _frame = ValueKey('frame');

/// A golden drawn with real shadows (flutter_test draws every shadow hard-edged unless told otherwise), the flag put
/// back before the test ends, as the framework checks.
void _golden(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

/// The capture's frame: its status bar and gesture bar are the view's padding (63 px each).
void _phone(WidgetTester tester) {
  useLinkedInPhone(tester);
  tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
  tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
}

class _Scene {
  _Scene(this.groups, this.timeline);

  final GroupsController groups;
  final TimelineController timeline;
  late BuildContext context;

  GroupDetail group(String slug) => groups.viewOf(slug).group!;
}

/// [page] as the app's home on the reference phone, inside the groups' and the timeline's scopes as the app gives
/// them, over a fake API answering [routes]; the frame takes the whole app, so a sheet or a toast is in the shot.
Future<_Scene> _pumpWidget(
  WidgetTester tester,
  Map<String, ApiHandler> routes,
  Widget Function(_Scene scene) page, {
  GroupTipsStore? tips,
  String? viewerId = groupsViewerId,
  Future<void> Function(_Scene scene)? prepare,
}) async {
  _phone(tester);
  final api = groupsApi(routes);
  final timeline = groupsTimelineController(api, viewerId: viewerId);
  final groups = groupsControllerOn(api, timeline: timeline, tips: tips, viewerId: viewerId, clock: () => _now);
  final scene = _Scene(groups, timeline);
  if (prepare != null) await tester.runAsync(() => prepare(scene));
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: GroupsScope(
          groups: groups,
          nav: GroupsNavSpy().nav,
          places: GroupPostPlaces(groups),
          child: TimelineScope(
            controller: timeline,
            nav: NavSpy().nav,
            observeLifecycle: false,
            child: Builder(
              builder: (context) {
                scene.context = context;
                return page(scene);
              },
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
  return scene;
}

/// A group's page for [slug].
Future<_Scene> _pumpPage(
  WidgetTester tester,
  String slug,
  Map<String, ApiHandler> routes, {
  GroupTipsStore? tips,
  String? viewerId = groupsViewerId,
}) => _pumpWidget(
  tester,
  routes,
  (_) => GroupPageScreen(slug: slug),
  tips: tips,
  viewerId: viewerId,
);

/// A screen drawn for [slug] as read from [routes] (About, the search, the welcome note).
Future<_Scene> _pumpScreen(
  WidgetTester tester,
  Map<String, ApiHandler> routes,
  Widget Function(GroupDetail group) screen, {
  required String slug,
}) =>
    _pumpWidget(tester, routes, (scene) => screen(scene.group(slug)), prepare: (scene) => scene.groups.loadGroup(slug));

/// About for Facility Heads as its owner reads it: rules, posts reviewed, topics, a place, four newcomers.
Future<_Scene> _pumpAbout(WidgetTester tester) => _pumpScreen(
  tester,
  {
    'GET /groups/$_fh': (_) => {
      ..._offline(groupsMap('group-owner-private.json')),
      'createdAt': '2026-11-03T06:49:47.794Z',
    },
    'GET /groups/$_fh/glance': (_) => {...groupsMap('glance-member.json'), 'newMembers': 4},
  },
  (group) => GroupAboutScreen(group: group),
  slug: _fh,
);

/// Lets the fake API's answers arrive, then draws until nothing moves.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }
}

/// Opens a sheet from the page's context and lets it settle.
Future<void> _open(WidgetTester tester, Future<void> Function(BuildContext context) open) async {
  final context = tester.element(find.byKey(const ValueKey('group-page')));
  unawaited(open(context));
  await tester.pumpAndSettle();
}

/// Scrolls the page's list to [offset] dp (no fling, the compose button left as it is).
Future<void> _scrollTo(WidgetTester tester, double offset) async {
  final scrollable = tester.state<ScrollableState>(
    find.descendant(of: find.byKey(const ValueKey('group-feed-scroll')), matching: find.byType(Scrollable)).first,
  );
  scrollable.position.jumpTo(offset);
  await _settle(tester);
}

/// Drags the page's list up by [distance] dp, as a reader does (the compose button hides).
Future<void> _dragUp(WidgetTester tester, double distance) async {
  await tester.drag(find.byKey(const ValueKey('group-feed-scroll')), const Offset(0, -40));
  await tester.pumpAndSettle();
  await _scrollTo(tester, distance);
}

/// The frame at the reference density (1080 px wide), so the file can be laid over a capture.
Future<void> _expectShot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_frame));
  late ui.Image image;
  await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
  await expectLater(image, matchesGoldenFile('goldens/$name'));
}
