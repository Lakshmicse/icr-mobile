import 'dart:typed_data';

import '../../account/account_models.dart' show CityOption;
import '../../feed/feed_models.dart';
import 'group_models.dart';

/// Where the groups feature reads and writes (GROUPS.md §3.2, `docs/groups/api_contract.md`): the portal's groups API
/// (`ApiGroupsRepository`) or the designed sample content (`DemoGroupsRepository`, `FEED_SOURCE=demo`).
///
/// Every method throws `ApiError` (with the API's `code` and its `message`, already in the reader's language) on a
/// refusal or a dead connection, as `ApiTimelineRepository` does; `GroupsController` turns those into sentences.
/// Path segments are encoded; a filter's values go as repeated keys.
abstract class GroupsRepository {
  /// The signed-in reader.
  String? get viewerId;

  /// The directory (`GET /groups`): listed groups, the API's order; every word of [search] must be in the name or the
  /// description.
  Future<GroupListPage<GroupSummary>> directory({String search = '', int page = 1, int limit = 12});

  /// The reader's groups and requests (`GET /groups/mine`): ACTIVE and REQUESTED rows, by name.
  Future<GroupListPage<GroupSummary>> mine({int page = 1, int limit = 100});

  /// Invitations waiting for the reader (`GET /groups/invitations`), newest first.
  Future<List<GroupInvitation>> invitations();

  /// Groups the reader may like (`GET /groups/suggestions`, [limit] 1 to 12), best first.
  Future<List<SuggestedGroup>> suggestions({int limit = 6});

  /// A group's page for the reader (`GET /groups/:slug`); a 404 is `ApiError(code: 'GROUP.NOT_FOUND')` (unknown,
  /// deleted, or the reader is blocked).
  Future<GroupDetail> group(String slug);

  /// Activity and Member highlights for someone outside (`GET /groups/:slug/glance`); a 404 answers an empty glance.
  Future<GroupGlance> glance(String slug);

  /// A page of the group's posts (`GET /forum/threads?groupSlug=`), as the forum's cards (`ForumJson.post`): the
  /// pinned post first, then [sort]; [search] is one substring of the title or the words.
  Future<GroupListPage<FeedPost>> posts(
    String slug, {
    GroupFeedSort sort = GroupFeedSort.all,
    int page = 1,
    int limit = 10,
    String search = '',
  });

  /// Join, ask to join (with [note], trimmed) or accept an invitation (`POST /groups/:slug/join`).
  Future<GroupJoinAnswer> join(String slug, {String? note});

  /// Leave, withdraw a request or ignore an invitation (`POST /groups/:slug/leave`): the group as the reader now sees
  /// it.
  Future<GroupDetail> leave(String slug);

  /// The reader's bell for the group (`PUT /groups/:slug/notifications`): the `posts` answered.
  Future<bool> setPostNotices(String slug, bool on);

  /// Pin or unpin a post (`POST|DELETE /groups/:slug/posts/:threadId/pin`): the `pinned` answered.
  Future<bool> setPinned(String slug, String threadId, bool pinned);

  /// A page of one people list (`GET /groups/:slug/members`).
  Future<GroupListPage<GroupMember>> people(String slug, GroupPeopleQuery query, {int page = 1, int limit = 20});

  /// The people filters' values for a list (`GET /groups/:slug/members/facets`).
  Future<GroupFacets> facets(String slug, {GroupPeopleList list = GroupPeopleList.members});

  /// A page of the people the reader may invite (`GET /groups/:slug/invite-candidates`), connections first.
  Future<GroupListPage<GroupInviteCandidate>> inviteCandidates(
    String slug, {
    String search = '',
    Map<GroupPeopleFilter, List<String>> filters = const {},
    int page = 1,
    int limit = 20,
  });

  /// The invite search's filter values (`GET /groups/:slug/invite-candidates/facets`, no `title`).
  Future<GroupFacets> inviteFacets(String slug);

  /// Invite one person (`POST /groups/:slug/invitations`).
  Future<GroupInviteOutcome> invite(String slug, String userId);

  /// Approve or decline a request to join (`POST /groups/:slug/requests/:userId/approve|decline`).
  Future<void> approve(String slug, String userId);
  Future<void> decline(String slug, String userId);

  /// Remove a member or clear a request or invitation (`DELETE /groups/:slug/members/:userId`); [block] keeps them
  /// out (`?block=true`).
  Future<void> remove(String slug, String userId, {bool block = false});

  /// Lift a block (`POST /groups/:slug/members/:userId/unblock`).
  Future<void> unblock(String slug, String userId);

  /// Change a member's role (`PATCH /groups/:slug/members/:userId/role`): the role answered.
  Future<GroupRole> setRole(String slug, String userId, GroupRole role);

  /// How members join (`PUT /groups/:slug/join-rules`): the group as it now is.
  Future<GroupDetail> setJoinRules(String slug, GroupJoinRules rules);

  /// A page of the posts waiting for a manager (`GET /groups/:slug/held-posts`), oldest first.
  Future<GroupListPage<GroupHeldPost>> heldPosts(String slug, {int page = 1, int limit = 50});

  /// Let a held post through, or turn it down (`POST /groups/:slug/held-posts/:threadId/release|reject`).
  Future<void> release(String slug, String threadId);
  Future<void> reject(String slug, String threadId);

  /// The group's activity over [days] (15, 30 or 90) in [timeZone] (`GET /groups/:slug/analytics`; left out when
  /// null, and the API counts in Asia/Kolkata).
  Future<GroupAnalytics> analytics(String slug, {int days = 15, String? timeZone});

  /// Start a group (`POST /groups`, 201): it, with the reader its owner.
  Future<GroupDetail> create(GroupDraft draft);

  /// Change a group (`PATCH /groups/:slug`) with [changes] (only what changed, never null): the group as it now is.
  Future<GroupDetail> update(String slug, Map<String, Object> changes);

  /// Delete a group (`DELETE /groups/:slug`).
  Future<void> delete(String slug);

  /// Upload a cover or a logo (`POST /uploads?purpose=group-cover|group-logo`, multipart `file`, a PNG): the stored
  /// path (`/uploads/x.png`).
  Future<String> uploadPicture(Uint8List bytes, String fileName, GroupPicturePurpose purpose);

  /// The places the reader may post to (`GET /forum/groups/mine`): chapters, councils, then member groups.
  Future<List<FeedGroupRef>> places();

  /// The suggested job titles (`GET /job-titles`), for the join criteria.
  Future<List<String>> jobTitles();

  /// ICR's cities (`GET /locations/cities`), for the form's location.
  Future<List<CityOption>> cities();

  /// The group's welcome note as the reader received it (decision 39 a): the newest `group_welcome` notification
  /// linking to `/groups/<slug>` among the first 20 (`GET /notifications?page=1&limit=20`), else null.
  Future<GroupWelcome?> welcomeNotice(String slug);
}
