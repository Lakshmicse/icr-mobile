@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/manage_invitations_screen.dart';

import '../helpers/fonts.dart';
import 'groups_kit_golden_test.dart' show pumpScreen, shadowedGolden, shot;

/// The Invitation manager (NETWORK.md D6) on LinkedIn's reference phone (1080 x 2400 px at 2.625 px per dp, with the
/// capture's 63 px status and gesture bars) and with real shadows, so each file can be laid over the capture it was
/// measured on: Received over `n19`, the empty lists over `n20`. The people are the demo's invented ones; nothing of
/// the captures' people is used.
/// Refresh with `flutter test --no-pub --update-goldens test/golden/invitation_manager_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => CoverBand.loadArt = false);
  tearDown(() => CoverBand.loadArt = true);

  final now = DateTime.utc(2026, 12, 11, 12);

  Future<void> pump(
    WidgetTester tester,
    DemoConnectionsRepository network, {
    InvitationDirection direction = InvitationDirection.received,
    String? focusId,
  }) => pumpScreen(
    tester,
    ManageInvitationsScreen(repository: network, direction: direction, focusId: focusId, now: now, markSeen: (_) {}),
  );

  Future<void> match(WidgetTester tester, String name) async =>
      expectLater(await shot(tester), matchesGoldenFile('goldens/$name.png'));

  shadowedGolden('Received: a note, the notification’s row in the unread tint, an accepted row with Message, then '
      'Suggestions for you', (tester) async {
    final network = DemoConnectionsRepository(now: now);
    await pump(tester, network, focusId: 'inv-r3');
    await tester.tap(find.byKey(const Key('invitation.accept.inv-r2')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5)); // the toast goes
    await tester.pumpAndSettle();
    await match(tester, 'invitation_manager_received');
  });

  shadowedGolden('Received, none waiting: the picture and No new invitations, then Suggestions for you', (
    tester,
  ) async {
    await pump(tester, DemoConnectionsRepository(now: now)..received.clear());
    await match(tester, 'invitation_manager_received_empty');
  });

  shadowedGolden('Sent: when each was sent, and Withdraw', (tester) async {
    await pump(tester, DemoConnectionsRepository(now: now), direction: InvitationDirection.sent);
    await match(tester, 'invitation_manager_sent');
  });

  shadowedGolden('Sent, none: the picture and No sent invitations', (tester) async {
    await pump(tester, DemoConnectionsRepository(now: now)..sent.clear(), direction: InvitationDirection.sent);
    await match(tester, 'invitation_manager_sent_empty');
  });
}
