import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../../timeline/card/post_media.dart'
    show PostVideoTile, SinglePhoto, pictureProvider, screenPixels, screenWidthPixels;
import '../../timeline/card/post_text.dart';
import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../../timeline/timeline_nav.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_scope.dart';
import 'held_posts_controller.dart';
import 'manage_kit.dart';

/// Pending posts (GROUPS.md §2.14): each held post whole, with Decline and Approve. Manage's "Pending posts" row and
/// the group page's waiting row open it.
Future<void> openGroupPendingPosts(BuildContext context, String slug) => GroupsScope.push<void>(
  context,
  (_) => GroupPendingPostsScreen(slug: slug),
  place: '/groups/$slug/manage?tab=pending',
);

/// The queue of posts waiting for the group's managers, oldest first (WEB §16.4): each a white block on the group
/// page's #E9E5DF, 8 dp apart; the author and "Posted 3h ago"; the post whole (its words in the group card's style,
/// unclamped; its photos; its videos; its poll; its file); Decline and Approve at the foot. A decision takes the
/// block away and says what happened; nothing asks first.
class GroupPendingPostsScreen extends StatefulWidget {
  const GroupPendingPostsScreen({super.key, required this.slug, this.clock});

  final String slug;

  /// The clock "Posted 3h ago" is read on (a test's fixed one).
  final DateTime Function()? clock;

  @override
  State<GroupPendingPostsScreen> createState() => _GroupPendingPostsScreenState();
}

class _GroupPendingPostsScreenState extends State<GroupPendingPostsScreen> with ClosesWhenGroupDeleted {
  late final HeldPostsController _queue;
  final _scroll = ScrollController();

  @override
  String get groupSlug => widget.slug;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _queue = HeldPostsController(context.read<GroupsController>(), widget.slug, clock: widget.clock)
      ..addListener(_changed);
    _scroll.addListener(_nearEnd);
    unawaited(_queue.start());
  }

  @override
  void dispose() {
    _queue
      ..removeListener(_changed)
      ..dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    // A page that does not fill the screen is already near its end: the next page is asked once it is drawn.
    if (_queue.hasMore) WidgetsBinding.instance.addPostFrameCallback((_) => _nearEnd());
  }

  void _nearEnd() {
    if (!mounted) return;
    if (_scroll.hasClients && _scroll.position.extentAfter < 600) unawaited(_queue.loadMore());
  }

  Future<void> _decide(GroupHeldPost post, {required bool approve}) async {
    if (_queue.deciding != null) return;
    final error = approve ? await _queue.approve(post) : await _queue.decline(post);
    if (!mounted) return;
    showGroupToast(
      context,
      error ??
          (approve
              ? 'The post is now visible to the group.'
              : 'The post was declined and removed. Its author has been told.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    closeIfDeleted(context);
    return ManagePageFrame(
      key: const ValueKey('pending-page'),
      title: 'Pending posts',
      ground: LiLook.groupGap,
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final error = _queue.error;
    if (!_queue.loaded && error != null) {
      return ManageCentred(
        child: ManageFailure(message: error, onRetry: () => unawaited(_queue.refresh())),
      );
    }
    if (!_queue.loaded) return const ManageCentred(child: LiSpinner());
    if (_queue.drained) {
      // Every post held was decided before the next page came, and more wait (GROUPS.md §2.14): the controller reads
      // on, so "No pending posts" would be false.
      final failed = _queue.moreError;
      return ManageCentred(
        child: failed != null
            ? ManageFailure(message: failed, onRetry: () => unawaited(_queue.retryMore()))
            : const LiSpinner(),
      );
    }
    if (_queue.isEmpty) {
      return ManageCentred(
        child: KeyedSubtree(
          key: const ValueKey('pending-empty'),
          child: LiEmptyState(
            art: GroupArtKind.pending,
            title: 'No pending posts',
            body: 'Check back for posts that need to be reviewed.',
            action: LiGroupPill(
              label: 'View group feed',
              look: LiPillLook.primary,
              onTap: () => unawaited(returnToGroupPage(context, widget.slug)),
            ),
          ),
        ),
      );
    }
    final posts = _queue.posts;
    final more = _queue.loadingMore;
    // A read that failed (a next page, or the quiet read of page 1 after a refused decision, which a queue that fits on
    // one page needs too): its sentence and "Try again" under the posts (GROUPS.md §2.14), since a queue too short to
    // scroll has no other way to ask again.
    final failed = !more ? _queue.moreError : null;
    return ListView.separated(
      controller: _scroll,
      padding: EdgeInsets.only(bottom: ManagePageFrame.bottomInset(context)),
      itemCount: posts.length + (more || failed != null ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: LiLook.groupSectionGap),
      itemBuilder: (context, i) {
        if (i == posts.length) {
          if (failed != null) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: ManageFailure(
                message: failed,
                retryKey: const ValueKey('pending-more-retry'),
                onRetry: () => unawaited(_queue.retryMore()),
              ),
            );
          }
          return const SizedBox(height: 48, child: Center(child: LiSpinner()));
        }
        final post = posts[i];
        return HeldPostBlock(
          key: ValueKey('pending-post:${post.id}'),
          post: post,
          now: _now(),
          enabled: _queue.deciding == null,
          onApprove: () => unawaited(_decide(post, approve: true)),
          onDecline: () => unawaited(_decide(post, approve: false)),
        );
      },
    );
  }
}

/// One waiting post, whole (GROUPS.md §2.14): the author's photo (48 at 12.2, 12.2) and name (16/700 #404040, the
/// group card header's) with "Posted 3h ago" under it; the words from the header's foot (14/400 at the group card's
/// 18.29 dp pitch, every line); 12.6 dp under their last baseline the photos (one at its own shape, two or more in a
/// two-column grid of squares, edge to edge), the videos (each the card's 16:9 tile, edge to edge, playing full
/// screen when pressed), the poll in a box and the file as a chip; then, 12 dp down and 12.2 dp from the right edge,
/// Decline and Approve.
class HeldPostBlock extends StatelessWidget {
  const HeldPostBlock({
    super.key,
    required this.post,
    required this.now,
    required this.onApprove,
    required this.onDecline,
    this.enabled = true,
  });

  final GroupHeldPost post;
  final DateTime now;
  final VoidCallback onApprove;
  final VoidCallback onDecline;

  /// False while a decision is on its way: both pills wait.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final html = post.bodyHtml.trim();
    final runs = html.isNotEmpty
        ? postRunsFromHtml(html)
        : postRunsFromPlain((post.excerpt.isNotEmpty ? post.excerpt : post.title).trim());
    final fileName = post.fileName;
    final asked = post.pollQuestion?.trim() ?? '';
    final media = <Widget>[
      if (post.images.isNotEmpty) _HeldPhotos(images: post.images),
      for (final (i, url) in post.videos.indexed) PostVideoTile(key: ValueKey('pending-video:${post.id}:$i'), url: url),
      if (post.hasPoll)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
          // A discussion's poll asks its title (the website's `question || title`).
          child: _HeldPoll(question: asked.isNotEmpty ? asked : post.title, options: post.pollOptions),
        ),
      if (fileName != null && fileName.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _HeldFile(name: fileName),
          ),
        ),
    ];
    // The media start 12.6 dp under the words' last baseline (the group card's gap to a box).
    final afterWords = math.max(0.0, LiLook.groupBodyToBox - _descentOf(LiType.groupBody, scaler));
    return ColoredBox(
      color: LiLook.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HeldHeader(author: post.author, posted: 'Posted ${webAgo(post.createdAt, now)}'),
          if (runs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
              child: Baseline(
                baseline: LiLook.groupBodyFirstBaseline,
                baselineType: TextBaseline.alphabetic,
                child: _HeldWords(runs: runs),
              ),
            ),
          if (media.isNotEmpty) ...[
            SizedBox(height: runs.isEmpty ? 0 : afterWords),
            for (final (i, block) in media.indexed) ...[if (i > 0) const SizedBox(height: 8), block],
          ],
          // The pills' 48 dp boxes start 4 dp above their drawn pills: the pills sit 12 dp under the post.
          Padding(
            padding: const EdgeInsets.only(top: 12 - 8, right: LiLook.groupSide),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                LiGroupPill(
                  key: ValueKey('pending-decline:${post.id}'),
                  label: 'Decline',
                  look: LiPillLook.textGrey,
                  enabled: enabled,
                  onTap: onDecline,
                ),
                const SizedBox(width: 8),
                LiGroupPill(
                  key: ValueKey('pending-approve:${post.id}'),
                  label: 'Approve',
                  look: LiPillLook.primary,
                  enabled: enabled,
                  onTap: onApprove,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// The block's head: 72 dp, the photo 48 at (12.2, 12.2), the name and "Posted …" in the group card's slots.
class _HeldHeader extends StatelessWidget {
  const _HeldHeader({required this.author, required this.posted});

  final GroupPerson? author;
  final String posted;

  @override
  Widget build(BuildContext context) {
    final person = author;
    final name = person?.name ?? 'A member';
    final VoidCallback? open = person == null
        ? null
        : () => unawaited(context.read<TimelineNav>().openProfile(context, person.id));
    return SizedBox(
      height: LiLook.groupPostHeader,
      child: Stack(
        children: [
          Positioned(
            left: LiLook.groupSide,
            top: LiLook.groupSide,
            child: Semantics(
              button: open != null,
              label: name,
              onTap: open,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: open,
                child: person == null
                    ? const LiGhostAvatar(size: 48)
                    : FeedAvatar(photo: person.avatar, initials: person.initials, size: 48),
              ),
            ),
          ),
          Positioned(
            left: LiLook.groupPostTextLeft,
            right: LiLook.groupSide,
            top: 0,
            child: Align(
              alignment: Alignment.topLeft,
              child: GestureDetector(
                onTap: open,
                child: Baseline(
                  baseline: LiLook.groupSide + LiLook.groupNameBaseline,
                  baselineType: TextBaseline.alphabetic,
                  child: Text(name, style: LiType.groupAuthor, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ),
          Positioned(
            left: LiLook.groupPostTextLeft,
            right: LiLook.groupSide,
            top: 0,
            child: Baseline(
              baseline: LiLook.groupSide + LiLook.groupHeadlineBaseline,
              baselineType: TextBaseline.alphabetic,
              child: Text(posted, style: LiType.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ),
    );
  }
}

/// A held post's words, every line, in the group card's style (14/400 #1A1A1A at 18.29 dp; bold 700, a discussion's
/// title 600, links 14/700 #0A66C2): a link keeps its own tap.
class _HeldWords extends StatefulWidget {
  const _HeldWords({required this.runs});

  final List<PostRun> runs;

  @override
  State<_HeldWords> createState() => _HeldWordsState();
}

class _HeldWordsState extends State<_HeldWords> {
  final _taps = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  void _clear() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  TapGestureRecognizer _tap(PostLink link) {
    final tap = TapGestureRecognizer()..onTap = () => unawaited(_open(link));
    _taps.add(tap);
    return tap;
  }

  /// Where a link in the words goes (as on the card): a member, a company, a hashtag's posts, a page, a web address.
  Future<void> _open(PostLink link) {
    final nav = context.read<TimelineNav>();
    return switch (link.kind) {
      PostLinkKind.member => nav.openProfile(context, link.value),
      PostLinkKind.company => nav.openCompany(context, link.value),
      PostLinkKind.hashtag => nav.openPath(context, '/community?tag=${Uri.encodeQueryComponent(link.value)}'),
      PostLinkKind.path => nav.openPath(context, link.value),
      PostLinkKind.web => nav.openLink(context, link.value),
    };
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    return Text.rich(
      TextSpan(
        children: [
          for (final run in widget.runs)
            TextSpan(
              text: run.text,
              style: run.link != null
                  ? LiType.groupBodyLink
                  : run.title
                  ? LiType.groupBodyTitle
                  : run.bold
                  ? LiType.groupBodyBold
                  : LiType.groupBody,
              recognizer: run.link == null ? null : _tap(run.link!),
            ),
        ],
      ),
      style: LiType.groupBody,
      textHeightBehavior: liParagraph,
    );
  }
}

/// A held post's photos, edge to edge: one at its own shape; two or more in a two-column grid of squares, 2 dp apart.
/// Each says "Photo {i} of the post" to a screen reader.
class _HeldPhotos extends StatelessWidget {
  const _HeldPhotos({required this.images});

  final List<FeedPicture> images;

  Widget _tile(FeedPicture picture, int index, {int? pixels}) => Semantics(
    container: true,
    image: true,
    label: 'Photo ${index + 1} of the post',
    child: Image(
      image: pictureProvider(picture, pixels: pixels),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const ColoredBox(color: LiLook.window),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (images.length == 1) {
      final pixels = screenWidthPixels(context);
      return SinglePhoto(
        picture: images.first,
        pixels: pixels,
        tile: _tile(images.first, 0, pixels: pixels),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = LiLook.photoGap;
        final side = (constraints.maxWidth - gap) / 2;
        final pixels = screenPixels(context, side);
        final rows = (images.length / 2).ceil();
        return Column(
          children: [
            for (var r = 0; r < rows; r++) ...[
              if (r > 0) const SizedBox(height: gap),
              Row(
                children: [
                  for (var c = 0; c < 2; c++) ...[
                    if (c > 0) const SizedBox(width: gap),
                    SizedBox.square(
                      dimension: side,
                      child: r * 2 + c < images.length ? _tile(images[r * 2 + c], r * 2 + c, pixels: pixels) : null,
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A held post's poll (GROUPS.md §2.14): a box (1 dp #E8E8E8, radius 7.5, 12 dp padding) with the poll glyph and the
/// question (or the post's title) 14/500 #191919, then each choice in a 32 dp pill outlined #B2B2B2, 14/400 #404040.
class _HeldPoll extends StatelessWidget {
  const _HeldPoll({required this.question, required this.options});

  final String question;
  final List<String> options;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: LiLook.divider, width: LiLook.hairline),
      borderRadius: const BorderRadius.all(Radius.circular(LiLook.groupLinkBoxRadius)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const LiIcon(LiGlyph.poll, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(question, style: LiType.suggestTitle)),
            ],
          ),
          for (final option in options) ...[
            const SizedBox(height: 8),
            Container(
              height: LiLook.groupPill,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.centerLeft,
              decoration: const ShapeDecoration(
                shape: StadiumBorder(
                  side: BorderSide(color: LiLook.pillBorder, width: LiLook.hairline),
                ),
              ),
              child: Text(option, style: _quietWords, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ],
      ),
    ),
  );
}

/// A poll's choice and a file's name: 14/400 #404040.
final _quietWords = LiType.detailLabel.copyWith(color: LiLook.icon);

/// A held post's file: a #F4F2EE chip (radius 7.5) with the document glyph and the file's name 14/400 #404040.
class _HeldFile extends StatelessWidget {
  const _HeldFile({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: LiLook.window,
      borderRadius: BorderRadius.all(Radius.circular(LiLook.groupLinkBoxRadius)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LiIcon(LiGlyph.document, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(name, style: _quietWords, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    ),
  );
}

/// The part of a line of [style] below its baseline, as this host lays the text out.
double _descentOf(TextStyle style, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: 'Hg', style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    textHeightBehavior: liParagraph,
    maxLines: 1,
  )..layout();
  final descent = painter.height - painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  painter.dispose();
  return descent;
}

// --- "Review new posts" (GROUPS.md §2.14) --------------------------------------------------------------------------

/// "Review new posts", from Manage's row: one checkbox option in the groups sheet, saved with `PATCH /groups/:slug
/// { postApproval }`. Posts already waiting stay in the queue.
Future<void> showReviewPostsSheet(BuildContext context, GroupDetail group) {
  final groups = context.read<GroupsController>();
  return showGroupSheet<void>(
    context,
    builder: (sheet) => _ReviewSheet(groups: groups, group: group, page: context),
  );
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.groups, required this.group, required this.page});

  final GroupsController groups;
  final GroupDetail group;

  /// The page under the sheet: what the toast is said over once the sheet has closed.
  final BuildContext page;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  late bool _on = widget.group.postApproval;
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    final on = _on;
    final error = await widget.groups.setPostApproval(widget.group, on);
    if (!mounted) return;
    if (error != null) {
      setState(() => _saving = false);
      showGroupToast(context, error);
      return;
    }
    Navigator.of(context).pop();
    final page = widget.page;
    if (!page.mounted) return;
    showGroupToast(
      page,
      on ? 'New posts will now be reviewed before the group sees them.' : 'New posts now appear in the group at once.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final changed = _on != widget.group.postApproval;
    return Column(
      key: const ValueKey('review-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GroupSheetTitle('Review new posts'),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.groupFormSide),
          child: LiCheckOption(
            key: const ValueKey('review-check'),
            label: 'Require new posts to be reviewed by managers',
            hint:
                "Members' posts wait for an owner or manager before the group sees them. A post nobody answers within "
                '14 days is removed.',
            value: _on,
            enabled: !_saving,
            onChanged: (on) => setState(() => _on = on),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(LiLook.groupFormSide, 8, LiLook.groupFormSide, 0),
          child: Text('Pending posts expire in 14 days from the posting date.', style: LiType.chartLabel),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) => Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: LiLook.groupFormSide),
              child: LiGroupPill(
                key: const ValueKey('review-save'),
                label: 'Save',
                look: LiPillLook.filled,
                width: constraints.maxWidth - 2 * LiLook.groupFormSide,
                enabled: changed && !_saving,
                onTap: () => unawaited(_save()),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
