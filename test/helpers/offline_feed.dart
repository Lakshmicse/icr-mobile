import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/feed_repository.dart';
import 'package:icr_mobile/features/forum/forum_models.dart';
import 'package:icr_mobile/features/forum/forum_repository.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/data/timeline_repository.dart';

/// Network pictures swapped for bundled ones: a widget test has no network (and no platform cache) to fetch photos
/// from. [assets] maps an upload's file name to a file under `assets/images/demo/`; a picture whose name is not listed
/// is dropped, so its avatar draws initials and its photo is left out (with its ALT text, so the two stay in step).
///
/// Every model is rebuilt field by field: a field added to a model must be added here, or it vanishes in widget tests.
class OfflinePictures {
  const OfflinePictures(this.assets);

  final Map<String, String> assets;

  FeedPicture? picture(FeedPicture? picture) {
    final url = picture?.url;
    if (url == null) return picture;
    final asset = assets[Uri.parse(url).pathSegments.last];
    return asset == null ? null : FeedPicture.asset('assets/images/demo/$asset');
  }

  FeedAuthor author(FeedAuthor a) => FeedAuthor(id: a.id, name: a.name, headline: a.headline, photo: picture(a.photo));

  FeedAuthor? maybeAuthor(FeedAuthor? a) => a == null ? null : author(a);

  /// [images] with the ones that have no bundled stand-in left out, and [alts] kept beside the ones that stay.
  (List<FeedPicture>, List<String>) _photos(List<FeedPicture> images, List<String> alts) {
    final kept = <FeedPicture>[];
    final keptAlts = <String>[];
    for (final (i, image) in images.indexed) {
      final offline = picture(image);
      if (offline == null) continue;
      kept.add(offline);
      if (i < alts.length) keptAlts.add(alts[i]);
    }
    return (kept, alts.isEmpty ? const [] : keptAlts);
  }

  TimelineReason? reason(TimelineReason? r) => r == null
      ? null
      : TimelineReason(
          source: r.source,
          actor: maybeAuthor(r.actor),
          action: r.action,
          reaction: r.reaction,
          followedBy: maybeAuthor(r.followedBy),
          topic: r.topic,
          group: r.group,
          inGroup: r.inGroup,
          degree: r.degree,
          mutualCount: r.mutualCount,
        );

  RepostedPost? repostOf(RepostedPost? r) {
    if (r == null) return null;
    final (images, alts) = _photos(r.images, r.imageAlts);
    return RepostedPost(
      id: r.id,
      slug: r.slug,
      title: r.title,
      excerpt: r.excerpt,
      kind: r.kind,
      author: author(r.author),
      createdAt: r.createdAt,
      images: images,
      imageAlts: alts,
      videos: r.videos,
      article: article(r.article),
      showFollow: r.showFollow,
    );
  }

  FeedArticle? article(FeedArticle? a) => a == null
      ? null
      : FeedArticle(
          id: a.id,
          slug: a.slug,
          title: a.title,
          excerpt: a.excerpt,
          cover: picture(a.cover),
          readMinutes: a.readMinutes,
        );

  FeedAchievement? achievement(FeedAchievement? a) => a == null
      ? null
      : FeedAchievement(
          certificateId: a.certificateId,
          title: a.title,
          source: a.source,
          issuer: a.issuer,
          issuedByIcr: a.issuedByIcr,
          issuerLogo: picture(a.issuerLogo),
          issuedAt: a.issuedAt,
          holderId: a.holderId,
          holderName: a.holderName,
          valid: a.valid,
          verifyPath: a.verifyPath,
          image: picture(a.image),
        );

  FeedGroupRef? group(FeedGroupRef? g) => g == null
      ? null
      : FeedGroupRef(
          id: g.id,
          slug: g.slug,
          name: g.name,
          kind: g.kind,
          isPrivate: g.isPrivate,
          logo: picture(g.logo),
          authorIsAdmin: g.authorIsAdmin,
        );

  FeedReplyPreview? preview(FeedReplyPreview? r) => r == null
      ? null
      : FeedReplyPreview(
          id: r.id,
          author: author(r.author),
          excerpt: r.excerpt,
          createdAt: r.createdAt,
          photo: picture(r.photo),
          attachmentName: r.attachmentName,
        );

  FeedPost post(FeedPost p) {
    final (images, alts) = _photos(p.images, p.imageAlts);
    return FeedPost(
      id: p.id,
      slug: p.slug,
      author: author(p.author),
      createdAt: p.createdAt,
      title: p.title,
      body: p.body,
      bodyHtml: p.bodyHtml,
      mentions: p.mentions,
      topic: p.topic,
      topicTone: p.topicTone,
      tags: p.tags,
      images: images,
      imageAlts: alts,
      videos: p.videos,
      imageCaption: p.imageCaption,
      morePhotos: p.morePhotos,
      reactions: p.reactions,
      reactionKinds: p.reactionKinds,
      reactionCounts: p.reactionCounts,
      myReaction: p.myReaction,
      comments: p.comments,
      shares: p.shares,
      views: p.views,
      saved: p.saved,
      showFollow: p.showFollow,
      poll: p.poll,
      replies: p.replies.map(reply).toList(),
      repliesLoaded: p.repliesLoaded,
      moreRepliesOverride: p.moreRepliesOverride,
      replyTo: p.replyTo,
      detailLoaded: p.detailLoaded,
      kind: p.kind,
      locked: p.locked,
      pinned: p.pinned,
      answered: p.answered,
      categoryKey: p.categoryKey,
      subcategoryKey: p.subcategoryKey,
      audience: p.audience,
      commentScope: p.commentScope,
      repostOf: repostOf(p.repostOf),
      original: p.original == null ? null : post(p.original!),
      myRepostId: p.myRepostId,
      repostGone: p.repostGone,
      impressions: p.impressions,
      file: p.file,
      article: article(p.article),
      achievement: achievement(p.achievement),
      group: group(p.group),
      pending: p.pending,
      heldForGroup: p.heldForGroup,
      latestReply: preview(p.latestReply),
      reason: reason(p.reason),
      groupPinned: p.groupPinned,
    );
  }

  FeedReply reply(FeedReply r) => FeedReply(
    id: r.id,
    author: author(r.author),
    body: r.body,
    createdAt: r.createdAt,
    meta: r.meta,
    role: r.role,
    likes: r.likes,
    liked: r.liked,
    children: r.children.map(reply).toList(),
    parentId: r.parentId,
    canEdit: r.canEdit,
    accepted: r.accepted,
    pending: r.pending,
    attachmentName: r.attachmentName,
    attachmentUrl: r.attachmentUrl,
    edited: r.edited,
    editedAt: r.editedAt,
    bodyHtml: r.bodyHtml,
    mentions: r.mentions,
    hiddenByMe: r.hiddenByMe,
    photo: picture(r.photo),
    myReaction: r.myReaction,
    reactionCounts: r.reactionCounts,
  );

  Relation? relation(Relation? r) => r == null
      ? null
      : Relation(
          state: r.state,
          degree: r.degree,
          mutualCount: r.mutualCount,
          mutuals: r.mutuals.map(author).toList(),
          invitationId: r.invitationId,
          connections: r.connections,
        );
}

/// A feed source with its network pictures swapped for bundled ones ([OfflinePictures]). Everything else, and every
/// write, is the inner source's own.
class OfflineFeed implements FeedRepository {
  OfflineFeed(this.inner, {this.assets = const {}});

  final FeedRepository inner;
  final Map<String, String> assets;

  OfflinePictures get _offline => OfflinePictures(assets);

  @override
  Future<FeedPage> load(FeedFilter filter, {int page = 1, String? search, String? tag}) async {
    final loaded = await inner.load(filter, page: page, search: search, tag: tag);
    return FeedPage(posts: loaded.posts.map(_offline.post).toList(), hasMore: loaded.hasMore);
  }

  @override
  Future<FeedPost?> quoted(String slug) async {
    final p = await inner.quoted(slug);
    return p == null ? null : _offline.post(p);
  }

  @override
  Future<FeedPostDetail?> detail(FeedPost post) async {
    final d = await inner.detail(post);
    return d == null
        ? null
        : FeedPostDetail(
            body: d.body,
            images: [for (final i in d.images) ?_offline.picture(i)],
            videos: d.videos,
            caption: d.caption,
            morePhotos: d.morePhotos,
            mentions: d.mentions,
          );
  }

  @override
  Future<List<FeedReply>> replies(FeedPost post) async => (await inner.replies(post)).map(_offline.reply).toList();

  @override
  ForumRepository get forum => inner.forum;
  @override
  Set<String> get initiallyOpen => inner.initiallyOpen;
  @override
  bool get opensLeadThread => inner.opensLeadThread;
  @override
  Future<int> unreadNotifications() => inner.unreadNotifications();
  @override
  Future<void> setReaction(FeedPost post, ReactionKind? kind) => inner.setReaction(post, kind);
  @override
  Future<void> setSaved(FeedPost post, bool saved) => inner.setSaved(post, saved);
  @override
  Future<void> follow(FeedAuthor author) => inner.follow(author);
  @override
  Future<FeedPoll> vote(FeedPost post, String optionId) => inner.vote(post, optionId);
  @override
  Future<void> reply(FeedPost post, String text, {String? parentId, List<Mention> mentions = const []}) =>
      inner.reply(post, text, parentId: parentId, mentions: mentions);
  @override
  Future<void> deleteReply(FeedReply reply) => inner.deleteReply(reply);
  @override
  Future<void> setReplyLiked(FeedReply reply, bool like) => inner.setReplyLiked(reply, like);
  @override
  Uri link(FeedPost post, {FeedReply? reply}) => inner.link(post, reply: reply);
}

/// The timeline's source with its network pictures swapped for bundled ones ([OfflinePictures]): for the timeline's
/// widget and golden tests. Every write is the inner source's own.
class OfflineTimeline implements TimelineRepository {
  OfflineTimeline(this.inner, {this.assets = const {}});

  final TimelineRepository inner;
  final Map<String, String> assets;

  OfflinePictures get _offline => OfflinePictures(assets);

  RailItem _railItem(RailItem i) => RailItem(
    id: i.id,
    kind: i.kind,
    title: i.title,
    href: i.href,
    subtitle: i.subtitle,
    meta: i.meta,
    picture: _offline.picture(i.picture),
    stat: i.stat,
    reason: i.reason,
  );

  PersonSuggestion _person(PersonSuggestion p) => PersonSuggestion(
    person: _offline.author(p.person),
    reason: SuggestionReason(
      signal: p.reason.signal,
      count: p.reason.count,
      name: p.reason.name,
      image: _offline.picture(p.reason.image),
    ),
    profileSlug: p.profileSlug,
    company: p.company,
    cover: _offline.picture(p.cover),
    score: p.score,
    mutualCount: p.mutualCount,
    mutuals: p.mutuals.map(_offline.author).toList(),
    state: p.state,
    invitationId: p.invitationId,
  );

  GroupSuggestion _group(GroupSuggestion g) => GroupSuggestion(
    id: g.id,
    slug: g.slug,
    name: g.name,
    description: g.description,
    logo: _offline.picture(g.logo),
    cover: _offline.picture(g.cover),
    isPrivate: g.isPrivate,
    memberCount: g.memberCount,
    location: g.location,
    joinApproval: g.joinApproval,
    signal: g.signal,
    reasonCount: g.reasonCount,
    reasonName: g.reasonName,
    state: g.state,
  );

  ReactorsPage _reactors(ReactorsPage p) => ReactorsPage(
    reactors: [
      for (final r in p.reactors) ForumReactor(person: _offline.author(r.person), reaction: r.reaction, at: r.at),
    ],
    page: p.page,
    total: p.total,
    hasMore: p.hasMore,
    error: p.error,
  );

  @override
  String? get viewerId => inner.viewerId;
  @override
  ForumRepository get forum => inner.forum;

  @override
  Future<TimelinePage> page({
    int page = 1,
    int limit = 10,
    TimelineSort sort = TimelineSort.top,
    DateTime? asOf,
  }) async {
    final p = await inner.page(page: page, limit: limit, sort: sort, asOf: asOf);
    return TimelinePage(
      posts: p.posts.map(_offline.post).toList(),
      page: p.page,
      hasNext: p.hasNext,
      asOf: p.asOf,
      total: p.total,
    );
  }

  @override
  Future<List<RailRow>> rails() async => [
    for (final row in await inner.rails()) RailRow(kind: row.kind, items: row.items.map(_railItem).toList()),
  ];

  @override
  Future<List<PersonSuggestion>> suggestions({int limit = 8, int page = 1}) async =>
      (await inner.suggestions(limit: limit, page: page)).map(_person).toList();

  @override
  Future<List<GroupSuggestion>> groupSuggestions({int limit = 3}) async =>
      (await inner.groupSuggestions(limit: limit)).map(_group).toList();

  @override
  Future<Map<String, Relation?>> relations(List<String> ids) async => {
    for (final e in (await inner.relations(ids)).entries) e.key: _offline.relation(e.value),
  };

  @override
  Future<Relation?> relation(String userId) async => _offline.relation(await inner.relation(userId));

  @override
  Future<ConnectionsPage> connections({String? search, int page = 1, int limit = 20}) async {
    final p = await inner.connections(search: search, page: page, limit: limit);
    return ConnectionsPage(
      people: p.people.map(_offline.author).toList(),
      page: p.page,
      total: p.total,
      hasMore: p.hasMore,
      error: p.error,
    );
  }

  @override
  Future<FeedPost> post(String slug) async => _offline.post(await inner.post(slug));

  @override
  Future<FeedPost> repost(FeedPost card) async => _offline.post(await inner.repost(card));

  @override
  Future<ReactorsPage> reactors(String threadId, {ReactionKind? kind, int page = 1, int limit = 20}) async =>
      _reactors(await inner.reactors(threadId, kind: kind, page: page, limit: limit));

  @override
  Future<ReactorsPage> replyReactors(String replyId, {ReactionKind? kind, int page = 1, int limit = 20}) async =>
      _reactors(await inner.replyReactors(replyId, kind: kind, page: page, limit: limit));

  @override
  Future<ReplyPage> replies(String slug, {ReplySort? sort, int page = 1, int limit = 10}) async {
    final p = await inner.replies(slug, sort: sort, page: page, limit: limit);
    return ReplyPage(replies: p.replies.map(_offline.reply).toList(), page: p.page, total: p.total, hasMore: p.hasMore);
  }

  @override
  Future<FeedReply> reply(
    String threadId, {
    required String bodyHtml,
    String? parentId,
    ForumAttachment? attachment,
  }) async =>
      _offline.reply(await inner.reply(threadId, bodyHtml: bodyHtml, parentId: parentId, attachment: attachment));

  @override
  Future<FeedReply> editReply(String replyId, String bodyHtml) async =>
      _offline.reply(await inner.editReply(replyId, bodyHtml));

  @override
  Future<int> updates(DateTime since) => inner.updates(since);
  @override
  Future<void> signals(List<TimelineSignal> batch) => inner.signals(batch);
  @override
  Future<void> hide(String threadId) => inner.hide(threadId);
  @override
  Future<void> unhide(String threadId) => inner.unhide(threadId);
  @override
  Future<void> mute(String authorId) => inner.mute(authorId);
  @override
  Future<void> unmute(String authorId) => inner.unmute(authorId);
  @override
  Future<Set<String>> followingIds() => inner.followingIds();
  @override
  Future<void> setFollowing(String memberId, bool follow) => inner.setFollowing(memberId, follow);
  @override
  Future<int> unreadNotifications() => inner.unreadNotifications();
  @override
  Future<ConnectResult> invite(String userId, {String? note}) => inner.invite(userId, note: note);
  @override
  Future<void> withdrawInvitation(String invitationId) => inner.withdrawInvitation(invitationId);
  @override
  Future<void> dismissSuggestion(String userId) => inner.dismissSuggestion(userId);
  @override
  Future<GroupJoinOutcome> joinGroup(String slug, {String? note}) => inner.joinGroup(slug, note: note);
  @override
  Future<void> leaveGroup(String slug) => inner.leaveGroup(slug);
  @override
  Future<void> recordView(String threadId) => inner.recordView(threadId);
  @override
  Future<void> react(String threadId, ReactionKind? kind) => inner.react(threadId, kind);
  @override
  Future<void> setSaved(String threadId, bool saved) => inner.setSaved(threadId, saved);
  @override
  Future<FeedPoll> vote(String threadId, List<String> optionIds, {required bool open}) =>
      inner.vote(threadId, optionIds, open: open);
  @override
  Future<FeedPoll> unvote(String threadId, {required bool open}) => inner.unvote(threadId, open: open);
  @override
  Future<void> deleteThread(String threadId) => inner.deleteThread(threadId);
  @override
  Future<void> setCommentScope(String threadId, CommentScope scope, {required bool linkedinPass}) =>
      inner.setCommentScope(threadId, scope, linkedinPass: linkedinPass);
  @override
  Future<void> report({String? threadId, String? replyId, required ReportReason reason, String? note}) =>
      inner.report(threadId: threadId, replyId: replyId, reason: reason, note: note);
  @override
  Future<void> deleteReply(String replyId) => inner.deleteReply(replyId);
  @override
  Future<void> reactToReply(String replyId, ReactionKind? kind) => inner.reactToReply(replyId, kind);
  @override
  Future<void> setReplyHidden(String replyId, bool hidden) => inner.setReplyHidden(replyId, hidden);
  @override
  Future<String> sendMessage(String personId, String message) => inner.sendMessage(personId, message);

  @override
  Future<FeedPost> createPost(PostDraft draft, {required bool linkedinPass}) async =>
      _offline.post(await inner.createPost(draft, linkedinPass: linkedinPass));

  @override
  Future<FeedPost> updatePost(
    String threadId,
    PostDraft draft, {
    required bool linkedinPass,
    bool removeDocument = false,
  }) async => _offline.post(
    await inner.updatePost(threadId, draft, linkedinPass: linkedinPass, removeDocument: removeDocument),
  );

  @override
  Future<List<ScheduledPost>> scheduledPosts() async => [
    for (final s in await inner.scheduledPosts()) ScheduledPost(post: _offline.post(s.post), at: s.at),
  ];

  @override
  Future<void> reschedule(String threadId, DateTime? at) => inner.reschedule(threadId, at);

  @override
  Future<TimelineHashtags> hashtags() => inner.hashtags();
}
