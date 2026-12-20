# Home = LinkedIn's timeline (design and build contract, 1 Dec 2026)

Owner, 1 Dec 2026, with LinkedIn installed and signed in on the emulator: "implement same as the LinkedIn Homepage
which is timeline, need to work like the LinkedIn in the homepage as it is implemented in the Web, use those APIs and
do as the LinkedIn is working, pixel perfect is required."

So: **look and behaviour = LinkedIn's Android app** (4.1.1276), **data = the APIs the ICR website's timeline uses**,
**functions = the website's timeline** (rendered the LinkedIn Android way). Branch `feat/linkedin-home` (base: Build 41
work + main's member blocking and Build 42).

Reference material in this folder (read the parts your slice needs; they are exact, trust them over memory):

| File | What |
|---|---|
| `linkedin_android_spec.md` | Measured LinkedIn Android spec: every size in dp/sp, colour, spacing, string. **The look target.** |
| `api_contract.md` | Every endpoint and field, marked [main] (dev.icr.org.in) or [LP] (portal `feat/linkedin-pass` = the local API). |
| `web_behaviour.md` | How the website's timeline behaves (rules, strings, positions, signals). **The function target.** |
| `app_feed_map_2026-12-01.md` | The app's old Home, feed code, tests and helpers as they were on 1 Dec. |
| `linkedin_pass_api_followups.md` | API changes from 25-26 Nov the app must follow (reactions, audience, comment scope, reposts…). |
| `../../test/fixtures/timeline/*.json` | Real responses from the local API (vendor@icr.test): timeline, rails, suggestions, relations, replies, reactions, groups. |

The LinkedIn screenshots themselves stay outside the repo (other people's names and photos); the spec has the numbers.

## 1. Decisions (binding for every builder)

1. **Home tab = `TimelineScreen`** (`lib/features/timeline/`). The old `HomeScreen` (`lib/features/feed/home_screen.dart`)
   leaves the shell and is deleted; its still-meaningful tests move to the timeline tests. `FeedController` /
   `ApiFeedRepository` stay for their other readers (Forums tab, global search `DiscussionsSource`, notification openers,
   deep links, workspaces all use `repository.forum`), but `app.dart` stops calling `..start()` on it: nothing reads
   `/forum/threads` at sign-in any more.
2. **Look = `linkedin_android_spec.md`, exact.** All sizes/colours/type come from `LiLook` / `LiType`
   (`lib/features/timeline/look/li_look.dart`). Never `AppText` or `AppText.sp()` (it snaps 12→13) on these screens.
   Roboto static weights only; LinkedIn uses 400, 600, 700 (no 500). Single-line labels use Roboto's natural line box
   (`height: null`); multi-line text uses `height: 1.25` with
   `TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false)`.
   Greys are LinkedIn's: #1A1A1A text, #404040 icons/counts, #666666 secondary, #E8E8E8 dividers, #E9E3DC feed gaps,
   #0A66C2 links/buttons. (ICR's blue 0xFF1D63A3 is NOT used on the timeline: the spec's blue is.)
3. **Wording = LinkedIn's English, sentence case**, exactly as the spec/website quote it ("Repost with thoughts", "Not
   interested", "Show all", "Add a comment..."). The app-wide Title Case pass does not apply to these strings. Where
   LinkedIn has no equivalent, take the website's English from `web_behaviour.md`.
4. **Top bar** = LinkedIn's (spec §1.2) **plus ICR's bell** (ICR's bottom bar has no Notifications tab, so the bell
   must stay): `[me 60.2][search pill, flexible][post 44.2][messages 44.2][bell 44.2][8 dp]`. The shared `HomeHeader`
   (also on Learning and Mentorship) is restyled to this, keeping its keys (`home-avatar`, `home-search`,
   `home-compose`, `home-messages`, `home-bell`), semantics, unread dots and callbacks. On Home it **floats**: it is in
   the scroll flow, scrolls away going down and returns on any upward scroll (a floating, snapping
   `SliverPersistentHeader`, height 44 dp, no divider, no shadow: a `SliverAppBar` fades its toolbar where LinkedIn's slides); while it is fully hidden, the 6 dp shadow ramp of spec §1.1 sits under the white status bar.
5. **Bottom bar, profile drawer and the Saathi button stay ICR's.** The avatar opens ICR's drawer.
6. **Feed** = `GET /timeline?sort=top&page=N&limit=10` (later pages send page 1's `asOf`, same `limit`), de-duplicated by
   id, never re-sorted on the phone; items the member hid or muted are dropped on the phone too (the server's frozen
   pages still carry them). **No sort control** (LinkedIn Android has none); the controller keeps `sort` for later.
   **Pull to refresh** (LinkedIn Android has it). **"New posts" pill** from `GET /timeline/updates?since=<asOf>` every
   60 s while Home is on screen; tapping it reloads page 1 and scrolls to the top; a 404 stops the polling.
7. **Rows between posts**, after the post at this 0-based index (counting drawn posts): **0 Popular jobs, 2 People you
   may know, 4 Popular in Learning, 6 Groups you may like, 9 Popular on the Market Place, 13 Popular mentors** (the
   website's positions). Each is drawn as a **LinkedIn module** (spec §4: 44.6 dp title row, rows with 8 dp padding,
   48 dp picture at x 16, text at x 72, dividers inset 12 dp, footer "Show all" + arrow). Data: one `GET
   /timeline/rails` (four rows), `GET /network/suggestions?limit=8` (module shows 3 rows, "Show all" opens a native
   People you may know list), `GET /groups/suggestions?limit=3`. A module with no data is not drawn.
   - People you may know rows: photo 48 circle, name, headline (2 lines), reason (12/400 #666666, worded from the
     reason facts as `web_behaviour.md` §12.2 does), **Connect** pill (spec §4.2) → `POST /network/invitations`
     (api_contract §6.3), then "Pending" state.
   - Groups rows: logo 48 (square, 4 dp radius), name, "N members" + type, **Join** pill (same pill style) → the join
     call in api_contract §7; tapping the row opens `/groups/<slug>` through `SiteRoutes` (the app has no native group
     page yet: a known website hand-off).
   - Rail rows (jobs, learning, market place, mentors): picture 48 (logo / cover / photo), name 16/600, one line of
     description 14/400, the reason/stat line 12/400 #666666; no pill; the row opens its `href` through the app's site
     router (native screens where they exist). Footer "Show all" opens the matching tab (`AppShell.goToTab`: jobs,
     learning, marketplace, mentorship).
8. **The post card** (spec §3, `web_behaviour.md` §4-§10 for rules):
   - **Line above the post** (member feed only, never on one's own posts), worded as the website words the reason:
     NETWORK → "<name> likes this" / "celebrates this" / "supports this" / "loves this" / "finds this insightful" /
     "finds this funny" / "commented on this"; MUTUAL with `followedBy` → "Followed by <name>"; HASHTAG → "Because you
     follow #<topic>"; MUTUAL without, RECOMMENDED, POPULAR, DISCOVER → "Suggested"; no line for OWN, CONNECTION,
     FOLLOWING, GROUP, COLLEAGUE. Wordless repost (`original` present) → "<name> reposted this" over the original card.
     Geometry (not captured on Android, so ICR's call): row 40 dp; 12 dp left; actor photo 24 dp circle when there is
     an actor, then 8 dp; text 12 sp, the name 600 #1A1A1A, the rest 400 #666666, one line; the ⋮ and X sit at the
     right end of this row (same 32 dp boxes as spec §3.1) instead of on the header; a 1 dp #E8E8E8 divider inset 12 dp
     under the row; the header follows with its usual 12 dp top padding.
   - **Header** spec §3.1: avatar 48 circle; name 16/600; **" • 1st | 2nd | 3rd+"** from `GET /network/relations?ids=`
     (batched, ≤ 50 ids a call, cached; no degree when unknown or the route 404s); headline 12/400 one line; time row
     `"3d • "` (ages "now", "25m", "21h", "3d", "2w", "4mo", "1yr" as `web_behaviour.md` §5) + audience glyph 16 dp
     #404040 (globe = Anyone, two people = Connections only, person = Followers); a group post adds " • in <group>"
     after the glyph. **No Follow button on the card** (LinkedIn Android shows none); Follow/Unfollow is in the ⋮ menu.
     ⋮ always; **X only on others' posts**.
   - **Body** spec §3.3: kind POST → `postHtml` (paragraphs, `<br>`, bold, links, `#hashtags`, `@mentions`; links,
     hashtags and mentions 14/700 #0A66C2) — a POST's `title` is never drawn; DISCUSSION / QUESTION / ANNOUNCEMENT →
     the title (14/600 #1A1A1A) as the first line(s) then the excerpt, one block; CELEBRATION → `web_behaviour.md` §6.3.
     Clamp to 3 rows with "…" + U+00A0 + "more" (#666666) appended, expanding in place (no "less"); tapping the
     words anywhere expands them too (decision 11).
   - **Media** spec §3.4 for one photo (full bleed, height by aspect, portrait clamp 4:5 with white side bars, landscape
     no wider than 1.91:1); several photos in the website's layouts (2 side by side; 3 = 1 over 2; 4 = 1 over 3; 5+ =
     2 over 3 with "+N"), 2 dp white gaps, full bleed; ALT text from `imageAlts` as semantics; a photo opens
     `PostPhotoViewer`. Video (16:9 tile, play button, opens the player), document strip, article embed, repost-with-
     thoughts box, poll: `web_behaviour.md` §6.5-§6.10 in the LinkedIn type and colours.
   - **Action bar** spec §3.5 exactly (44 dp, items content-width, [8][20 icon][4][count][8], 2 dp apart, counts 14/600
     #404040, no "0", faces cluster at the right). Like tap = LIKE / take back; long press (450 ms) = the six-reaction
     picker; once reacted, the Like glyph is that reaction's badge (20 dp) and its count takes the reaction's ink (owner,
     13 Nov 2026). Comment → comments sheet. Repost → repost sheet, **only on a repostable post** (audience ANYONE or
     absent, not in a private group, not pending, not held for its group's managers); otherwise no Repost item. Send → send sheet. Faces → reactions sheet.
   - **Own posts**: "N impressions" (12/400 #666666, 32 dp row at x 12) under the bar when `impressions` is sent.
   - **Panels in place of the card**: X or "Not interested" → spec §3.6 ("Post hidden in feed. You'll get less like
     this." + Undo; rows "Hide posts by <name>", "Report post"; no "Seems like AI slop"). Hide posts by → every card by
     that author becomes "You won’t see posts by <name> on your timeline." + Undo (web wording). Reported → "Thanks
     for reporting this post. It is off your timeline, and a moderator will look at it." (web wording, no Undo). Panels
     use spec §3.6's geometry and type (14/600 #1A1A1A text, Undo 14/600 #0A66C2). A failed hide or mute: "The post
     could not be removed from your timeline. Try again." (snackbar). Report form: the app's existing report sheet.
9. **Reactions: LinkedIn's six, in its order**: Like, Celebrate, Support, Love, Insightful, Funny. `SUSTAINABLE` from the
   API reads as Like and is never offered. Art = the website's (`frontend/src/features/forum/components/Reactions.tsx`):
   a disc with a gradient (`from` → `to`) and a white Material **Rounded** glyph at 60 % of the disc:
   Like `#5AA6F0→#0A66C2` `Icons.thumb_up_rounded`, ink #0A66C2; Celebrate `#8BC86B→#44712E`
   `Icons.sign_language_rounded`, ink #44712E; Support `#C9B3EC→#8A6BBE` `Icons.volunteer_activism_rounded`, ink
   #715E86; Love `#F59A7B→#DF4D2A` `Icons.favorite_rounded`, ink #B24020; Insightful `#F8CB6E→#E7A33E`
   `Icons.emoji_objects_rounded`, ink #915907; Funny `#6FD3E3→#1A9AB0` `Icons.sentiment_very_satisfied_rounded`, ink
   #1A707E. Read the gradient's direction from the website. One badge widget for the whole app (Forums tab and the
   discussion page draw the same six).
10. **Sheets** use LinkedIn's three shells (spec §5): post menu (radius 28, handle 48x4 #1A1A1A), repost/send (radius
    16), comments/reactions (radius 8, top at 73.1 dp). Scrim black 60 %.
    - **⋮ menu**, others' post: Save | Unsave, Share via, Follow <name> | Unfollow <name>, Hide posts by <name>, Not
      interested, Report post, Block <name> (App Store 1.2, keep). Own post: Save | Unsave, Share via, Edit post (kind
      POST), Who can comment on this post? (LP only), Delete post. Rows spec §5.1. "Share via" = the system share sheet
      with the post's link.
    - **Repost sheet** spec §5.2: "Repost with thoughts" (opens the post box with the original under the words) and
      "Repost instantly" (`POST /forum/threads {kind:'POST', bodyHtml:'', repostOfId}`); a repost of a repost (with or
      without words) carries the ORIGINAL, as the website's `originalOf` does; when the reader already has an
      instant repost (`myRepostId`), the sheet offers "Undo repost" (`DELETE /forum/threads/:myRepostId`).
    - **Send sheet** spec §5.3: "Send as message", a search over the member's connections (api_contract §5.12 / §6),
      pick up to 15, optional note, Send = one `POST /messaging/conversations` per person (api_contract §5.12); share
      tiles "Share via" (system sheet) and "Copy link".
    - **Comments sheet** spec §5.4: "Most relevant ▾" / "Most recent" from the server (`?sort=relevant|recent`, LP;
      on main, sort on the phone), comment rows exactly as measured (32 dp photo, name 14/600, degree, time, Follow,
      ⋮; headline; words; like and reply counts; replies indented 40 dp with the 2 dp curved thread line; "Author"
      chip), the pill box "Add a comment..." at the foot. Comment control: NOBODY → no box; CONNECTIONS and the reader
      is neither the author nor connected → "Only connections can comment on this post. You can still react or share
      it." in place of the box; any 403 `FORUM.COMMENTS_*` shows the API's sentence. Comment ⋮: Copy link to comment,
      Message <name>, Connect, Report comment, I don't want to see this (Undo), Edit/Delete for whoever may (a post's
      author may delete anyone's comment), Block <name>. "(edited)" from `editedAt`.
    - **Reactions sheet** spec §5.5 (title "Reactions", tabs "All N" + one per given reaction, green #01754F selected,
      80 dp rows with the reaction badge on the photo, Follow/Connect text action).
11. **Tapping a post's words expands them in place**, exactly like "… more" (checked on LinkedIn Android 1 Dec 2026:
    a tap on the text shows the whole text in the card; it does not open a page; comments open in the sheet). A
    discussion or a `main` POST first reads its whole text (`loadWholeText`). Links, #hashtags and @mentions inside the
    words keep their own taps. **Post page** `TimelinePostScreen` (a white page with a back bar, the same card with the
    words expanded, the comments as in the sheet, the box pinned at the foot) opens from a `/community/<slug>` link or
    a notification about a kind POST (the photo viewer's comment button opens the comments sheet); other kinds keep opening the
    Discussion page (`ThreadScreen`). LinkedIn also draws a link preview (bordered box, picture, title, domain) for a
    post whose words hold a web address: the card draws it when the API sends one (it does not today; not built).
12. **Post box** (spec §6.2; api_contract §5.10): full screen, X, photo 40, "Anyone ▾" opening Post settings (Who can see
    your post: Anyone / Connections only / Followers; Who can comment: Anyone / Connections only / No one; the second
    line under the name reads the comment choice instead of LinkedIn's "Add collaborators"), clock = schedule (LP only),
    "Post" pill (disabled #E8E8E8 / #A3A3A3 until there is something to post; enabled #0A66C2 / white), placeholder
    "Share your thoughts ..." 18/400 #666666, round 32 dp buttons bottom right: photo and "+" (Add a photo, Add a video,
    Add a document, Create a poll). Kind POST only, no title or category, 3,000 characters with a counter near the end,
    up to 10 photos or one video or one document (one kind), poll 2-4 options + duration, @mentions. Also edits an own
    POST (PATCH: while the words are unchanged no body is sent and the stored markup stays; changed words are
    written back inside their stored tags, `composer/post_markup.dart`) and writes a repost with thoughts. The header "+" everywhere (`AppActions.composePost`) opens this box;
    the Forums tab keeps its discussion form.
13. **Signals** exactly as `web_behaviour.md` §11 (seen once per session, dwell when ≥ 50 % visible or ≥ 45 % of the
    screen, stretches ≤ 30 s, flush every 5 s and when the app pauses, ≤ 50 signals a request, never for own posts,
    `expanded` and `photoOpened` flags).
14. **Two servers.** The app must work against dev.icr.org.in (portal main) as well as the local API (LP). Tolerate any
    missing field. Detect LP once per session with `GET /network/relations?ids=<viewer id>`: a 404 means
    `capabilities.linkedinPass == false` → no degrees, no "Hide posts by", no comment-sort parameter, no "Who can
    comment", **no schedule clock** (main drops `scheduledFor` and would post at once), no Love/Funny in the picker
    (main refuses them), Connections-only audience hidden. `/timeline/updates` 404 → no pill. Main has no poll-question
    field and titles a post from its words, so on main the post box puts a poll's question at the opening of the words
    (`PostDraft.toCreateJson`); an edit names the comment scope whenever the server is LP or the scope is Connections
    only, so a failed probe never widens a Connections-only post to Anyone.
15. **Rate limit** 120 requests a minute per route per IP: batch relations (≤ 50 ids), never read a post's page per
    card, read reactors one page at a time on scroll, send signals in batches.

## 2. Code layout (`lib/features/timeline/`)

```
timeline/
  look/li_look.dart          LiLook (colours, sizes), LiType (text styles), liParagraph (TextHeightBehavior)
  look/li_icons.dart         the glyphs (Lucide or CustomPaint), sizes and strokes per spec
  look/reaction_art.dart     ReactionArt: the six badges, gradients, inks; ReactionFaces cluster
  data/timeline_models.dart  TimelineReason, Relation, RailRow/RailItem, PersonSuggestion, GroupSuggestion,
                             TimelinePage, TimelineCapabilities, TimelineSignal
  data/timeline_repository.dart, api_timeline_repository.dart, demo_timeline_repository.dart
  timeline_controller.dart   TimelineController (ChangeNotifier) - the one place the screens act through
  timeline_nav.dart          TimelineNav: hooks to the rest of the app (profile, site paths, messaging, video...)
  timeline_screen.dart       TimelineScreen (Home tab)
  card/                      LiPostCard and its parts, panels, the reaction picker
  modules/                   rails, People you may know (+ its full list screen), Groups you may like
  sheets/                    post menu, repost, send, reactions, comments
  post/timeline_post_screen.dart
  composer/                  the post box, post settings, schedule, media, poll
```

`FeedPost` (in `feed/feed_models.dart`) stays the post model (the photo viewer, Forums tab and helpers use it); it
gains the timeline fields. `TimelineController` and `TimelineNav` are provided above `TimelineScreen` (and above the
post page and sheets they open), so cards, modules and sheets read them with `context.read/watch` instead of long
callback lists.

## 3. Entry points between builders (exact signatures; phase 1 writes stubs, the owner replaces them)

```dart
// card/li_post_card.dart          (card builder)
class LiPostCard extends StatelessWidget { const LiPostCard({super.key, required this.post, this.inPostPage = false}); }
// sheets/post_menu_sheet.dart     (sheets builder)
Future<void> showTimelinePostMenu(BuildContext context, FeedPost post);
// sheets/repost_sheet.dart
Future<void> showRepostSheet(BuildContext context, FeedPost post);
// sheets/send_sheet.dart
Future<void> showSendSheet(BuildContext context, FeedPost post);
// sheets/reactions_sheet.dart
Future<void> showReactionsSheet(BuildContext context, FeedPost post, {ReactionKind? tab});
// sheets/comments_sheet.dart
Future<void> showTimelineComments(BuildContext context, FeedPost post, {String? replyId});
// post/timeline_post_screen.dart
Future<void> openTimelinePost(BuildContext context, FeedPost post, {String? replyId, bool focusBox = false});
Future<void> openTimelinePostBySlug(BuildContext context, String slug, {String? replyId}); // non-POST → ThreadScreen
// composer/post_composer.dart     (composer builder)
enum ComposerStart { text, photo, video, document, poll }
Future<FeedPost?> openPostComposer(BuildContext context, {FeedPost? editing, FeedPost? repostOf, ComposerStart start = ComposerStart.text});
```

The flat People you may know page (`modules/people_you_may_know_screen.dart`, `openPeopleYouMayKnow`) was retired on
15 Dec 2026 (My Network, `docs/network/NETWORK.md` D15): the module's "Show all" opens `/network` through
`TimelineNav.openPath`, which switches to the My Network tab.

Each of these reads `TimelineController` and `TimelineNav` from the context. A sheet or page pushed on the root
navigator must re-provide them (`ChangeNotifierProvider.value` / `Provider.value`).

## 4. Test and verification rules

- `flutter analyze` clean for every file you touch; `dart format -l 120`.
- Unit tests for mapping (use `test/fixtures/timeline/*.json`) and controller rules; widget tests for every control
  (keys below); goldens at **LinkedIn's frame: 411.43 x 914.29 dp at DPR 2.625** (1080 x 2400 px), helper
  `test/helpers/li_phone.dart` (`useLinkedInPhone(tester)`), so a golden lines up pixel for pixel with the emulator
  captures. Never stage or commit `test/golden/failures/*`.
- Keys: `timeline-list`, `timeline-new-posts`, `timeline-end`, `li-card:<id>`, `li-context:<id>`, `li-author:<id>`,
  `li-more:<id>`, `li-hide:<id>`, `li-body:<id>`, `li-body-more:<id>`, `li-photo:<id>:<i>`, `li-video:<id>`,
  `li-file:<id>`, `li-article:<id>`, `li-repost-of:<id>`, `li-like:<id>`, `li-comment:<id>`, `li-repost:<id>`,
  `li-send:<id>`, `li-faces:<id>`, `li-impressions:<id>`, `li-panel:<id>`, `li-undo:<id>`, `li-reaction:<API>`,
  `module:<kind>`, `module-row:<kind>:<id>`, `module-action:<kind>:<id>`, `module-all:<kind>`, `menu:<item>`,
  `repost-thoughts`, `repost-instant`, `repost-undo`, `send-search`, `send-person:<id>`, `send-go`, `share-via`,
  `copy-link`, `comments-sort`, `comment:<id>`, `comment-more:<id>`, `comment-like:<id>`, `comment-reply:<id>`,
  `comment-box`, `comment-send`, `reactions-tab:<all|API>`, `composer-*`.
- Builders never build or install an APK, never run the app on the emulator, never commit or push, and never edit a file
  another builder owns (list in the brief); a needed change there goes in your report. The lead checks on the device.

## 5. Controller API (phase 1, data builder; code against this)

Everything below is in place, compiles, and is covered by `test/timeline_data_test.dart` and
`test/timeline_controller_test.dart`. "Item" = a post as the feed lists it; for a wordless repost the card draws
`item.original`, and every action that acts on the post (react, save, vote, comments, reactors, send, report, repost)
already resolves to the original: pass the item as listed. Hide / Not interested / mute act on the item itself.
Every action returns `null` on success or the API's sentence (never throws).

### 5.1 `TimelineController` (`lib/features/timeline/timeline_controller.dart`, a `ChangeNotifier`)
Construct: `TimelineController(repository, {clock, timers, seen, pageSize = 10})` (`TimelineTimers` and `SeenPosts`
are test seams; the defaults are real timers and the app-wide `SeenPosts.session`). The creator disposes it.

Reading
- `viewerId` — the reader's id. `isOwn(item)` — the reader wrote it (no line above, no X, no Not interested).
- `posts` — every item in server order (a hidden one keeps its place for its panel). `postById(id)` — the latest copy
  (top level, or an original inside a repost).
- `entries` — `List<TimelineEntry>` to draw: `TimelinePostEntry(post, index)` and `TimelineModuleEntry(kind, rail?)`
  placed by `timelineModuleSlots` (0 jobs, 2 people, 4 learning, 6 groups, 9 marketplace, 13 mentors), only with data.
- `loading` (page 1), `loadingMore`, `hasMore` (false → `timeline-end`), `error` (page 1 failed: the error state when
  there are no posts, else a snackbar), `isEmpty` (loaded, nothing to show), `asOf`, `sort`, `unread` (bell fallback).
- `rails`, `railOf(RailKind)`, `people` (`PersonSuggestion`s; the module shows 3), `groups` (`GroupSuggestion`s).
- `capabilities` — `TimelineCapabilities {linkedinPass, updates, probed}`. `linkedinPass` is false until the probe says
  so: then hide degrees, Hide posts by, the comment sort, Who can comment, the schedule clock, Love/Funny
  (`linkedinOnlyReactions`) and the Connections-only audience. `updates` false: no pill.
- `newPostsCount` — the pill shows while > 0.
- `panelOf(item)` → `PostPanel?` (`reported` > `muted` > `hidden`); `panelBusy(item)` — disable its Undo while true;
  `mutedAuthorOf(item)` — the `FeedAuthor` a muted panel names.
- `relationOf(userId)` → `Relation?` (sync, call it from build: asks are batched within 10 ms, ≤ 50 ids, cached; null
  for the reader, on `main`, or while loading); `degreeLabelOf(userId)` → "1st" | "2nd" | "3rd+" | null (the card adds
  " • "); `loadRelation(userId)` → `Future<Relation?>` for one-off questions (single route on `main`).
- `repliesOf(item)` → `ReplyState {replies, sort, loading, loadingMore, hasMore, page, total, error, loaded}`;
  `canComment(item)` (scope, locked, pending, connection); `canDeleteReply(item, reply)` (writer, moderator or the
  post's author). `ReplyState.replies` never holds comments hidden before the read; one hidden now has `hiddenByMe`.

Loading and screen state
- `start()` once (probe + page 1 + rows + bell). `pullToRefresh()`. `refresh()`. `showNewPosts()` (the pill; then
  scroll to the top). `loadMore()` (call near the end; a failure pauses 10 s). `setSort(TimelineSort)` (for later).
- `setVisible(bool)` — Home on screen or covered (tab switch, pushed page). `setAppActive(bool)` — `TimelineScope`
  forwards the app lifecycle. Polling (60 s) and signal flushing (5 s) run only while both are true.
- `checkForNewPosts()` — one check now (the timer calls it).
- Signals: `noteOnScreen(item)` when ≥ 50 % visible or ≥ 45 % of the screen tall; `noteOffScreen(item)` when not;
  `noteExpanded(item)` on "… more"; `notePhotoOpened(item)` when a photo opens full size; `flushSignals()`. Own posts
  are ignored; seen once per session.

Card actions
- `toggleLike(item)`, `react(item, ReactionKind?)` (null takes back; optimistic with LinkedIn counts, rolled back on a
  refusal; a pending post answers `TimelineController.reactionsOpenAfterApproval`).
- `toggleSave(item)`; `follow(item)` / `unfollow(item)` / `setFollowing(author, bool)` (every card by them).
- `hide(item)` = `notInterested(item)`, `undoHide(item)`; `mute(item)`, `undoMute(item)`; failures answer
  `TimelineController.hideFailed`. `markReported(item)`; `reportPost(item, ReportReason, {note})` (sends, then the
  reported panel); `reportReply(reply, ReportReason, {note})`.
- `repostInstantly(item)` (only a `FeedPost.repostable` post; else `TimelineController.repostFailed`) and
  `undoRepost(item)` (deletes `myRepostId`, shares − 1, the reader's own "reposted this" item leaves).
- `vote(item, optionIds)`, `undoVote(item)` (LP route). `deletePost(post)` (reposts of it turn `repostGone`).
  `setCommentScope(post, CommentScope)` (Connections only is refused on `main`).
- The post box: `createPost(PostDraft)` → `({FeedPost? post, String? error})` (writes it; unless scheduled it leads the
  feed; a repost with thoughts adds one to its original's count; a schedule on `main` answers
  `TimelineController.scheduleUnavailable` with nothing sent), `updatePost(post, PostDraft, {removeDocument})` → the
  same record (every card showing it changes). Underneath: `insertOwnPost(post)` (leads the feed, reason OWN) and
  `replacePost(edited)` (what only the feed knows is kept). Scheduled list, rescheduling and `#` suggestions are
  repository calls: `controller.repository.scheduledPosts()`, `.reschedule(id, at)`, `.hashtags()`; uploads and
  mentions are `controller.repository.forum.upload(...)` / `.mentionable(...)`.
- `fullPost(item)` / `postBySlug(slug)` → `Future<FeedPost?>` read whole (cached). `loadWholeText(item)` puts the whole
  words on the card (`bodyHtml`) for a discussion's or a `main` POST's "… more". `recordView(item)` (the post page).
- `reactors(item, {kind, page})`, `replyReactors(reply, {kind, page})` → `ReactorsPage {reactors, page, total,
  hasMore, error}` (20 a page, one page at a time).
- Comments: `loadReplies(item, {ReplySort? sort})` (LP: the server sorts, 10 a page; `main`: one page of 100 sorted
  here), `loadMoreReplies(item)`, `sendReply(item, text, {parentId, mentions, photo})` (`photo` = a `ForumAttachment`
  from `controller.repository.forum.upload`), `editReply(item, reply, text, {mentions})`, `deleteReply(item, reply)`,
  `likeReply(item, reply, ReactionKind?)`, `hideReply(item, reply, {hidden = true})` (Undo = `hidden: false`).
  `TimelineController.sortReplies(replies, sort)` is the phone-side order.
- Network: `connect(userId, {note})` (optimistic Pending on a suggestion; also for comment menus and the reactions
  sheet), `withdraw(userId)`, `dismissPerson(suggestion)`, `joinGroup(group, {note})` (ask for a note first when
  `joinApproval == GroupJoinApproval.admin`), `leaveGroup(group)`.
- Send: `connections({search, page})` → `ConnectionsPage {people, page, total, hasMore, error}`;
  `send(item, personIds, {note})` → `SendResult {sent, failed, error, allSent}` (at most `sendMax` = 15; the message
  is the note, a line break, then the plain post URL).
- App events it already follows: `BlockEvents` (drops the member's items, comments and suggestion; their originals
  turn `repostGone`) and `FollowEvents` (the cards' Follow state). `restampViewer(viewer)` after a photo or name change.
- Constants: `signalFlushEvery`, `updatesEvery`, `relationWindow`, `batchMax`, `stretchCapMs`, `dwellReportCapMs`,
  `signalWorthMs`, `loadMoreRetryAfter`, `peopleLimit` (8), `groupsLimit` (3), `sendMax`, `hideFailed`,
  `reactionsOpenAfterApproval`, `repostFailed`. Types beside it: `PostPanel`, `TimelineModuleKind`,
  `timelineModuleSlots`, `TimelineEntry`, `ReplyState`, `TimelineTimers`, `SeenPosts`.

Fix round (2 Dec 2026, review findings R1-R25):
- `postById(id)` also answers a post read whole by slug (`postBySlug`, the post page, a repost box, a notification),
  and every action's optimistic update and rollback reaches that copy too, so the post page redraws Like, Save and a
  poll vote for a post that is not in the loaded feed.
- Relations: a failed read is cached with a back-off (`relationRetryAfter` 30 s, doubling to `relationRetryMax` 5 min);
  `relationOf` never asks again inside it, `loadRelation` waits it out; `relationPending(id)`, `relationFailed(id)`.
  `degreeLabelOf` answers null unless `capabilities.linkedinPass`.
- `canComment(item)` on a Connections-only post: true for the author or a connection, false once the relation is known
  and is not a connection, and true while it is unknown (the website's rule: the API has the last word, its 403
  `FORUM.COMMENTS_CONNECTIONS` sentence is shown).
- On portal main these are refused before any request, each with a constant sentence: `undoVote`
  (`voteUndoUnavailable`), a picture-only comment (`writeSomething`), deleting someone else's comment
  (`deleteOwnCommentsOnly`), `hideReply` (`commentHidingUnavailable`), `mute` (`mutingUnavailable`), Love/Funny in
  `react`/`likeReply` (`reactionUnavailable`). For the screens: `canUndoVote(item)`, `offersPictureOnlyComments`,
  `canDeleteReply` (its post-author clause is LinkedIn-pass only).
- `loadMoreReplies` builds on the comments as they are when the page arrives (a comment sent, liked, edited, deleted or
  hidden meanwhile survives); `editReply` keeps the comment's reactions and takes only its words and `editedAt`; the
  error state's Try again runs `pullToRefresh` (the server probe again).

### 5.2 `TimelineNav` (`lib/features/timeline/timeline_nav.dart`), read with `context.read<TimelineNav>()`
`TimelineNav.app({...overrides})` wires the app's helpers (`app.dart` may pass its own openers). Fields (all callable):
- `openProfile(ctx, userId)`, `openCompany(ctx, companyId)` — through `/members/<id>` and `/companies/<id>` (the app's
  `SiteRoutes` opens the native screens).
- `openPath(ctx, sitePath)` — any ICR page (`/groups/<slug>`, a rail `href`, `/blogs/<slug>`, a `verifyPath`).
- `openLink(ctx, href)` — a link in a post's words (a path or a URL; other sites in the browser).
- `openMessages(ctx, {userId})` — the inbox, or "Message <name>" (`MessagingLauncher.withPerson`).
- `openVideo(ctx, url)`, `openNotifications(ctx)`, `openSearch(ctx)`, `openAccount(ctx)` (ICR's drawer).
- `openRailTab(ctx, RailKind)` — a row's "Show all" (the Jobs, Learning, Market Place or Mentorship tab).
- `report(ctx, item, {reply})` → `Future<bool>` — the app's report sheet, sent through the controller (a post gets the
  reported panel); `TimelineNav.reportThroughController` is the default.
- `confirmBlock(ctx, author)` → `Future<bool>` — the app's "Block <name>?" (the controller then drops them).
- `share(ctx, text, link)` — the system share sheet ("Share via"). `copyLink(ctx, link)` — the clipboard only (the
  caller shows "Link copied"). Links: `postUrl(post, {replyId, medium})` (`medium: 'copy_link'` adds the share tags).

### 5.3 `TimelineScope` (`lib/features/timeline/timeline_scope.dart`)
- `TimelineScope(controller:, nav:, child:, observeLifecycle = true)` — provides both above Home and forwards the app
  lifecycle to `setAppActive`. It does not dispose the controller.
- `TimelineScope.wrap(context, child)` — re-provides both for a sheet or page built on the root navigator.
- `TimelineScope.push<T>(context, builder, {fullscreenDialog})` — pushes a `MaterialPageRoute` already wrapped.

### 5.4 Model additions (`lib/features/feed/feed_models.dart`)
- `ReactionKind {like, celebrate, support, love, insightful, funny}`; `reactionKindFromApi` (SUSTAINABLE → like),
  `reactionKindToApi`, `reactionLabels` (LinkedIn's order), `linkedinOnlyReactions {love, funny}`.
- `ThreadKind` + `post`, `celebration`; `threadKindToApi`.
- `PostAudience {anyone, followers, connections}` (`postAudienceFromApi`: absent → anyone, unknown → null;
  `postAudienceToApi`); `CommentScope {anyone, connections, nobody}` (`commentScopeFromApi(scope, commentsOff:)`,
  `commentScopeToApi`).
- `FeedPost` new fields: `bodyHtml` (a POST's `postHtml`, or the whole body once read; null = the excerpt only),
  `audience`, `commentScope`, `repostOf` (`RepostedPost`), `original` (`FeedPost?`), `myRepostId`, `repostGone`,
  `impressions`, `imageAlts`, `file` (`FeedFile`), `article` (`FeedArticle`), `achievement` (`FeedAchievement`),
  `group` (`FeedGroupRef`), `pending`, `heldForGroup`, `latestReply` (`FeedReplyPreview`), `reason`
  (`TimelineReason`); `shares` = `repostCount`; `images` and `videos` now come from the card itself (absolute URLs).
  Getters: `hasTitle` (false for POST and CELEBRATION; the timeline card also skips it when `repostOf != null`),
  `commentsOff`, `isWordlessRepost`, `actionTarget` (original ?? this), `repostable` (ANYONE, not in a private group,
  not pending, not held for its group's managers), `hasWholeText`. `copyWith` takes every mutable field (`clearMyRepostId`, `clearOriginal`,
  `clearRepostOf`, `clearFile`, `clearLatestReply`, `clearMyReaction`).
- `FeedReply` new: `editedAt` (and `edited`), `hiddenByMe`, `photo` (picture-only comments; `wordless`), `myReaction`,
  `reactionCounts`. `FeedAuthor.firstName`.
- `FeedPoll` new: `question`, `closesAt`, `closed`, `myOptionIds`, `allowMultiple`, `resultsHidden`, `anonymous`;
  `voted`, `acceptsVotes`, `picked(optionId)`. `pollTimeLeft(closesAt, now)` → "1w left" | "3d left" | … | null.
- `FeedFile {uploadId, fileName, fileSize, url; name, extension ("PDF"), sizeLabel ("1.2 MB")}`, `FeedArticle {id,
  slug, title, excerpt, cover, readMinutes; sitePath}`, `FeedGroupRef {id, slug, name, kind, isPrivate, logo;
  sitePath}`, `FeedAchievement` (certificate facts; `image` and `verifyPath` are website paths), `RepostedPost {id,
  slug, title, excerpt, kind, author, createdAt, images, imageAlts, videos, article; hasTitle, firstImage,
  firstVideo}`, `FeedReplyPreview {id, author, excerpt, createdAt, photo, attachmentName}`.

### 5.5 `lib/features/timeline/data/timeline_models.dart`
- `TimelineReason {source: TimelineSource, actor, action: TimelineAction?, reaction, followedBy, topic, group,
  inGroup, degree, mutualCount; contextLine}`; `ContextLine {kind: ContextLineKind (reacted, commented, followedBy,
  hashtag, suggested, reposted), person, reaction, topic}`; `contextLineOf(item, {viewerId})` — the line to draw, or
  null: "reposted" over a wordless repost, none on own posts, else the reason's.
- `postAge(at, now)` → "now" | "25m" | "21h" | "3d" | "2w" | "4mo" | "1yr"; `groupedNumber(n)` → "1,204".
- `Relation {state: RelationState, degree, mutualCount, mutuals, invitationId, connections; isConnected, canConnect,
  degreeLabel}`; `ConnectResult`, `ConnectOutcome`.
- `RailRow {kind, items}`, `RailItem {id, kind, title, subtitle, meta, picture, href, stat, reason; metaLine}`,
  `RailKind` (+ `title`, `sitePath`), `RailStat {kind, value; text}`, `RailReason {signal, count, topic; text}`.
- `PersonSuggestion {person, profileSlug, company, cover, score, reason, mutualCount, mutuals, state: ConnectState,
  invitationId; id, subtitle, reasonLine}`, `SuggestionReason`, `SuggestionSignal`.
- `GroupSuggestion {id, slug, name, description, logo, cover, isPrivate, memberCount, location, joinApproval, signal,
  reasonCount, reasonName, state: GroupJoinState; sitePath, typeLine, membersLine, reasonLine}`, `GroupJoinOutcome`.
- `TimelinePage`, `TimelineCapabilities`, `TimelineSignal`, `TimelineSort`, `ReplySort`, `ReplyPage`, `ReactorsPage`,
  `ConnectionsPage`, `SendResult`.
- `PostDraft {bodyHtml, tags, imageIds, imageAlts, videoId, document, audience, commentScope, scheduledFor,
  pollQuestion, pollOptions, pollClosesAt, repostOfId, topicCategory, topicSubcategory; toCreateJson(linkedinPass:),
  toUpdateJson(linkedinPass:, removeDocument:)}` (LP-only fields are never sent to `main`, except that on main a poll's question opens `bodyHtml`; an edit sends
  `imageAlts` blanks included on LP so an ALT text can be cleared; a video goes into the body as
  `<video src="/uploads/<id>" controls></video>`), `ScheduledPost {post, at}`, `TimelineHashtags {following,
  trending: TrendingHashtag {tag, posts, following}}`.

### 5.6 Sources and test helpers
- `TimelineRepository` (abstract), `ApiTimelineRepository({api, viewerId, forum?})` (pass the app's
  `FeedController.repository.forum` to share its following cache), `DemoTimelineRepository({now})` (`FEED_SOURCE=demo`: every card
  type and every line above a post, invented people, bundled pictures). Both expose `forum` for the post box's uploads
  and mentions, and `createPost` / `updatePost` / `scheduledPosts` / `reschedule` / `hashtags` for the post box.
- Tests: `test/helpers/feed_fixtures.dart` — `timelineFixture(file)`, `timelineViewerId`, `timelineRepositoryOn(api)`,
  `timelineCard(id, {...})`, `timelinePage(rows, {...})`, `timelineQuietRoutes()`; a `FakeForum` handler may now return
  a `Future`. `test/helpers/offline_feed.dart` — `OfflinePictures`, `OfflineFeed`, `OfflineTimeline(inner, assets:)`
  (bundled pictures for widget and golden tests).

## 6. Look kit (`lib/features/timeline/look/`, phase 1, look builder; code against this)

Three facts every builder needs (measured 1 Dec 2026, details in the doc comments):
- **Flutter rounds every text line's height to a whole dp** (SkParagraph): 16 sp lines are 19 dp (Android 18.75),
  12 sp 14 dp, and a 14 sp paragraph steps **18 dp** a line where LinkedIn's steps 17.5. No `TextStyle` avoids it; size
  boxes from the drawn text, never clip a line to LinkedIn's height.
- **The Windows test host measures Roboto on its usWin metrics** (2146/555, not Android's hhea 1900/500). Single-line
  roles therefore state Android's box (`LiType.robotoLine`) instead of `height: null` (null gives 21 dp lines at 16 sp
  in tests); a paragraph's first line (`liParagraph`, first ascent unpadded) still sits 1.7 dp lower in tests than on
  the phone at 14 sp. Judge body-text baselines on the device. (Setting the bundled Roboto's usWinAscent/usWinDescent
  to 1900/500 would make tests match the phone; Android and iOS read hhea. Lead's call: every golden would move.)
- **Lengths Android rounds to whole pixels at 420 dpi are kept rounded** (`px × LiLook.refPx`): bar 116 px, 1 dp lines
  3 px, the feed gap 11 px; so goldens at `useLinkedInPhone` line up with the captures.

`LiLook` (colours, spec §8):
- `refDpr` 2.625 · `refPx` one reference pixel in dp.
- `white` #FFFFFF bars, cards, sheets · `canvas` #E9E3DC feed gaps · `divider` #E8E8E8 every 1 dp line, thread line,
  chip, disabled Post · `pillBorder` #B2B2B2 search pill.
- `text` #1A1A1A primary · `navInk` #191919 bottom bar, View-sheet grip · `icon` #404040 icons, counts, menu words,
  footers · `secondary` #666666 headlines, times, "more", hints, top-bar glyphs · `navIcon` #8C8C8C · `disabledText`
  #A3A3A3.
- `fieldFill` #F2F2F2 · `fieldHint` #616161 · `fieldIcon` #3D3D3D (Send sheet search) · `tile` #F4F2EE share circles.
- `blue` #0A66C2 links, pills, Undo, Repost · `green` #01754F Reactions tab · `chipText` #3A3A3A Author chip ·
  `premium` #C37D16 (unused) · `scrim` black 60 %.
- `viewer` #000000 · `viewerRampTop`/`viewerRampBottom` #0F1214/#1A1E22 · `viewerBack` #C1C2C2 · `viewerName` #E7E7E8.
- `ghostDisc`/`ghostHead`/`ghostBody` LinkedIn's photo-less member (ICR draws initials).

`LiLook` (lengths, dp):
- Status bar: `statusBar` 24 · `statusShadow` 6.1 (16 px) · `statusShadowAlphas` the ramp's 16 alphas.
- Top bar: `topBar` 44.2 (116 px) · `meButton` 60.2 · `meAvatar` 22.9 · `barButton` 44.2 · `barGlyph` 24 ·
  `barGlyphInset` 27 px (Android's whole-pixel centring) · `barEndMargin` 8 · `pillGap` 3.8 (10 px) · `pillHeight` 32 ·
  `pillRadius` 16 · `pillGlyph` 16 · `pillGlyphInset` 11.8 · `pillHintGap` 8 · `pillHintBaseline` 21.9 (57.5 px).
- Feed: `gap` 4.2 (11 px) · `hairline` 1.14 (3 px) · `side` 12 · `dividerInset` 12.
- Card: `avatar` 48 · `cardTop` 12 · `avatarGap` 8 · `nameRow` 18.75 · `smallRow` 14.06 · `timeRow` 16 ·
  `headerBottom` 4.2 · `cornerButton` 32 · `cornerGlyph` 16 · `cornerRaise` 3.8 · `cornerRight` 4.2 · `cornerGap` 3.8 ·
  `audienceGlyph` 16 · `bodyTop` 4 · `bodyBottomMedia` 8 · `bodyBottomBar` 4 · `bodyRows` 3 · `photoMinAspect` 0.8 ·
  `photoMaxAspect` 1.91 · `photoGap` 2.
- Action bar: `actionBar` 44.2 · `actionSide` 12 · `actionGap` 2 · `actionPad` 8 · `actionGlyph` 20 · `actionCountGap`
  4 · `face` 16 · `faceStep` 12 · `faceRing` 0.75 · `facesMax` 3 · `facesRight` 12 · `impressionsRow` 32.
- Line above a post: `contextRow` 40 · `contextPhoto` 24.
- Panels: `panelPad` 12.2 · `panelRow` 48.4 · `panelIcon` 24 · `panelText` 48.4.
- Modules: `moduleTitleRow` 44.6 · `moduleTitleTop` 16 · `moduleRowPad` 8 · `modulePicture` 48 · `moduleLeft` 16 ·
  `moduleText` 72 · `moduleRight` 16 · `moduleTextGap` 12 · `logoRadius` 4 · `reasonGap` 4 · `reasonGlyph` 16 ·
  `reasonGlyphGap` 4.2 · `pillButton` 32 · `pillButtonPad` 12 · `moduleFooter` 48 · `footerArrow` 16 ·
  `footerArrowGap` 7.2.
- Sheets: `menuSheetRadius` 28 · `actionSheetRadius` 16 · `listSheetRadius` 8 · `sheetHandleBar` 24 · `handleWidth` 48 ·
  `handleHeight` 4 · `menuHandleTop` 12.2 · `actionHandleTop` 9.9 · `listSheetTop` 73.1 · `menuRow` 48.4 · `menuIcon` 24 ·
  `menuIconLeft` 16 · `menuText` 48 · `sheetButton` 48.4 · `sheetButtonGap` 8 · `sheetPad` 16 · `fieldHeight` 32 ·
  `fieldRadius` 4 · `shareTileWidth` 80 · `shareTileGap` 8 · `shareCircle` 48.
- Comments: `sortRow` 44.2 · `commentPhoto` 32 · `commentPhotoLeft` 12.2 · `commentText` 52.6 · `replyIndent` 40 ·
  `threadLine` 2 · `threadRadius` 8 · `chipHeight` 16.4 · `chipPad` 8 · `chipRadius` 4 · `commentBar` 57.9 ·
  `commentBox` 44.2.
- Reactions sheet: `tabRow` 48 · `tabWidth` 89.9 · `tabUnderline` 1.9 (5 px) · `reactorRow` 80 · `reactorPhoto` 52.2 ·
  `reactorBadge` 20 · `reactorText` 88.
- Composer: `composerPhoto` 40 · `roundButton` 32 · `postPillWidth` 57.9.

`liParagraph` — `TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false)`, with every
paragraph role.

Fix round (2 Dec 2026): **14 sp tracking.** Measured on the device with the same words in both apps (fixes-device D5:
14/600 "Not interested" 230 px vs LinkedIn's 223, "Report post" 189 vs 184, "Show all" 186 vs 182; 14/400 "Most
relevant" 218 vs 215, "Add a comment..." 285 vs 282; 12, 16 and 20 sp within 1 %), every 14 sp role carries
`letterSpacing` −0.17 at weight 600 and −0.08 at 400 (the 700 runs inside a 14/400 paragraph take −0.08). Re-measure on
the device, not in goldens (the test host lays Roboto out on other metrics). `threadRadius` is 12.1 dp (measured by the
sheets, which keep their own copy). `LiGlyph.moreHorizontal` is LinkedIn's "•••" at the photo viewer's foot.

`LiType` (all `inherit: false`, Roboto 400/600/700; single lines `height: robotoLine` = 1.1719, paragraphs 1.25; pair
two `LiType` styles in any widget that lerps, e.g. a `TabBar`):
- `robotoLine` 2400/2048 · `searchHint` 16/400 #666666.
- Modules: `moduleTitle` 14/600 #1A1A1A · `moduleName` 16/600 #1A1A1A · `moduleDescription` 14/400 #1A1A1A ¶ ·
  `moduleReason` 12/400 #666666 · `showMore` 16/600 #404040 · `showAll` 14/600 #404040 · `pill` 14/600 #0A66C2.
- Header: `authorName` 16/600 #1A1A1A · `degree` 12/400 #666666 · `headline` 12/400 #666666 · `cta` 12/600 #0A66C2 ·
  `time` 12/400 #666666 · `contextName` 12/600 #1A1A1A · `contextText` 12/400 #666666.
- Words (all ¶): `body` 14/400 #1A1A1A · `bodyTitle` 14/600 #1A1A1A · `bodyMore` 14/400 #666666 · `bodyLink` 14/700
  #0A66C2 · `bodyBold` 14/700 #1A1A1A.
- Bar: `actionCount` 14/600 #404040 · `impressions` 12/400 #666666 · `navLabel` / `navLabelSelected` 10/400
  #666666 / #191919.
- Menus and panels: `menuRow` 14/600 #404040 · `panel` 14/600 #1A1A1A · `undo` 14/600 #0A66C2.
- Repost/Send: `repostOutlined` / `repostFilled` 16/600 #0A66C2 / white · `sendTitle` 16/600 #1A1A1A · `fieldHint`
  14/400 #616161 · `fieldInput` 14/400 #1A1A1A · `shareTile` 12/400 #404040.
- Comments: `commentsSort` 14/400 #1A1A1A · `commentName` 14/600 #1A1A1A · `commentMeta` 12/400 #666666 ·
  `commentHeadline` 12/400 #666666 · `commentFollow` 14/600 #0A66C2 · `commentBody` 14/400 #1A1A1A ¶ · `commentCount`
  14/400 #1A1A1A · `repliesNotice` / `repliesNoticeBold` 14/400 / 700 #666666 ¶ · `authorChip` 14/400 #3A3A3A ·
  `commentHint` 14/400 #666666 · `commentInput` 14/400 #1A1A1A ¶.
- Reactions: `reactionsTitle` 20/600 #1A1A1A · `reactionsTab` / `reactionsTabSelected` 16/600 #404040 / #01754F ·
  `reactionsName` 16/600 #1A1A1A · `reactionsHeadline` 12/400 #1A1A1A ¶ · `reactionsAction` 14/600 #0A66C2.
- Composer: `composerHint` 18/400 #666666 · `composerInput` 18/400 #1A1A1A ¶ · `composerAudience` 14/600 #1A1A1A ·
  `composerSubline` 12/400 #666666 · `postButton` / `postButtonDisabled` 14/600 white / #A3A3A3.

`LiIcon(LiGlyph glyph, {size = 24, color = LiLook.icon, stroke = 1.5, semanticLabel})` — painted paths (no icon
font), the line `stroke` dp at any size, flat ends; out of semantics unless labelled. Glyphs and the size each was
measured at (draw at that size to get LinkedIn's ink): `like`, `comment`, `repost`, `send` 20 · `more` (⋮), `close`
(X) 16 · `globe`, `connections`, `followers` 16 (audience) · `search` 16 · `create`, `messaging`, `bell` 24 ·
`arrowRight` 16 · `back` 24 · `caretDown` 16 (filled) · `trending`, `clock` 16 · `bookmark`, `bookmarkFilled`, `share`,
`eyeOff`, `thumbsDown`, `flag`, `block`, `edit`, `link` 24 · `plus`, `personPlus` 16 · `personMinus`, `check`, `play`
(filled), `document`, `image`, `poll`, `video`, `trash`, `commentOff` 24. `like`, `comment`, `repost`, `send`, `more`,
`close`, `globe`, `search`, `create` and `messaging` were traced from the captures and match LinkedIn's ink boxes to the
pixel; the rest follow Lucide fitted to the spec's sizes (`test/li_look_test.dart` checks 19 of them).
`liReadSvgPath(data)` reads SVG path data (the glyphs and the group illustrations use it); `liTightBounds(path)`
(visible for tests) measures a path along its curves.

`reaction_art.dart`: `ReactionArt.of(kind)` (`glyph`, `from`, `to`, `ink`; constants `like` … `funny`, `glyphShare`
0.6) · `ReactionArt.badge(kind, size, {ring})` → `ReactionBadge` (top-left → bottom-right gradient disc, white Rounded
glyph at 60 %; `ring` draws a 0.75 dp white ring inside `size`) · `reactionInk(kind)` · `ReactionFaces(kinds:)` /
`ReactionFaces.counts(map)` (16 dp faces 12 dp apart, later on top, ≤ 3; `widthFor(n)` 16/28/40) ·
`topReactionKinds(counts)` (most used first, LinkedIn's order on ties, ≤ 3).

`home_header.dart`: `HomeHeader` (`height` = `LiLook.topBar`; keys, labels, dots and callbacks unchanged; `title` of a
floating `SliverAppBar`: `toolbarHeight: HomeHeader.height`, `titleSpacing: 0`, no elevation or tint) ·
`LiStatusShadow` (`height` 6.1; show under the status bar only while the bar is fully hidden).
Tests: `test/helpers/li_phone.dart` `useLinkedInPhone(tester)`, `liPhonePixels`, `liPhoneSize`; a golden is taken at
the reference density with `boundary.toImage(pixelRatio: LiLook.refDpr)` (a finder's golden is 1x), see
`test/golden/li_look_golden_test.dart`.
