import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/members/follow_lists_screen.dart';
import 'package:icr_mobile/features/account/members/member_profile_screen.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';

import 'helpers/account_harness.dart' show usePhone;
import 'helpers/fonts.dart';

/// A member's followers and whom they follow (COMM-20): the counts on the page open "Network" on the tapped tab.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  final asha = MemberProfile(
    id: 'm-asha',
    firstName: 'Asha',
    lastName: 'Verma',
    memberSince: '2026-03-02T00:00:00.000Z',
    follow: const FollowState(followers: 41, following: 12, viewerFollows: false),
    signedIn: true,
  );

  late DemoConnectionsRepository network;
  late DemoAccountRepository accounts;
  late List<String> log;

  setUp(() {
    network = DemoConnectionsRepository();
    accounts = DemoAccountRepository()
      ..members = {asha.id: asha}
      ..posts = {asha.id: const []};
    log = [];
  });

  Future<void> pumpPage(WidgetTester tester) async {
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MemberProfileScreen(
          userId: asha.id,
          repository: accounts,
          connections: network,
          readerId: 'u-reader',
          onOpenMember: (id) => log.add('member:$id'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpLists(
    WidgetTester tester, {
    FollowListKind initial = FollowListKind.followers,
    String? viewerId,
    bool signedIn = true,
  }) async {
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: FollowListsScreen(
          key: UniqueKey(),
          memberId: 'm-asha',
          followers: 41,
          following: 12,
          initial: initial,
          repository: network,
          viewerId: viewerId,
          signedIn: signedIn,
          onOpenMember: (id) => log.add('member:$id'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder key(String k) => find.byKey(Key(k));

  group('from the member page', () {
    testWidgets('"41 followers" opens Network on Followers (41), and the page is read again on the way back', (
      tester,
    ) async {
      await pumpPage(tester);
      await tester.tapOnText(find.textRange.ofSubstring('41 followers'));
      await tester.pumpAndSettle();
      expect(find.byType(FollowListsScreen), findsOneWidget);
      expect(find.text('Network'), findsOneWidget);
      expect(find.text('Followers (41)'), findsOneWidget);
      expect(find.text('Following (12)'), findsOneWidget);
      expect(network.calls, contains('followers:m-asha:1'));
      expect(key('follow.list.followers'), findsOneWidget);

      Navigator.of(tester.element(find.byType(FollowListsScreen))).pop();
      await tester.pumpAndSettle();
      expect(accounts.count('member'), 2);
    });

    testWidgets('"12 following" opens it on Following (12)', (tester) async {
      await pumpPage(tester);
      await tester.tapOnText(find.textRange.ofSubstring('12 following'));
      await tester.pumpAndSettle();
      expect(network.calls, contains('following:m-asha:1'));
      expect(network.calls.where((c) => c.startsWith('followers')), isEmpty, reason: 'only the tab shown is read');
      expect(key('follow.list.following'), findsOneWidget);
    });

    testWidgets('with no network to read (no client) the counts are words only', (tester) async {
      usePhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: MemberProfileScreen(userId: asha.id, repository: accounts),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tapOnText(find.textRange.ofSubstring('41 followers'));
      await tester.pumpAndSettle();
      expect(find.byType(FollowListsScreen), findsNothing);
    });
  });

  group('the lists', () {
    testWidgets('rows with their headline, and Follow or Following', (tester) async {
      await pumpLists(tester);
      expect(find.text('Follower 1'), findsOneWidget);
      expect(find.text('Facility Executive'), findsWidgets);
      expect(find.text('ICR Member Co.'), findsOneWidget, reason: 'no designation: the company');
      expect(find.descendant(of: key('follow.button.u-follower-0'), matching: find.text('Following')), findsOneWidget);
      expect(find.descendant(of: key('follow.button.u-follower-1'), matching: find.text('Follow')), findsOneWidget);
    });

    testWidgets('Follow turns to Following at once, with the call', (tester) async {
      await pumpLists(tester);
      await tester.tap(key('follow.button.u-follower-1'));
      await tester.pumpAndSettle();
      expect(network.calls, contains('follow:u-follower-1'));
      expect(find.descendant(of: key('follow.button.u-follower-1'), matching: find.text('Following')), findsOneWidget);
      await tester.tap(key('follow.button.u-follower-1'));
      await tester.pumpAndSettle();
      expect(network.calls, contains('unfollow:u-follower-1'));
    });

    testWidgets('a refused follow goes back, with the API sentence', (tester) async {
      network
        ..failActions = true
        ..refuseWith = ApiError('You can follow up to 5,000 people.', statusCode: 400);
      await pumpLists(tester);
      await tester.tap(key('follow.button.u-follower-1'));
      await tester.pumpAndSettle();
      expect(find.text('You can follow up to 5,000 people.'), findsOneWidget);
      expect(find.descendant(of: key('follow.button.u-follower-1'), matching: find.text('Follow')), findsOneWidget);
    });

    testWidgets('no button on the reader’s own row, and none for a reader signed out', (tester) async {
      await pumpLists(tester, viewerId: 'u-follower-2');
      expect(key('follow.button.u-follower-2'), findsNothing);
      expect(key('follow.button.u-follower-1'), findsOneWidget);

      await pumpLists(tester, signedIn: false);
      expect(find.text('Follow'), findsNothing);
      expect(find.text('Following'), findsNothing);
    });

    testWidgets('a row opens the member', (tester) async {
      await pumpLists(tester);
      await tester.tap(find.text('Follower 2'));
      await tester.pump();
      expect(log, ['member:u-follower-1']);
    });

    testWidgets('the tabs switch, each read once', (tester) async {
      await pumpLists(tester);
      await tester.tap(key('follow.following'));
      await tester.pumpAndSettle();
      expect(find.text('Followed 1'), findsOneWidget);
      await tester.tap(key('follow.followers'));
      await tester.pumpAndSettle();
      expect(network.calls.where((c) => c.startsWith('follow')), ['followers:m-asha:1', 'following:m-asha:1']);
    });

    testWidgets('empty lists say so', (tester) async {
      network.listSize = 0;
      await pumpLists(tester);
      expect(find.text('No followers yet.'), findsOneWidget);
      await tester.tap(key('follow.following'));
      await tester.pumpAndSettle();
      expect(find.text('Not following anyone yet.'), findsOneWidget);
    });

    testWidgets('a failed read says so, and Try Again reads again', (tester) async {
      network.failLists = true;
      await pumpLists(tester);
      expect(find.text('Could not load this list. Try again.'), findsOneWidget);
      network.failLists = false;
      await tester.tap(key('follow.retry'));
      await tester.pumpAndSettle();
      expect(find.text('Follower 1'), findsOneWidget);
    });

    testWidgets('the next 20 are read as the list nears its end', (tester) async {
      network.listSize = 45;
      await pumpLists(tester);
      await tester.drag(key('follow.list.followers'), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(network.calls, contains('followers:m-asha:2'));
      await tester.drag(key('follow.list.followers'), const Offset(0, -3000));
      await tester.pumpAndSettle();
      await tester.drag(key('follow.list.followers'), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(network.calls, contains('followers:m-asha:3'));
      expect(find.text('Follower 45'), findsOneWidget);
    });
  });
}
