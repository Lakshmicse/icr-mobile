import '../../feed/feed_models.dart';
import '../../feed/forum_json.dart';
import '../../forum/demo_forum_content.dart';
import '../../forum/demo_forum_repository.dart';
import '../../forum/forum_models.dart' show ForumAttachment, ForumReactor, ReportReason;
import '../../forum/forum_repository.dart';
import 'timeline_models.dart';
import 'timeline_repository.dart';

const _demo = 'assets/images/demo';

/// The Home timeline's designed sample content (`FEED_SOURCE=demo`), for reviewing every card without a seeded
/// database: a post of each kind the timeline draws (words with hashtags, a mention and a link; long words; one to
/// seven photos; a video; a document; an article; a poll before and after voting; a repost with thoughts and a
/// wordless one; a discussion; a question; a group post; a connections-only and a followers-only post; the reader's
/// own post with its impressions; a celebration) under every kind of line above a post, with the rows between them,
/// people and groups to suggest, comments and reactions.
///
/// The people and companies are invented. Actions succeed locally (the controller has already shown them) and are
/// sent nowhere; a poll vote is counted here so the bars move.
class DemoTimelineRepository implements TimelineRepository {
  DemoTimelineRepository({DateTime? now}) : now = now ?? DateTime.now() {
    _posts = _designed();
  }

  /// The moment the sample's ages count from.
  final DateTime now;
  late final List<FeedPost> _posts;
  final Map<String, List<FeedReply>> _addedReplies = {};
  var _sequence = 0;

  /// The reader: the app's demo member, as everywhere in demo mode (`viewerOf`).
  static const me = DemoForumContent.me;

  static const asha = FeedAuthor(
    id: 'demo-asha',
    name: 'Asha Menon',
    headline: 'Facilities Director · Northgate Campus',
    photo: FeedPicture.asset('$_demo/avatar_sarah.jpg'),
  );
  static const kiran = FeedAuthor(
    id: 'demo-kiran',
    name: 'Kiran Rao',
    headline: 'Energy Manager · Harbourline Estates',
    photo: FeedPicture.asset('$_demo/avatar_david.jpg'),
  );
  static const leela = FeedAuthor(
    id: 'demo-leela',
    name: 'Leela Varghese',
    headline: 'Workplace Strategy Lead',
    photo: FeedPicture.asset('$_demo/avatar_elena.jpg'),
  );
  static const tomas = FeedAuthor(
    id: 'demo-tomas',
    name: 'Tomás Ortega',
    headline: 'Building Services Engineer · Crestline Realty',
    photo: FeedPicture.asset('$_demo/avatar_marcus.jpg'),
  );
  static const nadia = FeedAuthor(
    id: 'demo-nadia',
    name: 'Nadia Qureshi',
    headline: 'Head of Procurement · Meridian Properties',
    photo: FeedPicture.asset('$_demo/mentorship/avatar_sophia.jpg'),
  );
  static const vikram = FeedAuthor(
    id: 'demo-vikram',
    name: 'Vikram Desai',
    headline: 'Head of Operations · Lakeview Tech Park',
    photo: FeedPicture.asset('$_demo/avatar_arvind.jpg'),
  );
  static const farah = FeedAuthor(
    id: 'demo-farah',
    name: 'Farah Iqbal',
    headline: 'Sustainability Consultant',
    photo: FeedPicture.asset('$_demo/mentorship/avatar_lisa.jpg'),
  );
  static const daniel = FeedAuthor(
    id: 'demo-daniel',
    name: 'Daniel Brooks',
    headline: 'Smart Buildings Architect · Bluestone FM',
    photo: FeedPicture.asset('$_demo/mentorship/avatar_james.jpg'),
  );
  static const meera = FeedAuthor(
    id: 'demo-meera',
    name: 'Meera Pillai',
    headline: 'Property Manager · Crestline Realty',
    photo: FeedPicture.asset('$_demo/mentorship/avatar_emma.jpg'),
  );
  static const sameer = FeedAuthor(
    id: 'demo-sameer',
    name: 'Sameer Joshi',
    headline: 'HSE Manager · Harbourline Estates',
    photo: FeedPicture.asset('$_demo/mentorship/avatar_michael.jpg'),
  );
  static const ritu = FeedAuthor(id: 'demo-ritu', name: 'Ritu Malhotra', headline: 'Soft Services Lead');

  /// The reader's connections (first degree); everyone else in the sample is second or third.
  static const _connected = {'demo-asha', 'demo-kiran', 'demo-tomas', 'demo-meera', 'demo-sameer'};

  /// Whom the reader follows.
  static const _followed = {'demo-asha', 'demo-kiran', 'demo-tomas', 'demo-leela', 'demo-meera', 'demo-sameer'};

  /// Every person the sample names, for reactions and the Send list.
  static const people = [asha, kiran, leela, tomas, nadia, vikram, farah, daniel, meera, sameer, ritu];

  @override
  String? get viewerId => me.id;

  /// The same sample content for a discussion's page, the composer and the Forums tab.
  @override
  late final ForumRepository forum = DemoForumRepository(now: now);

  // --- the feed --------------------------------------------------------------------------------------------------

  @override
  Future<TimelinePage> page({
    int page = 1,
    int limit = 10,
    TimelineSort sort = TimelineSort.top,
    DateTime? asOf,
  }) async {
    final ordered = sort == TimelineSort.recent
        ? ([..._posts]..sort((a, b) => b.createdAt.compareTo(a.createdAt)))
        : _posts;
    final start = (page - 1) * limit;
    final slice = start >= ordered.length ? const <FeedPost>[] : ordered.skip(start).take(limit).toList();
    return TimelinePage(
      posts: slice,
      page: page,
      hasNext: start + limit < ordered.length,
      total: ordered.length,
      asOf: asOf ?? now,
    );
  }

  @override
  Future<int> updates(DateTime since) async => 0;

  @override
  Future<List<RailRow>> rails() async => [
    RailRow(
      kind: RailKind.jobs,
      items: [
        _rail(
          RailKind.jobs,
          'demo-job-1',
          'Facilities Manager - Technology Campus',
          'Northgate Campus',
          'Hyderabad',
          '$_demo/jobs/company_logo.png',
          const RailStat(kind: RailStatKind.applicants, value: 14),
          const RailReason(signal: RailSignal.network, count: 2),
        ),
        _rail(
          RailKind.jobs,
          'demo-job-2',
          'Energy Engineer',
          'Harbourline Estates',
          'Pune',
          '$_demo/jobs/logo_green.png',
          const RailStat(kind: RailStatKind.applicants, value: 1),
          const RailReason(signal: RailSignal.isNew),
        ),
        _rail(
          RailKind.jobs,
          'demo-job-3',
          'Soft Services Supervisor',
          'Bluestone FM',
          'Bengaluru',
          '$_demo/jobs/logo_bluedot.png',
          null,
          const RailReason(signal: RailSignal.popular),
        ),
      ],
    ),
    RailRow(
      kind: RailKind.learning,
      items: [
        _rail(
          RailKind.learning,
          'demo-course-1',
          'Certificate in Facility Operations',
          'ICR',
          '5 days · 35 hours',
          '$_demo/learning/course_cover_clean.png',
          const RailStat(kind: RailStatKind.learners, value: 128),
          const RailReason(signal: RailSignal.interest, topic: 'Facility Management'),
        ),
        _rail(
          RailKind.learning,
          'demo-course-2',
          'Workplace Compliance Essentials',
          'Crestline Academy',
          '2 days',
          '$_demo/learning/hub_card_compliance.jpg',
          const RailStat(kind: RailStatKind.learners, value: 1),
          const RailReason(signal: RailSignal.followers, count: 3),
        ),
      ],
    ),
    RailRow(
      kind: RailKind.marketplace,
      items: [
        _rail(
          RailKind.marketplace,
          'demo-supplier-1',
          'GreenGuard Services',
          'Pest control and landscaping',
          'Chennai',
          '$_demo/marketplace/lockup_greenguard.png',
          const RailStat(kind: RailStatKind.rating, value: 4.7),
          const RailReason(signal: RailSignal.popular),
        ),
        _rail(
          RailKind.marketplace,
          'demo-supplier-2',
          'InnoWork Interiors',
          'Workplace fit-outs',
          'Mumbai',
          '$_demo/marketplace/lockup_innowork.png',
          const RailStat(kind: RailStatKind.rating, value: 4.2),
          const RailReason(signal: RailSignal.network, count: 1),
        ),
      ],
    ),
    RailRow(
      kind: RailKind.mentors,
      items: [
        _rail(
          RailKind.mentors,
          'demo-mentor-1',
          'Farah Iqbal',
          'Net-zero roadmaps for portfolios',
          'Sustainability & ESG',
          '$_demo/mentorship/avatar_lisa.jpg',
          const RailStat(kind: RailStatKind.followers, value: 42),
          const RailReason(signal: RailSignal.network, count: 1),
        ),
        _rail(
          RailKind.mentors,
          'demo-mentor-2',
          'Daniel Brooks',
          'Smart buildings, from BMS to analytics',
          'Facility Management',
          '$_demo/mentorship/avatar_james.jpg',
          const RailStat(kind: RailStatKind.rating, value: 4.9),
          const RailReason(signal: RailSignal.popular),
        ),
      ],
    ),
  ];

  RailItem _rail(
    RailKind kind,
    String id,
    String title,
    String subtitle,
    String meta,
    String picture,
    RailStat? stat,
    RailReason reason,
  ) => RailItem(
    id: id,
    kind: kind,
    title: title,
    subtitle: subtitle,
    meta: meta,
    picture: FeedPicture.asset(picture),
    href: switch (kind) {
      RailKind.jobs => '/jobs/$id',
      RailKind.learning => '/learning/professional-development/$id',
      RailKind.marketplace => '/companies/$id',
      RailKind.mentors => '/mentorship/mentors/$id',
    },
    stat: stat,
    reason: reason,
  );

  @override
  Future<void> signals(List<TimelineSignal> batch) async {}

  @override
  Future<void> hide(String threadId) async {}

  @override
  Future<void> unhide(String threadId) async {}

  @override
  Future<void> mute(String authorId) async {}

  @override
  Future<void> unmute(String authorId) async {}

  @override
  Future<Set<String>> followingIds() async => {..._followed};

  @override
  Future<void> setFollowing(String memberId, bool follow) async {}

  @override
  Future<int> unreadNotifications() async => 3;

  // --- the network ----------------------------------------------------------------------------------------------

  @override
  Future<Map<String, Relation?>> relations(List<String> ids) async => {for (final id in ids) id: _relationOf(id)};

  @override
  Future<Relation?> relation(String userId) async => _relationOf(userId);

  Relation _relationOf(String id) {
    if (id == me.id) return const Relation(state: RelationState.self, connections: 214);
    if (_connected.contains(id)) return const Relation(state: RelationState.connected, degree: 1, connections: 380);
    if (id == leela.id) {
      return const Relation(state: RelationState.none, degree: 2, mutualCount: 4, mutuals: [asha], connections: 96);
    }
    return const Relation(state: RelationState.none, degree: 3, connections: 40);
  }

  @override
  Future<ConnectResult> invite(String userId, {String? note}) async => ConnectResult(
    outcome: ConnectOutcome.sent,
    relation: Relation(state: RelationState.invitedByMe, invitationId: 'demo-invitation-$userId'),
  );

  @override
  Future<void> withdrawInvitation(String invitationId) async {}

  @override
  Future<List<PersonSuggestion>> suggestions({int limit = 8, int page = 1}) async => [
    PersonSuggestion(
      person: leela,
      mutualCount: 4,
      mutuals: const [asha],
      reason: const SuggestionReason(signal: SuggestionSignal.mutual, count: 4),
    ),
    PersonSuggestion(
      person: nadia,
      company: 'Meridian Properties',
      reason: const SuggestionReason(signal: SuggestionSignal.company, name: 'Meridian Properties'),
    ),
    PersonSuggestion(
      person: daniel,
      reason: const SuggestionReason(signal: SuggestionSignal.school, name: 'College of Engineering'),
    ),
    PersonSuggestion(
      person: ritu,
      reason: const SuggestionReason(signal: SuggestionSignal.group, name: 'Pune Site Heads'),
    ),
    PersonSuggestion(
      person: farah,
      reason: const SuggestionReason(signal: SuggestionSignal.followsYou),
    ),
  ].take(limit).toList();

  @override
  Future<void> dismissSuggestion(String userId) async {}

  @override
  Future<ConnectionsPage> connections({String? search, int page = 1, int limit = 20}) async {
    final q = search?.trim().toLowerCase() ?? '';
    final found = [
      for (final p in people)
        if (_connected.contains(p.id) && (q.isEmpty || p.name.toLowerCase().contains(q))) p,
    ];
    return ConnectionsPage(people: page == 1 ? found : const [], total: found.length);
  }

  @override
  Future<List<GroupSuggestion>> groupSuggestions({int limit = 3}) async => [
    const GroupSuggestion(
      id: 'demo-group-1',
      slug: 'chiller-plant-operators',
      name: 'Chiller Plant Operators',
      description: 'Maintenance logs, retrofits and the odd 3 a.m. trip.',
      logo: FeedPicture.asset('$_demo/councils/cover_smart_buildings.png'),
      memberCount: 1204,
      signal: GroupSignal.connections,
      reasonCount: 3,
    ),
    const GroupSuggestion(
      id: 'demo-group-2',
      slug: 'net-zero-buildings',
      name: 'Net-Zero Buildings',
      description: 'Roadmaps, data and supplier engagement for decarbonising portfolios.',
      logo: FeedPicture.asset('$_demo/councils/cover_sustainability.png'),
      memberCount: 86,
      isPrivate: true,
      joinApproval: GroupJoinApproval.admin,
      signal: GroupSignal.topic,
      reasonName: 'ESG',
    ),
    const GroupSuggestion(
      id: 'demo-group-3',
      slug: 'workplace-experience',
      name: 'Workplace Experience',
      logo: FeedPicture.asset('$_demo/councils/cover_real_estate.png'),
      memberCount: 1,
    ),
  ].take(limit).toList();

  @override
  Future<GroupJoinOutcome> joinGroup(String slug, {String? note}) async =>
      slug == 'net-zero-buildings' ? GroupJoinOutcome.requested : GroupJoinOutcome.joined;

  @override
  Future<void> leaveGroup(String slug) async {}

  // --- a post ---------------------------------------------------------------------------------------------------

  @override
  Future<FeedPost> post(String slug) async {
    for (final p in _posts) {
      for (final candidate in [p, ?p.original]) {
        if (candidate.slug == slug) {
          // The sample's discussions hold an excerpt; their page holds the words whole.
          return candidate.bodyHtml != null
              ? candidate
              : candidate.copyWith(bodyHtml: ForumJson.textToHtml(_wholeText(candidate)), detailLoaded: true);
        }
      }
    }
    throw StateError('No sample post $slug');
  }

  String _wholeText(FeedPost p) => p.body.endsWith('…')
      ? '${p.body.substring(0, p.body.length - 1)} and what we would do differently next time.\n\nThe short '
            'version: start the data request a quarter earlier than you think you need to.'
      : p.body;

  @override
  Future<void> recordView(String threadId) async {}

  @override
  Future<void> react(String threadId, ReactionKind? kind) async {}

  @override
  Future<void> setSaved(String threadId, bool saved) async {}

  @override
  Future<FeedPoll> vote(String threadId, List<String> optionIds, {required bool open}) async {
    final poll = _pollOf(threadId);
    final before = poll.myOptionIds;
    final options = [
      for (final o in poll.options)
        FeedPollOption(
          id: o.id,
          label: o.label,
          votes: o.votes + (optionIds.contains(o.id) ? 1 : 0) - (before.contains(o.id) ? 1 : 0),
        ),
    ];
    return _pollWith(poll, options, optionIds, open: open, votersDelta: before.isEmpty ? 1 : 0);
  }

  @override
  Future<FeedPoll> unvote(String threadId, {required bool open}) async {
    final poll = _pollOf(threadId);
    final options = [
      for (final o in poll.options)
        FeedPollOption(id: o.id, label: o.label, votes: o.votes - (poll.myOptionIds.contains(o.id) ? 1 : 0)),
    ];
    return _pollWith(poll, options, const [], open: open, votersDelta: poll.voted ? -1 : 0);
  }

  FeedPoll _pollOf(String threadId) => _posts.firstWhere((p) => p.id == threadId && p.poll != null).poll!;

  FeedPoll _pollWith(
    FeedPoll poll,
    List<FeedPollOption> options,
    List<String> mine, {
    required bool open,
    required int votersDelta,
  }) {
    final next = FeedPoll(
      id: poll.id,
      options: options,
      totalVotes: poll.totalVotes + votersDelta,
      myOptionId: mine.isEmpty ? null : mine.first,
      myOptionIds: mine,
      open: open,
      question: poll.question,
      closesAt: poll.closesAt,
      closed: poll.closed,
      allowMultiple: poll.allowMultiple,
    );
    final i = _posts.indexWhere((p) => p.poll?.id == poll.id);
    if (i >= 0) _posts[i] = _posts[i].copyWith(poll: next);
    return next;
  }

  @override
  Future<FeedPost> repost(FeedPost card) async => FeedPost(
    id: 'demo-repost-${++_sequence}',
    slug: 'shared-a-post-demo-$_sequence',
    author: me,
    createdAt: DateTime.now(),
    title: 'Shared a post',
    body: '',
    bodyHtml: '',
    kind: ThreadKind.post,
    original: card,
  );

  @override
  Future<void> deleteThread(String threadId) async {}

  @override
  Future<void> setCommentScope(String threadId, CommentScope scope, {required bool linkedinPass}) async {}

  @override
  Future<void> report({String? threadId, String? replyId, required ReportReason reason, String? note}) async {}

  @override
  Future<ReactorsPage> reactors(String threadId, {ReactionKind? kind, int page = 1, int limit = 20}) async {
    final post = _posts.firstWhere((p) => p.id == threadId, orElse: () => _posts.first);
    return _reactorsFor(post.reactionCounts, kind: kind, page: page, limit: limit);
  }

  @override
  Future<ReactorsPage> replyReactors(String replyId, {ReactionKind? kind, int page = 1, int limit = 20}) async =>
      _reactorsFor(const {ReactionKind.like: 2, ReactionKind.insightful: 1}, kind: kind, page: page, limit: limit);

  /// The sample's people, one reaction each, as many of each kind as the counts give.
  ReactorsPage _reactorsFor(
    Map<ReactionKind, int> counts, {
    ReactionKind? kind,
    required int page,
    required int limit,
  }) {
    final all = <ForumReactor>[];
    var i = 0;
    for (final e in counts.entries) {
      if (kind != null && e.key != kind) continue;
      for (var n = 0; n < e.value; n++) {
        all.add(
          ForumReactor(
            person: people[i % people.length],
            reaction: e.key,
            at: now.subtract(Duration(minutes: 7 * i + 3)),
          ),
        );
        i++;
      }
    }
    final start = (page - 1) * limit;
    return ReactorsPage(
      reactors: start >= all.length ? const [] : all.skip(start).take(limit).toList(),
      page: page,
      total: all.length,
      hasMore: start + limit < all.length,
    );
  }

  // --- comments -------------------------------------------------------------------------------------------------

  @override
  Future<ReplyPage> replies(String slug, {ReplySort? sort, int page = 1, int limit = 10}) async {
    final all = [...?_addedReplies[slug], ..._repliesOf(slug)];
    final start = (page - 1) * limit;
    return ReplyPage(
      replies: start >= all.length ? const [] : all.skip(start).take(limit).toList(),
      page: page,
      total: all.length,
      hasMore: start + limit < all.length,
    );
  }

  List<FeedReply> _repliesOf(String slug) => switch (slug) {
    'demo-chiller-checklist' => [
      _reply(
        'demo-c1',
        kiran,
        'We added the refrigerant log to ours after an audit flagged it.',
        minutes: 50,
        likes: 6,
        children: [
          _reply('demo-c1a', asha, 'Good one. Which format do you keep it in?', minutes: 41, parent: 'demo-c1'),
          _reply('demo-c1b', kiran, 'A shared sheet, one tab a chiller.', minutes: 30, parent: 'demo-c1', likes: 1),
        ],
      ),
      _reply(
        'demo-c2',
        meera,
        'Spares list with lead times saved us twice this year.',
        minutes: 95,
        likes: 3,
        edited: true,
      ),
      FeedReply(
        id: 'demo-c3',
        author: sameer,
        body: '',
        bodyHtml: '',
        createdAt: now.subtract(const Duration(minutes: 20)),
        photo: const FeedPicture.asset('$_demo/post_rooftop_hvac.jpg'),
        attachmentName: 'plant-room.jpg',
        meta: ForumJson.organisationOf(sameer.headline),
        role: ForumJson.roleOf(sameer.headline),
      ),
    ],
    _ => [
      _reply('demo-g1', leela, 'Thanks for sharing this.', minutes: 120, likes: 1),
      _reply('demo-g2', tomas, 'Bookmarking for our next handover.', minutes: 64),
    ],
  };

  FeedReply _reply(
    String id,
    FeedAuthor author,
    String text, {
    required int minutes,
    int likes = 0,
    String? parent,
    bool edited = false,
    List<FeedReply> children = const [],
  }) {
    final at = now.subtract(Duration(minutes: minutes));
    return FeedReply(
      id: id,
      author: author,
      body: text,
      bodyHtml: ForumJson.textToHtml(text),
      createdAt: at,
      meta: ForumJson.organisationOf(author.headline),
      role: ForumJson.roleOf(author.headline),
      likes: likes,
      reactionCounts: likes == 0 ? const {} : {ReactionKind.like: likes},
      parentId: parent,
      canEdit: author.id == me.id,
      edited: edited,
      editedAt: edited ? at.add(const Duration(minutes: 5)) : null,
      children: children,
    );
  }

  @override
  Future<FeedReply> reply(
    String threadId, {
    required String bodyHtml,
    String? parentId,
    ForumAttachment? attachment,
  }) async {
    final reply = FeedReply(
      id: 'demo-reply-${++_sequence}',
      author: me,
      body: ForumJson.plainText(bodyHtml),
      bodyHtml: bodyHtml,
      createdAt: DateTime.now(),
      parentId: parentId,
      canEdit: true,
      mentions: ForumJson.mentionsIn(bodyHtml),
      attachmentName: attachment?.fileName,
      attachmentUrl: attachment?.url,
      photo: attachment?.url == null || !attachment!.isPicture ? null : FeedPicture.network(attachment.url!),
    );
    final slug = _posts.where((p) => p.id == threadId).map((p) => p.slug).firstOrNull;
    if (slug != null && parentId == null) _addedReplies.putIfAbsent(slug, () => []).insert(0, reply);
    return reply;
  }

  @override
  Future<FeedReply> editReply(String replyId, String bodyHtml) async => FeedReply(
    id: replyId,
    author: me,
    body: ForumJson.plainText(bodyHtml),
    bodyHtml: bodyHtml,
    createdAt: DateTime.now(),
    canEdit: true,
    edited: true,
    editedAt: DateTime.now(),
  );

  @override
  Future<void> deleteReply(String replyId) async {}

  @override
  Future<void> reactToReply(String replyId, ReactionKind? kind) async {}

  @override
  Future<void> setReplyHidden(String replyId, bool hidden) async {}

  @override
  Future<String> sendMessage(String personId, String message) async => 'demo-conversation-$personId';

  // --- the post box ---------------------------------------------------------------------------------------------

  /// Told of each post the reader writes ([createPost]) or edits ([updatePost]) here, as the box gets it back: the
  /// groups' sample (`DemoGroupsRepository(timeline:)`) keeps the ones written to its groups in their lists, as the API
  /// lists a post written with `groupId` in its group (GROUPS.md §3.4). A post scheduled for later is not told: on the
  /// API it is in no list until its time. Null tells nobody.
  void Function(FeedPost post)? onWritten;

  @override
  Future<FeedPost> createPost(PostDraft draft, {required bool linkedinPass}) async {
    final post = _written('demo-post-${++_sequence}', draft, DateTime.now());
    if (draft.scheduledFor == null) onWritten?.call(post);
    return post;
  }

  @override
  Future<FeedPost> updatePost(
    String threadId,
    PostDraft draft, {
    required bool linkedinPass,
    bool removeDocument = false,
  }) async {
    final before = _posts.where((p) => p.id == threadId).firstOrNull;
    final post = _written(threadId, draft, before?.createdAt ?? DateTime.now());
    onWritten?.call(post);
    return post;
  }

  /// A post the reader wrote in the sample: their words and settings, and the group, chapter or council it was written
  /// to (GROUPS.md §2.21), which the box sends back unchanged on an edit. The demo forum stores no file, so each photo
  /// is drawn with one of the sample's own pictures and a video with the sample clip.
  FeedPost _written(String id, PostDraft draft, DateTime at) {
    final words = ForumJson.plainText(draft.bodyHtml);
    final options = [
      for (final o in draft.pollOptions)
        if (o.trim().isNotEmpty) o.trim(),
    ];
    return FeedPost(
      id: id,
      slug: id,
      author: me,
      createdAt: at,
      title: words.isEmpty ? 'Shared a post' : words.split('\n').first,
      body: words,
      bodyHtml: draft.bodyHtml,
      mentions: ForumJson.mentionsIn(draft.bodyHtml),
      tags: [for (final t in draft.tags) '#${t.replaceFirst('#', '')}'],
      images: [for (final (i, _) in draft.imageIds.indexed) FeedPicture.asset(_photos[i % _photos.length])],
      imageAlts: draft.imageAlts,
      videos: [if (draft.videoId != null) _sampleClip],
      kind: ThreadKind.post,
      // A placed post is for its place's readers: the API stores ANYONE with it.
      audience: draft.place == null ? draft.audience : PostAudience.anyone,
      group: draft.place,
      commentScope: draft.commentScope,
      file: draft.document == null
          ? null
          : FeedFile(
              uploadId: draft.document!.uploadId,
              fileName: draft.document!.fileName,
              fileSize: draft.document!.fileSize,
              url: draft.document!.url,
            ),
      poll: options.isEmpty
          ? null
          : FeedPoll(
              id: 'demo-poll-$id',
              question: draft.pollQuestion,
              options: [
                for (final (i, label) in options.indexed) FeedPollOption(id: '$id-o$i', label: label, votes: 0),
              ],
              totalVotes: 0,
              closesAt: draft.pollClosesAt,
            ),
      impressions: 0,
      reason: const TimelineReason(source: TimelineSource.own),
    );
  }

  @override
  Future<List<ScheduledPost>> scheduledPosts() async => const [];

  @override
  Future<void> reschedule(String threadId, DateTime? at) async {}

  @override
  Future<TimelineHashtags> hashtags() async => const TimelineHashtags(
    following: ['facilitymanagement', 'esg'],
    trending: [
      TrendingHashtag(tag: 'hvac', posts: 14),
      TrendingHashtag(tag: 'esg', posts: 11, following: true),
      TrendingHashtag(tag: 'smartbuildings', posts: 8),
    ],
  );

  // --- the sample -------------------------------------------------------------------------------------------------

  DateTime _ago(Duration d) => now.subtract(d);

  /// A public sample clip (Flutter's own documentation assets): the sample bundles no video.
  static const _sampleClip = 'https://flutter.github.io/assets-for-api-docs/assets/videos/butterfly.mp4';

  static const _photos = [
    '$_demo/post_control_room.jpg',
    '$_demo/post_green_tower.jpg',
    '$_demo/post_rooftop_hvac.jpg',
    '$_demo/cover_town.jpg',
    '$_demo/events/card_bms.jpg',
    '$_demo/events/card_summit.jpg',
    '$_demo/mentorship/banner_photo.jpg',
  ];

  List<FeedPicture> _pictures(int n) => [for (final p in _photos.take(n)) FeedPicture.asset(p)];

  FeedPost _post(
    String id,
    FeedAuthor author, {
    required Duration age,
    required TimelineReason reason,
    String html = '',
    ThreadKind kind = ThreadKind.post,
    String? title,
    String? excerpt,
    int photos = 0,
    List<String> alts = const [],
    List<String> videos = const [],
    Map<ReactionKind, int> counts = const {},
    ReactionKind? mine,
    int comments = 0,
    int reposts = 0,
    bool saved = false,
    FeedPoll? poll,
    PostAudience audience = PostAudience.anyone,
    CommentScope commentScope = CommentScope.anyone,
    RepostedPost? repostOf,
    FeedPost? original,
    bool repostGone = false,
    int? impressions,
    FeedFile? file,
    FeedArticle? article,
    FeedAchievement? achievement,
    FeedGroupRef? group,
    List<String> tags = const [],
    FeedReplyPreview? latestReply,
    String? categoryKey,
  }) {
    final isPost = kind == ThreadKind.post;
    final words = ForumJson.plainText(html);
    final likes = counts.values.fold<int>(0, (a, b) => a + b);
    final kinds = topReactionKinds(counts);
    return FeedPost(
      id: id,
      slug: id,
      author: author,
      createdAt: _ago(age),
      title: title ?? (words.isEmpty ? 'Shared a post' : words.split('\n').first),
      body: isPost ? words : (excerpt ?? words),
      bodyHtml: isPost ? html : null,
      mentions: ForumJson.mentionsIn(html),
      tags: tags,
      images: _pictures(photos),
      imageAlts: alts,
      videos: videos,
      reactions: likes,
      reactionKinds: kinds,
      reactionCounts: counts,
      myReaction: mine,
      comments: comments,
      shares: reposts,
      saved: saved,
      showFollow: author.id != me.id && !_followed.contains(author.id),
      poll: poll,
      kind: kind,
      categoryKey: categoryKey,
      audience: audience,
      commentScope: commentScope,
      repostOf: repostOf,
      original: original,
      repostGone: repostGone,
      impressions: impressions,
      file: file,
      article: article,
      achievement: achievement,
      group: group,
      latestReply: latestReply,
      reason: reason,
    );
  }

  static const _own = TimelineReason(source: TimelineSource.own);
  static const _connection = TimelineReason(source: TimelineSource.connection, degree: 1);
  static const _following = TimelineReason(source: TimelineSource.following);

  List<FeedPost> _designed() {
    final pune = const FeedGroupRef(id: 'demo-pune', slug: 'pune-site-heads', name: 'Pune Site Heads');
    final tankOriginal = _post(
      'demo-cooling-tower',
      vikram,
      age: const Duration(days: 2),
      reason: const TimelineReason(source: TimelineSource.discover),
      html:
          '<p>Cooling tower season is here. Drift eliminators checked, basins cleaned, and the legionella plan '
          'reviewed with the water treatment vendor. Anything else you put on the pre-summer list?</p>',
      photos: 1,
      alts: const ['The cooling towers on the roof of a tech park block'],
      counts: const {ReactionKind.like: 31, ReactionKind.insightful: 6},
      comments: 9,
      reposts: 4,
    );
    return [
      // The reader's own post of the last hour leads Top, with its impressions.
      _post(
        'demo-chiller-checklist',
        me,
        age: const Duration(minutes: 35),
        reason: _own,
        html:
            '<p>Our chiller plant handover checklist, after three handovers this year: pre-commissioning tests, '
            'the spares list, the AMC terms and the O&amp;M manuals in one folder. What would you add? '
            '#facilitymanagement #hvac</p>',
        tags: const ['#facilitymanagement', '#hvac'],
        counts: const {ReactionKind.like: 12, ReactionKind.support: 2},
        comments: 4,
        reposts: 1,
        impressions: 58,
      ),
      // Words with hashtags, a mention and a link; a connection's post (no line above it).
      _post(
        'demo-bms-audit',
        asha,
        age: const Duration(hours: 3),
        reason: _connection,
        html:
            '<p>Wrapped up the BMS audit across all four towers with '
            '<a href="/members/demo-kiran">@Kiran Rao</a>. Sensor drift was the biggest finding: 14% of '
            'zone sensors read more than 1.5°C off.</p><p>Write-up and template: '
            'https://example.org/bms-audit-template #smartbuildings #energy</p>',
        tags: const ['#smartbuildings', '#energy'],
        counts: const {ReactionKind.like: 42, ReactionKind.celebrate: 9, ReactionKind.insightful: 6},
        mine: ReactionKind.like,
        comments: 12,
        reposts: 3,
        latestReply: FeedReplyPreview(
          id: 'demo-asha-r1',
          author: kiran,
          excerpt: 'Glad we finally put numbers on it.',
          createdAt: _ago(const Duration(hours: 2)),
        ),
      ),
      // Long words: three lines and "… more".
      _post(
        'demo-long-read',
        leela,
        age: const Duration(hours: 5),
        reason: const TimelineReason(
          source: TimelineSource.network,
          actor: kiran,
          action: TimelineAction.reacted,
          reaction: ReactionKind.love,
        ),
        html:
            '<p>Six things I learned moving 1,200 people into a new workplace:</p>'
            '<p>1. Count the lockers twice.<br>2. The coffee machine is the real move-in date.<br>'
            '3. Neighbourhoods beat assigned desks, but only with clear booking rules.<br>'
            '4. Signage goes up a week before, not the night before.<br>5. Walk the fire routes with the '
            'wardens, not just the plans.<br>6. Ask for feedback on day 3, not day 30.</p>'
            '<p>What would you add to the list?</p>',
        counts: const {ReactionKind.like: 88, ReactionKind.love: 14, ReactionKind.funny: 5},
        comments: 21,
        reposts: 7,
      ),
      // One photo.
      _post(
        'demo-one-photo',
        tomas,
        age: const Duration(hours: 9),
        reason: _following,
        html: '<p>New plant room, day one. Everything labelled before handover, for once.</p>',
        photos: 1,
        alts: const ['A control room with screens showing the building management system'],
        counts: const {ReactionKind.like: 19},
        comments: 2,
      ),
      // Two photos.
      _post(
        'demo-two-photos',
        meera,
        age: const Duration(hours: 14),
        reason: const TimelineReason(source: TimelineSource.network, actor: asha, action: TimelineAction.commented),
        html: '<p>Before and after: the lobby refresh is done.</p>',
        photos: 2,
        counts: const {ReactionKind.like: 27, ReactionKind.celebrate: 11},
        comments: 6,
      ),
      // Three photos.
      _post(
        'demo-three-photos',
        nadia,
        age: const Duration(days: 1),
        reason: const TimelineReason(source: TimelineSource.mutual, followedBy: asha, degree: 2, mutualCount: 3),
        html: '<p>Supplier site visits this week. Three plants, three very different approaches to safety.</p>',
        photos: 3,
        counts: const {ReactionKind.like: 15, ReactionKind.support: 3},
        comments: 1,
      ),
      // Four photos.
      _post(
        'demo-four-photos',
        farah,
        age: const Duration(days: 1, hours: 6),
        reason: const TimelineReason(source: TimelineSource.hashtag, topic: 'esg'),
        html: '<p>From our green roof pilot: pollinators back within a month. #esg #biodiversity</p>',
        tags: const ['#esg', '#biodiversity'],
        photos: 4,
        counts: const {ReactionKind.like: 54, ReactionKind.love: 8},
        comments: 4,
        reposts: 2,
      ),
      // Seven photos: two over three, "+2" on the fifth.
      _post(
        'demo-many-photos',
        daniel,
        age: const Duration(days: 2),
        reason: const TimelineReason(source: TimelineSource.recommended, topic: 'Technology'),
        html: '<p>Highlights from the smart buildings meetup.</p>',
        photos: 7,
        counts: const {ReactionKind.like: 33, ReactionKind.insightful: 4},
        comments: 3,
      ),
      // A video.
      _post(
        'demo-video',
        sameer,
        age: const Duration(days: 2, hours: 4),
        reason: const TimelineReason(source: TimelineSource.popular),
        html: '<p>Two minutes on how we run a fire drill in an occupied tower.</p>',
        videos: const [_sampleClip],
        counts: const {ReactionKind.like: 40, ReactionKind.support: 6},
        comments: 5,
      ),
      // A document.
      _post(
        'demo-document',
        kiran,
        age: const Duration(days: 3),
        reason: const TimelineReason(source: TimelineSource.colleague),
        html: '<p>Our energy audit checklist, free to reuse.</p>',
        file: const FeedFile(
          uploadId: 'demo-energy-audit.pdf',
          fileName: 'energy-audit-checklist.pdf',
          fileSize: 1258291,
        ),
        counts: const {ReactionKind.like: 22},
        comments: 2,
      ),
      // An article the post announces.
      _post(
        'demo-article',
        leela,
        age: const Duration(days: 3, hours: 5),
        reason: const TimelineReason(source: TimelineSource.discover),
        article: const FeedArticle(
          id: 'demo-article-1',
          slug: 'hybrid-work-and-the-real-estate-footprint',
          title: 'Hybrid work and the real estate footprint',
          excerpt: 'What three years of badge data say about how much space we really need.',
          cover: FeedPicture.asset('$_demo/cover_town.jpg'),
          readMinutes: 6,
        ),
        counts: const {ReactionKind.like: 18, ReactionKind.insightful: 9},
        comments: 3,
      ),
      // A poll before voting, written to a group.
      _post(
        'demo-poll-open',
        meera,
        age: const Duration(hours: 20),
        reason: const TimelineReason(source: TimelineSource.group, group: 'Pune Site Heads', inGroup: true),
        group: pune,
        poll: FeedPoll(
          id: 'demo-poll-1',
          question: 'How often do you audit your vendors on site?',
          options: const [
            FeedPollOption(id: 'demo-p1-a', label: 'Every month', votes: 12),
            FeedPollOption(id: 'demo-p1-b', label: 'Every quarter', votes: 30),
            FeedPollOption(id: 'demo-p1-c', label: 'Twice a year', votes: 9),
            FeedPollOption(id: 'demo-p1-d', label: 'Once a year', votes: 4),
          ],
          totalVotes: 55,
          closesAt: now.add(const Duration(days: 5)),
        ),
        counts: const {ReactionKind.like: 6},
        comments: 4,
      ),
      // A poll the reader voted in.
      _post(
        'demo-poll-voted',
        sameer,
        age: const Duration(days: 1, hours: 2),
        reason: _connection,
        poll: FeedPoll(
          id: 'demo-poll-2',
          question: 'Biggest blocker for your net-zero plan?',
          options: const [
            FeedPollOption(id: 'demo-p2-a', label: 'Budget', votes: 41),
            FeedPollOption(id: 'demo-p2-b', label: 'Data quality', votes: 63),
            FeedPollOption(id: 'demo-p2-c', label: 'Supplier buy-in', votes: 22),
          ],
          totalVotes: 126,
          myOptionId: 'demo-p2-b',
          myOptionIds: const ['demo-p2-b'],
          closesAt: now.add(const Duration(days: 9)),
        ),
        counts: const {ReactionKind.like: 14},
        comments: 7,
      ),
      // A repost with thoughts: the reposter's words over the boxed original.
      _post(
        'demo-repost-thoughts',
        kiran,
        age: const Duration(hours: 11),
        reason: _following,
        html: '<p>Worth reading before your summer checks. We missed the basin cleaning last year and paid for it.</p>',
        repostOf: RepostedPost(
          id: tankOriginal.id,
          slug: tankOriginal.slug,
          title: tankOriginal.title,
          excerpt: tankOriginal.body,
          kind: ThreadKind.post,
          author: vikram,
          createdAt: tankOriginal.createdAt,
          images: tankOriginal.images,
          imageAlts: tankOriginal.imageAlts,
        ),
        counts: const {ReactionKind.like: 9},
        comments: 1,
      ),
      // A wordless repost: the original drawn whole under "<name> reposted this".
      _post('demo-repost-instant', tomas, age: const Duration(hours: 16), reason: _connection, original: tankOriginal),
      // A discussion: its title and excerpt.
      _post(
        'demo-discussion',
        vikram,
        age: const Duration(days: 4),
        kind: ThreadKind.discussion,
        categoryKey: 'SUSTAINABILITY_ESG',
        reason: const TimelineReason(
          source: TimelineSource.network,
          actor: meera,
          action: TimelineAction.reacted,
          reaction: ReactionKind.insightful,
        ),
        title: 'Lessons from our first Scope 3 supplier data round',
        excerpt:
            'We asked forty suppliers for activity data this quarter and got usable numbers from nine. Writing '
            'down what worked and what did not in case it helps someone starting the same exercise…',
        counts: const {ReactionKind.like: 24, ReactionKind.insightful: 10},
        comments: 8,
      ),
      // A question.
      _post(
        'demo-question',
        ritu,
        age: const Duration(days: 4, hours: 3),
        kind: ThreadKind.question,
        reason: const TimelineReason(source: TimelineSource.mutual, degree: 2, mutualCount: 1),
        title: 'Which cleaning KPIs do you actually report to the client?',
        excerpt: 'We track twelve and the client reads two. Looking to trim the list.',
        counts: const {ReactionKind.like: 4},
        comments: 2,
      ),
      // Connections only: no Repost, and only connections may comment.
      _post(
        'demo-connections-only',
        asha,
        age: const Duration(days: 5),
        reason: _connection,
        html:
            '<p>Sharing with my connections first: we are hiring two shift engineers for the Northgate campus. '
            'Message me if you know someone.</p>',
        audience: PostAudience.connections,
        commentScope: CommentScope.connections,
        counts: const {ReactionKind.like: 7},
        comments: 3,
      ),
      // Followers only, comments off.
      _post(
        'demo-followers-only',
        meera,
        age: const Duration(days: 6),
        reason: _following,
        html: '<p>A quiet thank-you to the night shift who kept the lifts running through the storm.</p>',
        audience: PostAudience.followers,
        commentScope: CommentScope.nobody,
        counts: const {ReactionKind.like: 30, ReactionKind.support: 12},
      ),
      // A celebration: a certificate shared.
      _post(
        'demo-celebration',
        nadia,
        age: const Duration(days: 8),
        kind: ThreadKind.celebration,
        reason: const TimelineReason(source: TimelineSource.mutual, degree: 2, mutualCount: 2),
        title: 'Celebrating a new certification',
        excerpt: 'Proud to have completed this one.',
        achievement: FeedAchievement(
          certificateId: 'demo-cert-1',
          title: 'Certificate in Facility Operations',
          source: 'COURSE',
          issuer: 'ICR',
          issuedByIcr: true,
          issuedAt: now.subtract(const Duration(days: 9)),
          holderId: nadia.id,
          holderName: nadia.name,
          verifyPath: '/learning/verify/demo-cert-1',
          image: const FeedPicture.asset('$_demo/learning/cert_partner.png'),
        ),
        counts: const {ReactionKind.celebrate: 26, ReactionKind.like: 10},
        comments: 6,
      ),
      // A repost whose original was taken down.
      _post(
        'demo-repost-gone',
        sameer,
        age: const Duration(days: 9),
        reason: _connection,
        html: '<p>This one is worth a read.</p>',
        repostGone: true,
        counts: const {ReactionKind.like: 2},
      ),
    ];
  }
}
