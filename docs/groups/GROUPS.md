# Groups = LinkedIn's groups (design and build contract, 3 Dec 2026)

Owner, 3 Dec 2026: "Assess the LinkedIn groups in the mobile and with the web api do the groups implementation."

So: **look and behaviour = LinkedIn's Android app** (4.1.1276, captured as an outsider and as a member), **data and
functions = the ICR website's groups** over the portal's groups API (`irc-portal` `backend/src/modules/groups`,
`frontend/src/components/groups`). Branch `feat/linkedin-groups` (cut from `feat/linkedin-home`, whose Home is
`docs/timeline/HOME_TIMELINE.md`; read that first: this contract reuses its card, sheets, comments, post page and post
box, and its rules hold here unless a decision below says otherwise).

Reference material in this folder (exact; trust it over memory):

| File | What |
|---|---|
| `linkedin_groups_spec.md` (LI-OUT) | LinkedIn's group screens as an **outsider** sees them, measured (captures `g*`). |
| `linkedin_groups_member_spec.md` (LI-MEM) | LinkedIn's group screens as a **member** sees them, measured (captures `m*`). Wins over LI-OUT §18. |
| `api_contract.md` (API) | Every groups route, field, refusal and limit; live samples in `../../test/fixtures/groups/`. |
| `web_behaviour.md` (WEB) | The website's group screens: every state, action and English sentence; checklist §22. |
| `app_map.md` (MAP) | The app's code Groups reuses or hooks into. MAP's fixture count (45), its "LP/main split" and its advice on the card's `group.logoUrl` are superseded by `research_gaps.md` §1 items 1-3. |
| `research_gaps.md` (GAPS) | Contradictions, gaps, checks and the open questions this contract settles (§1 below). |
| `../../test/fixtures/groups/*.json` | 66 real answers from the local API (`_meta.json` lists them): `{ _request, body }`. |

The captures stay outside the repo (real people). Nothing in the repo names a person, a headline, a post's words or a
LinkedIn group from them. Section references: "LI-OUT §4.2" = `linkedin_groups_spec.md` §4.2, and so on.

## 1. Decisions (binding for every builder)

### 1.1 The lead's and the owner's decisions (3 Dec 2026), with their reasons

1. **Look and behaviour = LinkedIn Android as captured** (outsider LI-OUT, member LI-MEM); **data and functions = the
   website's** (WEB) over the API (API). Where LinkedIn shows no screen (owner and manager tools: Manage and its
   sections, edit, join rules, welcome-note editor, pending posts, analytics, the setup checklist) the website's
   function is built in LinkedIn's captured vocabulary (its toolbars, sheets, rows, pills, dialogs, cards: §6). *Why:*
   the method Home used; the member screens the owner sees are LinkedIn's, the data is ICR's.
2. **Wording**: LinkedIn's English in sentence case where LinkedIn has words (quoted from the specs); otherwise the
   website's English (`frontend/messages/en/groups.json`, quoted in WEB). The app-wide Title Case pass does not apply
   (as HOME_TIMELINE decision 3). Exceptions: the Groups page's first tab reads **"My groups"** (owner rule "My …",
   never "Your …"); LinkedIn's "Search all of LinkedIn" reads **"Search all of ICR"**; the word LinkedIn never appears.
   Where LinkedIn's words are false for ICR (they promise connections-only invites, profile visibility or LinkedIn
   Learning), the website's words are used instead (§1.2, decision 52). *Why:* LinkedIn's look, ICR's truth.
3. **Entry points (owner)**: a **"Groups" row in the side drawer** that opens the Groups page in one tap, for every
   signed-in member, staff included (position: decision 59); the post card's "in <group>" place line and the post
   page's group row open the group natively; group notifications; deep links `/groups`, `/groups/<slug>`,
   `/groups/<slug>/members`, `/groups/<slug>/manage?tab=...`; the global search (a Groups section and its results);
   Home's "Groups you may like" rows open the group natively. **No "Show all" on Home's groups module** (its footer and
   its title arrow go: decision 58) and **no Discover-tab door** (no Groups tile in the Discover sheet). *Why:* the
   owner picked these ways in and not the others; a "Show all" left pointing at the website would break "nothing is
   done on the website".
4. **Group pages are full-screen pages pushed over the shell with no bottom bar** (as LinkedIn's group screens, which
   carry no bottom navigation, GAPS §4 row 29, and as the timeline's post page), on the app's one navigator, inside
   the session providers (`TimelineScope` and the groups providers, re-provided by `GroupsScope.push`, §5.2). *Why:*
   LinkedIn's frame; the card, sheets and post box need the timeline's controller and nav in scope.
5. **One copy of each post.** `TimelineController` gains a public `adopt(Iterable<FeedPost>)` that keeps posts read
   elsewhere, so `postById`, every patch (reaction, comment, poll, save, edit, delete, block) and the post page work
   on them exactly as on Home's; a fresh read replaces an older copy the controller holds (keeping only what that copy
   alone knows, §4.3). A new **`GroupFeedController`** per open group page owns only the group's list (ids in order,
   the pinned post first, page/limit/hasMore, sort All = `newest` and Recommended = `top`, the search words, loading
   and error), reads through the groups repository, adopts what it reads, and drops ids whose post has left
   (`postById` null). Cards, sheets, comments, the post page and the post box keep using the session
   `TimelineController` through `TimelineScope`; there is **no second `TimelineController`**. *Why:* a Like given in a
   group shows on Home's card at once and vice versa (GAPS Q1's option A gave two copies); one controller already
   patches every copy it holds.
6. **The group feed card is LinkedIn's group card as captured** (LI-OUT §5, LI-MEM §10): the header with the
   "★ Admin" line drawn **once** (not LinkedIn's doubled "Admin • Admin"); a "+ Follow" text button; the counts line
   above the action bar (faces and count at the left, "N comments • N reposts" at the right, **for every reader**:
   settlement S1); the action bar with **words under the icons in four equal columns**; **Comment greyed and inert
   for a reader the API would refuse** (`TimelineController.canComment`, S1); **Repost greyed for a post that cannot be reposted** (a private group's, a held
   one); **one comment previewed under a post** (every reader, S1); "Pinned by admin" above the pinned post. It is a **style
   of the existing `LiPostCard`** (a `look` parameter), never a copy; Home's card and every existing golden stay
   byte-identical. The group post menu: outsider = Save, Share via, Report post; a member adds Copy link to post;
   owners and managers add Pin to top of group / Unpin from top of group; the author keeps Edit post, Delete post and
   Who can comment on this post?. *Why:* LinkedIn's card is what a group page shows; one card keeps every action
   wired once.
7. **The group page per reader state, as captured** (§2.2): public outsider (Join + more; About this group + Show
   all; the posts; after scrolling, the bottom banner "Join group to receive updates, add comments and create
   posts." with Join); private outsider (Join + more; Activity; About; then the website's glance in LinkedIn's card
   look: connections in the group, Member highlights; Group admins with "Show N more admins"; "Groups you might be
   interested in" from the suggestions route); requested (the pending state with Withdraw); invited (Accept /
   Ignore); member (info and bell icons under the cover, the type line, the members row with three faces, count and
   chevron, Invite when the reader may invite, Share, more; a "Welcome to the group" card for a recent member when
   the group has a welcome note, dismissable and remembered per group on the device; the round compose button);
   owner and manager (decision 47: a Manage pill in Invite's place, Invite in the more sheet, the waiting counts, the
   website's setup checklist in LinkedIn's card look); blocked (the API's not found). *Why:* LinkedIn's states with
   the data ICR has.
8. **Join** follows the group's join approval and the API's answer; the ask-to-join note reuses `askToJoinNote`
   (`timeline/modules/groups_module.dart`); after a join that admits, the welcome-note screen when the group has a
   note (LI-MEM §1, m01/m02), then the group page and the toast "Group successfully joined."; **Leave** = the captured
   dialog (LI-MEM §11.3), then the toast "You have left the group."; withdraw a request; invitations accepted or
   ignored from the top of My groups and from the group page. *Why:* LinkedIn's flow, the website's rules.
9. **Bell**: ICR has on/off only (`postNotices`). The sheet "Manage notifications about <group name>" offers **"All"
   and "Off"** in LinkedIn's look (LI-MEM §5); no "Most relevant". *Why:* never draw a choice ICR cannot honour.
10. **More sheets**: member = Manage group notifications, Leave this group; outsider = Share this group. **"Report this
    group" is left out everywhere**: the API cannot report a group (GAPS §4 row 22: no route; `ForumReport` targets a
    thread or a reply). No "Update group settings" (ICR has no per-member group settings beyond the bell). Owners and
    managers add their rows (§2.9). *Why:* no app-only behaviour; the gap goes to `docs/backend-requests/groups.md`.
11. **Share**: "Share in a post" opens the app's post box with the group's name and address as its first words; "Send
    in a private message" opens the app's message compose with the address; "Share via…" the system share sheet with
    the group's website address (`AppConfig.sitePage`); "Copy link" where the website offers it (decision 53). *Why:*
    LinkedIn's three rows, the website's three functions.
12. **Members page** per LI-MEM §6 (m07) plus the website's filters (Locations, Current company, Industry, School) as
    LinkedIn-style filter pills, each opening a sheet of choices with counts. The row's ⋮ sheet: Connect for a member
    not yet connected; for owners and managers by rank: make or remove manager, make owner, Remove from group, Remove
    and block. **Every removal, block and ownership change is confirmed** in a dialog in the captured leave dialog's
    look (the website acts on one press; the app confirms: WEB §21.5). An Admins list. *Why:* LinkedIn's frame, the
    website's data, no one-tap drastic actions.
13. **Invite** per LI-MEM §7 (m09) over the API's candidates (connections first, search, the needsApproval note, the
    daily limit). A person who asked to join shows "Asked to join" and **is not selectable for an ordinary member**
    (WEB §21.6: a member's invitation would swallow their request). *Why:* LinkedIn's frame, ICR's candidates.
14. **Manage group** (owners and managers; Super Admin where the API lets them): a page of the website's sections
    (Members, Admins, Requests with count, Invited, Blocked, Pending posts with count, Growth, Engagement) plus Edit
    group, How members join (ANYONE / CRITERIA with industries, job titles and skills / ADMIN, and the photo,
    connections and groups limits), Welcome note, Delete group (owner). Rows in LinkedIn's look. Growth and
    Engagement: the figures, 15/30/90-day pills and simple charts drawn natively (the app has no chart package;
    none is added), demographics as ranked bars. *Why:* the website's tools; LinkedIn never showed its own.
15. **Create and edit** per the captured form (LI-OUT §12, g12*) with the website's fields and limits; the group type
    is fixed after creation (edit shows it disabled with the captured note). **Picture editing ports the website's
    editor** (`frontend/src/lib/imageEdit.ts`, `components/forms/ImageEditorDialog.tsx`: crop with zoom and
    straighten, quarter turns, mirrors, seven filters, brightness, contrast, saturation, vignette) to Dart with the
    **same numbers**, drawn with `dart:ui` into the file that is uploaded (purposes exactly `group-cover` and
    `group-logo`; pictures only); the pure rules unit-tested like `imageEdit.spec.ts`. After creating, the new group's
    page opens. *Why:* what the member sees is what is saved, as on the website.
16. **Search**: the global search gets a Groups section and its results (group rows with Join pills); the group page's
    search field opens the captured group search screen (LI-OUT §11: posts in this group; "Search all of ICR" hands
    the words to the global search). *Why:* the owner's entry point; LinkedIn's in-group search.
17. **Posting**: the compose button opens the app's post box fixed to the group (the reader's photo with the group's
    logo badge, the group as the audience, the website's placeholder "What do you want to talk about?" because ICR
    has no per-group prompt (LI-MEM §9.2), `groupId` sent, audience ANYONE); Home's post box "Post to" gains "Group",
    leading to a picker of the places the reader may post to (website parity, decision 60). A held post shows the
    website's notice. *Why:* LinkedIn's entry, the website's box and rules.
18. **About page** (info icon, About card's Show all) per LI-OUT §8 (g07/g08) with ICR's data: description, type and
    its sentence, created, activity, rules, "Posts require approval" when on, admins with role chips and a message
    button (decision 61 adds industries, location and topics). LinkedIn Learning's suggested courses are dropped.
19. **Pinning** by owners and managers through the API; the website's "Pin this post" strip on the first post while
    none is pinned, in LinkedIn's look (§2.3.2); Pin / Unpin in the post's menu (§2.4).
20. **Pending posts**: the member's held-post notice; owners and managers approve or decline in Manage, each post
    drawn whole. Owners and managers **cannot remove a member's post once it is up** (no API route; the portal is not
    changed for this: owner rule "the portal changes for the app only for payments and forum API needs").
21. **No groups on member profiles** (the API sends none). **Signed-in only** (the app has no visitor mode); the
    website's "Sign in to join" states are not built.
22. **Notifications of every group kind open their native screen** (group page, Manage at a section, members, the
    Groups page with invitations; §5.4).
23. **New `LiGlyph` paths** for what the group screens draw (§6.3), drawn from the captures' ink boxes.
24. **Colours and sizes exactly as measured**; the warm greys kept per screen as measured (#E9E5DF on the group page,
    #F4F2EE on About and under lists, #DFDEDA under the Groups tabs); radii as measured (7.5 dp on the Discover card
    and link boxes, 8 dp on dialogs, toasts and the welcome card, 16 dp on sheets and pills). The Medium-weight width
    difference (Android sets 500 runs ~3 % wider than the bundled Roboto Medium, LI-OUT §19) is calibrated on the
    device later, as Home's 14 sp tracking was.
25. **Tests at LinkedIn's frame** (`useLinkedInPhone`, `toImage(pixelRatio: LiLook.refDpr)`): goldens per screen and
    state, unit tests for the repository and controllers against `test/fixtures/groups/`, widget tests for every
    action and the API call it makes; the whole existing suite and every existing golden stay unchanged except where
    §9.3 names a golden that may move and why.
26. **API questions settled**: staff follow `viewer.canInvite` (no Invite when false, although the API would accept a
    staffer's invitation); the app never sends `null` on `PATCH /groups/:slug` (a field left out stays; `''` removes
    `logoUrl`, `coverUrl`, `rules`, `location`, `welcomeNote`) and enforces picture-only uploads itself; a blocked
    reader sees the not-found state.

### 1.2 Further decisions (this contract's; each settles a question the research left open)

27. **Code layout** `lib/features/groups/` (§8 assigns the folders). Names avoid every clash MAP §8.3 lists: the card is
    `GroupSummary`, the page `GroupDetail`, a suggestion `SuggestedGroup`, a standing `GroupStanding` (never
    `GroupStatus`, the search's), the page's widget `GroupPageScreen` in `groups/page/group_page_screen.dart` (never
    `GroupScreen` / `GroupController` / `GroupCard`, the paper group's in `learning_assess/`), the controllers
    `GroupsController` and `GroupFeedController`. *Why:* MAP §8.3's clashes; a grep for one must not find the other.
28. **Reuse the timeline's group enums**: `GroupJoinApproval`, `GroupJoinOutcome`, `GroupSignal` (all in
    `timeline/data/timeline_models.dart`). Home's `GroupSuggestion`/`GroupJoinState` stay Home's and unchanged.
    *Why:* no parallel enums with one meaning; Home's module and its tests stay put.
29. **Weight 500 (Roboto Medium) roles join `LiType`**, and a 14 sp 500 role carries **no tracking** until the device
    calibration (decision 24): `LiType._tracking` returns 0 for weight 500. No existing role is 500, so no Home golden
    moves. *Why:* the group screens measure 500 everywhere (LI-OUT §0, GAPS §1 item 4); the −0.08/−0.17 tracking was
    measured for 400/600 only, and Android sets 500 runs wider, not narrower.
30. **A group page reads fresh** (`GET /groups/:slug` on every open; a 404 with `GROUP.NOT_FOUND` is the not-found
    state) and fans out only by `viewer` (§2.2.9 lists the calls per reader state). Faces are read with `limit=3`;
    suggestions only for a private outsider. *Why:* `viewer` decides everything; 120 requests a minute per route.
31. **The group look sends no timeline signals** (no `noteOnScreen`, `noteExpanded`, `notePhotoOpened`): the website's
    group page sends none. It draws **no panels** (hidden, muted, reported are the timeline's); after "Report post" the
    card stays and the page says the website's off-timeline notice "Thanks. A moderator will look at your report."
    *Why:* hiding and muting are timeline-only on the website; a group lists what the group holds.
32. **`authorIsAdmin` is the list's fact, `groupPinned` the post's.** `ForumJson` reads both (`FeedGroupRef.
    authorIsAdmin`, `FeedPost.groupPinned`); `GroupFeedController` keeps the set of authors its own reads marked admin
    and the card asks it, so a Home read (which never carries `authorIsAdmin`) cannot erase the "★ Admin" line.
    *Why:* API §5.3: `authorIsAdmin` comes only in a `?groupSlug=` list; `groupPinned` on every card of the post.
33. **Pin and unpin, then read page 1 again** (website parity: `usePinGroupPost` awaits the re-read); the strip and the
    menu rows stay disabled until it lands. *Why:* one pin per group; the server orders the list.
34. **Tapping a group card's words expands them in place**, as Home's card does (HOME_TIMELINE decision 11); the post
    page opens from links and notifications as on Home. On the post page a post written to a member group gets
    LinkedIn's group row (LI-OUT §9.2) above the card, and the card there drops its " • in <group>" (the row says it).
    *Why:* one card, one tap rule; LinkedIn's post page names the group once.
35. **Who may comment = the API's rule on every screen** (lead settlement S1, 3 Dec 2026, replacing LinkedIn's
    members-only rule): Comment is live exactly when `TimelineController.canComment(post)` (the post's comment scope;
    a public group's post admits any signed-in reader, member or not, as the website does), greyed and inert
    otherwise; the comment count and the previewed comment show to every reader of the post. Home's card, the post
    page and the group page therefore agree. *Why:* the website and the API let a non-member comment on a public
    group's post (GAPS §2.2 row 7); the app keeps every function the website has, and testers compare the two on
    the same server.
36. **The previewed comment is `latestReply`** (the newest, not LinkedIn's chosen one); a tap on it, its "Like" or its
    "Reply" opens the comments sheet at that comment: `showTimelineComments(context, post, replyId: latestReply.id)`,
    called directly (`CardSheets.comments` is a `CardOpener` with no `replyId`), which brings the comment into view and
    tints it (`comments_view.dart:36-43`); the reply then starts from that row's own Reply in the sheet. The sheet
    cannot open already replying, and its files (`sheets/comments_sheet.dart`, `sheets/comments/**`) belong to no
    builder (§4.8). *Why:* the preview carries no reaction state (`ForumReplyPreviewDto`), so an inline Like could
    neither show nor undo itself.
37. **"+ Follow"** shows while `FeedPost.showFollow` (the reader does not follow the author and is not the author); a
    tap is `TimelineController.follow(item)` and the button leaves. No Unfollow row in the group menu (decision 6's
    rows). *Why:* LinkedIn's card; following is the forum's, already shared through `FollowEvents`.
38. **"Block <name>" stays last in the group post menu** for someone else's post, as on Home (App Store 1.2: every
    place user content is shown keeps a way to block its author). *Why:* beyond decision 6's list; flagged for the lead.
39. **Where the welcome note comes from.** `GroupDto.welcomeNote` is sent only to readers who may manage (API §2.2),
    and the note reaches a new member only as the `group_welcome` notification's body (API §11.2, no actor). So:
    (a) after a `JOINED` answer the app reads `GET /notifications?page=1&limit=20` once and takes the newest row whose
    `type` is `group_welcome` and whose `link` is `/groups/<slug>`; (b) a member opening a group with no note stored
    makes that read **once per group on this device** (remembered even when nothing is found); (c) the note found is
    stored on the device with the row's `createdAt` (`GroupTipsStore`, secure storage, per member and group); (d) the
    full-screen note shows right after the join that found it; the "Welcome to the group" card shows for **14 days**
    after `createdAt` until closed; (e) LinkedIn's admin row shows **the group** (its logo and name, no Message), since
    ICR does not store who wrote the note; managers never get the card (they keep the note in Manage). A member whose
    Community notices are off gets none (no row is written, GAPS §4 row 16). The backend request asks for
    `welcomeNote` for ACTIVE members and its author. *Why:* the only data the API gives a member today.
40. **Every group notice is LinkedIn's toast** (LI-MEM §1.5: a floating white card, info glyph, close X), 4 s, one at a
    time, closable. *Why:* the captured LinkedIn notice; the timeline's snackbar stays Home's.
41. **Every group confirmation is LinkedIn's leave dialog** (LI-MEM §11.3: title, message, grey "Cancel" and the
    action in the same grey, no red). *Why:* the one captured LinkedIn dialog.
42. **Discover tab** = LinkedIn's two-column grid (LI-OUT §3.4) fed by the paged directory `GET /groups` (12 a page,
    the next page near the end), under the website's "Search groups" field (300 ms after the last key), with the
    website's "N groups found"; **no dismiss X** (no route); each card's pill in the reader's state (Join, Requested,
    Joined, Accept). Suggestions stay where LinkedIn draws them (a private group's outsider page) and on Home. *Why:*
    GAPS Q5.
43. **Invitations received** = a section at the top of My groups, drawn only while there is one; `/groups?tab=
    invitations` opens My groups scrolled to it. Not a tab. *Why:* a tab must not come and go (owner, 9 Nov).
44. **The Requested tab's empty state** = LinkedIn's layout with the website's words ("You have no pending requests" /
    "When you request to join a group, your request will appear here until it is reviewed by the group admins.");
    My groups keeps LinkedIn's ("Discover groups"). *Why:* LinkedIn reused its Discover words there; the website's say
    what the tab is.
45. **Default art = the website's stand-ins** (`groupVisuals.tsx`): the cover is two halves #D9CBE7 / #E6DCEF with two
    #BBA8D3 discs (the website's 800 × 200 SVG: discs at x 552 and 752, y 100, r 92, cover-fitted to the box: scaled
    evenly until it fills it, the overflow cut equally from both sides, as its `preserveAspectRatio='xMidYMid slice'`,
    `groupVisuals.tsx:19`; never stretched); the logo a
    #E9E5DF tile with the groups mark #8C8C8C at 60 % of its side (`Icons.groups_rounded`). *Why:* ICR's own art,
    alike on app and website; LinkedIn's cannot be copied.
46. **The members row and the type line's count follow `viewer.canSeeMembers`**: the row (faces, "N members",
    chevron) for members and staff, " • N members" on the type line for everyone else. A Super Admin who is not a
    member sees the outsider's page of that group (Join + more) with "Manage group" and "Edit group" in the more sheet.
47. **The manager's way in**: an owner or manager sees **Manage** (filled) in Invite's place, Share beside it, and
    "Invite people" in the more sheet (when `canInvite`); while `waiting` holds anything, rows "Requests to join" and
    "Pending posts" with their counts sit under the buttons and open those sections; the setup checklist sits under
    the top card. *Why:* LinkedIn's member row with the website's left-rail counts (GAPS Q18).
48. **Members, Admins, Requests, Invited and Blocked are one people page** (`GroupPeopleScreen`, one row widget, each
    list's own actions), owned by the people builder; Manage links to it. *Why:* "lists of one kind look alike"
    (owner, 9 Nov).
49. **Confirmed**: Remove from group, Remove and block, Make owner, demoting an owner, Delete this group, Leave this
    group, Withdraw request. **Not confirmed** (the website's one press, each answered by a toast): Approve, Decline,
    withdrawing an invitation, Unblock, Make manager, making a manager a member, Ignore an invitation, Accept.
    The network rows of a person's ⋮ (§2.11) are the network's: Connect answers with the toast "Invitation sent to
    <name>." (or "You and <name> are now connected."); "Withdraw invitation" (a connection invitation, not a group's)
    asks first with the network's own words ("Withdraw invitation?" / "If you withdraw your invitation to <name>, you
    cannot invite them again for 21 days." / "Withdraw"), then toasts "Invitation withdrawn.".
50. **Role words** (sentence case of the website's "Make {role}"): "Make owner", "Make manager", "Make member"; the
    toast is the website's "{name} is now {role}." with the role label ("Owner", "Manager", "Member").
51. **Invite page words**: title **"Invite people"**, action **"Invite"**, hint **"Search by name"** (the website's;
    LinkedIn's "Invite connections" / "Search connections by name" are false for ICR, which invites anyone with a
    public profile: GAPS Q11). The filters sit behind LinkedIn's filter button (m09). One `POST …/invitations` per
    person, one after another; failures are gathered and named together; the page closes only when every invitation
    went out (WEB §21.4: the website closes whatever happened and shows only the last failure).
52. **LinkedIn words replaced because they are false for ICR**: the create form's Public/Private, Discoverability and
    "Allow members to invite their connections" texts (the website's instead), "Invite connections" (decision 51),
    "Search all of LinkedIn" (decision 2), About's "Anyone on or off LinkedIn can see posts in the group." (the
    website's "Anyone, on or off ICR, can see posts in the group."). LinkedIn's "Learn more" links are dropped.
53. **Links**: the group's address is `AppConfig.sitePage('/groups/<slug>')`; "Copy link" adds the website's tags
    `?utm_source=share_via&utm_medium=copy_link&utm_content=group`; post, message and "Share via…" use the plain
    address. **Every reader of a private unlisted group, its members included,** gets only "Share via…" and "Copy
    link" (the website gives Copy link alone whoever reads: `inside = signedIn && (PUBLIC || listed)`, portal
    `frontend/src/components/groups/GroupShareMenu.tsx:46`; membership does not enter it).
54. **"Send in a private message"** = the app's New message sheet (`showNewMessage(context,
    MessagingLauncher.repositoryOf(context))`: the sheet needs the repository, `new_message_sheet.dart:17`); the
    conversation it starts opens with the group's address already in its box (`DraftStore.save(id, address)`, then
    `MessagingLauncher.openConversation(context, id)`). *Why:* the website's `openCompose({ body })`: pick a person, the words wait.
55. **"Share in a post"** = `openPostComposer(context, initialText: '<group name>\n<address>')`; the box keeps no draft
    for it (the website's `initialBody`); the post is an ordinary timeline post.
56. **The analytics time zone** is the app's existing `viewerTimeZone()` (`notifications/viewer_time_zone.dart`, which
    the notifications list already sends); `tz` is left out when it answers null (the API then counts in Asia/Kolkata)
    and the page names the zone the answer used (`timeZone`). No new package. *Why:* settles GAPS Q13 without a plugin.
57. **Left out**: the website's desktop furniture (left and right rails, the slim title bar, the Analytics rail card),
    the dark "Never miss a post" bell hint and the "Your comments matter" tip (LinkedIn has neither), LinkedIn's
    "Edited" marker (no `editedAt` on thread cards), LinkedIn Learning's courses, Discover's dismiss X.
58. **Home's groups module**: its "Show all" footer and title arrow go (`ModuleCard.onShowAll` becomes optional; the
    other modules are unchanged); its rows open the group natively through the site router (no code change); the
    ask-to-join note's field loses its box border for an underline (owner's no-border rule). **Its Join pill goes
    through the foundation's `joinGroupFlow` / `withdrawRequestFlow` / `leaveGroupFlow`** (settlement S2) with
    `GroupSummary.fromSuggestion(group)`: one join behaviour everywhere (LinkedIn's dialog, "Group successfully
    joined.", the welcome note); the module's own leave and withdraw sentences go. The row's state follows
    `GroupEvents` (source `groups`), which `TimelineController` already hears (§4.3 item 7);
    `TimelineController.joinGroup/leaveGroup` stay for their existing callers and tests.
59. **The drawer row** is a direct `_AccountRow` "Groups" (icon `LucideIcons500.usersRound`) in the drawer's last
    block, **after My Forum and before Settings** (the block reads My Uploads, My Forum, Groups, Settings). *Why:* that
    block is drawn for every signed-in member and for staff (staff get no member accordions, and an accordion opens
    inside `WorkspaceScreen`'s tab strip, which would sit over LinkedIn's own tabs); it holds the member's community
    places (their uploads, their forum posts); Settings stays last as the owner's 12 Nov document has it.
60. **"Post to … Group" in Home's post box** lists `GET /forum/groups/mine` as the website does: "My groups", "My
    chapters", "My councils", a private member group with "Private group: only its members will see it". Choosing one
    fixes the place (audience ANYONE, sent as `groupId` / `chapterId` / `councilId`); drafts are kept per member and
    place (Home's key unchanged); the chosen member group's logo badge is read from `GET /groups/:slug` (cached).
61. **About's Details** also lists the industries, the location and the topics (website data; LinkedIn's Details card
    shows only type and Created). Activity shows only when the glance has at least one new member (website rule).
62. **The Active Group badge** is a chip under the type line once earned (everyone); while not earned, owners and
    managers see the link "Earn an Active Group badge"; either opens a sheet with the two progress rows (WEB §8.5).
63. **Opening a group page does not mark its notices read** (the website's group pages do not call `useMarkSeen`; only
    opening the notice reads it, WEB §18).
64. **Pushed group pages carry their website path** (`SitePlace`), so Android's restore reopens them; the older links
    `?tab=manage` / `?tab=members` open the group page and then Manage / the members page when `viewer` allows (API
    §11.1); `?tab=about` opens the About page over the group page.
65. **The feed**: sort All (`newest`) by default, Recommended (`top`); 10 a page; the next page near the end
    (LinkedIn's endless list where the website has "Show more"); pull to refresh re-reads the group and page 1.
66. **Not found and failures**: a 404 `GROUP.NOT_FOUND` (unknown, deleted or blocked) is the website's "This group is
    not available" state; any other failure shows the API's sentence with "Try again".
67. **Fixtures the capture lacks** (every write's answer, INVITED, BLOCKED, unlisted, held post, welcome note,
    CRITERIA) are **written by hand** from API §2 and §6-§9 under `test/fixtures/groups/written/`, each with
    `_request.source: "hand-written from api_contract.md §<n>"`. Capturing them against the local API is the lead's
    call (GAPS Q19; never against dev).
68. **Empty-state art** = the website's seven group illustrations (`groupIllustrations.tsx`: posts, members, admins,
    blocked, requests, invited, pending) ported to `CustomPaint`, drawn in LinkedIn's 128 dp box; "Discover groups"
    and the welcome screen use the members art, and so does the Requested tab's empty state (LinkedIn draws the same
    picture on both tabs); the invite page's empty state the invited art.
69. **The edited picture is uploaded as PNG** (`dart:ui` encodes PNG only; the website writes JPEG 0.92 for a JPEG):
    cover 4:1 at most 1,776 px wide, logo 1:1 at most 1,024 px; the API shrinks it as usual. Every other number of the
    editor is the website's.
70. **The location field** suggests ICR's cities (`GET /locations/cities`, as the profile's `CityPickerField` reads
    them) and keeps free text (≤ 120 characters).
71. **The compose button** shows at the top, hides on a scroll down and comes back on any scroll up (LinkedIn's return
    was not captured, LI-MEM §10.6: assumed, to check on the device).
72. **The guest footer** is drawn for a reader with no standing (`viewer.status == null`: outsiders, staff) once the top
    card's buttons have scrolled under the toolbar, and goes when they come back.
73. **A My groups row's ⋮**: Share this group, Manage group notifications, Leave this group (LI-MEM §11.2 less the report
    row, with "Manage group notifications" in place of "Update your settings": one function, one name).
74. **Group search results** are group-look cards read by a second `GroupFeedController(search: words)`.
75. **Lists keep the API's order** and are never re-sorted on the phone (GAPS §1 item 5).
76. **Global search**: `SearchKind.group` ("Groups" / "Group") after Events in the chips and in All's order; a paged
    `GroupsSource` over `GET /groups?search=`; a Join pill on its rows (`SearchEnvironment.rowActions`); a `groups`
    place in the feature catalogue ("Groups", opening `/groups`).
77. **`docs/backend-requests/groups.md`** (new) asks for: the welcome note (and its author) for ACTIVE members;
    reporting a group; groups on public member profiles. Nothing in the portal is changed.

### 1.3 The research's open questions, settled

| GAPS § | Question | Settled by |
|---|---|---|
| Q1 | How the group feed reuses Home's card | Decision 5 (adopt; no second controller) |
| Q2 | The drawer row | Decisions 3, 59 |
| Q3 | LinkedIn's welcome note | Decisions 7, 8, 39 |
| Q4 | "Report this group" | Decision 10 (left out), 77 |
| Q5 | What the Discover tab holds | Decision 42 |
| Q6 | Where invitations received go | Decision 43 |
| Q7 | The outsider's page order | Decision 7 (LinkedIn's order, ICR's extras after About) |
| Q8 | "Post to … Group" from Home's box | Decisions 17, 60 |
| Q9 | Comments by non-members | Decision 35 as settled (S1): the API's rule on every screen |
| Q10 | Dialog and notice words | Decisions 8, 40, 41; §2.10 |
| Q11 | The invite screen's words | Decision 51 |
| Q12 | The bell | Decision 9 |
| Q13 | The analytics time zone | Decision 56 |
| Q14 | "My groups" or "Your groups" | Decision 2 |
| Q15 | The Requested tab's empty state | Decision 44 |
| Q16 | Default cover and logo | Decision 45 |
| Q17 | The bottom bar on group pages | Decision 4 (none) |
| Q18 | A manager's way into Manage | Decision 47 |
| Q19 | Fixtures for missing states | Decision 67 |
| Q20 | Keeping the captures | The lead's (S6: copied to a private folder outside every repository) |
| Q21 | Correcting MAP | The lead's (S6: the group's name removed); this file's header marks what is superseded |
| Q22 | Home's "Show all" and module rows | Decisions 3, 58 |
| Q23 | The cover and logo editor | Decision 15 (the whole editor) |
| Q24 | Message and Connect on people rows | Decisions 12, 18 |
| Q25 | Groups on a member's profile | Decisions 21, 77 |
| §3.6 | Last owner | Leave and demotion are offered; the 409 `GROUP.LAST_OWNER` sentence is the toast |
| §3.6 | A person's line | "headline" else "company" (website), on every people row |
| §3.6 | A held post past 14 days | Approve/Decline answer 404 "This post is not waiting for review.": toast it, drop the row |
| §3.6 | Not every group post is a POST | The group look draws discussions, questions, announcements, celebrations as Home's card does |
| §3.6 | Invite and Share as a pair | Without `canInvite` Share takes the row (§2.2.3) |
| §3.6 | Calls per reader state | §2.2.9 |

### 1.4 The lead's settlement of the review's and the research's choices (3 Dec 2026, binding)

Where an item below and an older line elsewhere in this file disagree, the item below wins; the lines it names were
edited to match.

- **S1. Comments follow the API on every screen** (decisions 6 and 35, §2.3.5-2.3.7, §2.6, §5.3, §9.2 edited). A
  non-member may comment on a public group's post wherever it is drawn, as on the website; Comment is greyed only when
  `TimelineController.canComment(post)` is false; the comment count and the previewed comment show to every reader.
  Review choice C is settled by this: the post page needs no group read and no members-only notice.
- **S2. Home's "Groups you may like" joins, withdraws and leaves through the foundation's flows** (review choice A,
  option 2; decision 58 edited). The foundation adds `GroupSummary.fromSuggestion(GroupSuggestion)` to
  `group_models.dart`; the Wiring builder makes `JoinPill` (`timeline/modules/groups_module.dart`) call
  `joinGroupFlow` / `withdrawRequestFlow` / `leaveGroupFlow`. `timeline_modules_test.dart`'s dialog words change with
  it; no golden moves.
- **S3. Kept as written:** the repost box's "+ Follow" through `RepostedPost.showFollow` (choice B); "Block <name>"
  last in the group post menu (choice E, decision 38); sentence case "Make owner" / "Make manager" / "Make member"
  (choice F, decision 50); the welcome note read from the `group_welcome` notice (decision 39, with the backend request
  of decision 77); chapters and councils in "Post to … Group" (decision 60); PNG uploads from the picture editor
  (decision 69: no JPEG encoder is bundled and no package is added); ICR's words where LinkedIn's are false (decisions
  51, 52); no tracking on weight-500 roles until the device check (decision 29); `viewerTimeZone()` for analytics
  (decision 56); the toast's −0.2 tracking (§2.10.6).
- **S4. The seven Page goldens that show a post** (choice D) are made after Card and Page are both in, by the
  integration step of the build (it runs `--update-goldens` on exactly those seven and checks each image by eye
  against LI-OUT/LI-MEM before keeping it).
- **S5. Fixtures** (decision 67): written by hand, never captured; **no builder writes to any database or any running
  API**, local or dev. `groups_data_test.dart` holds every hand-written fixture to the captured one of the same DTO
  where one exists: its keys are among the captured sample's keys, and every key the captured sample always sends is
  present.
- **S6. Research housekeeping** (Q20, Q21): MAP no longer names the LinkedIn group joined for the captures; the
  captures and crops were copied to a private folder outside every repository.

## 2. Screens

Positions are dp from the screen's top-left at LinkedIn's frame (411.43 × 914.29 dp, 24 dp status bar, 24 dp gesture
area), or from a block's top where a line says "+n". Text is size/weight colour ("16/500 #191919"). Every look piece
named here (toolbar, sheet, pill, toast, dialog, row, field) is the kit's (§6.4), so two builders never draw two
versions. A "toast" is §2.10.6, a "dialog" §2.10.7. API calls are `METHOD path` relative to `/api/v1` (API §1).

### 2.0 The frame every group screen shares

- **Status bar** 0-24, white, dark icons. Under a sheet's or dialog's scrim it turns #666666 like the rest.
- **Toolbar** (`LiToolbar`) 24-80, white, never hides, never collapses; a 6.5 dp shadow (17 px: #E5E5E5 #E8E8E8 #EDEDED
  #F1F1F1 #F3F3F3 #F5F5F5 #F6F6F6 #F8F8F8 #F9F9F9 #FAFAFA #FBFBFB #FCFCFC #FCFCFC #FDFDFD #FEFEFE #FEFEFE #FEFEFE over
  white, i.e. black 10 % fading to 0.4 %) drawn **over** whatever lies under it. Leading button 56 × 56 at x 0: back
  (`LiGlyph.toolbarBack`, LinkedIn's flatter toolbar arrow, ink 16.4 × 12.6 #666666, §6.3) or close (`LiGlyph.close`,
  ink 14.9-15.6 #666666). Two placements:
  glyph centre (28, 52.0) on the Groups page, the members page and every Manage page (the create form's close sits in
  a box 4.2 further right, glyph centre (32.2, 52.0), LI-OUT §2.2, §2.18); (28, 48.2) on the group page, About and the
  group search. Title 20.4/500 #191919 at x 72, baseline 59.8 (94 px under the bar's top; device check 4 Dec 2026:
  LinkedIn's titles are 2 % larger and 2 px higher than the 20 sp ones were; SkParagraph draws the words on their
  ascent rounded to a whole dp; 18.6 dp rounds up 0.4 dp at 20 sp, 19.0 dp under 0.1 dp at 20.4 sp, so 20.4 sp
  already sets the words 1 px higher on the same baseline, §6.1). A text action at the right
  (88 × 48).
- **Page grounds**: the group page's gaps #E9E5DF (8 dp between blocks, 7.6 dp between posts); About, Manage and the
  analytics pages are white cards on #F4F2EE with 8 dp gaps; lists (Groups page, members, invite) are white with
  #F4F2EE showing below their last row.
- **No bottom bar** on any group page. Content runs under the transparent gesture area.
- **Sheets** (`showGroupSheet`): LinkedIn's groups shell (LI-MEM §3.1): scrim black 60 %, white, top corners 16 dp, a
  48 dp grip bar with a 48 × 6 #191919 handle (top 21 dp down), rows 48 dp, 24 dp of white under the last row; the
  sheet ends above the gesture area, where the scrim shows. Two row anatomies: **page rows** (more, share, bell,
  manage choices: glyph 24 at x 24 #404040, words 14/500 #666666 at x 56, baseline row top + 29.3) and **post-menu
  rows** (LI-OUT §10: glyph centred in a 48 box at x 0 #404040, words 14/500 #666666 at x 48; 8 dp list padding
  above the 24 dp foot).
- **Toasts** and **dialogs**: §2.10.6, §2.10.7. **Refusals** are read by `code` (API §10) but shown by the API's
  `message` (already in the reader's language).
- **Tablet**: the app's `TabletFrame` centres an 840 dp column; every row stretches to it; the Discover grid keeps two
  columns.

### 2.1 The Groups page (`openGroupsScreen`; LI-OUT §3, LI-MEM §11; WEB §4)

Opened by the drawer's "Groups" row, `/groups[?tab=mine|requested|discover|invitations][&q=]`, the `groups`
notification (invitations) and the global search's "Groups" place.

**Toolbar**: back; title **"Groups"**; at the right the text button **"Create"** 16/500 #404040 (box 88 × 48 flush
with the right edge, ink 344.4-390.5, baseline 57.9; semantics "Create a new group") → `GroupsNav.openCreate`; the
form opens the new group itself.

**Tabs** 80-128 (`LiTabRow`): **"My groups"**, **"Requested"**, **"Discover"**, left-aligned and as wide as their
words plus 12.2 dp each side; 14/500, the chosen one #01754F with a 2 dp (5 px) #01754F underline across its whole
width at 126.1-128.0, the others #404040; a 1 dp **#DFDEDA** divider across the screen at 128.0. Semantics "My groups,
Tab 1 of 3" etc. The pager also swipes. The tabs never come and go. `?tab=requested|discover` opens on that tab;
`?tab=invitations` on My groups scrolled to the invitations; `?q=` on Discover with the words typed and searched.

#### 2.1.1 My groups

Reads `GET /groups/mine?page=1&limit=100` (then `page=2…` while `meta.hasNext`) keeping rows with `viewerStatus
ACTIVE`, and `GET /groups/invitations`; both once per screen open, again after any membership change (§4.1).

1. **Invitations** (only while `invitations` is not empty): a header 51.4 dp, "Invitations (N)" 20/700 #191919 at
   x 12.2, baseline +33.9 (`groups.GroupsPage.invitationsTitle`). Then one row per invitation, newest first (the
   API's order), built on the suggested-group row (LI-OUT §6.3):
   - logo 48 square at (16, +16) (the group's, else the default art); the text column at x 72 to 395.4;
   - the sentence 14/400 #000000 (natural pitch, up to 3 lines) with both names 14/500: **"<inviter> invited you to
     join <group>"**, or **"You were invited to join <group>"** without an inviter (`invitedBy`/`invitedPlain`);
   - a meta line 12/400 #666666: "<N members> · <age>" (age: "just now", "4m ago", "3h ago", "6d ago", then "3 Dec
     2026", WEB §0);
   - when `needsApproval`, 12/400 #666666: **"Accepting sends a request to the group's managers, who decide who
     joins."**;
   - 8 dp under the text, at x 72: **"Ignore"** (text button 16/500 #666666, 32 tall, 12 dp padding) and 8 dp after
     it **"Accept"** (outlined blue pill, 32 tall, 16/500 #0A66C2); the row ends 16 dp under them;
   - a 1 dp #E8E8E8 divider from x 64 to the right edge between rows, full width after the last.
   Logo or name tap → the group page (seeded with the invitation's group). Ignore → §2.10.4. Accept → §2.10.1 with
   `accept: true`. Both pills are disabled while either runs (`GroupsController.busy(slug)`). The row leaves once
   answered.
2. **My groups rows** (LI-MEM §11.1), the API's order (group name A-Z): 76.2 dp, white, one tap target ("<name>, <N>
   members"): logo 48 square at (16, +16); name 16/500 #000000 at x 72, baseline +33.2, one line "…", followed for an
   OWNER or MANAGER row by the role chip ("Owner" / "Manager", 4.9 dp after the name; §6.4 `RoleChip`); "<N>
   members" 14/400 #000000 at x 72, baseline +53.0 ("1 member", comma thousands); ⋮ in a 48 box at (355.4, +16),
   `LiGlyph.more` drawn to a 4.2 × 17.1 #404040 ink (semantics "<name> group more action") → the row sheet (§2.9.5).
   A 1 dp #E8E8E8 divider from x 64 between rows (none under a single row). Row tap → the group page (seeded).
3. **Footer** on #F4F2EE right under the last row: a full-width button 51.8 dp: **"Search"** 14/700 #0A66C2 + **"
   other trusted communities that share and support your goals."** 14/400 #191919, centred, 2 lines, pitch 16.4,
   first baseline +23.3 → the Discover tab with its field focused. #F4F2EE then fills to the screen's foot.
4. **Empty** (no ACTIVE rows; the invitations still show above): LinkedIn's empty state (`LiEmptyState`, LI-OUT §3.3)
   centred in the space below: the members art 128 dp; 16 dp; **"Discover groups"** 24/700 #191919 centred; **"Discover
   trusted groups that share and support your goals."** 14/400 #666666 centred in 304 dp (2 lines, natural pitch);
   24 dp; **"Discover"** outlined blue pill 88 × 32 (48 touch) → the Discover tab. #F4F2EE in the gesture area.
5. **Loading** (first read): a 24 dp spinner (#0A66C2, stroke 2) centred in the tab. **Failed**: the API's sentence
   14/400 #666666 centred, 16 dp, **"Try again"** outlined blue pill → read again.

#### 2.1.2 Requested

The same read's `REQUESTED` rows, drawn as My groups rows without a role chip, with a **"Withdraw"** secondary pill
(32 tall, 1 dp #404040, 16/500 #404040, 12 dp padding) right-aligned 16 dp from the edge and centred on the row in
place of the ⋮ → §2.10.3; the row leaves on success. Empty: LinkedIn's layout with the website's words **"You have no
pending requests"** / **"When you request to join a group, your request will appear here until it is reviewed by the
group admins."** and the "Discover" pill. Loading and failure as 2.1.1.

#### 2.1.3 Discover

1. **Search row** (LI-MEM §6.2 anatomy) 48.4 dp under the tabs: magnifier (`LiGlyph.search`, ink 19.8 #666666) in a
   24 box at x 12.2; an underlined field from x 52.2: hint **"Search groups"** 14/400 #666666, words 14/400 #191919;
   underline 1 dp #404040 from x 52.2 to 407.6 at +37.3; a 16 dp `LiGlyph.close` #666666 at the right while words are
   typed (clears them); a full-width 1 dp #E8E8E8 divider under the row. Arriving with `q`, the words are typed and
   searched at once; otherwise the field is not focused until tapped (or the My groups footer focuses it).
2. **Count line** 32 dp: 12/400 #666666 at x 12.2, centred on the line: **"{N} groups found"** / **"1 group found"** /
   **"No groups found"** (`found`), drawn once the first page is in.
3. **Grid** (LI-OUT §3.4): `GET /groups?page=1&limit=12[&search=<words>]`, 300 ms after the last key (a newer read
   drops an older answer); the next page when the list is within 600 dp of its end: the one that now holds the first
   group not read, since a group taken out (deleted, no longer found) moved the directory up (§4.1). Two columns, cards
   189.7 × 222.5 (the second column 189.3) at x 12.2 and 209.9, 8 dp apart both ways, the first row 12.2 under the
   count line. A card (`DiscoverCard`), from its top-left: white, radius 7.5, a 1 dp #E8E8E8 edge and a 1-2 dp shadow
   (sides #E4E4E4 → #FEFEFE over 4-5 px, below #DDDDDD #EAEAEA #F2F2F2 #F8F8F8 #FCFCFC #FEFEFE); the cover strip 62.1
   tall across the card (the cover centre-cropped, else the default art), clipped by the top corners; the logo 96
   square centred at y 12.2 inside a 1 dp frame of black 8 %; the name 16/500 #1A1A1A centred, one line "…", its box
   177.5 wide, baseline 133.4; "<N> members" 12/400 #666666 centred, baseline 158.9; the pill 165.3 × 32 at (12.2,
   178.3) (touch 170.3-218.3); the card ends at 222.5. The pill (`GroupJoinPill`, look `discover`) by the card's
   standing: none → **"Join"** outlined blue (1 dp #0A66C2, 16/500 #0A66C2, no glyph); REQUESTED → **"Requested"**
   secondary (1 dp #404040, 16/500 #404040, `LiGlyph.clock` 16 before the word); ACTIVE → **"Joined"** secondary with
   `LiGlyph.check` 16; INVITED → **"Accept"** outlined blue. The card's tap opens the group (seeded); the pill runs
   §2.10.1 (Join, Accept), §2.10.3 (Requested) or §2.10.5 (Joined: leave). Groups the reader is in stay in the grid.
   A page of the group read this session gives the standing (it is the fresher after the reader's own join or
   leave); a card read since that gives another (a manager let the reader in, turned the request down, removed or
   invited them) has the page read again quietly, and every pill follows the server's answer (§4.1 `settle`); a read
   that fails is asked again by the next list read.
4. **Empty**: 14/400 #666666 centred 24 dp under the count line: **`No group matches "{search}".`** with words,
   **"There are no groups yet. Start the first one."** without. Loading: the spinner under the count line; a next
   page: a 48 dp row with the spinner. Failed: the API's sentence and "Try again".

### 2.2 A group's page (`openGroupScreen`; LI-OUT §4-§6, LI-MEM §2, §10, §12; WEB §3, §7)

#### 2.2.1 Frame

The toolbar (2.2.2) is fixed; under it one scroll view with pull to refresh (`RefreshIndicator`, colour #0A66C2; it
re-reads the group and page 1) holds, top to bottom: the top card (2.2.3); the sections (2.2.4), each after an 8 dp
#E9E5DF gap; when the reader may read the posts, the pills row (pinned under the toolbar once it reaches it, the
toolbar's shadow falling on it) and the posts (2.2.5). Over the scroll view float the guest footer (2.2.6) and the
compose button (2.2.7). The page is pushed bare (decision 4) with `SitePlace('/groups/<slug>')`.

#### 2.2.2 Toolbar

Back at the (28, 48.2) placement. The rest is a search field look-alike (one tap target 331.4 × 33.1 at (72, 35.4),
LI-OUT §4.1): the magnifier ink 19.8 #666666 in a 24 box at x 76.2, top 35.4; the words at x 101.0, **16/400
#191919** (dark, not a hint), baseline 53.7, one line with "…": **"Search for posts in <group name>"**, or just **"<group
name>"** when the reader may not read the posts (`!viewer.canReadPosts`); an underline 1 dp #666666 from x 72 to 403.4
at 67.4. Tap → the group search (2.8) when `canReadPosts`; inert otherwise.

#### 2.2.3 Top card

| Part | Outsider (no standing), requested, invited, staff not a member | ACTIVE member, manager, owner |
|---|---|---|
| Cover | 80-182.9 (width ÷ 4), full bleed, the cover at `?w=1024`, else the default art (decision 45); tap → the photo viewer on the full picture. Semantics "<name> group cover image". | same |
| Logo | 81.9 white square at (12.2, 142.1), the logo fitted inside (letterboxed on white), no border, no radius; default art when none; tap → the photo viewer. Semantics "<name> group logo". | same |
| Icon row | none | 182.9-230.9: **"View group info"** (`LiGlyph.info`, ink 17.9 #404040) in a 48 box at x 303.2 → About (2.7); **"Manage group notifications"** (`LiGlyph.bell` when `viewer.postNotices`, `LiGlyph.bellOff` when not; ink 17.9 × 19.4 #404040) in a 48 box at x 351.2 → the bell sheet (2.9.2) |
| Name | 24/700 #191919 at x 12.2, 387 wide, top 232.0 (8 under the logo), baseline 257.52; wraps, pitch 28.19 | top 238.9 (8 under the icon row), baseline 264.4 |
| Type line | a button → About: `LiGlyph.groupPeople` ink 16 × 9.9 #404040 at x 12.2, 4 dp, **"Public group"** / **"Private Listed"** / **"Private Unlisted"** 14/500 #191919, then for `!viewer.canSeeMembers` " • " and **"<N> members"** 14/400 #191919; baseline 26.3 under the name's last baseline | the same words without the count (the members row says it) |
| Badge line | when `activity.earned`: the chip **"Active Group"** (§6.4 `RoleChip` look) and a 16 dp `LiGlyph.info` #404040 button (semantics "About the Active Group badge"); when not earned and `viewer.canManage`: **"Earn an Active Group badge"** 14/500 #0A66C2; 24 dp line 4.2 under the type line; tap → the badge sheet (2.9.4) | same |
| Members row | when `viewer.canSeeMembers` (staff) | 48 dp, 4.2 under the type line (or the badge line): three faces 32 dp, step 20.2, later on top, no ring, at x 12.2 (`GET …/members?status=ACTIVE&page=1&limit=3`, ghost avatars until they come, and a ghost for every face without a photo once they have: LI-MEM §2.4, m03; never initials, which the next face would cut); **"<N> members"** 14/400 #1A1A1A 8 dp after the pile, centred on the row; `LiGlyph.chevronRight` ink 6.9 × 13 #404040, ink right edge 395.4. Semantics "<N> members". Tap → the members page |
| Buttons | 48 dp row (pills 32 tall, 8 dp down) 4.2 under the line above; then 4.2 of white | 48 dp row 4.2 under the members row; then 4.2 of white |
| Waiting | REQUESTED or INVITED in a group whose posts the reader may not read: 14/400 #666666 at x 12.2, 387 wide, first baseline 18 under the buttons, 12.2 under the last line: **"Your request is with the group's managers. Its posts open once they approve it."** / **"You have been invited. Accept the invitation to read its posts."**; INVITED with `needsApproval` (from `GroupsController.invitations`) adds 12/400 #666666 **"Accepting sends a request to the group's managers, who decide who joins."** | — |
| Manager rows | — | `viewer.canManage` and `waiting.requests > 0` / `waiting.heldPosts > 0`: one 48 dp row each under the buttons, a full-width 1 dp #E8E8E8 divider above the first: **"Requests to join"** / **"Pending posts"** 14/400 #1A1A1A at x 12.2; the count 14/500 #0A66C2 right-aligned 8 dp before the chevron; `LiGlyph.chevronRight` at the right (ink edge 395.4). Tap → the people page at Requests (`GroupsNav.openPeople(list: requests)`) / the pending posts page (`GroupsNav.openPendingPosts`) |

**The buttons, by `viewer`** (pill looks §6.4; widths: one wide pill x 12.2-354.7, two pills 165.3 each 12.2 apart; the
round more button is a 32 dp circle with a 1 dp #404040 outline holding `LiGlyph.moreHorizontal` (ink 13 × 3 #404040)
in a 48 box at x 359.2, semantics "More options", → the more sheet 2.9.1):

| Reader | Buttons |
|---|---|
| no standing (outsider; staff not a member) | **"Join"** filled wide pill with a 12.95 dp white `LiGlyph.plus`, 5.7 dp, the word 16/500 white, the pair 2 dp left of centre, a ~2 dp shadow (semantics "Join group") → 2.10.1 · more |
| REQUESTED | **"Requested"** secondary wide pill with `LiGlyph.clock` 16 #404040 → 2.10.3 · more |
| INVITED | **"Accept"** filled → 2.10.1 (accept) · **"Ignore"** secondary → 2.10.4 · more |
| ACTIVE, `canInvite`, not `canManage` | **"Invite"** filled (semantics "Invite members to the group") → the invite page · **"Share"** outlined blue (semantics "Share the group") → the share sheet 2.9.3 · more |
| ACTIVE, neither `canInvite` nor `canManage` | **"Share"** outlined blue, wide · more |
| ACTIVE, `canManage` | **"Manage"** filled → the Manage page · **"Share"** outlined blue · more |

A membership call on its way disables every button of the card (`GroupsController.busy(slug)`).

#### 2.2.4 The sections under the top card, in this order

1. **"Set your group up for success"** — `viewer.canManage` and at least one tip left. White section: the title 20/700
   #191919 at x 12.2 (view top +12.2, baseline +33.9); 12.2 under it a horizontal carousel (LI-MEM §2.7's
   `groups_promotions_carousel`) of tip cards starting at x 12.2, 12 dp apart, each 387.4 wide when it is alone and
   359.4 when there are more (the next one's edge shows), snapping one card at a time; all as tall as the tallest; 12
   dp of white under it. A card: white, 1 dp #E8E8E8, radius 8; a 48 dp #F4F2EE disc at (16, 16) with the tip's glyph
   24 #404040; the title 16/700 #191919 at x 72, two lines, pitch 18.75, width = card − 72 − 52.2; the close X
   (`LiGlyph.close` drawn to an 11.4 ink, #404040) in a 40 box at (card right − 52.2, +4.2), semantics "Dismiss"; the
   body 16/400 #1A1A1A from x 16 to card right − 24, 8 under the disc or title, 2 lines with "…", pitch 18.7; 8 under
   it the action as an outlined blue pill 32 (48 touch, 12 dp padding); the card ends 8 under the pill's box. The tips,
   in order, each while its condition holds and it was not dismissed (WEB §15, the website's words):

   | id | When | Glyph | Title / body | Action → |
   |---|---|---|---|---|
   | `approval` | `joinRules.approval == ADMIN` | `settings` | "Save time with automatic member approval" / "Eligible members can join this group without admin approval." | "Set up automatic approval" → 2.16 (`GroupsNav.openJoinRules`) |
   | `welcome` | no `welcomeNote` | `messaging` | "Welcome new members" / "Send new members an automated welcome note when they join." | "Add welcome note" → 2.17 (`GroupsNav.openWelcomeEditor`) |
   | `cover` | no cover | `image` | "Add a cover image" / "A cover image helps people recognise your group at a glance." | "Add a cover image" → the edit form |
   | `location` | no location | `globe` | "Is this group associated with a location?" / "Adding a location helps people nearby find your group." | "Add location" → the edit form |
   | `rules` | no rules | `document` | "Set the tone with rules" / "Rules tell members what the group is for and how to take part." | "Add rules" → the edit form |
   | `industries` | no industries | `trending` | "Add industries" / "Industries help the right people find your group." | "Add industries" → the edit form |
   | `invite` | `memberCount < 5` and `canInvite` | `personPlus` | "Invite people you know" / "Groups grow fastest when their first members invite people they know." | "Invite" → the invite page |
   | `post` | the feed has loaded and holds no post, and `canPost` | `edit` | "Start the conversation" / "Write the first post so new members know what to share." | "Start a post" → the post box (2.2.7) |

   Close → `GroupsController.dismissTip(slug, id)` (stored on the device, §4.5); the card leaves; with none left the
   section goes and comes back only if a tip's condition returns (owner's rule: a done status card goes).
2. **"Welcome to the group"** — an ACTIVE member who does not manage, with a stored welcome note received in the last
   14 days and not dismissed (decision 39). The title as above; the card (LI-MEM §2.7) at x 12.2-399.6, 12.2 under
   the title's view, 1 dp #E8E8E8, radius 8: the **group's logo** 48 square at (16, 16) (in the admin photo's place);
   **"Group admin sent you a welcome note"** 16/700 #191919 at x 72, 255.2 wide, pitch 18.75 (2 lines); the close X as
   the tips' (semantics "Close onboarding suggestion card") → dismissed for good; the note 16/400 #1A1A1A from x 16 to
   card right − 24, 72 under the card's top, 2 lines with "…", the note's line breaks folded into spaces, pitch 18.7;
   8 under it **"View note"** outlined blue pill 94.5 × 32 (12 dp padding) → the welcome screen (2.10.2, no toast);
   the card ends 8 under the pill's box; 12 of white under the card.
3. **"About this group" card** — a reader with no ACTIVE standing (outsider, requested, invited, staff) whatever the
   group's type (LI-OUT §4.3): the title 20/700 #191919 at x 12.2, baseline +33.9; the description 14/400 #1A1A1A from
   +51.4, at most 3 lines at the natural pitch, "…" appended to the last visible character, its own line breaks kept;
   **"This group has no description yet."** 14/400 #666666 without one; a full-width divider 12.2 under the text; the
   48 dp footer **"Show all"** 16/500 #0A66C2 then 7.2 dp then `LiGlyph.arrowRight` #0A66C2 (ink 12.6 × 9.9), the
   words centred on the screen and the arrow hanging after them; semantics "Show all information about this group"
   → About (2.7). For a private outsider it sits after Activity (item 4).
4. **The outsider's cards** — `!viewer.canReadPosts` (an outsider, requested or invited reader of a private group), in
   LinkedIn's order (LI-OUT §6, decision 7): **Activity**, **About this group** (item 3), **connections**, **Member
   highlights**, **Group admins**, **Groups you might be interested in**. Each card is white with the header 20/700
   #191919 at x 12.2, baseline +33.9 (+33.1 on Activity, LI-OUT §6.1; header box 51.4; 39.2 for the last card), and is
   drawn only when it has something:
   - **Activity** (`glance.newMembers ≥ 1`, LI-OUT §6.1): one row, `LiGlyph.connections` drawn to a 14.5 × 13.7 ink
     #56687A at x 12.95, **"+{N} members in the last week"** ("+1 member in the last week") 14/400 #191919 at x 32,
     baseline +65.9; the card ends 16 under the row's baseline.
   - **"{N} connections in this group"** / **"1 connection in this group"** (`connections.count ≥ 1`; WEB §7.6 item
     3): one row, at least 48 dp: up to three faces (the face pile of the members row) at x 12.2, then 8 dp, the
     website's sentence 14/400 #1A1A1A, up to 2 lines: **"{first} is a member"**, **"{first} and {second} are
     members"**, **"{first}, {second} and {others} other connection(s) are members"**, **"{first} and {others} other
     connection(s) are members"** (`knownOne`, `knownTwo`, `knownTwoMore`, `knownMore`; first names). A face's tap opens
     that profile. 12.2 of white under the row.
   - **"Member highlights"** (`glance.highlights` not empty): up to three rows in the Activity row's anatomy with
     `LiGlyph.groupPeople` #56687A and the website's sentences: **"{N} attended {value}"**, **"{N} works at {value}"** /
     **"{N} work at {value}"**, **"{N} works in {value}"** / **"{N} work in {value}"** (location and industry; an
     industry key shown by its label).
   - **"Group admins"** (`admins` not empty): the admin rows of 2.7.1, three, then **"Show {N} more admins"** /
     **"Show more admins"** (2.7.1).
   - **"Groups you might be interested in"** (`GET /groups/suggestions?limit=6`, this group dropped, up to 5 rows;
     LI-OUT §6.3): a row 124.2: the logo 48 square at (16, +16); the name 16/500 #000000 at x 72, baseline +33.1, up to
     2 lines (pitch 18.67); "<N> members" 14/400 #000000 at x 72, baseline +52.9; the pill 88 × 32 at (72, +72)
     (`GroupJoinPill`, look `secondary`: "+ Join" with `LiGlyph.plus` 12.95 #404040, 16/500 #404040, 1 dp #404040; its
     other states as 2.1.3, as wide as their words: LinkedIn's 88 is "+ Join"'s, and "Joined" or "Requested" with its
     glyph would be cut to "Join…" or "Req…" in it); a 1 dp #E8E8E8 divider from x 64 between rows. Row tap → that
     group's page.
5. **The pills row and the posts** — `viewer.canReadPosts` (2.2.5).

#### 2.2.5 Pills and posts

- **Pills row** 48 (LI-OUT §4.4): **"All"** (chosen: fill #01754F, 43.4 × 32 centred in its 48 dp box at x 12.2, 16/500
  white) and **"Recommended"** (white, 1 dp #B2B2B2, 16/500 #404040, 133 × 32 at x 68.2), 8 dp between their boxes;
  the chosen one is the filled one (a fill swap, no tick); semantics "View all group posts" / "View recommended group
  posts"; a full-width 1 dp #E8E8E8 divider under the row. It pins under the toolbar once scrolled there (80-128 with
  the divider at 128). A tap → `GroupFeedController.setSort` (page 1 again; the list keeps its posts until the answer).
- **Posts**: `GET /forum/threads?groupSlug=<slug>&sort=newest|top&page=N&limit=10`, drawn as the group look of
  `LiPostCard` (2.3), the first right under the pills' divider, 7.6 dp #E9E5DF between posts; the pinned post first
  (the API's order). The next page when the list is within 600 dp of its end (the one that now holds the first post
  not read, since a post that left, deleted or its author blocked, moved the list up: §4.2); a 48 dp row with the
  spinner while it comes; a failed next page waits 10 s before the scroll may ask again.
- **First read**: a 24 dp spinner 48 dp under the pills. **Failed**: the API's sentence 14/400 #666666 centred, "Try
  again" pill. **Empty**: a white block, 32 dp padding top and bottom: the posts art 128, 16 dp, **"No posts to show"**
  24/700 #191919 centred, 8 dp, **"Be the first to post in this group."** (`canPost`) or **"Nothing has been posted
  in this group yet."** 14/400 #666666 centred.
- **Pin offer**: while `viewer.canManage`, the list is not empty and no post carries `groupPinned`, the first post
  (unless it is held) carries the "Pin this post" strip (2.3.2).

#### 2.2.6 Guest footer (LI-OUT §4.6)

For `viewer.status == null` (decision 72), once the top card's buttons row has scrolled under the toolbar: a 1 dp
#E8E8E8 divider at 833.9 and a white bar 833.9-890.3 (56.4) fixed above the gesture area (posts show under the
gesture area): the logo 32 square at (12.2, 846.1); the words 14/400 #1A1A1A at x 52.2-303.2, up to 2 lines, pitch
16.38 (baselines 859.43 / 875.81): **"Join group to receive updates, add comments and create posts."** (PUBLIC, and
any reader who already reads the posts: staff in a private group) / **"Join group to see what members are talking
about."** (PRIVATE while `!viewer.canReadPosts`); **"Join"** filled pill 88 × 32 at (311.2, 846.1)
with a 12.95 dp white plus and a stronger shadow (below #CACACA → #FEFEFE over 17 px). The bar and its pill both run
2.10.1 (semantics "Join group"). It leaves when the buttons row scrolls back into view or the reader gains a standing.

#### 2.2.7 The compose button and posting (LI-MEM §2.10, §9)

- `viewer.canPost`: a 56 dp circle #0A66C2 at (339.4, 818.3) (16 dp from the right edge, 40 from the screen's foot),
  Material's resting elevation 6 (below #C9C9C9 → #E7E7E7 at 6 dp → #FEFEFE at 13 dp; sides #E5E5E5 → #FEFEFE over
  7 dp), holding `LiGlyph.edit` white (ink 18.3); semantics "Start a post in this group". Shown at the top; hidden
  while the list scrolls down; back on any scroll up (decision 71).
- Tap → `GroupsNav.composeInGroup(context, group)` = `openPostComposer(context, place: <the group as FeedGroupRef with
  its logo>, placeNotice: viewer.postsHeld ? heldHint : null)` (2.21). The answer (`FeedPost?`):
  - `heldForGroup` → toast **"Your post is waiting for the group's managers. You will be told when it is visible."**;
  - otherwise → toast **"Posted to the group."**;
  - either way `GroupFeedController.insertOwn(post)` puts it first after the pinned post (the author's held post shows
    "Waiting for the group’s managers" on its time line), and the setup tip `post` goes.
- The website's caption under its box, `heldHint` = **"Posts in this group are reviewed by its managers before the
  group sees them."**, is the box's `placeNotice` (2.21).

#### 2.2.8 Loading, not found, failure

- **Opening**: with a seed (`GroupSummary` from a list), the top card draws from it at once (no buttons row) and a
  24 dp spinner sits 48 dp under it until `GET /groups/:slug` answers; without one, the toolbar (the field showing
  nothing) and a centred spinner. A page of the group read earlier this session is drawn at once instead (and read
  again quietly) while the seed's standing agrees with it; a seed that gives another standing puts it aside (§4.1
  `seed`), so the old standing's buttons are never live.
- **404 `GROUP.NOT_FOUND`** (unknown, deleted, or the reader is blocked; API §4.1): the toolbar (back only, no field)
  and LinkedIn's empty state: the posts art, **"This group is not available"** 24/700, **"It may have been removed, or
  the link may be wrong."** 14/400 #666666, **"See all groups"** outlined blue pill → back to the Groups page when it
  lies right under this page (the reader came from its lists), else the Groups page in this page's place (a link, a
  notice: `GroupsNav.openGroups(context, replace: true)`), so there are never two. The slug's cached summary leaves
  every list (§4.1).
- **Other failures**: the API's sentence and "Try again" (reads the group again).

#### 2.2.9 What a group page reads, per reader state

Every read below goes once per page open (and again on pull to refresh); none is polled. Relations for the cards'
authors go through `TimelineController.relationOf` (batched, ≤ 50 ids, cached).

| Reader | Reads |
|---|---|
| any | `GET /groups/:slug` |
| `canReadPosts` | `GET /forum/threads?groupSlug=&sort=newest&page=1&limit=10` (then pages, sorts) |
| `canSeeMembers` | `GET /groups/:slug/members?status=ACTIVE&page=1&limit=3` (the faces) |
| `!canReadPosts` (private outsider, requested, invited) | `GET /groups/:slug/glance`, `GET /groups/suggestions?limit=6` |
| ACTIVE, not managing, no welcome note stored, never checked on this device | `GET /notifications?page=1&limit=20` once (decision 39) |
| INVITED | `GET /groups/invitations` when the controller has not read it this session (for `needsApproval`) |
| `canManage` | nothing more (the counts are `waiting`; the setup tips read the group and the feed already read) |

### 2.3 The group post card: `LiPostCard(look: PostCardLook.group)` (LI-OUT §5, LI-MEM §10; WEB §10.1)

Drawn only under a `GroupCardContext` (§5.3), which the group page and the group search provide. It draws
`TimelineController.postById(post.id)` as Home's card does, so every action on any copy shows here at once. Positions
are dp from the card's top unless named; T = the photo's top.

#### 2.3.1 "Pinned by admin" (when `post.groupPinned`)

A 39.6 dp row: `LiGlyph.pin` (ink 17.1 × 21.3, #666666) in a 24 box at x 12.2, centred on the row; **"Pinned by
admin"** 14/400 #1A1A1A, its ink from x 45.3 (its view at 44.2), baseline +25.16; at the right the post's ⋮ (a 40 × 39.6 box at x 371.4,
`LiGlyph.more` ink 3 × 13 #404040, semantics "Post options"). Then a 1 dp #E8E8E8 divider inset 12.2 both sides. The
header below is 64 dp with the photo 8 dp under the divider (T = +8 of the header), has no ⋮ of its own, and its
"+ Follow" box sits at x 319.6 (37.7 tall from the header's top).

#### 2.3.2 "Pin this post" strip (the website's, in LinkedIn's look)

On the post whose id is `GroupCardContext.offerPinPostId` (the first post while nothing is pinned, no search is typed
and the reader manages), unless it is held: a row at least 48 dp tall: `LiGlyph.pin` #666666 in a 24 box at x 12.2,
centred; **"Highlight this post by pinning it at the top."** 14/400 #666666 from x 45.3 to 8 dp before the pill, up to
2 lines at the natural pitch; **"Pin this post"** secondary pill (32 tall, 1 dp #B2B2B2, 16/500 #404040, 12 dp
padding) right-aligned 12.2 from the edge, centred on the row, at 40 % while `GroupCardContext.pinning`; 12 dp of
padding above and below the words; a 1 dp #E8E8E8 divider inset 12.2 under the row. The pill →
`GroupCardContext.onPin(context, post, pin: true)`. The regular header follows (72 dp, with its ⋮).

#### 2.3.3 Header (72 dp; LI-OUT §5.2, LI-MEM §10.3)

- Photo 48 circle at (12.2, 12.2) (T = +12.2); the photo and the name open the profile (`TimelineNav.openProfile`).
- Text column from x 68.2 to 8 dp before "+ Follow", or before the ⋮ box without it (to 12.2 from the right edge with
  neither).
- **Name** 16/700 **#404040**, one line "…", baseline T + 14.86; then **" • 2nd"** 12/400 #666666 (bullet 2.7) **on the
  name's baseline** (Home lifts it), from `TimelineController.degreeLabelOf(author.id)` (none while unknown).
- **Headline** 12/400 #666666, one line ending " …", baseline T + 31.62 (the author's `headline`).
- **Third line**, baseline T + 48.0 (T + 31.62, the headline's, when the author has none, as Home's card moves its time
  row up; the head keeps its 72 dp, as Home's keeps the photo's), 12/400 #666666: when
  `GroupCardContext.isAdminAuthor(author.id)`, first a filled
  star (`LiGlyph.starFilled`, ink 14.5 #56687A) and **"Admin"** 12/700 #56687A, then " • " — **once** (LinkedIn's second
  "Admin" is not drawn, decision 6); then the age ("now", "25m", "21h", "3d", "2w", "4mo", "1yr": `postAge`), " • ", and
  the audience glyph at a 9.1 dp ink, #666666: `LiGlyph.globe` in a public group, `LiGlyph.lock` in a private one; then
  " • Awaiting review" (`pending`) or " • Waiting for the group’s managers" (`heldForGroup`). No " • in <group>". The
  line's semantics: "Admin • 2 days ago • Visible to anyone on or off ICR" / "… • Visible to group members only".
- **"+ Follow"** (while `showFollow`, never on the reader's own post): a text button, box 91.8 × 46.1 at (279.6, 0)
  (its right edge fixed; at least 91.8 wide, wider only when a large font size needs it, never overflowing):
  `LiGlyph.plus` ink 12.95 #0A66C2 at x 293.3, 7.2 dp, **"Follow"** 16/500 #0A66C2 (baseline T + 17.1); semantics
  "Follow <name>" → `TimelineController.follow(item)`; the button leaves once the answer comes.
- **⋮** (no pinned row above): a 40 × 40 box at (371.4, 4.2), `LiGlyph.more` ink 3 × 12.2 #404040, semantics "Post
  options" → `CardSheets.of(context).menu` (the group menu, 2.4). **No X.**

#### 2.3.4 Words and media

- The words start at the header's foot: **14/400 #1A1A1A at an 18.29 dp pitch** (height 1.3064; Home's is 17.5), first
  baseline +19.43, x 12.2 to 399.2; three rows, then **"…" and "more" both #666666** (Home keeps "…" dark); links,
  #hashtags and @mentions 14/700 #0A66C2; a discussion's title as Home's `bodyTitle` at this pitch. A tap on the words
  expands them in place (decision 34) with **no `noteExpanded`**; links keep their own taps.
- After the last line: 12.6 dp to a picture, a video, a document, an article, a poll or a repost's box; 8.4 dp to the
  counts line when nothing follows.
- Photos, video, document strip, article, certificate and poll are Home's widgets in Home's positions (full bleed; the
  counts line starts right at a picture's foot), with no `notePhotoOpened`.
- **A repost with words** (LI-MEM §10.7): the original in a bordered box: 1 dp #E8E8E8, radius 7 on the stroke's centre
  line, x 11.8-399.6, its top 12.6 under the reposter's last baseline; inside, the original's head (67.4 dp): photo
  40 circle at (19.8, +8); name 16/700 #404040 (baseline +14.9) with " • 3rd+" 12/400 #666666 on its baseline;
  headline 12/400 #666666 (+31.6); time line "3mo • " + globe 12/400 #666666 (+48.0; +31.6 when the original's author
  has no headline, the head keeping its 67.4 dp); "+ Follow" at the box's top right
  (91.8 × 37.7, the word ending 12.2 inside the box) while `repostOf.showFollow` (a field the foundation adds, §4.3
  item 9: `RepostedPost` carries no follow state today), a tap `TimelineController.setFollowing(repostOf.author,
  true)`; no ⋮; then the original's words 14/400
  #1A1A1A from x 19.8 at the 18.29 pitch, three rows with "… more" #666666; then its picture across the box's inside
  at its own aspect, the border running down its sides. A repost of something gone keeps Home's
  `RepostGoneBox` inside the same border. A wordless repost in a group's list is drawn as Home draws one.

#### 2.3.5 Counts line (44.2 dp; drawn when there is a reaction or the right side has words)

- Left, one tap target (semantics "<N> reactions") → the reactions sheet: `ReactionFaces` (16 dp, step 12, most used
  first, ≤ 3) at x 12.2, then 5.7 dp after the faces' visible discs (4.95 dp after their 16 dp boxes), the total
  **14/400 #666666** (comma thousands), centred on the row.
- Right, right-aligned to 399.2, 14/400 #666666: **every reader** reads **"<N> comments • <N> reposts"** (each part
  only when above 0; "1 comment", "1 repost"; settlement S1). The comments part is a tap target (the comments
  sheet).
- Then a 1 dp #E8E8E8 divider inset 12.2 both sides. With no counts line there is no divider: the bar starts 8.4 under
  the last baseline (or right under a picture).

#### 2.3.6 Action bar (44.2 dp; four equal columns of a quarter of the width each)

Each column: the glyph in a 16 dp box centred, its top at +5.7 (`LiIcon(…, size: 16)`, #404040; inks like 14.1 ×
14.9, comment 14.1 × 13.7, repost 12.2 × 15.2, send 14.9 × 14.9); the word **12/500 #404040** centred, baseline +34.6.

| Column | Enabled | Disabled |
|---|---|---|
| **Like** | always (a pending post answers `reactionsOpenAfterApproval`). A tap likes or takes back; a 450 ms hold opens Home's six reactions (Love and Funny where the server takes them). Once reacted, the glyph is the reaction's 16 dp badge and the word its name ("Celebrate", "Support", "Love", "Insightful", "Funny") in its ink (`reactionInk`). | — |
| **Comment** | `TimelineController.canComment(post)` → the comments sheet (any reader, S1) | glyph and word **#C6C6C6**, inert, semantics "Comment, unavailable" |
| **Repost** | `post.repostable` → Home's repost sheet | #C6C6C6, inert (a private group's post, a held or pending one) |
| **Send** | always → Home's Send sheet | — |

The reader's own post keeps Home's "N impressions" row under the bar when `impressions` is sent.

#### 2.3.7 The previewed comment (every reader, settlement S1; LI-MEM §10.5)

When `post.latestReply != null`: right under the bar, no divider, 16 dp of padding on
top: the commenter's photo 32 circle at x 16; a column from x 56 to 387.4: the name **14/500 #1A1A1A** + " • 2nd" 12/400
#666666 (bullet 2.7, degree from the relations); the headline 12/400 #666666, one line "…"; the excerpt 14/400 #1A1A1A
at the natural 16.4 pitch, mentions and hashtags 14/700 #0A66C2, at most 3 lines; a picture-only comment draws its
picture 120 dp tall (radius 8, its own aspect, ≤ 255 wide), a file its name 14/400 #666666; then a 48 dp actions row:
**"Like"** 12/500 #666666 inked from x 57.5 (its words set at 56.8), a 1 × 16 #E8E8E8 rule 8 dp after its box (x 88),
**"Reply"** 12/500 #666666 at x 97.1, baseline row top + 28.5. Measured: 160 dp for a three-line comment (16 + 19.4 + 16.4 + 3 × 16.4 + 11.0 + 48). The
preview, its "Like" and its "Reply" all open the comments sheet at that comment
(`showTimelineComments(context, post, replyId: …)`, decision 36; no box focus: the sheet's own row starts the reply).

#### 2.3.8 What the group look leaves out

No line above the post, no X, no panels, no "in <group>", no timeline signals, no "Not interested" or "Hide posts by".
Report post leaves the card in place; the page says "Thanks. A moderator will look at your report."

### 2.4 The group post menu (`showTimelinePostMenu` under a `GroupCardContext`; LI-OUT §10)

The groups shell with **post-menu rows** (glyph centred in a 48 box at x 0, #404040; words 14/500 #666666 at x 48;
rows 48; 8 dp of list padding, 24 under the last row). Rows, in this order, each only when its condition holds:

| Row (key) | Glyph | When | Does |
|---|---|---|---|
| "Save" / "Unsave" (`menu:save` / `menu:unsave`) | `bookmark` / `bookmarkFilled` | always | `toggleSave` (Home's words after it) |
| "Share via" (`menu:share-via`) | `share` | always | Home's branch of `_run`: `nav.share(context, '', postUrl(shown, medium: 'native'))` (`post_menu_sheet.dart:157`) |
| "Copy link to post" (`menu:copy-link`) | `link` | `member` | `TimelineNav.copyLink(postUrl(post, medium: 'copy_link'))`, toast "Link copied" |
| "Pin to top of group" / "Unpin from top of group" (`menu:pin` / `menu:unpin`) | `pin` | `manager`, the post neither held nor pending | `onPin(pin: !post.groupPinned)`; disabled while `pinning` |
| "Edit post" (`menu:edit`) | `edit` | the reader's own POST, not locked, not a wordless repost | Home's edit (`openPostComposer(editing:)`) |
| "Who can comment on this post?" (`menu:who-can-comment`) | `comment` | the reader's own, the LinkedIn pass | Home's sheet |
| "Delete post" (`menu:delete`) | `trash` | the reader's own | Home's confirmation, `deletePost` (the post leaves the group's list) |
| "Report post" (`menu:report`) | `flag` | someone else's | `TimelineNav.report`; then toast "Thanks. A moderator will look at your report." |
| "Block <name>" (`menu:block`) | `block` | someone else's | Home's `confirmBlock` (decision 38) |

A pin or unpin: `POST` / `DELETE /groups/:slug/posts/:threadId/pin` → 200 `{ pinned }` → toast **"Post pinned to the top
of the group."** / **"Post unpinned."** → the feed reads page 1 again (decision 33). A 404 (the post is no longer up)
→ toast "This post is not in this group." and page 1 again.

### 2.5 The post page's group row (`TimelinePostScreen`; LI-OUT §9.2)

For a post whose `group.kind` is a member group: a 40 dp row above the card: `LiGlyph.groupPeople` (ink 24 × 16.4,
#666666) in a 24 box at x 12.2, centred; the group's name 14/400 #1A1A1A inked from x 45.3 (its view at 44.2), baseline
+25.5, one line "…"; a
1 dp #E8E8E8 divider inset 12.2 under it; semantics "<group name>"; tap → `TimelineNav.openPath(group.sitePath)` (the
native page). The card on that page then leaves out its " • in <group>". Chapters and councils keep the card's place
line and get no row. Everything else on the post page is Home's (comments, box; the API's comment rule).

### 2.6 What a card's actions do on a group page, by reader

| | Outsider of a public group | Requested / invited (public) | Member | Manager / owner | Staff (not a member) |
|---|---|---|---|---|---|
| Like, reactions, Send, Save, Share via | yes | yes | yes | yes | yes |
| Comment | when the post's scope admits (S1) | same | same | same | same |
| Comment count, previewed comment | yes (S1) | yes | yes | yes | yes |
| Repost | when `repostable` (a public group's post) | same | same | same | same |
| Copy link to post | no | no | yes | yes | no |
| Pin / Unpin, the strip | no | no | no | yes | yes (`canManage`) |
| "+ Follow" | while `showFollow` | same | same | same | same |

### 2.7 About this group (`openGroupAbout`; LI-OUT §8, decision 18)

Toolbar: back (48.2 placement), title **"About this group"**. White cards on #F4F2EE, 8 dp apart, the first right under
the toolbar; each card: 12.2 side padding, header 20/700 #191919 with its baseline 33.2-33.9 under the card's top,
body 14/400 at the natural 16.38 pitch, the card ending 16.4 under its last baseline; nothing is clamped. It draws the
`GroupDetail` it is given and reads only the glance (Activity) and, when asked, the whole admins list.

1. **Description**: header "Description"; the description 14/400 #1A1A1A, a blank line between paragraphs, or "This
   group has no description yet." 14/400 #666666.
2. **Details**: header "Details"; label / value pairs, label 14/400 #1A1A1A, value 14/400 #666666, label → value
   baseline step 23.6, value → next label 31.6, each only when it applies:
   - "Public" / "Anyone, on or off ICR, can see posts in the group." · or "Private" / "Only members can see posts in
     the group.";
   - (private only) "Listed" / "It appears in search and suggestions." · or "Unlisted" / "Only people with the link or
     an invitation can find it.";
   - "Industry" / the industries' labels joined by ", " (`industryLabel`);
   - "Location" / the place;
   - "Topics" / "#hvac · #audits";
   - "Created" / "Nov 2026" (short month and year).
3. **Activity** (the glance has `newMembers ≥ 1`): as 2.2.4 item 4.
4. **Rules** (when set): header "Rules"; the rules 14/400 #1A1A1A, line breaks kept.
5. **Posts require approval** (when `postApproval`): header "Posts require approval"; "Members’ posts require admin
   approval before they become visible to others." 14/400 #1A1A1A (no "Learn more").
6. **Group admins** (when `admins` is not empty), §2.7.1.

#### 2.7.1 Admin rows (shared with the outsider's card; LI-OUT §6.2)

A row 64.4 (one-line subtitle) or 73.9 (two lines), one tap target (the profile; semantics "<name>, <Owner|Manager>,
<line>"); the lockup starts 4.2 under the row's top: a 40 dp photo box at x 16 with a 36 dp circle centred in it (ghost
when none); the name 16/500 **#000000** at x 64, baseline lockup + 17.5; the role chip 4.9 after the name ("Owner" /
"Manager": fill #E8E8E8, radius 4, 19.4 tall, top lockup + 1.2, 4.5 dp padding, 14/500 #171717); the line (headline
· company, or whichever exists) 14/400 #000000, up to 2 lines, first baseline 19.4 under the name's, pitch 16.38, to
x 343.2; a message button (a 32 dp circle with a 1 dp #404040 outline around `LiGlyph.send` ink ≈ 14.5 #404040,
centre (379.4, lockup + 24), touch 48 at x 355.4, semantics "Message") → `TimelineNav.openMessages(userId:)`, not on
the reader's own row; a 1 dp #E8E8E8 divider from x 64 to the right edge between rows. Three rows show; with more, a
full-width divider and a 48 dp row **"Show {N} more admins"** (N = `admins.length − 3` when fewer than 6 came back) or
**"Show more admins"** (when 6 came back) 16/500 #0A66C2, 8 dp, `LiGlyph.chevronDown` ink 17.1 × 8.8 #0A66C2, the words
centred on the screen, baseline +30.1; semantics "Show {N} more admins that manage this group". It expands in place to
every row of `admins`; when 6 came back and the reader `canSeeMembers`, it first reads `GET /groups/:slug/members?
status=ACTIVE&admins=true&page=1&limit=100` and shows them all.

### 2.8 Search in this group (`openGroupSearch`; LI-OUT §11)

- Toolbar: back (48.2 placement); a bare text field at x 56-355.4, y 35.8-67.8: hint **"Search"** 16/400 #666666 (ink
  from 56.8, baseline 57.9), words 16/400 #191919, no magnifier, no underline, focused with the keyboard up; the
  toolbar's shadow.
- Under it, while no search has run or the words are being changed: **"Search posts in this group"** (a 56 dp row
  filled #F9FAFB: 14/500 #191919 at x 16.4, baseline +27.43; **"Search in <group name>"** 12/400 #3E3F3F, baseline
  +44.57) → runs the search (so does the keyboard's search key); a full-width 1 dp #E8E8E8 divider; **"Search all of
  ICR"** 14/500 #0A66C2 at x 16.4 in a 48 dp button (baseline +28.57) → `GroupsNav.searchAll(context, words)`.
- Results: a second `GroupFeedController(slug, search: words)` reads `GET /forum/threads?groupSlug=<slug>&sort=newest&
  page=N&limit=10&search=<words>` (one string, API §5.1); group-look cards on #E9E5DF, 7.6 apart, paged as the feed,
  under a `GroupCardContext` with no pin offer.
- Nothing found: 48 dp under the toolbar, centred: **"No posts match “{words}”"** 16/500 #191919 and **"Try other
  words, or clear the search to see every post."** 14/400 #666666. Changing the words brings the two rows back.
- Loading: the spinner; failure: the API's sentence and "Try again".

### 2.9 Sheets (the groups shell, page rows: glyph 24 at x 24 #404040, words 14/500 #666666 at x 56)

#### 2.9.1 The group page's more sheet (the round "•••"; LI-OUT §7, LI-MEM §3.2)

| Reader | Rows, in order (key `group-sheet-row:<id>`) |
|---|---|
| no standing | "Share this group" (`forward`, `share`) → 2.9.3; staff (`canManage`) add "Manage group" (`settings`, `manage`) → Manage and "Edit group" (`edit`, `edit`) → the edit form |
| REQUESTED | "Share this group"; "Withdraw request" (`leave`, `withdraw`) → 2.10.3; staff (`canManage`) add "Manage group" and "Edit group" (decision 46: the API answers `canManage` for staff whatever their standing, and the website offers both on the flag) |
| INVITED | "Share this group"; staff (`canManage`) add "Manage group" and "Edit group" |
| ACTIVE, not managing | "Manage group notifications" (`bell`, `notifications`) → 2.9.2; "Leave this group" (`leave`, `leave`) → 2.10.5 |
| ACTIVE, `canManage` | "Invite people" (`personPlus`, `invite`, when `canInvite`) → the invite page; "Edit group" (`edit`); "Manage group notifications"; "Leave this group" |

#### 2.9.2 "Manage notifications about <group name>" (LI-MEM §5, decision 9)

Opened by the bell under the cover, the more sheet and a My groups row. The title 18/500 #191919 at x 24 right under
the grip bar (a 24 dp view, one line "…"). Two rows, the whole row a radio target: **"All"** (`LiGlyph.bellRinging`,
ink 21.7 × 20.2) with **"Be told when someone posts in this group."** and **"Off"** (`LiGlyph.bellOff`, ink 19.4) with
**"No notifications about new posts."**; label 16/500 #404040 at x 64, sub-line 12/400 #666666 directly under, row 54.1;
a radio at x 355.4 (32 view): a 20 dp ring 2 dp #404040, or #01754F with a 10 dp #01754F dot (3 dp of white between)
for the chosen one, centre x 371.4. The chosen row is `viewer.postNotices`. The other row → `PUT /groups/:slug/
notifications { posts: true|false }` → 200 `{ posts }` → the sheet closes, the bell icon follows, toast **"You will be
told of new posts in this group."** / **"You will no longer be told of new posts in this group."**. The chosen row only
closes the sheet. A refusal leaves the sheet open and toasts the API's sentence. From a My groups row (no `viewer` in
the list's card), the sheet first reads `GET /groups/:slug`, also when a page of the group was read earlier this
session (the bell may have been changed on the website since): a spinner row until it answers, the two rows only then
(`showGroupBellSheet(…, fresh: true)`; a quiet read that fails draws them from the page held). If that read fails, the
sheet shows the API's sentence 14/400 #666666 at x 24 with an outlined blue "Try again" pill under it
(`group-bell-failed`, `group-bell-retry`); a 404 `GROUP.NOT_FOUND` shows "This group is not available" and no Try
again.

#### 2.9.3 Share (LI-MEM §8, decisions 11, 53-55)

| Row (key `group-share:<id>`) | Glyph | Does |
|---|---|---|
| "Share in a post" (`post`) | `edit` | `GroupsNav.shareInPost(context, '<name>\n<address>')` → `openPostComposer(context, initialText:)` |
| "Send in a private message" (`message`) | `send` | `GroupsNav.sendInMessage(context, address)` → `showNewMessage(context, MessagingLauncher.repositoryOf(context))` → `DraftStore.save(id, address)` → `MessagingLauncher.openConversation(context, id)` |
| "Share via…" (`via`) | `share` | `TimelineNav.share(context, name, address)` |
| "Copy link" (`copy`) | `link` | `TimelineNav.copyLink(context, address + tags)` → toast "Link copied to the clipboard." (failure "The link could not be copied.") |

A private unlisted group, for every reader (members included, the website's `inside` rule, decision 53): "Share
via…" and "Copy link" only.

#### 2.9.4 The Active Group badge (WEB §8.5)

Title 18/500 #191919 at x 24: **"Active Group"** (earned) or **"Earn an Active Group badge"**; 8 dp; **"A group earns the
Active Group badge when at least {posts} posts from {people} different people go up in {days} days. Everyone who
visits the group sees it."** 14/400 #666666 (x 24-387.4); two rows 16 dp apart: **"Posts"** / **"People posting or
commenting"** 14/500 #191919 with **"{value} of {target}"** 14/400 #666666 at the right (the value held to the target)
and under it an 8 dp bar (track #E8E8E8, fill #01754F, radius 4); when `viewer.canPost`, a filled blue pill **"Start a
post"** (x 24-387.4, 32 drawn in 48) → closes and opens the post box (2.2.7).

#### 2.9.5 A My groups row's ⋮ (decision 73)

"Share this group" (`forward`) → 2.9.3; "Manage group notifications" (`bell`) → 2.9.2; "Leave this group" (`leave`) →
2.10.5.

### 2.10 Flows, toasts and dialogs (owned with the join pill: §8)

#### 2.10.1 Join, ask to join, accept (`joinGroupFlow(context, group, {accept})`)

1. Not `accept` and `group.joinApproval == ADMIN`: `askToJoinNote(context, group.name)` (Home's dialog: "Ask to join
   <name>", "This group's managers decide who joins. You can tell them a little about yourself.", "A note for the
   managers (optional)", 300 characters, "Cancel" / "Send request"); Cancel sends nothing.
2. `POST /groups/:slug/join` with `{}` or `{ "note": "<trimmed>" }`. The pressed pill is disabled with its words kept
   until the answer (nothing optimistic, as the website).
3. **JOINED** (`{ outcome, group }`): the controller keeps the answer's group, emits `GroupEvents`, re-reads My groups
   and the invitations, and reads the welcome note (decision 39 a). With a note → the welcome screen (2.10.2) opens with
   the toast **"Group successfully joined."** over its foot; without → the toast alone. From the group page the page
   redraws as the member's; from a list (Groups page, Discover, the private outsider's suggestions, search) the welcome
   screen's "Continue to group" opens the group's page.
4. **REQUESTED**: toast **"Your request to join <name> has been sent to its managers."**; the pill reads "Requested".
5. A refusal: toast the API's sentence (409 `JOINED_LIMIT` "You belong to 100 groups, the most allowed. Leave one to
   join another.", 409 `ALREADY_REQUESTED`, 409 `ALREADY_MEMBER`); a 404 `GROUP.NOT_FOUND` on the group page turns it
   into the not-found state.

#### 2.10.2 The welcome note screen (`openGroupWelcome`; LI-MEM §1, decision 39)

Full screen, white, pushed over the page it came from:
- **Top bar** 24-80, no title: the close X (ink 15.6 #666666) centred (27.8, 51.8) in a 56 box at x 0 (semantics
  "Close"); a full-width 1 dp #E8E8E8 divider at 80.
- **Scrolling** 81.1-832.8: the members art 128 at (141.7, 105.1); **"Welcome to <group name>"** 16/700 #191919 centred
  in x 16-395.4 (baseline 266.3; wraps); **"Group admin sent you this note"** 16/400 #666666 centred right under it
  (baseline 288.0); the note card x 16-395.4, 16 dp under it: 1 dp #E8E8E8, radius 8; inside, 8 dp from its top, the
  sender row (48, x 16-343.2): **the group's logo** 32 square at x 32, centred on the row, and **the group's name**
  14/500 #1A1A1A at x 72 (no degree, no chip, no Message: decision 39 e); 8 dp under it the note 14/400 #191919 from x
  32 to 379.4 at the natural 16.4 pitch, whole, its line breaks kept, hashtags not links; the card ends 16 under the
  last line.
- **Sticky foot**: a 1 dp #E8E8E8 divider at 832.8; 4 dp; **"Continue to group"** filled blue pill x 16-395.4 (32
  drawn in 48, radius 16, 16/500 white), with **no shadow** (m02-welcome-end: white right above and below it; the kit's
  filled pills cast Join's, `LiGroupPill.shadow: false` here); 4 dp; the gesture area, white.
- Continue, the X and Back pop it; from a list (`openGroupAfter`), Continue replaces it with the group's page
  (`openGroupScreen(…, replace: true)`). With `justJoined`, the
  toast covers the foot until it goes (LI-MEM §1.5).

#### 2.10.3 Withdraw a request (`withdrawRequestFlow`)

Dialog **"Withdraw your request?"** / **"Your request to join <name> will be taken back. You can ask again later."** /
"Cancel" / **"Withdraw"** → `POST /groups/:slug/leave` → toast **"Request withdrawn."**; the page or row redraws from the
answer (the group as the reader now sees it). When a read of the group that answered since the control was drawn
gives another standing (the managers let the reader in meanwhile: the call would leave the group), nothing is sent and
nothing is said; the pill or page already draws the new standing. The more sheet, the top card and a pill drawn from a
page hand the flow that page, so a read that landed while the sheet was open counts too, and the dialog is not even
shown; a list's row and Home's row hand a card, and the page held when the flow starts is the one compared. Leave
(2.10.5) does the same.

#### 2.10.4 Ignore an invitation (`ignoreInvitationFlow`)

No dialog → `POST /groups/:slug/leave` → toast **"Invitation ignored."**; the invitation leaves the list.

#### 2.10.5 Leave (`leaveGroupFlow`; LI-MEM §11.3-11.4)

Dialog **"Leave <group name>?"** / **"You will no longer receive updates from this group. Would you still like to leave
this group?"** / "Cancel" / **"Leave"** → `POST /groups/:slug/leave` → toast **"You have left the group."** → the group
page redraws from the answer (a private group's posts close, a public group's stay, the bell and compose button go);
the My groups row leaves (the empty state when it was the last). 409 `GROUP.LAST_OWNER` → toast "This group would be
left with no owner. Make another member an owner first, or delete the group.".

#### 2.10.6 The toast (`showGroupToast`; LI-MEM §1.5)

A floating card x 8-403.4, 48.4 tall (it grows for a second line), its foot 8 dp above the gesture area: white, a 1 dp
#EBEBEB edge, radius 8, a soft drop shadow (#C9C9C9 to white over ~20 dp below, ~8 dp at the sides); `LiGlyph.info`
(ink 17.9 #666666) in a 24 box at x 24; the words 14/400 #191919 at x 56 with letter-spacing −0.2, centred on the card;
the close X (ink 11.4 #666666) in a 16 box at x 371.4 (semantics "Close"). 4 s; a new toast replaces the one on
screen; it shows on whatever page is on top when the flow ends.

#### 2.10.7 The dialog (`showLiDialog`; LI-MEM §11.3)

Scrim black 60 %; a white box 358.1 wide (26.7 dp side margins), centred, radius 8, a soft shadow; the title 20/500
#191919 at x 24 inside it, 17.9 under its top; 8 dp; the message 16/400 #191919, pitch 18.75, 24 dp side padding; a
56.4 dp buttons row, right-aligned with its last button 12.2 inside the right edge: **"Cancel"** then the action 8 dp
after it, both text buttons 14/500 #666666 with letter-spacing 1.26 (0.09 em), sentence case, 8 dp side padding,
64 dp minimum width, 48 tall. The action is never coloured. Answers true for the action, false otherwise.

### 2.11 The people page (`openGroupPeople(context, slug, list:)`; LI-MEM §6; WEB §16.2-16.3, §17)

One page for five lists (decision 48): `members` (`status=ACTIVE`), `admins` (`status=ACTIVE&admins=true`), `requests`
(`REQUESTED`), `invited` (`INVITED`), `blocked` (`BLOCKED`). It reads the group first (cached, or `GET /groups/:slug`):
members and admins need `viewer.canSeeMembers`, the other three `viewer.canManage`; otherwise (or on 403
`GROUP.MEMBERS_PRIVATE` / `NOT_MANAGER`) LinkedIn's empty state with the website's **"Only members can see who is in
this group"** / **"Join the group to see its members."** / **"Go to the group"**; a 404 is the not-found state (2.2.8).

- **Toolbar** (52 placement): back; title **"<N> members"** (the group's `memberCount`, comma thousands, "1 member") /
  **"Admins"** / **"Requests"** / **"Invited"** / **"Blocked"**; on Invited, when `canInvite`, the text action
  **"Invite"** 16/500 #404040 → the invite page.
- A 1.9 dp strip of #F4F2EE under the toolbar (its shadow falls on it).
- **Search row** 48.4: the magnifier (ink 19.8 #666666) in a 24 box at x 12.2; an underlined field: hint 14/400
  #666666 at x ~61, baseline +29.7: **"Search members"**, **"Search group admins"**, **"Search requests"**, **"Search
  invited people"**, **"Search blocked people"**; words 14/400 #191919; underline 1 dp #404040 x 52.2-407.6 at +37.3;
  a full-width 1 dp #E8E8E8 divider at +47.2. 300 ms after the last key; up to 4 words, each in a first or last name.
- **Filter pills** (members and admins only): a 48 dp row scrolling sideways from x 12.2, pills 8 dp apart:
  **"Locations"**, **"Current company"**, **"Industry"**, **"School"**; an unset pill is white with a 1 dp #B2B2B2
  outline, 16/500 #404040 and `LiGlyph.caretDown` #404040 4 dp after the word; a set one is filled #01754F with white
  words **"Locations (2)"** and a white caret; while any is set, a **"Reset"** text button 16/500 #404040 ends the row; a
  full-width divider under it. A pill → the filter sheet: the title (the filter's name) 18/500 #191919 at x 24; one row
  per value (≤ 20, commonest first; an industry key shown by its label): a checkbox (§6.4) at x 24 and **"Bengaluru
  (3)"** 14/400 #191919 at x 64, rows 48; at most 10 ticked; with no values **"Nobody in this list has said this
  yet."** 14/400 #666666; at the foot **"Reset"** (text, 16/500 #404040) and **"Show results"** (filled blue pill) →
  applied, the sheet closes, page 1 again. Values from `GET /groups/:slug/members/facets?status=ACTIVE[&admins=true]`
  once per page open. Sent as repeated keys (`location=Pune&location=Bengaluru`).
- **Rows** (LI-MEM §6.3), the API's order, 20 a page, the next near the end: 12.2 padding above and below; a 40 dp
  photo box at x 12.2 with a **36 dp** circle centred in it (ghost when none); the name 16/500 **#000000** at x 60.2, one
  line "…", then the role chip (2.7.1) for an OWNER or MANAGER (members, admins, blocked); **no degree**; the line
  (headline, else company) 14/400 #000000, up to 2 lines, pitch 16.4, to x 303.2; then by list: requests **"Asked on 3
  Dec 2026"**, invited **"Invited on 3 Dec 2026"**, blocked **"Blocked on 3 Dec 2026"** 12/400 #666666 (`since`), and a
  request's note in a #F4F2EE box (radius 8, 12 dp padding, 14/400 #1A1A1A, line breaks kept). A 1 dp #E8E8E8 divider
  from x 52.2 to 407.2 at each row's foot. Row tap → the profile.
- **Row actions**:

  | List | Actions (top-aligned with the photo unless said) |
  |---|---|
  | members, admins | ⋮ in a 48 box at x 311.2 (`LiGlyph.more` ink 4.2 × 17.1 #404040, semantics "More options"), only when its sheet has a row; **Message** in a 48 box at x 359.2 (a 32 dp ring, 1 dp #404040, `LiGlyph.send` ink 14.9 #404040, semantics "Message") → `TimelineNav.openMessages(userId:)`. Neither on the reader's own row. |
  | requests | under the text at x 60.2, 8 dp down: **"Decline"** (text, 16/500 #666666) and 8 dp after it **"Approve"** (outlined blue pill) |
  | invited | **"Withdraw"** secondary pill right-aligned 12.2 from the edge |
  | blocked | **"Unblock"** secondary pill right-aligned 12.2 from the edge |

- **The reader's own row first** (members, no search or filter typed, and only while `viewer.status == ACTIVE`: a
  staffer who is not a member has no row of their own): drawn from the session (name, photo; the line is the reader's
  own row as the API sends it, once a page holds it, since the session carries no headline; the chip from
  `viewer.role`), no buttons; the reader's id is dropped from the pages as they come. When it is the only row drawn
  while more wait (every other row held left, or the page that holds the reader's row comes later), a list of one row
  cannot be scrolled to ask again: under it, the 48 dp spinner row while the next page is due or on its way.
- **A read that failed**, whatever the list holds: the API's sentence and "Try again" under its rows (`people-error`,
  `people-retry`, 24 dp above and below, on the window; with no row held, alone on white in place of the empty words,
  as an emptied list's failure is); "Try again" asks at once, the scroll after the 10 s pause. A list too short to scroll has no other way to ask
  again. When it was page 1 for new words or filters that failed, the rows held answer the old ones: they stay until
  page 1 comes, and the next read ("Try again" or the scroll) is that page 1, never a next page counted from them.
- **The row's ⋮ sheet** (page rows **without glyphs**, words at x 24, as m08): network first, from
  `TimelineController.relationOf(userId)`: **"Connect"** when the relation `canConnect` → `TimelineController.connect`;
  **"Withdraw invitation"** when the reader's invitation waits → `TimelineController.withdraw`; nothing when connected.
  Then for an owner or staff (`viewer.canAdminister`), one row per role the person does not hold: **"Make owner"**,
  **"Make manager"**, **"Make member"**; then, when the reader outranks the person (OWNER 3 > MANAGER 2 > MEMBER 1; staff
  outrank everyone, whatever role they also hold in the group: a reader with `canAdminister` and no role, or a role
  other than OWNER, is staff; one holding OWNER cannot be told from an owner and is ranked as one): **"Remove from
  group"**, **"Remove and block"**.

  | Action | Confirm (2.10.7) | Call | Toast |
  |---|---|---|---|
  | Make owner | "Make <name> an owner?" / "Owners can change anyone's role, remove managers and delete the group." / "Make owner" | `PATCH /groups/:slug/members/:userId/role { "role": "OWNER" }` | "<name> is now Owner." |
  | Make manager / Make member on an OWNER | "Remove <name> as an owner?" / "They will no longer be able to change roles or delete the group." / "Make manager" / "Make member" | `PATCH …/role { "role": "MANAGER" \| "MEMBER" }` | "<name> is now Manager." / "… Member." |
  | Make manager / Make member on anyone else | none | `PATCH …/role` | as above |
  | Remove from group | "Remove <name>?" / "<name> will leave <group>. Their posts stay in the group, and they can join again." / "Remove" | `DELETE /groups/:slug/members/:userId` | "<name> was removed from the group." |
  | Remove and block | "Remove and block <name>?" / "<name> will leave <group> and cannot find it, join it or be invited until you lift the block. Their posts stay in the group." / "Remove and block" | `DELETE …/members/:userId?block=true` | "<name> was removed and cannot rejoin." |
  | Approve | none | `POST /groups/:slug/requests/:userId/approve` | "<name> is now a member." |
  | Decline | none | `POST …/requests/:userId/decline` | "<name>'s request was declined." |
  | Withdraw (invited) | none | `DELETE /groups/:slug/members/:userId` | "The invitation to <name> was withdrawn." |
  | Unblock | none | `POST /groups/:slug/members/:userId/unblock` | "<name> can join again." |

  A row whose person left the list (approved, declined, removed, withdrawn, unblocked) leaves at once; a role change
  redraws its chip. A refusal toasts the API's sentence (`LAST_OWNER`, `CANNOT_REMOVE`, `NOT_OWNER`, `NO_REQUEST`; a
  `NO_REQUEST` row leaves too). After any of them the controller re-reads the group quietly (its counts and `waiting`).
  The API pages by offset over the list as it stands, so the next page is the one that now holds the first row not
  read (each row that left since the last read moved the rest up), no page is read while an action is on its way, and
  after a role change (members are listed by role) the rows held are read again quietly in the API's order (§4.7).
  When the last row held leaves while more wait (`hasMore`: the next pages were set aside by the actions after them,
  or failed), the controller asks for the next page itself, since nothing is left to scroll; until it comes the list
  draws the spinner, and when it fails the API's sentence and "Try again", never the empty state's words.
- **Empty** (LinkedIn's empty state with the list's art and the website's words): members (a staffer's view of a
  group whose every owner's account closed; a member is always in the list) **"No members to show"** / **"Members of
  the group appear here."**; admins **"No admins to show"** /
  **"The group's owners and managers appear here."**; requests **"No requests to review"** / **"Nice job! Check back
  later for new requests to join your group."** + **"View group posts"** pill → the group page; invited, `canInvite`:
  **"Build your community"** / **"Invite people to join the group"** + filled **"Invite people"** → the invite page;
  invited otherwise **"No pending invitations"** / **"People invited to the group appear here until they answer."**;
  blocked **"No blocked members"** / **"Once you block a member from a group, they will be removed from the group and
  will no longer be able to request to join."**. A search or filters with nothing: **"Nobody matches your search and
  filters."** 14/400 #666666 centred. Loading: the spinner; a failed page: the sentence and "Try again". Neither the
  empty words nor "Nobody matches…" is drawn while the list is emptied with more still waiting (above).

### 2.12 Invite people (`openGroupInvite`; LI-MEM §7, decision 51; WEB §12)

Shown only from places gated on `viewer.canInvite`.
- **Top bar** 24-104 (80 tall, its controls in the bottom 56): the close X (ink 15.6 #666666) in a 56 box at (0, 48),
  semantics "Close"; **"Invite people"** 20.4/500 #191919 (the toolbar title's role) at x 72, its "I" inking over rows
  182-219 px as on m09 (LI-MEM §7 read that baseline as 221 px, 84.2 dp), drawn on a 220 px (83.8 dp) baseline, 1 px under the one
  the 20 sp title used, since 20.4 sp sets the words 1 px higher on a given baseline (§2.0); at the right **"Invite"** 16/500, ink
  ending at 395.0, baseline 81.9: **#8D8D8D** (inert) until someone is ticked, **#0A66C2** then, **"Inviting…"** while
  sending; the 6.5 dp shadow under it.
- **Search row** 104-152: hint **"Search by name"** 18/400 #666666 at x 16.8, baseline 135.2 (words 18/400 #191919),
  no border; at the right a 48 dp filters button (`LiGlyph.filters`, LinkedIn's two sliders, ink 17.9 × 16.4 #404040; semantics "Invitee
  Suggestions Filters, {n} filters applied"), a 12/600 #0A66C2 count at the glyph's top right while filters are set; a
  full-width divider at 152. 300 ms after the last key; first or last name, up to 4 words.
- **Lines under the search** (each only when it applies), 12/400 #666666 at x 16, 8 dp padding: "{N} selected" with
  **"Unselect all"** 14/500 #0A66C2 at the right; for a reader who does not manage, **"People you invite join once a
  manager approves."** (ADMIN) or **"People you invite who do not meet this group's join rules join once a manager
  approves."** (CRITERIA); at 50 ticked **"You can invite up to 50 people at a time."** (every unticked row inert).
- **Rows**: the people row (2.11) with **" • 1st"** 12/400 #666666 after the name for `connected`, the standing 12/500
  #666666 under the line (**"Invited"**, **"Asked to join"**) and a checkbox (§6.4) at the right, centre x 387.4,
  level with the name. INVITED rows are ticked, inert, at 60 %. **"Asked to join"** rows are inert at 60 % for a reader
  who does not manage (decision 13). The row's tap ticks. `GET /groups/:slug/invite-candidates?page=N&limit=20[&search]
  [&location…]`, connections first; the next page near the end. Someone let in (ADMITTED) leaves the candidates, which
  the API pages by offset, as the people lists' rows do (2.11, §4.7): when everyone held was let in while more wait,
  the controller asks for the next page once the invitations have gone out, the list draws the spinner meanwhile (a
  48 dp spinner row under the failures block when there is one), and a failed read draws the API's sentence and "Try
  again" (`invite-error`, `invite-retry`), never the empty words. A read that failed under people still held puts the
  same sentence and "Try again" under them, since a list too short to scroll has no other way to ask again; when it was
  page 1 for new words or filters, the next read ("Try again", or the scroll after the 10 s pause) is that page 1 in
  their place, never a next page counted from the people of the old words.
- **Filters** (the button): the groups shell, title **"Filters"**, four page rows without glyphs in the invite order:
  **"Locations"**, **"Current company"**, **"School"**, **"Industry"**, each with its ticked count 14/500 #0A66C2 at the
  right → that filter's value sheet (as 2.11), values from `GET /groups/:slug/invite-candidates/facets` (once per page).
- **Empty**: the invited art and, as the title (24/700 #191919): **"There is no one else on ICR to invite yet."**; with
  words **`No one matches "{search}".`**; with filters **"No one matches these filters."**.
- **Invite**: one `POST /groups/:slug/invitations { "userId": "<id>" }` per ticked person, in the list's order, one
  after another; 409 `GROUP.INVITE_LIMIT` stops the loop (the rest are not sent). All sent → the page closes; toast
  **"Invitation sent to 1 person."** / **"Invitations sent to {N} people."**. Any failed → the page stays: the sent rows
  read "Invited" (an `ADMITTED` person's row leaves), a #F2F2F2 block at the top of the list (12 dp padding,
  `LiGlyph.info` #3D3D3D) names each failure **"<name>: <reason>"** 12/400 #616161, and the sent count is toasted when
  above 0.

### 2.13 Manage group (`openGroupManage(context, slug, {section})`; decision 14)

- Reads `GET /groups/:slug` fresh. Not `viewer.canManage` → LinkedIn's empty state with **"Only the people who run this
  group can manage it"** / **"Its owners and managers look after its members, posts and settings."** / **"Go to the
  group"**; 404 → the not-found state.
- Toolbar (52 placement): back, **"Manage group"**. White cards on #F4F2EE, 8 dp apart, the first right under the
  toolbar. A card: header 20/700 #191919 at x 12.2, baseline +33.9 (box 51.4); rows **48** (54.1 with a sub-line):
  the glyph 24 at x 24 #404040, the label 16/500 #404040 at x 64, a sub-line 12/400 #666666 under it (x 64 to 56 from
  the right edge, one line cut with "…", except "Automatic member approval"'s, below), at the right a count 14/500
  #0A66C2 (when above 0) and `LiGlyph.chevronRight` (ink edge 395.4); 8 dp under the last row.

| Card | Row (key `manage-row:<id>`) | Glyph | Sub-line / count | Opens |
|---|---|---|---|---|
| **Membership** | "Members" (`members`) | `groupPeople` | count `memberCount` | the people page, members |
| | "Admins" (`admins`) | `starFilled` | — | people, admins |
| | "Requests" (`requests`) | `personPlus` | count `waiting.requests` | people, requests |
| | "Invited" (`invited`) | `send` | — | people, invited |
| | "Blocked" (`blocked`) | `block` | — | people, blocked |
| **Content** | "Pending posts" (`pending`) | `clock` | count `waiting.heldPosts` | 2.14 |
| | "Review new posts" (`review`) | `check` | "On" / "Off" (`postApproval`) | the review sheet (2.14) |
| **Analytics** | "Growth" (`growth`) | `trending` | — | 2.15 (growth) |
| | "Engagement" (`engagement`) | `poll` | — | 2.15 (engagement) |
| **Settings** | "Edit group" (`edit`) | `edit` | — | the edit form (2.18) |
| | "Automatic member approval" (`join-rules`) | `settings` | the website's sentence for the mode: ANYONE "People join as soon as they press Join, if they pass the profile limits you set."; CRITERIA "People who match your industries, job titles or skills join at once. Everyone else asks to join."; ADMIN "Select members who can join this group without admin approval."; whole, on up to four lines (`LiChevronRow.subLines: 4`; they are 62, 80 and 96 characters where one 12 sp line holds about 52 on the 411 dp reference phone, so two lines there, up to three on a 360 dp phone or with text at 130 %, and up to four on a 320 dp phone with text at 110 %; past that the row's own one-line label is cut too), the row a 12 sp line taller for each line beyond the first, its glyph and chevron on the row's middle | 2.16 |
| | "Automatic welcome note" (`welcome-note`) | `messaging` | "On" / "Off" (`welcomeNote`) | 2.17 |
| | "Delete this group" (`delete`) | `trash` | — (only `canAdminister`) | dialog **"Delete <name>?"** / **"The group and its posts will no longer be visible to anyone. This cannot be undone here."** / "Cancel" / **"Delete"** → `DELETE /groups/:slug` → 200 → Manage, the group page and anything over it close back to the Groups page: the controller marks the slug's view `deleted` (§4.1), every open page of that group (Manage, the people and pending pages, the group page) pops itself when it reads it, and the last of them, when no Groups page lies under it (a deep link, a notice), opens the Groups page in its place (`GroupsNav.openGroups(context, replace: true)`); the group leaves every list. The same flow (`deleteGroupFlow`, `manage/manage_kit.dart`) runs from Edit group's foot (2.18), and the form closes with the group's other pages |

- `section` (a deep link's or a notification's `?tab=`): Manage opens, then that section's page over it: members,
  admins, requests, invited, blocked → the people page; pending → 2.14; analytics → Growth; engagement →
  Engagement. An unknown `?tab=` opens Manage alone.
- Coming back to Manage re-reads the group (counts).

### 2.14 Pending posts and "Review new posts" (WEB §16.4)

- Toolbar "Pending posts". `GET /groups/:slug/held-posts?page=N&limit=50`, oldest first, paged (the website stops at
  50; the app pages, WEB §21.8). Each post a white block, 8 dp #E9E5DF between: the author's photo 48 at (12.2, 12.2)
  and name 16/700 #404040 (the card header's), **"Posted 3h ago"** 12/400 #666666 (WEB §0's ages) under it; then the
  whole post: its `bodyHtml` through `postRunsFromHtml` in the group body style, unclamped (or `excerpt` when no HTML);
  its photos (its own `imageUrls`, then any `<img>` in the body, once each; one at its own shape, full bleed; two or
  more in a two-column grid of squares, 2 dp apart, each with semantics "Photo {i} of the post"); its videos (each
  `<video src>` in the body, where a post's video lives: the card's 16:9 `PostVideoTile`, full bleed, playing full
  screen when pressed); its poll in a box (1 dp #E8E8E8, radius 7.5, 12 dp padding: `LiGlyph.poll` and the
  question or title 14/500 #191919, then each option in a 32 dp pill outlined #B2B2B2, 14/400 #404040); its file as a
  #F4F2EE chip (radius 7.5, `LiGlyph.document` and the name 14/400 #404040); then, right-aligned 12.2 from the edge,
  12 dp under: **"Decline"** (text, 16/500 #666666) → `POST …/held-posts/:threadId/reject` → toast **"The post was
  declined and removed. Its author has been told."**; **"Approve"** (outlined blue) → `POST …/release` → toast **"The
  post is now visible to the group."**. The block leaves; a 404 (no longer waiting) toasts **"This post is not waiting
  for review."** and the block leaves once the queue is read again (below). No confirmation. The queue is paged by
  offset over the posts still waiting: the next page is the one that now holds the first post not read, and none is
  read while a decision or a read of page 1 is on its way (the 404's quiet re-read of page 1 included: a next page
  counted from the pages it replaces would skip posts). The block leaves once that re-read comes; when it fails, the
  posts held stay (the 404 carries no code, so the app cannot tell it from a lost connection, after which the post
  still waits), with the API's sentence and "Try again" (`pending-more-retry`) under them, and no next page is counted
  from them: "Try again", or the next read once the 10 s pause is over, reads page 1 again first, then the pages after
  it, on a queue that fits on one page too. When the last post held is decided while more wait (`hasMore`), the
  controller asks for the next page itself, since nothing is left to scroll; until it comes the page draws the
  spinner, and when it fails the API's sentence and "Try again", never "No pending posts". A next page that failed
  under posts still held puts the same sentence and "Try again" (`pending-more-retry`) under them, 24 dp above and
  below, since a queue too short to scroll has no other way to ask again.
- Empty (read, and nothing waits on the server either): the pending art, **"No pending posts"** / **"Check back for
  posts that need to be reviewed."** + **"View group feed"** pill → the group page.
- **Review new posts** (Manage's row): the groups shell, title **"Review new posts"** 18/500 #191919 at x 24; one
  checkbox option (§6.4 form option at x 24): **"Require new posts to be reviewed by managers"** / **"Members' posts
  wait for an owner or manager before the group sees them. A post nobody answers within 14 days is removed."**; **"Pending
  posts expire in 14 days from the posting date."** 12/400 #666666 under it; a filled blue pill **"Save"** (x 24-387.4),
  enabled once changed → `PATCH /groups/:slug { "postApproval": true|false }` → toast **"New posts will now be reviewed
  before the group sees them."** / **"New posts now appear in the group at once."** → closes. Posts already waiting
  stay in the queue.

### 2.15 Growth and Engagement (WEB §16.7; decision 56)

- Toolbar **"Growth"** / **"Engagement"**; white cards on #F4F2EE. `GET /groups/:slug/analytics?days=15|30|90[&tz=
  <viewerTimeZone()>]`, read again on each range.
- **Range card**: three filter pills (the All/Recommended look): **"Last 15 days"** (default), **"Last 30 days"**,
  **"Last 90 days"**, the chosen one filled #01754F; under them 12/400 #666666 **"<first day> - <last day> · <timeZone>"**
  ("19 Nov 2026 - 3 Dec 2026 · Asia/Kolkata").
- **Figures card**: two tiles side by side (1 dp #E8E8E8, radius 7.5, 12 dp padding): the number 24/700 #191919 ("–"
  while loading) over the label 14/400 #666666 and a 16 dp `LiGlyph.info` #404040 button → a groups sheet holding the
  help sentence 14/400 #191919. Growth: **"New members"** ("People who joined in this period and are still members.")
  and **"Active members"** ("Members who posted, commented, reacted or opened one of the group's posts. Each member
  counts once."); Engagement: **"Posts"** ("Posts that reached the group. A reviewed post counts on the day it was
  approved.") and **"Post views"** ("Times the group's posts were seen on the timeline or opened, counting each member
  once per post.").
- **Chart card**: header **"Growth details"** / **"Engagement details"** with an info button (**"New members joining, and
  members taking part, day by day."** / **"Posts written in the group and how often they were seen, day by day."**); a
  280 dp `CustomPaint` line chart: the y axis from 0 in whole numbers, ≤ 5 gridlines 1 dp #E8E8E8 with their values
  12/400 #666666 at the left; ≤ 6 x labels ("19 Nov") 12/400 #666666; one line per series, 2 dp, a 3 dp marker per day:
  **New members #378FE9** solid, **Active members #7A8B19** dashed (5 on, 5 off), **Posts #5F9B41**, **Post views
  #E06847**; under it a checkbox row per line (the checkbox, an 18 dp line sample in its colour and dash, its name
  14/400 #191919) that shows or hides it. Every value 0 → **"No data available"** 16/500 #191919 / **"Nothing happened in
  the group in these days."** 14/400 #666666 in the chart's place, no rows; every line hidden → **"Tick a line below to
  show it."**.
- **Member demographics** (Growth only): header **"Member demographics"** with an info button (**"Where the group's
  members are, where they work, their industry and their school, from their profiles. Each member counts once."**); a
  selector row **"Show members by: Job title"** 14/500 #404040 + `caretDown` → a groups sheet with radio rows **"Job
  title"** (left out when the facets have no titles), **"Locations"**, **"Current company"**, **"Industry"**,
  **"School"**; then the top 10 values: the value 14/400 #191919 (an industry key by its label) and at the right
  **"{N} members · {share}%"** 12/400 #666666 (share = round(count ÷ max(memberCount, 1) × 100)), under them a 6 dp bar
  (track #E8E8E8, fill #0A66C2, radius 3), 12 dp between rows; none: **"Members have not said this on their profiles
  yet."**. Data: `GET /groups/:slug/members/facets?status=ACTIVE` (once per page).
- A failed read: **"The analytics could not be loaded. Try again."** with "Try again".

### 2.16 Automatic approval (how members join; WEB §13; API §8.7)

- Toolbar (52 placement): back; **"Automatic approval"**; at the right **"Save"** (the create form's action look: 14/500
  #0A66C2, #B3B3B3 while disabled). A white page with 24 dp margins (the create form's vocabulary); it opens on the
  saved rules (`joinRules`).
- **"Select how members join this group"** 14/400 #666666; three radio options (§6.4): **"Anyone can join without
  approval"** / "People join as soon as they press Join."; **"Only members who meet the criteria"** / "People who match
  the industries, job titles or skills you choose join at once. Everyone else asks to join."; **"Members require admin
  approval"** / "Every request to join waits for an owner or a manager to approve it.".
- CRITERIA chosen: **"Criteria"** 14/400 #666666 and "Members who meet any of these criteria are approved
  automatically. Everyone else asks to join, and an admin decides." 12/400 #666666; three blocks, each a label 14/400
  #1A1A1A, a hint 12/400 #666666, the chosen values as filled #01754F chips (16/500 white, a white `close` 12 to remove,
  semantics "Remove <value>") and an "Add …" chip (the form's "Add Industry +" look):
  - **"Industries"** / "Members who work in one of these industries. Up to 10." / **"Add industry"** → a groups sheet of
    the 16 `JOB_INDUSTRIES` labels with checkboxes (≤ 10);
  - **"Job titles"** / "Members whose current job title includes one of these." / **"Add job title"** → a groups sheet
    with an underlined field **"Type a job title"** and the `GET /job-titles` suggestions that hold the typed words;
    Enter keeps the words as typed (≤ 100 characters, ≤ 20 titles);
  - **"Skill keywords"** / "Members with a skill that includes one of these words." / **"Add skill"** → a groups sheet
    with a field **"Type a skill and press Enter"** (≤ 60, ≤ 20).
  Words are trimmed, single-spaced and kept once ignoring case. With none: **"Add at least one industry, job title or
  skill keyword."** 12/400 #666666 and Save disabled.
- ANYONE or CRITERIA: **"Profile limits"** 14/400 #666666 and "Members must also meet these to join without approval."
  12/400 #666666; three checkbox options: **"Profile photo"** / "They have a profile photo."; **"Minimum number of
  connections"** / "At least [n] connections" with a 56 dp underlined number field inside the sentence (digits, ≤ 3,
  inert while unticked, starts at 10, held to 500); **"Limited number of group memberships"** / "In no more than [n]
  groups" (starts at 20, held to 100).
- Save → `PUT /groups/:slug/join-rules { approval, industries, jobTitles, skills, needsPhoto, minConnections,
  maxGroups }` (ADMIN: no criteria, no limits; ANYONE: limits only; CRITERIA: both; an unticked limit `null`, an empty
  number 0) → the answer replaces the group → the page closes → toast **"Anyone can now join the group without
  approval."** / **"Members who meet your criteria now join without approval."** / **"Requests to join now wait for an
  admin."**. A refusal: a #F2F2F2 notice at the top with the API's sentence (400 `GROUP.NO_CRITERIA`) or **"Your changes
  could not be saved. Try again."**.

### 2.17 Welcome new members (the welcome note editor; WEB §14)

Toolbar (52 placement): back; **"Welcome new members"**; **"Save"** at the right (enabled when the trimmed words differ
from the saved note and are not empty). A white page, 24 dp margins: **"Each new member of <name> receives this note when
they join."** 14/400 #666666; an underlined multi-line field (at least 5 lines, focused), hint **"E.g., Welcome!
Introduce yourself and tell us which sites you look after."** 16/400 #666666, words 16/400 #191919, underline 1 dp
#404040; cut at 1,000; **"{used}/1,000"** 12/400 #666666 under it at the right. When a note exists, **"Remove note"**
(text, 16/500 #666666) at the foot → `PATCH /groups/:slug { "welcomeNote": "" }` → toast **"Welcome note removed."** →
closes. Save → `PATCH /groups/:slug { "welcomeNote": "<trimmed>" }` → toast **"Welcome note saved. New members will
receive it when they join."** → closes. A refusal: the notice block with the API's sentence or **"The note could not be
saved. Try again."**.

### 2.18 Create a new group / Edit group (`openGroupForm`; LI-OUT §12; WEB §11)

- **Toolbar**: the close X (ink 14.9 #666666) in a 56 box at (4.2, 24.0), semantics "Close" (closing never asks);
  **"Create a new group"** / **"Edit group"** 20.4/500 #1A1A1A, its box at x 72 as every title's (LI-OUT's x 72.8 is
  where the "C" inks; a box at 72.8 inked it from 73.9 on the phone), baseline 59.4 (93 px under the bar's top, 0.4 dp
  above the other titles; device check 4 Dec 2026, §2.0); **"Create"** / **"Save"** a text
  button 88 × 48 at (315.0, 27.8): 14/500 **#B3B3B3** while disabled, **#0A66C2** when enabled, semantics "Create group".
- **Pictures** 80-240: the cover 80-182.9 (the group's or the default art; semantics "Group background") with a 32 dp
  white circle (a faint 1 dp #F4F2EE edge) holding `LiGlyph.pencil` (ink ≈ 12, #0A66C2) at (355.4, 104.0), semantics
  "Upload a background image"; the logo 81.9 at (24.0, 141.7) inside a 1.9 dp white frame, square (semantics "Group
  logo image is not set" without one), its pencil circle at (89.9, 208.0), semantics "Upload a group logo"; **"*
  Indicates required"** 14/400 #1A1A1A right-aligned to 386.7, baseline 206.10. A pencil with no picture → the file
  picker (PNG, JPEG, WebP) → the editor (2.19) → `POST /uploads?purpose=group-cover|group-logo` (multipart `file`) →
  `{ url }`; with a picture → a groups sheet: **"Edit picture"** (`edit`, the editor on the current picture), **"Change
  picture"** (`image`, picker then editor), **"Remove picture"** (`trash`). A 16 dp spinner in the pencil while it
  uploads. A failure: the notice block at the top, the API's sentence or **"The picture could not be uploaded. Try
  again."**.
- **Fields** (x 24.0-387.4; LinkedIn's underline fields; a block 77.7 dp, blocks every 97.9; the label 16/400 #666666
  at x 27.8, baseline +40.75, moving up to 12/400 above the words once focused or filled; words 16/400 #191919; an
  underline 1 dp #404040 at +48.4 (2 dp #0A66C2 focused); the helper 12/400 #666666 at x 28.2, baseline +74.3, with
  "{used}/{max}" 12/400 #666666 at its right where there is a limit; a problem takes the helper's place in #CC1016):
  1. **"Group name *"** / "Name your group"; 100 at most (cut); **"Use at least 3 characters."** after leaving it with
     1-2 characters.
  2. **"About this group *"** / "What is the purpose of your group?"; several lines; 2,000 at most; **"Say what the
     group is for."** after leaving it empty.
  3. **"Industry (up to 3)"** 14/400 #1A1A1A at x 24: the chosen industries as filled #01754F chips (16/500 white, a
     white `close` 12, semantics "Remove <name>"), then while fewer than 3 the **"Add Industry"** chip (137.9 × 32, 1 dp
     #B2B2B2, 16/500 #404040 with 12 dp padding, a trailing `LiGlyph.plus` ink 13.7 #404040) → a groups sheet of the
     `JOB_INDUSTRIES` labels not chosen (one tap adds and closes).
  4. **"Location"** / "Add a location to your group"; 120 at most; ICR's cities (`GET /locations/cities`, read once per
     form) as up to 5 suggestion rows (48 dp, 14/400 #191919) under the field while typing; any words may stay.
  5. **"Rules"** / "Set the tone and expectations of your group"; several lines; 4,000 at most.
  6. **"Group type *"** 14/400 #666666 (semantics "Group type required"); two radio options: **"Public"** / "Anyone, on
     or off ICR, can see posts in the group. The group appears in search results and suggestions, and anyone can join
     at once." and **"Private"** / "Only group members can see posts in the group. People ask to join, or are invited."
     (the website's: decision 52); the callout (#F9FAFB, radius 7.4, 51.8 tall, x 24-387.4): `LiGlyph.infoFilled` (12.2,
     #56687A) and **"Group type can’t be changed once it’s created."** 14/400 #56687A. On Edit both radios are drawn
     disabled (ring and dot #B3B3B3) above the callout.
  7. Public: **"Discoverability"** 14/400 #666666 and "Public groups always appear in search results and suggestions."
     14/400 #191919. Private: **"Discoverability *"** and two radios **"Listed"** / "The group appears in search results
     and suggestions, for members and non-members alike." (default) and **"Unlisted"** / "The group does not appear in
     search results or suggestions for people who are not members. Only people with the link or an invitation can find
     it.".
  8. **"Permissions"** 14/400 #666666; two checkbox options: **"Allow members to invite people"** / public: "Group
     members can invite anyone on ICR to the group. When off, only owners and managers can invite."; private: "Group
     members can invite anyone on ICR to the group. All requests to join will still require a manager's approval."
     (default on); **"Require new posts to be reviewed by admins"** / "Members’ posts will require admin approval within
     14 days before they become visible to others." (on for a new group).
  9. **"Topics (up to 5)"** / "Up to 5, separated by commas. For example: hvac, esg, workplace."; more than 5 → **"Choose
     up to 5 topics."**.
  10. Edit only, for `viewer.canAdminister` (an owner or ICR staff; the website's form, `GroupFormDialog.tsx`, has it
     where LinkedIn's has none): **"Delete this group"**, a text button in the form's quiet grey (16/500 #666666, the
     `textGrey` pill look), its words left-aligned at x 24, its 48 dp touch target 24 dp under the topics' block →
     Manage's own dialog and delete (2.13, `deleteGroupFlow`): once the group is deleted the form closes (answering
     null), then each page of the group under it, as from Manage; a refusal is the API's sentence in a toast and the
     form stays. While the delete is on its way the button, the pencils and Save wait.
- **Create** is enabled when the trimmed name has at least 3 characters, the description is not blank, there are at
  most 5 topics and nothing is uploading or saving; **Save** also needs a change.
- Create → `POST /groups { name, description, visibility, listed, postApproval, memberInvites, industries, topics[,
  rules][, location][, logoUrl][, coverUrl] }` (blank optional fields left out) → 201 `GroupDto` → the form is replaced
  by the new group's page (seeded): `GroupsNav.openGroup(context, slug, seed: group.summary, replace: true)`; the
  form's own future then completes with null. Edit → `PATCH /groups/:slug` with **only the fields that changed**, never
  `visibility`, never `null` (a removed picture, rules or location is `""`) → 200 → the answer replaces the group →
  the form closes → toast **"Group saved."**. A refusal (409 `OWNED_LIMIT`, 409 `JOINED_LIMIT`, 400 validation `string[]`
  joined by new lines, 400 "Say what the group is for.") → the notice block at the top, the form kept.

### 2.19 The picture editor (`openGroupPictureEditor`; WEB §11.3; decisions 15, 69)

- Full screen, white toolbar: back (**"Back"**, returns to the form without a change), **"Edit logo"** / **"Edit banner
  image"** 20/500 #191919, a close X at the right (**"Close"**). A dark stage #212121 (banner 200 dp tall; logo
  min(48 % of the screen height, 420)) with the frame at the picture's shape (4:1 or 1:1) outlined 1 dp white and a
  3 × 3 grid (white 30 %) while on Crop; the picture moves with a drag (and a pinch zooms), never resting off the frame.
- Tabs (the Groups page's tab look) **"Crop"**, **"Filter"**, **"Adjust"**:
  - Crop: four round 40 dp tool buttons (1 dp #404040 outline, #404040 glyph; a mirror that is on is filled #01754F
    with a white glyph): **"Rotate left"**, **"Rotate right"**, **"Flip horizontally"**, **"Flip vertically"**;
    **"Zoom"** — a slider (step 0.1, from the least zoom that fills the frame to the largest) between **"Zoom out"** (−)
    and **"Zoom in"** (+) buttons; **"Straighten"** — a slider from −45 to 45 reading **"{value}°"**.
  - Filter: seven 60 dp thumbnails of the picture filtered, in a row that scrolls: **"Original"**, **"Studio"**,
    **"Spotlight"**, **"Prime"**, **"Classic"**, **"Edge"**, **"Luminate"** (12/400 #404040; the chosen one with a 2 dp
    #01754F outline and its name 12/700).
  - Adjust: **"Brightness"**, **"Contrast"**, **"Saturation"**, **"Vignette"**, each a slider from −100 to 100 with its
    reading.
  - Sliders: active #01754F, inactive #E8E8E8.
- Foot: **"Change photo"** (secondary pill) and **"Apply"** (filled blue pill; **"Applying…"** while drawing; disabled
  until the picture is measured). Problems (12/400 #CC1016 above the foot): **"This picture could not be opened. Choose
  another with Change photo."**, **"Choose a PNG, JPEG or WebP picture."**, **"This picture could not be saved. Try
  again, or choose another."**; while opening, a spinner and **"Opening the picture…"**.
- The preview applies the colour steps as nested `ColorFiltered` matrices (one per step, each clamped by its layer) and
  the vignette as a radial gradient (start 45 % of the way to a corner, alpha up to 0.8); the file is drawn by the pure
  rules of §4.6 and uploaded as PNG.

### 2.20 The global search's Groups (decision 76)

- `SearchKind.group` ("Groups" / "Group", `Icons.groups_outlined`), after Events in the chips (`person, job, course,
  mentor, supplier, event, group, discussion, document, feature`) and in All's order.
- `GroupsSource` (paged): `GET /groups?search=<query>&page=N&limit=10`; a hit's title is the name, its subtitle "Public
  group · 1,204 members" / "Private group · 86 members", its picture the logo (`sizedUpload(url, 126)`), its slug, its
  payload the `GroupSummary`.
- Opening a hit: `openSitePage(context, '/groups/<slug>')` (the site router binds the shell's providers).
- The row's end: a Join pill (`GroupJoinPill`, look `search`: outlined blue 32 dp, 16/500, states as 2.1.3) built by
  `SearchEnvironment.rowActions` from the context the search was opened from (the pill and its flow need the groups
  controller; without one in reach, the row keeps its kind label).
- The feature catalogue gains `groups` ("Groups"; keywords groups, communities, member groups) opening `/groups`.

### 2.21 The post box: a fixed place, and "Post to … Group" (decisions 17, 55, 60)

- `openPostComposer(context, {editing, repostOf, start, FeedGroupRef? place, String? placeNotice, String?
  initialText})`.
- **A fixed place** (the group page's compose button): the head's audience pill reads the group's name (as `_Head`
  already writes `box.place?.name`), the settings sheet offers only "Who can comment", the reader's 40 dp photo carries
  the group's **logo badge** (LI-MEM §9.1: a 17.9 dp white square at the photo's lower right, overhanging 2.3 right and
  3.8 down, holding the logo fitted, or the default logo art), the placeholder is **"What do you want to talk
  about?"**, `placeNotice` is a 12/400 #666666 line under the head, the draft is kept per member and place, and the box
  says nothing after posting (its caller does, 2.2.7). The schedule clock and the comment choice stay (decision 17).
- **`initialText`**: the words the box opens with (the share sheet's); no draft is read or kept for it.
- **Where `PostPlaces` comes from.** The composer is pushed on the root navigator, above `_Home`'s providers
  (`TimelineScope.push` re-provides only the controller and the nav, `timeline_scope.dart:43-57`), so the pushed
  screen can never read `PostPlaces` itself: `openPostComposer` reads `context.read<PostPlaces?>()` from the context it
  is given, before the push (as it reads `ComposerEnvironment`, `post_composer.dart:49`), and hands it to the screen
  and the box. Null (a test, a context outside the session) means no "Group" row.
- **A fixed place and a chosen one.** Today `PostBox.place` is `editing?.group` (`post_box.dart:302`), `setAudience`
  does nothing while a place is set (`post_box.dart:477-478`) and `showPostSettings` hides "Who can see" while one is
  (`post_settings_sheet.dart:24`). The box gains `placeFixed` (true for an edit's group and for the group page's
  starting place): only a fixed place hides "Who can see" and refuses `setAudience`; a place chosen from "Group"
  keeps the audience rows drawn, and `setAudience` (Anyone, Connections only, Followers) clears it.
- **"Post to … Group"** (Home's box, a new post that is not a repost, when `PostPlaces` is in reach): `showPostSettings`
  gains, under "Who can see your post", a row **"Group"** (`groupPeople`; hint the chosen place's name; a
  `chevronRight` at its end) → a second panel in the same sheet: a back arrow and **"Post to a group"**; sub-headings
  **"My groups"**, **"My chapters"**, **"My councils"** (`ComposeSheetTitle`, each only when it has places), then
  `ComposeSheetRow`s (`groupPeople`, the name; a private member group's hint **"Private group: only its members will see
  it"**); places from `PostPlaces.load()` (`GET /forum/groups/mine`, cached 5 minutes, dropped on any membership
  change); with none, no "Group" row. Choosing one → `PostBox.setPlace(place)` (audience ANYONE; the pill reads the
  name; a member group's badge from `PostPlaces.logoOf(place)`); choosing Anyone, Connections only or Followers clears
  it. After posting from Home's box with a chosen member group, the box's own line is **"Posted to the group."** or the
  held sentence; with a chapter or council, Home's line.
- **`PostDraft.place`** → `toCreateJson` adds `groupId` / `chapterId` / `councilId` by `place.kind` and sends
  `audience: "ANYONE"`; `toUpdateJson` never sends a place (a post's place is fixed).

### 2.22 Home's module, the drawer, the place line

- **Home's "Groups you may like"** (decision 58): no footer, no title arrow; rows open `/groups/<slug>` natively;
  `askToJoinNote`'s field has an underline (1 dp #404040, 2 dp #0A66C2 focused) instead of a box. Its Join pill runs
  the foundation's `joinGroupFlow` / `withdrawRequestFlow` / `leaveGroupFlow` on `GroupSummary.fromSuggestion(group)`
  (settlement S2), inert while `GroupsController.busy(slug)`; `TimelineController.joinGroup/leaveGroup` stay for their
  existing callers and tests, emitting `GroupEvents` (§4.4).
- **The drawer** (decision 59): `_AccountRow(key: ValueKey('account-groups'), icon: LucideIcons500.usersRound, label:
  'Groups', onTap: () => _open('/groups'))` between My Forum and Settings.
- **The card's place line** (" • in <group>") and every `/groups/…` link (a message, a post's words, a notification)
  go through `SiteRoutes` to the native pages; the card code does not change.

## 3. Data

### 3.1 Models (`lib/features/groups/data/group_models.dart`; mapping in `group_json.dart`)

Every mapper tolerates a missing field (HOME_TIMELINE §1.14): a missing boolean is false, a missing list empty, a
missing count 0, unless a line says otherwise. Pictures are mapped twice: the raw stored path (`…Path`, what a `PATCH`
compares and sends) and an absolute `FeedPicture.network` (`AppConfig.absoluteUrl(path, apiBase:)`), as `ForumJson`
does. Reused from the timeline: `GroupJoinApproval {anyone, criteria, admin}`, `GroupJoinOutcome {joined, requested}`,
`GroupSignal {connections, topic, popular, unknown}` (`timeline/data/timeline_models.dart`); `FeedGroupRef`,
`FeedPicture`, `FeedAuthor`, `FeedPost` (`feed/feed_models.dart`); `CityOption` (`account/account_models.dart`);
`industries` / `industryLabel` (`account/account_labels.dart`).

```dart
enum GroupVisibility { public, private }                     // 'PUBLIC' | 'PRIVATE'
enum GroupRole { owner, manager, member }                    // 'OWNER' | 'MANAGER' | 'MEMBER'; int get rank 3/2/1; String get label 'Owner'…
enum GroupStanding { active, requested, invited, blocked }   // 'ACTIVE' | 'REQUESTED' | 'INVITED' | 'BLOCKED'
enum GroupInviteStanding { none, invited, requested }        // 'NONE' | 'INVITED' | 'REQUESTED'
enum GroupInviteOutcome { invited, admitted }                // 'INVITED' | 'ADMITTED'
enum GroupPeopleFilter { location, company, industry, school } // the query keys; String get label 'Locations'…
enum GroupFeedSort { all, recommended }                      // 'newest' | 'top'
enum GroupsTab { mine, requested, discover }
enum GroupPeopleList { members, admins, requests, invited, blocked }
enum GroupManageSection { members, admins, requests, invited, blocked, pending, analytics, engagement } // ?tab= names
enum GroupPicturePurpose { cover, logo }                     // 'group-cover' | 'group-logo'
enum GroupLegacyTab { about, manage, members }               // /groups/<slug>?tab=

class GroupSummary {                       // GroupCardDto (API §2.1)
  final String id;                        // 'id'
  final String slug;                       // 'slug'
  final String name;                       // 'name'
  final String? description;               // 'description'
  final String? logoPath, coverPath;       // 'logoUrl', 'coverUrl' as stored ("/uploads/x.png")
  final FeedPicture? logo, cover;          // the same, absolute
  final GroupVisibility visibility;        // 'visibility' (absent → public)
  final bool listed;                       // 'listed' (absent → true)
  final List<String> topics;               // 'topics'
  final List<String> industries;           // 'industries' (JOB_INDUSTRIES keys)
  final String? location;                  // 'location'
  final int memberCount;                   // 'memberCount'
  final GroupJoinApproval joinApproval;    // 'joinApproval' (absent → admin when private, anyone when public)
  final GroupRole? viewerRole;             // 'viewerRole' (only while ACTIVE)
  final GroupStanding? viewerStatus;       // 'viewerStatus' (never BLOCKED)
  bool get isPrivate;  bool get isMember;  // viewerStatus == active
  String get sitePath;                     // '/groups/<slug>'
  Uri get address;                         // AppConfig.sitePage(sitePath)
  Uri get copyLink;                        // address + utm_source=share_via&utm_medium=copy_link&utm_content=group
  String get typeLine;                     // 'Public group' | 'Private Listed' | 'Private Unlisted' (page)
  String get kindLine;                     // 'Public group' | 'Private group' (search rows)
  String get membersLine;                  // '1 member' | '1,204 members' (groupedNumber)
  FeedGroupRef get asPlace;                // id, slug, name, kind group, isPrivate, logo
  GroupSummary copyWith({GroupRole? viewerRole, GroupStanding? viewerStatus, int? memberCount,
      bool clearViewerRole = false, bool clearViewerStatus = false});
}

class GroupDetail extends GroupSummary {   // GroupDto (API §2.2)
  final String? rules;                     // 'rules'
  final bool postApproval;                 // 'postApproval'
  final bool memberInvites;                // 'memberInvites'
  final DateTime? createdAt;               // 'createdAt'
  final GroupPerson? owner;                // 'owner'
  final List<GroupMember> admins;          // 'admins' (≤ 6, owners first)
  final GroupViewer viewer;                // 'viewer'
  final GroupWaiting? waiting;             // 'waiting' (managers only)
  final GroupConnections connections;      // 'connections'
  final GroupJoinRules? joinRules;         // 'joinRules' (managers only)
  final String? welcomeNote;               // 'welcomeNote' (managers only)
  final GroupActivityBadge? activity;      // 'activity'
  GroupSummary get summary;
  GroupDetail copyWith({GroupRole? viewerRole, GroupStanding? viewerStatus, int? memberCount,
      bool clearViewerRole = false, bool clearViewerStatus = false, GroupViewer? viewer, bool? postApproval,
      String? welcomeNote, bool clearWelcomeNote = false, GroupJoinRules? joinRules, GroupWaiting? waiting});
      // an override takes every parameter of GroupSummary.copyWith, then its own
}

class GroupViewer {                        // GroupViewerDto (API §2.3); every flag false when absent
  final GroupRole? role; final GroupStanding? status;
  final bool canReadPosts, canPost, canSeeMembers, canInvite, canManage, canAdminister, postsHeld, postNotices;
}
class GroupWaiting { final int requests, heldPosts; }                         // 'waiting'
class GroupConnections { final int count; final List<GroupPerson> people; }   // 'connections'
class GroupActivityBadge { final bool earned; final int posts, contributors, days, targetPosts, targetContributors; }

class GroupPerson {                        // GroupPersonDto (API §2.4)
  final String id; final String? profileSlug; final String firstName, lastName;  // 'firstName', 'lastName'
  final FeedPicture? avatar;               // 'avatarUrl' (a path or an absolute https URL)
  final String? headline, company;         // 'headline' (designation only), 'company'
  String get name;  String get initials;   // 'ICR member' when both names are empty
  String? get line;                        // headline, else company
  FeedAuthor get asAuthor;
}
class GroupMember extends GroupPerson {    // GroupMemberDto
  final GroupRole? role; final GroupStanding? status;  // 'role', 'status'
  final String? note;                      // 'note' (requests only)
  final DateTime? since;                   // 'since'
}
class GroupInviteCandidate extends GroupPerson {  // GroupInviteCandidateDto
  final bool connected;                    // 'connected'
  final GroupInviteStanding standing;      // 'standing'
}
class GroupInvitation {                    // GroupInvitationDto (API §2.5)
  final GroupSummary group; final GroupPerson? invitedBy; final DateTime invitedAt; final bool needsApproval;
}
class SuggestedGroup extends GroupSummary {  // GroupSuggestionDto (API §2.6)
  final int score;                         // 'score'
  final GroupSignal signal;                // 'reason.signal'
  final int? reasonCount; final String? reasonName;    // 'reason.count', 'reason.name'
}
class GroupJoinRules {                     // GroupJoinRulesDto (API §2.7)
  final GroupJoinApproval approval; final List<String> industries, jobTitles, skills;
  final bool needsPhoto; final int? minConnections, maxGroups;
  Map<String, Object?> toJson();           // ADMIN: approval only; ANYONE: + needsPhoto, minConnections, maxGroups;
}                                          // CRITERIA: everything
class GroupGlance { final int newMembers, days; final List<GroupHighlight> highlights; }        // API §2.9
class GroupHighlight { final GroupPeopleFilter filter; final String value; final int count; }
class GroupFacetValue { final String value; final int count; }
class GroupFacets {                        // GroupPeopleFacetsDto (API §2.10)
  final List<GroupFacetValue> location, company, industry, school, title;   // 'title' only on the members route
  List<GroupFacetValue> of(GroupPeopleFilter filter);
}
class GroupFigures { final int activeMembers, newMembers, posts, postViews; }
class GroupDay { final DateTime day; final GroupFigures figures; }           // 'day' "YYYY-MM-DD"
class GroupAnalytics { final int days; final String timeZone; final GroupFigures totals; final List<GroupDay> series; }
class GroupHeldPost {                      // GroupHeldPostDto (API §2.12)
  final String id, slug, title, excerpt; final GroupPerson? author; final DateTime createdAt;
  final String bodyHtml; final List<FeedPicture> images;  // 'imageUrls', then the body's <img> (once each)
  final List<String> videos;                              // the body's <video src>, as addresses
  final String? fileName; final String? pollQuestion; final List<String> pollOptions;   // 'poll.question', 'poll.options'
}
class GroupListPage<T> { final List<T> items; final int page, total; final bool hasNext; }   // { data, meta }
class GroupJoinAnswer { final GroupJoinOutcome? outcome; final GroupDetail? group; final GroupWelcome? welcome;
  final String? error; }
class GroupWelcome { final String note; final DateTime receivedAt; }
class GroupPeopleQuery {
  final GroupPeopleList list; final String search; final Map<GroupPeopleFilter, List<String>> filters;
  Map<String, Object> toQuery({required int page, required int limit});    // status, admins, search, repeated keys
}
class GroupDraft {                          // the create form's state (2.18)
  final String name, description; final String? rules, location, logoPath, coverPath;
  final GroupVisibility visibility; final bool listed, postApproval, memberInvites;
  final List<String> industries, topics;
  factory GroupDraft.of(GroupDetail group);   // an edit's start
  Map<String, Object> toCreateJson();          // blank optional fields left out; listed forced true for PUBLIC
  Map<String, Object> changesFrom(GroupDetail before); // only what changed; never 'visibility'; '' removes
}
```

`FeedPost` gains `final bool groupPinned` (`'groupPinned' == true`, top level of the card) with a `copyWith(groupPinned:)`;
`FeedGroupRef` gains `final bool? authorIsAdmin` (`group.authorIsAdmin`). Both read by `ForumJson.post` / `_group`.
`FeedGroupRef.logo`'s comment ("Declared by the API but not sent yet") stays: it is true (GAPS §1 item 1).

### 3.2 `GroupsRepository` (`groups_repository.dart`, `api_groups_repository.dart`, `demo_groups_repository.dart`)

Every method throws `ApiError` (with `code` and the API's `message`) on a refusal or a dead connection, as
`ApiTimelineRepository`'s `_get` / `_send` do. `ApiGroupsRepository({required ApiClient api, required String?
viewerId, Future<Set<String>> Function()? following})`: `following` is the timeline's `followingIds` (the forum's one
list of whom the reader follows), so `ForumJson.post(row, following:)` sets `showFollow` as on Home.

| Method | Route | Answer |
|---|---|---|
| `String? get viewerId` | — | the reader |
| `directory({String search = '', int page = 1, int limit = 12})` | `GET /groups?page&limit[&search]` | `GroupListPage<GroupSummary>` |
| `mine({int page = 1, int limit = 100})` | `GET /groups/mine?page&limit` | `GroupListPage<GroupSummary>` (ACTIVE and REQUESTED rows) |
| `invitations()` | `GET /groups/invitations` | `List<GroupInvitation>` (a bare array) |
| `suggestions({int limit = 6})` | `GET /groups/suggestions?limit` (1-12) | `List<SuggestedGroup>` (a bare array) |
| `group(String slug)` | `GET /groups/:slug` | `GroupDetail`; 404 → `ApiError(code: 'GROUP.NOT_FOUND')` |
| `glance(String slug)` | `GET /groups/:slug/glance` | `GroupGlance`; a 404 answers an empty glance |
| `posts(String slug, {GroupFeedSort sort = all, int page = 1, int limit = 10, String search = ''})` | `GET /forum/threads?groupSlug&sort=newest\|top&page&limit[&search]` | `GroupListPage<FeedPost>` (`ForumJson.post`) |
| `join(String slug, {String? note})` | `POST /groups/:slug/join` `{}` or `{note}` (trimmed) | `GroupJoinAnswer(outcome, group)` |
| `leave(String slug)` | `POST /groups/:slug/leave` | `GroupDetail` (as the reader now sees it) |
| `setPostNotices(String slug, bool on)` | `PUT /groups/:slug/notifications {posts}` | the `posts` answered |
| `setPinned(String slug, String threadId, bool pinned)` | `POST` / `DELETE /groups/:slug/posts/:threadId/pin` | the `pinned` answered |
| `people(String slug, GroupPeopleQuery query, {int page = 1, int limit = 20})` | `GET /groups/:slug/members?status&page&limit[&admins=true][&search][&location=…]` | `GroupListPage<GroupMember>` |
| `facets(String slug, {GroupPeopleList list = members})` | `GET /groups/:slug/members/facets?status[&admins=true]` | `GroupFacets` |
| `inviteCandidates(String slug, {String search = '', Map<GroupPeopleFilter, List<String>> filters = const {}, int page = 1, int limit = 20})` | `GET /groups/:slug/invite-candidates?…` | `GroupListPage<GroupInviteCandidate>` |
| `inviteFacets(String slug)` | `GET /groups/:slug/invite-candidates/facets` | `GroupFacets` (no `title`) |
| `invite(String slug, String userId)` | `POST /groups/:slug/invitations {userId}` | `GroupInviteOutcome` |
| `approve(slug, userId)` / `decline(slug, userId)` | `POST /groups/:slug/requests/:userId/approve` / `…/decline` | — |
| `remove(slug, userId, {bool block = false})` | `DELETE /groups/:slug/members/:userId` (`?block=true`) | — |
| `unblock(slug, userId)` | `POST /groups/:slug/members/:userId/unblock` | — |
| `setRole(slug, userId, GroupRole role)` | `PATCH /groups/:slug/members/:userId/role {role}` | the `role` answered |
| `setJoinRules(slug, GroupJoinRules rules)` | `PUT /groups/:slug/join-rules` (`rules.toJson()`) | `GroupDetail` |
| `heldPosts(slug, {int page = 1, int limit = 50})` | `GET /groups/:slug/held-posts?page&limit` | `GroupListPage<GroupHeldPost>` |
| `release(slug, threadId)` / `reject(slug, threadId)` | `POST /groups/:slug/held-posts/:threadId/release` / `…/reject` | — |
| `analytics(slug, {int days = 15, String? timeZone})` | `GET /groups/:slug/analytics?days[&tz]` | `GroupAnalytics` |
| `create(GroupDraft draft)` | `POST /groups` (`draft.toCreateJson()`) | `GroupDetail` (201) |
| `update(String slug, Map<String, Object> changes)` | `PATCH /groups/:slug` | `GroupDetail` |
| `delete(String slug)` | `DELETE /groups/:slug` | — |
| `uploadPicture(Uint8List bytes, String fileName, GroupPicturePurpose purpose)` | `POST /uploads?purpose=group-cover\|group-logo` multipart `file` (`image/png`) | the stored path (`url`) |
| `places()` | `GET /forum/groups/mine` | `List<FeedGroupRef>` (chapters, councils, groups) |
| `jobTitles()` | `GET /job-titles` | `List<String>` |
| `cities()` | `GET /locations/cities` | `List<CityOption>` (`label` "Pune, Maharashtra") |
| `welcomeNotice(String slug)` | `GET /notifications?page=1&limit=20` | the newest row with `type == 'group_welcome'` and `link` path `/groups/<slug>` as `GroupWelcome(body, createdAt)`, else null |

Path segments are `Uri.encodeComponent`ed. Repeated filters go as repeated keys (`dio`'s `ListFormat.multi`).

### 3.3 `PostPlaces` (`lib/features/groups/data/post_places.dart`)

```dart
/// The places a member may post to, for the post box's "Post to … Group" (§2.21).
abstract class PostPlaces {
  Future<List<FeedGroupRef>> load();                 // GET /forum/groups/mine, cached 5 min, dropped on a membership change
  Future<FeedPicture?> logoOf(FeedGroupRef place);   // a member group's logo (GET /groups/:slug, cached); null otherwise
}
class GroupPostPlaces implements PostPlaces { GroupPostPlaces(GroupsController controller); }  // not a Listenable
```

### 3.4 Demo content (`DemoGroupsRepository({DateTime? now, TimelineRepository? timeline})`, `FEED_SOURCE=demo`)

Invented groups and the demo timeline's invented people (`DemoTimelineRepository.asha`, `.kiran`, `.leela`, `.tomas`,
`.nadia`, `.vikram`, `.farah`, `.daniel`, `.meera`, `.sameer`, `.ritu`; the reader `DemoTimelineRepository.me`);
pictures are the bundled `assets/images/demo/councils/cover_*.png`. Writes change the in-memory state, so every flow
works in the demo. Slugs and ids match what Home's demo already names. A post the group page's box writes goes
through the timeline's demo, so `app.dart` hands the groups' demo the timeline's source (`timeline:`): when it is
`DemoTimelineRepository`, its `onWritten` tells the groups' demo (`noteWritten`), which puts a post written to one of
its groups in that group's list (the newest, so it can be pinned and a re-read keeps it, as `GET /forum/threads?
groupSlug=` lists a post written with `groupId`), or, from a member of a group that reviews posts, in its held posts
(with its photos and videos); an edit of a listed post changes its words there and keeps its pin, counts and time
(review fix api-3). A post scheduled for later is not told: on the API it is in no list until its time (review round 2).

| Slug (id) | Group | Reader | Notes |
|---|---|---|---|
| `pune-site-heads` (`demo-pune`) | "Pune Site Heads", PUBLIC, ANYONE, 214 members | MEMBER | rules, industries `FM_SERVICES`, location "Pune, Maharashtra", topics hvac, audits; six posts (one `groupPinned`, two by admins); a welcome note received two days ago (the demo store holds it) |
| `chiller-plant-operators` (`demo-group-1`) | "Chiller Plant Operators", PUBLIC, ANYONE, 1,204 members | none | three connections in it; five posts |
| `net-zero-buildings` (`demo-group-2`) | "Net-Zero Buildings", PRIVATE listed, ADMIN, 86 members | none | joining answers REQUESTED; glance with 4 new members and three highlights |
| `workplace-experience` (`demo-group-3`) | "Workplace Experience", PUBLIC, ANYONE, 1 member | none | one of Home's demo suggestions (`demo_timeline_repository.dart:394-399`), so no standing: the API never suggests a group the reader has a row in (API §3.4) |
| `ifm-contracts` (`demo-group-6`) | "IFM Contracts Forum", PRIVATE listed, ADMIN, 41 members | INVITED | invited by Asha Menon, `needsApproval` false; not a Home suggestion |
| `facility-heads-bengaluru` (`demo-group-4`) | "Facility Heads Bengaluru", PRIVATE listed, ADMIN, `postApproval`, 12 members | OWNER | `waiting {requests: 2, heldPosts: 1}`, a welcome note, the Active badge earned, one held post (with a poll), analytics for 15/30/90 days |
| `soft-services-forum` (`demo-group-5`) | "Soft Services Forum", PUBLIC, ADMIN, 58 members | REQUESTED | |

Plus: suggestions (Chiller Plant Operators, Net-Zero Buildings); places (the reader's two ACTIVE groups, a chapter
"Bengaluru Chapter" and a council "Sustainability Council"); invite candidates (the demo people, two connected, one
"Asked to join", one "Invited"); an uploaded picture answers `/uploads/demo-<n>.png` and is drawn from a bundled cover;
`static final GroupTips DemoGroupsRepository.tips` seeds the demo's `MemoryGroupTipsStore` with Pune Site Heads'
welcome note, received two days before the demo is first read in the app's run: one moment, which every repository's
`welcomeNotice('pune-site-heads')` shares, so a later session of the same run (a company switch, signing in again)
never shows it as just received; the demo's `welcomeNotice('chiller-plant-operators')` answers "Welcome! Tell us which
plant you look after." once the reader has joined it, stamped with the sample's `now` and a second more for each join
(never the wall clock), so the demo shows the welcome screen after a join, a re-join included (review fix api-2).

### 3.5 Fixtures (`test/fixtures/groups/`, read with `groupsFixture(file)`; `_request.status` with `groupsStatus(file)`)

| Test reads | Files |
|---|---|
| Mapping a page per reader state | `group-owner-private.json`, `group-manager-private.json`, `group-member-private-postsheld.json`, `group-member-public.json`, `group-owner-public.json`, `group-requested-private.json`, `group-requested-public.json`, `group-outsider-private.json`, `group-outsider-public.json`, `group-staff-private.json`, `group-not-found-404.json` |
| The directory and its search | `groups-directory-member.json`, `groups-directory-search.json`, `groups-directory-search-two-words.json`, `groups-directory-topic.json` |
| My groups / Requested | `groups-mine.json`, `groups-mine-owner-manager.json`, `groups-mine-empty.json` |
| Invitations, suggestions | `invitations.json`, `suggestions.json`, `written/invitations-two.json` |
| The feed, its sorts, its search, a pin | `forum-threads-group.json` (`authorIsAdmin`), `forum-threads-group-public-owner.json` (`groupPinned`, `impressions`), `forum-threads-group-top.json`, `forum-threads-group-search.json`, `forum-threads-group-private-outsider.json` |
| The glance | `glance-outsider-private.json`, `glance-member.json` |
| People, filters, facets, refusals | `members.json`, `members-admins.json`, `members-search.json`, `members-filter-location.json`, `members-filter-company-repeated.json`, `members-requests.json`, `members-requests-staff.json`, `members-invited.json`, `members-blocked.json`, `members-facets.json`, `members-facets-admins.json`, `members-outsider-403.json`, `members-outsider-public-403.json` (a public group's outsider is refused too: the "Only members can see who is in this group" state), `members-requests-member-403.json` |
| Invite | `invite-candidates.json`, `invite-candidates-page2.json`, `invite-candidates-search-requested.json`, `invite-candidates-facets.json`, `invite-candidates-outsider-403.json` |
| Pending, analytics | `held-posts.json`, `held-posts-member-403.json`, `analytics.json`, `analytics-90-london.json`, `analytics-30-unknown-tz.json`, `analytics-days7-400.json`, `analytics-member-403.json`, `analytics-outsider-403.json` |
| Places | `forum-groups-mine.json`, `forum-groups-mine-none.json` |
| Hand-written (decision 67) under `written/` | `invitations-two.json` (one plain, one `needsApproval`), `join-joined.json`, `join-requested.json`, `leave.json` (a `GroupDto`), `invite-invited.json`, `invite-admitted.json`, `approve.json`, `decline.json`, `remove.json`, `remove-block.json`, `unblock.json`, `role.json`, `pin.json`, `unpin.json`, `bell-on.json`, `bell-off.json`, `release.json`, `reject.json`, `join-rules-criteria.json`, `create.json`, `update.json`, `delete.json`, `upload.json`, `group-invited-private.json`, `group-unlisted-outsider.json`, `group-welcome-note-manager.json`, `held-posts-one.json`, `forum-threads-group-held.json` (the author's held post), `notifications-welcome.json` (a `group_welcome` row), and refusals `join-limit-409.json`, `last-owner-409.json`, `invite-limit-409.json`, `no-criteria-400.json`, `held-not-waiting-404.json` |

## 4. Controllers

Every action answers `null` (or a record with no `error`) on success and the API's sentence on a refusal, never an
exception, as `TimelineController` does. Nothing is optimistic except what a line says. Controllers notify their
listeners after every change and never after `dispose` (the timeline's `_disposed` guard).

### 4.1 `GroupsController` (`lib/features/groups/groups_controller.dart`, a `ChangeNotifier`, one per session)

Construct: `GroupsController(GroupsRepository repository, {required TimelineController timeline, required GroupTipsStore
tips, DateTime Function()? clock})`. Provided lazily in `app.dart` (never started at sign-in: nothing is read until a
group screen asks). It listens to `GroupEvents` (from the timeline's Home module) and keeps its caches in step.

Reading (the Groups page)
- `viewerId`.
- `mine` → ACTIVE `GroupSummary`s and `requested` → REQUESTED ones, the API's order; `mineLoading`, `mineLoaded`,
  `mineError`; `loadMine({bool refresh = false})` reads `GET /groups/mine?limit=100`, page after page while `hasNext`.
- `invitations`, `invitationsLoaded`, `loadInvitations({bool refresh = false})`, `invitationFor(slug)`.
- Discover: `discover`, `discoverSearch`, `discoverTotal`, `discoverLoading`, `discoverLoadingMore`, `discoverHasMore`,
  `discoverLoaded`, `discoverError`; `searchDirectory(String words)` (page 1; an answer to an older search is dropped);
  `loadMoreDirectory()` (a failure waits 10 s before the scroll may ask again). The API pages the directory by offset
  over the groups listed now, so a card taken out (deleted, not found: `_dropEverywhere`) moved every later group up a
  place: the next page is the one that now holds the first group not read, `(page × 12 − dropped) ÷ 12 + 1`, merged
  by slug, and the count starts again; a next page on its way when a group is taken out is set aside (the scroll asks
  again), and a group taken out while page 1 was on its way is left out of its answer.
- `suggestionsExcept(String slug)` → up to 5 `SuggestedGroup`s without that group; `loadSuggestions({refresh})` reads
  `GET /groups/suggestions?limit=6`, kept 5 minutes.
- Every one of these reads (My groups, the invitations, Discover's pages, the suggestions) settles its cards against
  the pages held: `settle(card, readAt: <changes when the read was sent>)` for each.

Reading (one group)
- `viewOf(String slug)` → `GroupView {GroupSummary? seed, GroupDetail? group, bool loading, bool notFound, bool
  deleted, String? error}` (`deleted`: the reader deleted it this session, every page of it closes, 2.13);
  `seed(GroupSummary)` (a list's card, drawn until the page comes; a page held whose standing the card contradicts is
  put aside, so its buttons are never live, and the page's own read answers with the server's).
- `loadGroup(String slug, {bool quietly = false})` → `GET /groups/:slug`; a 404 `GROUP.NOT_FOUND` sets `notFound` and
  drops the slug from `mine`, `requested`, `discover` and the invitations; `quietly` keeps what is on screen while it
  reads (re-reads after a manage action). An answer to an older read is dropped, and so is a read on its way when a
  write's answer is kept (join, leave, the bell, an edit, the join rules, the review switch, delete): the write's is
  fresher. A page read that gives the reader another standing (or role) than the app last knew (what the rest of the
  app was last told, by the reader's own change or an earlier such read, else the page held before it) means someone
  else changed it: `GroupEvents.changed(…, source: groups)`, so Home's "Groups you may like" follows (it stops offering
  Withdraw on a request the managers approved).
- `changes` → how many membership changes the reader made this session (here or through Home's row);
  `settle(GroupSummary card, {required int readAt})`: a card read or first drawn when `changes` stood at `readAt` that
  gives another standing (or role) than the page held means someone else changed it (a manager let the reader in,
  turned the request down, removed or invited them, took an invitation back): the page is read again quietly. A card
  from before the reader's own last change to the group says nothing, nor does one that agrees with the page held.
  One mark per group holds the standing last asked about: a card giving it again reads nothing while that read is on
  its way or while the page it kept is still the one held, so a list and a page that disagree cannot loop; a card
  with another standing (invited, the invitation taken back, invited again), or the same one after the page held was
  read again since, reads again. A read that fails or keeps nothing drops the mark, so the next list read asks again
  (a failed read starts no list read); the reader's next change forgets it; nothing while `busy(slug)`. The lists call
  it as they are read; `GroupJoinPill` (look `search`) for hits the lists never read.
- `glanceOf(slug)`, `loadGlance(slug)` (kept 5 minutes; a 404 is an empty glance); `facesOf(slug)`, `loadFaces(slug)`
  (`limit=3`).
- `busy(slug)`: a join, leave, bell or pin call for that group is on its way.

Membership
- `join(GroupSummary group, {String? note})` → `GroupJoinAnswer`: `POST …/join`; on `JOINED` it reads
  `repository.welcomeNotice(slug)` and stores a found note (§4.5), which is the answer's `welcome` only when it is newer
  than the note the phone already holds for the group (one who left and came back finds the first join's row again,
  whether or not the group still sends a note); keeps the answer's group, patches the group's card
  in every list, re-reads My groups and the invitations quietly, drops the places cache, emits `GroupEvents`
  (`source: groups`).
- `leave(GroupSummary group)` → `({GroupDetail? group, String? error})`: `POST …/leave` (leave, withdraw and ignore are
  the same call); the same bookkeeping.
- `setPostNotices(GroupDetail group, bool on)` → `String?`: `PUT …/notifications`; the group's `viewer.postNotices`
  becomes the answer.
- `setPinned(GroupDetail group, FeedPost post, {required bool pinned})` → `String?`: `POST|DELETE …/posts/:id/pin`;
  then `timeline.adopt([post.copyWith(groupPinned: pinned)])` so every card shows it at once (the page then reads its
  feed again, decision 33).

Welcome note and tips (decision 39)
- `welcomeOf(slug)` → the stored `GroupWelcome` when received in the last 14 days and the card was not dismissed.
- `checkWelcome(GroupDetail group)`: for an ACTIVE reader who does not manage, with no note stored and the group never
  checked on this device: `repository.welcomeNotice(slug)` once, the answer (or "checked, none") stored.
- `dismissedTips(slug)` → `Set<String>`; `dismissTip(slug, id)` (ids: the setup tips' and `welcome`).

Create, edit, delete
- `create(GroupDraft)` → `({GroupDetail? group, String? error})` (the creator is its OWNER; My groups re-read);
  `update(GroupDetail, Map<String, Object> changes)` (the answer replaces the cached group); `delete(GroupDetail)` →
  `String?` (the group leaves every list and view; `GroupEvents` with no standing);
  `uploadPicture(Uint8List png, String fileName, GroupPicturePurpose purpose)` → `({String? path, String? error})`.

Manage (each re-reads the group quietly afterwards so `memberCount` and `waiting` are the server's)
- `approve(slug, GroupMember)`, `decline(slug, GroupMember)`, `remove(slug, GroupMember, {bool block = false})`,
  `unblock(slug, GroupMember)`, `setRole(slug, GroupMember, GroupRole)` → `String?`.
- `invite(slug, String userId)` → `({GroupInviteOutcome? outcome, String? error, String? code})` (`code` lets the picker
  stop at `GROUP.INVITE_LIMIT`).
- `release(slug, GroupHeldPost)`, `reject(slug, GroupHeldPost)` → `String?`.
- `feedStale(slug)` / `clearFeedStale(slug)`: set by `release`, `remove`, `setRole` (who carries "★ Admin" changed)
  and `setPostApproval`; when a page the group
  page opened (Manage, the people page, pending posts: every `GroupsNav` opener returns a `Future`) closes, the group
  page reads the group and its page 1 again if the mark is set, then clears it.
- `setJoinRules(GroupDetail, GroupJoinRules)` → `({GroupDetail? group, String? error})`;
  `setWelcomeNote(GroupDetail, String note)` (`''` removes) and `setPostApproval(GroupDetail, bool)` → `String?`.

Around
- `places()` → `Future<List<FeedGroupRef>>` (cached 5 minutes, dropped on any membership change); `logoOf(slug)`
  (the page's or the card's logo when held, else the page read once: that page is kept, and a standing someone else
  changed told, only while the answer is current: no read or write of the page since it was sent (`loadGroup`'s
  guard), and no change of the reader's to the membership since (here or through Home's row, which keeps no page);
  an older answer only gives the badge its logo; the read takes no turn of its own, so the page's own read is never
  set aside for it); `jobTitles()`, `cities()` (cached for the session).

### 4.2 `GroupFeedController` (`lib/features/groups/group_feed_controller.dart`, one per open group page or search)

Construct: `GroupFeedController({required GroupsRepository repository, required TimelineController timeline, required
String slug, String search = '', int pageSize = 10, DateTime Function()? clock})`. The page that makes it disposes it.

- State: `sort` (`GroupFeedSort.all`), `loading` (page 1), `loadingMore`, `hasMore`, `loadedOnce`, `error`, `isEmpty`
  (loaded, nothing to show).
- `posts` → each held id as `timeline.postById(id)`, in order: the pinned post first (the API's order), then the
  read order; an id whose post has left (deleted, its author blocked) is dropped from the ids when the timeline next
  notifies (it listens to the `TimelineController`).
- `pinned` → the first post when it carries `groupPinned`.
- `isAdminAuthor(String authorId)` → an author this controller's reads marked `group.authorIsAdmin == true`, or one
  of `noteAdmins(Iterable<String> ids)` (the page passes the group's `admins` ids, and the reader's own id while
  `viewer.role` is OWNER or MANAGER, so the reader's new post shows "★ Admin" before any re-read). `noteAdmins`
  replaces what was noted (the page passes the whole set on every read of the group), so a manager made a member, or
  the reader who stopped running the group, keeps the mark only until a read of the posts marks them `false`.
- `start()` (page 1, once), `refresh()` (page 1 again), `loadMore()` (the next page; a failure pauses
  `loadMoreRetryAfter` = 10 s), `setSort(GroupFeedSort)` (page 1 in that order; what is on screen stays until the
  answer). Every read: `repository.posts(slug, sort:, page:, limit: pageSize, search:)`, then
  `timeline.adopt(page.items)` (without what the reader blocked, below); page 1 replaces the ids, later pages add the
  new ones; an answer to an older read is dropped (a generation counter).
- Paging over a list that changes (the review's api-1): the forum pages the group's list by offset over the posts
  listed now (`skip`; the pinned post first), so each post held that left it since the last read (the reader deleted
  it or blocked its author: the ids the timeline no longer answers, including one a page read just before the delete
  still carried) moved every later post up. `loadMore` asks for the page that now holds the first post not read,
  `(page × pageSize − dropped) ÷ pageSize + 1`, merges by id and starts the count again; a next page on its way when a
  post leaves is set aside (the scroll asks again). A post that only joined the list (the reader's own, others' new
  ones) makes the next page repeat one already held, which the merge drops.
- A member the reader blocked this session (`timeline.blockedThisSession`, §4.3) stays out of every page read after
  the block, as the block left Home's cards: their posts are not kept, a wordless repost of theirs reads as no longer
  available, their comment is not previewed. The forum takes their posts out of any other reader's list, but a
  moderator's still carries them (its moderator view has no block clause), so a post of someone blocked before its
  page was asked for keeps its place on the server and is not counted; one of someone blocked while its page was on
  its way may have been served before the block, and counts as a post that left (for a moderator the next page then
  repeats one, which the merge drops). The block still counts the posts held of theirs as posts that left.
- `insertOwn(FeedPost post)` (the reader's post from this group's box): `timeline.adopt([post])`, its id first after
  the pinned post.
- No signals, no polling, no rows between posts.

### 4.3 `TimelineController` changes (foundation builder; nothing else in Home's controller moves)

1. A field `final Map<String, FeedPost> _adopted = {}` (by post id).
2. **`void adopt(Iterable<FeedPost> posts)`** — public:
   ```dart
   /// Keeps [posts] read outside Home's feed (a group's list) so postById answers them, every card action patches
   /// them and the post page opens on them, as on Home's own. One copy of each post: a post the controller already
   /// holds (a feed item, an original inside a wordless repost, a copy read by its slug, an earlier adopted copy)
   /// takes the fresh copy whole, keeping only that copy's `reason` (Home's ranking) and its whole words when the
   /// fresh one holds only the excerpt. A post the reader deleted this session is skipped. Notifies once.
   void adopt(Iterable<FeedPost> posts);
   ```
   (`_kept(old, fresh)` = `fresh.copyWith(reason: old.reason, …)`, and `bodyHtml`/`body`/`mentions` from `old` when
   `!fresh.hasWholeText && old.hasWholeText`.)
3. `postById(id)`: after the feed's items, their originals and `_whole`, it answers from `_adopted` (a post, then an
   original inside one). Since a copy read by its slug (`GET /forum/threads/:slug`: "Edit post", "… more", the post
   page) is answered first and carries no `latestReply`, `myRepostId` or `impressions`, `postBySlug` keeps the copy
   with those three and the `reason` of the copy held before the read (`_withListFacts`), and `updatePost` keeps, for a
   post never read by its slug, the copy held (with the edit's words) rather than the answer, which also lacks the
   reader's reaction and save (review fix state-1).
4. `_rewrite(change)` also applies `change` over `_adopted` (so every `_patch` reaches adopted copies).
5. `_keepWhole(keep)` also applies `keep` over `_adopted`, dropping what it drops (used by `deletePost`, `undoRepost`
   and `_dropMember`, so a deleted or blocked author's post leaves the group's list too).
6. `restampViewer` stamps `_adopted` too.
7. It listens to `GroupEvents` (ignoring `source: timeline`): a change for a slug among `_groups` sets that suggestion's
   `GroupJoinState` (ACTIVE → joined, REQUESTED → requested, anything else → none); the subscription is cancelled in
   `dispose`.
8. `joinGroup` emits `GroupEvents.changed(slug, standing: active | requested, source: timeline)` after its answer;
   `leaveGroup` emits `standing: null` after success.
9. `_markFollowing` also patches a repost-with-words' `repostOf.showFollow` for that member (so the group repost box's
   "+ Follow", §2.3.4, leaves after a follow anywhere); Home's card does not draw it, so no Home golden moves.
10. Its `BlockEvents` listener keeps who the reader blocked this session (added at a block, before `_dropMember`;
    taken out at an unblock), and `Set<String> get blockedThisSession` hands a copy to a group's list (§4.2), which a
    moderator's reads still fill with them. `_dropMember` and every other path are unchanged.
Home's `refresh`, `loadMore`, `_fresh`, polling, signals and modules do not change; `_adopted` is never drawn by Home
(its `entries` read `_posts` only). `test/timeline_controller_test.dart` stays as it is.

### 4.4 `GroupEvents` (`lib/features/groups/group_events.dart`)

```dart
enum GroupEventSource { timeline, groups }
class GroupStandingChange {
  const GroupStandingChange({required this.slug, this.standing, this.role, required this.source});
  final String slug; final GroupStanding? standing; final GroupRole? role; final GroupEventSource source;
}
/// A membership changed somewhere (the group page, a list, Home's "Groups you may like"): every place holding that
/// group draws it again. As `FollowEvents` and `BlockEvents`.
abstract final class GroupEvents {
  static Stream<GroupStandingChange> get stream;
  static void changed(GroupStandingChange change);
}
```

Source `groups` is told by the reader's own changes in the groups feature and by a read of a group's page that finds
the reader's standing changed by someone else (`GroupsController.loadGroup`, §4.1); source `timeline` by Home's own
`joinGroup` / `leaveGroup`.

### 4.5 `GroupTipsStore` (`lib/features/groups/group_tips_store.dart`)

```dart
abstract class GroupTipsStore { Future<GroupTips> load(); Future<void> save(GroupTips tips); }
class GroupTips { final Map<String, GroupTipState> bySlug; }       // JSON
class GroupTipState { final Set<String> dismissed; final GroupWelcome? welcome; final bool welcomeChecked; }
/// On the device, per member (key `icr.groups.v1.<userId>`, flutter_secure_storage, as SecureRecentStore): a store
/// that cannot be read or written is empty and quiet, never an error.
class SecureGroupTipsStore implements GroupTipsStore { SecureGroupTipsStore({required String userId, FlutterSecureStorage? storage}); }
class MemoryGroupTipsStore implements GroupTipsStore { MemoryGroupTipsStore([GroupTips? initial]); }  // tests, the demo
```

### 4.6 The picture editor's rules (`lib/features/groups/form/image_edit.dart`, pure; `image_render.dart`, `dart:ui`)

A line-for-line port of `frontend/src/lib/imageEdit.ts`, the same names in Dart case and **the same numbers**:
`rotatedSize`, `frameSize`, `outlineDegrees`, `minZoomFor`, `clampOffset`, `editArea`, `EditorView {offset, zoom,
quarter, straighten, flipH, flipV}` (`startView`), `maxZoom` 4, `straightenMax` 45, `layoutView(view, media, stage,
aspect, {margin = 0})` → `ViewLayout {rotation, frame, zoom, minZoom, maxZoom, offset}` (`maxZoom` = max(4, minZoom ×
2)), `turnView`, `flipView`, `screenStraighten`, `straightenView`; colour: `ColorOpKind {brightness, contrast,
saturate, grayscale, sepia}`, `ColorOp`, `ImageFilterId {original, studio, spotlight, prime, classic, edge, luminate}`,
`filterRecipes` (studio sepia 0.3 · brightness 1.08 · contrast 0.92; spotlight contrast 1.15 · brightness 1.06,
vignette 0.45; prime saturate 0.55 · contrast 1.12 · brightness 0.97; classic grayscale 1 · contrast 1.12; edge contrast
1.35 · saturate 1.3 · brightness 0.96; luminate brightness 1.14 · saturate 1.2 · contrast 1.04), `ImageAdjustments
{brightness, contrast, saturation, vignette}` (−100..100), `colorOps` (brightness 1 + b/200, contrast 1 + c/200,
saturate 1 + s/100, after the filter's), `vignetteOf` (clamped −1..1), `vignetteStart` 0.45, `vignetteMaxAlpha` 0.8,
the Filter Effects matrices (`matrixOf`: saturate, grayscale, sepia exactly as the file writes them),
`applyColorOps(Uint8List rgba, List<ColorOp>)` (each step clamped to 0-1, alpha untouched), `applyVignette(Uint8List
rgba, int width, int height, double strength)`, `ImageEdit {area, rotation, flipH, flipV, filter, adjust}`,
`sniffImageType(Uint8List head)` → `'image/png' | 'image/jpeg' | 'image/webp' | null`.
`renderEdit(Uint8List source, ImageEdit edit, {required int maxWidth})` → PNG bytes: decode the source; record the
same steps as the website (scale to the output, translate by −area, translate to the turned box's centre, mirror,
rotate, draw the picture centred; a JPEG source on white); `toImage`; `toByteData(format:
ImageByteFormat.rawStraightRgba)` (straight alpha, as the website's `getImageData`; `rawRgba` is premultiplied and
would shift the colour steps on a transparent PNG logo's edge); `applyColorOps` + `applyVignette`; premultiply (each
channel `round(c × a ÷ 255)`, as the browser's `putImageData` premultiplies: `decodeImageFromPixels` reads
`PixelFormat.rgba8888` as premultiplied); `decodeImageFromPixels`; `toByteData(png)`. `image_render_test.dart` pins a half-transparent pixel through a filter
against the website's arithmetic, so a premultiplying step on the way back shows. Output width at most 1,776 (cover,
4:1) or 1,024 (logo, 1:1).

### 4.7 Screen controllers (owned by their builders, built on `GroupsController` and the repository)

- `GroupPeopleController(GroupsController groups, String slug, GroupPeopleList list)` (people): `rows`, `total`,
  `search`, `filters`, `facets`, `loading`, `loadingMore`, `hasMore`, `error`; `start()`, `setSearch(words)`,
  `setFilter(GroupPeopleFilter, List<String>)`, `resetFilters()`, `loadMore()`; actions call `GroupsController` and drop
  or redraw their row.
- `InvitePickerController(GroupsController groups, GroupDetail group)` (people): `candidates`, `selected` (≤ 50),
  `search`, `filters`, `facets`, `sending`, `failures`; `toggle(candidate)`, `unselectAll()`, `send()` →
  `InviteResult {int sent, List<(GroupInviteCandidate, String)> failures, bool limitReached}`.
- `HeldPostsController(GroupsController groups, String slug)` and `GroupAnalyticsController(GroupsController groups,
  String slug, {required bool growth})` (manage): paged held posts with `approve` / `decline`; `days`, `analytics`,
  `facets`, `facet`, `load(int days)`.
- **Paging over a list that changes** (the three lists above; the review's admin-1): the API pages by offset over the
  list as it stands, so each row held that left it since the last read (approved, declined, removed, withdrawn,
  unblocked, let in, decided) moved every later row up. `loadMore` asks for the page that now holds the first row not
  read, `(page × pageSize − dropped) ÷ pageSize + 1`, merges by id and starts the count again; it reads nothing while
  an action (a send, a decision) is on its way, and a page asked before one started is set aside and asked again; a
  row that left while page 1 was being read is left out of that answer (people: the rows held are read again). A
  role change on the members or admins list moves its row (members are listed by role, then join): the people
  controller reads the rows held again quietly, page by page, and puts the server's rows and order in their place, as
  the website's lists re-read every page after an action. No next page is read while the rows held are read again
  (the people re-read) or page 1 is (held posts: the quiet re-read after a refused decision too), since it would be
  counted from the pages that read replaces. When that quiet read of page 1 fails (round 3), the held posts stay
  and are marked stale: the failure sets the 10 s pause and `moreError`, and the next `loadMore` (or `retryMore()`)
  reads page 1 again quietly before any later page. A refused decision never drops its post on trust: the API's
  404 for a post no longer waiting carries no code, and `GroupsController` keeps only a refusal's code, so it looks
  like a lost connection, after which the post still waits.
- **A list emptied while more wait** (round 2 of admin-1): each of the three has `drained` (read, nothing held,
  `hasMore`), `moreError` (the API's sentence of the last next page, of a quiet re-read of the rows held, or of a read
  of page 1 that failed after page 1 came; cleared as the next read starts) and `retryMore()` ("Try again": lifts the
  10 s pause and calls `loadMore`, which reads page 1 or the rows held again first when one of those failed, before it
  looks at `hasMore`).
  `HeldPostsController.isEmpty` is `loaded && posts.isEmpty && !hasMore`. When an action, decision or send lands (or
  a read of page 1 whose posts were all decided meanwhile) and leaves the list drained, the controller calls `loadMore`
  itself (nothing is left to scroll); the screens draw the spinner while drained and `moreError` is null, else the
  sentence and "Try again", and never their empty words while drained. The people page treats the reader's own row,
  drawn first and apart from the rows read, the same way (round 3): when it is the only row drawn and `hasMore`, the
  spinner sits under it (the controller is drained only when the own row was not read; otherwise the page's own
  read-on after each build asks for the next page). Whatever a list holds, `moreError` puts the sentence and "Try
  again" under its rows on the people, invite and pending pages (every read clears it as it starts, so it never stands
  beside a read on its way), since a list too short to scroll has no other way to ask again.
- **Page 1 failing while rows are held** (the final review): new words or filters, Reset, or `refresh()` read page 1
  and it fails after page 1 had come. The rows held answer the old words, so `GroupPeopleController` and
  `InvitePickerController` mark it (`_firstFailed`), set `moreError` and the 10 s pause, and their `loadMore` and
  `retryMore` read page 1 again before anything else (checked before `hasMore`, which is the old list's); a page 1
  that comes, or a quiet re-read of the rows (people), clears the mark. `HeldPostsController.loadMore` checks its
  `_stale` mark before `hasMore` too, so a queue that fits on one page reads page 1 again after a failed quiet re-read.

### 4.8 Every change to a file Home already has (and nothing beyond this table)

| File | Change | Builder |
|---|---|---|
| `timeline/timeline_controller.dart` | §4.3 (`adopt`, `_adopted` in `postById` / `_rewrite` / `_keepWhole` / `restampViewer`, `GroupEvents` in and out, `_markFollowing` over `repostOf`) | foundation |
| `feed/feed_models.dart` | `FeedPost.groupPinned` (+ constructor, `copyWith(groupPinned:)`); `FeedGroupRef.authorIsAdmin`; `RepostedPost.showFollow` (+ `copyWith(showFollow:)`) | foundation |
| `feed/forum_json.dart` | reads `groupPinned` and `group.authorIsAdmin`; `_repostOf(json, following:)` sets `showFollow` as the card's (`viewerId != null && author.id != viewerId && !following.contains(author.id)`) | foundation |
| `timeline/look/li_look.dart` | §6.1, §6.2; `_tracking` returns 0 at weight 500 | foundation |
| `timeline/look/li_icons.dart` | the 15 glyphs of §6.3 | foundation |
| `timeline/card/li_post_card.dart` | `look: PostCardLook.home` (default: today's card, untouched) / `.group` (§2.3) | card |
| `timeline/card/post_header.dart` | the group header (a separate widget in the same file or a new `group_header.dart`); `TimeRow(showPlace:)` (false only on the post page under the group row) | card |
| `timeline/card/action_bar.dart` | `GroupActionBar` (labelled, four columns) beside `PostActionBar`, sharing `_LikeItem`'s hold | card |
| `timeline/card/post_body.dart`, `clamped_words.dart` | `LiWordsStyle.group` (18.29 pitch, "…" #666666); no `noteExpanded` in the group look | card |
| `timeline/card/post_embeds.dart`, `photos.dart` | the group repost box; no `notePhotoOpened` in the group look | card |
| new `timeline/card/group_counts_line.dart`, `group_comment_preview.dart`, `group_pin_rows.dart` | §2.3.1, 2.3.2, 2.3.5, 2.3.7 | card |
| `timeline/sheets/post_menu_sheet.dart` | the group rows and shell under a `GroupCardContext` (§2.4); `PostMenuItem` gains `copyLink`, `pin`, `unpin` | card |
| `timeline/post/timeline_post_screen.dart` | the group row (§2.5) | card |
| `timeline/modules/groups_module.dart`, `module_look.dart` | no "Show all" on the groups module (`ModuleCard.onShowAll` nullable: no title arrow, no footer); `askToJoinNote`'s underline | wiring |
| `timeline/composer/post_composer.dart` | `place`, `placeNotice`, `initialText` (signature from the foundation); `PostPlaces?` read from the opener's context before the push (§2.21); the badge, placeholder, notice; the place's own after-post line | wiring |
| `timeline/composer/post_box.dart` | a starting place, `placeFixed`, `setPlace`, `setAudience` clearing a chosen place, `PostDraft.place`; drafts per place | wiring |
| `timeline/composer/post_settings_sheet.dart` | the "Group" row and its panel; "Who can see" hidden only for a fixed place | wiring |
| `timeline/composer/composer_environment.dart` | `ComposerDrafts.read/write/clear(memberId, {String? placeId})`, the key `memberId` unchanged without a place, `'$memberId@$placeId'` with one | wiring |
| `timeline/composer/composer_rules.dart` | `ComposerWords.groupPlaceholder`, `postedToGroup`, `postToGroup`, `myGroups`, `myChapters`, `myCouncils`, `privateGroupHint`, `group` | wiring |
| `timeline/data/timeline_models.dart` | `PostDraft.place` and its JSON | wiring |
| `timeline/data/demo_timeline_repository.dart` | `createPost` keeps the draft's place on the post; `onWritten` hears each post `createPost` puts up at once (not one scheduled for later) and each `updatePost` answers (the groups' demo, §3.4) | wiring |
| `test/helpers/offline_feed.dart` | `OfflinePictures.post` copies `groupPinned`, and its `RepostedPost` (line 60) `showFollow` | foundation |

`card_sheets.dart`, `context_line.dart`, `post_media.dart`, `post_poll.dart`, `post_panels.dart`, `reaction_picker.dart`,
every other sheet, `timeline_screen.dart`, `timeline_nav.dart`, `timeline_scope.dart` and the repositories'
interfaces do not change.

## 5. Navigation

### 5.1 Entry points (exact signatures; the foundation writes each as a stub in its owner's file, the owner fills it)

```dart
// lib/features/groups/directory/groups_screen.dart                      (directory builder)
Future<void> openGroupsScreen(BuildContext context, {GroupsTab tab = GroupsTab.mine, String? search,
    bool showInvitations = false, bool replace = false});
// lib/features/groups/page/group_page_screen.dart                             (page builder)
Future<void> openGroupScreen(BuildContext context, String slug, {GroupSummary? seed, GroupLegacyTab? tab,
    bool replace = false});
// `replace`: the page takes the place of the one on top (`pushReplacement` through `GroupsScope.push`): the form after
// creating a group (2.18), "See all groups" on the not-found page under no Groups page (2.2.8), "Continue to group"
// from a list (2.10.2).
// lib/features/groups/page/about_screen.dart
Future<void> openGroupAbout(BuildContext context, GroupDetail group);
// lib/features/groups/page/group_search_screen.dart
Future<void> openGroupSearch(BuildContext context, GroupDetail group);
// lib/features/groups/page/welcome_note_screen.dart
Future<void> openGroupWelcome(BuildContext context, GroupDetail group, GroupWelcome welcome,
    {bool justJoined = false, bool openGroupAfter = false});
// lib/features/groups/people/people_screen.dart                          (people builder)
Future<void> openGroupPeople(BuildContext context, String slug, {GroupPeopleList list = GroupPeopleList.members});
// lib/features/groups/people/invite_screen.dart
Future<void> openGroupInvite(BuildContext context, GroupDetail group);
// lib/features/groups/manage/manage_screen.dart                          (manage builder)
Future<void> openGroupManage(BuildContext context, String slug, {GroupManageSection? section});
// lib/features/groups/manage/pending_posts_screen.dart                   (manage builder; 2.14)
Future<void> openGroupPendingPosts(BuildContext context, String slug);
// lib/features/groups/manage/join_rules_screen.dart                      (manage builder; 2.16)
Future<GroupDetail?> openGroupJoinRules(BuildContext context, GroupDetail group);
// lib/features/groups/manage/welcome_note_editor.dart                    (manage builder; 2.17)
Future<GroupDetail?> openGroupWelcomeEditor(BuildContext context, GroupDetail group);
// The group page reaches these three directly (the setup tips "Set up automatic approval" and "Add welcome note",
// the "Pending posts" row under the buttons), as Manage's rows do; `GroupManageSection` names only the website's
// `?tab=` sections, so `openManage(section:)` cannot open the join rules or the welcome note editor.
// lib/features/groups/form/group_form_screen.dart                        (form builder)
Future<GroupDetail?> openGroupForm(BuildContext context, {GroupDetail? editing});
// lib/features/groups/form/image_editor_screen.dart
Future<Uint8List?> openGroupPictureEditor(BuildContext context, {required Uint8List source, required String fileName,
    required GroupPicturePurpose purpose});                               // PNG bytes, or null when left
// lib/features/groups/join/join_flows.dart                               (foundation builder)
Future<GroupJoinOutcome?> joinGroupFlow(BuildContext context, GroupSummary group, {bool accept = false,
    bool fromList = false});
Future<bool> withdrawRequestFlow(BuildContext context, GroupSummary group);
Future<bool> ignoreInvitationFlow(BuildContext context, GroupSummary group);
Future<bool> leaveGroupFlow(BuildContext context, GroupSummary group);
// lib/features/groups/join/group_join_pill.dart                          (foundation builder)
enum GroupPillLook { discover, secondary, search }
class GroupJoinPill extends StatefulWidget {     // its state: `GroupsController.changes` when its card was drawn
  const GroupJoinPill({super.key, required this.group, this.look = GroupPillLook.discover, this.width});
}
// lib/features/groups/sheets/group_sheets.dart                           (foundation builder)
Future<void> showGroupBellSheet(BuildContext context, String slug, {bool fresh = false}); // fresh: a My groups row's
Future<void> showGroupShareSheet(BuildContext context, GroupSummary group);
// lib/features/groups/page/group_more_sheet.dart                         (page builder)
Future<void> showGroupMoreSheet(BuildContext context, GroupDetail group);
Future<void> showGroupBadgeSheet(BuildContext context, GroupDetail group);
```

Every opener pushes through `GroupsScope.push` (5.2) and so reads the providers from the context it is given: the
shell's, a group page's, or a sheet's built with `GroupsScope.wrap`.

### 5.2 `GroupsNav`, `GroupsScope` (`lib/features/groups/groups_nav.dart`, `groups_scope.dart`; foundation builder)

```dart
/// The groups feature's ways in, read with `context.read<GroupsNav>()`; `GroupsNav.app()` wires the entry points of
/// 5.1, a test hands in a spy (`GroupsNavSpy`, test/helpers/groups_harness.dart), as `TimelineNav` does for Home.
class GroupsNav {
  const GroupsNav({required this.openGroups, required this.openGroup, required this.openAbout, required this.openPeople,
      required this.openInvite, required this.openManage, required this.openPendingPosts, required this.openJoinRules,
      required this.openWelcomeEditor, required this.openCreate, required this.openEdit, required this.openSearch,
      required this.openWelcome, required this.searchAll, required this.sendInMessage, required this.shareInPost,
      required this.composeInGroup});
  factory GroupsNav.app({/* any of the fields, to replace */});
  final Future<void> Function(BuildContext, {GroupsTab tab, String? search, bool showInvitations, bool replace})
      openGroups;
  final Future<void> Function(BuildContext, String slug, {GroupSummary? seed, GroupLegacyTab? tab, bool replace})
      openGroup;
  final Future<void> Function(BuildContext, GroupDetail group) openAbout;
  final Future<void> Function(BuildContext, String slug, {GroupPeopleList list}) openPeople;
  final Future<void> Function(BuildContext, GroupDetail group) openInvite;
  final Future<void> Function(BuildContext, String slug, {GroupManageSection? section}) openManage;
  final Future<void> Function(BuildContext, String slug) openPendingPosts;               // openGroupPendingPosts
  final Future<GroupDetail?> Function(BuildContext, GroupDetail group) openJoinRules;     // openGroupJoinRules
  final Future<GroupDetail?> Function(BuildContext, GroupDetail group) openWelcomeEditor; // openGroupWelcomeEditor
  final Future<GroupDetail?> Function(BuildContext) openCreate;                  // openGroupForm()
  final Future<GroupDetail?> Function(BuildContext, GroupDetail group) openEdit;  // openGroupForm(editing:)
  final Future<void> Function(BuildContext, GroupDetail group) openSearch;
  final Future<void> Function(BuildContext, GroupDetail, GroupWelcome, {bool justJoined, bool openGroupAfter}) openWelcome;
  final Future<void> Function(BuildContext, String words) searchAll;      // AppActions.openSearch (5.4), else openGlobalSearch(context, query: words)
  final Future<void> Function(BuildContext, Uri address) sendInMessage;   // decision 54
  final Future<void> Function(BuildContext, String words) shareInPost;    // openPostComposer(initialText:)
  /// The compose button: openPostComposer(place: group.asPlace, placeNotice: postsHeld ? heldHint : null).
  final Future<FeedPost?> Function(BuildContext, GroupDetail group) composeInGroup;
}

/// Provides the groups controller, nav and post places above a group page, and the timeline's controller and nav
/// (`TimelineScope`), so the card, sheets, comments, post page and post box work inside it (decision 4).
class GroupsScope extends StatelessWidget {
  const GroupsScope({super.key, required this.groups, required this.nav, required this.places, required this.child});
  /// [child] under everything [context] reads (a sheet's or a pushed page's builder, built above the scopes).
  static Widget wrap(BuildContext context, Widget child);
  /// Pushes [builder]'s page on [context]'s navigator inside the scopes; [place] is its website path (`SitePlace`);
  /// [replace] puts it in place of the page on top (`pushReplacement`).
  static Future<T?> push<T>(BuildContext context, WidgetBuilder builder, {String? place, bool fullscreenDialog = false,
      bool replace = false});
}
```

`groups_scope.dart` also holds `List<String> sitePlacesBelow(BuildContext context)`: the website paths of the pages
under the one `context` is on, nearest first (each pushed page's `SitePlace`, read from the navigator's overlay). The
group page and Manage's `ClosesWhenGroupDeleted` (`manage/manage_kit.dart`, mixed into Manage's pages and the people
and invite pages) read it to close back to what lies under them once the group is deleted (§2.13).

`lib/app.dart` (foundation builder), in `_Home`'s `MultiProvider`, after `TimelineController`:
```dart
ChangeNotifierProvider<GroupsController>(
  create: (c) => GroupsController(
    AppConfig.demo
        ? DemoGroupsRepository()
        : ApiGroupsRepository(
            api: c.read<ApiClient>(),
            viewerId: user?.id,
            following: c.read<TimelineController>().repository.followingIds,
          ),
    timeline: c.read<TimelineController>(),
    tips: AppConfig.demo ? MemoryGroupTipsStore(DemoGroupsRepository.tips) : SecureGroupTipsStore(userId: user?.id ?? ''),
  ),
),
Provider<PostPlaces>(create: (c) => GroupPostPlaces(c.read<GroupsController>())),
Provider<GroupsNav>.value(value: GroupsNav.app()),
```
Lazy (the providers' default): nothing is created or read until a group screen, the post box's settings or a
notification asks. `_SessionGate` already rebuilds `_Home` on a new member or company, which drops them.

### 5.3 `GroupCardContext` (`lib/features/timeline/card/group_card_context.dart`; foundation builder)

The card's only window on the group (the card never imports the groups feature):
```dart
class GroupCardContext extends InheritedWidget {
  const GroupCardContext({super.key, required this.groupId, required this.slug, required this.member,
      required this.manager, required this.privateGroup, required this.isAdminAuthor, this.offerPinPostId,
      this.pinning = false, this.onPin, this.onReported, required super.child});
  final String groupId, slug;
  final bool member;          // viewer.status == ACTIVE: "Copy link to post". Comments, their count and the preview
                              // follow the API's rule for every reader (settlement S1), not this flag
  final bool manager;         // viewer.canManage: "Pin to top of group" / "Unpin…" and the strip
  final bool privateGroup;    // the lock as the audience glyph
  final bool Function(String authorId) isAdminAuthor;
  final String? offerPinPostId;
  final bool pinning;         // a pin or unpin and its re-read on their way
  final Future<void> Function(BuildContext context, FeedPost post, {required bool pin})? onPin;
  final void Function(BuildContext context)? onReported;   // the page's toast after "Report post"
  static GroupCardContext? of(BuildContext context);       // dependOnInheritedWidgetOfExactType
  @override bool updateShouldNotify(GroupCardContext old);  // any field changed
}
```
`LiPostCard(post:, look: PostCardLook.group)` requires it above (an assert); `showTimelinePostMenu` switches to the
group rows when it finds one; a post page or sheet pushed on the root navigator does not carry it (Home's look there).

### 5.4 How each way in reaches the screens

| Way in | Path through the app | Owner |
|---|---|---|
| Drawer row "Groups" | `_open('/groups')` → `openSitePage` → the resolver (shell context) → `appSitePage` `/groups` → `GroupsNav.openGroups(shell)` | wiring |
| A link, a message's link, the card's place line, Home's module row, a search hit | `SiteRoutes.inApp` → `appSitePage` (with `shell != null`, as `/community/<slug>`) → `GroupsNav` | wiring |
| A notification | `NotificationTarget.parse` → a group kind → its opener in `appNotificationOpeners(shell:)` → `GroupsNav` | wiring |
| Global search: a hit, the "Groups" place | `openSitePage(ctx, '/groups/<slug>' or '/groups')` | wiring |
| "Search all of ICR" | `GroupsNav.searchAll` → `AppActions.openSearch`, which `app.dart` binds under the bell's `InboxHost` (`ShellInboxHost` → `bindShellSearch`, `app_search.dart`), below every provider of the session → `openGlobalSearch(bound, query:)`: the search opens over the group's page, and its hits and places (a job, a discussion, the career pages, Find mentors) read the tabs' controllers, which a group page pushed above them cannot reach, and Notifications and Messages carry the bell's counts, as from Home's header (review fix wiring-1, round 2) | foundation |
| Inside the feature | `GroupsNav` from the page's context | each builder |

**Site paths** (`lib/app_site_pages.dart`, taken only with `shell != null`; `/mentorship/groups/<id>` is matched
earlier in `_inAppRecord` and stays the mentoring session's):

| Path | Opens |
|---|---|
| `/groups` (`?tab=mine`) | the Groups page, My groups |
| `/groups?tab=requested` / `?tab=discover` | that tab |
| `/groups?tab=invitations` | My groups scrolled to the invitations |
| `/groups?q=<words>` (with or without `tab=discover`) | Discover, the words searched |
| `/groups/<slug>` (`?tab=posts`) | the group page |
| `/groups/<slug>?tab=about` | the group page, then About over it |
| `/groups/<slug>?tab=manage` | the group page, then Manage when `viewer.canManage` (older links, API §11.1) |
| `/groups/<slug>?tab=members` | the group page, then the members page when `viewer.canSeeMembers` |
| `/groups/<slug>/members` | the people page (members); it reads the group itself |
| `/groups/<slug>/manage` (`?tab=<section>`) | Manage (then that section, 2.13) |

`docs/WEBSITE_HANDOFFS.md` lists them.

### 5.5 Notifications (`lib/features/notifications/notification_target.dart`, `lib/app_notifications.dart`)

`NotificationTarget.parse` gains `case 'groups':` — `n == 1` → `groups` {`tab`, `q`}; `n == 2` → `group` {`slug`,
`tab`}; `n == 3 && s[2] == 'manage'` → `group.manage` {`slug`, `tab`}; `n == 3 && s[2] == 'members'` →
`group.members` {`slug`}; anything else stays `path`. `NotificationKinds` gains `group` (`'group'`), `groupManage`
(`'group.manage'`), `groupMembers` (`'group.members'`), `groups` (`'groups'`), in `all`; `_idParam` names `slug` for
the first three. `appNotificationKinds` gains the four, each opening through `shell.read<GroupsNav>()` on the shell's
context (the one navigator), as `openPostBySlug(shell, ctx, …)` does, read when the notice is opened and never while
`appNotificationOpeners` builds its map (a test's shell may hold no `GroupsNav`). No group page calls `markNotificationsSeen`
(decision 63).

| Notice `type` | `link` | Kind | Opens |
|---|---|---|---|
| `group_join_request` | `/groups/<slug>/manage?tab=requests` | `group.manage` | Manage, then Requests |
| `group_join_decision` | `/groups/<slug>` | `group` | the group page |
| `group_invited` | `/groups?tab=invitations` | `groups` | the Groups page at the invitations |
| `group_invitation_accepted` | `/groups/<slug>/members` | `group.members` | the members page |
| `group_role_changed` | `/groups/<slug>` | `group` | the group page |
| `group_post_held` | `/groups/<slug>/manage?tab=pending` | `group.manage` | Manage, then Pending posts |
| `group_post_released`, `group_new_post` | `/community/<slug>` | `forum.thread` (existing) | the post page |
| `group_post_rejected` | `/groups/<slug>` | `group` | the group page |
| `group_welcome` | `/groups/<slug>` | `group` | the group page (its welcome card once the note is read, decision 39) |

`test/notification_openers_test.dart`'s counts move from 44 registered + 3 built in = 47 in the app to **48 + 3 =
51**; 13 staff and 5 web view stay. `docs/NOTIFICATION_TARGETS.md` lists the four kinds.

## 6. Look (`lib/features/timeline/look/`; foundation builder)

Everything here joins the timeline's kit (`li_look.dart`, `li_icons.dart`) or two new files beside it
(`li_group_kit.dart`, `li_group_art.dart`), so the card builder can draw the group look without importing the groups
feature. Lengths are dp; where Android rounds to whole pixels at 420 dpi the value is kept in pixels (`px × refPx`), as
Home does. HOME_TIMELINE §6's three facts hold (whole-dp line boxes; the test host's Roboto metrics; rounded lengths).

### 6.1 `LiLook` additions

Colours (all measured; the existing `white`, `divider` #E8E8E8, `text` #1A1A1A, `icon` #404040, `secondary` #666666,
`blue` #0A66C2, `green` #01754F, `pillBorder` #B2B2B2, `fieldFill` #F2F2F2, `fieldHint` #616161, `fieldIcon` #3D3D3D,
`scrim` are reused):

| Token | Value | Where |
|---|---|---|
| `groupGap` | #E9E5DF | the group page's gaps (8 dp between blocks, 7.6 between posts); the default logo tile |
| `window` | #F4F2EE | About, Manage and analytics grounds; under lists; tip discs; a request's note box; the pencil circle's edge |
| `tabDivider` | #DFDEDA | under the Groups page's tabs |
| `callout` | #F9FAFB | the create form's callout; "Search posts in this group" |
| `title` | #191919 | titles, headings, names, words of fields and toasts on group screens |
| `black` | #000000 | names and lines on people, admin, suggested-group and My groups rows |
| `chipInk` | #171717 | the role chip's word |
| `slate` | #56687A | the admin star and "Admin", the Activity and highlight glyphs, the callout |
| `searchSub` | #3E3F3F | "Search in <group name>" |
| `disabledAction` | #C6C6C6 | a greyed Comment or Repost |
| `disabledLabel` | #B3B3B3 | a disabled "Create" / "Save"; disabled radios |
| `inviteOff` | #8D8D8D | "Invite" while nobody is ticked |
| `toastEdge` | #EBEBEB | the toast's edge |
| `editorStage` | #212121 | the picture editor's stage |
| `error` | #CC1016 | a form's problem (LinkedIn's red; not captured: check on the device) |
| `toolbarShadow` | 17 greys: #E5E5E5 #E8E8E8 #EDEDED #F1F1F1 #F3F3F3 #F5F5F5 #F6F6F6 #F8F8F8 #F9F9F9 #FAFAFA #FBFBFB #FCFCFC #FCFCFC #FDFDFD #FEFEFE #FEFEFE #FEFEFE (one per px, over white) | under every group toolbar |
| `coverLeft`, `coverRight`, `coverDisc` | #D9CBE7, #E6DCEF, #BBA8D3 | the default cover (decision 45) |
| `logoMark` | #8C8C8C | the default logo's groups mark (on `groupGap`) |
| `chartNewMembers`, `chartActiveMembers`, `chartPosts`, `chartPostViews` | #378FE9, #7A8B19, #5F9B41, #E06847 | analytics lines |

Lengths (names prefixed `group` where the timeline already uses the word):

| Token | Value | Token | Value |
|---|---|---|---|
| `groupToolbar` | 56 | `groupToolbarShadow` | 6.5 (17 px) |
| `groupToolbarTitleLeft` | 72 (the form's `groupFormTitleLeft` too) | `groupToolbarTitleBaseline` / `groupFormTitleBaseline` | 35.8 (94 px) / 35.4 (93 px) under the bar's top (device check 4 Dec 2026, §2.0) |
| `groupToolbarGlyphX` | 28 | `groupToolbarGlyphY` | 28.0 (Groups page, form, people, Manage) / 24.2 (group page, About, search), under the bar's top |
| `groupTabRow` | 48 | `groupTabPad` | 12.2 |
| `groupSectionGap` | 8.0 (21 px) | `groupPostGap` | 7.6 (20 px) |
| `groupSide` | 12.2 (32 px) | `groupCoverAspect` | 4 |
| `groupLogo` | 81.9 (215 px) | `groupLogoOverCover` | 40.8 |
| `groupIconRow` | 48 | `groupNameGap` | 8 |
| `groupTypeBaselineGap` | 26.3 | `groupGuide` | 4.2 |
| `groupMembersRow` | 48 | `groupFace` | 32 |
| `groupFaceStep` | 20.2 | `groupButtonsRow` | 48 |
| `groupPill` | 32 | `groupPillWide` | 342.5 |
| `groupPillHalf` | 165.3 | `groupPillGap` | 12.2 |
| `groupMoreCircle` | 32 (in a 48 box at x 359.2) | `groupCardFoot` | 4.2 |
| `groupHeaderBaseline` | 33.9 | `groupHeaderBox` | 51.4 (39.2 for the last card) |
| `groupAboutTextTop` | 51.4 | `groupAboutLines` | 3 |
| `groupFooterRow` | 48 | `groupAdminRow` | 64.4 / 73.9 |
| `groupAdminPhotoBox` / `groupAdminPhoto` | 40 / 36 | `groupAdminTextLeft` | 64 |
| `groupChipHeight` / `groupChipPad` / `groupChipGap` | 19.4 / 4.5 / 4.9 | `groupMessageCentreX` | 379.4 |
| `groupSuggestionRow` | 124.2 | `groupRowTextLeft` | 72 |
| `groupRowDividerLeft` | 64 | `groupRowJoin` | 88 × 32 at (72, +72) |
| `groupPillsRow` | 48 | `groupAllPill` / `groupRecommendedPill` | 43.4 / 133 |
| `groupPinnedRow` | 39.6 | `groupPostHeader` / `groupPostHeaderPinned` | 72 / 64 |
| `groupPostTextLeft` | 68.2 | `groupNameBaseline` / `groupHeadlineBaseline` / `groupThirdBaseline` | T + 14.86 / 31.62 / 48.0 |
| `groupFollowBox` | 91.8 × 46.1 (at 279.6; 319.6 pinned) | `groupMoreBox` | 40 at (371.4, 4.2) |
| `groupBodyPitch` | 18.29 (48 px) | `groupBodyFirstBaseline` | 19.43 |
| `groupBodyToBox` / `groupBodyToCounts` | 12.6 / 8.4 | `groupCountsRow` | 44.2 |
| `groupActionBar` | 44.2 | `groupActionGlyph` / `groupActionGlyphTop` / `groupWordBaseline` | 16 / 5.7 / 34.6 |
| `groupPreviewTop` / `groupPreviewPhoto` / `groupPreviewLeft` | 16 / 32 / 56 | `groupPreviewActions` | 48 (rule at x 88, "Reply" at 97.1) |
| `groupAdminStar` | 14.5 | `groupAudienceGlyph` | 9.1 |
| `groupGuestBar` | 56.4 | `groupFab` / `groupFabRight` / `groupFabBottom` | 56 / 16 / 40 |
| `groupSheetRadius` | 16 | `groupGripBar` / `groupHandle` | 48 / 48 × 6 (top 21) |
| `groupSheetRow` / `groupChoiceRow` | 48 / 54.1 | `groupSheetGlyphLeft` / `groupSheetTextLeft` / `groupChoiceTextLeft` | 24 / 56 / 64 |
| `groupMenuGlyphBox` / `groupMenuTextLeft` / `groupMenuPad` | 48 / 48 / 8 | `groupSheetFoot` | 24 |
| `groupRadio` / `groupRadioStroke` / `groupRadioDot` | 20 / 2 / 10 (centre x 371.4) | `groupToast` | 395.4 × 48.4 at x 8, 8 above the gesture area |
| `groupToastRadius` | 8 | `groupDialogWidth` / `groupDialogRadius` / `groupDialogPad` | 358.1 / 8 / 24 |
| `groupDialogButtons` / `groupDialogButtonMin` / `groupDialogButtonPad` | 56.4 / 64 / 8 | `groupDialogButtonsRight` | 12.2 |
| `groupMemberPad` / `groupMemberPhotoBox` / `groupMemberPhoto` | 12.2 / 40 / 36 | `groupMemberTextLeft` / `groupMemberLineWidth` | 60.2 / 243 |
| `groupMemberMoreX` / `groupMemberMessageX` | 311.2 / 359.2 | `groupMemberDivider` | x 52.2 to 407.2 |
| `groupSearchRow` / `groupSearchStrip` | 48.4 / 1.9 | `groupSearchFieldLeft` / `groupSearchUnderline` | 52.2 / 37.3 under the row's top |
| `groupMineRow` | 76.2 (name +33.2, count +53.0) | `groupDiscoverCard` | 189.7 × 222.5 |
| `groupDiscoverCover` / `groupDiscoverLogo` / `groupDiscoverRadius` | 62.1 / 96 / 7.5 | `groupDiscoverNameBaseline` / `groupDiscoverCountBaseline` / `groupDiscoverPillTop` | 133.4 / 158.9 / 178.3 |
| `groupEmptyArt` / `groupEmptyText` | 128 / 304 | `groupEmptyPill` | 88 × 32 |
| `groupFormSide` / `groupFieldBlock` / `groupFieldPitch` | 24 / 77.7 / 97.9 | `groupFieldLabelBaseline` / `groupFieldUnderline` / `groupFieldHelperBaseline` | 40.75 / 48.4 / 74.3 |
| `groupRadioRing` / `groupRadioRingStroke` / `groupRadioDotForm` | 20.6 / 1.9 / 9.5 (centre x 40) | `groupOptionTextLeft` | 80 |
| `groupCheckbox` | 18.3 (radius 2; centre x 48) | `groupCallout` | 51.8 tall, radius 7.4 |
| `groupPencilCircle` | 32 | `groupIndustryChip` | 137.9 × 32 |
| `groupInviteBar` | 80 | `groupLinkBoxRadius` | 7.5 (repost box: 7 on the stroke) |

### 6.2 `LiType` additions (Roboto; `inherit: false`; single lines at `robotoLine`; "¶ n" = multi-line at pitch n dp)

`_tracking` returns 0 for weight 500 (decision 29); every other role keeps Home's rule (−0.08 at 14 sp 400 and 700).
Decision 29 settled: device check 4 Dec: 16 sp 500 roles within 1 %: no tracking.

| Role | sp / weight / colour | Role | sp / weight / colour |
|---|---|---|---|
| `toolbarTitle` | 20.4/500 #191919 (device check 4 Dec 2026: LinkedIn's "Groups" 169 px wide, cap 38 px, where 20 sp drew 164 and 37) | `toolbarAction` | 16/500 #404040 |
| `formAction` / `formActionOff` | 14/500 #0A66C2 / #B3B3B3 | `inviteAction` / `inviteActionOff` | 16/500 #0A66C2 / #8D8D8D |
| `groupField` | 16/400 #191919 | `groupFieldHint` | 16/400 #666666 |
| `inviteField` / `inviteHint` | 18/400 #191919 / #666666 | `listSearch` / `listSearchHint` | 14/400 #191919 / #666666 |
| `tab` / `tabSelected` | 14/500 #404040 / #01754F | `emptyTitle` | 24/700 #191919 ¶ 28.13 |
| `emptyBody` | 14/400 #666666 ¶ 16.38 | `emptySmallTitle` | 16/500 #191919 |
| `groupName` | 24/700 #191919 ¶ 28.19 | `typeKind` / `typeCount` | 14/500 / 14/400 #191919 |
| `membersCount` | 14/400 #1A1A1A | `cardHeader` | 20/700 #191919 |
| `aboutText` | 14/400 #1A1A1A ¶ 16.38 | `footerLink` | 16/500 #0A66C2 |
| `pillFilled` | 16/500 #FFFFFF | `pillPrimary` | 16/500 #0A66C2 |
| `pillSecondary` | 16/500 #404040 | `textButtonGrey` | 16/500 #666666 |
| `personName` | 16/500 #000000 | `personLine` | 14/400 #000000 ¶ 16.38 |
| `personMeta` / `personStanding` | 12/400 / 12/500 #666666 | `roleChip` | 14/500 #171717 |
| `discoverName` / `discoverCount` | 16/500 #1A1A1A / 12/400 #666666 | `activityText` | 14/400 #191919 |
| `detailLabel` / `detailValue` | 14/400 #1A1A1A / #666666 | `sheetTitle` | 18/500 #191919 |
| `sheetRowText` | 14/500 #666666 | `choiceLabel` / `choiceSub` | 16/500 #404040 / 12/400 #666666 |
| `dialogTitle` | 20/500 #191919 ¶ 23.44 | `dialogText` | 16/400 #191919 ¶ 18.75 |
| `dialogButton` | 14/500 #666666, letter-spacing 1.26 | `toast` | 14/400 #191919, letter-spacing −0.2 |
| `welcomeTitle` / `welcomeSub` | 16/700 #191919 ¶ / 16/400 #666666 | `noteSender` / `noteText` | 14/500 #1A1A1A / 14/400 #191919 ¶ 16.4 |
| `welcomeCardTitle` / `welcomeCardText` | 16/700 #191919 ¶ 18.75 / 16/400 #1A1A1A ¶ 18.7 | `countBadge` | 14/500 #0A66C2 |
| `groupAuthor` | 16/700 #404040 | `adminBadge` | 12/700 #56687A |
| `followLink` | 16/500 #0A66C2 | `pinnedText` | 14/400 #1A1A1A |
| `pinPrompt` | 14/400 #666666 ¶ 16.38 | `groupBody` | 14/400 #1A1A1A ¶ 18.29 |
| `groupBodyTitle` | 14/600 #1A1A1A ¶ 18.29 | `groupBodyMore` | 14/400 #666666 ¶ 18.29 |
| `groupBodyLink` / `groupBodyBold` | 14/700 #0A66C2 / #1A1A1A ¶ 18.29 | `countsText` | 14/400 #666666 |
| `actionWord` / `actionWordOff` | 12/500 #404040 / #C6C6C6 | `previewName` | 14/500 #1A1A1A |
| `previewText` | 14/400 #1A1A1A ¶ 16.4 | `previewAction` | 12/500 #666666 |
| `guestFooter` | 14/400 #1A1A1A ¶ 16.38 | `suggestTitle` / `suggestSub` | 14/500 #191919 / 12/400 #3E3F3F |
| `searchAllLink` | 14/500 #0A66C2 | `footerSentence` / `footerSentenceLink` | 14/400 #191919 / 14/700 #0A66C2 ¶ 16.4 |
| `formLabelFloat` / `formHelper` / `formError` | 12/400 #666666 / #666666 / #CC1016 | `formSection` | 14/400 #666666 |
| `formStrong` | 14/400 #1A1A1A | `formOptionHint` | 12/400 #666666 ¶ 14.48 |
| `formSentence` | 14/400 #191919 ¶ 16.38 | `callout` / `calloutLink` | 14/400 / 14/700 #56687A ¶ 16.38 |
| `figure` / `figureLabel` | 24/700 #191919 / 14/400 #666666 | `chartLabel` | 12/400 #666666 |
| `noticeText` | 12/400 #616161 ¶ 14.48 | | |

A role whose words run 500 measures ~3 % narrower here than on the phone (LI-OUT §19): judged on the device (decision
24), never by widening a box. The device check of 4 Dec 2026 found the 16 sp 500 words within 1 % and the 20 sp
titles 2 % small, hence `toolbarTitle`'s 20.4 sp.

### 6.3 New `LiGlyph` values (an enum value and an `_artOf` case each; `li_look_test.dart` checks their ink boxes)

Drawn from Lucide's stroke paths (the `d` strings of its published 24-unit SVGs, written into `_artOf` as the existing
cases are, e.g. `LiGlyph.bell`'s `'M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9 M10.3 21a1.94 1.94 0 0 0 3.4 0'`,
`li_icons.dart:373-378`) fitted with `_Art(box, outline:, ink:)` to the ink LinkedIn measured, except where a line says
traced. The `lucide_icons_flutter` dependency is no source of them: it ships a font and, in
`assets/lucide.symbol.svg`, filled contours with Lucide's 2-unit stroke already expanded, which `outline:` cannot
stroke at 1.5 dp; use that file only to check a shape. Outline 1.5 dp, flat ends, as every `LiIcon`.

| Glyph | Ink (w × h) in its box | Colour where drawn | Source | Used by |
|---|---|---|---|---|
| `groupPeople` | 16.0 × 9.9 in 16; 24.0 × 16.4 in 24 | #404040 type line; #666666 post page row; #56687A highlights | traced: three heads, the middle one taller, shoulders on one base line | type line, post page row, highlights, Manage "Members", "Post to … Group" rows |
| `pin` | 17.1 × 21.3 in 24 | #666666 (rows), #404040 (menu) | Lucide `pin` | "Pinned by admin", the strip, Pin / Unpin |
| `starFilled` | 14.5 × 14.5 in 16 (fill) | #56687A; #404040 on Manage | traced five-point star, filled | "★ Admin", Manage "Admins" |
| `info` | 17.9 × 17.9 in 24 | #404040 page; #666666 toast | traced: a rounded square holding a serif "i" | "View group info", toasts, help buttons, the badge's "?" |
| `infoFilled` | 11.8 × 11.8 in 16 (fill, the "i" knocked out) | #56687A | traced | the create form's callout |
| `bellRinging` | 21.7 × 20.2 in 24 | #404040 | Lucide `bell-ring` | the bell sheet's "All" |
| `bellOff` | 19.4 × 19.4 in 24 | #404040 | Lucide `bell-off` | the bell sheet's "Off"; the icon row while off |
| `chevronRight` | 6.9 × 13.0 in 24 | #404040 | Lucide `chevron-right` | members row, waiting rows, Manage rows, "Group" in post settings |
| `chevronDown` | 17.1 × 8.8 in 24 | #0A66C2 | Lucide `chevron-down` | "Show N more admins" |
| `forward` | 19.4 × 20.2 in 24 | #404040 | traced (g06-group-more, m14-row-more): LinkedIn's hollow arrow, its head pointing right, its tail curving down to a flat foot at the lower left; sharp corners | "Share this group" |
| `settings` | 20.2 × 20.2 in 24 | #404040 | Lucide `settings` | "Manage group", Manage's approval row, the approval tip |
| `leave` | 20.2 × 20.2 in 24 | #404040 | Lucide `log-out` | "Leave this group", "Withdraw request" |
| `filters` | 17.9 × 16.4 in 24 | #404040 | traced (m09-invite): LinkedIn's two sliders, each line broken by a 2.7 dp knob, the upper right of the middle, the lower left of it; the ink 0.2 dp right of and below the box's middle, as LinkedIn's | the invite page's filters |
| `lock` | 7.6 × 9.1 in 11 | #666666 | Lucide `lock` | a private group's audience on its cards |
| `pencil` | 12.2 × 12.2 in 16 | #0A66C2 | Lucide `pencil` | the form's picture buttons |
| `toolbarBack` (after `pencil`, so no earlier glyph's cell moves) | 16.4 × 12.6 in 24 | #666666 | traced (g02, m07, m13; g05, m03, g07, g11): the point at (4.75, 12), arms at 45° to (10.7, 6.05) and (10.7, 17.95), the shaft to x 20; flat ends, a sharp point; Home's `back` (arms to 7 dp, 40 × 39 px of ink) is unchanged | `LiToolbar`'s back, in both placements |

Existing glyphs reused: `close`, `search` (drawn to a 19.8 ink), `more` (16 on cards, ~21 on rows), 
`moreHorizontal`, `plus`, `clock`, `check`, `bell`, `edit`, `send`, `share`, `link`, `bookmark(Filled)`, `flag`,
`block`, `trash`, `comment`, `connections` (Activity), `globe`, `personPlus`, `image`, `document`, `poll`,
`messaging`, `trending`, `like`, `repost` (at 16 in the group bar), `caretDown`, `arrowRight`.

### 6.4 The kit (`li_group_kit.dart`; none reads a provider unless named)

- `LiToolbar({LiToolbarLeading leading = back, bool groupPlacement = false, String? title, Widget? middle, List<Widget>
  actions = const [], VoidCallback? onLeading, Key? leadingKey})` and `LiToolbarShadow` (the 17 px ramp, drawn over
  what lies under it). Its back draws `LiGlyph.toolbarBack` (§6.3), its title `LiType.toolbarTitle` (§2.0, §6.2).
  `leadingKey` is a page's own key for the leading button (§7: `form-close`, `editor-back`), set
  around it; the button keeps the kit's `li-toolbar-back` / `li-toolbar-close`.
- `LiTabRow({required List<String> tabs, required int index, required ValueChanged<int> onTap, List<Key>? tabKeys})`
  (left-aligned, content-sized, the 2 dp #01754F underline, the #DFDEDA divider; semantics "<tab>, Tab i of n").
  `tabKeys` are a page's own keys, one per tab in order (§7: `groups-tab:<name>`, `editor-tab:<id>`), set around each
  tab; the tab keeps the kit's `li-tab:<i>`.
- `LiGroupPill({required String label, required LiPillLook look, LiGlyph? glyph, double? width, VoidCallback? onTap,
  bool enabled = true, String? semanticLabel, bool shadow = true})`; `LiPillLook {filled, primary, secondary, choice,
  choiceOn, textGrey, textDark}` (32 drawn in 48; filled with Join's ~2 dp shadow unless `shadow: false`, the welcome
  screen's "Continue to group", 2.10.2; `choiceOn` = #01754F fill).
- `LiRoundButton({required LiGlyph glyph, required VoidCallback onTap, required String semanticLabel})` (the 32 dp ring).
- `showGroupSheet<T>(BuildContext context, {required WidgetBuilder builder})` (the groups shell); rows
  `GroupSheetRow({LiGlyph? glyph, required String label, VoidCallback? onTap, Widget? trailing, double glyphSize =
  24})` (`glyphSize` draws the glyph smaller, centred in its 24 dp box: the share sheet's `send` at 22.6, so its ink is
  LI-MEM §8's 19.8),
  `GroupMenuRow({required LiGlyph glyph, required String label, VoidCallback? onTap, bool enabled = true})`,
  `GroupSheetTitle(String text)`, `GroupChoiceRow({required LiGlyph glyph, required String label, String? sub,
  required bool selected, required VoidCallback onTap})`, `GroupRadioMark({required bool selected})`.
- `LiRadioOption({label, hint, selected, enabled, onTap})`, `LiCheckOption({label, hint, value, enabled, onChanged})`,
  `LiCheckbox({value, onChanged, enabled})` (the create form's controls).
- `showGroupToast(BuildContext context, String text)` and `showLiDialog(BuildContext context, {required String title,
  required String message, required String action, String cancel = 'Cancel'})` → `Future<bool>`.
- `LiUnderlineField({label, helper, error, controller, maxLength, maxLines, minLines, keyboardType, onChanged,
  counter})` (the create form's); `LiListSearchRow({hint, controller, onChanged, onClear})` (Discover, people);
  `LiNoticeBlock(String text)` (#F2F2F2, `info` #3D3D3D, 12/400 #616161).
- `LiCardSection({String? title, required Widget child, Widget? footer, bool lastHeader = false})` (a white card on a
  group ground, header 20/700).
- `LiFacePile({required List<FeedPicture?> photos, required List<String> initials, double size = 32, double step =
  20.2})` (a face without a photo is `LiGhostAvatar` whatever its initials, which only a photo that fails to load falls
  back to); `LiChevronRow({required String label, int? count, required VoidCallback onTap, LiGlyph? glyph, String? sub,
  int subLines = 1})` (waiting rows, Manage rows; `sub` on up to `subLines` lines, the row a 12 sp line taller for each
  beyond the first); `RoleChip(String text)`; `LiEmptyState({required GroupArtKind art, required String
  title, String? body, Widget? action})`; `LiSpinner()` (24 dp, #0A66C2, stroke 2).

### 6.5 Art (`li_group_art.dart`)

- `GroupCoverArt({FeedPicture? cover, double? height})`: the cover, `BoxFit.cover`, at `sizedUpload(…, 1080)`, or the
  default (the website's 800 × 200 SVG geometry drawn with `CustomPaint`, cover-fitted to the box as `xMidYMid slice`
  (one even scale that fills it, centred, the rest clipped; the Discover card's 3:1 strip loses a little of each side):
  halves #D9CBE7 / #E6DCEF, discs #BBA8D3 at (552, 100) and (752, 100), r 92).
- `GroupLogoArt({FeedPicture? logo, required double size, double frame = 0})`: the logo fitted on white (letterboxed),
  square, or the #E9E5DF tile with `Icons.groups_rounded` #8C8C8C at 60 %; an optional white frame.
- `GroupIllustration(GroupArtKind kind, {double size = 128})`, `GroupArtKind {posts, members, admins, blocked,
  requests, invited, pending}`: the website's drawings (`groupIllustrations.tsx`, 160 × 120) ported to `CustomPaint`
  and fitted into a 128 dp box.

## 7. Keys (`ValueKey<String>`; `<slug>`, `<id>` (a post's), `<userId>` filled in)

| Screen | Keys |
|---|---|
| Kit | `li-toolbar`, `li-toolbar-back`, `li-toolbar-close`, `li-tab:<i>`, `group-sheet`, `group-sheet-row:<id>`, `li-dialog`, `li-dialog-cancel`, `li-dialog-confirm`, `li-toast`, `li-toast-close`, `li-spinner`, `li-empty`, `li-empty-action`, `li-notice` |
| Groups page | `groups-page`, `groups-create`, `groups-tab:mine`, `groups-tab:requested`, `groups-tab:discover`, `groups-invitations`, `groups-invitation:<slug>`, `groups-ignore:<slug>`, `groups-accept:<slug>`, `groups-mine-list`, `groups-row:<slug>`, `groups-row-more:<slug>`, `groups-requested-list`, `groups-requested-row:<slug>`, `groups-withdraw:<slug>`, `groups-footer-search`, `groups-empty`, `groups-empty-discover`, `groups-search`, `groups-search-clear`, `groups-found`, `groups-grid`, `groups-card:<slug>`, `groups-discover-empty` (Discover's "No group matches …" / "There are no groups yet…" line), `groups-more` (Discover's next-page spinner row), `groups-loading`, `groups-error`, `groups-retry` |
| Join pill (every look) | `group-pill:<slug>` (its words tell the state) |
| Group page | `group-page`, `group-search-field`, `group-cover`, `group-logo`, `group-info`, `group-bell`, `group-name`, `group-type`, `group-badge`, `group-earn-badge`, `group-members-row`, `group-join`, `group-requested`, `group-accept`, `group-ignore`, `group-invite`, `group-manage`, `group-share`, `group-more`, `group-waiting-line`, `group-invite-line`, `group-waiting-requests`, `group-waiting-pending`, `group-setup`, `group-tip:<id>`, `group-tip-action:<id>`, `group-tip-close:<id>`, `group-welcome-card`, `group-welcome-view`, `group-welcome-close`, `group-about-card`, `group-about-all`, `group-activity`, `group-connections`, `group-highlights`, `group-admins`, `group-admin:<userId>`, `group-admin-message:<userId>`, `group-admins-more`, `group-suggestions`, `group-suggestion:<slug>`, `group-pills`, `group-sort:all`, `group-sort:recommended`, `group-feed`, `group-feed-empty`, `group-feed-more`, `group-feed-error`, `group-fab`, `group-guest-footer`, `group-guest-join`, `group-not-found`, `group-not-found-all`, `group-error`, `group-retry`, `group-loading` |
| Group card (group look) | Home's (`li-card:<id>`, `li-author:<id>`, `li-more:<id>`, `li-body:<id>`, `li-body-more:<id>`, `li-photo:<id>:<i>`, `li-video:<id>`, `li-file:<id>`, `li-article:<id>`, `li-repost-of:<id>`, `li-like:<id>`, `li-comment:<id>`, `li-repost:<id>`, `li-send:<id>`, `li-impressions:<id>`) and `li-pinned:<id>`, `li-pin-strip:<id>`, `li-pin-this:<id>`, `li-admin:<id>`, `li-follow:<id>`, `li-counts:<id>`, `li-counts-reactions:<id>`, `li-counts-comments:<id>`, `li-preview:<id>`, `li-preview-like:<id>`, `li-preview-reply:<id>`, `li-repost-follow:<id>` (the "+ Follow" in a repost's box; `<id>` the reposting post's) |
| Group post menu | Home's `menu:<item>` and `menu:copy-link`, `menu:pin`, `menu:unpin` |
| Post page | `li-group-row:<id>` |
| More sheet rows | `group-sheet-row:share`, `…:manage`, `…:edit`, `…:withdraw`, `…:invite`, `…:notifications`, `…:leave` |
| Bell sheet | `group-bell-sheet`, `group-bell:all`, `group-bell:off` |
| Share sheet | `group-share-sheet`, `group-share:post`, `group-share:message`, `group-share:via`, `group-share:copy` |
| Badge sheet | `group-badge-sheet`, `group-badge-posts`, `group-badge-people`, `group-badge-start-post` |
| About | `group-about-page`, `about-description`, `about-details`, `about-detail:<label>`, `about-activity`, `about-rules`, `about-approval`, `about-admins`, `about-admin:<userId>`, `about-admin-message:<userId>`, `about-admins-more` |
| Group search | `group-search-page`, `group-search-input`, `group-search-posts`, `group-search-all`, `group-search-results`, `group-search-empty` |
| Welcome screen | `group-welcome-page`, `group-welcome-close`, `group-welcome-note`, `group-welcome-continue` |
| People page | `people-page:<list>`, `people-search`, `people-filter:location`, `…:company`, `…:industry`, `…:school`, `people-filter-reset`, `people-me`, `people-row:<userId>`, `people-row-more:<userId>`, `people-row-message:<userId>`, `people-approve:<userId>`, `people-decline:<userId>`, `people-withdraw:<userId>`, `people-unblock:<userId>`, `people-invite`, `people-empty`, `people-none-found`, `people-not-allowed`, `people-search-clear`, `people-not-found`, `people-not-found-all`, `people-go-to-group`, `people-error`, `people-retry`, `people-loading`, `people-list`; the filter sheet `filter-sheet:<filter>`, `filter-value:<value>`, `filter-reset`, `filter-show`; the row sheet `person-sheet-row:connect`, `…:withdraw-invitation`, `…:make-owner`, `…:make-manager`, `…:make-member`, `…:remove`, `…:block` |
| Invite page | `invite-page`, `invite-close`, `invite-send`, `invite-search`, `invite-filters`, `invite-filter:<filter>`, `invite-row:<userId>`, `invite-check:<userId>`, `invite-selected`, `invite-unselect-all`, `invite-approval-note`, `invite-limit`, `invite-failures`, `invite-empty`, `invite-error`, `invite-retry`, `invite-list` |
| Manage | `manage-page`, `manage-row:members`, `…:admins`, `…:requests`, `…:invited`, `…:blocked`, `…:pending`, `…:review`, `…:growth`, `…:engagement`, `…:edit`, `…:join-rules`, `…:welcome-note`, `…:delete`, `manage-not-allowed`, `manage-not-found` |
| Pending posts | `pending-page`, `pending-post:<id>`, `pending-video:<id>:<i>`, `pending-approve:<id>`, `pending-decline:<id>`, `pending-empty`, `pending-more-retry`; the review sheet `review-sheet`, `review-check`, `review-save` |
| Analytics | `analytics-page:growth`, `analytics-page:engagement`, `analytics-range:15`, `…:30`, `…:90`, `analytics-dates`, `analytics-figure:<newMembers|activeMembers|posts|postViews>`, `analytics-help:<figure>`, `analytics-chart`, `analytics-line:<series>`, `analytics-no-data`, `analytics-demographics`, `analytics-by`, `analytics-by:<title|location|company|industry|school>`, `analytics-demo-row:<i>`, `analytics-error` |
| Automatic approval | `rules-page`, `rules-save`, `rules-option:anyone`, `…:criteria`, `…:admin`, `rules-industries`, `rules-add-industry`, `rules-industry:<key>`, `rules-titles`, `rules-add-title`, `rules-title:<i>`, `rules-skills`, `rules-add-skill`, `rules-skill:<i>`, `rules-photo`, `rules-connections`, `rules-connections-field`, `rules-groups`, `rules-groups-field`, `rules-error` |
| Welcome note editor | `welcome-editor`, `welcome-field`, `welcome-count`, `welcome-save`, `welcome-remove` |
| Form | `group-form`, `form-close`, `form-submit`, `form-cover`, `form-cover-edit`, `form-logo`, `form-logo-edit`, `form-name`, `form-description`, `form-industry-add`, `form-industry:<key>`, `form-location`, `form-location-option:<i>`, `form-rules`, `form-type:public`, `form-type:private`, `form-type-fixed`, `form-listed:listed`, `form-listed:unlisted`, `form-member-invites`, `form-post-approval`, `form-topics`, `form-delete` (Edit group's "Delete this group"), `form-error`, `form-industry-option:<key>` (the industry sheet's rows); the picture sheet `picture-sheet:edit`, `…:change`, `…:remove` |
| Picture editor | `image-editor`, `editor-back`, `editor-close`, `editor-stage`, `editor-tab:crop`, `…:filter`, `…:adjust`, `editor-rotate-left`, `editor-rotate-right`, `editor-flip-h`, `editor-flip-v`, `editor-zoom`, `editor-zoom-in`, `editor-zoom-out`, `editor-straighten`, `editor-filter:<id>`, `editor-adjust:<id>`, `editor-change`, `editor-apply`, `editor-problem` |
| Global search | the search's own convention (`Key`, not `ValueKey`): the chip `search.chip.group`, a hit row `group:<id>` (`SearchHit.key`), its pill `search.join.<slug>` |
| Post box | `composer-audience:group`, `composer-places`, `composer-places-back`, `composer-place:<id>`, `composer-place-badge`, `composer-place-notice` |
| Drawer | `account-groups` |

## 8. Builders

Rules for every builder (as HOME_TIMELINE §4): `flutter analyze` clean for every file touched; `dart format -l 120`;
never build or install an APK, never run the app on the emulator, never commit or push; **never edit a file another
builder owns** — a change needed there goes in the report with its exact words; never stage `test/golden/failures/*`.
Code against the signatures in §4-§6 exactly; where this contract and the code disagree, the code's existing names
win and the report says so. Words come from §2 verbatim. Folders are under `lib/features/groups/` unless written in
full. "Owns" means creates or edits; nobody else touches it.

### 8.1 Phase 1: the foundation builder (alone, before everyone else)

Owns:
- `data/group_models.dart` (with `GroupSummary.fromSuggestion(GroupSuggestion)`, S2), `data/group_json.dart`, `data/groups_repository.dart`, `data/api_groups_repository.dart`,
  `data/demo_groups_repository.dart`, `data/post_places.dart` (§3).
- `groups_controller.dart`, `group_feed_controller.dart`, `group_events.dart`, `group_tips_store.dart`,
  `groups_nav.dart`, `groups_scope.dart` (§4, §5.2).
- `join/join_flows.dart`, `join/group_join_pill.dart`, `sheets/group_sheets.dart` (2.9.2, 2.9.3, 2.10; shared by the
  directory, the page and the search).
- `lib/features/timeline/look/li_look.dart`, `li_icons.dart` (§6.1-6.3), `li_group_kit.dart`, `li_group_art.dart`
  (§6.4-6.5, the seven illustrations included).
- `lib/features/timeline/card/group_card_context.dart` (§5.3).
- `lib/features/timeline/timeline_controller.dart` (§4.3, nothing else in it).
- `lib/features/feed/feed_models.dart` (`FeedPost.groupPinned` + `copyWith`, `FeedGroupRef.authorIsAdmin`,
  `RepostedPost.showFollow` + `copyWith`), `lib/features/feed/forum_json.dart` (reads the first two; sets the third,
  §4.8).
- `lib/app.dart` (§5.2's providers; nothing else).
- **Stubs** with the exact signatures of §5.1 (bodies `async {}` / `null`) in `directory/groups_screen.dart`,
  `page/group_page_screen.dart`, `page/about_screen.dart`, `page/group_search_screen.dart`, `page/welcome_note_screen.dart`,
  `page/group_more_sheet.dart`, `people/people_screen.dart`, `people/invite_screen.dart`, `manage/manage_screen.dart`,
  `manage/pending_posts_screen.dart`, `manage/join_rules_screen.dart`, `manage/welcome_note_editor.dart`,
  `form/group_form_screen.dart`, `form/image_editor_screen.dart`; from phase 2 each belongs to its builder. Also the
  **signature only** of `openPostComposer` in `lib/features/timeline/composer/post_composer.dart`: the three new
  optional parameters (`FeedGroupRef? place, String? placeNotice, String? initialText`), accepted and not yet used;
  from phase 2 the file is the wiring builder's. And the **signature only** of the group look in
  `lib/features/timeline/card/li_post_card.dart`: `enum PostCardLook { home, group }` and `LiPostCard({…, PostCardLook
  look = PostCardLook.home})`, accepted and drawn as Home's card for both until phase 2, so the Page builder compiles
  against it while the Card builder fills it; from phase 2 the file is the Card builder's.
- `test/helpers/groups_harness.dart` (new: `groupsFixture(file)`, `groupsStatus(file)`, `groupsWritten(file)`, JSON
  builders `groupCardJson`, `groupDetailJson`, `groupViewerJson`, `memberJson`, `invitationJson`, `candidateJson`,
  `heldPostJson`, `analyticsJson`; `groupsApi(routes)` over `FakeApi` with `groupsQuietRoutes()`;
  `groupsClientOn(api)` (one `ApiClient` for both repositories); `groupsRepositoryOn(api, {viewerId})`;
  `groupsTimelineOn(api, {viewerId})`; `GroupsNavSpy`; `groupsApp(timeline, groups, child, {nav, timelineNav,
  background})`; `settleGroups(tester)`), `test/helpers/offline_feed.dart` (`OfflinePictures.post` copies
  `groupPinned`).
- `test/fixtures/groups/written/*.json` (§3.5, decision 67).
- Tests: `test/groups_data_test.dart`, `test/groups_controller_test.dart`, `test/group_feed_controller_test.dart`,
  `test/timeline_adopt_test.dart`, `test/groups_join_test.dart`, `test/li_look_test.dart` (ink boxes of the 15 new
  glyphs, added); goldens `test/golden/groups_kit_golden_test.dart` (`groups_kit_toolbar.png`, `groups_kit_tabs.png`,
  `groups_kit_pills.png`, `groups_kit_sheet.png`, `groups_kit_bell.png`, `groups_kit_share.png`,
  `groups_kit_toast.png`, `groups_kit_dialog.png`, `groups_kit_empty.png`, `groups_kit_art.png`,
  `groups_kit_glyphs.png`) and the regenerated `li_look_icons.png`.
- `docs/backend-requests/groups.md` (decision 77).

Done when: everything compiles with the stubs; the app runs its Home unchanged; every existing test and golden passes
except `li_look_icons.png` (regenerated, its first 39 cells unchanged); the new tests pass.

### 8.2 Phase 2: seven builders in parallel

| Builder | Owns | Builds | Its tests and goldens |
|---|---|---|---|
| **Directory** | `directory/**` | 2.1: the Groups page (toolbar, tabs, My groups with the invitations section, rows, the row sheet, the footer, Requested, Discover's search, count and grid, empty, loading and failed states, `?tab=` and `q`) | `test/groups_directory_test.dart`; `test/golden/groups_directory_golden_test.dart`: `groups_mine.png` (invitations and rows), `groups_mine_empty.png`, `groups_requested.png`, `groups_requested_empty.png`, `groups_discover.png`, `groups_discover_search.png`, `groups_row_sheet.png` |
| **Page** | `page/**` | 2.2 (frame, toolbar, top card per state, setup carousel, welcome card, About card, the outsider's cards incl. the admin rows of 2.7.1, pills, feed host with `GroupFeedController` and `GroupCardContext`, guest footer, compose button and posting, pinning through `GroupsController.setPinned` + `refresh`, legacy tabs, loading / not found / failed), 2.7 About, 2.8 group search, 2.9.1 more sheet, 2.9.4 badge sheet, 2.10.2 welcome screen | `test/group_page_test.dart` (every reader state from the `group-*.json` fixtures and `written/`; every control's call), `test/group_about_test.dart`, `test/group_search_test.dart`, `test/group_welcome_test.dart`; `test/golden/group_page_golden_test.dart`: `group_public_outsider.png`, `group_public_outsider_scrolled.png`, `group_private_outsider.png`, `group_private_outsider_scrolled.png`, `group_requested_private.png`, `group_invited_private.png`, `group_member.png`, `group_member_feed.png`, `group_manager.png`, `group_staff.png`, `group_not_found.png`, `group_about.png`, `group_about_end.png`, `group_search.png`, `group_search_results.png`, `group_welcome.png`, `group_welcome_card.png`, `group_more_member.png`, `group_more_manager.png`, `group_more_outsider.png`, `group_badge_sheet.png` |
| **Card** | `lib/features/timeline/card/**` (not `group_card_context.dart`), `lib/features/timeline/sheets/post_menu_sheet.dart`, `lib/features/timeline/post/timeline_post_screen.dart` | 2.3 the group look (`PostCardLook`, the header, pinned row, strip, words at 18.29, counts line, labelled bar, preview, repost box), 2.4 the group menu, 2.5 the post page's group row; Home's paths unchanged | `test/group_card_test.dart`; `test/golden/group_card_golden_test.dart`: `group_card_member.png`, `group_card_outsider.png`, `group_card_pinned.png`, `group_card_pin_strip.png`, `group_card_admin.png`, `group_card_private.png`, `group_card_photo.png`, `group_card_repost.png`, `group_card_reacted.png`, `group_card_discussion.png`, `group_card_held.png`, `group_menu_outsider.png`, `group_menu_member.png`, `group_menu_manager.png`, `group_menu_author.png`, `post_page_group_row.png` |
| **People** | `people/**` | 2.11 the people page for the five lists (search, filter pills and sheets, rows, the reader's row, row sheet with network and manager rows and their confirmations, Approve/Decline/Withdraw/Unblock, empties), 2.12 the invite page; `GroupPeopleController`, `InvitePickerController` | `test/group_people_test.dart`, `test/group_invite_test.dart`; goldens `group_members.png`, `group_members_filtered.png`, `group_filter_sheet.png`, `group_person_sheet_owner.png`, `group_admins.png`, `group_requests.png`, `group_invited_empty.png`, `group_blocked_empty.png`, `group_invite.png`, `group_invite_selected.png`, `group_invite_filters.png`, `group_invite_failures.png` |
| **Manage** | `manage/**` | 2.13 Manage, 2.14 pending posts and the review sheet, 2.15 Growth and Engagement (the native chart and the ranked bars), 2.16 automatic approval and its sheets, 2.17 the welcome note editor (2.14, 2.16 and 2.17 behind the three entry points of 5.1 the group page also opens), the delete dialog; `HeldPostsController`, `GroupAnalyticsController` | `test/group_manage_test.dart`, `test/group_analytics_test.dart`, `test/group_join_rules_test.dart`, `test/group_welcome_editor_test.dart`; goldens `group_manage.png`, `group_manage_not_allowed.png`, `group_pending.png`, `group_pending_empty.png`, `group_review_sheet.png`, `group_growth.png`, `group_engagement.png`, `group_analytics_no_data.png`, `group_rules_admin.png`, `group_rules_criteria.png`, `group_rules_anyone.png`, `group_welcome_editor.png`, `group_delete_dialog.png` |
| **Form** | `form/**` | 2.18 create and edit (fields, limits, the diff for `PATCH`, pictures and their sheet, the city suggestions), 2.19 the editor, §4.6's pure rules (`image_edit.dart`) and `renderEdit` (`image_render.dart`); a `GroupFormEnvironment` seam for the file picker (`FilePicker.pickFile(type: image)`; the source decoded at most 2,400 px wide) | `test/image_edit_test.dart` (every case of `imageEdit.spec.ts`, ported), `test/image_render_test.dart` (a small known picture through crop, turn, mirror, each filter and the vignette, compared by pixel), `test/group_form_test.dart`; goldens `group_form_create.png`, `group_form_private.png`, `group_form_filled.png`, `group_form_edit.png`, `group_editor_crop.png`, `group_editor_filter.png`, `group_editor_adjust.png` |
| **Wiring** | `lib/features/profile/profile_drawer.dart`; `lib/app_site_pages.dart`; `lib/features/notifications/notification_target.dart`; `lib/app_notifications.dart`; `lib/features/search/search_models.dart`, `repository_sources.dart`, `search_screen.dart` (`SearchEnvironment.rowActions`), `search_widgets.dart` (`HitRow.trailing`), `feature_catalogue.dart`; `lib/app_search.dart`; `lib/features/timeline/modules/groups_module.dart`, `module_look.dart` (`ModuleCard.onShowAll` optional); `lib/features/timeline/composer/post_composer.dart`, `post_box.dart`, `post_settings_sheet.dart`, `composer_environment.dart` (drafts per member and place, Home's key unchanged), `composer_rules.dart` (the new words); `lib/features/timeline/data/timeline_models.dart` (`PostDraft.place`), `lib/features/timeline/data/demo_timeline_repository.dart` (`createPost` keeps the place); `docs/WEBSITE_HANDOFFS.md`, `docs/NOTIFICATION_TARGETS.md`, `docs/screens/profile_menu.md` | 2.20, 2.21, 2.22, 5.4, 5.5 | `test/groups_wiring_test.dart` (the drawer row; every path of 5.4 → the `GroupsNavSpy` call; every href of 5.5 → kind → opener), `test/composer_group_test.dart` (a fixed place: badge, placeholder, notice, `groupId` / `chapterId` / `councilId` sent, `audience` ANYONE, the draft kept per place, `initialText`; "Post to … Group": rows, sub-headings, the private hint, a choice, clearing it), `test/search_groups_test.dart` (`GroupsSource` mapping and paging, the row's pill, the `groups` place); goldens `timeline_composer_group.png`, `timeline_composer_places.png`; the updates of §9.3 |

Seams between them (each a signature in §4-§6; nobody waits for another phase-2 builder):
- Directory, Page and Wiring use the foundation's `GroupJoinPill`, flows and sheets.
- Page uses Card's group look by `LiPostCard(look: PostCardLook.group)` under `GroupCardContext` (the phase-1
  signature, 8.1), People's and Manage's screens and Form's editor through `GroupsNav` only; Card never imports
  `lib/features/groups/`. Until Card's look is merged the Page builder's posts draw as Home's card, so the Page
  goldens that show a post (`group_public_outsider.png`, `group_public_outsider_scrolled.png`, `group_member.png`,
  `group_member_feed.png`, `group_manager.png`, `group_staff.png`, `group_search_results.png`) are written as tests in
  phase 2 and their PNGs made by the lead in phase 3 (8.3); the Page builder's widget tests find cards by their keys,
  not by their look.
- Page and the foundation's share sheet reach the post box only through `GroupsNav.composeInGroup` and
  `GroupsNav.shareInPost`, whose defaults call `openPostComposer(place:, placeNotice:, initialText:)` (the signature
  the foundation put in place, 8.1); Wiring makes the box honour them. Their tests assert on `GroupsNavSpy`, never on
  the box's drawing.
- Manage opens People's page for its five membership rows and Form's editor for "Edit group"; Page opens Manage's
  pending posts, join rules and welcome-note editor through `GroupsNav.openPendingPosts` / `openJoinRules` /
  `openWelcomeEditor` (5.1); Form opens the new group through `GroupsNav.openGroup(…, replace: true)`.

### 8.3 Phase 3: the lead

Merges phase 2, makes the Page goldens that show posts (8.2) against Card's merged look, runs the whole suite and every
golden, then checks on the device beside LinkedIn (view only):
the 500-weight widths (decision 24), the toast's time, the compose button's return, the form's error red, the toolbar
shadow over a cover, the Discover grid's scroll, the guest footer's trigger, a picture through the editor end to end
against the local API, and the dev server's answers to every read (`api_contract.md` §16 says they match).

## 9. Test plan

### 9.1 What every test uses

- Unit and widget tests run the real `GroupsController` / `GroupFeedController` / `TimelineController` over
  `ApiGroupsRepository` / `ApiTimelineRepository` sharing one `ApiClient` on one `FakeApi` (`account_harness.dart`:
  `ApiReply.refusal(status, message, code:)` gives the `GROUP.*` refusals) answering the fixtures of §3.5, so every
  assertion names **the route, the query and the body** the screen sent (`api.last('POST /groups/<slug>/join').body`,
  `api.count('GET /groups/<slug>')`). Navigation is asserted on `GroupsNavSpy` / `NavSpy`.
- Goldens at LinkedIn's frame: `useLinkedInPhone(tester)`, `tester.view.padding = FakeViewPadding(top:
  LiLook.statusBar * LiLook.refDpr)` for a full page, the page in `RepaintBoundary(key: ValueKey('frame'))`, `toImage(
  pixelRatio: LiLook.refDpr)` inside `tester.runAsync`, `matchesGoldenFile('goldens/<name>.png')`, `@Tags(['golden'])`,
  `loadAppFonts()` in `setUpAll`. Pages draw from the demo repositories (bundled pictures) or the fixtures (no
  pictures: the default art).
- Every screen and every state of §2 has a golden; every control of §2 has a widget test that taps it and checks its
  call and what the screen shows after the answer (and after a refusal: the toast with the API's sentence).

### 9.2 The rules the tests pin (beyond each screen's own)

- `adopt`: one copy (a Like on the group page shows on Home's card and the reverse); a group read never drops Home's
  `reason`; `deletePost` and a block remove the post from the group's list; Home's `posts`, `entries` and goldens do
  not see adopted posts.
- `authorIsAdmin` survives a Home refresh of the same post; the reader's new post as an owner shows "★ Admin".
- Comment live exactly when `canComment(post)`, for members and non-members alike (S1); greyed when the post's
  scope refuses; the comment count and the previewed comment shown to every reader; Repost greyed on a private
  group's post and a held one.
- Never `null` in a `PATCH /groups/:slug` body; only changed fields; `''` removes; `visibility` never sent on edit.
- Join rules' body per approval (ADMIN alone; ANYONE + limits; CRITERIA + both); `NO_CRITERIA` shown.
- The welcome note: read once after `JOINED`, stored, the card for 14 days, dismissed for good, never for managers,
  checked once per group on the device.
- Repeated filter keys; `admins=true`; `block=true`; `tz` left out when `viewerTimeZone()` is null.
- Invite: one POST per person in order; `INVITE_LIMIT` stops the loop; failures named together; "Asked to join" inert
  for a member, tickable for a manager; 50 at a time.
- Confirmations exactly where decision 49 puts them.
- Lists never re-sorted; the directory's order is the API's.
- `GroupEvents`: a join on the group page turns Home's module row to "Joined"; a join on Home's module updates the
  Groups page; a read of the page that finds the request approved turns it to "Joined" too. The post box's logo read
  answered after the reader's own change (a join and a withdrawal; Home's own join) keeps no page and tells nothing.
- `settle`: a failed read is asked again by the next list read; invited, taken back, invited again: each read once; a
  list and a page that keep disagreeing never loop. A flow handed a page a read has since moved on asks and sends
  nothing (the more sheet's Withdraw after an approval).
- Offset paging after rows left (Discover's groups, a group's posts): nothing skipped, nothing twice; a next page on
  its way when one leaves is asked again. A member blocked this session never comes back into a group's list, a
  moderator's included (whose reads still carry them), and a page asked after the block is not read twice for them.

### 9.3 Existing tests and goldens that may change (and nothing else may)

| Builder | File | Why |
|---|---|---|
| Foundation | `test/golden/goldens/li_look_icons.png` | 15 new glyph cells after the 39 (which must not move); fix round 2 (4 Dec): `forward` and `filters` traced in their cells, and a 16th, `toolbarBack`, appended (the sheet grows a row) |
| Foundation | `test/helpers/offline_feed.dart` | `OfflinePictures.post` copies `groupPinned` |
| Wiring | `test/timeline_modules_test.dart` | the groups module loses "Show all" and its title arrow (decision 58), and its join, withdraw and leave go through the foundation's flows with their words (S2); its other assertions stay |
| Wiring | `test/notification_openers_test.dart` | four hrefs; counts 47 → 51 in the app (44 → 48 registered), 13 staff, 5 web view; the four openers read `shell.read<GroupsNav>()` only when a notice is opened (never while the map is built), so `pumpShell` (FeedController and the timeline's providers only) still builds the map; a test that opens one provides a `GroupsNavSpy` |
| Wiring | `test/notifications_test.dart` | the API's kinds gain `group`, `group.manage`, `group.members`, `groups` |
| Wiring | `test/workspaces_test.dart` | the last block's rows (`['My Uploads', 'My Forum', 'Settings']`, lines 178-183) gain "Groups", and a test beside "My Forum opens…" (lines 273-279) for "Groups" → `/groups`. `test/profile_drawer_test.dart` does not change: its rows map (lines 160-171) is the drawer without workspaces, which has no last block and no Groups row |
| Wiring | `test/golden/goldens/profile_menu.png` | a row in the drawer's last block (`screens_golden_test.dart:226` draws the workspaces menu). `profile_drawer.png` and `profile_drawer_companies.png` draw `ProfileDrawer` without workspaces and must not move |
| Wiring | `test/search_sources_test.dart`, `test/live/search_live_test.dart` | `repositorySources(groups:)` |
| Wiring | `test/search_features_test.dart` | the `groups` feature id |
| Wiring | `test/search_controller_test.dart` | All's order gains `group` (where it pins the order) |
| Wiring | `test/golden/goldens/search_idle.png`, `search_typing.png`, `search_people.png` | only if the "Groups" chip lands inside the frame |
| Wiring | `test/site_pages_test.dart`, `test/site_routes_test.dart` | the `/groups…` cases |
| Card | none | every `timeline_card_*`, `timeline_sheet_*`, `timeline_home_*`, `timeline_modules.png` golden and `timeline_card_test`, `timeline_sheets_test`, `timeline_post_screen_test`, `timeline_comments_test` stay byte-identical (the group look is a separate path) |
| everyone else | none | |

A builder whose run moves any other test or golden stops and reports it with the reason; it is not regenerated.

### 9.4 Commands (in `E:/ICR/icr-mobile`)

`flutter analyze`; `dart format -l 120 lib test`; `flutter test test/<file>.dart`; everything but live: `flutter test
--exclude-tags live`; a golden file: `flutter test --update-goldens --tags golden test/golden/<file>.dart` (only the
goldens this contract names).

## Review (3 Dec 2026)

An adversarial pass over this contract against the five research documents, the fixtures, the portal working copy
(`E:/ICR/irc-portal`, `fix/home-article-covers` = `origin/main`) and the app (`feat/linkedin-groups` at `1ae1dd5`).
Clear errors were fixed in place above; real choices are listed at the end for the lead. Paths without a prefix are the
app's (`lib/…`, `test/…`); portal paths say "portal".

### R1. Findings fixed in this file

| # | What was wrong | Evidence | Fix (where) |
|---|---|---|---|
| 1 | A **member** of a private unlisted group was given all four share rows; the website offers Copy link alone to **every** reader of such a group, members included. | portal `frontend/src/components/groups/GroupShareMenu.tsx:46` (`inside = !!user && (PUBLIC \|\| listed)`, no membership term); API §4.6 | Decision 53, §2.9.3: every reader of a private unlisted group gets "Share via…" and "Copy link" only. |
| 2 | The group menu's "Share via" said `postUrl(post)`; Home's menu, whose branch the group menu reuses, shares the native-tagged address. | `lib/features/timeline/sheets/post_menu_sheet.dart:157` | §2.4 row: Home's branch, `postUrl(shown, medium: 'native')`. |
| 3 | "Send in a private message" called `showNewMessage(context)`; it needs a repository. | `lib/features/messaging/widgets/new_message_sheet.dart:17`; `messaging_launcher.dart:46` (`repositoryOf`) | Decision 54, §2.9.3: `showNewMessage(context, MessagingLauncher.repositoryOf(context))`. |
| 4 | The previewed comment's "Reply" was to open the comments sheet "with the box in focus": the sheet can only scroll to and tint a comment (`replyId` → `focusId`), and its files have no owner; `CardSheets.comments` takes no `replyId`. | `sheets/comments_sheet.dart:21, 86`; `sheets/comments/comments_view.dart:36-43, 72-74`; `card/card_sheets.dart:13`; §4.8 "every other sheet … does not change" | Decision 36, §2.3.7: `showTimelineComments(context, post, replyId:)` called directly; the reply starts from the row's own Reply in the sheet. |
| 5 | The repost box's "+ Follow" read a `showFollow` that `RepostedPost` does not have, and a follow would never take it away (`_markFollowing` patches posts and wordless originals only). The Card builder cannot add the field (`feed_models.dart` is the foundation's). | `lib/features/feed/feed_models.dart:629-662`; `timeline/timeline_controller.dart:941-954`; `feed/forum_json.dart:199-201`; `test/helpers/offline_feed.dart:60` | §2.3.4, §4.3 item 9, §4.8, §8.1: the foundation adds `RepostedPost.showFollow` (set by `ForumJson` as the card's) and `_markFollowing` covers `repostOf`; the tap is `setFollowing(repostOf.author, true)`. Choice C below. |
| 6 | "Post to … Group": a place chosen in Home's box would hide "Who can see" and freeze the audience, so "choosing Anyone … clears it" could not happen: today any place hides those rows and `setAudience` returns early. | `timeline/composer/post_box.dart:302, 477-478`; `timeline/composer/post_settings_sheet.dart:24` | §2.21, §4.8: `PostBox.placeFixed` (an edit's group, the group page's starting place); only a fixed place hides "Who can see" and refuses `setAudience`; a chosen place is cleared by it. |
| 7 | "When `PostPlaces` is in reach" said nothing of where it is read; the composer is pushed on the root navigator, above `_Home`'s providers, so read inside the pushed screen it is always null and the "Group" row never shows. | `lib/app.dart:210-277` (the session providers sit under the home route); `timeline/timeline_scope.dart:43-57` (re-provides only controller and nav); `timeline/composer/post_composer.dart:49` | §2.21, §4.8: `openPostComposer` reads `PostPlaces?` from the opener's context before the push and hands it on. |
| 8 | New glyphs were to be "drawn from Lucide's path data (`lucide_icons_flutter`)": the package ships a font and, in `assets/lucide.symbol.svg`, filled contours with the 2-unit stroke expanded; `_Art(outline:)` strokes centre-line paths at 1.5 dp. | pub cache `lucide_icons_flutter-4.0.1/assets/lucide.symbol.svg` (e.g. `icon-bell` is a filled outline); `timeline/look/li_icons.dart:373-378` (`bell` written as Lucide's stroke `d`) | §6.3: Lucide's published 24-unit stroke `d` strings, written as the existing cases are; the package file only as a shape check. |
| 9 | Page and Card run in parallel, yet Page draws `LiPostCard(look: PostCardLook.group)`, which exists only once Card lands: Page cannot compile, and Page goldens with posts would capture whatever the card draws then. | §8.2 ("nobody waits for another phase-2 builder"); `timeline/card/li_post_card.dart:33-34` (no `look` today) | §8.1: the foundation adds `PostCardLook` and `look` as a signature (Home's drawing for both) in phase 1; §8.2: the seven Page goldens that show a post are written as tests in phase 2 and their PNGs made by the lead in phase 3; §8.3. Choice D. |
| 10 | The group page had no way to open Manage's join rules (setup tip "Set up automatic approval"), welcome-note editor ("Add welcome note") or pending posts ("Pending posts" row): Page reaches Manage only through `GroupsNav`, which had no such openers, and `GroupManageSection` names only the website's `?tab=` sections. | §5.1-5.2 (fields listed); API §2.14 (`GROUP_MANAGE_SECTIONS`: members … engagement) | §5.1: `openGroupPendingPosts`, `openGroupJoinRules`, `openGroupWelcomeEditor` (Manage's files, foundation stubs); §5.2: three `GroupsNav` fields; §2.2.3, §2.2.4, §8.1, §8.2. |
| 11 | Three hand-offs "replace" a page (create → the new group's page; not found → "See all groups"; welcome screen → group page from a list), but `GroupsScope.push`, `openGroup` and `openGroups` could only push, and Form/Page reach each other only through `GroupsNav`. | §2.18, §2.2.8, §2.10.2 against §5.1-5.2 | §5.1-5.2: `replace` on `GroupsScope.push` (`pushReplacement`), `openGroupsScreen`, `openGroupScreen` and the two `GroupsNav` fields; the three places name it. |
| 12 | §9.3 told the Wiring builder to add `'Groups': '/groups'` to `profile_drawer_test.dart`'s rows map and let `profile_drawer.png` move. That map and that golden are the drawer **without** workspaces, which has no last block and no Groups row: the test would fail. The last block is tested in `workspaces_test.dart`, drawn in `profile_menu.png`. | `test/profile_drawer_test.dart:160-171`; `test/workspaces_test.dart:178-183, 273-279`; `test/golden/screens_golden_test.dart:167-192` (no workspaces), `:226-238` (workspaces); `lib/features/profile/profile_drawer.dart:219-284, 376-377` | §9.3 rows rewritten: `workspaces_test.dart` and `profile_menu.png` only; `profile_drawer.png`, `profile_drawer_companies.png` and `profile_drawer_test.dart` must not move. |
| 13 | The four new notification openers read `GroupsNav` from the shell; if read while `appNotificationOpeners` builds its map, `notification_openers_test.dart`'s `pumpShell` (which provides no groups providers) throws. | `test/notification_openers_test.dart:113-131, 161-163` | §5.5, §9.3: read when the notice is opened; a test that opens one provides a `GroupsNavSpy`. |
| 14 | A deleted group's pages had no way to close: "Manage, the group page and anything over it close back to the Groups page" with no mechanism, and a deep link has no Groups page under it. | §2.13 delete row; `GroupView` had only `notFound` | §2.13, §4.1: `GroupView.deleted`; every open page of that group pops on it; the last opens the Groups page in its place (`replace`). |
| 15 | `renderEdit` read pixels with `rawRgba`, which is premultiplied; the website runs its colour steps on the canvas's straight-alpha pixels, so a transparent PNG logo's edge would come out different. | portal `frontend/src/lib/imageEdit.ts:523-524` (`getImageData` → `applyColorOps`); Flutter `ImageByteFormat.rawRgba` (premultiplied) vs `rawStraightRgba` | §4.6: `rawStraightRgba`, and a half-transparent pixel pinned in `image_render_test.dart`. |
| 16 | The default cover was "scaled to the box": the website's SVG is `xMidYMid slice` (even scale, centred, clipped), which matters in the Discover card's 3:1 strip. | portal `frontend/src/components/groups/groupVisuals.tsx:19` | Decision 45, §6.5: cover-fitted, never stretched. |
| 17 | The guest footer's private sentence "Join group to see what members are talking about." was also drawn for a Super Admin, who already reads a private group's posts. | API §2.3 live matrix (`api_contract.md:224`: staff `canReadPosts` T) | §2.2.6: the private sentence only while `!viewer.canReadPosts`. |
| 18 | The members list drew "the reader's own row first" for anyone, including a staffer who is not a member (no row of their own, `viewer.role` null). | API §2.3 (`api_contract.md:224`) | §2.11: only while `viewer.status == ACTIVE`. |
| 19 | The demo made the reader INVITED to `workplace-experience`, which Home's demo suggests; the API never suggests a group the reader has any row in. | `lib/features/timeline/data/demo_timeline_repository.dart:394-399`; API §3.4 | §3.4: `workplace-experience` has no standing; a new `ifm-contracts` (`demo-group-6`) holds the invitation. |
| 20 | Measured numbers: the Activity card's header baseline is +33.1, not the +33.9 of the other cards; the create form's close glyph centre is (32.2, 52.0), not (28, 52.0). | `linkedin_groups_spec.md:507` (§6.1); `:100, :106` (§2.2) | §2.2.4 item 4; §2.0. |
| 21 | The members list's empty state (a staffer's view, every owner's account closed) had no words; two refusal fixtures that back "not allowed" tests were unnamed. | `web_behaviour.md:1213` (§16.6 "No members to show"); `test/fixtures/groups/members-outsider-public-403.json`, `analytics-outsider-403.json` | §2.11 Empty; §3.5. |

### R2. Spot checks that confirmed the contract (no change)

| Section | Claim | Source |
|---|---|---|
| 1.1 d.10 | No route reports a group; `ForumReport` takes a thread or a reply | GAPS §4 row 22 |
| 1.1 d.26 | Staff `canInvite` false while invite routes accept staff; `null` on PATCH unsafe; `''` removes logo, cover, rules, location, welcome note | API §2.3, §6.6, §9.2 |
| 1.2 d.29 | No `LiType` role is weight 500 today; `_tracking` keys on size and weight | `timeline/look/li_look.dart:565-586` |
| 1.2 d.39 | The welcome notice is written before the JOINED answer, so one read right after finds it; type `group_welcome`, link `/groups/<slug>`, body the note | portal `backend/src/modules/groups/services/group-membership.service.ts:84-88`; `groups/adapters/group-outside.adapters.ts:111-121`; API §11.2 |
| 1.2 d.56 | `viewerTimeZone()` exists and the notifications list already sends it | `features/notifications/viewer_time_zone.dart:9`; `api_notifications_repository.dart:25` |
| 1.2 d.59 | The last block (My Uploads, My Forum, Settings) is drawn for every signed-in account, staff included (`workspacesFor` is never null signed in) | `features/profile/profile_drawer.dart:265-284, 376-377`; `app.dart:298-300`; `features/workspaces/role_workspaces.dart:27-30` |
| 1.2 d.59 | `LucideIcons500.usersRound` exists in the bundled Lucide 4.0.1 | pub cache `lucide_icons_flutter-4.0.1/lib/lucide_icons*.dart:18594` |
| 1.2 d.76 | Chips `person, job, course, mentor, supplier, event, discussion, document, feature`; All's own order; `SearchHit.key` is `kind:id` | `features/search/search_models.dart:29, 64`; `search_controller.dart:116-127` |
| 2.1 | Toolbar, tabs (0-101.3 content-sized, 2 dp #01754F, #DFDEDA), empty state, My groups row 76.2 with +16 / +33.2 / +53.0, footer 51.8 | LI-OUT §3.1-3.3; LI-MEM §11, §11.1 |
| 2.1.3 | Discover card 189.7 × 222.5, logo 96 at 12.2, name baseline 133.4, count 158.9, pill 165.3 × 32 at 178.3 | LI-OUT §3.4 |
| 2.1.3 | "{N} groups found", `No group matches "{search}".`, "There are no groups yet. Start the first one." | portal `frontend/messages/en/groups.json` `GroupsPage.found`, `noneFound`, `noneYet` |
| 2.2.2 | Field look-alike 331.4 × 33.1 at (72, 35.4), words at x 101.0, baseline 53.71, underline at 67.4; private outsider sees the name only | LI-OUT §4.1 |
| 2.2.3 | Join pill x 12.2-354.7 with a 12.95 plus 5.7 before the word; more circle at 359.2; Invite / Share 165.3 each 12.2 apart; members row 48 with faces step 20.2 | LI-OUT §4.2; LI-MEM §2.4-2.5 |
| 2.2.3 | "Your request is with the group's managers. …" / "You have been invited. …" | groups.json `GroupFeed.lockedRequested`, `lockedInvited` |
| 2.2.4 | The eight tips, their conditions and words | WEB §15; groups.json `GroupSetup.tips.*` |
| 2.2.4 | Private outsider order Activity, About, (connections, highlights), admins, suggestions, as lead decision 7 | LI-OUT §6; lead decision 7 |
| 2.2.6 | Guest footer 56.4 over 833.9-890.3, logo 32 at (12.2, 846.1), Join 88 × 32 at 311.2, both sentences | LI-OUT §4.6 |
| 2.2.7 | Compose button 56 at (339.4, 818.3), elevation 6, `edit` ink 18.3; "Posted to the group." and the held sentence; `heldHint` | LI-MEM §2.10; groups.json `GroupPage.posted`, `postedHeld`, `GroupFeed.heldHint` |
| 2.3 | Pinned row 39.6, header 72 / 64, +Follow 91.8 × 46.1 at 279.6 / 319.6, body 18.29 from +19.43, counts 44.2, bar 44.2 with words at +34.6, preview 160 dp | LI-OUT §5.1-5.6; LI-MEM §10.3-10.5 |
| 2.3.6 | `FeedPost.repostable` already excludes a private group's, a pending and a held post | `features/feed/feed_models.dart:900` |
| 2.4 | "Copy link to post", "Link copied", "Thanks. A moderator will look at your report." are the website's | portal `frontend/messages/en/feed.json:194, 203, 237` |
| 2.9.2 | Bell sheet title 18/500, rows at x 64, radio 20 / 2 / 10 at centre 371.4; the website's two sub-lines and toasts | LI-MEM §5; groups.json `GroupBell.*` |
| 2.10.5-7 | Leave dialog 358.1 wide, title 20/500, message 16/400 at 18.75, grey 14/500 buttons tracked 1.26; toast 48.4 at x 8 with −0.2 tracking; "You have left the group." | LI-MEM §11.3-11.4, §1.5 |
| 2.11 | Members page rows (40 box, 36 circle, name x 60.2, line width 243, ⋮ at 311.2, Message at 359.2, divider 52.2-407.2), search row 48.4 with the 1.9 strip; the website's titles, hints, filters, toasts and empty words | LI-MEM §6.1-6.3; groups.json `GroupMemberList.*` |
| 2.11 | Role changes are owners' and staff's only; removal by rank; refusal codes | API §7.4, §8.5-8.6, §10.1 |
| 2.12 | Invite bar 80 tall, title ink foot 84.2 (a 220 px baseline), action ink to 395.0 #8D8D8D, hint 18/400 at 16.8; the website's words | LI-MEM §7; groups.json `InviteToGroupDialog.*` |
| 2.13-2.17 | Manage, pending, analytics, join rules and welcome-note words, limits (10/20/100/20/60, 0-500, 0-100, 1,000) and bodies | WEB §13-§16; API §8.7, §12; groups.json |
| 2.18 | Form: close at (4.2, 24), title baseline 59.81, fields 77.7 / 97.9 with +40.75 / +48.4 / +74.3, radios 20.6 / 1.9 / 9.5 at x 40, checkbox 18.3, callout 51.8 r 7.4, LinkedIn's "Add Industry" quoted as captured | LI-OUT §12; HOME_TIMELINE decision 3 ("exactly as the spec/website quote it") |
| 2.19, 4.6 | Every editor number: zoom 4 and max(4, minZoom × 2), straighten 45, the six recipes, `colorOps`, vignette 0.45 / 0.8, 1,776 / 1,024 outputs, the website's words | portal `frontend/src/lib/imageEdit.ts:159-331, 487-536`; `frontend/messages/en/forms.json` `ImageEditorDialog.*` |
| 3.2 | Every route, method, body and answer shape (join `{outcome, group}`, leave `GroupDto`, pin `{pinned}`, bell `{posts}`, uploads `{url}` 201, create 201) | API §3-§9 |
| 4.3 | `postById`, `_rewrite`, `_keepWhole`, `restampViewer`, `_dropMember`, `deletePost` (`_gone`), `undoRepost`, `_markFollowing` (through `_rewrite`), `joinGroup`, `canComment`, `relationOf`, `degreeLabelOf` exist as described | `timeline/timeline_controller.dart:421-434, 759-777, 935-954, 1087-1170, 1409-1441, 1594-1602, 1774-1859` |
| 5.2 | `TimelineRepository.followingIds()` exists and `TimelineController.repository` is public; `AppConfig.demo` is `demoFeed` | `timeline/data/timeline_repository.dart:44`; `timeline_controller.dart:190`; `core/config.dart:44-45` |
| 5.4 | `/mentorship/groups/<id>` is taken earlier by `_inAppRecord`; `appSitePage` takes record paths only with a shell; the card's place line opens `openPath(group.sitePath)` | `app_screens.dart:324-357, 444-449`; `app_site_pages.dart:72, 116, 289-296`; `timeline/card/post_header.dart:183` |
| 5.5 | Counts 44 + 3 = 47, 13 staff, 5 web view; `NotificationTarget.parse` and `_idParam` as described | `test/notification_openers_test.dart:161-163`; `features/notifications/notification_target.dart:35-70, 77` |
| 6.3 | 39 glyphs today, drawn in the icons golden by `LiGlyph.values` in a `Wrap` (new cells append) | `timeline/look/li_icons.dart:16-139`; `test/golden/li_look_golden_test.dart:166` |
| 9.3 | Home's groups module is drawn by no golden (every golden's `GET /groups/suggestions` answers `[]`), so decision 58 moves only `timeline_modules_test.dart` | `test/helpers/feed_fixtures.dart:541`; `test/golden/timeline_modules_golden_test.dart:93-100` |

Lead decisions 1-26 were each traced to a section above; none is dropped. Decision 12's "make or remove manager" for
managers is narrowed to owners and staff, as the API refuses role changes from managers (403 `GROUP.NOT_OWNER`, API §8.6):
the website's functions, not a dropped decision. Decision 23's "bell" reuses `LiGlyph.bell`, already Lucide's bell
path (the family of the new `bellRinging` and `bellOff`) at an ink within 0.5 dp of the measured 17.9 × 19.4.

### R3. Choices for the lead (settled 3 Dec 2026 in §1.4: A → S2, B/E/F → S3, C → S1, D → S4)

- **A. Home's "Groups you may like" join and leave.** Decision 58 keeps Home's module as it is: no toast or welcome
  screen after a join, and its own leave and withdraw sentences ("You will no longer see its posts or take part in
  it.", `timeline/modules/groups_module.dart:80-105`), which GAPS §1 item 6 found in neither source. Lead decision 8
  gives the group screens LinkedIn's dialog and "Group successfully joined.". Options: (1) keep (contract as written);
  (2) the module's `JoinPill` calls the foundation's `joinGroupFlow` / `leaveGroupFlow` / `withdrawRequestFlow` (one
  join behaviour everywhere; `timeline_modules_test.dart`'s dialog words change, no golden moves). **Recommend (2).**
- **B. The repost box's "+ Follow"** (finding 5). Written in as: the foundation adds `RepostedPost.showFollow` and
  `_markFollowing` covers it, two small changes in Home's model and controller beyond lead decision 5's list (Home draws
  neither, so no Home golden moves). Alternative: draw the group repost box without "+ Follow". **Recommend keeping
  what is written.**
- **C. A group post's own page.** Decision 35 keeps the API's comment rule there, so a non-member who opens a public
  group's post from a link may comment on it while the group page greys Comment; LinkedIn's post page greys it with
  "Only group members can comment on this post. You can still react or repost it." (LI-OUT §9.3). Options: (1) keep
  (no extra read); (2) the post page reads `GET /groups/:slug` for a group post and applies decision 35 with that
  notice. **Recommend (1)** for this build.
- **D. Page goldens with posts** (finding 9) are now made by the lead in phase 3, after Card is merged: seven files
  added to the lead's work.
- **E. "Block <name>"** in the group post menu (decision 38) is beyond lead decision 6's rows; the contract flagged it.
  **Recommend keeping it** (App Store 1.2, and Home's menu has it).
- **F. "Make owner" / "Make manager" / "Make member"** (decision 50) are sentence case where the website's `makeRole`
  reads "Make Owner"; HOME_TIMELINE decision 3 says words go "exactly as the spec/website quote it". Minor;
  **recommend the contract's sentence case** (every LinkedIn sheet row is sentence case).
