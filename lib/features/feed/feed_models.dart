/// What the Home feed draws. The live source fills it from the forum API
/// (`ForumThreadCardDto`, and on the timeline `TimelineItemDto`, the same card with the reason it was ranked); the
/// demo source holds the design's sample content.
///
/// Since 1 Dec 2026 Home is LinkedIn's timeline (`lib/features/timeline/`, `docs/timeline/HOME_TIMELINE.md`):
/// [FeedPost] stays the one post model (the photo viewer, the Forums tab and the discussion page use it too) and
/// carries every field the timeline's cards draw. Each is tolerant of absence, because dev.icr.org.in runs the
/// portal's `main`, which sends none of the LinkedIn-pass fields (`postHtml`, `commentScope`, `original`,
/// `myRepostId`, `impressions`, `imageAlts`, `file`…).
library;

import '../timeline/data/timeline_models.dart' show TimelineReason;

/// A picture is either bundled (demo) or a URL (live).
class FeedPicture {
  const FeedPicture.asset(String this.asset) : url = null;
  const FeedPicture.network(String this.url) : asset = null;

  final String? asset;
  final String? url;
}

class FeedAuthor {
  const FeedAuthor({required this.id, required this.name, this.headline, this.photo});

  final String id;
  final String name;
  final String? headline;
  final FeedPicture? photo;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return '$first$last'.toUpperCase();
  }

  /// The first word of the name: what the website's menu names a person by ("Unfollow Asha").
  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.first.isEmpty ? name : parts.first;
  }

  /// [read] (this same person as the forum sent them) drawn with this one's name and photo, keeping the headline it
  /// was read with: how the reader's own posts and comments look right after they change their photo.
  FeedAuthor drawnOver(FeedAuthor read) => FeedAuthor(id: read.id, name: name, headline: read.headline, photo: photo);
}

/// The forum's reaction kinds (`ForumReaction`): LinkedIn's six, in LinkedIn's order (owner, 1 Dec 2026; the
/// portal's `FORUM_REACTION_META` since 25 Nov). The order is the picker's and breaks ties in a stack of faces.
///
/// The retired `SUSTAINABLE` has no kind here: the API turned every stored one into a Like, and an older answer that
/// still carries one reads as [like] ([reactionKindFromApi]). It is never offered again.
enum ReactionKind { like, celebrate, support, love, insightful, funny }

/// The API's name for a reaction, or null for one the app does not know. `SUSTAINABLE` reads as [ReactionKind.like],
/// as the website reads it (`liveForumReaction`).
ReactionKind? reactionKindFromApi(String? value) => switch (value) {
  'LIKE' || 'SUSTAINABLE' => ReactionKind.like,
  'CELEBRATE' => ReactionKind.celebrate,
  'SUPPORT' => ReactionKind.support,
  'LOVE' => ReactionKind.love,
  'INSIGHTFUL' => ReactionKind.insightful,
  'FUNNY' => ReactionKind.funny,
  _ => null,
};

/// How the topic tag beside the time is tinted in the design.
enum TopicTone { green, blue }

/// What a thread is (`ForumThreadKind`): only a question can have an accepted answer, and only a question counts as
/// unanswered. A [post] is a timeline post written like a LinkedIn post (no category, no title of its own: the API
/// makes one from its opening line, which no screen draws); a [celebration] shares a certificate.
enum ThreadKind { discussion, question, announcement, post, celebration }

ThreadKind threadKindFromApi(String? value) => switch (value) {
  'QUESTION' => ThreadKind.question,
  'ANNOUNCEMENT' => ThreadKind.announcement,
  'POST' => ThreadKind.post,
  'CELEBRATION' => ThreadKind.celebration,
  _ => ThreadKind.discussion,
};

/// The API's name for a thread kind (`ForumThreadKind`).
String threadKindToApi(ThreadKind kind) => switch (kind) {
  ThreadKind.discussion => 'DISCUSSION',
  ThreadKind.question => 'QUESTION',
  ThreadKind.announcement => 'ANNOUNCEMENT',
  ThreadKind.post => 'POST',
  ThreadKind.celebration => 'CELEBRATION',
};

String reactionKindToApi(ReactionKind kind) => switch (kind) {
  ReactionKind.like => 'LIKE',
  ReactionKind.celebrate => 'CELEBRATE',
  ReactionKind.support => 'SUPPORT',
  ReactionKind.love => 'LOVE',
  ReactionKind.insightful => 'INSIGHTFUL',
  ReactionKind.funny => 'FUNNY',
};

/// The forum's words for each reaction (`FORUM_REACTION_META`), in the picker's order: LinkedIn's six.
const reactionLabels = {
  ReactionKind.like: 'Like',
  ReactionKind.celebrate: 'Celebrate',
  ReactionKind.support: 'Support',
  ReactionKind.love: 'Love',
  ReactionKind.insightful: 'Insightful',
  ReactionKind.funny: 'Funny',
};

/// The reactions a server built before LinkedIn's six refuses (portal `main`, which dev.icr.org.in runs, answers 400
/// to `LOVE` and `FUNNY`): a picker leaves them out while `TimelineCapabilities.linkedinPass` is false.
const linkedinOnlyReactions = {ReactionKind.love, ReactionKind.funny};

/// Who may read a post (`ForumThreadCardDto.audience`). A post addressed to a group, chapter or council is always
/// [anyone]; only an [anyone] post outside a private group may be reposted ([FeedPost.repostable]).
enum PostAudience { anyone, followers, connections }

/// The API's audience: absent reads as [PostAudience.anyone] (cards always send one; older answers did not), and a
/// value this app does not know reads as null: no audience mark, and never offered for reposting, so nothing the
/// author narrowed is passed on (followups doc, "Connections only", 26 Nov 2026).
PostAudience? postAudienceFromApi(Object? value) => switch (value) {
  null || 'ANYONE' => PostAudience.anyone,
  'FOLLOWERS' => PostAudience.followers,
  'CONNECTIONS' => PostAudience.connections,
  _ => null,
};

String postAudienceToApi(PostAudience audience) => switch (audience) {
  PostAudience.anyone => 'ANYONE',
  PostAudience.followers => 'FOLLOWERS',
  PostAudience.connections => 'CONNECTIONS',
};

/// Who may comment on a post (`ForumThread.commentScope`, LinkedIn's "Who can comment on this post?"). [nobody] is
/// the old `commentsOff`; [connections] admits the author and their connections (moderators always may).
enum CommentScope { anyone, connections, nobody }

/// The API's comment scope: `commentScope` when sent (absent means anyone), else the older `commentsOff` flag, which
/// portal `main` still sends alone. An unknown scope reads as the flag says: showing a box the API then refuses costs
/// the reader one refusal in the API's words, hiding one they may use would cost them the comment.
CommentScope commentScopeFromApi(Object? scope, {Object? commentsOff}) => switch (scope) {
  'CONNECTIONS' => CommentScope.connections,
  'NOBODY' => CommentScope.nobody,
  _ => commentsOff == true ? CommentScope.nobody : CommentScope.anyone,
};

String commentScopeToApi(CommentScope scope) => switch (scope) {
  CommentScope.anyone => 'ANYONE',
  CommentScope.connections => 'CONNECTIONS',
  CommentScope.nobody => 'NOBODY',
};

/// A member tagged in a post's or a reply's words ("@Priya Nambiar"): the id their profile opens by, and the name as
/// the words print it, without the "@". The forum stores one as `<a href="/members/{id}">@Priya Nambiar</a>`.
class Mention {
  const Mention({required this.id, required this.name});

  final String id;
  final String name;

  /// As the words print it.
  String get handle => '@$name';

  @override
  bool operator ==(Object other) => other is Mention && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'Mention($id, $name)';
}

class FeedReply {
  const FeedReply({
    required this.id,
    required this.author,
    required this.body,
    required this.createdAt,
    this.meta,
    this.role,
    this.likes = 0,
    this.liked = false,
    this.children = const [],
    this.parentId,
    this.canEdit = false,
    this.accepted = false,
    this.pending = false,
    this.attachmentName,
    this.attachmentUrl,
    this.edited = false,
    this.bodyHtml,
    this.mentions = const [],
    this.editedAt,
    this.hiddenByMe = false,
    this.photo,
    this.myReaction,
    this.reactionCounts = const {},
  });

  final String id;
  final FeedAuthor author;
  final String body;
  final DateTime createdAt;

  /// The organisation or headline after the time ("Brookfield Properties").
  final String? meta;

  /// The author's role, drawn in the pill beside the name ("VP Sustainability"): the part of the headline before
  /// "at", "@" or "·". Null when the headline names no organisation (it is then the [meta] line whole).
  final String? role;
  final int likes;
  final bool liked;
  final List<FeedReply> children;

  /// The reply this one answers; null at the top of the thread.
  final String? parentId;

  /// The reader wrote it (or moderates): they may edit and delete it. A post's author may delete anyone's comment
  /// on it too, which this does not say (the timeline's controller asks both).
  final bool canEdit;

  /// The asker marked it as the answer.
  final bool accepted;

  /// Waiting for a moderator; only its author sees it.
  final bool pending;

  /// The one file a reply may carry (a photo or a document), by name and address.
  final String? attachmentName;
  final String? attachmentUrl;

  /// Its words were changed after it was posted: from [editedAt] where the API sends one, else only for a reply
  /// edited in this session (portal `main` keeps no edit time; a like moves `updatedAt` too).
  final bool edited;

  /// When its words were last changed (`ForumReplyDto.editedAt`, the LinkedIn pass): "(edited)" beside the time.
  final DateTime? editedAt;

  /// The body as the forum stores it (sanitised HTML), which an edit starts from; null for sample content.
  final String? bodyHtml;

  /// The members tagged in its words (read from the anchors in [bodyHtml]): their "@Name" opens their profile.
  final List<Mention> mentions;

  /// The reader took it off their own view ("I don't want to see this"): the screens fold it, and its replies, into
  /// a line with Undo for the reader alone. A comment hidden before this read is left out of the list altogether.
  final bool hiddenByMe;

  /// The attachment when it is a picture: a comment may be only a picture (empty words, the LinkedIn pass).
  final FeedPicture? photo;

  /// The reader's reaction to it, and how many gave each kind (the comment's own faces and picker).
  final ReactionKind? myReaction;
  final Map<ReactionKind, int> reactionCounts;

  /// It says nothing in words (a picture alone).
  bool get wordless => body.trim().isEmpty;

  FeedReply copyWith({
    FeedAuthor? author,
    int? likes,
    bool? liked,
    String? body,
    String? bodyHtml,
    List<FeedReply>? children,
    bool? accepted,
    bool? edited,
    DateTime? editedAt,
    List<Mention>? mentions,
    bool? hiddenByMe,
    ReactionKind? myReaction,
    bool clearMyReaction = false,
    Map<ReactionKind, int>? reactionCounts,
  }) => FeedReply(
    id: id,
    author: author ?? this.author,
    body: body ?? this.body,
    createdAt: createdAt,
    meta: meta,
    role: role,
    likes: likes ?? this.likes,
    liked: liked ?? this.liked,
    children: children ?? this.children,
    parentId: parentId,
    canEdit: canEdit,
    accepted: accepted ?? this.accepted,
    pending: pending,
    attachmentName: attachmentName,
    attachmentUrl: attachmentUrl,
    edited: edited ?? this.edited,
    bodyHtml: bodyHtml ?? this.bodyHtml,
    mentions: mentions ?? this.mentions,
    editedAt: editedAt ?? this.editedAt,
    hiddenByMe: hiddenByMe ?? this.hiddenByMe,
    photo: photo,
    myReaction: clearMyReaction ? null : (myReaction ?? this.myReaction),
    reactionCounts: reactionCounts ?? this.reactionCounts,
  );

  /// This reply and every answer under it, in tree order.
  Iterable<FeedReply> get descendants sync* {
    for (final c in children) {
      yield c;
      yield* c.descendants;
    }
  }
}

/// Every reply of a thread in tree order.
List<FeedReply> flattenReplies(List<FeedReply> replies) => [
  for (final r in replies) ...[r, ...r.descendants],
];

/// The tree with one reply changed by [change] (found at any depth); the rest kept as they are.
List<FeedReply> mapReplies(List<FeedReply> replies, String id, FeedReply Function(FeedReply) change) => [
  for (final r in replies)
    if (r.id == id)
      change(r)
    else if (r.children.isEmpty)
      r
    else
      r.copyWith(children: mapReplies(r.children, id, change)),
];

/// The tree without one reply (and the answers under it).
/// [replies] with every one [who] wrote drawn with their name and photo as they are now ([FeedAuthor.drawnOver]).
/// [replies] without any written by [authorId] (a member the reader just blocked). A removed reply's answers move up
/// to its place, as the API's reply tree does for a reply it no longer shows.
List<FeedReply> withoutAuthor(List<FeedReply> replies, String authorId) => [
  for (final r in replies)
    if (r.author.id == authorId)
      ...withoutAuthor(r.children, authorId)
    else
      r.children.isEmpty ? r : r.copyWith(children: withoutAuthor(r.children, authorId)),
];

/// [posts] without [authorId]'s, and without their replies under anyone else's.
List<FeedPost> postsWithoutAuthor(List<FeedPost> posts, String authorId) => [
  for (final p in posts)
    if (p.author.id != authorId) p.replies.isEmpty ? p : p.copyWith(replies: withoutAuthor(p.replies, authorId)),
];

List<FeedReply> restampReplies(List<FeedReply> replies, FeedAuthor who) => [
  for (final r in replies)
    r.copyWith(
      author: r.author.id == who.id ? who.drawnOver(r.author) : null,
      children: r.children.isEmpty ? null : restampReplies(r.children, who),
    ),
];

List<FeedReply> removeReply(List<FeedReply> replies, String id) => [
  for (final r in replies)
    if (r.id != id) r.children.isEmpty ? r : r.copyWith(children: removeReply(r.children, id)),
];

class FeedPollOption {
  const FeedPollOption({required this.id, required this.label, required this.votes});

  final String id;
  final String label;
  final int votes;
}

class FeedPoll {
  const FeedPoll({
    required this.id,
    required this.options,
    required this.totalVotes,
    this.myOptionId,
    this.open = true,
    this.timeLeft,
    this.question,
    this.closesAt,
    this.closed = false,
    this.myOptionIds = const [],
    this.allowMultiple = false,
    this.resultsHidden = false,
    this.anonymous = false,
  });

  final String id;
  final List<FeedPollOption> options;

  /// How many members voted (not votes: a multiple-choice poll counts each voter once).
  final int totalVotes;
  final String? myOptionId;

  /// The thread takes votes (it is not locked or archived). Whether the poll itself has closed is [closed].
  final bool open;

  /// "2 days left", the design's own sample. A live poll carries [closesAt] instead (`pollTimeLeft` words it).
  final String? timeLeft;

  /// What a timeline post's poll asks (`ForumPollDto.question`, the LinkedIn pass); null on a discussion's poll,
  /// which asks its title.
  final String? question;

  /// When it stops taking votes; null for one that runs until the thread closes.
  final DateTime? closesAt;

  /// It stopped taking votes (`closesAt` passed), as the API judged when it answered.
  final bool closed;

  /// Every option the reader picked (one on a single-choice poll), empty before they vote.
  final List<String> myOptionIds;
  final bool allowMultiple;

  /// The results wait for the poll to close: every option's `votes` is 0 until then.
  final bool resultsHidden;

  /// Who voted is not shown to anyone.
  final bool anonymous;

  /// The reader has voted.
  bool get voted => myOptionIds.isNotEmpty || myOptionId != null;

  /// A tap on an option is a vote now: the thread is open and the poll has not closed.
  bool get acceptsVotes => open && !closed;

  /// Whether [optionId] is one of the reader's picks.
  bool picked(String optionId) => myOptionIds.contains(optionId) || myOptionId == optionId;

  /// Whole-number shares that add up to 100 (largest remainder).
  List<int> get percents {
    if (totalVotes <= 0) return List.filled(options.length, 0);
    final raw = options.map((o) => o.votes * 100 / totalVotes).toList();
    final floors = raw.map((r) => r.floor()).toList();
    var left = 100 - floors.fold<int>(0, (a, b) => a + b);
    final order = List.generate(raw.length, (i) => i)
      ..sort((a, b) => (raw[b] - floors[b]).compareTo(raw[a] - floors[a]));
    for (final i in order) {
      if (left <= 0) break;
      floors[i]++;
      left--;
    }
    return floors;
  }
}

/// How long a poll has left in LinkedIn's units, as the website words it (`pollTime.ts`): "1w left", "3d left",
/// "5h left", "12m left"; null once it has ended or when it has no closing time. Each unit is counted up, never down,
/// so a poll given a week reads "1w left" from its first minute, and 7 to 13 days read "1w left".
String? pollTimeLeft(DateTime? closesAt, DateTime now) {
  if (closesAt == null) return null;
  final ms = closesAt.difference(now).inMilliseconds;
  if (ms <= 0) return null;
  int up(int unit) => (ms + unit - 1) ~/ unit;
  const minute = 60 * 1000;
  const hour = 60 * minute;
  const day = 24 * hour;
  final minutes = up(minute);
  if (minutes < 60) return '${minutes}m left';
  final hours = up(hour);
  if (hours < 24) return '${hours}h left';
  final days = up(day);
  if (days < 7) return '${days}d left';
  return '${days ~/ 7}w left';
}

/// What reading a discussion adds to its card: the whole text and its photos. The forum's list carries a
/// 220-character excerpt and no photos, so the live feed reads the discussion itself (`GET /forum/threads/:slug`)
/// for each card that comes on screen.
class FeedPostDetail {
  const FeedPostDetail({
    required this.body,
    this.images = const [],
    this.videos = const [],
    this.caption,
    this.morePhotos = 0,
    this.mentions = const [],
  });

  /// The body as plain text, paragraphs on their own lines.
  final String body;

  /// The members tagged in it.
  final List<Mention> mentions;

  /// Every photo, in order: the card lays them out and its viewer swipes through them.
  final List<FeedPicture> images;

  /// The videos (each a URL the player opens), after the photos.
  final List<String> videos;

  /// The photo's caption, when there is one photo and its file name reads as words.
  final String? caption;

  /// Photos the discussion has beyond [images]: none for a live post, whose [images] is all of them.
  final int morePhotos;
}

/// A post's document (`ForumThreadCardDto.file`, the LinkedIn pass): an attachment that is not a picture, drawn as a
/// strip under the words that opens the file.
class FeedFile {
  const FeedFile({required this.uploadId, this.fileName, this.fileSize, this.url});

  /// The stored file's name (`b1ea5da194d4dbd980766360.pdf`).
  final String uploadId;

  /// The name it was sent with ("audit-checklist.pdf").
  final String? fileName;

  /// In bytes.
  final int? fileSize;

  /// Where it is served (`<api origin>/uploads/<uploadId>`).
  final String? url;

  /// What the strip names it.
  String get name => fileName?.trim().isNotEmpty == true ? fileName!.trim() : uploadId;

  /// The extension in capitals ("PDF", "DOCX"); empty when the name has none.
  String get extension {
    final source = fileName ?? uploadId;
    final dot = source.lastIndexOf('.');
    return dot < 0 || dot == source.length - 1 ? '' : source.substring(dot + 1).toUpperCase();
  }

  /// The size as the website's strip words it: "1.2 MB" (one decimal from a megabyte), else "299 KB" (at least 1 KB).
  String? get sizeLabel {
    final size = fileSize;
    if (size == null || size < 0) return null;
    if (size >= 1024 * 1024) return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    final kb = (size / 1024).round();
    return '${kb < 1 ? 1 : kb} KB';
  }
}

/// A member's article a post announces (`ForumArticleRefDto`): its cover, title, opening and minutes to read. The
/// article itself is the website's `/blogs/<slug>`.
class FeedArticle {
  const FeedArticle({
    required this.id,
    required this.slug,
    required this.title,
    this.excerpt = '',
    this.cover,
    this.readMinutes = 1,
  });

  final String id;
  final String slug;
  final String title;
  final String excerpt;
  final FeedPicture? cover;
  final int readMinutes;

  String get sitePath => '/blogs/$slug';
}

/// Where a post was written to (`ForumThreadGroupDto`): one of the member's groups, a chapter or a council.
enum FeedGroupKind { group, chapter, council }

class FeedGroupRef {
  const FeedGroupRef({
    required this.id,
    required this.slug,
    required this.name,
    this.kind = FeedGroupKind.group,
    this.isPrivate = false,
    this.logo,
    this.authorIsAdmin,
  });

  final String id;
  final String slug;
  final String name;
  final FeedGroupKind kind;

  /// A private member group: its posts are for its members, and never offered for reposting.
  final bool isPrivate;

  /// Declared by the API but not sent yet (`logoUrl`); null until it is.
  final FeedPicture? logo;

  /// The post's author is an owner or a manager of the group now (`group.authorIsAdmin`): sent only in a group's own
  /// list (`GET /forum/threads?groupSlug=`), so null everywhere else, never false for "not known". The group's feed
  /// keeps who its reads marked (GROUPS.md decision 32), so a read without it cannot take "★ Admin" away.
  final bool? authorIsAdmin;

  /// Its page on the website (`/groups/<slug>`, `/chapters/<slug>`, `/councils/<slug>`).
  String get sitePath => switch (kind) {
    FeedGroupKind.group => '/groups/$slug',
    FeedGroupKind.chapter => '/chapters/$slug',
    FeedGroupKind.council => '/councils/$slug',
  };
}

/// The certificate a celebration shares (`AchievementDto`). [image] and [verifyPath] are the website's (site origin),
/// not the API's.
class FeedAchievement {
  const FeedAchievement({
    required this.certificateId,
    required this.title,
    this.source,
    this.issuer,
    this.issuedByIcr = false,
    this.issuerLogo,
    this.issuedAt,
    this.holderId,
    this.holderName,
    this.valid = true,
    this.verifyPath,
    this.image,
  });

  final String certificateId;

  /// `ASSESSMENT`, `COURSE` or `MENTORSHIP`.
  final String? source;
  final String title;
  final String? issuer;
  final bool issuedByIcr;
  final FeedPicture? issuerLogo;
  final DateTime? issuedAt;
  final String? holderId;
  final String? holderName;

  /// Still a valid certificate ("Verified by ICR"); false reads "No longer verified".
  final bool valid;

  /// The website's page that checks it (`/learning/verify/<id>`, `/mentorship/certificates/<id>`).
  final String? verifyPath;

  /// The 1200x627 picture of the certificate.
  final FeedPicture? image;
}

/// The post a repost with words carries (`ForumRepostRefDto`), drawn in a box under the reposter's words: its
/// author, its opening, and its first picture or video. Portal `main` sends no [kind], pictures or videos.
class RepostedPost {
  const RepostedPost({
    required this.id,
    required this.slug,
    required this.title,
    required this.author,
    required this.createdAt,
    this.excerpt = '',
    this.kind = ThreadKind.discussion,
    this.images = const [],
    this.imageAlts = const [],
    this.videos = const [],
    this.article,
    this.showFollow = false,
  });

  final String id;
  final String slug;
  final String title;
  final String excerpt;
  final ThreadKind kind;
  final FeedAuthor author;
  final DateTime createdAt;
  final List<FeedPicture> images;
  final List<String> imageAlts;

  /// Video addresses, in order.
  final List<String> videos;
  final FeedArticle? article;

  /// The reader does not follow the original's author (and is not them): the group card's repost box offers
  /// "+ Follow" (GROUPS.md §2.3.4). Set as the card's own `showFollow` is, and taken away by a follow made anywhere.
  final bool showFollow;

  /// A discussion's box shows its title over the excerpt; a timeline post's title is only its opening line.
  bool get hasTitle => kind != ThreadKind.post && kind != ThreadKind.celebration;

  FeedPicture? get firstImage => images.isEmpty ? null : images.first;
  String? get firstVideo => videos.isEmpty ? null : videos.first;

  /// This box with its follow state changed.
  RepostedPost copyWith({bool? showFollow}) => RepostedPost(
    id: id,
    slug: slug,
    title: title,
    author: author,
    createdAt: createdAt,
    excerpt: excerpt,
    kind: kind,
    images: images,
    imageAlts: imageAlts,
    videos: videos,
    article: article,
    showFollow: showFollow ?? this.showFollow,
  );
}

/// The newest comment a card may preview (`ForumReplyPreviewDto`): who wrote it, its opening, and its picture.
class FeedReplyPreview {
  const FeedReplyPreview({
    required this.id,
    required this.author,
    required this.createdAt,
    this.excerpt = '',
    this.photo,
    this.attachmentName,
  });

  final String id;
  final FeedAuthor author;
  final String excerpt;
  final DateTime createdAt;

  /// The comment's picture, when it carries one.
  final FeedPicture? photo;

  /// The name of the file it carries, when that is not a picture.
  final String? attachmentName;
}

class FeedPost {
  const FeedPost({
    required this.id,
    required this.slug,
    required this.author,
    required this.createdAt,
    required this.title,
    required this.body,
    this.topic,
    this.topicTone = TopicTone.green,
    this.tags = const [],
    this.images = const [],
    this.videos = const [],
    this.imageCaption,
    this.morePhotos = 0,
    this.reactions = 0,
    this.reactionKinds = const [],
    this.reactionCounts = const {},
    this.myReaction,
    this.comments = 0,
    this.shares,
    this.views,
    this.saved = false,
    this.showFollow = false,
    this.poll,
    this.replies = const [],
    this.repliesLoaded = false,
    this.moreRepliesOverride,
    this.replyTo,
    this.detailLoaded = false,
    this.kind = ThreadKind.discussion,
    this.locked = false,
    this.pinned = false,
    this.answered = false,
    this.categoryKey,
    this.subcategoryKey,
    this.mentions = const [],
    this.bodyHtml,
    this.audience = PostAudience.anyone,
    this.commentScope = CommentScope.anyone,
    this.repostOf,
    this.original,
    this.myRepostId,
    this.repostGone = false,
    this.impressions,
    this.imageAlts = const [],
    this.file,
    this.article,
    this.achievement,
    this.group,
    this.pending = false,
    this.heldForGroup = false,
    this.latestReply,
    this.reason,
    this.groupPinned = false,
  });

  final String id;
  final String slug;

  /// The members tagged in the words (from the discussion's own page; the list's excerpt carries none), so
  /// their "@Name" on the card opens their profile.
  final List<Mention> mentions;

  /// The taxonomy keys the discussion is filed under (`category.key`, `subcategory.key`): what a repost is filed
  /// under. Null for a post the API did not describe (the demo's).
  final String? categoryKey;
  final String? subcategoryKey;
  final FeedAuthor author;
  final DateTime createdAt;

  /// A discussion's title. A timeline post's is only its opening line (≤ 80 characters, "Shared a post" when it has
  /// no words), kept by the API for slugs, search and notices: no screen draws it ([hasTitle]).
  final String title;

  /// The words as plain text, for search, sharing and the older cards: a timeline post's whole words where the API
  /// sends `postHtml`, else the list's excerpt (≤ 220 characters, cut at a word with "…").
  final String body;

  /// The words as the forum stores them (sanitised HTML), when the whole of them is known: a timeline post's
  /// `postHtml` (its body without the pictures and videos set in it; paragraphs and line breaks kept), or a
  /// discussion's body once read whole (`TimelineController.loadWholeText`). Null while only [body]'s excerpt is.
  final String? bodyHtml;

  /// The post's category as the forum names it ("Sustainability", "Poll"), written beside the time.
  final String? topic;
  final TopicTone topicTone;
  final List<String> tags;

  /// The photos, in order (the card's own list since the LinkedIn pass; the discussion's page adds pictures in its
  /// body).
  final List<FeedPicture> images;

  /// Each photo's ALT text, in the order of [images]; empty when none was written. Read as the photo's semantics.
  final List<String> imageAlts;

  /// The videos (each a URL the player opens), after the photos.
  final List<String> videos;
  final String? imageCaption;

  /// Photos the post has beyond [images] ("+3 photos"): the sample content's; a live post carries them all.
  final int morePhotos;
  final int reactions;

  /// The kinds drawn in the reaction stack, most used first (up to three).
  final List<ReactionKind> reactionKinds;

  /// How many members reacted with each kind (`ForumThreadCardDto.reactions`), which the stack above is made from.
  final Map<ReactionKind, int> reactionCounts;
  final ReactionKind? myReaction;
  final int comments;

  /// How many times it was reposted, with or without words (`repostCount`); null where the answer has no count.
  final int? shares;

  /// How often the discussion was opened (`viewCount`). The live card prints it where the design prints shares.
  final int? views;
  final bool saved;

  /// The reader does not follow the author (and is not the author): the menu offers `Follow <name>`, and the
  /// timeline's `Hide posts by <name>`; false offers `Unfollow <name>`.
  final bool showFollow;
  final FeedPoll? poll;

  /// Replies shown under the post once its comments are open.
  final List<FeedReply> replies;
  final bool repliesLoaded;

  /// The design counts "+8 replies in this thread" by its own rule; live
  /// posts count every comment not shown.
  final int? moreRepliesOverride;

  /// Whose name the reply box addresses ("Reply to Priya Nambiar..."). Live posts leave it null: the box then
  /// addresses the newest reply in the thread (see [replyTargetFor]).
  final String? replyTo;

  /// True once the discussion's own page was read (its whole text and photos are on the card).
  final bool detailLoaded;

  final ThreadKind kind;

  /// Locked or archived: it takes no replies and its poll no votes.
  final bool locked;
  final bool pinned;

  /// A question whose asker marked an answer.
  final bool answered;

  /// Who may read it. Null: a value this app does not know (no mark is drawn and it is never reposted).
  final PostAudience? audience;

  /// Who may comment on it.
  final CommentScope commentScope;

  /// The post this one reposts with words of its own, drawn boxed under them, while it is still public.
  final RepostedPost? repostOf;

  /// On a wordless repost ("Repost instantly"): the original's whole card, with the reader's own reaction, save and
  /// vote on it. The timeline draws the original under `<name> reposted this`, and reactions, comments, saves and
  /// votes act on the original's id ([actionTarget]); hiding it acts on this one's.
  final FeedPost? original;

  /// The reader's own wordless repost of this post: the repost sheet offers "Undo repost", which deletes it.
  final String? myRepostId;

  /// It reposted something since removed, or no longer public: "The post this shared is no longer available."
  final bool repostGone;

  /// On the reader's own posts only: how often other members were shown it, plus its page views ("58 impressions").
  final int? impressions;

  /// A document under the words (PDF, Word, Excel).
  final FeedFile? file;

  /// A member's article the post announces.
  final FeedArticle? article;

  /// A celebration's certificate.
  final FeedAchievement? achievement;

  /// The group, chapter or council it was written to: ` • in <group>` beside the time.
  final FeedGroupRef? group;

  /// The reader's own post, waiting for a moderator ("Awaiting review"): no reactions and no reposts until then.
  final bool pending;

  /// The reader's own post, waiting for its group's managers.
  final bool heldForGroup;

  /// The newest comment the reader may see, for a card's preview.
  final FeedReplyPreview? latestReply;

  /// Why the timeline ranked it for the reader; null on a forum list.
  final TimelineReason? reason;

  /// Pinned to the top of its group by the group's owners or managers (`groupPinned: true`, sent on every card of the
  /// post, absent otherwise): "Pinned by admin" in the group's own list. Not the Community board's staff pin
  /// ([pinned]).
  final bool groupPinned;

  /// Whether a screen draws [title] over the words. Never for a timeline post (its title is its own opening line) nor
  /// a celebration (its certificate carries one), as on the website. A repost with words draws its original's title
  /// in the box instead, which the timeline's card checks itself ([repostOf]); the Forums tab keeps the titles of the
  /// app's older text-quote reposts.
  bool get hasTitle => kind != ThreadKind.post && kind != ThreadKind.celebration;

  /// Nobody may comment: no comment box and no Reply.
  bool get commentsOff => commentScope == CommentScope.nobody;

  /// A wordless repost: [original] is drawn whole.
  bool get isWordlessRepost => original != null;

  /// The post a card's reactions, comments, save, poll and sending act on: a wordless repost's [original], else this.
  FeedPost get actionTarget => original ?? this;

  /// Whether the reader may repost it: only a post open to anyone (or with no audience sent), outside a private group,
  /// approved and not waiting for its group's managers (the author's own held post, which only they can read). The
  /// API reposts nothing else, and a refused `repostOfId` would publish the words on their own.
  bool get repostable => audience == PostAudience.anyone && group?.isPrivate != true && !pending && !heldForGroup;

  /// The whole words are at hand as HTML ([bodyHtml]); otherwise only [body]'s excerpt is.
  bool get hasWholeText => bodyHtml != null;

  static int _count(List<FeedReply> replies) => replies.fold(0, (n, r) => n + 1 + _count(r.children));

  /// "+N replies in this thread": the preview draws the first reply and its first answer (`forum-replies.png`),
  /// and the pill counts what that thread still holds out of sight, which is what the design counts. When the
  /// thread has nothing more, it counts every reply still out of sight, so the pill is always there to open the
  /// rest. The design's own sample sets it by hand.
  int get moreReplies {
    final override = moreRepliesOverride;
    if (override != null) return override;
    if (replies.isEmpty) return 0;
    final first = replies.first;
    final drawnAnswer = first.children.isEmpty ? 0 : 1;
    final inThread = _count(first.children) - drawnAnswer;
    if (inThread > 0) return inThread;
    final everyReply = _count(replies);
    return ((everyReply > comments ? everyReply : comments) - 1 - drawnAnswer).clamp(0, 1 << 30);
  }

  /// This post with some fields changed. A `clear…` flag empties a nullable field (a null argument keeps it).
  FeedPost copyWith({
    FeedAuthor? author,
    String? title,
    String? body,
    String? bodyHtml,
    List<String>? tags,
    List<FeedPicture>? images,
    List<String>? imageAlts,
    List<String>? videos,
    String? imageCaption,
    int? morePhotos,
    bool? detailLoaded,
    int? reactions,
    List<ReactionKind>? reactionKinds,
    Map<ReactionKind, int>? reactionCounts,
    ReactionKind? myReaction,
    bool clearMyReaction = false,
    int? comments,
    int? shares,
    bool? saved,
    bool? showFollow,
    FeedPoll? poll,
    List<FeedReply>? replies,
    bool? repliesLoaded,
    bool? answered,
    List<Mention>? mentions,
    PostAudience? audience,
    CommentScope? commentScope,
    RepostedPost? repostOf,
    bool clearRepostOf = false,
    FeedPost? original,
    bool clearOriginal = false,
    String? myRepostId,
    bool clearMyRepostId = false,
    bool? repostGone,
    int? impressions,
    FeedFile? file,
    bool clearFile = false,
    FeedReplyPreview? latestReply,
    bool clearLatestReply = false,
    TimelineReason? reason,
    bool? groupPinned,
  }) => FeedPost(
    id: id,
    slug: slug,
    author: author ?? this.author,
    createdAt: createdAt,
    title: title ?? this.title,
    body: body ?? this.body,
    topic: topic,
    topicTone: topicTone,
    tags: tags ?? this.tags,
    images: images ?? this.images,
    videos: videos ?? this.videos,
    imageCaption: imageCaption ?? this.imageCaption,
    morePhotos: morePhotos ?? this.morePhotos,
    reactions: reactions ?? this.reactions,
    reactionKinds: reactionKinds ?? this.reactionKinds,
    reactionCounts: reactionCounts ?? this.reactionCounts,
    myReaction: clearMyReaction ? null : (myReaction ?? this.myReaction),
    comments: comments ?? this.comments,
    shares: shares ?? this.shares,
    views: views,
    saved: saved ?? this.saved,
    showFollow: showFollow ?? this.showFollow,
    poll: poll ?? this.poll,
    replies: replies ?? this.replies,
    repliesLoaded: repliesLoaded ?? this.repliesLoaded,
    moreRepliesOverride: moreRepliesOverride,
    replyTo: replyTo,
    detailLoaded: detailLoaded ?? this.detailLoaded,
    kind: kind,
    locked: locked,
    pinned: pinned,
    answered: answered ?? this.answered,
    categoryKey: categoryKey,
    subcategoryKey: subcategoryKey,
    mentions: mentions ?? this.mentions,
    bodyHtml: bodyHtml ?? this.bodyHtml,
    audience: audience ?? this.audience,
    commentScope: commentScope ?? this.commentScope,
    repostOf: clearRepostOf ? null : (repostOf ?? this.repostOf),
    original: clearOriginal ? null : (original ?? this.original),
    myRepostId: clearMyRepostId ? null : (myRepostId ?? this.myRepostId),
    repostGone: repostGone ?? this.repostGone,
    impressions: impressions ?? this.impressions,
    imageAlts: imageAlts ?? this.imageAlts,
    file: clearFile ? null : (file ?? this.file),
    article: article,
    achievement: achievement,
    group: group,
    pending: pending,
    heldForGroup: heldForGroup,
    latestReply: clearLatestReply ? null : (latestReply ?? this.latestReply),
    reason: reason ?? this.reason,
    groupPinned: groupPinned ?? this.groupPinned,
  );
}

/// The three kinds drawn in a reaction stack: the ones with the most reactions, most first (ties in the picker's
/// order).
List<ReactionKind> topReactionKinds(Map<ReactionKind, int> counts) {
  final order = reactionLabels.keys.toList();
  final kinds = counts.entries.where((e) => e.value > 0).map((e) => e.key).toList()
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : order.indexOf(a).compareTo(order.indexOf(b));
    });
  return kinds.take(3).toList();
}

/// The reply a thread's box continues by default: the newest one that is not the reader's own. The design's
/// box reads "Reply to Priya Nambiar...", the person who spoke last; null when nobody else has replied.
FeedReply? replyTargetFor(List<FeedReply> replies, String viewerId) {
  FeedReply? best;
  void visit(List<FeedReply> list) {
    for (final r in list) {
      if (r.author.id != viewerId && (best == null || r.createdAt.isAfter(best!.createdAt))) best = r;
      visit(r.children);
    }
  }

  visit(replies);
  return best;
}

enum FeedFilter { all, trending, following, unanswered, polls }

extension FeedFilterLabel on FeedFilter {
  String get label => switch (this) {
    FeedFilter.all => 'All Feed',
    FeedFilter.trending => 'Trending Discussions',
    FeedFilter.following => 'Following',
    FeedFilter.unanswered => 'Unanswered',
    FeedFilter.polls => 'Polls',
  };
}

/// A topic chip after the filters ("#hvac"): a tag the discussions in the feed actually carry, never a fixed
/// list. [FeedController.topics] ranks them by how often they appear.
class FeedTopic {
  const FeedTopic(this.tag);

  /// The forum tag, without "#".
  final String tag;

  String get label => '#$tag';
}

class FeedPage {
  const FeedPage({required this.posts, required this.hasMore});

  final List<FeedPost> posts;
  final bool hasMore;
}
