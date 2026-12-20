@Tags(['golden'])
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/forum/follow_events.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/my_network/follow/my_follow_screen.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';

import '../helpers/fonts.dart';
import '../helpers/li_phone.dart';

/// My Network's Following and followers (NETWORK.md D8) on LinkedIn's reference phone (1080 x 2400 px at 2.625 px per
/// dp, a 24 dp status bar and a 24 dp gesture bar), so the empty Following lies over `li/network/n01-people-i-follow.png`
/// (the toolbar, the picture's size and the sentence; the picture is the groups' own) and the rows and tabs over
/// `n19`/`n20`. The people are fictional (Member Pnn); nothing of the captures' people is used.
/// Refresh with `flutter test --no-pub --update-goldens test/golden/my_follow_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  _golden('Following: the count, Following pills, one unfollowed offering Follow', (tester) async {
    await _pumpPage(tester, _Lists());
    FollowEvents.note('fo-2', follows: false);
    await tester.pumpAndSettle();
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/my_follow_following.png'));
  });

  _golden('Followers: Following for those followed back, Follow for the rest', (tester) async {
    await _pumpPage(tester, _Lists(), followers: true);
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/my_follow_followers.png'));
  });

  _golden('an empty Following: LinkedIn’s sentence under the picture, centred (n01)', (tester) async {
    await _pumpPage(tester, _Lists(following: const []));
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/my_follow_empty.png'));
  });

  _golden('Unfollow asks first', (tester) async {
    await _pumpPage(tester, _Lists());
    await tester.tap(find.byKey(const Key('mn-follow-pill-following-fo-0')));
    await tester.pumpAndSettle();
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/my_follow_unfollow_dialog.png'));
  });

  _golden('a list that could not be read offers Try again', (tester) async {
    await _pumpPage(tester, _Lists(fail: true));
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/my_follow_failed.png'));
  });
}

const _frame = ValueKey('frame');

/// A golden drawn with real shadows (the toolbar's, the dialog's), the flag put back before the test ends.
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

/// The page as the app's home on the reference phone (its status and gesture bars); the frame is the whole app, so
/// a dialog is in the shot.
Future<void> _pumpPage(WidgetTester tester, _Lists lists, {bool followers = false}) async {
  useLinkedInPhone(tester);
  tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
  tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: MyFollowScreen(
          followers: followers,
          repository: lists,
          viewerId: 'u-me',
          viewerFirstName: 'Asha',
          onOpenMember: (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The frame at the reference density (1080 px wide), so the file can be laid over a capture.
Future<ui.Image> _shot(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_frame));
  late ui.Image image;
  await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
  return image;
}

FollowListPerson _person(String id, int n, String? designation, {bool follows = true}) => FollowListPerson(
  id: id,
  firstName: 'Member',
  lastName: 'P${n.toString().padLeft(2, '0')}',
  designation: designation,
  companyName: 'Facility Partners Ltd',
  viewerFollows: follows,
);

final _following = [
  _person(
    'fo-0',
    1,
    'Facilities lead for three campuses: hard services, energy audits and the vendors who keep it running',
  ),
  _person('fo-1', 2, 'Workplace manager'),
  _person('fo-2', 3, null),
  _person('fo-3', 4, 'Energy auditor and sustainability reporting'),
  _person('fo-4', 5, 'Procurement head, soft services'),
  _person('fo-5', 6, 'Maintenance engineer'),
  _person('fo-6', 7, 'Property manager'),
  _person('fo-7', 8, 'Soft services supervisor'),
];

final _followers = [
  _person('fr-0', 21, 'Facility executive'),
  _person('fr-1', 22, 'Corporate real estate strategy and portfolio economics', follows: false),
  _person('fr-2', 23, null, follows: false),
  _person('fr-3', 24, 'Workplace experience lead'),
  _person('fr-4', 25, 'Security operations manager', follows: false),
  _person('fr-5', 26, 'Building services engineer', follows: false),
];

/// The two lists as given (the demo's network for everything else); [fail] refuses both.
class _Lists extends DemoConnectionsRepository {
  _Lists({List<FollowListPerson>? following, List<FollowListPerson>? followers, this.fail = false})
    : _followingRows = following ?? _following,
      _followerRows = followers ?? _followers;

  final List<FollowListPerson> _followingRows;
  final List<FollowListPerson> _followerRows;
  final bool fail;

  PeoplePage<FollowListPerson> _all(List<FollowListPerson> rows) {
    if (fail) throw ApiError('The server is down.', statusCode: 500);
    return PeoplePage(rows: rows, total: rows.length);
  }

  @override
  Future<PeoplePage<FollowListPerson>> myFollowing({bool outsideConnections = true, int page = 1}) async =>
      _all(_followingRows);

  @override
  Future<PeoplePage<FollowListPerson>> myFollowers(String myId, {int page = 1}) async => _all(_followerRows);
}
