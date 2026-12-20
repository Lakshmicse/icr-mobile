# ICR app: the Home feed and everything it touches (read-only map, 1 Dec 2026)

Researcher slice: the app's current Home feed. Nothing in either repo was edited, no branch switched, no test run
(a failing golden run rewrites files under `test/golden/failures/`, which are tracked in git; see §7).

## 0. Snapshot facts

- Repo `E:/ICR/icr-mobile`, branch `feat/linkedin-home`, HEAD `f60fc4d` "Merge main into feat/linkedin-home"
  (1 Dec 2026 12:48). Parents: `446115e` (Build 41 work from `feat/mobile-sync-2026-11-03`: post photo grid + photo
  viewer, etc.) and `origin/main` `0d4d4f1` (Build 42, member blocking). So this branch has the photo viewer
  (`post_photo_viewer.dart`, 581 lines) and LinkedIn photo grid that `origin/main` does NOT have. No LinkedIn-home
  commits yet. `pubspec.yaml` version `1.0.0+42`.
- Toolchain: Flutter 3.41.4 stable, Dart 3.11.1 (`/c/flutter/bin/flutter`); `environment: sdk: ^3.11.1`.
- Untracked: `docs/LINKEDIN_PASS_API_FOLLOWUPS.md` (26 Nov; every portal LinkedIn-pass API change the app should
  follow; written against `446115e`, its line refs are close to current) and golden failure PNGs.
- **The app never calls `/timeline`** (grep of `lib/`: no hits). Home = `GET /forum/threads`. No `/network/*`
  (connections) and no `/groups` calls anywhere in `lib/`.
- Emulator `emulator-5554`: 1080 x 2400 px, density 420 (adb `wm density`) = 2.625 px/dp = **411.43 x 914.29 dp**.
  All app goldens are at **390 dp** wide (comments golden 360). README trick for 390 dp on device:
  `adb shell wm density 443` (reset with `adb shell wm density reset`).

## 1. Files and how Home is mounted

### 1.1 `lib/features/feed/**` (6,017 lines)

| File | Lines | Responsibility / main classes |
|---|---|---|
| `feed_models.dart` | 569 | All models: `FeedPicture`, `FeedAuthor`, `ReactionKind`(+mappers, `reactionLabels`), `TopicTone`, `ThreadKind`, `Mention`, `FeedReply`(+tree helpers), `FeedPollOption`, `FeedPoll`, `FeedPostDetail`, `FeedPost`, `topReactionKinds`, `replyTargetFor`, `FeedFilter`, `FeedTopic`, `FeedPage` |
| `feed_repository.dart` | 50 | `abstract class FeedRepository`; `discussionLink(post,[reply])` |
| `api_feed_repository.dart` | 217 | `ApiFeedRepository` (forum API); owns `late final ApiForumRepository forum` |
| `demo_feed_repository.dart` | 102 | `DemoFeedRepository` (design sample content, `FEED_SOURCE=demo`) |
| `feed_controller.dart` | 513 | `FeedController extends ChangeNotifier` (state, paging, optimistic actions) |
| `forum_json.dart` | 241 | `ForumJson`: API JSON -> `FeedPost`/`FeedReply`/`FeedAuthor`/`FeedPoll`; HTML helpers |
| `feed_styles.dart` | 255 | `HomeLook` (colours/gaps), `roboto()`, `HomeType` (all Home text styles), `ReplyLook`, `ReplyGeometry`, `HomeReplyDesign`, `ReplyDesign` |
| `home_screen.dart` | 619 | `HomeScreen` (StatefulWidget), `_Notice`, `_ReadOnShow` |
| `post_reactions.dart` | 30 | `withReaction(post, kind)` (optimistic reaction maths; shared by Home, Forums tab, thread page) |
| `repost_quote.dart` | 34 | `RepostQuote.of(body)` parses the app's text-quote reposts |
| `session_viewer.dart` | 34 | `viewerOf(SessionUser?)` -> `FeedAuthor`; `SessionViewer` (rebuilds a tab on session change) |
| `widgets/post_card.dart` | 1123 | `PostCard`, `_QuotedPost`, `_Openable`, `ClampedText` (public), `_PostHeader`, `_HeaderIcon`, `_Tags`, `_PostImages`, `_Media`, `_MediaView`, `_Tile`, `_Picture`, `_Caption`, `groupedCount`, `reactionIcon`, `reactionInk`, `ReactionStack`, `ReactionBadge`, `_Footer`, `_Action` |
| `widgets/poll_view.dart` | 160 | `PollView`, `_OptionBar` |
| `widgets/post_photo_viewer.dart` | 581 | `PhotoViewerHost`, `PhotoViewerLook`, `showPostPhotoViewer`, `PostPhotoViewer`, `_Dots`, `_SideAction`, `_Panel`, `showPostTextSheet` |
| `widgets/comments_sheet.dart` | 346 | `CommentsHost`, `showCommentsSheet`, `CommentsSheet` |
| `widgets/comment_widgets.dart` | 459 | `CommentDesign`, `FollowBook`, `commentRows`, `CommentReplies`, `CommentTile`, `CommentAction`, `_ReactionDisc`, `CommentSort`, `CommentSortButton` |
| `widgets/reply_widgets.dart` | 206 | `ReplyAction` (thread page only), `ReplyBox` (comment input; Home look and section look) |
| `widgets/home_header.dart` | 240 | `HomeHeader`, `_AccountAvatar`, `_SearchPill`, `_HeaderButton` |
| `widgets/composer_and_filters.dart` | 167 | `ComposerBar` (NOT used on Home; Forums tab only), `FeedFilterChips`, `FeedChip` |
| `widgets/feed_avatar.dart` | 71 | `FeedAvatar` (round photo or initials), `_Initials` |

`docs/screens/home.md` and `docs/DESIGN_REPLICATION.md` are **stale** (56 dp header, composer card, search filtering
the feed, Work Sans/Plex, `_Rhythm`, `reply_thread.dart`): trust the code, not those docs.

### 1.2 Mounting chain (`lib/main.dart` -> `lib/app.dart`)

1. `main.dart` L6-12: `SystemChrome.setSystemUIOverlayStyle(dark, statusBar white, navBar white)`, `runApp(IcrApp())`.
2. `app.dart` `IcrApp.build` L73-97: root `MultiProvider` = `Provider<TokenStore>`, `Provider<ApiClient>`
   (`ApiClient(tokens:)`), `ChangeNotifierProvider<AuthController>(..restore())`,
   `ChangeNotifierProvider<AssistantController>`; `MaterialApp(theme: buildAppTheme(), restorationScopeId: 'icr',
   navigatorObservers: [ScreenTrail.instance], builder: TabletFrame, home: _SessionGate())`.
3. `_SessionGate` L102-128: `AnimatedSwitcher(250 ms)` on `auth.status`: `unknown` -> `_Splash`, `signedOut` ->
   `SignInScreen`, `signedIn` -> `_Home(key: 'home-<userId>-<companyId>')` (a company switch rebuilds everything).
4. `_Home.build` L181-354: sets globals `SiteRoutes.resolver`, `AppActions.composePost = _composePost` (L187),
   `AppActions.openMessages = MessagingLauncher.openInbox` (L188), `MessagingLauncher.sessionJoin`,
   `SiteRoutes.webView`, `AppActions.openSearch = openGlobalSearch`, `SearchEnvironment.current`. Then
   `MultiProvider` (L200-243):
   - `Provider<MentorshipLinks>.value`
   - **`ChangeNotifierProvider<FeedController>(create: FeedController(AppConfig.demoFeed ? DemoFeedRepository() :
     ApiFeedRepository(api: c.read<ApiClient>(), viewerId: user?.id))..start())`** (L203-207)
   - `InheritedProvider<ForumsController>(create: ForumsController(c.read<FeedController>().repository.forum))` (L211-214)
   - `ProfileDrawerController` (demo or `.live(api, session, userId, seed)`), `MentorshipController`,
     `JobsController`, `MarketplaceController`.
   - child `Builder` -> `InboxHost(api, router: NotificationRouter(openers: _wireShell(shellContext)))` (provides
     `UnreadCounts`) -> `AppShell(restorationId: 'shell-<user>-<company>', drawer: ProfileDrawer(...), home:
     SessionViewer(builder: (ctx, viewer) => HomeScreen(viewer: viewer, onAccount: () => AppShell.openDrawer(ctx),
     callbacks: ForumCallbacks(onBell: openNotifications, onOpenMember: openMemberProfile, onOpenCompany:
     openCompanyInsightsById))), learning:, mentorship:, jobs:, forums:, marketplace:, doors: screens)` (L251-350).
   - `_composePost` L161-174: `startDiscussion(... repository: feed.repository.forum ...)` then `feed.refresh()`.
5. `lib/app_screens.dart` does not mount Home: it holds `openMemberProfile` (L269-270, pushes
   `MemberProfileScreen`), `inAppSiteRoute` (L324-358), `_inAppRecord` (L399-476, incl. `/network` L457-462), and
   `inAppScreens` (L521+). `/community/<slug>` links open the thread page via `app_site_pages.dart` L293-296 ->
   `openThreadBySlug` (`app_records.dart` L133-145).

### 1.3 `AppShell` (`lib/features/shell/app_shell.dart`, 358 lines)

- `IndexedStack` of tabs (L322-328), built lazily on first open (`_opened`, L128), kept alive.
- Tabs: home, learning, mentorship, forums, marketplace, jobs (+ `discover`, a sheet `DiscoverLayer` L329).
- `Scaffold(backgroundColor: white, drawer: widget.drawer, drawerScrimColor: AppColors.scrim (0x990B1329))` L311-316.
- `NotificationListener<ScrollNotification>(onNotification: _bar.onScroll)` L317-318 (hides the bottom bar).
- FAB: `SaathiLauncher` (52 dp circle, elevation 4, key `saathi-launcher`, `open_assistant.dart` L53-72) bottom-right
  on every tab incl. Home (L335-339); scales to 0 while drawer/Discover open.
- `bottomNavigationBar: HidingBar(controller: _bar, barHeight: IcrBottomNav.height, child: IcrBottomNav(...))` L340-344.
- Static helpers: `AppShell.push`, `openDrawer` (L86-91), `goToTab`, `currentTab`, `selectHome`. Back: closes drawer,
  then Discover, then goes Home; `canPop` only on Home with nothing open (L299-310). Restores tab + screen
  (RestorationMixin, L212-240).

### 1.4 `IcrBottomNav` (`icr_bottom_nav.dart`)

- `enum AppTab { home, learning, mentorship, forums, marketplace, jobs, discover }` (L6); bar shows
  `[home, learning, mentorship, marketplace, jobs, discover]` (L47-54) - Forums has no slot.
- Height 52 (L57, hairline included; plus bottom safe inset), white, top border `0xFFD5D5D5` 1 dp (L62, L91-95).
- Labels `AppText.navLabel` = Roboto 10 sp w400, height 12/10 (app_text L178-185); active `0xE6000000`, inactive
  `0x99000000` (L60-61); active marker: 3 dp line at top, inset 3 (L154-161); glyph 24x24 at top 7 (L162-165), label at
  top 33 (L168-176). Spacing: each slot = label width + equal share of spare (min gap 6, else equal slots) L100-122.
- Glyphs: custom `HouseIcon`/`BriefcaseIcon` (nav_icons.dart, CustomPaint) and Flutter `Icons.*` only (comment
  L39-42: **`material_symbols_icons` glyphs vanished in release builds** - icon-font tree shaking). (Note, 18 Dec
  2026: the bar's six glyphs are now one painted family, `NavIcon`, `docs/screens/bottom_nav.md`. This map is left as
  it was on 1 Dec.)

### 1.5 `BarVisibility` / `HidingBar` (`scroll_hiding_bar.dart`)

- `hideAfter = 24`, `showAfter = 12`, `minScrollable = 160`, `settle = 350 ms` (L12-21). Only `depth == 0`, vertical,
  `ScrollUpdateNotification` (L32); always shown at top (`pixels <= min + 2`).
- `HidingBar`: `AnimatedAlign(220 ms, easeOutCubic, heightFactor: shown ? 1 : inset/(barHeight+inset))`, keeps the
  system-gesture strip (L86-99). `ShellPage` (`shell_page.dart`) gives pushed screens the same bar.
- Home's top bar (`HomeHeader`) does NOT hide on scroll (it is a fixed `Positioned` in a `Stack`).

### 1.6 `HomeHeader` (`widgets/home_header.dart`)

- `static const height = 52.0` (L33). White, bottom border `HomeLook.hairline` (0xFFE0DFDC) 1 dp (L68-73).
- Row (L74-115): `SizedBox(12)` | `_AccountAvatar` (key `home-avatar`, semantics "Your account"): `FeedAvatar` 32 dp +
  online dot 12x12 at left 21/top 21, `AppColors.online` 0xFF10B981, 2 dp white border (L120-153) | `SizedBox(10)` |
  `Expanded(_SearchPill)` (key `home-search`, semantics "Search ICR"; height 34, `StadiumBorder(side: HomeLook.soft
  1)`, white; `SizedBox(10)` + `Icons.search` 22 `HomeLook.ink` + `SizedBox(6)` + `Text('Search', HomeType.searchHint)`;
  L157-193) | `SizedBox(2)` | `_HeaderButton` "Start a post" `Icons.add_box` key `home-compose` | `_HeaderButton`
  "Messages" `Icons.sms` key `home-messages`, red dot when `messagesUnread(context) > 0` | `LiveUnread(fallback:
  unread)` -> `_HeaderButton` `LucideIcons.bell` key `home-bell`, label "Notifications" / "Notifications, N unread",
  dot when unread > 0 | `SizedBox(2)`.
- `_HeaderButton` (L196-240): 40 wide x 52 tall, `InkResponse(radius: 22)`, icon 24 `HomeLook.soft`; dot 12x12 at
  left 22/top 11, `AppColors.error` 0xFFBA1A1A, 2 dp white border.
- Defaults: search -> `AppActions.openSearch`, "+" -> `AppActions.composePost`, Messages -> `AppActions.openMessages`.
  On Home, `onCompose` is HomeScreen's own `_compose` (home_screen L406). `searchController`/`onSearch` are ignored.
- Inside `WorkspaceEmbed`: only the search pill, padding h12 (L59-67).
- **Reused by** `learning_hub_screen.dart` L264 and `mentorship_screen.dart` L121 (changing it changes those tabs).
- LinkedIn's capture (`li/home-00.png`) shows avatar, Search pill, "+" (post), messaging icon: no bell.

### 1.7 Profile drawer entry

`home-avatar` -> `HomeHeader.onAvatarTap` -> `HomeScreen.onAccount` -> `AppShell.openDrawer(ctx)` (app.dart L276) ->
`ProfileDrawer` (`lib/features/profile/profile_drawer.dart`, 1391 lines, `width = 307` L56, `Drawer` L347-355,
right border slate200). Data: `ProfileDrawerController.live` reads `/users/me/profile`, `/members/:id`,
`/users/me/profile-performance`, `/forum/threads?authorId=&limit=100` (post impressions = sum of `viewCount`),
`/mentorship/cpd/summary`, totals of `/rfq`, `/jobs`, `/jobs/saved`, `/mentorship/mentors/saved`, `/vendors/saved`,
`/councils/saves/mine`, `/forum/saves/mine`. Its "Connections" figure = followers + following from `GET /members/:id`
`follow` (profile_drawer_data L364-366) - not real connections.

### 1.8 `HomeScreen` layout (`home_screen.dart` L350-416)

- `AnnotatedRegion(SystemUiOverlayStyle.dark.copyWith(statusBarColor: white))` -> `Scaffold(backgroundColor:
  HomeLook.canvas 0xFFF4F2EE)` -> `SafeArea(bottom: false)` -> `Stack`:
  - `Positioned.fill(top: HomeHeader.height)` -> `RefreshIndicator(color: AppColors.primary, onRefresh:
    feed.pullToRefresh)` -> `CustomScrollView(controller: _scroll, physics: AlwaysScrollable)` slivers:
    1. White box: `SizedBox(10)`, `FeedFilterChips` (h 32), `SizedBox(10)` (L373-391). **No "Start a post" card.**
    2. `SizedBox(height: HomeLook.gap = 8)`.
    3. `_body(feed)`: loading = centered 24x24 spinner stroke 2.4; error = `_Notice(Symbols.cloud_off, 'Unable to Load
       the Feed', error, 'Try Again')`; empty = `_Notice(Symbols.forum, ...)` (strings §4.9); else `SliverList(
       SliverChildListDelegate)` of `_ReadOnShow(key: ValueKey(post.id), child: PostCard(...))` + `SizedBox(8)` after
       each card, then footer padding v12: 20x20 spinner (loading more) / `SizedBox(20)` (has more) /
       `Text('No more discussions.', HomeType.footer)`.
  - `Positioned(top: 0, left: 0, right: 0, child: HomeHeader(...))` (L398-410).
- Infinite scroll: `_scroll.position.extentAfter < 600` -> `loadMore()` (L48-50).
- `didUpdateWidget` (L54-66): viewer name/photo changed -> `restampViewer` next frame.
- `_ReadOnShow` (L586-619): on first build/update, if `!post.detailLoaded`, post-frame `ensureDetail(post)` (one
  `GET /forum/threads/:slug` per card as it is built, i.e. within the viewport + cache extent).
- `_Notice` (L545-582): padding 32/48; icon 36 `HomeLook.soft`; 12; title `HomeType.noticeTitle`; 6; body
  `HomeType.noticeBody`; 16; `OutlinedButton` stadium, blue side, text `HomeType.sectionAction`.
- PostCard wiring (L467-508): `commentsOpen: false`, `isOwn`, `onFollow`, `onSave` (`_save`), `onMore` (`_postMenu`),
  `onLike` (toggleLike), `onOpen` (`_openThread`), `onTag` (`openTaggedPerson` only; plain tags do nothing on Home),
  `onOpenMention`, `onReactions` (`_reactors`), `onPickReaction` (`_pickReaction`), `onOpenAuthor`, `onComments`
  (`_openComments`), `onRepost` (`_repost`), `onShare` (`_share`), `onVote`, `quotedLoader: feed.quoted`,
  `onQuotedVote`, `onOpenQuoted: _openThread`, `onOpenVideo: openVideo`, `onOpenPhoto: _openPhotos`, `onVoters`,
  `afterPlacement: i == 2` (unused).

## 2. Data flow

### 2.1 `FeedRepository` (`feed_repository.dart` L7-43)

```dart
Future<FeedPage> load(FeedFilter filter, {int page = 1, String? search, String? tag});
ForumRepository get forum;                       // app-wide forum source (Forums tab, thread page, composer)
Set<String> get initiallyOpen => const {};
bool get opensLeadThread => false;
Future<int> unreadNotifications();
Future<void> setReaction(FeedPost post, ReactionKind? kind);   // null = take back
Future<void> setSaved(FeedPost post, bool saved);
Future<void> follow(FeedAuthor author);
Future<FeedPoll> vote(FeedPost post, String optionId);
Future<FeedPostDetail?> detail(FeedPost post) async => null;
Future<FeedPost?> quoted(String slug) async => null;
Future<List<FeedReply>> replies(FeedPost post);
Future<void> reply(FeedPost post, String text, {String? parentId, List<Mention> mentions = const []});
Future<void> deleteReply(FeedReply reply);
Future<void> setReplyLiked(FeedReply reply, bool like);
Uri link(FeedPost post, {FeedReply? reply});
```
`discussionLink(post, [reply])` L47-50 = `AppConfig.sitePage('/community/<slug>')` (+ `#reply-<id>`).

### 2.2 `ApiFeedRepository` endpoints (`api_feed_repository.dart`)

| Method | Call | Notes |
|---|---|---|
| `load` L42-87 | `GET /forum/threads` `{page, limit, sort, search?, tag?}` | `_pageSize = 20` (L25). Following/Polls: `page=1, limit=100` (`_filteredWindow`, L26) then filtered client-side; `hasMore` false for them. `sort`: trending `top`, unanswered `unanswered`, else `newest` (L54-58). Following with nobody followed returns empty without a request (L45-47). All/Following/Polls are **re-sorted client-side by `createdAt` desc** (stable insertion sort L71-85) so pinned threads do not lead. `hasMore = !filtered && meta.hasNext` |
| (inside load/quoted) | `GET /members/me/following?page=1..5&limit=100` | via `forum.followingIds()` (api_forum_repository L451-468), cached 45 s (`followingTtl`), updated by `FollowEvents` |
| `unreadNotifications` L90-94 | `GET /notifications/unread-count` -> `unread` | 0 when `viewerId == null` |
| `setReaction` L97 | `forum.react`: `POST /forum/threads/:id/vote {value:1, reaction}` or `DELETE /forum/threads/:id/vote` | |
| `setSaved` L100 | `POST`/`DELETE /forum/threads/:id/save` | |
| `follow` L104 | `forum.setFollowing(id, true)`: `POST /members/:id/follow` + `FollowEvents.note` | |
| `vote` L107-110 | `POST /forum/threads/:id/poll/vote {optionId}` -> `ForumPollDto` | `open` kept from the card |
| `detail` L113 | `GET /forum/threads/:slug` -> `_detailOf` (L138-160) | plain text body, mentions, photos (`images`/`imageIds`, picture attachment, `<img>`), `<video src>`, caption only for a lone photo |
| `quoted` L116-135 | `GET /forum/threads/:slug` (+ following) | null on any error; does not copy videos |
| `replies` L163-166 | `GET /forum/threads/:slug/replies?page=1&limit=100` | one page only; nested `children` |
| `reply` L169-173 | `POST /forum/threads/:id/replies {bodyHtml: mentionedHtml(text, mentions), parentId?}` | |
| `deleteReply` L176 | `DELETE /forum/replies/:id` | |
| `setReplyLiked` L179-183 | `POST /forum/replies/:id/vote {value:1, reaction:'LIKE'}` / `DELETE` | |
| `link` L186 | `discussionLink` | |

Transport: `_get`/`_send` use `api.dio`, wrap errors in `ApiError.from` (L196-216).
Other forum calls the Home screen makes through `feed.repository.forum` (`ApiForumRepository`, 522 lines):
`GET /forum/threads/:id/reactions?page=&limit=50` up to **40 pages** (`reactors` L232-253), `GET
/forum/threads/:id/poll/voters?page=1&limit=50` (L256-266), `POST /forum/reports {threadId|replyId, reason, note?}`
(L406-412), `GET /members/mentionable?search=&limit` (L360-367), `GET /companies?search=` (L370-379), `GET
/members/<handle>` (L382-393), `POST /forum/threads` (create; `_draftBody` L317-339 sends `topicCategory`,
`topicSubcategory`, `title`, `bodyHtml`, `kind` DISCUSSION|QUESTION|ANNOUNCEMENT, `tags`, `imageIds?`, `uploadId?`,
`fileName?`, `fileSize?`, `pollOptions?`, `repostOfId?`), `POST /uploads?purpose=forum-attachment` (L415-442).

### 2.3 `DemoFeedRepository` (`demo_feed_repository.dart`)

Content = `DemoForumContent(now).designed` (`lib/features/forum/demo_forum_content.dart` L189+): 4 posts (Sarah
Jenkins `iot-hvac`, David Chen, Marcus Reed poll, Elena Rostova photos). `me` = `FeedAuthor(id: 'me', name: 'Rahul
Mehta', photo: asset avatar_me.jpg)`. `initiallyOpen = {'iot-hvac'}`, `opensLeadThread = false`, `detail` null,
`quoted` by slug, `load` filters locally (search/tag/filter; page>1 empty), `unreadNotifications` 3, writes no-op,
`vote` recomputes counts locally. `forum` = `DemoForumRepository(now)`.

### 2.4 `FeedController` (`feed_controller.dart`)

- Constructor L15-22: `_open = {...repository.initiallyOpen}`; subscribes to **`BlockEvents`** (block -> remove that
  author's posts and replies, `postsWithoutAuthor`). It does **not** subscribe to `FollowEvents` (only
  `ApiForumRepository` does, L21-23), so a follow made on a profile changes card "Follow" links only after the next read.
- Fields L32-52: `_filter = FeedFilter.all`, `_tag`, `_search = ''`, `_posts`, `_loading`, `_loadingMore`,
  `_hasMore`, `_page = 1`, `_error`, `_unread`, `_open`, `_loadingReplies`, `_reading`, `_details` (slug ->
  `FeedPostDetail?`), `_tagsByPost`, `_leadOpened`, `_generation`, `_disposed`; `_quotedPosts`, `_quotedPending` (L344-345).
- Constants: `prefetchedCards = 6` (L30), `maxTopics = 6` (L70).
- Getters: `filter`, `topics` (L75-96, ranked tags read so far; person tags excluded via `personTagHandle`), `tag`,
  `search`, `posts`, `loading`, `loadingMore`, `hasMore`, `error`, `unread`, `isOpen`, `isLoadingReplies`, `postById`.
- `start()` L122 = `refresh()` + `_loadUnread()`. `pullToRefresh()` L152 clears `_details`, `_quotedPosts`.
- `refresh()` L158-199: generation guard; `repository.load(_filter, search, tag)`; `_withDetails` (first 6 cards read
  in full before drawing, L272-275); keeps replies of open threads; `_page = 1`; first All-Feed load opens the lead
  post's comments if `comments > 0 && poll == null` and `opensLeadThread` (L182-186); re-reads open threads' replies.
- `loadMore()` L214-233: `page: _page + 1`, de-dupes by id, merges cached details; errors swallowed.
- `ensureDetail()` L279-301: reads one card's detail; merges body, mentions, images, imageCaption, morePhotos,
  detailLoaded - **not `videos`** (bug: cards after the first six never show their videos; `_merge` L247-257 does).
- Actions (each returns the API's sentence or null): `toggleLike` L306, `react` L310 (optimistic via `withReaction`),
  `toggleSave` L315 (optimistic), `follow` L318 (optimistic on all that author's cards, rollback), `vote` L332 (waits
  for API), `quoted` L348 (cached per slug), `voteQuoted` L360, `toggleReplies` L374, `readReplies` L386 (used by the
  sheet), `openReplies` L392, `_fetchReplies` L398, `sendReply` L414 (not optimistic: on success `comments+1`, re-read
  replies), `deleteReply` L428 (`comments-1`, re-read), `toggleReplyLike` L440 (optimistic), `adopt(FeedPost)` L460
  (takes the thread page's state), `removePost` L481, `restampViewer` L203, `_optimistic` L490-499.

### 2.5 Models: every field (`feed_models.dart`)

- `FeedPicture` L6-12: `asset` (String?), `url` (String?); ctors `.asset(...)`, `.network(...)`.
- `FeedAuthor` L14-33: `id`, `name`, `headline?`, `photo?` (FeedPicture); `initials` getter; `drawnOver(read)`.
- `enum ReactionKind { like, insightful, celebrate, support, sustainable }` L36. `reactionKindFromApi` L38-45 (LIKE,
  INSIGHTFUL, CELEBRATE, SUPPORT, SUSTAINABLE; anything else -> null, so **LOVE and FUNNY are dropped**).
  `reactionKindToApi` L60-66. `reactionLabels` L69-75 (picker order): Like, Celebrate, Support, Insightful, Sustainable.
- `enum TopicTone { green, blue }` L48. `enum ThreadKind { discussion, question, announcement }` L52;
  `threadKindFromApi` L54-58 (**POST and CELEBRATION become `discussion`**).
- `Mention` L79-96: `id`, `name`; `handle` = '@name'.
- `FeedReply` L98-199: `id`, `author`, `body` (plain text), `createdAt`, `meta?` (organisation), `role?`, `likes` (0),
  `liked` (false), `children` (const []), `parentId?`, `canEdit` (false), `accepted` (false), `pending` (false),
  `attachmentName?`, `attachmentUrl?`, `edited` (false; session-only), `bodyHtml?`, `mentions` (const []).
  `copyWith(author, likes, liked, body, bodyHtml, children, accepted, edited, mentions)`; `descendants`.
  Tree helpers: `flattenReplies` L202, `mapReplies` L207, `withoutAuthor` L221, `postsWithoutAuthor` L230,
  `restampReplies` L235, `removeReply` L243.
- `FeedPollOption` L248-254: `id`, `label`, `votes`. `FeedPoll` L256-290: `id`, `options`, `totalVotes`,
  `myOptionId?`, `open` (true), `timeLeft?` (String, demo only); `percents` (largest remainder to 100).
- `FeedPostDetail` L295-322: `body`, `images`, `videos`, `caption?`, `morePhotos` (0), `mentions`.
- `FeedPost` L324-512 (34 fields): `id`, `slug`, `author`, `createdAt`, `title`, `body`, `topic?`, `topicTone`
  (green), `tags` (List<String>, with '#'), `images` (List<FeedPicture>), `videos` (List<String>), `imageCaption?`,
  `morePhotos` (0), `reactions` (int total), `reactionKinds` (top 3), `reactionCounts` (Map<ReactionKind,int>),
  `myReaction?`, `comments` (int), `shares` (int?, live null), `views` (int?, `viewCount`, never drawn), `saved`,
  `showFollow`, `poll?`, `replies`, `repliesLoaded`, `moreRepliesOverride?`, `replyTo?`, `detailLoaded`, `kind`
  (ThreadKind), `locked`, `pinned`, `answered`, `categoryKey?`, `subcategoryKey?`, `mentions`. Getter `moreReplies`
  L440-450. `copyWith` L452-511 can change: author, title, body, tags, images, videos, imageCaption, morePhotos,
  detailLoaded, reactions, reactionKinds, reactionCounts, myReaction/`clearMyReaction`, comments, saved, showFollow,
  poll, replies, repliesLoaded, answered, mentions (NOT kind, locked, pinned, topic, shares, views, slug, createdAt...).
- No repost type: reposts are text (see §3.5). `topReactionKinds` L516-524 (ties in `reactionLabels` order),
  `replyTargetFor` L528-539.
- `enum FeedFilter { all, trending, following, unanswered, polls }` L541; labels L544-550: 'All Feed', 'Trending
  Discussions', 'Following', 'Unanswered', 'Polls'. `FeedTopic(tag)` L555-562 (`label` '#tag'). `FeedPage(posts,
  hasMore)` L564-569.

### 2.6 `ForumJson` mapping (`forum_json.dart`)

`post(row, following)` L19-59:

| API (`ForumThreadCardDto`) | FeedPost |
|---|---|
| `id`, `slug`, `title` | same |
| `excerpt` (~220 chars) | `body` |
| `createdAt` | `createdAt` (DateTime.parse) |
| `author{id, firstName, lastName, avatarUrl, headline}` | `FeedAuthor` (`author()` L61-70; empty name -> 'ICR member'; avatar made absolute) |
| `subcategory.name ?? category.name` | `topic` ('Poll' when `poll` present) |
| `category.key` in {SUSTAINABILITY_ESG, HEALTH_SAFETY_ENVIRONMENT, LANDSCAPE, CORPORATE_WELLNESS} (L16) | `topicTone` green, else blue |
| `tags` | `'#'+tag` |
| `likes` | `reactions` |
| `reactions` map | `reactionCounts` (+ `reactionKinds` = top 3; `[like]` if none but likes > 0) |
| `myReaction` (or `myVote == 1` -> like) | `myReaction` |
| `replyCount` | `comments` |
| `viewCount` | `views` |
| `saved` | `saved` |
| viewer not author and not followed | `showFollow` |
| `poll{id,totalVotes,myOptionId,options[id,label,votes]}` | `FeedPoll` (`open = status == 'OPEN'`) |
| `kind` | `kind` |
| `status != 'OPEN'` | `locked` |
| `pinned`, `hasAcceptedAnswer` | `pinned`, `answered` |
| `category.key`, `subcategory.key` | `categoryKey`, `subcategoryKey` |

Not read from a card at all: `postHtml`, `images`/`videos`/`imageAlts` (photos come only from the per-card detail
read), `file`, `article`, `achievement`, `latestReply`, `audience`, `group`, `groupPinned`, `commentsOff`,
`commentScope`, `repostOf`, `repostGone`, `repostCount`, `myRepostId`, `original`, `impressions`, `scheduledFor`,
`moderation`, `lastActivityAt`, `score`, `author.company`, `author.reputation`; poll `question`, `myOptionIds`,
`allowMultiple`, `closesAt`, `closed`, `anonymous`, `resultsHidden`; and the timeline's `timeline` reason.
`reply(json)` L90-114: `id`, `author`, `body = plainText(bodyHtml)`, `createdAt`, `meta = organisationOf(headline)`,
`role = roleOf(headline)`, `likes`, `liked = myReaction != null || myVote == 1`, `parentId`, `canEdit`, `accepted`,
`pending = moderation == 'PENDING'`, attachment name/url, `bodyHtml`, `mentions`, `children` (recursive). Ignores
`editedAt`, `hiddenByMe`, reply `reactions` per kind.
Helpers: `mentionsIn` L122, `organisationOf` L137, `roleOf` L147, `topic` L158, `photoPaths` L166, `isPicture` L181,
`caption` L185 (regex `^[A-Za-z][A-Za-z' ]{2,31}$`), `imageSources` L192, `videoSources` L198, `decodeEntities` L203,
`plainText` L213, `escape` L220, `textToHtml` L225, `htmlToText` L232.

### 2.7 Requests on first open of Home (live)

`GET /members/me/following` (1-5 pages) -> `GET /forum/threads?page=1&limit=20&sort=newest` -> 6 x `GET
/forum/threads/:slug` -> `GET /forum/threads/<lead>/replies?page=1&limit=100` (+ `GET /notifications/unread-count`) ->
one more `GET /forum/threads/:slug` per card built after that. The portal limits **120 requests/min per IP** (comment in
`test/live/live.dart` L58-60); `ApiError` turns 429 into "Too many requests. Wait a minute and try again."

## 3. The post card as built (`widgets/post_card.dart`)

### 3.1 Top to bottom

`ColoredBox(white)` (L118) > `Column(stretch)`:
1. `Padding(fromLTRB(12, 12, 12, 0))` (L124) > `_PostHeader` (L128); `SizedBox(6)` (L129); title `_Openable(key
   'open:<id>')` `MentionText(post.title, HomeType.title | HomeType.pollQuestion)` (L130-134) - **a title is always
   drawn**.
2. Poll post: body (if any) `SizedBox(2)` + `MentionText(HomeType.pollHint)`; `SizedBox(10)`; `PollView` (L135-147).
3. Other post: `SizedBox(2)` + `_Openable(key 'open:<id>-body')` > `ClampedText(body, HomeType.body, more:
   HomeType.more, maxLines 3)` (L149-161); repost: `SizedBox(8)` + `_QuotedPost` (L163-171); tags: `SizedBox(4)` +
   `_Tags` (L173).
4. Media (not poll, not repost): `SizedBox(10)` + `_PostImages` full bleed (L179-182).
5. `_Footer` (L183-192), then optional `replies` widget (`?replies`, L193; Home passes none).

### 3.2 Constants (exact, with lines)

| Piece | Values |
|---|---|
| `_PostHeader` L485-584 | Row crossAxis start; `FeedAvatar` **48** (key `author:<id>`) L511; gap 8; name `HomeType.name` 1 line ellipsis L525; if `showFollow`: `'  •  '` (`HomeType.meta`) + `'Follow'` (`HomeType.follow`, key `follow:<id>`, semantics "Follow <name>") L528-541; headline `HomeType.headline` 1 line L544-545; meta line `timeAgo(createdAt)` + `' • '` + topic in `HomeType.topic` coloured `AppColors.tertiary` (green) or `HomeLook.blue` (L546-564), style `HomeType.meta`, 1 line; then `_HeaderIcon` bookmark (`LucideIcons.bookmark` / `bookmarkCheck`, key `save:<id>`, "Bookmark"/"Remove bookmark") and `_HeaderIcon` `LucideIcons.ellipsisVertical` (key `more:<id>`, "More options") L568-580. **No "• 3rd+" degree, no X/hide, no audience globe.** |
| `_HeaderIcon` L586-617 | `InkResponse(radius 20)`, box 32x32, icon aligned top-centre with 2 top padding, size 20, blue when filled else `HomeLook.soft` |
| `ClampedText` L328-483 | `maxLines` 3 (photo viewer 2); tail text `' …more'` (space + U+2026 + "more", L358/L454/L473) in `moreStyle`; cut = `getPositionForOffset(width - tail.width - 1, lastLine.baseline - 1)`; never cuts inside a URL (`_beforeCutLink`); backs off to the last space if within 12 chars; tap on "…more" expands in place (key `post-body-open`), else key `post-body-more`; links (`LinkSpans`) and mentions (`MentionSpans`) tappable |
| `_Tags` L620-642 | `Wrap(spacing 8, runSpacing 2)`, `Text(tag, HomeType.hashtag)`, key `tag:<tag>` |
| `_PostImages` L648-737 | `maxTiles = 4`, `_gap = 2.0`. 1 item: `AspectRatio(390/227)` (+ caption bottom-right 12/12). 2: two `AspectRatio(1)` side by side, gap 2, second shows `'+N photos'`/`'+N more'` only if `morePhotos`. 3+: `AspectRatio(shown == 3 ? 3/2 : 1)`, Row: large tile `flex 2` + gap 2 + column of `shown-1` tiles (gap 2); last tile dimmed `AppColors.imageDim` 0x66263143 with `'+N'` (N = items beyond 4 + morePhotos) at 22 sp / 26 lh. Photo key `post-photo:<postId>:<i>`, semantics "Open photo i of n" |
| `_MediaView` video L748-780 | `ColoredBox(0xFF1F1F1F)`, circle 0xE6FFFFFF padding 14, `LucideIcons.play` 28 0xFF1F1F1F, key `post-video:<url>`, "Play video" |
| `_Picture` L835-850 | `Image.asset`/`CachedNetworkImage` `BoxFit.cover`, placeholder/error `AppColors.surfaceContainer` 0xFFF2F4F6 |
| `_Caption` L852-880 | radius 12, blur sigma 3, height 24, padding h10, fill `AppColors.imageCaption` 0xCC263143, `LucideIcons.camera` 12.5 `AppColors.onImage` 0xFFECF1FF, gap 4, `HomeType.imageCaption` |
| `_Footer` L966-1050 | `SizedBox(height 48)`, padding `left 6, right 12, top 4`; Row: Like (key `like:<id>`, `LucideIcons.thumbsUp`; when reacted the glyph is `ReactionBadge(kind, size 24)` key `my-reaction:<id>` and count in `reactionInk`), Comment (key `comments:<id>`, `LucideIcons.messageSquareText`, count `replyCount`), Repost (key `repost:<id>`, `LucideIcons.repeat2`, count `shares` = null live), Send (key `share:<id>`, `LucideIcons.send`, semantics "Share", no count), `Spacer`, reaction stack `ReactionStack(top 3, size 18, stepFactor 0.55)` wrapped in `GestureDetector(key reactions:<id>, padding v10, "Who reacted")` when `reactions > 0`. Counts hidden at 0; `groupedCount` -> "1,284" (L883). **No text labels, no counts line, no "Like" word** - same row model as LinkedIn's capture (`li/home-02.png`) |
| `_Action` L1052-1123 | colour `ink ?? (active ? blue : soft)`; `InkResponse(radius 28, containedInkWell, rectangle highlight)`; min 40x40; padding h6; icon 24; gap 6; count `HomeType.count` (12.5/w500) coloured; long-press reports the button's global `Rect` (`onHold`) |

### 3.3 Reactions

- `reactionIcon(kind, {filled})` L887-893: like `LucideIcons.thumbsUp`/`Icons.thumb_up`; insightful
  `LucideIcons.lightbulb`/`Icons.lightbulb`; celebrate `LucideIcons.partyPopper`/`Icons.celebration`; support
  `LucideIcons.handHeart`/`Icons.volunteer_activism`; sustainable `LucideIcons.leaf`/`Icons.eco`.
- `reactionInk` L897-903: like 0xFF1D63A3, insightful 0xFF006C49, celebrate 0xFF006C49, support 0xFFB45309,
  sustainable 0xFF2D6A4C.
- `ReactionBadge` L936-962 (circle, 1 dp white border, glyph = size x 0.575): like bg 0xFF1D63A3/fg white; insightful
  0xFF006C49/white; celebrate bg 0xFF91EABE/fg 0xFF006C49; support 0xFFF59E0B/white; sustainable 0xFF2D6A4C/white.
- `ReactionStack` L906-933: default size 20, `stepFactor` 0.8 (card uses 18 / 0.55); first kind on top.
- Picker `showReactionPicker` (`forum_sheets.dart` L686-753): `showGeneralDialog`, transparent barrier, 120 ms fade;
  pill width `5 * 44 + 16 = 236`, `left = clamp(anchor.centerX - 118, 8, width - 244)`, `top = max(anchor.top - 60,
  padding.top + 8)`; `Material(elevation 6, shadow black38, white, radius 28)`, padding h8 v6; five 44x44
  `InkResponse(radius 24)` each a `ReactionBadge(size 30)`; current kind ringed 2 dp `AppColors.primary` with 3 dp
  padding; keys `reaction:<API>` (`reaction:LIKE` ...). Order = `reactionLabels`. Picking your current one = take back.
- Home `_pickReaction` L278-283 always shows the picker (thread page skips it on one's own post, thread_screen L178).

### 3.4 Poll (`widgets/poll_view.dart`)

Footer text `'<n> vote|votes • Closed|<timeLeft>|Open'` (L40-44); results shown when voted, author, or closed (L39).
`_OptionBar`: height 36, `StadiumBorder`, fill `AppColors.surfaceContainer`, share fill mine 0xFFCFE0F2 / others
0xFFDCEAF6, padding h14, mine `LucideIcons.circleCheck` 16 ink, else radio `LucideIcons.circle` 16 (key
`poll-radio:<id>`), gap 8, label `HomeType.pollOption` (blue; ink when mine, suffix `' (Your vote)'`), percent
`HomeType.pollPercent` `'<p>%'`. 8 between options, 10 before footer. Footer `HomeType.pollFooter` (tappable, key
`poll-voters`, when `onVoters` and votes > 0); `'View Discussion'` `HomeType.pollLink` (key `view-discussion`).
Keys `poll-option:<id>`.

### 3.5 Reposts as the app makes and draws them

- The app files a repost as a **new DISCUSSION** whose body is the text quote `repostQuote()` (`forum/repost.dart`
  L25): `'↻ Reposted from <name>\n“<title>”\n<link>'`, title `'Repost: <title>'` (max 160, L18-22), tags copied
  (lower case, max 5), same `categoryKey`/`subcategoryKey`, and `repostOfId` sent (`api_forum_repository` L337).
- `RepostQuote.of(body)` (`repost_quote.dart`) regex finds author, title and the `/community/<slug>` link; the card
  draws `_QuotedPost` (L203-307): `FutureBuilder(loader(slug))`, `Material(white, Border(top: hairline))`, key
  `quoted:<slug>`, semantics "Reposted from <author>: <title>"; fallback `_quoteOnly` (padding 12: "Reposted from
  <author>" `HomeType.meta`, 4, title `HomeType.title` 2 lines); loaded: padding (12,12,12,0), avatar 32, gap 8, name
  `HomeType.name` at 14, headline 1 line, 8, title 3 lines, 2, body 3 lines, or poll (8 + `PollView(showLink:
  false)`), media (10 + `_PostImages`), 12 bottom.
- The API's `repostOf` / `original` / `myRepostId` / wordless POST reposts are not read (see
  `docs/LINKEDIN_PASS_API_FOLLOWUPS.md` §1).

### 3.6 Photo grid and viewer (`widgets/post_photo_viewer.dart`)

- `showPostPhotoViewer` L75-82: `MaterialPageRoute(fullscreenDialog: true)`. `PhotoViewerLook` L62-69: page
  0xFF000000, panel 0xFF1B1F23, ink white, soft 0xB3FFFFFF, follow 0xFF71B7FB, shadow 0x99000000 blur 6.
- Photos: `PageView` + `InteractiveViewer(maxScale 5)`, `ForumPicture(BoxFit.contain)` (key `viewer-photo:<i>`); top
  gradient 112 tall 0xB3000000 -> transparent; back `IconButton(LucideIcons.arrowLeft 26)` at left 4 (key
  `viewer-back`); dots bottom 10: 20x7 active / 7x7, margin h3, white / 0x80FFFFFF, radius 4, shadow (semantics
  "Photo i of n").
- Right edge (right 6, bottom 22): `_SideAction` Like (badge 30 when reacted, key `viewer-like`/`viewer-my-reaction`),
  Comments (`viewer-comments`), Repost (`viewer-repost`); min 52x48, padding v9, icon 30 white with shadow, count
  `HomeType.name` 14/18 white.
- Panel (padding 16,12,6,10): avatar 40 (key `viewer-author`), gap 10, name white, "  •  Follow" in 0xFF71B7FB (key
  `viewer-follow`), headline soft, Send `IconButton(LucideIcons.send 26)` (key `viewer-share`), words
  `ClampedText(maxLines 2, 15/20 white)` (key `viewer-words`) whose "…more" opens `showPostTextSheet`, "…" `IconButton(
  LucideIcons.ellipsis 24)` (key `viewer-more`).
- `showPostTextSheet` L491-581: max 0.83 of screen, white, top radius 14, handle 44x4 0xFF1F1F1F, padding 16,10,16,24;
  meta `timeAgo` + topic; title 16/22; body 15/22; tags.
- Wired only from Home (`_openPhotos` L116-137); the Forums tab passes no `onOpenPhoto`.

### 3.7 Theme tokens

- `HomeLook` (feed_styles L9-28): `canvas` 0xFFF4F2EE, `card` white, `hairline` 0xFFE0DFDC, `ink` 0xE6000000,
  `soft` 0x99000000, `searchFill` 0xFFEDF3F8, `bubble` 0xFFF2F2F2, `chipActive` 0xFF1F1F1F, `blue` =
  `AppColors.primary` 0xFF1D63A3 (ICR blue, not LinkedIn's), `gap` 8, `pad` 12.
- `roboto(size, weight, color, {lineHeight})` L32-41: exact size (no snapping), `height = lineHeight/size`,
  `letterSpacing 0`, `leadingDistribution.even`, `fontVariations wght` (inert with the static fonts).
- `HomeType` (L48-99) size/weight/colour/line-height: `searchHint` 16 w400 soft 20; `composerHint` 14 w600 soft 20;
  `chip` 13 w600 soft 16; `name` 16 w600 ink 18; `headline` 12 w400 soft 14.5; `meta` 12 w400 soft 14.5; `topic` 12
  w600 blue 14.5; `follow` 14 w600 blue 18; `title` 14 w600 ink 18; `body` 14 w400 ink 18; `more` 14 w400 soft 18;
  `hashtag` 14 w600 blue 18; `count` 12.5 w500 soft 16; `imageCaption` 12 w600 onImage 16; `morePhotos` 14 w600 onImage
  18; `replyName` 14 w600 ink 18; `replyMeta` 12 w400 soft 14.5; `replyBody` 14 w400 ink 18; `replyAction` 12 w600 soft
  16; `morePill` 12 w600 soft 16; `replyHint` 14 w400 soft 18; `replyInput` 14 w400 ink 18; `promoted` 12 w400 soft
  14.5; `promoTitle` 14 w600 ink 18; `promoBody` 14 w400 ink 18; `promoCta` 14 w600 blue 18; `pollQuestion` 14 w600 ink
  18; `pollHint` 12 w400 soft 14.5; `pollOption` 14 w600 blue 18; `pollPercent` 14 w600 ink 18; `pollFooter` 12 w400
  soft 14.5; `pollLink` 12 w600 blue 14.5; `sectionTitle` 16 w600 ink 20; `sectionAction` 14 w600 blue 18;
  `noticeTitle` 16 w600 ink 20; `noticeBody` 14 w400 soft 18; `footer` 12 w400 soft 14.5. (Doc comment L43-47: sizes
  fitted from a LinkedIn Android screenshot of a 360 dp phone, 27 Oct 2026.) Also used by the notifications screen.
- `ReplyLook`, `ReplyGeometry`, `HomeReplyDesign` (avatar 32, avatarLeft 12, bubbleGap 8, boxHeight 40, pillHeight 28,
  inputBorder soft), `ReplyDesign` (thread-page section look, Plex-named styles) L101-255.
- `AppColors` (`lib/core/theme/app_colors.dart`): primary 0xFF1D63A3, onSurface 0xFF111C2D, onSurfaceVariant
  0xFF414750, outline 0xFF727781, outlineVariant 0xFFE1E3E4, icon 0xFF64748B, surfaceContainer 0xFFF2F4F6, tertiary
  0xFF006C49, tertiaryContainer 0xFF91EABE, error 0xFFBA1A1A, online 0xFF10B981, onImage 0xFFECF1FF, imageCaption
  0xCC263143, imageDim 0x66263143, rose600 0xFFE11D48, scrim 0x990B1329, sheetScrim 0x80000000, slate300 0xFFCBD5E1.
- `AppText` (`app_text.dart`): one family Roboto (`work`/`plex` are aliases); **`sp()` L102-110 snaps**: <11.5 -> 12,
  <12.75 -> 13, <14.25 -> 14, <16.25 -> 16, <19 -> 18, <23 -> 22, else as given; line-height ratio clamped 1.2-1.4;
  letterSpacing clamped 0-0.5. So `AppText.plexSans(12)` renders 13, `(13)` -> 14, `(15)` -> 16. `HomeType`/`roboto()`
  do not snap.
- `buildAppTheme` (`app_theme.dart`): M3, `fontFamily: 'Roboto'`, scaffold white, `splashFactory:
  InkSparkle.splashFactory`, divider outlineVariant 0.5, floating snackbar bg onSurface with `AppText.small` white.
- `Hairline` (`lib/core/widgets/section_heading.dart` L49-66): 1 dp `ColoredBox`, default 0xFFE1E3E4, `indent`/
  `endIndent`. Home itself does not use it (cards are separated by 8 dp canvas gaps).
- `LiColors` (`lib/features/auth/linkedin_style.dart` L15-86) is the **sign-in screen's** palette only (light: page
  white, ink 0xFF191919, secondary 0xFF666666, hairline 0xFFE0E0E0, accent/link 0xFF32629E, error 0xFFCC1016);
  `LiColors.of` always returns light. Not used by Home.

## 4. Sheets and dialogs

### 4.1 Comments sheet (`widgets/comments_sheet.dart`)

- Opened by Home `_openComments` (L85-112): `feed.readReplies(post)` + `showCommentsSheet(context, host:
  CommentsHost(listenable: feed, post: () => feed.postById(id), loading, viewer, follows: FollowBook(...), onLike,
  onSend, onMore: _replyMenu, searchPeople: forum.mentionable, onOpenMention, onOpenAuthor))`.
- `showModalBottomSheet(isScrollControlled, useRootNavigator, useSafeArea, transparent)` + `FractionallySizedBox(
  heightFactor: 0.94)` (L70-79). Inside: `ScaffoldMessenger` > transparent `Scaffold` > `Stack` [full-size tap scrim
  key `comments-scrim` closes; bottom-aligned `Material(white, top radius 14, key comments-sheet)`].
- Body (L190-345): handle 44x4 0xFF1F1F1F radius 2 margin top 8; `CommentSortButton` padding (12,6,12,0);
  `Flexible`: spinner (22x22) or empty state (`_restHeight = 148`: `LucideIcons.messageSquareText` 28, 'No Comments
  Yet' `CommentDesign.name`, 'Be the first to comment.' `CommentDesign.headline`, key `comments-empty`) or
  `ListView(shrinkWrap, padding 12,0,12,12, key comments-list)`; `Divider(1, hairline)`; box area padding (12,8,12,8):
  'Replying to <name>' (key `reply-target`) + x (key `reply-target-clear`), error text in `AppColors.error` (key
  `reply-error`), `ReplyBox(look: home, hint: 'Add a comment...' | 'Reply to <name>...', newlines: true, mentions)`.
- Sort is **client-side**: `CommentSort.relevant` ('Most Relevant': accepted first, then `likes*2 + descendants`,
  stable) / `recent` ('Most Recent': newest first) (comment_widgets L397-421). `PopupMenuButton` key `comments-sort`,
  items height 40, `CommentDesign.sort`.
- `CommentDesign` (comment_widgets L17-35): avatar 32, gap 8, pad 12, line 0xFFE0DFDC, focusFill 0xFFEDF3F8; `name`
  roboto 15 w600 ink 20; `age` 12 w400 soft 20; `follow` 14 w600 primary 20; `headline` 12 w400 soft 16; `body` 14
  w400 ink 20; `count` 13 w400 soft 18; `sort` 14 w500 ink 20.
- `CommentTile` (L134-333, key `comment:<id>`): padding v8; avatar 32; gap 8; name row: name, gap 8,
  `compactAge(createdAt)` + `' (edited)'` (session only), `'Follow'` (key `reply-follow:<id>`, padding 8,2,2,2) when
  `FollowBook.offers`, `Icons.more_vert` 20 in 28x24 (key `reply-more:<id>`, "Reply options"); headline (author
  headline, else role · meta) 1 line, right pad 28; 6; body `MentionText` with blue w600 lead "<replyingTo> "; action
  row height 34: like (`Icons.thumb_up` when liked else `LucideIcons.thumbsUp`, 18; key `reply-like:<id>`), gap 18,
  reply (`LucideIcons.messageSquareText`, count = thread answers; key `reply-reply:<id>`), `Spacer`, 16 dp blue disc
  with `Icons.thumb_up` 9 when likes > 0.
- `CommentReplies` L115-132: answers flattened one step in: margin-left 15, padding-left 23, left border 2 dp
  0xFFE0DFDC. `commentRows` L98-112 names whom an answer answers unless its words already start with that name.
- `FollowBook` L39-94: asks `forum.follows(id)` once per author (cached `followingIds`), optimistic follow.
- `ReplyBox` home look (`reply_widgets.dart` L70-206): avatar 32 at top 4; gap 8; container min height 40, white,
  radius 20, border `HomeLook.soft` 1; left 16; `TextField(key reply-input, minLines 1, maxLines 4, HomeType.replyInput,
  hint HomeType.replyHint, contentPadding v9)`; send `InkResponse(radius 18, key reply-send)` padding (6,5,12,5)
  `LucideIcons.send` 20, primary when text non-empty else soft; spinner 16 while sending. `MentionSuggestions` list
  above the box.

### 4.2 Reactors sheet (`forum/widgets/forum_sheets.dart` L235-430)

`_sheet()` L26-37: `showModalBottomSheet(isScrollControlled, useSafeArea, white, barrierColor 0x80000000, top radius
16, antiAlias)`. Height 0.75 x screen (L673). `SheetHandle(top 11, height 28, rule false)` (40x4 slate300). Tabs row
(scrolls sideways): 'All <n>' then each kind present in `ReactionKind.values` order with `ReactionBadge(20)` + gap 6 +
'<n>'; tab height 44, padding h12, 2 dp primary underline when on; text `ForumDesign.author` at 14 (primary when on,
else onSurfaceVariant); keys `reactors-tab:all|like|...`. `Divider(1, outlineVariant)`. List (key `reactors-list`,
bottom padding = nav inset + 24): rows padding h20 v12, avatar 46 in 52x50 with 18 dp badge in a white ring at
bottom-right, gap 12, name `ForumDesign.author` 15, headline `ForumDesign.headline` 2 lines; separators indent 20/20.
States: 'Unable to Load' + 'Try Again'; 'Nobody has reacted yet.'. Data: all pages (<= 40 x 50) of `GET
/forum/threads/:id/reactions` (unknown kinds map to like, api_forum_repository L243).
Poll voters: `showPollVotersSheet` L435-455 (title 'Votes', empty 'No votes yet.', caption = option label).

### 4.3 Action sheet (`showActionSheet`, `SheetAction`) L16-73

`SheetAction(label, icon, onTap, destructive, key)`. Sheet: handle, optional title (`ForumDesign.sheetHint`, padding
20,0,20,6), dense `ListTile`s: icon 20 (`AppColors.icon` 0xFF64748B, destructive `rose600` 0xFFE11D48), label
`ForumDesign.sheetRow`; tapping pops then calls. Home post menu (`_menu` L141-189, `_postMenu` L191-198, title =
post title): 'Open Discussion' (`Symbols.open_in_full`, key `menu-open`), 'Copy Link' (`Symbols.link`, `menu-copy`;
snackbar 'Link copied.'), 'Report' (`Symbols.flag`, `menu-report`, not own), 'Block <name>' (`Symbols.block`,
destructive, `menu-block`, not own). Reply menu (L206-222, title = author name) adds 'Delete Reply' (`Symbols.delete`,
destructive, `menu-delete`, own only); 'Open Discussion' pops the sheet then opens the thread at the reply.

### 4.4 Report sheet `showReportSheet` L77-230

Title 'Report This Discussion' / 'Report This Reply' (`ForumDesign.sheetTitle`); 'A moderator will review it. Select
the reason.'; `RadioGroup` reasons (keys `report-reason:<API>`): Spam, Abuse or Harassment, Off Topic, Undisclosed
Self-Promotion, Misleading or Incorrect, Something Else; note field (key `report-note`, max 1000, hint 'Additional
details for the moderator (Optional)'); error (key `report-error`); 'Send Report' `FilledButton` height 46 radius 12
(key `report-send`). Home then shows 'Thank you. A moderator will review it.'

### 4.5 Block (`lib/features/account/members/block_member.dart`)

`confirmBlock` L20-47 -> `confirm(title: 'Block <name>?', body: "You won't see each other's posts, replies or profiles,
and neither of you can message the other. Any follow or connection between you ends. <name> won't be told.", action:
'Block')` -> `POST /members/:id/block` (+ `FollowEvents` unfollow, `BlockEvents` blocked) -> snackbar '<name> is
blocked. You can unblock them in Settings.'. `confirmUnblock` L50-73. `confirm` dialog (forum_sheets L756-783):
`AlertDialog(white)`, title `AppText.postTitle` 16/1.3, body `AppText.small`, 'Cancel' (`confirm-cancel`), action in
rose600 (`confirm-yes`). Delete reply: 'Delete Your Reply?' / 'It will be removed from the discussion for everyone.' /
'Delete'.

### 4.6 Share / copy

`_share` L345-348: `SharePlus.instance.share(ShareParams(text: '<title>\n<link>', subject: title))` (system share
sheet; no "send to a connection"). Link = `AppConfig.sitePage('/community/<slug>')`: with a local `http` API the site
falls back to production `https://icr.org.in` (config L178-183), so shared/copied links point at production.
Save toast: 'Saved.' / 'Removed from saved discussions.' (L286-291).

### 4.7 The "post" entry (composer)

Header "+" -> `HomeScreen._compose` L244-254 -> `startDiscussion` (`forum/forum_flows.dart` L144-182) -> `openComposer`
(`new_thread_screen.dart` L27-56, `fullscreenDialog`) = `NewThreadScreen` ("Create a post" form of the website's
forum): title bar 'New Discussion' / 'New Poll' / 'Edit Discussion' with action 'Post' / 'Save' (L307-308); fields
Category (required), 'Sub-category (Optional)', 'Discussion Title' / 'Your Question' / 'Your Poll Question', 'Discussion
Details' (rich editor), 'Add Tags', a file. `ComposerMode { discussion, poll }`. Limits (`ForumLimits`,
forum_models L356-369): title 8-160, body 20000, tags 5 x 32, poll 2-4 options x 80, note 1000. Writes kind
DISCUSSION/QUESTION/ANNOUNCEMENT, never POST. After save: moderation != APPROVED -> snackbar 'Posted. A moderator will
review it before it is published.'; else opens the new thread's page; Home then `feed.refresh()`.

### 4.8 Repost (`lib/features/forum/repost.dart`)

`repostDiscussion` L36-93: bottom sheet (`showDragHandle`, white) with 'Repost with Your Thoughts' / 'Create a new post
with this one attached.' (`Icons.edit_outlined`, key `repost-thoughts`) and 'Repost' / 'Share this post to your feed
immediately.' (`Icons.repeat`, key `repost-instant`); rows padding h16 v12, icon 24 0x99000000, title plexSans 16 w600
0xE6000000, body plexSans 14 w400 0x99000000. With thoughts -> composer prefilled (title, quote, `repostOfId`). Instant
(only when the original has `categoryKey`; else falls back to the composer) -> `repository.create(ForumDraft(...))` ->
'Reposted to your feed.' / 'Reposted. A moderator will review it before it is published.' -> `onReposted` (feed
refresh). Used by Home `_repost` (L331-343) and Forums tab (forums_screen L368-377).

### 4.9 Home strings (exact)

Empty titles/bodies (home_screen L441-457, L530-542): searching 'No Discussions Match "<q>"' / 'Try different words,
or clear the search.'; tag 'No Discussions Tagged #<tag> Yet'; following 'No Posts from People You Follow Yet' /
'Follow members from their posts to see what they share here.'; unanswered 'No Unanswered Questions' / 'New questions
without replies will appear here.'; polls 'No Polls Yet' / 'Polls started by members will appear here.'; default 'No
Discussions Yet' / 'Select + at the top to start one.'. Error 'Unable to Load the Feed' + 'Try Again'. Footer 'No more
discussions.'. Header 'Search'.

## 5. Screens the feed opens

- **Thread page** `openThreadPage` (`forum/thread_screen.dart` L36-71; 620 lines): `MaterialPageRoute` >
  `ChangeNotifierProvider<ThreadController>(..start())` > `SitePlace('/community/<slug>')` > `ThreadScreen`. A
  "discussion" page: `TitleBar('Discussion', back, bell)`, `ThreadHeader` (`widgets/thread_header.dart` 577 lines:
  notices, chips, title `ForumDesign.threadTitle`, meta, author row, rich body `ForumRichText`, photos at 358/208
  radius 8 each opening `showImageViewer`, videos, attachment tile, `PollView(showLink: false)`, tag chips,
  reactions, `_ActionBar`), `ReplySection` (CommentTile rows, paging), `ReplyComposerBar` (`lockedReason`). Menu: Edit,
  Delete ('Delete This Discussion?'), Copy Link, 'Who Viewed', Report, Block. Returns `ThreadResult(post, deleted)`;
  Home `_openThread` (L257-275) then `feed.removePost` or `feed.adopt`. `ThreadController` (529 lines) listens to
  `BlockEvents`, reads `thread(slug)`, `POST /forum/threads/:id/view` once, replies pages of 100, `takesReplies` =
  moderator or (OPEN and APPROVED) (L96-102), `lockedReason` (L105-113). No `commentScope` handling.
- **Member profile**: `openMemberProfile(context, id)` (app_screens L269-270) -> `MemberProfileScreen`
  (`account/members/member_profile_screen.dart`, 577 lines): `GET /members/:idOrSlug`, Follow/Following
  (`POST|DELETE /members/:id/follow`), Message (`POST /messaging/conversations {participantIds:[id]}`), More -> Block.
  Its recent posts use its own `ForumPost` model (`account_models.dart` L827; `GET /forum/threads?authorId=&limit=5&
  sort=latest`), **not `PostCard`/`FeedPost`**. No Connect, no degree.
- **Photo viewer**: §3.6. **Video**: `openVideo(context, url)` (`media/video_player_screen.dart` L182-188, `video_player`).
- **Messaging launcher** (`messaging/messaging_launcher.dart`): header Messages -> `openInbox`; available for a
  LinkedIn "Send": `MessagingLauncher.withPerson(context, userId, {message})` (L89-90 -> `POST /messaging/conversations
  {participantIds, message?}`), `MessagingRepository.recipients(search)` (`GET /messaging/recipients?search=`, >= 2
  chars). Record cards have no `post` type (`messaging_models.dart` `RecordType`).
- **Network** (`lib/features/network/**`, follow-only, opened only through a `/network` link, app_screens L457-462;
  e.g. events sheet, jobs toolbar): `networkRoute` > `NetworkScreen` (`CommunityPage` titled 'Network'), tabs
  `NetworkTab`: 'Feed', 'People to Follow', 'Following', 'Followers'. Endpoints (`api_network_repository.dart`):
  `GET /auth/me`, `GET /members/me/feed?page&limit=20`, `GET /members/me/suggestions?limit=12` (bare list, `reason`
  text), `GET /members/me/following?page&limit=100` (<= 20 pages), `GET /members/:id/followers?page&limit=30`,
  `POST|DELETE /members/:id/follow` -> `{followers, following, viewerFollows}`, `GET /notifications/unread-count`.
  Model doc: "ICR has no connection requests" (`network_models.dart` L6-8). **No connections, invitations, degrees,
  PYMK, `/network/relations`, groups or rails anywhere in the app.** (Note, 15 Dec 2026: this follow-only package,
  `NetworkScreen` and `api_network_repository.dart` included, was retired; `/network` is now the My Network tab,
  `docs/network/NETWORK.md`. This map is left as it was on 1 Dec.)

## 6. API client, config, providers

- `ApiClient` (`core/api/api_client.dart`): Dio `baseUrl = AppConfig.apiBaseUrl`, connect 10 s, receive 20 s, headers
  `Accept: application/json`, **`Accept-Language: en`** (L27-32). Adds `Bearer` and refreshes first when the JWT expires
  within 30 s (L37-46, L85-96); on 401 refreshes once (single-flight `refresh()`, `POST /auth/refresh {refreshToken}`
  on a plain Dio) and retries (`extra['retried']`); a 401 on refresh clears tokens; `onSessionExpired` (set by
  `AuthController` L23).
- `ApiError` (`core/api/api_error.dart`): `message`, `statusCode`, `code` (from body `code` when a String),
  `isOffline`. Offline: "Can't reach ICR right now. Check your connection and try again."; list messages joined by
  `\n`; 429: "Too many requests. Wait a minute and try again."; fallback "Something went wrong (<status>). Try again." /
  "Something went wrong. Try again.". **Nothing in the feed reads `code`** (e.g. `FORUM.COMMENTS_OFF`).
- `AppConfig` (`core/config.dart`): `API_BASE_URL` dart-define; else release -> `<siteUrl>/api/v1`; debug Android ->
  `http://10.0.2.2:3001/api/v1` (the local portal on `feat/linkedin-pass`), else `http://localhost:3001/api/v1`.
  `siteFor(site, api)`: `SITE_URL`, else origin of an https API, else `https://icr.org.in`. `FEED_SOURCE` `live`
  (default) / `demo` -> `AppConfig.demo`/`demoFeed`. `absoluteUrl(path, apiBase)` turns `/uploads/..` into
  `<origin>/uploads/..`; `sitePage(path)`.
- Providers: §1.2. `FeedController.repository.forum` is the app-wide `ForumRepository`, read by `ForumsController`
  (app.dart L212), notification openers (`app_notifications.dart` L330), deep links (`app_records.dart` L134),
  search (`app_search.dart` L136, L165), workspaces (`app_workspaces.dart` L87 re-provides `FeedController`), and
  `_composePost` (app.dart L162). Search's `DiscussionsSource` (`search/repository_sources.dart` L303-336) calls
  `FeedRepository.load(FeedFilter.all, page, search)`.

## 7. Tests

### 7.1 Files that cover Home / feed / card / comments / reactors / viewer / repost

| File (lines) | What it asserts |
|---|---|
| `test/feed_test.dart` (748) | ApiFeedRepository mapping (author, topic label not hashtag, tags with '#', reactions 17 and kinds order, comments, shares null, saved, showFollow, `sort=newest`); chip -> sort mapping (`top`, `unanswered`, search trimmed); Polls/Following client filters (limit 100, hasMore false); API refusal sentence; controller rollback of a refused like; empty stack after unlike; tag chip toggle (demo); demo opens first post (moreReplies 8); poll percents [28,14,46,12]; `timeAgo`; "+N replies" rules; reply target rule; detail page parsing (plain text, photo + caption rules, videos after photos); prefetch only first cards; refresh keeps replies; restamp viewer; late answers ignored; delete reply; lead thread once; following > 100 paging; topic tints; links |
| `test/feed_screen_test.dart` (1099) | Every control on the real `HomeScreen` over `OfflineFeed(repositoryOn(FakeForum))`: header keys (`home-avatar`, `home-bell` + red dot = unread 3, `home-compose` opens `NewThreadScreen` 'New Discussion', no `home-composer`/'Start a post' card, `home-search` is a button, `home-messages`); "…more" expands in place; words open `ThreadScreen`; reposts drawn with original (`quoted:<slug>`, 2 PollViews, link line hidden), repost sheet strings, instant repost POST body (title 'Repost: …', topicCategory, tags, 'Reposted to your feed.', pending text, refusal text); chips (`Trending Discussions` -> top, Unanswered, Polls limit 100, Following, All Feed 6 posts; 'No Posts from People You Follow Yet'); topic chips ['AMC','HVAC','PropTech','SmartBMS'], no person tags, '#HVAC' toggle, 'No Discussions Tagged #ESG Yet'; card counts beside glyphs (`like:iot` '184', `comments:iot` '12', no repost number, no 'views'); detail read once (`GET /forum/threads/slug-iot` x1), caption 'BIM Feasibility Lab', 5 photos -> 4 tiles + '+1'; photo -> `PostPhotoViewer` 'Photo 2 of 5', viewer like/comments/menu; like/unlike + own post likeable; voters sheet 'Votes'; API sentence for non-voter; bookmark + refusal 'Saving is paused.'; Follow; share text/subject; three dots 'Copy Link' -> 'Link copied.', 'Open Discussion'; comments sheet (`comments:<id>`, 'Most Relevant', 'Add a comment...'); lead replies prefetched; polls ('Archibus (Your vote)', '46%', '190 votes • Open', '• Closed', `view-discussion`); replies (bodyHtml escaping, `parentId`, 'Reply to Arvind Swamy...', 'Replying to Arvind Swamy', refusal kept, reply like counts, sort switch, reply menu Copy Link `#reply-r1`, Delete flow); pull to refresh re-reads list, bell and details; paging (page 2, 25 posts, 'No more discussions.'); no 'SPONSORED PARTNER'; 'Unable to Load the Feed'/'Try Again'; empty chip texts; inside `AppShell` the avatar opens the drawer ('MY ACTIVITY', 'Nikhil Majjagi') |
| `test/forum_home_test.dart` (233) | card title opens thread page; page state adopted; reply count change; deleted thread leaves feed; `reactions:iot` opens reactors (`reactors-tab:all`); long-press `like:iot` + `reaction:CELEBRATE` -> POST `{value:1, reaction:'CELEBRATE'}` and `ReactionBadge` celebrate on the button; report flow (`menu-report`, `report-reason:ABUSE`, body `{threadId, reason}`); own post has no Report; `author:photo` opens member; bell callback |
| `test/home_tags_test.dart` (237) | person tags (`#@…`) open the profile / company; plain tag does nothing on Home |
| `test/feed_post_links_test.dart` (158) | URLs in post words/titles/polls are links (ICR in app, others in browser), never cut mid-URL, mentions beside links |
| `test/comments_sheet_height_test.dart` (107) | sheet low when empty, grows, stops at 94 %, scrim tap closes (390x844 @1x) |
| `test/forum_reactors_sheet_test.dart` (120) | 'All 5' tab, per-kind tabs only for given kinds, filtering; opens at 0.75 height, last row clear of nav bar |
| `test/post_photo_viewer_test.dart` (396) | card grid: 2 side by side; 3 = large + two stacked; 4 = tall + three; >4 = four tiles, last '+N'; photo opens at index; video tile plays; no viewer when not wired; viewer: dark page, dots, swipe bounds, side actions with counts (none at 0), long-press Like, own reaction badge follows the post, author/Follow/Send, words cut at 2 lines + sheet, long text scrolls, back, post gone keeps last |
| `test/repost_quote_test.dart` (34) | `RepostQuote.of` parsing |
| `test/member_blocking_test.dart` (134) | 'the feed' group: blocked member's replies removed (answers move up) and posts leave `FeedController` at once |
| `test/profile_photo_test.dart` (339) | Home header shows a new photo at once / initials when removed; `SessionViewer` reasoning |
| `test/scroll_hiding_bar_test.dart`, `test/bottom_nav_spacing_test.dart` | bar hide/show thresholds; nav spacing, glyph centring, outline->filled |
| Goldens `test/golden/feed_golden_test.dart` | 'home (demo content) at 390 x 1996' (780x3992 @2x) -> `goldens/feed_home_demo.png` (+ `build/screens/home_demo.png`); 'comments … at 360 x 520' (1080x1560 @3x) -> `goldens/feed_comments.png` |
| `test/golden/screens_golden_test.dart` | home again -> `goldens/home_demo.png` (390x1996 @2x); 'discover sheet over home at 390 x 767' (780x1534); profile drawer 307x760 and 307x874; bottom nav 390 wide; sign in |
| `test/golden/post_photos_golden_test.dart` | cards with 3/4/6 photos at 390 wide (780x1400 @2x) -> `post_photos_card_{3,4,6}.png`; viewer and text sheet at 390x844 (780x1688 @2x) |
| `test/golden/forum_golden_test.dart` | thread page 390x1500 @2x (`forum_thread.png`) |
| Live `test/live/feed_live_test.dart` (734) | against `http://localhost:3001/api/v1` seeded by `tool/seed/home.ts`: chips/search/tag, bell count, like kept and undone, a refused like on Bharat's own moderator-pending discussion ('You cannot vote on your own discussion.' - note the widget test says the API now allows liking one's own post; unverified which is current), bookmark, poll vote moved back, reply sent/liked/deleted on the sandbox thread, pull to refresh, links, uploads served, and a screen render (`build/screens/home_live.png`) |
| Also depend on feed types | `forums_tab_test`, `forum_thread_test`, `forum_test` (`withReaction`), `forum_demo_test`, `mentions_screens_test`, `mentions_test`, `notifications_forum_test` (L220) / `notification_openers_test` (L119, L242, L389) / `team_support_wiring_test` (L151) provide `FeedController(DemoFeedRepository())`; `search_sources_test` (`feed: DemoFeedRepository()`); `learning_hub_test` (HomeHeader); events/learning/mentorship tests use `DemoFeedRepository.me`; live `role_buyer_community.dart`, `role_staff_support.dart`, `search_live_test.dart` |

### 7.2 Helpers

- `test/helpers/feed_fixtures.dart` (422): `SignedIn` tokens, `FakeForum` (`HttpClientAdapter` answering `'METHOD
  /path'` from a table; `calls`, `to(method, path)`; handler may return `(status, body)`), `clientOn`, `repositoryOn(api,
  viewerId: 'me')`, JSON builders `member`, `threadCard`, `pollJson`, `replyJson`, `page`, single clock `fixtureNow`,
  and `FeedWorld` (6 threads: iot, photo, poll, audit, mine, unanswered; replies; details; following ['u-followed'];
  unread 3; `routes()` for every route Home calls). Only `/forum/threads` routes - no `/timeline`.
- `test/helpers/offline_feed.dart` (134): `OfflineFeed(inner, assets:)` maps network picture file names to bundled
  `assets/images/demo/*`; it **rebuilds `FeedPost` and `FeedReply` field by field** (L25-78; reply copy drops
  attachment/edited/bodyHtml; detail copy drops videos) - every new model field must be added there or it vanishes in
  widget tests.
- `test/helpers/account_harness.dart`: `MemoryTokenStore`, `ApiCall`, `ApiReply(.refusal(status, message, code:))`,
  `FakeApi` (table adapter, records calls), `userJson`, `sessionJson`, `AccountHarness`, `usePhone(tester, 390x844)`.
- `test/live/live.dart`: `liveBaseUrl = http://localhost:3001/api/v1`, personas `bharat` (buyer@icr.dev / Buyer@123,
  the emulator's user) and `pooja` (professional@icr.test / Test@12345), `liveApiReachable()` (waits out 429s), shared
  signed-in clients, throttling interceptor. Live tests skip when the API is down; tag `live` (`dart_test.yaml` tags
  `golden`, `live`).
- `test/helpers/fonts.dart` `loadAppFonts()` loads every family in `FontManifest.json` (Roboto cuts, Playfair, icon
  fonts); every widget/golden test calls it in `setUpAll`. `test/flutter_test_config.dart`: with `LAYOUT_AUDIT=1`
  writes clipped-text/crooked-row findings to `build/layout_audit/<file>.txt`; no custom golden comparator (exact match).

### 7.3 Commands (from README and file headers; run in `E:/ICR/icr-mobile`)

- One file: `flutter test test/feed_screen_test.dart`
- Everything but live: `flutter test --exclude-tags live`; only live: `flutter test --tags live`
- Update one golden: `flutter test --update-goldens --tags golden test/golden/feed_golden_test.dart` (header L23); photos:
  `flutter test --update-goldens --tags golden test/golden/post_photos_golden_test.dart`
- Live Home: `flutter test test/live/feed_live_test.dart` (needs the local API and `tool/seed/home.ts`, run via
  `powershell -File tool\seed\run.ps1` or `npx ts-node` from `irc-portal/backend`, see `tool/seed/README.md`)
- Analyze/format: `flutter analyze`, `dart format lib test` (120 columns).
- Golden note: `test/golden/failures/` holds **280 tracked PNGs**, plus untracked ones for `post_photos_card_{3,4,6}`,
  `messaging_thread`, `profile_drawer_companies`, `profile_menu` (13-16 Nov). Goldens are exact-pixel and
  platform-sensitive; whether the feed goldens pass on this Windows machine today was not verified.

## 8. Conventions and gotchas

1. Lints: `include: package:flutter_lints/flutter.yaml` only; formatter `page_width: 120`; analyzer excludes build,
   android, ios, web. Code uses Dart 3.8+ null-aware elements (`?replies`, `'tag': ?tag`, `[?kind, ...]`), wildcard
   `_` params, `RadioGroup` (recent Flutter).
2. Fonts: only Roboto (static Regular 400 / Medium 500 / SemiBold 600 / Bold 700, cut from Android's variable font)
   and Playfair Display SemiBold are declared in `pubspec.yaml`; `WorkSans-*.ttf` and `IBMPlexSans-*.ttf` sit in
   `assets/fonts` but are not declared (unused). `AppText` names "workSans"/"plexSans" are Roboto aliases.
3. `AppText.sp` snapping (12->13, 13->14, 15->16, 17->18; line height ratio 1.2-1.4). Use `roboto()`/`HomeType` (no
   snapping) for exact LinkedIn sizes.
4. Icons: `IcrBottomNav` comment (L39-42): `material_symbols_icons` glyphs drew as nothing in an Android release build
   (icon-font tree shaking). Home still uses `Symbols.*` in its menus/notices (`open_in_full`, `link`, `flag`, `block`,
   `delete`, `cloud_off`, `forum`) and `ReplyBox` (section look) `Symbols.send`. `ios/Flutter/flutter_export_environment.sh`
   has `TREE_SHAKE_ICONS=false` (generated). Prefer `Icons.*`, `LucideIcons.*`, CustomPaint or SVG (`flutter_svg`).
5. Keys tests rely on: card `ValueKey(post.id)` (`_ReadOnShow`), `home-avatar|search|compose|messages|bell`,
   `home-composer` (must stay absent), `author:|follow:|save:|more:|like:|my-reaction:|comments:|repost:|share:|
   reactions:<id>`, `open:<id>`, `open:<id>-body`, `tag:<tag>`, `post-photo:<id>:<i>`, `post-video:<url>`,
   `quoted:<slug>`, `post-body-more|open`, `poll-option:<id>`, `poll-radio:<id>`, `poll-voters`, `view-discussion`,
   `menu-open|copy|report|block|delete`, `comments-scrim|sheet|empty|list|sort`, `comment:<id>`, `reply-follow:|
   reply-more:|reply-like:|reply-reply:<id>`, `reply-input|send|target|target-clear|error`, `reaction:<API>`,
   `reactors-tab:<kind|all>`, `reactors-list`, `report-reason:<API>|note|error|send`, `repost-thoughts|instant`,
   `confirm-cancel|yes`, `viewer-*`, `post-text-*`, `forum-card:<id>` (Forums tab), `saathi-launcher`.
6. Design history comments (owner calls with dates) are inline everywhere; e.g. no sponsored card (6 Nov), comments
   in a sheet never in the card (13 Nov), photos as LinkedIn (14 Nov), newest first not pinned (30 Oct), light only.
7. `FeedController` and `ThreadController`/`ForumsController` guard `notifyListeners` after dispose and use a
   generation counter for stale reads.
8. Debug builds talk to the local API (`10.0.2.2:3001`) on the emulator; dev.icr.org.in runs portal **main** (has `GET
   /timeline` but not the LinkedIn-pass fields: `commentScope`, `original`, `myRepostId`, `postHtml` changes, LOVE/FUNNY,
   `followedBy`, `reaction` in the reason, `/network/relations`, mutes...). Code must tolerate absent fields.
9. Every API sentence arrives in English because `Accept-Language: en` is hard-coded.
10. `docs/screens/home.md` / `docs/DESIGN_REPLICATION.md` describe an older Home; `docs/LINKEDIN_PASS_API_FOLLOWUPS.md`
    is current.

## 9. What must change to put LinkedIn's Home on `GET /timeline`

API side (for reference; another researcher owns the details): portal `backend/src/modules/timeline/timeline.controller.ts`
`GET /timeline` (`TimelineQueryDto`), `GET /timeline/public`, `/updates`, `/profile`, `/hashtags`, `POST
/timeline/signals`, `POST /timeline/hides` + `DELETE /timeline/hides/:threadId`, `POST /timeline/mutes` + `DELETE
/timeline/mutes/:authorId`; `/timeline/rails` (rails/); page = `TimelinePageDto` (`Paginated<TimelineItemDto>` +
`asOf`), item = `ForumThreadCardDto` + `timeline: TimelineReasonDto {source, actor?, action?, topic?, group?,
inGroup?, degree?, mutualCount?, reaction?, followedBy?}` (`packages/shared/src/timeline.ts` L130-159).

### 9.1 Touch points (files / classes)

1. `lib/app.dart` L203-207 (provider) and L211-214: whatever replaces/extends `FeedController` must still expose
   `.repository.forum`, `.unread`, `.refresh()` (or every reader in §6 must change: `app_notifications.dart` L330,
   `app_records.dart` L134, `app_search.dart` L136/L165, `app_workspaces.dart` L87, `forums_screen.dart` L91,
   `_composePost` L161-174).
2. `feed_repository.dart`: `load(FeedFilter, page, search, tag)` has no `sort` (top/recent), `asOf`, or reason. Search's
   `DiscussionsSource` uses `load(FeedFilter.all, search:)` - keep a forum-search path or move search to
   `ForumRepository.threads`.
3. `api_feed_repository.dart` `load`: replace `/forum/threads` + following filter + client newest-sort (L71-85 would
   destroy ranking) with `GET /timeline?sort=&page=&limit=&asOf=`; drop the per-card detail read for POST kinds
   (cards carry `postHtml`, `images`, `videos`, `imageAlts`, `file`); keep `following` only if Follow buttons still need it.
4. `demo_feed_repository.dart` + `forum/demo_forum_content.dart`: timeline-shaped demo data (the `home_demo` /
   `feed_home_demo` / `discover_sheet` goldens draw it).
5. `feed_models.dart`: add LinkedIn data - kind POST/CELEBRATION, post words (HTML/paragraphs) without title,
   `TimelineReason` (source, actor, action, reaction, degree, mutualCount, followedBy, topic, group), author degree /
   company, audience, commentScope/commentsOff, repostOf / original / myRepostId / repostCount / repostGone, group,
   impressions, imageAlts, file, article, achievement, latestReply; `ReactionKind` + LOVE, FUNNY, LinkedIn order,
   SUSTAINABLE read as like and removed from the picker; `FeedPoll` question/closesAt/closed/myOptionIds/allowMultiple/
   resultsHidden; `FeedReply` editedAt/hiddenByMe. Update `copyWith`s and `OfflineFeed`.
6. `forum_json.dart`: map all of the above (shared with `ApiForumRepository`, so the Forums tab and thread page change
   too).
7. `feed_controller.dart`: remove chips/topics/tag machinery or keep for Forums; Top/Recent; `asOf` paging; hide (X +
   Undo), mute ("Hide posts by"), not interested, report-and-collapse; dwell/seen signals; instant repost + undo;
   no client reordering; drop `ensureDetail`/`prefetchedCards` for posts; fix the missing `videos` merge if kept;
   consider listening to `FollowEvents`.
8. `home_screen.dart`: remove the chips card (L373-391); in-feed rows (Recommended for you, People you may know with
   Connect, rails); context line above posts; LinkedIn menus; footer/end states; new strings.
9. `widgets/home_header.dart`: LinkedIn bar (avatar, Search, "+", messaging; LinkedIn has no bell there). Shared by
   Learning hub and Mentorship - change via a variant or accept the change there.
10. `widgets/post_card.dart` (shared by the Forums tab `forums_screen.dart` L352 and indirectly the thread page via
    `ReactionBadge`/`reactionIcon`): header ("• 3rd+", verified/LinkedIn badge, "Follow"/"Connect" placement, age as
    `compactAge` "1d" + audience globe, "…" + X, no bookmark), body (`postHtml`, no title for POST, "… more"), media
    grid (LinkedIn's layouts; current 3/4/5+ layouts are encoded in tests), document strip, article embed, repost box /
    "<name> reposted this", footer (six reactions), reaction picker (`forum_sheets.dart` L686-753, five 44 dp badges).
11. `widgets/comments_sheet.dart` / `comment_widgets.dart`: commentScope gate ("Only connections can comment on this
    post. You can still react or share it."), server `?sort=relevant|recent`, editedAt, hide comment, LinkedIn comment
    menu, degree tags; handle 403 `code` `FORUM.COMMENTS_OFF` / `FORUM.COMMENTS_CONNECTIONS` (ApiError already has `code`).
12. `forum/repost.dart` + `repost_quote.dart`: LinkedIn instant repost (`POST /forum/threads {kind:'POST', repostOfId,
    bodyHtml:''}`) and Undo (`DELETE /forum/threads/:myRepostId`); repost only when `audience` ANYONE and not a private
    group (privacy, per the followups doc); keep parsing old text-quote reposts.
13. Post box: the app has no LinkedIn post composer (kind POST, no title/category, audience, comment control, media
    editor, poll, document, schedule); `NewThreadScreen` always needs a category and a title.
14. Send: replace `SharePlus` with LinkedIn's "Send" (connections list + `POST /messaging/conversations`), keep share.
15. Network data: degrees, Connect, PYMK need `/network/*` (none in the app today).
16. Tests/fixtures: `FeedWorld` routes, `OfflineFeed`, and new goldens at LinkedIn's frame (411.43 dp wide if compared
    1:1 with the emulator captures).

### 9.2 Risks

- Breaks (by assertion): `feed_screen_test` (chips, strings, repost texts, `/forum/threads` routes, detail-read counts,
  menus, keys), `feed_test` (mapping/sorts/topics/prefetch/lead thread), `forum_home_test` ("five reactions",
  `reaction:CELEBRATE` flow, report), `home_tags_test`, `feed_post_links_test`, `comments_sheet_height_test`,
  `post_photo_viewer_test` + `post_photos_golden_test` (grid layouts), `feed_golden_test` + `screens_golden_test`
  (`feed_home_demo.png`, `home_demo.png`, `discover_sheet.png`), `member_blocking_test` (feed group), `profile_photo_test`
  and `learning_hub_test` (HomeHeader), tests that provide `FeedController(DemoFeedRepository())` (notifications,
  openers, team wiring, search sources), live `feed_live_test`/`role_buyer_community`/`role_staff_support`/`search_live_test`.
- Shared UI: `PostCard`, `FeedChip`, `ComposerBar`, `ReactionBadge`, `reactionIcon`, `PollView`, `ClampedText` are used
  by the Forums tab and the thread page; `HomeLook`/`HomeType`/`roboto()` by the notifications screen; `HomeHeader` by
  Learning and Mentorship. Member profile is NOT affected (own `ForumPost` model).
- Rate limit 120/min/IP: per-card detail reads, followingIds (up to 5 pages), reactors (up to 40 pages), plus
  relations/rails/signals could trip 429 on the local API.
- Server variance: local API (feat/linkedin-pass) vs dev.icr.org.in (portal main) field sets.
- `kind` POST cards have no category: today's instant repost falls back to the composer, and the composer would file a
  DISCUSSION.
- Exact-pixel goldens are platform-sensitive; failure images are git-tracked.
