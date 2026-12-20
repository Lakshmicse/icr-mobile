# ICR app: the code a Groups feature reuses or must hook into (read-only map, 3 Dec 2026)

> Superseded (3 Dec 2026, `research_gaps.md` §1): there are 66 fixtures, not 45; there is no dev/local "LP/main
> split" for the groups routes; a post card's `group` never carries `logoUrl`, so the app's "not sent yet" comment is
> right; Roboto Medium (500) is bundled. `GROUPS.md` is the contract.


Researcher slice for the Groups feature (owner, Dec 2026: "Assess the LinkedIn groups in the mobile and with the web api
do the groups implementation"). Look and behaviour = LinkedIn Android 4.1.1276; data and functions = the ICR website's
groups (`irc-portal` `backend/src/modules/groups`, `frontend/src/components/groups`). This file maps only the **app's own
code** (`E:/ICR/icr-mobile` `lib/**`, `test/**`) and the owner rules that bind a new screen. Its siblings in this folder
cover the API (`api_contract.md`), the website (`web_behaviour.md`) and LinkedIn's measurements. Nothing in either repo
was edited; no branch switched, no build, no test run. Line numbers are 1-based `path:line` against the snapshot in §0.

## 0. Snapshot facts

- Repo `E:/ICR/icr-mobile`, branch **`feat/linkedin-groups`** (cut from `feat/linkedin-home`), HEAD `1ae1dd5` "Build 43:
  version 1.0.0+43 (dev)" (2 Dec 2026 17:43), on top of `e6821a8` "Home is LinkedIn's timeline, on the website's
  /timeline APIs" and `d8ffb94` (the Home contract docs). `pubspec.yaml:5` `version: 1.0.0+43`; `environment: sdk:
  ^3.11.1` (`pubspec.yaml:8`). Toolchain per `docs/timeline/app_feed_map_2026-12-01.md` §0: Flutter 3.41.4, Dart 3.11.1.
- Working tree at the time of reading: `pubspec.lock` modified (8 lines), `test/golden/failures/*.png` modified/deleted/
  untracked (tracked failure images churn on every golden run; never stage them), and two **untracked folders written
  today by sibling researchers of this workflow**: `docs/groups/` (`api_contract.md`, `web_behaviour.md`, this file) and
  `test/fixtures/groups/*.json` (45 real API answers captured 10:46-10:47: `group-*.json` per viewer state,
  `groups-directory-*.json`, `groups-mine*.json`, `members*.json`, `members-facets*.json`, `glance-*.json`,
  `suggestions*.json`, `invitations.json`). Builders should read those, not re-capture.
- **The app has no group screen, no group list, no group repository and no `/groups/<slug>` route.** What exists is
  the Home timeline's "Groups you may like" module (join / leave from a suggestion) and the post card's
  ` • in <group>` place line; both hand the group itself to the website (in-app web view). Details in §1.
- Name space already taken by things that are **not** member groups (full list in §8.3): `MemberGroup` (a chapter or
  council chip on a profile), `GroupStatus`/`SearchGroup` (search result sections), `learning_assess/group_screen.dart`
  /`group_controller.dart`/`open_group.dart`/`widgets/group_card.dart` (an assessment programme or mock subject = a
  "paper group"), `mentorship_my/group_sessions_screen.dart`/`group_session_controller.dart` and
  `mentor_desk/offerings/group_form.dart` (mentoring group sessions), `MessagingLauncher.forGroupSession`, the
  `/mentorship/groups/<id>` route and the `mentorship.groupSession` notification kind.

## 1. What exists for groups today

### 1.1 The Home module "Groups you may like" (`lib/features/timeline/modules/groups_module.dart`, 211 lines)

| Piece | Where | What it does |
|---|---|---|
| `GroupsModule` | `groups_module.dart:17-35` | Reads `TimelineController.groups` with `context.select` (L25); draws nothing when empty (L26); `ModuleCard(kind: 'groups', title: 'Groups you may like', onShowAll: → TimelineNav.openPath(directoryPath), rows: GroupRow…)` (L28-33). |
| `GroupsModule.directoryPath` | `groups_module.dart:21` | `'/groups?tab=discover'` - "Show all" and the title row open the website's directory (today: in-app web view, §1.11). |
| `GroupRow` | `groups_module.dart:37-69` | One `ModuleRow` (key `module-row:groups:<id>` L56): logo `ModulePicture(radius: LiLook.logoRadius)` (4 dp, L59), name `LiType.moduleName` (L61), `"<membersLine> • <typeLine>"` `LiType.moduleDescription` (L54, L62), reason `LiReasonLine` (L63), Join pill centred on the logo (`PillPlacement.centred`, L65-66). Row tap → `TimelineNav.openPath(group.sitePath)` = `/groups/<slug>` (L58). Semantics `"<name>, <facts>"` (L57). |
| `GroupRow.reasonGlyph` | `groups_module.dart:46-50` | connections → `LiGlyph.connections`; popular/unknown → `LiGlyph.trending`; topic → none. |
| `JoinPill` | `groups_module.dart:74-135` | Key `module-action:groups:<id>` (L109). State none → blue `LiPill('Join')`, semantics "Join <name> group" (L111-116); requested → grey pill "Requested" + `LiGlyph.clock` (L117-124); joined → grey "Joined" + `LiGlyph.check` (L125-132). `_join` (L80-89): when `joinApproval == admin` asks `askToJoinNote` first (cancel = nothing sent), then `controller.joinGroup(group, note:)`, error → `showMessage` snackbar. `_leave` (L91-105): `confirm()` dialog - requested: "Withdraw your request?" / "The group's managers will no longer see your request to join <name>." / "Withdraw"; joined: "Leave <name>?" / "You will no longer see its posts or take part in it." / "Leave" - then `controller.leaveGroup`. |
| `askToJoinNote` + `_AskToJoinDialog` | `groups_module.dart:139-211` | Material `AlertDialog` (white): title "Ask to join <name>" `LiType.sendTitle`; body "This group's managers decide who joins. You can tell them a little about yourself."; `TextField` key `group-join-note`, `maxLength` 300 (`_maxNote` L159, "GROUP_LIMITS … 300"), 2-4 lines, **`OutlineInputBorder`** (L192: a border, against the owner's no-border rule, §5), hint "A note for the managers (optional)"; buttons `group-join-cancel` "Cancel", `group-join-send` "Send request" (returns the trimmed note, `''` for none). Public and reusable as is. |

Mounted through `TimelineModule` (`modules/timeline_module.dart:18-22`, `TimelineModuleKind.groups => const
GroupsModule()`), which `TimelineScreen` builds for each `TimelineModuleEntry` (`timeline_screen.dart:384`). The row
sits after the 7th post (`timelineModuleSlots` `6: TimelineModuleKind.groups`, `timeline_controller.dart:27-34`).

### 1.2 Group data on the timeline (`lib/features/timeline/data/timeline_models.dart`, 889 lines)

- `TimelineSource.group` (L24; `'GROUP'` L39) and `TimelineReason.group` / `inGroup` (L63-64, L84-88: "the group's,
  chapter's or council's name"; `inGroup` true when the post was written to that group). `contextLine` returns **null
  for `group`** (L123): no line above a group post on Home (web parity: own, connection, following, group and
  colleague posts have none).
- `SuggestionSignal.group` (L386, L392) - a person suggested because they share a group; `PersonSuggestion.reasonLine`
  words it `Also in <name>` / "In a group you belong to" (L472).
- **Groups you may like block (L495-589):**
  - `enum GroupJoinApproval { anyone, criteria, admin }` (L499) - `GroupCardDto.joinApproval` (LinkedIn pass).
  - `enum GroupSignal { connections, topic, popular, unknown }` (L502).
  - `enum GroupJoinState { none, requested, joined }` (L505) - **no `invited`, `blocked`, `owner`/`manager` state**.
  - `enum GroupJoinOutcome { joined, requested }` (L508).
  - `class GroupSuggestion` (L511-589): `id, slug, name, description?, logo?, cover? (FeedPicture), isPrivate,
    memberCount, location?, joinApproval (default anyone), signal (default popular), reasonCount?, reasonName?, state`.
    Getters: `sitePath` `/groups/<slug>` (L549), `typeLine` "Public group" / "Private group" (L552), `membersLine`
    "1 member" / "1,204 members" via `groupedNumber` (L555), `reasonLine` (L559-571): connections → "1 of your
    connections is a member" / "<n> of your connections are members", topic → "About <topic>, which you follow" / "On
    a topic you follow", popular/unknown → "Popular on ICR". `copyWith({state})` only (L573-588).
  - This is the **only group model in the app**. It is a card of the directory, not a group page (no `viewer`, no
    roles, no rules, no `listed`, no `postApproval`, no industries, no `activity`, no counts beyond members).
- `PostDraft` (L677-801): **no `groupId` / place field**; `toCreateJson` (L742-773) sends `kind, bodyHtml, tags,
  imageIds, imageAlts (LP), uploadId/fileName/fileSize, audience, commentScope (LP), commentsOff, scheduledFor (LP),
  pollQuestion (LP)/pollOptions/pollClosesAt, repostOfId, topicCategory/topicSubcategory`. A post to a group needs a
  new field here (the website sends `groupId`; see the API researcher's doc for the exact name and the LP/main split).
- `postUrl(post, {replyId, medium})` (L178-184): `/community/<slug>` share links (the group page has no equivalent).
- `groupedNumber(n)` "1,204" (L885-889) - reuse for member counts.

### 1.3 Group data on a post (`lib/features/feed/feed_models.dart`, `lib/features/feed/forum_json.dart`)

- `enum FeedGroupKind { group, chapter, council }` (`feed_models.dart:556`) and `class FeedGroupRef` (L558-585):
  `id, slug, name, kind (default group), isPrivate, logo (FeedPicture?)`; `sitePath` `/groups/<slug>` |
  `/chapters/<slug>` | `/councils/<slug>` (L580-584). The doc comment on `logo` (L576) says "not sent yet"; the
  portal declares `logoUrl` "where the sender has it" (`packages/shared/src/dto.ts:4759`) and the parser reads it.
- `FeedPost.group` (L867-868, "` • in <group>` beside the time"), `pending` (L870-871, moderator review),
  `heldForGroup` (L873-874, "the reader's own post, waiting for its group's managers"), `pinned` (L830, the forum's
  site-wide pin). `repostable` (L897-900) = `audience == anyone && group?.isPrivate != true && !pending &&
  !heldForGroup`.
- `FeedPost.copyWith` (L924-1018) **cannot change** `group` (L1013 passes it through), `pending` (L1014),
  `heldForGroup` (L1015) or `pinned` (L996). A group feed that pins/unpins a post or releases a held one needs these
  added (and `OfflinePictures.post`'s field-by-field copy in `test/helpers/offline_feed.dart`, §4.1).
- `ForumJson.post` (`forum_json.dart:23-85`): `pinned: row['pinned']` (L65), `group: _group(row['group'])` (L79),
  `pending: moderation == 'PENDING'` (L80), `heldForGroup: row['heldForGroup']` (L81). `_group` (L273-288) reads `id,
  slug, name, kind ('CHAPTER'|'COUNCIL'|else group), private, logoUrl`. **Not read:** the card's top-level
  `groupPinned: true` (portal `backend/src/modules/forum/forum.mappers.ts:288`, sent only for a member-group post
  whose `groupPinnedAt` is set) and `group.authorIsAdmin` (`dto.ts:4757-4758`, set "in the group's own list"; added in
  `forum-threads.service.ts:258`). Both drive LinkedIn's "Pinned by admin" and "★ Admin" in a group's feed.
- `ForumJson.reason` (L164-184) reads `group` and `inGroup` into `TimelineReason` (L179-180).

### 1.4 Group calls (`lib/features/timeline/data/`)

| Call | Abstract | Live (`api_timeline_repository.dart`) | Demo (`demo_timeline_repository.dart`) |
|---|---|---|---|
| Groups you may like | `timeline_repository.dart:77-78` `groupSuggestions({limit = 3})` | L274-281: `GET /groups/suggestions?limit=` (bare list, `_getList`); rows without string `id`/`slug` dropped. `_group(json)` L283-316: `logoUrl`/`coverUrl` via `ForumJson.picture`; `visibility == 'PRIVATE'` → `isPrivate`; `joinApproval` 'ADMIN'/'CRITERIA', **absent (portal `main`) → admin for a private group, anyone for a public one** (L295-301); `reason.signal` 'CONNECTIONS'/'TOPIC'/'POPULAR' (L302-307), `reason.count`, `reason.name`; `viewerStatus` 'ACTIVE' → joined, 'REQUESTED' → requested (L310-314). | L369-400: three fixed suggestions (Chiller Plant Operators 1,204 members / 3 connections; Net-Zero Buildings private, admin approval, topic ESG; Workplace Experience 1 member) with bundled council covers as logos. |
| Join | L80-81 `joinGroup(slug, {note})` | L318-325: `POST /groups/<encoded slug>/join` body `{note}` only when non-blank; answer `outcome == 'REQUESTED'` → requested, else joined. | L402-404: `net-zero-buildings` → requested, else joined. |
| Leave / withdraw | L83-84 `leaveGroup(slug)` | L327-328: `POST /groups/<slug>/leave` (no body). | L406-407: no-op. |

- `TimelineRepository.forum` doc (`timeline_repository.dart:16-18`) says the post box's "uploads, mentions **and
  groups**" come from the forum; no group call exists on `ForumRepository` (§1.8) - the word is aspirational.
- Transport helpers `_get`/`_getList`/`_send` (`api_timeline_repository.dart:569-598`) wrap every error in `ApiError`.
- Demo posts in a group: `FeedGroupRef(id: 'demo-pune', slug: 'pune-site-heads', name: 'Pune Site Heads')`
  (`demo_timeline_repository.dart:865`) on the open poll `demo-poll-open` with reason `TimelineSource.group, group:
  'Pune Site Heads', inGroup: true` (L1043-1049); a person suggested for the group "Pune Site Heads" (L348).
- Fixtures: `test/fixtures/timeline/groups-suggestions.json` (real `GET /groups/suggestions` answer, used by
  `timeline_data_test.dart`).

### 1.5 The controller (`lib/features/timeline/timeline_controller.dart`, 1,884 lines)

- `TimelineModuleKind.groups` (L21), slot 6 (L31), `TimelineModuleEntry` note "people and groups … the controller holds
  itself" (L56-58), `groupsLimit = 3` (L228-229), `_groups` (L292), getter `groups` (L372-373), `_moduleEntry` draws
  the module only when `_groups` is non-empty (L406), `_loadModules` reads `groupSuggestions(limit: groupsLimit)`
  quietly with each page 1 (L551-561, groups L554 and L559).
- `joinGroup(GroupSuggestion group, {note})` (L1407-1423): optimistic `requested` when `joinApproval == admin`, else
  `joined` (L1410-1411); the API's outcome settles it (L1414-1417); a refusal restores the old state and answers
  `ApiError.from(e).message` (L1419-1422).
- `leaveGroup(GroupSuggestion group)` (L1425-1436): optimistic `none`, restores on failure.
- `_setGroupState(id, state)` (L1438-1441): replaces the suggestion in `_groups` and notifies. **Only the module's
  three suggestions are patched**; nothing else in the app knows the reader joined (no `GroupEvents` bus like
  `FollowEvents`/`BlockEvents`).
- Everything else the controller does is post-level and group-agnostic: `react`, `toggleSave`, `vote`, comments,
  `deletePost`, `hide`, etc. act on a `FeedPost` by id through `_patch` (L1823-1828) / `_rewrite` (L1832-1845), which
  reach the feed's posts and `_whole` (posts read by slug) only. A group's post list is not one of those, see §2.6.

### 1.6 The post card's place line (`lib/features/timeline/card/post_header.dart`, 214 lines)

- `TimeRow` (L139-214): `"<age> • "` + audience glyph (L176-181, L202-203) + `" • in <group name>"` when `post.group !=
  null` (L190-191), then `" • Awaiting review"` (pending) and `" • Waiting for the group’s managers"` (heldForGroup)
  (L184, L192). The group name is a `TextSpan` with a `TapGestureRecognizer` (`_group`, L158, L183) whose tap is
  `context.read<TimelineNav>().openPath(context, group.sitePath)` (L183). Key on the tail: `li-group:<postId>` (L206).
  Semantics: `"<age> • Visibility: Global • in <group> • …"` (L185-189), and the span is reachable for a screen reader
  only when a group is present (`ExcludeSemantics(excluding: group == null)`, L197-198).
- The tap's path: `TimelineNav.openPath` defaults to `openSitePage` (`timeline_nav.dart:90`, field doc L110-112, the doc
  itself names `/groups/<slug>`) → `openUrl` → `SiteRoutes.inApp(uri)` (`core/util/links.dart:34-45`) → the resolver
  `inAppSiteRoute` (`app_screens.dart:324-358`) finds no `/groups` route (§1.11) → `SiteRoutes.webView` = the in-app
  web view (`app.dart:202`, `openInAppWeb`). A chapter's or council's post opens the native chapter/council page
  (`app_site_pages.dart:301-312`).
- The same header draws an original inside a wordless repost; `LiPostCard` passes the drawn post
  (`li_post_card.dart:118-124`), so a reposted group post also shows its place.

### 1.7 The post box: "Post to" (`lib/features/timeline/composer/`)

- Entry `openPostComposer(context, {FeedPost? editing, FeedPost? repostOf, ComposerStart start})`
  (`post_composer.dart:43-64`): **no group parameter**. `ComposerStart { text, photo, video, document, poll }` (L33).
  It pushes `PostComposerScreen` through `TimelineScope.push` (L51-63), so it needs `TimelineController` +
  `TimelineNav` in context (it creates posts through `TimelineController.createPost`, `post_box.dart:582`).
- `PostBox.place` (`post_box.dart:301-302`) = `editing?.group` - **only an edit of a post already in a group has a
  place**. `setAudience` refuses while a place is set (L477-481). A new post can never name a group: there is no
  "Group ›" choice and `draft()` (L533-562) builds no group field.
- `_Head` (`post_composer.dart:620-752`): the audience word is `box.place?.name ?? ComposerWords.audience(box.audience)`
  (L639) - the place name already replaces "Anyone" when set, so "Post to <group>" has its slot; the website's box also
  sets the group's logo on the author's photo, which `_Head` does not (photo key `composer-photo`, L655-663).
- `showPostSettings(context, box)` (`post_settings_sheet.dart:14-72`): when `box.place == null` it offers "Who can see
  your post" (Anyone / Connections only (LP) / Followers, keys `composer-audience:<name>`, L24-44); with a place it
  offers only "Who can comment" (L45-58: Anyone / Connections only (LP) / No one, keys `composer-comments:<name>`).
  The doc (L12-13) states the rule "a post in a group keeps its audience".
- After posting, `_say` (`post_composer.dart:358-402`) shows `ComposerWords.postHeldForGroup` "Your post is waiting for
  the group's managers. You will be told when it is visible." (`composer_rules.dart:101`) when the answer has
  `heldForGroup` (L369-370), else "posted" with "View post". `TimelineController.createPost`
  (`timeline_controller.dart:1193-1205`) then `insertOwnPost` puts it at the top of **Home** (L1233-1240) - a group
  post would lead Home too.
- Drafts: `ComposerDrafts` (`composer_environment.dart:203-220`) keeps **one draft per member** (`_kept[memberId]`,
  memory only, cleared on sign-out `app.dart:121`). The website keeps one per member **and box**; a group's box would
  overwrite (or be fed) the timeline's draft today.

### 1.8 The post page and the forum module

- `TimelinePostScreen` (`timeline/post/timeline_post_screen.dart:62-161`), opened by `openTimelinePost` (L25-26) or
  `openTimelinePostBySlug` (L32-53: kind POST → post page, else the forum's `ThreadScreen`). Reads `TimelineController`
  (L75) and marks itself with `TimelinePostPageScope` (`post/post_page_scope.dart:7-31`: `postId`, `onDeleted`,
  `onComment`) so the card's menu drops timeline-only rows. A group post opens here like any POST; nothing on the page
  is group-aware (no "Posted in", no admin rows, no pin).
- `ForumRepository.threads(ForumQuery, {page})` (`forum/forum_repository.dart:12-13`); `ForumQuery`
  (`forum/forum_models.dart:246-267`) = view, sort, search, tag, category, subcategory, kind. `ApiForumRepository.threads`
  (`forum/api_forum_repository.dart:52-84`) sends `page, limit, sort, search?, tag?, categorySlug?, subcategorySlug?,
  kind?, savedOnly?, mineOnly?` (L59-70): **no `groupSlug`** (the website reads a group's feed with
  `GET /forum/threads?groupSlug=`), and no `withoutPosts`. The Forums tab's `PostCard` (`feed/widgets/post_card.dart`)
  and the discussion page's `ThreadHeader` (`forum/widgets/thread_header.dart`) never draw `FeedPost.group`.
- Forum uploads: `ApiForumRepository.upload` (L413-441) posts `POST /uploads?purpose=forum-attachment` (L427) -
  hard-coded purpose; returns `ForumAttachment(uploadId = last path segment of url, fileName, fileSize, url)`.

### 1.9 Search (`lib/app_search.dart`, `lib/features/search/`)

- `SearchKind` (`search/search_models.dart:5-30`): feature, person, job, mentor, course, supplier, event, discussion,
  document - **no group**; `chips` order (L29). `SearchGroup` + `GroupStatus` (L68-112) are result sections, not member
  groups (name clash, §8.3).
- Sources: `repositorySources({messaging, jobs, mentorship, learning, marketplace, events, feed, library})`
  (`search/repository_sources.dart:28-45`), one class per kind (`PeopleSource` L77 … `DocumentsSource` L339). No
  groups source; the API's directory search is `GET /groups?search=` (see `api_contract.md`).
- Wiring: `appSearchEnvironment` (`app_search.dart:84-99`) maps each `SearchKind` to an opener (L88-97) and builds
  sources from the shell's held repositories (`_sources` L117-146, `_held` L109-115). Features (the app's own places):
  `_features` (L209-275) - `'group_sessions'` (mentoring, L254), `'councils'` (L262), `'chapters'` (L263); no `groups`.
- Catalogue: `featureCatalogue` (`search/feature_catalogue.dart`); `'group_sessions'` "Group Sessions" (L227-234);
  `'councils'` "Working Councils" whose keywords include **"working groups"** (L280-287) - today a search for "groups"
  lands on Working Councils (keyword score 60); `'chapters'` (L288-295). A feature with no opener in `_features` is
  left out of results (`feature_catalogue.dart:7-8`).

### 1.10 Notifications (`lib/features/notifications/notification_target.dart`, `lib/app_notifications.dart`)

- The portal sends four group targets (`irc-portal backend/src/modules/notifications/notification-targets.ts:199-206`,
  hrefs L403-410): `group` → `/groups/<slug>[?tab=about]`, `group.manage` → `/groups/<slug>/manage[?tab=<section>]`,
  `group.members` → `/groups/<slug>/members`, `groups` → `/groups[?tab=invitations|discover]`; and `network` →
  `/network?tab=&focus=` (L198, L401-402).
- `NotificationTarget.parse` (`notification_target.dart:77-271`) has **no `groups` case** (its `switch (s[0])` L112-269)
  and no `network` case; a group page reads back as kind `path` (L270). The only "groups" it knows is
  `/mentorship/groups/<id>` → `mentorship.groupSession` (L172, kind L350-351).
- `NotificationRouter.open` (`notification_router.dart:101-114`): a registered opener, else built-ins, else staff-only
  message, else `openSite(href)` → `openSitePage` → web view (L152-156). So today **every group notice opens the
  website's group page in the web view** (and `/network` the old follow-only network screen,
  `app_screens.dart:457-462`).
- Kind tables a new kind must join: `NotificationKinds` constants + `all` (`notification_target.dart:276-500`, `all`
  L489-500), `appNotificationKinds` (`app_notifications.dart:50-95`) and the openers map (`appNotificationOpeners`
  L114-426), or `notificationKindsInWebView` (L99-105). Tests that pin these lists: §4.4.
- A link inside a message also goes through this parser: `ConversationScreen._openLink` → `NotificationRouter.of(
  context).openHref(context, path)` (`messaging/conversation_screen.dart:449-458`). Teaching `parse` the group pages
  makes a shared `/groups/<slug>` link open natively too.

### 1.11 Website paths (`lib/app_screens.dart`, `lib/app_site_pages.dart`)

Resolution order for any ICR path (`inAppSiteRoute`, `app_screens.dart:324-358`): fixed cases (L326-338) →
`_inAppRecord` (L399-476) → `inAppScreens` keys (L521+, exact path-with-query first, then bare path, L345-349) →
`appSitePage` (`app_site_pages.dart:72-346`) → `workspaceRouteFor` (`app_workspaces.dart`, when a shell context is
given) → null = in-app web view.

- No case for `/groups`, `/groups/<slug>`, `/groups/<slug>/manage`, `/groups/<slug>/members` anywhere in these.
- Neighbours to copy: `/chapters/<slug>` and `/councils/<slug>` in `appSitePage`'s "Records, by id" switch
  (`app_site_pages.dart:289-316`, chapters L301-304 with the `apply` exclusion, councils L305-312 with `?tab=` and the
  `propose` exclusion) opening `_openChapter` / `_openCouncil` (L366-389); `/chapters` and others in `inAppScreens`
  (`app_screens.dart:524`); `/network` in `_inAppRecord` (L457-462).
- `'groups'` already appears as a path segment in `_inAppRecord` for **mentoring** `/mentorship/groups/<id>` →
  `openGroupSession` (L444-449). A member-group route must test `parts[0] == 'groups'` and never match this one.
- The website's group paths the app will meet (from links, notices, the module): `/groups`, `/groups?tab=discover`
  (`GroupsModule.directoryPath`), `/groups?tab=discover&q=`, `/groups?tab=invitations`, `/groups/<slug>`,
  `/groups/<slug>?tab=about`, `/groups/<slug>/manage?tab=<section>` (sections members, admins, requests, invited,
  blocked, pending, analytics, engagement), `/groups/<slug>/members` (see `web_behaviour.md`).

### 1.12 Drawer, workspaces and Discover

- The member drawer's rows come from `workspacesFor(user, opens:)` (`workspaces/role_workspaces.dart:27-192`): Company,
  Jobs, Learning, Mentorship, Marketplace, Account (members, L63-139); staff consoles after. `add()` keeps only items
  whose path the app opens natively (`opens(i.path)`, L32-48; `opens` = `workspaceOpens(path, screens)` from
  `app.dart:300`). **No Community/Network/Groups row exists for members**; the only "Community" items are in the
  SUPER_ADMIN Engage console `_engage` (`role_workspaces.dart:323-331`: Messages, Community, Chapters, Councils,
  Events…). `WorkspaceItem(label, icon, path)` (`workspaces/workspaces.dart:7-13`).
- `AccountMenu` (`role_workspaces.dart:196-209`) and `startDoorsFor` (L240-280) are the lower drawer blocks; neither has
  a groups entry. The drawer under the rows also shows My Uploads / My Forum / Settings (owner's 12 Nov wording, §5).
- Discover sheet (`discover/discover_sheet.dart`): two fixed 2x2 sections, height 270 (L52), `community` = Chapters,
  Councils, Digital Library, Events (L54-71) with drawn icons `assets/images/icons/discover_*.png` and per-door
  `iconLeft`/`textLeft`; `business` = Hire, Sell, Post Requirement, Advertise (L77-94). A Groups door means a new icon,
  a new row and a new golden (`discover_sheet.png`).
- `WorkspaceScreen` (`workspaces/workspace_screen.dart`) embeds a native page under a tab strip via
  `WorkspaceEmbed` (`core/widgets/workspace_embed.dart`). `openWorkspaceSection` (`app_workspaces.dart:76-98`)
  re-provides `MentorshipLinks`, `FeedController`, `ForumsController`, `ProfileDrawerController`,
  `MentorshipController`, `JobsController`, `MarketplaceController` (L84-93) for the pushed workspace page - **not**
  `TimelineController`/`TimelineNav` (so the post page cannot open from there, `app_search.dart:168-201`), and not any
  future groups controller unless it is added to that list.

### 1.13 Member profiles (`lib/features/account/members/member_profile_screen.dart`, 577 lines)

- `MemberProfileScreen` (L38-81) callbacks: `onMessage, onOpenMentor, onOpenCompany, onOpenChapter, onOpenCouncil,
  onOpenThread, onEditProfile`, `opener`, `share` - none for a group. Built by `memberProfileScreen`
  (`app_screens.dart:272-276`), opened by `openMemberProfile` (L269-270, `AppShell.push`).
- Sections (`_body` L182-215): About, Skills, Languages, **"Chapters & Councils"** (`_groups(m)` L414-448, only when
  `chapters`/`councils` are non-empty, L210), Community Activity (`_activity` L450+). The `_groups` method name and the
  `MemberGroup` model (`account/account_models.dart:636-646`, "A chapter or council the member is in": `slug, name,
  city`) are about chapters and councils.
- Data: `MemberProfile.chapters` / `councils` (`account_models.dart:711-712`, parsed L775-776) from `GET /members/:id`.
  The portal's `PublicMemberProfileDto` (`packages/shared/src/dto.ts:3901-3946`) has **no member-groups field**, so a
  profile "Groups" row (LinkedIn's Interests → Groups) has no data on either server today.
- The own profile (`account/profile/my_profile_screen.dart`) has no groups section either.

### 1.14 Messaging (sharing a group)

- `MessagingLauncher.withPerson(context, userId, {message})` (`messaging/messaging_launcher.dart:89`) opens or starts
  the reader's plain conversation with one person and can carry a first message; the timeline's Send sheet uses
  `TimelineController.send` → `repository.sendMessage(personId, message)` = `POST /messaging/conversations
  {participantIds:[id], message}` (`api_timeline_repository.dart:557-565`).
- Shared record cards: `RecordType { job, requirement, company, product, mentor, event }`
  (`messaging/messaging_models.dart:628-657`) and `_recordPaths` (`messaging/messaging_format.dart:243-250`) - **no
  group**: a `/groups/<slug>` link
  in a message stays a plain link (opened through `NotificationRouter.openHref`, §1.10). The composer's record picker
  (`messaging/widgets/record_picker.dart:117`) lists `RecordType.values`.
- The website's group Share menu = Repost to timeline (post box opened with the group's name and address as
  `initialBody`), Send in a message (`openCompose({ body })`), Copy link (CLAUDE.md, groups bullet). The app's post box
  has no `initialBody` (`openPostComposer` signature above); the Send sheet sends a post, not a free text.

### 1.15 The shell (`lib/features/shell/app_shell.dart`, 380 lines)

- (18 Dec 2026: `_ShellScope` is gone. `push` (now L87-88) pushes a plain `MaterialPageRoute`; `openDrawer`, `goToTab`,
  `currentTab` and `networkBadgeOf` reach the shell the context is inside, else `AppShell._live`, the shell on screen,
  which after a company switch is the new company's (`_of`, L79). `shownTab` and `selectHome` still answer only inside
  the shell. The other line numbers here are 3 Dec's.) `AppShell.push<T>(context, builder)` (L70-80 on 3 Dec): then a `MaterialPageRoute` wrapped in `_ShellScope`, so the
  pushed page could reach the drawer/tabs. `openDrawer` (L87-92), `goToTab` (L96-101, pops to the shell first), `currentTab` (L104),
  `shownTab` (L109-110: null while the drawer or Discover covers the tab; Home uses it for visibility), `selectHome`
  (L113-115).
- Tabs `AppTab { home, learning, mentorship, forums, marketplace, jobs, discover }` (`shell/icr_bottom_nav.dart:6`);
  `IndexedStack`, built lazily (`_opened`, L135, L344-350); Back: drawer → Discover → a route-less overlay (the
  reaction picker, L322-325) → Home; `canPop` only on Home with nothing open (L314-329). Restores tab + the screen
  over it via `ScreenTrail` (`restoreState` L226-246) - a native group page gets this for free if opened through a
  site path (`SiteRoutes.inApp` wraps it in `ScreenTrail.opening`, `links.dart:39-44`).
- `ShellPage(tab:, child:)` (`shell/shell_page.dart:12-43`): a pushed page with the bottom bar (hides on scroll).
  `communityFrame(page)` = `ShellPage(tab: AppTab.home, child: page)` (`app_community_manage.dart:36`) is how
  chapter pages keep the bar. The timeline's own pushed pages (post page, People you may know) have **no** bottom bar
  (white page + 44 dp back bar).

### 1.16 `lib/app.dart`: per-session providers (the pattern to copy)

- `_SessionGate` keys `_Home` on user id + company id (`app.dart:130-133`): a company switch rebuilds every controller.
  Signed out: `ComposerDrafts.clearAll()` (L121).
- `_Home.build` (L190-388): sets `SiteRoutes.resolver` (L195), `AppActions.openMessages` (L198), `SiteRoutes.webView`
  (L202), `AppActions.openSearch` (L205); `MultiProvider` (L210-273): `FeedController` (L215-219, its
  `repository.forum` is the app's one `ForumRepository`), **`TimelineController`** (L224-237: `TimelineController(
  demoFeed ? DemoTimelineRepository() : ApiTimelineRepository(api:, viewerId:, forum: FeedController.repository.forum))
  ..setVisible(false)..start()`), `ForumsController`, `ProfileDrawerController`, `MentorshipController`,
  `JobsController`, `MarketplaceController`.
- Above the shell: `TimelineScope(controller: providers.read<TimelineController>(), nav: _timelineNav(providers), child:
  …)` (L276-280); `_timelineNav` (L172-176) = `TimelineNav.app(openProfile: openMemberProfile, openCompany: …)`.
  `AppActions.composePost = (ctx) => _composePost(ctx, shellContext)` (L285) opens the post box from any tab
  (`_composePost` L181-184 uses `shellContext` when `ctx` has no `TimelineScope` above it).
- `InboxHost(router: NotificationRouter(openers: _wireShell(shellContext)))` (L286-288); `_wireShell` (L164-167) also
  re-sets the resolver with the shell context (so routes needing providers work).
- Home tab: `SessionViewer(builder: (ctx, viewer) => TimelineScreen(viewer: viewer))` (L317).
- A groups controller (§7) would be one more `ChangeNotifierProvider` here (created lazily, never `..start()` at
  sign-in: the API's 120 requests/minute limit and "opening the app loads Home alone", `app_shell.dart:132-134`),
  sharing `ApiClient`, the viewer id and, if it reads posts, the same `FeedController.repository.forum`.

## 2. The reusable LinkedIn look

Everything below is in `lib/features/timeline/` unless a path says otherwise. HOME_TIMELINE.md §6 lists every token's
value; this section says where each lives, what it depends on, and whether a Groups screen can take it as it is.

### 2.1 Tokens and type (`look/li_look.dart`, 590 lines)

- `abstract final class LiLook` (L12-341). Sections, by line: `refDpr` 2.625 (L15), `refPx` (L18); colours (L20-97:
  `white` L23, `canvas` #E9E3DC L26, `divider` #E8E8E8 L30, `pillBorder` L33, `text` #1A1A1A L37, `navInk` L41, `icon`
  #404040 L45, `secondary` #666666 L49, `navIcon` L52, `disabledText` L55, `fieldFill`/`fieldHint`/`fieldIcon`
  L59-61, `tile` L64, `blue` #0A66C2 L69, `green` #01754F L72, `chipText` L75, `premium` L78, `scrim` L81, photo
  viewer colours L84-88, `ghostDisc`/`ghostHead`/`ghostBody` L92-94); status bar (L99-108); top bar (L110-144,
  `topBar` 44.2 L113); feed (L146-156, `gap` 4.2 L149, `hairline`, `side`, `dividerInset`); post card (L158-199);
  action bar (L201-222); line above a post (L224-228); panels (L230-237); modules (L239-269: `modulePicture` 48
  L248, `logoRadius` 4 L255); sheets (L271-330: `menuRow` 48.4 L287…); composer (L332-341).
- `liParagraph` (L343): `TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false)`.
- `abstract final class LiType` (L367-590): built by `_line(role, size, weight, color)` (L570-580: `inherit: false`,
  Roboto, `height: robotoLine` (L369, 1.1719), 14 sp tracking −0.17 at 600 / −0.08 at 400 via `_tracking` L583-586)
  and `_paragraph` (L588-589, `height: 1.25`). Roles and lines: `searchHint` 383; modules `moduleTitle` 388,
  `moduleName` 391, `moduleDescription` ¶ 394, `moduleReason` 397, `showMore` 400, `showAll` 403, `pill` 406; header
  `authorName` 411, `degree` 414, `headline` 417, `cta` 420, `time` 423, `contextName` 428, `contextText` 431; words
  `body` 436, `bodyTitle` 439, `bodyMore` 442, `bodyLink` 445, `bodyBold` 448; bar `actionCount` 453, `impressions`
  456, `navLabel`/`navLabelSelected` 461-462; menus `menuRow` 467, `panel` 470, `undo` 473; repost/send
  `repostOutlined`/`repostFilled` 478-479, `sendTitle` 482, `fieldHint` 485, `fieldInput` 488, `shareTile` 491;
  comments `commentsSort` 496 … `commentInput` 527; reactions `reactionsTitle` 20/600 532 … `reactionsAction` 545;
  composer `composerHint` 550 … `postButtonDisabled` 563.
- **What a group page will lack:** a page-title role (the group's name on its page; the only 20 sp role is
  `reactionsTitle`), a section-heading role for "About", "Admins", "Member highlights" (`moduleTitle` 14/600 is the
  closest), a tab-label pair for a `TabBar` (the reactions sheet's pair `reactionsTab`/`reactionsTabSelected` 16/600
  with green selection is LinkedIn's reactions tab, not a page tab), a count/stat role, and the "★ Admin" /
  "Pinned by admin" chips (`authorChip` 14/400 #3A3A3A L521 is the comment "Author" chip). New roles go in `LiType`
  through `_line`/`_paragraph` (keep `inherit: false`; give both styles of any lerping pair).

### 2.2 Glyphs (`look/li_icons.dart`, 627 lines)

- `enum LiGlyph` (L16-141), 39 glyphs: `like, comment, repost, send` (20 dp); `more` (⋮), `moreHorizontal` (•••),
  `close` (16); `globe, connections, followers` (16, audience); `search` (16); `create, messaging, bell` (24);
  `arrowRight` (16); `back` (24); `caretDown` (16, filled); `trending, clock` (16); `bookmark, bookmarkFilled, share,
  eyeOff, thumbsDown, flag, block, edit, link` (24); `plus, personPlus` (16); `personMinus, check, play, document,
  image, poll, video, trash, commentOff` (24).
- `LiIcon(glyph, {size = 24, color = LiLook.icon, stroke = 1.5, semanticLabel})` (L144-169): `CustomPaint` of SVG path
  data, stroke width constant at any size, out of semantics unless labelled.
- Art table: `_artOf(LiGlyph)` (L303-…), an exhaustive `switch` returning `_Art(box, outline:, fill:, ink:, uniform:,
  flipY:, join:)` (`_Art` L218-244); paths read by `liReadSvgPath` (L526) and fitted by `liTightBounds` (L506);
  cached per glyph (`_Prepared.of`, L257). **Adding a glyph = an enum value + a `_artOf` case** (the `switch` will not
  compile without it); `test/li_look_test.dart` checks 19 glyphs' ink boxes and `goldens/li_look_icons.png` draws the
  set (it will change).
- **Missing for Groups** (LinkedIn's group screens use them; none exists in `LiGlyph`): a lock (private group), a
  group/people-three mark (the group logo fallback, "Groups" rows), a bell with a slash or a ringing bell (the group's
  notification toggle; `bell` is the top bar's), a pin (pinned post), a star (Admin badge), an info "i" (About), a gear
  (settings / Manage group), a leave/exit arrow, an envelope or person-plus-check (invite), a location pin, a filter
  and a sort mark (member filters), a camera/pencil-on-photo (edit cover/logo), and "Show results" chevrons.
  Lucide (`lucide_icons_flutter`, `pubspec.yaml:22`) has all of them as fonts; the kit's rule is painted paths
  (HOME_TIMELINE.md §6: "no icon font"), and `IcrBottomNav`'s note says `material_symbols_icons` glyphs vanished in
  release builds (tree shaking).

### 2.3 Reactions (`look/reaction_art.dart`, 153 lines)

`ReactionArt.of(kind)` (L18-70: `glyph`, `from`, `to`, `ink`, constants `like` … `funny`, `glyphShare` 0.6),
`reactionInk(kind)` (L73), `ReactionBadge` (L76-112, gradient disc + white rounded glyph, optional 0.75 dp ring),
`ReactionFaces` (L118-153, `counts(map)` factory, `widthFor(n)`); `topReactionKinds(counts)` is in
`feed/feed_models.dart:1023`. Pure widgets, no controller: reusable as is (a group post's reactions are the same six).

### 2.4 The post card (`card/`, 13 files) - what depends on what

| File | Public pieces (line) | Reads |
|---|---|---|
| `li_post_card.dart` (149) | `LiPostCard({post, inPostPage = false, onComment})` (L33-149) | `watch<TimelineController>` (L55): `postById`, `panelOf`, `isOwn`, `viewerId` |
| `post_header.dart` (214) | `PostHeader({item, post, now, more, hide})` (L24-105), `TimeRow({post, now})` (L139-214, `visibility()` L146-151) | `watch<TimelineController>` (`degreeLabelOf`), `TimelineNav` (`openProfile`, `openPath`) |
| `context_line.dart` (151) | `reactedVerb(kind)` (L34), `PostContextLine` (L47) | `TimelineNav` |
| `post_body.dart` (112) | `postWordsOf(post)` (L15), `PostBody` (L37) | `TimelineController` (`loadWholeText`, `noteExpanded`) |
| `post_text.dart` (294) | `PostLinkKind` (L15), `PostLink` (L33), `PostRun` (L50), `plainOf` (L78), `postRunsFromHtml` (L88), `postRunsFromPlain` (L207), `linkify` (L210) | nothing (pure) |
| `clamped_words.dart` (357) | `LiWordsStyle` (L12-51, `.card`), `ClampedWords({runs, style, expanded, incomplete, maxRows = 3, onLink, clampedKey})` (L53-…; `ellipsis` "…", `more` = U+00A0 then "more") | nothing - **reusable for a group's About text** |
| `post_media.dart` (360) | `PostPhotos` (L49), `SinglePhoto` (L185), `PostVideoTile` (L306), `VideoStill` (L332) | `TimelineNav` (video) |
| `photos.dart` (67) | `openTimelinePhotos(context, item, index)` (L26) | `TimelineController` (`notePhotoOpened`), `TimelineNav` |
| `post_embeds.dart` (402) | `PostFileStrip` (L22), `PostArticleEmbed` (L97), `PostAchievement` (L166), `RepostedBox` (L236), `RepostGoneBox` (L386) | `TimelineNav` |
| `post_poll.dart` (260) | `PostPoll({item, post, now})` (L23) | `TimelineController` (`vote`, `undoVote`, `canUndoVote`) |
| `post_panels.dart` (222) | `hiddenPanelWords` (L13), `mutedPanelWords` (L16), `reportedPanelWords` (L19), `PostPanelView` (L28) | both |
| `action_bar.dart` (307) | `reactionHold` 450 ms (L19), `offeredReactions(controller)` (L23-26), `PostActionBar({item, post, onComment})` (L37-126), `ImpressionsRow` (L271-307); private `_LikeItem` (L129-202, tap + 450 ms hold → `openReactionPicker`), `_BarItem` (L206-267) | both |
| `reaction_picker.dart` (406) | `ReactionPickerSession` (L18), `openReactionPicker(…)` (L73), `pickReaction(…)` (L150) | nothing |
| `video_frame.dart` (191) | `VideoFrame` (L12) | nothing |
| `card_bits.dart` (58) | `showCardMessage(context, message)` (L11), `openPostLink(context, link)` (L21-30: a `#hashtag` opens `/community?tag=`), `CornerButton` (L34-58) | `TimelineNav` |
| `card_look.dart` (116) | `CardLook` lengths in reference pixels (header L27-62, bar L64-96, context row L98-103, panels L105-115) | nothing |
| `card_sheets.dart` (40) | `CardSheets({menu, comments, repost, send, reactions, photos})` (L19-40), `CardSheets.of(context)` = a `Provider<CardSheets?>` above the card, else the timeline's entry points (L39) | - |

- **The card's only variants are `inPostPage` and `onComment`** (`li_post_card.dart:34-43`). Nothing says "this card
  is in a group's own list". The website's `ThreadCard` takes an `inGroup` object for that list (`offerPin`,
  `pinning`; "★ Admin" from `group.authorIsAdmin`; "Pinned by admin" from `groupPinned`; no line above the post, no X,
  no "Not interested"/"Hide posts by"). In the app those decisions are spread over `LiPostCard` (X: L73-83, the line
  above: L66), `postMenuItems` (`sheets/post_menu_sheet.dart:50-74`, which drops timeline-only rows only on the post
  page via `TimelinePostPageScope`, L117-118) and `TimeRow` (the place line, which inside the group's own feed is
  redundant: LinkedIn's group feed shows no "in <group>").
- **Action bar with words under the icons: none exists in the kit.** `PostActionBar` is LinkedIn's Home bar (glyph and
  count, content-width items 2 dp apart, faces at the right; `action_bar.dart:37-126`), and its two building blocks
  are private (`_LikeItem`, `_BarItem`). The only "glyph over word, equal columns" bar in the app is the discussion
  page's `_ActionBar` + `_Act` (`forum/widgets/thread_header.dart:444-565`: five `Expanded` items, Lucide glyph 19 dp,
  4 dp, word in `ForumDesign.action`, `AppColors`) - the right structure in the wrong look. A labelled variant belongs
  in `action_bar.dart` (to reuse `_LikeItem`'s hold-to-react gesture) or needs `_LikeItem` made public.
- `CardSheets` is the seam to swap the ⋮ menu (or any sheet) for a group's own without touching the card: provide
  `Provider<CardSheets>.value(CardSheets(menu: showGroupPostMenu))` above the group's list.

### 2.5 Sheets (`sheets/`)

- **Two sheet shells, one coupled and one not:**
  - `showLiSheet<T>(context, {shell, builder})` (`sheets/sheet_shells.dart:35-57`) reads `TimelineController` and
    `TimelineNav` from `context` (L36-37) and re-provides them through `TimelineScope` (L47-52); **it throws outside a
    `TimelineScope`**. Shells `LiSheetShell { menu, action, list }` (L15-27; radii 28 / 16 / 8, handles 12.2 / 9.9 dp
    down, list top 73.1 dp via `listSheetTopOf` L163-166). `LiSheetFrame` (L61-111) is the frame alone and needs no
    provider.
  - `showComposeSheet<T>(context, {builder})` (`composer/composer_sheets.dart:10-23`) = the same menu shell (28 dp
    corners, #1A1A1A handle 12.2 dp down, scrim 60 %, white under the gesture bar, keyboard-aware padding L35-37) with
    **no provider reads** - the one to use for group sheets (Share menu, "…", join rules, filters) when the page is not
    under a `TimelineScope`.
- Rows and buttons (no provider reads): `LiMenuRow({glyph, label, onTap, trailing})` (`sheet_shells.dart:227-262`;
  48.4 dp, glyph 24 at x 16, words at x 48 `LiType.menuRow`), `LiSheetPill({label, onTap, glyph, filled, busy})`
  (L267-332, 48.4 dp stadium), `LiSheetHandle` (L202-222), `liToast(messenger, text)` (L336-340, 3 s snackbar),
  `ComposeSheetTitle(text, {top, bottom})` (`composer_sheets.dart:67-79`, 16/600), `ComposeSheetRow({glyph, label,
  onTap, hint, selected})` (L84-139, a choice row with a green check - **the row for a single-choice setting**, e.g.
  "Who can join", "Group type"), `ComposeSheetButton({label, onTap, filled})` (L144-179, disabled = #E8E8E8/#A3A3A3),
  `ChoiceMark({on})` (`post_menu_sheet.dart:317-335`, radio ring), `CommentScopeChoice` (L253-314, a full choice sheet
  with Save - the pattern for "Who can post" / "Post approval").
- Entry points (all need `TimelineController` + `TimelineNav`): `showTimelinePostMenu` (`post_menu_sheet.dart:113`),
  `showRepostSheet` (`repost_sheet.dart:23`), `showSendSheet` (`send_sheet.dart:43`; `SendSheet` L65: search over
  connections, ≤ 15 people, note, Share via, Copy link), `showReactionsSheet` / `showReplyReactionsSheet`
  (`reactions_sheet.dart:25`, L41; private `_ReactorRow` L467 with Follow/Connect text actions `_RowAction` L320),
  `showTimelineComments` (`comments_sheet.dart:21-33`).
- Comments (`sheets/comments/`): `CommentsSession({controller: TimelineController, item})`
  (`comments_session.dart:38-…`, the box state, mentions, follows, photo), `CommentsSection` (`comments_view.dart:39`),
  `CommentLineView` (L180), `CommentsSort` (L273), `openCommentPicture` (L406), `CommentBar`
  (`comment_bar.dart:26`), `LiCommentRow` (`comment_row.dart:62`), `AuthorChip` (L407), `RepliesNotice` (L509),
  `HiddenCommentLine` (L563), `showCommentMenu` (`comment_menu.dart:85`), `ThreadLinePainter` (`thread_line.dart:17`). **All bound to the concrete
  `TimelineController`** (it holds the comments: `repliesOf`, `loadReplies`, `sendReply`… keyed by post id).
- `SheetLook` (`sheets/sheet_look.dart:10-…`): the sheets' measured lengths (send sheet, reactions tabs, comments).

### 2.6 How posts are held and patched, and whether a group feed can reuse it

- `TimelineController` holds one list `_posts` (L274) plus `_whole` (posts read by slug, L327), and every card action
  patches both through `_patch(id, change)` (L1823-1828) → `_rewrite` (L1832-1845) → `notifyListeners`. A card
  always draws `controller.postById(post.id)` (`li_post_card.dart:56`), so any screen under a `TimelineScope` whose
  controller holds the post gets live updates. Comments (`_threads`, L320), relations (`_relations` L308, batched,
  ≤ 50 ids, `relationOf` L759), panels (`_hidden`, `_reported`, `_muted`) live in the same object.
- Paging is Home's: `refresh()` (L478-508) calls `repository.page(page: 1, limit: pageSize, sort:)` and keeps
  `page.asOf`; **`loadMore()` returns early while `_asOf == null` (L514)**, and `_startUpdates()` polls
  `repository.updates()` every 60 s once `_asOf` is set (L641-644). `refresh()` also reads the Home rows
  (`_loadModules`, L486, L551-561). `start()` (L453-458) also probes the server (`relations([me])`) and reads the bell.
- **Option A - a sibling `TimelineController` over a group repository (no controller change).** A
  `GroupFeedRepository implements TimelineRepository` that delegates every post/comment/network call to the app's
  `ApiTimelineRepository` and answers: `page()` from `GET /forum/threads?groupSlug=<slug>&page=&limit=&sort=` mapped
  by `ForumJson.post` (the same `ForumThreadCardDto`), **with a non-null `asOf`** (e.g. the first read's time, or
  `loadMore` never runs); `updates()` → 0 without a request (or throw an `ApiError` 404 to switch polling off);
  `rails()`/`suggestions()`/`groupSuggestions()` → `[]`; `signals()` → no-op; `unreadNotifications()` → 0;
  `createPost()` → the delegate's with the group's id added. Wrap the group page in `TimelineScope(controller:
  groupFeedController, nav: …, observeLifecycle: false)`; the card, sheets, comments, post page and post box then work
  unchanged and act on the group's copies (a post written there leads the group's list via `insertOwnPost`). Costs:
  one extra probe request per controller (`_caps` is private, no way to seed it); two copies of a post when it is also
  on Home (a Like in the group does not reach Home's card until Home re-reads; both controllers do follow
  `BlockEvents`/`FollowEvents`); `OfflineTimeline` and the two repositories must still implement any new interface
  method; the card variants of §2.4 are still needed.
- **Option B - one controller, two lists.** Teach `TimelineController` a second list (`groupPosts(slug)`, its own
  page state) or a generic "adopt these posts" (`_whole` already receives posts by slug) so Home and the group share
  one copy of each post. Most consistent; the largest change to the 1,884-line file every Home test covers.
- **Option C - an interface.** Extract what cards/sheets/comments call (`postById`, `isOwn`, `react`, `toggleSave`,
  `vote`, `repliesOf`, `loadReplies`, `sendReply`, `relationOf`, `degreeLabelOf`, `capabilities`, …) into an abstract
  `PostActions` that both controllers implement, and change the ~25 `read/watch<TimelineController>` call sites
  (count per file: `action_bar.dart` 3, `post_poll.dart` 2, `reactions_sheet.dart` 4, `comments_view.dart` 3,
  `comment_menu.dart` 3, `post_composer.dart` 2, `timeline_post_screen.dart` 2, the rest 1 each). Cleanest, but it
  touches every file the Home builders own.
- Whatever is chosen, the group page's list needs its own screen code: `TimelineScreen` is Home-specific (floating
  `HomeHeader`, the pill, `_SignalProbe`, the end line "You have seen every post on your timeline.", the Home empty
  state; `timeline_screen.dart:40-407`), and its useful private parts (`_WholePixels` L413-461, `_Skeleton`/
  `_SkeletonCard` L760-…, `_Foot` L600-629, `_Notice`/`_OutlinedPill`/`_FilledPill` L670-758) would have to be made
  public or copied.

### 2.7 Modules and list rows (`modules/module_look.dart`, 463 lines)

All public, none reads a provider (they take callbacks), so a group directory, a "Your groups" list, the member list
and the admins list can be built from them:
- `ModuleLook` (L17-52): reference-pixel lengths (title and divider inset 32 px, name/description/reason line heights,
  pill padding, `pictureFallback` = `LiLook.ghostDisc`).
- `LiPill({label, onTap, glyph, grey, semanticLabel})` (L57-108): LinkedIn's outlined 32 dp pill (Join, Joined,
  Requested, Connect, Pending; blue action or grey state).
- `LiTextBox(text, {style, firstLine, pitch, maxLines = 1})` (L115-177): words in Android's line heights.
- `LiReasonLine(text, {glyph, face})` (L181-215): 12 sp reason with a 16 dp glyph or face.
- `ModulePicture({picture, name, round, radius})` (L220-270): 48 dp photo/logo, first-letter fallback, asks
  `AppConfig.sizedUpload` at the drawn size (L251-262).
- `ModuleDivider({inset = true})` (L274-288), `PillPlacement { top, centred }` (L292), `ModuleRow({picture, lines,
  action, placement, onTap, semanticLabel})` (L297-356: picture at x 16, text at x 72, pill 16 dp from the right),
  `ModuleCard({kind, title, rows, onShowAll, showAllLabel})` (L362-395: title row 44.6 dp with arrow, rows with inset
  dividers, full divider, 48 dp footer; keys `module:<kind>`, `module-all:<kind>`).
- Rows already built on them: `GroupRow` + `JoinPill` (§1.1), `PersonRow` + `ConnectPill`
  (`modules/people_module.dart`; `PersonRow({person: PersonSuggestion, kind, state, onStateChanged})`, `ConnectPill`
  asks "Withdraw invitation?" with `reinviteDays = 21`), `RailModule` (`modules/rail_module.dart`). `PersonRow` takes a
  `PersonSuggestion`, so a group member (role, joined date, degree) needs its own row on `ModuleRow`.
- (15 Dec 2026: `PeopleYouMayKnowScreen` is retired, My Network D15; Home's "Show all" opens the My Network tab, and
  the paged LinkedIn list pages to copy are now My Network's: `lib/features/network/my_network/connections/` and
  `follow/`, `docs/network/NETWORK.md`.) A pushed LinkedIn list page exists once: `PeopleYouMayKnowScreen` (`modules/people_you_may_know_screen.dart:23-175`:
  white page, status-bar padding, a 44.2 dp bar, a `ModuleDivider`, a paged `ListView` with `extentAfter < 600`
  loading, a retry notice), opened by `TimelineScope.push` (L16-17). Its bar `_PageBar` (L179-223: back glyph 24 in a
  44.2 dp box at `barGlyphInset`, title `LiType.moduleName`) and the post page's `_BackBar`
  (`post/timeline_post_screen.dart:164-190`) are both private: a public `LiPageBar` would serve every group page.

### 2.8 The composer (`composer/`)

- `ComposerLook` (`composer_look.dart:12-…`) lengths; `ComposerWords` (`composer_rules.dart:49-…`) every sentence of
  the box (incl. `postHeldForGroup` L101, `anyone` L52, `anyoneHint` L120, `audience()` L135-139); `PostLimits`
  (L9-29: 3,000 characters, 10 photos, picture/video bytes, tags, ALT); `composerPhotoExtensions` (L31),
  `composerVideoExtensions` (L34), `composerDocumentExtensions` (L37); `hashtagsIn` (L175), `ScheduleWindow`
  (L253-…).
- `showAddSheet` (`composer_sheets.dart:186`), `showLeaveSheet` (L216; `LeaveChoice { keepEditing, saveDraft,
  discard }` L211), `openPollPage` (`poll_page.dart:14`), `showScheduleSheet` (`schedule_sheet.dart:22`),
  `showAltSheet` (`composer_media.dart:598`), `ComposerSuggestions` (`composer_suggestions.dart:13`).
- `PostComposerScreen` / `PostBox` already model "a post fixed to a place" (`PostBox.place`, §1.7): what is missing for
  "Start a post in this group" is a way to open a **new** box with a place (and the group's logo on the author photo,
  and the "Post to" line naming it), plus the `groupId` in `PostDraft`.

### 2.9 Other shared pieces

- `FeedAvatar({photo, initials, size, label})` (`feed/widgets/feed_avatar.dart:14-…`): round photo or initials, asks
  `AppConfig.sizedUpload`. `HomeHeader` (`feed/widgets/home_header.dart:23-134`, `height = LiLook.topBar` L39) and
  `LiStatusShadow` (L139) are Home's bar (shared with Learning and Mentorship).
- `confirm(context, {title, body, action})` (`forum/widgets/forum_sheets.dart:719-746`): the app's yes/no dialog used by
  Join/Leave and Delete post; it is drawn in `AppText` with the action in `AppColors.rose600`, not in `LiType`.
- `showMessage(context, text)` (`core/util/links.dart:80-84`), `showCardMessage` (`card/card_bits.dart:11-16`).
- `TimelineScope.push` / `wrap` (`timeline_scope.dart:35-57`): re-provide the controller and nav to a pushed page or
  sheet (a group page pushed from Home must carry its own scope).

## 3. Pictures: picking, cropping, uploading

### 3.1 Packages (`pubspec.yaml:10-36`)

- Picking: **`file_picker: ^13.2.0`** (L28) only. No `image_picker`, no camera capture, no `image_cropper`,
  `crop_your_image`, `extended_image`, `photo_view`, no pure-Dart `image` package.
- Showing: `cached_network_image: ^3.4.1` (L18), `flutter_svg: ^2.3.0` (L25), `video_player: ^2.11.1` (L36).
- Icons: `lucide_icons_flutter: ^4.0.1` (L22), `material_symbols_icons` (L21; glyphs vanish in release builds, avoid).
- **There is no crop, rotate, zoom-to-frame, straighten, mirror, filter or adjustment code anywhere in `lib/`.** The
  website's group form edits a cover and a logo before upload (`usePictureEditor`, LinkedIn's "Edit logo": crop with
  zoom and straighten, quarter turns, mirrors, seven filters, brightness/contrast/saturation/vignette; `renderEdit`
  draws the file from the same numbers). An app editor has to be written. What the app already does with `dart:ui`
  shows it is possible without a package:
  - `fitForUpload` (`account/widgets/photo_picker.dart:39-76`): `ui.ImmutableBuffer.fromUint8List` →
    `ui.ImageDescriptor.encoded` → `instantiateCodec(targetWidth|targetHeight)` → `toByteData(png)`, shrinking by 0.75
    until under the byte limit; HEIC and oversize pictures become PNG.
  - `certificate_marks.dart` (`learning_exam/certificate_marks.dart:160-168`): `ui.PictureRecorder` + `ui.Canvas` →
    `picture.toImage(w, h)` → `toByteData` - the pattern for drawing a cropped/rotated/filtered picture
    (`canvas.drawImageRect` + `Paint.colorFilter = ColorFilter.matrix(...)`) and encoding it.
  - Pinch/pan precedent: `InteractiveViewer` in the photo viewer (`feed/widgets/post_photo_viewer.dart:198`), the
    document viewer, chapter galleries and comment pictures (`timeline/sheets/comments/comments_view.dart:419`).

### 3.2 Pickers that exist (each returns its own type)

| Picker | Where | Returns | Notes |
|---|---|---|---|
| `pickImageFromDevice()` | `account/widgets/photo_picker.dart:81-85` | `PickedPhoto?` (`account/account_models.dart:568-588`: `bytes, name, mimeType`; `contentType` from the name) | `FilePicker.pickFile(type: FileType.image)` then `fitForUpload` (≤ `maxPhotoBytes` 5 MB L15, longest side `photoMaxSide` 1600 L28). `PhotoPicker` typedef (L12) is the test seam every profile/company screen takes. `photoProblem(file)` (L21-25): "The file is too large. Choose one under 5 MB." |
| `pickEvidenceFromDevice()` | same file L88-95 | `PickedPhoto?` | PDF or picture, no shrinking. |
| `ManagePickers.pickImage({maxBytes})` | `community_manage/community_manage_kit.dart:28-38` (class L23-46) | `UploadFile?` (`partner_console/partner_console_models.dart:518-527`: `name, bytes (Uint8List), mimeType`, `size`) | `pickImageFromDevice` + `fitForUpload(max:)`; `pictureProblem(file, maxBytes:)` (L52-59): "Only PNG, JPG or WEBP images are supported." / "Each image must be N MB or smaller. Compress it or choose a smaller one." - the chapter/council console's banner and logo flow. |
| `pickComposerPhotos()` / `pickComposerVideo()` / `pickComposerDocument()` | `timeline/composer/composer_environment.dart:55-70` | `List<ForumFile>` / `ForumFile?` (`forum/forum_models.dart:461-466`: `bytes, name`) | `FilePicker.pickFiles(type: custom, allowedExtensions: composerPhotoExtensions)`; no shrinking; `ComposerEnvironment` (L33-52) is the test seam (`Provider<ComposerEnvironment>` above the opener). |
| `CatalogPhotoPicker`, `pickPhotoFromDevice` (become a mentor), `PickedUpload` (mentor offerings) | `catalog/catalog_photo_picker.dart:16-23`, `become_mentor/become_mentor_person_forms.dart:22`, `mentor_desk/offerings/offerings_repository.dart:39` | their own types | Not for groups. |

### 3.3 Uploads and purposes (there is no shared upload helper; `lib/core/api/` holds only `api_client.dart` and `api_error.dart`)

Every feature posts `POST /uploads` (multipart field `file`, `?purpose=`) from its own repository:

| Repository | Line | Purpose(s) | Answer kept |
|---|---|---|---|
| `AccountRepository.upload(PickedPhoto, {purpose})` | `account/api_account_repository.dart:118-129` (abstract `account_repository.dart:57-58`) | `avatar`, cover, `credential` (`account/profile/profile_controller.dart:389`), `company`, `employer-kyc` (`account/companies/create_company_controller.dart:556`, `:595`) | `UploadedFile(url, name)` (`account_models.dart:560-566`, `url` = `/uploads/...`) |
| `CompanyRepository.upload` | `company/company_repository.dart:210-221` | `company` (logo, `company_controller.dart:272-275` saves `logoUrl` at once), `verification`, `certification`, `employer-kyc` | `UploadedFile` |
| `CommunityManageRepository.upload(UploadFile, {purpose})` | `community_manage/community_manage_repository.dart:288-296` | `chapter-cover`, `chapter-logo`, `council-cover` (`org_sheets.dart:305`, `:315`, `:552`), `chapter-sponsor` (`content_sheets.dart:108`) | the `url` string; throws `ApiError('Upload failed. Check the file type and try again.')` when none |
| `ApiForumRepository.upload(ForumFile)` | `forum/api_forum_repository.dart:413-441` | `forum-attachment` only (hard-coded, L427) | `ForumAttachment(uploadId, fileName, fileSize, url)` |
| Others | `catalog_repository.dart:138` `catalog`; `library/api_library_repository.dart:195` `document-hub`; `messaging/api_messaging_repository.dart:182` `message-attachment`; `mentorship_my/mentoring_repository.dart:604` `mentorship-resource`; `mentor_desk/offerings/offerings_repository.dart:228`; `partner_console_repository.dart:198` `learning`; `rfq/api_rfq_repository.dart:353` | - | - |

- Groups need `group-cover` and `group-logo` (the website's purposes, CLAUDE.md groups bullet; size and type limits in
  `api_contract.md`). The closest existing flow end to end is the chapter console's: `PictureField(label, helper,
  value, onPick, onRemove, round, uploading, error)` (`community_manage/community_manage_kit.dart:370-…`, drawn in
  `AccountText`/`AppColors` with a rounded preview, not LinkedIn's look) + `_upload(field, purpose, maxBytes, done)`
  (`community_manage/org_sheets.dart:164-181`). The group form instead needs LinkedIn's pencil-on-cover and
  pencil-on-logo (website: each pencil opens the editor, then uploads).
- A group repository should own one `upload(bytes, name, mime, {purpose})` (taking `PickedPhoto` or `UploadFile`
  rather than inventing a sixth type) and return the stored `/uploads/...` path the group's `PATCH` sends as
  `coverUrl` / `logoUrl`.

### 3.4 Drawing stored pictures

- `AppConfig.absoluteUrl(path, {apiBase})` (`core/config.dart:58-62`): `/uploads/x.png` → `<API origin>/uploads/x.png`
  (`uploadsOrigin` L55 strips `/api/v1`).
- `AppConfig.sizedUpload(url, pixels, {apiBase})` (L83-88): appends `?w=<uploadWidthFor(pixels)>` to an own
  `/uploads/*.jpg|png|webp` (`_picture` regex L68); `uploadImageWidths = [64, 128, 256, 512, 1024]` (L66),
  `uploadWidthFor` (L72-73) picks the first width ≥ the drawn pixels. "For drawing a picture small only … never for a
  full-size view" (L81-82). A 48 dp logo at DPR 2.625 asks `?w=128`; a full-width cover (411 dp × 2.625 ≈ 1080 px)
  asks `?w=1024`.
- Users: `ModulePicture` (`modules/module_look.dart:251-262`, with `memCacheWidth`), `FeedAvatar`
  (`feed/widgets/feed_avatar.dart:30-34`), `PostPhotos`/`SinglePhoto` (`timeline/card/post_media.dart:20-…`).
- Banners: `CoverBand(cover:)` + `isProfileCover` (`account/widgets/account_kit.dart:244-…`, L249-…) are for a
  **person's** banner (a preset id or an upload) - the owner's rule (§5) says every person banner goes through them; a
  group's cover is always an upload, drawn with `CachedNetworkImage` + `sizedUpload`, or `AccountImage(source:,
  fallback:)` (`account_kit.dart:145`).
- Demo pictures: `assets/images/demo/councils/cover_*.png` are what `DemoTimelineRepository` uses as group logos
  (`demo_timeline_repository.dart:376`, `:386`, `:397`); `OfflinePictures` (`test/helpers/offline_feed.dart:13-…`)
  maps network file names to bundled assets for widget and golden tests.

## 4. Tests: helpers, goldens, fixtures

### 4.1 Helpers (`test/helpers/`)

| File (lines) | What it gives a Groups test |
|---|---|
| `timeline_harness.dart` (251) | `NavSpy` (L20-51: a `TimelineNav` whose every opener records `(what, arg)`; `of('path')` lists the paths asked - the way to assert "opens `/groups/<slug>`"); `HandTimers`/`HandTimer` (L56-103: the 5 s flush, 60 s poll and 10 ms relation window ticked by hand); `startedTimeline(tester, repository, {timers, clock})` (L107-120: a started controller, disposed at tear-down); `timelineProviders()` (L124-129: the demo controller + a spy nav, as `app.dart` provides them, for shell-level tests); `timelineApp(controller, nav, child, {background})` (L133-143: `MaterialApp` + `TimelineScope` + white `Scaffold`); `settleTimeline(tester)` (L146-149); JSON builders `suggestionJson` (L154-180), **`groupJson(id, name, {members = 12, private, joinApproval = 'ANYONE', signal = 'POPULAR', count, topic})`** (L183-210: a `GroupSuggestionDto` with `slug: 'slug-<id>'`, `visibility`, `listed`, `topics`, `industries`, `location`, `memberCount`, `joinApproval`, `viewerRole`, `viewerStatus`, `score`, `reason`), `railItemJson`/`railJson` (L213-239); `timelineReader` (L242); `byKeyName(key)` (L245); `personOf` (L248-251). |
| `li_phone.dart` (20) | `liPhonePixels` 1080x2400 (L9), `liPhoneSize` 411.43x914.29 dp (L12), `useLinkedInPhone(tester)` (L14-20: physical size, DPR 2.625, text scale 1, reset at tear-down). |
| `fonts.dart` (18) | `loadAppFonts()` (L8-18): every family in `FontManifest.json`; every widget/golden test calls it in `setUpAll`. |
| `feed_fixtures.dart` (559) | `SignedIn` tokens (L12-17); `Handler` (L19); **`FakeForum(routes)`** (L21-60: an `HttpClientAdapter` answering `'METHOD /path'` (no query in the key); `seen`, `calls` ("GET /forum/threads"…), `to(method, path)`; a handler may return a `Future` or `(status, body)`; unknown route → 404); `clientOn(api)` (L62-66, base `http://api.test/api/v1`); `repositoryOn` (L68-69); `member(id, name, {headline})` (L73); `fixtureNow` (L88); `threadCard` (L91), `pollJson` (L138), `replyJson` (L152), `page(rows, {hasNext, total})` (L182); `FeedWorld` (L195); `timelineFixture(file)` (L432, reads `test/fixtures/timeline/` only); `timelineViewerId` (L435); `timelineRepositoryOn(api, {viewerId})` (L438-439); **`timelineCard(id, {kind, words, author, source, reason, images, videos, likes, reactions, myReaction, replyCount, repostCount, audience, age, extra})`** (L443-512: `'group': null` by default, override with `extra: {'group': {...}, 'heldForGroup': true, 'groupPinned': true}`); `timelinePage(rows, {page, limit, hasNext, total, asOf})` (L515-535); `timelineQuietRoutes()` (L538-559, incl. `'GET /groups/suggestions': []`). |
| `forum_fakes.dart` (286) | `forumOn(api, {viewerId})` (L270-271): an `ApiForumRepository` over a `FakeForum`. |
| `account_harness.dart` (221) | `MemoryTokenStore` (L21); `ApiCall` (L40-56: `method, path, query, body`, `key`, `json`); `ApiReply(status, body)` + `ApiReply.refusal(status, message, {code})` (L59-68, for `GROUP.*` refusal codes); **`FakeApi(routes)`** (L76-125: `'METHOD /path'` keys, `calls`, `where`, `count`, `last`, a `gate` Completer to hold answers, `FakeApi.offline`, `throwOffline()` L132); `userJson`/`sessionJson` (L141, L162); `AccountHarness` (L169); `usePhone(tester, {width = 390, height = 844})` (L217). |
| `offline_feed.dart` (516) | `OfflinePictures` (L13-…: bundled pictures for network names; `group(FeedGroupRef?)` L103, `post()` copies `pinned` L154, `group` L168, `heldForGroup` L170 field by field); `OfflineFeed` (L216); **`OfflineTimeline implements TimelineRepository`** (L283-…: wraps a repository for widget/golden tests; `_group(GroupSuggestion)` L321 copies a suggestion field by field). Any new `FeedPost`/`GroupSuggestion` field must be added in these copies or it silently vanishes in tests; any new `TimelineRepository` method must be implemented here. |
| `layout_audit.dart`, `clipped_text.dart` | `LAYOUT_AUDIT=1` sweep (via `test/flutter_test_config.dart:15-41`, writes `build/layout_audit/<file>.txt`); a clipped-text finder. |

### 4.2 Golden conventions (LinkedIn frame)

- File header `@Tags(['golden'])` + `library;` (tags declared in `dart_test.yaml`: `golden`, `live`); `setUpAll(
  loadAppFonts)`; `useLinkedInPhone(tester)`; for a full page also `tester.view.padding = FakeViewPadding(top:
  LiLook.statusBar * LiLook.refDpr)` (`test/golden/timeline_modules_golden_test.dart:117`).
- Draw inside `RepaintBoundary(key: ValueKey('frame'))`, then `final boundary = tester.renderObject<
  RenderRepaintBoundary>(find.byKey(const ValueKey('frame')))`; `await tester.runAsync(() async => image = await
  boundary.toImage(pixelRatio: LiLook.refDpr))`; `await expectLater(image, matchesGoldenFile('goldens/<name>.png'))`
  (`timeline_modules_golden_test.dart:108-112`, `:159-162`; `li_look_golden_test.dart:62`). A finder's own golden
  would be 1x; the boundary at 2.625 lines up pixel for pixel with the emulator captures (1080 x 2400).
- Existing LinkedIn goldens (`test/golden/goldens/`): `li_look_{glyphs_in_place,icons,reactions,top_bar,
  top_bar_states,type}.png`, `timeline_card_*` (6), `timeline_composer_*` (17), `timeline_home_{demo,scrolled}.png`,
  `timeline_modules.png` (a rail + People you may know; **no Groups module golden**), `timeline_people_list.png`
  (retired with its page on 15 Dec 2026),
  `timeline_sheet_*` (9). New group goldens would be `groups_*.png` beside them.
- Refresh: `flutter test --update-goldens --tags golden test/golden/<file>.dart` (header comment of each file).
- Failure images land in `test/golden/failures/`, **280 of them git-tracked** (`git ls-files test/golden/failures`)
  plus untracked ones; they change on every failing run - never stage them (HOME_TIMELINE.md §4).
- Older goldens elsewhere are 390 dp wide at 2x (`usePhone`); the LinkedIn ones are the reference phone.

### 4.3 Fixtures

- `test/fixtures/timeline/` (9 real answers from the local API, signed in as the seeded vendor `timelineViewerId`):
  `groups-suggestions.json` (one public group `ai-development-group-61d439`, read by `timeline_data_test.dart:619-629`),
  `timeline-top.json` (holds real group posts: "Pune Site Heads (preview)" `/groups/pune-site-heads-preview-49f38b`
  and a council-sourced GROUP reason, asserted at `timeline_data_test.dart:76-121`, `:175-176`), `timeline-recent.json`,
  `timeline-public.json`, `timeline-rails.json`, `network-relations.json`, `network-suggestions.json`,
  `forum-reactions.json`, `forum-replies-relevant.json`.
- `test/fixtures/groups/` (45 files, **untracked, written 3 Dec 2026 by the API researcher of this workflow**): one
  `GroupDto` per viewer state (`group-{owner,manager,member,staff,outsider,requested,signedout}-{public,private}.json`,
  `group-member-private-postsheld.json`, `group-not-found-404.json`), the directory (`groups-directory-{member,
  signedout,search,search-two-words,topic}.json`), "Your groups" (`groups-mine*.json`, incl. `-signedout-401`),
  members (`members.json`, `members-{admins,blocked,invited,requests,requests-staff,search,filter-location,
  filter-company-repeated}.json`, refusals `members-outsider-403.json`, `members-outsider-public-403.json`,
  `members-requests-member-403.json`), facets (`members-facets*.json`), glance (`glance-{member,outsider-private,
  signedout-401}.json`), suggestions (`suggestions.json`, `suggestions-guest.json`, `suggestions-signedout-401.json`),
  `invitations.json`. `timelineFixture` reads only the timeline folder: a `groupsFixture(file)` helper (one line,
  beside it in `feed_fixtures.dart` or in a new `test/helpers/groups_fixtures.dart`) is needed.

### 4.4 Tests that pin what Groups must change

| Test | Line | Pins |
|---|---|---|
| `test/notification_openers_test.dart` | hrefs map L39-106; L137-149; L157-163 | every `NotificationKinds.all` kind placed in exactly one of app / staff / web view; one sample href per kind (L148: keys == `all` minus `none`); **counts: 47 in app (44 registered + 3 built-in), 13 staff, 5 web view** - each new group kind moves these numbers. |
| `test/notifications_test.dart` | L366-432 | a hand-copied list of the API's kinds (`api`) that `NotificationKinds.all` must contain; it lacks `group`, `group.manage`, `group.members`, `groups`, `network` today. |
| `test/team_support_wiring_test.dart` | L286-296 | the exact `notificationKindsInWebView` set (5 kinds). |
| `test/timeline_card_test.dart` | L160-176 | the place line: semantics "Visibility: Global • in Pune Site Heads", tap → `nav` `path:/groups/pune-site-heads` (keep `openPath` to keep it green). |
| `test/timeline_modules_test.dart` | L261-327 (routes L43-76) | the module: `module:groups`, "Groups you may like", "1,204 members • Public group", row → `/groups/slug-g1`, Show all → `GroupsModule.directoryPath`, Join → `POST /groups/slug-g1/join` "Joined", admin approval → note dialog (`group-join-note`, `group-join-send`), "Requested", cancel sends nothing, Leave → `POST …/leave`. |
| `test/timeline_data_test.dart` | L84-121, L175-176, L347-351, L519, L619-629 | group mapping (`FeedGroupRef`, `isPrivate`, `sitePath`, `heldForGroup` not repostable, GROUP has no line above, `groupSuggestions` mapping). |
| `test/search_features_test.dart` | L29-65 | unique ids/titles/keywords for every catalogue entry; a `containsAll` list of ids (add `groups` there if added). |
| `test/golden/search_golden_test.dart` | L99 | a fixed list of feature ids drawn in the search golden. |
| `test/search_sources_test.dart` | L44 | the `repositorySources(...)` call (a new required parameter breaks it). |
| `test/role_workspaces_test.dart` | L41, L305 | the member drawer rows `['Company', 'Jobs', 'Learning', 'Mentorship', 'Marketplace', 'Account']`. |
| `test/workspaces_test.dart`, `test/profile_drawer_test.dart`, `test/golden/screens_golden_test.dart` | - | drawer keys (`workspace-<key>`), the `profile_menu` and `discover_sheet` goldens. |
| `test/in_app_screens_test.dart` | L36 | builds the shell with `inAppScreens(viewer:, demo: true)` as the drawer's and Discover's screens. |
| `test/site_pages_test.dart`, `test/site_routes_test.dart` | - | the site router's table (no `/groups` case today). |
| `test/timeline_controller_test.dart`, `test/timeline_screen_test.dart` | - | Home's controller and screen: any change to `TimelineController` (§2.6 Option B/C) runs through these. |

### 4.5 Commands (run in `E:/ICR/icr-mobile`)

`flutter test test/<file>.dart`; everything but live: `flutter test --exclude-tags live`; goldens: `flutter test
--update-goldens --tags golden test/golden/<file>.dart`; `flutter analyze`; `dart format -l 120 lib test`
(HOME_TIMELINE.md §4). Live tests (`test/live/`, tag `live`) need the local API on `http://localhost:3001/api/v1`
(`test/live/live.dart`); there is no groups live test.

## 5. Owner rules that bind a Groups screen

Sources: the owner's memory files `icr-mobile-owner-rules.md`, `mobile-workspace-menu.md`, `mobile-linkedin-groups.md`
(3 Dec 2026), `mobile-linkedin-home.md`, `feedback-portal-change-scope.md`, `feedback-build-only-when-asked.md`,
`mobile-build-target.md` (in the owner's assistant memory for this project, outside the repository), and
HOME_TIMELINE.md §1.
Dates are the owner's.

### 5.1 Decisions for this work (3 Dec 2026, `mobile-linkedin-groups.md`)

1. **Method:** look and behaviour = LinkedIn Android 4.1.1276; data and functions = the portal's groups API and the
   website's group screens (as for Home).
2. **Entry points the owner chose:** a **"Groups" row in the side drawer**, plus post links (the card's place line,
   `/groups/...` links), notifications and search. The owner did **not** pick Home's "Groups you may like" "Show all"
   as an entry point, nor a Discover door (so no new Discover icon or golden). What "Show all" should open is
   therefore still a question (§6 item 9).
3. Member screens were captured on LinkedIn by joining and then leaving one public group; **admin/manage screens
   could not be captured** - design them from LinkedIn's patterns plus the website (`web_behaviour.md`).
4. Debug installs on the emulator are allowed to compare with LinkedIn; **no numbered or release APK until the owner
   says "build"** (`feedback-build-only-when-asked.md`); a build, when asked, points at dev.icr.org.in
   (`mobile-build-target.md`; dev runs portal `main`, which carries the LinkedIn pass since PR #647, per
   `mobile-linkedin-home.md` 2 Dec).

### 5.2 Look

- **LinkedIn-like, all white, dark and light grey text, line breaks (hairlines) instead of boxes, full screen width**
  (6 Nov) - for every new or redrawn screen. On the LinkedIn screens this is `LiLook`/`LiType` exactly
  (HOME_TIMELINE.md §1.2: never `AppText` or `AppText.sp()` there; Roboto 400/600/700 only; ICR's blue #1D63A3 is not
  used, LinkedIn's #0A66C2 is).
- **No borders anywhere - "a thin line break is enough"** (3 Nov): separate blocks with hairlines, not outlined cards
  or boxed options (tints may stay). Existing group code that breaks it: the join note's `OutlineInputBorder`
  (`groups_module.dart:192`); the chapter console's `PictureField` preview box (`community_manage_kit.dart:370-…`).
- **Light only** (13-14 Nov): nothing may follow `platformBrightness`; the dark photo viewer is the one exception the
  owner drew.
- "The standard production design of high-level apps": compact list rows with one action area, not decorative
  badge cards (3 Nov); **no count tiles over a hub** (12 Nov: Chapters, Councils, Events lost theirs - a groups
  directory must not open with a row of figures); **"Most of the data should view in a single view"** (30 Oct) and
  "there is a lot of space wasted" (6 Nov): first screen = the content.
- **A status card with nothing left to do goes** (14 Nov): the website's setup checklist for a group's owners must
  hide once complete and come back when something is missing.
- Pixel parity with LinkedIn Android at the reference phone (Home's bar: "pixel perfect is required", 1 Dec);
  every screen also checked on a tablet (6 Nov: `TabletFrame` centres an 840 dp column from 840 dp of window width).

### 5.3 Words

- **LinkedIn's English, sentence case**, on the LinkedIn screens ("Show all", "Not interested", HOME_TIMELINE.md §1
  decision 3); where LinkedIn has no equivalent, the website's English. The app-wide Title Case pass (the drawer's
  wording from the owner's "Mobile Profile Screen Text Changes" document, 12 Nov: "My Applications", "Manage Team")
  applies to the drawer rows and the older screens, not to these.
- **"My …", never "Your …"** for the member's own things (6 Nov: "My companies", renamed app-wide; the website still
  says "Your companies"). LinkedIn and the website say "Your groups" - the drawer row and the list's title need the
  owner's call (§6 item 4).
- **A tab never repeats the page's title** (9 Nov): inside a tabbed page the bar draws actions/search only.
- **A "My …" page shows only the member's own data** (13 Nov): no global counts, no empty filter rows, no gap left by
  a hidden row - applies to "Your groups" / "Requested".
- "Chapters", not "Regional Chapters" (13 Nov); a finished session reads "Completed", never "Held" (16 Nov) - keep
  ICR's own names when a group screen mentions them.

### 5.4 Behaviour

- **Nothing is "done on the website"** (2 Nov) and **"a row whose page the app lacks is never left hidden: take the
  reference of the Web and do as it is"** (12 Nov): every group page the drawer, a notice, a link or the module opens
  must be native; today all of them open the in-app web view (§1.6, §1.10, §1.11). Only pages the app shows natively
  appear in the drawer (`workspacesFor` drops the rest, `role_workspaces.dart:32-48`).
- **The website on `main` is the reference** ("check the behaviour of the website and do accordingly in app flow",
  2 Nov): pull `origin/main` of `irc-portal` before judging; where the website has nothing, say so - no app-only
  behaviour. Two servers must work (HOME_TIMELINE.md §1.14: tolerate missing fields).
- **Controls that look different must do different things** (2 Nov): e.g. a group's name, its "About" and its
  "Manage group" must not all land on one screen.
- **A tab must not come and go** with data (9 Nov): the group page's tabs and Manage group's sections stay put even
  when empty. **Lists of one kind look alike** (9 Nov): members, admins, requests, invited and blocked lists share one
  row.
- **Comments as LinkedIn's sheet** (13 Nov), **photos as LinkedIn's grid and dark viewer** (14 Nov), **the Like button
  shows the reaction picked** (13 Nov) - all already in the timeline card and sheets; reuse them.
- **No screenshot or download locks** (5 Nov); **payments run in the app** (2 Nov; groups have none).
- **Portal changes for the app only for payments and forum API needs** (`feedback-portal-change-scope.md`, 3 Nov):
  a groups API gap is worked around in the app and written up in `docs/backend-requests/<flow>.md`, not proposed as a
  portal change (a group post's API is the forum's, so a forum gap may be raised).
- **Who can be what must match the website** (6 Nov): show Create group, Manage group, Invite, Pin, approve/decline
  only where `GroupDto.viewer` says the reader may (the website draws its buttons from `viewer`, CLAUDE.md groups
  bullet).
- **Drawer:** the owner's role table (6 Nov late) is the spec for the menu; member rows today are Company, Jobs,
  Learning, Mentorship, Marketplace, Account (16 Nov, `mobile-workspace-menu.md`); "a new native screen for a hidden
  page only needs a `workspacePage` case + `workspaceBuiltPaths` entry (or an `inAppScreens` key) to appear in the
  menus". Where the Groups row sits among them is open (§6 item 4).
- Device checks on LinkedIn are **view only** (never like, comment, post, connect); the owner's own LinkedIn account is
  on the emulator (`mobile-linkedin-home.md`). The one join of 3 Dec (one public group, to capture member screens) was the
  owner's explicit choice and the group was left the same morning (`mobile-linkedin-groups.md`).

## 6. Integration points

Every place Groups must hook in, in the order a builder would wire them. "Shell context" = the `BuildContext` below
`_Home`'s providers that `app.dart` hands to the site router (`_wireShell`, `app.dart:164-167`), the notification
openers (`appNotificationOpeners(shell:)`) and the drawer (`openWorkspaceSection(shellContext, …)`). **A page pushed
with `AppShell.push` or `Navigator.push` sits above `_Home`'s providers** (`FeedController`, `TimelineController`,
`ForumsController`, `JobsController`…; only `ApiClient`, `TokenStore`, `AuthController` and `AssistantController`, which
`IcrApp` provides above `MaterialApp` (`app.dart:80-89`), reach every route). A group screen therefore either builds its
own controller from `ApiClient` (as `chaptersScreen` does, `app_screens.dart:162-178`) or is handed what it needs from
the shell context (as `openPostBySlug(shell, ctx, …)` does, `app_records.dart:135-143`).

1. **Site routes - the hub every other entry point goes through.** No `/groups` route exists (§1.11).
   - Where: `appSitePage` (`app_site_pages.dart:72-346`). Add, before the "Records, by id" switch (L289-316) or in
     it: `/groups` (with `?tab=discover|invitations|requested` and `&q=`), `/groups/<slug>` (with `?tab=about`),
     `/groups/<slug>/manage` (with `?tab=<section>`) and `/groups/<slug>/members`. Take them only when `shell != null`
     if the screens read shell providers (the timeline's controller/nav for post cards, a groups controller), as the
     Career and Hiring routes do (L200, L326). Leave `/mentorship/groups/<id>` (`app_screens.dart:444-449`) untouched;
     it is matched earlier and is a different feature.
   - Alternatively `/groups` alone as an `inAppScreens` key (`app_screens.dart:521+`, the way `/chapters` is, L524):
     self-contained, but then the drawer's `_open` pushes it without the shell (§6 item 4).
   - Opening through `SiteRoutes.inApp` records the page for restoration after Android ends the app
     (`links.dart:39-44` → `ScreenTrail`; the shell reopens it, `app_shell.dart:226-246`). A group page pushed any
     other way should wrap itself in `SitePlace('/groups/<slug>')` (`core/util/screen_trail.dart:15`), as the
     discussion page does (`forum/thread_screen.dart:66`).
   - Docs to keep in step: `docs/WEBSITE_HANDOFFS.md` (lists every path and what it opens, `app_site_pages.dart:68`).
   - Tests: `test/site_pages_test.dart`, `test/site_routes_test.dart`.
2. **The card's place line** (`timeline/card/post_header.dart:183`): already `TimelineNav.openPath(group.sitePath)` →
   `openSitePage` (`timeline_nav.dart:90`). With item 1 in place it opens the native page; **change nothing here**
   (keeps `test/timeline_card_test.dart:160-176` green). `FeedGroupRef.sitePath` (`feed_models.dart:580-584`) already
   gives `/groups/<slug>`. Inside a group's own feed the line is redundant (LinkedIn shows none): see item 12.
3. **Home's "Groups you may like" module** (`timeline/modules/groups_module.dart`): the row (L58) and the title/Show
   all (L31, `directoryPath` `/groups?tab=discover` L21) go through `openPath` too, so item 1 makes them native. Two
   extras: (a) state sync - a join/leave on the group page must reach the module's `GroupSuggestion.state` and back
   (no bus today; `TimelineController._setGroupState` L1438-1441 patches only its three suggestions): add a
   `GroupEvents` broadcast stream like `FollowEvents` (`forum/follow_events.dart:8-16`) and have `TimelineController`
   listen to it (it already listens to `BlockEvents`/`FollowEvents`, L183-187); (b) the note dialog's outlined field
   (L192) breaks the no-border rule (§5.2). The owner did not pick "Show all" as an entry point; what it opens is §6
   item 9.
4. **The drawer's "Groups" row (owner's choice, 3 Dec).** Two ways in, both in the app's drawer code:
   - **(a) A direct row**, opening the groups page in one tap: an `_AccountRow(key: ValueKey('account-groups'), icon:,
     label:, onTap: () => _open('/groups'))` in `_menu` (`profile/profile_drawer.dart:219-285`) beside "My Uploads"
     (L266-271) and "My Forum" (L272-277). `_open(path)` (L157-165) pushes `widget.screens[path]` (the `inAppScreens`
     map, `app.dart:294`) or falls back to `openSitePage` → the resolver (with the shell context). LinkedIn's groups
     page keeps its own bar and tabs; no tab strip is put over it.
   - **(b) A workspace row** (an accordion like Company … Account): `add('groups', …, [WorkspaceItem(…, '/groups'),
     …])` in `workspacesFor` (`workspaces/role_workspaces.dart:63-139`); each item must pass `workspaceOpens`
     (`app_workspaces.dart:170-174`: in `workspaceBuiltPaths` L127-165 with a `workspacePage` case L178-…, or an
     `inAppScreens` key), and opens inside `WorkspaceScreen`'s blue bar and text tab strip
     (`workspaces/workspace_screen.dart`) through `openWorkspaceSection` (`app_workspaces.dart:76-98`), whose
     `carried` providers (L84-93) must then include the groups controller and, for post cards, the timeline's
     controller and nav. The tab strip over a LinkedIn page with its own "Your groups / Requested" tabs repeats
     titles (§5.3).
   - Either way: label/wording and position are the owner's (§8.4 Q1); staff (`isStaff`, `workspaces.dart:55`) get no
     member rows - decide whether they get Groups; tests `test/role_workspaces_test.dart:41,305`,
     `test/workspaces_test.dart`, `test/profile_drawer_test.dart`, golden `profile_menu` in
     `test/golden/screens_golden_test.dart`; doc `docs/screens/profile_menu.md`.
5. **Notifications** (the portal sends `group`, `group.manage`, `group.members`, `groups`; §1.10).
   - `NotificationTarget.parse` (`notifications/notification_target.dart:77-271`): add `case 'groups':` - n==1 →
     `groups` {tab}; n==2 → `group` {slug, tab}; n==3 && s[2]=='manage' → `group.manage` {slug, tab}; n==3 &&
     s[2]=='members' → `group.members` {slug}.
   - `NotificationKinds` (L276-487) four constants with their doc lines, and `all` (L489-500); `_idParam` (L35-70):
     `slug` for the three record kinds (so `recordId` works for `markNotificationsSeen`).
   - Openers: `appNotificationOpeners` (`app_notifications.dart:114-426`) + `appNotificationKinds` (L50-95), each
     opening the native page through item 1 (`site('/groups/…')` or the router) with the shell context.
   - A record page reads its notices on open: `markNotificationsSeen(context, kind, id)`
     (`notifications/notification_seen.dart:19-28`), as the support ticket and interview pages do
     (`app_site_pages.dart:168`, `:342`).
   - Tests and docs: `test/notification_openers_test.dart` (hrefs L39-106, counts L157-163: 44 registered + 3 built-in
     = 47, 13 staff, 5 web view), `test/notifications_test.dart:366-432` (add the four kinds - and `network` - to the
     API list), `test/team_support_wiring_test.dart:286-296` (only if a kind goes to the web view),
     `docs/NOTIFICATION_TARGETS.md`.
   - Side effect: a `/groups/…` link inside a message opens natively too (`messaging/conversation_screen.dart:449-458`
     → `NotificationRouter.openHref`).
6. **Search.** `SearchKind` (`search/search_models.dart:5-30`) + `group` (plural "Groups", singular "Group", an icon) and
   its place in `chips` (L29); a `GroupsSource` beside the others (`search/repository_sources.dart`, list L28-45; one
   request, `GET /groups?search=` per `api_contract.md`), a new parameter on `repositorySources` (breaks
   `test/search_sources_test.dart:44` and `test/live/search_live_test.dart:31` until passed); an opener in
   `appSearchEnvironment.openers` (`app_search.dart:88-97`) that opens `/groups/<slug>` through the site router (the
   search screen's context may sit above the shell's providers, `app_search.dart:73-83`); a groups repository built in
   `_sources` (L117-146) from `ctx.read<ApiClient>()`. The app's own places: a `groups` `AppFeature` in
   `featureCatalogue` (`search/feature_catalogue.dart`, Community block ~L270-310) and `'groups': path('/groups')` in
   `_features` (`app_search.dart:209-275`, next to `'councils'`/`'chapters'` L262-263); mind the Working Councils
   keywords "working groups" (`feature_catalogue.dart:285`). Tests: `test/search_features_test.dart:29-65`,
   `test/golden/search_golden_test.dart:99`, `test/search_screen_test.dart`, `test/search_controller_test.dart`.
7. **The post box: post to a group.** `PostDraft` (`timeline/data/timeline_models.dart:677-801`) gains the group's id
   (sent by `toCreateJson` L742-773; LP/main per `api_contract.md`; not in `toUpdateJson`: a post's place is fixed);
   `PostBox` (`composer/post_box.dart`): a starting place for a new box (today `place` is `editing?.group` only,
   L301-302) and its id in `draft()` (L533-562); `openPostComposer` (`composer/post_composer.dart:43-64`) gains a
   `FeedGroupRef? place` (and the start the group page's "Photo / Video / Poll" buttons need, `ComposerStart` L33
   already has them); `_Head` (L620-752) already writes `box.place?.name` for the audience (L639) - add the group's
   logo on the author's photo if LinkedIn draws it; `showPostSettings` (`composer/post_settings_sheet.dart:14-72`)
   already offers only "Who can comment" with a place (L24). Drafts: `ComposerDrafts`
   (`composer/composer_environment.dart:203-220`) keys one draft per member - key it per member and place, or a group
   box overwrites the Home box's draft. After posting: `_say` already has the held-for-managers sentence
   (L369-370); `TimelineController.createPost` puts the post on top of whichever controller the box was opened under
   (`insertOwnPost` L1233-1240).
   - The website's Home box also offers "Post to … Group ›" (choose one of `GET /forum/groups/mine`): a "Group" row in
     `showPostSettings` for a new, non-repost post, if LinkedIn's Android box has one (`linkedin_groups_spec.md`).
8. **Sharing a group.** "Share via" / "Copy link": `TimelineNav.share` / `copyLink` (`timeline_nav.dart:141-145`,
   impl L200-208) with `AppConfig.sitePage('/groups/<slug>')` (+ the website's share tags, as `postUrl` adds them,
   `timeline_models.dart:178-184`). "Send in a message": the Send sheet is post-bound (`TimelineController.send(item,
   personIds, {note})` builds note + post URL); a group needs `send` generalised to a URL, or
   `MessagingLauncher.withPerson(ctx, userId, message:)` (`messaging/messaging_launcher.dart:89`) per person. "Repost to
   timeline": `openPostComposer` has no initial text (the website opens its box with the group's name and address,
   `initialBody`) - add one (a `ComposerDraft(text:)` seed exists, `composer_environment.dart:174-199`).
9. **What Home's "Show all" and the module rows open** (items 1-3): native once item 1 exists - "Show all" to the
   directory's Discover (`/groups?tab=discover`, the website's) or to "Your groups"? Owner's call (§8.4 Q2).
10. **The group page's posts** (a feed of cards): reuse `LiPostCard` + sheets + comments + post page under a
    `TimelineScope` whose controller holds the group's posts - §2.6 options A/B/C. The read is
    `GET /forum/threads?groupSlug=` (not supported by `ApiForumRepository.threads`,
    `forum/api_forum_repository.dart:59-70`, nor by any timeline call). Card variant (item 12) and labelled action bar
    (§2.4) needed.
11. **Members, admins, requests, invited, blocked lists** (Manage group): rows on `ModuleRow` (§2.7) with the person's
    degree from `TimelineController.relationOf`/`degreeLabelOf` (`timeline_controller.dart:759-777`, batched ≤ 50 ids)
    and Connect from `TimelineController.connect` (L1335-1361) - both only reachable under a `TimelineScope`; the old
    `lib/features/network/` is follow-only and must not be used (`network_models.dart:6`; that follow-only package was
    retired on 15 Dec 2026 and `lib/features/network/` is now My Network: `connections/`, `my_network/`,
    `network_events.dart`, `docs/network/NETWORK.md`). Profile opens through
    `openMemberProfile` (`app_screens.dart:269-270`); Message through `MessagingLauncher.withPerson`.
12. **Group-aware card and menus.** One switch the card, header and menus can read (an inherited `GroupFeedScope`
    like `TimelinePostPageScope`, `post/post_page_scope.dart:7-31`, or a `LiPostCard` parameter): in a group's own
    list - no line above a post (`li_post_card.dart:66`), no X (L73-83), no place line (`post_header.dart:184-192`),
    "★ Admin" by the name (needs `group.authorIsAdmin` read in `ForumJson._group`, `feed/forum_json.dart:273-288`),
    "Pinned by admin" and the "Pin this post" strip (needs `groupPinned` read in `ForumJson.post` L23-85 and a
    `FeedPost` field + `copyWith`), the labelled action bar; menu (`sheets/post_menu_sheet.dart:50-74`): drop "Not
    interested" / "Hide posts by" (timeline-only) and add the manager rows (Pin / Unpin; others per
    `web_behaviour.md`) - or hand a group menu in through `CardSheets` (`card/card_sheets.dart:19-40`).
13. **Providers** (`app.dart:210-273`): one `ChangeNotifierProvider<GroupsController>` per session (keyed with `_Home`
    on user and company, `app.dart:130-133`), created lazily and never started at sign-in (the API's 120 requests a
    minute; `app_shell.dart:132-134`). Re-provide it wherever a pushed route needs it (`openWorkspaceSection` carried
    list, `app_workspaces.dart:84-93`; a `GroupsScope.push` like `TimelineScope.push`, `timeline_scope.dart:43-57`).
14. **The shell** (`shell/app_shell.dart`): no new tab (`AppTab` and the bar are fixed, `icr_bottom_nav.dart:6`,
    L47-54). Group pages are pushed (`AppShell.push`, L70-80) with or without the bottom bar: chapters keep it with
    `communityFrame` = `ShellPage(tab: AppTab.home)` (`app_community_manage.dart:36`; `shell_page.dart:12-43`), the
    timeline's pushed pages do not (post page, People you may know). Follow LinkedIn's capture. Back pops normally;
    the reaction picker overlay is already handled (`app_shell.dart:322-325`).
15. **Member profiles** (`account/members/member_profile_screen.dart`): LinkedIn's profile shows a member's groups
    (Interests → Groups) but `GET /members/:id` carries none (`PublicMemberProfileDto`, portal
    `packages/shared/src/dto.ts:3901-3946`). Nothing to hook until the API has it; if added, the screen's
    callback set (L38-81, `onOpenChapter`/`onOpenCouncil` L69-70) and `_groups` (L414-448, today chapters and councils)
    are where it goes - rename the method to avoid confusion (§8.3). Write the gap up in `docs/backend-requests/`
    (portal-scope rule, §5.4).
16. **Saathi** (optional): app-side suggestion chips live in `assistant/assistant_models.dart` (e.g.
    `AssistantSuggestion.page('Group Sessions', '/mentorship/groups')` L185); a "Groups" chip would open `/groups`
    through the same router. The portal's `ASSISTANT_TOPICS` is the website's catalogue.
17. **External links** (WhatsApp, email): the app registers no intent filter for `https://icr.org.in/groups/…`
    (`android/app/src/main/AndroidManifest.xml:29-84` - only the launcher, the auth callbacks and outgoing schemes), so
    a shared group link opens the browser. Out of scope unless the owner asks for app links.

## 7. Reuse candidates

"As is" = usable from a group screen without editing the file. Otherwise the change it needs.

| # | Candidate (path:line) | Reuse for | As is? / what it needs |
|---|---|---|---|
| 1 | `LiLook`, `LiType`, `liParagraph` (`timeline/look/li_look.dart:12-590`) | every group screen | As is for colours/lengths; **new `LiType` roles** for a page title, section headings, page tabs, the Admin/Pinned chips (§2.1). |
| 2 | `LiIcon` + `LiGlyph` (`timeline/look/li_icons.dart:16-169`, art `_artOf` L303-…) | every glyph | As is for the 39; **new glyphs** (lock, people/group, bell-off/ringing, pin, star, info, gear, leave, invite, location, filter/sort, camera) = enum value + `_artOf` case each; `li_look_icons.png` golden moves. |
| 3 | `ReactionArt`, `ReactionBadge`, `ReactionFaces` (`timeline/look/reaction_art.dart:18-153`) | reactions on group posts | As is. |
| 4 | `TimelineScope` + `TimelineNav` (`timeline/timeline_scope.dart:17-103`, `timeline/timeline_nav.dart:52-209`) | everything the card and sheets open (profile, company, paths, Messages, video, report, block, share, copy) | As is: wrap the group page's subtree in a `TimelineScope(controller:, nav:, observeLifecycle: false)`; build the nav with `TimelineNav.app(openProfile: openMemberProfile, …)` as `app.dart:172-176` does, or read the shell's. |
| 5 | `TimelineController` (`timeline/timeline_controller.dart:173-1884`) | holding and patching a group's posts, comments, reactions, polls, relations, Connect | Option A (§2.6): as is, over a `GroupFeedRepository implements TimelineRepository` delegating to `ApiTimelineRepository` (page from `/forum/threads?groupSlug=` with a non-null `asOf`; no modules, updates or signals; `createPost` adds the group id). Option B/C change the class (§2.6). |
| 6 | `LiPostCard` and its parts (`timeline/card/`, §2.4) | the group feed's cards | Needs a group-list variant (no line above, no X, no place line, "★ Admin", "Pinned by admin", "Pin this post" strip, labelled bar) - a parameter or an inherited scope read in `li_post_card.dart:58-145`, `post_header.dart:139-214`. `ForumJson` must read `groupPinned` and `group.authorIsAdmin` (`feed/forum_json.dart:23-85`, L273-288) and `FeedPost`/`FeedGroupRef` must carry them (`feed/feed_models.dart:558-585`, L688-1018, `copyWith`). |
| 7 | `PostActionBar` (`timeline/card/action_bar.dart:37-126`) | the group feed's bar | Needs a labelled variant (glyph over word, equal columns - the structure of `forum/widgets/thread_header.dart:444-565` in `LiLook`); make `_LikeItem` (L129-202) reusable or put the variant in the same file. |
| 8 | `CardSheets` (`timeline/card/card_sheets.dart:19-40`) | swapping the ⋮ menu for a group's | As is: `Provider<CardSheets>.value(CardSheets(menu: …))` above the group list. |
| 9 | `postMenuItems` / `showTimelinePostMenu` (`timeline/sheets/post_menu_sheet.dart:50-138`) | a group post's ⋮ | Needs a group context: drop "Not interested"/"Hide posts by" (as it does on the post page via `TimelinePostPageScope`, L117-118) and add the manager rows; `PostMenuItem` (L19-36) gains values. |
| 10 | Comments sheet + session + rows (`timeline/sheets/comments_sheet.dart:21-…`, `sheets/comments/*`) | comments on group posts | As is under a `TimelineScope` whose controller holds the post (bound to the concrete `TimelineController`). |
| 11 | Repost, Send, Reactions sheets (`repost_sheet.dart:23`, `send_sheet.dart:43`, `reactions_sheet.dart:25`) | the same on group posts | As is (Repost appears only on `repostable` posts: never a private group's, `feed_models.dart:900`). Send is post-bound: sharing a **group** by message needs `TimelineController.send` generalised to a URL (L1457-…). |
| 12 | `TimelinePostScreen` + `openTimelinePost(BySlug)` (`timeline/post/timeline_post_screen.dart:25-161`) | a group post's own page | As is under the scope; group-aware menu rows per #9. |
| 13 | `openPostComposer` / `PostComposerScreen` / `PostBox` (`timeline/composer/post_composer.dart:43-…`, `post_box.dart:55-…`) | "Start a post in this group", "Repost to timeline" | Needs a starting place (`FeedGroupRef`) for a new box, the group id in `PostDraft` (`timeline_models.dart:677-801`), drafts keyed per member and place (`composer_environment.dart:203-220`), an initial text for "Repost to timeline". |
| 14 | `showComposeSheet`, `ComposeSheetTitle`, `ComposeSheetRow`, `ComposeSheetButton` (`timeline/composer/composer_sheets.dart:10-179`) | group sheets (Share menu, "…", join rules, type, who can post, filters) | As is - provider-free. |
| 15 | `LiMenuRow`, `LiSheetPill`, `LiSheetHandle`, `LiSheetFrame`, `liToast` (`timeline/sheets/sheet_shells.dart:61-340`) | rows and buttons in any sheet | As is (provider-free). **`showLiSheet` (L35-57) is not**: it throws without `TimelineController`/`TimelineNav` above; use it only under a `TimelineScope`, or add a provider-free twin. |
| 16 | `ChoiceMark`, `CommentScopeChoice` (`post_menu_sheet.dart:253-335`) | single-choice settings with Save | `ChoiceMark` as is; `CommentScopeChoice` is the pattern to copy (it is comment-specific). |
| 17 | Module look: `ModuleRow`, `ModulePicture`, `LiPill`, `LiTextBox`, `LiReasonLine`, `ModuleDivider`, `ModuleCard`, `PillPlacement` (`timeline/modules/module_look.dart:17-463`) | directory rows, "Your groups", members/admins/requests/invited/blocked rows, suggestion modules | As is (provider-free; picture asks `sizedUpload`). |
| 18 | `GroupRow`, `JoinPill`, `askToJoinNote` (`timeline/modules/groups_module.dart:37-211`) | directory and "Groups you may like" rows | `askToJoinNote` as is (but drop the field's border, L192). `GroupRow`/`JoinPill` read `TimelineController.joinGroup/leaveGroup` from context (L81, L92) and take a `GroupSuggestion` with three states: to serve the directory they need the join/leave actions passed in (or a groups controller) and a model with invited/owner/manager/blocked states. |
| 19 | `GroupSuggestion` + `ApiTimelineRepository._group` (`timeline_models.dart:511-589`, `api_timeline_repository.dart:283-316`) | the directory card's model and mapping | The mapping's `joinApproval` fallback for a server without it (L295-301) and `viewerStatus` reading (L310-314) carry over; the class lacks `listed`, `topics`, `industries`, `viewerRole`, `score` (all in `groupJson`, `test/helpers/timeline_harness.dart:183-210`). A groups feature model should own the card, with the suggestion as a view of it. |
| 20 | `FeedGroupRef` (`feed/feed_models.dart:556-585`) | a post's place | As is, plus `authorIsAdmin`; fix the stale `logo` comment (L576). |
| 21 | `PersonRow`/`ConnectPill` (`timeline/modules/people_module.dart`) | People you may know inside a group page ("Member highlights", connections in the group) | `ConnectPill` as is for a `PersonSuggestion`; a group member is a different model - build a member row on `ModuleRow` and call `TimelineController.connect`/`withdraw` (L1335-1379). |
| 22 | `PeopleYouMayKnowScreen` (`timeline/modules/people_you_may_know_screen.dart:23-261`; retired 15 Dec 2026, My Network D15: the template now lives in My Network's lists, `lib/features/network/my_network/connections/`) | the template for every paged LinkedIn list page | Copy its structure; make `_PageBar` (L179-223), `_Spinner` (L225-231), `_Notice` (L233-261) public (or one shared `LiPageBar`). The post page's `_BackBar` (`timeline_post_screen.dart:164-190`) is the same bar without a title. |
| 23 | `TimelineScreen` privates (`timeline/timeline_screen.dart:413-845`): `_WholePixels`, `_Skeleton`/`_SkeletonCard`, `_Foot`, `_ErrorState`, `_EmptyState`, `_Notice`, `_OutlinedPill`, `_FilledPill`, `_SignalProbe` | a group feed screen's whole-pixel cards, loading skeleton, foot, error and empty states | Need to be public (or moved to a shared file); the words are Home's ("You have seen every post on your timeline.") and need group variants. |
| 24 | `ClampedWords` + `LiWordsStyle.card` + `postRunsFromHtml`/`postRunsFromPlain` (`timeline/card/clamped_words.dart:12-…`, `card/post_text.dart:88-210`) | About, rules, description with "… more" | As is (provider-free). |
| 25 | `pickImageFromDevice`, `fitForUpload`, `photoProblem`, `PhotoPicker` (`account/widgets/photo_picker.dart:12-95`); `ManagePickers.pickImage`, `pictureProblem` (`community_manage/community_manage_kit.dart:23-59`) | cover and logo picking | As is; an editor (crop/rotate/filters) is new code on `dart:ui` (§3.1). |
| 26 | Uploads (`account/api_account_repository.dart:118-129`, `community_manage/community_manage_repository.dart:288-296`) | `group-cover`, `group-logo` | No shared helper; copy the 10-line multipart post into the groups repository. |
| 27 | `confirm()` (`forum/widgets/forum_sheets.dart:719-746`) | Leave group, Withdraw request, Remove member | As is (already used by Join/Leave), but drawn in `AppText` with a rose action; LinkedIn's leave dialog was captured (`mobile-linkedin-groups.md`, `li/groups/m*`) - a `LiType` dialog may be wanted. |
| 28 | `markNotificationsSeen` (`notifications/notification_seen.dart:19-28`) | reading a group's notices on open | As is. |
| 29 | `MessagingLauncher.withPerson` (`messaging/messaging_launcher.dart:89`), `openMemberProfile` (`app_screens.dart:269-270`) | Message / open a member | As is. |
| 30 | `SessionViewer` / `viewerOf` (`feed/session_viewer.dart`) | the reader's photo on the group's post box and in rows | As is. |
| 31 | `FollowEvents` / `BlockEvents` (`forum/follow_events.dart:8-16`, `account/members/block_events.dart:8-16`) | the pattern for a `GroupEvents` bus; dropping blocked members from member lists | As is. |
| 32 | Test helpers: `NavSpy`, `HandTimers`, `startedTimeline`, `timelineApp`, `settleTimeline`, `groupJson`, `byKeyName` (`test/helpers/timeline_harness.dart`); `FakeForum`, `clientOn`, `timelineCard(extra: {'group': …})`, `timelinePage`, `timelineQuietRoutes` (`test/helpers/feed_fixtures.dart`); `FakeApi`, `ApiReply.refusal(code:)` (`test/helpers/account_harness.dart`); `useLinkedInPhone`, `loadAppFonts`; `OfflineTimeline` | group tests and goldens | As is; add `groupsFixture(file)` for `test/fixtures/groups/` and JSON builders for `GroupDto`/members (the fixtures show the shapes). |

## 8. Risks

### 8.1 Files several builders would touch (assign each to one owner, as HOME_TIMELINE.md §4 does)

| File | Why more than one builder needs it |
|---|---|
| `lib/app.dart` (411) | providers (a groups controller), `_timelineNav`, `AppActions.composePost`, the drawer's arguments. |
| `lib/app_site_pages.dart` (399), `lib/app_screens.dart` (679) | every `/groups…` route; `inAppScreens`; `openMemberProfile`; the mentorship `/mentorship/groups` case beside it. |
| `lib/app_notifications.dart` (451), `lib/features/notifications/notification_target.dart` (501) | four new kinds, their openers, `NotificationKinds.all`; pinned counts in two tests. |
| `lib/app_search.dart` (275), `lib/features/search/{search_models,repository_sources,feature_catalogue}.dart` | a new `SearchKind`, a source, an opener, a feature id. |
| `lib/features/profile/profile_drawer.dart` (1,391), `lib/features/workspaces/role_workspaces.dart` (394), `lib/app_workspaces.dart` (377) | the Groups row; `workspaceBuiltPaths`/`workspacePage`; carried providers; the `profile_menu` golden. |
| `lib/features/timeline/timeline_controller.dart` (1,884) | Options B/C of §2.6; `GroupEvents`; `send` by URL; any group list kept beside Home's. Every Home test runs through it. |
| `lib/features/timeline/data/timeline_models.dart` (889), `timeline_repository.dart` (173) + `api_timeline_repository.dart` (599) + `demo_timeline_repository.dart` (1,203) + `test/helpers/offline_feed.dart` (`OfflineTimeline`, 516) | `PostDraft.groupId`; any new `TimelineRepository` method must be implemented in all three implementers (`ApiTimelineRepository`, `DemoTimelineRepository`, `OfflineTimeline`; `_GoldenTimeline` in `test/golden/timeline_sheets_golden_test.dart:254` extends the demo). |
| `lib/features/feed/feed_models.dart` (1,076), `lib/features/feed/forum_json.dart` (457), `test/helpers/offline_feed.dart` (`OfflinePictures.post`, L154-170) | new `FeedPost`/`FeedGroupRef` fields (`groupPinned`, `authorIsAdmin`) and `copyWith` for `group`/`pinned`/`heldForGroup`; the offline copy drops any field not added there. `ForumJson` is shared by Home, the Forums tab and the discussion page. |
| `lib/features/timeline/card/{li_post_card,post_header,action_bar}.dart`, `sheets/post_menu_sheet.dart` | the group-list variant, the labelled bar, manager rows - all owned by the Home card/sheets builders and covered by `timeline_card_test.dart`, `timeline_sheets_test.dart` and 15 goldens. |
| `lib/features/timeline/composer/{post_box,post_composer,post_settings_sheet,composer_environment}.dart` | the group target, drafts per place, initial text; 17 composer goldens. |
| `lib/features/timeline/look/{li_look,li_icons}.dart` | new type roles and glyphs; `li_look_*` goldens and `test/li_look_test.dart` (checks glyph ink boxes). |

### 8.2 Technical risks

1. **Providers above pushed routes.** `_Home`'s providers are invisible to any route pushed on the app's navigator
   (§6 preamble). A group screen built from `inAppScreens` or `AppShell.push` that calls
   `context.read<TimelineController>()` throws `ProviderNotFoundException`; so does `showLiSheet`
   (`sheet_shells.dart:36-37`) and every card/sheet entry point outside a `TimelineScope`. Every way in must carry a
   scope (shell context, or the screen's own controller).
2. **`loadMore` needs `asOf`.** A sibling `TimelineController` over a repository that returns `asOf: null` never loads
   page 2 (`timeline_controller.dart:514`), and a non-null `asOf` starts the 60 s `updates()` poll while visible
   (L641-644) unless `updates()` answers 0 or 404 without a request.
3. **Two copies of a post** (Option A): a Like, comment count or poll vote made on the group page is not seen by Home's
   card (and vice versa) until a re-read; deleting a post on one leaves it on the other. Only blocks and follows travel
   between controllers today (`BlockEvents`, `FollowEvents`).
4. **Rate limit**: 120 requests a minute per route per IP (HOME_TIMELINE.md §1.15). A group page reads the group, its
   posts, glance/members/admins, suggestions, the authors' relations (batched ≤ 50) and, with Option A, its own probe
   and following list; opening several groups in a row can hit 429 ("Too many requests. Wait a minute and try
   again.", `core/api/api_error.dart:36`).
5. **Two servers.** The app runs against dev.icr.org.in (portal `main`) and the local API (`feat/linkedin-pass`);
   group fields differ between them (e.g. `joinApproval` absent on an older `main`, handled at
   `api_timeline_repository.dart:298-299`). Tolerate every missing field (HOME_TIMELINE.md §1.14) and check
   `api_contract.md` for which group routes exist where.
6. **Model gaps that silently do nothing**: `groupPinned` and `group.authorIsAdmin` are not parsed
   (`forum_json.dart`); `FeedPost.copyWith` cannot change `group`, `pinned`, `heldForGroup`, `pending`
   (`feed_models.dart:996-1015`), so a pin, unpin or release patched through `_patch` would not redraw.
7. **Drafts collide**: one draft per member (`composer_environment.dart:203-220`); a group box and the Home box
   overwrite each other's draft.
8. **The post box always leads Home**: `createPost` → `insertOwnPost` on the controller in scope; a group post written
   from Home's box (if "Post to … Group" is added) leads Home's feed and not the group's list until it is read.
9. **`TimelineScreen` is not reusable**: its useful parts are private and its words are Home's (§2.6, §7 #23).
10. **Icons**: `material_symbols_icons` glyphs vanished in Android release builds - `school` and, fittingly, `group`
    drew as nothing (tree shaking; `shell/icr_bottom_nav.dart:39-42`); use `LiIcon` (new glyphs) or `Icons.*`/Lucide
    only where the kit allows.
11. **No image editor and no camera picker** (§3.1): the website's crop/filter step for cover and logo is new work;
    `file_picker` gives no in-picker crop.
12. **Tests pinned to today's tables** (§4.4): notification kind counts (47/44/13/5), the API kinds list, the drawer's
    six rows, search ids, `repositorySources`' parameters; every one fails until updated in the same change.
13. **Goldens**: exact-pixel, platform-sensitive; failure images are git-tracked (280) - never stage
    `test/golden/failures/*`; new LinkedIn goldens must use `useLinkedInPhone` + `toImage(pixelRatio:
    LiLook.refDpr)`.
14. **External links** open the browser (no app links, §6 item 17); a shared group link from outside never reaches
    the native page.
15. **Portal scope**: a groups API gap is worked around and written up, not fixed in the portal (§5.4) - e.g. member
    groups on a profile (§6 item 15).

### 8.3 Naming clashes (not member groups)

| Name | Where | What it really is | Advice |
|---|---|---|---|
| `MemberGroup` | `account/account_models.dart:636-646` (used by `MemberProfile.chapters`/`councils` L711-712, `member_profile_screen.dart:415`) | a chapter or council chip on a profile (`slug, name, city`) | The portal's Prisma model for groups is also `MemberGroup`; do not reuse the name in the app (or rename this one `CommunityRef`). |
| `_groups(MemberProfile m)` | `account/members/member_profile_screen.dart:414-448` | the profile's "Chapters & Councils" card | Rename if a real Groups card is added. |
| `GroupScreen`, `GroupController`, `PaperEntry`, `BundleRedeemOutcome` | `learning_assess/group_screen.dart:33`, `group_controller.dart:10, 57, 307` | an assessment programme / mock subject ("paper group") page | Do not name member-group classes `GroupScreen`/`GroupController`; `lib/app_site_pages.dart:34` and `lib/app_notifications.dart:24` import `open_group.dart` (it does not re-export `GroupScreen`, but a future export would collide). |
| `GroupCard`, `GroupGridRow` | `learning_assess/widgets/group_card.dart:19, 158` | the paper group's catalogue card | Pick another name for a member group's card. |
| `openPaperGroup` | `learning_assess/open_group.dart:27` (routes `app_site_pages.dart:233, 239`) | opens a paper group | - |
| `openGroupSessions`, `openGroupSession`, `GroupSessionsScreen`, `GroupSessionCard`, `GroupSessionScreen` | `mentorship_my/group_sessions_screen.dart:23, 49, 92, 275, 338` | mentoring group sessions | Distinct prefix; route `/mentorship/groups/<id>` (`app_screens.dart:448-449`), drawer path `/mentorship/groups` (`workspaces/workspaces.dart:82`, `app_workspaces.dart:138`, `:215`). |
| `GroupSessionController`, `GroupSessionsController` | `mentorship_my/group_session_controller.dart:12, 133` | the same | `GroupsController` (plural) is close to `GroupSessionsController`; keep names unmistakable. |
| `GroupSessionComposer` | `mentor_desk/offerings/group_form.dart:47` | a mentor's group session form | - |
| `MessagingLauncher.forGroupSession`, `groupSessionHref` | `messaging/messaging_launcher.dart:130`, `messaging/messaging_context.dart:24` | a group session's thread | - |
| `NotificationKinds.mentorshipGroupSession` (`'mentorship.groupSession'`) | `notifications/notification_target.dart:350-351` | the same | New kinds are `group`, `group.manage`, `group.members`, `groups` (the portal's). |
| `SearchGroup`, `GroupStatus` | `search/search_models.dart:68-112` | one source's result section | A new `SearchKind.group` sits beside them; do not confuse. |
| `group_sessions` feature id, `AssistantSuggestion.page('Group Sessions', …)` | `search/feature_catalogue.dart:227-234`, `app_search.dart:254`, `assistant/assistant_models.dart:185` | mentoring | A `groups` id is free. |
| `FeedGroupKind`, `FeedGroupRef`, `TimelineReason.group`, `SuggestionSignal.group`, `GroupSuggestion`, `GroupJoinApproval`, `GroupSignal`, `GroupJoinState`, `GroupJoinOutcome`, `TimelineModuleKind.groups` | `feed/feed_models.dart:556-585`; `timeline/data/timeline_models.dart` (§1.2); `timeline_controller.dart:21` | **real member-group types already in the app** (also chapters/councils for `FeedGroupKind`) | Reuse or move them into the groups feature; do not create parallel enums with the same meaning. |
| `test/mentoring_groups_test.dart`, `test/mentor_offerings_groups_test.dart` | `test/` | mentoring tests | Name new tests `groups_*_test.dart` (free); goldens `groups_*.png` (free); folder `lib/features/groups/` (free). |
| Flutter's `RadioGroup` (used in forum sheets), regex `m.group(n)` | many | language/framework | Grep noise when searching "group". |

### 8.4 Open questions for the owner or the lead

1. **The drawer row**: a direct row (opens the groups page in one tap, beside My Uploads / My Forum) or a seventh
   accordion row among Company … Account? Its word: "Groups" (the owner's) - and its list title "My groups" (the
   owner's "My …" rule) or "Your groups" (LinkedIn's and the website's)? Do ICR staff get it?
2. **Home's "Show all" and the module's title row**: the owner did not choose them as an entry point, but they exist
   and today open the website (`/groups?tab=discover`). Native Discover, native "Your groups", or remove the footer?
3. **Bottom bar on group pages**: keep ICR's bar (as chapters do with `communityFrame`) or a bare LinkedIn page (as the
   timeline's post page)? LinkedIn's capture decides the look; the owner decides whether ICR's bar stays.
4. **Reuse strategy for the group feed** (§2.6): a sibling controller (fast, two copies of a post), one controller
   with two lists, or a shared interface? This decides which Home files group builders may edit.
5. **"Post to … Group" in Home's post box** (website parity) - wanted on the phone, or only "Start a post in this
   group" on the group page?
6. **Cover/logo editor**: build LinkedIn's crop/filters/adjustments editor (no package today), or upload as picked
   (with `fitForUpload`) first?
7. **Member groups on a profile**: LinkedIn shows them; the API sends none. Leave out, or write up a backend request?
