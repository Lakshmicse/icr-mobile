@Tags(['live'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/network/connections/api_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'live.dart';

void main() {
  liveTest('anonymous summary requires sign-in', () async {
    final repo = ApiConnectionsRepository(api: liveAnonymous());
    await expectLater(repo.summary(), throwsA(isA<ApiError>().having((e) => e.statusCode, 'status', 401)));
  });
  for (final who in [bharat, pooja]) {
    liveTest('read-only My Network for ${who == bharat ? "buyer" : "professional"}', () async {
      final api = await liveClient(who);
      final me = (await api.dio.get<Map<String, dynamic>>('/auth/me')).data!['id'] as String;
      final repo = ApiConnectionsRepository(api: api);
      final summary = await repo.summary();
      final received = await repo.invitations(InvitationDirection.received);
      final sent = await repo.invitations(InvitationDirection.sent);
      expect(received.total, summary.invitationsReceived);
      expect(sent.total, summary.invitationsSent);
      for (final sort in MnConnectionSort.values) {
        final page = await repo.myConnections(sort: sort);
        expect(page.total, summary.connections);
        expect(page.rows.any((p) => p.id == me), isFalse);
      }
      final following = await repo.myFollowing();
      expect(following.total, summary.following);
      final followers = await repo.myFollowers(me);
      expect(followers.total, summary.followers);
      final found = await repo.searchPeople(who == bharat ? 'Pooja' : 'Bharat');
      expect(found.rows, isNotEmpty);
      expect(found.rows.any((p) => p.id == me), isFalse);
      final page = await repo.suggestions();
      expect(page.people, isNotEmpty);
      expect(page.people.any((p) => p.id == me), isFalse);
      if (!page.isLast) expect((await repo.suggestions(page: 2)).page, 2);
      final cohort = page.people.map((s) => s.reason.cohort).nonNulls.firstOrNull;
      if (cohort != null) expect((await repo.suggestionCohort(cohort)).people, isNotEmpty);
    });
  }
}
