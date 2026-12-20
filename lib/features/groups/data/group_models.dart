/// ICR's member groups as the app draws them (GROUPS.md §3.1, `docs/groups/api_contract.md` §2): a group as a list
/// card ([GroupSummary]) and as its own page ([GroupDetail]), what the reader may do there ([GroupViewer]), its people,
/// invitations, suggestions, join rules, glance, facets, analytics and held posts, a page of any list, and the create
/// form's draft ([GroupDraft]).
///
/// Pure data: the JSON is read in `group_json.dart`. Every field tolerates absence (HOME_TIMELINE §1.14): a missing
/// boolean is false, a missing list empty, a missing count 0, unless a field says otherwise. A picture is kept twice:
/// as the stored path (`…Path`, what a `PATCH` compares and sends) and as an absolute [FeedPicture] to draw.
///
/// The names avoid every clash GROUPS.md decision 27 lists: a standing is a [GroupStanding] (never `GroupStatus`, the
/// search's), a suggestion a [SuggestedGroup] (Home's is `GroupSuggestion`), and nothing here is a `GroupCard`.
library;

import '../../../core/config.dart';
import '../../feed/feed_models.dart';
import '../../timeline/data/timeline_models.dart'
    show GroupJoinApproval, GroupJoinOutcome, GroupJoinState, GroupSignal, GroupSuggestion, groupedNumber;

export '../../timeline/data/timeline_models.dart' show GroupJoinApproval, GroupJoinOutcome, GroupSignal;

// --- the enumerations ----------------------------------------------------------------------------------------------

/// Who may read a group's posts (`visibility`): anyone, or its members. Fixed once the group is made.
enum GroupVisibility {
  public('PUBLIC'),
  private('PRIVATE');

  const GroupVisibility(this.api);

  /// The API's name.
  final String api;

  /// Absent or unknown reads as public (the API's default on create).
  static GroupVisibility fromApi(Object? value) => value == 'PRIVATE' ? private : public;
}

/// A member's role (`GROUP_MEMBER_ROLES`), ranked as the API ranks who may remove whom.
enum GroupRole {
  owner('OWNER', 3, 'Owner'),
  manager('MANAGER', 2, 'Manager'),
  member('MEMBER', 1, 'Member');

  const GroupRole(this.api, this.rank, this.label);

  /// The API's name.
  final String api;

  /// OWNER 3 > MANAGER 2 > MEMBER 1 (`decideRemoval`): someone outranks another to remove them.
  final int rank;

  /// The website's word for it (`GROUP_MEMBER_ROLE_LABELS`): "Owner", "Manager", "Member".
  final String label;

  /// Null for an absent or unknown role.
  static GroupRole? fromApi(Object? value) => switch (value) {
    'OWNER' => owner,
    'MANAGER' => manager,
    'MEMBER' => member,
    _ => null,
  };
}

/// Where the reader (or a listed person) stands in a group (`GROUP_MEMBER_STATUSES`). The reader's own standing is
/// never [blocked]: the API reports a block as no standing, and the group as not found (API §2.1).
enum GroupStanding {
  active('ACTIVE'),
  requested('REQUESTED'),
  invited('INVITED'),
  blocked('BLOCKED');

  const GroupStanding(this.api);

  final String api;

  /// Null for none (absent) or an unknown value.
  static GroupStanding? fromApi(Object? value) => switch (value) {
    'ACTIVE' => active,
    'REQUESTED' => requested,
    'INVITED' => invited,
    'BLOCKED' => blocked,
    _ => null,
  };
}

/// Where someone the invite page lists stands (`GroupInviteCandidateDto.standing`).
enum GroupInviteStanding {
  none('NONE'),
  invited('INVITED'),
  requested('REQUESTED');

  const GroupInviteStanding(this.api);

  final String api;

  static GroupInviteStanding fromApi(Object? value) => switch (value) {
    'INVITED' => invited,
    'REQUESTED' => requested,
    _ => none,
  };
}

/// What inviting one person did (`POST /groups/:slug/invitations`): they were invited, or (someone who had asked, by a
/// manager) let in.
enum GroupInviteOutcome {
  invited('INVITED'),
  admitted('ADMITTED');

  const GroupInviteOutcome(this.api);

  final String api;

  static GroupInviteOutcome? fromApi(Object? value) => switch (value) {
    'INVITED' => invited,
    'ADMITTED' => admitted,
    _ => null,
  };
}

/// The four people filters (`GROUP_PEOPLE_FILTERS`): each is its own repeated query key, its [name].
enum GroupPeopleFilter {
  location('Locations'),
  company('Current company'),
  industry('Industry'),
  school('School');

  const GroupPeopleFilter(this.label);

  /// The filter pill's word (LinkedIn's, GROUPS.md §2.11).
  final String label;

  /// The query key (`location`, `company`, `industry`, `school`).
  String get key => name;

  /// Null for a filter this app does not know (a glance highlight it then leaves out).
  static GroupPeopleFilter? fromApi(Object? value) => switch (value) {
    'location' => location,
    'company' => company,
    'industry' => industry,
    'school' => school,
    _ => null,
  };
}

/// The group feed's two orders: All (`newest`) and Recommended (`top`, the forum's own "top", not a ranking for the
/// reader).
enum GroupFeedSort {
  all('newest'),
  recommended('top');

  const GroupFeedSort(this.api);

  /// The `sort` the forum list takes.
  final String api;
}

/// The Groups page's three tabs (`/groups?tab=`). Invitations received are a section of [mine], not a tab
/// (decision 43).
enum GroupsTab {
  mine,
  requested,
  discover;

  /// A `?tab=` value as a tab; `invitations` and anything unknown open [mine].
  static GroupsTab fromTab(String? tab) => switch (tab) {
    'requested' => requested,
    'discover' => discover,
    _ => mine,
  };
}

/// The people page's five lists (decision 48).
enum GroupPeopleList {
  members,
  admins,
  requests,
  invited,
  blocked;

  /// The `status` the members route takes for this list.
  String get status => switch (this) {
    members || admins => GroupStanding.active.api,
    requests => GroupStanding.requested.api,
    invited => GroupStanding.invited.api,
    blocked => GroupStanding.blocked.api,
  };

  /// Members and admins need `viewer.canSeeMembers`; the other three `viewer.canManage`.
  bool get managersOnly => this == requests || this == invited || this == blocked;
}

/// Manage's sections as the website's `?tab=` names them (`GROUP_MANAGE_SECTIONS`).
enum GroupManageSection {
  members,
  admins,
  requests,
  invited,
  blocked,
  pending,
  analytics,
  engagement;

  /// A `?tab=` value as a section; null for an unknown or absent one (Manage then opens alone).
  static GroupManageSection? fromTab(String? tab) {
    for (final s in values) {
      if (s.name == tab) return s;
    }
    return null;
  }
}

/// What a picture is uploaded for (`POST /uploads?purpose=`).
enum GroupPicturePurpose {
  cover('group-cover'),
  logo('group-logo');

  const GroupPicturePurpose(this.purpose);

  /// The upload's `purpose`.
  final String purpose;
}

/// A group page's older `?tab=` links (`/groups/<slug>?tab=about|manage|members`, API §11.1): About over the page,
/// or Manage / the members page once `viewer` allows.
enum GroupLegacyTab {
  about,
  manage,
  members;

  /// Null for `posts`, an unknown or an absent tab: the page alone.
  static GroupLegacyTab? fromTab(String? tab) => switch (tab) {
    'about' => about,
    'manage' => manage,
    'members' => members,
    _ => null,
  };
}

/// The API's name for how people join.
String groupJoinApprovalToApi(GroupJoinApproval approval) => switch (approval) {
  GroupJoinApproval.anyone => 'ANYONE',
  GroupJoinApproval.criteria => 'CRITERIA',
  GroupJoinApproval.admin => 'ADMIN',
};

/// How people join, as the API names it; absent (an older answer) reads as a new group starts: ADMIN for a private
/// group, ANYONE for a public one. An unknown value reads as ANYONE.
GroupJoinApproval groupJoinApprovalFromApi(Object? value, {required bool isPrivate}) => switch (value) {
  'ADMIN' => GroupJoinApproval.admin,
  'CRITERIA' => GroupJoinApproval.criteria,
  'ANYONE' => GroupJoinApproval.anyone,
  null => isPrivate ? GroupJoinApproval.admin : GroupJoinApproval.anyone,
  _ => GroupJoinApproval.anyone,
};

/// What pressing Join did; null for an unknown answer.
GroupJoinOutcome? groupJoinOutcomeFromApi(Object? value) => switch (value) {
  'JOINED' => GroupJoinOutcome.joined,
  'REQUESTED' => GroupJoinOutcome.requested,
  _ => null,
};

/// Why a group is suggested (`reason.signal`).
GroupSignal groupSignalFromApi(Object? value) => switch (value) {
  'CONNECTIONS' => GroupSignal.connections,
  'TOPIC' => GroupSignal.topic,
  'POPULAR' => GroupSignal.popular,
  _ => GroupSignal.unknown,
};

// --- a group ---------------------------------------------------------------------------------------------------------

/// A group as a list draws it (`GroupCardDto`, API §2.1): the directory, My groups, Requested, an invitation, a
/// suggestion, a search hit, and the seed a page draws until its own read comes.
class GroupSummary {
  const GroupSummary({
    required this.id,
    required this.slug,
    required this.name,
    this.description,
    this.logoPath,
    this.coverPath,
    this.logo,
    this.cover,
    this.visibility = GroupVisibility.public,
    this.listed = true,
    this.topics = const [],
    this.industries = const [],
    this.location,
    this.memberCount = 0,
    this.joinApproval = GroupJoinApproval.anyone,
    this.viewerRole,
    this.viewerStatus,
  });

  /// One of Home's "Groups you may like" (S2): the same group, so Home's Join pill runs the groups feature's flows. A
  /// suggestion carries no stored picture paths, topics or industries (nothing a flow reads), and is always listed;
  /// its join state becomes the reader's standing (joined: an ACTIVE member, requested: REQUESTED, none: none).
  factory GroupSummary.fromSuggestion(GroupSuggestion group) => GroupSummary(
    id: group.id,
    slug: group.slug,
    name: group.name,
    description: group.description,
    logo: group.logo,
    cover: group.cover,
    visibility: group.isPrivate ? GroupVisibility.private : GroupVisibility.public,
    location: group.location,
    memberCount: group.memberCount,
    joinApproval: group.joinApproval,
    viewerRole: group.state == GroupJoinState.joined ? GroupRole.member : null,
    viewerStatus: switch (group.state) {
      GroupJoinState.joined => GroupStanding.active,
      GroupJoinState.requested => GroupStanding.requested,
      GroupJoinState.none => null,
    },
  );

  /// What `POST /forum/threads { groupId }` wants.
  final String id;

  /// The address of every `/groups/:slug` route; never changes.
  final String slug;
  final String name;
  final String? description;

  /// The pictures as stored (`/uploads/x.png`), or null.
  final String? logoPath, coverPath;

  /// The same pictures as addresses to draw (or bundled ones in the demo); null draws the default art.
  final FeedPicture? logo, cover;
  final GroupVisibility visibility;

  /// In the directory and suggestions. Always true for a public group.
  final bool listed;

  /// Lower-case, no "#" (at most five).
  final List<String> topics;

  /// `JOB_INDUSTRIES` keys (at most three).
  final List<String> industries;
  final String? location;

  /// ACTIVE members whose account is open.
  final int memberCount;
  final GroupJoinApproval joinApproval;

  /// The reader's role, only while they are an ACTIVE member.
  final GroupRole? viewerRole;

  /// The reader's standing; null for none. Never [GroupStanding.blocked].
  final GroupStanding? viewerStatus;

  bool get isPrivate => visibility == GroupVisibility.private;

  /// The reader is an ACTIVE member.
  bool get isMember => viewerStatus == GroupStanding.active;

  /// Its page on the website.
  String get sitePath => '/groups/$slug';

  /// The page's address on the website (post, message and "Share via…" use it as it is).
  Uri get address => AppConfig.sitePage(sitePath);

  /// "Copy link"'s address: [address] with the website's share tags (`shareLink.ts`, decision 53).
  Uri get copyLink => address.replace(
    queryParameters: const {'utm_source': 'share_via', 'utm_medium': 'copy_link', 'utm_content': 'group'},
  );

  /// The page's type line: "Public group", "Private Listed" or "Private Unlisted" (LinkedIn's words).
  String get typeLine => switch (visibility) {
    GroupVisibility.public => 'Public group',
    GroupVisibility.private => listed ? 'Private Listed' : 'Private Unlisted',
  };

  /// A search row's kind: "Public group" or "Private group".
  String get kindLine => isPrivate ? 'Private group' : 'Public group';

  /// "1 member" / "1,204 members".
  String get membersLine => '${groupedNumber(memberCount)} ${memberCount == 1 ? 'member' : 'members'}';

  /// The group as a post's place (the post box's fixed place, a card's ` • in <group>`).
  FeedGroupRef get asPlace =>
      FeedGroupRef(id: id, slug: slug, name: name, kind: FeedGroupKind.group, isPrivate: isPrivate, logo: logo);

  /// This card with the reader's standing or the member count changed. A `clear…` flag empties a standing (a null
  /// argument keeps it).
  GroupSummary copyWith({
    GroupRole? viewerRole,
    GroupStanding? viewerStatus,
    int? memberCount,
    bool clearViewerRole = false,
    bool clearViewerStatus = false,
  }) => GroupSummary(
    id: id,
    slug: slug,
    name: name,
    description: description,
    logoPath: logoPath,
    coverPath: coverPath,
    logo: logo,
    cover: cover,
    visibility: visibility,
    listed: listed,
    topics: topics,
    industries: industries,
    location: location,
    memberCount: memberCount ?? this.memberCount,
    joinApproval: joinApproval,
    viewerRole: clearViewerRole ? null : (viewerRole ?? this.viewerRole),
    viewerStatus: clearViewerStatus ? null : (viewerStatus ?? this.viewerStatus),
  );

  /// [other]'s standing and member count on this card (a fresher read of the same group from another list).
  GroupSummary withStandingOf(GroupSummary other) => copyWith(
    viewerRole: other.viewerRole,
    viewerStatus: other.viewerStatus,
    memberCount: other.memberCount,
    clearViewerRole: other.viewerRole == null,
    clearViewerStatus: other.viewerStatus == null,
  );
}

/// A group's own page for the reader (`GroupDto`, API §2.2): the card's fields and the rest.
class GroupDetail extends GroupSummary {
  const GroupDetail({
    required super.id,
    required super.slug,
    required super.name,
    super.description,
    super.logoPath,
    super.coverPath,
    super.logo,
    super.cover,
    super.visibility,
    super.listed,
    super.topics,
    super.industries,
    super.location,
    super.memberCount,
    super.joinApproval,
    super.viewerRole,
    super.viewerStatus,
    this.rules,
    this.postApproval = false,
    this.memberInvites = false,
    this.createdAt,
    this.owner,
    this.admins = const [],
    this.viewer = const GroupViewer(),
    this.waiting,
    this.connections = const GroupConnections(),
    this.joinRules,
    this.welcomeNote,
    this.activity,
  });

  final String? rules;

  /// New posts by ordinary members wait for an owner or manager.
  final bool postApproval;

  /// Members may invite people (owners and managers always may).
  final bool memberInvites;
  final DateTime? createdAt;

  /// The first owner.
  final GroupPerson? owner;

  /// At most six ACTIVE owners and managers, owners first (the whole list: the members route with `admins=true`).
  final List<GroupMember> admins;

  /// What the reader may do here: every screen draws from it and never works it out.
  final GroupViewer viewer;

  /// For those who run it: requests and held posts waiting. Null for everyone else.
  final GroupWaiting? waiting;

  /// The reader's connections who are members: the first three, and how many (to 500).
  final GroupConnections connections;

  /// For those who run it: the join setting and its criteria. Null for everyone else.
  final GroupJoinRules? joinRules;

  /// For those who run it: the note each new member is sent. Null for everyone else, or when there is none.
  final String? welcomeNote;

  /// The Active Group badge: whether it is earned, and how far the group is from it.
  final GroupActivityBadge? activity;

  /// The card's part alone.
  GroupSummary get summary => GroupSummary(
    id: id,
    slug: slug,
    name: name,
    description: description,
    logoPath: logoPath,
    coverPath: coverPath,
    logo: logo,
    cover: cover,
    visibility: visibility,
    listed: listed,
    topics: topics,
    industries: industries,
    location: location,
    memberCount: memberCount,
    joinApproval: joinApproval,
    viewerRole: viewerRole,
    viewerStatus: viewerStatus,
  );

  /// This page with some fields changed. Takes the card's own changes too ([GroupSummary.copyWith]), so a page stays
  /// a page wherever a card is changed.
  @override
  GroupDetail copyWith({
    GroupRole? viewerRole,
    GroupStanding? viewerStatus,
    int? memberCount,
    bool clearViewerRole = false,
    bool clearViewerStatus = false,
    GroupViewer? viewer,
    bool? postApproval,
    String? welcomeNote,
    bool clearWelcomeNote = false,
    GroupJoinRules? joinRules,
    GroupWaiting? waiting,
  }) => GroupDetail(
    id: id,
    slug: slug,
    name: name,
    description: description,
    logoPath: logoPath,
    coverPath: coverPath,
    logo: logo,
    cover: cover,
    visibility: visibility,
    listed: listed,
    topics: topics,
    industries: industries,
    location: location,
    memberCount: memberCount ?? this.memberCount,
    joinApproval: joinRules?.approval ?? joinApproval,
    viewerRole: clearViewerRole ? null : (viewerRole ?? this.viewerRole),
    viewerStatus: clearViewerStatus ? null : (viewerStatus ?? this.viewerStatus),
    rules: rules,
    postApproval: postApproval ?? this.postApproval,
    memberInvites: memberInvites,
    createdAt: createdAt,
    owner: owner,
    admins: admins,
    viewer: viewer ?? this.viewer,
    waiting: waiting ?? this.waiting,
    connections: connections,
    joinRules: joinRules ?? this.joinRules,
    welcomeNote: clearWelcomeNote ? null : (welcomeNote ?? this.welcomeNote),
    activity: activity,
  );
}

/// What the API says the reader may do in a group (`GroupViewerDto`, API §2.3); every flag false when absent.
class GroupViewer {
  const GroupViewer({
    this.role,
    this.status,
    this.canReadPosts = false,
    this.canPost = false,
    this.canSeeMembers = false,
    this.canInvite = false,
    this.canManage = false,
    this.canAdminister = false,
    this.postsHeld = false,
    this.postNotices = false,
  });

  /// The reader's role while ACTIVE.
  final GroupRole? role;

  /// The reader's standing; null for none.
  final GroupStanding? status;
  final bool canReadPosts;
  final bool canPost;
  final bool canSeeMembers;
  final bool canInvite;

  /// Settings, requests, held posts, pinning, removing members (owners, managers, staff).
  final bool canManage;

  /// Roles and deleting the group (owners, staff).
  final bool canAdminister;

  /// A post the reader writes here waits for a manager.
  final bool postsHeld;

  /// The reader's bell for the group: told of each new post.
  final bool postNotices;

  GroupViewer copyWith({bool? postNotices}) => GroupViewer(
    role: role,
    status: status,
    canReadPosts: canReadPosts,
    canPost: canPost,
    canSeeMembers: canSeeMembers,
    canInvite: canInvite,
    canManage: canManage,
    canAdminister: canAdminister,
    postsHeld: postsHeld,
    postNotices: postNotices ?? this.postNotices,
  );
}

/// What waits for those who run a group (`waiting`).
class GroupWaiting {
  const GroupWaiting({this.requests = 0, this.heldPosts = 0});

  /// Requests to join.
  final int requests;

  /// Posts held for review in the last 14 days.
  final int heldPosts;
}

/// The reader's connections who are members (`connections`): the first three and how many (counted to 500).
class GroupConnections {
  const GroupConnections({this.count = 0, this.people = const []});

  final int count;
  final List<GroupPerson> people;
}

/// The Active Group badge (`GroupActivityBadgeDto`): earned with [targetPosts] posts from [targetContributors]
/// people in [days] days.
class GroupActivityBadge {
  const GroupActivityBadge({
    this.earned = false,
    this.posts = 0,
    this.contributors = 0,
    this.days = 30,
    this.targetPosts = 5,
    this.targetContributors = 3,
  });

  final bool earned;
  final int posts;
  final int contributors;
  final int days;
  final int targetPosts;
  final int targetContributors;
}

// --- people ------------------------------------------------------------------------------------------------------

/// A person as a group's lists draw them (`GroupPersonDto`, API §2.4). [headline] is the member's designation only,
/// often absent; [company] is the company they act for now.
class GroupPerson {
  const GroupPerson({
    required this.id,
    this.profileSlug,
    this.firstName = '',
    this.lastName = '',
    this.avatar,
    this.headline,
    this.company,
  });

  final String id;
  final String? profileSlug;
  final String firstName;
  final String lastName;

  /// Their photo (`avatarUrl`: a stored path or an absolute https address); null draws initials.
  final FeedPicture? avatar;
  final String? headline;
  final String? company;

  /// Their name; "ICR member" when both names are empty.
  String get name {
    final whole = '${firstName.trim()} ${lastName.trim()}'.trim();
    return whole.isEmpty ? 'ICR member' : whole;
  }

  /// Initials for a photo-less face.
  String get initials => asAuthor.initials;

  /// The line under the name on every people row: the headline, else the company (the website's rule).
  String? get line {
    final h = headline?.trim();
    if (h != null && h.isNotEmpty) return h;
    final c = company?.trim();
    return c == null || c.isEmpty ? null : c;
  }

  /// The person as a post's author is drawn ([line] as the headline).
  FeedAuthor get asAuthor => FeedAuthor(id: id, name: name, headline: line, photo: avatar);
}

/// A row of a group's people lists (`GroupMemberDto`): the person, their role and standing, a request's note and
/// since when ([since]: joined, asked, invited or blocked).
class GroupMember extends GroupPerson {
  const GroupMember({
    required super.id,
    super.profileSlug,
    super.firstName,
    super.lastName,
    super.avatar,
    super.headline,
    super.company,
    this.role,
    this.status,
    this.note,
    this.since,
  });

  final GroupRole? role;
  final GroupStanding? status;

  /// What they wrote when asking to join (requests only).
  final String? note;
  final DateTime? since;

  GroupMember copyWith({GroupRole? role, GroupStanding? status}) => GroupMember(
    id: id,
    profileSlug: profileSlug,
    firstName: firstName,
    lastName: lastName,
    avatar: avatar,
    headline: headline,
    company: company,
    role: role ?? this.role,
    status: status ?? this.status,
    note: note,
    since: since,
  );
}

/// Someone the invite page offers (`GroupInviteCandidateDto`): one of the reader's connections or not, and where they
/// stand in the group.
class GroupInviteCandidate extends GroupPerson {
  const GroupInviteCandidate({
    required super.id,
    super.profileSlug,
    super.firstName,
    super.lastName,
    super.avatar,
    super.headline,
    super.company,
    this.connected = false,
    this.standing = GroupInviteStanding.none,
  });

  final bool connected;
  final GroupInviteStanding standing;

  GroupInviteCandidate copyWith({GroupInviteStanding? standing}) => GroupInviteCandidate(
    id: id,
    profileSlug: profileSlug,
    firstName: firstName,
    lastName: lastName,
    avatar: avatar,
    headline: headline,
    company: company,
    connected: connected,
    standing: standing ?? this.standing,
  );
}

/// An invitation waiting for the reader (`GroupInvitationDto`, API §2.5). [needsApproval]: accepting sends a request
/// the group's managers still decide (never inferred from the group's type).
class GroupInvitation {
  const GroupInvitation({required this.group, required this.invitedAt, this.invitedBy, this.needsApproval = false});

  final GroupSummary group;
  final GroupPerson? invitedBy;
  final DateTime invitedAt;
  final bool needsApproval;
}

/// A group suggested to the reader (`GroupSuggestionDto`, API §2.6).
class SuggestedGroup extends GroupSummary {
  const SuggestedGroup({
    required super.id,
    required super.slug,
    required super.name,
    super.description,
    super.logoPath,
    super.coverPath,
    super.logo,
    super.cover,
    super.visibility,
    super.listed,
    super.topics,
    super.industries,
    super.location,
    super.memberCount,
    super.joinApproval,
    super.viewerRole,
    super.viewerStatus,
    this.score = 0,
    this.signal = GroupSignal.unknown,
    this.reasonCount,
    this.reasonName,
  });

  /// 0 to 100.
  final int score;
  final GroupSignal signal;

  /// CONNECTIONS: how many of the reader's connections are members.
  final int? reasonCount;

  /// TOPIC: the topic the group and the reader share.
  final String? reasonName;

  /// The suggestion with the reader's standing changed (it stays a suggestion).
  @override
  SuggestedGroup copyWith({
    GroupRole? viewerRole,
    GroupStanding? viewerStatus,
    int? memberCount,
    bool clearViewerRole = false,
    bool clearViewerStatus = false,
  }) => SuggestedGroup(
    id: id,
    slug: slug,
    name: name,
    description: description,
    logoPath: logoPath,
    coverPath: coverPath,
    logo: logo,
    cover: cover,
    visibility: visibility,
    listed: listed,
    topics: topics,
    industries: industries,
    location: location,
    memberCount: memberCount ?? this.memberCount,
    joinApproval: joinApproval,
    viewerRole: clearViewerRole ? null : (viewerRole ?? this.viewerRole),
    viewerStatus: clearViewerStatus ? null : (viewerStatus ?? this.viewerStatus),
    score: score,
    signal: signal,
    reasonCount: reasonCount,
    reasonName: reasonName,
  );
}

// --- settings, glance, facets, analytics, held posts -----------------------------------------------------------------

/// How people join and who is let in at once (`GroupJoinRulesDto`, API §2.7, §8.7).
class GroupJoinRules {
  const GroupJoinRules({
    required this.approval,
    this.industries = const [],
    this.jobTitles = const [],
    this.skills = const [],
    this.needsPhoto = false,
    this.minConnections,
    this.maxGroups,
  });

  final GroupJoinApproval approval;

  /// CRITERIA: `JOB_INDUSTRIES` keys (at most 10).
  final List<String> industries;

  /// CRITERIA: words a member's current job title holds (at most 20).
  final List<String> jobTitles;

  /// CRITERIA: words one of the member's skills holds (at most 20).
  final List<String> skills;

  /// ANYONE and CRITERIA: only a profile with a photo is let in at once.
  final bool needsPhoto;

  /// ANYONE and CRITERIA: at least this many connections; null for no limit.
  final int? minConnections;

  /// ANYONE and CRITERIA: in at most this many groups; null for no limit.
  final int? maxGroups;

  /// The body of `PUT /groups/:slug/join-rules`, as the API stores it: ADMIN the approval alone; ANYONE with the
  /// profile limits; CRITERIA with the criteria and the limits. An unticked limit is null.
  Map<String, Object?> toJson() => switch (approval) {
    GroupJoinApproval.admin => {'approval': groupJoinApprovalToApi(approval)},
    GroupJoinApproval.anyone => {
      'approval': groupJoinApprovalToApi(approval),
      'needsPhoto': needsPhoto,
      'minConnections': minConnections,
      'maxGroups': maxGroups,
    },
    GroupJoinApproval.criteria => {
      'approval': groupJoinApprovalToApi(approval),
      'industries': industries,
      'jobTitles': jobTitles,
      'skills': skills,
      'needsPhoto': needsPhoto,
      'minConnections': minConnections,
      'maxGroups': maxGroups,
    },
  };
}

/// A group at a glance for someone outside it (`GroupGlanceDto`, API §4.4): who joined in the last week, and what
/// the most members share. Counts only, never a name.
class GroupGlance {
  const GroupGlance({this.newMembers = 0, this.days = 7, this.highlights = const []});

  /// Nothing to show (a 404, a group with no news).
  static const empty = GroupGlance();

  final int newMembers;
  final int days;
  final List<GroupHighlight> highlights;
}

/// One Member highlight: how many members share a school, company, place or industry.
class GroupHighlight {
  const GroupHighlight({required this.filter, required this.value, required this.count});

  final GroupPeopleFilter filter;

  /// The school, company or place as written; an industry's `JOB_INDUSTRIES` key.
  final String value;
  final int count;
}

/// One value a filter offers, with how many hold it.
class GroupFacetValue {
  const GroupFacetValue({required this.value, required this.count});

  final String value;
  final int count;
}

/// The values each people filter offers, the commonest first (`GroupPeopleFacetsDto`, API §2.10). [title] is sent
/// only by the members route (Member demographics), never by the invite route.
class GroupFacets {
  const GroupFacets({
    this.location = const [],
    this.company = const [],
    this.industry = const [],
    this.school = const [],
    this.title = const [],
  });

  static const empty = GroupFacets();

  final List<GroupFacetValue> location;
  final List<GroupFacetValue> company;
  final List<GroupFacetValue> industry;
  final List<GroupFacetValue> school;
  final List<GroupFacetValue> title;

  /// One filter's values.
  List<GroupFacetValue> of(GroupPeopleFilter filter) => switch (filter) {
    GroupPeopleFilter.location => location,
    GroupPeopleFilter.company => company,
    GroupPeopleFilter.industry => industry,
    GroupPeopleFilter.school => school,
  };
}

/// A group's figures over a period or a day (`Totals`, API §8.10).
class GroupFigures {
  const GroupFigures({this.activeMembers = 0, this.newMembers = 0, this.posts = 0, this.postViews = 0});

  final int activeMembers;
  final int newMembers;
  final int posts;
  final int postViews;
}

/// One calendar day of the analytics, in the zone they were counted in.
class GroupDay {
  const GroupDay({required this.day, required this.figures});

  /// The day ("YYYY-MM-DD" as a date, no time of its own).
  final DateTime day;
  final GroupFigures figures;
}

/// A group's activity over 15, 30 or 90 days (`GroupAnalyticsDto`): every day of the period, oldest first.
class GroupAnalytics {
  const GroupAnalytics({
    required this.days,
    required this.timeZone,
    this.totals = const GroupFigures(),
    this.series = const [],
  });

  final int days;

  /// The zone the days were counted in (the one asked, else Asia/Kolkata).
  final String timeZone;
  final GroupFigures totals;
  final List<GroupDay> series;
}

/// A post waiting for a manager, whole (`GroupHeldPostDto`, API §2.12): its words, photos, videos, poll and file.
class GroupHeldPost {
  const GroupHeldPost({
    required this.id,
    required this.slug,
    required this.createdAt,
    this.title = '',
    this.excerpt = '',
    this.author,
    this.bodyHtml = '',
    this.images = const [],
    this.videos = const [],
    this.fileName,
    this.pollQuestion,
    this.pollOptions = const [],
  });

  /// The thread's id (what release and reject address).
  final String id;
  final String slug;
  final String title;

  /// Plain text, at most 280 characters.
  final String excerpt;
  final GroupPerson? author;
  final DateTime createdAt;

  /// The body as stored (sanitised); empty from an older API (then [excerpt]).
  final String bodyHtml;

  /// Its photos, in order, once each: its own (`imageUrls`, from `imageIds`), then any picture set in its body.
  final List<FeedPicture> images;

  /// The addresses of its videos, in order: a post's video is set in its body (`<video src="/uploads/…">`), never
  /// among `imageUrls`.
  final List<String> videos;
  final String? fileName;

  /// Its poll: the question (null: a discussion's poll asks its title) and the choices, in order.
  final String? pollQuestion;
  final List<String> pollOptions;

  /// It has a poll.
  bool get hasPoll => pollOptions.isNotEmpty;
}

// --- answers -----------------------------------------------------------------------------------------------------

/// One page of a list (`{ data, meta }`).
class GroupListPage<T> {
  const GroupListPage({this.items = const [], this.page = 1, this.total = 0, this.hasNext = false});

  final List<T> items;
  final int page;
  final int total;
  final bool hasNext;
}

/// What pressing Join (or Accept) did: the outcome and the group as the reader now sees it, the welcome note a
/// JOINED answer found (decision 39), or the API's sentence when it was refused.
class GroupJoinAnswer {
  const GroupJoinAnswer({this.outcome, this.group, this.welcome, this.error});

  final GroupJoinOutcome? outcome;
  final GroupDetail? group;
  final GroupWelcome? welcome;
  final String? error;
}

/// The note a group sends each new member, as the reader received it (the `group_welcome` notice's body and when it
/// was written). ICR does not say who wrote it: the screens show the group (decision 39 e).
class GroupWelcome {
  const GroupWelcome({required this.note, required this.receivedAt});

  final String note;
  final DateTime receivedAt;

  Map<String, Object> toJson() => {'note': note, 'receivedAt': receivedAt.toUtc().toIso8601String()};

  /// Null for something that is not a stored note.
  static GroupWelcome? fromJson(Object? json) {
    if (json is! Map) return null;
    final note = json['note'];
    final at = DateTime.tryParse(json['receivedAt'] as String? ?? '');
    if (note is! String || at == null) return null;
    return GroupWelcome(note: note, receivedAt: at);
  }
}

/// What the people page asks the members route for: one list, the words searched and the filters set.
class GroupPeopleQuery {
  const GroupPeopleQuery({this.list = GroupPeopleList.members, this.search = '', this.filters = const {}});

  final GroupPeopleList list;
  final String search;

  /// Each filter's values (any one of them may be held; every filter set must be).
  final Map<GroupPeopleFilter, List<String>> filters;

  /// The query: `status`, `admins=true` for the admins list, `search` when typed, and each filter's values under its
  /// key, repeated (`location=Pune&location=Bengaluru`, never joined by commas: one value may hold a comma).
  Map<String, Object> toQuery({required int page, required int limit}) => {
    'status': list.status,
    if (list == GroupPeopleList.admins) 'admins': 'true',
    if (search.trim().isNotEmpty) 'search': search.trim(),
    for (final e in filters.entries)
      if (e.value.isNotEmpty) e.key.key: [...e.value],
    'page': page,
    'limit': limit,
  };

  GroupPeopleQuery copyWith({String? search, Map<GroupPeopleFilter, List<String>>? filters}) =>
      GroupPeopleQuery(list: list, search: search ?? this.search, filters: filters ?? this.filters);
}

/// The create and edit form's state (GROUPS.md §2.18). A new group starts public and listed, with members' invites
/// on and new posts reviewed (the website's form, `GroupFormDialog.tsx:264`).
class GroupDraft {
  const GroupDraft({
    this.name = '',
    this.description = '',
    this.rules,
    this.location,
    this.logoPath,
    this.coverPath,
    this.visibility = GroupVisibility.public,
    this.listed = true,
    this.postApproval = true,
    this.memberInvites = true,
    this.industries = const [],
    this.topics = const [],
  });

  /// An edit's start: the group as it is.
  factory GroupDraft.of(GroupDetail group) => GroupDraft(
    name: group.name,
    description: group.description ?? '',
    rules: group.rules,
    location: group.location,
    logoPath: group.logoPath,
    coverPath: group.coverPath,
    visibility: group.visibility,
    listed: group.listed,
    postApproval: group.postApproval,
    memberInvites: group.memberInvites,
    industries: group.industries,
    topics: group.topics,
  );

  final String name;
  final String description;
  final String? rules;
  final String? location;

  /// The pictures as stored (`/uploads/x.png`); null or empty for none.
  final String? logoPath;
  final String? coverPath;
  final GroupVisibility visibility;
  final bool listed;
  final bool postApproval;
  final bool memberInvites;

  /// `JOB_INDUSTRIES` keys (at most three).
  final List<String> industries;

  /// As typed (the API keeps them lower-case without "#": [cleanTopics]).
  final List<String> topics;

  /// The topics as the API stores them (`cleanGroupTopics`): trimmed, leading "#" gone, single-spaced, lower-case,
  /// cut to 40 characters, once each, at most five.
  List<String> get cleanTopics {
    final seen = <String>[];
    for (final raw in topics) {
      var t = raw.trim().replaceFirst(RegExp(r'^#+'), '').replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
      if (t.length > 40) t = t.substring(0, 40);
      t = t.trim();
      if (t.isNotEmpty && !seen.contains(t)) seen.add(t);
    }
    return seen.take(5).toList();
  }

  /// The name as the API stores it: trimmed, its runs of space made one.
  String get cleanName => name.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// The body of `POST /groups`: blank optional fields left out, `listed` always true for a public group, nothing
  /// ever null.
  Map<String, Object> toCreateJson() => {
    'name': cleanName,
    'description': description.trim(),
    'visibility': visibility.api,
    'listed': visibility == GroupVisibility.public || listed,
    'postApproval': postApproval,
    'memberInvites': memberInvites,
    'industries': [...industries],
    'topics': cleanTopics,
    if (_filled(rules)) 'rules': rules!.trim(),
    if (_filled(location)) 'location': location!.trim(),
    if (_filled(logoPath)) 'logoUrl': logoPath!.trim(),
    if (_filled(coverPath)) 'coverUrl': coverPath!.trim(),
  };

  /// The body of `PATCH /groups/:slug` for an edit of [before]: only what changed; never `visibility` (a group's
  /// type is fixed) and never null (the API answers 500 to some nulls, API §9.2): a removed picture, rules or
  /// location is `''`. `listed` only for a private group (a public one is always listed).
  Map<String, Object> changesFrom(GroupDetail before) {
    final out = <String, Object>{};
    void text(String key, String? now, String? was) {
      final n = (now ?? '').trim();
      if (n != (was ?? '').trim()) out[key] = n;
    }

    if (cleanName != before.name) out['name'] = cleanName;
    text('description', description, before.description);
    text('rules', rules, before.rules);
    text('location', location, before.location);
    text('logoUrl', logoPath, before.logoPath);
    text('coverUrl', coverPath, before.coverPath);
    if (before.isPrivate && listed != before.listed) out['listed'] = listed;
    if (postApproval != before.postApproval) out['postApproval'] = postApproval;
    if (memberInvites != before.memberInvites) out['memberInvites'] = memberInvites;
    if (!_sameList(industries, before.industries)) out['industries'] = [...industries];
    final topicsNow = cleanTopics;
    if (!_sameList(topicsNow, before.topics)) out['topics'] = topicsNow;
    return out;
  }

  /// This draft with some fields changed. A `clear…` flag empties a field (a null argument keeps it).
  GroupDraft copyWith({
    String? name,
    String? description,
    String? rules,
    String? location,
    String? logoPath,
    String? coverPath,
    GroupVisibility? visibility,
    bool? listed,
    bool? postApproval,
    bool? memberInvites,
    List<String>? industries,
    List<String>? topics,
    bool clearRules = false,
    bool clearLocation = false,
    bool clearLogo = false,
    bool clearCover = false,
  }) => GroupDraft(
    name: name ?? this.name,
    description: description ?? this.description,
    rules: clearRules ? null : (rules ?? this.rules),
    location: clearLocation ? null : (location ?? this.location),
    logoPath: clearLogo ? null : (logoPath ?? this.logoPath),
    coverPath: clearCover ? null : (coverPath ?? this.coverPath),
    visibility: visibility ?? this.visibility,
    listed: listed ?? this.listed,
    postApproval: postApproval ?? this.postApproval,
    memberInvites: memberInvites ?? this.memberInvites,
    industries: industries ?? this.industries,
    topics: topics ?? this.topics,
  );

  static bool _filled(String? value) => value != null && value.trim().isNotEmpty;

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
