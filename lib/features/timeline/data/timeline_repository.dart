import '../../feed/feed_models.dart';
import '../../forum/forum_models.dart' show ForumAttachment, ReportReason;
import '../../forum/forum_repository.dart';
import 'timeline_models.dart';

/// Where the Home timeline reads and writes: the API the website's timeline uses (`ApiTimelineRepository`), or the
/// designed sample content (`DemoTimelineRepository`, `FEED_SOURCE=demo`). Every call throws `ApiError` on a refusal
/// or a lost connection; `TimelineController` turns those into the API's sentence for the screen.
///
/// The calls follow `docs/timeline/api_contract.md`; each notes the section. Calls marked LinkedIn pass exist only
/// on the local API (portal `feat/linkedin-pass`): portal `main` (dev.icr.org.in) answers them 404.
abstract class TimelineRepository {
  /// The signed-in reader.
  String? get viewerId;

  /// The same forum the Forums tab and the discussion page use, as the same reader: the post box's uploads, mentions
  /// and groups, and a discussion's own page.
  ForumRepository get forum;

  // --- the feed (§2) ---

  /// A page of the reader's ranked feed (`GET /timeline`). Page 1 sends no [asOf] and fixes it; every later page
  /// sends page 1's, with the same [limit], so it is a slice of the same frozen ranking (§2.1).
  Future<TimelinePage> page({int page = 1, int limit = 10, TimelineSort sort = TimelineSort.top, DateTime? asOf});

  /// How many posts from the reader's network went up after [since] (`GET /timeline/updates`).
  Future<int> updates(DateTime since);

  /// The four rows between posts (`GET /timeline/rails`): only rows with records, in the API's order.
  Future<List<RailRow>> rails();

  /// What the reader did on screen (`POST /timeline/signals`), at most 50 entries.
  Future<void> signals(List<TimelineSignal> batch);

  /// "Not interested" and the X (`POST /timeline/hides`), and their Undo (`DELETE /timeline/hides/:threadId`).
  Future<void> hide(String threadId);
  Future<void> unhide(String threadId);

  /// `Hide posts by <name>` (`POST /timeline/mutes`) and its Undo (`DELETE /timeline/mutes/:authorId`). LinkedIn pass.
  Future<void> mute(String authorId);
  Future<void> unmute(String authorId);

  /// Whose posts the reader follows (`GET /members/me/following`): "Follow" or "Unfollow" in the menu.
  Future<Set<String>> followingIds();

  /// Follows a member, or stops (`POST|DELETE /members/:id/follow`); told to the rest of the app.
  Future<void> setFollowing(String memberId, bool follow);

  /// The reader's notifications not yet read (`GET /notifications/unread-count`), for the bell's fallback.
  Future<int> unreadNotifications();

  // --- the network (§4, §6) ---

  /// The reader's relation to each member (`GET /network/relations?ids=`, at most 50; null where the single route
  /// would answer 404). LinkedIn pass: portal `main` answers 404, which is how the app tells the servers apart.
  Future<Map<String, Relation?>> relations(List<String> ids);

  /// The reader's relation to one member (`GET /network/relation/:userId`, on both servers); null for one the API
  /// does not show (404).
  Future<Relation?> relation(String userId);

  /// "Connect" (`POST /network/invitations`).
  Future<ConnectResult> invite(String userId, {String? note});

  /// Withdraws the reader's invitation (`DELETE /network/invitations/:id`).
  Future<void> withdrawInvitation(String invitationId);

  /// People you may know (`GET /network/suggestions`; [page] is the LinkedIn pass's, `main` ignores it).
  Future<List<PersonSuggestion>> suggestions({int limit = 8, int page = 1});

  /// "Do not suggest" (`POST /network/suggestions/:userId/dismiss`).
  Future<void> dismissSuggestion(String userId);

  /// The reader's connections, newest first, for the Send sheet (`GET /network/connections?sort=recent`).
  Future<ConnectionsPage> connections({String? search, int page = 1, int limit = 20});

  /// Groups you may like (`GET /groups/suggestions`).
  Future<List<GroupSuggestion>> groupSuggestions({int limit = 3});

  /// Joins a group or asks to (`POST /groups/:slug/join`); [note] for a group whose managers decide.
  Future<GroupJoinOutcome> joinGroup(String slug, {String? note});

  /// Leaves a group, or takes a request back (`POST /groups/:slug/leave`).
  Future<void> leaveGroup(String slug);

  // --- a post (§5) ---

  /// One post whole (`GET /forum/threads/:slug`): the card's fields, with [FeedPost.bodyHtml] the whole body (its
  /// pictures and videos in [FeedPost.images] and [FeedPost.videos]).
  Future<FeedPost> post(String slug);

  /// Counts the reader's visit to a post's page (`POST /forum/threads/:id/view`).
  Future<void> recordView(String threadId);

  /// Reacts with [kind], or takes the reaction back when it is null (`POST|DELETE /forum/threads/:id/vote`).
  Future<void> react(String threadId, ReactionKind? kind);

  /// Saves a post, or takes it off the reader's saved posts (`POST|DELETE /forum/threads/:id/save`).
  Future<void> setSaved(String threadId, bool saved);

  /// Votes in a post's poll (`POST /forum/threads/:id/poll/vote`): the whole poll as it now stands. [open] is the
  /// thread's own state, which the answer does not carry.
  Future<FeedPoll> vote(String threadId, List<String> optionIds, {required bool open});

  /// Takes the reader's vote back (`DELETE /forum/threads/:id/poll/vote`). LinkedIn pass.
  Future<FeedPoll> unvote(String threadId, {required bool open});

  /// "Repost instantly" (`POST /forum/threads`, a wordless POST naming the original, §5.8): the repost made. The
  /// original is [card]'s own `repostOf` when it has one, else [card].
  Future<FeedPost> repost(FeedPost card);

  /// Deletes a post (the reader's own, or their instant repost: "Undo repost") (`DELETE /forum/threads/:id`).
  Future<void> deleteThread(String threadId);

  /// "Who can comment on this post?" (`PATCH /forum/threads/:id`). Portal `main` knows only `commentsOff`, so
  /// without [linkedinPass] only that is sent.
  Future<void> setCommentScope(String threadId, CommentScope scope, {required bool linkedinPass});

  /// Flags a post or a comment for the moderators (`POST /forum/reports`).
  Future<void> report({String? threadId, String? replyId, required ReportReason reason, String? note});

  /// Who reacted to a post, a page at a time (`GET /forum/threads/:id/reactions`), narrowed to one [kind].
  Future<ReactorsPage> reactors(String threadId, {ReactionKind? kind, int page = 1, int limit = 20});

  // --- comments (§5.5, §5.6) ---

  /// A page of a post's comments (`GET /forum/threads/:slug/replies`). With [sort] (LinkedIn pass) the page is of
  /// top-level comments with their replies nested; without, of every reply oldest first.
  Future<ReplyPage> replies(String slug, {ReplySort? sort, int page = 1, int limit = 10});

  /// Writes a comment, or a reply under [parentId] (`POST /forum/threads/:id/replies`): what the forum stored.
  /// [bodyHtml] may be empty when [attachment] is a picture (LinkedIn pass).
  Future<FeedReply> reply(String threadId, {required String bodyHtml, String? parentId, ForumAttachment? attachment});

  /// Changes a comment's words (`PATCH /forum/replies/:id`).
  Future<FeedReply> editReply(String replyId, String bodyHtml);

  /// Deletes a comment (`DELETE /forum/replies/:id`).
  Future<void> deleteReply(String replyId);

  /// Reacts to a comment, or takes the reaction back (`POST|DELETE /forum/replies/:id/vote`).
  Future<void> reactToReply(String replyId, ReactionKind? kind);

  /// "I don't want to see this", and its Undo (`POST|DELETE /forum/replies/:id/hide`). LinkedIn pass.
  Future<void> setReplyHidden(String replyId, bool hidden);

  /// Who reacted to a comment (`GET /forum/replies/:id/reactions`).
  Future<ReactorsPage> replyReactors(String replyId, {ReactionKind? kind, int page = 1, int limit = 20});

  // --- the post box (§5.10, §5.11) ---

  /// Writes a timeline post (`POST /forum/threads`, kind POST): the post as stored, its words whole. A scheduled one
  /// ([PostDraft.scheduledFor], the LinkedIn pass) is in no list until its time.
  Future<FeedPost> createPost(PostDraft draft, {required bool linkedinPass});

  /// Changes the reader's own post (`PATCH /forum/threads/:id`): the post as stored.
  Future<FeedPost> updatePost(String threadId, PostDraft draft, {required bool linkedinPass, bool removeDocument});

  /// The reader's posts waiting for their time, soonest first (`GET /forum/scheduled-posts`). LinkedIn pass.
  Future<List<ScheduledPost>> scheduledPosts();

  /// Moves a scheduled post to [at], or puts it up now when null (`PATCH /forum/scheduled-posts/:id`). LinkedIn pass.
  Future<void> reschedule(String threadId, DateTime? at);

  /// The hashtags the post box suggests after "#" (`GET /timeline/hashtags`).
  Future<TimelineHashtags> hashtags();

  // --- sending (§5.12) ---

  /// Sends [message] to one person in their plain conversation with the reader (`POST /messaging/conversations`):
  /// the conversation's id.
  Future<String> sendMessage(String personId, String message);
}
