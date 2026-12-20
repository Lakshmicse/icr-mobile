import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/members/member_profile_screen.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/invite_sheet.dart';
import 'package:icr_mobile/features/network/connections/people_list_screen.dart';

import 'helpers/account_harness.dart' show usePhone;
import 'helpers/fonts.dart';

/// The sample network, answering [fixed] for every member's relation.
class _FixedRelation extends DemoConnectionsRepository {
  _FixedRelation(this.fixed);

  final MemberRelation? fixed;

  @override
  Future<MemberRelation?> relation(String userId) async {
    calls.add('relation:$userId');
    return fixed;
  }
}

/// The sample network whose relation can no longer be read once a connection is removed (the phone lost its
/// connection right after the step went through).
class _RelationFailsAfterRemove extends DemoConnectionsRepository {
  _RelationFailsAfterRemove({super.now});

  @override
  Future<void> removeConnection(String userId) async {
    await super.removeConnection(userId);
    failRelation = true;
  }
}

/// A member's page with the network's parts (COMM-2, ASSOC-2): the degree, the connection counts and the lists they
/// open, the Connect button through its life, Message first for a connection, and the photo and cover full size.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  final now = DateTime.utc(2026, 12, 11, 12);

  MemberProfile member(
    String id, {
    String first = 'Asha',
    String last = 'Verma',
    bool owner = false,
    bool blocked = false,
    bool signedIn = true,
    String? avatarUrl,
    String? coverImage,
    String? mentorProfileId = 'mp-1',
  }) => MemberProfile(
    id: id,
    firstName: first,
    lastName: last,
    headline: 'Director · Workplace',
    memberSince: '2026-03-02T00:00:00.000Z',
    avatarUrl: avatarUrl,
    coverImage: coverImage,
    mentorProfileId: mentorProfileId,
    follow: const FollowState(followers: 41, following: 12, viewerFollows: false),
    isOwner: owner,
    blocked: blocked,
    signedIn: signedIn,
  );

  late DemoAccountRepository accounts;
  late DemoConnectionsRepository network;
  late List<String> log;

  setUp(() {
    network = DemoConnectionsRepository(now: now);
    log = [];
  });

  Future<void> pump(
    WidgetTester tester,
    MemberProfile m, {
    DemoConnectionsRepository? source,
    bool withNetwork = true,
    VoidCallback? onOpenMyConnections,
  }) async {
    accounts = DemoAccountRepository()
      ..members = {m.id: m}
      ..posts = {m.id: const []};
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MemberProfileScreen(
          // A new page for every pump, as opening another member does.
          key: UniqueKey(),
          userId: m.id,
          repository: accounts,
          connections: withNetwork ? (source ?? network) : null,
          readerId: 'u-reader',
          now: now,
          onMessage: (id, _) => log.add('message:$id'),
          onOpenMentor: (id) => log.add('mentor:$id'),
          onOpenMember: (id) => log.add('member:$id'),
          onOpenMyConnections: onOpenMyConnections,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder key(String k) => find.byKey(Key(k));

  /// The labels of the head's buttons, in order.
  List<String> buttons(WidgetTester tester) =>
      [
        for (final k in [
          'member.message',
          'member.connect',
          'member.pending',
          'member.accept',
          'member.ignore',
          'member.connected',
          'member.follow',
          'member.mentor',
          'member.unblock',
          'member.edit',
        ])
          if (tester.any(key(k))) k,
      ]..sort((a, b) {
        final pa = tester.getTopLeft(key(a));
        final pb = tester.getTopLeft(key(b));
        // Rows first (the buttons wrap on a phone), then left to right.
        final row = (pa.dy - pb.dy).abs() < 4 ? 0 : pa.dy.compareTo(pb.dy);
        return row != 0 ? row : pa.dx.compareTo(pb.dx);
      });

  group('how far the reader is from the member', () {
    testWidgets('" · 2nd" after the name, spoken as what it means', (tester) async {
      await pump(tester, member('m-asha'));
      expect(network.calls.first, 'relation:m-asha');
      expect(tester.widget<Text>(key('member.degree')).data, '· 2nd');
      expect(find.bySemanticsLabel('2nd-degree connection: you share a connection'), findsOneWidget);
    });

    testWidgets('none on one’s own page, and none beyond the third', (tester) async {
      await pump(
        tester,
        member('m-me', owner: true),
        source: _FixedRelation(const MemberRelation(state: LinkState.self, connections: 50)),
      );
      expect(key('member.degree'), findsNothing);

      await pump(tester, member('m-far'), source: _FixedRelation(const MemberRelation(state: LinkState.none)));
      expect(key('member.degree'), findsNothing);
    });
  });

  group('connections', () {
    testWidgets('the count and the shared connections on one line, the faces before it', (tester) async {
      await pump(tester, member('m-asha'));
      expect(find.text('128 connections · Meera Iyer, Kavya Rao and 1 other mutual connection'), findsOneWidget);
    });

    testWidgets('no line when there are neither', (tester) async {
      await pump(tester, member('m-asha'), source: _FixedRelation(const MemberRelation(state: LinkState.none)));
      expect(key('member.networkLine'), findsNothing);
      expect(find.text('41 followers · 12 following · Member since Mar 2026'), findsOneWidget);
    });

    testWidgets('a stranger’s count is words only', (tester) async {
      await pump(tester, member('m-asha'));
      await tester.tapOnText(find.textRange.ofSubstring('128 connections'));
      await tester.pumpAndSettle();
      expect(find.byType(ConnectionPeopleScreen), findsNothing);
    });

    testWidgets('a connection’s count opens their connections', (tester) async {
      await pump(tester, member('u-priya', first: 'Priya', last: 'Menon'));
      await tester.tapOnText(find.textRange.ofSubstring('240 connections'));
      await tester.pumpAndSettle();
      expect(find.byType(ConnectionPeopleScreen), findsOneWidget);
      expect(find.text('240 Connections'), findsOneWidget);
      expect(network.calls, contains('connections:u-priya:1'));
      expect(find.text('Person 1'), findsOneWidget);
      await tester.tap(find.text('Person 1'));
      await tester.pump();
      expect(log, ['member:u-person-0']);
    });

    testWidgets('one’s own count opens one’s connections', (tester) async {
      final self = _FixedRelation(const MemberRelation(state: LinkState.self, connections: 50));
      await pump(tester, member('m-me', owner: true), source: self, onOpenMyConnections: () => log.add('mine'));
      await tester.tapOnText(find.textRange.ofSubstring('50 connections'));
      await tester.pump();
      expect(log, ['mine']);

      await pump(tester, member('m-me', owner: true), source: self);
      await tester.tapOnText(find.textRange.ofSubstring('50 connections'));
      await tester.pumpAndSettle();
      expect(find.text('50 Connections'), findsOneWidget, reason: 'until My Network is wired, the list opens here');
    });

    testWidgets('the shared connections open their list', (tester) async {
      await pump(tester, member('m-asha'));
      await tester.tapOnText(find.textRange.ofSubstring('Meera Iyer, Kavya Rao'));
      await tester.pumpAndSettle();
      expect(find.text('3 Mutual Connections'), findsOneWidget);
      expect(network.calls, contains('mutual:m-asha:1'));
    });
  });

  group('Connect', () {
    testWidgets('a stranger: Connect, Follow, Mentor Profile, and no Message', (tester) async {
      await pump(tester, member('m-asha'));
      expect(buttons(tester), ['member.connect', 'member.follow', 'member.mentor']);
    });

    testWidgets('Send without a note sends no note; the invitation waits as Pending', (tester) async {
      await pump(tester, member('m-asha'));
      await tester.tap(key('member.connect'));
      await tester.pumpAndSettle();
      expect(find.text('Invite Asha to connect'), findsOneWidget);
      expect(find.text('You can add a note to say how you know each other. It is optional.'), findsOneWidget);
      expect(find.text('Send without a note'), findsOneWidget);
      await tester.tap(key('connect.send'));
      await tester.pumpAndSettle();
      expect(network.calls, contains('invite:m-asha'));
      expect(find.text('Invitation sent to Asha.'), findsOneWidget);
      expect(key('member.pending'), findsOneWidget);
      expect(key('member.connect'), findsNothing);
    });

    testWidgets('a note is counted, trimmed and sent', (tester) async {
      await pump(tester, member('m-asha'));
      await tester.tap(key('member.connect'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: key('connect.note'), matching: find.byType(TextField)),
        '  Hello Asha ',
      );
      await tester.pump();
      expect(find.text('13 of 300 characters'), findsOneWidget);
      expect(find.text('Send'), findsOneWidget);
      await tester.tap(key('connect.send'));
      await tester.pumpAndSettle();
      expect(network.calls, contains('invite:m-asha:Hello Asha'));
    });

    testWidgets('with the keyboard up the sheet sits on it, the buttons just above it', (tester) async {
      await pump(tester, member('m-asha'));
      await tester.tap(key('member.connect'));
      await tester.pumpAndSettle();
      // A 300 dp keyboard on the 844 dp phone (the view counts physical pixels, two to a dp).
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pumpAndSettle();
      const keyboardTop = 844.0 - 300;
      final send = tester.getRect(key('connect.send'));
      expect(send.bottom, lessThanOrEqualTo(keyboardTop));
      expect(keyboardTop - send.bottom, lessThan(60), reason: 'no empty band between the buttons and the keyboard');
      final sheet = tester.getRect(find.byKey(const ValueKey('group-sheet')));
      expect(sheet.top, greaterThan(150), reason: 'as tall as its rows, not grown up the screen');
    });

    testWidgets('on a 320 dp phone with text at 150 %, Send wraps under Cancel and stays on the screen', (
      tester,
    ) async {
      usePhone(tester, width: 320);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      // A bare page, so only the sheet is laid out.
      late BuildContext home;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) {
              home = context;
              return const Scaffold();
            },
          ),
        ),
      );
      unawaited(showInviteSheet(home, 'Asha'));
      await tester.pumpAndSettle();
      // Side by side they need about 343 dp of the 288 between the sheet's 16 dp margins.
      expect(tester.takeException(), isNull, reason: 'no overflow');
      final cancel = tester.getRect(key('connect.cancel'));
      final send = tester.getRect(key('connect.send'));
      expect(send.right, lessThanOrEqualTo(304), reason: 'Send ends at the right margin, on the screen');
      expect(send.top, greaterThan(cancel.bottom), reason: 'Send on a line of its own, under Cancel');
    });

    testWidgets('Cancel sends nothing', (tester) async {
      await pump(tester, member('m-asha'));
      await tester.tap(key('member.connect'));
      await tester.pumpAndSettle();
      await tester.tap(key('connect.cancel'));
      await tester.pumpAndSettle();
      expect(network.calls.where((c) => c.startsWith('invite')), isEmpty);
      expect(key('member.connect'), findsOneWidget);
    });

    testWidgets('inviting someone who had invited the reader connects the two, and Message moves first', (
      tester,
    ) async {
      await pump(tester, member('m-asha'));
      network.received.add(
        const ConnectionInvitation(
          id: 'inv-asha',
          direction: InvitationDirection.received,
          person: ConnectionPerson(id: 'm-asha', firstName: 'Asha', lastName: 'Verma'),
        ),
      );
      await tester.tap(key('member.connect'));
      await tester.pumpAndSettle();
      await tester.tap(key('connect.send'));
      await tester.pumpAndSettle();
      expect(find.text('You and Asha are now connected.'), findsOneWidget);
      expect(buttons(tester), ['member.message', 'member.connected', 'member.follow', 'member.mentor']);
      expect(accounts.count('member'), 2, reason: 'the page is read again for the counts');
    });

    testWidgets('a refusal says the API’s sentence and keeps Connect', (tester) async {
      network
        ..failActions = true
        ..refuseWith = ApiError(
          'You can invite this member again in 12 days.',
          statusCode: 409,
          code: 'NETWORK.COOLDOWN',
        );
      await pump(tester, member('m-asha'));
      await tester.tap(key('member.connect'));
      await tester.pumpAndSettle();
      await tester.tap(key('connect.send'));
      await tester.pumpAndSettle();
      expect(find.text('You can invite this member again in 12 days.'), findsOneWidget);
      expect(key('member.connect'), findsOneWidget);
    });

    testWidgets('Pending asks before withdrawing, then offers Connect again', (tester) async {
      await pump(tester, member('u-vikram', first: 'Vikram', last: 'Shah'));
      await tester.tap(key('member.pending'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw invitation?'), findsOneWidget);
      expect(
        find.text('If you withdraw your invitation to Vikram, you cannot invite them again for 21 days.'),
        findsOne,
      );
      await tester.tap(find.text('Withdraw'));
      await tester.pumpAndSettle();
      expect(network.calls, contains('withdraw:inv-s1'));
      expect(find.text('Invitation withdrawn.'), findsOneWidget);
      expect(key('member.connect'), findsOneWidget);
    });

    testWidgets('an invitation from them: Accept connects, and Message moves first', (tester) async {
      await pump(tester, member('u-meera', first: 'Meera', last: 'Iyer'));
      expect(buttons(tester), ['member.accept', 'member.ignore', 'member.follow', 'member.mentor']);
      await tester.tap(key('member.accept'));
      await tester.pumpAndSettle();
      expect(network.calls, contains('accept:inv-r1'));
      expect(find.text('You and Meera are now connected.'), findsOneWidget);
      expect(buttons(tester), ['member.message', 'member.connected', 'member.follow', 'member.mentor']);
      await tester.tap(key('member.message'));
      await tester.pumpAndSettle();
      expect(log, contains(startsWith('message:')));
    });

    testWidgets('an invitation from them: Ignore leaves Connect', (tester) async {
      await pump(tester, member('u-rahul', first: 'Rahul', last: 'Nair'));
      await tester.tap(key('member.ignore'));
      await tester.pumpAndSettle();
      expect(network.calls, contains('ignore:inv-r2'));
      expect(find.text('Invitation ignored.'), findsOneWidget);
      expect(key('member.connect'), findsOneWidget);
    });

    testWidgets('a connection: Message, Connected, Follow; Connected asks before removing', (tester) async {
      await pump(tester, member('u-priya', first: 'Priya', last: 'Menon'));
      expect(buttons(tester), ['member.message', 'member.connected', 'member.follow', 'member.mentor']);
      expect(tester.widget<Text>(key('member.degree')).data, '· 1st');
      await tester.tap(key('member.connected'));
      await tester.pumpAndSettle();
      expect(find.text('Remove Priya from your connections?'), findsOneWidget);
      await tester.tap(find.text('Remove connection'));
      await tester.pumpAndSettle();
      expect(network.calls, contains('remove:u-priya'));
      expect(find.text('Priya is no longer a connection.'), findsOneWidget);
      expect(key('member.connect'), findsOneWidget);
      expect(key('member.message'), findsNothing);
      expect(accounts.count('member'), 2, reason: 'both follows end, so the page is read again');
    });

    testWidgets('removed here while the read after it fails: Connect, and no "· 1st" left beside it', (tester) async {
      final source = _RelationFailsAfterRemove(now: now);
      await pump(
        tester,
        member('u-priya', first: 'Priya', last: 'Menon'),
        source: source,
      );
      expect(tester.widget<Text>(key('member.degree')).data, '· 1st');
      await tester.tap(key('member.connected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove connection'));
      await tester.pumpAndSettle();
      expect(
        source.calls.where((c) => c.startsWith('relation:')),
        hasLength(2),
        reason: 'read again after, and failed',
      );
      expect(find.text('Priya is no longer a connection.'), findsOneWidget);
      expect(key('member.connect'), findsOneWidget);
      expect(key('member.degree'), findsNothing, reason: 'no longer 1st, and how far they are is read next time');
    });
  });

  group('an answer given elsewhere (the Invitation manager, My Network)', () {
    testWidgets('an invitation accepted elsewhere moves the head to Message and Connected with no read', (
      tester,
    ) async {
      await pump(tester, member('u-meera', first: 'Meera', last: 'Iyer'));
      final reads = network.calls.where((c) => c.startsWith('relation:')).length;
      await tester.runAsync(() => network.accept('inv-r1'));
      await tester.pumpAndSettle();
      expect(buttons(tester), ['member.message', 'member.connected', 'member.follow', 'member.mentor']);
      expect(network.calls.where((c) => c.startsWith('relation:')).length, reads);
    });

    testWidgets('an invitation sent elsewhere turns Connect to Pending; withdrawn elsewhere, back to Connect', (
      tester,
    ) async {
      await pump(tester, member('m-asha'));
      await tester.runAsync(() => network.invite('m-asha'));
      await tester.pumpAndSettle();
      expect(key('member.pending'), findsOneWidget);
      expect(key('member.connect'), findsNothing);
      await tester.runAsync(() => network.withdraw(network.sentTo['m-asha']!));
      await tester.pumpAndSettle();
      expect(key('member.connect'), findsOneWidget);
      expect(key('member.pending'), findsNothing);
    });

    testWidgets('a connection removed elsewhere: Connect, and no "· 1st" left beside it', (tester) async {
      await pump(tester, member('u-priya', first: 'Priya', last: 'Menon'));
      expect(key('member.degree'), findsOneWidget);
      await tester.runAsync(() => network.removeConnection('u-priya'));
      await tester.pumpAndSettle();
      expect(key('member.connect'), findsOneWidget);
      expect(key('member.degree'), findsNothing, reason: 'no longer 1st, and how far they are is read next time');
    });

    testWidgets('another member’s change leaves this page alone', (tester) async {
      await pump(tester, member('m-asha'));
      await tester.runAsync(() => network.invite('m-someone-else'));
      await tester.pumpAndSettle();
      expect(key('member.connect'), findsOneWidget);
    });
  });

  group('when the network is not offered', () {
    testWidgets('a blocked member: Unblock only', (tester) async {
      await pump(tester, member('m-asha', blocked: true));
      expect(buttons(tester), ['member.unblock']);
    });

    testWidgets('one’s own page: Edit Profile only (here, none wired), no network buttons', (tester) async {
      await pump(tester, member('m-me', owner: true));
      expect(buttons(tester), isEmpty);
    });

    testWidgets('a relation that cannot be read keeps Follow, Message and Mentor Profile', (tester) async {
      network.failRelation = true;
      await pump(tester, member('m-asha'));
      expect(buttons(tester), ['member.follow', 'member.message', 'member.mentor']);
      expect(key('member.degree'), findsNothing);
    });

    testWidgets('signed out: the counts show, the buttons are as before', (tester) async {
      await pump(tester, member('m-asha', signedIn: false));
      expect(find.text('128 connections · Meera Iyer, Kavya Rao and 1 other mutual connection'), findsOneWidget);
      expect(key('member.connect'), findsNothing);
    });

    testWidgets('no network at all (no client): the page as it was', (tester) async {
      await pump(tester, member('m-asha'), withNetwork: false);
      expect(buttons(tester), ['member.follow', 'member.message', 'member.mentor']);
      expect(key('member.networkLine'), findsNothing);
      expect(find.text('41 followers · 12 following · Member since Mar 2026'), findsOneWidget);
    });
  });

  group('the photo and the cover full size', () {
    testWidgets('the photo opens on the dark panel and closes', (tester) async {
      await pump(tester, member('m-asha', avatarUrl: 'asset:assets/images/demo/avatar_me.jpg'));
      expect(find.bySemanticsLabel('View Asha Verma’s photo'), findsOneWidget);
      await tester.tap(key('member.photo'));
      await tester.pumpAndSettle();
      expect(key('picture.viewer'), findsOneWidget);
      expect(find.bySemanticsLabel('Asha Verma’s photo'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(key('picture.viewer'), findsNothing);
    });

    testWidgets('no photo is not a button, nor is the default cover; a chosen cover is', (tester) async {
      await pump(tester, member('m-asha'));
      expect(find.bySemanticsLabel('View Asha Verma’s photo'), findsNothing);
      expect(find.bySemanticsLabel('View Asha Verma’s cover image'), findsNothing);
      await tester.tap(key('member.photo'));
      await tester.pumpAndSettle();
      expect(key('picture.viewer'), findsNothing);

      await pump(tester, member('m-asha', coverImage: 'skyline'));
      expect(find.bySemanticsLabel('View Asha Verma’s cover image'), findsOneWidget);
      await tester.tap(key('member.cover'));
      await tester.pumpAndSettle();
      expect(key('picture.viewer'), findsOneWidget);
    });
  });
}
