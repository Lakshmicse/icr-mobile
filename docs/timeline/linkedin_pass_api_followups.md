# Mobile app follow-ups from the LinkedIn parity pass (25-26 Nov 2026)

Every API change the portal's LinkedIn pass (Timeline, Groups, My Network, posts and articles) made that icr-mobile should follow or that could surprise it, grouped by the app's screens. Each item names the route or field, what the app reads today and what to do.

**Where things stand.** All of it sits uncommitted on the portal's branch `feat/groups-network-linkedin` (on top of 72fb0e74). None of it is on dev.icr.org.in (the app's build target since 13 Nov) or on production, so the app meets it only after that branch is merged and deployed to dev. On the local API (:3001) everything up to the lead's 14:02 restart on 26 Nov is live; the last step's two backend changes (who may be told of a post, and `GET /network/relations`) are in the tree but run only after the next restart.

**What was read in the app.** `E:/ICR/icr-mobile`, branch `feat/mobile-sync-2026-11-03` at 446115e (Build 41), read only: `lib/features/feed/` (`feed_models.dart`, `forum_json.dart`, `api_feed_repository.dart`, `widgets/post_card.dart`), `lib/features/forum/` (`api_forum_repository.dart`, `repost.dart`, `thread_controller.dart`), `lib/features/network/`, `lib/features/notifications/`, `lib/features/messaging/`, `lib/features/site/blog_screens.dart` and `html_view.dart`. The app's Home feed and Forums tab read `GET /forum/threads` (not `GET /timeline`), and its Network screen is follows only.

Marks: **[breaks]** wrong or leaking today; **[follow]** the app should change to match; **[optional]** available, nothing breaks without it.

## 1. Home feed and Forums cards

### Reactions: LinkedIn's six, Sustainable retired [follow]

- API: `ForumReaction` gains `LOVE` and `FUNNY`; `SUSTAINABLE` is retired (migration `forum_reactions_linkedin` turned every stored one into `LIKE`; the value stays in the enum only because Postgres cannot drop one). The order is LIKE, CELEBRATE, SUPPORT, LOVE, INSIGHTFUL, FUNNY (`FORUM_REACTION_META`).
- `POST /forum/threads/:id/vote` and `POST /forum/replies/:id/vote` `{ value: 1, reaction }` take the six. A `SUSTAINABLE` from an older build is taken as `LIKE`, never refused. `GET /forum/threads/:id/reactions?reaction=SUSTAINABLE` is refused with 400 (the app sends no `reaction` filter today, so it is not hit).
- App today: `lib/features/feed/feed_models.dart` l.36 `enum ReactionKind { like, insightful, celebrate, support, sustainable }`, l.38 `reactionKindFromApi` (no LOVE or FUNNY: they come back null), l.60 `reactionKindToApi`, l.69 `reactionLabels` (five, the old order); `widgets/post_card.dart` l.885-950 gives each kind an icon and colours (Sustainable a leaf, l.892, 902, 949); `lib/features/forum/api_forum_repository.dart` l.243 reads a reactor's kind with a fallback to like.
- What a member sees today: a Love or Funny given on the website is missing from the app's reaction stack (`reactionCounts` drops the unknown kind, while the total `likes` still counts it), the reader's own Love or Funny shows as Like (the `myVote == 1` fallback), people who loved or laughed are listed as Like, and a Sustainable picked in the app is saved as a Like.
- Do: add `love` and `funny`, take `sustainable` out of the picker and read `'SUSTAINABLE'` as like, use LinkedIn's order, and draw the website's set (`frontend/src/features/forum/components/Reactions.tsx`): thumb (blue), clapping hands (green), hand holding a heart (lavender), heart (red-orange), bulb (yellow), laughing face (teal).

### Connections only: `audience` CONNECTIONS [breaks: privacy]

- `ForumThreadCardDto.audience` is `ANYONE`, `FOLLOWERS` or (new) `CONNECTIONS`; cards always send it. A connections-only post is read by its author and their connections only: anyone else gets 404 for `GET /forum/threads/:slug`, an empty `GET …/replies` page, and never finds it in a list.
- Only a post open to anyone, outside a private group, may be reposted. The API does not refuse a `repostOfId` it will not honour: it drops it and saves the new post as a post of its own.
- App today: reads no `audience` (grep finds none in `lib/features/feed` or `lib/features/forum`). Repost (`lib/features/forum/repost.dart`, from `home_screen.dart` l.315 and `forums_screen.dart` l.358) files a DISCUSSION whose words quote "↻ Reposted from <name> “<title>” <link>". Offered on a followers-only or connections-only post, or on one in a private group, that publishes the original's author and title to everyone, and the repost link is dropped.
- Do: offer Repost only when `audience` is `ANYONE` (or absent) and the card's `group` is not `private`; treat an audience the app does not know as not repostable. Draw "Connections only" (the website's two-people icon) beside the time on a CONNECTIONS post.
- Create and update accept `audience: 'CONNECTIONS'` if the composer is to offer it; a post addressed to a group, chapter or council is always stored ANYONE.

### Who may comment: `commentScope` [breaks]

- New on cards and posts: `commentScope`, absent for ANYONE, else `CONNECTIONS` or `NOBODY`. `commentsOff` is still sent and is true exactly when `NOBODY`, so a reader of the old field stays right.
- Create and update accept `commentScope` (it wins when both come); the old boolean still works (`true` = NOBODY, `false` = ANYONE).
- `POST /forum/threads/:id/replies` answers 403 `code: FORUM.COMMENTS_OFF` on a NOBODY post (since 24 Nov; moderators excepted) and, new, 403 `code: FORUM.COMMENTS_CONNECTIONS` on a CONNECTIONS post when the commenter is neither its author, a moderator nor connected to the author. The message comes in the reader's language.
- App today: reads neither field (grep finds no `commentsOff` or `commentScope` in `lib/`); `thread_controller.dart` l.86-102 (`takesReplies`, `lockedReason`) gates the box on status and moderation only, and the card's reply box opens on any post, so a send fails with the API's sentence.
- Do: NOBODY: no comment box and no Reply on comments, the comments stay. CONNECTIONS: ask `GET /network/relation/:authorId` (or the batch route in section 3) and, unless `state` is `CONNECTED` or the reader wrote the post, show LinkedIn's "Only connections can comment on this post. You can still react or share it." in place of the box, as the website now does on the card and the post page. Show the API's message on a 403 whatever the app thought.

### Reposts: wordless reposts and `original` [follow]

- New since 25 Nov: the website's "Repost instantly" writes a wordless kind POST with `repostOfId`, an empty body and the title "Shared a post"; a second instant repost of the same post by the same member answers with the first. Cards now carry `original` on a wordless repost (the original's whole card, with the reader's own reaction, save and vote on it) and `myRepostId` (the reader's own instant repost of this post; deleting it is "Undo repost").
- `repostOf` (the boxed original of a repost with words) gained `kind`, `images`, `imageAlts` and `videos`.
- App today: reads neither `repostOf` nor `original`. A wordless repost is drawn as "Shared a post" with nothing under it; a repost with words shows only its words.
- Do: draw a wordless repost as LinkedIn's "<name> reposted this" over `original` (react and comment on the original's id); box `repostOf` under a repost with words (photo, name, headline, three lines, the first picture or video). Optional: LinkedIn's instant repost, `POST /forum/threads { kind: 'POST', repostOfId, bodyHtml: '' }`, and its Undo, `DELETE /forum/threads/:myRepostId`.

### A timeline post's words: `postHtml` [optional]

- Kind POST cards carry `postHtml`: the sanitised body without its inline pictures and videos, paragraphs and line breaks kept (LinkedIn's three lines and "… more"). A POST's `title` is only its opening line, kept for slugs, search and notices; the website never draws it.
- App today (`forum_json.dart` `ForumJson.post`): draws `title` and `excerpt`, then reads `GET /forum/threads/:slug` for each card that comes on screen to get the whole text.
- Do: for kind POST draw `postHtml` and not `title`; the per-card detail read is then not needed for posts.

### Photos, ALT text, documents [follow]

- `imageAlts` on cards and on `repostOf`, in the order of `images`, absent when none was written; create and update accept `imageAlts` (up to 1,000 characters each, `FORUM_IMAGE_ALT_MAX_CHARS`). Use them as the pictures' semantics labels.
- `file` on cards: a post's document `{ uploadId, fileName, fileSize }` (an attachment that is not a picture, which `images` carries). The website draws it as a strip under the words (kind tile PDF, DOCX or XLSX, the name, "PDF · 1 KB") that opens the file.
- The website lays a post's photos out as LinkedIn's feed does: two side by side; three as one large over two; four as one large over three; five or more as two over three with "+N" on the fifth; the viewer's arrows follow the reading direction.
- A new kind POST carries one kind of media only, photos or one video or a document (400 `errors.forum.postMediaOneKind`). The app's composer writes DISCUSSION, QUESTION and ANNOUNCEMENT, which the rule leaves alone. `PATCH /forum/threads/:id { uploadId: null }` now takes a document off a post.

### Polls: Undo [follow]

- `DELETE /forum/threads/:id/poll/vote` takes the reader's vote back while the poll is open. It answers the `ForumPollDto` with `myOptionIds: []` and `myOptionId: null`; a second Undo changes nothing; once the post is closed it answers 400 "This discussion is closed, and so is its poll.", once the poll has closed 400 "This poll has closed." (both now keyed, so translated). `POST /forum/threads/:id/poll/vote` can still move a single-choice vote.
- App today: `feed_models.dart` l.256 says "The API has no closing date, so live polls leave it out"; `ForumPollDto.closesAt` (and `closed`, `myOptionIds`, `allowMultiple`) is there to read.
- Do: LinkedIn's line "N votes • 1w left • Undo", the time left from `closesAt`, and Undo through the new route.

### Comments [follow]

- `ForumReplyDto.editedAt` (null when never edited). App today: `FeedReply.edited` (`feed_models.dart` l.150-153) is kept for the session only because "the forum keeps no edit time". Read `editedAt` and print "(edited)".
- A comment may be only a picture: `POST /forum/threads/:id/replies { bodyHtml: '', uploadId }` is taken, an edit of a picture comment may empty its words, and `latestReply` (`ForumReplyPreviewDto`) carries `attachment`. A reply notice for a picture comment has an empty body. The app should draw such a reply as its picture with no empty text line; a photo button in the reply box is optional.
- A post's author may delete anyone's comment on it (`DELETE /forum/replies/:id`). A reply's `canEdit` still means "its writer or a moderator", so offer Delete (not Edit) on others' comments when the reader wrote the post.
- `GET /forum/threads/:slug/replies?sort=relevant|recent` pages top-level comments with all their replies (`total` counts top-level comments). Without `sort`, which is what the app sends, the order is unchanged. [optional]

### Scheduled posts [nothing to do]

- A kind POST may carry `scheduledFor` (10 minutes to 3 months ahead, one window shared with articles, `packages/shared/src/schedule.ts`). Until its time it is in no list, page, lookup or count, for anyone, its author included; the author's list is `GET /forum/scheduled-posts`, `PATCH /forum/scheduled-posts/:id { scheduledFor }` moves one and `{ scheduledFor: null }` puts it up now. The app writes no POSTs, so it never meets one. Its notices use paths the app already parses (section 4).

### Notices about a post reach only its readers [no change needed]

- Mentions (people and company admins), comment notices to a post's followers and to the writer answered, an accepted answer, a repost's notice to the original's author and a reaction to a comment now go only to members who may read the post (after the next API restart). No shape change: the app simply stops receiving a notice that opens a 404.

### Timeline-only changes [no change needed]

- The line above a post with its X and Undo, "Hide posts by" (`POST /timeline/mutes`, `DELETE /timeline/mutes/:authorId`, `GET /timeline/profile` → `muted`), the member's own posts of the last hour leading Top: all on `GET /timeline`, which the app does not read. Its Home feed is `GET /forum/threads`, where hides and mutes do not apply. If the app moves its Home feed onto `/timeline`, these come with it.

## 2. A post's page (`lib/features/forum/thread_screen.dart`, `thread_controller.dart`)

- The comment control of section 1 applies here too: the website's post page shows LinkedIn's note in place of the reply box (and no Reply in its bar) for a reader who may not comment, and the "Connections only" mark beside the time.
- `GET /forum/threads/:slug` of a connections-only, followers-only, private-group or scheduled post answers 404 to anyone it is not for; the replies list answers an empty page rather than a 404 (unchanged rule, new audience).

## 3. Network screen (`lib/features/network/`)

- App today: follows only (its own words: "ICR has no connection requests"), from `GET /members/me/feed`, `/members/me/suggestions`, `/members/me/following` and `/members/:id/followers`, plus follow and unfollow.
- `GET /members/me/following` is unchanged without `?outside=connections`; the website asks `outside=connections` for LinkedIn's Following (the people followed outside one's connections). [no change needed]
- `GET /members/me/feed` now keeps to the forum's read rule: a followed member's post in a private group, one held for review, a scheduled one or one announcing an article no longer live is no longer in it. Same shape. [no change needed]
- `GET /network/summary.following` now counts only the follows outside the member's connections, and the summary gained optional `groups`, `chapters`, `councils` and `events`. The app does not read the summary today; if it adds LinkedIn's overview, the two figures differ on purpose.
- For connections, when the app gets them [optional]:
  - `GET /network/relation/:userId` is unchanged and stays for the app (404 for a hidden, closed or unknown member).
  - New `GET /network/relations?ids=a,b,c` (comma-separated or repeated, at most 50 distinct ids, optional sign-in): `{ relations: { "<id>": ConnectionRelationDto | null } }`, every id asked is a key, each value exactly what the single route answers, `null` where it answers 404; 400 with none or more than 50. A screen that names many people (a feed's degrees, a comment list, a reactions list) asks once a screenful instead of once a person: the API allows 120 requests a minute per route per IP, which a reactions list of one request per row used to exhaust.
  - `GET /network/suggestions?limit&page` pages People you may know (at most 10 pages); `GET /network/suggestions/cohort?signal=MUTUAL|COMPANY|SCHOOL|GROUP&name=&limit=&page=` pages one section of them; a reason may carry `imageUrl` (the company's logo, a chapter's logo or cover, a council's cover).
  - `GET /network/connections?sort=recent|name|lastName`; `GET /network/members/:userId/connections` (a connection's own connections); `GET /network/people` also finds a member by their default résumé's job title and by a current role's title or organisation, and `%`, `_` and `\` in a search now match themselves.

## 4. Notifications (`lib/features/notifications/`)

- "invited you to connect" (`network.invited`, type `CONNECTION_INVITED`) now names its invitation: its link is `/network?tab=invitations&focus=<invitationId>` (it was `/network?tab=invitations`). `notification_target.dart` has no `network` kind, so the link falls to kind `path`, and `app_screens.dart` l.457 opens the app's follows-only Network screen, which has no invitations. Do, when the app gets invitations: a `network` kind with `tab` and `focus`, opening on that invitation. [follow, later]
- That notice is deleted once its invitation is accepted, ignored or withdrawn (`NotificationsService.retire`, which pushes `notifications:changed`): it drops out of `GET /notifications` and the unread count. `PATCH /notifications/:id/read` on a row taken back answers 404 (`api_notifications_repository.dart` l.82): treat it as the row being gone, not as an error. [follow]
- New notices, all with types and pages the app already knows:
  - `forum.scheduledPostLive` (type `FORUM_THREAD_APPROVED`, `/community/<slug>`): the author's scheduled post is up.
  - `forum.scheduledPostNotPosted` (type `FORUM_CONTENT_REMOVED`, `/community`): it could no longer go up, with the reason.
  - `cms.articleMention` (type `FORUM_MENTION`, `/blogs/<slug>`): mentioned in an article, once, when it first goes live.
  - `cms.articleApprovedScheduled` and `cms.articleScheduleMissed` (`/manage/articles?edit=<id>`, the app's `articles.mine` kind) and `cms.articleScheduledLive` (`/blogs/<slug>`).

## 5. Messaging (`lib/features/messaging/`)

- The website's post card has LinkedIn's Send: it puts the post's plain address, `<site>/community/<slug>`, on a line of a message to up to 15 connections (through the ordinary `POST /messaging/conversations`), and the website draws that line as a "post" record card.
- App today: `messaging_models.dart` l.628 `enum RecordType { job, requirement, company, product, mentor, event }` and `api_messaging_repository.dart` l.341 and l.350 have no post, so the line shows as a plain link. [follow]
- Do: a `post` record type for `/community/<slug>` (not the board's own pages `new`, `c`, `admin`, `saved`, `me`): detail `GET /forum/threads/:slug`; picker list `GET /forum/threads?sort=newest&kind=POST` with nothing typed (every forum sort raises pinned discussions first, and no timeline post is pinned) and `sort=newest&search=` with words; facts are the title (a wordless post takes its article's title, else "Shared a photo", "Shared a video" or "Shared a post"), the author's name and photo and the date; the overline reads Post for a timeline post or celebration and Discussion otherwise; a post the reader may not open reads "This post isn't available to you."

## 6. Blog and articles (`lib/features/site/blog_screens.dart`, `html_view.dart`)

- Members now write articles in a LinkedIn-style editor, so an article's `content` may hold `<h2>` (Heading), `<h3>` (Subheading), `<blockquote>`, `<pre><code>` (code block), `<hr>` (divider) and pictures `<img src="/uploads/…">` (`article-image` uploads). `HtmlView` draws headings, quotes and pictures, but not `pre`/`code` (they read as plain text) or `hr` (dropped). Do: draw code blocks and dividers. [follow]
- `BlogDto` gained `tags`, `author.headline` and `timelinePost` (the slug of the timeline post that announced the article, whose reactions and comments the website's article page now draws). Optional for the app's blog page. Covers are drawn at 1.91:1 on the website.
- The authors' API changed (`/cms/articles`: drafts without a title or a body, `GET /cms/articles/:id`, `GET /cms/articles/mine?tab=drafts|review|scheduled|published`, `/cms/articles/mine/counts`, `PATCH|DELETE /cms/articles/:id/schedule`, `postText` and `scheduledFor` on writes, `ArticleStatus.SCHEDULED`). The app writes no articles, so nothing to follow unless it gets an editor.

## 7. Member groups

- The app has no member-group screens (its "groups" are mentoring group sessions), so nothing to follow. For later: `GET /groups/:slug/glance` (a reader outside a private group: new members of the week and what two or more members share, counts only); `GET /groups?search=` needs every word in the name or the description; a group's held-post queue carries each post whole (`bodyHtml`, `imageUrls`, `poll`, `fileName`); `GET /groups/:slug/members/facets` adds `title`; a scheduled post never counts toward a group's activity, Active badge or analytics, and pinning one, or one awaiting ICR's moderation, answers 404. A public group's posts in the app's Home feed carry `group` as before.

## 8. One-line checklist

1. Reactions: add Love and Funny, retire Sustainable, LinkedIn's order and icons.
2. Offer Repost only on an `audience` ANYONE post outside a private group (privacy).
3. The comment box from `commentScope` / `commentsOff`; LinkedIn's note for Connections only; handle 403 `FORUM.COMMENTS_CONNECTIONS`.
4. Draw wordless reposts from `original`, boxed reposts from `repostOf`.
5. Poll Undo (`DELETE /forum/threads/:id/poll/vote`) and the time left from `closesAt`.
6. "(edited)" from `editedAt`; picture-only comments; Delete on others' comments under one's own post.
7. Treat a 404 from `PATCH /notifications/:id/read` as a row taken back.
8. Messaging: a `post` record card for `/community/<slug>`.
9. Blog: draw `pre`/`code` and `hr`.
10. Optional: `postHtml` for timeline posts, `imageAlts`, the document strip (`file`), LinkedIn's photo layouts, `GET /network/relations` for screens full of people.

## Added 26 Nov 2026, evening (after the owner's three notes)

**Comments: "I don't want to see this" (LinkedIn's comment menu).**
- `POST /forum/replies/:id/hide` takes a comment off the member's own view; `DELETE /forum/replies/:id/hide` is the Undo. Both need sign-in, both are safe to repeat, and both answer `{ hidden: boolean }`. A comment on a post the member cannot open answers 404.
- `GET /forum/threads/:slug/replies` now marks such a comment `hiddenByMe: true` for that reader only (the field is absent otherwise). The website does not draw it, nor the replies under it. An older app build simply keeps drawing it, which is harmless.
- A card's `latestReply` is never a comment the reader hid.
- The website's comment menu is now, in this order: Copy link to comment, Message <name>, Connect, Report comment, I don't want to see this (Edit and Delete for whoever may). Follow is the link beside the time.

**Timeline before signing in.**
- `GET /timeline/public?sort=top|recent&page=&limit=&asOf=` needs no sign-in and answers the same page shape as `GET /timeline` (`TimelinePageDto`): the posts anyone may read, every `timeline.source` being `POPULAR` or `DISCOVER`. The website's signed-out home page draws it. The app signs members in first, so it needs this only if it ever shows a feed before sign-in.

**Fonts.** The website's Timeline, My Network and Groups screens, and every post card, are now in one typeface (the system UI face, as LinkedIn). Nothing for the API; noted so the app's screens can be compared like for like.
