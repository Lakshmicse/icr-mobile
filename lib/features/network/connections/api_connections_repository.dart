import 'package:dio/dio.dart' show Options;

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../account/account_models.dart' show FollowState;
import '../../forum/follow_events.dart';
import '../network_events.dart';
import 'connection_models.dart';
import 'connections_repository.dart';

/// The connections from the API, as the website reads them (`backend/src/modules/network/network.controller.ts`,
/// `members/members.controller.ts`):
///
/// * `GET /network/relation/:userId` (404 when the member is hidden from the reader);
/// * `GET /network/invitations?direction=received|sent&page&limit`, `POST /network/invitations { userId, note? }`,
///   `POST /network/invitations/:id/accept|ignore`, `DELETE /network/invitations/:id`;
/// * `DELETE /network/connections/:userId`, `GET /network/members/:userId/connections`, `GET /network/mutual/:userId`;
/// * `GET /members/:idOrSlug/followers|following`, `POST|DELETE /members/:id/follow`;
/// * My Network's (NETWORK.md): `GET /network/summary`, `GET /network/suggestions?limit=24&page`,
///   `GET /network/suggestions/cohort?signal&name&limit=24&page`, `POST /network/suggestions/:userId/dismiss`,
///   `GET /network/people?search&page&limit=10`, `GET /network/connections?page&limit=20&sort[&search]`,
///   `GET /members/me/following?page&limit=20[&outside=connections]`, `GET /members/<me>/followers`.
///
/// Every list is the paginated `{ data, meta }` envelope except suggestions and cohorts (bare arrays); every failure
/// an [ApiError]. Each write tells [NetworkEvents] (and [FollowEvents] where follows change) once the API said yes,
/// and every read that names an invitation remembers who it is with ([NetworkEvents.remember]), so an answer given by
/// the invitation's id can name the member.
class ApiConnectionsRepository implements ConnectionsRepository {
  ApiConnectionsRepository({required this.api});

  final ApiClient api;

  Map<String, dynamic> _page(int page, [int limit = NetworkLimits.pageSize]) => {'page': page, 'limit': limit};

  Future<Object?> _get(String path, [Map<String, dynamic>? query]) async {
    try {
      final res = await api.dio.get<dynamic>(path, queryParameters: query);
      return res.data;
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<Object?> _send(String method, String path, {Object? data}) async {
    try {
      final res = await api.dio.request<dynamic>(
        path,
        data: data,
        options: Options(method: method),
      );
      return res.data;
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  static Map<String, dynamic> _map(Object? json) => json is Map<String, dynamic> ? json : const {};

  static String _id(String id) => Uri.encodeComponent(id);

  @override
  Future<MemberRelation?> relation(String userId) async {
    try {
      final relation = MemberRelation.fromJson(_map(await _get('/network/relation/${_id(userId)}')));
      NetworkEvents.remember(relation.invitationId, userId);
      return relation;
    } on ApiError catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<PeoplePage<ConnectionInvitation>> invitations(InvitationDirection direction, {int page = 1}) async {
    final result = PeoplePage.fromJson(
      await _get('/network/invitations', {'direction': direction.api, ..._page(page)}),
      ConnectionInvitation.fromJson,
    );
    for (final row in result.rows) {
      NetworkEvents.remember(row.id, row.person.id);
    }
    return result;
  }

  @override
  Future<InviteResult> invite(String userId, {String? note}) async {
    final text = note?.trim() ?? '';
    final result = InviteResult.fromJson(
      await _send('POST', '/network/invitations', data: {'userId': userId, if (text.isNotEmpty) 'note': text}),
    );
    if (result.outcome == InviteOutcome.connected) {
      // Their invitation was accepted; its id is not in the answer.
      NetworkEvents.accepted(userId, source: this);
    } else {
      NetworkEvents.invited(userId, invitationId: result.relation?.invitationId, source: this);
    }
    return result;
  }

  @override
  Future<MemberRelation?> accept(String invitationId) async {
    final res = await _send('POST', '/network/invitations/${_id(invitationId)}/accept');
    NetworkEvents.accepted(NetworkEvents.userOf(invitationId) ?? '', invitationId: invitationId, source: this);
    return res is Map<String, dynamic> ? MemberRelation.fromJson(res) : null;
  }

  @override
  Future<void> ignore(String invitationId) async {
    await _send('POST', '/network/invitations/${_id(invitationId)}/ignore');
    NetworkEvents.ignored(NetworkEvents.userOf(invitationId) ?? '', invitationId: invitationId, source: this);
  }

  @override
  Future<int> withdraw(String invitationId) async {
    final res = await _send('DELETE', '/network/invitations/${_id(invitationId)}');
    NetworkEvents.withdrawn(NetworkEvents.userOf(invitationId) ?? '', invitationId: invitationId, source: this);
    final days = _map(res)['reinviteInDays'];
    return days is num ? days.toInt() : NetworkLimits.reinviteDays;
  }

  @override
  Future<void> removeConnection(String userId) async {
    await _send('DELETE', '/network/connections/${_id(userId)}');
    NetworkEvents.removed(userId, source: this);
  }

  @override
  Future<PeoplePage<ConnectionPerson>> memberConnections(String userId, {int page = 1}) async => PeoplePage.fromJson(
    await _get('/network/members/${_id(userId)}/connections', {..._page(page), 'sort': 'recent'}),
    ConnectionPerson.fromJson,
  );

  @override
  Future<PeoplePage<ConnectionPerson>> mutual(String userId, {int page = 1}) async =>
      PeoplePage.fromJson(await _get('/network/mutual/${_id(userId)}', _page(page)), ConnectionPerson.fromJson);

  @override
  Future<PeoplePage<FollowListPerson>> followers(String idOrSlug, {int page = 1}) async =>
      PeoplePage.fromJson(await _get('/members/${_id(idOrSlug)}/followers', _page(page)), FollowListPerson.fromJson);

  @override
  Future<PeoplePage<FollowListPerson>> following(String idOrSlug, {int page = 1}) async =>
      PeoplePage.fromJson(await _get('/members/${_id(idOrSlug)}/following', _page(page)), FollowListPerson.fromJson);

  @override
  Future<FollowState> follow(String userId) async {
    final state = FollowState.fromJson(await _send('POST', '/members/${_id(userId)}/follow'));
    FollowEvents.note(userId, follows: true);
    return state;
  }

  @override
  Future<FollowState> unfollow(String userId) async {
    final state = FollowState.fromJson(await _send('DELETE', '/members/${_id(userId)}/follow'));
    FollowEvents.note(userId, follows: false);
    return state;
  }

  // --- My Network -----------------------------------------------------------------------------------------------------

  @override
  Future<MnNetworkSummary> summary() async => MnNetworkSummary.fromJson(await _get('/network/summary'));

  @override
  Future<MnSuggestionPage> suggestions({int page = 1}) async => MnSuggestionPage.fromJson(
    await _get('/network/suggestions', {'limit': MnLimits.suggestionPage, 'page': page}),
    page: page,
  );

  @override
  Future<MnSuggestionPage> suggestionCohort(MnSuggestionCohort cohort, {int page = 1}) async =>
      MnSuggestionPage.fromJson(
        await _get('/network/suggestions/cohort', {
          'signal': cohort.signal.api,
          if (cohort.name != null) 'name': cohort.name,
          'limit': MnLimits.suggestionPage,
          'page': page,
        }),
        page: page,
      );

  @override
  Future<void> dismissSuggestion(String userId) async {
    await _send('POST', '/network/suggestions/${_id(userId)}/dismiss');
    NetworkEvents.dismissed(userId, source: this);
  }

  @override
  Future<PeoplePage<MnPersonResult>> searchPeople(String query, {int page = 1}) async {
    var text = query.trim();
    if (text.length > MnLimits.searchMax) text = text.substring(0, MnLimits.searchMax);
    if (text.length < MnLimits.searchMin) return const PeoplePage(rows: []);
    final result = PeoplePage.fromJson(
      await _get('/network/people', {'search': text, ..._page(page, MnLimits.searchPage)}),
      MnPersonResult.fromJson,
    );
    for (final row in result.rows) {
      NetworkEvents.remember(row.relation.invitationId, row.id);
    }
    return result;
  }

  @override
  Future<PeoplePage<ConnectionPerson>> myConnections({
    String? search,
    MnConnectionSort sort = MnConnectionSort.recent,
    int page = 1,
  }) async {
    final text = search?.trim() ?? '';
    return PeoplePage.fromJson(
      await _get('/network/connections', {..._page(page), 'sort': sort.api, if (text.isNotEmpty) 'search': text}),
      ConnectionPerson.fromJson,
    );
  }

  @override
  Future<PeoplePage<FollowListPerson>> myFollowing({bool outsideConnections = true, int page = 1}) async =>
      PeoplePage.fromJson(
        await _get('/members/me/following', {..._page(page), if (outsideConnections) 'outside': 'connections'}),
        FollowListPerson.fromJson,
      );

  @override
  Future<PeoplePage<FollowListPerson>> myFollowers(String myId, {int page = 1}) => followers(myId, page: page);
}
