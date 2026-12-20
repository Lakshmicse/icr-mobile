# ICR website groups: how they behave today (the behaviour the app's Groups must match)

Source: portal `E:/ICR/irc-portal`, branch `feat/linkedin-pass` @ `2b3bfdc0` (read-only; nothing edited). That commit is an
ancestor of `origin/main` (PR #647 merged it), so `main` has the same groups code; whether dev.icr.org.in has been
redeployed since is not checked here.
All frontend paths below are under `E:/ICR/irc-portal/frontend/src/` unless written in full. Backend paths are under
`E:/ICR/irc-portal/backend/src/modules/groups/` when they start with `domain/`, `services/`, `adapters/` or `ports/`.
English copy is quoted from `frontend/messages/en/<namespace>.json` as `namespace.Component.key` = "value"
(apostrophes and ellipses exactly as stored: `’` and `…` are the typographic characters). ICU plurals are quoted whole.

Contents: 0 basics · 1 routes · 2 data layer · 3 `viewer` gates and every reader state · 4 `/groups` · 5 cards and
the Join button · 6 Groups you may like · 7 a group's page · 8 head controls (share, bell, "…", leave, Active badge) ·
9 About · 10 group posts and the post box · 11 create/edit form and picture editor · 12 invite · 13 join approval ·
14 welcome note · 15 setup checklist · 16 Manage (members, admins, requests, invited, blocked, pending posts, analytics)
· 17 members page · 18 notifications · 19 entry points and header search · 20 limits and refusals · 21 quirks not to
copy · 22 checklist.

---

## 0. How to read this document; units and formats

- Units, palette, text styles, card/border rules and the API envelope are the same as the timeline's: see
  `docs/timeline/web_behaviour.md` §0 (MUI spacing unit 8px, `borderRadius: n` = n × 4px, page background `#F4F2EE`,
  paper `#FFFFFF`, primary `#32629E`, secondary `#13426D`, divider `#E2E8F0`, error `#BA1A1A`).
- The group screens sit inside `FeedType page` (`app/groups/layout.tsx:15-24`): every MUI variant there uses the
  system UI face, as LinkedIn's. MUI variant sizes in this theme (`packages/ui/src/theme/index.ts:74-80`):
  `body1` 16/24, `body2` 14/21, `caption` 12 (MUI default, line 1.66), `subtitle1` 16 weight 600 (sx often 700),
  `h6` 16/600. Text styles `title` 16/20 600 and `muted` 12/15 grey (timeline doc §0).
- **Pills.** Almost every button here is `PILL = { borderRadius: 999, textTransform: 'none', fontWeight: 600|700 }`.
  "LinkedIn's 32px pill" = `minHeight: 32, py: 0, px: 2 (16px), fontSize: 16, fontWeight: 600`.
- **Flat cards.** `FLAT_CARD_SX = { '&:hover': { boxShadow: 'none' } }` (`components/groups/groupVisuals.tsx:36`): a card
  that is not a link never lifts under the pointer. Cards are `variant="outlined"` (1px divider border), radius 8px,
  and **square on a phone** (`borderRadius: { xs: 0, sm: 2 }`) wherever the page runs edge to edge.
- **Dates (English).** The English locale tag is `en-IN` (`packages/shared/src/i18n/locales.ts:49`), so
  `formatDate(d, { month: 'short', year: 'numeric' })` = "Dec 2026", `{ month: 'long', year: 'numeric' }` = "December 2026",
  `{ day: 'numeric', month: 'short', year: 'numeric' }` = "3 Dec 2026". `timeAgo` (`lib/format.ts:142-162`) in English:
  "just now" (under 60 s), "4m ago", "3h ago", "6d ago", then the date ("3 Dec 2026"). Post cards use LinkedIn's
  short ages instead ("now", "25m", "21h", "3d", "2w"; timeline doc §5).
- **Numbers.** `formatNumber` uses `en-IN` grouping for English (`lib/format.ts:52-54`): "1,204", but "1,00,000" for a lakh.
- **Errors.** Every failure message on these screens is `errorMessage(e, fallback)` (`lib/apiError.ts:22-33`): the
  API's own `message` (already in the reader's language) when there is one, else `errors.offline` when no answer
  came, else the screen's fallback sentence quoted below. Group refusals carry `code: "GROUP.<REFUSAL>"` (§20).
- **Notices.** Each page has one snackbar: bottom centre, a filled `Alert` (green for success, red for error), 5 s,
  with a close X (`GroupsPage.tsx:466-470`, `GroupPage.tsx:815-819`, `GroupManagePage.tsx:326-330`). A new notice
  replaces the one on screen.
- Copy is quoted as `groups.<Component>.<key>` = "English" from `frontend/messages/en/groups.json`; other namespaces
  are named in full (`feed.ThreadCard.pinnedByAdmin`, `forum.PostSettingsPills.postTo`, `forms.ImageEditorDialog.*`,
  `common.ConfirmDialog.*`). API sentences come from `packages/shared/src/i18n/locales/en/errors.json`
  (`errors.groups.*`) and `notifications.json` (`notifications.groups.*`).

**What the app already has, so builders do not redo it.** `lib/features/timeline/` holds the "Groups you may like"
row (`modules/groups_module.dart`), `GroupSuggestion` (HOME_TIMELINE.md §5.5), `joinGroup` / `leaveGroup`
(`data/api_timeline_repository.dart:320-328`), the LinkedIn post card, the sheets and the post composer. The feed model
knows a post's group (`FeedGroupRef`; `lib/features/feed/feed_models.dart:579-581` builds `/groups/<slug>`). There is
**no native group page, directory, manage page or group notification target** yet:
`lib/features/notifications/notification_target.dart` maps no `group*` kind, so group notices fall back to the website.

---

## 1. Routes, addresses, titles and redirects

All three routes sit in the public shell (the site header, no console menu), with the namespaces `groups`, `forum`
and `community` loaded (`app/groups/layout.tsx:15-24`). Every page is `robots: noindex, nofollow` and drawn in the browser.

| address | component | browser title (`pages.groups.*`) | who |
|---|---|---|---|
| `/groups` | `GroupsPage` (`app/groups/page.tsx:12-19`) | `title` = "Groups" | anyone; a visitor sees only the search |
| `/groups?tab=mine` (default), `requested`, `discover`, `invitations` | same | same | `GROUPS_TABS` (`packages/shared/src/groups.ts:344`) |
| `/groups?tab=discover&q=<words>` | same | same | the search; `q` without `tab` also opens it (`GroupsPage.tsx:232`) |
| `/groups/<slug>` | `GroupPage` (`app/groups/[slug]/page.tsx:12-15`) | `groupTitle` = "Group" | anyone with the link; a blocked reader gets 404 |
| `/groups/<slug>?tab=about` | opens the About dialog, then the address loses `?tab` | | `GroupPage.tsx:659-672` |
| `/groups/<slug>?tab=manage` | replaced by `/groups/<slug>/manage` if `viewer.canManage`, else `?tab` is dropped | | older notifications |
| `/groups/<slug>?tab=members` | replaced by `/groups/<slug>/members` if `viewer.canSeeMembers`, else `?tab` is dropped | | older notifications |
| `/groups/<slug>?tab=posts` | nothing (the page is the feed) | | `GROUP_PAGE_TABS` (`groups.ts:351`) |
| `/groups/<slug>/manage` (= `?tab=members`) and `?tab=admins`, `requests`, `invited`, `blocked`, `pending`, `analytics`, `engagement` | `GroupManagePage` (`app/groups/[slug]/manage/page.tsx:12-19`) | `manageTitle` = "Manage group" | owners, managers, ICR Super Admin |
| `/groups/<slug>/members` | `GroupMembersPage` (`app/groups/[slug]/members/page.tsx:11-14`) | `membersTitle` = "Group members" | members (and staff) |

- Path helpers (`components/groups/groupPaths.ts:4-11`): `groupPath` = `/groups/<encoded slug>`;
  `groupManagePath(group, section)` = `/groups/<slug>/manage`, plus `?tab=<section>` unless the section is `members`;
  `groupMembersPath` = `/groups/<slug>/members`.
- A slug is the name in lower-case words plus a 6-hex tail, e.g. `facility-managers-chennai-a1b2c3`
  (`groupSlug`, `backend/src/modules/groups/services/groups.service.ts:32-41`; words cut at 60 characters,
  `group-<tail>` when the name has none).
- History: on `/groups`, moving between Your groups and Requested **replaces** the entry; going into or out of the
  search **pushes** one (`GroupsPage.tsx:275-280`). The search words replace the entry as they settle (`:247-258`). On
  the Manage page every section is its own history entry (`router.push`, `GroupManagePage.tsx:233-236`).
- Manage section to tab (`GROUP_MANAGE_TABS`, `groups.ts:364-368`): **Membership** = members, admins, requests,
  invited, blocked; **Content** = pending; **Analytics** = analytics (shown as "Growth") and engagement. A tab opens
  on its first section (`FIRST`, `GroupManagePage.tsx:36`). An unknown `?tab=` opens Members (`:229`).

---

## 2. Data layer: hooks, endpoints, cache keys and what refreshes after each action

`features/groups/api.ts`. Every key starts with `['groups']`, so one invalidation refreshes every list, count and the
open page at once (`api.ts:30-38`). A group's **posts are forum threads** under the forum's thread-list key
(`groupKeys.posts` = `forumKeys.threads({ groupSlug })`, `api.ts:54-56`), so reactions, comments, edits and deletes
patch them like any other list (timeline doc §2.8).

`refreshGroups(qc)` (`api.ts:84-87`) invalidates `['groups', …]` **and** `['forum','groups','mine']` (the post box's
"My groups" list). Nothing on these screens is optimistic: every change waits for the answer, then refetches. The
few direct cache writes are named in the table.

| hook (`api.ts` lines) | request | cache key, freshness, after success | used by |
|---|---|---|---|
| `useGroupDirectory(search, topic, 12)` (89-101) | `GET /groups?page&limit=12[&search][&topic]` (public) | `['groups','directory',search,topic]`; a next page while `pages × 12 < total` | `/groups?tab=discover` |
| `useMyGroups(enabled, 100)` (103-109) | `GET /groups/mine?limit=100` | `['groups','mine']` | `/groups` lists, group page left rail |
| `useGroupInvitations()` (111-117) | `GET /groups/invitations` | `['groups','invitations']` | `/groups` invitations card |
| `useGroupSuggestions(limit = 6)` (119-126) | `GET /groups/suggestions?limit=` (1 to 12) | `['groups','suggestions',limit]`, stale 5 min | "Groups you may like" (three places, §6) |
| `useGroup(slug)` (129-136) | `GET /groups/:slug` (public; never cached by the API) | `['groups','one',slug]`, `retry: false` | group page, Manage, Members, the settings dialog |
| `useGroupPosts(slug, enabled, 10, sort, search)` (142-155) | `GET /forum/threads?groupSlug=&sort=newest\|top&page&limit=10[&search=]` | forum key `{groupSlug, sort, search?}` | group feed; fetched only while `viewer.canReadPosts` |
| `useGroupPeople(slug, query, enabled, 20)` (161-182) | `GET /groups/:slug/members?status&page&limit=20[&search][&admins=true][&location[]=…][&company[]=…][&industry[]=…][&school[]=…]` | `['groups','people',slug,status,search,admins,filters]` | Manage lists, Members page, rail faces (limit 6) |
| `useGroupFacets(slug, status, admins)` (185-193) | `GET /groups/:slug/members/facets?status[&admins=true]` | stale 1 min | filter chips, Member highlights, demographics |
| `useInviteCandidates(slug, search, filters, open, 20)` (199-217) | `GET /groups/:slug/invite-candidates?page&limit=20[&search][&filters]` | `['groups','invite',slug,search,filters]` | invite dialog |
| `useInviteFacets(slug)` (220-227) | `GET /groups/:slug/invite-candidates/facets` | stale 5 min | invite dialog filters |
| `useGroupAnalytics(slug, days)` (230-237) | `GET /groups/:slug/analytics?days=15\|30\|90&tz=<device IANA zone>` | stale 5 min | rail Analytics card, Manage → Analytics |
| `useGroupGlance(slug, enabled)` (245-260) | `GET /groups/:slug/glance` (signed in); **a 404 is read as "nothing to show"** | stale 5 min | outsider view of a private group |
| `useHeldPosts(slug)` (262-268) | `GET /groups/:slug/held-posts?limit=50` (the first 50 only; no paging) | `['groups','held',slug]` | Manage → Pending posts |
| `useCreateGroup` (270-276) | `POST /groups` body `CreateGroupInput` → `GroupDto` | `refreshGroups` | the form (create) |
| `useUpdateGroup(slug)` (278-284) | `PATCH /groups/:slug` body `UpdateGroupInput` → `GroupDto` | `refreshGroups` | the form (edit), welcome note, review switch |
| `useDeleteGroup(slug)` (286-297) | `DELETE /groups/:slug` → `{ removed: true }` | **removes** that slug's people, facets, analytics, held, invite and invite-facets queries; invalidates every other group key and the post box's groups | the form (owner) |
| `useJoinGroup` (300-311) | `POST /groups/:slug/join` body `{ note }` or `{}` → `{ outcome: 'JOINED' \| 'REQUESTED', group }` | `refreshGroups` + that group's posts (a private feed opens) | every Join, Accept, Send request |
| `useLeaveGroup` (320-335) | `POST /groups/:slug/leave` → `GroupDto` (the group as the reader now sees it) | writes the answer into `['groups','one',slug]` first; then **removes** what the reader may no longer read (people and facets unless `viewer.canSeeMembers`; analytics and held unless `canManage`; the invite lists unless `canInvite`); then `refreshGroups` | Leave, Withdraw, Decline, Ignore |
| `useGroupPersonAction(slug)` (340-361) | approve `POST …/requests/:userId/approve`; decline `POST …/requests/:userId/decline`; invite `POST …/invitations { userId }` → `{ outcome: 'INVITED' \| 'ADMITTED' }`; remove `DELETE …/members/:userId`; block `DELETE …/members/:userId?block=true`; unblock `POST …/members/:userId/unblock` | `refreshGroups` | Manage rows, invite dialog |
| `useSetGroupRole(slug)` (363-370) | `PATCH …/members/:userId/role { role }` → `{ role }` | `refreshGroups` | Manage "…" |
| `useHeldPostDecision(slug)` (373-383) | `POST …/held-posts/:threadId/release` or `…/reject` | `refreshGroups` + that group's posts | Pending posts |
| `useUpdateJoinRules(slug)` (386-395) | `PUT …/join-rules` body `GroupJoinRulesDto` → `GroupDto` | writes the answer into `['groups','one',slug]`, then `refreshGroups` | join approval dialog |
| `useGroupBell(slug)` (398-407) | `PUT …/notifications { posts }` → `{ posts }` | sets `viewer.postNotices` in the cached group, then refetches it | bell, settings dialog |
| `usePinGroupPost(slug)` (410-419) | `POST` or `DELETE …/posts/:threadId/pin` → `{ pinned }` | **awaits** the re-read of the group's posts, so the pin controls stay disabled until the list shows the new order | pin strip, post "…" |

Also used: `GET /forum/groups/mine` (the post box's "Group ›" list, `features/forum/api.ts:282-290`, stale 5 min);
`POST /forum/threads` with `groupId` (posting, §10.3); `POST /uploads?purpose=group-cover|group-logo` (pictures,
`features/uploads/api.ts:20-39`); `GET /job-titles` (join criteria suggestions, `features/jobTitles/api.ts:18-24`);
`GET /network/relations?ids=` (the "• 1st / 2nd / 3rd+" tags, batched; timeline doc §13). The API parses a repeated
filter both as `location[]=a&location[]=b` (what axios sends) and `location=a&location=b` (Express 4 `qs`; the DTO's
`toList`, `backend/src/modules/groups/dto/groups.dto.ts:217-233`), so a value may hold a comma.

---
## 3. `GroupDto.viewer`: what the API decides, and what each flag shows or hides

The website never works a permission out: every button comes from `GroupDto.viewer`
(`packages/shared/src/groups.ts:170-185`), built by `viewerOf` (`backend/src/modules/groups/domain/group-policy.ts:40-56`).
"Member" below means `status === 'ACTIVE'`; "manager" means an ACTIVE OWNER or MANAGER; "staff" is an ICR
Super Admin (`actorOf`, `groups.controller.ts:30`), who may read and manage any group without being in it.

| flag | rule (API) | what it gates on the website |
|---|---|---|
| `role` | the role while ACTIVE, else null | role badge on the reader's left-rail card (OWNER/MANAGER only, `GroupRails.tsx:177`); `RANK` checks in the person menu (`GroupPeople.tsx:202`) |
| `status` | ACTIVE, REQUESTED, INVITED (BLOCKED never arrives: the page answers 404) | the Join button's state (§5.2); the "…" rows (§8.3); head layout member vs not (§7.3); "Group created" line; comments tip; glance fetch; bell |
| `canReadPosts` | PUBLIC group, or member, or staff | true: the feed column (setup card, post box, tip, sorts, posts) and the About "i" in the head. false: posts are never fetched, the centre shows About / Activity / connections / Member highlights / Admins (§7.6), the right rail holds only suggestions, the sticky bar adds `groups.GroupPage.barJoinLine`, and REQUESTED / INVITED readers get the waiting line |
| `canPost` | member | the post box (§7.5); the empty-feed sentence (member vs visitor); the setup tip "post"; the Active badge dialog's "Start a post" |
| `canSeeMembers` | member, or staff | "N members" becomes a link to the members page (head); the right-rail members card with faces and "Show all"; "Show all" under connections; Member highlights in the rail; the Members page itself; `?tab=members` redirect |
| `canInvite` | member, and (manager or `group.memberInvites`) | "Invite" in the head (below `lg`) and in the members card; the setup tip "invite"; Manage → Invited's "Invite people" button and "Build your community" empty state |
| `canManage` | manager, or staff | Edit pencil in the head; "Manage group" in the "…" (below `md`); the left-rail card's waiting rows, "Manage group", "Edit group"; the setup card; "Earn an Active Group badge"; the rail Analytics card; pinning; the Manage page; `?tab=manage` redirect; row actions in Manage; no approval note in the invite dialog |
| `canAdminister` | OWNER, or staff | "Delete this group" in Edit group; "Make Owner / Manager / Member" in the person menu |
| `postsHeld` | member whose role is MEMBER in a group with `postApproval` | the post box caption `groups.GroupFeed.heldHint`; after posting, the "waiting" notice |
| `postNotices` | member whose bell is on (default **on**, `MemberGroupMember.postNotices @default(true)`) | the bell icon (on / slashed), the bell menu's tick, the settings switch, the dark bell hint (shown only while it is **off**) |

Other `GroupDto` fields that are someone's alone (`services/group-presenter.ts:62-94`):
`waiting { requests, heldPosts }` and `joinRules` and `welcomeNote` are null unless `viewer.canManage`;
`connections { count, people (≤ 3, NETWORK_LIMITS.mutualPreview) }` is the reader's connections who are ACTIVE members
(computed for any signed-in reader; drawn only for non-members); `admins` = up to 6 owners then managers
(`ADMINS_SHOWN`, ordered role, then `decidedAt`); `activity` = the Active Group badge facts (§8.5); `owner` is sent but
the website never draws it.

### 3.1 Every reader state, screen by screen

What follows is the group page (§7). The `/groups` lists and cards follow the same states through the Join button (§5.2).

- **Loading**: a centred 40px spinner with 48px above and below (`GroupPage.tsx:105-109, 690`).
- **Not found / blocked / removed** (any error, `GroupPage.tsx:691-705`): an `EmptyState` (@icr/ui) in a 720px column:
  title `groups.GroupPage.notFoundTitle` = "This group is not available", description `notFoundBody` = "It may have
  been removed, or the link may be wrong.", contained pill `allGroups` = "See all groups" → `/groups`. On a **404** the
  slug is also taken off the left rail's Recent list (`forgetRecentGroup`, `:654-657`). A blocked reader gets exactly
  this: the API answers `404 GROUP.NOT_FOUND` "Group not found" and never says why (`group-errors.ts:14-17`).
- **Signed out, PUBLIC group**: no left column. Head: cover, logo, About "i", Share (Copy link only), "…" (Copy link to
  group only), name, kind line, Active badge only if earned, "N members" as plain text, **"Sign in to join"** (outlined
  pill → `/login?next=/groups/<slug>`, `GroupJoinButton.tsx:103-109`). Centre: sorts and search, the posts (read-only
  cards; reacting or commenting asks to sign in through the card's own gate); empty: "No posts to show" / "Nothing has
  been posted in this group yet.". Right rail: About card (rail form) and Admins; no suggestions.
- **Signed out, PRIVATE group** (listed or not): head as above but **no About "i"**; centre = About card (wide), Admins
  (wide). The Activity / Member highlights cards need a signed-in reader and the connections card needs connections,
  so neither is drawn. Right rail: empty. Sticky bar: logo, name, "Join group to see what members are talking about.",
  "Sign in to join".
- **Signed in, not in a PUBLIC group** (`status` null): left rail (reader's card without "Group created", their lists);
  head: About "i", Share (Share on ICR + Copy link), "…" (Copy link to group), "N members" plain text, **Join**
  (contained). Centre: no post box; sorts, search and posts. Right rail: "N connections in this group" (only when they
  know someone), About card, Admins, "Groups you might be interested in". No members card, no Member highlights.
- **Signed in, not in a PRIVATE LISTED group**: head without About "i"; Share (Repost to timeline, Send in a message,
  Copy link); "…" (Copy link to group); **Join** (it opens "Ask to join …" with a note when the group's join setting is
  ADMIN, §5.3). Centre: About (wide), Activity, connections (wide), Member highlights (glance), Admins (wide). Right
  rail: suggestions only.
- **Signed in, not in a PRIVATE UNLISTED group**: as listed, except Share offers **Copy link only**
  (`GroupShareMenu.tsx:46`), and the group never appears in the directory, search or suggestions (§4.4, §6).
- **REQUESTED**: the Join button reads "Requested" with a clock (tap → "Withdraw your request?"); the "…" adds
  "Withdraw request". In a PRIVATE group the waiting line under the buttons reads `groups.GroupFeed.lockedRequested` =
  "Your request is with the group's managers. Its posts open once they approve it." (`GroupPage.tsx:196-202, 300-304`).
  In a PUBLIC group (possible when its managers chose ADMIN or CRITERIA) there is no waiting line and the posts show.
- **INVITED**: the head shows **Accept** (contained) and **Decline** (text) instead of Join (§5.2). In a PRIVATE group
  the waiting line reads `lockedInvited` = "You have been invited. Accept the invitation to read its posts.".
- **Member (role MEMBER)**: head gains the **bell** (and the dark bell hint while the bell is off); the "…" holds
  "Manage notifications", "Update your settings", "Leave this group" (§8.3); "· N members" (a link to the members page)
  follows the kind line below `lg`; **Invite** (outlined, below `lg`) when `canInvite`. Left-rail card adds "Group
  created: Dec 2026". Centre: post box (with the review caption when `postsHeld`), "Your comments matter to group
  members" (once the group has posts), sorts, search, posts. Right rail: members card (faces, Invite, Show all),
  Admins, Member highlights, suggestions.
- **Manager**: as a member, plus the **Edit** pencil in the head, "Manage group" first in the "…" (narrow screens), the
  left-rail rows "Pending posts N" / "Requests to join N" with "Manage group" and "Edit group", "Earn an Active Group
  badge" until earned, the "Set your group up for success" card, the rail Analytics card, pinning on posts, and the
  Manage page. A manager's own posts are never held (`postIsHeld` needs role MEMBER, `group-policy.ts:68-70`).
- **Owner**: as a manager, plus "Delete this group" in Edit group and role changes in Manage. "Leave this group" is
  still offered; the last owner is refused with `409 GROUP.LAST_OWNER` "This group would be left with no owner. Make
  another member an owner first, or delete the group." (§20).
- **ICR Super Admin who is not a member**: `canReadPosts`, `canSeeMembers`, `canManage`, `canAdminister` true;
  `canPost`, `canInvite` false; no bell. The app need not design for this state.
- **Empty group** (just its owner, no posts): setup card with up to 8 tips (§15); the feed shows the illustrated
  "No posts to show" / "Be the first to post in this group."; members card "1 member" with the owner's face.
- **Group with a pending post**: the author sees their own held post in the group's list with
  `feed.PostExtras.heldForGroup` = "Waiting for the group’s managers" (warning colour) in its meta line; nobody else
  sees it in any list (`groupWhere`, `backend/src/modules/forum/forum-visibility.ts:66-83`). Managers see the count on
  the left rail and on Manage's "Pending Posts" badge, and review it in Manage → Content (§16.4).
- **Group with a pinned post**: the pinned post leads the list in both sorts, with the strip `feed.ThreadCard.pinnedByAdmin`
  = "Pinned by admin" across its top (§10.1). While nothing is pinned, the first post carries "Pin this post" for managers.

---
## 4. The Groups page `/groups` (`components/groups/GroupsPage.tsx`)

### 4.1 Frame
- One grid in the 1176px page frame (`:293-305`): side padding 0 / 16 / 24 (xs / sm / md), top 16 / 24; gap 16 / 24.
  Signed in, from `md` the columns are `1fr 300px` (lists, then a sticky rail at `HEADER_H + 16` = 76px from the top,
  `:453`); on a phone the rail falls under the lists. Signed out there is no rail and the column is 912px wide, centred.
- What the column holds, top to bottom (`:306-452`): the **Invitations** card (signed in, when there is at least one
  invitation or `?tab=invitations`), the **Your groups / Requested** card (signed in, unless the search is open), the
  **search** (signed out always; signed in on `?tab=discover` or with `q`).
- `?tab=invitations` keeps the lists open (on Your groups) and scrolls the Invitations card into view once loaded
  (`:271-273`). Signed out, every tab is the search (`shown = user ? tab : 'discover'`, `:240`).
- Rail (signed in, `:286-291`): "Groups you might be interested in" (`GroupsYouMayLike limit={5} rail`, §6.2), then
  the site's footer links. On the search it leaves out every group already in the results (`excludeSlug`).

### 4.2 Invitations card (`:307-325`, rows `InvitationRow` `:151-213`)
- Title row (16px/600, padding 12 × 16/24): `groups.GroupsPage.invitationsTitle` =
  "{count, plural, =0 {Invitations} other {Invitations (#)}}"; a hairline under it.
- Loading: a 26px spinner, 40px above and below (`Loading`, `:56-60`). None (only reachable through `?tab=invitations`):
  `noInvitations` = "You have no invitations to groups.".
- Each row (newest invitation first; at most 100, `prisma-group-catalog.ts:262-270`), separated by hairlines,
  padding 12 × 16/24; stacked on a phone, one line from `sm`:
  - 56px group logo (a link to the group; the group's name is not a link);
  - body2: `invitedBy` = "<strong>{name}</strong> invited you to join <strong>{group}</strong>", or `invitedPlain` =
    "You were invited to join <strong>{group}</strong>" when the inviter's account is gone;
  - 12/16 grey: "{N members} · {timeAgo(invitedAt)}" (e.g. "12 members · 3d ago");
  - when `needsApproval`: `invitationNeedsApproval` = "Accepting sends a request to the group's managers, who decide who
    joins." (an ordinary member invited them to a group that would not let them in at once, §5.4);
  - **Ignore** (text pill, grey; aria `ignoreNamed` = "Ignore the invitation to join {name}") → `POST /groups/:slug/leave`
    → notice `ignored` = "Invitation ignored." (no confirmation);
  - **Accept** (outlined pill; aria `groups.GroupJoinButton.acceptNamed` = "Accept the invitation to join {name}") →
    `POST /groups/:slug/join {}` → `joined` = "You have joined {name}." or, when the answer is REQUESTED, `requestSent` =
    "Your request to join {name} has been sent to its managers.".
  - Both buttons are disabled while either request runs. Failure: the API's message, or `failed` = "That did not work. Try again.".
  - After either, every group list refetches (§2) and the row leaves the card.

### 4.3 Your groups / Requested card (`:327-380`)
- A visually hidden `<h1>` `pageTitle` = "Groups".
- Head row (padding 0 × 16/24): **tabs** 48px tall, 14/20 weight 600, no capitals, 8px side padding and 24px between
  them (`:334-346`): `tabs.mine` = "Your groups", `tabs.requested` = "Requested" (`?tab=requested`). At the end the
  **Create group** pill (outlined, 32px, 16px, primary border, `create` = "Create group") opens the create form (§11);
  after it saves the browser goes to the new group's page (`:455-464`). A hairline under the row.
- Lists come from one request, `GET /groups/mine?limit=100` (ACTIVE and REQUESTED rows, **sorted by group name**,
  `prisma-group-catalog.ts:250-260`), split on the website by `viewerStatus` (`:268-269`). The card fits its content
  (no empty space, owner's rule 26 Nov 2026).
- Loading: the 26px spinner. Empty Your groups (`EmptyTab`, `:66-75`, padding 24 × 16/24): bold `noneMineTitle` =
  "You haven't joined any groups yet" and body2 grey `noneMineBody` = "Discover and join groups to connect with
  like-minded professionals, share insights, and engage in meaningful discussions." Empty Requested: `noRequestsTitle`
  = "You have no pending requests" / `noRequestsBody` = "When you request to join a group, your request will appear
  here until it is reviewed by the group admins." There is **no button** in either empty state.
- **A row** (`MyGroupRow`, `:82-149`; list padding 12 top, 8 bottom; row 8px vertical, 16/24 sides):
  - 56px logo (a link) · name 16/24 weight 600 (a link; underline and primary colour on hover) · for OWNER or MANAGER a
    grey tag 20px high, 2px corners, 14px regular `roles.OWNER` = "Owner" / `roles.MANAGER` = "Manager" · under the name,
    12/16 grey `members` = "{count, plural, one {{countText} member} other {{countText} members}}".
  - At the end, for a REQUESTED row: **Withdraw** (outlined grey 32px pill, `withdraw` = "Withdraw") → the "Withdraw your
    request?" dialog (§5.3) → `POST /groups/:slug/leave` → `withdrawn` = "Request withdrawn.".
  - For an ACTIVE row: the "…" (`GroupActionsMenu` small, `canManage={false}`, §8.3): "Copy link to group",
    "Update your settings", "Leave this group". Managing is done on the group's own page, never from this list.

### 4.4 The search (`?tab=discover`, `:382-451`)
- **Count line** above the card (min 24px, 8px tucked under the card's top margin): signed in, a back button
  (12px grey, a 16px back arrow mirrored for RTL) reading `tabs.mine` = "Your groups" (`groups-back`), which **pushes**
  `/groups`; then, once loaded, 12/16 grey `found` = "{count, plural, =0 {No groups found} one {{countText} group found}
  other {{countText} groups found}}".
- **Card** (padding 16 × 16/24): hidden `<h1>` `discoverTitle` = "Search groups"; a full-width small text field with
  pill corners, a search icon at the start and placeholder `searchPlaceholder` = "Search groups" (focused on arrival
  when signed in). Typing waits **300 ms** (`useSettled`, `:47-54`), then the words replace `&q=` in the address; arriving
  with words (the header search, Back) searches at once and refills the field (`:242-260`).
- The API (`GET /groups`, `prisma-group-catalog.ts:219-248`) returns **listed** groups only, **largest first** (member
  count, then newest), every typed word required in the name or the description (case-insensitive, at most 8 words,
  `domain/group-search.ts:10-29`), never a group that blocked the reader. Groups the reader is already in **are**
  included (their button reads "Joined").
- Loading: the 26px spinner. Nothing found: body grey `noneFound` = "No group matches \"{search}\"." with words, or
  `noneYet` = "There are no groups yet. Start the first one." without (there is no Create button here).
- Results: `GroupCard` rows (§5.1) separated by hairlines that run to the card's end edge, the searched words in bold
  in the name and the description. **Show more** (`showMore`, a centred text pill) loads the next 12 (no infinite scroll).
  A Join, Accept or Leave from a result shows its notice (§5.2) and, once the lists are re-read, the result's button
  in its new state ("Joined", "Requested"); the lists above refresh with it.
- Signed out: the same search with no back button, no rail, no autofocus; each result's button reads "Sign in to join".

---

## 5. Group cards and the Join button

### 5.1 `GroupCard` (`components/groups/GroupCard.tsx`)
- **Full form** (search results and the timeline's card, `:115-175`): row padding 16px top and bottom.
  - 48px square logo (`GroupLogo`, 2px corners below 72px, 4px from 72px; no logo = grey `#e9e5df` tile with the grey
    `#8c8c8c` groups mark at 60% of the size; `groupVisuals.tsx:76-105`). Pictures are asked at twice the size (`?w=`).
  - Name 16/24 weight 600 (searched words bold); the **whole row** opens the group (the name's link stretches over
    the row; the button sits above it, `:139-140`); hover underlines the name in primary.
  - 14/20 `groups.GroupCard.typeLine.PUBLIC` = "Public group" / `typeLine.PRIVATE` = "Private group".
  - 8px below, 12/16 grey `GroupCard.members` = "{count, plural, one {{countText} member} other {{countText} members}}".
  - 8px below, the description: 12/16 grey, **2 lines**, searched words bold.
  - A suggestion's reason (timeline card only): 12/16 weight 600 grey (§6.1). An optional plain `note` line exists but
    no caller passes one.
  - At the end, 2px down: `GroupJoinButton look="result"` (§5.2).
- **Compact form** (300px rails, `:86-113`): 48px logo, name 16/24 600 (a link), 12/16 grey "N members", (reason
  never passed in rails), then 10px below the **rail-look** button (§5.2).

### 5.2 `GroupJoinButton` states (`components/groups/GroupJoinButton.tsx:77-222`)
It draws only what the card says of the reader (`viewerStatus`, `joinApproval`); the API decides the outcome.

| reader | button | press | API and outcome |
|---|---|---|---|
| signed out | outlined pill `signInToJoin` = "Sign in to join" | link to `/login?next=/groups/<slug>` | – |
| no place, group `joinApproval` ANYONE or CRITERIA | `join` = "Join" (aria `joinNamed` = "Join {name} group") | joins at once | `POST /groups/:slug/join {}` → JOINED: notice `joined` = "You have joined {name}."; REQUESTED (the person missed the criteria or a profile limit): `requested` = "Your request to join {name} has been sent to its managers." |
| no place, group `joinApproval` ADMIN | the same "Join" | opens **Ask to join** (§5.3) | `POST …/join { note }` → REQUESTED |
| REQUESTED | outlined, clock icon, `requestedLabel` = "Requested" (aria `requestedNamed` = "Requested to join {name}") | opens **Withdraw your request?** | `POST …/leave` → `withdrawn` = "Request withdrawn." |
| INVITED | contained `accept` = "Accept" + text `decline` = "Decline" (arias `acceptNamed`, `declineNamed` = "Decline the invitation to join {name}") | Accept joins; Decline leaves, **no confirmation** | Accept: `POST …/join {}` → JOINED or REQUESTED (§5.4); Decline: `POST …/leave` → `declined` = "Invitation declined." |
| ACTIVE | outlined, check icon, `joinedLabel` = "Joined" (aria `joinedNamed` = "Joined {name}") | opens **Leave {name}?** | `POST …/leave` → `left` = "You have left {name}." |

- Looks (`:14-23, 133-136`): `look="head"` (group page head and sticky bar): Join is **contained**, 32px, 16px/600.
  `look="result"`: Join is **outlined with a "+" icon**, 32px, 16px/600. `look="rail"`: Join is a **neutral** outline
  (grey `text.secondary` border and words, darker on hover), 32px, 16px/600. The Requested / Joined / Accept pills
  use the same 32px size in all three looks; Decline is always a text pill.
- Every button is disabled while a join or leave is running. A failure shows the API's message or `failed` =
  "That did not work. Try again." (only where the caller passed `onError`; see §6).

### 5.3 The three dialogs of the Join button (MUI dialogs, `maxWidth="xs"`, full width; actions padded 0 × 24, 16 bottom)
- **Ask to join** (`:172-195`): title `requestTitle` = "Ask to join {name}"; body `requestBody` = "This group's managers
  decide who joins. You can tell them a little about yourself."; a multi-line field (3 rows min) labelled `noteLabel` =
  "A note for the managers (optional)", held to **300** characters (`GROUP_LIMITS.noteMax`; typing past it is cut) with
  the helper `noteCount` = "{used} of {max} characters"; buttons `cancel` = "Cancel" (text) and `sendRequest` =
  "Send request" (contained). Sends the trimmed note, or no note when it is blank.
- **Leave {name}?** (`:197-217`): title `leaveTitle` = "Leave {name}?"; body `leaveBody` = "You will stop seeing its posts
  in your timeline. You can join again at any time." for a PUBLIC group, `leavePrivateBody` = "You will no longer be
  able to read its posts. To come back you will need to ask to join again." for a PRIVATE one; "Cancel" and a **red**
  contained `leave` = "Leave group".
- **Withdraw your request?** (`WithdrawRequestDialog`, `:32-62`, shared by the head, the Requested list and the "…"):
  title `withdrawTitle` = "Withdraw your request?"; body `withdrawBody` = "Your request to join {name} will be taken back.
  You can ask again later."; "Cancel" and contained `withdraw` = "Withdraw" (disabled while busy).

### 5.4 What the API makes of Join (`decideJoin`, `domain/group-policy.ts:101-113`; `join`, `services/group-membership.service.ts:73-94`)
- Refused: BLOCKED → 404 "Group not found"; already ACTIVE → 409 "Already a member of this group."; already REQUESTED →
  409 "You have already asked to join this group. Its managers will answer."; already in **100** groups → 409 "You
  belong to 100 groups, the most allowed. Leave one to join another." (`GROUP_LIMITS.maxJoined`). There is **no cap**
  on requests waiting (owner, 30 Nov 2026).
- INVITED by someone who is, at the moment of accepting, an ACTIVE owner or manager — or with no inviter on record
  (their account is gone): **joins**. INVITED by an ordinary member, or by someone who has since left the group
  (`invitedByManager` is then false, `group-membership.service.ts:76-79`): joins only if the join rules let this person
  in at once, else becomes a request.
- Otherwise the join rules decide (`domain/join-rules.ts:63-68`): ADMIN → request; ANYONE → joins if the profile passes
  the limits (photo, at least N connections, in at most N groups), else request; CRITERIA → joins if it passes the
  limits **and** matches any industry (current role), job title (designation or current role title, whole words) or
  skill keyword (whole words); else request.
- Joining sends the inviter `notifications.groups.invitationAccepted` (if invited) and the welcome note (if set). A
  request sends every owner and manager `notifications.groups.joinRequested` (§18). The note is stored (≤ 300).
- Leaving (`decideLeave`, `group-policy.ts:127-131`) deletes the reader's own row whatever it was (ACTIVE, REQUESTED,
  INVITED); refused for a non-member (403 "Only members of this group can do that. Join the group first.") and for the
  last owner (409 LAST_OWNER).

---

## 6. Groups you may like (three forms) — `components/groups/GroupsYouMayLike.tsx`

`GET /groups/suggestions?limit=…` → `GroupSuggestionDto[]` = a group card + `score` + `reason { signal, count?, name? }`.
The API merges three sources (connections in it, topics the reader follows or wrote about, the largest groups), only
**listed** groups, never one the reader has any row in (member, request, invitation, block), strongest first
(`services/group-work.services.ts:118-144`, `domain/group-suggestions.ts`). The component asks for `limit + excluded`
(≤ 12) so the card still fills after leaving some out (`:41-43`), and **draws nothing** when there is nothing.

Reason words (`useGroupReason`, `GroupCard.tsx:15-27`): `groups.GroupReason.CONNECTIONS` = "{count, plural, one {# of
your connections is a member} other {# of your connections are members}}"; `TOPIC` = "About {name}, which you follow"
(`TOPIC_UNNAMED` = "On a topic you follow" without a name); `POPULAR` = "Popular on ICR".

### 6.1 On the timeline (`components/timeline/TimelinePage.tsx:264`; timeline doc §12.3)
After the 7th post (0-based index 6), member feed only, `limit={3}`, `onError` only. Outlined card, **12px corners**,
16px padding (12px bottom): title `GroupsYouMayLike.title` = "Groups you may like" (subtitle1, weight 700) with a
`seeAll` = "See all" text button → `/groups?tab=discover`; subtitle body2 grey `subtitle` = "From the groups your
connections are in and the topics you follow."; then full `GroupCard`s with their **reason** line, separated by
hairlines. No success notice after Join (no `onDone`); the refetched suggestions usually drop the joined group.

### 6.2 On `/groups` and on a group's page (the rail form)
Outlined card, 8px corners: title `railTitle` = "Groups you might be interested in" (16/24 weight 600), compact
`GroupCard`s (no reason, no description, the neutral "Join" under the name), then a hairline and a 52px footer link
`showAll` = "Show all" with a forward arrow (16px/600 grey) → `/groups?tab=discover`.
- `/groups`: `limit={5}`, notices shown (`onDone`, `onError`), excludes groups already listed in the search results.
- A group's page (`GroupRails.tsx:623`): `limit={5}`, excludes the open group, and passes **no** `onDone`/`onError`:
  a join or a failure from this rail shows no message at all (§21).

---
## 7. A group's page `/groups/<slug>` (`components/groups/GroupPage.tsx`, rails in `GroupRails.tsx`)

### 7.1 Frame (`GroupPage.tsx:712-785`; `components/home-feed/FeedFrame.tsx:104-180`)
- `FeedFrame` in the 1176px frame, gutter 24, **16px between cards** (`cardGap={2}`). From `lg`: left 225 · centre 555 ·
  right 300. Between `md` and `lg`: left 225 + centre, the right rail as a full-width row **under** the feed. Below
  `md` (phones): **no left column** (`hideLeftBelowMd`), the centre, then the right rail's cards under the feed.
- Signed out there is no left column at all (`leftLead`/`left` only for a signed-in reader, `:720-727`).
- Left column: the reader's card (`GroupViewerCard`) **scrolls away**; under it the lists card (`GroupRailLists`) is
  sticky. Both rails rest at `STICKY_TOP` = 76px (header 60 + 16), or 76 + 57 = 133px while the slim title bar shows
  (`:94-97, 719`).
- Centre, top to bottom: the head card (§7.3), then either the **reader's column** (`canReadPosts`: setup card for
  managers §15, post box for members §7.5, comments tip, sorts + search + posts §7.7) or the **outsider's column**
  (§7.6). Right: §7.9.
- The address's `?tab=` is handled once the group has loaded (§1). The page title is "Group" (browser tab).

### 7.2 Slim title bar (`StickyGroupBar`, `:317-357`)
- Appears when the bottom edge of the head card passes under the site header (an IntersectionObserver on a 0-height
  marker after the head, root margin −60px, `:674-684`); slides down in 160 ms; fixed under the 60px header, full
  width, **57px tall**, white, hairline bottom border and a soft shadow (`0 2px 4px rgba(15,23,42,0.06)`).
- Content in the page frame: 48px logo, name (16/24 600, one line), and for a reader who may not read the posts a
  second line `groups.GroupPage.barJoinLine` = "Join group to see what members are talking about." (14/20); at the
  end, for anyone not ACTIVE, the Join button (head look; signed out "Sign in to join"; REQUESTED "Requested";
  INVITED Accept/Decline). Nothing is drawn while hidden, so the page never holds two live Join buttons.

### 7.3 The head card (`GroupHeader`, `:178-308`) — square on a phone, 8px corners from `sm`, no hover lift
1. **Banner**: 104px tall on a phone, 139px from `sm` (4:1 crops). The group's cover (asked at `?w=1600`), else
   LinkedIn's default: two lavender halves `#d9cbe7` / `#e6dcef` with two `#bba8d3` circles on the right
   (`groupVisuals.tsx:18-22`).
2. **Logo row** (16px side padding): the logo 72px (phone) / 84px with a **2px white frame**, pulled up over the banner
   by 38px (phone) / 44px; on the same row at the end, a row of 40px icon buttons in `text.secondary`:
   - **About** "i" (a custom "i in a rounded square" glyph, tooltip/aria `groups.GroupPage.about` = "About this group")
     — only when `viewer.canReadPosts`; opens the About dialog (§9).
   - **Share** (the reply arrow turned to point forward, mirrored back for RTL; tooltip `groups.GroupShareMenu.share` =
     "Share") — always (§8.1).
   - **Bell** — ACTIVE members only (§8.2), with the dark **bell hint** under the row while the bell is off.
   - **Edit** (pencil, tooltip `groups.GroupPage.edit` = "Edit group") — `viewer.canManage`; opens Edit group (§11).
   - **"…"** (`GroupActionsMenu`, horizontal dots in `text.primary`) — §8.3.
3. **Name**: `<h1>`, 24/30 weight 600, wraps anywhere, 8px below the logo row.
4. **Kind line** (2px below): a button in the **dark text colour** (body2, 14px; 6px gap) that opens About — an 18px
   groups icon + `kind.PUBLIC` = "Public group", or a 16px lock + `kind.PRIVATE_LISTED` = "Private Listed" /
   `kind.PRIVATE_UNLISTED` = "Private Unlisted"; underline on hover. For an ACTIVE member, below `lg` only, the line
   continues in **grey** "· N members" (`members` = "{count, plural, one {{countText} member} other {{countText}
   members}}"), the count **bold and a link** to the members page when `canSeeMembers` (`:245-275`).
5. **Active badge line** (6px below, §8.5): the green "Active Group" tag with "?" once earned (everyone), or the link
   "Earn an Active Group badge" (managers, until earned), or nothing.
6. For a reader who is **not** an ACTIVE member: 14px grey "N members" (4px below; a link to the members page only
   when `canSeeMembers`, i.e. staff) (`:279-289`).
7. **Action row** (12px below; drawn when not a member or when `canInvite`): the **Join button** (head look, size
   medium) for anyone not ACTIVE; **Invite** (outlined 32px pill, `invite` = "Invite") when `canInvite`, **hidden from
   `lg`** where the right rail's members card carries it (`:290-299`).
8. **Waiting line** (8px below, body2 grey): `groups.GroupFeed.lockedRequested` or `lockedInvited`, only while the
   reader may not read the posts (§3.1).

### 7.4 Dark bell hint (`BellHint`, `:127-168`)
For an ACTIVE member whose bell is **off** and who has not closed it: a dark (`grey.900`) 8px-rounded box with a small
arrow pointing up at the bell (12px square rotated 45°, 112px from the end), 10px below the icon row; white 14/20 text
`groups.GroupBell.coach` = "Never miss a post. Turn on notifications for all posts from this group."; a small X
(`coachClose` = "Close tip") at its top end. Closing stores `bell` in `localStorage['icr.groups.tips.<slug>']`
(`recentGroups.ts:56-81`), per browser and group; turning the bell on also hides it.

### 7.5 Post box and comments tip (members; `GroupPostBox` `:360-408`, `CommentsTip` `:411-433`)
- Card (square on a phone), 12px padding: the reader's 48px photo (initials on `secondary` when none), then a pill
  button filling the row (16px sides, 12px top/bottom, 1px border at 50% of the text colour, hover tint) reading 14px/600
  grey `groups.GroupFeed.startPublicPost` = "Start a public post" (PUBLIC group) or `startPost` = "Start a post in this
  group" (PRIVATE). Under it, 8px down, three equal buttons (14px/600 grey, 8px radius, hover tint): `video` = "Video"
  (green `#5F9B41` play icon), `photo` = "Photo" (blue `#378FE9` image icon), `poll` = "Poll" (amber `#C37D16` poll icon).
- When `viewer.postsHeld`: a caption under them, `heldHint` = "Posts in this group are reviewed by its managers before
  the group sees them.".
- The pill opens the post box (§10.3); Video and Photo open it on its Editor step with the file picker; Poll opens
  "Create a poll" (`pickOnOpen`, `:641, 803-813`).
- After posting: the page notice `groups.GroupPage.posted` = "Posted to the group." or, when the saved post is
  `heldForGroup`, `postedHeld` = "Your post is waiting for the group's managers. You will be told when it is visible.";
  the group's posts are re-read (`posts.refetch()`).
- **Comments tip** (members, once the group has at least one post; `:765`): a card with 16px padding, a 40px round
  primary-tinted speech-bubble icon, title 16/600 `commentsTipTitle` = "Your comments matter to group members", body2
  grey `commentsTipBody` = "Comment on posts to help members get answers and keep the conversation going.", and an X
  (`dismiss` = "Dismiss") at the top end which stores `comments` in the same per-group `localStorage` set.

### 7.6 The outsider's column (`canReadPosts` false; `:742-750`), in LinkedIn's order
1. **About** (`GroupAboutCard wide`, `GroupRails.tsx:505-542`): 20/28 weight 600 `groups.GroupRail.about` = "About this
   group"; the description at 16/24, **3 lines** (wraps, keeps line breaks), or grey `noDescription` = "This group has no
   description yet."; under it a 12px grey line of the industries' labels and the location joined by " · "; a hairline;
   a 52px "Show all →" row (16/600 grey) that opens the About dialog.
2. **Activity** (`GlanceActivity`, `:385-403`) — signed-in readers, when `glance.newMembers ≥ 1`: 20/28 "Activity"
   (`activityTitle`); a 48px grey tile with the groups icon and 16/24 `activityNewMembers` = "{count, plural, one
   {+{countText} member} other {+{countText} members}} {days, plural, =7 {in the last week} other {in the last # days}}"
   (the API counts the last 7 days, members who joined and are still in).
3. **Connections** (`GroupConnectionsCard wide`, `:551-589`) — when the reader knows someone in it: 20/28
   `connections` = "{count, plural, one {# connection in this group} other {# connections in this group}}"; up to 5
   (the API sends at most 3) round **48px faces**, each a link with the name as tooltip; then the sentence (16/24):
   - 1 connection: `groups.GroupPage.knownOne` = "{first} is a member";
   - 2: `knownTwo` = "{first} and {second} are members";
   - 3 or more with two names: `knownTwoMore` = "{first}, {second} and {others, plural, one {# other connection} other
     {# other connections}} are members" (others = count − 2);
   - more than one but a single name sent: `knownMore` = "{first} and {others, plural, …} are members" (others = count − 1).
   "Show all →" to the members page appears only when `canSeeMembers` (never for an outsider).
4. **Member highlights** (`GlanceHighlights`, `:405-431`) — signed-in readers, when the glance has any: 20/28
   `highlightsTitle` = "Member highlights"; up to **3** rows, each a 48px grey tile with the facet's icon (school,
   briefcase for company, pin for location, factory for industry), the count on its own line (16/24 weight 600) and
   the fact under it (16/24): `sharedBy.school` = "Attended {value}"; `sharedBy.company` = "{count, plural, one {Works
   at {value}} other {Work at {value}}}"; `sharedBy.location` / `sharedBy.industry` = "{count, plural, one {Works in
   {value}} other {Work in {value}}}" (an industry key is shown by its label). The API's rule
   (`domain/group-glance.ts:22-45`): the commonest value of each of school, company, location, industry, in that order,
   only when **at least 2** members share it, at most 3 lines; counts only, never a name.
5. **Admins** (`GroupAdminsCard wide`, `:592-607`): 20/28 `admins` = "{count, plural, one {Admin} other {Admins}}"; rows
   with **56px** photos (§7.9).

The glance comes from `GET /groups/:slug/glance` (signed in; the website asks only while the reader is not ACTIVE;
404 from an older API = draw neither card).

### 7.7 The feed: sorts, search, posts (`GroupFeed`, `:498-614`)
- **Sort row** (min 40px; 12px side padding on a phone): two chips, 32px, pill, 14px/600, `role="tab"` in a tablist
  named `sortLabel` = "Sort posts": `sorts.all` = "All" (`sort=newest`, the default) and `sorts.recommended` =
  "Recommended" (`sort=top`). The chosen chip is **solid dark green** (`success.dark`) with white words; the other is
  outlined. Sort lives in page state only.
- At the row's end the **post search**: a magnifier icon button (tooltip `searchPosts` = "Search for posts in this
  group"). Pressed, it becomes a 32px pill text field (max 360px wide) with a search icon, placeholder "Search for posts
  in this group" and an X (`clearSearch` = "Clear search"); typing asks **300 ms** after the last key
  (`SEARCH_SETTLE_MS`, `:99, 646-651`); Esc or the X clears it and closes the field.
- API order (`backend/src/modules/forum/forum-threads.service.ts:175-184, 234-240`): the group's pinned post first
  (`groupPinnedAt` desc), then a forum-wide pinned thread, then `newest` = newest first, `top` = highest score then
  latest activity. A search keeps posts whose title or body contains the typed text **as one string**
  (case-insensitive), or that carry it exactly as a lower-case tag (`forum-threads.service.ts:216-227`).
  10 per page. The reader's own held post is in the list; nobody else's is.
- **Loading**: the sort row and a 40px spinner (48px above and below).
- **No match** (a search with nothing): a centred card (32px vertical padding): 18/600 `noMatchesTitle` = "No posts
  match “{query}”", body2 grey `noMatchesBody` = "Try other words, or clear the search to see every post.", and an
  outlined 32px pill "Clear search" (it clears the words; the field stays open).
- **Empty group**: a centred card with the posts illustration (176px wide, §16.6), 18/600 `emptyTitle` = "No posts to
  show", and body2 grey `emptyMember` = "Be the first to post in this group." (`canPost`) or `emptyVisitor` = "Nothing
  has been posted in this group yet.".
- **Posts**: `ThreadCard` with `inGroup` (§10.1). Below the last, a centred **Show more** text pill (`showMore` =
  "Show more") while there is a next page (no infinite scroll).
- **Pinning** from this list (§10.1): `offerPin` = `canManage && no search && at least one post && none pinned`; the
  first card then carries the "Pin this post" strip. A pin or unpin shows `pinned` = "Post pinned to the top of the
  group." / `unpinned` = "Post unpinned." or the error (`failed` = "That did not work. Try again.").
- The whole feed sits inside `PostNotices`, so "Post deleted." stays on screen when the last post goes (`:766-779`).

### 7.8 Left rail (signed in, `md` and wider only)
- **The reader's card** (`GroupViewerCard`, `GroupRails.tsx:159-217`): a 56px band from the reader's own profile cover
  (or a soft primary gradient); their 72px photo with a 2px white ring, pulled up 36px; their whole name (16/24 600,
  wraps) with the grey role tag for OWNER / MANAGER (§16.2); for an ACTIVE member a 12/16 grey line
  `groups.GroupLeftRail.created` = "Group created: {date}" ("Dec 2026"). For managers (`canManage` and `waiting`):
  a hairline, two 12px/600 grey rows with the count in primary at the end — `pendingPosts` = "Pending posts" (→ Manage
  `?tab=pending`) and `requestsToJoin` = "Requests to join" (→ `?tab=requests`) — then 52px rows `manageGroup` =
  "Manage group" (→ Manage) and `editGroup` = "Edit group" (opens the form).
- **The lists card** (`GroupRailLists`, `:224-293`, sticky): `recent` = "Recent" (12px/600) and up to 3 groups the
  reader opened before (`localStorage['icr.groups.recent']`, newest first, 5 kept; the list is read **as it stood
  before this visit**, `recentGroups.ts:28-44`); a primary 12px/600 heading link `groups` = "Groups" (→ `/groups`), up to
  3 of the reader's groups (by name) and a grey `seeAll` = "See all"; a heading link `events` = "Events" (→
  `/events/mine`), up to 3 upcoming events the reader is GOING to (→ `/events/<slug>`) and `findEvents` = "Find events"
  (→ `/events`); a hairline and a 52px `discoverMore` = "Discover more" row (→ `/groups?tab=discover`). Each list row
  is an 18px icon and a one-line caption name.

### 7.9 Right rail (`GroupRightRail`, `GroupRails.tsx:617-668`)
- Outsider of a private group (`!canReadPosts`): only the suggestions card (§6.2); signed out: nothing.
- Otherwise, in order:
  1. **Connections** (rail form, 16px title, faces, grey 14px sentence) — not for ACTIVE members, only when they
     know someone;
  2. **About** (rail form: 16px title, description 14px **5 lines**, industries · location caption, "Show all →" opens
     About) — not for ACTIVE members;
  3. **Members card** — members (`canSeeMembers` or `canInvite`): 16/600 `groups.GroupRail.members` = "{count, plural,
     one {{countText} member} other {{countText} members}}", up to **5 round 48px faces** (from `GET …/members?status=
     ACTIVE&limit=6`; owners first, then by join date), a **contained** 32px `invite` = "Invite people" when
     `canInvite`, then a hairline and "Show all →" to the members page;
  4. **Analytics** — managers (`AnalyticsCard`, `:299-325`): 16/600 `analytics` = "Analytics", caption `lastDays` =
     "Last {days} days activity" (15), four figures each 16px/600 over a body2 grey label — `figures.activeMembers` =
     "Active members", `figures.newMembers` = "New members", `figures.posts` = "Posts", `figures.postViews` = "Post
     views" — hairlines between, skeletons while loading; "Show all →" → Manage `?tab=analytics`;
  5. **Admins** (`GroupAdminsCard`): "Admin"/"Admins", rows: **48px** photo (a link), name 16/24 600 (a link), then
     `you` = "• You" for the reader or their degree tag ("• 1st / 2nd / 3rd+"), then the role tag; under it 14/20
     "headline · company" (both, joined; `:433-477`);
  6. **Member highlights** — members (`MemberHighlights`, `:341-368`): 16/600 `highlightsTitle`, up to 3 lines from
     `GET …/members/facets?status=ACTIVE` (same rule: the commonest value of school, company, location, industry with
     at least 2): a 20px icon and body2 `highlights.school` = "{count, plural, one {{countText} attended {value}} other
     {{countText} attended {value}}}", `highlights.company` = "{count, plural, one {{countText} works at {value}} other
     {{countText} work at {value}}}", `highlights.location` and `highlights.industry` = "{count, plural, one {{countText}
     works in {value}} other {{countText} work in {value}}}" (an industry key is shown by its label);
  7. **Groups you might be interested in** (§6.2) — signed in.
- Each card is outlined with 8px corners; titles 16/600 (`RAIL_TITLE`); "Show all" rows are 52px, 16px/600 grey with a
  forward arrow (`ShowAll`, `:68-81, 113-129`).

### 7.10 Dialogs the page mounts (`:787-813`)
About (§9, also from `?tab=about`); Invite (§12); Edit group (§11; success notice `groups.GroupPage.saved` = "Group
saved."; delete sends the browser to `/groups`); join approval and welcome note (managers, §13, §14); the post box (§10.3).

---

## 8. Controls on the head

### 8.1 Share menu (`components/groups/GroupShareMenu.tsx`)
- A menu under the button, aligned to its end edge, min 226px wide, 8px corners, 4px gap (`:83-91`). Rows: a 24px
  outline icon and a 16px/600 grey label, 8px vertical padding; section headings 16/24 weight 600 dark, not focusable.
- **Signed in, and the group is PUBLIC or listed** (`inside`, `:46`):
  - heading `shareOnIcr` = "Share on ICR";
  - `repostToTimeline` = "Repost to timeline" (pencil icon) → the timeline's post box (not fixed to the group) opened
    with the words "{group name}\n{absolute group URL}" (`initialBody`; the box keeps no draft for it) → on post:
    notice `reposted` = "Posted to your timeline.";
  - `sendInMessage` = "Send in a message" (paper plane) → the chat dock's **New message** window with the group's
    plain absolute URL as the opening words (`openCompose({ body })`, `lib/chatDock.ts`);
  - a hairline, heading `otherOptions` = "Other options";
- always: `copyLink` = "Copy link" (link icon) → copies `https://<site>/groups/<slug>?utm_source=share_via&utm_medium=
  copy_link&utm_content=group` (`lib/shareLink.ts`) → `linkCopied` = "Link copied to the clipboard." or `copyFailed` =
  "The link could not be copied.".
- A visitor, and anyone on a **private unlisted** group, gets Copy link alone (the link is the only way to find it).

### 8.2 Bell and "Your settings for this group" (`components/groups/GroupBell.tsx`)
- Bell (ACTIVE members): outline bell when on, slashed bell when off; tooltip/aria `label` = "Notifications for this
  group". Its menu (end-aligned): a caption heading `heading` = "Notify me about", then two rows, each an icon, a label
  and a secondary line, the chosen one marked selected with a primary tick: `all` = "All new posts" / `allBody` = "Be
  told when someone posts in this group."; `off` = "Off" / `offBody` = "No notifications about new posts." Picking the
  current choice only closes the menu; the other sends `PUT /groups/:slug/notifications { posts }` → notice `turnedOn`
  = "You will be told of new posts in this group." / `turnedOff` = "You will no longer be told of new posts in this
  group." (error `failed`).
- **Settings dialog** (`GroupSettingsDialog`, `:81-150`; from "Update your settings" and "Manage notifications" in the
  "…"): `maxWidth="xs"`, 12px corners; title `settingsTitle` = "Your settings for this group" with a close X; body2 grey
  `settingsBody` = "These settings are yours alone and apply to {name}."; a row "All new posts" (600) / "Be told when
  someone posts in this group." with a **switch** (it loads the group with `GET /groups/:slug` when opened from the
  list; a 24px spinner meanwhile); toggling sends the same PUT, announces the result to screen readers inside the
  dialog and to the page; an error shows inline (red alert). A contained "Done" pill closes it.
- The API sends `notifications.groups.newPost` only to ACTIVE members whose bell is on, the **200** most recently
  joined (`GROUP_LIMITS.postNoticeFanout`, `prisma-group-catalog.ts:187-200`), never to the author.

### 8.3 The "…" menu (`components/groups/GroupActionsMenu.tsx`)
- Button: horizontal dots, aria `moreFor` = "More actions for {name}". Menu end-aligned; rows a 24px outline icon and a
  grey label, 16px/600 on the page, 14px/600 in the `/groups` list (`size="small"`), 8px vertical padding (`:66-74`).
  The button is not drawn when the reader is not a manager, not ACTIVE, not REQUESTED and Copy link is off (`:64`).
- **On a group's page** (`GroupPage.tsx:227-237`; `showCopyLink = !member`, `showNotifications`, `showSettings`,
  `manageOnlyNarrow`), rows in order, each only when its condition holds:
  1. `manage` = "Manage group" (tune icon) → Manage page — `canManage`, **below `md` only** (the left rail has it wider);
  2. `manageNotifications` = "Manage notifications" (bell) → the settings dialog — ACTIVE;
  3. `copyLink` = "Copy link to group" (link) — readers who are **not** ACTIVE members;
  4. `settings` = "Update your settings" (gear) → the **same** settings dialog — ACTIVE (§21);
  5. `leaveGroup` = "Leave this group" (exit icon) — ACTIVE;
  6. `withdraw` = "Withdraw request" (exit icon) — REQUESTED.
- **In the `/groups` list** (`canManage={false}`, `showCopyLink`, `showSettings`): "Copy link to group", "Update your
  settings", "Leave this group" (ACTIVE rows only; REQUESTED rows have the Withdraw pill instead).
- **Leave this group** asks through the site's confirm dialog (`confirmAction`, `components/common/ConfirmHost.tsx`,
  `maxWidth="xs"`): title `leaveTitle` = "Leave {name}?", message `leaveBody` (PUBLIC) / `leavePrivateBody` (PRIVATE)
  (the same sentences as §5.3), a plain "Cancel" (`common.ConfirmDialog.cancel`) and a red contained `leave` = "Leave
  group" (focused) → `POST …/leave` → `left` = "You have left {name}.". On the page the answer is written into the
  cache, so the page redraws at once as an outsider's (a private group's posts close; its member lists are dropped).
- **Withdraw request** asks "Withdraw your request?" (§5.3) → `withdrawn` = "Request withdrawn.".
- **Copy link to group** copies the share-tagged link (§8.1) → `linkCopied` = "Link copied to the clipboard." or
  `copyFailed` = "The link could not be copied. Copy it from the address bar instead.".

### 8.4 Leaving: what the reader then sees
`POST /groups/:slug/leave` answers the group as the reader now sees it; the website shows it at once (§2). Leaving a
PUBLIC group keeps the feed; leaving a PRIVATE one swaps the centre to the outsider's column. The last owner is refused
(409 LAST_OWNER, shown as the red notice).

### 8.5 Active Group badge (`components/groups/ActiveBadge.tsx`)
- The facts (`activity`, `domain/group-activity.ts:28-41`): earned when the last **30** days hold at least **5** posts
  that are up in the group and at least **3** different people who posted or commented (`GROUP_LIMITS.activeBadge`).
  An API without `activity` draws nothing (`:108-111`).
- **Earned** (everyone): a square green tag (24px high, 4px corners, 14px weight 700, `success.main` with white words,
  no icon) `chip` = "Active Group", and a 16px "?" icon button (aria `about` = "About the Active Group badge").
- **Not earned**, managers only: a 14px/600 link `earn` = "Earn an Active Group badge".
- Either opens a dialog (`maxWidth="xs"`, 12px corners, close X): title `about` (earned) or `title` = "Earn an Active
  Group badge"; a 64px green circle with a white bolt; body2 grey `body` = "A group earns the Active Group badge when at
  least {posts} posts from {people} different people go up in {days} days. Everyone who visits the group sees it.";
  two progress rows, each a 600 label, a grey `ofTarget` = "{value} of {target}" (value capped at the target) and an
  8px rounded bar: `posts` = "Posts" and `people` = "People posting or commenting"; actions: outlined `close` = "Close"
  and, when `canPost`, contained `startPost` = "Start a post" (closes and opens the post box).

---

## 9. "About this group" dialog (`components/groups/GroupAboutDialog.tsx`)

Opened from the head's "i", the kind line, any About card's "Show all", and `?tab=about`. `maxWidth="sm"`, the content
scrolls with hairlines above and below; title 600 `groups.GroupAbout.about` = "About this group" with a close X
(`close` = "Close"). Content, 20px between blocks (`:38-101`):
1. The description (body2, keeps line breaks), or grey `noDescription` = "This group has no description yet.".
2. The topics as small chips "#topic" (when any).
3. `rules` = "Rules" (600) and the rules text (keeps line breaks) — when set.
4. `details` = "Details" (600), then grey body2 lines in this order, each only when it applies:
   `industries` = "Industry: {list}" (labels joined by ", "); `location` = "Location: {place}";
   `visibility.PUBLIC` = "Public: anyone can read its posts and join." or `visibility.PRIVATE` = "Private: only members
   can read its posts."; `listed` = "Listed: it appears in search and suggestions." or `unlisted` = "Unlisted: only
   people with the link or an invitation can find it."; when `postApproval`, `postApproval` = "Posts are reviewed by its
   managers before the group sees them. A post nobody answers within {days} days is removed." (14);
   `created` = "Created {date}" ("Created December 2026").
5. When it has admins: a hairline, `admins` = "Admins" (600), then rows: 40px photo (a link that also closes the
   dialog), name (body2 600, one line) with the role tag, and a caption "headline · company" (one line).

---
## 10. Group posts: the card in a group, posts elsewhere, and the post box

A group's posts are ordinary forum threads with `groupId` (`ForumThreadCardDto.group = { kind: 'GROUP', id, name,
slug, private, logoUrl?, authorIsAdmin? }`, `packages/shared/src/dto.ts:4750-4761`; `groupPinned?`, `heldForGroup?`
on the card, `dto.ts:4872-4874`). Everything not listed here is the timeline's card (timeline doc §5-§9).

### 10.1 The card in the group's own list (`ThreadCard` with `inGroup`, `features/forum/components/ThreadCard.tsx`)
`inGroup = { canPin: viewer.canManage, onPin, offerPin: first card && offer, pinning }` (`GroupPage.tsx:593-605`;
type `ThreadCard.tsx:168-180`).
- **"Pinned by admin" strip** (`:339-352`) when `thread.groupPinned`: across the top of the card, 8px × 12/16px
  padding, a hairline under it, grey: an 18px outline pin and muted 600 `feed.ThreadCard.pinnedByAdmin` = "Pinned by admin".
- **"Pin this post" strip** (`:354-389`) on the first card while nothing is pinned, for managers, unless that post is
  held: 12px side margins, min 44px, a hairline under it; muted 12px `pinPrompt` = "Highlight this post by pinning it at
  the top." and an outlined grey 28px pill (body size, 600) `pinThisPost` = "Pin this post" → `POST
  /groups/:slug/posts/:threadId/pin`; disabled while a pin is on its way.
- **Head meta line** (`:495-520`): `★ Admin •` first when the author is one of the group's owners or managers (a 15px
  amber star and 600 `admin` = "Admin" in the text colour; `authorIsAdmin` is set **only** in a `?groupSlug=` list,
  `backend/src/modules/forum/forum-threads.service.ts:246-259`); then the short age; then "•" and the group's audience
  icon — a 14px lock titled `groupMembersOnly` = "Group members only" (private) or a 15px globe titled `anyone` =
  "Anyone on or off ICR" (public); for the author's own held post the warning-coloured 600 label
  `feed.PostExtras.heldForGroup` = "Waiting for the group’s managers". No "in <group>" here (it is the group's own list).
- **"…" menu** adds, for managers and not on a held post (`:818-830`): `pinToTop` = "Pin to top of group" (outline pin)
  or `unpinFromTop` = "Unpin from top of group" (filled pin) → `POST` / `DELETE …/posts/:threadId/pin`. Notices from the
  page: "Post pinned to the top of the group." / "Post unpinned.". The timeline-only rows ("Not interested", "Hide posts
  by", the X) are not offered in a group's list; Save, Copy link, Follow/Unfollow, Open post, Edit, Who can comment,
  Delete and Report are as on the timeline.
- **Action row, group form** (`labelled`, `features/forum/components/PostActions.tsx:137-140, 261-336`): when there is
  anything to count, a muted counts line above the row (min 32px, hairline under, 12px side margins): the top reaction
  faces (16px) at the start, at the end "N comments" (`feed.ThreadCard.commentCount` = "{count, plural, one {# comment}
  other {# comments}}", a button that opens the comments) "•" "N reposts" (`repostCount`). Then **four equal columns**
  of icon + word, 48px tall: Like (the reaction button, wide), `comment` = "Comment", `repost` = "Repost" (only when
  repostable), `send` = "Send". A word that does not fit leaves its column (all words go together, `useWordsFit`); the
  timeline's end-of-row faces are not drawn.
- API pin rules (`services/group-work.services.ts:84-88`, `adapters/prisma-group-ledger.ts:193-206`): owners, managers
  and staff; **one pinned post per group** (pinning another unpins the first); only a post that is **up** (not removed,
  not held, not scheduled, approved: `POST_IS_UP`, `adapters/group-post-where.ts:9-14`), else 404
  `errors.groups.postNotFound` = "This post is not in this group.".

### 10.2 Group posts elsewhere
- On the timeline and other lists (no `inGroup`): the meta line reads "<age> • [groups icon] in <group name>"
  (`PostPlace`, `features/forum/components/PostExtras.tsx:51-80`; `feed.PostExtras.inGroup` = "in {group}", muted,
  a link to `/groups/<slug>`; underline + primary on hover), plus "Waiting for the group’s managers" on the author's own
  held post. The timeline draws no line above a group post (timeline doc §4).
- Who reads one (`groupWhere`, `backend/src/modules/forum/forum-visibility.ts:66-83`): a PUBLIC group's posts anyone
  (signed out included); a PRIVATE group's only its ACTIVE members; a removed group's nobody; a held post only its
  author. The same rule applies to every lookup by id or slug, so a private group's post is "not found" to anyone else.
- A post's own page is `/community/<slug>`; group notices about a post open it (§18).
- Repost: the action row offers Repost on any post whose audience is not followers- or connections-only — **including
  a private group's** — but the API reposts only a post anyone may read (`repostable` → `PUBLIC_POST`,
  `forum-threads.service.ts:1499-1509`), so on a private group's post it fails (§21).

### 10.3 The post box written from a group's page (`features/forum/composer/PostDialog.tsx`, `PostComposer.tsx`, `PostSettingsPills.tsx`)
- Opened by the group's "Start a public post / Start a post in this group" pill, Video, Photo, Poll, the setup tip
  "Start a post" and the Active badge dialog's "Start a post", with `place = { kind: 'GROUP', id, name, slug, private,
  logoUrl }` (`GroupPage.tsx:707, 803-813`). Editing a post that is in a group opens the same group form (`existing.group`).
- Size on a wide screen **744 × 592** (the timeline's is 800 × 512); full screen on a phone (`PostDialog.tsx:23-32, 176`).
- Head (`PostComposer.tsx:588-631`): the reader's photo **56px** (the timeline's box uses 64px on a wide screen; both
  use 56px on a phone) with the group's logo over its lower
  end corner (28px + 2px white frame = 32px; 24px on a phone; the logo is fetched with `GET /groups/:slug` when the place
  lacks it, `:282`); the name 20px/600 (16px on a phone); under it **plain 14px text** `forum.PostSettingsPills.postTo` =
  "Post to {audience}" with the group's name — no audience pill — and only the "Comments: …" pill (`PostSettingsPills.tsx:154-158`).
- Words at 20px (16px on a phone); placeholder `forum.PostComposer.placeholder` = "What do you want to talk about?"
  (the timeline's is `placeholderTimeline` = "Share your thoughts…") (`PostComposer.tsx:658, 672`).
- Everything else is the timeline's box: media editor, poll, document, emoji, hashtags, mentions, schedule, the 3,000
  character limit, Save as draft / Discard (timeline doc §3.2). The draft is kept **per member and group**
  (`postDraftKey(user.id, place.id)`, `PostDialog.tsx:91`).
- Request: `POST /forum/threads { kind: 'POST', bodyHtml, tags, imageIds, imageAlts, audience, commentScope,
  commentsOff, uploadId?, fileName?, fileSize?, pollQuestion?, pollOptions?, pollClosesAt?, scheduledFor?, groupId }`
  (`PostComposer.tsx:467-505`).
- API (`GroupAccessService.placeFor`, `services/group-work.services.ts:172-180`; `forum-threads.service.ts:615-650,
  1515-1541`): not a member → 403 `errors.groups.notMember` = "Only members of this group can do that. Join the group
  first."; no such group or blocked → 404; one place per post (`errors.forum.oneGroup`). An ordinary member's post in a
  group that reviews posts is **held** (`groupHeldAt`): only its managers are told (`notifications.groups.postHeld`).
  Otherwise the group's members whose bell is on are told (`notifications.groups.newPost`, ≤ 200). A post scheduled for
  later reaches the group (and its queue) only when it goes up. A held post nobody answers is removed after **14 days**
  (daily sweep at 03:00; the queue stops offering it at once, `group-work.services.ts:95-99`,
  `prisma-group-ledger.ts:150-157`).

### 10.4 Posting to a group from the timeline's post box
- The "Post to …" pill's popover (256px wide) lists Anyone, Connections only, Followers and, when the reader belongs to
  any group, chapter or council and is not editing, a fourth row `forum.PostSettingsPills.group` = "Group" with a "›"
  (its hint is the chosen place's name) (`PostSettingsPills.tsx:133, 233-245`).
- "Group ›" swaps the popover to a second panel: a back arrow and `chooseGroup` = "Post to a group"; sub-headings
  `groups` = "My groups", `chapters` = "My chapters", `councils` = "My councils"; each row a groups icon and the name; a
  private member group adds the hint `privateGroup` = "Private group: only its members will see it" (`:140-150, 249-262`).
  Choosing one sets `{ audience: ANYONE, groupId }` and the pill reads "Post to <group name>".
- Data: `GET /forum/groups/mine` → chapters, councils, then the reader's ACTIVE member groups by name
  (`forum-threads.service.ts:1545-1564`, `group-work.services.ts:200-205`). Joining or leaving refreshes it (§2).

---

## 11. Create group / Edit group (`components/groups/GroupFormDialog.tsx`)

### 11.1 Frame
- A dialog, full width up to **744px**, 8px corners; **full screen on a phone** (`:325-333`). Title (20/28 600, 12px
  vertical padding) `groups.GroupFormDialog.createTitle` = "Create group" or `editTitle` = "Edit group", a close X
  (`close` = "Close") at the end. Closing never asks, even with changes.
- Opened from: "Create group" on `/groups`; the head's pencil; the left rail's "Edit group"; setup tips (cover,
  location, rules, industries).

### 11.2 Pictures (`:342-377`)
- The banner (120px phone / 186px tall) with the cover or the lavender default. At its top end (16px in) round
  **32px** white buttons with a 1px dark border: a bin `removeCover` = "Remove cover image" (when there is a cover) and a
  pencil `changeCover` = "Change cover image" / `addCover` = "Add a cover image".
- The logo (72px phone / 84px, 2px white frame) stands on the banner's lower edge 24px from the start, hanging 32px
  below; a pencil (`changeLogo` = "Change logo" / `addLogo` = "Add a logo") sits on the logo's lower end corner, half
  over it, with a bin `removeLogo` = "Remove logo" beside it when there is a logo.
- `indicatesRequired` = "* Indicates required" (14/20 grey) at the banner's lower end, 28px below it. The fields start
  40px under the banner.
- A pencil with a picture already there opens the editor **on that picture**; with none it opens the file picker
  (PNG, JPEG, WebP) and then the editor (`usePictureEditor`, `components/forms/ImageEditorDialog.tsx:152-191`). Apply
  uploads (`POST /uploads?purpose=group-cover|group-logo`) and the form shows the new picture; the pencil shows a 16px
  spinner meanwhile. A bin clears the picture (sent as `null`). A failed upload shows the red alert at the top of the
  form: the API's message or `pictureFailed` = "The picture could not be uploaded. Try again.".

### 11.3 The picture editor (`components/forms/ImageEditorDialog.tsx`, `lib/imageEdit.ts`)
- Cover: `kind: 'banner'`, aspect **4:1**, at most **1776px** wide; logo: `kind: 'logo'`, aspect **1:1**, at most
  **1024px** (`GroupFormDialog.tsx:273-274`). Full screen on a phone; else `md` (banner) or `sm` (logo) wide, 12px corners.
- Header row: a back arrow (`forms.ImageEditorDialog.back` = "Back"), the title `titleLogo` = "Edit logo" /
  `titleBanner` = "Edit banner image", a close X (`close` = "Close"). Below, a dark stage (`grey.900`; banner 200px phone
  / 300px; logo `min(48vh, 420px)` phone / 360px) with the frame at the picture's shape and a grid while on Crop.
- Tabs `tabs.crop` = "Crop", `tabs.filter` = "Filter", `tabs.adjust` = "Adjust":
  - Crop: four round outlined tool buttons `rotateLeft` = "Rotate left", `rotateRight` = "Rotate right",
    `flipHorizontal` = "Flip horizontally", `flipVertical` = "Flip vertically" (a mirror that is on is primary and
    pressed); a `zoom` = "Zoom" slider between `zoomOut` = "Zoom out" (−) and `zoomIn` = "Zoom in" (+) buttons (step
    0.1; from "fills the frame" to 4×); a `straighten` = "Straighten" slider from −45° to 45° read as `degrees` = "{value}°".
    The picture can be dragged in the frame and never rests off it.
  - Filter: seven 60px thumbnails, a radio group: `filters.original` = "Original", `studio` = "Studio", `spotlight` =
    "Spotlight", `prime` = "Prime", `classic` = "Classic", `edge` = "Edge", `luminate` = "Luminate" (the chosen one has a
    2px primary outline and a bold label). Recipes: `lib/imageEdit.ts:248-298`.
  - Adjust: `adjustments.brightness` = "Brightness", `contrast` = "Contrast", `saturation` = "Saturation", `vignette` =
    "Vignette", each a slider from −100 to 100 with its reading.
- Footer: outlined `changePhoto` = "Change photo" (pick another file) and contained `apply` = "Apply" (`applying` =
  "Applying…" while drawing; disabled until the picture is measured). Problems: `openFailed` = "This picture could not
  be opened. Choose another with Change photo.", `wrongType` = "Choose a PNG, JPEG or WebP picture.", `failed` = "This
  picture could not be saved. Try again, or choose another.". While a picture loads: a spinner labelled `opening` =
  "Opening the picture…".
- Output (`lib/imageEdit.ts:487-537`): the framed part, turned, mirrored, filtered; PNG and WebP keep their type,
  anything else becomes a JPEG (quality 0.92) on white. The browser and the API shrink it again (`group-logo`: longest
  edge 1024; `group-cover`: 2560; `packages/shared/src/upload-images.ts:39-56`). The file picker offers PNG, JPEG and
  WebP only; a file of another type that still gets through skips the editor and is uploaded as it is
  (`ImageEditorDialog.tsx:107-108`), and inside the editor "Change photo" refuses it with `wrongType`.

### 11.4 Fields, in order (`:379-536`; each label body2 grey above its box)
Boxes are LinkedIn's: 14px text, 4px corners, a 1px grey border, a dark border and 1px ring when focused, red when wrong;
one line is 32px tall. Counts sit at the end under a box; hints and problems at the start.
1. `nameLabel` = "Group name*", placeholder `namePlaceholder` = "Facility managers in Chennai"; count `count` =
   "{used}/{max}" (of **100**; typing past it is cut); 1 or 2 characters (trimmed) → red `nameShort` = "Use at least {min}
   characters." (3).
2. `descriptionLabel` = "Description*", 4 rows, placeholder `descriptionPlaceholder` = "What is the purpose of your
   group?", count of **2,000**; empty after the box lost focus → red `descriptionRequired` = "Say what the group is for.".
3. `industryUpTo` = "Industry (up to {max})" (3): the chosen industries as **green chips** (white 600 words) with an X
   (aria `removeIndustry` = "Remove {name}"); while fewer than 3, an outlined grey small pill `addIndustry` = "Add
   industry" with "+", which turns into a search box (max 360px) `industrySearch` = "Search for an industry" listing the
   `JOB_INDUSTRIES` labels not yet chosen; a pick adds it, closing the list without one cancels.
4. `location` = "Location": the site's city field (ICR's cities first, then places anywhere, or the device's location),
   placeholder `locationPlaceholder` = "Add a location to your group", 120 characters.
5. `rules` = "Rules", 5 rows, placeholder `rulesPlaceholder` = "Set the tone and expectations of your group", count of **4,000**.
6. `groupType` = "Group type". **Create**: two radios (24px controls; label 14px dark, hint 14px grey):
   `visibilities.PUBLIC.label` = "Public" / `.hint` = "Anyone, on or off ICR, can see posts in the group. The group
   appears in search results and suggestions, and anyone can join at once."; `visibilities.PRIVATE.label` = "Private" /
   `.hint` = "Only group members can see posts in the group. People ask to join, or are invited."; then a tinted note
   (grey background, 4px corners, info icon) `typeFixed` = "Group type cannot be changed once the group is created.".
   **Edit**: no choice — the type's label and `.short` hint: "Anyone, on or off ICR, can see posts in the group." /
   "Only members can see posts in the group.".
7. `discoverability` = "Discoverability". Public: the caption `publicListed` = "Public groups always appear in search
   results and suggestions.". Private: radios "Listed" / "Unlisted" (`GROUP_DISCOVERABILITY_LABELS`) with
   `discoverabilities.LISTED` = "The group appears in search results and suggestions, for members and non-members
   alike." and `discoverabilities.UNLISTED` = "The group does not appear in search results or suggestions for people who
   are not members. Only people with the link or an invitation can find it.".
8. `permissions` = "Permissions", two tick boxes:
   - `memberInvites` = "Allow members to invite people" (default **on**), hint `memberInvitesHint` = "Group members can
     invite anyone on ICR to the group. When off, only owners and managers can invite." (public) or
     `memberInvitesPrivateHint` = "Group members can invite anyone on ICR to the group. All requests to join will still
     require a manager's approval." (private);
   - `postApproval` = "Require new posts to be reviewed by managers" (default **on** for a new group; the database
     default is off), hint `postApprovalHint` = "Members' posts will need to be reviewed by an owner or manager within
     {days} days before they become visible to others." (14).
9. `topicsUpTo` = "Topics (up to {max})" (5) — ICR's own field, after LinkedIn's: one box, words separated by commas;
   hint `topicsHint` = "Up to {max}, separated by commas. For example: hvac, esg, workplace."; more than 5 → red
   `topicsTooMany` = "Choose up to {max} topics." Stored lower case, without "#", at most 40 characters each
   (`normaliseGroupTopic`, `packages/shared/src/groups.ts:466-479`). Topics feed suggestions (§6) and show as "#topic"
   chips in About.

### 11.5 Save, delete, refusals
- Footer (12px × 24px): at the start, for owners in Edit, a grey text pill `deleteGroup` = "Delete this group"; at the
  end the contained 32px pill `create` = "Create" / `save` = "Save". It is enabled only when the trimmed name has at least
  3 characters, the description is not empty, there are at most 5 topics, nothing is uploading or saving, and (Edit)
  something changed (`:299-312`).
- Create: `POST /groups { name, description, rules|null, topics, industries, location|null, listed, postApproval,
  memberInvites, logoUrl, coverUrl, visibility }` → the browser opens the new group. Edit: `PATCH /groups/:slug` with the
  same fields **except** `visibility` (all of them, changed or not) → the dialog closes, "Group saved.". `listed` is
  always true for a PUBLIC group (`groupListed`). The welcome note and the join rules have their own dialogs (§13, §14).
- API (`services/groups.service.ts:95-119`): creating is refused at **30** owned groups (409 `errors.groups.ownedLimit` =
  "You own {limit} groups, the most allowed.") or 100 joined; a blank description → 400 "Say what the group is for.";
  editing needs a manager; a type change → 409 `errors.groups.typeFixed` = "A group's type cannot be changed once it is
  created."; pictures must be the member's own `/uploads/<file>`. A new group starts with join rules **ANYONE** (public)
  or **ADMIN** (private) and its creator as its OWNER (`startingJoinRules`, `:71-73`).
- Any failure: the red alert at the top of the form with the API's message or `failed` = "The group could not be saved.
  Try again.".
- **Delete** (`:551-584`): a confirm dialog (`maxWidth="xs"`): `deleteTitle` = "Delete {name}?", a hairline, `deleteBody` =
  "The group and its posts will no longer be visible to anyone. This cannot be undone here.", outlined `cancel` =
  "Cancel", red contained `deleteConfirm` = "Delete" → `DELETE /groups/:slug` (owners and staff; a soft delete; its posts
  leave every feed) → the group leaves Recent and the browser goes to `/groups`. A failure closes the confirm and shows
  the alert in the form.

---
## 12. Invite people (`components/groups/InviteToGroupDialog.tsx`)

Opened by "Invite" (head, below `lg`), "Invite people" (members card), the setup tip "Invite", and Manage → Invited
("Invite people", "Build your community"). Only readers with `viewer.canInvite` see those buttons; the API asks the
same (`decideInviteAccess`, `domain/group-policy.ts:166-170`: ACTIVE, and a manager or `memberInvites` on; else 403
`errors.groups.notMember` or `errors.groups.invitesOff` = "Only this group's managers can invite people.").

### 12.1 Frame (`:293-376`)
- Up to **744px** wide and `min(860px, 92vh)` tall, 8px corners; full screen on a phone. Title 20/28 600
  `groups.InviteToGroupDialog.title` = "Invite people", close X (`close` = "Close"); a hairline.
- **Search row** (12px × 16/24): a search icon (wide screens) and a full-width small field (4px corners, autofocus;
  on a phone the icon sits inside it) with placeholder `searchPlaceholder` = "Search by name". It searches **300 ms**
  after the last key, by first or last name (each typed word, up to 4), never by email.
- Body: on a wide screen two columns — the list (with a 1px end border) and a **260px** selection panel; on a phone the
  selection panel sits under the list.
- **Filter band** over the list (grey `action.hover` background, 12px × 16/24): the chips in LinkedIn's invite order
  `Locations`, `Current company`, `School`, `Industry` (`INVITE_FILTERS`, `:130`), one row that scrolls sideways; when
  some are off the edge, a round outlined chevron button (`moreFilters` = "More filters") at the end scrolls by 200px.
  Each chip works as in Manage (§16.3) with values from `GET /groups/:slug/invite-candidates/facets` (counted over
  everyone who may be invited).

### 12.2 The list (`CandidateRow`, `:59-127`)
- `GET /groups/:slug/invite-candidates?page&limit=20[&search][&filters]`, **infinite scroll** (a sentinel 600px ahead,
  `components/common/LoadMoreSentinel.tsx`), a 26px spinner while the first page loads.
- Who is offered (`services/group-membership.service.ts:268-296`): anyone **active with a public profile**, never the
  reader, never someone already ACTIVE or BLOCKED in the group; **the reader's connections first**, then everyone else,
  each part sorted by first name, last name. People already INVITED or REQUESTED are listed, marked.
- Each row is a label (the whole row ticks the box), 10px × 16/24 padding, hover tint: a checkbox (12px top margin, to
  sit level with the name), a round **56px** photo, the name 16/24 600 followed, for a connection, by 14px grey
  " • " + `firstDegree` = "1st"; the person's line (headline, else company; 3 lines) in body2 grey; and their standing in
  12px/600 grey: `standingInvited` = "Invited" (the row is at 60% opacity, ticked and disabled) or `standingRequested` =
  "Asked to join" (can be ticked: a manager's invitation lets them in at once; an ordinary member's turns their request
  into an invitation, §21.6).
- Empty: `nobody` = "There is no one else on ICR to invite yet."; with words `noneFound` = "No one matches \"{search}\".";
  with filters `noneFiltered` = "No one matches these filters.".

### 12.3 Selection and sending (`:226-291, 364-373`)
- The panel: `selected` = "{count, plural, other {# selected}}" (body2 grey) and a grey text pill `unselectAll` =
  "Unselect all" (disabled when none); then one row per ticked person: a 36px photo (28px on a phone), the name (600,
  one line) and an X (`remove` = "Remove {name}"). On a phone the chips wrap in a row.
- At most **50** at a time (`GROUP_LIMITS.invitesPerBatch`): at 50 every unticked row is disabled and the panel says
  `batchLimit` = "You can invite up to {max} people at a time.".
- Footer (12px × 24px): for a reader who does **not** manage the group, an approval note at the start —
  `approvalNote` = "People you invite join once a manager approves." (group set to ADMIN) or `approvalNoteCriteria` =
  "People you invite who do not meet this group's join rules join once a manager approves." (CRITERIA); none for ANYONE
  or for managers. At the end a contained pill `invite` = "Invite" (`sending` = "Inviting…"), disabled until someone is ticked.
- Invite sends `POST /groups/:slug/invitations { userId }` **one person after another**. A failure for one person raises
  the red notice `failedFor` = "{name}: {reason}" (the reason is the API's sentence) and the loop goes on; afterwards,
  when any went out, the green notice `sent` = "{count, plural, one {Invitation sent to # person.} other {Invitations
  sent to # people.}}"; the dialog then closes whatever happened.
- API (`decideInvite`, `group-policy.ts:178-190`; `invite`, `group-membership.service.ts:129-152`): the invitee must be
  active with a public profile (else 400 `errors.groups.cannotInvite` = "This member cannot be invited."); at most
  **100** invitations per inviter per group in 24 hours, staff excepted (409 `errors.groups.inviteLimit` = "You have sent
  {limit} invitations for this group today. You can send more tomorrow."); an ACTIVE member → 409 "Already a member of
  this group."; a BLOCKED person → only a manager may invite (it replaces the block); a REQUESTED person invited by a
  manager is **admitted** (`{ outcome: 'ADMITTED' }`, they are told `notifications.groups.admitted` and get the welcome
  note); someone already INVITED is left as is and not told again; anyone else becomes INVITED and is told
  `notifications.groups.invited` (it opens `/groups?tab=invitations`).

---

## 13. How members join (`components/groups/JoinApprovalDialog.tsx`)

Opened by Manage → Requests → "Automatic member approval" "Set up"/"Edit" and by the setup tip "Save time with automatic
member approval". Managers only. `maxWidth="sm"`, 12px corners, full screen on a phone; a close X at the top end of
every screen (`close` = "Close"). Reopening resets it to the saved rules (`:295-300`).

### 13.1 Screen "choose" (`:349-414`)
- Title `groups.JoinApprovalDialog.title` = "Automatic approval"; under a hairline, 16/600 `chooseTitle` = "Select how
  members join this group"; three option cards (radio group), 8px apart, each 12px padding, 8px corners, a 1px border
  (**primary** when chosen), hover tint, a radio at the start, a 600 title and a body2 grey line:
  - `options.ANYONE.title` = "Anyone can join without approval" / `.body` = "People join as soon as they press Join.";
  - `options.CRITERIA.title` = "Only members who meet the criteria" / `.body` = "People who match the industries, job
    titles or skills you choose join at once. Everyone else asks to join.";
  - `options.ADMIN.title` = "Members require admin approval" / `.body` = "Every request to join waits for an owner or a
    manager to approve it.".
  - The chosen ANYONE or CRITERIA card adds a primary 600 line `options.ANYONE.edit` = "Edit profile limits" /
    `options.CRITERIA.edit` = "Edit criteria".
- Pressing **ANYONE** or **CRITERIA** selects it **and opens its screen** at once; pressing ADMIN only selects it.
- Footer: outlined `cancel` = "Cancel" (closes) and contained `save` = "Save" — sends the chosen setting; disabled while
  saving and for CRITERIA with nothing to match.

### 13.2 Screen "criteria" (`:416-490`)
- Header: a back arrow (`back` = "Back", returns to "choose" without saving) and the title "Only members who meet the
  criteria"; body2 grey `criteriaIntro` = "Members who meet any of these criteria are approved automatically. Everyone
  else asks to join, and an admin decides.".
- Three lists, each a 16/600 heading, a body2 grey hint, the chosen values as **green chips** with an X (`remove` =
  "Remove {name}"), and an outlined grey small "+ Add …" pill that becomes a search box (max 380px) while adding:
  - `industries` = "Industries" / `industriesHint` = "Members who work in one of these industries. Up to {max}." (**10**);
    `addIndustry` = "Add industry", box `industrySearch` = "Search industries" — picks from the `JOB_INDUSTRIES` list only.
  - `jobTitles` = "Job titles" / `jobTitlesHint` = "Members whose current job title includes one of these." (up to **20**,
    each ≤ **100** characters); `addJobTitle` = "Add job title", box `jobTitleSearch` = "Type a job title" — free text,
    suggestions from `GET /job-titles`; Enter keeps the words as typed.
  - `skills` = "Skill keywords" / `skillsHint` = "Members with a skill that includes one of these words." (up to **20**,
    each ≤ **60**); `addSkill` = "Add skill", box `skillPlaceholder` = "Type a skill and press Enter" — free text, no suggestions.
  - Typed words are trimmed, single-spaced and de-duplicated ignoring case (`cleanJoinRuleWords`,
    `packages/shared/src/group-join.ts:80-92`); a box loses focus → adding is cancelled.
- A hairline, then the **profile limits** block (§13.4).
- With no industry, title or skill: body2 grey `criteriaNeeded` = "Add at least one industry, job title or skill keyword."
  and Save disabled.
- Footer: outlined `back` = "Back" and contained "Save" (sends CRITERIA).

### 13.3 Screen "anyone" (`:492-515`)
- Header: back arrow + "Anyone can join without approval"; body2 grey `anyoneIntro` = "Anyone can join at once. You can
  still ask for a complete profile: people who do not meet these limits ask to join instead."; the profile limits block;
  footer "Back" and "Save" (sends ANYONE).

### 13.4 Profile limits (`ProfileLimits`, `:214-263`)
- 16/600 `limitsTitle` = "Profile limits", body2 grey `limitsBody` = "Members must also meet these to join without approval.".
- Three rows, each a tick box whose bold title is its label:
  - `photoTitle` = "Profile photo" / `photoBody` = "They have a profile photo.";
  - `connectionsTitle` = "Minimum number of connections" / `connectionsBody` = "At least <n></n> connections" with a 96px
    number box inside the sentence (digits only, 3 at most; disabled while unticked; starts at **10**; capped at **500**);
  - `groupsTitle` = "Limited number of group memberships" / `groupsBody` = "In no more than <n></n> groups" (starts at
    **20**; capped at **100**).

### 13.5 Saving (`:302-317`)
- `PUT /groups/:slug/join-rules` with `{ approval, industries, jobTitles, skills, needsPhoto, minConnections,
  maxGroups }`: ADMIN sends no criteria and no limits; ANYONE sends the limits only; CRITERIA sends both. An unticked
  limit is `null`; an empty number box is 0 (`rulesOf`, `whole`, `:78-90`).
- Success: the cached group is replaced by the answer, the dialog closes and the page notice reads `saved.ANYONE` =
  "Anyone can now join the group without approval.", `saved.CRITERIA` = "Members who meet your criteria now join without
  approval." or `saved.ADMIN` = "Requests to join now wait for an admin.".
- Failure: a red alert inside the current screen: the API's message (CRITERIA with nothing → 400
  `errors.groups.noCriteria` = "Add at least one industry, job title or skill keyword, or choose another way for members
  to join.") or `failed` = "Your changes could not be saved. Try again.".
- The API stores what it cleans (`cleanJoinRules`, `domain/join-rules.ts:82-100`): known industries only, words trimmed
  and unique, numbers whole within the limits; criteria only for CRITERIA, limits only for ANYONE/CRITERIA. The setting
  never affects an owner's or manager's invitation, which always admits.

---

## 14. Welcome new members (`components/groups/WelcomeNoteDialog.tsx`)

Opened by Manage → Members → "Automatic welcome note" "Set up"/"Edit" and by the setup tip "Add welcome note". Managers
only. `maxWidth="sm"`, 12px corners, full screen on a phone.
- Title 20px/600 `groups.WelcomeNoteDialog.title` = "Welcome new members", close X; body2 grey `body` = "Each new member
  of {name} receives this note when they join."; a multi-line field (5 rows, autofocus, labelled by the title) with
  placeholder `placeholder` = "E.g., Welcome! Introduce yourself and tell us which sites you look after." held to **1,000**
  characters (cut); under it, at the end, a caption "{used}/1,000" (`formatNumber`).
- Footer: when a note exists, a red text pill `remove` = "Remove note" at the start → `PATCH /groups/:slug
  { welcomeNote: '' }` → `removed` = "Welcome note removed."; outlined `cancel` = "Cancel"; contained `save` = "Save",
  disabled while saving, when empty, or when unchanged → `PATCH /groups/:slug { welcomeNote: <trimmed> }` → `saved` =
  "Welcome note saved. New members will receive it when they join.". Failure: a red alert inside, `failed` = "The note
  could not be saved. Try again.".
- Delivery: every new member, however they got in (Join, an approved request, an accepted or managers' invitation), gets
  the bell notice `notifications.groups.welcome` = "Welcome to {group}" with the note as its body, opening the group's
  page (`group-membership.service.ts:313-316`; §18).

---

## 15. "Set your group up for success" (`GroupSetupCard`, `components/groups/GroupRails.tsx:683-851`)

Managers, in the reader's column above the post box. Drawn only while at least one tip is left.
- Card (8px corners, 16px sides, 12px top, 16px bottom). Title row: 20/28 600 `groups.GroupSetup.title` = "Set your
  group up for success"; at the end two grey 14px text buttons `previous` = "Previous" (chevron before) and `next` =
  "Next" (chevron after), each disabled at its end of the row; a hidden live line `page` = "Page {index} of {count}".
- The tips sit in one row that scrolls sideways with snapping, 12px apart; with more than one, each is `100% − 28px` wide
  so the next one's edge shows; a press of Previous/Next moves exactly one tip.
- A tip: a 1px divider border, 8px corners, 16px padding (40px at the end for the X): a 40 × 48 tile tinted primary with
  the tip's icon, a 16/24 600 title, a 14/20 body, then an outlined 32px pill; an X (`dismiss` = "Dismiss") at the top end
  closes the tip for good in this browser (`localStorage['icr.groups.tips.<slug>']`).
- The tips, in order, each only while its condition holds (`:705-714`):

| id | when | title / body | button → |
|---|---|---|---|
| `approval` | join setting is ADMIN | "Save time with automatic member approval" / "Eligible members can join this group without admin approval." | "Set up automatic approval" → §13 |
| `welcome` | no welcome note | "Welcome new members" / "Send new members an automated welcome note when they join." | "Add welcome note" → §14 |
| `cover` | no cover | "Add a cover image" / "A cover image helps people recognise your group at a glance." | "Add a cover image" → Edit group |
| `location` | no location | "Is this group associated with a location?" / "Adding a location helps people nearby find your group." | "Add location" → Edit group |
| `rules` | no rules | "Set the tone with rules" / "Rules tell members what the group is for and how to take part." | "Add rules" → Edit group |
| `industries` | no industries | "Add industries" / "Industries help the right people find your group." | "Add industries" → Edit group |
| `invite` | fewer than 5 members and `canInvite` | "Invite people you know" / "Groups grow fastest when their first members invite people they know." | "Invite" → §12 |
| `post` | no posts yet (while posts load or a search is open it counts as having some) and `canPost` | "Start the conversation" / "Write the first post so new members know what to share." | "Start a post" → the post box |

(keys `groups.GroupSetup.tips.<id>.title|body|action`).

---
## 16. Manage group `/groups/<slug>/manage` (`components/groups/GroupManagePage.tsx`)

### 16.1 Frame, gate and navigation
- Loading: a centred 40px spinner (64px above and below). Not allowed (`!viewer.canManage`) or not found
  (`:247-261`): an `EmptyState` in a 720px column — `groups.GroupManagePage.notAllowedTitle` = "Only the people who run
  this group can manage it" / `notAllowedBody` = "Its owners and managers look after its members, posts and settings." /
  contained pill `backToGroup` = "Go to the group"; or `notFoundTitle` = "This group is not available" / `notFoundBody` =
  "It may have been removed, or the link may be wrong." / `allGroups` = "See all groups" (→ `/groups`).
- **Head band** (white, hairline under it, in the page frame, `:268-289`): the group's title link (a 40px logo and the
  name, 20px/600 **primary**, underline on hover → the group page, `GroupTitleLink`, `GroupRails.tsx:854-868`), a
  hairline, then 16px down `title` = "Manage group" (24px, **regular weight**), then three tabs (44px, 16px/600, no
  capitals; unselected ones in the text colour): `tabs.membership` = "Membership", `tabs.content` = "Content",
  `tabs.analytics` = "Analytics". A tab opens its first section.
- **Body** (24px padding, gap 24): from `md` a **225px section menu** and the content; on a phone the menu sits above the
  content. The menu (`SectionMenu`, `:50-87`) is an outlined card of 40px-min rows, 16px/600 at 20px side padding: the
  open row in **primary** with a **4px primary bar** flush with the card's start edge; hover tint; a primary count badge
  at the end of **Requests** (`waiting.requests`) and **Pending Posts** (`waiting.heldPosts`) when above 0. Rows by tab:
  Membership: `sections.members` = "Members", `admins` = "Admins", `requests` = "Requests", `invited` = "Invited",
  `blocked` = "Blocked"; Content: `pending` = "Pending Posts"; Analytics: `analytics` = "Growth", `engagement` = "Engagement".
- Each section is its own address and history entry (`?tab=`, §1). Notices: the page snackbar (§0).
- The Invite dialog (§12) is mounted here for Invited's buttons (only when `canInvite`).

### 16.2 People rows (`PersonRow`, `components/groups/GroupPeople.tsx:248-338`)
- Row: 20px × 16/24 padding; a round **56px** photo (a link to the member's profile, top-aligned); the name (600, a
  link; underline + primary on hover); then `groups.GroupMemberList.you` = "· You" for the reader or their degree tag
  ("• 1st", "• 2nd", "• 3rd+" from `feed.PersonActions.degree.*`); then, on Members/Admins/Blocked, the **role tag** for
  owners and managers (`RoleBadge`, `GroupRails.tsx:86-104`: 20px tall, 2px corners, grey `action.selected`, 14px
  weight 600 dark, `GROUP_MEMBER_ROLE_LABELS` = "Owner" / "Manager"); under it the person's line (headline, else company;
  one line, cut); on Requests, Invited and Blocked a caption with the date (`when.requests` = "Asked on {date}",
  `when.invited` = "Invited on {date}", `when.blocked` = "Blocked on {date}", date "3 Dec 2026"); on Requests, the
  person's **note** in a grey 8px-rounded box (keeps line breaks). Hairlines between rows, inset 16/24.
- Orders (`prisma-group-catalog.ts:272-291`): Members/Admins by role (owners, managers, members), then the date they
  became members; Requests, Invited, Blocked newest first. Accounts that are closed are left out.
- Actions at the row's end (none on the read-only Members page, §17), all disabled while one runs, **none asks for
  confirmation**:
  - Requests: grey text pill `decline` = "Decline" → `POST …/requests/:userId/decline` → `declined` = "{name}'s request
    was declined." (the person is **not** told and may ask again); outlined pill `approve` = "Approve" → `POST
    …/requests/:userId/approve` → `approved` = "{name} is now a member." (they are told and welcomed).
  - Invited: outlined grey pill `withdraw` = "Withdraw" → `DELETE …/members/:userId` → `invitationWithdrawn` = "The
    invitation to {name} was withdrawn.".
  - Blocked: outlined grey pill `unblock` = "Unblock" → `POST …/members/:userId/unblock` → `unblocked` = "{name} can join again.".
  - Members and Admins (never on the reader's own row): a "…" (`actionsFor` = "Actions for {name}") whose menu holds,
    each only when allowed (`PersonMenu`, `:192-240`):
    - for owners (and staff): `makeRole` = "Make {role}" for each role the person does not hold ("Make Owner", "Make
      Manager", "Make Member") → `PATCH …/members/:userId/role { role }` → `roleChanged` = "{name} is now {role}.";
    - when the reader **outranks** the person (owner > manager > member; staff always): `remove` = "Remove from group" →
      `DELETE …/members/:userId` → `removed` = "{name} was removed from the group."; and a red `block` = "Remove and block"
      → `DELETE …/members/:userId?block=true` → `blocked` = "{name} was removed and cannot rejoin.".
    - The "…" is not drawn when the reader may do none of these.
  - Failures: the API's message or `failed` = "That did not work. Try again.".
- API rules: approve/decline need a manager and a waiting request (404 `errors.groups.noRequest` = "This member has no
  request to join waiting."); removal needs a manager and, for an ACTIVE member, a higher role (403
  `errors.groups.cannotRemove` = "You cannot remove this member."); a request or invitation any manager may clear;
  nobody removes themselves (that is leaving); role changes are owners' (403 `errors.groups.notOwner` = "Only an owner of
  this group can do that.") and the last owner cannot be made a manager or member (409 LAST_OWNER); a role change tells
  the person `notifications.groups.roleChanged`; a removal or block tells nobody (`group-policy.ts:194-223`,
  `group-membership.service.ts:106-231`).

### 16.3 A Membership list (`GroupMemberList`, `GroupPeople.tsx:444-603`)
- Each section's list sits in an outlined 8px card, keyed by section (switching section starts with an empty search
  and no filters). Members also has the **"Automatic welcome note"** card above it, Requests the **"Automatic member
  approval"** card (§16.5).
- **Head row** (16 × 16/24): 20px/600 `titles.<list>` = "Members" / "Admins" / "Requests" / "Invited" / "Blocked",
  followed (once loaded) by 14px grey " • " + `people` = "{count, plural, one {{countText} person} other {{countText}
  people}}"; at the end a **300px search box** (32px tall, 4px corners, a dark 1px border, a search icon), full width on
  a phone, with the placeholder `search.manageMembers` = "Search group members" (Members), `search.admins` = "Search group
  admins", `search.requests` = "Search requests", `search.invited` = "Search invited people", `search.blocked` = "Search
  blocked people"; on Invited (with `canInvite`) an outlined 32px pill `invitePeople` = "Invite people". Search waits
  300 ms; it matches each word (up to 4) in the first or last name.
- **Filters** (Members and Admins only, under a hairline, 12 × 16/24): four chips in the shared order `filters.location`
  = "Locations", `filters.company` = "Current company", `filters.industry` = "Industry", `filters.school` = "School", and,
  when any is set, a grey text pill `reset` = "Reset" that clears all of them.
  - A chip (`FilterChip`, `:89-189`): 32px pill, 16px/600, a dark caret at the end; **outlined** with a grey border when
    unset, **filled green** (`success`) when set, reading `filterChosen` = "{name} ({count})" (the number of values set).
  - It opens a **300px** popover (8px corners) under its start edge: a scrolling list (max 320px tall) of tick boxes
    "Value (count)" — the values the API found among the people of that list, **commonest first, at most 20**
    (`GROUP_LIMITS.facetValuesMax`; industries by label) — or `noValues` = "Nobody in this list has said this yet."; under
    a hairline, a grey text pill `reset` = "Reset" (unticks in the popover) and a contained `showResults` = "Show results"
    (applies and closes). At most **10** values per filter (`filterValuesMax`).
  - Rule (`domain/group-people.ts`, `prisma-group-catalog.ts:60-76`): a person matches every filter that is set and any
    one value within it; location = the city of a **current** role, company = a current role's organisation, industry =
    a current role's industry key, school = any education's institution; case-insensitive; spellings that differ only in
    case or spacing are one value, shown the way most people wrote it.
- Rows as §16.2, then a centred **Show more** text pill while there is a next page (20 a page).
- Loading: a 24px spinner (32px above and below). Search or filters with nothing: grey `noneFound` = "Nobody matches your
  search and filters.". Nothing at all: the card holds only the empty state (§16.6).

### 16.4 Content → Pending Posts (`components/groups/GroupPendingPosts.tsx`)
A column at most **560px** wide.
- **"Review new posts" card** (`ReviewSetting`, `:93-179`): 600 `groups.GroupPendingPosts.reviewTitle` = "Review new posts"
  with a state tag (20px, 2px corners, 14px/600; **solid green with white** `on` = "On", or **grey** `off` = "Off"); body2
  grey `expiry` = "Pending posts expire in {days} days from the posting date." (14); an outlined grey pill `edit` =
  "Edit" → a dialog (`maxWidth="xs"`): title "Review new posts", a hairline, a green **switch** labelled `switchLabel` =
  "Require new posts to be reviewed by managers", body2 grey `switchHint` = "Members' posts wait for an owner or manager
  before the group sees them. A post nobody answers within {days} days is removed."; outlined `back` = "Back" and
  contained `save` = "Save" (enabled only when changed) → `PATCH /groups/:slug { postApproval }` → `turnedOn` = "New posts
  will now be reviewed before the group sees them." / `turnedOff` = "New posts now appear in the group at once.".
  Turning review off does not release posts already waiting.
- **Queue card**: `GET /groups/:slug/held-posts?limit=50`, **oldest first** (by when they were held). Loading: a 26px
  spinner. Empty: the "pending" empty state — `emptyTitle` = "No pending posts", `emptyBody` = "Check back for posts that
  need to be reviewed.", outlined 32px pill `viewFeed` = "View group feed" → the group page.
- A waiting post (16 × 16/24 padding, hairlines between): the author's round **48px** photo (a link), name (body2 600)
  or `someone` = "A member", caption `waitingSince` = "Posted {when}" (`timeAgo`: "3h ago"), then the **whole post**
  (`HeldPostBody`, `:45-90`): its rich text through the site's sanitiser (inline pictures and videos at full width,
  4px corners) or, from an older API, its excerpt; its photos (one at its own shape; two or more in a 2-column grid of
  squares, each with alt `photoAlt` = "Photo {index} of the post"); its poll (a bordered 8px box: a poll icon, the question
  or the title in 14px/600, then each option in a pill outline); its file as an outlined chip with a paper-clip. Under
  it, at the end: grey text pill `decline` = "Decline" → `POST …/held-posts/:threadId/reject` → `declined` = "The post
  was declined and removed. Its author has been told."; outlined `approve` = "Approve" → `POST …/release` → `approved` =
  "The post is now visible to the group.". No confirmation. Both refresh the queue, the counts and the group's posts.
- API (`services/group-work.services.ts:37-78`): managers only; a post past 14 days, removed, scheduled or by a closed
  account is not "waiting" (404 `errors.groups.heldPostNotFound` = "This post is not waiting for review."). Release makes
  the post new (its date becomes now), tells its author `notifications.groups.postReleased` (unless the manager wrote it)
  and the group's members `newPost`; reject removes it and tells its author `postRejected`.

### 16.5 The two setting cards (`SettingCard`, `GroupManagePage.tsx:90-212`)
An outlined 8px card above the list (16px bottom margin, 16 × 16/24 padding): a 16/24 600 title with a state tag (20px,
2px corners, 14px/600: green + white `stateOn` = "On", or grey `stateOff` = "Off"), a body2 grey sentence, and at the end
an outlined 32px pill.
- **Members → "Automatic welcome note"** (`welcomeTitle`): On when the group has a welcome note; body `welcomeBody` =
  "New members receive the note when they join."; button `setUp` = "Set up" (off) / `approvalEdit` = "Edit" (on) → §14.
- **Requests → "Automatic member approval"** (`approvalTitle`): On unless the join setting is ADMIN; body
  `approvalBody.ANYONE` = "People join as soon as they press Join, if they pass the profile limits you set.",
  `approvalBody.CRITERIA` = "People who match your industries, job titles or skills join at once. Everyone else asks to
  join.", `approvalBody.ADMIN` = "Select members who can join this group without admin approval."; after the sentence a
  600 link `learnMore` = "Learn more" that unfolds `approvalMore` = "With automatic approval, people who meet the criteria
  you choose (industries, job titles or skills), or anyone, join at once. Everyone else asks to join, and an admin
  decides."; button "Set up" (off) / "Edit" (on) → §13.

### 16.6 Empty Membership lists (`EmptyList`, `GroupEmptyState`, `GroupPeople.tsx:348-432`)
Centred in the card (24px sides, 48px top and bottom): an illustration **160px wide** (drawn in code on a 160 × 120
canvas, one per list: `components/groups/groupIllustrations.tsx`), a 24/30 600 title (24px below), a 16px grey sentence
at most 320px wide (8px below), and an action 24px below:

| list | title (`noneTitle.*` / other) | sentence (`none.*` / other) | action |
|---|---|---|---|
| Members | "No members to show" | "Members of the group appear here." | outlined grey 32px `learnMore` = "Learn more" → unfolds `explain.members` = "Everyone who has joined the group appears here. Owners and managers can change a member’s role, remove them or block them." |
| Admins | "No admins to show" | "The group's owners and managers appear here." | Learn more → `explain.admins` = "Owners and managers run the group: they decide who joins, review posts and change its settings. Owners can make other members admins." |
| Requests | "No requests to review" | "Nice job! Check back later for new requests to join your group." | outlined 32px `viewGroupPosts` = "View group posts" → the group page |
| Invited, reader may invite | `buildTitle` = "Build your community" | `buildBody` = "Invite people to join the group" | **contained** 32px "Invite people" → §12 |
| Invited, reader may not invite | "No pending invitations" | "People invited to the group appear here until they answer." | Learn more → `explain.invited` = "People who were invited appear here until they accept or decline. You can cancel an invitation from their row." |
| Blocked | "No blocked members" | "Once you block a member from a group, they will be removed from the group and will no longer be able to request to join." | Learn more → `explain.blocked` = "People you block are taken out of the group and cannot find it, join it or be invited until you lift the block." |

(`explain.requests` = "When the group asks for approval, people who press Join wait here until an owner or a manager
approves or declines them. Turn on automatic approval to let people who meet your criteria in at once." exists but is
never shown, because Requests' empty state has no Learn more.) The posts empty state (§7.7) and Pending posts (§16.4)
use the same illustration set (`kind` posts / pending).

### 16.7 Analytics → Growth and Engagement (`components/groups/GroupAnalytics.tsx`)
`GET /groups/:slug/analytics?days=15|30|90&tz=<device zone>`, managers only (403 otherwise). The API counts in the
reader's zone (India's when unknown) every calendar day of the period, oldest first, quiet days included
(`domain/group-activity.ts`): **Active members** = members who posted, commented, reacted or opened a group post (once a
day per line, once in the total); **New members** = joined in the period and still in; **Posts** = posts that reached the
group (a reviewed post on the day it was let through); **Post views** = a member seeing a post on the timeline or opening
it, once per member and post, on the latest such day.
- **Range button** (text, 16px/600 grey, a caret at the end; aria `dateRange` = "Date range: {range}"): the period's first
  and last day ("1 Dec 2026 - 15 Dec 2026"), or `range` = "Last {days} days" before the answer; tooltip `zone` = "Days are
  counted in your time zone ({zone})." with the zone's long name ("India Standard Time"). Its menu (`period` = "Period"):
  "Last 15 days", "Last 30 days", "Last 90 days", a primary tick on the chosen one. Default 15.
- **Figures card**: two bordered tiles side by side (8px corners, 16 × 12 padding): the number 24px/600 ("–" while
  loading) over the label body2 grey and a 16px "?" with the help as its tooltip:
  Growth = `figures.newMembers` "New members" (`help.newMembers` = "People who joined in this period and are still
  members.") and `figures.activeMembers` "Active members" (`help.activeMembers` = "Members who posted, commented, reacted
  or opened one of the group's posts. Each member counts once."); Engagement = `figures.posts` "Posts" (`help.posts` =
  "Posts that reached the group. A reviewed post counts on the day it was approved.") and `figures.postViews` "Post views"
  (`help.postViews` = "Times the group's posts were seen on the timeline or opened, counting each member once per post.").
- **Details chart card** (20px top/bottom, 16/24 sides): 20px/600 `growthTitle` = "Growth details" (`growthHelp` = "New
  members joining, and members taking part, day by day.") or `engagementTitle` = "Engagement details" (`engagementHelp` =
  "Posts written in the group and how often they were seen, day by day.") with a "?" tooltip; a 280px line chart (no
  toolbar, no zoom, straight lines 2px, a 3px marker per day, the y axis from 0 with whole numbers, at most 6 x labels
  such as "9 Dec" — `en-IN` puts the day first, although the code comment says "Nov 9"); lines: New members **blue `#378fe9` solid**, Active members **olive `#7a8b19` dashed (5)**, Posts **green
  `#5f9b41`**, Post views **orange `#e06847`**; under it one tick box per line (green when ticked, an 18px line sample in
  its colour and dash) that shows or hides it. Every value zero → in place of the chart `noData` = "No data available"
  (16/600) / `noDataBody` = "Nothing happened in the group in these days." and no legend; every line unticked →
  `nothingShown` = "Tick a line below to show it.".
- **Member demographics** (Growth only, `:185-262`): 20px/600 `demographicsTitle` = "Member demographics" with a "?"
  (`demographicsHelp` = "Where the group's members are, where they work, their industry and their school, from their
  profiles. Each member counts once."); a text button with a caret (aria `demographicsBy` = "Show members by: {facet}")
  choosing `demographicsJobTitle` = "Job title" (the default; left out when the API sends no titles) or the four filter
  names; then the top **10** values, each a body2 line "value" with, at the end, `demographicsCount` = "{count, plural,
  one {{countText} member} other {{countText} members}} · {share}" ("12 members · 8%", share of `memberCount`, rounded)
  and a 6px rounded primary bar of that share. None: `demographicsNone` = "Members have not said this on their profiles
  yet.". Data: `GET …/members/facets?status=ACTIVE` (job titles in `title`; counted over the newest 5,000 members).
- Errors: `failed` = "The analytics could not be loaded. Try again." centred under the figures; while loading, a 40px spinner.

---

## 17. The members page `/groups/<slug>/members` (`GroupMembersPage`, `GroupManagePage.tsx:341-377`)

LinkedIn's "N members" page, reached from "Show all" under the members card, the head's member count (members) and
`?tab=members`. Read-only for everyone, managers included (they act in Manage).
- Gate: not a member → `EmptyState` `groups.GroupMembersPage.notAllowedTitle` = "Only members can see who is in this group" /
  `notAllowedBody` = "Join the group to see its members." / `backToGroup` = "Go to the group"; missing → "This group is not
  available" / "It may have been removed, or the link may be wrong." / "See all groups". The API refuses non-members with
  403 `errors.groups.membersPrivate` = "Only members can see who is in this group." (`code: GROUP.MEMBERS_PRIVATE`).
- One outlined card at most **805px** wide (square on a phone; page side padding 0 on a phone and 24px from `sm`;
  16px top, 24px from `md`):
  a back link (16px/600 grey, a 20px back arrow) reading the group's name → the group page; under it the heading
  `groups.GroupMemberList.membersHeading` = "{count, plural, one {{countText} member} other {{countText} members}}" (24/30,
  regular weight; the list's total once loaded, the group's count before) and a **200px** search (14px, 32px tall)
  `search.members` = "Search members"; then the rows (§16.2 without any action) and "Show more".
- **No filters** on this page: the Locations / Current company / Industry / School chips exist only on Manage's Members
  and Admins lists (`filterable && !page`, `GroupPeople.tsx:553`).
- An empty list cannot happen for a member (they are in it); a search with no match shows "Nobody matches your search
  and filters.".

---
## 18. Group notifications: who is told, what it says, which page it opens

All ten go through the bell (`adapters/group-outside.adapters.ts:16-146`), never to the person whose action they
report, and a failed one is only logged. Titles are `notifications.groups.<key>.title` (`{actor}` is the actor's name,
filled by the bell; `{group}` the group's name). The page each opens comes from the target kind
(`backend/src/modules/notifications/notification-targets.ts:199-206, 403-410`). All are type `group_*`, so all sit
under the member's **Community** notification preference (`packages/shared/src/notification-preferences.ts:53-58`).

| key (type) | English | body | sent to | when | opens |
|---|---|---|---|---|---|
| `joinRequested` (`group_join_request`) | "{actor} asked to join {group}" | – | every owner and manager | a Join that became a request (including accepting an ordinary member's invitation) | `group.manage` `tab=requests` → `/groups/<slug>/manage?tab=requests` |
| `admitted` (`group_join_decision`) | "You are now a member of {group}" | – | the person | a manager approved the request, or a manager invited someone who had asked | `group` → `/groups/<slug>` |
| `invited` (`group_invited`) | "{actor} invited you to join {group}" | – | the invitee | a new invitation (re-inviting tells nobody) | `groups` `tab=invitations` → `/groups?tab=invitations` |
| `invitationAccepted` (`group_invitation_accepted`) | "{actor} joined {group} at your invitation" | – | the inviter | the invitee's Accept **joined** them | `group.members` → `/groups/<slug>/members` |
| `postHeld` (`group_post_held`) | "{actor} posted in {group}. The post is waiting for your review" | – | every owner and manager | an ordinary member posted in a group that reviews posts | `group.manage` `tab=pending` → `/groups/<slug>/manage?tab=pending` |
| `postReleased` (`group_post_released`) | "Your post in {group} is now visible to the group" | the post's title | the author (unless they released it) | a manager approved it | `forum.thread` → `/community/<slug>` |
| `postRejected` (`group_post_rejected`) | "Your post in {group} was not approved by its managers" | – | the author | a manager declined it | `group` → `/groups/<slug>` |
| `roleChanged` (`group_role_changed`) | "Your role in {group} is now {role}" ({role} = "Owner", "Manager" or "Member" in the reader's language) | – | the person | an owner changed their role to a different one | `group` → `/groups/<slug>` |
| `welcome` (`group_welcome`) | "Welcome to {group}" | the welcome note, as the managers wrote it | the new member | any way in, while the group has a note | `group` → `/groups/<slug>` |
| `newPost` (`group_new_post`) | "{actor} posted in {group}" | the post's title | ACTIVE members whose **bell is on**, the 200 most recently joined | a post that is visible at once, or a held post when released | `forum.thread` → `/community/<slug>` |

- Silent by design: a declined request ("The person is not told, and may ask again", `group-membership.service.ts:118`),
  a removal, a block, an unblock, a withdrawn invitation, leaving, ignoring or declining an invitation, deleting the
  group, changing settings, pinning.
- The notification's record id is the group's slug (`targetRef`, `notification-targets.ts:561-563`), or the thread id for
  the two post notices. The website's group pages do **not** call `useMarkSeen`, so opening a group does not mark its
  notices read; only opening the notice itself does.
- Older notices may carry `/groups/<slug>?tab=manage` or `?tab=members`; the group page forwards them (§1).

---

## 19. Ways into groups from the rest of the site

- **Header bar → Discover** (`lib/nav.ts:270-280`): a "Groups" row with the caption "Public and private groups of
  members" → `/groups` (asks a visitor to sign in first). Console menu item `groups` = "Groups" → `/groups` (`lib/nav.ts:538`).
- **Home page left rail** (`components/home-feed/LeftRail.tsx:104-105`): a "Groups" shortcut → `/groups`.
- **My Network overview** (`components/network/ManageNetworkCard.tsx:173`): a row `community.ManageNetworkCard.groups` =
  "Groups" with the member's group count (`NetworkSummaryDto.groups`) → `/groups`.
- **Timeline**: "Groups you may like" after the 7th post (§6.1), and every group post's "in <group>" link (§10.2).
- **Header search** (`components/header/searchSections.ts:30-46`, `HeaderSearch.tsx:291-396, 617-622`): on `/groups`
  and any `/groups/*` page the search is the groups search — placeholder `header.HeaderSearch.placeholders.groups` =
  "Search groups"; Enter (or the first row) opens `/groups?tab=discover&q=<words>`. On any other page, once something is
  typed, the panel lists a search for each other section, including "<words>" tagged `header.HeaderSearch.tags.groups` =
  "Groups". A groups search is kept in the recent searches (5, in this browser). Group pages are **not** recorded as
  recently viewed (`lib/recentViews.ts:10`: company, member, mentor, course only).
- **Notifications** (§18) and shared links (`/groups/<slug>?utm_source=share_via&utm_medium=copy_link&utm_content=group`).

---

## 20. Limits the user meets, and the API's refusals

### 20.1 Numbers (`GROUP_LIMITS`, `packages/shared/src/groups.ts:60-109`; `GROUP_JOIN_LIMITS`, `group-join.ts:21-35`)

| what | limit | where the user meets it |
|---|---|---|
| group name | 3 to 100 characters | form count and "Use at least 3 characters."; API `validation.groups.nameTooShort` = "Give the group a name of at least {min} characters." / `nameTooLong` = "Keep the group's name to {max} characters or fewer." |
| description | required, ≤ 2,000 | form count and "Say what the group is for." |
| rules | ≤ 4,000 | form count |
| topics | ≤ 5, each ≤ 40 characters, lower case | form error "Choose up to 5 topics." |
| industries (group) | ≤ 3 | "Industry (up to 3)"; the Add pill disappears at 3; API `tooManyIndustries` = "Choose up to {max} industries." |
| location | ≤ 120 | cut while typing |
| pictures | own uploads only (`/uploads/<file>`, `groups.dto.ts:39`); cover ≤ 1776px wide, logo ≤ 1024px | API `validation.groups.ownUpload` = "Upload the picture here instead of linking to one." |
| request note | ≤ 300 | "{used} of {max} characters" |
| welcome note | ≤ 1,000 | "n/1,000" |
| groups joined | ≤ **100** (LinkedIn's ceiling) | 409 "You belong to 100 groups, the most allowed. Leave one to join another." on Join, Accept and Create |
| groups owned | ≤ **30** | 409 "You own 30 groups, the most allowed." on Create |
| requests waiting | no limit (owner, 30 Nov 2026; LinkedIn allows 20) | – |
| invitations | ≤ **100** per inviter per group per 24 h (staff exempt); ≤ **50** ticked at once | 409 "You have sent 100 invitations for this group today. You can send more tomorrow."; "You can invite up to 50 people at a time." |
| held post | removed after **14** days unanswered | "Pending posts expire in 14 days from the posting date."; the form and About sentences |
| new-post notices | the **200** most recently joined members with the bell on | – |
| suggestions | ≤ 12 per request | – |
| people filters | ≤ 20 values offered (commonest), ≤ 10 set per filter; counted over the newest 5,000 members | the filter popover |
| join criteria | industries ≤ 10; job titles ≤ 20 (≤ 100 chars); skills ≤ 20 (≤ 60 chars); min connections 0–500 (form starts at 10); max groups 0–100 (form starts at 20) | Join approval dialog |
| Active Group badge | 5 posts and 3 people in 30 days | the badge dialog |
| glance | joins in the last 7 days; ≤ 3 highlights; a value shared by ≥ 2 | the outsider's Activity and Member highlights |
| analytics | 15, 30 or 90 days | the range menu |
| pages | directory 12; people 20; posts 10; held posts 50 (no more); my groups 100; invitations 100; admins on the page 6; connections named 3; rail faces 5 | – |

### 20.2 Refusals (`backend/src/modules/groups/group-errors.ts:11-58`; every body has `code: "GROUP.<REFUSAL>"`)

| code | HTTP | English (`errors.groups.*`) | the website meets it when |
|---|---|---|---|
| `NOT_FOUND` (also BLOCKED) | 404 | "Group not found" | opening a removed group or one that blocked the reader (page shows "This group is not available") |
| `NOT_MEMBER` | 403 | "Only members of this group can do that. Join the group first." | posting, inviting, the bell, leaving without a row |
| `NOT_MANAGER` | 403 | "Only this group's owners and managers can do that." | settings, requests, held posts, analytics, pins |
| `NOT_OWNER` | 403 | "Only an owner of this group can do that." | role changes, delete |
| `ALREADY_MEMBER` | 409 | "Already a member of this group." | Join / invite someone already in |
| `ALREADY_REQUESTED` | 409 | "You have already asked to join this group. Its managers will answer." | Join twice |
| `JOINED_LIMIT` | 409 | "You belong to {limit} groups, the most allowed. Leave one to join another." | Join, Accept, Create |
| `OWNED_LIMIT` | 409 | "You own {limit} groups, the most allowed." | Create |
| `LAST_OWNER` | 409 | "This group would be left with no owner. Make another member an owner first, or delete the group." | the last owner leaves or is made a manager/member |
| `INVITES_OFF` | 403 | "Only this group's managers can invite people." | a member invites while member invites are off |
| `CANNOT_INVITE` | 400 | "This member cannot be invited." | inviting a closed or private profile, oneself, or (as a member) a blocked person |
| `CANNOT_REMOVE` | 403 | "You cannot remove this member." | removing an equal or higher role, or oneself |
| `NO_REQUEST` | 404 | "This member has no request to join waiting." | approving/declining a request already answered |
| `TYPE_FIXED` | 409 | "A group's type cannot be changed once it is created." | an edit that sends another visibility |
| `INVITE_LIMIT` | 409 | "You have sent {limit} invitations for this group today. You can send more tomorrow." | the 101st invitation in a day |
| `NO_CRITERIA` | 400 | "Add at least one industry, job title or skill keyword, or choose another way for members to join." | CRITERIA with nothing to match |
| `MEMBERS_PRIVATE` | 403 | "Only members can see who is in this group." | a non-member asks for the member lists |
| (no code) | 404 | `heldPostNotFound` = "This post is not waiting for review." | a held post already answered or expired |
| (no code) | 404 | `postNotFound` = "This post is not in this group." | pinning a post that is not up in the group |
| (no code) | 400 | `descriptionRequired` = "Say what the group is for." | create or edit with a blank description |

`NOT_CONNECTED` and `NO_INVITATION` are defined but no rule raises them today (anyone with a public profile may be
invited since 24 Nov 2026). The website shows each refusal's `message` as the red notice or the form's alert.

---
## 21. Website gaps and quirks the app should not copy blindly

1. **Repost on a private group's posts.** The group's action row offers Repost whenever the audience is not followers-
   or connections-only (`PostActions.tsx:184`), but the API reposts only posts anyone may read
   (`forum-threads.service.ts:1499-1509`): "Repost instantly" fails and "Repost with your thoughts" posts the words
   without the original (the timeline doc's §16.1). App rule: no Repost when `thread.group?.private`.
2. **Two rows, one dialog.** A member's "…" on the group page lists both "Manage notifications" and "Update your
   settings", which open the same "Your settings for this group" dialog (`GroupPage.tsx:233-234`,
   `GroupActionsMenu.tsx:144-167`). The app needs one row.
3. **Silent joins.** Join, Accept, Leave and Withdraw from the group page's suggestions rail and from the timeline's
   "Groups you may like" show no message, success or failure (`GroupRails.tsx:623`, `TimelinePage.tsx:264` pass no
   `onDone`; the rail passes no `onError` either). The app should say what happened ("You have joined {name}." /
   "Your request to join {name} has been sent to its managers.") and show failures.
4. **Invite failures overwrite each other.** Invitations go out one by one; each failure replaces the previous red
   notice, so only the last is seen, and when at least one invitation went out the green "Invitations sent to # people."
   then replaces even that one. The dialog closes even when every invitation failed (`InviteToGroupDialog.tsx:234-248`).
   The app should gather the failures, name them together, and keep the dialog open when none went out.
5. **No confirmation on drastic manager actions.** Remove from group, Remove and block, role changes, Decline (requests
   and pending posts), Withdraw invitation and Unblock act on one press (`GroupPeople.tsx:206-213, 314-333`,
   `GroupPendingPosts.tsx:234-251`). At least "Remove and block" deserves a confirmation in the app (follow the LinkedIn
   Android spec for the wording).
6. **A member's invitation can swallow a request.** An ordinary member who ticks someone marked "Asked to join" turns
   their REQUESTED row into an INVITED one (`decideInvite` returns INVITE for a non-manager, `group-policy.ts:186-189`;
   `group-membership.service.ts:146-150`): the request (and its note) leaves the managers' queue until the person
   accepts, when it becomes a request again. The app may simply not offer "Asked to join" people to non-managers.
7. **Edit sends every field.** `PATCH /groups/:slug` carries all fields, changed or not (`GroupFormDialog.tsx:285-319`),
   so two managers editing at once overwrite each other's untouched fields. The API takes a partial body; the app
   should send only what changed.
8. **Paging gaps.** Held posts load only the first 50 (`api.ts:262-268`) and "my groups" only the first 100
   (`api.ts:103-109`), with no way to see more; requests to join are uncapped, so a member can have more than 100 rows.
   The API pages both (`page`, `limit` ≤ 100): the app should page them.
9. **Recent groups.** The left rail's Recent list is read before the visit is recorded (`recentGroups.ts:28-44`), so
   the group being viewed appears only on a later visit, despite its comment ("this one first").
10. **Members page.** It has no filters (only Manage's Members and Admins lists do, `GroupPeople.tsx:553`), and its
    heading counts the search matches while searching ("3 members"), not the group (`GroupPeople.tsx:526-528`).
11. **"Clear search" on the no-match card** empties the words but leaves the search field open (`GroupPage.tsx:568`
    calls `onQuery('')` only).
12. **Post search is not the directory's search.** The group's post search matches the whole typed string in the title or
    body, or an exact tag (`forum-threads.service.ts:216-227`); the directory needs every word somewhere in the name or
    description (`domain/group-search.ts`). The app should send the words as the website does and not promise more.
13. **Last owner.** "Leave this group" is offered to the last owner; the API refuses with LAST_OWNER. The app can show
    the reason up front (it knows the reader is an owner; the owner count is not in `GroupDto`, so rely on the refusal).
14. **Notices are not marked seen** by opening a group or its Manage page (no `useMarkSeen` in `components/groups`);
    only opening the notice reads it.
15. **The glance is drawn only for outsiders of a private group.** The API answers any signed-in reader
    (`groups.service.ts:160-168`); members see Member highlights from the facets route instead, and public-group
    outsiders see neither Activity nor highlights. Follow LinkedIn's Android layout here rather than the website's.
16. **Desktop furniture.** The left rail (reader's card, Recent, Groups, Events, Discover more), the sticky title bar, the
    Previous/Next arrows of the setup card and the right-rail Analytics card exist because the website is three columns
    wide. On a phone the website hides the left rail, so its managers reach Manage only through the "…" (`manageOnlyNarrow`).
    The app should give managers a visible way to Manage (and the waiting counts) on the group screen itself.
17. **Dates and numbers.** Invitations and pending posts use `timeAgo` ("3d ago"); post cards use LinkedIn's short ages.
    English numbers use Indian grouping ("1,00,000"). Use the app's existing formatters consistently.
18. **Unused data.** `GroupDto.owner` is sent but never drawn; `GroupCard`'s `note` line is never passed;
    `explain.requests` is never shown; `NOT_CONNECTED` and `NO_INVITATION` are never raised.
19. **A public group may still ask.** Managers can set a PUBLIC group to ADMIN or CRITERIA: its posts stay open to all,
    but Join opens "Ask to join" (ADMIN) or may end as a request (CRITERIA). The website's invite note does not cover an
    ANYONE group with profile limits, where a member's invitee may also end up asking.

---

## 22. Checklist

| behaviour | website file:line | API | must the app do it? |
|---|---|---|---|
| `/groups`: invitations card, Your groups / Requested tabs, Create group; a visitor sees only the search | GroupsPage.tsx:225-380 | GET /groups/invitations; GET /groups/mine | yes — LinkedIn's Groups screen |
| Invitation row: who invited, members · age, needs-approval line, Ignore / Accept with notices | GroupsPage.tsx:151-213 | POST /groups/:slug/leave; POST /groups/:slug/join | yes |
| My group row: 56px logo, name, Owner/Manager tag, member count; "…" Copy link / Update your settings / Leave (confirm) | GroupsPage.tsx:82-149; GroupActionsMenu.tsx:33-193 | POST …/leave; PUT …/notifications | yes |
| Requested row: Withdraw with "Withdraw your request?" | GroupsPage.tsx:115-143; GroupJoinButton.tsx:32-62 | POST …/leave | yes |
| Empty tabs: "You haven't joined any groups yet" / "You have no pending requests" | GroupsPage.tsx:66-75, 368, 377 | – | yes |
| Search groups: 300 ms settle, words in the address, "N groups found", results, Show more (12) | GroupsPage.tsx:382-451 | GET /groups?search&page&limit=12 | yes (infinite scroll is fine) |
| Searched words in bold in results | GroupCard.tsx:29-56, 143, 157 | – | optional (LinkedIn's results do it) |
| `/groups` rail: "Groups you might be interested in" + footer links | GroupsPage.tsx:286-291; GroupsYouMayLike.tsx:46-102 | GET /groups/suggestions?limit | optional (a desktop rail; the app may list suggestions under the lists) |
| GroupCard full and compact forms | GroupCard.tsx:64-176 | – | yes |
| Join button: Join, Ask to join (ADMIN), Requested, Accept/Decline, Joined; head / result / rail looks | GroupJoinButton.tsx:77-170 | POST …/join; POST …/leave | yes |
| Ask to join dialog with a 300-character note | GroupJoinButton.tsx:172-195 | POST …/join { note } | yes |
| Leave confirm (public and private sentences, red "Leave group") | GroupJoinButton.tsx:197-217; GroupActionsMenu.tsx:81-93 | POST …/leave | yes |
| Decline an invitation without confirmation | GroupJoinButton.tsx:156-165 | POST …/leave | yes |
| "Sign in to join" for a visitor | GroupJoinButton.tsx:103-109 | – | optional (only if the app shows groups before sign-in) |
| Timeline "Groups you may like" after the 7th post | TimelinePage.tsx:264; GroupsYouMayLike.tsx:46-75 | GET /groups/suggestions?limit=3 | yes (already built; add the join notices, §21.3) |
| Suggestion reasons (connections / topic / popular) | GroupCard.tsx:15-27 | `reason` | yes |
| Group page load, 404 / blocked state, forget Recent | GroupPage.tsx:653-657, 690-705 | GET /groups/:slug | yes |
| `?tab=about`, `?tab=manage`, `?tab=members` deep links | GroupPage.tsx:659-672 | – | yes (links and older notices carry them) |
| Head: 4:1 banner with LinkedIn's default, framed logo | GroupPage.tsx:205-209; groupVisuals.tsx:18-45, 76-105 | `coverUrl`, `logoUrl` | yes |
| Head icons: About "i" (readers only), Share, Bell (members), Edit (managers), "…" | GroupPage.tsx:210-238 | – | yes |
| Name, kind line ("Public group" / "Private Listed" / "Private Unlisted") opening About, "· N members" link | GroupPage.tsx:191, 242-275 | – | yes |
| Active Group tag + "?" dialog; "Earn an Active Group badge" for managers | ActiveBadge.tsx:14-142 | `activity` | yes |
| Outsider count line, Join / Invite row, waiting line for requested / invited | GroupPage.tsx:279-304 | – | yes |
| Slim title bar after the head scrolls away | GroupPage.tsx:317-357, 674-684 | – | optional (the app bar can collapse to name + Join, as LinkedIn Android does) |
| Dark "Never miss a post" hint under a muted bell | GroupPage.tsx:127-168 | – | optional |
| Post box: "Start a public post" / "Start a post in this group", Video, Photo, Poll, review caption | GroupPage.tsx:360-408 | – | yes |
| "Your comments matter to group members" tip | GroupPage.tsx:411-433 | – | optional |
| Sorts All / Recommended (chosen chip dark green) | GroupPage.tsx:90-93, 524-546 | GET /forum/threads?groupSlug&sort=newest or top | yes |
| Search a group's posts (magnifier, 300 ms, clear) | GroupPage.tsx:440-490, 646-651 | …&search= | yes |
| Feed: posts, Show more, empty ("No posts to show"), no-match card | GroupPage.tsx:552-613 | GET /forum/threads?groupSlug&page&limit=10 | yes |
| Pinned post first with "Pinned by admin" strip | ThreadCard.tsx:339-352; forum-threads.service.ts:234-240 | `groupPinned` | yes |
| "Pin this post" strip on the first post; Pin / Unpin in the post's "…" | ThreadCard.tsx:354-389, 818-830; GroupPage.tsx:522, 592-605 | POST / DELETE /groups/:slug/posts/:threadId/pin | yes |
| "★ Admin", lock / globe icon, "Waiting for the group’s managers" in a group's list | ThreadCard.tsx:295, 495-520; PostExtras.tsx:66-71 | `authorIsAdmin`, `group.private`, `heldForGroup` | yes |
| Group form of the action row (counts line + four labelled columns) | PostActions.tsx:137-140, 261-336 | – | optional (match LinkedIn Android's group post cards) |
| No Repost on a private group's post | (missing on the website: PostActions.tsx:184) | `repostable` → PUBLIC_POST | yes (§21.1) |
| Group post on the timeline: "in <group>" link | PostExtras.tsx:51-80 | `group` on the card | yes |
| Post box fixed to the group: logo on the photo, "Post to <group>", comments pill only, its placeholder, draft per group | PostComposer.tsx:280-286, 588-672; PostSettingsPills.tsx:154-158; PostDialog.tsx:23-32, 91, 176 | POST /forum/threads { groupId } | yes |
| After posting: "Posted to the group." / "Your post is waiting for the group's managers…" + refresh | GroupPage.tsx:803-813 | `heldForGroup` | yes |
| Timeline post box: "Post to → Group ›" with My groups / chapters / councils, private hint | PostSettingsPills.tsx:133-150, 233-262 | GET /forum/groups/mine | yes |
| Outsider of a private group: About, Activity, connections, Member highlights, Admins | GroupPage.tsx:742-750; GroupRails.tsx:378-431, 505-607 | GET /groups/:slug/glance | yes |
| Managers' waiting counts, Manage group, Edit group (left-rail card) | GroupRails.tsx:159-217 | `waiting` | yes (as a strip or menu rows on the group screen; the rail is desktop-only) |
| Left-rail lists: Recent, Groups, Events, Discover more | GroupRails.tsx:224-293; recentGroups.ts:10-53 | GET /groups/mine; RSVPs | no (a desktop side rail; LinkedIn Android has no such column) |
| Connections and About cards for non-members of a public group | GroupRails.tsx:617-631 | `connections` | yes (as sections under the head) |
| Members card: count, faces, Invite people, Show all | GroupRails.tsx:632-657 | GET /groups/:slug/members?status=ACTIVE&limit=6 | yes |
| Analytics card (last 15 days) | GroupRails.tsx:299-325 | GET …/analytics?days=15&tz | optional (Manage → Analytics shows the same) |
| Admins card ("• You", degree, role tag, headline · company) | GroupRails.tsx:433-477, 592-607 | `admins` | yes |
| Member highlights for members | GroupRails.tsx:341-368 | GET …/members/facets?status=ACTIVE | optional |
| Suggestions on a group's page (excluding it) | GroupRails.tsx:617-668 | GET /groups/suggestions | optional |
| Share: Repost to timeline, Send in a message, Copy link (visitor / unlisted: Copy link only) | GroupShareMenu.tsx:40-140 | POST /forum/threads; messaging | yes |
| Copy link with `utm_source=share_via&utm_medium=copy_link&utm_content=group` | GroupShareMenu.tsx:58-66; lib/shareLink.ts | – | yes |
| Bell menu (All new posts / Off) and "Your settings for this group" | GroupBell.tsx:42-150 | PUT /groups/:slug/notifications | yes |
| "…" rows by state (Manage group, notifications, Copy link, Leave, Withdraw request) | GroupActionsMenu.tsx:117-192; GroupPage.tsx:227-237 | – | yes (one notifications row, §21.2) |
| About dialog (description, topics, rules, details, admins) | GroupAboutDialog.tsx:19-105 | – | yes |
| "Set your group up for success" tips (8, dismissible per group) | GroupRails.tsx:683-851; recentGroups.ts:55-81 | – | yes (managers) |
| Create / Edit group: every field, counts, validation, type fixed after create | GroupFormDialog.tsx:231-536 | POST /groups; PATCH /groups/:slug | yes |
| Discoverability (private only) and the two permissions (post review on by default) | GroupFormDialog.tsx:494-525 | – | yes |
| Topics field | GroupFormDialog.tsx:527-535 | – | yes (feeds suggestions and About) |
| Cover and logo: pencil, bin, picture editor (crop, turn, mirror, zoom, straighten) | GroupFormDialog.tsx:342-377; ImageEditorDialog.tsx:152-699 | POST /uploads?purpose=group-cover or group-logo | yes |
| Picture editor filters and adjustments | ImageEditorDialog.tsx:519-584; imageEdit.ts:238-305 | – | optional |
| Delete this group (owner) with confirmation | GroupFormDialog.tsx:538-584 | DELETE /groups/:slug | yes |
| Invite dialog: name search, connections first with "1st", standings, infinite list | InviteToGroupDialog.tsx:59-127, 200-352 | GET …/invite-candidates | yes |
| Invite filters (Locations, Current company, School, Industry) | InviteToGroupDialog.tsx:130-190 | GET …/invite-candidates/facets | optional |
| Selection panel, 50 at a time, approval note, notices | InviteToGroupDialog.tsx:226-291, 364-373 | POST …/invitations | yes (gather failures, §21.4) |
| Join approval: choose, criteria, anyone, profile limits | JoinApprovalDialog.tsx:273-518 | PUT …/join-rules; GET /job-titles | yes |
| Welcome note dialog | WelcomeNoteDialog.tsx:18-115 | PATCH /groups/:slug { welcomeNote } | yes |
| Manage: gate, head, Membership / Content / Analytics tabs, section menu with counts | GroupManagePage.tsx:50-87, 223-322 | GET /groups/:slug | yes |
| Membership lists: title + "• N people", search, rows, Show more | GroupPeople.tsx:248-338, 444-603 | GET …/members?status=ACTIVE, REQUESTED, INVITED or BLOCKED [&admins=true] | yes |
| Filters on Members and Admins | GroupPeople.tsx:89-189, 553-573 | …&location[]=…; GET …/members/facets | yes (LinkedIn's Manage lists have them) |
| Requests: note, Approve / Decline | GroupPeople.tsx:302-323 | POST …/requests/:userId/approve or …/decline | yes |
| Invited: Withdraw; Blocked: Unblock | GroupPeople.tsx:324-333 | DELETE …/members/:userId; POST …/unblock | yes |
| Person "…": Make Owner / Manager / Member, Remove, Remove and block | GroupPeople.tsx:192-240 | PATCH …/role; DELETE …/members/:userId[?block=true] | yes (with a confirmation, §21.5) |
| Empty Membership lists (titles, sentences, Learn more, Invite) | GroupPeople.tsx:348-432; groupIllustrations.tsx | – | yes (words); the illustrations optional |
| Setting cards: Automatic welcome note, Automatic member approval | GroupManagePage.tsx:90-212 | – | yes |
| Pending posts: "Review new posts" switch, the whole waiting post, Approve / Decline | GroupPendingPosts.tsx:45-260 | GET …/held-posts; POST …/release or …/reject; PATCH { postApproval } | yes (page past 50, §21.8) |
| Analytics: range menu, figures with help, Growth / Engagement charts | GroupAnalytics.tsx:45-171, 274-323 | GET …/analytics?days&tz | yes for the figures and range; the line chart optional |
| Member demographics (job title, location, company, industry, school) | GroupAnalytics.tsx:185-262 | GET …/members/facets | optional |
| Members page: back link, "N members", search, read-only rows | GroupManagePage.tsx:341-377 | GET …/members | yes |
| Group notices open native screens (manage requests / pending, invitations, members, group, post) | notification-targets.ts:199-206, 403-410; group-outside.adapters.ts:23-133 | – | yes (the app maps no group kind today) |
| Groups in the header search and entry points (Discover, Home, My Network) | searchSections.ts:30-46; nav.ts:270-280; LeftRail.tsx:104-105; ManageNetworkCard.tsx:173 | GET /groups?search | yes (a Groups section in the app's search and a way in from the drawer / My Network) |
| Dismissed tips and bell hint remembered per group on the device | recentGroups.ts:55-81 | – | yes |
