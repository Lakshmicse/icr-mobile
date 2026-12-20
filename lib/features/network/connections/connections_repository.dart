import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../account/account_models.dart' show FollowState;
import 'api_connections_repository.dart';
import 'connection_models.dart';
import 'demo_connections_repository.dart';

/// Where the network's connections come from: the API's `/network` routes and a member's follow lists, or the
/// sample network in demo mode. My Network's calls (NETWORK.md "Seams") follow P08's.
abstract class ConnectionsRepository {
  /// How the reader stands to the member with account id [userId]; null when the API hides them (404: blocked
  /// either way, a private profile, nobody by that id).
  Future<MemberRelation?> relation(String userId);

  /// Invitations waiting either way, newest first, a page at a time.
  Future<PeoplePage<ConnectionInvitation>> invitations(InvitationDirection direction, {int page = 1});

  /// Invite [userId] to connect, with an optional [note] (up to [NetworkLimits.noteMax]).
  Future<InviteResult> invite(String userId, {String? note});

  /// Accept an invitation; answers how the reader now stands to its sender.
  Future<MemberRelation?> accept(String invitationId);

  /// Ignore an invitation (the sender is never told).
  Future<void> ignore(String invitationId);

  /// Withdraw an invitation the reader sent; answers the days before it may be sent again.
  Future<int> withdraw(String invitationId);

  /// End a connection (both follows end with it).
  Future<void> removeConnection(String userId);

  /// A member's connections, newest first (a connection's own list, or the reader's).
  Future<PeoplePage<ConnectionPerson>> memberConnections(String userId, {int page = 1});

  /// The connections the reader shares with [userId].
  Future<PeoplePage<ConnectionPerson>> mutual(String userId, {int page = 1});

  /// Who follows the member ([idOrSlug] is an account id or a profile slug), newest first.
  Future<PeoplePage<FollowListPerson>> followers(String idOrSlug, {int page = 1});

  /// Whom the member follows, newest first.
  Future<PeoplePage<FollowListPerson>> following(String idOrSlug, {int page = 1});

  /// Follow or unfollow; both answer the followed person's counts.
  Future<FollowState> follow(String userId);

  Future<FollowState> unfollow(String userId);

  // --- My Network (NETWORK.md, 15 Dec 2026) -------------------------------------------------------------------------
  //
  // Every write above and below tells `NetworkEvents` (and `FollowEvents` where follows change: a follow, an
  // unfollow, an accept, a removal) once the API said yes, so a caller never tells them again.

  /// The reader's figures: connections, invitations either way, following (outside connections), followers, and
  /// the groups, chapters, councils and events they belong to (`GET /network/summary`).
  Future<MnNetworkSummary> summary();

  /// People you may know, [MnLimits.suggestionPage] to a page, strongest first; page 1 to [MnLimits.suggestionPages]
  /// (`GET /network/suggestions`). The API ranks afresh on every request: never read a page twice to update one.
  Future<MnSuggestionPage> suggestions({int page = 1});

  /// Everyone one section stands for, a page at a time, in the whole list's order
  /// (`GET /network/suggestions/cohort`). An API from before the route answers 404 (an `ApiError`).
  Future<MnSuggestionPage> suggestionCohort(MnSuggestionCohort cohort, {int page = 1});

  /// Never suggest [userId] again (`POST /network/suggestions/:userId/dismiss`). There is no undo.
  Future<void> dismissSuggestion(String userId);

  /// Members whose name, headline, role or company hold every word of [query], closest first, with where the reader
  /// stands to each (`GET /network/people`, [MnLimits.searchPage] a page). Under [MnLimits.searchMin] characters it
  /// asks nothing and answers an empty page.
  Future<PeoplePage<MnPersonResult>> searchPeople(String query, {int page = 1});

  /// The reader's own connections, each with `connectedAt` (`GET /network/connections`): [search] matches every
  /// word in the first or last name.
  Future<PeoplePage<ConnectionPerson>> myConnections({
    String? search,
    MnConnectionSort sort = MnConnectionSort.recent,
    int page = 1,
  });

  /// Whom the reader follows, newest first (`GET /members/me/following`): with [outsideConnections] only the people
  /// outside their connections, LinkedIn's Following and the summary's figure.
  Future<PeoplePage<FollowListPerson>> myFollowing({bool outsideConnections = true, int page = 1});

  /// Who follows the reader, connections included (`GET /members/<myId>/followers`); [myId] is the reader's id.
  Future<PeoplePage<FollowListPerson>> myFollowers(String myId, {int page = 1});
}

/// The connections source for a screen: the sample network in demo mode, the API through the app's client, or
/// null where no client is provided (a screen shown on its own, a test), which leaves the network parts out.
ConnectionsRepository? connectionsRepositoryOf(BuildContext context) {
  if (AppConfig.demo) return DemoConnectionsRepository.shared;
  try {
    return ApiConnectionsRepository(api: Provider.of<ApiClient>(context, listen: false));
  } on ProviderNotFoundException {
    return null;
  }
}
