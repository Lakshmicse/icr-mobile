import '../../../core/config.dart';
import '../../feed/feed_models.dart';
import '../../feed/forum_json.dart' show ForumJson;
import 'group_models.dart';

/// The groups API's JSON (`packages/shared/src/groups.ts`, API §2) as the app's models: one mapping for the
/// repository, the demo and the tests, so a group reads the same in every list and on its page.
///
/// Every mapper tolerates a missing field (HOME_TIMELINE §1.14): a missing boolean is false, a missing list empty, a
/// missing count 0; `listed` absent is true, `visibility` absent is public, `joinApproval` absent is how a new group
/// starts (ADMIN for a private one, ANYONE for a public one). Blank words read as none. Pictures are kept twice: the
/// stored path and the address to draw ([AppConfig.absoluteUrl], as `ForumJson` draws them).
class GroupJson {
  const GroupJson({required this.apiBase});

  /// The API's base URL, for turning `/uploads/...` paths into addresses.
  final String apiBase;

  // --- groups ------------------------------------------------------------------------------------------------------

  /// A card (`GroupCardDto`).
  GroupSummary summary(Map<String, dynamic> json) {
    final visibility = GroupVisibility.fromApi(json['visibility']);
    return GroupSummary(
      id: json['id'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: text(json['description']),
      logoPath: text(json['logoUrl']),
      coverPath: text(json['coverUrl']),
      logo: picture(json['logoUrl']),
      cover: picture(json['coverUrl']),
      visibility: visibility,
      listed: json['listed'] != false,
      topics: strings(json['topics']),
      industries: strings(json['industries']),
      location: text(json['location']),
      memberCount: count(json['memberCount']),
      joinApproval: groupJoinApprovalFromApi(json['joinApproval'], isPrivate: visibility == GroupVisibility.private),
      viewerRole: GroupRole.fromApi(json['viewerRole']),
      viewerStatus: GroupStanding.fromApi(json['viewerStatus']),
    );
  }

  /// A group's page (`GroupDto`).
  GroupDetail detail(Map<String, dynamic> json) {
    final card = summary(json);
    final waiting = map(json['waiting']);
    final connections = map(json['connections']);
    final rules = map(json['joinRules']);
    final activity = map(json['activity']);
    final owner = map(json['owner']);
    return GroupDetail(
      id: card.id,
      slug: card.slug,
      name: card.name,
      description: card.description,
      logoPath: card.logoPath,
      coverPath: card.coverPath,
      logo: card.logo,
      cover: card.cover,
      visibility: card.visibility,
      listed: card.listed,
      topics: card.topics,
      industries: card.industries,
      location: card.location,
      memberCount: card.memberCount,
      joinApproval: card.joinApproval,
      viewerRole: card.viewerRole,
      viewerStatus: card.viewerStatus,
      rules: text(json['rules']),
      postApproval: json['postApproval'] == true,
      memberInvites: json['memberInvites'] == true,
      createdAt: date(json['createdAt']),
      owner: owner == null ? null : person(owner),
      admins: [for (final m in maps(json['admins'])) member(m)],
      viewer: viewer(map(json['viewer'])),
      waiting: waiting == null
          ? null
          : GroupWaiting(requests: count(waiting['requests']), heldPosts: count(waiting['heldPosts'])),
      connections: connections == null
          ? const GroupConnections()
          : GroupConnections(
              count: count(connections['count']),
              people: [for (final p in maps(connections['people'])) person(p)],
            ),
      joinRules: rules == null ? null : joinRules(rules),
      welcomeNote: text(json['welcomeNote']),
      activity: activity == null
          ? null
          : GroupActivityBadge(
              earned: activity['earned'] == true,
              posts: count(activity['posts']),
              contributors: count(activity['contributors']),
              days: count(activity['days'], fallback: 30),
              targetPosts: count(activity['targetPosts'], fallback: 5),
              targetContributors: count(activity['targetContributors'], fallback: 3),
            ),
    );
  }

  /// What the reader may do (`GroupViewerDto`); every flag false when absent.
  GroupViewer viewer(Map<String, dynamic>? json) {
    if (json == null) return const GroupViewer();
    return GroupViewer(
      role: GroupRole.fromApi(json['role']),
      status: GroupStanding.fromApi(json['status']),
      canReadPosts: json['canReadPosts'] == true,
      canPost: json['canPost'] == true,
      canSeeMembers: json['canSeeMembers'] == true,
      canInvite: json['canInvite'] == true,
      canManage: json['canManage'] == true,
      canAdminister: json['canAdminister'] == true,
      postsHeld: json['postsHeld'] == true,
      postNotices: json['postNotices'] == true,
    );
  }

  /// A suggestion (`GroupSuggestionDto`).
  SuggestedGroup suggestion(Map<String, dynamic> json) {
    final card = summary(json);
    final reason = map(json['reason']);
    return SuggestedGroup(
      id: card.id,
      slug: card.slug,
      name: card.name,
      description: card.description,
      logoPath: card.logoPath,
      coverPath: card.coverPath,
      logo: card.logo,
      cover: card.cover,
      visibility: card.visibility,
      listed: card.listed,
      topics: card.topics,
      industries: card.industries,
      location: card.location,
      memberCount: card.memberCount,
      joinApproval: card.joinApproval,
      viewerRole: card.viewerRole,
      viewerStatus: card.viewerStatus,
      score: count(json['score']),
      signal: groupSignalFromApi(reason?['signal']),
      reasonCount: (reason?['count'] as num?)?.toInt(),
      reasonName: text(reason?['name']),
    );
  }

  /// An invitation waiting for the reader (`GroupInvitationDto`).
  GroupInvitation invitation(Map<String, dynamic> json) {
    final by = map(json['invitedBy']);
    return GroupInvitation(
      group: summary(map(json['group']) ?? const {}),
      invitedBy: by == null ? null : person(by),
      invitedAt: date(json['invitedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      needsApproval: json['needsApproval'] == true,
    );
  }

  /// The join setting (`GroupJoinRulesDto`).
  GroupJoinRules joinRules(Map<String, dynamic> json) => GroupJoinRules(
    approval: groupJoinApprovalFromApi(json['approval'], isPrivate: true),
    industries: strings(json['industries']),
    jobTitles: strings(json['jobTitles']),
    skills: strings(json['skills']),
    needsPhoto: json['needsPhoto'] == true,
    minConnections: (json['minConnections'] as num?)?.toInt(),
    maxGroups: (json['maxGroups'] as num?)?.toInt(),
  );

  // --- people ------------------------------------------------------------------------------------------------------

  /// A person (`GroupPersonDto`).
  GroupPerson person(Map<String, dynamic> json) => GroupPerson(
    id: json['id'] as String? ?? '',
    profileSlug: text(json['profileSlug']),
    firstName: json['firstName'] as String? ?? '',
    lastName: json['lastName'] as String? ?? '',
    avatar: picture(json['avatarUrl']),
    headline: text(json['headline']),
    company: text(json['company']),
  );

  /// A row of a people list (`GroupMemberDto`).
  GroupMember member(Map<String, dynamic> json) {
    final p = person(json);
    return GroupMember(
      id: p.id,
      profileSlug: p.profileSlug,
      firstName: p.firstName,
      lastName: p.lastName,
      avatar: p.avatar,
      headline: p.headline,
      company: p.company,
      role: GroupRole.fromApi(json['role']),
      status: GroupStanding.fromApi(json['status']),
      note: text(json['note']),
      since: date(json['since']),
    );
  }

  /// Someone the invite page offers (`GroupInviteCandidateDto`).
  GroupInviteCandidate candidate(Map<String, dynamic> json) {
    final p = person(json);
    return GroupInviteCandidate(
      id: p.id,
      profileSlug: p.profileSlug,
      firstName: p.firstName,
      lastName: p.lastName,
      avatar: p.avatar,
      headline: p.headline,
      company: p.company,
      connected: json['connected'] == true,
      standing: GroupInviteStanding.fromApi(json['standing']),
    );
  }

  // --- glance, facets, analytics, held posts ---------------------------------------------------------------------

  /// Activity and Member highlights for someone outside (`GroupGlanceDto`); a highlight of a filter this app does
  /// not know is left out.
  GroupGlance glance(Map<String, dynamic> json) => GroupGlance(
    newMembers: count(json['newMembers']),
    days: count(json['days'], fallback: 7),
    highlights: [
      for (final h in maps(json['highlights']))
        if (GroupPeopleFilter.fromApi(h['filter']) case final filter?)
          GroupHighlight(filter: filter, value: h['value'] as String? ?? '', count: count(h['count'])),
    ],
  );

  /// The people filters' values (`GroupPeopleFacetsDto`).
  GroupFacets facets(Map<String, dynamic> json) => GroupFacets(
    location: facetValues(json['location']),
    company: facetValues(json['company']),
    industry: facetValues(json['industry']),
    school: facetValues(json['school']),
    title: facetValues(json['title']),
  );

  List<GroupFacetValue> facetValues(Object? json) => [
    for (final v in maps(json))
      if (v['value'] is String) GroupFacetValue(value: v['value'] as String, count: count(v['count'])),
  ];

  /// A period's figures (`GroupAnalyticsDto`).
  GroupAnalytics analytics(Map<String, dynamic> json) => GroupAnalytics(
    days: count(json['days'], fallback: 15),
    timeZone: json['timeZone'] as String? ?? 'Asia/Kolkata',
    totals: figures(map(json['totals']) ?? const {}),
    series: [
      for (final d in maps(json['series']))
        if (DateTime.tryParse(d['day'] as String? ?? '') case final day?) GroupDay(day: day, figures: figures(d)),
    ],
  );

  GroupFigures figures(Map<String, dynamic> json) => GroupFigures(
    activeMembers: count(json['activeMembers']),
    newMembers: count(json['newMembers']),
    posts: count(json['posts']),
    postViews: count(json['postViews']),
  );

  /// A post waiting for a manager (`GroupHeldPostDto`), whole, as the group would see it: `imageUrls` holds only the
  /// post's own pictures (`imageIds`), so the pictures and videos set in its body are read from `bodyHtml` as well (a
  /// post's video lives only there: the post box writes `<video src="/uploads/…">`). Each picture and video once.
  GroupHeldPost heldPost(Map<String, dynamic> json) {
    final author = map(json['author']);
    final poll = map(json['poll']);
    final body = json['bodyHtml'] as String? ?? '';
    final images = <FeedPicture>[];
    for (final path in [...strings(json['imageUrls']), ...ForumJson.imageSources(body)]) {
      final photo = picture(path);
      if (photo != null && images.every((p) => p.url != photo.url)) images.add(photo);
    }
    final videos = <String>[];
    for (final src in ForumJson.videoSources(body)) {
      final url = AppConfig.absoluteUrl(src.trim(), apiBase: apiBase);
      if (url != null && !videos.contains(url)) videos.add(url);
    }
    return GroupHeldPost(
      id: json['id'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      title: json['title'] as String? ?? '',
      excerpt: json['excerpt'] as String? ?? '',
      author: author == null ? null : person(author),
      createdAt: date(json['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      bodyHtml: body,
      images: images,
      videos: videos,
      fileName: text(json['fileName']),
      pollQuestion: text(poll?['question']),
      pollOptions: strings(poll?['options']),
    );
  }

  // --- elsewhere -----------------------------------------------------------------------------------------------------

  /// A place the reader may post to (`ForumThreadGroupDto`, `GET /forum/groups/mine`): a chapter, a council or a
  /// member group. Null for a row without an id.
  FeedGroupRef? place(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) return null;
    return FeedGroupRef(
      id: id,
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String? ?? '',
      kind: switch (json['kind']) {
        'CHAPTER' => FeedGroupKind.chapter,
        'COUNCIL' => FeedGroupKind.council,
        _ => FeedGroupKind.group,
      },
      isPrivate: json['private'] == true,
      logo: picture(json['logoUrl']),
    );
  }

  /// The welcome note among a page of the reader's notifications (`GET /notifications`, `NotificationDto`): the
  /// newest `group_welcome` row whose link is the group's page (`/groups/<slug>`, decision 39 a), its body the note.
  /// Null when there is none.
  GroupWelcome? welcomeIn(Map<String, dynamic> page, String slug) {
    GroupWelcome? best;
    for (final row in maps(page['data'])) {
      if (row['type'] != 'group_welcome') continue;
      final link = Uri.tryParse(row['link'] as String? ?? '');
      if (link == null || link.path != '/groups/$slug') continue;
      final note = text(row['body']);
      final at = date(row['createdAt']);
      if (note == null || at == null) continue;
      if (best == null || at.isAfter(best.receivedAt)) best = GroupWelcome(note: note, receivedAt: at);
    }
    return best;
  }

  /// One page of a list (`{ data, meta }`), each row read by [row].
  GroupListPage<T> page<T>(Map<String, dynamic> json, T Function(Map<String, dynamic> row) row, {int asked = 1}) {
    final meta = map(json['meta']) ?? const {};
    final rows = maps(json['data']);
    return GroupListPage<T>(
      items: [for (final r in rows) row(r)],
      page: (meta['page'] as num?)?.toInt() ?? asked,
      total: (meta['total'] as num?)?.toInt() ?? rows.length,
      hasNext: meta['hasNext'] == true,
    );
  }

  // --- small readers -------------------------------------------------------------------------------------------------

  /// A stored picture (`/uploads/x.png` or an absolute https address) as an address to draw; null for none.
  FeedPicture? picture(Object? value) {
    final url = value is String ? AppConfig.absoluteUrl(value.trim(), apiBase: apiBase) : null;
    return url == null ? null : FeedPicture.network(url);
  }

  /// Words, or null when absent or blank.
  static String? text(Object? value) => value is String && value.trim().isNotEmpty ? value : null;

  /// A count; [fallback] when absent.
  static int count(Object? value, {int fallback = 0}) => value is num ? value.toInt() : fallback;

  static DateTime? date(Object? value) => value is String ? DateTime.tryParse(value) : null;

  static List<String> strings(Object? value) => [
    for (final v in value is List ? value : const [])
      if (v is String) v,
  ];

  static Map<String, dynamic>? map(Object? value) => value is Map<String, dynamic> ? value : null;

  static List<Map<String, dynamic>> maps(Object? value) => [
    for (final v in value is List ? value : const [])
      if (v is Map<String, dynamic>) v,
  ];
}
