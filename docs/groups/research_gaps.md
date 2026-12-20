# Groups research: gaps, contradictions and checks

Status: complete, 3 Dec 2026.

This document checks the five research documents for the Groups feature against each other and against their sources.
It does not rewrite them.

| Short name | File |
|---|---|
| **API** | `docs/groups/api_contract.md` (the portal's groups API as the app will call it) |
| **WEB** | `docs/groups/web_behaviour.md` (what the website's group screens do) |
| **MAP** | `docs/groups/app_map.md` (the Flutter app's code that Groups reuses or hooks into) |
| **LI-OUT** | `docs/groups/linkedin_groups_spec.md` (LinkedIn Android 4.1.1276, outsider view, captures `g*`) |
| **LI-MEM** | `docs/groups/linkedin_groups_member_spec.md` (LinkedIn Android 4.1.1276, member view, captures `m*`) |

Citations: a document as `API §6.1` or `API:664` (line). Portal code is relative to `E:/ICR/irc-portal`, except that a
backend path starting with a module's folder (`groups/…`, `forum/…`, `uploads/…`, `notifications/…`, `messaging/…`)
is under `backend/src/modules/`. App code is relative to `E:/ICR/icr-mobile`. Captures are named by file (`g05-…`,
`m03-…`) in the session scratchpad's `li/groups/` folder and are never copied into the repo. Privacy: no person,
headline, post wording or LinkedIn group name from the captures is written here.

Sections:

1. Contradictions between the documents
2. Behaviours on one side only (website/API without LinkedIn, LinkedIn without website/API)
3. What a builder would still have to look up
4. Claims checked against the sources (sample of the costly ones)
5. Open questions, each with a recommended answer

## 1. Contradictions between the documents

Each item gives what each document says, what the source says, and which to follow. Items 1-5 change code a builder
would write; 6-9 change words or layout; 10-13 are housekeeping.

1. **Is `group.logoUrl` sent on a post card?** API says never (API:287, API:586). MAP says the portal declares it
   "where the sender has it" and "the parser reads it" (MAP:81-82), and tells builders to "fix the stale `logo`
   comment" (MAP:967). Source: the card's include selects only `memberGroup: { id, name, slug, visibility }`
   (`forum/forum.mappers.ts:79-86`) and `groupOf` spreads exactly that (same file, 237-245); `GET /forum/groups/mine`
   builds `{ id, name, slug, private }` (`groups/services/group-work.services.ts:199-205`).
   **API is right.** The app's comment "Declared by the API but not sent yet" (`lib/features/feed/feed_models.dart:576`)
   is correct and must stay. A group's logo (post-box badge, a post page's group row) comes from `GET /groups/:slug`,
   as the website does (API §4.1).
2. **Which fixtures exist.** MAP counts 45 and lists no analytics, forum-thread, held-post or invite-candidate files
   (MAP:19-21, MAP:670-679). API counts 66 (API:16). The folder holds 66 answers plus `_meta.json` (counted). MAP was
   written while the API researcher was still capturing. **Use API §16's file list.**
3. **Do dev and the local API differ?** MAP says group fields differ between dev (portal `main`) and the local API
   (`feat/linkedin-pass`) and points builders to an "LP/main split" in API (MAP:73, MAP:880, MAP:1016-1019). API found
   no split: the groups, forum and uploads code is identical on the working copy, `main` and dev, and dev's Swagger is
   byte-identical for every groups path and DTO (API:46-54, API:36-41). The portal working copy today is
   `fix/home-article-covers` at `6b2efa93` (= `origin/main`) with no change under groups, forum, uploads or shared.
   **API is right**: there is no LP/main split to design for. Keep tolerating missing fields (HOME_TIMELINE §1.14);
   the `joinApproval` fallback in `lib/features/timeline/data/api_timeline_repository.dart:295-301` (whose comment "Absent on portal `main`" is
   out of date, API:1371-1373) is harmless.
4. **Roboto 500.** MAP lists "Roboto 400/600/700 only" as a rule for LinkedIn screens (MAP:731-734). LI-OUT and
   LI-MEM measure weight 500 on most group labels, buttons, tabs, sheet rows and toolbar titles (LI-OUT:50-53,
   LI-MEM:28-31), and LI-MEM suggests 600 "where the app has no 500 style". Source: the HOME_TIMELINE sentence
   (`docs/timeline/HOME_TIMELINE.md:33`) describes LinkedIn's home feed ("LinkedIn uses 400, 600, 700 (no 500)"), it
   is not a ban; `pubspec.yaml:73-74` already bundles `Roboto-Medium.ttf` at 500. **Follow the group specs**: add
   500 roles to `LiType` for these screens; do not substitute 600.
5. **Directory order.** WEB: "largest first (member count, then newest)" (WEB:293-294). API: by membership rows of
   any status, so requests, invitations and blocks count (API:324-326). Source: `orderBy: [{ members: { _count:
   'desc' } }, { createdAt: 'desc' }, { id: 'asc' }]` with no status filter (`groups/adapters/prisma-group-catalog.ts:239-241`).
   **API is right.** Never re-sort a page by `memberCount` in the app; pages would then disagree with each other.
6. **Leave and withdraw dialogs: three wordings.** App today (`lib/features/timeline/modules/groups_module.dart:91-105`):
   "Leave <name>?" / "You will no longer see its posts or take part in it." / "Leave", and withdraw "The group's
   managers will no longer see your request to join <name>.". Website (WEB §5.3): "Leave {name}?" / a public and a
   private body / a **red** "Leave group"; withdraw "Your request to join {name} will be taken back. You can ask again
   later.". LinkedIn (LI-MEM §11.3, string checked in `m15-leave-confirm.xml`): "Leave <group name>?" / "You will no
   longer receive updates from this group. Would you still like to leave this group?" / grey text buttons "Cancel",
   "Leave". The app's sentences come from neither source. Decision in §5, Q10.
7. **What is said after Join.** App: nothing on success, only errors (`groups_module.dart:79-88`). Website: "You have
   joined {name}." or "Your request to join {name} has been sent to its managers." (WEB §5.2), and WEB §21.3 asks the
   app to say so. LinkedIn: the toast "Group successfully joined." plus a full-screen welcome note when the group has
   one (LI-MEM §1, checked in `m01-joined.xml`); "You have left the group." after leaving (`m16-left.xml`). Decision
   in §5, Q10.
8. **LI-OUT §18 guesses that LI-MEM measured differently.** LI-OUT says LI-MEM replaces its INFERRED notes
   (LI-OUT:990-997), but the guesses are still in the file and several are wrong. LI-MEM wins wherever both speak:

   | Topic | LI-OUT §18 (inferred) | LI-MEM (measured) |
   |---|---|---|
   | Posting entry | a white "Start a post in this group" card with Photo, Video, Poll (LI-OUT:1015-1021) | a 56 dp blue round compose button, hidden once scrolled; no card (LI-MEM §2.10, §10.6) |
   | Bell | "on Android more often a row in the ••• sheet" (LI-OUT:1011) | a bell button under the cover **and** a sheet row (LI-MEM §2.2, §3.2) |
   | Member's ••• sheet | Share this group, Update your settings, Leave, Report | on the page: Update group settings, Manage group notifications, Leave this group, Report this group (§3.2); the LI-OUT list is the Groups list's row sheet (§11.2) |
   | Members list row | 36 dp photo in a 40 dp box at x 16, role chip (LI-OUT:1065) | 40 dp photo at x 12.2, name at x 60.2, no degree, ⋮ and Message buttons (§6.3) |
   | Invite picker | "Search by name", a blue "Invite" text button (LI-OUT:1057-1060) | "Invite connections", "INVITE" in capitals, grey #8D8D8D until someone is picked, "Search connections by name" 18 sp, a filters button (§7) |
   | Leave dialog | "Leave group?" (LI-OUT:1027) | "Leave <group name>?" with the message in item 6 (§11.3) |

9. **The outsider's column order.** WEB §7.6 calls the website's order (About, Activity, connections, Member
   highlights, Admins) "LinkedIn's order" (WEB:484). LinkedIn Android's private-group outsider page (LI-OUT §6,
   `g15-group3`) runs **Activity, About, Group admins, Groups you might be interested in**, with no connections card and
   no Member highlights. The website's order is presumably LinkedIn's desktop page. **Follow LI-OUT's order** and place ICR's two
   extras (connections, Member highlights) after About (§5, Q7).
10. **LinkedIn's Manage lists "have filters".** WEB §22 says so (WEB:1523), but no LinkedIn manage screen was captured
    (MAP:722-723; LI-OUT §18.6 is INFERRED). The filters are worth building because the website has them (data and
    functions = website); there is no LinkedIn look for them to copy.
11. **"The group page's tabs".** MAP applies "a tab must not come and go" to them (MAP:775-777). A group page has no
    tabs on LinkedIn (one scrolling page with All / Recommended pills, LI-OUT §4) or on the website (`?tab=about`
    opens a dialog, WEB §1). The rule binds the Groups page's tabs (LI-OUT §3.2) and Manage's sections.
12. **`GroupInvitationDto.needsApproval`.** The shared type's comment says "a private group, invited by an ordinary
    member" (portal `packages/shared/src/groups.ts:261-265`). API §2.5 and WEB §4.2 describe the code: an inviter on
    record who is not now an ACTIVE owner or manager, **and** a join setting that would not admit the person at once,
    whatever the visibility (`groups/services/group-membership.service.ts:188-195`). The documents are right; never
    infer it from `visibility`.
13. **A real LinkedIn group name is in the repo.** MAP:792 names the LinkedIn group joined for the member captures;
    the brief forbids that. Replace it with a placeholder. A script checked the other four documents against every
    group name and person name in the capture dumps: none appears.

## 2. Behaviours on one side only

"No counterpart" means not in the captures: LinkedIn may have it somewhere the captures did not reach (the owner's
and managers' tools, a filled Requested list, invitations received were never seen; MAP:722-723, LI-OUT §18). The
last column is what the app should do under the method (look = LinkedIn, data and functions = website).

### 2.1 On the website or in the API, not on LinkedIn Android as captured

| # | Behaviour | Source | App |
|---|---|---|---|
| 1 | Topics (≤5, lower case) on create and edit, "#topic" chips in About, the TOPIC suggestion signal, `GET /groups?topic=` | API §9.6, WEB §11.4 item 9, §9 | Build it: a field after LinkedIn's Permissions block, chips in About. The website never sends `topic`; neither need the app. |
| 2 | Industries and location shown in About's details | WEB §9 | Add them to LinkedIn's Details card (LinkedIn's form collects both but its About page, as captured, shows only type and Created). |
| 3 | How members join: ANYONE / CRITERIA / ADMIN with criteria and profile limits | API §6.2, §8.7; WEB §13 | Build in Manage (website screens, LinkedIn's sheet and row look). No LinkedIn capture. |
| 4 | Welcome note editor; delivery as a bell notice | API §6.7; WEB §14 | Editor in Manage. Delivery: see 2.2 row 6. |
| 5 | Analytics (Growth, Engagement, demographics) and the Active Group badge | API §8.10, §2.8; WEB §8.5, §16.7 | Build the figures and range (WEB §22 says the chart is optional); the badge as a tag under the type line. No LinkedIn capture. |
| 6 | Pending-post queue, "Review new posts" switch, 14-day expiry | API §8.9; WEB §16.4 | Build in Manage. LinkedIn shows only the About card "Posts require approval" (LI-OUT §8.5) and the form checkbox. |
| 7 | Requests list with the person's note; Approve / Decline; Invited (Withdraw); Blocked (Unblock); Make Owner / Manager / Member; Remove; Remove and block; Delete group | API §8; WEB §16.2 | Build from the website; confirm the drastic ones (WEB §21.5). |
| 8 | "Set your group up for success" checklist (8 tips) | WEB §15 | Build for managers; hide when nothing is left (owner's rule, MAP §5.2). |
| 9 | Connections in the group ("N connections in this group", ≤3 faces) and Member highlights | API §2.2, §4.4, §7.2; WEB §7.6, §7.9 | Keep (ICR data the API already sends), placed after About (§5, Q7). |
| 10 | Invitations received, with "Accepting sends a request…" when `needsApproval` | API §3.3; WEB §4.2 | Build a section above the Groups page's list (§5, Q6). LinkedIn's place for them was not captured. |
| 11 | Inviting anyone on ICR with a public profile (not only connections), four filters, standings "Invited" / "Asked to join", 50 at a time | API §6.6; WEB §12 | Keep LinkedIn's frame (LI-MEM §7) with the website's data. The title "Invite connections" is wrong for ICR (§5, Q11). |
| 12 | Ask to join with a note (≤300) | API §6.3; WEB §5.3 | Keep (the app already has the dialog, `groups_module.dart:139-211`, minus its border). |
| 13 | Scheduling a post into a group; the post's comment control | API §5.2; WEB §10.3 | Keep the app's own post box tools (LI-MEM §9 ICR mapping); LinkedIn's group box has neither clock nor comment pill (LI-MEM §9.1). |
| 14 | Posting to a group from Home's post box ("Post to … Group ›") | WEB §10.4; API §5.8 | Open question (§5, Q8): LinkedIn's home audience sheet was never captured. |
| 15 | Pinning from a post's menu and the "Pin this post" strip | API §4.7; WEB §10.1 | Build the menu rows; the strip is the website's (LinkedIn web's) idiom, not seen on Android. |
| 16 | "Never miss a post" bell hint, "Your comments matter to group members" tip | WEB §7.4, §7.5 | Optional (WEB §22). |
| 17 | Directory search with the words in bold, "N groups found" | WEB §4.4 | Build as the Discover tab's search (§5, Q5). |
| 18 | ICR staff (Super Admin) reading and managing any group | API §1.1 | Nothing to design (WEB §3.1); the API answers correctly if a staffer uses the app. |
| 19 | Desktop furniture: left rail (Recent, Groups, Events), right-rail analytics card, slim title bar | WEB §7.2, §7.8, §7.9 | Leave out (WEB §22, §21.16); give managers a visible way into Manage on the group screen instead. |
| 20 | Degree tags ("• 1st / 2nd / 3rd+") on every people list and the admins card | WEB §7.9, §16.2 | Follow LinkedIn per screen: none on the members page (LI-MEM §6.3), shown on post cards and the welcome note's admin row (LI-MEM §1.3, §10.3). |

### 2.2 On LinkedIn Android, with no website or API counterpart

| # | LinkedIn element | Capture | What ICR has | App |
|---|---|---|---|---|
| 1 | Discover tab: a 2-column grid of suggested groups, each with "Dismiss this suggestion" | `g04-discover` (LI-OUT §3.4) | Suggestions are a bare list of ≤12 (API §3.4); no dismiss route; the website's Discover is the paged directory search | §5, Q5. Drop the dismiss X. |
| 2 | "Report this group" (outsider sheet, member sheet, Groups-list row sheet) | `g06`, `m04`, `m14` | No route: `ForumReport` takes only `threadId`/`replyId` (portal `backend/prisma/schema.prisma:10656-10680`; `CreateForumReportDto`, `forum/dto/forum.dto.ts:433-453`); `SupportTicketContext` has no group value (`packages/shared/src/enums.ts:5064-5085`) | §5, Q4. |
| 3 | "Update group settings": messages from group members, show the group in search and on the profile (a LinkedIn web page) | `m05-member-settings` (LI-MEM §4) | Nothing per member and group except the post bell | Leave the row out. |
| 4 | Notifications: All / Most relevant (default) / Off | `m06-bell` (LI-MEM §5; default checked in the dump) | Two states, `PUT /groups/:slug/notifications { posts }`, default on (API §4.5) | Two rows (All / Off) in LinkedIn's sheet; never a fake "Most relevant" (§5, Q12). |
| 5 | The group's own posting prompt as the post box's placeholder | `m11-group-composer` (LI-MEM §9.2) | None | Keep the website's placeholder "What do you want to talk about?" (WEB §10.3). |
| 6 | Full-screen welcome note after joining ("Group admin sent you this note", the admin's row with Message, "Continue to group"), then a "Welcome to the group" card with "View note" | `m01`, `m02`, `m03` (LI-MEM §1, §2.7) | `GroupDto.welcomeNote` is null for anyone who cannot manage (presenter `groups/services/group-presenter.ts:91`), the join answer is the member's view, and the note's author is not stored; the note reaches the member only as the `group_welcome` notice body, with no actor (`groups/adapters/group-outside.adapters.ts:111-121`) | §5, Q3. |
| 7 | Comment is greyed for non-members; on the post page "Only group members can comment on this post. You can still react or repost it." | `g09-*`, `g10-post-page` (LI-OUT §5.6, §9.3; string checked in the dump) | Any signed-in reader may comment on a **public** group's post if the post's own comment scope allows: `ForumRepliesService.create` checks only the read rule and the scope (`forum/forum-replies.service.ts:258-276`); the website shows no such note (`frontend/src/features/forum/components/CommentControl.tsx:43-61`) | §5, Q9. |
| 8 | Comment counts hidden from non-members ("<n> reposts" only) | `g14` vs `m12` (LI-MEM §10.4) | `replyCount` and comments go to anyone who may read the post | Follows Q9. |
| 9 | One "highlighted" comment previewed under some posts, with "Like \| Reply" | `m12-member-feed-2` (LI-MEM §10.5) | `ForumThreadCardDto.latestReply` (the newest, not a chosen one) | Show `latestReply` in LinkedIn's preview look; say so in the contract (the choice rule differs). |
| 10 | "Show <N> more admins" for an outsider | `g15-group3` (LI-OUT §6.2) | `GroupDto.admins` holds ≤6 for everyone, with no total; the full Admins list is members-only (403 `GROUP.MEMBERS_PRIVATE`, API §7.3) | Show 3, then LinkedIn's "Show <N> more admins" expanding in place: N = `admins.length` − 3 when fewer than 6 came back (the list is then whole); when 6 came back there may be more, so word it without a number. Members can page the whole list (`?admins=true`). |
| 11 | "Message" on admin rows, member rows and the welcome note's admin row | `g15`, `m07`, `m02` | Not on the website's group lists, but the API allows it: `POST /messaging/conversations` refuses only a block either way (`messaging/messaging.service.ts:765-773`) | Offer it (the app's `MessagingLauncher.withPerson`). |
| 12 | A member row's ⋮ → "Connect" | `m08-member-row-menu` | The website's members page is read-only (WEB §17); the network API connects (timeline doc) | Offer Connect / Pending / Message from `GET /network/relations`. |
| 13 | "Suggested courses for this group" (LinkedIn Learning) | `g08-about-end` (LI-OUT §8.7) | Nothing links courses to groups | Leave out. |
| 14 | "Edited" in a post's time line | `g09-*` (LI-OUT §5.2) | `editedAt` exists on comments only (`packages/shared/src/dto.ts:5044-5045`), not on thread cards | Leave out. |
| 15 | Discoverability words "visible to others on members' profiles"; "LinkedIn users can see whether a connection is a member" | `g12-create*` (LI-OUT §12.5-12.6) | `PublicMemberProfileDto` has no groups (MAP §1.13) | Use the website's words (WEB §11.4 items 6-7). |
| 16 | "Search all of LinkedIn" on the group search screen | `g11-group-search` (LI-OUT §11) | The app's global search | "Search all of ICR" opening the app's search; a Groups source there is MAP §6 item 6. |
| 17 | "Your groups" footer: "Search other trusted communities…" | `m13-your-groups` (LI-MEM §11.1) | The directory search | Opens the Discover search. |
| 18 | LinkedIn's toasts ("Group successfully joined.", "You have left the group.") | `m01`, `m16` | The website's notices say more (joined vs request sent) | §5, Q10. |
| 19 | The reader's own row first on the members page, with no buttons | `m07-members` (LI-MEM §6.3) | `GET …/members` orders by role, then joining date (API §7.1); the reader may be on any page | Draw the reader's row first from the session and `viewer.role`, and drop their id from the pages as they arrive. |

## 3. What a builder would still have to look up

### 3.1 Answers nobody captured (shapes are from the code only)

- **Every write's answer.** No write was allowed during the research (API §14), so these exist only as code readings:
  `POST /groups` (201 `GroupDto`), `PATCH /groups/:slug` and `PUT …/join-rules` (`GroupDto`), `POST …/join`
  (`{ outcome, group }`), `POST …/leave` (`GroupDto`), `POST …/invitations` (`{ outcome: "INVITED" | "ADMITTED" }`),
  approve, decline, remove, unblock, role, pin, release, reject, bell and delete (small bodies such as
  `{ approved: true }`, `{ removed, blocked }`, `{ role }`, `{ pinned }`, `{ posts }`; API §6-§9). Test fixtures for them have to be written by hand from API §2 and §6-§9, then checked once against the
  local API (§5, Q19).
- **Reader states that do not exist locally:** an INVITED reader, a BLOCKED reader (the page is a 404), an unlisted
  group's card, a held post (the author's list row with `heldForGroup: true`; a queue row with `bodyHtml`,
  `imageUrls`, `poll`), a group with a welcome note, a CRITERIA group's `joinRules` (API:33-34).
- **A group row of `GET /notifications`.** The ten `type` → `link` pairs are in API §11.2, but no `NotificationDto`
  sample with a group link was saved. The app routes on `link` (MAP §1.10), so the pairs go straight into the hrefs
  table of `test/notification_openers_test.dart` (MAP §4.4).

### 3.2 Answers that live in other documents

- The post card (`ForumThreadCardDto`), comments, reactions, repost, report reasons and the post box's body fields:
  `docs/timeline/api_contract.md` §3 and §5 (API defers there on purpose, API:3-5).
- Degree tags, Connect, Pending: `GET /network/relations?ids=` (≤50 ids), timeline `api_contract.md` §6.1; in the app
  only reachable through `TimelineController.relationOf` under a `TimelineScope` (MAP §6 item 11).
- The app's LinkedIn kit (`LiLook`, `LiType`, sheets, module rows): HOME_TIMELINE.md §6 and MAP §2.

### 3.3 Screens no capture shows (decide the look before building)

None of these was captured, on either side of membership (LI-OUT §18.7, LI-MEM §14, MAP:722-723):

- all of Manage (sections, people rows with actions, the two setting cards, the pending-post queue, analytics);
- a filled Requested list; the group page's Requested and Invited states; invitations received;
- the invite picker with people in it (row, checkbox, selection count);
- group search results and their empty state (`g11` shows only the two suggestion rows);
- a private group's About Details; Edit group; the enabled "Create" and a filled form with industry chips;
- the "Recommended" feed; a group post with photos, a video, a poll, a document or a repost; the comments sheet on a
  group post; the report flow; the group post box's "More" sheet;
- the welcome card's dismissal, the toast's timeout, the compose button's return when scrolling back up.

Build them from the measured parts (the groups sheet shell LI-MEM §3.1, the member row LI-MEM §6.3, the 32 dp pills
and 20/700 card headers LI-OUT §14, the toolbar LI-OUT §2.2) and write each choice into the contract first, so two
builders do not invent two looks.

### 3.4 Art the documents do not supply

- **Glyph paths.** About fifteen new glyphs (lock, three-people group mark, pin, filled star, outline info, filled
  info, gear, leave, sliders, ringing bell, bell off, chevron right, chevron down, curved forward arrow, bare pencil;
  LI-OUT §13, LI-MEM §13) are given as ink boxes and colours only. `LiIcon` draws SVG path data, not fonts (MAP §2.2);
  Lucide is already a dependency (`pubspec.yaml:22`), so its path data can be copied into `_artOf` cases rather than
  traced.
- **Spot illustrations (128 dp).** LinkedIn's art (Groups empty state, welcome screen, invite empty state) cannot be
  copied. The website draws its own group illustrations in code (portal `frontend/src/components/groups/groupIllustrations.tsx`,
  a 160 x 120 canvas), which an app version can follow.
- **Default cover and logo.** LI-OUT §3.5 says ICR should draw its own; the website already does (a lavender banner
  `#d9cbe7`/`#e6dcef` with `#bba8d3` discs and a grey `#e9e5df` tile with the groups mark, WEB §5.1, §7.3,
  `frontend/src/components/groups/groupVisuals.tsx:18-22, 76-105`). See §5, Q16.
- **Where the captures and crops live.** Only in the session scratchpad (a temp folder that a reboot or clean-up
  empties), and they show real people, so they cannot go in the repo. See §5, Q20.

### 3.5 Device facts

- **The phone's IANA time zone** for `GET …/analytics?tz=`. The app has no time-zone package (`pubspec.yaml`), and
  Dart's `DateTime.timeZoneName` gives an abbreviation such as "IST", which the API silently replaces with
  `Asia/Kolkata` (`groups/domain/group-activity.ts:42-54`; fixture `analytics-30-unknown-tz.json`). See §5, Q13.
- **The group's share link.** The website's Copy link adds `?utm_source=share_via&utm_medium=copy_link&utm_content=group`
  (API §4.6); the app's `postUrl` builds post links only (`lib/features/timeline/data/timeline_models.dart:178-184`), so a
  group variant has to be written.
- **The largest served picture is 1024 px.** `GET /uploads/:file?w=` serves 64-1024 and answers any larger `w` with
  1024 (portal `packages/shared/src/upload-images.ts:62-70`); the website's `?w=1600` for the cover (WEB §7.3) gets
  1024 too. Ask `?w=1024` for a full-width cover (MAP §3.4) and the plain URL only for a full-screen view.

### 3.6 Rules the documents leave the builder to derive

- **Last owner.** `GroupDto` has no owner count, but `admins` lists owners first (≤6), so one OWNER in `admins` with the
  reader that OWNER usually means "the last owner". The API counts owners with closed accounts too (API §6.4) while
  `admins` leaves them out, so warn ahead but rely on 409 `GROUP.LAST_OWNER`.
- **A person's line.** `GroupPersonDto.headline` is the designation only and often null; the website shows the
  headline, else the company (WEB §12.2, §16.2). The same person's post card uses the forum's headline, so the two lines
  can differ on one screen.
- **`authorIsAdmin`** is sent `true` **or** `false` on every group card of a `?groupSlug=` list and is absent everywhere
  else (`forum/forum-threads.service.ts:248-258`): draw "★ Admin" only in the group's own list.
- **A held post past 14 days.** It leaves the managers' queue at once (`groups/adapters/prisma-group-ledger.ts:150-153`)
  but stays in its author's list with `heldForGroup: true` until the 03:00 sweep deletes it; Approve meanwhile answers
  404 "This post is not waiting for review.". Expect up to a day of "waiting" that nobody can answer.
- **Not every post in a group feed is a POST.** The website's group list never sends `withoutPosts`, so discussions,
  questions, announcements and celebrations written to the group appear too (API §5.1); the group card must draw
  them the way Home's card does.
- **Invite and Share as a pair.** LinkedIn's member row is two equal pills (LI-MEM §2.5), but Invite exists only when
  `viewer.canInvite`; when it is false, let Share take the row rather than leave a gap.
- **Which group calls a screen makes, per reader state.** API §13 gives the website's sequence; the app's must be
  written down, because one group page fans out into the group, its posts, faces, facets, glance, relations and
  suggestions under a 120-a-minute-per-route limit (API §1.7, MAP §8.2 risk 4).

## 4. Claims checked against the sources

Checked on 3 Dec 2026 against the portal working copy (`fix/home-article-covers` at `6b2efa93` = `origin/main`, no
local change under groups, forum, uploads, notifications or shared), the app (`feat/linkedin-groups` at `1ae1dd5`),
the fixtures and the capture dumps, chosen where a wrong claim would cost most. Of 29 rows, 25 confirm the document
(four add a nuance or a fact), one answers a question the documents leave open (row 22: no route), and three find
MAP or WEB wrong where API is right (rows 12, 24, 28).

| # | Claim (where) | Verdict | Evidence, and the correct fact where it differs |
|---|---|---|---|
| 1 | The `viewer` table: ten flags for 13 reader states (API §2.3) | Confirmed | `viewerOf` (`groups/domain/group-policy.ts:40-56`); the 12 live `group-*.json` reproduce the table row for row (checked by script); staff: read, see members, manage, administer, but not post or invite. |
| 2 | `viewerStatus` is never BLOCKED; a blocked reader's page is 404 `GROUP.NOT_FOUND` (API §2.1, §4.1) | Confirmed | `groups/services/group-presenter.ts:55-57`; `groups/group-errors.ts:14-17`; `decideOpen`, policy 58-65. |
| 3 | `waiting`, `joinRules` and `welcomeNote` go only to readers who may manage (API §2.2) | Confirmed | Presenter 71-74, 90-91; fixtures: owner, manager and staff carry `waiting {requests:1, heldPosts:0}` and `joinRules.approval: ADMIN`, every other state null. |
| 4 | Join decision order; an ordinary member's or a staffer's invitation does not admit (API §6.1) | Confirmed | `decideJoin`, policy 101-113; `invitedByManager` is false when the inviter has no ACTIVE OWNER/MANAGER row, staff included (`groups/services/group-membership.service.ts:76-79`). |
| 5 | Join modes: ANYONE admits whoever passes the limits; CRITERIA needs the limits and any one criterion, matched as whole words; ADMIN never; with no facts only ANYONE without limits admits (API §6.2) | Confirmed | `groups/domain/join-rules.ts:31-68` (`holdsPhrase`, `meetsJoinLimits`, `meetsJoinCriteria`, `admitsAtOnce`). |
| 6 | Refusal codes and statuses (API §10.1-10.2) | Confirmed | `groups/group-errors.ts:11-58`: `MEMBERS_PRIVATE` 403 carries its code; the held-post and pin 404s carry none; `NOT_CONNECTED` and `NO_INVITATION` are mapped and raised nowhere (grep); `errors.groups.postsPrivate` is thrown nowhere. |
| 7 | Envelope `{ data, meta: { page, limit, total, totalPages, hasNext, hasPrev } }`, `totalPages ≥ 1`; bare arrays from `/groups/invitations`, `/groups/suggestions`, `/forum/groups/mine` (API §1.4) | Confirmed | `packages/shared/src/pagination.ts:31-45`; fixtures `groups-mine.json`, `members.json`, `held-posts.json` (envelope) and `invitations.json`, `suggestions.json`, `forum-groups-mine.json` (arrays). |
| 8 | Group feed: `groupSlug` (≤120), `sort` latest / top / unanswered / newest with latest as default, `search` = one substring over title or body HTML or an exact lower-cased tag, the group's pin first under every sort (API §5.1) | Confirmed | `forum/dto/forum.dto.ts:40-110`; `forum/forum-threads.service.ts:173-186` (`orderFor`), 199, 216-229, 236-238. |
| 9 | `authorIsAdmin` only in a `?groupSlug=` list (API §5.3) | Confirmed, nuance | Sent as `true` **or `false`** on every group card of that list, computed from the first row's group (`forum/forum-threads.service.ts:248-258`); absent elsewhere. |
| 10 | Posting: `groupId` is the group's **id**; two places → 400 `errors.forum.oneGroup`; unknown, deleted or blocked → 404 `GROUP.NOT_FOUND`; not ACTIVE (staff too) → 403 `GROUP.NOT_MEMBER`; held exactly when `postApproval` and the author's role is MEMBER (API §5.2) | Confirmed | `forum/dto/forum.dto.ts:279-283`; `groupFor`, `forum/forum-threads.service.ts:1517-1525`; `placeFor`, `groups/services/group-work.services.ts:172-180`; `postIsHeld`/`decidePost`, policy 67-76. |
| 11 | The card carries `heldForGroup: true` and `groupPinned: true` when they apply (API §5.3) | Confirmed | `forum/forum.mappers.ts:288-290`. |
| 12 | `group.logoUrl` is never sent on a card (API §2.13, §5.3) | Confirmed; **MAP:81-82 and MAP:967 wrong** | The include selects `{ id, name, slug, visibility }` only (`forum/forum.mappers.ts:79-86`). See §1 item 1. |
| 13 | Uploads: purposes `group-cover` / `group-logo` are free strings; field `file`; ≤10 MB; PNG, JPEG, WebP **and PDF**; public; logo kept at 1024 px, cover at 2560 px (API §9.4) | Confirmed | `uploads/uploads.controller.ts:56, 70-137, 193-200`; `uploads/upload-types.ts:11`; `packages/shared/src/upload-images.ts:15-56` (`group-logo` is a small-image purpose, `group-cover` is not). |
| 14 | Served picture widths 64-1024 (API §1.6) | Confirmed, nuance | Anything wider is served at 1024 (`packages/shared/src/upload-images.ts:62-70`); see §3.5. |
| 15 | Notification targets `group {slug, tab?: 'about'}`, `group.manage {slug, tab?}`, `group.members {slug}`, `groups {tab?: 'invitations' \| 'discover'}`, their hrefs, and the slug as the record id (API §11.1) | Confirmed | `notifications/notification-targets.ts:199-206, 403-410, 561-564`. |
| 16 | Who is told what: no actor on `group_role_changed`; the welcome note as the `group_welcome` body with no actor; the post title as the body of the two post notices; all `group_*` under Community (API §11.2) | Confirmed, fact added | `groups/adapters/group-outside.adapters.ts:23-133`; `packages/shared/src/notification-preferences.ts:53-58`. Added: with Community switched off in-app **no row is written at all** (`notifications/notifications.service.ts:405-406`), so such a member never receives the welcome note. |
| 17 | Invitations: a bare array of ≤100, newest first, of `{ group, invitedBy, invitedAt, needsApproval }`; Accept = join, Decline = leave (API §2.5, §3.3) | Confirmed | `groups/services/group-membership.service.ts:173-196`; `groups/adapters/prisma-group-catalog.ts:262-270`. The shared type's comment on `needsApproval` is out of date (§1 item 12). |
| 18 | People filters: location and company from a current role, school from any education, case-insensitive equality; industry an exact key in a current role's `industryKeys`; ≤10 values of ≤120 characters; repeated keys; any value within a filter, every filter set; name search ≤4 words in the first or last name (API §7.1) | Confirmed, nuance | `groups/dto/groups.dto.ts:217-269`; `groups/adapters/prisma-group-catalog.ts:62-91`. Industry is the one case-sensitive filter (`hasSome`). |
| 19 | Facets: the newest 5 000 rows of the status, search and filters not applied, `title` only on the members route (API §7.2, §6.6) | Confirmed | Catalog 293-316 and 430-448; facets read the same `industryKeys` column the industry filter matches, so a facet value always filters. |
| 20 | Analytics: `days` ∈ {15, 30, 90}, default 15; `tz` ≤64 characters matching `^[A-Za-z][A-Za-z0-9_+\-/]*$`; an unknown zone becomes `Asia/Kolkata` silently (API §8.10) | Confirmed | `groups/dto/groups.dto.ts:286-300`; `groups/domain/group-activity.ts:42-54`; fixtures `analytics-days7-400.json`, `analytics-30-unknown-tz.json`. |
| 21 | Welcome note: `PATCH { welcomeNote }` ≤1 000, `''` or null removes it; read only by managers; sent to every new member however they got in (API §6.7) | Confirmed | Presenter 91; `welcome()` at `group-membership.service.ts:313-316`, called on a join (87), an approval (114) and a manager's invitation that admits (143). |
| 22 | Can a group be reported? (API §5.6 covers posts only; LinkedIn has "Report this group") | **No route** | None of the 29 handlers in `groups/groups.controller.ts:55-296` reports; `ForumReport` targets a thread or a reply (`backend/prisma/schema.prisma:10656-10680`); `SupportTicketContext` has no group value (`packages/shared/src/enums.ts:5064-5085`). |
| 23 | A bad or expired token on `GET /groups/:slug` and `GET /forum/threads` reads as signed out, never 401 (API §1.1) | Confirmed | `backend/src/common/guards/optional-jwt-auth.guard.ts:13-17`. API §15's advice is already met: the app refreshes before expiry (`lib/core/api/api_client.dart:10-12, 36-45`). |
| 24 | Directory order (API §3.1 vs WEB §4.4) | API confirmed; **WEB:293-294 wrong** | See §1 item 5. |
| 25 | Join note ≤300 (longer → 400), trimmed, kept only for a request (API §6.1) | Confirmed | `groups/dto/groups.dto.ts:188-194`; service 90-91. |
| 26 | Held queue: held within 14 days, oldest first, not deleted or scheduled, author's account open; release sets `createdAt = lastActivityAt = now` (API §8.9) | Confirmed | `groups/adapters/prisma-group-ledger.ts:150-183`. |
| 27 | A non-member may comment on a **public** group's post when the post's comment scope allows (implicit in API §5.4; LinkedIn forbids it) | Confirmed | `forum/forum-replies.service.ts:258-276` checks the read rule and the scope only. |
| 28 | App side (MAP §1.3, §1.4, §1.8, §1.10): no `groupSlug` in `ApiForumRepository.threads`; `groupPinned` and `authorIsAdmin` parsed nowhere; no `groups` case in `NotificationTarget.parse`; `viewerStatus` INVITED maps to "not joined" | Confirmed; **MAP's fixture count wrong** | `lib/features/forum/api_forum_repository.dart:59-70`; grep over `lib/`; `lib/features/notifications/notification_target.dart`; `lib/features/timeline/data/api_timeline_repository.dart:310-314`. MAP's "45 fixtures" is 66 (§1 item 2). |
| 29 | LinkedIn strings and defaults (LI-OUT §9.3, §12.7; LI-MEM §1.5, §3.2, §5, §7, §8, §11.2-11.4) | Confirmed | Read in the dumps: the comment notice (`g10-post-page`), the page and row sheets (`m04`, `m14`), All / Most relevant / Off with Most relevant ticked (`m06`), the leave dialog (`m15`), "Group successfully joined." (`m01`), "You have left the group." (`m16`), the share rows (`m10`), the invite screen (`m09`), both permissions ticked on a fresh form (`g12-create-1`). Also: LinkedIn's group screens carry **no bottom navigation bar** (`g02`, `g05`, `m03` hold none of the home's tab labels; `g00-start` does). |

## 5. Open questions

Each has a recommended answer. Q1-Q9 decide what gets built; Q10-Q18 decide words and look; Q19-Q25 are process.
The owner's rules they lean on are in MAP §5 (look = LinkedIn, data and functions = the website, no app-only
behaviour, groups API gaps are written up in `docs/backend-requests/`, not fixed in the portal).

**What gets built**

1. **How the group feed reuses Home's card, sheets and comments** (MAP §2.6, MAP Q4). *Recommended:* option A, a
   second `TimelineController` over a `GroupFeedRepository` that delegates to `ApiTimelineRepository`, reads
   `GET /forum/threads?groupSlug=`, returns a non-null `asOf` and answers `updates()` with 0 without a request. It
   leaves the 1,884-line controller and Home's tests and goldens alone; accept two copies of a post (Home's and the
   group's) and re-read Home's card when it next shows.
2. **The drawer's Groups row** (MAP Q1). *Recommended:* a direct row "Groups" beside My Uploads and My Forum
   (`lib/features/profile/profile_drawer.dart`, `_menu`), opening `/groups` through the site router with the shell context; not an
   accordion, whose tab strip would sit over LinkedIn's own tabs; no row for staff, who get no member rows today.
3. **LinkedIn's welcome note after joining** (§2.2 row 6). The API gives members no way to read the note except the
   `group_welcome` notice, which is not written at all for a member with Community notices off (§4 row 16).
   *Recommended:* leave out the full-screen note and the "Welcome to the group" card in the first build; after a
   JOINED answer say "Group successfully joined." (Q10); make sure the notifications screen shows a notice's whole
   body; write up in `docs/backend-requests/groups.md` that ACTIVE members should get `welcomeNote` (a one-line change
   in the presenter, `groups/services/group-presenter.ts:91`) and, for LinkedIn's admin row, who wrote it (not stored
   today). The slot under a member's top card then holds the managers' setup card (§2.1 row 8) or nothing.
4. **"Report this group"** (§2.2 row 2). *Recommended:* leave the row out of all three sheets: there is no route and no
   website equivalent, and an app-only report (a support ticket, say) would break the no-app-only rule. Write it up
   in the same backend-requests file. Posts stay reportable (`POST /forum/reports`).
5. **What the Discover tab holds** (§2.2 row 1). *Recommended:* LinkedIn's two-column grid fed by the paged directory
   (`GET /groups`, largest first, a page of 12 as the website asks), under the website's "Search groups" field
   (300 ms settle, `search=`); no dismiss X (no route); each card's button in the reader's state (Join, Requested,
   Joined, Accept). Suggestions stay where they are drawn today: Home's "Groups you may like" and a private group's
   "Groups you might be interested in".
6. **Where invitations received go** (§2.1 row 10). *Recommended:* a section at the top of the first tab, drawn only
   while there is at least one invitation (as the website's card), with Ignore and Accept and the `needsApproval`
   line; `/groups?tab=invitations` scrolls to it. Not a fourth tab: a tab must not come and go (MAP §5.4).
7. **The outsider's page** (§1 item 9). *Recommended:* LinkedIn Android's order. Private group: Activity, About,
   Group admins, then ICR's connections card and Member highlights (each only when it has something), then "Groups
   you might be interested in". Public group: the top card, About, the All / Recommended pills and the posts, with the
   admins on the About page, as LI-OUT §4 and §8 show.
8. **"Post to … Group" from Home's post box** (§2.1 row 14). *Recommended:* build it, because the website has it: a
   "Group" row in `showPostSettings` for a new post that is not a repost, listing `GET /forum/groups/mine` (groups,
   chapters and councils, as the website does). Capture LinkedIn's "Who can see your post?" sheet first so its look
   is LinkedIn's; until then the existing sheet's rows set the look.
9. **Comments by non-members on a public group's post** (§2.2 rows 7-8). *Recommended:* follow the website, because the
   API accepts the comment: Comment stays enabled for anyone the post's comment scope admits, comment counts show to
   everyone, and LinkedIn's grey notice appears only where the post's own scope refuses, in the website's words for
   that scope (for Connections only: "Only connections can comment on this post. You can still react or share it.").
   The public group's guest footer then must not promise "add comments" (LI-OUT §4.6): drop its sentence and keep the
   logo and Join (the website's bar has no line for a public group, WEB §7.2); a private group keeps "Join group to see
   what members are talking about.", which is LinkedIn's and the website's alike.

**Words and look**

10. **Dialog and notice words** (§1 items 6-7). *Recommended:* LinkedIn's words where LinkedIn was captured, the
    website's elsewhere, and none of the app module's own sentences: the leave dialog is LinkedIn's ("Leave <group
    name>?", "You will no longer receive updates from this group. Would you still like to leave this group?", grey
    "Cancel" and "Leave"); "Group successfully joined." and "You have left the group." as LinkedIn's toast; the
    website's "Your request to join {name} has been sent to its managers.", "Withdraw your request?" dialog, "Request
    withdrawn." and "Invitation declined.".
11. **The invite screen's words** (§2.1 row 11). *Recommended:* LinkedIn's frame with true words: title "Invite people"
    (the website's), action "Invite" in sentence case, hint "Search by name". "Invite connections" would be false:
    ICR invites anyone with a public profile.
12. **The bell** (§2.2 row 4). *Recommended:* LinkedIn's sheet "Manage notifications about <group name>" with two rows,
    "All" and "Off", each with the website's sub-line ("Be told when someone posts in this group." / "No notifications
    about new posts."); no "Most relevant", which ICR cannot honour.
13. **The analytics time zone** (§3.5). *Recommended:* add a small time-zone plugin (for example `flutter_timezone`)
    so `tz` is the phone's IANA zone, as the website sends the browser's; until it lands, send no `tz` and label the
    days as India time.
14. **"My groups" or "Your groups"** (MAP §5.3). *Recommended:* "My groups" for the drawer row and the first tab: the
    owner's 6 Nov rule says never "Your …" for the member's own things, which outranks one LinkedIn string. Owner to
    confirm.
15. **The Requested tab's empty state.** LinkedIn reuses "Discover groups" there (`g03-requested`); the website words
    it for requests (WEB §4.3). *Recommended:* LinkedIn's layout (art, title, body, the "Discover" pill) with LinkedIn's
    words on My groups and the website's on Requested ("You have no pending requests" / "When you request to join a
    group, your request will appear here until it is reviewed by the group admins.").
16. **Default cover and logo** (§3.4). *Recommended:* the website's drawn stand-ins (`groupVisuals.tsx`): they are
    already ICR's own and keep app and website alike.
17. **The bottom bar on group pages** (MAP Q3). *Recommended:* none. LinkedIn's group screens have no bottom
    navigation (§4 row 29); push them bare, as the timeline's post page and People you may know are.
18. **A manager's way into Manage** (WEB §21.16; LinkedIn's not captured). *Recommended:* "Manage group" as the first
    row of the round more button's sheet, plus a strip under the top card's buttons ("Requests to join N · Pending
    posts N") while `waiting` holds anything.

**Process**

19. **Writing to the local database to make the missing fixtures** (§3.1). *Recommended:* allowed on the local API
    only, with the e2e personas: make an INVITED, a BLOCKED, a held post, a welcome note, a CRITERIA group and an
    unlisted group, capture them into `test/fixtures/groups/`, then undo them. Never on dev, which holds real
    members.
20. **The captures and crops** (§3.4). *Recommended:* copy `li/groups/`, `work/groups/crops/` and
    `work/groups-member/crops/` from the session scratchpad to a durable private folder outside the repo now; they show
    real people, so they never go into git.
21. **Correcting MAP.** *Recommended:* the lead fixes MAP:792 (a real group name, §1 item 13) and marks MAP's fixture
    count, LP/main split and logo-comment advice as superseded (§1 items 1-3), so builders reading MAP alone are not
    misled.
22. **Home's "Show all" and module rows** (MAP Q2). *Recommended:* keep them; they already point at
    `/groups?tab=discover` and `/groups/<slug>` and open natively once the routes exist.
23. **The cover and logo editor** (MAP Q6). *Recommended:* first build: pick, then frame (pan, zoom, quarter turns) to
    4:1 or 1:1, then upload with `fitForUpload`; filters and adjustments later (WEB §22 marks them optional).
24. **Message and Connect on group people rows** (§2.2 rows 11-12). *Recommended:* offer them as LinkedIn does: both
    are existing ICR functions the website offers on profiles, and messaging refuses only across a block.
25. **Groups on a member's profile** (MAP Q7). *Recommended:* leave out; `PublicMemberProfileDto` has none. Add it to
    the backend-requests file.
