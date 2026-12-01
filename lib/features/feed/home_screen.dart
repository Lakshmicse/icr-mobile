import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../account/members/block_member.dart';
import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart';
import '../forum/forum_callbacks.dart';
import '../forum/forum_flows.dart';
import '../forum/mentions/tag_person.dart';
import '../forum/repost.dart';
import '../media/video_player_screen.dart';
import '../forum/thread_screen.dart';
import '../forum/widgets/forum_sheets.dart';
import 'feed_controller.dart';
import 'feed_models.dart';
import 'feed_styles.dart';
import 'widgets/composer_and_filters.dart';
import 'widgets/home_header.dart';
import 'widgets/post_card.dart';
import 'widgets/comment_widgets.dart';
import 'widgets/comments_sheet.dart';
import 'widgets/post_photo_viewer.dart';

/// The Home feed.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.viewer, required this.onAccount, this.callbacks = const ForumCallbacks()});

  /// The signed-in person, as the feed draws them (header photo, reply box).
  final FeedAuthor viewer;
  final VoidCallback onAccount;

  /// What a discussion's page, opened from a card, asks the app to do (a member's profile, the bell, a tag).
  final ForumCallbacks callbacks;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) context.read<FeedController>().loadMore();
    });
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    // A new photo or name from the profile page: the reader's own posts and comments are drawn with it at once.
    // After this frame, because telling the feed's listeners rebuilds widgets and this runs while they are built.
    final before = old.viewer;
    final now = widget.viewer;
    if (before.id == now.id &&
        (before.name != now.name || before.photo?.url != now.photo?.url || before.photo?.asset != now.photo?.asset)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<FeedController>().restampViewer(widget.viewer);
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Where a menu or a message goes: over the comments sheet while one is open ([at] is a context inside it),
  /// else over this page.
  BuildContext _over(BuildContext? at) => at != null && at.mounted ? at : context;

  Future<void> _run(Future<String?> action, {BuildContext? at}) async {
    final message = await action;
    if (message != null && mounted) showMessage(_over(at), message);
  }

  /// The comment button: the post's comments in a sheet over the feed, as LinkedIn opens them (owner, 13 Nov
  /// 2026: "Redesign the Comment like this"). The thread no longer opens inside the card.
  void _openComments(FeedPost post) {
    final feed = context.read<FeedController>();
    feed.readReplies(post);
    final forum = feed.repository.forum;
    final follows = FollowBook(
      viewerId: widget.viewer.id,
      follows: forum.follows,
      follow: (id) => forum.setFollowing(id, true),
    );
    FeedPost now() => feed.postById(post.id) ?? post;
    final openMember = widget.callbacks.onOpenMember;
    showCommentsSheet(
      context,
      host: CommentsHost(
        listenable: feed,
        post: () => feed.postById(post.id),
        loading: () => feed.isLoadingReplies(post),
        viewer: widget.viewer,
        follows: follows,
        onLike: (reply) => feed.toggleReplyLike(now(), reply),
        onSend: (text, parentId, mentions) => feed.sendReply(now(), text, parentId: parentId, mentions: mentions),
        onMore: (sheet, reply) => _replyMenu(now(), reply, at: sheet),
        searchPeople: forum.mentionable,
        onOpenMention: openMember,
        onOpenAuthor: openMember == null ? null : (reply) => openMember(reply.author.id),
      ),
    ).whenComplete(follows.dispose);
  }

  /// A photo on a card: the post's photos full screen, as LinkedIn opens them (owner, 14 Nov 2026), with the card's
  /// own Like, Comment, Repost, Send and three dots beside them. Each acts on the post as it is then.
  void _openPhotos(FeedPost post, int index) {
    final feed = context.read<FeedController>();
    FeedPost now() => feed.postById(post.id) ?? post;
    final openMember = widget.callbacks.onOpenMember;
    showPostPhotoViewer(
      context,
      initial: index,
      host: PhotoViewerHost(
        listenable: feed,
        post: () => feed.postById(post.id),
        onLike: (at) => _run(feed.toggleLike(now()), at: at),
        onPickReaction: (at, rect) => _pickReaction(now(), rect),
        onComments: (_) => _openComments(now()),
        onRepost: (_) => _repost(now()),
        onShare: (_) => _share(now()),
        onMore: (at) => _postMenu(now(), at: at),
        onFollow: (at) => _run(feed.follow(now()), at: at),
        onOpenAuthor: openMember == null ? null : () => openMember(post.author.id),
        onOpenMention: openMember,
      ),
    );
  }

  /// The three dots on a post, or on a reply: open the discussion, copy its link, report it (not one's own), and
  /// take back a reply of one's own.
  void _menu(
    Uri link, {
    required String title,
    required VoidCallback onOpen,
    VoidCallback? onReport,
    VoidCallback? onDelete,
    ({String label, VoidCallback onTap})? block,
    BuildContext? at,
  }) {
    showActionSheet(
      _over(at),
      title: title,
      actions: [
        SheetAction(
          key: const ValueKey('menu-open'),
          label: 'Open Discussion',
          icon: Symbols.open_in_full,
          onTap: onOpen,
        ),
        SheetAction(
          key: const ValueKey('menu-copy'),
          label: 'Copy Link',
          icon: Symbols.link,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: link.toString()));
            if (mounted) showMessage(_over(at), 'Link copied.');
          },
        ),
        if (onReport != null)
          SheetAction(key: const ValueKey('menu-report'), label: 'Report', icon: Symbols.flag, onTap: onReport),
        if (block != null)
          SheetAction(
            key: const ValueKey('menu-block'),
            label: block.label,
            icon: Symbols.block,
            destructive: true,
            onTap: block.onTap,
          ),
        if (onDelete != null)
          SheetAction(
            key: const ValueKey('menu-delete'),
            label: 'Delete Reply',
            icon: Symbols.delete,
            destructive: true,
            onTap: onDelete,
          ),
      ],
    );
  }

  void _postMenu(FeedPost post, {BuildContext? at}) => _menu(
    context.read<FeedController>().repository.link(post),
    title: post.title,
    onOpen: () => _openThread(post),
    onReport: post.author.id == widget.viewer.id ? null : () => _report(post),
    at: at,
    block: post.author.id == widget.viewer.id ? null : (label: 'Block ${post.author.name}', onTap: () => _block(post.author, at: at)),
  );

  /// Blocks a post's or a comment's author (App Store guideline 1.2); the feed drops their posts and comments as
  /// soon as the block is made (`FeedController` hears it).
  Future<void> _block(FeedAuthor author, {BuildContext? at}) async {
    await confirmBlock(_over(at), memberId: author.id, name: author.name);
  }

  void _replyMenu(FeedPost post, FeedReply reply, {BuildContext? at}) {
    final feed = context.read<FeedController>();
    final own = reply.author.id == widget.viewer.id;
    _menu(
      feed.repository.link(post, reply: reply),
      title: reply.author.name,
      at: at,
      onOpen: () {
        // The discussion's page would open under the comments sheet: the sheet goes first.
        if (at != null && at.mounted) Navigator.of(at).maybePop();
        _openThread(post, reply: reply);
      },
      onReport: own ? null : () => _report(post, reply: reply, at: at),
      block: own ? null : (label: 'Block ${reply.author.name}', onTap: () => _block(reply.author, at: at)),
      onDelete: own ? () => _confirmDelete(post, reply, at: at) : null,
    );
  }

  /// Flags a discussion, or one of its replies, for the moderators (the same sheet as the discussion's page).
  Future<void> _report(FeedPost post, {FeedReply? reply, BuildContext? at}) async {
    final forum = context.read<FeedController>().repository.forum;
    final sent = await showReportSheet(
      _over(at),
      reply: reply != null,
      onSend: (reason, note) async {
        try {
          await forum.report(threadId: reply == null ? post.id : null, replyId: reply?.id, reason: reason, note: note);
          return null;
        } catch (e) {
          return e.toString();
        }
      },
    );
    if (sent && mounted) showMessage(_over(at), 'Thank you. A moderator will review it.');
  }

  /// "Post a requirement or insight...": the composer, then the new discussion's page; the feed reads again so
  /// the new card is at its top.
  Future<void> _compose() async {
    final feed = context.read<FeedController>();
    final saved = await startDiscussion(
      context,
      repository: feed.repository.forum,
      viewer: widget.viewer,
      callbacks: widget.callbacks,
      unread: feed.unread,
    );
    if (saved != null) feed.refresh();
  }

  /// Opens the discussion's own page over the feed, and takes in what the reader did there.
  Future<void> _openThread(FeedPost post, {FeedReply? reply}) async {
    final feed = context.read<FeedController>();
    final result = await openThreadPage(
      context,
      repository: feed.repository.forum,
      viewer: widget.viewer,
      slug: post.slug,
      preview: post,
      focusReplyId: reply?.id,
      unread: feed.unread,
      callbacks: widget.callbacks,
    );
    if (result == null || !mounted) return;
    if (result.deleted) {
      feed.removePost(post.id);
    } else if (result.post != null) {
      feed.adopt(result.post!);
    }
  }

  /// Holding Like: the five reactions; the one picked is sent (the one the reader has takes it back).
  Future<void> _pickReaction(FeedPost post, Rect anchor) async {
    final feed = context.read<FeedController>();
    final picked = await showReactionPicker(context, anchor: anchor, current: post.myReaction);
    if (picked == null || !mounted) return;
    _run(feed.react(post, picked == post.myReaction ? null : picked));
  }

  /// Saving says so, as the website's toast does: the bookmark filling in alone is easy to miss.
  Future<void> _save(FeedPost post) async {
    final wasSaved = post.saved;
    final message = await context.read<FeedController>().toggleSave(post);
    if (!mounted) return;
    showMessage(context, message ?? (wasSaved ? 'Removed from saved discussions.' : 'Saved.'));
  }

  /// "N votes": who voted and for what — the website's dialog; the API's sentence for someone who has not voted.
  void _voters(FeedPost post) {
    final forum = context.read<FeedController>().repository.forum;
    showPollVotersSheet(
      context,
      poll: post.poll!,
      load: () => forum.pollVoters(post.id),
      onOpenMember: widget.callbacks.onOpenMember,
    );
  }

  /// A profile found after the feed was left (the look-up is a request) is not opened over whatever is there now.
  void _openMemberIfShown(String id) {
    if (mounted) widget.callbacks.onOpenMember?.call(id);
  }

  void _openCompanyIfShown(String id) {
    if (mounted) widget.callbacks.onOpenCompany?.call(id);
  }

  void _reactors(FeedPost post) {
    final forum = context.read<FeedController>().repository.forum;
    showReactorsSheet(context, load: () => forum.reactors(post.id), onOpenMember: widget.callbacks.onOpenMember);
  }

  Future<void> _confirmDelete(FeedPost post, FeedReply reply, {BuildContext? at}) async {
    final feed = context.read<FeedController>();
    final sure = await confirm(
      _over(at),
      title: 'Delete Your Reply?',
      body: 'It will be removed from the discussion for everyone.',
      action: 'Delete',
    );
    if (sure) _run(feed.deleteReply(post, reply), at: at);
  }

  /// Repost: with the reader's thoughts in the composer, or as it stands; the feed reads again so the repost is at
  /// its top.
  Future<void> _repost(FeedPost post) {
    final feed = context.read<FeedController>();
    return repostDiscussion(
      context,
      post: post,
      link: feed.repository.link(post),
      repository: feed.repository.forum,
      viewer: widget.viewer,
      callbacks: widget.callbacks,
      unread: feed.unread,
      onReposted: feed.refresh,
    );
  }

  void _share(FeedPost post) {
    final link = context.read<FeedController>().repository.link(post);
    SharePlus.instance.share(ShareParams(text: '${post.title}\n$link', subject: post.title));
  }

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<FeedController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.white),
      child: Scaffold(
        backgroundColor: HomeLook.canvas,
        body: SafeArea(
          bottom: false,
          // The header is painted over the list, so the list scrolls under it.
          child: Stack(
            children: [
              Positioned.fill(
                top: HomeHeader.height,
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: feed.pullToRefresh,
                  child: CustomScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      // The filters, one white card. There is no "Start a post" card: the
                      // header's "+" starts a post, as LinkedIn's does.
                      SliverToBoxAdapter(
                        child: ColoredBox(
                          color: HomeLook.card,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 10),
                              FeedFilterChips(
                                selected: feed.filter,
                                selectedTag: feed.tag,
                                onSelected: feed.setFilter,
                                onTopic: feed.setTag,
                                topics: feed.topics,
                              ),
                              const SizedBox(height: 10),
                            ],
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: HomeLook.gap)),
                      ..._body(feed),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: HomeHeader(
                  photo: widget.viewer.photo,
                  initials: widget.viewer.initials,
                  unread: feed.unread,
                  onCompose: _compose,
                  onAvatarTap: widget.onAccount,
                  onBellTap: widget.callbacks.onBell ?? () => openSitePage(context, '/notifications'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(FeedController feed) {
    if (feed.loading && feed.posts.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
        ),
      ];
    }
    if (feed.error != null && feed.posts.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _Notice(
            icon: Symbols.cloud_off,
            title: 'Unable to Load the Feed',
            body: feed.error!,
            action: 'Try Again',
            onAction: feed.refresh,
          ),
        ),
      ];
    }
    if (feed.posts.isEmpty) {
      final searching = feed.search.isNotEmpty;
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _Notice(
            icon: Symbols.forum,
            title: searching
                ? 'No Discussions Match "${feed.search}"'
                : feed.tag != null
                ? 'No Discussions Tagged #${feed.tag} Yet'
                : _emptyTitle(feed.filter),
            body: searching ? 'Try different words, or clear the search.' : _emptyBody(feed.filter),
          ),
        ),
      ];
    }

    final children = <Widget>[];
    final posts = feed.posts;
    for (var i = 0; i < posts.length; i++) {
      final post = posts[i];
      children.add(
        _ReadOnShow(
          key: ValueKey(post.id),
          post: post,
          child: PostCard(
            post: post,
            // The comments open in a sheet now, never inside the card.
            commentsOpen: false,
            isOwn: post.author.id == widget.viewer.id,
            onFollow: () => _run(feed.follow(post)),
            onSave: () => _save(post),
            onMore: () => _postMenu(post),
            onLike: () {
              _run(feed.toggleLike(post));
            },
            onOpen: () => _openThread(post),
            // A person's tag ("#@prashant") opens their profile, or does nothing when no profile fits; any other tag does
            // nothing on Home (owner, 3 Nov 2026: a Home tag never opens the Forums tab).
            onTag: (tag) => openTaggedPerson(
              tag,
              search: feed.repository.forum.mentionable,
              onOpenMember: widget.callbacks.onOpenMember == null ? null : _openMemberIfShown,
              byHandle: feed.repository.forum.memberIdByHandle,
              searchCompanies: feed.repository.forum.companies,
              onOpenCompany: widget.callbacks.onOpenCompany == null ? null : _openCompanyIfShown,
            ),
            onOpenMention: widget.callbacks.onOpenMember,
            onReactions: () => _reactors(post),
            onPickReaction: (rect) {
              _pickReaction(post, rect);
            },
            onOpenAuthor: widget.callbacks.onOpenMember == null
                ? null
                : () => widget.callbacks.onOpenMember!(post.author.id),
            onComments: () => _openComments(post),
            onRepost: () => _repost(post),
            onShare: () => _share(post),
            onVote: (option) => _run(feed.vote(post, option)),
            quotedLoader: feed.quoted,
            onQuotedVote: (original, option) => _run(feed.voteQuoted(original, option)),
            onOpenQuoted: _openThread,
            onOpenVideo: (url) => openVideo(context, url),
            onOpenPhoto: (index) => _openPhotos(post, index),
            onVoters: () => _voters(post),
            afterPlacement: i == 2,
          ),
        ),
      );
      // Cards sit 8 dp apart on the canvas. (The sponsored placement that took the second gap was removed on the
      // owner's call, 6 Nov 2026.)
      children.add(const SizedBox(height: HomeLook.gap));
    }
    children.add(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: feed.loadingMore
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : feed.hasMore
              ? const SizedBox(height: 20)
              : Text('No more discussions.', style: HomeType.footer),
        ),
      ),
    );
    return [SliverList(delegate: SliverChildListDelegate(children))];
  }

  static String _emptyTitle(FeedFilter filter) => switch (filter) {
    FeedFilter.following => 'No Posts from People You Follow Yet',
    FeedFilter.unanswered => 'No Unanswered Questions',
    FeedFilter.polls => 'No Polls Yet',
    _ => 'No Discussions Yet',
  };

  static String _emptyBody(FeedFilter filter) => switch (filter) {
    FeedFilter.following => 'Follow members from their posts to see what they share here.',
    FeedFilter.unanswered => 'New questions without replies will appear here.',
    FeedFilter.polls => 'Polls started by members will appear here.',
    _ => 'Select + at the top to start one.',
  };
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.title, required this.body, this.action, this.onAction});

  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: HomeLook.soft),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: HomeType.noticeTitle),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center, style: HomeType.noticeBody),
          if (action != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                foregroundColor: HomeLook.blue,
                side: const BorderSide(color: HomeLook.blue),
                shape: const StadiumBorder(),
              ),
              child: Text(action!, style: HomeType.sectionAction),
            ),
          ],
        ],
      ),
    );
  }
}

/// Reads a card's discussion (its whole text and photos) when the card comes on screen, which is when a
/// scrolling list builds it; the controller reads each once.
class _ReadOnShow extends StatefulWidget {
  const _ReadOnShow({super.key, required this.post, required this.child});

  final FeedPost post;
  final Widget child;

  @override
  State<_ReadOnShow> createState() => _ReadOnShowState();
}

class _ReadOnShowState extends State<_ReadOnShow> {
  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(_ReadOnShow old) {
    super.didUpdateWidget(old);
    _ask();
  }

  void _ask() {
    if (widget.post.detailLoaded) return;
    final post = widget.post;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FeedController>().ensureDetail(post);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
