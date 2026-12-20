import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/manage_invitations_screen.dart';

import 'helpers/account_harness.dart' show usePhone;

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
            lastName: 'P${(i + 1).toString().padLeft(3, '0')}',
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

/// The sample network whose first page says more follow, and whose next page always fails (offline, or the API's
/// limit reached).
class _NextPageFails extends DemoConnectionsRepository {
  _NextPageFails({required DateTime now}) : super(now: now);

  @override
  Future<PeoplePage<ConnectionInvitation>> invitations(InvitationDirection direction, {int page = 1}) async {
    calls.add('invitations:${direction.api}:$page');
    await Future<void>.delayed(Duration.zero);
    if (page > 1) throw ApiError('Too many requests.', statusCode: 429);
    final rows = direction == InvitationDirection.received ? received : sent;
    return PeoplePage(rows: List.of(rows), total: rows.length + 20, page: 1, hasNext: true);
  }
}

/// A notification's invitation further down Received than the first page (newer invitations came after it): the
/// Invitation manager reads on, a page at a time, until the invitation is there (connections_invitations_test.dart,
/// "notification focus also reaches a later page"). Here, where that reading stops: after five more pages when the
/// invitation is on none of them (answered or withdrawn since), and at a page that failed, which only the reader
/// asks for again.
void main() {
  final now = DateTime.utc(2026, 12, 11, 12);
  late List<String> log;

  setUp(() => log = []);

  Widget screen(DemoConnectionsRepository source, String focusId) => MaterialApp(
    theme: buildAppTheme(),
    home: ManageInvitationsScreen(
      repository: source,
      focusId: focusId,
      now: now,
      onOpenMember: (id) => log.add('member:$id'),
      onMessage: (id) => log.add('message:$id'),
      markSeen: (id) => log.add('seen:$id'),
    ),
  );

  Finder row(String id) => find.byKey(Key('invitation.$id'));

  List<String> receivedReads(DemoConnectionsRepository source) => [
    for (final call in source.calls)
      if (call.startsWith('invitations:received')) call,
  ];

  testWidgets('an invitation on none of the pages: five more pages are read, then nothing', (tester) async {
    final many = _ManyInvitations(now: now, extra: 200);
    usePhone(tester);
    await tester.pumpWidget(screen(many, 'inv-gone'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(receivedReads(many), [for (var p = 1; p <= 6; p++) 'invitations:received:$p']);
    expect(row('inv-r1'), findsOneWidget, reason: 'the list stays at its top');
    expect(log, ['seen:inv-gone']);
  });

  testWidgets('a next page that fails is read once for the notification, not again on every frame', (tester) async {
    final failing = _NextPageFails(now: now);
    usePhone(tester);
    await tester.pumpWidget(screen(failing, 'inv-elsewhere'));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(receivedReads(failing), ['invitations:received:1', 'invitations:received:2']);
    expect(row('inv-r1'), findsOneWidget, reason: 'page 1 stays');
  });
}
