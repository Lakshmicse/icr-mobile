# ICR website timeline: how it behaves today (the behaviour the app's Home must match)

Source: portal `E:/ICR/irc-portal`, branch `feat/linkedin-pass` @ `ed647540` (read-only; nothing edited).
All frontend paths below are under `E:/ICR/irc-portal/frontend/src/` unless written in full. English copy is quoted from
`frontend/messages/en/<namespace>.json` as `namespace.Group.key` = "value" (apostrophes and ellipses exactly as stored: `’` and `…` are the typographic characters).

---

## 0. Units, tokens, API basics (needed to read every number below)

- MUI spacing unit = **8px** (`packages/ui/src/theme/tokens.ts:12`). So `px: 1.5` = 12px, `py: 0.25` = 2px, `spacing={0.5}` = 4px.
- `sx.borderRadius: n` = **n × 4px** (`shape.borderRadius = tokens.radius.sm = 4`). So `borderRadius: 2` = 8px, `1` = 4px, `3` = 12px. Strings like `'8px'`, `999` are literal.
- Text styles (`packages/ui/src/theme/textStyles.ts:33-44`), font = system UI stack (`SYSTEM_UI_FONT`, line 27):

  | style | size / line height | weight | ink (light mode) |
  |---|---|---|---|
  | heading | 20 / 25px | 600 | rgba(0,0,0,0.9) |
  | title | 16 / 20px | 600 | rgba(0,0,0,0.9) |
  | body | 14 / 20px | 400 | rgba(0,0,0,0.9) |
  | small | 12 / 15px | 400 | rgba(0,0,0,0.9) |
  | muted | 12 / 15px | 400 | rgba(0,0,0,0.6) |

- Palette (`packages/ui/src/theme/tokens.ts:37-66`, `index.ts:41-60`): primary `#32629E`; secondary `#13426D` (initials-avatar background everywhere below); page background `#F4F2EE`; paper `#FFFFFF`; divider `#E2E8F0`; text.primary `#334155`; text.secondary `#64748B`; success `#10B981`; warning `#D97706`; error `#BA1A1A`.
- Post cards: `Card variant="outlined"` = 1px divider border, **8px radius**, **no shadow** at rest or hover. The whole timeline column forces `.MuiCard-root { borderRadius: 8px }` (`components/timeline/TimelinePage.tsx:312`).
- API base: `http://localhost:3001/api/v1`, bearer JWT. Upload paths (`/uploads/<file>`) are made absolute against the API origin (`lib/uploadSrc.ts`); a resizable picture (`.jpg/.jpeg/.png/.webp`) may take `?w=` snapped up to **64, 128, 256, 512, 1024** (`packages/shared/src/upload-images.ts:62`). Avatars ask for size×2.
- Paginated envelope everywhere: `{ data: T[], meta: { page, limit, total, totalPages, hasNext, hasPrev } }` (`packages/shared/src/pagination.ts`).

---

## 1. Where the timeline is drawn

- **Home page `/`** (`components/home-feed/HomeFeedLanding.tsx:46-82`): three-column `FeedFrame`; centre column = optional `WelcomeCard` (newcomers, first month) then `<TimelineFeed visitorRows={SHOWCASE_ROWS} />` (line 73). While the session is still loading, a centred spinner in a 240px-tall box (lines 67-71).
- **`/timeline`** (`components/timeline/TimelinePage.tsx:357-386`, sign-in required): same `TimelineFeed` (no visitor rows), with a left rail (profile card, "What your timeline has learned", "Hashtags you follow") and a right rail ("Trending on ICR", "Who to follow", footer links). The rails are not part of LinkedIn's Android Home.
- Column widths on desktop: left 225, centre **555**, right 300, gutter 24 (`lib/layout.ts:69-82`); header height `HEADER_H` = 60 (`lib/layout.ts:52`).
- `TimelineFeed` = `components/timeline/TimelinePage.tsx:144-354`. Top-to-bottom it renders: a visually hidden `<h1>` (`timeline.TimelinePage.heading` = "Your timeline"; visitor `headingPublic` = "Posts from the ICR community", lines 314-316) → the **Start a post** card (`ShareUpdateCard timeline`, line 317) → the **Sort by** line (lines 319-323) → the sticky **new posts** pill when there is one (325-338) → the list (340) → two snackbars (341-350).
- Each post on a member's feed is `TimelineCard` (`components/timeline/TimelineCard.tsx`) wrapping the shared `ThreadCard` (`features/forum/components/ThreadCard.tsx`). A visitor gets bare `ThreadCard`s.
- Posts sit **4px apart** (`<Stack spacing={0.5}>`, TimelinePage.tsx:235); the rows between posts are siblings in that same stack, so also 4px from their neighbours.

---

## 2. Feed mechanics

### 2.1 First load
- Member: `useTimeline(sort, 'all', true)` (`features/timeline/api.ts:42-64`) → `GET /timeline?sort=top&page=1&limit=10`. `scope` is never sent for the "all" feed (line 51); `asOf` is not sent on page 1. Page size `PAGE_SIZE = 10` (api.ts:18).
- Visitor: `usePublicTimeline(sort)` (api.ts:71-85) → `GET /timeline/public?sort=top&page=1&limit=10` (public route, server-cached 60 s for first pages: `backend/src/modules/timeline/timeline.controller.ts:36-42`).
- Response `TimelinePageDto` (`packages/shared/src/timeline.ts:157-159`) = paginated `TimelineItemDto[]` + `asOf` (ISO, the moment page 1 fixed). `TimelineItemDto` = the forum card `ForumThreadCardDto` (`packages/shared/src/dto.ts:4795-4911`) + `timeline: TimelineReasonDto` (`timeline.ts:130-149`).
- Loading state: centred `CircularProgress` (default 40px) in a box min-height 240px (TimelinePage.tsx:286-289).

### 2.2 Paging, `asOf`, duplicates, end
- Next page param (api.ts:60-61): when `meta.hasNext`, `{ page: meta.page + 1, asOf: <asOf of the page just read> }`; else none. So pages 2+ send `GET /timeline?sort=…&page=N&limit=10&asOf=<ISO>`.
- Server (`backend/src/modules/timeline/timeline.service.ts:526-560`): page 1 ranks and freezes the whole ordered list (key `member|userId|sort|scope|asOf`, in-memory `FrozenOrders`, max 200 lists, **30 min TTL**, `frozen-orders.ts:13-19`); later pages are slices of that frozen list; only posts with `createdAt <= asOf` are in it. A miss (restart / other process / >30 min) re-ranks with seen counts as of `asOf`.
- Client de-duplicates by post id across all pages, keeping the first occurrence (TimelinePage.tsx:157-168).
- Trigger: one `IntersectionObserver` on a 1px sentinel after the last row, `rootMargin: 240px`; when it intersects and nothing is being fetched → `fetchNextPage()` (TimelinePage.tsx:194-206, sentinel 269).
- While the next page loads: a 22px spinner centred with 16px above and below (270-274).
- End of feed (member only, when `!hasNextPage`): `timeline.TimelinePage.caughtUp` = "You have seen every post on your timeline." — body style, text.secondary, centred, 16px vertical padding (278-282).

### 2.3 "Sort by: Top ▾"
- `SortBy` (TimelinePage.tsx:52-121), placed with 4px above and below (`my: 0.5`, 319-323). A hairline divider fills the line's start, then a borderless button: `timeline.TimelinePage.sortByValue` = "Sort by: <strong>{value}</strong>" in the muted style (12px, soft ink) with the value in text.primary weight 600, then a 16px caret (KeyboardArrowDownRounded). Button min-height 16px, 4px horizontal padding, 4px radius, hover tint.
- Menu: opens under the button, aligned to its end edge; paper 256px wide, 8px radius; list padding 12px top/bottom; rows 48px; label body 14px weight 600. Options in order: `top` = "Top", `recent` = "Recent". The chosen row is marked by a **2px primary bar at its start** (no grey fill). Each row has a hover title: member `topHint` = "Ranked for you", `recentHint` = "The newest posts from your network"; visitor `topHintPublic` = "What members are reading and answering", `recentHintPublic` = "The newest posts first".
- Sort lives in component state only (default `'top'`, line 150); not persisted, not in the URL. Each sort keeps its own cached list (query key `['forum','threads',{timeline: sort, scope:'all'}]`, api.ts:27).
- Visitor: the Sort line is drawn only when there is at least one post (319).
- What the server does (`backend/src/modules/timeline/timeline-engine.ts:400-434`): **Top** = the member's own posts from the last **60 min** first (newest first, `OWN_POST_LEADS_MS`), then every post with a reason (by score, then spread out by `diversify`), then the DISCOVER tail (recent posts nothing ties to the member) by score. **Recent** = only the member's network sources (`OWN, CONNECTION, FOLLOWING, GROUP, NETWORK, HASHTAG, COLLEAGUE`, `timeline.ts:32-40`), newest first. Visitor: only suggestions; Top by score, Recent newest first (`orderForVisitor`, 450-452).

### 2.4 New posts indicator (there is no pull-to-refresh on the web)
- Member only: `useTimelineUpdates(asOf)` (api.ts:102-110) → `GET /timeline/updates?since=<asOf of the current list's page 1>` every **60 s** (`refetchInterval: 60_000`, `staleTime: 30_000`) → `{ newPosts: number }`.
- Server count (`timeline.service.ts:601-638`): readable posts created after `since`, not by the member, not hidden by them, not by a muted author, and (by someone they follow or are connected to) OR (in one of their member groups) OR (carrying a hashtag they follow) OR (addressed to / written by a member of one of their chapters or councils). Zero when they have none of those ties.
- When `newPosts > 0`: a pill floats over the list (a sticky zero-height box at `top = HEADER_H + 12` = 72px, centred, z-index 2): contained small button, radius 999, `boxShadow: 3`, ArrowUpwardRounded start icon, no uppercase; text `timeline.TimelinePage.newPosts` = "{count, plural, one {# new post} other {# new posts}}" (TimelinePage.tsx:325-338).
- Tap (`showNew`, 213-216): resets the current sort's list query (refetches page 1 → new `asOf`) and smooth-scrolls the window to the top. Posts the member took off stay off: the fresh list from the API already leaves them out, and the dismissed record (§10) is not cleared.
- After the member posts from the post box: every forum query is invalidated (`settleSavedPost`, `features/forum/cache.ts:52-54`) so the list is read again and their new post leads Top (and Recent). A scheduled post refreshes only non-list reads.

### 2.5 Empty and error states (`TimelinePage.tsx:286-307`)
- Member, error: `ErrorState` (`packages/ui/src/components/States.tsx:49-69`): "⚠️" at 48px, `ui.UiWords.couldNotLoad` = "Couldn’t load data", `somethingWentWrong` = "Something went wrong.", outlined button `tryAgain` = "Try again" → refetch.
- Member, no posts, **Top**: `EmptyState` title `emptyTitle` = "Your timeline is empty", description `emptyDescription` = "Follow a few members or a hashtag, or join a chapter, and their posts appear here.", contained button `browseCommunity` = "Browse the Community" → `/community`.
- Member, no posts, **Recent**: `emptyRecentTitle` = "Nothing from your network yet", `emptyRecentDescription` = "Recent order lists posts by people you follow, your chapters and councils, your company and the hashtags you follow.", same button.
- Visitor: never an error or empty card; with no posts the page is just the visitor rows (290-292), with a 4px spacer where the Sort line would be (324).

### 2.6 What sits between the posts (member) — exact positions
Inserted after the post with this **0-based index** (TimelinePage.tsx:43 and 236-266). Within one index the order is: the post, then the rail, then People you may know, then Groups.

| after post # (1-based) | 0-based index | row | data | source line |
|---|---|---|---|---|
| 1 | 0 | **Popular jobs** (`TimelineRail` kind `jobs`) | `GET /timeline/rails` | TimelinePage.tsx:43, 262 |
| 3 | 2 | **People you may know** (one horizontal row, 8 tiles max) | `GET /network/suggestions?limit=8` | 263 |
| 5 | 4 | **Popular in Learning** (`learning`) | `GET /timeline/rails` (+ `GET /learning/me/enrollments`) | 43, 262 |
| 7 | 6 | **Groups you may like** (3 groups) | `GET /groups/suggestions?limit=3` | 264 |
| 10 | 9 | **Popular on the Market Place** (`marketplace`) | `GET /timeline/rails` | 43, 262 |
| 14 | 13 | **Popular mentors** (`mentors`) | `GET /timeline/rails` | 43, 262 |

- A row appears only once that post index exists (a feed of 5 posts never shows Market Place/mentors), and only if it has items: the API leaves an empty rail out, `TimelineRail` returns nothing for `items.length === 0` (TimelineRail.tsx:204), PYMK/groups render nothing when empty.
- While PYMK loads it shows a loading card (outlined, 8px radius, spinner 26px, 40px top/bottom padding: `PeopleYouMayKnow.tsx:385-393`); groups and rails show nothing while loading.
- Rails are kept 5 min (`staleTime 5*60_000`, api.ts:92-99); the server also caches each member's rails for 300 s (`TIMELINE_RAIL_LIMITS.cacheSeconds`).
- Errors from PYMK/groups buttons surface in one page-level error snackbar (bottom centre, 5 s, `Alert severity="error"`, TimelinePage.tsx:341-345).
- Anatomy of each row: §12.

### 2.7 The visitor feed (signed out; home page only)
- Same column: hidden h1 "Posts from the ICR community"; the Start a post card with a plain grey 48px avatar (not a link) whose pill, Video and Photo ask the visitor to sign in first and then open the box (`useLoginGate`, `lib/auth.tsx:352-369`: opens the sign-in dialog, or `/login?next=…`); "Write article" is a plain link to `/timeline/article`.
- Posts: `GET /timeline/public`; plain `ThreadCard`s: **no line above a post, no X, no "Not interested", no "Hide posts by", nothing recorded (no signals)**, no degree tags (relations are not fetched signed out), no new-posts polling, no rails/PYMK/groups, no "caught up" line.
- Every action asks to sign in first: Like/reaction, Repost, Send, Save, "+ Follow", Report, opening "who reacted", poll vote. Comment opens the comments, whose box is replaced by a pill `feed.ThreadCard.signInToComment` = "Sign in to add a comment…" (PostActions.tsx:402-416).
- Between posts: the home page's own showcase rows (`components/home-feed/CenterFeed.tsx:355-364`, in order: Learning Centre, Recommended/Latest jobs, Top Mentors, Market Place suppliers, Masterclasses band, a promo, Industry Trends & Insights (blogs), Explore services). One row after post 1, 3, 5, … (0-based index divisible by 2 → row index/2; TimelinePage.tsx:46, 229-231); once no more pages remain, all unplaced rows follow the last post (231, 275-277).

### 2.8 Card actions never re-read the list (cache rules the app should copy)
- The timeline's list lives under the forum's thread-list key, so any card action patches every cached list in place and only marks lists stale (`settleLists`, `features/forum/cache.ts:40-43`): reacting (optimistic, rolls back on error, `features/forum/api.ts:498-519`), saving (627-639), poll vote/undo (592-622: replaced with the server's poll), comment created (+1 `replyCount`, 353-366), comment deleted (−1, 394-407), post edited (fields patched, 326-338), post deleted (card removed everywhere; reposts of it switch to "no longer available", `cache.ts:86-96`), instant repost (`myRepostId` set, `repostCount + 1`, `api.ts:481-486`), comment control (patched, CommentControl.tsx:106-111).
- Reason (owner, 26 Nov 2026): a refetch re-ranked the feed under the reader and the post they had just commented on vanished.

---

## 3. "Start a post" card and the post box

### 3.1 The card on the timeline (`features/forum/components/ShareUpdateCard.tsx:116-217, 259-297`)
- Outlined card, 8px radius, padding 12px left/right/top, 4px bottom, no shadow.
- Row 1 (8px gap): **48px avatar** (member: links to `/profile`, aria `forum.ShareUpdateCard.yourProfile` = "Your profile"; visitor: plain grey disc) + a **pill** 48px tall, full remaining width, horizontal padding 20px, radius 999, 1px border = text.primary at 50% alpha, hover tint; text `startAPost` = "Start a post" in the title style (16px/600), one line.
- Row 2 (8px below, `justify-content: space-around`): three 48px-tall text buttons, title style, text.secondary, 24px icons, 8px icon gap:
  - `video` = "Video", icon SmartDisplayOutlined `#5F9B41` → opens the box on the media Editor (video).
  - `photo` = "Photo", icon ImageOutlined `#378FE9` → opens the box on the media Editor (photos).
  - `writeArticle` = "Write article", icon ArticleOutlined `#E06847` → navigates to `/timeline/article` (the article editor page).
- No rule between the rows, no shortcuts to forum/job/RFQ on the timeline.
- After posting, a bottom-centre snackbar (5 s, filled Alert): live → `postLive` = "Your post is on the timeline." (success) with action `viewPost` = "View post" → `/community/<slug>`; held by moderation → `postHeld` = "Your post is with a moderator and goes live once approved."; held for a group → `postHeldForGroup` = "Your post is waiting for the group's managers. You will be told when it is visible." (both info, no action). A scheduled post → `forum.PostDialog.scheduledAt` = "Your post is scheduled for {when}." (PostDialog.tsx:251-254).

### 3.2 The post box (`features/forum/composer/PostDialog.tsx`, `PostComposer.tsx`)
- Desktop dialog 800×512 (timeline) or 744×592 (group), 32px from the top; media Editor step 1200 wide; Schedule step 544 wide (PostDialog.tsx:27-33). **Full screen on phones** (<600px).
- Head (PostComposer.tsx:597-638): author photo **64px** (56 on a phone or in a group box; a group box sets the group's 28px logo on its corner), name 16px/600, then two pills (PostSettingsPills.tsx:28-40: 29px tall, radius 999, light grey fill, 13px/600, 16px icons, caret) and a close X.
  - Pill 1 `forum.PostSettingsPills.postTo` = "Post to {audience}" (eye icon) → popover 256px "Who can see your post?" with radio rows (42px min height; 13px/600 label, 11px hint): "Anyone" (hint "Anyone on or off ICR"), "Connections only", "Followers" (hint "Only the members who follow you"), and "Group ›" (only if the member belongs to any group/chapter/council) → "Post to a group" list under sub-headings "My groups", "My chapters", "My councils" (private group hint "Private group: only its members will see it"). Audience label values: `forum.PostComposer.anyone` "Anyone", `connections` "Connections only", `followers` "Followers", or the place's name. A post fixed to a place shows plain text "Post to <place>" instead of the pill.
  - Pill 2: "Comments: Anyone" / "Comments: Connections only" / "Comments: Off" → popover 224px "Comment settings" with "Anyone", "Connections only", "Off".
- Words: rich text, 16px (20px in a group box), placeholder `placeholderTimeline` = "Share your thoughts…" (group box: `placeholder` = "What do you want to talk about?"); `@` mentions people (`GET /members/mentionable?search=&limit=6`) and companies (`GET /companies?search=&limit=5&page=1`); `#` opens a hashtag list (followed + trending from `GET /timeline/hashtags`, 6 shown, `HashtagMenu.tsx`); a typed `#topic` is drawn in the link colour, semibold. Max **3,000 characters** (`TIMELINE_POST_MAX_CHARS`); from 90% the foot shows `charsLeft` = "{count, plural, one {# character left} other {# characters left}}" (red when over).
- Tools row (38px round buttons, 21px icons, PostComposer.tsx:788-856): Emoji ("Add an emoji"), Bold ("Bold"), media ("Add a photo or video"), "+" ("More") → menu: "Create a poll"/"Edit poll" and "Add a document" (secondary "PDF, Word or Excel"; accepts `.pdf,.doc,.docx,.xls,.xlsx`). A repost with thoughts offers only Emoji and Bold.
- One kind of extra per post: photos (≤ **10**, each with ALT text ≤ 1000 chars) OR one video (MP4/WebM/MOV ≤ **50 MB**) OR one document OR one poll. Media Editor strings: `forum.MediaEditor.*` (title "Editor", "Select files to begin", "Share images or a single video in your post.", "Upload from computer", "Add more", "ALT", "Back", "Next", …).
- Poll step (`PollDialog.tsx`): "Create a poll", "Your question*" (≤140), options "Option {number}*" 2 to 4 (≤30 chars each, all different, "Add option"), "Poll duration" 1 day / 3 days / 1 week (default) / 2 weeks, note "We don't allow requests for political opinions, medical information or other sensitive data.", "Back", "Done". In the box it previews as pills with "Poll runs for {duration}".
- Foot (860-926): optional scheduled line ("Scheduled for {when}" + "Change" + clear X), the clock button ("Schedule post", 10 min to 3 months ahead, "Scheduled (N)" list inside), and the **Post** pill (38px tall, min 77px wide, radius 999, 14px/600): "Post" / "Posting…" / "Schedule" / "Scheduling…"; on an edit "Save" / "Saving…".
- Closing a new post with content asks `saveDraftTitle` "Save this post as a draft?" / `saveDraftText` "The post you started will be here when you return." with "Discard" and "Save as draft" (draft kept in browser storage `icr.postDraft.<userId>[.<placeId>]`).
- Create call (PostComposer.tsx:472-498): `POST /forum/threads` with `{ kind:'POST', bodyHtml (words + "<video src=… controls></video>" if a video), tags (the #topics typed, max 5), imageIds, imageAlts, audience ('ANYONE'|'CONNECTIONS'|'FOLLOWERS'), commentScope ('ANYONE'|'CONNECTIONS'|'NOBODY'), commentsOff (=scope NOBODY), uploadId/fileName/fileSize (document), scheduledFor?, pollQuestion/pollOptions/pollClosesAt (now + days)?, chapterId|councilId|groupId?, repostOfId + topicCategory/topicSubcategory (repost with thoughts)? }`. Uploads: `POST /uploads?purpose=forum-attachment` (multipart `file`).

---

## 4. The line above a post (member feed only)

Component `ContextLine` (`components/timeline/TimelineCard.tsx:51-104`), placed by `ThreadCard` as a slim row **inside the card above the author** (`ThreadCard.tsx:394-407`): 12px side margins, min-height 36px, a 1px divider under it; left: optional **24px** photo of the person named (links to their profile) + the sentence in the **small** style (12px/15px), one line with ellipsis; the person's name / hashtag inside is weight 600 in text.primary, primary + underline on hover. When the line exists, the card's "…" and X sit at the **end of this line** (and the author head below starts 8px lower instead of 12px).

Never drawn on the member's own posts (TimelineCard.tsx:194-196), never for a visitor, never on group lists/board/profiles.

| `timeline.source` (+ condition) | sentence (`timeline.TimelineCard.line.*`) | photo |
|---|---|---|
| NETWORK, `action:'COMMENTED'`, actor present | `COMMENTED` = "<person>{name}</person> commented on this" | actor |
| NETWORK, `action:'REACTED'`, actor present | by `reason.reaction` (missing/other → LIKE): `LIKE` "{name} likes this", `CELEBRATE` "{name} celebrates this", `SUPPORT` "{name} supports this", `LOVE` "{name} loves this", `INSIGHTFUL` "{name} finds this insightful", `FUNNY` "{name} finds this funny" | actor |
| MUTUAL with `followedBy` | `followedBy` = "Followed by <person>{name}</person>" | followedBy person |
| HASHTAG with `topic` | `hashtag` = "Because you follow <tag>#{topic}</tag>" (tag links to `/community?tag=<topic>`) | none |
| MUTUAL (no followedBy), RECOMMENDED, POPULAR, DISCOVER | `suggested` = "Suggested" | none |
| OWN, CONNECTION, FOLLOWING, GROUP, COLLEAGUE; NETWORK without actor; HASHTAG without topic | **no line** (the "…" and X move to the end of the author's name row) | – |

- Server facts (`timeline.service.ts:473-522`): `actor` = `TimelinePersonDto {id, firstName, lastName, avatarUrl}`; `reaction` is read for REACTED actors; `followedBy` = a shared connection who follows a 2nd-degree author (`ConnectionGraph.firstMutuals`, up to 3 tried).
- A **wordless repost** replaces this line with "<name> reposted this" (§6.9) whatever the reason.
- `TimelineReasonDto` also carries `group`, `inGroup`, `degree`, `mutualCount`, but the website card does not draw them (group placement is drawn from the post's own `group`, §5).

---

## 5. Post header (author head) — `ThreadCard.tsx:409-539`

Layout: row with 8px gap, padding 12px sides, 12px top (8px when a context line is above).
1. **Photo**: 48px (44px on xs <600px) circle, links `/members/<authorId>`, `src = absUrl(avatarUrl, 128)`, fallback = initials (`initialsOf(first,last)`) on `#13426D`, 18px (16px xs).
2. **Name row** (one line): full name in the **title** style (16px/600) with ellipsis, links to the profile (underline on hover); then the **degree tag** `DegreeTag` (`PersonActions.tsx:43-52`): muted 12px "• 1st" / "• 2nd" / "• 3rd+" (`feed.PersonActions.degree.1|2|3`). Nothing for your own post or signed out. Degree null (out of network) also reads "3rd+" (line 39).
   - Discussions only (not kind POST): the forum reputation chip after the degree (20px chip, 11px/600; hidden at level NEW; `ReputationBadge.tsx`).
   - At the row's end: **"+ Follow"** (`FollowLink large`: 16px/600 primary, 20px "+" icon; becomes "✓ Following" in text.secondary after a tap and stays on the card) when `useOffersFollow` is true (ThreadCard.tsx:241-249): someone else's post whose author the reader did **not** follow when the card first appeared (decided once, from `GET /members/me/following?page=1&limit=100`; visitors always see it and are asked to sign in). Else, for a discussion only, its first topic tag as a pill "#tag" (hidden <600px).
   - Then (only when there is no context line) the **"…"** button and, on the member feed for someone else's post, the **X** (§10). Both are 34px icon buttons in text.secondary inside a 20px-tall box so they overhang (line 480).
   - Tapping "+ Follow": `POST /members/<id>/follow`; tapping "Following": `DELETE /members/<id>/follow` (`features/members/api.ts:38-62`). aria: "Follow {name}" / "Unfollow {name}".
3. **Headline**: muted 12px, one line, ellipsis, full text on hover; `authorLine` = `author.headline` with " · " replaced by " @ " (`features/forum/model.ts:91-93`).
4. **Meta line** (muted 12px, 4px gaps, wraps): 
   - group lists only: "★ Admin •" (`feed.ThreadCard.admin` = "Admin", star `warning.main`) for posts by the group's owners/managers;
   - the age `useShortAgo` (`PostExtras.tsx:21-38`): `feed.PostExtras.ago.*` → "now" (<1 min), "{count}m" (<60 min), "{count}h" (<24 h), "{count}d" (<7 d), "{count}w" (<30 d, floor(days/7)), "{count}mo" (<365 d, floor(days/30) ≥1), "{count}yr";
   - then "•" and the audience mark: **globe** (PublicOutlined 15px, title `feed.ThreadCard.anyone` = "Anyone on or off ICR") for ANYONE; **two people** (PeopleAltOutlined 15px, title `connectionsOnly` = "Connections only") for CONNECTIONS;
   - FOLLOWERS posts instead show "•" + two-people icon + `feed.PostExtras.followersOnly` = "Followers only";
   - posts addressed to a chapter/council/group show "•" + groups icon + `feed.PostExtras.inGroup` = "in {group}" linking to `/chapters|councils|groups/<slug>`;
   - author only, a post waiting for a group's managers: `heldForGroup` = "Waiting for the group’s managers" (warning colour, 600).
   - In a group's own list: lock icon (title "Group members only") for a private group, globe otherwise; no "in <group>".
- **No "(edited)" mark on posts** (only comments have one). **No "Author" tag on posts** (only on comments, §8).
- The card is an `<article>` labelled `feed.ThreadCard.postBy` = "Post by {name}".

---

## 6. Body — `ThreadCard.tsx:541-654` (padding 12px sides, 8px top and bottom)

### 6.1 Timeline post words (kind `POST`)
- Drawn from `postHtml` (sanitised body without inline pictures/videos; paragraphs and line breaks kept), through `PostText` (106-166): 4px top margin, body style 14px/20px, paragraphs with no gap, an empty paragraph kept 20px tall, `dir="auto"`.
- **3-line clamp**: max-height 60px; when it overflows, a "… more" button (`… ` + `feed.ThreadCard.seeMore` = "more") sits at the **end of the third line** (absolute, end-aligned, on the paper colour, body style, text.secondary; hover primary + underline). Tap: opens the rest **in place**, no request, and records the `expanded` signal (§11). There is no "show less" for posts.
- Links inside (`features/forum/postLinks.ts`): every `#topic` (2–32 letters/digits/_ after start, space or "(") becomes a link to `/community?tag=<lowercased topic>`; every `http(s)://` or `www.` address becomes a link opening in a new tab (trailing punctuation left out); `@mentions` are already links in the HTML (`/members/<userId>`, `/companies/<companyId>`). All links: primary colour, **weight 600, no underline** (underline on hover). Internal links navigate in-app (router push).
- An empty post (only media) draws no text block.

### 6.2 Discussion words (kinds DISCUSSION / QUESTION / ANNOUNCEMENT also appear on the timeline)
- Title (title style, links to `/community/<slug>`, pinned icon if `pinned`), then pills: "Question"/"Answered question" (question kind), "Locked" (status ≠ OPEN), "Awaiting review" (moderation PENDING), each a small grey pill.
- `excerpt` (plain text, ~200 chars). If it ends with "…": "… more" inline; tap fetches the full post `GET /forum/threads/<slug>` and renders its HTML with a "Show less" toggle (`feed.ThreadCard.showLess`), records `expanded`.

### 6.3 Celebration (kind `CELEBRATION`)
- Pill `celebratingCertification` = "Celebrating a new certification", the member's words, then `AchievementCard` (`components/achievements/AchievementCard.tsx`): 12px radius bordered box, the 1200×627 certificate image (links to `verifyPath`), title 16px/800, chip "Verified by ICR" (or "No longer verified"), "{issuer} · {date}", "Issued to {name}", link "View certificate".

### 6.4 Photos (`PostImages.tsx`; on cards they run edge to edge: negative 12px side margins, square corners, `flush`)
- 10px above the grid, **4px gaps** between tiles. Layouts (`LAYOUTS`, lines 20-25), the grid's aspect ratio set by its width:

  | photos | grid | aspect | tile spans |
  |---|---|---|---|
  | 1 | one column; image width 100%, natural height, **max 520px**, `object-fit: contain`, no tint behind it | natural | – |
  | 2 | 2 columns × 1 row | 2:1 | 1, 1 (side by side) |
  | 3 | 2 columns, rows 1fr 1fr | 1:1 | 2, 1, 1 (one wide on top, two below) |
  | 4 | 3 columns, rows 2fr 1fr | 1:1 | 3, 1, 1, 1 (one wide on top, three below) |
  | 5+ | 6 columns, rows 3fr 2fr | 6:5 | 3, 3, 2, 2, 2 (two on top, three below) |

- Tiles crop (`cover`) with a light grey background; more than 5 photos: the 5th tile carries a 50% black overlay with "+N" (N = total − 5) in white 28px bold.
- ALT: `imageAlts[i]` when written; else the post title (single photo) or `feed.PostImages.photoOf` = "{title}, photo {index}". Tile aria `openPhoto` = "Open photo {index} of {count}".
- Tap a tile: full-size viewer dialog (black, max-width "lg", image max 85% of the viewport height, contain), close X top-end ("Close"), previous/next chevrons at mid-height ("Previous photo"/"Next photo"), arrow keys, position "3 / 7" bottom centre 13px white (`position` = "{index} / {count}"). Opening records the `photoOpened` signal.
- Images on cards are requested at full size (`absUrl('/uploads/<id>')`, no `?w=`).

### 6.5 Video
- `PostVideos` (`PostExtras.tsx:87-104`): each `videos[]` path as a native player with controls, `preload=metadata`, inline; width 100%, **max 520px** tall, black, square corners on cards; 10px above, 4px between several.

### 6.6 Document
- `PostFile` (`PostExtras.tsx:120-186`): an edge-to-edge strip, 10px above, padding 10px/12px, light grey (`action.hover`) background, hover darker; left a 40×48 badge with 4px radius in the type's colour (PDF `#C0392B`, DOC/DOCX `#2B579A`, XLS/XLSX `#217346`, other `#5E6B7A`) showing the extension in white bold 12px; then the file name (title style, up to 2 lines; fallback `feed.PostExtras.document` = "Document") and a muted line "PDF · 1.2 MB" (`fileSizeMb` "{size} MB" with one decimal at ≥1 MB, else `fileSizeKb` "{size} KB", min 1); an open-in-new icon 20px at the end. Tap opens `/uploads/<uploadId>` in a new tab. aria "Open {name}".

### 6.7 Article announced by the post
- `ArticleEmbed flush` (`PostExtras.tsx:193-247`): edge to edge, 10px above; cover image at aspect **1200:628** (if any); then on a light grey strip, 12px padding: title (title style), excerpt (body, text.secondary, 2 lines), `articleMeta` = "Article · {minutes, plural, one {# min read} other {# min read}}" (muted, 6px above). The whole box opens `/blogs/<slug>`.

### 6.8 Repost **with thoughts** (the post has its own words and `repostOf`)
- The reposter's words as §6.1, then `RepostEmbed` (`PostExtras.tsx:353-437`): a bordered box (1px divider, 8px radius, 8px above, hover tint), the whole box links `/community/<original slug>`:
  - 12px padding; original author's **32px** photo; name body 14px/600 one line; headline muted one line; age muted;
  - a discussion original shows its title (title style); the excerpt follows, **3-line clamp**, `dir="auto"` (text.primary for a POST original, text.secondary otherwise);
  - then the original's **first** picture edge to edge inside the box (max 360px tall, cover; with "+N" pill bottom-end for more pictures: white 12px/600 on 60% black, radius 999) or its first video's first frame with a 56px white play mark (no controls; tapping opens the original);
  - an article original adds the article face under a divider.
- Original removed or no longer public (`repostGone`): a bordered muted box `repostGone` = "The post this shared is no longer available."

### 6.9 Wordless repost ("Repost instantly"; the item has `original`)
- `ThreadCard.tsx:213-233`: the card drawn is the **original post whole** (its own head, words, media, action bar, comments: reactions and comments go to the original), with the line above replaced by `RepostedLine` (`PostExtras.tsx:254-290`): the reposter's 24px photo + `repostedThis` = "<person>{name}</person> reposted this" (small style, name 600, links to the profile), and the "…" and X at that line's end.
- "Hide posts by" is not offered on these (it would name the original's author). Not interested / X still act on the repost item (its own id). On the member's own wordless repost the feed treats it as own (no X/Not interested, no signals).

### 6.10 Poll (`PollCard.tsx`, 8px above)
- Optional question (`poll.question`, title style, 10px below; a discussion's poll asks its title instead).
- **Before voting** (and results not shown): each option a full-width pill, min 40px tall, 16px side padding, radius 999, **1px primary border, primary text, title style (16px/600), centred**; hover: 8% primary fill + inset ring. One tap votes: `POST /forum/threads/<id>/poll/vote {optionIds:[id]}` (server answers the whole poll, which replaces the cached one).
- **After voting** (or the reader is the author, or the poll closed; never while `resultsHidden`): each option a 40px-min bar row (4px radius, 12px side padding) whose fill grows to the option's share (`round(votes/totalVotes×100)`%, 400 ms): the reader's pick filled primary at 20% with a 16px check-circle and its label in 600; others `action.selected` grey; label at the start (body), "NN%" at the end (body 600).
- Footer (body, text.secondary, 8px above), parts joined by " • ": `votes` = "{count, plural, one {# vote} other {# votes}}" (a link opening "who voted" when results show, the poll is not anonymous, and count > 0); then time left `leftWeeks` "{count}w left" / `leftDays` "{count}d left" / `leftHours` "{count}h left" / `leftMinutes` "{count}m left" (units counted **up**: 7–13 days "1w left"; `pollTime.ts:13-24`; the card re-checks every minute) **or** `pollClosed` = "Poll closed"; then **"Undo"** (`undo`, primary 600, aria "Undo your vote") while voted and open → `DELETE /forum/threads/<id>/poll/vote`; multiple-choice polls add "Pick one or more options" / "Press an option to add or remove it"; anonymous adds "Anonymous".
- Results withheld until close: muted line "The results show when the poll closes on {date}." or "The results show once the poll closes."
- Errors replace the footer in red: "Could not record your vote. Try again." / "Could not take your vote back. Try again."
- Voters dialog `GET /forum/threads/<id>/poll/voters?page=&limit=20[&optionId=]` (title "Votes", tabs "All {count}" + per option, rows "Voted for {option}").

### 6.11 States
- Moderation PENDING (author sees it): dashed border, faint warning tint, "Awaiting review" pill; reacting shows `reactionsOpenAfterApproval` = "Reactions open once a moderator approves this post."; Repost hidden.
- Locked/archived: "Locked" pill; no new comments (the box says `feed.ReplyComposer.thisDiscussionIsLockedSo` = "This discussion is locked, so it is not taking new replies.").
- Group lists only: "Pinned by admin" strip and the "Highlight this post by pinning it at the top." / "Pin this post" prompt (not on the timeline).

---

## 7. Action bar and what hangs under it — `PostActions.tsx`

### 7.1 The row (timeline form, lines 285-336)
- One row, 8px side padding, 2px vertical padding, **min-height 44px**, 4px between buttons: **Like**, **Comment**, **Repost**, **Send**, then (pushed to the end) the **top three reaction faces**.
- Each action button (`ActionButton`, 81-129): 10px side padding, 8px vertical, min-height 40px, 8px radius, body style 14px, text.secondary, hover grey; **icon 20px + its count** (count shown only when > 0, `formatNumber`), **no word** (the word is the tooltip and aria-label). This is the same form LinkedIn's Android app currently uses (see §17).
  - Like: count = `thread.likes`. Comment: icon ChatBubbleOutlineRounded, count = `replyCount` (all comments incl. replies). Repost: icon RepeatRounded, count = `repostCount`; drawn in **success green `#10B981`** when the reader has an instant repost of it (`myRepostId`). Send: SendOutlined rotated −20° (mirrored in RTL), no count.
- Words: `feed.ThreadCard.comment` "Comment", `repost` "Repost", `send` "Send"; Like/reaction names `feed.Reactions.names.*`.
- Group lists draw a "labelled" variant (not the timeline): a counts line above (faces + "N reactions" on the start, "N comments • N reposts" at the end, min 32px, divider under) and four equal columns with icon + word, 48px tall (lines 260-283, 290-291).

### 7.2 Like and the six reactions (`Reactions.tsx`)
- Tap Like: if the reader has no reaction → Like (`POST /forum/threads/<id>/vote {value:1, reaction:'LIKE'}`); if they have any reaction → takes it back (`DELETE /forum/threads/<id>/vote`) (259-267). Optimistic.
- Picker opens on **hover 450 ms** (closes 300 ms after leaving), **long press 450 ms** on touch (the release is then not a tap), or ArrowUp. A horizontal pill (radius 999, 6px padding, 4px gaps, shadow `0 0 0 1px rgba(0,0,0,0.08), 0 4px 16px rgba(0,0,0,0.18)`), placed above the button (start-aligned, offset −8/6px), fade 150 ms, with **six 44px discs in this order**: Like, Celebrate, Support, Love, Insightful, Funny (`FORUM_REACTIONS`, `packages/shared/src/enums.ts:4797-4806`). Hover/focus lifts a disc `translateY(-6px) scale(1.25)` (120 ms); each has a dark pill tooltip with its name (12px/600 white on `#1F2328`). Picking a reaction sets it (`POST … {value:1, reaction}`); picking the one you already have removes it.
- Disc look (`REACTION_STYLE`, 22-32): white glyph (60% of the disc size) on a 135° gradient:

  | reaction | glyph (MUI icon) | gradient from → to | ink (button colour when it is yours) |
  |---|---|---|---|
  | LIKE | ThumbUpRounded | `#5AA6F0` → `#0A66C2` | `#0A66C2` |
  | CELEBRATE | SignLanguageRounded (clapping) | `#8BC86B` → `#44712E` | `#44712E` |
  | SUPPORT | VolunteerActivismRounded | `#C9B3EC` → `#8A6BBE` | `#715E86` |
  | LOVE | FavoriteRounded | `#F59A7B` → `#DF4D2A` | `#B24020` |
  | INSIGHTFUL | EmojiObjectsRounded | `#F8CB6E` → `#E7A33E` | `#915907` |
  | FUNNY | SentimentVerySatisfiedRounded | `#6FD3E3` → `#1A9AB0` | `#1A707E` |

- Button look: no reaction → outlined thumb (ThumbUpOffAlt 20px) in text.secondary; reacted → the reaction's 20px disc, and the button (count) takes that reaction's ink colour. aria `ariaNone` = "Like — hover or press up for more reactions", `ariaMine` = "{label} — click to take it back, or pick another reaction".
- A stored `SUSTAINABLE` reaction (retired) reads as LIKE everywhere (`liveForumReaction`).
- Refusals/failures come back as the card's snackbar (3 s): API message or `couldNotSaveReaction` = "Could not save your reaction. Try again."; pending post → "Reactions open once a moderator approves this post." Members may react to their own posts.

### 7.3 The faces and "who reacted" (`ReactionSummary iconsOnly`, Reactions.tsx:91-177; `ReactorsDialog.tsx`)
- Up to three **16px discs**, the most-used first (ties keep the order Like, Celebrate, Support, Love, Insightful, Funny), overlapping by 30% of the size (4.8px), each with a 2px paper-coloured ring; a stacked z-order with the first on top; each has a tooltip "Insightful · 3" (`tooltipCount`). Nothing when there are no reactions. aria `count` = "{count, plural, one {# reaction} other {# reactions}}".
- Tap → "Reactions" dialog (signed in only): title `feed.ReactorsDialog.title` = "Reactions" (18px/700) + close X; scrollable tabs (48px, 15px/700): `all` = "All {count}" then one tab per reaction in use with its 18px disc and count (aria "{reaction}: {count}"); list rows: **56px photo** with the reaction's 20px disc on its bottom-end corner, name 16px/700 + degree tag, headline body text.secondary 2 lines, **"+ Follow"** link at the end; 12px vertical padding, dividers between rows. 20 per page, "Show more". Loading skeletons; `couldNotLoad` = "Could not load who reacted. Try again in a moment."; `empty` = "No reactions here yet.". Full screen on phones; max 520px tall otherwise.
- API: `GET /forum/threads/<id>/reactions?page=N&limit=20[&reaction=LOVE]` → `Paginated<ForumReactorDto {user: ForumAuthorDto, reaction, reactedAt}>`.

### 7.4 Comment button
- Opens the comments section under the card and puts the cursor in the comment box; pressed again it only refocuses the box (it never closes the comments) (200-203).
- Not shown at all when the author turned comments off (`commentScope` NOBODY / `commentsOff`).

### 7.5 Repost
- Shown only when `!pending && audience !== FOLLOWERS && audience !== CONNECTIONS` (line 184). (Website gap: it is still shown on a **private group's** posts, which the API refuses to repost; see §16.) Signed out: asks to sign in first.
- Tap → a small menu under the button's start edge (min-width 256px, 8px radius, rows 52px, body 14px/600, 20px icons):
  - `repostWithThoughts` = "Repost with thoughts" (EditOutlined) → the post box with the original under the words (`PostDialog repostOf`), it may be posted with no words; on success the card's snackbar says `feed.RepostDialog.done` = "Reposted. Your followers will see it on their timelines.".
  - `repostInstantly` = "Repost instantly" (RepeatRounded) → `POST /forum/threads {kind:'POST', bodyHtml:'', tags:<original's tags>, topicCategory/topicSubcategory:<original's>, repostOfId:<original id>}` (`components/repost.ts:36-66`; a repost of a repost targets the first post). Success: snackbar "Reposted. Your followers will see it on their timelines.", the card turns green, count +1. Failure: API message or `feed.RepostDialog.failed` = "The post could not be reposted. Try again.". Pressing twice returns the same repost (server).
  - When the reader already has an instant repost (`myRepostId`): the second row is `undoRepost` = "Undo repost" (UndoRounded) → `DELETE /forum/threads/<myRepostId>`; success: list snackbar `repostUndone` = "Your repost was removed." (and the reader's own "reposted this" card leaves the list); failure `couldNotUndoRepost` = "Could not undo the repost. Try again.".

### 7.6 Send (`SendPostDialog.tsx`)
- Signed in only. Dialog "Send" (`feed.SendPostDialog.title`), max-width "sm", full screen on phones, 8px radius:
  - Search field (rounded 999, search icon) placeholder `search` = "Type a name" (250 ms debounce) over **the reader's connections only**: `GET /network/connections?page=N&limit=20&sort=recent[&search=]`.
  - Rows: 48px photo, name body 600, headline muted, a checkbox at the end; whole row toggles. **Max 15 people** (`MAX_RECIPIENTS`); further checkboxes disable. "N people selected" (`pickedCount`) under the search. "Show more" pages.
  - Once someone is picked, a note field `note` = "Write a message…" (2–6 lines, max 2000 chars).
  - Foot: "Copy link" (link icon) and "Share via…" (the site share menu: copy link, LinkedIn, WhatsApp, X, Facebook, email, and the device sheet on phones) on the start; **Send** pill ("Send"/"Sending…") at the end.
  - Send = one `POST /messaging/conversations {participantIds:[personId], message: "<note>\n<absolute post URL>"}` per person (the plain link, no share tags). All OK → card snackbar `sent` = "{count, plural, one {Sent to # person.} other {Sent to # people.}}" and close; some failed → red alert `failed` = "It could not be sent to everyone. The people it did not reach are still selected; try again." (only the unreached stay ticked).
  - Empty: `noConnections` = "Connect with people to send them posts."; no match: `noMatch` = "No connections match “{search}”.".

### 7.7 Impressions (author only)
- Under the action bar on the reader's own post when the API sent `impressions` (PostActions.tsx:340-365): a full-width row (12px side margin, min-height 40px, 8px gap): bar-chart icon 20px text.secondary, `impressions` = "{count, plural, one {{shown} impression} other {{shown} impressions}}" (body 600 text.secondary), and `viewAnalytics` = "View analytics" (body 600 primary) at the end. Tap → "Who viewed this" dialog (`ViewersDialog.tsx`): 44px photos, name 15px/700, headline muted, relative time; "N other members whose profile is private"; empty "No one signed in has viewed this yet."; `GET /forum/threads/<id>/viewers?page=N&limit=20` → `Paginated<ForumViewerDto> & {hidden}`.
- Server meaning: other members' timeline showings (`TimelineSignal.seenCount` summed) + page views (`viewCount`) (`backend/src/modules/forum/forum-threads.service.ts:349-365`).

### 7.8 Who may comment notes (under the action bar)
- `useCommentAccess` (`CommentControl.tsx:43-61`): scope NOBODY → note `feed.ThreadCard.commentsOffNote` = "Comments are turned off for this post."; scope CONNECTIONS and the reader is not the author, not a connection (relation state ≠ `CONNECTED`), or signed out → `commentsConnectionsNote` = "Only connections can comment on this post. You can still react or share it." (no note while the relation is still loading). Muted 12px, 12px side padding (16px ≥600px), 10px bottom (PostActions.tsx:367-376).

### 7.9 Latest comment preview (comments closed)
- If `latestReply` exists and `replyCount > 0` (379-383; `LatestComment`, `CardReplies.tsx:510-587`), 12px/16px side padding, 12px bottom: 32px photo; a tappable block with name (body 600, one line) + age (muted) on one line, headline (muted, one line), the excerpt (body, 2 lines) and, when the comment carries a picture, a thumbnail (max 120px tall, 8px radius, bordered) or the file name. Then, when `replyCount > 1`, `seeAllComments` = "{count, plural, one {See # comment} other {See all # comments}}" (body 600 text.secondary). Tapping either opens the comments.

---

## 8. Comments inside the card (`PostActions.tsx:386-428`, `CardReplies.tsx`, `ReplyComposer.tsx`, `PersonActions.tsx`)

### 8.1 Opening
- The section expands under the action bar (collapse animation), 12px (16px ≥600px) side padding, 4px top, 12px bottom, 12px between blocks. It stays open.
- First block, the **comment box** (signed in, `ReplyComposer card`, 177-339): 32px own photo + one rounded field (20px radius, 1px divider border, darker on focus) with 9px vertical padding, 16px start padding, body 14px/20px; placeholder `feed.ThreadCard.commentPlaceholder` = "Add a comment…"; inside its end two 22px icon buttons: emoji (`feed.ReplyComposer.emoji` "Add an emoji", opens the emoji picker below) and photo (`photo` "Add a photo"; PNG/JPG/JPEG/WebP/GIF only, else `photoOnly` = "Choose a picture: PNG, JPG, WebP or GIF."; one picture, preview max 160px tall with a remove X "Remove photo"). `@` mentions work. The **"Comment" pill** (32px, radius 999, body 600) appears under the field only once there is text or a picture. Post: `POST /forum/threads/<threadId>/replies {bodyHtml, uploadId?, fileName?, fileSize?}` (upload `POST /uploads?purpose=forum-attachment`); the new comment is drawn first, the box empties and keeps focus; card's `replyCount` +1. Error: API message or "Could not post that. Please try again.".
  - Signed out: a 40px pill "Sign in to add a comment…" instead.
  - CONNECTIONS-only post the reader may not comment on: no box at all (the note of §7.8 stands in).
  - Comments off: an info alert `feed.ReplyComposer.commentsOff` = "Comments are turned off for this post.".
  - Moderator sanction: the sanction notice instead of the box.

### 8.2 The list
- `GET /forum/threads/<slug>/replies?page=N&limit=10&sort=relevant|recent` → top-level comments, each with up to 20 of its replies nested in `children` (server orders: **relevant** = most liked first, newest breaking ties; **recent** = newest first; `backend/src/modules/forum/forum-replies.service.ts:57-62`). `meta.total` counts top-level comments.
- Sort control (when there are 2+ comments): a borderless button "Most relevant ▾" (body 600 text.secondary, 22px caret) → menu (min 200px) "Most relevant" / "Most recent" (`feed.CardReplies.sorts.*`). Changing it resets to 2 comments.
- Shows the reader's just-posted comments first, then the first **2** top-level comments (`CARD_REPLY_PREVIEW`), then `seeMoreComments` = "{count, plural, one {See # more comment} other {See # more comments}}" (body 600 text.primary) which shows **10** more per tap (`CARD_REPLY_STEP`) and loads the next page when needed. 16px between comments.
- Loading: an 88px rounded skeleton.

### 8.3 One comment (`Comment`, CardReplies.tsx:150-504) — flat, no bubble
- **32px** photo (replies **24px**), 2px from the top, links to the profile.
- Line 1 (one row, 6px gaps): name (body 14px/600, link, one line) + degree "• 2nd" + an **"Author"** tag when the commenter wrote the post (`feed.CardReplies.author`; small 12px/600 on `action.selected`, 4px radius) ……… at the end: `(edited)` (muted; full date on hover) when `editedAt`, the age (muted, e.g. "21h", full date on hover), **"+ Follow"** link (14px/600 primary; "✓ Following" when followed; not on your own comment), and the comment's **"…"** (small icon button).
- Line 2: headline (muted, one line, max width = row − 96px).
- Optional status: "· Awaiting approval" (warning) or "· Answer" (success).
- Body (6px above): rich text body 14px, paragraphs 6px apart, `dir="auto"`, **clamped at 5 lines** with `feed.CardReplies.more` = "…more" (body text.secondary) to open the rest; a picture attachment drawn under the words (max 240px tall, 8px radius, bordered; opens the file) or a file chip.
- Action row (2px above, starts 6px outdented): **Like** (small: 16px icon + count, 12px, colour of your reaction when you have one; same picker as posts; `POST|DELETE /forum/replies/<id>/vote`), **Reply** (16px chat-bubble icon + number of replies when > 0; aria `replyCount` = "{count, plural, =0 {Reply} one {Reply, # reply} other {Reply, # replies}}"; hidden when comments are locked or the reader may not comment) and, at the end, the comment's top-3 faces (16px; opens "Reactions" for the comment: `GET /forum/replies/<id>/reactions`).
- Replies: under the parent, indented with a 1px vertical thread line from under the parent's photo; only the **newest** reply shows until `seePreviousReplies` = "See previous replies"; one level of indentation only.
- Reply box (tap Reply): the same card box, placeholder `replyTo` = "Reply to {name}…" (first name), submit `reply` = "Reply", plus "Cancel"; posts `POST /forum/threads/<threadId>/replies {bodyHtml, parentId, …}`.

### 8.4 The comment's "…" (`CommentMenu`, PersonActions.tsx:103-279; 256px wide, 48px rows, body 600, 24px icons)
Rows in order, each only when it applies:
1. `copyLink` = "Copy link to comment" (link icon rotated −45°) → copies `<origin>/community/<slug>#reply-<id>` with `?utm_source=share_via&utm_medium=copy_link&utm_content=discussion`; snackbar `linkCopied` = "Link to this comment copied" / `couldNotCopyLink`.
2. `edit` = "Edit" — the reader wrote it (`reply.canEdit`) → inline box with the words, "Save changes" + "Cancel" → `PATCH /forum/replies/<id> {bodyHtml}`.
3. `delete` = "Delete" — the reader wrote it, wrote the post, or moderates → dialog `deleteTitle` = "Delete comment?" / `deleteBody` = "Are you sure you want to permanently remove this comment?" / "Cancel" / "Delete" (red) → `DELETE /forum/replies/<id>`; snackbar `deleted` = "Comment deleted." (or `couldNotDelete`); post's count −1.
4. `messageName` = "Message {name}" (paper plane) — not your own → `POST /messaging/conversations {participantIds:[authorId]}` → opens that conversation; failure `messageFailed` = "The conversation could not be opened. Try again.".
5. `connect` = "Connect" — not your own and relation state `NONE` → `POST /network/invitations {userId}`; snackbar `invited` = "Invitation sent to {name}." / API message or `connectFailed`.
6. `report` = "Report comment" — not your own → report form (§9.4, title "Report this comment") → `POST /forum/reports {replyId, reason, note}`; snackbar `feed.CardReplies.reported` = "Thanks. A moderator will look at your report.".
7. `hide` = "I don’t want to see this" — not your own → `POST /forum/replies/<id>/hide`; the comment (and its replies) folds into a line `feed.CardReplies.hidden` = "You won’t see this comment again." with "Undo" (`DELETE /forum/replies/<id>/hide`); a card previewing that comment drops the preview. Comments the reader hid earlier arrive with `hiddenByMe: true` and are not drawn.
- No "Follow" row (it is the link beside the time); LinkedIn's "Seems like AI slop" has no counterpart.

---

## 9. The post's "…" menu (`CardMenu`, ThreadCard.tsx:693-982)

Icon button (MoreHoriz, small, text.secondary). Menu anchored under the button, end-aligned; paper **256px** wide (max viewport − 32), 8px radius; rows **48px**, body 14px weight 600, wrapping; 24px icons in text.primary with 36px icon column (`FEED_MENU_SX`, `components/home-feed/FeedType.tsx:45-54`).

### 9.1 Rows, in order, with conditions
| # | text (`feed.ThreadCard.*`) | icon | shown when |
|---|---|---|---|
| 1 | `save` "Save" / `unsave` "Unsave" | BookmarkBorder / Bookmark (primary) | always (signed out: asks to sign in) |
| 2 | `copyLink` "Copy link to post" | Link | always |
| 3 | `unfollow` "Unfollow {name}" / `follow` "Follow {name}" ({name} = **first name**) | PersonRemove / PersonAddAlt | not own, and (following, or the head does not offer "+ Follow") |
| 4 | `openPost` "Open post" (kind POST) / `openDiscussion` "Open discussion" | OpenInNew | always → `/community/<slug>` |
| 5 | `pinToTop` / `unpinFromTop` | PushPin | group's own list, for its managers only |
| 6 | `hidePostsBy` "Hide posts by {name}" ({name} = full name) | VisibilityOffOutlined | **timeline only**, not own, reader does **not** follow the author, not a wordless repost |
| 7 | `notInterested` "Not interested" | ThumbDownOffAltOutlined | **timeline only**, not own |
| 8 | `editPost` "Edit post" | EditOutlined | own, not LOCKED (a celebration opens its certificate's share dialog) |
| 9 | `whoCanComment` "Who can comment on this post?" | ChatBubbleOutlineRounded | own, not LOCKED |
| 10 | `deletePost` "Delete post" (red) | DeleteOutline (red) | own |
| 11 | `reportPost` "Report post" | FlagOutlined | not own (signed out: asks to sign in) |

So: someone else's post on the timeline = Save · Copy link to post · [Unfollow {first}] · Open post · [Hide posts by {name}] · Not interested · Report post. Own post = Save · Copy link to post · Open post · Edit post · Who can comment on this post? · Delete post.

### 9.2 What each does
- Save/Unsave: `POST|DELETE /forum/threads/<id>/save`; card snackbar (2.5 s): saving → `postSaved` "Post saved" (POST or CELEBRATION) / `discussionSaved` "Discussion saved"; unsaving → `removedFromSavedPosts` "Removed from saved posts" / `removedFromSaved` "Removed from saved discussions". The menu flips at once; rolls back on error.
- Copy link: copies `<origin>/community/<slug>?utm_source=share_via&utm_medium=copy_link&utm_content=discussion` (`lib/shareLink.ts`); `linkCopied` "Link copied" / `couldNotCopyLink` "Could not copy the link".
- Follow/Unfollow: `POST|DELETE /members/<authorId>/follow`.
- Edit post: loads the whole post (`GET /forum/threads/<slug>`, prefetched when the menu opens) into the post box titled "Edit post"; save `PATCH /forum/threads/<id>` (fields patched into every cached card; the list is not re-read).
- Who can comment: dialog (`CommentControl.tsx:79-166`; 552px, 8px radius) title `feed.CommentControl.title` = "Who can comment on this post?" + close X ("Dismiss"), hairlines above/below three radio rows (52px; 24px outline icon, 16px/600 label, green radio at the end): `anyone` "Anyone" (globe), `connections` "Connections only" (two people), `nobody` "No one" (comments-disabled icon); pills "Cancel" (outlined) and "Save" (contained) → `PATCH /forum/threads/<id> {commentScope, commentsOff: scope==='NOBODY'}`; snackbar `saved` = "Anyone can comment on this post now." / "Only your connections can comment on this post now." / "Comments are now off for this post."; failure `failed` = "Could not change who can comment. Try again.".
- Delete post: dialog `deletePostTitle` = "Delete post?", `deletePostBody` = "Are you sure you want to permanently remove this post from ICR? Its comments and reactions go with it.", pills `cancel` "Cancel" (outlined) and `deleteConfirm` "Delete" (contained) → `DELETE /forum/threads/<id>`; the card leaves every list; list snackbar `postDeleted` = "Post deleted."; failure `couldNotDeletePost` = "Could not delete the post. Try again.".

### 9.3 Not interested / Hide posts by / X → §10.

### 9.4 Report form (`ReportDialog.tsx`)
- Dialog `reportThisPost` = "Report this post" (comment: `reportThisComment` = "Report this comment"); text `aModeratorWillLookAt` = "A moderator will look at it. Reports are not shown to the person who posted."; a select `reason` = "Reason" with (shared `FORUM_REPORT_REASON_LABELS`) **Spam** (default), **Abuse or harassment**, **Off topic**, **Undisclosed self-promotion**, **Misleading or incorrect**, **Something else**; a multi-line field `anythingElseTheModeratorShould` = "Anything else the moderator should know? (optional)" (max 1000); foot: a support link `notAPostSomethingIs` = "Not a post — something is broken" on the start, "Cancel" and "Send report" on the end. `POST /forum/reports {threadId|replyId, reason, note?}`; error alert API message or `couldNotSend` = "Could not send that report.".
- After reporting a post: card snackbar `reportSent` = "Thanks. A moderator will look at your report." and, on the timeline, the card is replaced at once by the reported panel (§10).

---

## 10. Taking posts off the timeline (member only) — `TimelineCard.tsx`, `features/timeline/api.ts`, `features/timeline/dismissed.ts`

- **X** on someone else's post (`ThreadCard.tsx:317-321`): CloseRounded icon button (34px, text.secondary), aria/title `feed.ThreadCard.hidePostBy` = "Hide post by {name}". Sits at the end of the context line, or after the "…" in the name row when there is no line.
- **X and "Not interested" do the same**: `POST /timeline/hides {threadId}`. The card turns into a panel (outlined card, 8px radius, 12px padding all round): body text.secondary `timeline.TimelineCard.hidden` = "This post is off your timeline. You will see fewer like it." + a small text button `undo` = "Undo" at the end (disabled while any hide/mute request is out) → `DELETE /timeline/hides/<threadId>` (the card comes back).
- **"Hide posts by {name}"**: `POST /timeline/mutes {authorId}` (`MuteTimelineAuthorDto`). **Every card by that author on the page** turns into the panel `authorHidden` = "You won’t see posts by {name} on your timeline." + "Undo" → `DELETE /timeline/mutes/<authorId>`. Also refreshes `GET /timeline/profile` (the /timeline rail lists "People you hid" with "Show again").
- **Reported**: the card becomes a panel with just `reported` = "Thanks for reporting this post. It is off your timeline, and a moderator will look at it." (no Undo; `role=status`).
- Failure of hide/mute: page snackbar (error) `hideFailed` = "The post could not be removed from your timeline. Try again.".
- Mechanics: the list on screen is **not** re-read; a per-member in-memory record `{threads[], reported[], authors[]}` (query key `['timeline','dismissed',userId]`) drives the panels in every feed (home and /timeline), and the cached timelines are marked stale so the next read (where the API leaves those posts out) has them gone (`dismissed.ts:39-45`). The server excludes hidden posts and muted authors from the feed and from the new-posts count.
- Not offered on own posts (`TimelineCard.tsx:242-246`).

---

## 11. Signals the website sends — `components/timeline/useTimelineSignals.ts` → `POST /timeline/signals`

- Body: `{ signals: [{ threadId, seen?, dwellMs?, expanded?, photoOpened? }] }` (`features/timeline/api.ts:223-235`; DTO `backend/src/modules/timeline/dto/timeline.dto.ts:41-78`: `dwellMs` integer 0…**60,000** per report, array max **50**). Fire-and-forget; failures are swallowed.
- **Never for the member's own posts** (`ownIds` = items whose `author.id` is the reader, TimelinePage.tsx:174; `note()` returns early, line 46). Not for visitors (cards are not observed).
- One `IntersectionObserver` for the list, thresholds `[0, 0.25, 0.5, 0.75]`; each card's outer box carries `data-timeline-post=<id>` (TimelineCard.tsx:238).
- A card is "on screen" when it intersects and (≥ **50%** of it is visible, or its visible part is ≥ **45%** of the window height) (lines 79-81).
- **seen**: the first time a card is on screen in this browser visit → `seen: true` (once per post per visit: ids kept in `sessionStorage['icr.timeline.seen']`, the last 300). Server: `seenCount += 1`, `lastSeenAt = now` — this is what the author's "impressions" and the "already seen, rank lower" factor read.
- **dwell**: while on screen, time accrues; when it leaves, `min(30,000, now − since)` is added (`STRETCH_CAP_MS`); every **5 s** (`FLUSH_EVERY_MS`) the open stretches are added too (only while the tab is visible) and restarted. A row's accumulated `dwellMs` is capped at 60,000 (`TIMELINE_LIMITS.dwellReportCapMs`). Server keeps at most 600,000 per post per member; 8 s = "read", 20 s = "read closely" (`TIMELINE_LIMITS.readMs/deepReadMs`).
- **expanded**: "… more" on a post (or "more" on a discussion) was tapped. **photoOpened**: a photo was opened full size (`TimelineCard` → `ThreadCard onSignal`).
- What is sent at each flush: only rows with `seen` or `expanded` or `photoOpened` or `dwellMs ≥ 3,000` (`WORTH_SENDING_MS`); shorter dwell keeps accumulating. Sent rows always include `dwellMs` (0 when only seen). Also flushed when the tab becomes hidden and when the feed unmounts. (The website does not split a flush into chunks of 50; the API refuses more than 50 in one request.)
- Related one-tap signals (not this route): X / Not interested → `POST /timeline/hides`; Hide posts by → `POST /timeline/mutes`; Report → `POST /forum/reports` (hidden for the reporter by the API).

---

## 12. Rows between posts (member)

### 12.1 Module rails: Popular jobs / Popular in Learning / Popular on the Market Place / Popular mentors (`components/timeline/TimelineRail.tsx`)
- Data: `GET /timeline/rails` → `TimelineRailDto[] = [{ kind: 'jobs'|'learning'|'marketplace'|'mentors', items: TimelineRailItemDto[] }]` (≤ **8** items each, `packages/shared/src/timeline-rails.ts:43-95`). Item: `{ id, kind, title, subtitle|null, meta|null, imageUrl|null, href, stat: {kind:'applicants'|'learners'|'saves'|'followers'|'rating', value}|null, reason: {signal:'NETWORK'|'INTEREST'|'FOLLOWERS'|'POPULAR'|'NEW', count?, topic?} }`.
- Frame (`components/home-feed/FeedSection.tsx:89-174`): a borderless white card, **12px radius**, **10px padding**; header row: title in the heading style (20px/25px 600, `rgba(0,0,0,0.9)`) on the start; on the end a text button "View more" (`feed.FeedSection.viewMore`; 14px/600, 6px radius, navy text, blue tint on hover; aria = `timeline.TimelineRail.viewMore.<kind>`) and two chevron arrows (disabled at the ends, hidden when everything fits). Below, a horizontal scroller (snap, touch-drag), cards **188px wide (xs) / 196px (≥900px)**, **10px apart**, levelled to the tallest.
- Titles `timeline.TimelineRail.titles.*`: jobs "Popular jobs", learning "Popular in Learning", marketplace "Popular on the Market Place", mentors "Popular mentors". "View more" goes to `/jobs`, `/learning`, `/vendors`, `/mentorship/mentors` (`TIMELINE_RAIL_ROUTES`); aria "View more jobs" / "View more courses" / "View more suppliers" / "View more mentors".
- Card (`RailItemCard`, 126-195): outlined, **10px radius**, 10px padding, hover primary border, whole card links `item.href`:
  - picture: mentors → **56px circle** photo (initial fallback); others → **96×56 logo tile** (8px radius, light grey, image *contained* with 4px padding, initial fallback); 8px under it;
  - `title` (title style, 2 lines); `subtitle` (body, text.secondary, 1 line); a muted line `meta · stat` (1 line), stat words `stats.applicants` "{count, plural, one {Applied by {shown} member} other {Applied by {shown} members}}", `learners` "{shown} learner(s)", `saves` "{shown} save(s)", `followers` "{shown} follower(s)", `rating` "Rated {value}" (one decimal);
  - a flexible spacer (min 8px), then a footer line with a top hairline and 6px top padding, **primary colour**, muted 12px/600 with a 14px icon: `reasons.NETWORK` "{count, plural, one {{shown} person in your contacts} other {{shown} people in your contacts}}" (group icon), `INTEREST` "Because you follow {topic}" (tag icon), `FOLLOWERS` "{count, plural, one {Chosen by {shown} member} other {Chosen by {shown} members}}" (trending icon), `POPULAR` "Popular on ICR", `NEW` "New on ICR".
  - Learning row only: when the member has a place on that course (`GET /learning/me/enrollments`; cancelled ignored), the footer instead shows the place: `places.PENDING` "Enrolment pending" / `WAITLISTED` "On the waitlist" (hourglass, warning dark), `CONFIRMED` "Enrolled" (check, success), `COMPLETED` "Completed" (certificate, success), and the card opens the learner's course page.
- Per source (backend `rails/adapters/rail-sources.ts`): jobs subtitle = company, meta = city/location, href `/jobs/<id>`, stat applicants; learning subtitle = institute (or "ICR"), meta = duration label, stat learners; marketplace subtitle = supplier headline, meta = city, href `/companies/<companyId>`, stat rating; mentors subtitle = headline/designation, meta = first competency, href `/mentorship/mentors/<id>`, stat followers or rating.

### 12.2 People you may know (one row, `components/network/PeopleYouMayKnow.tsx:416-430`, tiles `SuggestionParts.tsx:307-424`)
- `GET /network/suggestions?limit=8` → `ConnectionSuggestionDto[]` (`packages/shared/src/network.ts:188-200`: person fields + `score`, `reason {signal, count?, name?, imageUrl?}`, `mutualCount`, `mutuals[]`, `coverImage`, `nextRole`). The first answer is kept for the visit, so an invited tile stays (saying Pending) instead of vanishing.
- Same `FeedSection` frame: title `community.PeopleYouMayKnow.title` = "People you may know", "View more" → `/network` (aria `viewMore` = "View more people you may know"), tiles 188/196px wide, 10px apart.
- Tile: bordered, 8px radius, white, centred text, 12px bottom padding:
  - a **62px** banner (the person's cover, else the default band);
  - **104px** photo (**80px** on a phone) with a 2px white ring, half over the banner, links to the profile (`/members/<slug or id>`);
  - name 16px/600, up to 2 lines (link); headline (or company) body2 text.secondary up to 2 lines;
  - the reason line (caption, up to 2 lines): a 24px face of the first mutual + "{first} is a mutual connection" / "{first} and {others, plural, one {# other mutual connection} other {# other mutual connections}}"; else for COMPANY/SCHOOL/GROUP the place's 24px square logo + its bare name; else a 16px glyph + `community.SuggestionReason.*`: MUTUAL "{count, plural, one {# mutual connection} other {# mutual connections}}", COMPANY "Also at {name}", SCHOOL "Also studied at {name}", GROUP "Also in {name}", FOLLOWS_YOU "Follows you", YOU_FOLLOW "You follow them", ACTIVE "Active in the Community";
  - a full-width **outlined pill** "Connect" (32px, radius 999, 16px/600, person-add icon) → `POST /network/invitations {userId}` → becomes "Pending" (clock icon, grey) at once; if they had already invited the reader, "Connected" (disabled). Pending tap → dialog `community.ConnectButton.withdrawTitle` = "Withdraw invitation?", `withdrawBody` = "If you withdraw your invitation to {name}, you cannot invite them again for {days, plural, one {# day} other {# days}}." (21 days), "Cancel" / "Withdraw" → `DELETE /network/invitations/<invitationId>`;
  - a dark **32px X** in the top-end corner (white 18px icon on 75% black), aria "Do not suggest {name}" → the tile goes at once + `POST /network/suggestions/<userId>/dismiss`.
  - Errors → page error snackbar (API message or "That did not work. Try again.").

### 12.3 Groups you may like (`components/groups/GroupsYouMayLike.tsx`, `GroupCard.tsx`, `GroupJoinButton.tsx`)
- `GET /groups/suggestions?limit=3` → `GroupSuggestionDto[]` (group card + `reason {signal:'CONNECTIONS'|'TOPIC'|'POPULAR', count?, name?}`).
- Outlined card, **12px radius** (`borderRadius: 3`), no hover shadow, MUI card content padding (16px) with 12px bottom: title `groups.GroupsYouMayLike.title` = "Groups you may like" (subtitle1 weight 700) and a "See all" text button (`seeAll`, 700) → `/groups?tab=discover`; subtitle `subtitle` = "From the groups your connections are in and the topics you follow." (body2 text.secondary); then the groups separated by dividers.
- Each group row (16px vertical padding; whole row opens `/groups/<slug>`): **48px square logo** (4px radius, `#e9e5df` fallback); name 16px/600 (24px line); `typeLine.PUBLIC|PRIVATE` "Public group" / "Private group" (14px); `members` "{countText} member(s)" (12px text.secondary, 8px above); description 12px, 2 lines; the reason 12px/600 (`groups.GroupReason.*`: CONNECTIONS "{count, plural, one {# of your connections is a member} other {# of your connections are members}}", TOPIC "About {name}, which you follow" / "On a topic you follow", POPULAR "Popular on ICR"); a **Join** button on the end: outlined pill 32px, 16px/600, "+" icon, text "Join" (aria "Join {name} group").
  - Join (group joins at once / by criteria) → `POST /groups/<slug>/join {}` → `{outcome:'JOINED'|'REQUESTED'}`; group decided by its managers (`joinApproval:'ADMIN'`) → dialog "Ask to join {name}" / "This group's managers decide who joins. You can tell them a little about yourself." / note "A note for the managers (optional)" / "Cancel" / "Send request" → same POST with `{note}`. States: "Requested" (clock; tap → "Withdraw your request?" → `POST /groups/<slug>/leave`), "Joined" (check; tap → "Leave {name}?" → `POST /groups/<slug>/leave`), invitations "Accept" / "Decline". On the timeline no success toast is shown (no `onDone`); suggestions are refreshed, so the joined group typically leaves the card.

---

## 13. Degrees and relations — batched (`features/network/relationLoader.ts`, `features/network/api.ts:182-205`)

- Every degree tag, comment "Connect" row and Connections-only check asks `useConnectionRelation(userId)` (enabled only when signed in and not self). The loader gathers ids asked within **10 ms** and sends one `GET /network/relations?ids=a,b,c` (max **50** ids per request, `NETWORK_LIMITS.relationsBatchMax`) → `{ relations: { [id]: ConnectionRelationDto | null } }`; `null` = the single route would 404 (no such member / hidden). Each id keeps its own cache entry.
- If the batch route itself 404s (an older API, e.g. dev.icr.org.in on `main`), it falls back for the rest of the session to one `GET /network/relation/<userId>` per person.
- `ConnectionRelationDto` = `{ state: 'SELF'|'CONNECTED'|'INVITED_BY_ME'|'INVITED_ME'|'NONE', degree: 1|2|3|null, mutualCount, mutuals[], invitationId|null, connections }`. Degree tag: SELF → none; otherwise `degree ?? 3` → "1st"/"2nd"/"3rd+".
- "Who I follow" for Follow states is one `GET /members/me/following?page=1&limit=100` shared by all cards (`FollowAuthorButton.tsx:18-22`).

---

## 14. Endpoint catalogue (everything the timeline column calls)

| purpose | method + path | body / params | answer |
|---|---|---|---|
| member feed | GET `/timeline` | `sort=top|recent`, `page`, `limit=10`, `asOf` (pages 2+), `scope` (never sent by the page) | `TimelinePageDto` |
| visitor feed | GET `/timeline/public` | same (no auth) | `TimelinePageDto` (`timeline.source` always DISCOVER/no line) |
| new posts count | GET `/timeline/updates` | `since=<asOf>` | `{ newPosts }` |
| rails | GET `/timeline/rails` | – | `TimelineRailDto[]` |
| signals | POST `/timeline/signals` | `{ signals: [...] }` (≤50) | `{ recorded }` |
| not interested / X | POST `/timeline/hides` · DELETE `/timeline/hides/:threadId` | `{ threadId }` | – |
| hide posts by | POST `/timeline/mutes` · DELETE `/timeline/mutes/:authorId` | `{ authorId }` | – |
| hashtags (post box #) | GET `/timeline/hashtags` | – | `{ following[], trending[{tag,posts,following}] }` |
| react to post | POST `/forum/threads/:id/vote` · DELETE same | `{ value: 1, reaction }` | – |
| who reacted | GET `/forum/threads/:id/reactions` · `/forum/replies/:id/reactions` | `page`, `limit=20`, `reaction?` | `Paginated<ForumReactorDto>` |
| create post / repost | POST `/forum/threads` | `CreateForumThreadInput` | `ForumThreadDto` |
| edit post / comment control | PATCH `/forum/threads/:id` | partial input | `ForumThreadDto` |
| delete post / undo repost | DELETE `/forum/threads/:id` | – | – |
| full post (more, edit) | GET `/forum/threads/:slug` | – | `ForumThreadDto` |
| save | POST · DELETE `/forum/threads/:id/save` | – | – |
| poll vote / undo | POST · DELETE `/forum/threads/:id/poll/vote` | `{ optionIds }` | `ForumPollDto` |
| poll voters | GET `/forum/threads/:id/poll/voters` | `page`, `limit=20`, `optionId?` | `Paginated<ForumPollVoterDto>` |
| viewers (impressions) | GET `/forum/threads/:id/viewers` | `page`, `limit=20` | `Paginated<ForumViewerDto> & { hidden }` |
| comments | GET `/forum/threads/:slug/replies` | `page`, `limit=10`, `sort=relevant|recent` | `Paginated<ForumReplyDto>` |
| add comment / reply | POST `/forum/threads/:id/replies` | `{ bodyHtml, parentId?, uploadId?, fileName?, fileSize? }` | `ForumReplyDto` |
| edit / delete comment | PATCH · DELETE `/forum/replies/:id` | `{ bodyHtml }` | – |
| react to comment | POST · DELETE `/forum/replies/:id/vote` | `{ value: 1, reaction }` | – |
| hide comment | POST · DELETE `/forum/replies/:id/hide` | – | `{ hidden }` |
| report | POST `/forum/reports` | `{ threadId?, replyId?, reason, note? }` | – |
| scheduled posts | GET `/forum/scheduled-posts` · PATCH `/forum/scheduled-posts/:id` | `{ scheduledFor | null }` | – |
| my forum standing | GET `/forum/me` | – | `ForumAccessDto` (post box "first posts reviewed" note, sanctions) |
| my groups for "Post to" | GET `/forum/groups/mine` | – | `ForumThreadGroupDto[]` |
| follow / unfollow | POST · DELETE `/members/:id/follow` | – | `FollowCounts` |
| who I follow | GET `/members/me/following` | `page=1`, `limit=100` | `Paginated<FollowCardDto>` |
| mentions | GET `/members/mentionable` · GET `/companies` | `search`, `limit` | lists |
| relations | GET `/network/relations` (fallback GET `/network/relation/:userId`) | `ids=a,b,c` (≤50) | `ConnectionRelationsDto` |
| connections (Send) | GET `/network/connections` | `page`, `limit=20`, `sort=recent`, `search?` | `Paginated<ConnectionDto>` |
| connect / withdraw | POST `/network/invitations` · DELETE `/network/invitations/:id` | `{ userId }` | `SendInvitationResultDto` |
| suggestions / dismiss | GET `/network/suggestions` · POST `/network/suggestions/:userId/dismiss` | `limit=8` | `ConnectionSuggestionDto[]` |
| groups | GET `/groups/suggestions` · POST `/groups/:slug/join` · POST `/groups/:slug/leave` | `limit=3`; `{ note? }` | |
| learning places | GET `/learning/me/enrollments` | – | enrolments |
| message / send | POST `/messaging/conversations` | `{ participantIds, message? }` | `{ id, … }` |
| uploads | POST `/uploads?purpose=forum-attachment` | multipart `file` | `{ url:'/uploads/<file>', name, size }` |

---

## 15. Local API (this branch) vs dev.icr.org.in (`main`) — what dev lacks

Checked with `git diff main...HEAD` and `git show main:` on `packages/shared` and the controllers:
- **Routes missing on main**: `GET /timeline/public`; `POST|DELETE /timeline/mutes`; `DELETE /forum/threads/:id/poll/vote` (poll Undo); `POST|DELETE /forum/replies/:id/hide`; `?sort=` on `GET /forum/threads/:slug/replies`; `/forum/scheduled-posts`; `GET /network/relations` (batch), `GET /network/people`, `GET /network/suggestions/cohort`, `page` on `/network/suggestions`. Present on main: `GET /timeline`, `/timeline/updates`, `/timeline/rails`, `/timeline/signals`, `/timeline/hides`, `/network/relation/:id`, `/network/suggestions`, `/groups/suggestions`.
- **Card fields missing on main** (`ForumThreadCardDto`): `postHtml`, `imageAlts`, `file`, `groupPinned`, `commentsOff`, `commentScope`, `myRepostId`, `original` (wordless repost drawn as the original), `impressions`, `scheduledFor`; also `ForumRepostRefDto.kind/images/imageAlts/videos/article`, `ForumThreadGroupDto.authorIsAdmin/logoUrl`, `ForumPollDto.question`, `ForumReplyPreviewDto.attachment`, `ForumReplyDto.editedAt/hiddenByMe`, `TimelineReasonDto.reaction/followedBy`, `TimelineProfileDto.muted`.
- **Enums on main**: reactions are LIKE, CELEBRATE, SUPPORT, INSIGHTFUL, SUSTAINABLE (no LOVE, no FUNNY); no `ForumAudience.CONNECTIONS`; no `ForumCommentScope`.
- So the LinkedIn-like Home can only be built and checked against the local API (`http://localhost:3001/api/v1`, this branch).

---

## 16. Website gaps and quirks the app should not copy blindly

1. **Repost on private-group posts**: the website offers Repost when `audience` is ANYONE even if `group.private` is true (`PostActions.tsx:184`), but the API only reposts publicly readable posts (`repostable` → `PUBLIC_POST`, `backend/src/modules/forum/forum-threads.service.ts:1499-1509`, 515-528): "Repost instantly" of one fails with "Add something to the body before posting.", and "Repost with thoughts" silently posts the words as an ordinary post without the original. Recommended app rule: also hide Repost when `thread.group?.private`.
2. **Signals batch size**: the website sends whatever is ready in one request; the API refuses more than 50 (`ArrayMaxSize(TIMELINE_LIMITS.signalBatch)`). The app should chunk at 50.
3. **Comment rows have no words** for Like/Reply (icons + counts only, CardReplies.tsx:376-406); LinkedIn writes "Like · Reply". Decide per the LinkedIn reference.
4. **"+ Follow" vs "Following" in comments**: the website shows "✓ Following" beside the time for people already followed (FollowLink); LinkedIn shows Follow only for people not followed.
5. **"See all N comments"** text is used only when `replyCount > 1` (so the "See # comment" singular never shows).
6. **"View analytics"** opens only the viewers list (there is no analytics page).
7. **Posts have no "(edited)" mark** even after an edit (comments do).
8. **Images on cards load the full original** (no `?w=`); the app should ask for a sized copy (512/1024) for thumbnails and the original only in the viewer.
9. Discussions' "… more" fetches the whole post (`GET /forum/threads/:slug`); posts expand from `postHtml` with no request.
10. Groups-you-may-like on the timeline shows no success message after Join/Request (no `onDone`).
11. The hide panel's Undo is disabled while **any** hide/mute request on the page is in flight (one shared `busy`).

---

## 17. Cross-check with the LinkedIn Android captures (texts read from `scratchpad/li/*.xml`, one crop viewed) — for the lead, not exhaustive

- Action bar: LinkedIn Android draws **icon + count** for Like ("42"), Comment ("2"), Repost, Send, and the **reaction faces at the far end** (content-desc "42 reactions"); this matches the website's timeline form (§7.1), not the website's labelled group form.
- Post header: name, LinkedIn badge, "• 3rd+", one-line headline, "20h • 🌐" (content-desc "20h • Visibility: Global"); **vertical** "⋮" ("View more options") then an **X** ("Hide Post") at the end of the name row. The website uses a horizontal "…" (MoreHoriz).
- Post menu (bottom sheet, `menu-post.xml`): "Save", "Share via", "Hide posts by <name>", "Not interested", "Seems like AI slop", "Report post". Website equivalents: Save, Copy link to post (+ Send's Share via), Hide posts by, Not interested, Report post; ICR has no "AI slop".
- Hide panel (`hide-panel.xml`): "Post hidden in feed. You'll get less like this." + "Undo", then rows "Hide posts by <name>", "Seems like AI slop", "Report post". Website: one line "This post is off your timeline. You will see fewer like it." + "Undo" only.
- Repost sheet: "Repost with thoughts", "Repost instantly" (same words as the website's menu).
- Send sheet: "Send as message", "Search", "Share via", "Copy link" (website: Send dialog with search + checkboxes + note, Copy link, Share via…).
- Reactors sheet: title "Reactions", tabs "All 94" then per reaction with counts only; rows "Name • 3rd+", headline, Follow/Connect icon at the end (website: "+ Follow" link).
- Comments open as a sheet (`comments-open.xml`) with "Most relevant", rows "Name • 3rd+", headline, "21h", "Follow", "⋮", text, Like with count, "Reply" with count, and the line "Some replies may not be displayed in the Most relevant view. To see these replies, select Most recent." (the website has no such line and draws comments inline inside the card).
- LinkedIn's feed shows "Recommended for you" (companies to follow) and a vertical "People you may know" list with "Show all" between posts; the website uses horizontal tile rows (§12).

---

## 18. Checklist

| behaviour | website file:line | API | app must do it for a LinkedIn-like Home |
|---|---|---|---|
| Load page 1 (10 posts), store `asOf` | features/timeline/api.ts:42-64; TimelinePage.tsx:151,169 | GET /timeline?sort&page=1&limit=10 | yes |
| Infinite scroll with `asOf` on later pages, spinner, de-dupe by id | api.ts:60-61; TimelinePage.tsx:157-168,194-206,270-274 | GET /timeline?…&page=N&asOf | yes |
| "You have seen every post on your timeline." at the end | TimelinePage.tsx:278-282 | – | yes |
| Sort by Top/Recent line + menu (2px start bar on chosen) | TimelinePage.tsx:52-121,319-323 | sort=top|recent | yes |
| New posts pill (poll 60 s, tap = reload + scroll top) | api.ts:102-110; TimelinePage.tsx:171-172,213-216,325-338 | GET /timeline/updates?since | yes (plus pull-to-refresh, which the web lacks) |
| Empty states (Top / Recent) and error state | TimelinePage.tsx:293-307; packages/ui/src/components/States.tsx:49-69 | – | yes |
| Start a post card (48px photo, "Start a post" pill, Video/Photo/Write article) | ShareUpdateCard.tsx:116-217 | – | optional (LinkedIn Android posts from the top bar "Post") |
| Post box (audience + comment pills, media, poll, document, schedule, draft) | PostDialog.tsx; PostComposer.tsx:434-501,597-926; PostSettingsPills.tsx | POST /forum/threads; POST /uploads | yes (create), schedule/draft optional |
| Post-success snackbar with "View post" | ShareUpdateCard.tsx:276-296 | – | yes |
| Rows between posts at 0-based indices 0/2/4/6/9/13 | TimelinePage.tsx:43,262-264 | /timeline/rails, /network/suggestions?limit=8, /groups/suggestions?limit=3 | yes |
| Module rail card (logo/photo, title, subtitle, meta·stat, reason footer; Learning places) | TimelineRail.tsx:126-230 | GET /timeline/rails; GET /learning/me/enrollments | yes |
| People you may know tiles (Connect → Pending → withdraw; dismiss X) | PeopleYouMayKnow.tsx:416-430; SuggestionParts.tsx:98-424 | /network/invitations; /network/suggestions/:id/dismiss | yes |
| Groups you may like (Join / Ask to join / Requested / Joined) | GroupsYouMayLike.tsx:19-103; GroupCard.tsx:115-176; GroupJoinButton.tsx:77-222 | /groups/:slug/join, /leave | yes |
| Line above a post by source (likes/celebrates…/commented/Followed by/#tag/Suggested) | TimelineCard.tsx:51-104,252-267; ThreadCard.tsx:394-407 | `timeline` on each item | yes |
| "<name> reposted this" + original drawn whole | ThreadCard.tsx:213-233; PostExtras.tsx:254-290 | `original` on the item | yes |
| Head: photo, name, degree, + Follow (first-seen rule), headline (" · "→" @ "), age, globe/people/Followers only/in group | ThreadCard.tsx:241-249,409-539; PersonActions.tsx:43-92; PostExtras.tsx:21-80; model.ts:91-93 | /members/:id/follow; /network/relations | yes |
| Post text: 3-line clamp, "… more" in place, #tags/links/mentions as semibold links | ThreadCard.tsx:92-166; postLinks.ts | – | yes |
| Discussion title + excerpt "… more" (fetch) + pills | ThreadCard.tsx:544-612 | GET /forum/threads/:slug | yes (timeline carries discussions) |
| Photos 1/2/3/4/5+ layouts, "+N", ALT, full-screen viewer | PostImages.tsx:11-207 | – | yes |
| Videos inline with controls | PostExtras.tsx:87-104 | – | yes |
| Document strip (coloured badge, name, size) | PostExtras.tsx:107-186 | – | yes |
| Article embed | PostExtras.tsx:193-247 | – | yes |
| Repost-with-thoughts box (3 lines, first media, gone state) | PostExtras.tsx:298-437 | – | yes |
| Poll pills → bars, "N votes • 1w left • Undo", closed, hidden results, voters | PollCard.tsx:73-361; pollTime.ts:13-24 | POST/DELETE /forum/threads/:id/poll/vote; GET …/poll/voters | yes |
| Celebration card | ThreadCard.tsx:562-569,643-647; AchievementCard.tsx | – | yes |
| Action bar: icon + count for Like/Comment/Repost, Send, faces at the end | PostActions.tsx:81-129,285-336 | – | yes |
| Like tap / long-press picker with six reactions and colours | Reactions.tsx:22-32,179-430 | POST/DELETE /forum/threads/:id/vote | yes |
| Faces → Reactions dialog with tabs, rows, Follow | Reactions.tsx:91-177; ReactorsDialog.tsx:46-210 | GET /forum/threads/:id/reactions | yes |
| Repost menu (with thoughts / instantly / Undo repost), green when reposted, hidden for followers/connections-only | PostActions.tsx:184,210-234,306-321,430-493; repost.ts | POST /forum/threads; DELETE /forum/threads/:myRepostId | yes (+ hide for private groups, §16) |
| Send to ≤15 connections with a note; Copy link; Share via | SendPostDialog.tsx:36-267 | GET /network/connections; POST /messaging/conversations | yes |
| Impressions row for own posts → Who viewed this | PostActions.tsx:340-365; ViewersDialog.tsx | GET /forum/threads/:id/viewers | yes |
| Comment-control notes under the bar | CommentControl.tsx:43-61; PostActions.tsx:367-376 | relation state | yes |
| Latest comment preview + "See all N comments" | PostActions.tsx:379-383; CardReplies.tsx:510-587 | `latestReply` | optional (LinkedIn shows it only sometimes) |
| Comments: box (emoji, photo, mentions), 2 then 10 more, Most relevant/recent | PostActions.tsx:386-428; CardReplies.tsx:595-720; ReplyComposer.tsx:177-339 | GET/POST /forum/threads/…/replies | yes (render as LinkedIn's sheet per owner rule) |
| Comment row anatomy (Author tag, (edited), age, Follow, …, 5-line clamp, picture) | CardReplies.tsx:150-504 | – | yes |
| Comment Like/Reply/faces; replies with thread line, "See previous replies" | CardReplies.tsx:376-476 | /forum/replies/:id/vote; /forum/replies/:id/reactions | yes |
| Comment "…": Copy link, Edit, Delete, Message, Connect, Report, I don’t want to see this (+ Undo) | PersonActions.tsx:103-279; CardReplies.tsx:208-274 | /forum/replies/:id (PATCH/DELETE), /hide, /messaging/conversations, /network/invitations, /forum/reports | yes |
| Post "…": Save, Copy link, Unfollow/Follow, Open post, Hide posts by, Not interested, Edit, Who can comment, Delete, Report | ThreadCard.tsx:693-982 | /save, /members/:id/follow, PATCH/DELETE /forum/threads/:id, /timeline/hides, /timeline/mutes, /forum/reports | yes |
| Who can comment dialog (Anyone / Connections only / No one) | CommentControl.tsx:79-166 | PATCH /forum/threads/:id {commentScope, commentsOff} | yes |
| Delete post dialog + "Post deleted." | ThreadCard.tsx:945-978 | DELETE /forum/threads/:id | yes |
| Report form (6 reasons, note) | ReportDialog.tsx:32-123 | POST /forum/reports | yes |
| X / Not interested panel with Undo | TimelineCard.tsx:210-235; api.ts:180-192 | POST/DELETE /timeline/hides | yes |
| Hide posts by → every card of the author becomes a panel with Undo | TimelineCard.tsx:210-235; TimelinePage.tsx:183,191-192; api.ts:199-212 | POST/DELETE /timeline/mutes | yes |
| Reported panel | TimelineCard.tsx:198-208; api.ts:215-221 | POST /forum/reports | yes |
| Signals: seen once per session, dwell (≥50% or ≥45% of screen, 30 s per stretch, flush 5 s, send ≥3 s), expanded, photoOpened, never own | useTimelineSignals.ts:6-134 | POST /timeline/signals (chunk ≤50) | yes |
| Batched relation reads (10 ms window, ≤50 ids, fallback single) | relationLoader.ts:53-108; network/api.ts:188-205 | GET /network/relations?ids= | yes (or equivalent batching) |
| No list refetch on card actions; patch in place | features/forum/cache.ts:40-106; api.ts:314-640 | – | yes |
| Visitor feed (public posts, showcase rows every 2nd post, sign-in gates) | TimelinePage.tsx:144-307; CenterFeed.tsx:355-364 | GET /timeline/public | optional |
| /timeline side rails (interests, hashtags, who to follow) | TimelinePage.tsx:357-386; InterestsCard.tsx; HashtagCards.tsx | /timeline/profile, /timeline/hashtags | optional |
| "Why you see this post" dialog | WhyDialog.tsx (not mounted anywhere) | GET /timeline/explain/:id | no |
