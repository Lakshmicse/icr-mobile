# Backend requests: member groups (the Groups feature, GROUPS.md decision 77)

**Nothing here blocks the app.** Every group screen runs on what the portal's groups API serves today
(`docs/groups/api_contract.md`), on dev and on the local API alike; nothing in the portal was changed for this feature
(owner's rule: the portal changes for the app only for payments and forum API needs). Three things the app works
around, each additive, for the lead to take to the portal when they want them:

## 1. The welcome note, and who wrote it, for an ACTIVE member

**Today.** `GroupDto.welcomeNote` is sent only to readers who may manage the group (`GroupPresenter.page`,
`backend/src/modules/groups/services/group-presenter.ts:91`; API §2.2). A new member receives the note only as the body
of the `group_welcome` notification (API §11.2), which has no actor: ICR does not keep who wrote the note.

**What the app does.** After a join that admits, and once per group on the device for a member who opens a group with no
note kept, it reads the first page of the member's notifications (`GET /notifications?page=1&limit=20`) and takes the
newest `group_welcome` row whose link is `/groups/<slug>` (GROUPS.md decision 39). The note is kept on the phone, so
another phone of the same member, a member whose Community notifications are off (no row is written), and a note
changed after the member joined all miss it. The "Welcome to the group" card and screen show the group (its logo and
name) where LinkedIn shows the admin who wrote it.

**The request.** Send `welcomeNote` (and `welcomeNoteSince`, when the member joined) in `GroupDto` to a reader whose
`viewer.status` is ACTIVE, not only to those who manage; optionally store who last saved the note
(`MemberGroup.welcomeNoteById`) and send that person as `welcomeNoteBy: GroupPersonDto | null`. The app would then read
the note from the page and drop the notification read.

## 2. Reporting a group

**Today.** No route reports a group: `POST /forum/reports` takes a `threadId` or a `replyId` only
(`ForumReport` targets a thread or a reply; GAPS §4 row 22).

**What the app does.** It leaves LinkedIn's "Report this group" out of every sheet (GROUPS.md decision 10); a member can
still report any post in a group.

**The request.** `POST /groups/:slug/reports { reason, note? }` (or a `groupId` target on `POST /forum/reports`), into
the same moderation queue, with the forum's `ReportReason` values. The app would add "Report this group" to the more
sheets of an outsider and a member.

## 3. Groups on a member's public profile

**Today.** `GET /members/:id` carries no groups, so a member's profile cannot show the groups they belong to
(GROUPS.md decision 21; GAPS §5 Q25).

**What the app does.** Nothing: no profile shows groups.

**The request.** A `groups: GroupCardDto[]` (public groups, and listed private ones, where the member is ACTIVE; never an
unlisted group to someone outside it) on the public member DTO, or a route `GET /members/:id/groups`. The app would draw
them as LinkedIn's profile "Groups" section.

## Behaviours the app follows as they are (no request)

- Group owners and managers cannot remove a member's post once it is up (no route; API §5.5): the app offers no such
  action (GROUPS.md decision 20).
- The bell is on or off (`postNotices`): the app offers "All" and "Off", never LinkedIn's "Most relevant" (decision 9).
- `viewer.canInvite` is false for a Super Admin who is not a member although the invite routes accept staff: the app
  follows `viewer.canInvite` (decision 26).
- `PATCH /groups/:slug` answers 500 to `null` for `name`, `postApproval` and `memberInvites` (API §9.2): the app never
  sends `null` (it sends only what changed, and `''` to remove a picture, rules, a location or the welcome note).
