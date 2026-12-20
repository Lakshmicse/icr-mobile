# ICR groups: API contract for the mobile Groups feature

Researcher slice: the exact portal API the app calls to draw and drive LinkedIn-style member groups, as the
website does it. Read with `docs/timeline/api_contract.md` (conventions, the post card, comments, reactions,
the post box), which this document does not repeat except where groups change something.

Sources: portal `E:/ICR/irc-portal`, working copy on branch `feat/linkedin-pass` at `2b3bfdc0` ("Merge main into
feat/linkedin-pass"). That branch was merged into `main` by PR #647 (`63d1ecd3`, 2 Dec 2026 09:14 IST).
`origin/main` (`6b2efa93`, 3 Dec 2026 10:10 IST) is 3 commits ahead of `2b3bfdc0` and none of them touch
`backend/src/modules/groups`, `backend/src/modules/forum` or `packages/shared/src`
(`git log 2b3bfdc0..origin/main` holds only the merge of #647 itself and docs PR #652; restricted to those three
paths it is empty; `git log origin/main..2b3bfdc0` is empty). So every path:line below is also `main`.

Live samples: captured 3 Dec 2026 05:16–05:19 UTC (a few unsaved edge checks until 05:23) from
`http://localhost:3001/api/v1` with GET only (plus one `POST /auth/login` per persona). Saved under
`test/fixtures/groups/`: 66 captures, each `{ _request: { method, path, viewer, status, capturedAt, source }, body }`,
plus `_meta.json` (personas, every capture's request, the dev probes); no token is stored. Personas
(`E:/ICR/irc-portal/e2e/fixtures/users.json`) and what they are locally (read from `MemberGroupMember` with SELECT):

| Persona | Id | Facility Heads Bengaluru (`facility-heads-check-mwswohea`: PRIVATE, listed, `postApproval` on, `joinApproval` ADMIN, 5 members) | Pune Site Heads (preview) (`pune-site-heads-preview-49f38b`: PUBLIC, listed, `joinApproval` ADMIN, 3 members) |
|---|---|---|---|
| `branchadmin@icr.test` Bina BranchAdmin | `cmuwohh9p000emyasx14j5xth` | OWNER | none |
| `vendor@icr.test` Vivek Vendor | `cmuwohhe7000gmyasu76joi1p` | MANAGER | OWNER |
| `buyer@icr.test` Bhavna Buyer | `cmuwohhij000hmyas5lcsccm4` | MEMBER (posts held) | MEMBER |
| `recruiter@icr.test` Rahul Recruiter | `cmuwohhr2000kmyasfd7mdiss` | MEMBER | REQUESTED ("I run two campuses in Hinjewadi.") |
| `professional@icr.test` Pooja Professional | `cmuwohhms000imyasn604jbhh` | MEMBER | OWNER (first owner) |
| `hiringmanager@icr.test` Hema HiringManager | `cmuwohhv7000mmyasu7m55q7p` | REQUESTED ("I look after two campuses in Whitefield.") | none |
| `companyadmin@icr.test` Chetan CompanyAdmin | `cmuwohh48000cmyas7c9xsqb9` | none (outsider) | none (outsider) |
| `superadmin@icr.test` Sana Admin (SUPER_ADMIN = "staff") | `cmuwohgyr000amyasksjoih2t` | none, but staff | none |

A third standing group, `ai-development-group-61d439` (PUBLIC, `postApproval` on, ANYONE, 1 member, owned by
`admin@icr.dev`, not a persona), appears in directory samples. 11 more groups exist locally but are deleted
(`deletedAt` set). **Not present locally, so not captured** (shapes below are from the code): an INVITED row, a
BLOCKED row, an unlisted group, a held post, a group with a welcome note, a CRITERIA group.

Dev probes: `https://dev.icr.org.in/api/v1`, 3 Dec 2026 ≈05:21 UTC, unauthenticated GET only. Dev's
`GET /health` reported `uptimeSeconds: 73043` (started ≈2 Dec 2026 09:00 UTC = 14:30 IST, after #647 was merged at 09:14 IST),
and its Swagger (`GET https://dev.icr.org.in/api/docs-json`, 200) is **byte-identical to the local API's** for every
`/groups*`, `/forum/threads` and `/forum/groups` path and for the schemas `CreateGroupDto`, `UpdateGroupDto`,
`GroupJoinRulesBodyDto`, `GroupNotificationsDto`, `JoinGroupDto`, `GroupMemberRefDto`, `GroupRoleDto`,
`CreateForumThreadDto`. Dev has 5 listed groups, all PUBLIC + ANYONE (real members' data: no dev body is saved).
Per-route answers are in the route table at the end (§16).

---

## 0. One version everywhere

Unlike the timeline document there are no `[main]`/`[LP]` markers here: the local API (up since ≈30 Nov 18:12 IST,
`GET /health` `uptimeSeconds: 232385` at 10:45 IST 3 Dec), the working copy and dev all serve the same groups
code. `ed647540` (30 Nov 18:04 IST, the branch head when that API started) differs from `2b3bfdc0` in nothing under
`backend/src/modules/groups`, `backend/src/modules/forum`, `backend/src/modules/uploads` or the shared groups files;
the only differences near this slice are a mentor notification kind (`admin.mentorship.profile`,
`mentor_profile_held`) and mentor DTO fields. Nothing in the groups API advertises a
version; the app may treat every route in this document as present on dev and production-to-be.

---

## 1. Conventions for every groups call

### 1.1 Base, auth, who is "staff"
* Base `{origin}/api/v1`; controller `@Controller('groups')` (`backend/src/modules/groups/groups.controller.ts:42-43`).
  All literal paths (`mine`, `invitations`, `suggestions`) are declared before `:slug` (controller comment 33-41), so
  a group can never be addressed by those slugs (a slug always ends in `-<6 hex>`, §9.3).
* Three kinds of route:
  * **Optional auth** (`@Public()` + `OptionalJwtAuthGuard`): `GET /groups` (controller 55-61) and
    `GET /groups/:slug` (93-100). Signed out they answer the visitor view. **A bad or expired token is treated as
    signed out, never 401** (`backend/src/common/guards/optional-jwt-auth.guard.ts:13-17`; checked live: `Bearer
    not-a-token` on `GET /groups/facility-heads-check-mwswohea` answered 200 with `viewerRole:null`, `viewer.canPost:false`).
    So refresh the access token before these two calls, or a member is silently shown the outsider page.
  * Same for the forum list the group feed uses, `GET /forum/threads` (`forum-threads.controller.ts:96-105`), and
    `GET /forum/threads/:slug` / `…/replies` (107-124).
  * **Signed in** (the global `JwtAuthGuard`): every other groups route. Signed out → **401**
    `{"statusCode":401,"message":"Unauthorized","path":…,"timestamp":…}` (live: `groups-mine-signedout-401.json`,
    `suggestions-signedout-401.json`, `glance-signedout-401.json`).
* **Staff**: the controller maps the caller to `{ id, staff: user.role === 'SUPER_ADMIN' }` (controller 30-31).
  A Super Admin may read and manage **any** group without being in it (`viewer.canManage`, `canAdminister`,
  `canSeeMembers`, `canReadPosts` all true; `canPost`, `canInvite` false; live `group-staff-private.json`). No other
  role or permission key widens anything; there is no staff console for groups (`docs/GROUPS.md:237`).
* Guards: only the global `JwtAuthGuard` (skipped by `@Public()`), `OptionalJwtAuthGuard` on the two optional routes,
  and the global throttler. No groups route carries `@Roles`, `@RequirePermissions` or a plan gate; every rule lives in
  `domain/group-policy.ts` and is applied by the services, so every rule's refusal comes from `group-errors.ts` (§10).
* Login: `POST /auth/login { email, password }` → `{ accessToken, refreshToken, user }` (live: exactly those keys).

### 1.2 Error envelope and refusal codes
* Body (`backend/src/common/filters/http-exception.filter.ts:64-81`): `{ ...extra, statusCode, message, path,
  timestamp }`. `extra` carries `code` for every groups refusal: **`code: "GROUP.<REFUSAL>"`**
  (`backend/src/modules/groups/group-errors.ts:5-12`). Live: `{"code":"GROUP.NOT_FOUND","statusCode":404,
  "message":"Group not found","path":"/api/v1/groups/no-such-group-000000","timestamp":"2026-12-03T05:17:21.628Z"}`
  (`group-not-found-404.json`).
* `message` is rendered in the caller's language (`?locale=` → saved `User.locale` → `Accept-Language` → `en`);
  read `code`, never the sentence. The English sentences are in §10.
* A DTO validation failure is **400** with `message: string[]` and no `code`, e.g. `["limit must not be greater
  than 100"]` (live, `GET /groups?limit=101`), `["days must be one of the following values: 15, 30, 90"]`
  (`analytics-days7-400.json`), `["status must be one of the following values: ACTIVE, REQUESTED, INVITED, BLOCKED"]`,
  `["location must contain no more than 10 elements"]`.
* Three refusals carry **no `code`** (§10.2): held post not found, post not in this group, description required.

### 1.3 Status codes
Nest answers `@Post` with **201** unless `@HttpCode(200)`. In this module only `POST /groups` (create) is 201;
`POST …/join`, `…/leave`, `…/invitations`, `…/requests/:userId/approve|decline`, `…/members/:userId/unblock`,
`…/posts/:threadId/pin`, `…/held-posts/:threadId/release|reject` are all **200** (controller 137, 152, 214, 221,
228, 248, 265, 288, 295). GET, PATCH, PUT, DELETE answer 200. `POST /forum/threads` (writing a group post) is 201.

### 1.4 Paging
* Query `PaginationQueryDto` (`backend/src/common/dto/pagination-query.dto.ts:7-40`): `page` int ≥1 (default 1),
  `limit` int 1–100 (default **20**), `search?` string, `sortBy?`, `sortDir` (ignored by groups).
* Envelope `{ data: T[], meta: { page, limit, total, totalPages, hasNext, hasPrev } }` with
  `totalPages = max(1, ceil(total/limit))` (`backend/src/common/utils/paginate.ts:4-11`).
* **Bare arrays, not the envelope:** `GET /groups/invitations`, `GET /groups/suggestions`, `GET /forum/groups/mine`.
* The website pages lists with `getNextPageParam = pages.length * limit < meta.total ? pages.length + 1 : undefined`
  (`frontend/src/features/groups/api.ts:80-81`).

### 1.5 Body and query validation
* Global pipe: `whitelist: true, forbidNonWhitelisted: false, transform: true, enableImplicitConversion: true`
  (`backend/src/main.ts:59-63`): **unknown body fields are silently dropped**, enums and limits are enforced.
* **Repeated query values** (the people filters, §7.1): send the key once per value, `location=Pune&location=Bengaluru`.
  `location[]=Bengaluru` also works (Express 4.22.1 `qs` parser; checked live, same 3 rows). A comma is never a
  separator: one value may hold a comma (`groups.dto.ts:217-221`). At most 10 values per filter, each ≤120 chars.
* Booleans in query strings must be the strings `"true"`/`"false"` (`admins`, `block`); anything else → 400.

### 1.6 Pictures
* `logoUrl`, `coverUrl`, `avatarUrl` and held-post `imageUrls[]` are root-relative `/uploads/<file>` (or `null`);
  draw as `{apiOrigin}/uploads/<file>` where `apiOrigin` = base without `/api/v1`. A smaller WebP copy: append
  `?w=` with one of **64, 128, 256, 512, 1024** (`packages/shared/src/upload-images.ts:62`). A person's
  `avatarUrl` may also be an absolute https URL (an old social photo).
* Forum cards keep the timeline formats (`images[]` bare filenames, `videos[]` full paths): see
  `docs/timeline/api_contract.md` §1.3.

### 1.7 Rate limits and caching
* 120 requests / 60 s per client IP **per route handler** (`ThrottlerModule.forRoot([{ ttl: 60_000, limit: 120 }])`,
  `backend/src/app.module.ts:100`). Live headers on every answer: `X-RateLimit-Limit: 120`, `X-RateLimit-Remaining`.
  No groups route has its own `@Throttle`. Over the limit: 429 with `Retry-After`. The business limit that looks
  like a throttle is `GROUP.INVITE_LIMIT` (409, 100 invitations per person per group per day).
* No groups route is cached, on the server or over HTTP (no `@CacheResponse`, no `Cache-Control` sent; live answers
  carried only `Vary: Origin`). `GET /forum/threads` is server-cached 60 s **for anonymous callers only**, pages ≤3
  without `search` (`forum-threads.controller.ts:99`, `backend/src/modules/cache/cache-keys.ts:82-88`), and only
  where the cache is on (dev: `cache.mode: "redis"`; local: off).

### 1.8 Which id each route wants

| Route family | Addresses the group by | Addresses a person / post by |
|---|---|---|
| Every `/groups/...` route | **slug** | `:userId` = user id; `:threadId` = forum thread id |
| `POST /forum/threads` | **`groupId`** (the group's id, body) | — |
| `GET /forum/threads?groupSlug=` | **slug** | — |
| Forum card `group` | `id`, `slug`, `name` | — |

A group's slug never changes (renaming keeps it, §9.3), so slugs are safe to store and deep-link.

---

## 2. Data shapes (`packages/shared/src/groups.ts`, `packages/shared/src/group-join.ts`)

Every group record becomes a card or a page in one place, `GroupPresenter`
(`backend/src/modules/groups/services/group-presenter.ts`), so a group reads the same in every list.

### 2.1 `GroupCardDto` (groups.ts:187-207; built by `GroupPresenter.card`, presenter 40-59)

| Field | Type | Meaning |
|---|---|---|
| `id` | string | cuid. What `POST /forum/threads { groupId }` wants. |
| `slug` | string | The address; every `/groups/:slug` route. |
| `name` | string | 3–100 chars, single-spaced. |
| `description` | string\|null | ≤2 000 chars. Required on create and edit (§9), so normally non-null. |
| `logoUrl`, `coverUrl` | string\|null | `/uploads/<file>`. Null → draw LinkedIn's stand-ins (website `components/groups/groupVisuals.tsx`). |
| `visibility` | `"PUBLIC"\|"PRIVATE"` | Fixed after creation. |
| `listed` | boolean | Always `true` for PUBLIC (`groupListed`, groups.ts:462-464). `false`: a private group left out of the directory and suggestions. |
| `topics` | string[] | ≤5, lower-case, no `#`, ≤40 chars each (`cleanGroupTopics`, groups.ts:466-479). ICR's own field (suggestions match on it). |
| `industries` | string[] | ≤3 `JOB_INDUSTRIES` keys (§9.5). Unknown keys are dropped on save. |
| `location` | string\|null | ≤120 chars, free text. |
| `memberCount` | number | ACTIVE members whose account is open (`memberCounts`, `prisma-group-catalog.ts:127-135`). |
| `joinApproval` | `"ANYONE"\|"CRITERIA"\|"ADMIN"` | How people join (§6.1). Always sent; the criteria themselves only to managers (`GroupDto.joinRules`). |
| `viewerRole` | `"OWNER"\|"MANAGER"\|"MEMBER"\|null` | The reader's role, **only while ACTIVE** (presenter 55). |
| `viewerStatus` | `"ACTIVE"\|"REQUESTED"\|"INVITED"\|null` | The reader's standing. **Never `BLOCKED`**: a block is reported as `null` (presenter 56-57). Null signed out. |

### 2.2 `GroupDto` = `GroupCardDto` + (groups.ts:209-229; presenter `page` 62-94)

| Field | Type | Meaning / who gets it |
|---|---|---|
| `rules` | string\|null | ≤4 000 chars. Everyone. |
| `postApproval` | boolean | "Require new posts to be reviewed by managers". Everyone. |
| `memberInvites` | boolean | "Allow members to invite people". Everyone. |
| `createdAt` | ISO string | When the group began. |
| `owner` | `GroupPersonDto\|null` | The first owner (`firstOwnerId`: ACTIVE OWNER with an open account, oldest `decidedAt`, then `createdAt`; `prisma-group-catalog.ts:145-152`). |
| `admins` | `GroupMemberDto[]` | At most **6** (`ADMINS_SHOWN`, presenter 11) ACTIVE owners and managers with open accounts, owners first, then by `decidedAt`, then user id (`admins`, catalog 162-169). The full list: `GET …/members?admins=true` (§7.1). Sent to everyone, signed out included. |
| `viewer` | `GroupViewerDto` | What the reader may do: §2.3. |
| `waiting` | `{ requests: number, heldPosts: number }\|null` | Only when `viewer.canManage`: pending requests (open accounts) and posts held in the last 14 days (presenter 71-74; catalog 198-200; ledger 150-157). `null` for everyone else. |
| `connections` | `{ count: number, people: GroupPersonDto[] }` | The reader's connections who are ACTIVE members, newest connection first; `people` = first **3** (`NETWORK_LIMITS.mutualPreview`), `count` capped at **500** (raw SQL `LIMIT 500`, catalog 328-339). Signed out `{count:0, people:[]}`. |
| `joinRules` | `GroupJoinRulesDto\|null` | Only for `canManage` (presenter 89-90); §2.7. |
| `welcomeNote` | string\|null | Only for `canManage`, and null when there is none (presenter 91). |
| `activity` | `GroupActivityBadgeDto` | The Active Group badge: §2.8. Everyone. |

### 2.3 `GroupViewerDto` — what the API says the reader may do (groups.ts:169-185; rule `viewerOf`, `domain/group-policy.ts:40-56`)
"Member" below means a row with `status: ACTIVE`. "Manager" means an ACTIVE OWNER or MANAGER.

| Field | Rule | Draw |
|---|---|---|
| `role` | the row's role if ACTIVE, else null | role tag |
| `status` | the row's status, else null | Join / Requested / Accept+Decline / Joined |
| `canReadPosts` | PUBLIC, or member, or staff | the feed vs. the "join to see" block (§4.3) |
| `canPost` | member (staff are **not**) | the post box |
| `canSeeMembers` | member, or staff (**members only, public or private**) | member list, facets |
| `canInvite` | member **and** (manager or `memberInvites`) — staff false | Invite button |
| `canManage` | manager, or staff | Manage group, requests, held posts, settings, pinning, removing members |
| `canAdminister` | ACTIVE OWNER, or staff | role changes, Delete group |
| `postsHeld` | `canPost` and `postApproval` and role MEMBER | "your post will wait for the managers" hint |
| `postNotices` | member and the row's bell is on | the bell's state (§4.5) |

Live matrix (all from `GET /groups/:slug`; P = Facility Heads private/postApproval, U = Pune public):

| Reader | File | role | status | read | post | seeMembers | invite | manage | administer | postsHeld | notices | `waiting` | `joinRules` |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Owner (P) | `group-owner-private.json` | OWNER | ACTIVE | T | T | T | T | T | T | F | T | `{requests:1,heldPosts:0}` | ADMIN |
| Manager (P) | `group-manager-private.json` | MANAGER | ACTIVE | T | T | T | T | T | F | F | T | `{1,0}` | ADMIN |
| Member (P, posts reviewed) | `group-member-private-postsheld.json` | MEMBER | ACTIVE | T | T | T | T | F | F | **T** | T | null | null |
| Member (U) | `group-member-public.json` | MEMBER | ACTIVE | T | T | T | T | F | F | F | T | null | null |
| Owner (U, co-owner) | `group-owner-public.json` | OWNER | ACTIVE | T | T | T | T | T | T | F | T | `{1,0}` | ADMIN |
| Requested (P) | `group-requested-private.json` | null | REQUESTED | F | F | F | F | F | F | F | F | null | null |
| Requested (U) | `group-requested-public.json` | null | REQUESTED | **T** | F | F | F | F | F | F | F | null | null |
| Outsider (P) | `group-outsider-private.json` | null | null | F | F | F | F | F | F | F | F | null | null |
| Outsider (U) | `group-outsider-public.json` | null | null | T | F | F | F | F | F | F | F | null | null |
| Signed out (P) | `group-signedout-private.json` | null | null | F | F | F | F | F | F | F | F | null | null |
| Signed out (U) | `group-signedout-public.json` | null | null | T | F | F | F | F | F | F | F | null | null |
| Staff, not a member (P) | `group-staff-private.json` | null | null | T | **F** | T | **F** | T | T | F | F | `{1,0}` | ADMIN |
| Invited (code only) | — | null | INVITED | PUBLIC only | F | F | F | F | F | F | F | null | null |
| Outsider of an **unlisted** PRIVATE group (code only) | — | as "Outsider (P)"; the card says `listed: false`; reachable only by its slug (not in the directory or suggestions) | | | | | | | | | | | |
| Blocked (code only) | — | **404 `GROUP.NOT_FOUND`** "Group not found" from `GET /groups/:slug`, `…/glance`, `POST …/join`, `PUT …/notifications` and a post to it (`placeFor`); other routes answer their usual 403 (§4.1) | | | | | | | | | | | |

### 2.4 People: `GroupPersonDto` and `GroupMemberDto`
* `GroupPersonDto` (groups.ts:139-148; built by `PrismaGroupPeople.cards`, `prisma-group-catalog.ts:349-378`):
  `{ id, profileSlug: string|null, firstName, lastName, avatarUrl: string|null, headline: string|null,
  company: string|null }`. **`headline` is the member's `designation` only** (not the network's `memberHeadline`
  rule, which falls back to the résumé's job title; not the forum author's "<title> · <organisation>"), so it is
  often null (live: Bina's is null, Vivek's is "Hard services and vendor management across mixed-use portfolios").
  **`company` is the name of the company the member is currently acting for** (`User.company`), not their
  current role's organisation. Closed accounts are left out of every list (the row is skipped, not nulled).
* `GroupMemberDto` = person + `{ role, status, note: string|null, since: ISO }` (groups.ts:249-255; presenter
  96-105). `note` is filled **only for REQUESTED** rows (what they wrote, ≤300). `since` = `decidedAt ?? createdAt`:
  ACTIVE → when they became a member; REQUESTED → when they asked; INVITED → when invited; BLOCKED → when blocked.
  The website words it per list: `when.requests` / `when.invited` / `when.blocked` with the date
  (`components/groups/GroupPeople.tsx:302-305`).
* **No degree, no follow state** on any group person. The website asks the network for them in batches
  (`GET /network/relations?ids=`, ≤50 ids, see `docs/timeline/api_contract.md` §6.1).

### 2.5 `GroupInvitationDto` and `GroupInviteCandidateDto`
* `GroupInvitationDto` (groups.ts:257-267): `{ group: GroupCardDto (viewerStatus "INVITED"), invitedBy:
  GroupPersonDto|null, invitedAt: ISO, needsApproval: boolean }`. `needsApproval` = there is an inviter, the
  inviter is **not** an ACTIVE owner/manager now, and the group would not let this person in at once anyway
  (`GroupMembershipService.invitations`, `group-membership.service.ts:173-196`). True means pressing Accept sends a
  request the managers decide.
* `GroupInviteCandidateDto` (groups.ts:150-167) = person + `{ connected: boolean, standing: "NONE"|"INVITED"|"REQUESTED" }`.

### 2.6 `GroupSuggestionDto` = `GroupCardDto` + `{ score: 0..100, reason: { signal, count?, name? } }` (groups.ts:291-313)
`signal`: `CONNECTIONS` (`count` = the reader's connections who are members), `TOPIC` (`name` = the shared topic),
`POPULAR`. Weights 50 / 35 / 15 (`GROUP_SUGGESTION_WEIGHTS`). Website words (`frontend/messages/en/groups.json`
`GroupReason`): "{count, plural, one {# of your connections is a member} other {# of your connections are members}}",
"About {name}, which you follow", "On a topic you follow" (no name), "Popular on ICR".

### 2.7 `GroupJoinRulesDto` (group-join.ts:37-52)
`{ approval: "ANYONE"|"CRITERIA"|"ADMIN", industries: string[], jobTitles: string[], skills: string[],
needsPhoto: boolean, minConnections: number|null, maxGroups: number|null }`. Stored cleaned (§8.7): ADMIN carries
no criteria and no limits; ANYONE carries limits only; CRITERIA carries both.

### 2.8 `GroupActivityBadgeDto` (groups.ts:231-241; `activeBadgeOf`, `domain/group-activity.ts:27-39`)
`{ earned, posts, contributors, days: 30, targetPosts: 5, targetContributors: 3 }`. `posts` = group posts that are
**up** (§5.1) created in the last 30 days; `contributors` = distinct people who wrote one of them or a comment on
one (`activitySince`, catalog 171-185). `earned` = posts ≥5 and contributors ≥3. Live (all three groups):
`{"earned":false,"posts":3,"contributors":3,"days":30,"targetPosts":5,"targetContributors":3}`. The website shows the
badge to everyone once earned, and the "what it still takes" link only to those who run the group
(`docs/GROUPS.md:194-197`).

### 2.9 `GroupGlanceDto` (groups.ts:432-450): `{ newMembers, days: 7, highlights: Array<{ filter: "school"|"company"|"location"|"industry", value, count }> }` (§4.4).

### 2.10 `GroupPeopleFacetsDto` (groups.ts:410-430)
`{ location: FacetValue[], company: FacetValue[], industry: FacetValue[], school: FacetValue[], title?: FacetValue[] }`,
`FacetValue = { value: string, count: number }`, each list ≤20 values, commonest first (§7.2). `industry` values are
`JOB_INDUSTRIES` keys or a member's own words. `title` is only on the members facets route (Member demographics),
never on the invite facets route.

### 2.11 `GroupAnalyticsDto` (groups.ts:379-408): `{ days: 15|30|90, timeZone, totals: Totals, series: Array<Totals & { day: "YYYY-MM-DD" }> }`, `Totals = { activeMembers, newMembers, posts, postViews }` (§8.10).

### 2.12 `GroupHeldPostDto` (groups.ts:269-289)
`{ id, slug, title, excerpt (plain text ≤280), author: GroupPersonDto|null, createdAt, bodyHtml, imageUrls:
string[] ("/uploads/<file>"), fileName: string|null, poll: { question: string|null, options: string[] }|null }` (§8.9).

### 2.13 The group on a forum card: `ForumThreadGroupDto` (`packages/shared/src/dto.ts:4750-4761`)
`{ kind: "GROUP", id, name, slug, private: boolean, authorIsAdmin?: boolean, logoUrl?: never sent }` (§5.3).

### 2.14 Enumerations and their English labels

| Name | Values | Labels (`packages/shared/src/i18n/locales/en/labels.json` `labels.enums.*`: `GROUP_DISCOVERABILITY_LABELS` :936, `GROUP_MEMBER_ROLE_LABELS` :940, `GROUP_VISIBILITY_HINTS` :956, `GROUP_VISIBILITY_LABELS` :960) |
|---|---|---|
| `GROUP_VISIBILITIES` (groups.ts:23) | PUBLIC, PRIVATE | Public, Private; hints "Anyone can read its posts, and anyone can join at once." / "Only members can read its posts. People ask to join, or are invited." (groups.ts:32-35) |
| Discoverability (groups.ts:38-41) | LISTED, UNLISTED | Listed, Unlisted |
| `GROUP_MEMBER_ROLES` (groups.ts:43) | OWNER, MANAGER, MEMBER | Owner, Manager, Member |
| `GROUP_MEMBER_STATUSES` (groups.ts:56) | ACTIVE, REQUESTED, INVITED, BLOCKED | (no labels) |
| `GROUP_JOIN_APPROVALS` (group-join.ts:18) | ANYONE, CRITERIA, ADMIN | (website words in `JoinApprovalDialog`) |
| `GROUP_JOIN_OUTCOMES` (groups.ts:136) | JOINED, REQUESTED | |
| `GROUP_INVITE_STANDINGS` (groups.ts:155) | NONE, INVITED, REQUESTED | |
| `GROUP_SUGGESTION_SIGNALS` (groups.ts:292) | CONNECTIONS, TOPIC, POPULAR | |
| `GROUP_PEOPLE_FILTERS` (groups.ts:415) | location, company, industry, school | |
| `GROUP_ANALYTICS_RANGES` (groups.ts:380) | 15, 30, 90 | |
| `GROUP_MANAGE_SECTIONS` (groups.ts:361) | members, admins, requests, invited, blocked, pending, analytics, engagement | tabs `GROUP_MANAGE_TABS` (364-368): membership = members/admins/requests/invited/blocked; content = pending; analytics = analytics (Growth), engagement |
| `GROUPS_TABS` (groups.ts:344) | mine, requested, discover, invitations | website `/groups?tab=` |
| `GROUP_PAGE_TABS` (groups.ts:351) | posts, about, members, manage | website `/groups/<slug>?tab=`; `members`/`manage` are old links forwarded |

---

## 3. The Groups home: the reader's groups, requests, invitations, discover, suggestions

### 3.1 `GET /groups` — the directory and its search
* Auth: **optional** (controller 55-61). Service `GroupsService.directory` (`services/groups.service.ts:179-189`),
  query `PrismaGroupCatalog.directory` (`adapters/prisma-group-catalog.ts:219-248`).
* Query `GroupDirectoryQueryDto` (`dto/groups.dto.ts:180-186`): `page`, `limit` (1–100, default 20; the website
  sends **12**), `search?`, `topic?` (≤40 chars).
* Holds every standing (not deleted) group with `listed: true` (PUBLIC, and PRIVATE groups that are listed), **minus
  any group that blocked the signed-in reader** (catalog 235-236). Unlisted groups are never in it.
* `search` rule (`domain/group-search.ts:11-29`): split on whitespace, lower-cased, blanks dropped, **at most 8 words**
  (more are cut, never refused); **every** word must be a case-insensitive substring of the name **or** of the
  description (words may match in different fields, any order, partial words match: "fac" finds "Facility").
  `%`, `_` and `\` are matched literally (`likeLiteral`). Empty search = every listed group.
* `topic`: cleaned like a stored topic (`cleanGroupTopics([topic])[0]`: trimmed, leading `#` removed, lower-case,
  ≤40) and matched exactly against `topics` (service 185). The website never sends it.
* Order: **the number of membership rows of any status**, descending (Prisma `members: { _count: 'desc' }` counts
  requests, invitations and blocks too), then newest, then id (catalog 241). So the order can disagree with the
  `memberCount` shown (ACTIVE members with open accounts only).
* Response `Paginated<GroupCardDto>`; signed in, `viewerRole`/`viewerStatus` are filled per group.
* Live: `groups-directory-signedout.json` (3 groups; Facility Heads 6 rows → Pune 4 → AI 1);
  `groups-directory-member.json` (recruiter: Facility Heads `MEMBER/ACTIVE`, Pune `null/REQUESTED`);
  `groups-directory-search.json` (`search=chiller` → 2, both by description); `groups-directory-search-two-words.json`
  (`search=pune chiller` → 1); `groups-directory-topic.json` (`topic=hvac` → 1).
* Website: `useGroupDirectory(search, topic = '', limit = 12)` infinite list (`frontend/src/features/groups/api.ts:89-101`)
  from `components/groups/GroupsPage.tsx:264` (the Discover view, `/groups?tab=discover&q=<words>`; a signed-out
  visitor sees it too). Results draw "Public group"/"Private group", the member count, two lines of description and
  the searched words in bold (`GroupCard highlight`).

### 3.2 `GET /groups/mine` — Your groups + Requested
* Auth required (controller 63-68; service 191-195; catalog 250-260). Query: `page`, `limit` (1–100, default 20);
  `search` is accepted and **ignored**.
* Holds standing groups where the reader's row is **ACTIVE or REQUESTED** (never INVITED or BLOCKED), ordered by
  **name ascending**, then id. `meta.total` counts both kinds together.
* The website asks once with `limit=100` (`useMyGroups(enabled, limit = 100)`, api.ts:103-109) and splits by
  `viewerStatus`: `ACTIVE` → "Your groups", `REQUESTED` → "Requested" (`GroupsPage.tsx:268-269`). A member can be
  ACTIVE in at most 100 groups (`maxJoined`) but requests are unlimited, so page on `meta.hasNext` if needed.
* Live: `groups-mine.json` (recruiter: Facility Heads ACTIVE/MEMBER, Pune REQUESTED), `groups-mine-owner-manager.json`
  (vendor: MANAGER + OWNER), `groups-mine-empty.json` (`total: 0`), `groups-mine-signedout-401.json`.
* Also read by the group page's left rail "Groups" list (`components/groups/GroupRails.tsx:227`).

### 3.3 `GET /groups/invitations` — invitations waiting for the reader
* Auth required (controller 70-75; service `GroupMembershipService.invitations`, `group-membership.service.ts:173-196`;
  catalog 262-270). No query.
* **Bare array** of `GroupInvitationDto` (§2.5), newest invitation first, **at most 100**, standing groups only.
* `needsApproval` (service 189-195): `true` when the invitation came from someone who is not now an ACTIVE owner or
  manager (an ordinary member, someone demoted or gone, or ICR staff, who hold no membership row) **and** the group's
  join setting would not admit this person at once (§6.1). Then Accept sends a request.
* Accept = `POST /groups/:slug/join` with no note (§6.1); Decline = `POST /groups/:slug/leave` (§6.4). Declining tells
  nobody; an accepted invitation that admits tells the inviter (`group_invitation_accepted`).
* Live: `invitations.json` (`[]`; no INVITED row exists locally).
* Website: the invitations card above the lists on `/groups` (`GroupsPage.tsx:307`, Ignore/Accept; `?tab=invitations`
  scrolls to it); the `group_invited` notice opens `/groups?tab=invitations` (§11).

### 3.4 `GET /groups/suggestions` — "Groups you may like"
* Auth required (controller 77-82; service `GroupSuggestionsService.suggest`, `services/group-work.services.ts:118-144`).
  Query `limit` int **1–12**, default **6** (`dto/groups.dto.ts:302-310`; 13 → 400 "limit must not be greater than 12").
* **Bare array** of `GroupSuggestionDto` (§2.6), best first.
* Sources (`adapters/group-outside.adapters.ts`, each asked for 60 candidates; a failing source is logged and skipped):
  * `ConnectionsGroupsSource` (151-170): listed standing groups where the reader's connections are ACTIVE, with how many.
  * `TopicGroupsSource` (172-200): listed groups whose `topics` share a hashtag the reader follows or a tag of their
    latest 30 posts (scheduled ones excluded).
  * `PopularGroupsSource` (202-218): the largest listed groups (≤30).
* Engine (`domain/group-suggestions.ts`): facts merged per group; `members` set to the ACTIVE count; **every group the
  reader has any row in (member, request, invitation, block) is left out**; points per signal = weight × strength,
  CONNECTIONS `1 − 0.5^(n/2)` (1→0.29, 2→0.5, 4→0.75), TOPIC 1 when any topic is shared, POPULAR `m/(m+50)`;
  `score = min(100, round(sum))`; `reason` = the signal with the most points (ties CONNECTIONS > TOPIC > POPULAR);
  order score ↓, connections ↓, members ↓, id. A group with any signal is kept even when its score rounds to 0.
* Listed PRIVATE groups can be suggested; unlisted never.
* Live: `suggestions.json` (outsider: 3 groups, all `POPULAR`, scores 1, 1, 0), `suggestions-guest.json`,
  `suggestions-signedout-401.json`.
* Website: `useGroupSuggestions(limit, enabled)` (api.ts:119-126, stale after 5 min) in
  `components/groups/GroupsYouMayLike.tsx:41-43`, which asks for `min(limit + excluded, 12)` and drops the excluded
  slugs itself. Placed on the timeline after post index 6 (`limit 3`, `components/timeline/TimelinePage.tsx:264`), on
  `/groups`' right rail (`limit 5`, `GroupsPage.tsx:288`) and on a group page's right rail (`limit 5`, excluding that
  group, `GroupRails.tsx:623`). "See all"/"Show all" go to `/groups?tab=discover`.

### 3.5 Counts on the Groups home
There is no count route. Your groups = rows of `/groups/mine` with `viewerStatus ACTIVE`; Requested = rows with
`REQUESTED`; Invitations = length of `/groups/invitations`; a search's total = `meta.total` of `/groups`. Per group,
what waits for a manager is `GroupDto.waiting` (§2.2), read from the group page.

---

## 4. One group

### 4.1 `GET /groups/:slug` — the group's page for this reader
* Auth: **optional**, never cached (controller 93-100). Service `view` → `open` → `GroupPresenter.page`
  (`services/groups.service.ts:150-152, 170-177`; presenter 62-94).
* **404 `GROUP.NOT_FOUND` "Group not found"** when the slug names no group, the group is deleted, or the signed-in
  reader is BLOCKED there (`decideOpen`, `domain/group-policy.ts:58-65`; a block is never revealed). Staff are never
  checked for a block (service 173). Live: `group-not-found-404.json`.
* Listed or not, public or private, the page answers anyone with the slug: name, description, logo, cover, rules,
  location, industries, topics, member count, owner, admins (≤6), `postApproval`, `memberInvites`, `activity`.
  Only posts (`canReadPosts`) and people (`canSeeMembers`) are gated.
* Response `GroupDto` (§2.2) with `viewer` (§2.3). 12 live files `group-*.json`, one per state in the §2.3 table.
* Website: `useGroup(slug)` (`api.ts:129-136`, `retry: false`) in `components/groups/GroupPage.tsx:635`,
  `GroupManagePage.tsx:228` and `:343` (Manage and Members pages), `GroupBell.tsx:83` (the settings dialog opened from
  a list row) and `features/forum/composer/PostComposer.tsx` (only to fetch the group's `logoUrl` for the post box's
  "Post to" pill, since the forum card's `group.logoUrl` is never sent). A 404 makes the website drop the slug from
  its "Recent" list and show "This group is not available" / "It may have been removed, or the link may be wrong."

### 4.2 The one button a reader sees, by state (website `components/groups/GroupJoinButton.tsx:132-171`)

| `viewerStatus` | `joinApproval` | Button | Press |
|---|---|---|---|
| signed out | any | "Sign in to join" | sign in, then come back |
| `null` | ANYONE or CRITERIA | "Join" | `POST /groups/:slug/join {}`; may still answer `REQUESTED` (limits or criteria not met) |
| `null` | ADMIN | "Join" | opens "Ask to join {name}" with an optional note (≤300) → `POST …/join { note }` |
| `REQUESTED` | any | "Requested" (clock icon) | "Withdraw your request?" → `POST …/leave` |
| `INVITED` | any | "Accept" + "Decline" | `POST …/join {}` / `POST …/leave` |
| `ACTIVE` | any | "Joined" (tick) | "Leave {name}?" → `POST …/leave` (refused for the last owner, §6.4) |

The same button is drawn from a `GroupCardDto` in the directory, suggestions and on the page, so it needs only the card
fields. Toasts: "You have joined {name}." / "Your request to join {name} has been sent to its managers." /
"Invitation declined." / "You have left {name}." / "Request withdrawn." (`frontend/messages/en/groups.json`
`GroupJoinButton`).

### 4.3 A reader who may not read the posts (`viewer.canReadPosts === false`)
That is a signed-out visitor, an outsider, an invited or a requested person in a PRIVATE group. The website shows,
instead of the feed (`GroupPage.tsx:710, 742-751`): About (description), **Activity** (`glance.newMembers` in the last
week), the reader's connections in the group (`GroupDto.connections`), **Member highlights** (`glance.highlights`) and
the Admins (`GroupDto.admins`), plus the line "Join group to see what members are talking about." on the sticky bar.
The forum list for such a reader is an empty page, not an error (§5.1).

### 4.4 `GET /groups/:slug/glance` — Activity and Member highlights for someone outside
* Auth **required** (controller 102-110; 401 signed out, `glance-signedout-401.json`). Any signed-in reader who may
  open the page, member or not, public or private; BLOCKED → 404 `GROUP.NOT_FOUND`.
* Service `GroupsService.glance` (`groups.service.ts:154-168`), rules `domain/group-glance.ts`:
  * `newMembers` = ACTIVE rows whose `decidedAt` is within the last **7** days, open accounts only (catalog 141-143).
  * `highlights` = from the newest 5 000 ACTIVE members' facts (§7.2), the commonest value of each filter in the order
    **school, company, location, industry**, kept only when **≥2** members share it, **at most 3** lines. So
    `industry` appears only when one of the first three has no value shared by two people.
  * Counts only; a value one member alone holds is never named.
* Live: `glance-outsider-private.json` = `glance-member.json` = `{"newMembers":0,"days":7,"highlights":[{"filter":
  "school","value":"IIT Madras","count":2},{"filter":"company","value":"Acme FM","count":3},{"filter":"location",
  "value":"Bengaluru","count":3}]}` (the answer does not depend on the reader).
* Website: `useGroupGlance(slug, signedIn && viewer.status !== 'ACTIVE')` (`api.ts:245-260`; a 404 is read as "nothing
  to show") in `GroupRails.tsx:380` (`GroupGlanceCards`). Members' highlights come from `…/members/facets` instead
  (`GroupRails.tsx:344`).

### 4.5 The bell: `PUT /groups/:slug/notifications`
* Auth required (controller 143-148; service `setPostNotices`, `group-membership.service.ts:198-205`).
* Body `GroupNotificationsDto` (`dto/groups.dto.ts:173-178`): `{ posts: boolean }` (required; true = "All new posts",
  false = "Off").
* **ACTIVE members only**: otherwise 403 `GROUP.NOT_MEMBER`; a BLOCKED reader 404 `GROUP.NOT_FOUND`.
* Response 200 `{ posts: boolean }`. The page's `viewer.postNotices` reflects it on the next read (the website patches
  its cache, `api.ts:398-407`).
* Effect: `group_new_post` notices go only to members whose bell is on, the 200 most recently joined
  (`memberIds`, catalog 187-196). The bell is per member and survives role and status changes; leaving deletes the row,
  so re-joining starts with the bell **on** (`MemberGroupMember.postNotices @default(true)`,
  `backend/prisma/schema.prisma:4926-4927`).
* Website: the bell on the group head and "Update your settings" in a list row's "…" (`components/groups/GroupBell.tsx`).
  Words: "Notify me about" — "All new posts" ("Be told when someone posts in this group.") / "Off" ("No notifications
  about new posts."); toasts "You will be told of new posts in this group." / "You will no longer be told of new posts
  in this group."

### 4.6 Share (no API of its own)
Website `components/groups/GroupShareMenu.tsx`: "Share on ICR" → **Repost to timeline** (the post box opens with the
words `"<group name>\n<absolute group URL>"`, posted as an ordinary timeline post) and **Send in a message** (a new
message starting with the absolute group URL); "Other options" → **Copy link**
`https://<site>/groups/<slug>?utm_source=share_via&utm_medium=copy_link&utm_content=group` (`lib/shareLink.ts`).
Only Copy link is offered to a visitor or for a PRIVATE **unlisted** group (`inside = signedIn && (PUBLIC || listed)`).
The page URL is `/groups/<slug>` (`components/groups/groupPaths.ts`); Manage is `/groups/<slug>/manage[?tab=<section>]`,
members `/groups/<slug>/members`.

### 4.7 Pin a post: `POST /groups/:slug/posts/:threadId/pin` and `DELETE …/pin`
* Auth required; owners, managers and staff (controller 263-276; service `GroupPostsService.pin`,
  `group-work.services.ts:80-88`; queue `pin`, `adapters/prisma-group-ledger.ts:193-206`).
* No body. Response **200** `{ pinned: true }` / `{ pinned: false }`.
* One pin per group: pinning a post clears `groupPinnedAt` on every other post of the group in the same transaction.
  The pinned post leads the group's list under both sorts (§5.1) and its card carries `groupPinned: true` everywhere.
* Refusals: not a member 403 `GROUP.NOT_MEMBER`; a member who does not run it 403 `GROUP.NOT_MANAGER`; the post is not
  in this group **or is not up** (deleted, held for the managers, scheduled, or not approved by ICR) → 404 **without a
  code**, `errors.groups.postNotFound` "This post is not in this group." (unpinning such a post is refused the same way).
* Website: the card's "…" → "Pin to top of group" / "Unpin from top of group", and while nothing is pinned LinkedIn's strip
  on the first card of the list ("Highlight this post by pinning it at the top." + "Pin this post")
  (`features/forum/components/ThreadCard.tsx:339-380, 818-829`; `GroupPage.tsx:519-523, 595-604`); toasts "Post pinned to
  the top of the group." / "Post unpinned." The website waits for the list to be read again before re-enabling the pin
  controls (`usePinGroupPost`, `api.ts:410-419`).

### 4.8 The Active Group badge, admins, connections
* Badge: `GroupDto.activity` (§2.8) on every page read; no separate route. The figures do not move after a post until
  the page is read again.
* Admins: `GroupDto.admins` (≤6). The full Admins list: `GET /groups/:slug/members?admins=true` (§7.1), members only.
* Connections: `GroupDto.connections` (≤3 faces, count ≤500). No route lists them all.
* Held posts: `GroupDto.waiting.heldPosts` (managers only) counts them; the queue and its decisions are §8.9. A member
  whose `viewer.postsHeld` is true should be told before posting that the managers will review the post (§5.2).

---

## 5. Posts in a group

A group has no post table: a group post is an ordinary forum thread with `groupId` set, written with
`POST /forum/threads` and read with `GET /forum/threads?groupSlug=` (controller comment 33-41; `docs/GROUPS.md:69-84`).
Reactions, comments, polls, photos, saving, reposting and the card are the timeline's (see
`docs/timeline/api_contract.md` §3 and §5); this section lists only what groups change.

### 5.1 The group feed: `GET /forum/threads?groupSlug=<slug>`
* Auth **optional** (`forum-threads.controller.ts:96-105`); a bad token = signed out (§1.1). Service
  `ForumThreadsService.list` (`backend/src/modules/forum/forum-threads.service.ts:187-266`).
* Query (`ForumThreadQueryDto`, `dto/forum.dto.ts:42-110`): `groupSlug` (string ≤120), `sort` = `latest | top |
  unanswered | newest` (default `latest`; dto 40, 84-87), `page`, `limit` (1–100, default 20), `search?`. The website
  sends `groupSlug, sort=newest|top, page, limit=10[, search]` (`features/groups/api.ts:142-155`); it never sends
  `withoutPosts`, so every kind (POST, DISCUSSION, QUESTION, ANNOUNCEMENT, CELEBRATION) is listed.
* Holds: posts whose group has that slug (`where.memberGroup = { slug }`, service 200) **and** that the reader may
  open (the forum read rule, §5.7). Consequences:
  * an outsider of a PRIVATE group (or a visitor, or someone invited/requested) gets **200 with an empty page**
    (`forum-threads-group-private-outsider.json`: `total: 0`), never 403;
  * an unknown or deleted slug also gets 200 with an empty page (checked live), so tell "not found" from the group
    page (`GET /groups/:slug` → 404), not from this list;
  * the author sees their own **held** posts (card `heldForGroup: true`) and own posts awaiting ICR's moderation;
    nobody else does;
  * a scheduled post is in nobody's list until it goes up.
* Order (service 238-240): **the group's pinned post first** (`groupPinnedAt desc, nulls last`), then the sort:
  `newest` = Community-pinned first (`pinned desc`, staff's board pin), then `createdAt desc`; `top` = `pinned desc,
  score desc, lastActivityAt desc` ("Recommended" on the website = the forum's own "top", not a per-reader ranking,
  `docs/GROUPS.md:232`); `latest` = `pinned desc, lastActivityAt desc`; `unanswered` = only QUESTIONs with no replies.
  A held post that is released gets `createdAt = lastActivityAt = release time` (ledger 173-183), so it sorts as new.
* `search` (service 218-230): **one case-insensitive substring** (not split into words) matched against the title,
  the stored body **HTML** (so markup words like "strong" can match), or an exact lower-cased tag. Website: typed in
  "Search for posts in this group", sent 300 ms after typing stops (`GroupPage.tsx:99, 646-650`).
* Response `Paginated<ForumThreadCardDto>` (timeline doc §3.1; there is **no `timeline` field** here). Group-specific
  fields on each card (§5.3): `group.authorIsAdmin` (only in this list), `groupPinned`, `heldForGroup`. Also
  `impressions` on the reader's own posts, `latestReply`, `myRepostId`, `original` as on the timeline (service 247-266).
* Caching: anonymous callers, pages ≤3 without `search`, 60 s, only where the server cache is on (§1.7). A signed-in
  call is never cached.
* Live: `forum-threads-group.json` (member of the private group, `sort=newest`: 3 POSTs, Vivek's carries
  `authorIsAdmin: true`); `forum-threads-group-public-owner.json` (the pinned post first with `groupPinned: true`,
  `impressions: 58` on the reader's own post); `forum-threads-group-public-signedout.json` (same 3 posts, no personal
  fields); `forum-threads-group-top.json` (`sort=top`); `forum-threads-group-search.json` (`search=chiller` → 1);
  `forum-threads-group-private-outsider.json` (empty).
* Website: `useGroupPosts(slug, enabled = viewer.canReadPosts, limit 10, sort, search)` (`api.ts:142-155`) in
  `GroupPage.tsx:639`; chips **All** (`newest`) and **Recommended** (`top`) (`GroupPage.tsx:90-93`); a "Show more"
  button loads the next page while `pages.length × 10 < total`. Empty: "No posts to show" + "Be the first to post in
  this group." (`canPost`) or "Nothing has been posted in this group yet."; empty search: "No posts match “{query}”"
  + "Clear search".

### 5.2 Writing in a group: `POST /forum/threads` with `groupId`
* Auth required; **201** `ForumThreadDto` (service `create`, `forum-threads.service.ts:509-610`). Body = the timeline
  post box's (`docs/timeline/api_contract.md` §5.10) plus **`groupId: <GroupDto.id>`** (string ≤40, dto 279-283;
  the **id**, not the slug). At most one of `chapterId`, `councilId`, `groupId`: two → 400
  `errors.forum.oneGroup` "A post goes to one chapter or one council, not both." (service 1521).
* Where it may go (`groupFor` → `GroupAccessService.placeFor`, service 1517-1525, `group-work.services.ts:172-180`):
  * no such group, a deleted group, or the author is BLOCKED there → **404 `GROUP.NOT_FOUND`**;
  * the author is not an ACTIVE member (outsider, REQUESTED, INVITED, and **staff** too) → **403 `GROUP.NOT_MEMBER`**
    "Only members of this group can do that. Join the group first.";
  * otherwise it goes up, or is **held** when the group has `postApproval` and the author's role is MEMBER
    (`postIsHeld`, policy 67-70): owners' and managers' posts are never held.
* `audience` is **forced to ANYONE** for a group post whatever is sent (`postAudienceFor(…, placed=true)`,
  `post-audience.ts:20-23`; service 539); who reads it is decided by the group (§5.7). `commentScope` works as usual.
* A held post is stored with `groupHeldAt = now` and answers with `heldForGroup: true` (mapper
  `forum.mappers.ts:289-290`). The website then says "Your post is waiting for the group's managers. You will be told
  when it is visible." instead of "Posted to the group." (`GroupPage.tsx:803-811`; `groups.GroupPage.postedHeld`/`posted`).
* Side effects (`announce`, service 613-657):
  * held → every ACTIVE owner and manager is told `group_post_held` (§11); nobody else hears of it;
  * not held → the members whose bell is on (the 200 most recently joined, never the author) are told
    `group_new_post`; the people it mentions or tags and a reposted post's author are told as on the timeline;
  * a post ICR's moderation holds (`moderation: PENDING`) tells only ICR's moderators, and **when they approve it the
    group's members are not told** (no group call in `forum-moderation.service.ts`). ICR's hold is switched off today
    (`FORUM_NEW_MEMBER_APPROVED_POSTS = 0`, `packages/shared/src/forum.ts:73`; `forum-access.service.ts:33-44`).
* Forum-wide refusals still apply first: a sanctioned member 403 `FORUM_SANCTIONED` (`access.assertMay`, service 510),
  the media and length rules of the post box.
* **Scheduled into a group** (`scheduledFor`, POST only, not a repost): it waits in nobody's queue. At its time the
  minute sweep asks `placeFor` again (`publishScheduled`, service 753-811): if the author may no longer post there
  (left, removed, blocked, group deleted) the post is removed and its author told `forum.scheduledPostNotPosted`;
  otherwise it goes up with `createdAt` = its time, is held then if the group reviews posts (managers told), or is
  announced to the members, and its author is told `forum.scheduledPostLive` ("Your scheduled post is up") unless held.
* The post box's place list: §5.8.

### 5.3 The group fields on a card

| Field | Where | Meaning | Website |
|---|---|---|---|
| `group` | every card of a group post, everywhere | `{ kind: "GROUP", id, name, slug, private }` (`forum.mappers.ts:237-245`) | outside the group's own list: "in {group}" under the name (`features/forum/components/PostExtras.tsx:51-70`); a lock icon instead of the globe for `private` |
| `group.authorIsAdmin` | **only** in `GET /forum/threads?groupSlug=` answers | the author is now an ACTIVE owner or manager of that group (service 247-262, `GroupAccessService.adminIdsOf`) | "★ Admin" beside the time (`ThreadCard.tsx:295`) |
| `groupPinned: true` | every card of the pinned post (absent otherwise) | pinned to the top of its group (mapper 288) | "Pinned by admin" strip, drawn **only** in the group's own list (`ThreadCard.tsx:339-352`) |
| `heldForGroup: true` | only ever sent to the post's author | waiting for the group's managers (mapper 289-290) | "Waiting for the group’s managers" (`PostExtras.tsx:67-70`); no pin controls on it |
| `group.logoUrl` | declared (`dto.ts:4759`) | **never sent** by the API | the website fetches `GET /groups/:slug` for the logo |
| `pinned` | every card | the **Community board's** staff pin, not the group's; in a group list it sorts right after the group pin | not drawn as a group pin |
| `offerPin` | **not an API field** | the website's own flag (`GroupPage.tsx:522`): `viewer.canManage` and no search typed and the list is not empty and no card has `groupPinned`; set on the first card only | LinkedIn's "Highlight this post by pinning it at the top." + "Pin this post" strip (`ThreadCard.tsx:355-380`), never on a held post |

`authorIsAdmin` is computed from the group of the first row of the page (service 248), so it is absent on an empty
page and always refers to the asked group.

### 5.4 Comments, reactions and other card actions inside a group
* Same routes as on the timeline. Every lookup by id carries the read rule (§5.7), so on a private group's post an
  outsider gets 404 "Discussion not found" for the post page (`GET /forum/threads/:slug`), reactions, saves, poll votes,
  comment writes and reports (a view, `POST …/:id/view`, is silently not counted), and an
  **empty page (200)** for the comment list (`forum-replies.service.ts:120-153`).
* Comment control (`commentScope` ANYONE / CONNECTIONS / NOBODY, `FORUM.COMMENTS_OFF`, `FORUM.COMMENTS_CONNECTIONS`)
  is per post and unchanged in groups; the group's own setting has no say in it.
* Group owners and managers have **no extra power over comments**: deleting a comment stays with its writer, the post's
  author and ICR's forum moderators (`docs/timeline/api_contract.md` §5.6).
* Repost: only a post anyone may read can be reposted (`isPublicPost`, `forum-visibility.ts:179-194`): a post in a
  **public** group can be reposted, a **private** group's post or a held post cannot (the API ignores such a
  `repostOfId`); offer Repost only when `group.private !== true` and `heldForGroup` is absent.
* A forum notice about a post (mention, comment, reaction to a comment, repost) reaches only people who may read it, so
  a mention of someone outside a private group tells nobody (`docs/GROUPS.md:107`).

### 5.5 Removing a post from a group
* The author: `DELETE /forum/threads/:id` → `{ success: true }` (soft delete). Also ICR's forum moderators and any
  SUPER_ADMIN (`forum-threads.service.ts:1130-1141`). Website toast "Post deleted.".
* **A group's owners and managers cannot delete or hide a member's post once it is up**: there is no group route for
  it and `DELETE /forum/threads/:id` answers 403 "You can only delete your own discussions." Their tools are: declining
  a **held** post (`POST …/held-posts/:threadId/reject`, which soft-deletes it, §8.9), unpinning, removing or blocking
  the author (their posts stay), and reporting the post to ICR (§5.6).
* Editing cannot move a post into or out of a group (`groupId` is left out of `UpdateForumThreadDto`, dto 312-327) and
  cannot change a group post's audience (service 995-998).
* Deleting the group takes all its posts out of every list, page and feed at once (§8.11).

### 5.6 Reporting a group post
`POST /forum/reports { threadId | replyId, reason, note? }` → 201 `{ id, status: "PENDING" }`, as on the timeline
(`docs/timeline/api_contract.md` §5.7). The report goes to **ICR's moderators**, not to the group's managers; the
website's "Report post" is the same form on every card.

### 5.7 Who may read a group post (`groupWhere`, `backend/src/modules/forum/forum-visibility.ts:67-83`)
Folded into `audienceWhere` (46-65) and therefore into every list, page and lookup by id:
* a post in no group passes;
* a post in a group passes while the group is **not deleted** and is **PUBLIC** (anyone, signed out included) or has
  the reader as an **ACTIVE** member;
* a post a manager still holds (`groupHeldAt` set) passes only for its author;
* a SUPER_ADMIN or a holder of the `forum:moderate` permission skips the rule (sees everything that is up; `forum-access.service.ts:53-58`, `forum-visibility.ts:123-125`).
Notes: a reader **BLOCKED** by a PUBLIC group still passes this rule (it does not look at blocks), so they can still
list and open that public group's posts through `/forum/threads?groupSlug=` and the timeline even though
`GET /groups/:slug` tells them the group is not found. A requested or invited person reads a PUBLIC group's posts like
anyone and a PRIVATE group's posts not at all.

### 5.8 Where a member may post: `GET /forum/groups/mine`
* Auth required (`forum-threads.controller.ts:73-78`; service `myGroups`, `forum-threads.service.ts:1544-1564`).
* **Bare array** of `ForumThreadGroupDto`: the chapters the member belongs to (joined order), then councils, then
  member groups where they are ACTIVE (standing only, sorted by name, each with `private`; `GroupAccessService.groupsOf`,
  `group-work.services.ts:199-205`). No `logoUrl`, no `authorIsAdmin`.
* Live: `forum-groups-mine.json` (buyer: 2 chapters, 8 councils, `Facility Heads Bengaluru` `private:true`,
  `Pune Site Heads (preview)` `private:false`); `forum-groups-mine-none.json` (outsider: chapters and councils only).
* Website: the post box's "Post to … → Group ›" list; in a group's own box the place is fixed to that group.

### 5.9 Group posts elsewhere
* Timeline: a post written to a group the member is in has `timeline.source = "GROUP"` (and `inGroup: true`); a public
  group's post can reach others as POPULAR/DISCOVER; a private group's never reaches non-members. `GET /timeline?scope=groups`
  exists (`docs/GROUPS.md:187-192`) but the website offers no views.
* `GET /timeline/updates` counts new posts in the member's groups.
* A member's profile and the Community board read the same forum rule, so private group posts never show to outsiders.

---

## 6. Membership: join, ask, accept, leave, invite

### 6.1 `POST /groups/:slug/join` — Join, Ask to join, or Accept an invitation
* Auth required, **200** (controller 135-141). Body `JoinGroupDto` (`dto/groups.dto.ts:188-194`):
  `{ note?: string }`, ≤300 chars (longer → 400). The service trims it and keeps it only when the outcome is a
  request (`group-membership.service.ts:90-91`); empty → stored as null. The website sends `{}` or `{ note }`.
* Service `GroupMembershipService.join` (`group-membership.service.ts:73-94`), rule `decideJoin`
  (`domain/group-policy.ts:92-113`), admission rule `admitsAtOnce` (`domain/join-rules.ts:59-68`).
* Decision, in this order (first match wins):

| # | The reader's row / facts | Answer |
|---|---|---|
| 1 | BLOCKED | **404 `GROUP.NOT_FOUND`** "Group not found" |
| 2 | ACTIVE | **409 `GROUP.ALREADY_MEMBER`** "Already a member of this group." |
| 3 | REQUESTED | **409 `GROUP.ALREADY_REQUESTED`** "You have already asked to join this group. Its managers will answer." |
| 4 | already ACTIVE in ≥100 standing groups | **409 `GROUP.JOINED_LIMIT`** "You belong to 100 groups, the most allowed. Leave one to join another." |
| 5 | INVITED, and the inviter is **now** an ACTIVE owner or manager (or the row names no inviter) | `JOINED` |
| 6 | the group's join setting admits this person at once (§6.2) | `JOINED` |
| 7 | anything else (incl. an invitation from an ordinary member, a demoted/departed inviter, or ICR staff) | `REQUESTED` |

  Visibility does not enter the decision: a PUBLIC group whose setting is ADMIN takes requests (live: Pune Site
  Heads, `joinApproval: ADMIN`, recruiter REQUESTED), and a PRIVATE group set to ANYONE lets people in at once.
* Response **200** `JoinGroupResultDto` (`groups.ts:334-337`): `{ outcome: "JOINED" | "REQUESTED", group: GroupDto }`,
  the page as the reader now sees it (after JOINED: `viewer.status ACTIVE`, posts readable; after REQUESTED:
  `viewerStatus REQUESTED`).
* Side effects:
  * **JOINED**: the row becomes ACTIVE MEMBER with `decidedAt = now`, keeping an invitation's `invitedById`
    (`prisma-group-ledger.ts:68-87`); if it was an invitation, the inviter is told `group_invitation_accepted`; if the
    group has a welcome note, the new member is told `group_welcome` with the note as the body. **The managers are
    not told of a direct join.** The bell starts on.
  * **REQUESTED**: the row becomes REQUESTED MEMBER with the note, `createdAt = now`, and keeps an ordinary member's
    invitation as `invitedById`; every ACTIVE owner and manager with an open account except the requester is told
    `group_join_request` (opens Manage → Requests).
* Website: `useJoinGroup()` (`api.ts:300-311`) from `GroupJoinButton.tsx:110-122` (button table §4.2) and the
  invitation cards on `/groups` (`GroupsPage.tsx`). Afterwards it refreshes every `['groups', …]` query, the post
  box's place list and the group's posts (a private group opens on joining).

### 6.2 Who is let in at once: the join setting (`domain/join-rules.ts`, `packages/shared/src/group-join.ts:1-16`)

| `joinApproval` | Joins at once | Everyone else |
|---|---|---|
| `ANYONE` ("Anyone can join without approval") | anyone who passes the profile limits | asks (REQUESTED) |
| `CRITERIA` ("Only members who meet the criteria") | someone who passes the limits **and** matches **any** industry, job title or skill keyword | asks |
| `ADMIN` ("Members require admin approval") | nobody | asks |
| any | an owner's or manager's invitation always admits (§6.1 row 5) | |

* Profile limits (ANYONE and CRITERIA only; `meetsJoinLimits`, join-rules.ts:38-44): `needsPhoto` → the member has an
  `avatarUrl`; `minConnections` → their network connections (`ConnectionGraph.countOf`) ≥ the number;
  `maxGroups` → the groups they are ACTIVE in now ≤ the number ("in at most N groups").
* Criteria (`meetsJoinCriteria`, 46-51): an `industries` key equal to an `industryKeys` entry of one of their current
  roles; a `jobTitles` entry contained, as **whole space-separated words** (lower-cased, single-spaced), in their
  designation, their default résumé's headline or a current role's title (`holdsPhrase`, 31-36: "senior facility
  manager" holds "facility manager", "hvac maintenance" holds "hvac"; punctuation is part of a word, so
  "Manager, Pune" does not hold "manager"); a `skills` keyword contained the same way in one of their default résumé's
  skills (the résumé marked default, else the oldest; `joinerProfile`, `prisma-group-catalog.ts:380-398`).
* The facts are read only when the setting needs them (`readsJoiner`, 53-57). If they cannot be read (closed account),
  only ANYONE without limits admits.
* New groups start ANYONE when PUBLIC and ADMIN when PRIVATE (`startingJoinRules`, `groups.service.ts:67-73`); managers
  change it with `PUT /groups/:slug/join-rules` (§8.7). Members only ever see `joinApproval` on the card.

### 6.3 Asking to join with a note
Covered by §6.1 (row 7). The note (≤300) is what managers see in the Requests list (`GroupMemberDto.note`, §7.1).
**There is no limit on requests waiting at once** (owner, 30 Nov 2026; `groups.ts:79`, policy 14-18). A declined
request is silent; the person may ask again at once. The website's dialog: "Ask to join {name}" — "This group's
managers decide who joins. You can tell them a little about yourself." — field "A note for the managers (optional)",
"{used} of {max} characters", buttons "Cancel" / "Send request".

### 6.4 `POST /groups/:slug/leave` — leave, withdraw a request, decline an invitation
* Auth required, **200**, no body (controller 150-156; service `leave`, `group-membership.service.ts:96-104`; rule
  `decideLeave`, policy 122-131).
* Refusals: no row at all, or a BLOCKED row → **403 `GROUP.NOT_MEMBER`**; the reader is the group's only ACTIVE owner
  (owners counted regardless of account state, catalog 137-139) → **409 `GROUP.LAST_OWNER`** "This group would be left
  with no owner. Make another member an owner first, or delete the group."
* Effect: the reader's row is **deleted**, whatever its status (ACTIVE, REQUESTED, INVITED). Nobody is told.
* Response **200** `GroupDto` as the reader now sees it (`viewer.status: null`; a private group's posts close).
* Website: `useLeaveGroup()` (`api.ts:320-335`) writes the answer into the cache and drops the member lists, analytics,
  queue and invite search the reader may no longer read. Used by `GroupJoinButton.tsx` (Leave, Withdraw, Decline),
  `GroupActionsMenu.tsx` ("…" → Leave this group) and `GroupsPage.tsx` (Withdraw on the Requested tab, Ignore on an
  invitation).

### 6.5 Accept or decline an invitation
Accept = `POST /groups/:slug/join` (§6.1, rows 5-7: JOINED when a current owner/manager invited, else as the setting
decides; `GroupInvitationDto.needsApproval` predicts it). Decline = `POST /groups/:slug/leave` (§6.4).

### 6.6 Inviting people
#### `GET /groups/:slug/invite-candidates` — who may be invited
* Auth required (controller 190-203; service `inviteCandidates`, `group-membership.service.ts:263-296`).
* Who may ask (`decideInviteAccess`, policy 161-170): an ACTIVE member when they are a manager or the group has
  `memberInvites`, or staff. Else **403 `GROUP.NOT_MEMBER`** (not ACTIVE, incl. requested/invited) or
  **403 `GROUP.INVITES_OFF`** "Only this group's managers can invite people." Note: `viewer.canInvite` is false for
  staff, but this route and the invite POST accept staff.
* Query `GroupInviteCandidatesQueryDto` (`dto/groups.dto.ts:271-284`): `page`, `limit` (1–100, default 20), `search?`
  (name), `location`, `company`, `industry`, `school` (each repeatable, ≤10 values, ≤120 chars; §7.1 for what each
  matches).
* Holds every account that is open **and has a public profile** (`isActive && profilePublic`, catalog 59-60), except
  the reader, the group's ACTIVE members and the people it BLOCKED (service 274-276); the reader's connections first,
  then everyone else, each part ordered by first name, last name, id (catalog 405-428). `search`: up to 4 words, each a
  case-insensitive substring of the first **or** last name (catalog 78-91); never by email.
* Response `Paginated<GroupInviteCandidateDto>` (§2.5): `connected` = one of the reader's connections; `standing` =
  `INVITED` (already invited, by anyone) / `REQUESTED` (has asked to join) / `NONE`. `meta.total` = matching
  connections + matching others.
* Live: `invite-candidates.json` (a member: `total 335`, all `connected:false`, because her one connection is already a
  member), `invite-candidates-page2.json`, `invite-candidates-search-requested.json` (`search=hema` → Hema HiringManager
  `standing: "REQUESTED"`), `invite-candidates-staff.json` (staff, 334), `invite-candidates-outsider-403.json`.

#### `GET /groups/:slug/invite-candidates/facets`
* Same access; no query (controller 205-210; service 298-302). Response `GroupPeopleFacetsDto` **without `title`**,
  tallied over the 5 000 most recently updated invitable accounts of all of ICR (`invitableFacets`, catalog 430-448),
  not narrowed by the group, the search or the other filters. Live: `invite-candidates-facets.json`.

#### `POST /groups/:slug/invitations` — invite one person
* Auth required, **200** (controller 212-218). Body `GroupMemberRefDto` (`dto/groups.dto.ts:196-202`):
  `{ userId: string (1–40) }`.
* Rule `decideInvite` (policy 172-190), in order:
  1. access as above (403 `GROUP.NOT_MEMBER` / `GROUP.INVITES_OFF`);
  2. the invitee is not an open account with a public profile, or is the inviter → **400 `GROUP.CANNOT_INVITE`**
     "This member cannot be invited.";
  3. (not staff) this inviter already has ≥**100** rows in this group carrying them as `invitedById` with `createdAt`
     in the last 24 h → **409 `GROUP.INVITE_LIMIT`** "You have sent 100 invitations for this group today. You can send
     more tomorrow." (`invitesSentSince`, catalog 324-326; a withdrawn invitation no longer counts, a person who
     joined or asked through it in that day still does);
  4. the invitee is ACTIVE → **409 `GROUP.ALREADY_MEMBER`**;
  5. the invitee is BLOCKED: a manager's (or staff's) invitation lifts the block and invites; a member's → 400
     `GROUP.CANNOT_INVITE`;
  6. the invitee has REQUESTED and the inviter is a manager or staff → **admitted**;
  7. otherwise → invited.
* Response **200** `{ outcome: "INVITED" | "ADMITTED" }` (`group-membership.service.ts:128-152`).
  * `INVITED`: the row becomes INVITED with `invitedById` = the inviter and the invitee is told `group_invited`
    (opens `/groups?tab=invitations`). Inviting someone already INVITED answers `INVITED` and changes and sends nothing.
    An **ordinary member** inviting someone who had **asked** replaces the request with an invitation (the request's
    note is lost) and the invitee is told.
  * `ADMITTED`: the row becomes ACTIVE MEMBER; the person is told `group_join_decision` ("You are now a member of
    {group}") and gets the welcome note if any.
* Website: `InviteToGroupDialog.tsx` (opened from Invite on the page head, the right rail, the setup card, Manage →
  Invited): search box, the four filter chips (values from the facets route), tick up to **50** people
  (`GROUP_LIMITS.invitesPerBatch`, website-only), then **one POST per person, one after another**
  (`InviteToGroupDialog.tsx:234-248`, `useGroupPersonAction('invite')`); an already INVITED row cannot be ticked; each
  failure is reported with the person's name; done: "Invitation sent to # person." / "Invitations sent to # people." (`groups.InviteToGroupDialog.sent`).

### 6.7 The welcome note
* Set or change: `PATCH /groups/:slug { welcomeNote: string }` (≤1 000; trimmed; `''` or `null` removes it;
  `cleanGroupPatch`, `groups.service.ts:63`). Owners, managers, staff (§9.2).
* Read: `GroupDto.welcomeNote`, **only for `canManage`** readers (presenter 91).
* Sent: as `group_welcome` (title "Welcome to {group}", body = the note as written) to each new member however they got
  in: joining at once, an approved request, an accepted manager's invitation, a manager admitting someone who asked
  (`welcome`, `group-membership.service.ts:313-316`). Not sent to someone who was already a member.
* Website: Manage → Members "Automatic welcome note" On/Off with Set up / Edit, and the setup card's "Welcome new
  members" (`components/groups/WelcomeNoteDialog.tsx:43-53`: save `{ welcomeNote: text }`, Remove `{ welcomeNote: '' }`).

---

## 7. Members

### 7.1 `GET /groups/:slug/members` — members, admins, requests, invited, blocked
* Auth required (controller 160-174; service `list`, `group-membership.service.ts:233-254`; who may see,
  `mayList` 326-332; query `PrismaGroupCatalog.people`, catalog 272-291).
* Query `GroupPeopleQueryDto` (`dto/groups.dto.ts:247-269`):

| Param | Type | Default | Meaning |
|---|---|---|---|
| `page`, `limit` | int | 1, 20 (1–100) | paging |
| `status` | `ACTIVE\|REQUESTED\|INVITED\|BLOCKED` | `ACTIVE` | which standing; other values → 400 |
| `admins` | `"true"\|"false"` | — | `true` keeps OWNER and MANAGER rows only (the Admins list) |
| `search` | string | — | up to 4 whitespace words; **each** must be a case-insensitive substring of the first **or** last name (catalog 78-91) |
| `location` | string, repeatable | — | the **city** of one of the person's **current** roles (`UserExperience.isCurrent`), case-insensitive equality |
| `company` | string, repeatable | — | the **organisation** of a current role, case-insensitive equality |
| `industry` | string, repeatable | — | a `JOB_INDUSTRIES` key held in a current role's `industryKeys` (exact) |
| `school` | string, repeatable | — | the `institution` of any education row, case-insensitive equality |

  Each filter takes ≤10 values (≤120 chars); values are trimmed, single-spaced and de-duplicated case-insensitively
  (`cleanPeopleFilters`, `domain/group-people.ts:81-96`). A person
  matches when they hold **any** value of **every** filter set (catalog 67-76). A member with no current role
  matches no location/company/industry value.
* Who may ask (`mayList`): `status=ACTIVE` needs `viewer.canSeeMembers` (an ACTIVE member or staff; **public or
  private alike**); any other status needs `viewer.canManage`. Otherwise **403 `GROUP.MEMBERS_PRIVATE`** "Only members
  can see who is in this group." (also for a member asking for requests; `group-errors.ts:58`). Live:
  `members-outsider-403.json`, `members-outsider-public-403.json`, `members-requests-member-403.json`.
* Order: ACTIVE → role (OWNER, MANAGER, MEMBER), then earliest `decidedAt`, then user id; any other status → newest
  row first (`createdAt desc`), then user id (catalog 283-285). Closed accounts are left out and not counted.
* Response `Paginated<GroupMemberDto>` (§2.4).
* Live: `members.json` (5, owner first), `members-admins.json` (2), `members-search.json` (`search=vi` → Vivek),
  `members-filter-location.json` (`location=Bengaluru` → 3), `members-filter-company-repeated.json`
  (`company=Acme FM&company=E2E Test Vendor Co` → 3), `members-requests.json` (owner: Hema with her note),
  `members-requests-staff.json`, `members-invited.json` and `members-blocked.json` (both empty).
* Website: `useGroupPeople(slug, { status, search, admins, filters }, enabled, limit = 20)` (`api.ts:161-182`) in
  `components/groups/GroupPeople.tsx:466` (`GroupMemberList`, on `/groups/<slug>/members` and every Membership section
  of Manage; filters only on the members and admins lists, line 437) and the right rail's faces
  (`GroupRails.tsx:620`, `status ACTIVE`, `limit 6`, only when `canSeeMembers`).

### 7.2 `GET /groups/:slug/members/facets` — the filters' values and Member demographics
* Auth required (controller 176-181; service `facets`, `group-membership.service.ts:256-261`). Query
  `GroupFacetsQueryDto` (`dto/groups.dto.ts:235-245`): `status` (default ACTIVE), `admins`. Same access as the list
  of that status (403 `GROUP.MEMBERS_PRIVATE`).
* Tallied over the **newest 5 000** rows of that status (open accounts; `peopleFacets`, catalog 293-316); **search
  and filters are not applied**. Rules (`tallyPeopleFacets`/`tallyTitles`, `domain/group-people.ts`): a value is
  trimmed and single-spaced; spellings differing only in case are one value, shown in its most common spelling (ties:
  the capitalised one); each person counts once per value; commonest first, ties alphabetical; ≤**20** values per list.
* Response `GroupPeopleFacetsDto` with `location`, `company`, `industry`, `school` and `title` (current roles' job
  titles; for demographics only, no filter reads it).
* Live: `members-facets.json` (`location: Bengaluru 3, Pune 1; company: Acme FM 3, Bharat Estates 1; industry:
  FM_SERVICES 3, CRE_SERVICES 1, DATA_CENTRE 1; school: IIT Madras 2, Anna University 1; title: 4×1`),
  `members-facets-admins.json`, `members-facets-requests.json` (all lists empty: the requester has no current role).
* Website: the four filter chips over the members/admins lists (`GroupPeople.tsx:467`), Member highlights for members
  (`GroupRails.tsx:344`: the commonest value per filter) and Analytics' Member demographics (`GroupAnalytics.tsx:189-250`:
  top 10 of `title`, `location`, `company`, `industry` or `school`, each with "share" = `round(count / max(memberCount,1)
  × 100)`%).

### 7.3 Admins
`GroupDto.admins` gives the first 6 owners and managers to everyone (signed out included). The whole list is
`GET /groups/:slug/members?status=ACTIVE&admins=true` (members and staff only). On a post card in the group's own
list, `group.authorIsAdmin` marks an admin's post (§5.3).

### 7.4 Roles and what each may do (`domain/group-policy.ts`)

| | MEMBER | MANAGER | OWNER | Staff (SUPER_ADMIN, not a member) |
|---|---|---|---|---|
| Read posts, see members, post | ✓ | ✓ | ✓ | read and see ✓, post ✗ |
| Posts held when `postApproval` | ✓ (held) | never held | never held | — |
| Invite | when `memberInvites` | ✓ | ✓ | ✓ (but `viewer.canInvite` says false) |
| Invitation admits at once | ✗ (becomes a request) | ✓ | ✓ | ✗ (no membership row; §6.1 row 7) |
| Manage: settings, join rules, welcome note, requests, invited, blocked, held posts, pin, analytics | ✗ | ✓ | ✓ | ✓ |
| Remove / block an ACTIVE person | ✗ | members only | managers and members (not other owners) | anyone |
| Clear a request or an invitation | ✗ | ✓ | ✓ | ✓ |
| Change roles | ✗ | ✗ | ✓ (403 `GROUP.NOT_OWNER` otherwise) | ✓ |
| Delete the group | ✗ | ✗ | ✓ | ✓ |

A group never stands without an owner: the last owner cannot leave (§6.4) or be demoted (§8.6).

### 7.5 Degree and relation of each person
No group DTO carries degree, connection or follow state. The website draws "• 1st/2nd/3rd+" beside people in group
lists and the admins card through `DegreeTag` (`GroupPeople.tsx:293`, `GroupRails.tsx:465`), which batches
`GET /network/relations?ids=<≤50 ids>` (`frontend/src/features/network/relationLoader.ts`; shape in
`docs/timeline/api_contract.md` §6.1). The invite search alone says `connected` per person (§6.6).

---

## 8. Manage group (owners, managers, staff)

Every route here needs a signed-in caller (401 otherwise). All of them answer **403 `GROUP.NOT_MEMBER`** to a caller with no ACTIVE row and **403 `GROUP.NOT_MANAGER`** to an
ordinary member (`decideManage`, policy 133-136), except role changes and deletion (**403 `GROUP.NOT_OWNER`** to anyone
who is not an ACTIVE owner or staff, policy 138-141). The website's Manage page is `/groups/<slug>/manage?tab=<section>`
(`components/groups/GroupManagePage.tsx`); it shows "not allowed" unless `viewer.canManage`.

### 8.1 What each section reads and writes (`GROUP_MANAGE_SECTIONS`, `groups.ts:354-368`)

| `?tab=` | Tab | Reads | Actions |
|---|---|---|---|
| `members` (default) | Membership | `GET /groups/:slug`; `GET …/members?status=ACTIVE` (+search, filters); `GET …/members/facets?status=ACTIVE` | "…": Make owner/manager/member `PATCH …/members/:userId/role`; Remove `DELETE …/members/:userId`; Remove and block `DELETE …/members/:userId?block=true`; Invite (§6.6); "Automatic welcome note" `PATCH /groups/:slug { welcomeNote }` |
| `admins` | Membership | `GET …/members?status=ACTIVE&admins=true`; facets `?admins=true` | as members |
| `requests` | Membership | `GET …/members?status=REQUESTED` | Approve `POST …/requests/:userId/approve`; Decline `…/decline`; "Automatic member approval" `PUT …/join-rules` |
| `invited` | Membership | `GET …/members?status=INVITED` | Withdraw `DELETE …/members/:userId`; Invite |
| `blocked` | Membership | `GET …/members?status=BLOCKED` | Unblock `POST …/members/:userId/unblock` |
| `pending` | Content | `GET …/held-posts?limit=50` | Approve `POST …/held-posts/:threadId/release`; Decline `…/reject`; "Review new posts" `PATCH /groups/:slug { postApproval }` |
| `analytics` (Growth) | Analytics | `GET …/analytics?days=15\|30\|90&tz=`; `GET …/members/facets?status=ACTIVE` (demographics) | — |
| `engagement` | Analytics | `GET …/analytics?days=&tz=` | — |

Rows of the website's people lists: `components/groups/GroupPeople.tsx:195-335` (the "…" is offered only where the
reader's role outranks the person's, or to an owner/staff for roles; never on the reader's own row).

### 8.2 Approve or decline a request
* `POST /groups/:slug/requests/:userId/approve` → **200** `{ approved: true }`;
  `POST /groups/:slug/requests/:userId/decline` → **200** `{ declined: true }` (controller 220-232; service 106-126;
  rule `decideRequestAnswer`, policy 143-148).
* Refusals: 403 `GROUP.NOT_MEMBER` / `GROUP.NOT_MANAGER`; the person has no REQUESTED row → **404 `GROUP.NO_REQUEST`**
  "This member has no request to join waiting."
* Approve: the row becomes ACTIVE MEMBER (`decidedAt = now`); the person is told `group_join_decision` ("You are now a
  member of {group}", opens the group) and gets the welcome note if any. The 100-groups ceiling is **not** checked here.
* Decline: the row is deleted; **nobody is told**; the person may ask again.

### 8.3 Invited: list and withdraw
* List: `GET …/members?status=INVITED` (newest first; `since` = when invited).
* Withdraw: `DELETE /groups/:slug/members/:userId` (§8.5 rule: any manager may clear an invitation) → `{ removed: true,
  blocked: false }`. Silent; the invitation leaves the person's `GET /groups/invitations`, but the `group_invited`
  notice already in their bell is not taken back (no `retire` call in the groups module).

### 8.4 Blocked: block and unblock
* Block: `DELETE /groups/:slug/members/:userId?block=true` → **200** `{ removed: true, blocked: true }` (controller
  234-244; service 154-166). Allowed on an ACTIVE person the actor outranks, and on any REQUESTED or INVITED row; **not**
  on someone with no row (403 `GROUP.NOT_MEMBER`). The row becomes BLOCKED (`decidedAt = now`). Silent.
* A blocked person: the page, glance, join, bell and posting answer 404 `GROUP.NOT_FOUND`; the directory and
  suggestions leave the group out; members cannot invite them (400 `GROUP.CANNOT_INVITE`); a **manager's invitation
  lifts the block** (the row becomes INVITED). Their own `viewerStatus` reads `null`, never BLOCKED.
* Unblock: `POST /groups/:slug/members/:userId/unblock` → **200** `{ unblocked: true }` (controller 246-252; service
  207-216). Managers and staff; the person must be BLOCKED (else **403 `GROUP.NOT_MEMBER`**). The row is deleted: they
  may join or ask again.

### 8.5 Remove a member (or clear a request or invitation)
* `DELETE /groups/:slug/members/:userId` (no `block`, or `block=false`) → **200** `{ removed: true, blocked: false }`.
  `block` must be the string `true` or `false` (`RemoveGroupMemberQueryDto`, dto 204-209).
* Rule `decideRemoval` (policy 192-208), in order: the actor must manage (403 `NOT_MEMBER`/`NOT_MANAGER`); the target
  must have a row that is not BLOCKED (**403 `GROUP.NOT_MEMBER`**); not the actor themselves (**403
  `GROUP.CANNOT_REMOVE`** "You cannot remove this member."; leaving is §6.4); staff may remove anyone; a request or an
  invitation may be cleared by any manager; an ACTIVE target must be **outranked** (OWNER 3 > MANAGER 2 > MEMBER 1):
  an owner removes managers and members (never a co-owner), a manager removes members (never another manager).
* Effect: the row is deleted; **nobody is told**; the person's posts stay in the group. They may join again.

### 8.6 Roles: promote, demote, hand over ownership
* `PATCH /groups/:slug/members/:userId/role` body `GroupRoleDto` (`dto/groups.dto.ts:211-215`): `{ role: "OWNER" |
  "MANAGER" | "MEMBER" }` → **200** `{ role }` (controller 254-259; service 218-231; rule `decideRoleChange`, policy
  210-223).
* Refusals: not an ACTIVE owner and not staff → **403 `GROUP.NOT_OWNER`** "Only an owner of this group can do that.";
  the target is not ACTIVE → **403 `GROUP.NOT_MEMBER`**; making the group's only owner anything but OWNER → **409
  `GROUP.LAST_OWNER`**.
* An owner may change their **own** role when another owner exists (the website never offers it: no "…" on one's own
  row). Making someone OWNER does not check their 30-owned ceiling.
* The person is told `group_role_changed` ("Your role in {group} is now {role}", role word in the reader's language)
  only when the role actually changes; the same role answers 200 silently. The bell and the row's dates are kept.
* Hand over ownership = `PATCH …/role { role: "OWNER" }` for the new owner, then the old owner either asks another owner
  to demote them, changes their own role, or leaves.

### 8.7 How members join: `PUT /groups/:slug/join-rules`
* Auth required; managers and staff (controller 119-124; service `updateJoinRules`, `groups.service.ts:121-134`).
* Body `GroupJoinRulesBodyDto` (`dto/groups.dto.ts:123-171`), **a full replacement** (omitted fields take these
  defaults):

| Field | Type | Default | Limits |
|---|---|---|---|
| `approval` | `ANYONE\|CRITERIA\|ADMIN` | **required** | |
| `industries` | string[] | `[]` | ≤10 items, each ≤40; only `JOB_INDUSTRIES` keys are kept |
| `jobTitles` | string[] | `[]` | ≤20 items, each ≤100 |
| `skills` | string[] | `[]` | ≤20 items, each ≤60 |
| `needsPhoto` | boolean | `false` | |
| `minConnections` | int \| null | `null` | 0–500 (more → 400) |
| `maxGroups` | int \| null | `null` | 0–100 (more → 400) |

* Cleaning (`cleanJoinRules`, `domain/join-rules.ts:76-100`): ADMIN → every criterion and limit dropped; ANYONE →
  criteria dropped, limits kept; CRITERIA → industries filtered to known keys and de-duplicated, job titles and skills
  trimmed, single-spaced, cut to length, de-duplicated case-insensitively (`cleanJoinRuleWords`, group-join.ts:76-92).
  CRITERIA left with no industry, job title or skill → **400 `GROUP.NO_CRITERIA`** "Add at least one industry, job title
  or skill keyword, or choose another way for members to join."
* Response **200** `GroupDto` (with the new `joinApproval` and `joinRules`). Requests already waiting are not
  re-decided.
* Website: `components/groups/JoinApprovalDialog.tsx` (Manage → Requests "Automatic member approval", the setup card's
  "Turn on automatic approval"): first ticking a limit proposes 10 connections / 20 groups
  (`GROUP_JOIN_LIMITS.defaultMinConnections`/`defaultMaxGroups`); job title suggestions come from `GET /job-titles`;
  industries from `JOB_INDUSTRIES`; skills are free text.

### 8.8 Welcome note
See §6.7 (`PATCH /groups/:slug { welcomeNote }`).

### 8.9 Pending posts (held for review)
* **List** `GET /groups/:slug/held-posts` (controller 280-285; service `held`, `group-work.services.ts:37-58`; queue
  `prisma-group-ledger.ts:149-166`). Query `page`, `limit` (1–100, default 20; the website sends 50).
  Holds the group's posts with `groupHeldAt` set **within the last 14 days**, not deleted, not scheduled, whose author's
  account is open; **oldest first** (`groupHeldAt asc`, id). Response `Paginated<GroupHeldPostDto>` (§2.12): `excerpt`
  plain text ≤280; `bodyHtml` as stored (sanitised, may hold inline `<img>`/`<video>` with `/uploads/` paths); photos as
  `imageUrls` (`/uploads/<file>`); `fileName`; `poll` question + option labels in order. Live: `held-posts.json`
  (empty), `held-posts-member-403.json` (`GROUP.NOT_MANAGER`).
* **Approve** `POST /groups/:slug/held-posts/:threadId/release` → **200** `{ released: true }` (service 60-69; ledger
  173-183): `groupHeldAt` cleared and `createdAt = lastActivityAt = now` (it sorts as new); its author is told
  `group_post_released` (unless the approver is the author) and the members with the bell on are told
  `group_new_post`. The post's @mentions are **not** sent on release (`docs/GROUPS.md:233`).
* **Decline** `POST /groups/:slug/held-posts/:threadId/reject` → **200** `{ rejected: true }` (service 71-78; ledger
  208-216): the post is soft-deleted; its author is told `group_post_rejected` (unless the decliner is the author).
* Both answer **404 without a code**, `errors.groups.heldPostNotFound` "This post is not waiting for review.", when the
  post is not waiting in this group (already decided, older than 14 days, deleted, scheduled, other group)
  (`group-errors.ts:56`).
* Expiry: a post nobody answers within **14 days** (`GROUP_LIMITS.heldPostDays`) leaves the queue at once and is
  soft-deleted by the daily 03:00 job (`expireHeld`, service 90-99; ledger 185-191); its author is not told.
* Turning review off (`PATCH { postApproval: false }`) only affects new posts: posts already waiting stay in the queue.
* Website: `components/groups/GroupPendingPosts.tsx` ("Review new posts" On/Off with Edit = `PATCH { postApproval }`;
  each post whole with Decline / Approve; empty: "No pending posts" + "View group feed").

### 8.10 Analytics: `GET /groups/:slug/analytics`
* Auth required; managers and staff (controller 183-188; service `group-insights.service.ts:25-33`; counting
  `summariseGroupActivity`, `domain/group-activity.ts:92-156`; facts `adapters/prisma-group-insights.ts:22-77`).
  Live 403s: `analytics-member-403.json` (`GROUP.NOT_MANAGER`), `analytics-outsider-403.json` (`GROUP.NOT_MEMBER`).
* Query `GroupAnalyticsQueryDto` (`dto/groups.dto.ts:286-300`): `days` ∈ {15, 30, 90} (default 15; anything else →
  400 `["days must be one of the following values: 15, 30, 90"]`, `analytics-days7-400.json`); `tz` an IANA zone
  (≤64 chars, `^[A-Za-z][A-Za-z0-9_+\-/]*$`); a zone the server does not know falls back to `Asia/Kolkata` silently
  (`safeTimeZone`, group-activity.ts:45-54; live `analytics-30-unknown-tz.json`: `tz=Mars/Phobos` →
  `"timeZone":"Asia/Kolkata"`).
* Response `GroupAnalyticsDto`: `days`, `timeZone` (the zone used), `totals`, and `series` = **every** calendar day of
  the period in that zone, oldest first, ending today, quiet days included (`calendarDays`, 77-83).
* Definitions (domain comment 4-20, adapter 22-77):
  * `newMembers` — people ACTIVE now whose `decidedAt` (joined, approved, admitted) falls on the day; someone who left
    is not counted (their row is gone).
  * `activeMembers` — current ACTIVE members who that day posted, commented, reacted (a +1 vote, by its `updatedAt`) or
    opened (forum view) one of the group's posts that are up; once per day per member, once in the period's total.
  * `posts` — the group's up posts by `createdAt` (a released post counts on its release day).
  * `postViews` — per (post, person) pair, once, on the latest day the post was shown on that person's timeline
    (`TimelineSignal.lastSeenAt`, seen ≥1) or opened (`ForumThreadView.lastViewedAt`); **anyone on ICR counts, not
    only members**.
  * Each kind of fact is read up to 50 000 rows (newest first).
* Live: `analytics.json` (15 days, Asia/Kolkata: totals `{activeMembers:3,newMembers:2,posts:2,postViews:10}`, series
  2026-11-19 … 2026-12-03), `analytics-90-london.json` (90 days, Europe/London), `analytics-30-unknown-tz.json`.
* Website: `useGroupAnalytics(slug, days)` sends the browser's zone (`api.ts:229-237`) from `GroupAnalytics.tsx`
  (Manage → Growth: new and active members by day + Member demographics; Engagement: posts and post views; a 15/30/90
  button showing its dates) and the right rail's "last 15 days" card (`GroupRails.tsx:302`).

### 8.11 Edit and delete the group
* Edit: `PATCH /groups/:slug` (§9.2). Owners, managers, staff.
* Delete: `DELETE /groups/:slug` → **200** `{ removed: true }` (controller 126-131; service `remove`,
  `groups.service.ts:136-143`). Owners and staff only: anyone else, members and outsiders alike, **403
  `GROUP.NOT_OWNER`**. A soft delete (`deletedAt`): every route then answers 404 `GROUP.NOT_FOUND`, the group leaves
  the directory, suggestions, "mine" and the post box, and **all its posts leave every list, page and feed** (§5.7).
  Rows stay in the database; nobody is told; the slug is never reused (unique). Website: "Delete this group" at the foot
  of Edit group for `canAdminister` (`GroupFormDialog.tsx:538-570`), confirm dialog, then back to `/groups`.

---

## 9. Create and edit a group

### 9.1 `POST /groups` — start a group
* Auth required, **201** `GroupDto` for the creator (controller 86-91; service `create`, `groups.service.ts:95-106`;
  ledger `create`, `prisma-group-ledger.ts:31-56`).
* Body `CreateGroupDto` (`dto/groups.dto.ts:41-119`; cleaning `cleanGroupPatch`, `groups.service.ts:48-65`):

| Field | Type | Required / default | Limits and validation message | Stored as |
|---|---|---|---|---|
| `name` | string | **required** | 3–100 chars: "Give the group a name of at least 3 characters." / "Keep the group's name to 100 characters or fewer." (`validation.groups.nameTooShort`/`nameTooLong`) | trimmed, whitespace runs → one space (the length is checked **before** trimming) |
| `description` | string | **required** | 1–2 000 chars: "Say what the group is for." (`validation.groups.descriptionRequired`) | trimmed; only spaces → 400 `errors.groups.descriptionRequired` (no code) |
| `rules` | string \| null | — | ≤4 000 | trimmed; blank → null |
| `logoUrl` | string \| null | — | must match `^/uploads/[A-Za-z0-9._-]+$` (dto 38-39), else "Upload the picture here instead of linking to one." (`validation.groups.ownUpload`) | `''`/null → none |
| `coverUrl` | string \| null | — | same | same |
| `visibility` | `PUBLIC\|PRIVATE` | default `PUBLIC` | **fixed for ever** after this | |
| `listed` | boolean | default `true` | | forced `true` for PUBLIC (`groupListed`) |
| `postApproval` | boolean | default **`false`** (the website's form starts it **on**, `GroupFormDialog.tsx:264`) | | |
| `memberInvites` | boolean | default `true` | | |
| `industries` | string[] | default `[]` | ≤3 items ("Choose up to 3 industries."), each ≤40 | only `JOB_INDUSTRIES` keys kept, de-duplicated, ≤3 (`cleanGroupIndustries`, groups.ts:452-456); unknown keys are dropped **silently** |
| `location` | string \| null | — | ≤120 | trimmed; blank → null |
| `topics` | string[] | default `[]` | ≤5 items ("Choose up to 5 topics."), each ≤40 | trimmed, leading `#` removed, single-spaced, lower-cased, cut to 40, de-duplicated (`cleanGroupTopics`) |
| `welcomeNote` | string \| null | — | ≤1 000 | trimmed; blank → null |

  Unknown fields (e.g. `joinApproval`, `slug`) are silently dropped (§1.5).
* Refusals (`decideCreate`, policy 115-120): already the owner of ≥**30** groups → **409 `GROUP.OWNED_LIMIT`** "You own
  30 groups, the most allowed."; already ACTIVE in ≥**100** groups → **409 `GROUP.JOINED_LIMIT`**.
* Effects: the slug is made from the name (§9.3); the join setting starts **ANYONE** for PUBLIC, **ADMIN** for PRIVATE
  (`startingJoinRules`, service 67-73); the creator is written as ACTIVE **OWNER** in the same write
  (`prisma-group-ledger.ts:51-52`); nobody is told.
* Website: `GroupFormDialog.tsx` ("Create group"): sends `{ name, description, rules|null, topics, industries,
  location|null, listed, postApproval, memberInvites, logoUrl, coverUrl, visibility }` (285-319); topics are typed
  comma-separated; Save is enabled only with a 3+ character name, a description and ≤5 topics.

### 9.2 `PATCH /groups/:slug` — edit, and the single settings
* Auth required; owners, managers and staff (controller 112-117; service `update`, `groups.service.ts:108-119`).
* Body `UpdateGroupDto` = every `CreateGroupDto` field optional, same limits (`PartialType`, dto 121). Fields left out
  stay as they are.
* Rules: `visibility` different from the group's → **409 `GROUP.TYPE_FIXED`** "A group's type cannot be changed once it
  is created." (the same value is accepted and ignored); `description` sent as `''` → 400 validation ("Say what the
  group is for."), as `null` or spaces only → 400 `errors.groups.descriptionRequired`; `listed` is forced `true` on a PUBLIC group;
  `logoUrl`/`coverUrl`/`welcomeNote`/`rules`/`location` may be `''` or `null` to remove. **Renaming does not change the
  slug.** The join setting is **not** editable here (`PUT …/join-rules`, §8.7).
* `null` passes validation for every field here (`PartialType` makes each `@IsOptional`), and is **not** safe for all:
  `name: null` throws inside `cleanGroupPatch` and `postApproval: null` / `memberInvites: null` reach the database as
  nulls, each answering **500**; `visibility: null` answers 409 `GROUP.TYPE_FIXED`. Leave a field out instead.
* Response **200** `GroupDto`.
* Website callers: `GroupFormDialog.tsx` "Edit group" (sends every field except `visibility`, only when something
  changed; 299-319), `WelcomeNoteDialog.tsx` (`{ welcomeNote }`), `GroupPendingPosts.tsx` (`{ postApproval }`).

### 9.3 Slug rules (`groupSlug`, `groups.service.ts:31-41`)
Lower-cased, Unicode NFKD, every run of characters other than `a-z0-9` becomes one `-`, leading/trailing `-` trimmed,
cut to **60** characters (a trailing `-` removed again), then `-` + **6 random hex characters**. A name with no Latin
letter or digit becomes `group-<hex>`. Checked with the same function: "Pune Site Heads (preview)" →
`pune-site-heads-preview-<hex>` (live: `-49f38b`), "Café Résumé Club" → `cafe-re-sume-club-<hex>` (accents split a word),
"सुविधा प्रबंधन" → `group-<hex>`. Made once at creation, never changed, never reused after deletion (unique column,
`schema.prisma:4861`).

### 9.4 Cover and logo pictures
1. Upload: `POST /uploads?purpose=group-cover` or `?purpose=group-logo`, `multipart/form-data` field **`file`**, auth
   required (`backend/src/modules/uploads/uploads.controller.ts:161-235`) → **201** `{ url: "/uploads/<file>", name,
   size, mimeType }`.
2. Save: send that `url` as `coverUrl` / `logoUrl` in `POST /groups` or `PATCH /groups/:slug`. Remove: send `null`.

* Accepted types for these purposes: `image/png`, `image/jpeg`, `image/webp` **and `application/pdf`** (the default list,
  `upload-types.ts:10-11, 127-140`); anything else (GIF, HEIC…) → 400 "`<type>` is not an accepted file type for this
  upload." The bytes must really be that type (sniffed). Up to **10 MB** (400 "A file may be up to 10 MB.",
  controller 56, 196-200). Stored **public** (not in `PRIVATE_PURPOSES`, controller 70-137).
* Shrinking on upload (`packages/shared/src/upload-images.ts:15-56`): JPEG/PNG/WebP are re-encoded in their own format
  at quality 80 with EXIF removed, longest edge **1024 px for `group-logo`** (a "small image" purpose) and **2560 px for
  `group-cover`**.
* `purpose` is a free query string (`@Query('purpose')`, controller 193): the uploads API keeps no list of purposes, it
  only uses the value to pick the accepted types, the visibility and the shrink size, and records it on the file's row.
* The groups API checks only the path's shape: not the uploader, the purpose or that it is a picture. The app should
  upload only pictures.
* Website (`GroupFormDialog.tsx:273-274`, `components/forms/ImageEditorDialog.tsx:131-192`, `lib/imageEdit.ts:487-530`):
  a pencil opens the picture editor (crop, zoom, straighten, turn, mirror, filters, adjustments) on `image/png,
  image/jpeg, image/webp` only; the result is uploaded: **cover 4:1, at most 1 776 px wide; logo 1:1, at most 1 024 px**;
  PNG and WebP keep their type, everything else becomes JPEG at 0.92. A bin removes the picture. Without one the website
  draws LinkedIn's stand-ins (a lavender banner with two circles; a grey tile with the groups mark,
  `components/groups/groupVisuals.tsx`).

### 9.5 Industries: `JOB_INDUSTRIES` (`packages/shared/src/enums.ts:2626-2643`)
`CRE_SERVICES` Commercial real estate services · `FM_SERVICES` Facility management services · `CORPORATE_OCCUPIER`
Corporate occupier · `DEVELOPER` Developer & builder · `REIT_INVESTOR` REIT & investor · `COWORKING` Coworking &
flexible space · `RETAIL_MALL` Retail & malls · `HOSPITALITY` Hospitality · `HEALTHCARE` Healthcare · `DATA_CENTRE`
Data centres · `MANUFACTURING` Manufacturing & industrial · `LOGISTICS` Logistics & warehousing · `EDUCATION`
Education · `BFSI` Banking & financial services · `TECHNOLOGY` Technology · `PUBLIC_SECTOR` Government & public sector.
Translated labels: `labels.enums.JOB_INDUSTRY_LABELS.<key>` in the shared catalogue (`labels.json:1034`). A group
holds ≤3; a CRITERIA join setting ≤10.

### 9.6 Topics
≤5 per group, each ≤40, stored lower-case without `#` (`normaliseGroupTopic`, groups.ts:466-469). Not shown by
LinkedIn; ICR uses them for "Groups you may like" (TOPIC signal: hashtags the reader follows and tags they post with)
and for `GET /groups?topic=`.

---

## 10. Refusals

### 10.1 Coded refusals: `code: "GROUP.<REFUSAL>"` (`backend/src/modules/groups/group-errors.ts:11-58`)
English in `packages/shared/src/i18n/locales/en/errors.json` under `errors.groups.*` (line shown); every other
language has the same key in its own `errors.json`.

| `code` | HTTP | English `message` | Key (errors.json) | Sent by |
|---|---|---|---|---|
| `GROUP.NOT_FOUND` | 404 | Group not found | `notFound` :718 | any slug route for an unknown or deleted group; **a BLOCKED reader** on the page, glance, join, bell; `POST /forum/threads` with an unknown/deleted `groupId` or by a blocked member |
| `GROUP.NOT_MEMBER` | 403 | Only members of this group can do that. Join the group first. | `notMember` :719 | manager routes by someone with no ACTIVE row; leave with no row or a BLOCKED row; bell; invite search/facets/POST by a non-member; posting by a non-member (staff included); a role change for someone not ACTIVE; removing or blocking someone with no row or a BLOCKED row; unblocking someone not BLOCKED |
| `GROUP.NOT_MANAGER` | 403 | Only this group's owners and managers can do that. | `notManager` :720 | manager routes by an ordinary member |
| `GROUP.NOT_OWNER` | 403 | Only an owner of this group can do that. | `notOwner` :721 | role change; delete (to members **and** outsiders) |
| `GROUP.ALREADY_MEMBER` | 409 | Already a member of this group. | `alreadyMember` :722 | join while ACTIVE; inviting an ACTIVE member |
| `GROUP.ALREADY_REQUESTED` | 409 | You have already asked to join this group. Its managers will answer. | `alreadyRequested` :723 | join while REQUESTED |
| `GROUP.JOINED_LIMIT` | 409 | You belong to 100 groups, the most allowed. Leave one to join another. (`{limit}` = `GROUP_LIMITS.maxJoined`, passed as a string) | `joinedLimit` :724 | join; create |
| `GROUP.OWNED_LIMIT` | 409 | You own 30 groups, the most allowed. | `ownedLimit` :725 | create |
| `GROUP.LAST_OWNER` | 409 | This group would be left with no owner. Make another member an owner first, or delete the group. | `lastOwner` :726 | leave by the only owner; demoting the only owner |
| `GROUP.INVITES_OFF` | 403 | Only this group's managers can invite people. | `invitesOff` :727 | invite search, facets, POST by an ordinary member while `memberInvites` is off |
| `GROUP.CANNOT_INVITE` | 400 | This member cannot be invited. | `cannotInvite` :729 | invitee closed, private profile, or oneself; a member inviting a blocked person |
| `GROUP.CANNOT_REMOVE` | 403 | You cannot remove this member. | `cannotRemove` :730 | removing oneself; removing someone not outranked |
| `GROUP.NO_REQUEST` | 404 | This member has no request to join waiting. | `noRequest` :731 | approve / decline |
| `GROUP.TYPE_FIXED` | 409 | A group's type cannot be changed once it is created. | `typeFixed` :736 | `PATCH` with another `visibility` |
| `GROUP.INVITE_LIMIT` | 409 | You have sent 100 invitations for this group today. You can send more tomorrow. | `inviteLimit` :738 | invitation POST |
| `GROUP.NO_CRITERIA` | 400 | Add at least one industry, job title or skill keyword, or choose another way for members to join. | `noCriteria` :739 | `PUT …/join-rules` |
| `GROUP.MEMBERS_PRIVATE` | 403 | Only members can see who is in this group. | `membersPrivate` :734 | members list and facets (not in `GROUP_REFUSALS`; `group-errors.ts:58`) |
| `GROUP.BLOCKED` | — | never sent: answered as `GROUP.NOT_FOUND` (`group-errors.ts:14-17`) | — | |
| `GROUP.NOT_CONNECTED` | 403 | You can invite your connections. Connect with this member first. | `notConnected` :728 | **never raised** (invitations were opened to anyone on 24 Nov 2026) |
| `GROUP.NO_INVITATION` | 404 | You have no invitation to this group. | `noInvitation` :732 | **never raised** |

`GROUP_REFUSALS` (groups.ts:111-133) lists the 19 rule codes; `MEMBERS_PRIVATE` is the 20th code on the wire.

### 10.2 Refusals without a code

| HTTP | English | Key | Sent by |
|---|---|---|---|
| 404 | This post is not waiting for review. | `errors.groups.heldPostNotFound` :733 | held-post release / reject (`group-errors.ts:56`) |
| 404 | This post is not in this group. | `errors.groups.postNotFound` :740 | pin / unpin (`group-errors.ts:57`) |
| 400 | Say what the group is for. | `errors.groups.descriptionRequired` :737 | create / edit with a blank description (`groups.service.ts:100, 116`) |
| — | Only members of this group can read its posts. | `errors.groups.postsPrivate` :735 | in the catalogue, **thrown nowhere** |
| 400 | `string[]` of validation sentences | `validation.groups.*` (`validation.json:128-135`: `nameTooShort` "Give the group a name of at least {min} characters.", `nameTooLong` "Keep the group's name to {max} characters or fewer.", `ownUpload`, `tooManyTopics` "Choose up to {max} topics.", `tooManyIndustries` "Choose up to {max} industries.", `descriptionRequired`) and class-validator's own sentences (rendered in the reader's language by `LocalizedValidationPipe`) | any DTO |
| 401 | Unauthorized | — | signed-in routes without a valid token |

### 10.3 Forum refusals met while posting to a group (§5.2)
400 `errors.forum.oneGroup` "A post goes to one chapter or one council, not both." (errors.json:611); 403
`FORUM_SANCTIONED`; the post box's own 400s (`docs/timeline/api_contract.md` §5.10). `errors.forum.notInGroup`
(errors.json:612, "You can address a post only to a chapter or council you belong to.") is for chapters and councils
only; a member group answers with its own `GROUP.*`.

---

## 11. Notifications about groups

### 11.1 How a group notice reaches the app
* Sent only through the `GroupNotifier` port (`adapters/group-outside.adapters.ts:10-146`), which calls
  `NotificationsService.create({ userId, actorId?, key, params: { group: <name> }, body?, type, target })`. A notice that
  fails is logged at `warn` and dropped; the action it reports still stands (adapters 135-145). **Nobody is ever told of
  their own action** (`each` skips `userId === actorId`).
* Read with `GET /notifications` like every other notice: `NotificationDto { id, title, body, type, link, company,
  count, readAt, createdAt, actor, actorCompany }` (`backend/src/modules/notifications/notifications.service.ts:142-162`).
  `title`/`body` are rendered in the reader's language from the key; `link` is the **website path** built from the
  target when the row was written (`notificationHref`, `notification-targets.ts:403-410`; service 391). The app routes
  by parsing `link` (`docs/NOTIFICATION_TARGETS.md`); the app has no opener for any group kind yet.
* `{actor}` is the actor's full name ("Someone" when it cannot be resolved). A notice whose actor and reader block each
  other is not written (service 399-400). All `group_*` types are in the **Community** preference category
  (`packages/shared/src/notification-preferences.ts:53-58`), so a member who switched Community off in-app gets none.
* Group target kinds (`notification-targets.ts:199-206`) and their pages (403-410): `group { slug, tab?: 'about' }` →
  `/groups/<slug>[?tab=about]`; `group.manage { slug, tab?: GroupManageSection }` → `/groups/<slug>/manage[?tab=…]`;
  `group.members { slug }` → `/groups/<slug>/members`; `groups { tab?: 'invitations' | 'discover' }` →
  `/groups[?tab=…]`. Two group notices open a post: `forum.thread { threadId, slug }` → `/community/<slug>` (387-388).
  `targetRef` is the slug for the three `group*` kinds and nothing for `groups` (561-564, 590).
* **Older links** (notices written before Nov 2026) are `/groups/<slug>?tab=manage` and `/groups/<slug>?tab=members`
  (`GROUP_PAGE_TABS`, groups.ts:346-352); the website forwards them to the Manage and Members pages
  (`GroupPage.tsx:659-672`), and the app should treat them the same way.

### 11.2 Every group notice
English titles: `packages/shared/src/i18n/locales/en/notifications.json` under `notifications.groups.*` (lines 459-489).
Types: `backend/src/modules/notifications/notification-types.ts:42-54`.

| `type` | Key → English title | `body` | Who is told | `actor` | Target → `link` | Sent from |
|---|---|---|---|---|---|---|
| `group_join_request` | `groups.joinRequested` → "{actor} asked to join {group}" | none | every ACTIVE owner and manager with an open account, except the requester | the requester | `group.manage` tab `requests` → `/groups/<slug>/manage?tab=requests` | join → REQUESTED (`group-membership.service.ts:92`) |
| `group_join_decision` | `groups.admitted` → "You are now a member of {group}" | none | the person let in | the manager who decided | `group` → `/groups/<slug>` | approve (service 113); a manager's invitation to someone who had asked (142) |
| `group_invited` | `groups.invited` → "{actor} invited you to join {group}" | none | the invitee (not again when already invited) | the inviter | `groups` tab `invitations` → `/groups?tab=invitations` | invitation POST (149) |
| `group_invitation_accepted` | `groups.invitationAccepted` → "{actor} joined {group} at your invitation" | none | whoever invited, when accepting admitted the invitee | the new member | `group.members` → `/groups/<slug>/members` | join → JOINED from INVITED (86) |
| `group_role_changed` | `groups.roleChanged` → "Your role in {group} is now {role}" (`{role}` = `labels.enums.GROUP_MEMBER_ROLE_LABELS.<ROLE>`: Owner, Manager, Member) | none | the member whose role changed (only when it changed) | **none** (the notifier does not pass the owner) | `group` → `/groups/<slug>` | role PATCH (229) |
| `group_post_held` | `groups.postHeld` → "{actor} posted in {group}. The post is waiting for your review" | none | every ACTIVE owner and manager, except the author | the author | `group.manage` tab `pending` → `/groups/<slug>/manage?tab=pending` | a new post held (`GroupAccessService.announceHeld`, `group-work.services.ts:183-186`), and a scheduled one held when it goes up |
| `group_post_released` | `groups.postReleased` → "Your post in {group} is now visible to the group" | the post's title, as written | the author, unless they released it | none | `forum.thread` → `/community/<slug>` | release (`group-work.services.ts:65`) |
| `group_post_rejected` | `groups.postRejected` → "Your post in {group} was not approved by its managers" | none | the author, unless they declined it | none | `group` → `/groups/<slug>` | reject (76) |
| `group_new_post` | `groups.newPost` → "{actor} posted in {group}" | the post's title (a POST's opening line, ≤80 + "…") | ACTIVE members with the bell on and an open account, **the 200 most recently joined** (`GROUP_LIMITS.postNoticeFanout`), never the author | the author | `forum.thread` → `/community/<slug>` | a post that goes up at once (`announcePost`, 189-192), a released post (67), a scheduled post at its time |
| `group_welcome` | `groups.welcome` → "Welcome to {group}" | the group's welcome note, as written | each new member, however they got in, when the group has a note | none | `group` → `/groups/<slug>` | join → JOINED (87), approve (114), invite → ADMITTED (143) |

Silent on purpose (`docs/GROUPS.md:107`): a declined request, a removal, a block or unblock, a withdrawn
invitation, a declined invitation, someone leaving, a direct join (managers are not told), a held post expiring after
14 days, a changed join setting, a deleted group. The bell's own state never sends anything.

### 11.3 Forum notices that touch groups
A group post also sends the forum's usual notices (mentions, tags, replies to its subscribers, reactions on comments,
reposts), but only to people who may read the post (`ForumMentionsService.readersAmong`; `docs/GROUPS.md:107`). A
scheduled group post tells its author `forum.scheduledPostLive` ("Your scheduled post is up") when it goes up unheld, or
`forum.scheduledPostNotPosted` ("Your scheduled post was not posted", body `"{title}": {reason}`) when the author may
no longer post there (`forum-threads.service.ts:753-811`).

---

## 12. Limits and constants

`GROUP_LIMITS` (`packages/shared/src/groups.ts:59-109`):

| Constant | Value | Enforced where |
|---|---|---|
| `nameMin` / `nameMax` | 3 / 100 | DTO (`dto/groups.dto.ts:42-46`) |
| `descriptionMax` | 2 000 | DTO (48-52); required |
| `rulesMax` | 4 000 | DTO (54-58) |
| `topicsMax` / `topicMax` | 5 / 40 | DTO (106-112), `cleanGroupTopics` |
| `industriesMax` | 3 | DTO (92-98), `cleanGroupIndustries` |
| `locationMax` | 120 | DTO (100-104) |
| `heldPostDays` | 14 | held queue window and the 03:00 expiry |
| `postNoticeFanout` | 200 | members told of a new post |
| `maxJoined` | 100 | join, create (`GROUP.JOINED_LIMIT`) |
| `maxOwned` | 30 | create (`GROUP.OWNED_LIMIT`) |
| `noteMax` | 300 | `JoinGroupDto` |
| `suggestionsMax` | 12 | `GET /groups/suggestions?limit` |
| `suggestionCandidates` | 60 | per suggestion source |
| `facetValuesMax` | 20 | values per facet list |
| `filterValuesMax` | 10 | values per people filter |
| `facetScanMax` | 5 000 | rows tallied for facets and the glance |
| `invitesPerDay` | 100 | invitation POST (`GROUP.INVITE_LIMIT`), not for staff |
| `invitesPerBatch` | 50 | the website's invite dialog only (no API check) |
| `welcomeNoteMax` | 1 000 | DTO (114-118) |
| `activeBadge` | `{ days: 30, posts: 5, contributors: 3 }` | `GroupDto.activity` |
| `glance` | `{ days: 7, highlights: 3, shared: 2 }` | `GET …/glance` |

`GROUP_JOIN_LIMITS` (`packages/shared/src/group-join.ts:21-35`): `industriesMax` 10, `jobTitlesMax` 20, `jobTitleMax`
100, `skillsMax` 20, `skillMax` 60, `minConnectionsMax` 500, `maxGroupsMax` 100, `defaultMinConnections` 10 and
`defaultMaxGroups` 20 (what the website's form proposes when a limit is first ticked).

Other numbers the groups API uses: `ADMINS_SHOWN` 6 (`group-presenter.ts:11`); `NETWORK_LIMITS.mutualPreview` 3
connections on a page (`packages/shared/src/network.ts:32`), counted to 500 (catalog 336); invitations listed ≤100
(catalog 267); `GROUP_SEARCH_MAX_WORDS` 8 (`domain/group-search.ts:11`); people-name search ≤4 words (catalog 87);
analytics rows per fact kind 50 000 (`prisma-group-insights.ts:9`); held-post excerpt 280 (`prisma-group-ledger.ts:11`);
suggestion weights CONNECTIONS 50, TOPIC 35, POPULAR 15 and `POPULAR_HALF` 50 (`domain/group-suggestions.ts:43`);
analytics ranges 15/30/90, default zone `Asia/Kolkata` (`domain/group-activity.ts:42`); paging `limit` 1–100, default 20
(`packages/shared/src/pagination.ts:27-29`); upload 10 MB, logo edge 1 024 px, cover edge 2 560 px; rate limit 120
requests per minute per route per IP. A group's post follows the forum's limits (3 000 characters for a POST, ≤10
photos, one kind of media, poll 2–4 options; `docs/timeline/api_contract.md` §5.10).

---

## 13. How the website drives each screen (call sequences)

1. **Groups home** `/groups` (`components/groups/GroupsPage.tsx`): signed in → `GET /groups/mine?limit=100` (split
   ACTIVE / REQUESTED), `GET /groups/invitations` (card above the lists), `GET /groups/suggestions?limit=5..12` (right
   rail). Discover (`?tab=discover&q=`) → `GET /groups?page=1&limit=12[&search=]`, next pages while
   `pages × 12 < total`. Actions: Join / Ask to join / Accept → `POST …/join`; Withdraw / Ignore / Leave →
   `POST …/leave`; "Create group" → `POST /uploads?purpose=group-cover|group-logo` (optional) then `POST /groups`, then
   open `/groups/<slug>`. After any membership change the website re-reads every `/groups*` query and
   `/forum/groups/mine` (`api.ts:83-87`).
2. **A group** `/groups/<slug>` (`GroupPage.tsx:630-822`): `GET /groups/:slug` first; then, by `viewer`:
   * `canReadPosts` → `GET /forum/threads?groupSlug=<slug>&sort=newest&page=1&limit=10` (All) or `sort=top`
     (Recommended), `&search=` 300 ms after typing; "Show more" → `page+1`. Signed in, the cards' people get degree tags
     through `GET /network/relations?ids=` (batched).
   * not `canReadPosts` and signed in and not ACTIVE → `GET /groups/:slug/glance` (Activity, Member highlights).
   * `canSeeMembers` → `GET …/members?status=ACTIVE&page=1&limit=6` (faces) and `GET …/members/facets?status=ACTIVE`
     (Member highlights).
   * `canManage` → `GET …/analytics?days=15&tz=<browser zone>` (right rail card), setup card, pin controls.
   * Left rail (signed in): `GET /groups/mine?limit=100` ("Groups"), the reader's RSVPs ("Events"); "Recent" is kept
     in the browser.
   * Right rail: `GET /groups/suggestions?limit=6` (5 shown, this group dropped).
   * Post box (`canPost`): `POST /forum/threads { kind: "POST", …, groupId: <group id> }`
     (`features/forum/composer/PostComposer.tsx:472-498`); the box also reads `GET /groups/:slug` for the group's logo
     (line 282). Then the list is read again; held → "Your post is waiting for the group's managers…".
   * Writes from the head and menus: bell `PUT …/notifications`; Share (no API); Invite (§6.6); Edit `PATCH`; Delete
     `DELETE`; Leave `POST …/leave`; card "…" Pin/Unpin `POST|DELETE …/posts/:threadId/pin`.
3. **Manage group** `/groups/<slug>/manage?tab=<section>` (`GroupManagePage.tsx:223-377`): `GET /groups/:slug`, refuse
   unless `viewer.canManage`, then the section's reads and actions (§8.1).
4. **Members** `/groups/<slug>/members` (`GroupManagePage.tsx:341-377`): `GET /groups/:slug`, then
   `GET …/members?status=ACTIVE` with search and the four filters, and `GET …/members/facets`.
5. **Timeline** (`components/timeline/TimelinePage.tsx:264`): "Groups you may like" (`GET /groups/suggestions?limit=3`)
   after post index 6; group posts arrive inside `GET /timeline` with `timeline.source = "GROUP"`.

---

## 14. Odd behaviours and things I could not confirm

* **Not captured live** (no such row locally, and writes were not allowed): an INVITED reader, a BLOCKED reader, an
  unlisted group, a held post, a group with a welcome note, a CRITERIA group, every write's answer. Their shapes and
  rules above are from the code (`domain/*.ts` and their specs, `groups.services.spec.ts`).
* Staff: `viewer.canInvite` is `false` for a Super Admin who is not a member, yet `GET …/invite-candidates` and
  `POST …/invitations` accept them (`decideInviteAccess`, policy 166-169; live `invite-candidates-staff.json`). A staff
  invitation never admits at once (no membership row → `invitedByManager` false, service 77-79).
* A reader BLOCKED by a **public** group is told the group does not exist, but still reads its posts through
  `GET /forum/threads?groupSlug=`, the timeline and post pages (`groupWhere` ignores blocks).
* The directory orders by all membership rows (requests, invitations and blocks included), not by `memberCount`.
* `GroupPersonDto.headline` is the designation only, unlike the network's and the forum's headline rules; `company` is
  the company the person currently acts for.
* `GROUP.NOT_CONNECTED` and `GROUP.NO_INVITATION` are defined, catalogued and never raised; `errors.groups.postsPrivate`
  is catalogued and never thrown.
* Approving a request does not check the requester's 100-group ceiling; making someone OWNER does not check their
  30-owned ceiling.
* An ordinary member's invitation to someone who had asked to join **replaces the request** (its note is lost).
* A withdrawn invitation or a removal does not retract the `group_invited` notice already in the person's bell.
* A group post held by **ICR's** moderation (switched off today) would never announce `group_new_post` when approved;
  a released held post never sends its @mentions (`docs/GROUPS.md:233`).
* `group_role_changed` carries no actor, so the bell row has no face.
* The `name` length (3–100) is validated before trimming, so a name of spaces around two letters passes the DTO and is
  stored shorter than 3. On `PATCH`, `name: null`, `postApproval: null` and `memberInvites: null` answer 500 (§9.2;
  read from the code, not tried).
* The cover/logo fields accept any `/uploads/` path (a PDF, someone else's file); only the website's editor keeps them
  pictures.
* Dev was not exercised signed in (the brief allowed only unauthenticated GETs there). Its Swagger matching local
  route-for-route and DTO-for-DTO, and its uptime starting after #647's merge, are the evidence that dev serves this
  code; the deployed commit itself is not reported anywhere.

---

## 15. Notes for the app

* What the app already calls (`lib/features/timeline/data/api_timeline_repository.dart:274-328`):
  `GET /groups/suggestions`, `POST /groups/:slug/join` (with an optional trimmed note) and `POST /groups/:slug/leave`.
  Its card mapping turns `viewerStatus: "INVITED"` into "not joined" (only ACTIVE and REQUESTED are mapped); an invited
  reader should be offered Accept (`join`) and Decline (`leave`). Its fallback comment about `joinApproval` being
  absent on `main` is out of date: `main` sends it.
* Everything a screen may show or do is in `GroupDto.viewer` and the card's `viewerRole`/`viewerStatus`/`joinApproval`;
  draw from those and read refusals by `code` (§10).
* Read `GET /groups/:slug` and `GET /forum/threads?groupSlug=` with a fresh token: an expired one silently yields the
  visitor's view (§1.1).
* Fixtures contain local test data only (every local account with a public profile is on an `icr.test`, `icr.dev` or
  `example` address; checked with SELECT); nothing from dev was saved.

---

## 16. Route table

Dev = `https://dev.icr.org.in/api/v1`, an **unauthenticated GET** on the route's path, 3 Dec 2026 ≈05:21 UTC (slug
`facilities-professionals-india-ee4907`, a public dev group). For a route that is not a GET, a GET on its path can only
answer 404 "Cannot GET" (or, where the same path has a GET handler, that handler's answer), so those rows also say
whether the route is in dev's Swagger (`GET /api/docs-json`, which lists every route below, identical to local).
Samples are in `test/fixtures/groups/`; the raw probe answers are in `test/fixtures/groups/_meta.json` → `dev.rows`.

| Route | Used by website file | Dev answers | Sample file(s) |
|---|---|---|---|
| `GET /groups` | `features/groups/api.ts:89` `useGroupDirectory` ← `components/groups/GroupsPage.tsx:264` | **200** (public) | `groups-directory-signedout.json`, `groups-directory-member.json`, `groups-directory-search.json`, `groups-directory-search-two-words.json`, `groups-directory-topic.json` |
| `GET /groups/mine` | `api.ts:103` `useMyGroups` ← `GroupsPage.tsx`, `GroupRails.tsx:227` | **401** | `groups-mine.json`, `groups-mine-owner-manager.json`, `groups-mine-empty.json`, `groups-mine-signedout-401.json` |
| `GET /groups/invitations` | `api.ts:111` `useGroupInvitations` ← `GroupsPage.tsx` | **401** | `invitations.json` |
| `GET /groups/suggestions` | `api.ts:119` `useGroupSuggestions` ← `GroupsYouMayLike.tsx:42` (on `TimelinePage.tsx:264`, `GroupsPage.tsx:288`, `GroupRails.tsx:623`) | **401** | `suggestions.json`, `suggestions-guest.json`, `suggestions-signedout-401.json` |
| `POST /groups` | `api.ts:270` `useCreateGroup` ← `GroupFormDialog.tsx:319` | GET on the path = 200 (the directory); POST in Swagger | — (write) |
| `GET /groups/:slug` | `api.ts:129` `useGroup` ← `GroupPage.tsx:635`, `GroupManagePage.tsx:228, 343`, `GroupBell.tsx:83`, `features/forum/composer/PostComposer.tsx:282` | **200** for the dev group; **404 `GROUP.NOT_FOUND`** for `no-such-group-000000` | `group-owner-private.json`, `group-manager-private.json`, `group-member-private-postsheld.json`, `group-member-public.json`, `group-owner-public.json`, `group-requested-private.json`, `group-requested-public.json`, `group-outsider-private.json`, `group-outsider-public.json`, `group-signedout-private.json`, `group-signedout-public.json`, `group-staff-private.json`, `group-not-found-404.json` |
| `GET /groups/:slug/glance` | `api.ts:245` `useGroupGlance` ← `GroupRails.tsx:380` | **401** | `glance-outsider-private.json`, `glance-member.json`, `glance-signedout-401.json` |
| `PATCH /groups/:slug` | `api.ts:278` `useUpdateGroup` ← `GroupFormDialog.tsx:318`, `WelcomeNoteDialog.tsx:44`, `GroupPendingPosts.tsx:159` | GET on the path = 200 (the page); PATCH in Swagger | — (write) |
| `PUT /groups/:slug/join-rules` | `api.ts:386` `useUpdateJoinRules` ← `JoinApprovalDialog.tsx:310` | 404 Cannot GET; PUT in Swagger | — (write) |
| `DELETE /groups/:slug` | `api.ts:286` `useDeleteGroup` ← `GroupFormDialog.tsx:566` | GET on the path = 200; DELETE in Swagger | — (write) |
| `POST /groups/:slug/join` | `api.ts:300` `useJoinGroup` ← `GroupJoinButton.tsx:112`, `GroupsPage.tsx:199` | 404 Cannot GET; POST in Swagger | — (write) |
| `PUT /groups/:slug/notifications` | `api.ts:398` `useGroupBell` ← `GroupBell.tsx:44, 84` | 404 Cannot GET; PUT in Swagger | — (write) |
| `POST /groups/:slug/leave` | `api.ts:320` `useLeaveGroup` ← `GroupJoinButton.tsx:124`, `GroupActionsMenu.tsx:89, 100`, `GroupsPage.tsx:134, 188` | 404 Cannot GET; POST in Swagger | — (write) |
| `GET /groups/:slug/members` | `api.ts:161` `useGroupPeople` ← `GroupPeople.tsx:466`, `GroupRails.tsx:620` | **401** | `members.json`, `members-admins.json`, `members-search.json`, `members-filter-location.json`, `members-filter-company-repeated.json`, `members-requests.json`, `members-requests-staff.json`, `members-invited.json`, `members-blocked.json`, `members-outsider-403.json`, `members-outsider-public-403.json`, `members-requests-member-403.json` |
| `GET /groups/:slug/members/facets` | `api.ts:185` `useGroupFacets` ← `GroupPeople.tsx:467`, `GroupRails.tsx:344`, `GroupAnalytics.tsx` | **401** | `members-facets.json`, `members-facets-admins.json`, `members-facets-requests.json` |
| `GET /groups/:slug/analytics` | `api.ts:230` `useGroupAnalytics` ← `GroupAnalytics.tsx`, `GroupRails.tsx:302` | **401** | `analytics.json`, `analytics-90-london.json`, `analytics-30-unknown-tz.json`, `analytics-days7-400.json`, `analytics-member-403.json`, `analytics-outsider-403.json` |
| `GET /groups/:slug/invite-candidates` | `api.ts:199` `useInviteCandidates` ← `InviteToGroupDialog.tsx` | **401** | `invite-candidates.json`, `invite-candidates-page2.json`, `invite-candidates-search-requested.json`, `invite-candidates-staff.json`, `invite-candidates-outsider-403.json` |
| `GET /groups/:slug/invite-candidates/facets` | `api.ts:220` `useInviteFacets` ← `InviteToGroupDialog.tsx` | **401** | `invite-candidates-facets.json` |
| `POST /groups/:slug/invitations` | `api.ts:349` `useGroupPersonAction('invite')` ← `InviteToGroupDialog.tsx:239` | 404 Cannot GET; POST in Swagger | — (write) |
| `POST /groups/:slug/requests/:userId/approve` | `api.ts:345` `useGroupPersonAction('approve')` ← `GroupPeople.tsx:314-321` | 404 Cannot GET; POST in Swagger | — (write) |
| `POST /groups/:slug/requests/:userId/decline` | `api.ts:347` (`'decline'`) ← `GroupPeople.tsx:314-321` | 404 Cannot GET; POST in Swagger | — (write) |
| `DELETE /groups/:slug/members/:userId[?block=true]` | `api.ts:351-354` (`'remove'`, `'block'`) ← `GroupPeople.tsx:225-235, 324-327` | 404 Cannot GET; DELETE in Swagger | — (write) |
| `POST /groups/:slug/members/:userId/unblock` | `api.ts:355` (`'unblock'`) ← `GroupPeople.tsx:329-332` | 404 Cannot GET; POST in Swagger | — (write) |
| `PATCH /groups/:slug/members/:userId/role` | `api.ts:363` `useSetGroupRole` ← `GroupPeople.tsx:212` | 404 Cannot GET; PATCH in Swagger | — (write) |
| `POST /groups/:slug/posts/:threadId/pin` | `api.ts:410` `usePinGroupPost` ← `GroupPage.tsx:519` (`ThreadCard.tsx:355-380, 818-829`) | 404 Cannot GET; POST in Swagger | — (write) |
| `DELETE /groups/:slug/posts/:threadId/pin` | same | 404 Cannot GET; DELETE in Swagger | — (write) |
| `GET /groups/:slug/held-posts` | `api.ts:262` `useHeldPosts` ← `GroupPendingPosts.tsx` | **401** | `held-posts.json`, `held-posts-member-403.json` |
| `POST /groups/:slug/held-posts/:threadId/release` | `api.ts:373` `useHeldPostDecision` ← `GroupPendingPosts.tsx:246` | 404 Cannot GET; POST in Swagger | — (write) |
| `POST /groups/:slug/held-posts/:threadId/reject` | same ← `GroupPendingPosts.tsx:237` | 404 Cannot GET; POST in Swagger | — (write) |
| `GET /forum/threads?groupSlug=` | `api.ts:142` `useGroupPosts` ← `GroupPage.tsx:639` | **200** (public) | `forum-threads-group.json`, `forum-threads-group-public-owner.json`, `forum-threads-group-public-signedout.json`, `forum-threads-group-top.json`, `forum-threads-group-search.json`, `forum-threads-group-private-outsider.json` |
| `POST /forum/threads` with `groupId` | `features/forum/api.ts:318` `useCreateThread` ← `features/forum/composer/PostComposer.tsx:472-498` | GET on the path = 200 (the list); POST in Swagger | — (write) |
| `GET /forum/groups/mine` | `features/forum/api.ts:282` `useMyForumGroups` ← `PostAudienceField.tsx:42`, `PostComposer.tsx` | **401** | `forum-groups-mine.json`, `forum-groups-mine-none.json` |
| `DELETE /forum/threads/:id` | `features/forum/api.ts:340` `useDeleteThread` ← `ThreadCard.tsx` (card "…") | GET on the path answers the slug lookup: 404 "Discussion not found"; DELETE in Swagger | — (write) |
| `POST /forum/reports` | `features/forum/api.ts:656` ← the card's `ReportDialog` | 404 Cannot GET; POST in Swagger | — (write) |
| `POST /uploads?purpose=group-cover\|group-logo` | `features/uploads/api.ts:20` `useUploadFile` ← `components/forms/ImageEditorDialog.tsx:153` (`GroupFormDialog.tsx:273-274`) | 404 Cannot GET; POST in Swagger | — (write) |
| `GET /notifications` (group notices) | the bell | **401** | — |
