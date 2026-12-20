/// What the Home timeline reads besides the posts themselves (`docs/timeline/HOME_TIMELINE.md`, `api_contract.md`):
/// why a post was ranked for the reader, where the reader stands to the people on screen, the rows between the
/// posts, a page of the feed, what the server can do, and what the reader did on screen.
///
/// Pure data: no widgets and no words a card draws beyond the facts (`contextLine` names who and what, the card words
/// it). The JSON is read in `ForumJson` (posts and reasons) and `ApiTimelineRepository` (the rest).
library;

import '../../../core/config.dart';
import '../../feed/feed_models.dart';
import '../../feed/forum_json.dart' show ForumJson;
import '../../forum/forum_models.dart' show ForumAttachment, ForumReactor;

// --- why a post is on the timeline -------------------------------------------------------------------------------

/// The strongest tie between the reader and a post (`TimelineReasonDto.source`), in the server's precedence: own,
/// written to one of their groups, a connection's, someone they follow, something their network reacted to or
/// commented on, a followed hashtag, a colleague's, a second-degree author's, a topic they like, popular, or the
/// discovery tail. [unknown] is a source a later server adds.
enum TimelineSource {
  own,
  connection,
  following,
  group,
  colleague,
  network,
  mutual,
  hashtag,
  recommended,
  popular,
  discover,
  unknown,
}

TimelineSource timelineSourceFromApi(Object? value) => switch (value) {
  'OWN' => TimelineSource.own,
  'CONNECTION' => TimelineSource.connection,
  'FOLLOWING' => TimelineSource.following,
  'GROUP' => TimelineSource.group,
  'COLLEAGUE' => TimelineSource.colleague,
  'NETWORK' => TimelineSource.network,
  'MUTUAL' => TimelineSource.mutual,
  'HASHTAG' => TimelineSource.hashtag,
  'RECOMMENDED' => TimelineSource.recommended,
  'POPULAR' => TimelineSource.popular,
  'DISCOVER' => TimelineSource.discover,
  _ => TimelineSource.unknown,
};

/// What the [TimelineReason.actor] of a NETWORK post did.
enum TimelineAction { reacted, commented }

/// Why the timeline ranked a post for the reader (`TimelineReasonDto`). Every key is always sent; [reaction] and
/// [followedBy] only by the LinkedIn pass (portal `main` sends neither).
class TimelineReason {
  const TimelineReason({
    required this.source,
    this.actor,
    this.action,
    this.reaction,
    this.followedBy,
    this.topic,
    this.group,
    this.inGroup = false,
    this.degree,
    this.mutualCount = 0,
  });

  final TimelineSource source;

  /// NETWORK only: the person the reader knows who reacted to or commented on it (the latest of them).
  final FeedAuthor? actor;
  final TimelineAction? action;

  /// NETWORK and reacted: the actor's reaction; null when the server did not say (it then reads as a Like).
  final ReactionKind? reaction;

  /// MUTUAL only: a shared connection who follows the second-degree author.
  final FeedAuthor? followedBy;

  /// HASHTAG: the followed tag (no "#"); RECOMMENDED: the tag or category the reader likes.
  final String? topic;

  /// GROUP: the group's, chapter's or council's name.
  final String? group;

  /// GROUP: the post was written to that group (false: the author merely shares a chapter or council with them).
  final bool inGroup;

  /// 1 connected, 2 with shared connections, null otherwise.
  final int? degree;
  final int mutualCount;

  /// The facts of the line LinkedIn draws above the post, as the website words them (`TimelineCard.tsx`
  /// `ContextLine`): NETWORK with an actor `<name> likes this` (or celebrates, supports, loves, finds this insightful
  /// or funny, by [reaction]; a comment `<name> commented on this`); MUTUAL with [followedBy] `Followed by <name>`;
  /// HASHTAG with a topic `Because you follow #<topic>`; MUTUAL without, RECOMMENDED, POPULAR and DISCOVER
  /// "Suggested". Null (no line) for own, connection, following, group and colleague posts, for NETWORK without an
  /// actor or HASHTAG without a topic, and for a source this app does not know.
  ContextLine? get contextLine {
    switch (source) {
      case TimelineSource.network:
        final who = actor;
        if (who == null) return null;
        return action == TimelineAction.commented
            ? ContextLine(ContextLineKind.commented, person: who)
            : ContextLine(ContextLineKind.reacted, person: who, reaction: reaction ?? ReactionKind.like);
      case TimelineSource.mutual:
        final by = followedBy;
        return by == null
            ? const ContextLine(ContextLineKind.suggested)
            : ContextLine(ContextLineKind.followedBy, person: by);
      case TimelineSource.hashtag:
        final tag = topic?.trim();
        return tag == null || tag.isEmpty ? null : ContextLine(ContextLineKind.hashtag, topic: tag);
      case TimelineSource.recommended:
      case TimelineSource.popular:
      case TimelineSource.discover:
        return const ContextLine(ContextLineKind.suggested);
      case TimelineSource.own:
      case TimelineSource.connection:
      case TimelineSource.following:
      case TimelineSource.group:
      case TimelineSource.colleague:
      case TimelineSource.unknown:
        return null;
    }
  }
}

/// What the line above a post says (the card words it, in LinkedIn's English):
/// * [reacted]: `<person> likes this` / "celebrates this" / "supports this" / "loves this" / "finds this insightful" /
///   "finds this funny", by [ContextLine.reaction];
/// * [commented]: `<person> commented on this`;
/// * [followedBy]: `Followed by <person>`;
/// * [hashtag]: `Because you follow #<topic>`;
/// * [suggested]: "Suggested";
/// * [reposted]: `<person> reposted this`, over a wordless repost's original.
enum ContextLineKind { reacted, commented, followedBy, hashtag, suggested, reposted }

/// The facts of the line above a post: what kind of line, who it names (with their photo for the 24 dp face), the
/// reaction they gave, or the hashtag.
class ContextLine {
  const ContextLine(this.kind, {this.person, this.reaction, this.topic});

  final ContextLineKind kind;
  final FeedAuthor? person;
  final ReactionKind? reaction;
  final String? topic;
}

/// The line above a timeline item, for the reader [viewerId]: `<name> reposted this` over a wordless repost (whatever
/// the reason), none on the reader's own posts, else the reason's line ([TimelineReason.contextLine]).
ContextLine? contextLineOf(FeedPost item, {String? viewerId}) {
  if (item.original != null) return ContextLine(ContextLineKind.reposted, person: item.author);
  if (viewerId != null && item.author.id == viewerId) return null;
  return item.reason?.contextLine;
}

/// A post's age as LinkedIn and the website word it (`useShortAgo`): "now" under a minute, then "25m", "21h", "3d",
/// "2w" (under 30 days), "4mo" (under a year, at least 1), "1yr".
String postAge(DateTime at, DateTime now) {
  final minutes = now.difference(at).inMinutes;
  if (minutes < 1) return 'now';
  if (minutes < 60) return '${minutes}m';
  final hours = minutes ~/ 60;
  if (hours < 24) return '${hours}h';
  final days = hours ~/ 24;
  if (days < 7) return '${days}d';
  if (days < 30) return '${days ~/ 7}w';
  if (days < 365) return '${days ~/ 30 < 1 ? 1 : days ~/ 30}mo';
  return '${days ~/ 365}yr';
}

/// A post's address on the website (`/community/<slug>`, `#reply-<id>` for one of its comments). With [medium] it
/// carries the website's share tags (`utm_source=share_via&utm_medium=<medium>&utm_content=discussion`, as
/// `shareLink.ts` builds Copy link's); without, it is the plain address the Send sheet puts in a message.
Uri postUrl(FeedPost post, {String? replyId, String? medium}) {
  final page = AppConfig.sitePage('/community/${post.slug}');
  final tagged = medium == null
      ? page
      : page.replace(queryParameters: {'utm_source': 'share_via', 'utm_medium': medium, 'utm_content': 'discussion'});
  return replyId == null ? tagged : tagged.replace(fragment: 'reply-$replyId');
}

// --- where the reader stands to a member -------------------------------------------------------------------------

/// Where the reader stands to a member (`ConnectionRelationDto.state`). An invitation the reader ignored reads as
/// [none] to them; one they sent and were ignored on still reads [invitedByMe].
enum RelationState { self, connected, invitedByMe, invitedMe, none }

RelationState relationStateFromApi(Object? value) => switch (value) {
  'SELF' => RelationState.self,
  'CONNECTED' => RelationState.connected,
  'INVITED_BY_ME' => RelationState.invitedByMe,
  'INVITED_ME' => RelationState.invitedMe,
  _ => RelationState.none,
};

/// The reader's relation to a member (`GET /network/relations?ids=`, one per id; `GET /network/relation/:id`).
class Relation {
  const Relation({
    required this.state,
    this.degree,
    this.mutualCount = 0,
    this.mutuals = const [],
    this.invitationId,
    this.connections = 0,
  });

  final RelationState state;

  /// 1, 2 or 3; null out of network, signed out or for the reader themselves.
  final int? degree;
  final int mutualCount;

  /// The first shared connections (up to three).
  final List<FeedAuthor> mutuals;

  /// The open invitation between the two: theirs ([RelationState.invitedMe]) or the reader's ([invitedByMe]).
  final String? invitationId;

  /// How many connections they have (public profiles only).
  final int connections;

  bool get isConnected => state == RelationState.connected;

  /// "Connect" is on offer: nothing open between the two.
  bool get canConnect => state == RelationState.none;

  /// The degree beside a name, as the website draws it (`DegreeTag`): nothing for the reader themselves, else "1st",
  /// "2nd", or "3rd+" (out of network reads 3rd+ too, `degree ?? 3`).
  String? get degreeLabel {
    if (state == RelationState.self) return null;
    return switch (degree) {
      1 => '1st',
      2 => '2nd',
      _ => '3rd+',
    };
  }
}

/// What sending an invitation did (`POST /network/invitations`): it went out, or they had already invited the
/// reader and the two are now connected.
enum ConnectOutcome { sent, connected }

class ConnectResult {
  const ConnectResult({required this.outcome, this.relation});

  final ConnectOutcome outcome;
  final Relation? relation;
}

// --- the rows between posts -------------------------------------------------------------------------------------

/// A row of records between posts (`TimelineRailDto.kind`).
enum RailKind { jobs, learning, marketplace, mentors }

RailKind? railKindFromApi(Object? value) => switch (value) {
  'jobs' => RailKind.jobs,
  'learning' => RailKind.learning,
  'marketplace' => RailKind.marketplace,
  'mentors' => RailKind.mentors,
  _ => null,
};

extension RailKindFacts on RailKind {
  /// The module's title (`timeline.TimelineRail.titles`).
  String get title => switch (this) {
    RailKind.jobs => 'Popular jobs',
    RailKind.learning => 'Popular in Learning',
    RailKind.marketplace => 'Popular on the Market Place',
    RailKind.mentors => 'Popular mentors',
  };

  /// Where "Show all" goes on the website (`TIMELINE_RAIL_ROUTES`); the app opens the matching tab instead.
  String get sitePath => switch (this) {
    RailKind.jobs => '/jobs',
    RailKind.learning => '/learning',
    RailKind.marketplace => '/vendors',
    RailKind.mentors => '/mentorship/mentors',
  };
}

/// A rail record's figure (`stat.kind`).
enum RailStatKind { applicants, learners, saves, followers, rating }

class RailStat {
  const RailStat({required this.kind, required this.value});

  final RailStatKind kind;
  final num value;

  /// The website's words (`timeline.TimelineRail.stats`): "Applied by 2 members", "1 learner", "3 saves",
  /// "2 followers", "Rated 4.7".
  String get text {
    final n = value.round();
    final shown = groupedNumber(n);
    return switch (kind) {
      RailStatKind.applicants => 'Applied by $shown ${n == 1 ? 'member' : 'members'}',
      RailStatKind.learners => '$shown ${n == 1 ? 'learner' : 'learners'}',
      RailStatKind.saves => '$shown ${n == 1 ? 'save' : 'saves'}',
      RailStatKind.followers => '$shown ${n == 1 ? 'follower' : 'followers'}',
      RailStatKind.rating => 'Rated ${value.toStringAsFixed(1)}',
    };
  }
}

/// Why a rail record is there (`reason.signal`).
enum RailSignal { network, interest, followers, popular, isNew }

class RailReason {
  const RailReason({required this.signal, this.count, this.topic});

  final RailSignal signal;
  final int? count;
  final String? topic;

  /// The website's words (`timeline.TimelineRail.reasons`): "1 person in your contacts", "Because you follow ESG",
  /// "Chosen by 2 members", "Popular on ICR", "New on ICR".
  String get text {
    final n = count ?? 0;
    final shown = groupedNumber(n);
    return switch (signal) {
      RailSignal.network => '$shown ${n == 1 ? 'person' : 'people'} in your contacts',
      RailSignal.interest => topic == null || topic!.isEmpty ? 'Popular on ICR' : 'Because you follow $topic',
      RailSignal.followers => 'Chosen by $shown ${n == 1 ? 'member' : 'members'}',
      RailSignal.popular => 'Popular on ICR',
      RailSignal.isNew => 'New on ICR',
    };
  }
}

/// One record in a rail: a job, a course, a supplier or a mentor (`TimelineRailItemDto`).
class RailItem {
  const RailItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.href,
    this.subtitle,
    this.meta,
    this.picture,
    this.stat,
    this.reason = const RailReason(signal: RailSignal.popular),
  });

  final String id;
  final RailKind kind;

  /// The job's title, the course's, the supplier's company name, the mentor's name.
  final String title;

  /// The company, the institute, the listing's headline, the mentor's headline.
  final String? subtitle;

  /// The city, the course's duration, the mentor's first competency.
  final String? meta;

  /// The company's logo, the course's cover, the mentor's photo.
  final FeedPicture? picture;

  /// The record's page on the website (`/jobs/<id>`, `/companies/<id>`…): the app's site router opens its screen.
  final String href;
  final RailStat? stat;
  final RailReason reason;

  /// "Hyderabad · Applied by 2 members": the meta and the figure on one line, either alone when the other is missing.
  String? get metaLine {
    final parts = [if (meta != null && meta!.trim().isNotEmpty) meta!.trim(), if (stat != null) stat!.text];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

/// A rail with its records (up to 8, the best of the member's candidates). The API leaves an empty one out.
class RailRow {
  const RailRow({required this.kind, required this.items});

  final RailKind kind;
  final List<RailItem> items;
}

// --- people you may know ----------------------------------------------------------------------------------------

/// Why a person is suggested (`SuggestionReasonDto.signal`).
enum SuggestionSignal { mutual, company, school, group, followsYou, youFollow, active, unknown }

SuggestionSignal suggestionSignalFromApi(Object? value) => switch (value) {
  'MUTUAL' => SuggestionSignal.mutual,
  'COMPANY' => SuggestionSignal.company,
  'SCHOOL' => SuggestionSignal.school,
  'GROUP' => SuggestionSignal.group,
  'FOLLOWS_YOU' => SuggestionSignal.followsYou,
  'YOU_FOLLOW' => SuggestionSignal.youFollow,
  'ACTIVE' => SuggestionSignal.active,
  _ => SuggestionSignal.unknown,
};

class SuggestionReason {
  const SuggestionReason({required this.signal, this.count, this.name, this.image});

  final SuggestionSignal signal;
  final int? count;

  /// The company, school or group shared.
  final String? name;

  /// That place's logo or cover (the LinkedIn pass).
  final FeedPicture? image;
}

/// Where the reader's invitation to a suggested person stands.
enum ConnectState { none, pending, connected }

/// Someone in "People you may know" (`ConnectionSuggestionDto`).
class PersonSuggestion {
  const PersonSuggestion({
    required this.person,
    required this.reason,
    this.profileSlug,
    this.company,
    this.cover,
    this.score = 0,
    this.mutualCount = 0,
    this.mutuals = const [],
    this.state = ConnectState.none,
    this.invitationId,
  });

  /// The person: id, name, headline and photo.
  final FeedAuthor person;
  final String? profileSlug;

  /// Their current company's name.
  final String? company;
  final FeedPicture? cover;
  final int score;
  final SuggestionReason reason;
  final int mutualCount;

  /// The first shared connection (the LinkedIn pass sends at most one).
  final List<FeedAuthor> mutuals;

  /// Where the reader's invitation stands: "Connect", "Pending" or connected.
  final ConnectState state;

  /// The reader's open invitation to them, for withdrawing it.
  final String? invitationId;

  String get id => person.id;

  /// The line under the name: the headline, else the company (the website's tile).
  String? get subtitle => person.headline?.trim().isNotEmpty == true ? person.headline : company;

  /// The reason line, worded as the website's tile words it (`SuggestionParts.tsx`, `community.SuggestionReason`):
  /// a shared connection first ("Asha is a mutual connection", "Asha and 3 other mutual connections"), else
  /// "12 mutual connections", `Also at <company>`, `Also studied at <school>`, `Also in <group>`, "Follows you",
  /// "You follow them", "Active in the Community"; null for a reason this app does not know.
  String? get reasonLine {
    if (mutuals.isNotEmpty) {
      final first = mutuals.first.firstName;
      final others = (mutualCount > 0 ? mutualCount : mutuals.length) - 1;
      if (others <= 0) return '$first is a mutual connection';
      return '$first and $others other mutual ${others == 1 ? 'connection' : 'connections'}';
    }
    final n = reason.count ?? mutualCount;
    final name = reason.name?.trim();
    return switch (reason.signal) {
      SuggestionSignal.mutual => '${groupedNumber(n)} mutual ${n == 1 ? 'connection' : 'connections'}',
      SuggestionSignal.company => name == null || name.isEmpty ? 'From a company you know' : 'Also at $name',
      SuggestionSignal.school => name == null || name.isEmpty ? 'Studied where you did' : 'Also studied at $name',
      SuggestionSignal.group => name == null || name.isEmpty ? 'In a group you belong to' : 'Also in $name',
      SuggestionSignal.followsYou => 'Follows you',
      SuggestionSignal.youFollow => 'You follow them',
      SuggestionSignal.active => 'Active in the Community',
      SuggestionSignal.unknown => null,
    };
  }

  PersonSuggestion copyWith({ConnectState? state, String? invitationId, bool clearInvitation = false}) =>
      PersonSuggestion(
        person: person,
        reason: reason,
        profileSlug: profileSlug,
        company: company,
        cover: cover,
        score: score,
        mutualCount: mutualCount,
        mutuals: mutuals,
        state: state ?? this.state,
        invitationId: clearInvitation ? null : (invitationId ?? this.invitationId),
      );
}

// --- groups you may like ----------------------------------------------------------------------------------------

/// How people join a group (`GroupCardDto.joinApproval`, the LinkedIn pass): at once, at once when they meet its
/// criteria, or by its managers' approval (the website then asks for a note first).
enum GroupJoinApproval { anyone, criteria, admin }

/// Why a group is suggested (`GroupSuggestionReasonDto.signal`).
enum GroupSignal { connections, topic, popular, unknown }

/// Where the reader stands with a suggested group.
enum GroupJoinState { none, requested, joined }

/// What joining did (`POST /groups/:slug/join`).
enum GroupJoinOutcome { joined, requested }

/// A group in "Groups you may like" (`GroupSuggestionDto`).
class GroupSuggestion {
  const GroupSuggestion({
    required this.id,
    required this.slug,
    required this.name,
    this.description,
    this.logo,
    this.cover,
    this.isPrivate = false,
    this.memberCount = 0,
    this.location,
    this.joinApproval = GroupJoinApproval.anyone,
    this.signal = GroupSignal.popular,
    this.reasonCount,
    this.reasonName,
    this.state = GroupJoinState.none,
  });

  final String id;
  final String slug;
  final String name;
  final String? description;
  final FeedPicture? logo;
  final FeedPicture? cover;
  final bool isPrivate;
  final int memberCount;
  final String? location;
  final GroupJoinApproval joinApproval;
  final GroupSignal signal;

  /// CONNECTIONS: how many of the reader's connections are members.
  final int? reasonCount;

  /// TOPIC: the topic the group and the reader share.
  final String? reasonName;
  final GroupJoinState state;

  /// Its page on the website (no native group page yet: a known hand-off).
  String get sitePath => '/groups/$slug';

  /// "Public group" / "Private group".
  String get typeLine => isPrivate ? 'Private group' : 'Public group';

  /// "1 member" / "1,204 members".
  String get membersLine => '${groupedNumber(memberCount)} ${memberCount == 1 ? 'member' : 'members'}';

  /// The website's reason (`groups.GroupReason`): "2 of your connections are members", "About ESG, which you
  /// follow", "On a topic you follow", "Popular on ICR".
  String get reasonLine {
    switch (signal) {
      case GroupSignal.connections:
        final n = reasonCount ?? 0;
        return n == 1 ? '1 of your connections is a member' : '${groupedNumber(n)} of your connections are members';
      case GroupSignal.topic:
        final topic = reasonName?.trim();
        return topic == null || topic.isEmpty ? 'On a topic you follow' : 'About $topic, which you follow';
      case GroupSignal.popular:
      case GroupSignal.unknown:
        return 'Popular on ICR';
    }
  }

  GroupSuggestion copyWith({GroupJoinState? state}) => GroupSuggestion(
    id: id,
    slug: slug,
    name: name,
    description: description,
    logo: logo,
    cover: cover,
    isPrivate: isPrivate,
    memberCount: memberCount,
    location: location,
    joinApproval: joinApproval,
    signal: signal,
    reasonCount: reasonCount,
    reasonName: reasonName,
    state: state ?? this.state,
  );
}

// --- a page of the feed, and what the server can do --------------------------------------------------------------

/// The order of the feed (`?sort=`). LinkedIn Android offers no choice: Home asks [top]; the controller keeps the
/// setting for later.
enum TimelineSort { top, recent }

/// One page of `GET /timeline` (`TimelinePageDto`): its posts in the server's order, whether more follow, and the
/// moment page 1 fixed, which every later page sends back (`asOf`) so they are slices of one frozen ranking.
class TimelinePage {
  const TimelinePage({
    required this.posts,
    required this.page,
    required this.hasNext,
    required this.asOf,
    this.total = 0,
  });

  final List<FeedPost> posts;
  final int page;
  final bool hasNext;
  final DateTime? asOf;
  final int total;
}

/// What the server behind the app can do, found once per session. The app runs against dev.icr.org.in (portal
/// `main`) as well as the local API (the LinkedIn pass), and only the second has the batch relations route, mutes,
/// comment sorting, "Who can comment", scheduling, Love and Funny, and the Connections-only audience.
class TimelineCapabilities {
  const TimelineCapabilities({this.linkedinPass = false, this.updates = true, this.probed = false});

  /// `GET /network/relations?ids=<the reader>` answered (not 404): the LinkedIn pass is there. False until the probe
  /// says so, because the dangerous mistake is the other one (portal `main` drops `scheduledFor` and posts at once).
  final bool linkedinPass;

  /// `GET /timeline/updates` exists; a 404 turns it off and with it the "New posts" pill.
  final bool updates;

  /// The probe has answered (either way).
  final bool probed;

  TimelineCapabilities copyWith({bool? linkedinPass, bool? updates, bool? probed}) => TimelineCapabilities(
    linkedinPass: linkedinPass ?? this.linkedinPass,
    updates: updates ?? this.updates,
    probed: probed ?? this.probed,
  );
}

/// What the reader did with one post on screen, sent in batches (`POST /timeline/signals`, at most 50 a request):
/// it was seen (once per post per session), how long it stayed on screen, whether its words were opened ("… more")
/// and whether a photo was opened full size. Never for the reader's own posts.
class TimelineSignal {
  const TimelineSignal({
    required this.threadId,
    this.seen = false,
    this.dwellMs = 0,
    this.expanded = false,
    this.photoOpened = false,
  });

  final String threadId;
  final bool seen;
  final int dwellMs;
  final bool expanded;
  final bool photoOpened;

  /// The DTO entry: `dwellMs` always (0 when only seen), the flags only when set.
  Map<String, Object> toJson() => {
    'threadId': threadId,
    if (seen) 'seen': true,
    'dwellMs': dwellMs,
    if (expanded) 'expanded': true,
    if (photoOpened) 'photoOpened': true,
  };
}

// --- the post box ------------------------------------------------------------------------------------------------

/// What the post box sends for a timeline post (`POST /forum/threads` with kind POST, `PATCH /forum/threads/:id` for
/// an edit; api_contract §5.10–§5.11, the website's `PostComposer`). Media are uploaded first through the forum
/// (`TimelineRepository.forum.upload`) and named here by their stored file name. One kind of media at a time: photos,
/// or one video, or one document; a poll carries none.
///
/// The fields only the LinkedIn pass knows ([imageAlts], [commentScope], [scheduledFor], [pollQuestion]) are sent only
/// to it: portal `main` drops an unknown field without a word, and a dropped `scheduledFor` would put the post up at
/// once (`TimelineController.createPost` refuses that before anything is sent). Two exceptions keep what the reader
/// chose: on `main` a poll's question opens the words instead, and an edit always names a "Connections only" scope.
class PostDraft {
  const PostDraft({
    this.bodyHtml = '',
    this.tags = const [],
    this.imageIds = const [],
    this.imageAlts = const [],
    this.videoId,
    this.document,
    this.audience = PostAudience.anyone,
    this.commentScope = CommentScope.anyone,
    this.scheduledFor,
    this.pollQuestion,
    this.pollOptions = const [],
    this.pollClosesAt,
    this.repostOfId,
    this.topicCategory,
    this.topicSubcategory,
    this.place,
  });

  /// The words as the forum stores them (paragraphs; a mention as `<a href="/members/{id}">@Name</a>`). May be empty
  /// with photos, a video, a document, a poll or a repost.
  final String bodyHtml;

  /// The `#topics` typed in the words, without "#" (at most five are sent, lower-case, spaces as hyphens).
  final List<String> tags;

  /// The photos' stored file names, in order (ten at most), and each one's ALT text in the same order.
  final List<String> imageIds;
  final List<String> imageAlts;

  /// One video's stored file name: set in the body as `<video src="/uploads/<id>" controls></video>`, where the
  /// website and the app's older posts carry theirs.
  final String? videoId;

  /// A PDF, Word or Excel file under the words.
  final ForumAttachment? document;
  final PostAudience audience;
  final CommentScope commentScope;

  /// When the post goes up (10 minutes to 3 months ahead); null posts it now.
  final DateTime? scheduledFor;

  /// A poll: its question, two to four options and when it closes.
  final String? pollQuestion;
  final List<String> pollOptions;
  final DateTime? pollClosesAt;

  /// "Repost with thoughts": the post this one carries (the first post, for a repost of a repost), filed under its
  /// topic when it has one.
  final String? repostOfId;
  final String? topicCategory;
  final String? topicSubcategory;

  /// Where the post goes besides the timeline (GROUPS.md §2.21): one of the reader's member groups, chapters or
  /// councils, sent as `groupId`, `chapterId` or `councilId` by its kind, with the audience ANYONE (the API forces it
  /// for a placed post; api_contract §5.2). Null posts to the timeline. An edit never sends it: a post's place is
  /// fixed once it is written.
  final FeedGroupRef? place;

  /// The body key that names a place of [kind] (`CreateForumThreadDto`: one of the three at most).
  static String placeKey(FeedGroupKind kind) => switch (kind) {
    FeedGroupKind.group => 'groupId',
    FeedGroupKind.chapter => 'chapterId',
    FeedGroupKind.council => 'councilId',
  };

  /// The tags as the API keeps them.
  List<String> get _tags => [
    for (final t in tags.take(5))
      if (t.replaceFirst('#', '').trim().isNotEmpty)
        t.replaceFirst('#', '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-'),
  ];

  String get _body => videoId == null ? bodyHtml : '$bodyHtml<video src="/uploads/$videoId" controls></video>';

  bool get _hasAlts => imageAlts.any((a) => a.trim().isNotEmpty);

  /// The body of `POST /forum/threads`.
  Map<String, Object?> toCreateJson({required bool linkedinPass}) {
    final options = [
      for (final o in pollOptions)
        if (o.trim().isNotEmpty) o.trim(),
    ];
    final question = options.isEmpty ? '' : pollQuestion?.trim() ?? '';
    // Portal `main` keeps no poll question (it drops `pollQuestion` without a word), so there the question opens the
    // post's words: main titles the post by it, as the LinkedIn pass titles a poll-only post, and every screen shows
    // it as the words (the poll itself then has none to draw twice).
    final askInWords = !linkedinPass && question.isNotEmpty;
    final at = place;
    return {
      'kind': 'POST',
      'bodyHtml': askInWords ? '${ForumJson.textToHtml(question)}$_body' : _body,
      'tags': _tags,
      if (imageIds.isNotEmpty) 'imageIds': imageIds,
      if (linkedinPass && imageIds.isNotEmpty && _hasAlts) 'imageAlts': imageAlts,
      'uploadId': ?document?.uploadId,
      'fileName': ?document?.fileName,
      'fileSize': ?document?.fileSize,
      // Who reads a placed post is its place's to decide: the website sends ANYONE with it.
      'audience': postAudienceToApi(at == null ? audience : PostAudience.anyone),
      if (at != null) placeKey(at.kind): at.id,
      if (linkedinPass) 'commentScope': commentScopeToApi(commentScope),
      'commentsOff': commentScope == CommentScope.nobody,
      if (linkedinPass && scheduledFor != null) 'scheduledFor': scheduledFor!.toUtc().toIso8601String(),
      if (options.isNotEmpty) ...{
        if (linkedinPass && question.isNotEmpty) 'pollQuestion': question,
        'pollOptions': options,
        'pollClosesAt': ?pollClosesAt?.toUtc().toIso8601String(),
      },
      'repostOfId': ?repostOfId,
      if (topicCategory != null) ...{'topicCategory': topicCategory, 'topicSubcategory': topicSubcategory},
    };
  }

  /// The body of `PATCH /forum/threads/:id` for the reader's own post: everything but the poll, the repost, the
  /// schedule and the [place], which an edit cannot change. [removeDocument] takes the post's document off
  /// (`uploadId: null`, which both servers store).
  Map<String, Object?> toUpdateJson({required bool linkedinPass, bool removeDocument = false}) => {
    'bodyHtml': _body,
    'tags': _tags,
    'imageIds': imageIds,
    // Every photo's text, '' where it has none: without the list the LinkedIn pass keeps each photo's old text, so
    // text the reader took off would come back.
    if (linkedinPass) 'imageAlts': imageAlts,
    if (document != null) ...{
      'uploadId': document!.uploadId,
      'fileName': document!.fileName,
      'fileSize': document!.fileSize,
    } else if (removeDocument) ...{
      'uploadId': null,
      'fileName': null,
      'fileSize': null,
    },
    'audience': postAudienceToApi(audience),
    // "Connections only" can only have come from the LinkedIn pass (portal `main` sends no scope, and the box offers it
    // there only as the post's own), so it is sent even before the server check has answered: `commentsOff: false`
    // alone reads as Anyone on the LinkedIn pass, which would widen the post's comments without a word.
    if (linkedinPass || commentScope == CommentScope.connections) 'commentScope': commentScopeToApi(commentScope),
    'commentsOff': commentScope == CommentScope.nobody,
  };
}

/// A post of the reader's waiting for its time (`GET /forum/scheduled-posts`, the LinkedIn pass).
class ScheduledPost {
  const ScheduledPost({required this.post, required this.at});

  final FeedPost post;

  /// When it goes up.
  final DateTime at;
}

/// What the post box offers after "#" (`GET /timeline/hashtags`): the tags the reader follows, newest first, and the
/// week's trending ones.
class TimelineHashtags {
  const TimelineHashtags({this.following = const [], this.trending = const []});

  final List<String> following;
  final List<TrendingHashtag> trending;
}

class TrendingHashtag {
  const TrendingHashtag({required this.tag, this.posts = 0, this.following = false});

  /// Lower-case, no "#".
  final String tag;
  final int posts;
  final bool following;
}

// --- comments, reactions, connections ---------------------------------------------------------------------------

/// The order of a post's comments: "Most relevant" (most liked first, newest breaking ties) or "Most recent".
enum ReplySort { relevant, recent }

/// A page of a post's comments (`GET /forum/threads/:slug/replies`): with a sort, top-level comments with their
/// replies nested ([total] counts top-level comments); without, every reply oldest first.
class ReplyPage {
  const ReplyPage({required this.replies, required this.page, this.total = 0, this.hasMore = false});

  final List<FeedReply> replies;
  final int page;
  final int total;
  final bool hasMore;
}

/// A page of who reacted (`GET /forum/threads/:id/reactions`, newest first). [error] carries the API's sentence when
/// the read failed (the page is then empty); a read never throws to the screen.
class ReactorsPage {
  const ReactorsPage({this.reactors = const [], this.page = 1, this.total = 0, this.hasMore = false, this.error});

  const ReactorsPage.failed(String this.error) : reactors = const [], page = 1, total = 0, hasMore = false;

  final List<ForumReactor> reactors;
  final int page;
  final int total;
  final bool hasMore;
  final String? error;
}

/// A page of the reader's connections (`GET /network/connections`), for the Send sheet. [error] as [ReactorsPage].
class ConnectionsPage {
  const ConnectionsPage({this.people = const [], this.page = 1, this.total = 0, this.hasMore = false, this.error});

  const ConnectionsPage.failed(String this.error) : people = const [], page = 1, total = 0, hasMore = false;

  final List<FeedAuthor> people;
  final int page;
  final int total;
  final bool hasMore;
  final String? error;
}

/// What sending a post to people did: who got it, who did not, and the API's last refusal.
class SendResult {
  const SendResult({this.sent = const [], this.failed = const [], this.error});

  final List<String> sent;
  final List<String> failed;
  final String? error;

  bool get allSent => failed.isEmpty;
}

/// "1,204": a count with its thousands grouped, as the website's `formatNumber` prints English.
String groupedNumber(int n) {
  final digits = n.abs().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  return n < 0 ? '-$digits' : digits;
}
