import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/members/block_events.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/invitations_controller.dart';
import 'package:icr_mobile/features/network/connections/manage_invitations_screen.dart';
import 'package:icr_mobile/features/network/connections/widgets/invitation_row.dart';
import 'package:icr_mobile/features/network/my_network/look/mn_kit.dart';
import 'package:icr_mobile/features/network/my_network/mn_toolbar_title.dart';
import 'package:icr_mobile/features/network/my_network/my_network_controller.dart';
import 'package:icr_mobile/features/notifications/unread_counts.dart';
import 'package:icr_mobile/features/timeline/look/li_group_kit.dart' show LiToolbar;

import 'helpers/account_harness.dart' show usePhone;
import 'helpers/fonts.dart';

/// The sample network with [extra] more invitations received, read 20 to a page as the API pages them.
class _ManyInvitations extends DemoConnectionsRepository {
  _ManyInvitations({required DateTime now, required int extra}) : super(now: now) {
    received = [
      ...received,
      for (var i = 0; i < extra; i++)
        ConnectionInvitation(
          id: 'inv-x$i',
          direction: InvitationDirection.received,
          person: ConnectionPerson(
            id: 'u-x$i',
            firstName: 'Member',
            lastName: 'P${(i + 1).toString().padLeft(2, '0')}',
          ),
          sentAt: now.subtract(Duration(days: 20 + i)),
        ),
    ];
  }

  @override
  Future<PeoplePage<ConnectionInvitation>> invitations(InvitationDirection direction, {int page = 1}) async {
    calls.add('invitations:${direction.api}:$page');
    await Future<void>.delayed(Duration.zero);
    final rows = direction == InvitationDirection.received ? received : sent;
    final from = (page - 1) * NetworkLimits.pageSize;
    final slice = rows.skip(from).take(NetworkLimits.pageSize).toList();
    return PeoplePage(rows: slice, total: rows.length, page: page, hasNext: from + slice.length < rows.length);
  }
}

/// The sample network whose first page says more follow, and whose next page fails until [heal] is set (offline,
/// or the API's limit reached).
class _NextPageFails extends DemoConnectionsRepository {
  _NextPageFails({required DateTime now}) : super(now: now);

  bool heal = false;

  @override
  Future<PeoplePage<ConnectionInvitation>> invitations(InvitationDirection direction, {int page = 1}) async {
    calls.add('invitations:${direction.api}:$page');
    await Future<void>.delayed(Duration.zero);
    if (page > 1 && !heal) throw ApiError('Too many requests.', statusCode: 429);
    final rows = direction == InvitationDirection.received ? received : sent;
    if (page > 1) return PeoplePage(rows: const [], total: rows.length, page: page);
    return PeoplePage(rows: List.of(rows), total: rows.length + 20, page: 1, hasNext: true);
  }
}

/// The bell's counts with nothing behind them: a test moves them by hand.
class _QuietUnread implements UnreadSource {
  @override
  Future<int> notifications() async => 0;

  @override
  Future<int> messages() async => 0;
}

/// An invitation received now, for a list to show after it is read again.
ConnectionInvitation _arrived(DateTime now) => ConnectionInvitation(
  id: 'inv-new',
  direction: InvitationDirection.received,
  person: const ConnectionPerson(id: 'u-arjun', firstName: 'Arjun', lastName: 'Menon', headline: 'Site Lead · CBRE'),
  sentAt: now,
);

/// The Invitation manager (D6): LinkedIn's toolbar, tabs, rows and empty states over the website's Received and Sent
/// lists, their answers, a notification's invitation, and the suggestions under Received.
void main() {
  final now = DateTime.utc(2026, 12, 11, 12);

  late DemoConnectionsRepository repo;
  late List<String> log;

  setUp(() {
    repo = DemoConnectionsRepository(now: now);
    log = [];
  });

  Future<void> pump(
    WidgetTester tester, {
    InvitationDirection direction = InvitationDirection.received,
    String? focusId,
    DemoConnectionsRepository? source,
    bool withSuggestions = true,
    double width = 390,
  }) async {
    usePhone(tester, width: width);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: ManageInvitationsScreen(
          repository: source ?? repo,
          direction: direction,
          focusId: focusId,
          now: now,
          withSuggestions: withSuggestions,
          onOpenMember: (id) => log.add('member:$id'),
          onSettings: () => log.add('settings'),
          onMessage: (id) => log.add('message:$id'),
          markSeen: (id) => log.add('seen:$id'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder row(String id) => find.byKey(Key('invitation.$id'));
  Finder inRow(String id, Finder f) => find.descendant(of: row(id), matching: f);

  group('the frame', () {
    testWidgets('"Invitation manager", Received | Sent, the gear, and no chip', (tester) async {
      await pump(tester);
      expect(find.text('Invitation manager'), findsOneWidget);
      expect(find.text('Received'), findsOneWidget);
      expect(find.text('Sent'), findsOneWidget);
      expect(find.byType(MnTabs), findsOneWidget);
      expect(find.text('Manage Invitations'), findsNothing);
      expect(find.text('People 3'), findsNothing, reason: 'LinkedIn has no chip here (D6)');
      expect(find.bySemanticsLabel('Notification settings'), findsOneWidget, reason: "the website's words");
      expect(find.bySemanticsLabel('Invitation settings'), findsNothing);
      final tabs = tester.widget<MnTabs>(find.byType(MnTabs));
      expect(tabs.index, 0);
    });

    testWidgets('the gear at the bar’s right opens the notification settings, for a tap and for a screen reader', (
      tester,
    ) async {
      await pump(tester);
      final gear = find.byKey(const Key('invitations.settings'));
      final bar = tester.getRect(find.byType(LiToolbar));
      expect(tester.getRect(gear).right, closeTo(bar.right, 0.01));
      expect(tester.getCenter(gear).dy, closeTo(bar.center.dy, 0.01));
      await tester.tap(gear);
      await tester.pump();
      expect(log, ['settings']);
      // The gear speaks for itself, so a screen reader's tap must reach it too.
      tester.semantics.tap(find.semantics.byLabel('Notification settings'));
      await tester.pump();
      expect(log, ['settings', 'settings']);
    });

    testWidgets('the title sits where LinkedIn draws it: 72 dp in, in #666666', (tester) async {
      await pump(tester);
      final title = find.text('Invitation manager');
      expect(tester.getTopLeft(title).dx, closeTo(72, 0.01));
      expect(tester.widget<Text>(title).style?.color, const Color(0xFF666666));
      // The bar's top is the screen's top in a test (no status bar); the tabs start under the 56 dp bar.
      expect(tester.getTopLeft(find.byKey(const Key('invitations.received'))).dy, closeTo(56, 0.01));
    });
  });

  group('Received', () {
    testWidgets('each row: the name, the headline, the shared connections or when it came, and the note', (
      tester,
    ) async {
      await pump(tester);
      expect(inRow('inv-r1', find.text('Meera Iyer')), findsOneWidget);
      expect(find.text('Meera Iyer wants to connect'), findsNothing, reason: "LinkedIn's row is the name alone");
      expect(inRow('inv-r1', find.text('Facilities Manager · Prestige Group')), findsOneWidget);
      expect(inRow('inv-r1', find.text('4 mutual connections')), findsOneWidget);
      expect(
        inRow('inv-r1', find.text('We met at the Bengaluru chapter meet. I would like to stay in touch.')),
        findsOneWidget,
      );
      expect(inRow('inv-r2', find.text('5d ago')), findsOneWidget, reason: 'nobody shared: when it came');
      expect(inRow('inv-r3', find.text('JLL')), findsOneWidget);
      expect(inRow('inv-r3', find.text('2 mutual connections')), findsOneWidget);
      expect(repo.calls.where((c) => c.startsWith('invitations')), ['invitations:received']);
    });

    testWidgets("Ignore and Accept are LinkedIn's circles, named for screen readers", (tester) async {
      await pump(tester);
      final ignore = tester.widget<MnCircleButton>(find.byKey(const Key('invitation.ignore.inv-r1')));
      final accept = tester.widget<MnCircleButton>(find.byKey(const Key('invitation.accept.inv-r1')));
      expect(ignore.kind, MnCircleKind.ignore);
      expect(accept.kind, MnCircleKind.accept);
      expect(find.bySemanticsLabel("Ignore Meera Iyer's invitation"), findsOneWidget);
      expect(find.bySemanticsLabel("Accept Meera Iyer's invitation"), findsOneWidget);
      expect(
        tester.getCenter(find.byKey(const Key('invitation.ignore.inv-r1'))).dx,
        lessThan(tester.getCenter(find.byKey(const Key('invitation.accept.inv-r1'))).dx),
        reason: 'Ignore, then Accept',
      );
    });

    testWidgets('Accept keeps the row, saying they are connected, with Message; Message opens the conversation', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('invitation.accept.inv-r1')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('accept:inv-r1'));
      expect(find.text('You and Meera Iyer are now connected.'), findsOneWidget, reason: 'the toast');
      expect(inRow('inv-r1', find.text('You and Meera Iyer are now connected')), findsOneWidget);
      expect(find.byKey(const Key('invitation.accept.inv-r1')), findsNothing);
      expect(find.byKey(const Key('invitation.ignore.inv-r1')), findsNothing);
      expect(find.byType(MnAcceptedRow), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Send a message to Meera Iyer'));
      await tester.pump();
      expect(log, ['message:u-meera']);
    });

    testWidgets('Ignore drops the row and says so', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('invitation.ignore.inv-r2')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('ignore:inv-r2'));
      expect(row('inv-r2'), findsNothing);
      expect(find.text('Invitation ignored.'), findsOneWidget);
      expect(find.byType(InvitationRow), findsNWidgets(2));
    });

    testWidgets("Accept and Ignore move the My Network tab's badge and its preview at once, with no read", (
      tester,
    ) async {
      final network = MyNetworkController(repository: repo);
      addTearDown(network.dispose);
      await tester.runAsync(() async {
        await network.load();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      expect(network.badge.value, 3);
      expect(network.invitationsPreview.map((i) => i.id), ['inv-r1', 'inv-r2', 'inv-r3']);

      await pump(tester);
      final reads = repo.calls.length;
      await tester.tap(find.byKey(const Key('invitation.accept.inv-r1')));
      await tester.pumpAndSettle();
      expect(network.badge.value, 2);
      expect(network.invitationsPreview.first.accepted, isTrue, reason: 'the landing keeps it, accepted');

      await tester.tap(find.byKey(const Key('invitation.ignore.inv-r2')));
      await tester.pumpAndSettle();
      expect(network.badge.value, 1);
      expect(network.invitationsPreview.map((i) => i.id), isNot(contains('inv-r2')));
      expect(repo.calls.skip(reads), ['accept:inv-r1', 'ignore:inv-r2'], reason: 'nothing read again');
    });

    testWidgets('an answer given elsewhere (the landing, a profile) moves the open list, with no read', (tester) async {
      await pump(tester);
      final reads = repo.calls.length;
      // The landing's preview accepts one and ignores another through the same repository.
      await tester.runAsync(() async {
        await repo.accept('inv-r2');
        await repo.ignore('inv-r3');
      });
      await tester.pumpAndSettle();
      expect(inRow('inv-r2', find.text('You and Rahul Nair are now connected')), findsOneWidget);
      expect(row('inv-r3'), findsNothing);
      expect(repo.calls.skip(reads), ['accept:inv-r2', 'ignore:inv-r3']);
    });

    testWidgets('a member blocked elsewhere leaves the list', (tester) async {
      await pump(tester);
      BlockEvents.note('u-kavya', blocked: true);
      await tester.pump();
      expect(row('inv-r3'), findsNothing);
    });

    testWidgets('a refused accept shows the API sentence and keeps the buttons', (tester) async {
      repo
        ..failActions = true
        ..refuseWith = ApiError('You have reached the most connections a member can have.', statusCode: 409);
      await pump(tester);
      await tester.tap(find.byKey(const Key('invitation.accept.inv-r1')));
      await tester.pumpAndSettle();
      expect(find.text('You have reached the most connections a member can have.'), findsOneWidget);
      expect(find.byKey(const Key('invitation.accept.inv-r1')), findsOneWidget);
      expect(find.byKey(const Key('invitation.ignore.inv-r1')), findsOneWidget);
    });

    testWidgets('an invitation answered elsewhere leaves the list, before any read says so', (tester) async {
      await pump(tester);
      // The API refuses it as closed while its list (read again after the refusal) cannot be reached: only the
      // refusal itself can take the row away.
      repo
        ..failActions = true
        ..refuseWith = ApiError(
          'This invitation is no longer open.',
          statusCode: 409,
          code: 'NETWORK.INVITATION_CLOSED',
        );
      repo.failInvitations = true;
      await tester.tap(find.byKey(const Key('invitation.accept.inv-r3')));
      await tester.pumpAndSettle();
      expect(repo.received.any((r) => r.id == 'inv-r3'), isTrue, reason: 'still listed by the source');
      expect(row('inv-r3'), findsNothing);
      expect(find.text('This invitation is no longer open.'), findsOneWidget);
    });

    testWidgets('a row opens the member, by their page address', (tester) async {
      await pump(tester);
      await tester.tap(inRow('inv-r1', find.text('Meera Iyer')));
      await tester.pump();
      expect(log, ['member:meera-iyer']);
    });

    testWidgets("a notification opens on its invitation: LinkedIn's unread tint, and its notice read once", (
      tester,
    ) async {
      await pump(tester, focusId: 'inv-r3');
      expect(log.where((l) => l.startsWith('seen:')), ['seen:inv-r3']);
      final tinted = tester.widget<InvitationRow>(find.byType(InvitationRow).at(2));
      expect(tinted.invitation.id, 'inv-r3');
      expect(tinted.focused, isTrue);
      expect(tester.widget<MnPersonRow>(row('inv-r3')).tinted, isTrue);
      expect(tester.widget<MnPersonRow>(row('inv-r1')).tinted, isFalse);
      expect(
        find.descendant(
          of: row('inv-r3'),
          matching: find.byWidgetPredicate((w) => w is Material && w.color == MnLook.tint),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a notification opens on its invitation far down page 1: brought into view and tinted', (tester) async {
      final many = _ManyInvitations(now: now, extra: 17);
      await pump(tester, source: many, focusId: 'inv-x14');
      expect(many.received.indexWhere((r) => r.id == 'inv-x14'), 17, reason: 'the 18th of 20');
      final target = row('inv-x14');
      expect(target, findsOneWidget);
      final rect = tester.getRect(target);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(screen.height));
      expect(tester.widget<MnPersonRow>(target).tinted, isTrue);
      expect(log.where((l) => l.startsWith('seen:')), ['seen:inv-x14']);
    });

    // Codex's version, kept by the merge of 18 Dec 2026: a notified invitation beyond page 1 is found by reading the
    // received pages on until it is there (25 waiting, the one named is the 25th, on page 2).
    testWidgets('notification focus also reaches a later page', (tester) async {
      final many = _ManyInvitations(now: now, extra: 22);
      await pump(tester, source: many, focusId: 'inv-x21');
      expect(many.received.indexWhere((r) => r.id == 'inv-x21'), 24, reason: 'the 25th: on page 2');
      expect(many.calls, containsAllInOrder(['invitations:received:1', 'invitations:received:2']));
      final target = row('inv-x21');
      expect(target, findsOneWidget);
      final rect = tester.getRect(target);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(screen.height));
      expect(tester.widget<MnPersonRow>(target).tinted, isTrue);
      expect(log, ['seen:inv-x21']);
    });

    testWidgets('a next page that fails is not asked for again on every frame; it says so, with Try again', (
      tester,
    ) async {
      final failing = _NextPageFails(now: now);
      usePhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: ManageInvitationsScreen(repository: failing, now: now, markSeen: (_) {}),
        ),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      int nextPageReads() => failing.calls.where((c) => c == 'invitations:received:2').length;
      expect(nextPageReads(), 1);
      expect(row('inv-r1'), findsOneWidget, reason: 'page 1 stays');
      expect(find.byKey(const ValueKey('mn-error')), findsOneWidget);
      expect(find.text('We could not load your invitations. Try again.'), findsOneWidget);

      // The reader drags the list: one more try, then quiet again.
      await tester.drag(find.byKey(const Key('invitations.list.received')), const Offset(0, -200));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(nextPageReads(), 2);

      // Try again under the list, once the API answers.
      failing.heal = true;
      await tester.ensureVisible(find.byKey(const ValueKey('mn-error-retry')));
      await tester.tap(find.byKey(const ValueKey('mn-error-retry')));
      await tester.pumpAndSettle();
      expect(nextPageReads(), 3);
      expect(find.byKey(const ValueKey('mn-error')), findsNothing);
    });

    testWidgets('the list is read again when the bell moves, and shows what arrived', (tester) async {
      final counts = UnreadCounts(_QuietUnread());
      UnreadCounts.current = counts;
      addTearDown(() {
        UnreadCounts.current = null;
        counts.dispose();
      });
      await pump(tester);
      expect(repo.calls.where((c) => c.startsWith('invitations')), ['invitations:received']);
      repo.received.insert(0, _arrived(now));
      counts.setNotifications(1);
      await tester.pumpAndSettle();
      expect(repo.calls.where((c) => c.startsWith('invitations')), ['invitations:received', 'invitations:received']);
      expect(inRow('inv-new', find.text('Arjun Menon')), findsOneWidget);
    });

    testWidgets('a second page is read as the list nears its end; a re-read keeps an accepted row', (tester) async {
      final many = _ManyInvitations(now: now, extra: 22);
      await pump(tester, source: many, withSuggestions: false);
      await tester.tap(find.byKey(const Key('invitation.accept.inv-r1')));
      await tester.pumpAndSettle();
      await tester.drag(find.byKey(const Key('invitations.list.received')), const Offset(0, -6000));
      await tester.pumpAndSettle();
      expect(many.calls, containsAllInOrder(['invitations:received:1', 'invitations:received:2']));
      await tester.scrollUntilVisible(find.byKey(const Key('invitation.inv-x21')), 500);
      expect(find.byKey(const Key('invitation.inv-x21')), findsOneWidget);

      await tester.fling(find.byKey(const Key('invitations.list.received')), const Offset(0, 8000), 4000);
      await tester.pumpAndSettle();
      final readsBefore = many.calls.where((c) => c == 'invitations:received:1').length;
      many.received.insert(0, _arrived(now));
      await tester.fling(find.byKey(const Key('invitations.list.received')), const Offset(0, 1200), 3000);
      await tester.pumpAndSettle();
      expect(
        many.calls.where((c) => c == 'invitations:received:1').length,
        readsBefore + 1,
        reason: 'pulled to refresh, page 1 is read again',
      );
      expect(inRow('inv-new', find.text('Arjun Menon')), findsOneWidget, reason: 'what arrived meanwhile shows');
      expect(
        inRow('inv-r1', find.text('You and Meera Iyer are now connected')),
        findsOneWidget,
        reason: 'pulled to refresh, the accepted row stays',
      );
    });

    testWidgets("none waiting: LinkedIn's picture and No new invitations, then Suggestions for you", (tester) async {
      repo.received.clear();
      await pump(tester);
      expect(find.byKey(const ValueKey('mn-empty')), findsOneWidget);
      expect(find.text('No new invitations'), findsOneWidget);
      expect(find.text('No New Invitations'), findsNothing);
      expect(find.text('Suggestions for you'), findsOneWidget);
      expect(find.byKey(const Key('invitations.suggestion.u-sg-0')), findsOneWidget);
    });

    testWidgets('a failed read says so, and Try again reads again', (tester) async {
      repo.failInvitations = true;
      await pump(tester);
      expect(find.text('We could not load your invitations. Try again.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Try Again'), findsNothing);
      repo.failInvitations = false;
      await tester.tap(find.byKey(const ValueKey('mn-error-retry')));
      await tester.pumpAndSettle();
      expect(row('inv-r1'), findsOneWidget);
    });
  });

  group('Suggestions for you, under Received', () {
    Finder suggestion(String id) => find.byKey(Key('invitations.suggestion.$id'));

    /// Scrolls the list until suggestion [id]'s row is built, then brings all of it on screen.
    Future<void> showRow(WidgetTester tester, String id) async {
      await tester.scrollUntilVisible(suggestion(id), 300);
      await tester.ensureVisible(suggestion(id));
      await tester.pumpAndSettle();
    }

    testWidgets('read once the list has ended: up to 20 rows of the first page, with the reason and Connect', (
      tester,
    ) async {
      await pump(tester);
      expect(repo.calls.where((c) => c.startsWith('suggestions')), ['suggestions:1']);
      await tester.scrollUntilVisible(find.text('Suggestions for you'), 300);
      expect(find.byType(MnPersonRow), findsAtLeastNWidgets(4));
      await tester.scrollUntilVisible(suggestion('u-sg-19'), 400);
      expect(suggestion('u-sg-20'), findsNothing, reason: 'twenty at most');
      // A row carries the suggestion's line and why, as the website's.
      final first = repo.pool[1];
      await tester.scrollUntilVisible(suggestion(first.id), -400);
      final drawn = tester.widget<MnPersonRow>(suggestion(first.id));
      expect(drawn.headline, first.line);
      expect(drawn.subLine, first.whyWords);
      expect(drawn.divider, isFalse, reason: "LinkedIn's suggestion rows have no hairline (n19)");
    });

    testWidgets('a shared place is worded, since no mark sits beside a row’s line; other reasons as the card says '
        'them', (tester) async {
      await pump(tester);
      String? lineOf(int i) => tester.widget<MnPersonRow>(suggestion(repo.pool[i].id)).subLine;
      await showRow(tester, repo.pool[0].id);
      expect(lineOf(0), 'Also at ${DemoConnectionsRepository.sampleCompany}');
      await showRow(tester, repo.pool[1].id);
      expect(lineOf(1), 'Also in ${DemoConnectionsRepository.sampleChapter}');
      await showRow(tester, repo.pool[2].id);
      expect(lineOf(2), 'Also studied at ${DemoConnectionsRepository.sampleSchool}');
      await showRow(tester, repo.pool[3].id);
      expect(lineOf(3), repo.pool[3].why.text, reason: 'a shared connection reads as the card’s line');
      expect(lineOf(3), endsWith('is a mutual connection'));
    });

    testWidgets('Connect sends at once with no note and turns Pending; Pending asks, then withdraws', (tester) async {
      await pump(tester);
      final id = repo.pool[2].id;
      final name = repo.pool[2].person.fullName;
      await showRow(tester, id);
      await tester.tap(find.byKey(Key('invitations.suggestion.connect.$id')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('invite:$id'), reason: 'no note');
      expect(find.byKey(Key('invitations.suggestion.pending.$id')), findsOneWidget);
      expect(find.text('Invitation sent to ${repo.pool[2].person.first}.'), findsNothing, reason: 'no toast');

      await tester.tap(find.byKey(Key('invitations.suggestion.pending.$id')));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw invitation?'), findsOneWidget);
      expect(
        find.text(
          'If you withdraw your invitation to ${repo.pool[2].person.first}, you cannot invite them again for 21 days.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Withdraw').last);
      await tester.pumpAndSettle();
      expect(repo.calls, contains('withdraw:inv-new-$id'));
      expect(find.byKey(Key('invitations.suggestion.connect.$id')), findsOneWidget);
      expect(find.bySemanticsLabel('Invite $name to connect'), findsOneWidget);
    });

    testWidgets('an invitation sent here shows on Sent, read again when Sent opens', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('invitations.sent')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('invitations.received')));
      await tester.pumpAndSettle();
      final id = repo.pool[0].id;
      await showRow(tester, id);
      await tester.tap(find.byKey(Key('invitations.suggestion.connect.$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('invitations.sent')));
      await tester.pumpAndSettle();
      expect(repo.calls.where((c) => c == 'invitations:sent'), hasLength(2));
      expect(row('inv-new-$id'), findsOneWidget);
    });

    testWidgets('a refused Connect says why and the pill says Connect again', (tester) async {
      await pump(tester);
      repo
        ..failActions = true
        ..refuseWith = ApiError(
          'You have sent the most invitations a week allows.',
          statusCode: 429,
          code: 'NETWORK.WEEKLY_LIMIT',
        );
      final id = repo.pool[2].id;
      await showRow(tester, id);
      await tester.tap(find.byKey(Key('invitations.suggestion.connect.$id')));
      await tester.pumpAndSettle();
      expect(find.text('You have sent the most invitations a week allows.'), findsOneWidget);
      expect(find.byKey(Key('invitations.suggestion.connect.$id')), findsOneWidget);
    });

    testWidgets('someone dismissed on the landing leaves the rows', (tester) async {
      await pump(tester);
      final id = repo.pool[2].id;
      await showRow(tester, id);
      await tester.runAsync(() => repo.dismissSuggestion(id));
      await tester.pumpAndSettle();
      expect(suggestion(id), findsNothing);
    });

    testWidgets('a failed read draws nothing, as the website', (tester) async {
      repo.failSuggestionPages.add(1);
      repo.received.clear();
      await pump(tester);
      expect(find.text('No new invitations'), findsOneWidget);
      expect(find.text('Suggestions for you'), findsNothing);
      expect(find.byKey(const ValueKey('mn-error')), findsNothing);
    });

    testWidgets('none under Sent', (tester) async {
      await pump(tester, direction: InvitationDirection.sent);
      expect(find.text('Suggestions for you'), findsNothing);
      expect(repo.calls.where((c) => c.startsWith('suggestions')), isEmpty);
    });
  });

  group('Sent', () {
    testWidgets('opens on Sent when asked, each row with when it was sent and Withdraw', (tester) async {
      await pump(tester, direction: InvitationDirection.sent);
      expect(repo.calls, ['invitations:sent']);
      expect(inRow('inv-s1', find.text('Vikram Shah')), findsOneWidget);
      expect(inRow('inv-s1', find.text('Sent 3d ago')), findsOneWidget);
      expect(tester.widget<MnTabs>(find.byType(MnTabs)).index, 1);
      expect(tester.widget<MnPill>(find.byKey(const Key('invitation.withdraw.inv-s1'))).kind, MnPillKind.withdraw);
      expect(find.bySemanticsLabel('Withdraw invitation sent to Vikram Shah'), findsOneWidget);
    });

    testWidgets('Withdraw asks first: Cancel keeps it, Withdraw drops it with the 21-day sentence', (tester) async {
      await pump(tester, direction: InvitationDirection.sent);
      await tester.tap(find.byKey(const Key('invitation.withdraw.inv-s1')));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw invitation?'), findsOneWidget);
      expect(
        find.text('If you withdraw your invitation to Vikram, you cannot invite them again for 21 days.'),
        findsOne,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.calls.where((c) => c.startsWith('withdraw')), isEmpty);
      expect(row('inv-s1'), findsOneWidget);

      await tester.tap(find.byKey(const Key('invitation.withdraw.inv-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Withdraw').last);
      await tester.pumpAndSettle();
      expect(repo.calls, contains('withdraw:inv-s1'));
      expect(row('inv-s1'), findsNothing);
      expect(find.text('Invitation to Vikram Shah withdrawn. You can invite them again in 21 days.'), findsOneWidget);
    });

    testWidgets('the tabs keep their own lists, each read once', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('invitations.sent')));
      await tester.pumpAndSettle();
      expect(row('inv-s1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('invitations.received')));
      await tester.pumpAndSettle();
      expect(row('inv-r1'), findsOneWidget);
      expect(repo.calls.where((c) => c.startsWith('invitations')), ['invitations:received', 'invitations:sent']);
    });

    testWidgets('none sent shows No sent invitations', (tester) async {
      repo.sent.clear();
      await pump(tester, direction: InvitationDirection.sent);
      expect(find.text('No sent invitations'), findsOneWidget);
      expect(find.byKey(const ValueKey('mn-empty')), findsOneWidget);
    });

    testWidgets('a notification names a received invitation: the Sent tab tints nothing', (tester) async {
      await pump(tester, direction: InvitationDirection.sent, focusId: 'inv-s1');
      expect(tester.widget<MnPersonRow>(row('inv-s1')).tinted, isFalse);
    });
  });

  group('the controller', () {
    test('an accept told twice (the event, then the step) keeps one accepted row and counts it once', () async {
      final c = InvitationsController(repository: repo, withSuggestions: false);
      addTearDown(c.dispose);
      await c.load();
      expect(c.total, 3);
      await c.accept(c.rows.first);
      expect(c.rows.where((r) => r.accepted), hasLength(1));
      expect(c.total, 2);
      expect(c.rows.map((r) => r.id), ['inv-r1', 'inv-r2', 'inv-r3']);
    });

    test('a removal elsewhere takes back "now connected"', () async {
      final c = InvitationsController(repository: repo, withSuggestions: false);
      addTearDown(c.dispose);
      await c.load();
      await c.accept(c.rows.first);
      await repo.removeConnection('u-meera');
      expect(c.rows.map((r) => r.id), ['inv-r2', 'inv-r3']);
    });
  });

  test('the website address it stands for', () {
    expect(manageInvitationsPath(), '/network?tab=invitations');
    expect(manageInvitationsPath(direction: InvitationDirection.sent), '/network?tab=invitations&direction=sent');
    expect(manageInvitationsPath(focusId: 'inv 1'), '/network?tab=invitations&focus=inv+1');
  });

  // Last in the file: the app's own Roboto is loaded for these, and stays loaded for any test after them.
  group('the title beside the gear on a narrow phone with large text', () {
    // Measured in the app's Roboto: the test font draws every letter as a box of one width.
    setUpAll(loadAppFonts);

    for (final (width, scale) in const [(320.0, 1.0), (320.0, 1.15), (320.0, 1.3), (360.0, 1.3)]) {
      testWidgets('at ${width.round()} dp with text at $scale, "Invitation manager" shows whole, clear of the gear', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pump(tester, width: width);
        final title = find.text('Invitation manager');
        final paragraph = tester.renderObject<RenderParagraph>(title);
        expect(paragraph.didExceedMaxLines, isFalse, reason: 'not cut to "Invitation mana…"');
        final gear = tester.getRect(find.byKey(const Key('invitations.settings')));
        expect(tester.getRect(title).right, lessThanOrEqualTo(gear.left + 0.01));
        // The reader's own size wherever the whole title fits at it; at 320 dp and 1.3 it does not, even running up to
        // the gear, so it is drawn smaller there, and only as far as it must.
        final size = MnToolbarTitle.style.fontSize!;
        final drawn = paragraph.textScaler.scale(size);
        if (width == 320 && scale == 1.3) {
          expect(drawn, lessThan(size * scale));
          expect(drawn, greaterThan(size * 1.15));
          expect(tester.getRect(title).right, closeTo(gear.left, 0.5), reason: 'it fills the room it has');
        } else {
          expect(drawn, closeTo(size * scale, 0.001));
        }
      });
    }
  });
}
