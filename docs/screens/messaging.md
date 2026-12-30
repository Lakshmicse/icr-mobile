# Messaging (inbox and conversation)

**Designed since 29 Oct 2026:** `docs/designs/messaging-inbox.png` and `messaging-thread.png` (390 dp frames at 2x), measured with `tool/design/measure.py`; the styles are `InboxColors`/`InboxText`/`ThreadColors` beside `ChatColors`/`ChatText` in `messaging_styles.dart`, and the demo content (`DemoMessagingRepository`) carries the designs' threads newest-first (Dr. Radhika Iyer, Srikanth Sriramagiri, Vikasha Aero Tech, Rajesh Sharma, Marcus Reed) with the designs' photos in `assets/images/demo/messaging/`. Goldens: `test/golden/messaging_golden_test.dart` (the inbox) and `messaging_thread_golden_test.dart` (the thread), both on the demo content with the clock pinned to the design's day. The screens hold what the website's `/messaging` workspace holds on a phone (`frontend/src/components/messaging/**`, `features/messaging*`, `backend/src/modules/messaging`, and the "Messaging" and "Company inbox" paragraphs of the portal's `CLAUDE.md`). Code: `lib/features/messaging/`. The bell and the notifications screen share its look and are in `docs/screens/notifications.md`.

Tests (every control below names the one that proves it): `test/messaging_inbox_test.dart` (the list), `test/messaging_conversation_test.dart` (an open thread), `test/messaging_files_test.dart` (files and shared records), `test/messaging_launcher_test.dart` (every way in, "New message", the notification router), `test/messaging_location_test.dart` (the Location pill and its sheet, the phone faked at the platform), `test/messaging_context_test.dart` (the rules, no widgets), `test/messaging_api_test.dart` (every call against answers shaped like the real API's) and `test/live/messaging_live_test.dart` (the real API). Stand-ins: `test/messaging_fakes.dart` (`FakeMessagingRepository`, `TableAdapter`). Seed: `tool/seed/inbox.ts`.

## What is built

### The inbox (`InboxScreen`)
- **Header:** "Messaging" with an "N Active" pill (the view's total; in a company inbox "Acme FM · N Active"), a sliders button (key `inbox-options`) and a navy pencil square (key `compose`, "New message"). The sliders menu holds **"Mark all as read"** (`POST /messaging/conversations/read-all`, key `mark-all-read`) and, for someone who answers for a company, the **inbox switcher**: "My messages" and each company inbox (`GET /messaging/inboxes`, keys `inbox-<id>`) with the other inbox's unread count; the sliders carry a red dot while another inbox has unread. Choosing an inbox opens its own first view with no filter carried over; an inbox the person no longer answers for falls back to their own. A back arrow appears only when the screen was pushed.
- **Search** (a grey box, "Search messages, contacts, RFQs...") across people, companies and message text (`?search=` on the list, and `GET /messaging/search` from two letters), a moment after the person pauses: "Messages" hits (each opens its thread **on that message**, paging back to it when it is older than the newest window) above the matching conversations.
- **Filter chips**, one row scrolling sideways, the chosen one navy: **Focused (N)** is the whole inbox (the old "All"), **Unread (N)**, **Vendor RFQs (N)** (requirements and bids), **Mentorship (N)** (pairings, consultations, group sessions' rooms and course batches' groups, as the API's `mentorship` filter), **Starred**, **Direct (N)**; a kind's count shows while it is known (the kind's total when selected, or the list count while the list is the whole inbox). The same kind chip again clears it. **Company inbox views** Open · Unread · Mine · Done · Spam, and one chip per topic the inbox takes (Sales, Procurement…), in the same pills.
- **Pinned threads** are listed above the rest on Focused (`GET /messaging/conversations?filter=pinned`, at most ten). Under a kind or a search they stay in the list instead, so a pinned thread of that kind never disappears (the website drops them).
- **A row** (`ConversationTile`): a 45 dp avatar (a person's photo; a company's first two initials on mint; a room's group glyph) with a presence dot when the source says (`ChatPerson.online`: green / grey; the API sends none, so a real person has no dot); the name in bold with, after it, a building glyph for a company, a green shield for a mentorship or consultation with a person, and a verified check when `Conversation.verified` (set by the demo from its context; the list endpoint does not say); the time at the right ("10:42 AM" today, "Yesterday", "Apr 14"), with the pin and star marks before it; a headline line (`ChatPerson.headline`, else the kind); **one context chip** — the `contextLabel` (a council, a group, "RFQ #2026-084"), else the old "why it exists" line, else the kind — amber with an edge for a requirement, grey for mentorship/group/consultation, blue for a council, chapter or company-inbox topic; the last word ("You:" for your side's, a colleague by first name in a company inbox, "Shared a record", the file's name with a paperclip, "Message deleted" in italics) on two lines when the row is emphasised, else one; and the unread count as a small circle (navy; green for a requirement). An unread row that is not a requirement is **emphasised**: tinted, a 4 dp bar down its left edge and a bold navy time; a requirement's unread is its green count alone, as the design draws it. Rows are separated by a hairline and read out as one sentence by a screen reader.
- **Press and hold** a row: Star / Remove star, Pin to top / Unpin from top (`PATCH …/preferences`, at once, put back with the API's sentence when refused).
- States: loading, error with Retry, empty (per filter), pull to refresh, "Show more conversations" and scrolling near the end append the next page without repeats. **Polling:** the list reads again quietly every 30 s while the screen is open and in front (stopped in the background, read at once on return).
- **Not in the design's words:** the row for a group room is named by the room's title with the group glyph (the design draws a member's photo and headline for "CXO Workplace Group"; the model has no host). The design's "5 Active"/"Focused (4)" are its sample; the number is the view's total.

### A conversation (`ConversationScreen`)
- **Title bar:** back, "Messages", the bell with its unread dot — painted over the contact card so its shadow falls on it.
- **Contact card:** a rounded-square avatar with a verified badge overlay (when the context's company is verified), the name with a filled verified seal, and "Chair, Net-Zero Council • Bengaluru" (the context company's role or industry • city; the old "Direct · Global Infra · …" line when there is no company). **A room** (a group session's, a course batch's group, a group of members) says what it is and how many people are in it: "Batch Group · 1 person", "Group Session · 3 people" (the website's `support.ChatHeader.people`), and never wears a company's line or tick. A tap opens the member's or the company's page (through the router), and on a room opens **Members (N)** (`widgets/members_sheet.dart`): You first, then the host ("Host"), then everyone by name, each opening their profile (the reader's own row only says "You"), then under **Companies** any company taking part as a company ("Company · Sales"), opening its page; a **chevron** opens today's "what the thread is about" strip beneath the card (a requirement "Enquiry · Mumbai · Closes 4 Nov" or "They replied · ₹4,85,000", a mentorship's topics and next session, a group session, a consultation, a titled thread; hidden when the thread has nothing to say); a ⋮ after it holds the menu: **View Members** (a room only, the same list), Star, Pin, and for someone answering in a company inbox: Mark done · Mark as spam · Move back to open · Assign to me · Unassign (`PATCH …/company`). The design's "18 mutuals" has no source in the API and is left out. Business events inside the thread (bid submitted, purchase order, mentorship started, session held…) still draw as lines with "View bid" / "Open mentorship" links.
- **History:** the newest 50 messages (`GET …/:id?take=50`) on the grey page; a **day pill** (white, calendar glyph, capitalised since 14 Nov 2026: "Today, April 16", "Yesterday, …", "Friday, 23 October"); messages from one person within five minutes read as one block under one "Name  10:14 AM" header with the avatar at the left; theirs in a white hairline bubble, **mine in a blue bubble at the right with the time and a tick under it** — a green double tick ("Seen", key `tick-seen`) for everything of mine up to the message the API says was read (1:1 only), a single grey tick otherwise (`tick-sent`). "Load earlier messages" (and scrolling to the top) pages back with `GET …/messages?before=<id>&take=50`; a failed page leaves the thread as it was.
- **Send text** (`POST …/messages`, trimmed): the message appears at once as "Sending…", then as sent; a refusal **keeps it in the thread with its reason, Retry and Discard** (Discard puts the words, and the file, back in the box). At most 4000 characters (near the limit the count replaces "Draft Saved"). A thread read from a company inbox writes **as the company** ("Replying as Acme FM", `asCompanyId`).
- **Composer:** a row of pills — the paperclip ("Photo or File", the phone's picker, refused by size (10 MB) and kind before upload, uploaded as a `message-attachment`, held in the box with its name and size), **RFQ** (opens "Share an ICR record" on the Requirements kind; only where a company takes part — see below), **Join** (said "Meet" until 14 Nov 2026; shown while a session is still to come, it opens the **Join sheet** below), **Location** (since 9 Nov 2026, key `share-location`; since 11 Dec 2026 it asks first: it finds where the phone is, then the **Send This Location?** sheet shows the coordinates, "Accurate to about 14 m" when the phone measured it, **Open in Maps** (the sheet stays open) and **Cancel** · **Send**. Only Send sends it, as a Google Maps link, `📍 My location: https://maps.google.com/?q=<lat>,<lng>` (the API has no place message, so a link anyone can open is the message), and it goes alone: the words, file and reply in the box stay for the person's own Send. Cancel, a tap outside, a swipe down or Back send nothing. It asks the location permission, sends the person to the phone's location settings when location services are off, and to ICR's app settings when the permission was refused for good; a fix not found within 20 s says so; a tap while it is still finding the place says "Finding your location…" again and asks the phone nothing), and a smiley (a sheet of 24 common emoji that inserts at the cursor); "Draft Saved" at the right while a draft is kept; then a slim grey input pill (36 dp for one line, growing to five; "Write a message..." in every thread) and the send arrow centred on its middle line (slate when empty, blue when there is something to send). No microphone: the API has no voice messages. **Drafts** (`DraftStore`, in memory for the session): the box's words are kept per conversation a second after typing stops and on leaving, restored on reopening, cleared on send.
- **A file in a thread** is a white card under the bubble: a deep-blue tile, the name, "680 KB • DOCX", **Preview** and a download glyph — both fetch the file **with the person's session** and hand it to the phone's share sheet (save it, or open it elsewhere); a photo is drawn from its private bytes.
- **The meeting card**, after the last message when the context has a consultation, a pairing's next session or a group session still to come (20 minutes assumed): a video tile, the title, the topic or kind, a panel "Tomorrow, 4:00 PM – 4:20 PM IST", **Add to Cal** (a Google Calendar link, as Events) and **Join Meeting** (the join link when the context carries one — it does not yet, see below — else the Join sheet).
- **The Join sheet** (`widgets/join_session_sheet.dart`, owner 14 Nov 2026: "Meet" landed on a page with no Join): the session's title and kind, when it runs, where the call stands ("The call is open. Join now." / "Opens at 3:45 PM, 15 minutes before it starts." / no link yet / held in person / ended), a full-width **Join** — pressable inside the app's join window (`core/util/join_window.dart`), greyed "Join from 3:45 PM" before it — then **Add to Calendar** and **View Mentorship / View Booking / View Group Session** (the record). The call's address is read from the record when the sheet opens (`MessagingLauncher.sessionJoin` = `readSessionJoin` in `mentorship_my/session_join_source.dart`: a booked 1:1's purchase — joinable once scheduled and paid —, else the pairing's next scheduled session, else the group session's days), by the same rules as that page's own Join. The design's "Google Meet Bridge • Encrypted ICR Room" line draws only with a join link.
- **Reply, copy, delete, report** (press and hold a message): Reply quotes it (a bar over the box, the quote in the thread; a tap on a quote scrolls to the original); Copy text; Delete your own (asks, withdraws it for everyone, the bubble reads "This message was deleted"; put back if refused); Report someone else's (a reason, an optional note; ICR reviews it).
- **Shared ICR records:** a line that is only a link to a job, requirement, company, product, mentor or event is drawn as a white hairline card read through the record's own public endpoint (title, owner, place, figure, date); a link in a sentence stays a link and gets its card too. A record the reader may not see says "This job isn't available to you" and leaks nothing. A tap opens the record **in the app** through `NotificationRouter` (the website when no screen takes it).
- **New messages arrive by polling** every 4 s while the screen is open (`GET …/messages?after=<newest id>`: only what is new, plus the "seen" marker), and the thread is read again when something arrives. Stopped in the background, caught up on return.
- **An empty thread** says who it is with and offers openers by who the reader is (a supplier: "Is this still open for quotes?"; the buying team: "Could you share your quote?"; a mentee or mentor: their next session): a tap puts it in the box.

### "New message" (the pencil)
Search a person or a supplier (two letters, `GET /messaging/recipients`), tap a person (their plain thread is reused when the two already share one: `POST /messaging/conversations`) or a supplier (its sales inbox answers: `POST /messaging/conversations/supplier`); the thread opens. A refusal ("no one answers this supplier's sales inbox yet") stays in the sheet in the API's words.

**Send in a private message** (a group's Share, and since 28 Dec 2026 a mentor's, an offering's and a group session's) opens this sheet; the thread it starts then opens with the shared words waiting in the box, unsent, under any draft already there (`sendInPrivateMessage`, `send_in_message.dart`; `test/mentorship_share_test.dart`).

## Constructors and calls the lead wires

```dart
// 1. Once, above the signed-in shell (also gives every bell its number and the notification router):
InboxHost(api: context.read<ApiClient>(), router: NotificationRouter(openers: {...}), child: AppShell(...))

// 2. Any screen's "Messages" entry (a drawer row, a Discover tile): the inbox.
MessagingLauncher.openInbox(context);                       // or inbox: <companyId>
// The Messages badge for that entry:
final unread = messagesUnread(context);                      // from UnreadCounts

// 3. A thread you already have the id of (a notification, a mentoring screen's conversationId):
MessagingLauncher.openConversation(context, conversationId, asCompanyId: ..., focusMessageId: ...);

// 4. Every "Message" button. Each opens the thread through the record's own endpoint, then pushes it.
//    All return Future<bool>; false = refused (the API's sentence is shown, nothing opens).
MessagingLauncher.withPerson(context, userId, message: ...);                  // a member (their profile, a forum author)
MessagingLauncher.withSupplier(context, vendorId: ..., rfqId: ...);           // "Send Message" on a supplier listing / a bidder, optionally about a requirement
MessagingLauncher.withSupplier(context, companyId: ...);                      // a supplier known only by its company: its sales inbox
MessagingLauncher.withCompany(context, companyId, topic: 'CAREERS');         // "Message" on a company page: SALES / CAREERS / PARTNERSHIP / GENERAL
MessagingLauncher.forJob(context, jobId);                                     // a job's hiring contact (the API picks the person)
MessagingLauncher.forMentorship(context, mentorshipId);                       // a pairing: Mentoring.forMentorship
MessagingLauncher.forPurchase(context, purchaseId);                           // a bought 1:1 or consultation
MessagingLauncher.forGroupSession(context, sessionId);                        // a group session's room (the person must hold a seat)
MessagingLauncher.forRfq(context, rfqId, supplierCompanyId: ...);             // a requirement's other side: a supplier opens its own, the buying team names the supplier (a bidder)
MessagingLauncher.forApplication(context, applicationId);                     // a recruiter's thread with an applicant

// 5. Attachments: nothing to do (the paperclip uses the phone's picker). To take it away: MessagingLauncher.attachmentPicker = null.
```

Every call takes the repository the app provided (`Provider<MessagingRepository>`), else the API with the signed-in session, and carries the app's `UnreadCounts` and `NotificationRouter` into the pushed route (a route pushed on the app navigator is outside the providers of the screen that pushed it; `NotificationScope` lays them back). The screens (`InboxScreen`, `ConversationScreen`) also take `repository:`, `clock:` and `poll:` for a test or a demo.

`mentoring_links.dart` (mentorship_my) already names `MessagingLauncher.openConversation`, `.forMentorship`, `.forPurchase` and `.forGroupSession` as the callbacks it wants; `JobsNavigation.onOpenConversation` takes `MessagingLauncher.openConversation` and the jobs "Message" button can call `MessagingLauncher.forJob` directly.

**The notification router opens conversations without any registration:** `/messaging?c=<id>&inbox=<company>&m=<message>` (kind `conversation`) opens the thread as that company, on that message; `/messaging?inbox=<company>` (kind `messaging`) opens that inbox. See `notifications.md` for the rest of the router and the bell.

## Controls and the tests that prove them

`W` widget test, `U` unit/mapping, `L` live (`test/live/messaging_live_test.dart`).

| Control | Proved by |
|---|---|
| Rows: name, kind, about line, last word, stamp, unread dot/count, pin/star, one-sentence semantics | W inbox "the rows", U context "the preview…", "how a conversation is named" |
| Filters All / Unread / Starred, kind chips, the unread count on the chip | W inbox "filters", L "pinned, starred and unread…", "a kind narrows…" |
| Search (people, companies, message text), debounce, clear, a hit opens its thread on the message | W inbox "search", W conversation "a message named by a search hit…", L "a name finds its thread…" |
| Pinned above the rest; kind/search keep them in the list | W inbox "the rows", "filters", U context "excluded-pinned flag", L "pinned…" |
| Star / pin by press and hold, refusal restores | W inbox "star and pin", L "star and pin on a thread" |
| Mark all as read, refusal restores, the badge follows | W inbox "mark all as read", L "Mark all as read…" |
| Pull to refresh, paging, polling (and background pause), failed poll silent | W inbox "states", "paging", "polling" |
| Company inboxes: switcher, views, topics, fallback, open as company | W inbox "the company inboxes", L "a seller answering for a company" |
| Open a thread: newest window, days, blocks, mine/theirs, quote, markRead, bell | W conversation "opening a conversation" |
| Header from the row before the thread loads; failure + Retry; can't open (403/404) | W conversation "opening a conversation" |
| History paging (take/before), auto page at the top, failed page, focus on an old message | W conversation "earlier messages", U controller "ensureLoaded", L "a thread pages back…" |
| Send, trimmed, Sending…, refusal keeps the words, Retry, Discard, 4000 limit, as a company | W conversation "sending", L "send, read, seen, reply, delete…", "an empty message…" |
| Reply, close the reply bar, jump to the quoted message, Copy, Delete (confirm/cancel/refusal), Report (reason, note, refusal), withdrawn has no menu | W conversation "a message's menu", L "a reply carries…", "a message is reported…" |
| "Seen" (1:1) and its move on a poll | W conversation "Seen", L "send, read, seen…", "an open thread catches up by polling" |
| Polling: new message arrives and is read, failure silent, background, leave stops | W conversation "new messages arrive by polling", L "an open thread catches up…" |
| Header tap (member/company), Star/Pin, company sorting (Done/Spam/Open/Assign/Unassign) | W conversation "the header", "a company inbox thread", L "Done, back to Open, Assign…" |
| A room: "1 person" / "N people", Members (N) from the header and ⋮ View Members (You, Host, then by name; a company opens its page; every row above the phone's navigation bar), none on a one-to-one, a course batch's group is a room under Mentorship and never reads as a company | W conversation "a room: how many are in it, and who", W inbox "a course batch's group is a room…", U context "a course batch's group is a room…", "how many people a room holds…", U api "a course batch's group is its own kind…" |
| Context strip, business events, openers, intro | U context (strip, openers, events), W conversation (empty thread) |
| Paperclip: hidden/shown, upload, bar, remove, send file alone, too big, wrong kind, upload refusal, offline, uploading state, cancel, Discard returns it | W files "the paperclip", L "a file: uploaded…", "a file the API would not take…" |
| A file in a thread: open with the session, failure, photo bytes, withdrawn | W files "a file in the thread", L "a file: …closed again when withdrawn" |
| The phone's picker: Photo / File sheet, source passed, over-limit never read, mime from the name | W files "the phone's picker" |
| Shared record cards (all kinds, in a sentence, blocked, offline, loading, other site, open in the app) | W files "shared records", L "each of the six kinds…", "a record shared in a message…" |
| "Share an ICR record": kinds, search, pick → link in the box, retry | W files "Share an ICR record", L "a search narrows a kind…" |
| Location: a tap asks first; Cancel, a tap outside, a swipe down and Back send nothing; Open in Maps; Send sends the link alone (the words, file and reply stay); a tap while finding, and no notice left behind the sheet; services off, refused, asked, timeout; the sheet at 320 to 780 dp and 200% text; no accuracy line when none was measured | W location (every group) |
| Every entry point (user, supplier by listing/company/about a requirement, company, job, pairing, purchase, room, requirement, applicant) | W launcher "each Message button…", U api "starting a thread", L "starting a thread reuses the seeded ones" |
| Refusal shown, nothing opens, busy guard, left screen | W launcher "when the API refuses…", L "what the API refuses…" |
| "New message": two letters, people and suppliers, open, refusal, none, retry, from the inbox pencil | W launcher "New message", L "who New message can reach" |
| A pushed route keeps the counts, router and repository | W launcher "a pushed screen still reaches…" |
| Notification router: conversation (side, message), inbox, personal | W launcher "a notification that names a conversation…" |
| Every parser, every request body | U `messaging_api_test.dart`, L (the whole file) |
| The Messages badge = the API's number | L "the app-wide badge…", W notifications `UnreadCounts` tests |

## Seed (`tool/seed/inbox.ts`, idempotent and removable)

Run from `E:\ICR\irc-portal\backend` (Git Bash): `NODE_PATH=E:/ICR/irc-portal/node_modules npx ts-node --transpile-only E:/ICR/icr-mobile/tool/seed/inbox.ts [--remove]`. It needs `learning-jobs`, `events-councils` and `home` first (it reads Sarah, David, Global Infra, the design jobs and events). Add it to `run.ps1` after `home` (remove it first, before `home`).

Bharat Buyer gets **nine notifications** (four unread: a grouped "3 messages", an application moving stage, a company's message with its logo, a forum reply; read ones: an event reminder, a booked 1:1, a plan renewal, a referral reward, a support reply) and these threads: **sarah** (direct; a reply, a shared job link, two waiting), **company** (Global Infra's careers inbox: written as the company, one waiting), **david** (pinned and starred; a PDF, a withdrawn message, "Seen"), **rfq** (a requirement with its supplier, a seller's reply waiting), **enquiry** (a sales enquiry to the supplier), **friend** (a plain thread with the Inbox Persona), **room** (the group session he holds a seat at, when it has no thread yet) and, only when the pairing has none, **mentoring** (his pairing with Anand). Beside them: the two threads other screens' live runs made (a job's hiring contact, the e2e vendor).

**The Inbox Persona** `inbox.friend@inbox-seed.icr.test` / `Inbox@12345` (Anita Rao, a PROFESSIONAL nobody else uses) is who the live tests write as. Two threads **Bharat is not in** carry every write, so a live run never moves his inbox: **duo** (Anita and the supplier's seller, Vikram Vendor: send, read, reply, "seen", withdraw, files, report, mark all read) and **sandbox** (her enquiry to the supplier's inbox: the seller answers as the company, and the supplier's people get its bell rows). The only thing a run does to Bharat's own threads is star and pin the **friend** thread and put them back. Marker: ids `inbox-seed-…`, the persona's email domain, `/uploads/inbox-seed-site-checklist.pdf`. `--remove` deletes all of it (the persona's audit rows, the bell rows live runs left) and sets the pairing's and the session's thread back to none.

## Handoffs kept

None by choice. A record a message links to opens through the router: where no screen of the app has registered for its kind yet, the website's page opens (`NotificationRouter`'s fallback), so a card is never a dead tap.

## Not done, and why

- **The meeting card's join link and end time.** `ConversationContext` carries a consultation's `scheduledAt`, a pairing's `nextSessionAt` and a room's `nextAt`, no join URL and no end: the card assumes 20 minutes and Join opens the record. A `joinUrl`/`endsAt` on the context would finish it.
- **"18 mutuals"** on the contact card and **presence dots** on the rows: nothing in the API says either. `ChatPerson.online` exists for the demo and is null from the API.
- **A verified check on a row** (`Conversation.verified`) is set by the demo from its context; the list endpoint sends no such flag, so a real inbox shows none until it does.

- **No socket.** The website pushes `message:new`, `typing`, `message:deleted`, `conversation:read`, `conversation:changed` and `notifications:changed` over socket.io (`/api/socket.io`, handshake `auth.token`). `socket_io_client` is not in `pubspec.yaml` (the lead's), so the app **polls** (the open thread every 4 s, the list every 30 s, the bell every 60 s), and there is **no "typing" indicator** (it exists only as a socket event). Adding the package and connecting `UnreadCounts`, `InboxController` and `ConversationController` to those events replaces the timers without touching a screen.
- **A person who answers for two sides of one requirement** (buyer and supplier) and must choose which they write as (`replyAsOptions`): the thread opens as the first inbox they handle. Rare; not built.
- **Saving a received file** goes through the phone's share sheet ("Save to files", "Open in…"), not a download folder.
- **A message between two people writes no bell row** (a portal bug, `docs/backend-requests/messaging.md` item 1): the Messages badge is right, the Notifications list shows nothing for it until that fix.

## 7 Nov 2026

No **RFQ** pill in a mentoring, consultation or group-session thread (`_sharesRecords`); owner: a mentee "should not have that option". **Since 14 Nov 2026 RFQ shows only where a company takes part**: a requirement, bid or enquiry thread, or one with a company party (`Conversation.parties`). A chat between members — one to one, or a group of members only — has none, even when the API calls it `COMPANY` (the other person belongs to a company) or `BATCH` (owner: "Individual members, RFQ button should not be there … if the group consists of company then RFQ is okay").

## 9 Nov 2026

**Location sharing** (owner: "location sharing in the messages, enable location services"): the composer's **Location** pill (`Composer.onShareLocation`, `ConversationScreen._shareLocation`, `geolocator`) sends the phone's position as a Google Maps link in an ordinary message, since the API has no place message and the website shows links. Location services off → "Turn on location services to share where you are." and the phone's location settings open; permission refused for good → the app's own settings page; otherwise the permission is asked, "Finding your location…" shows, and the link is sent (since 11 Dec 2026 only once the person says so in the sheet: see that day). `ACCESS_COARSE_LOCATION` / `ACCESS_FINE_LOCATION` were added to the manifest. With RFQ, Join and Location all offered, the control row no longer fits a 360 dp phone, so the controls (paperclip, pills, smiley) now sit in a sideways-scrolling row with "Draft Saved" / the counter fixed at the right (`messaging_conversation_test` "…draws whole at 360 dp").

## 13 Nov 2026: copy refined to the client's standard

Wording only (the client's 13 Nov marked-up manual: Title Case for names, sentences with a full stop, plain verbs, no
dash inside a sentence, "Unable to …" for a failure). Keys, layout and behaviour are unchanged. The designs' own words
stay: Focused, Vendor RFQs, Starred, Direct, "Search messages, contacts, RFQs...", "Write a message..." (14 Nov 2026; it read "Write a message or attach RFP..."),
Draft Saved, Add to Cal, Join Meeting, "• Encrypted ICR Room".

| Where | Old | New |
|---|---|---|
| Inbox, thread menu, sheets (36 strings, case only) | Remove star · Star conversation · Pin to top · Unpin from top · Mark all as read · My messages · All messages · All topics · New message · Mark done · Mark as spam · Move back to open · Assign to me · Copy text · Delete message · Report message · Delete this message? · Report this message · Load earlier messages · Back to messages · Share an ICR record · View reply · View bid · Open mentorship · Open consultation · Group session · Mentoring session · Sales & quotes · Requirements & buying · tooltips Inbox options, Attach a file, Add an emoji | Remove Star · Star Conversation · Pin to Top · Unpin from Top · Mark All as Read · My Messages · All Messages · All Topics · New Message · Mark Done · Mark as Spam · Move Back to Open · Assign to Me · Copy Text · Delete Message · Report Message · Delete This Message? · Report This Message · Load Earlier Messages · Back to Messages · Share an ICR Record · View Reply · View Bid · Open Mentorship · Open Consultation · Group Session · Mentoring Session · Sales & Quotes · Requirements & Buying · Inbox Options, Attach a File, Add an Emoji |
| Every failed read | Retry | Try Again |
| Inbox, failed | Your messages could not be loaded. | Unable to Load Messages |
| Inbox, after Mark All as Read | All marked as read | All messages marked as read. |
| Inbox, nothing at all | No messages yet / "Message a person, a supplier or a company from their page, or tap the pencil to start one." | No Messages Yet / "Message a person, supplier or company from their page, or start a new message." |
| Inbox, Unread with nothing waiting (and a company inbox's Unread) | You're all caught up | No Unread Messages |
| Inbox, Starred empty | Nothing starred | No Starred Conversations |
| Inbox, a kind with nothing | Nothing here | No Conversations |
| Inbox, search with no match | No matches | No Matches Found |
| Inbox, more to load | Show more conversations | View More |
| Company inbox, empty views | Nothing waiting in this inbox · Nothing assigned to you · Nothing marked done yet · No spam | No Conversations Waiting in This Inbox · No Conversations Assigned to You · No Conversations Marked Done Yet · No Spam |
| Thread that cannot be opened or read | You can't open this conversation · Unable to load this conversation. | Unable to Open This Conversation · Unable to Load This Conversation |
| Thread, empty, plain | No messages yet — say hello. | No messages yet. Say hello. |
| Thread, the starter chips' heading | Start with | Suggested Messages |
| Thread, a withdrawn message | This message was deleted | This message was deleted. |
| Thread, after Copy Text | Copied | Copied. |
| Thread, the delete question's line | It is removed for everyone in the conversation. | It will be removed for everyone in the conversation. |
| Thread, after a report | Thanks. ICR will review this message. | Thank you. ICR will review this message. |
| Report sheet, the note's hint | Add a note (optional) | Add a note (Optional) |
| Location | Couldn't get your location. Try again outdoors or with Wi-Fi on. | Unable to get your location. Try again outdoors or with Wi-Fi on. |
| A file | The file couldn't be opened. … · The file couldn't be uploaded. … · That kind of file can't be sent. Send a photo, a PDF or an Office document. | Unable to open the file. … · Unable to upload the file. … · This file type cannot be sent. Send a photo, a PDF or an Office document. |
| Attach sheet | Pick an image from your gallery · A PDF, an Office document, a text file or a zip | Select an image from your gallery. · Select a PDF, Office document, text file or ZIP file. |
| New Message sheet | Search a person or a supplier · Couldn't search. · Type at least two letters of a name or a company. · No one found | Search for a person or supplier · Unable to Search · Enter at least two letters of a name or company. · No One Found (and the prompt reads Who Would You Like to Message?) |
| Share an ICR Record sheet | Couldn't load these. · Nothing found · Try another word, or another kind of record. · A product in Supplier Mart (and the five other hints, now ending in a full stop) | Unable to Load Records · No Results Found · Try another word or another record type. · A product in the Marketplace. |
| A shared record's card | Couldn't load this job. | Unable to load this job. |

Left as they were, on purpose: the report reasons ("Spam or unwanted promotion"…, the API's own list), the row previews
("No messages yet", "Message deleted", "You: …"), the event lines across a thread ("Mentorship started", "Bid submitted"),
the strip's facts ("Closes 12 Nov", "They replied"), and the composer pills' spoken hints. The search box's tooltip reads **Clear Search**.

An empty, locked or failed state's **title is a heading** (Title Case, no full stop) and the line under it a sentence;
a snackbar or a line inside a card stays a sentence ("All messages marked as read.", "Unable to load this job.").

## 11 Dec 2026: testers' reports B9 and B10

**B9. One tap on Location posted the location.** It went at once, with no question, and it took the file and the
reply waiting in the box with it. Now the pill finds the place first, then asks in the **Send This Location?** sheet
(`widgets/share_location_sheet.dart`): the coordinates, how close the fix is ("Accurate to about 14 m"),
**Open in Maps**, then **Cancel** and **Send**. Only Send sends it. The location goes alone
(`ConversationController.send(text, alone: true)`), so what was in the box waits for the person's own Send. The
accuracy line shows only when the phone measured one: Android may send none, and iOS sends a negative figure for none.
A tap while the phone is still looking says "Finding your location…" again and asks the phone nothing. The notice
goes when the sheet opens, and so does one still waiting its turn. The sheet scrolls only when it must (a phone on
its side with large text), so a swipe down still closes it. Keys: `location-sheet`, `location-point`,
`location-accuracy`, `location-map`, `location-cancel`, `location-send`.

**B10. A group chat read "1 people", and nothing showed who was in it.** A room's line now says "1 person" or
"N people", as the website's header does. A tap on a room's card, or ⋮ then **View Members**, opens **Members (N)**
(`widgets/members_sheet.dart`): You first, then the host, then everyone by name, then any company taking part as a
company. The host comes from the context's group session (`ContextGroupSession.hostId`). Keys: `thread-menu-members`,
`members-list`, `member-<id>`, `member-company-<id>`. The app did not know a course batch's group (`BATCH`), so it read
as a plain thread. It is now its own kind, "Batch Group": a room however few have joined, counted under Mentorship as
the API's filter counts it. The API names a counterpart company on a batch's group whose other people all work for one
(its full context leaves a batch out of `personal`, `conversation-context.service.ts:343`). So a room never shows a
company's industry and city line or its verified tick. Members (N) keeps every row above the phone's navigation
bar (Android 15 and later draw the app behind it).

**Chosen for the owner** (the recommended answers, cheap to change): the sheet is titled "Members (N)", with "1 person"
or "N people" in the header; View Members sits in the ⋮ menu as well as on the header; a location sent while a reply is
set goes alone, and the reply stays in the box.

**Not built:** a map picture or a place name in the location sheet (a picture sends the point to Google before Send,
and a place name needs geocoding; Open in Maps shows the place); role words in the members sheet beyond You and Host
(the thread's read names each person by photo and name only; Trainer, Institute Admin or Candidate would come from
`GET /learning/batches/:batchId/group`); any change to Discard, which still puts a location that failed to send back
in an empty box as its link, as for any message.
