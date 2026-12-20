# ICR timeline: API contract for the mobile Home tab

Researcher slice: the exact API the app needs to draw and drive a LinkedIn-style home timeline, as the
website does it. Source: portal `E:/ICR/irc-portal`, branch `feat/linkedin-pass` (HEAD `ed647540`,
30 Nov 2026 18:04 IST), compared with `origin/main` (`9f7f289b`, fetched 1 Dec 2026).

Live samples were captured 1 Dec 2026 07:29 UTC from `http://localhost:3001/api/v1`, signed in as
`vendor@icr.test` = "Vivek Vendor", role VENDOR, id `cmuwohhe7000gmyasu76joi1p`. The ones the tests read
are kept in `test/fixtures/timeline/`; the rest stayed on the machine that captured them. One POST was made
(the login); everything else was GET.

---

## 0. Markers and the two servers

* **[main]** = present on `origin/main` (what dev.icr.org.in runs, per the task brief; I did not verify the
  commit deployed on dev). **[LP]** = only on `feat/linkedin-pass` (the local API on :3001).
  `origin/main` has moved 7 commits past the merge base `0710a636`, all mentor-listing work; none touch
  timeline/forum/network/groups/members/messaging/uploads code, so `git diff origin/main...HEAD` is an
  exact list of what LP adds for this slice.
* **Danger on [main] servers: unknown fields are silently dropped, not refused.** The global pipe is
  `whitelist: true, forbidNonWhitelisted: false, transform: true, enableImplicitConversion: true`
  (`backend/src/main.ts:58-65`). So on dev (main):
  * `scheduledFor` on `POST /forum/threads` is stripped: a "scheduled" post goes up **immediately**.
  * `commentScope`, `imageAlts`, `pollQuestion` are stripped (send `commentsOff` too, as the website does).
  * `?sort=relevant|recent` on `/forum/threads/:slug/replies` is stripped: you get the discussion-page
    order (all replies paged oldest-first, see 5.5).
  * `?page=` on `/network/suggestions` is stripped: always page 1.
  * Enum values that main does not know are **refused with 400**: reaction `LOVE`/`FUNNY`
    (main's `ForumReaction` = LIKE, CELEBRATE, SUPPORT, INSIGHTFUL, SUSTAINABLE), audience `CONNECTIONS`
    (main's `ForumAudience` = ANYONE, FOLLOWERS).
  * Routes that do not exist on main answer **404**: `GET /timeline/public`, `POST /timeline/mutes`,
    `DELETE /timeline/mutes/:authorId`, `GET /network/relations`, `GET /network/suggestions/cohort`,
    `GET /network/people`, `POST|DELETE /forum/replies/:id/hide`, `DELETE /forum/threads/:id/poll/vote`,
    `GET|PATCH /forum/scheduled-posts[/:id]`.
  * On main a timeline card has **no `postHtml`**: a POST's words exist only as `excerpt` (plain text,
    cut at 220 chars, no line breaks) or as `bodyHtml` from `GET /forum/threads/:slug`.
  The website's relation loader detects the missing batch route by its 404 and falls back to the single
  route (`frontend/src/features/network/relationLoader.ts:52-80`); nothing else in the API advertises
  its version (`GET /health` carries no commit/version).

---

## 1. Conventions that apply to every endpoint

### 1.1 Base, auth, envelope
* Base: `{origin}/api/v1` (local `http://localhost:3001/api/v1`).
* Auth: `Authorization: Bearer <accessToken>`. A global `JwtAuthGuard` protects every route unless it is
  `@Public()`. Routes marked "optional auth" (`@Public()` + `OptionalJwtAuthGuard`) work signed out and
  personalise when a token is sent; **an expired or bad token there is treated as signed out (no 401)**
  (`backend/src/common/guards/optional-jwt-auth.guard.ts`), so refresh before calling them or the answer
  silently loses `myVote`/`myReaction`/`canEdit`/`hiddenByMe`. A plain `@Public()` route
  (`/timeline/public`) ignores the token entirely (`jwt-auth.guard.ts`). Login: `POST /auth/login {email, password, rememberMe?}` →
  `{ accessToken, refreshToken, user }` (live: response keys exactly these three). Access JWT lives 15 min;
  refresh via `POST /auth/refresh {refreshToken}` (CLAUDE.md: refresh 7 d, rotated).
* Error envelope (`backend/src/common/filters/http-exception.filter.ts`):
  `{ ...extra, statusCode, message, path, timestamp }`. `extra` carries machine fields such as
  `code` (`FORUM.COMMENTS_OFF`, `NETWORK.ALREADY_INVITED`, `GROUP.NOT_FOUND`, `FORUM_SANCTIONED`…) or
  `retryInDays`. `message` is a string, or `string[]` for a validation 400. `message` is rendered in the
  caller's language (`?locale=` → saved `User.locale` → `Accept-Language` → `en`); read `code`, never the
  sentence. English sentences are listed per endpoint below.
* Status codes: Nest's `@Post` answers **201** unless marked `@HttpCode(200)` (only the network
  accept/ignore/dismiss and group join are 200 here). GET/PATCH/DELETE answer 200.

### 1.2 Paging (`backend/src/common/dto/pagination-query.dto.ts`, `packages/shared/src/pagination.ts`)
* Query: `page` (int ≥1, default 1), `limit` (int 1-100, default **20**), `search?`, `sortBy?`, `sortDir`
  (`asc|desc`, default `desc`). The last three are ignored by the timeline.
* Envelope: `{ data: T[], meta: { page, limit, total, totalPages, hasNext, hasPrev } }` with
  `totalPages = max(1, ceil(total/limit))`, `hasNext = page < totalPages`, `hasPrev = page > 1`.
* `GET /network/suggestions`, `/network/suggestions/cohort` and `/groups/suggestions` return a **bare
  array**, not this envelope.

### 1.3 Files, pictures, videos
* Upload: `POST /uploads?purpose=forum-attachment`, `multipart/form-data`, field **`file`**, auth required
  (`backend/src/modules/uploads/uploads.controller.ts:161-235`). Response
  `{ url: "/uploads/<filename>", name, size, mimeType }`. The forum fields want the **filename only**
  (`uploadId = url.split('/').pop()`), as the website does (`PostComposer.tsx:510`).
* Accepted for `forum-attachment` (`upload-types.ts:11, 67-76`): `application/pdf`, `image/png`,
  `image/jpeg`, `image/webp`, Word (`application/msword`,
  `…wordprocessingml.document`), Excel (`application/vnd.ms-excel`, `…spreadsheetml.sheet`), and video
  `video/mp4`, `video/webm`, `video/quicktime`. GIF is **not** accepted. Size: 10 MB for everything but
  video, 50 MB for video (`uploads.controller.ts:56-58`; 400 "A file may be up to 10 MB."). Bytes are
  sniffed; the stored extension follows the bytes.
* Drawing a stored file: `{apiOrigin}/uploads/<filename>` where `apiOrigin` = base without `/api/v1`
  (website: `frontend/src/lib/uploadSrc.ts:16-23`). A smaller WebP copy of a public jpg/jpeg/png/webp:
  append `?w=` with one of **64, 128, 256, 512, 1024** (`packages/shared/src/upload-images.ts:62`; the
  website asks for drawn size × 2, rounded up to that list). Never use `?w=` for a full-screen view.
* Field formats seen live: `author.avatarUrl` = `"/uploads/<file>"` or `null` (may also be an absolute
  https URL for an old/social photo); card `images[]` = bare filenames (`"design-home-post_control_room.jpg"`);
  card `videos[]` = full paths (`"/uploads/e27b059bef3b27ef26575c40.mp4"`); `file.uploadId` = bare filename;
  rail `imageUrl` = `"/uploads/<file>"` or URL; `article.coverUrl` = `"/uploads/<file>"` or URL.
* `achievement.imagePath` (`/share-image/certificate/<id>`) and `achievement.verifyPath`
  (`/learning/verify/<id>` or `/mentorship/certificates/<id>`) are **website** paths (site origin, e.g.
  `https://icr.org.in`), not API paths (`backend/src/modules/achievements/achievement.ts:57-65`).

### 1.4 Rich text the app must render (`postHtml`, `bodyHtml`, reply `bodyHtml`)
Sanitised server side (`backend/src/common/utils/sanitize-rich-text.ts`): tags `p h1 h2 h3 h4 ul ol li strong
b em i a br blockquote code pre hr img video`; attributes `a[href,target,rel]`, `img[src,alt]`,
`video[src,poster,controls,preload,playsinline]`; schemes http/https/mailto/tel; every `<a>` gets
`rel="noopener noreferrer nofollow" target="_blank"`; `img`/`video` `src` must match `^/uploads/[A-Za-z0-9._-]+$`.
* A mention is an ordinary link whose text starts with "@": `<a href="/members/{userId}">@Display Name</a>`
  (a company: `/companies/{companyId}`) (`backend/src/modules/forum/forum-mentions.ts:1-22`, max 10 notified).
* Hashtags are plain text `#topic` in the words; the API stores them lower-case in `tags[]`. The website
  links them on render with `HASHTAG = /(^|[\s(])#([\p{L}\p{N}_]{2,32})/gu` → `/community?tag=<lower>` and
  links bare URLs (`frontend/src/features/forum/postLinks.ts:11-31`).

### 1.5 Rate limits (detail in §10)
120 requests / 60 s **per client IP per route handler** (not per IP overall). Headers on every answer:
`X-RateLimit-Limit: 120`, `X-RateLimit-Remaining`, `X-RateLimit-Reset` (seconds). Live: the two
`GET /timeline` calls drew one bucket (remaining 119 → 118) while every other route showed 119.

---

## 2. Timeline endpoints

All in `backend/src/modules/timeline/timeline.controller.ts` (class `TimelineController`, `@Controller('timeline')`),
service `backend/src/modules/timeline/timeline.service.ts`, DTOs `backend/src/modules/timeline/dto/timeline.dto.ts`,
contract `packages/shared/src/timeline.ts`.

### 2.1 `GET /timeline` — the member's ranked feed  **[main]** (behaviour changes **[LP]**)
* Auth: **required** (401 signed out). Not cached anywhere (controller comment lines 18-23).
* Query (`TimelineQueryDto`, dto lines 20-35): `page` (≥1, default 1), `limit` (1-100, default 20; the
  website sends **10**), `sort` = `top | recent` (default `top`), `scope` = `all | following | mutual |
  groups | suggested` (default `all`; the website no longer sends it), `asOf` (ISO 8601; **omit on page 1,
  send the first page's `asOf` on every later page**).
* Response `TimelinePageDto` (`packages/shared/src/timeline.ts:157-159`):
  `{ data: TimelineItemDto[], meta: PaginationMeta, asOf: string(ISO) }`. Item = §3.
* Paging rules (service `page()` lines 526-560):
  * Page 1 (no `asOf`) ranks now and fixes `asOf = now`. The ordered list of ids is held in memory
    (`FrozenOrders`, `frozen-orders.ts:13-47`: at most **200** lists per API process, each kept **30 min**,
    LRU) under key `member|<userId>|<sort>|<scope>|<asOf>` **[LP]**. A later page with the same `asOf`
    is sliced from that very list; on a miss (restart, other process, >30 min) it is ranked again with seen
    counts as they were at `asOf` (`seenCountAsOf`, lines 93-96). On **[main]** every page is ranked afresh
    (pages can repeat or skip a post; the website de-dupes by id, `TimelinePage.tsx:157-169`).
  * Slice = `ordered[(page-1)*limit, page*limit)`; keep `limit` constant across pages.
  * `meta.total` = length of the ordered list; `data` can hold fewer than `limit` items because the cards
    are re-read through the read rule (`cardsByIds`): a post deleted, moderated, narrowed, or by a member
    blocked since page 1 silently drops out.
  * A post hidden, reported or author-muted **after** page 1 is still in later pages of the same frozen
    list (the filter runs only when ranking). The website hides those locally (`useTimelineDismissed`).
* Ordering (`timeline-engine.ts`, `order()` lines 417-439):
  * `top`: **[LP]** the member's own posts from the last hour before `asOf` first, newest first
    (`OWN_POST_LEADS_MS = 60*60*1000`, line 400); then every post with a source, by score (ties: newer
    `at`), passed through `diversify` (no two consecutive posts by one author; no two consecutive
    "outside" posts — source RECOMMENDED/POPULAR/DISCOVER or none — while network posts remain); then the
    discovery tail (posts with no source and not avoided, relabelled `DISCOVER`) by score.
  * `recent` with scope `all`: only network sources (`OWN, CONNECTION, FOLLOWING, GROUP, NETWORK,
    HASHTAG, COLLEAGUE`) sorted by `at` desc (`at` = created, or the latest reaction/comment by someone the
    member follows/is connected to). A brand-new member's Recent can therefore be **empty** (live: Recent
    total 21 vs Top total 32).
  * Score = match × freshness × seenFactor; freshness halves every **48 h** (floor 0.04); seenFactor =
    1/(1 + 0.35 × times already on screen); 6 weighted signals (affinity 30, interest 25, quality 15,
    social 12, group 10, profile 8 by default; staff-editable `Setting timeline.weights`).
* Candidates (service `candidates()` lines 348-447): posts readable by the member (§9 read rule), created in
  the last **60 days**, newest **500**, minus posts the member hid (`TimelineHide`), reported, or whose
  author they muted **[LP]** (`TimelineMute`). Includes **every kind** (POST, DISCUSSION, QUESTION,
  ANNOUNCEMENT, CELEBRATION) and the member's **own pending** posts (`moderation: "PENDING"`).
* Live (vendor, Top, `limit=10`): `meta {page:1,limit:10,total:32,totalPages:4,hasNext:true}`, kinds
  POST, QUESTION, DISCUSSION mixed; sources GROUP, OWN, CONNECTION, RECOMMENDED, NETWORK.
  Samples: `timeline-top.json`, `timeline-recent.json`.

### 2.2 `GET /timeline/public` — the feed before signing in  **[LP]**
* Auth: **public** (`@Public()`); a token is accepted but not used.
* Query: same DTO; `scope` is accepted and ignored. Website sends `sort, page, limit=10, asOf?`.
* Response: `TimelinePageDto`, items as §3 with nothing personal: `myVote:null`, `myReaction:null`,
  `saved:false`, `myRepostId:null`, no `impressions`, `timeline.source` = **`POPULAR` or `DISCOVER`**
  (never anything else: the visitor model has no ties and no interests), `actor/topic/group/followedBy/
  reaction = null`, `degree:null`, `mutualCount:0`, `inGroup:false`.
* Ordering (`orderForVisitor`, engine lines 450-452 = `order(rated, sort, 'suggested', asOf)`): Top = POPULAR
  by score then DISCOVER by score; Recent = both by time. Frozen-list key `visitor|<sort>|<asOf>`.
* Caching: `@CacheResponse({ ttl: 60, scope: 'public', when: firstPages })` — server response cache for
  **anonymous callers only** (any `Authorization` header bypasses it), pages ≤ 3 without `search`;
  adds `Vary: Accept-Language` and `X-Cache: HIT|MISS` **only when the server cache is on** (production;
  `CACHE_MODE` off locally, so live answers had neither). A cached page 1 carries the `asOf` of whoever
  filled it (≤60 s old).
* Live: `timeline-public.json` (`limit=3`): total 29, sources all `POPULAR`.

### 2.3 `GET /timeline/rails` — the rows between posts  **[main]** (learning row changed **[LP]**)
Controller `backend/src/modules/timeline/rails/timeline-rails.controller.ts:8-18`, service
`timeline-rails.service.ts:51-78`, sources `rails/adapters/rail-sources.ts`, ranking `rails/domain/rail-ranking.ts`,
contract `packages/shared/src/timeline-rails.ts` (identical on main).
* Auth: required. No query. Server-side `CacheService.remember` key `timeline:rails:<userId>:<companyId|->`
  for **300 s** (off locally). No HTTP cache headers.
* Response: `TimelineRailDto[]` — only non-empty rows, in the order `jobs, learning, marketplace, mentors`.
  `TimelineRailDto = { kind: 'jobs'|'learning'|'marketplace'|'mentors', items: TimelineRailItemDto[] }`
  (max **8** items per row, best of 60 candidates).
* `TimelineRailItemDto`: `id: string`, `kind`, `title: string`, `subtitle: string|null`, `meta: string|null`,
  `imageUrl: string|null`, `href: string` (a **website** path), `stat: {kind, value}|null`,
  `reason: TimelineRailReasonDto`.
  * `stat.kind`: `applicants | learners | saves | followers | rating` (`saves` is declared but no source
    emits it). `reason.signal`: `NETWORK` (count = people the member knows) | `INTEREST` (topic) |
    `FOLLOWERS` (count) | `POPULAR` | `NEW` (`reasonFor`, rail-ranking.ts:90-96, first match wins).
  * Per row (rail-sources.ts): **jobs** (35-104) open jobs at live companies, not applied to, not the
    member's own company; title=job title, subtitle=company name, meta=`city ?? location`, image=company
    logo, href `/jobs/<jobId>`, stat applicants. **learning** (106-193) published courses of active
    institutes, **[LP]** including courses the member is on; subtitle=institute name or `"ICR"`,
    meta=`durationLabel` (e.g. "5 days · 35 hours"), href **[LP]** `learningCoursePath`: ICR's own
    ASSESSMENT course → `/learning/assessment/<code lower-case>`, otherwise
    `/learning/professional-development/<CODE>` (**[main]**: `/learning/courses/<code>`), stat learners.
    The member's own place on a course is not in the rail: the website reads
    `GET /learning/me/enrollments` and labels "Enrolment pending / Enrolled / On the waitlist / Completed".
    **marketplace** (195-253) supplier listings at live companies, not the member's company; title=company
    name, subtitle=listing headline, meta=company city, href `/companies/<companyId>`, stat rating (1 dp).
    **mentors** (255-324) approved, discoverable mentors other than the member; title=full name,
    subtitle=mentor headline or designation, meta=first competency, image=avatar, href
    `/mentorship/mentors/<mentorProfileId>`, stat followers (follows+saves) else rating.
  * "View more" targets (`TIMELINE_RAIL_ROUTES`): jobs `/jobs`, learning `/learning`, marketplace
    `/vendors`, mentors `/mentorship/mentors`.
* Website placement (`frontend/src/components/timeline/TimelinePage.tsx:43, 223, 255-258`): after post
  index **0** (jobs), **4** (learning), **9** (marketplace), **13** (mentors), counted from 0.
* Live: `timeline-rails.json` (4 rows × 8).

### 2.4 `GET /timeline/updates?since=<ISO>` — the "N new posts" pill  **[main]**
* Auth required. `since` required ISO 8601 (400 otherwise). Response `{ newPosts: number }` = readable posts
  created after `since`, not the member's own, not hidden, **[LP]** not by a muted author, from people they
  follow or are connected to, their groups, followed hashtags, chapters/councils (posts addressed to them or
  by fellow members). Service lines 601-638. Website polls every **60 s** with `since = pages[0].asOf`
  (`frontend/src/features/timeline/api.ts:102-110`); pressing the pill resets the list (new page 1).

### 2.5 `POST /timeline/signals` — what the reader did on screen  **[main]** (filtering **[LP]**)
* Auth required. Body `RecordTimelineSignalsDto` (dto lines 43-80):
  `{ signals: Array<{ threadId: string(≤40), seen?: boolean, dwellMs?: int 0..60000, expanded?: boolean,
  photoOpened?: boolean }> }`, at most **50** entries (`TIMELINE_LIMITS.signalBatch`).
* Response 201 `{ recorded: number }`. Entries for the same thread are merged; entries for the member's own
  posts, deleted posts, **[LP]** scheduled or unreadable posts are dropped silently (never refused).
  `seen:true` adds 1 to the member's seen count (and **[LP]** only then moves `lastSeenAt`); dwell is
  capped at 60 000 per report and 600 000 per member+post. This feeds ranking (read ≥ 8 s, deep read
  ≥ 20 s) and the author's `impressions` (§3, sum of other members' seen counts + `viewCount`).
* Website cadence (`frontend/src/components/timeline/useTimelineSignals.ts`): a card is "on screen" when
  ≥ 50 % of it is visible **or** its visible height ≥ 45 % of the window; `seen` once per post per browser
  session (sessionStorage, last 300 ids); dwell measured per stretch, a stretch capped at **30 s**, not
  counted while the tab is hidden; flush every **5 s**, on tab hide and on unmount; a row is sent only when
  it has `seen`, `expanded`, `photoOpened`, or dwell ≥ **3 s**; never for the reader's own posts;
  `expanded` when "… more" is opened, `photoOpened` when a photo is opened. (The website does not chunk to
  50; the API would 400 a batch above 50.)

### 2.6 `POST /timeline/hides` and `DELETE /timeline/hides/:threadId` — Not interested / X  **[main]**
* Auth required. POST body `{ threadId: string(≤40) }` → 201 `{ hidden: true }`; 404 `errors.timeline.postNotFound`
  "This post is no longer available." when the member may not read it. DELETE → 200 `{ hidden: false }`
  (idempotent). A hidden post leaves later rankings, `updates` counts and is a negative signal for its
  author and topics. Service lines 776-793.

### 2.7 `POST /timeline/mutes` and `DELETE /timeline/mutes/:authorId` — "Hide posts by <name>"  **[LP]**
* Auth required. POST body `{ authorId: string(≤40) }` → 201 `{ muted: true }`. 400
  `errors.timeline.cannotHideOwnPosts` "You cannot hide your own posts."; 404 `errors.timeline.memberNotFound`
  "Member not found". DELETE → 200 `{ muted: false }`. A muted author's posts leave the ranking and the
  `updates` count; `GET /timeline/profile` lists them under `muted`. Service lines 797-823. The website
  offers it only for an author the reader does **not** follow (otherwise "Unfollow <first name>").

### 2.8 `GET /timeline/hashtags`  **[main]**
Auth required. Response `TimelineHashtagsDto = { following: string[], trending: Array<{ tag: string, posts:
number, following: boolean }> }`: `following` newest first; `trending` = top **8** tags on posts anyone may
read in the last **30 days** (ties alphabetical). Tags are lower-case, no `#`, hyphens for spaces, ≤32 chars.
The post box uses it for `#` suggestions. Follow: `POST /timeline/hashtags/:tag/follow` → 201
`{ tag, following: true }` (400 `errors.timeline.hashtagEmpty` "Enter a hashtag to follow."); unfollow:
`DELETE /timeline/hashtags/:tag/follow` → `{ tag, following: false }`.

### 2.9 `GET /timeline/profile`  **[main]** (`muted` **[LP]**)
Auth required. `TimelineProfileDto = { topics: Array<{label, hashtag: boolean, value: 0..1, following: boolean}>
(≤8), avoided: string[], people: Array<{ person: TimelinePersonDto, value: 0..1, following: boolean }> (≤6),
muted?: TimelinePersonDto[] }` (`muted` newest first). `TimelinePersonDto = { id, firstName, lastName,
avatarUrl: string|null }`.

### 2.10 `GET /timeline/explain/:threadId`  **[main]**
Auth required. `TimelineExplainDto = { reason: TimelineReasonDto, signals: Array<{ key, value 0..1, share %,
points, facts: TimelineSignalFacts }>, match, freshness, ageHours, seenCount, seenFactor, score, position (1-based
in Top), of }`. 404 `errors.timeline.postNotRanked` "This post is not on your timeline. It may be too old, or
no longer available." The website keeps this route but mounts no UI for it (CLAUDE.md).

---

## 3. The timeline item: `TimelineItemDto = ForumThreadCardDto & { timeline: TimelineReasonDto }`

Built by `ForumThreadsService.cardsByIds()` (`backend/src/modules/forum/forum-threads.service.ts:311-339`) with
`toForumThreadCard()` (`backend/src/modules/forum/forum.mappers.ts:247-297`), then `timeline` added by
`TimelineService.reason()` (`timeline.service.ts:473-487`). Types: `packages/shared/src/dto.ts:4795-4911`
and `packages/shared/src/timeline.ts:130-154`. Key order seen live:
`id, slug, title, excerpt, kind, status, moderation, pinned, tags, category, subcategory, author, replyCount,
viewCount, score, likes, hasAcceptedAnswer, lastActivityAt, createdAt, myVote, myReaction, reactions, poll,
saved, achievement, article, videos, postHtml, images, imageAlts?, file?, audience, group, groupPinned?,
heldForGroup?, commentScope?, commentsOff?, repostOf, repostGone, repostCount, latestReply, myRepostId,
impressions?, original?, timeline`.

### 3.1 `ForumThreadCardDto` fields

| Field | Type | When present / meaning | |
|---|---|---|---|
| `id` | string | Thread id (cuid; seeded rows use readable ids). Use for vote/save/poll/replies POST/reactions/view/hide/report/delete/PATCH. | [main] |
| `slug` | string | Use for `GET /forum/threads/:slug`, `GET …/:slug/replies`, and the web link `/community/<slug>`. | [main] |
| `title` | string | Discussion title. For a POST: its opening line, ≤80 chars + "…" (`post-title.ts:4, 21`), `"Shared a post"` when wordless; on [LP] a poll-only POST is titled by its question (`pollQuestion`); main has no such field and drops it, titling the post from its words (the app puts the question at the opening of the words there). The website never draws a POST's title. | [main] |
| `excerpt` | string | Plain text of the body, ≤220 chars cut at a word + "…" (`FORUM_EXCERPT_CHARS`). `""` for a wordless post. | [main] |
| `postHtml` | string? | **Only when `kind === "POST"`**: the sanitised body minus inline `<img>`/`<video>` (paragraphs and `<br>` kept). `""` when wordless. Absent for every other kind (draw `title` + `excerpt`). | [LP] |
| `kind` | string | `DISCUSSION \| QUESTION \| ANNOUNCEMENT \| CELEBRATION \| POST` (`enums.ts:4700`). | [main] |
| `status` | string | `OPEN \| LOCKED \| ARCHIVED`. | [main] |
| `moderation` | string | `APPROVED`, or `PENDING` on the reader's own post awaiting review (others never see it). Website: "Awaiting review"; reactions closed ("Reactions open once a moderator approves this post."). | [main] |
| `pinned` | boolean | Pinned on the Community board by staff (not the group pin). | [main] |
| `tags` | string[] | ≤5, lower-case, hyphenated, may include `@handle` person tags. | [main] |
| `category`, `subcategory` | `ForumTopicRef \| null` | `{ id, key: string\|null, name, slug, icon?: string\|null }`. `null` on POSTs. | [main] |
| `author` | `ForumAuthorDto` | §3.2. | [main] |
| `replyCount` | number | Approved, undeleted comments at every level. | [main] |
| `viewCount` | number | Distinct signed-in readers other than the author who opened the post page (`POST …/view`). | [main] |
| `score` | number | Likes − dislikes. Ranking only; never shown. | [main] |
| `likes` | number | All +1 reactions (every kind). The shown count. | [main] |
| `hasAcceptedAnswer` | boolean | QUESTION answered. | [main] |
| `lastActivityAt`, `createdAt` | ISO string | `createdAt` is when it went up (a scheduled post takes its scheduled time). | [main] |
| `myVote` | `1 \| -1 \| null` | Reader's vote; `null` signed out. | [main] |
| `myReaction` | string\|null | Reader's reaction (one of the 6, §5.1). | [main] |
| `reactions` | `{ [reaction]: number }` | Count per kind; kinds with 0 absent; SUSTAINABLE folded into LIKE **[LP]**. | [main] |
| `poll` | `ForumPollDto \| null` | §3.3. | [main] (`question` [LP]) |
| `saved` | boolean | Reader saved it. | [main] |
| `achievement` | `AchievementDto \| null` | CELEBRATION only: `{ certificateId, source: ASSESSMENT\|COURSE\|MENTORSHIP, title, issuer, issuedByIcr, issuerLogoUrl, issuedAt, holderId, holderName, valid, verifyPath, imagePath }` (`dto.ts:4921-4940`). | [main] |
| `article` | `ForumArticleRefDto \| null` | A post announcing a live member article: `{ id, slug, title, excerpt, coverUrl: string\|null, readMinutes ≥1 }`. Web page `/blogs/<slug>`. The post's own words are in `postHtml` (often `""`). | [main] |
| `videos` | string[] | Inline videos in the body, as `/uploads/<file>` paths, in order. | [main] |
| `images` | string[] | Photos, in order, as **bare upload filenames** (plus the single attachment when it is a picture). ≤10. | [main] |
| `imageAlts` | string[]? | ALT text in the order of `images`; **omitted entirely** when no photo has any. | [LP] |
| `file` | `{ uploadId, fileName?: string\|null, fileSize?: number\|null } \| null`? | A non-picture attachment (PDF/Word/Excel) drawn under the words. Absent otherwise. Live sample: `{"uploadId":"b1ea5da194d4dbd980766360.pdf","fileName":"audit-checklist.pdf","fileSize":299}`. | [LP] |
| `audience` | string | `ANYONE \| FOLLOWERS \| CONNECTIONS` (CONNECTIONS [LP]). Always sent (`"ANYONE"` default). Only ANYONE posts may be reposted. | [main] |
| `group` | `ForumThreadGroupDto \| null` | Where it was posted: `{ kind: CHAPTER\|COUNCIL\|GROUP, id, name, slug, private?: boolean (GROUP only) }`. `authorIsAdmin` is set **only** in `GET /forum/threads?groupSlug=` lists [LP]; `logoUrl` is declared but **never sent** by the API. | [main] |
| `groupPinned` | `true`? | Pinned to the top of its group by a manager; sent wherever the card is drawn (seen live on a timeline card). | [LP] |
| `heldForGroup` | `true`? | Waiting for the group's managers; only its author is ever sent such a post. | [main] |
| `commentScope` | string? | `CONNECTIONS` or `NOBODY`; **absent means ANYONE**. | [LP] |
| `commentsOff` | `true`? | Present exactly when nobody may comment (`commentScope === NOBODY`). Older clients read only this. | [main] |
| `repostOf` | `ForumRepostRefDto \| null` | The post this one reposts while it is still public: `{ id, slug, title, kind?, excerpt, images?, imageAlts?, videos?, article?, author: ForumAuthorDto, createdAt }` (kind/images/imageAlts/videos/article [LP]). | [main] |
| `repostGone` | boolean | It reposted something now removed/no longer public. Website text: "The post this shared is no longer available." | [main] |
| `repostCount` | number | Undeleted reposts of this post (with or without words). | [main] |
| `latestReply` | `ForumReplyPreviewDto \| null` | Newest approved comment the reader may see: `{ id, author, excerpt (≤220), attachment?: { uploadId, fileName? }, createdAt }` (attachment [LP]). Skips comments by blocked members and comments (with their sub-thread) the reader hid. | [main] |
| `myRepostId` | string\|null | The reader's own **wordless** repost of this post → offer "Undo repost" (DELETE it). | [LP] |
| `impressions` | number? | Only on the **reader's own** posts: other members' timeline showings (sum of seen counts) + `viewCount`. Live: 58 and 21 on the vendor's two posts. | [LP] |
| `original` | `ForumThreadCardDto`? | Only on a **wordless** repost (no words, no inline media, no photos, no poll) whose original the reader may read: the original's full card with the reader's own state (`myVote`, `saved`, `myRepostId`…). Draw it under "<name> reposted this"; reactions/comments/save act on `original.id`. If the original is unreadable: `repostOf:null, repostGone:true`. | [LP] |
| `scheduledFor` | string\|null? | Only on the author's Scheduled list and in the answer to scheduling. Never on the timeline. | [LP] |
| `timeline` | `TimelineReasonDto` | §3.4. Not on `/forum/threads` lists. | [main] (2 fields [LP]) |

Not on the card (do not expect them): `canEdit`, `canDelete`, `bodyHtml`, `imageIds`, `attachment`,
`subscribed`, `updatedAt` (those are on `ForumThreadDto`, §5.13); author degree (ask `/network/relations`).
The website decides Edit/Delete/"Who can comment" by `author.id === me` and status ≠ LOCKED.

### 3.2 `ForumAuthorDto` (`dto.ts:4678-4687`, mapper `forum.mappers.ts:36-73`)
`{ id, firstName, lastName, avatarUrl?: string|null, headline?: string|null, reputation: number }`.
* `headline` = the member's `designation` (trimmed) if any, else their current experience row as
  `"<title> · <organisation>"`, else `null`. (The website draws it with " · " replaced by " @ ",
  `features/forum/model.ts authorLine`.) Note: network cards use a different rule (designation, else the
  default résumé's job title — `members/member-headline.ts`), so the two can differ.
* `company?` is declared in the type but **never sent**. No degree here.

### 3.3 `ForumPollDto` (`dto.ts:4970-4993`, mapper `toForumPoll` `forum.mappers.ts:306-324`)
`{ id, question: string|null [LP], totalVotes (members), options: Array<{ id, label, votes }>, myOptionId:
string|null, myOptionIds: string[], allowMultiple, closesAt: string|null, closed (closesAt ≤ now),
anonymous, resultsVisibility: 'AFTER_VOTE'|'AFTER_CLOSE', resultsHidden }`. While `resultsHidden`, every
`votes` is 0. A post's poll carries `question`; a discussion's poll has `question:null` (asks the title).
Live example: `timeline-top.json` item 7 (4 options, `closesAt` "2026-12-01T08:13:13.292Z").

### 3.4 `TimelineReasonDto` (`timeline.ts:130-149`, built at `timeline.service.ts:473-487`)
Every key is always present in live answers (nulls included):
* `source`: `OWN | CONNECTION | FOLLOWING | GROUP | NETWORK | HASHTAG | COLLEAGUE | MUTUAL | RECOMMENDED |
  POPULAR | DISCOVER` — the strongest tie, in this precedence (`rate()`, engine lines 316-342): OWN →
  GROUP (written **to** one of the member's chapters/councils/groups) → CONNECTION → FOLLOWING → NETWORK
  (a followed/connected person **commented**, else **reacted**; the latest such person) → HASHTAG (a
  followed tag) → COLLEAGUE (same company) → MUTUAL (2nd degree, not avoided) → GROUP (merely shares a
  chapter/council with the author) → RECOMMENDED (topic interest ≥ 0.3) → POPULAR (quality ≥ 0.55) →
  DISCOVER (tail).
* `actor`: `TimelinePersonDto|null` — NETWORK only. `action`: `"REACTED" | "COMMENTED" | null`.
* `reaction` **[LP]**: string|null — NETWORK+REACTED only: the actor's reaction kind (`LIKE`, `CELEBRATE`,
  `SUPPORT`, `LOVE`, `INSIGHTFUL`, `FUNNY`; null if unknown).
* `followedBy` **[LP]**: `TimelinePersonDto|null` — MUTUAL only: a shared connection (first 3 checked) who
  follows the author.
* `topic`: string|null — HASHTAG: the tag without `#`; RECOMMENDED: tag text or category name (live:
  `"Technology"`).
* `group`: string|null (name) — only when `source === "GROUP"`. `inGroup`: boolean — true only when the post
  was written to that group (false for "shares a chapter/council with the author").
* `degree`: `1 | 2 | null` (connected / has mutuals). `mutualCount`: number.
* Website line above the post (`frontend/src/components/timeline/TimelineCard.tsx:51-104`, English in
  `frontend/messages/en/timeline.json` → `TimelineCard.line`):
  * NETWORK with actor: COMMENTED → "<name> commented on this"; else by `reaction` (null → LIKE):
    "<name> likes this", "<name> celebrates this", "<name> supports this", "<name> loves this",
    "<name> finds this insightful", "<name> finds this funny" (with the actor's small photo).
  * MUTUAL with `followedBy` → "Followed by <name>" (with that person's photo).
  * HASHTAG with topic → "Because you follow #<topic>".
  * MUTUAL (no followedBy), RECOMMENDED, POPULAR, DISCOVER → "Suggested".
  * OWN, CONNECTION, FOLLOWING, GROUP, COLLEAGUE → no line. (A post written to a group shows the group
    on the card from `card.group`: "in {group}".)
  * Visitor (public feed): no line at all.

### 3.5 Live example (trimmed from `timeline-top.json` item 1, the reader's own group post)
```json
{"id":"cmwuf3mbl0056mygkjn6s5mvd","slug":"our-chiller-plant-handover-checklist-after-three-handovers-this-year-930367",
 "title":"Our chiller plant handover checklist, after three handovers this year…","kind":"POST","status":"OPEN",
 "moderation":"APPROVED","pinned":false,"tags":[],"category":null,"subcategory":null,
 "author":{"id":"cmuwohhe7000gmyasu76joi1p","firstName":"Vivek","lastName":"Vendor","avatarUrl":null,
   "headline":"Hard services and vendor management across mixed-use portfolios","reputation":0},
 "replyCount":0,"viewCount":0,"score":0,"likes":0,"hasAcceptedAnswer":false,"myVote":null,"myReaction":null,
 "reactions":{},"poll":null,"saved":false,"achievement":null,"article":null,"videos":[],
 "postHtml":"<p>Our chiller plant handover checklist, … What would you add?</p>","images":[],"audience":"ANYONE",
 "group":{"kind":"GROUP","id":"cmwuf3m0m004smygkpjcy1pc5","name":"Pune Site Heads (preview)","slug":"pune-site-heads-preview-49f38b","private":false},
 "groupPinned":true,"repostOf":null,"repostGone":false,"repostCount":0,"latestReply":null,"myRepostId":null,
 "impressions":58,
 "timeline":{"source":"OWN","actor":null,"action":null,"topic":null,"group":null,"inGroup":false,"degree":null,
   "mutualCount":0,"reaction":null,"followedBy":null}}
```

---

## 4. Card relation data (degree badge, Follow state)

* Degree "• 1st / • 2nd / • 3rd+": not on the card. The website asks `GET /network/relations?ids=` for every
  author/commenter/reactor on screen (batched, §6.1) and shows `degree ?? 3` (null relation or `state:"SELF"`
  → nothing) (`frontend/src/features/forum/components/PersonActions.tsx:34-52`).
* "+ Follow"/"Following" and the menu's "Unfollow <first name>": the website loads the set of people the
  reader follows once: `GET /members/me/following?page=1&limit=100` (ids of `data[]`)
  (`FollowAuthorButton.tsx:18-22`). Followed people beyond the first 100 read as not followed.

---

## 5. Forum actions a card uses

Controllers: `backend/src/modules/forum/forum-threads.controller.ts` (`@Controller('forum')`),
`forum-replies.controller.ts` (`@Controller('forum/replies')`), `post-schedule.controller.ts`
(`@Controller('forum/scheduled-posts')`). DTOs: `backend/src/modules/forum/dto/forum.dto.ts`.
Every write refuses a sanctioned member with **403** `code: "FORUM_SANCTIONED"`: "A moderator has paused your
posting in the Community for now. You can still read and react." (MUTE: blocks posting, replies, edits,
poll votes) or "A moderator has barred you from taking part in the Community for now. You can still read it."
(BAN: also reactions and reports) (`forum-access.service.ts:80-88`). `GET /forum/me` →
`ForumAccessDto { reputation, level, requiresApproval, canModerate, sanction?: {kind, reason, endsAt}|null }`
tells the composer this up front **[main]**.

### 5.1 React / un-react a post  **[main]** (LOVE, FUNNY **[LP]**)
* `POST /forum/threads/:id/vote` (controller 184-188), auth required. Body `{ value: 1, reaction?: LIKE |
  CELEBRATE | SUPPORT | LOVE | INSIGHTFUL | FUNNY }` (`ForumVoteDto` 419-431; omitted reaction = LIKE;
  `value: -1` is a dislike — LinkedIn has none, do not use). On **[LP]** a legacy `SUSTAINABLE` is stored as
  LIKE. On **[main]** the accepted set is LIKE, CELEBRATE, SUPPORT, INSIGHTFUL, SUSTAINABLE: `LOVE` or `FUNNY`
  answer 400.
* `DELETE /forum/threads/:id/vote` clears it (controller 219-223).
* Response (both) **201/200** `{ value: 1|0|-1, reaction: string|null, changed: number }`
  (`forum-votes.service.ts:216-270`). Changing kind keeps counts (`changed: 0`). The response does **not**
  carry new counts: update `likes`, `reactions[kind]`, `myVote`, `myReaction` locally.
* 404 "Discussion not found" when the post is not readable, not approved, or deleted.
* Picker order and names (`FORUM_REACTION_META`, `enums.ts:4797-4804`): Like, Celebrate, Support, Love,
  Insightful, Funny.

### 5.2 Who reacted  **[main]** (read-rule check **[LP]**)
* `GET /forum/threads/:id/reactions` (by **id**, not slug) and `GET /forum/replies/:id/reactions`; auth
  required. Query: paging + `reaction?` (one of the 6; SUSTAINABLE → 400 on LP).
* Response `Paginated<ForumReactorDto>`, newest first: `{ user: ForumAuthorDto, reaction: string, reactedAt }`.
  Only +1s; deactivated accounts left out. Per-kind tab counts come from the card's `reactions` map (the
  endpoint returns no counts per kind). Blocked members are **not** filtered here (code reading:
  `forum-votes.service.ts:142-197` has no block filter). Live: `forum-reactions.json` (total 184).

### 5.3 Save / unsave  **[main]**
`POST /forum/threads/:id/save` → 201 `{ saved: true }`; `DELETE …/save` → `{ saved: false }`. 404
"Discussion not found" when unreadable. Toasts on the website: "Post saved" / "Removed from saved posts".

### 5.4 Poll vote / undo / voters
* `POST /forum/threads/:id/poll/vote` **[main]**: body `{ optionId }` (single choice) or `{ optionIds: [] }`
  (multiple; replaces the earlier picks; ≤4). Response **201** `ForumPollDto` (fresh counts, `myOptionIds`).
  Errors: 404 `errors.forum.pollNotFound` "This discussion has no poll."; 400 `pollDiscussionClosed` "This
  discussion is closed, and so is its poll."; 400 `pollClosed` "This poll has closed."; 400 "Pick an option to
  vote."; 400 "This poll takes one answer."; 400 "That is not one of this poll's options."
* `DELETE /forum/threads/:id/poll/vote` **[LP]** (LinkedIn's Undo): → `ForumPollDto` with `myOptionIds: []`;
  same 404/400s while open.
* `GET /forum/threads/:id/poll/voters?optionId=&page=&limit=` **[main]**: `Paginated<{ user, optionId,
  votedAt }>`; 403 "Votes in this poll are anonymous." / "The results show once the poll closes." / "Vote in
  the poll to see who voted."

### 5.5 Comments: list  **[main]** (`sort`, `editedAt`, `hiddenByMe`, photo-only **[LP]**)
* `GET /forum/threads/:slug/replies` (by **slug**), optional auth (public post readable signed out).
  Query: paging + `sort?` = `relevant | recent` (`ForumRepliesQueryDto` 409-417). Website card: `sort=relevant`
  default, `limit=10`, shows 2 then +10 per press (`CardReplies.tsx:44-46, 614`).
* With `sort` **[LP]** (`forum-replies.service.ts:125-219`): pages over **top-level** comments only
  (`meta.total` = number of top-level comments; live 40 while the card says `replyCount` 52); `relevant` =
  likes desc, then newest, then id; `recent` = newest first. Each comment carries `children` = its newest
  ≤**20** replies per parent, ≤**200** per level, ≤**6** levels deep; within `children` the order is accepted
  first, then score desc, then **oldest first**.
* Without `sort` (and on **[main]**, which strips it): pages over **all** replies oldest-first, tree rebuilt
  per page (accepted first, score desc, oldest first; an orphan whose parent is on another page is promoted
  to the top level).
* A followers-only or connections-only post (or a private-group post) the reader may not open answers an
  **empty page** (200), not 404; 404 "Discussion not found" only when no such slug exists.
* Item `ForumReplyDto` (`dto.ts:5019-5045`): `{ id, threadId, parentId: string|null, bodyHtml, moderation,
  author: ForumAuthorDto, score, likes, accepted, attachment: { uploadId, fileName, fileSize }|null, myVote,
  myReaction, reactions, canEdit (author or moderator), createdAt, updatedAt, editedAt: string|null [LP],
  hiddenByMe?: true [LP], children: ForumReplyDto[] }`. Replies by members blocked either way are left out.
  A comment may be only a picture (`attachment`, `bodyHtml` `""`) [LP].
* Delete rights: the writer, a moderator, **or the post's author** [LP] — `canEdit` does not say the last
  one; compute `canDelete = reply.canEdit || post.author.id === me`.
* Live: `forum-replies-relevant.json` (`sort=relevant`, 20 roots, 7 with one child).

### 5.6 Comments: write, edit, delete, react, hide
* `POST /forum/threads/:id/replies` (by **id**) **[main]**: body `{ bodyHtml: string (≤50 000), parentId?,
  uploadId?, fileName?, fileSize? }` → **201** `ForumReplyDto` (children `[]`). `bodyHtml: ""` allowed with
  an `uploadId` **[LP]** (main: 400 "Write something before posting."). Errors: 404 "Discussion not found";
  403 `code FORUM.COMMENTS_OFF` "Comments are turned off for this post." [main]; 403
  `code FORUM.COMMENTS_CONNECTIONS` "Only connections can comment on this post." [LP]; 403 "This discussion is
  locked, so it is not taking new replies." / "This discussion has been archived." / "This discussion is still
  awaiting review."; 400 "The reply you are answering is no longer here."; 400 `errors.forum.writeSomething`
  "Write something before posting."; 400 "Upload the file again — that one is not yours to attach."
  Comment-control rule (`post-audience.ts:73-81`): moderators always; NOBODY refuses everyone else
  (the author too); CONNECTIONS admits the author and their connections.
* `PATCH /forum/replies/:id` `{ bodyHtml }` → `ForumReplyDto` with `editedAt` set [LP]. 403
  `errors.forum.editOwnReplies` "You can only edit your own replies."; 400 `errors.forum.replyCannotBeEmptied`
  "The reply cannot be emptied — delete it instead."
* `DELETE /forum/replies/:id` → `{ success: true }`; 403 `errors.forum.deleteOwnReplies` "You can only delete
  your own comments, or comments on your own post."
* `POST /forum/replies/:id/vote` `{ value: 1, reaction? }` / `DELETE /forum/replies/:id/vote` → same shape as
  §5.1; 404 "Reply not found".
* `POST /forum/replies/:id/hide` / `DELETE …/hide` **[LP]** ("I don't want to see this") → `{ hidden: true|false }`;
  only for a comment on a post the reader may open (404 "Reply not found"). Folds the comment and its replies
  for this reader only; the count does not change.

### 5.7 Report  **[main]**
`POST /forum/reports` body `{ threadId?: string, replyId?: string (exactly one), reason: SPAM | ABUSE |
OFF_TOPIC | SELF_PROMOTION | MISINFORMATION | OTHER, note?: string ≤1000 }` → 201 `{ id, status: "PENDING" }`.
Errors: 400 "Report a discussion or a reply, not both and not neither."; 404 "That content is no longer here.";
400 "Delete your own post rather than reporting it."; 409 "You have already reported this. A moderator is
looking at it." Reason labels (`FORUM_REPORT_REASON_LABELS`): Spam; Abuse or harassment; Off topic; Undisclosed
self-promotion; Misleading or incorrect; Something else. A reported post leaves the reporter's timeline at the
next ranking.

### 5.8 Repost
* **Instantly** (website `frontend/src/features/forum/components/repost.ts:36-66`):
  `POST /forum/threads` with `{ kind: "POST", bodyHtml: "", repostOfId: <original id>, topicCategory?:
  <original category.key>, topicSubcategory?: <subcategory.key|null>, tags: <original tags> }`, where the
  original id is `card.repostOf?.id ?? card.id`. → **201 `ForumThreadDto`**. **[LP]**: pressing twice returns the
  member's existing wordless repost (same place) instead of a second one (`wordlessRepost`,
  service 1476-1497); **[main]** creates a second one.
* `repostOfId` is followed through wordless reposts to the original, and accepted only for a post anyone may
  read (approved, ANYONE, public or no group, not scheduled, author active, article/certificate still standing)
  (`repostable`, service 1499-1509). Otherwise it is ignored, and an empty body then fails 400 "Add something to
  the body before posting." Offer Repost only when `audience` is not FOLLOWERS/CONNECTIONS (website rule).
* **Undo**: `DELETE /forum/threads/<myRepostId>` → `{ success: true }`. For a "reposted this" card use
  `original.myRepostId` (or the outer card's `id` when its author is the reader).
* **With thoughts**: the post box with `repostOfId` and words/media (§5.10). The card then embeds `repostOf`.
* Website words: "Repost with thoughts", "Repost instantly", "Undo repost"; toasts "Reposted. Your followers will
  see it on their timelines." / "Your repost was removed."

### 5.9 Single post page  **[main]**
`GET /forum/threads/:slug`, optional auth → `ForumThreadDto` = card fields **plus** `bodyHtml`,
`acceptedReplyId?`, `attachment?: {uploadId, fileName?, fileSize?}|null`, `imageIds?: string[]` (photos added
with "Add photos", without the attachment), `subscribed?`, `canEdit?` (author or moderator), `canModerate?`,
`updatedAt` (`dto.ts:5006-5017`, `findBySlug` service 483-507). **Not** included here: `latestReply`,
`myRepostId`, `impressions`, `original`, `timeline`. 404 "Discussion not found" when unreadable (own pending
posts are readable by their author). Use it to prefill an edit (the card has no `bodyHtml`/`imageIds`).
`POST /forum/threads/:id/view` (optional auth) → `{ success: true }` records one view per signed-in non-author
(adds to `viewCount` and the author's impressions); the website calls it when the post page opens.
`GET /forum/threads/:id/viewers` → `Paginated<{ user, viewedAt }> & { hidden: number }`.

### 5.10 Create a post (the post box)  **[main]** (fields marked **[LP]**)
`POST /forum/threads`, auth required, body `CreateForumThreadDto` (dto 116-309; service `create` 509-610).
What the website sends (`frontend/src/features/forum/composer/PostComposer.tsx:441-497`):
```
{ kind: "POST",
  bodyHtml: words + (video ? `<video src="/uploads/<file>" controls></video>` : ""),
  tags: [#hashtags in the words, lower-case, ≤5],
  imageIds: [filenames], imageAlts: [alt per photo] [LP],
  uploadId?, fileName?, fileSize?            // a document
  audience: "ANYONE" | "FOLLOWERS" | "CONNECTIONS"[LP],
  commentScope: "ANYONE" | "CONNECTIONS" | "NOBODY" [LP],  commentsOff: commentScope === "NOBODY",
  scheduledFor?: ISO [LP],
  pollQuestion? [LP], pollOptions?: string[], pollClosesAt?: ISO,   // post box: duration 1/3/7/14 days, default 7
  chapterId? | councilId? | groupId?,         // at most one
  repostOfId?, topicCategory?, topicSubcategory? }
```
Rules and limits:
* `bodyHtml` string required (may be `""`), markup ≤ 50 000 chars; a POST's **plain text ≤ 3 000** chars
  (400 "A post can be up to 3,000 characters. For something longer, write an article."). Empty words are allowed
  only with a poll, a repost, photos or a document (else 400 "Add something to the body before posting.").
* `title`/`topicCategory` not needed for `kind: "POST"`; the API makes the title from the opening line.
* Photos: ≤ **10**, each the caller's own `forum-attachment` image (400 "Upload the photo again — that one is
  not yours to add."); ALT ≤ 1 000 chars each. Tags: array ≤ 5 (6+ → 400), each normalised to lower-case,
  spaces→hyphens, ≤32 chars.
* One kind of media per POST **[LP]**: photos OR one video OR one document (400 `errors.forum.postMediaOneKind`
  "A post takes photos, a single video or a document, one kind at a time."); a poll carries none (400
  `errors.forum.pollTakesNoMedia` "A poll stands on its own: it cannot carry photos, a video or a document.").
* Poll: options 2–4 (API allows ≤80 chars; the post box uses ≤30), duplicates (case-insensitive) dropped
  (400 "A poll needs at least 2 different options."); question ≤140; `pollClosesAt` in the future and ≤90 days
  (400 "Pick a closing date in the future." / "A poll can run for at most 90 days."); `pollAllowMultiple`,
  `pollAnonymous`, `pollResults: AFTER_VOTE|AFTER_CLOSE` (AFTER_CLOSE needs a close date).
* `audience` is forced to ANYONE for a post addressed to a chapter/council/group.
* Schedule **[LP]**: only a new POST that is not a repost (400 `errors.forum.scheduleOnlyPosts` "Only a new post of
  your own can be scheduled, not a discussion or a repost."); 10 min to 3 months ahead, ±2 min leeway (400
  `scheduleTooSoon` "Choose a time at least 10 minutes from now." / `scheduleTooFar` "Choose a time within the next
  3 months." / `scheduleInvalid` "Choose the date and time to post it.") (`packages/shared/src/schedule.ts`).
  A scheduled post answers `ForumThreadDto` + `scheduledFor` and is in no list until its time.
  `GET /forum/scheduled-posts` → `ForumThreadDto[]` (soonest first, ≤100); `PATCH /forum/scheduled-posts/:id`
  `{ scheduledFor: ISO|null }` (null = now) → `ForumThreadDto`; 400/404 `errors.forum.notScheduled` "This post is
  not scheduled. It may already be up."
* Place: 400 `errors.forum.oneGroup` "A post goes to one chapter or one council, not both."; 403
  `errors.forum.notInGroup` "You can address a post only to a chapter or council you belong to."; a member group
  answers with its own `GROUP.*` refusal. `GET /forum/groups/mine` → `ForumThreadGroupDto[]` (chapters, councils,
  then groups with `private`) for the "Post to …" choice **[main]**.
* Response **201 `ForumThreadDto`** (§5.9 shape, `canEdit: true`). It has no `timeline` field.
* Mentions: `<a href="/members/{id}">@Name</a>`; `GET /members/mentionable?search=<≥2 chars>&limit=1..10`
  → `Array<{ id, firstName, lastName, avatarUrl, headline, profileSlug }>` **[main]**.

### 5.11 Edit, delete, comment control  **[main]**
* `PATCH /forum/threads/:id` body = any create field except poll fields, `repostOfId`, `chapterId`,
  `councilId`, `groupId`, `scheduledFor`; `uploadId/fileName/fileSize` may be `null` to remove the document
  (`UpdateForumThreadDto` 313-327, service `update` 902-1026). → `ForumThreadDto`. A POST stays a POST; its title
  follows its new words; the audience may change (not for a placed post). Errors: 404 "Discussion not found";
  403 "You can only edit your own discussions." / "This discussion is locked."; 400 "The body cannot be emptied —
  delete the discussion instead."; the media rules of §5.10 when photos/document/video change.
* Comment control only: `PATCH /forum/threads/:id` `{ commentScope: "ANYONE"|"CONNECTIONS"|"NOBODY", commentsOff:
  <scope === NOBODY> }` (website `CommentControl.tsx:103-109`). On main send `commentsOff` (true/false) only.
* `DELETE /forum/threads/:id` → `{ success: true }`; 403 "You can only delete your own discussions."

### 5.12 "Send" a post in a message  **[main]**
Website (`frontend/src/features/forum/components/SendPostDialog.tsx:36-114`): pick up to **15** connections from
`GET /network/connections?search=&sort=recent&limit=20&page=` (`Paginated<ConnectionDto>`), then for **each**
person `POST /messaging/conversations { participantIds: [personId], message: "<note>\n<absolute post URL>" }`
(note omitted when empty; URL = site origin + `/community/<slug>`, no share tags). The API reuses the plain 1:1
thread with exactly those two people or creates one, sends `message` as the first/next message, and answers the
conversation (`messaging.service.ts:765-808`). 403 `errors.blocks.cannotMessage` "You can't message this member."
when either blocked the other. "Copy link" uses `https://<site>/community/<slug>?utm_source=share_via&
utm_medium=copy_link&utm_content=discussion` (`frontend/src/lib/shareLink.ts`).

---

## 6. Network

Controller `backend/src/modules/network/network.controller.ts`, DTOs `backend/src/modules/network/dto/network.dto.ts`,
contract `packages/shared/src/network.ts`, errors `backend/src/modules/network/network-errors.ts` (every refusal
carries `code: "NETWORK.<REFUSAL>"`).

### 6.1 `GET /network/relations?ids=a,b,c`  **[LP]**
* Optional auth. `ids`: comma-separated or repeated, trimmed, de-duplicated, **1–50** ids, each ≤40 chars
  (`RelationsQueryDto` 99-113; 51+ → 400).
* Response `{ relations: { [id]: ConnectionRelationDto | null } }` — every asked id is a key; `null` where the
  single route would 404 (no such member, inactive, private profile, or blocked either way).
* Website batches every relation asked within **10 ms** into one request of ≤50 ids
  (`relationLoader.ts`). Live: `network-relations.json` (9 ids: SELF, CONNECTED×2, INVITED_ME, NONE×5).

### 6.2 `GET /network/relation/:userId`  **[main]**
Optional auth → `ConnectionRelationDto` or 404 "Member not found". **[LP]** also 404 for a member blocked either way.

`ConnectionRelationDto` (`network.ts:98-110`): `{ state: "SELF" | "CONNECTED" | "INVITED_BY_ME" | "INVITED_ME" |
"NONE", degree: 1|2|3|null (null when out of network, signed out, or SELF), mutualCount: number, mutuals:
NetworkPersonDto[] (first ≤3), invitationId: string|null (theirs for INVITED_ME, the reader's for INVITED_BY_ME),
connections: number (their connections with public profiles) }`. Signed out: `state "NONE"`, only `connections`
meaningful. An invitation the reader **ignored** reads as `NONE` to the reader (Connect then accepts it); an
ignored invitation still reads as `INVITED_BY_ME` to its sender.

`NetworkPersonDto`: `{ id, profileSlug: string|null, firstName, lastName, avatarUrl: string|null, headline:
string|null, company: string|null, coverImage: string|null, nextRole: boolean [LP] }` (on main `coverImage?`
optional and headline = designation only).

### 6.3 Connect and answer  **[main]**
* `POST /network/invitations` `{ userId, note?: string ≤300 }` → **201** `{ outcome: "SENT" | "CONNECTED",
  relation: ConnectionRelationDto }` (CONNECTED when they had already invited the sender).
  Refusals (`decideInvite`, `invitation-policy.ts:69-82`, in this order): 400 `NETWORK.SELF` "You cannot connect with
  yourself."; 404 `NETWORK.NOT_CONNECTABLE` "Member not found"; 409 `ALREADY_CONNECTED` "You are already connected
  with this member."; 409 `YOUR_LIMIT` "You have reached the limit of {limit} connections. Remove one to add another."
  (rendered in English as "…limit of 30000 connections…", checked with the shared `translate`);
  409 `THEIR_LIMIT` "This member has reached the limit of connections and cannot accept more."; 403
  `PROFILE_PRIVATE` "Make your profile public before you invite people to connect, so they can see who is asking.";
  409 `ALREADY_INVITED` "You have already invited this member. Your invitation is waiting for their answer.";
  409 `COOLDOWN` (+ `retryInDays`) "You withdrew an invitation to this member. You can invite them again in N days.";
  **429** `WEEKLY_LIMIT` "You have sent 100 invitations this week, the most allowed. You can send more next week."
  (a business 429 — do not treat it as the rate limiter).
* `POST /network/invitations/:id/accept` → **200** `ConnectionRelationDto`; `POST …/:id/ignore` → **200**
  `{ ignored: true }`; `DELETE /network/invitations/:id` (withdraw) → `{ withdrawn: true, reinviteInDays: 21 }`.
  404 "Invitation not found"; 409 `NETWORK.INVITATION_CLOSED` "This invitation is no longer open."
* `GET /network/invitations?direction=received|sent&page=&limit=` → `Paginated<{ id, direction, person:
  NetworkPersonDto, note, sentAt, mutualCount }>`.
* Limits (`NETWORK_LIMITS`): 30 000 connections, 100 invitations / 7 days, note 300, re-invite cooldown 21 days.

### 6.4 Follow / unfollow a member  **[main]**
`POST /members/:id/follow`, `DELETE /members/:id/follow` (`members.controller.ts:126-136`; `:id` may be the id or the
profile slug) → `{ followers, following, viewerFollows }`. 400 "You cannot follow yourself."; 404 "Member not
found" (private profile, inactive, or blocked either way). Who I follow: `GET /members/me/following?page&limit
[&outside=connections [LP]]` → `Paginated<{ id, profileSlug, firstName, lastName, avatarUrl, designation,
company: {name}|null, followedAt, viewerFollows }>` (public profiles only).

### 6.5 People you may know  **[main]** (`page`, `mutuals`, `imageUrl`, cohort **[LP]**)
* `GET /network/suggestions?limit=1..24 (default 12)&page=1..10 [LP]` → **array** `ConnectionSuggestionDto[]`:
  NetworkPersonDto + `{ score: 0..100, reason: SuggestionReasonDto, mutualCount, mutuals: NetworkPersonDto[]
  (≤1) [LP] }`. A page shorter than `limit` is the last. Excludes the reader, connections, open invitations
  either way, dismissed people, blocked either way, hidden profiles.
* `SuggestionReasonDto = { signal: MUTUAL|COMPANY|SCHOOL|GROUP|FOLLOWS_YOU|YOU_FOLLOW|ACTIVE, count?, name?,
  imageUrl? [LP] }`. Website words (`community.SuggestionReason`): MUTUAL "{count} mutual connection(s)";
  COMPANY "Also at {name}" ("From a company you know"); SCHOOL "Also studied at {name}" ("Studied where you did");
  GROUP "Also in {name}" ("In a group you belong to"); FOLLOWS_YOU "Follows you"; YOU_FOLLOW "You follow them";
  ACTIVE "Active in the Community". Mutual line: "{first} is a mutual connection" / "{first} and {n} other mutual
  connection(s)".
* `GET /network/suggestions/cohort?signal=MUTUAL|COMPANY|SCHOOL|GROUP&name=<required unless MUTUAL>&limit&page`
  **[LP]** → the same array for one section ("Show all").
* `POST /network/suggestions/:userId/dismiss` → **200** `{ dismissed: true }` (404 "Member not found").
* Timeline use (website): a compact "People you may know" row after post index **2** with
  `GET /network/suggestions?limit=8` (`TimelinePage.tsx:257`). Live: `network-suggestions.json`.

---

## 7. Groups row ("Groups you may like")  **[main]** (`joinApproval` **[LP]**)
* `GET /groups/suggestions?limit=1..12 (default 6)` (`groups.controller.ts:77-82`), auth required → **array**
  `GroupSuggestionDto[]` = `GroupCardDto` + `{ score, reason: { signal: CONNECTIONS|TOPIC|POPULAR, count?, name? } }`.
  `GroupCardDto`: `{ id, slug, name, description, logoUrl, coverUrl, visibility: PUBLIC|PRIVATE, listed, topics[],
  industries[] (JOB_INDUSTRIES keys), location, memberCount, joinApproval: ANYONE|CRITERIA|ADMIN [LP], viewerRole,
  viewerStatus }`. Reason words (`groups.GroupReason`): "{n} of your connections is/are member(s)", "About {name},
  which you follow" / "On a topic you follow", "Popular on ICR".
* Website: row after post index **6** with `limit=3`, title "Groups you may like", "See all" → `/groups?tab=discover`.
* Join: `POST /groups/:slug/join { note?: ≤300 }` → **200** `{ outcome: "JOINED" | "REQUESTED", group: GroupDto }`;
  refusals `code GROUP.*` (`group-errors.ts`): 404 NOT_FOUND (also for BLOCKED), 409 ALREADY_MEMBER /
  ALREADY_REQUESTED / JOINED_LIMIT ("You belong to 100 groups…"), etc.
* Live: `groups-suggestions.json` (one PUBLIC group, reason POPULAR).

---

## 8. Blocking  **[main]**
* `POST /members/:id/block` → 201 `{ blocked: true }`; `DELETE /members/:id/block` → `{ blocked: false }`;
  `GET /members/me/blocked` → `Array<{ id, profileSlug, firstName, lastName, avatarUrl, designation, blockedAt }>`.
  400 `errors.blocks.blockSelf` "You cannot block yourself."; 404 "Member not found". Blocking deletes follows and
  connections both ways, **[LP]** deletes (rather than withdraws) open invitations and their notices.
* What the timeline does: the forum read rule (`audienceWhere`, `forum-visibility.ts:46-65`) adds
  `author is not blocking/blocked by the reader`, so a blocked member's posts are not candidates, drop out of
  frozen later pages, are not counted by `updates`, and cannot be voted on, saved, replied to or reported (404).
  Their comments are left out of reply lists and of `latestReply`. A wordless repost of their post loses its
  `original` (→ `repostGone: true`). Not filtered (code reading): the reactors list (§5.2) and the `repostOf` embed
  of a repost **with thoughts** (it checks only that the original is public).

---

## 9. The read rule (who sees a post) — `backend/src/modules/forum/forum-visibility.ts`
`readableThreadWhere(viewerId)` (123-144): not deleted, **not scheduled** [LP], and either the viewer's own post
(any moderation state) or: approved + author active + certificate/article still standing + `audienceWhere`:
`audience ANYONE`, or the viewer is the author, or FOLLOWERS and the viewer follows the author, or CONNECTIONS
[LP] and the viewer is connected to the author; plus `groupWhere` (no group, or a live group that is PUBLIC or has
the viewer as ACTIVE member; a post held for managers is its author's only); plus the block filter. Moderators
skip the audience part. Every lookup by id (vote, save, poll, replies POST, reactions, report, hide) applies it,
so an unreadable id answers 404.

---

## 10. Rate limits and throttles
* Global: `ThrottlerModule.forRoot([{ ttl: 60_000, limit: 120 }])` (`backend/src/app.module.ts:100`), guard
  `SsrAwareThrottlerGuard`. Bucket key = sha256(`<ControllerClass>-<handlerName>-default-<req.ip>`)
  (`@nestjs/throttler` 6.5.0 `generateKey`), so **each route handler has its own 120/min per IP**; storage is
  in memory per API process. `req.ip` is the visitor's address only where `TRUST_PROXY` is set (production
  compose). Many phones behind one carrier NAT share a bucket.
* Over the limit: **429**, header `Retry-After: <seconds>`, body message `"ThrottlerException: Too Many Requests"`.
* Per-route throttles touching this feature: `POST /auth/login` 30/min; `POST /messaging/conversations/company`
  and `/messaging/conversations/job` 30/hour (not the Send route). None on timeline, forum, network, members,
  groups or uploads. Business limits that look similar: `NETWORK.WEEKLY_LIMIT` (429), group invitations 100/day.
* The website's steady load on one open timeline: `/timeline/updates` 1/min, `/timeline/signals` ≤12/min,
  `/network/relations` one per batch of new names, everything else on demand.

---

## 11. How the website drives the home timeline (call sequence)
`frontend/src/components/timeline/TimelinePage.tsx` (`TimelineFeed`) and `frontend/src/features/timeline/api.ts`:
1. `GET /timeline?sort=top&page=1&limit=10` (member) or `GET /timeline/public?sort=top&page=1&limit=10` (visitor).
2. Infinite scroll: next page when the sentinel is within 240 px: `page+1, limit=10, asOf=<page 1 asOf>` while
   `meta.hasNext`. De-dupe by id. "You have seen every post on your timeline." when no next page (member).
3. `GET /timeline/rails` once (stale after 5 min); rows after posts 0/4/9/13. `GET /network/suggestions?limit=8`
   after post 2; `GET /groups/suggestions?limit=3` after post 6 (member only).
4. `GET /timeline/updates?since=<asOf>` every 60 s → "{n} new post(s)" pill → reset to page 1.
5. `POST /timeline/signals` every 5 s / on hide / on leave.
6. Per card: `GET /network/relations?ids=` (batched) for degree tags; `GET /members/me/following?page=1&limit=100`
   once; comments on demand `GET /forum/threads/:slug/replies?sort=relevant&page=&limit=10`.
7. Sort menu "Sort by: Top ▾" with Top ("Ranked for you") and Recent ("The newest posts from your network");
   empty states: Top "Your timeline is empty" / "Follow a few members or a hashtag, or join a chapter, and their
   posts appear here."; Recent "Nothing from your network yet" / "Recent order lists posts by people you follow,
   your chapters and councils, your company and the hashtags you follow."
8. Not interested / X → `POST /timeline/hides` (card becomes "This post is off your timeline. You will see fewer
   like it." + Undo → `DELETE`); Hide posts by → `POST /timeline/mutes` ("You won’t see posts by {name} on your
   timeline." + Undo); Report → `POST /forum/reports` ("Thanks for reporting this post. It is off your timeline,
   and a moderator will look at it.").

---

## 12. Live sample files (all GET, vendor@icr.test, 1 Dec 2026)
| File | Request | Notes |
|---|---|---|
| `timeline-top.json` | `GET /timeline?limit=10` | total 32; POST/QUESTION/DISCUSSION; OWN items carry `impressions`; a file post, a poll post, a video discussion, a NETWORK/COMMENTED item, an article post, `groupPinned`. |
| `timeline-recent.json` | `GET /timeline?sort=recent&limit=5` | total 21 (network sources only). |
| `timeline-rails.json` | `GET /timeline/rails` | 4 rows × 8. |
| `timeline-public.json` | `GET /timeline/public?limit=3` (no token) | total 29, all `POPULAR`. |
| `network-suggestions.json` | `GET /network/suggestions?limit=5` | all COMPANY reasons, `mutuals: []`. |
| `network-relations.json` | `GET /network/relations?ids=<9 ids>` | SELF, CONNECTED, INVITED_ME (with `invitationId`), NONE. |
| `forum-replies-relevant.json` | `GET /forum/threads/the-impact-of-ai-on-preliminary-site-feasibility-analysis-home-design/replies?sort=relevant` | meta.total 40 roots; `editedAt` null; no `hiddenByMe`. |
| `forum-reactions.json` | `GET /forum/threads/design-home-thread-david/reactions` | total 184, LIKE/CELEBRATE/INSIGHTFUL. |
| `groups-suggestions.json` | `GET /groups/suggestions?limit=3` | 1 group. |
| `_meta.json` | — | status codes, rate-limit headers, login response keys (no tokens). |

Not captured (not in the allowed GET list): `GET /forum/threads/:slug`, `/timeline/hashtags`, `/timeline/profile`,
`/timeline/updates`, `/network/relation/:id`, `/members/me/following`. Shapes above are from the code.

---

## 13. Things I could not confirm, or that look odd
* Which commit dev.icr.org.in runs (assumed `origin/main` per the brief).
* The local API's code version is inferred: `/health` uptime 67 484 s at 12:57 IST (started ≈18:12 IST 30 Nov,
  after the branch's last commit at 18:04), and it served LP-only routes/fields, so it runs LP code.
* `ForumAuthorDto.company` and `ForumThreadGroupDto.logoUrl` are declared in the shared types but never filled by
  the API.
* The timeline mixes discussions/questions into the LinkedIn-style feed; only `kind: "POST"` has `postHtml`.
* The reactors list does not hide blocked members; a repost-with-thoughts still embeds a blocked author's original.
* The website sends `POST /timeline/signals` without splitting at 50 entries; a batch above 50 would be a 400.
