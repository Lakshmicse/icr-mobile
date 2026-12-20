# Learning: My Course and My Calendar

Two pages the app did not have until 11 Dec 2026 (flow gaps LEARN-2 and LEARN-8), built from the website:

- **My Course**, the learner's own page for a course they hold a confirmed place on: the website's
  `/learning/courses/<code>[?tab=syllabus|assignments|schedule]` (`CourseWorkspacePage.tsx`,
  `CourseAssignmentsPanel.tsx`, `CourseSchedulePanel.tsx`).
- **My Calendar**, every class of every course the member is enrolled on: the website's `/learning/calendar`
  (`LearningCalendar.tsx`, `EventRow`).

Before this, a tile on My Courses opened the course sheet (the catalogue's brochure) even for a course the member was
already taking, and nothing in the app showed a course's modules, assignments or classes.

All of it is in `lib/features/learning_workspace/`. The folder imports nothing from `learning_exam/`, `mentorship_my/`
or `mentor_desk/`. From `learning_player/` it takes only the course file viewer (`ResourceViewerScreen`) with its file
rules and words, for a handout or a handed-in file (`workspace_files.dart`); from `learning/` it reads `Course`,
`EnrolmentStatus`, `showCourseSheet`, `titleCase`, `NotifySafely` and the delivery-mode words
(`delivery_mode_words.dart`).

| File | What it holds |
| --- | --- |
| `workspace_models.dart` | The workspace, modules, lessons, handouts, assignments and hand-ins, classes and marks, calendar events, the two refusals. |
| `workspace_rules.dart` | Every rule as a pure function: which page a held course opens, progress, the finished line, assignment chips and actions, hand-in and file checks, the join window, the next class, the meeting link, In Person / Virtual, the month grid and its span, Upcoming or all, day groups. |
| `workspace_format.dart` | "10:00 AM", "Mon 1 Dec", "Monday 1 December", "1 Dec 2026, 5:00 PM", "3 of 8 done" and the other counts. |
| `class_calendar_links.dart` | The Google and Outlook addresses and the `.ics` file (the website's `ics.ts`), and the device seam that opens or saves them. |
| `workspace_repository.dart`, `api_workspace_repository.dart`, `demo_workspace_repository.dart` | The reads and writes below; the demo has one course, `CFM-101`. |
| `workspace_controller.dart` | My Course: the workspace, the Assignments and Schedule read the first time their tab opens, the tick. |
| `course_workspace_screen.dart` | `CourseWorkspaceScreen`, `openCourseWorkspace(context, code, {tab})`, `openLearnerCourse(context, course)`. |
| `syllabus_tab.dart`, `assignments_tab.dart`, `hand_in_sheet.dart`, `schedule_tab.dart` | The three tabs and the Hand In sheet. |
| `add_to_calendar_sheet.dart` | The Add to Calendar sheet both pages use. |
| `calendar_controller.dart`, `class_month_grid.dart`, `class_agenda_row.dart`, `learning_calendar_screen.dart` | My Calendar. |
| `workspace_kit.dart`, `workspace_files.dart` | The pages' type styles, tabs, pills, buttons and states; opening a handout or a handed-in file. |

## API

| Call | Used for |
| --- | --- |
| `GET /learning/me/courses/:codeOrId` | The page. A 403 with `code: COURSE_NOT_ENROLLED` (no place) carries `coursePath`; a 403 without it is a place still waiting ("Your place on this course is not confirmed yet. You can open the material once it is."). |
| `PUT /learning/me/courses/:codeOrId/modules/:moduleId { done }` | A module's tick. Answers `{ modulesTotal, modulesDone, completed }`. Refuses a module that has lessons. |
| `GET /learning/me/courses/:codeOrId/assignments` | The Assignments tab. |
| `POST /uploads?purpose=learning-assignment` | A file for a hand-in, uploaded as soon as it is picked. PDF, PNG, JPEG or WebP, up to 10 MB. |
| `PUT /learning/me/courses/:codeOrId/assignments/:id { text?, uploadId?, fileName?, fileSize? }` | Hand In. `uploadId` is the stored file's name, as the website sends it. |
| `GET /uploads/<file>` | A handout or a handed-in file, read with the member's session. A PDF or a picture opens in the course file viewer (`ResourceViewerScreen`, the lesson player's: **Download** and **Close**, no Share, no name over the pages); any other file is saved where the member chooses. A file is saved under the handed-in file's own name or the handout's title, with the stored file's extension (the website's `downloadName`). |
| `GET /learning/me/courses/:codeOrId/attendance` | The Schedule tab: the classes, the member's mark on each, the attendance figure. |
| `GET /learning/me/classes?from&to` | My Calendar: the six weeks the month grid shows (at most 62 days), as UTC times. |

Nothing here pays or enrols. No new endpoint was needed.

## My Course

`TitleBar` "My Course", then:

1. The course title, a progress bar and "3 of 8 done" (modules). Once every module is done, a green line: "Course
   finished. Your certificate is ready." with **View Certificate** (`/learning/courses/<code>/certificate`), or "Course
   finished. 4 CPD credits were added to your record.", or "Course finished.".
2. Tabs **Syllabus · Assignments · Schedule**. A link's `?tab=` picks one (`attendance` reads as Schedule, as on the
   website). Assignments and Schedule are read the first time they open; pull to refresh reads everything again.
3. **Syllabus**: "Course Handouts" (each a link that opens the file or the address), then each module: a tick at the
   left, "1. Title", "90 min" and "Done" pills, the summary, the topics (one pill each, cut short with "…" when wider
   than the phone, as the website's chip is), its handouts. A tick moves the count at once
   and is put back, with the API's sentence, if the API refuses it. A module with lessons has no tick ("This module is
   finished by watching its lessons.") and lists its lessons, each opening the player
   (`/learning/courses/<code>/learn/<lesson>`); a locked lesson is named but not linked. A course with no modules shows
   "No Syllabus Yet".
4. **Assignments**: each with a chip ("8/10" graded, "Sent Back", "Handed In", "Overdue", "Not Handed In"), "Due 4 Dec
   2026, 5:00 PM · Out of 10", the brief, the feedback ("Feedback", or "Sent Back" with "Please have another go."),
   "Handed in 30 Nov 2026, 10:00 AM (attempt 2)", the handed-in file, the answer, and **Hand In**, **Hand In Again** or
   **Change My Answer** (none once graded).
5. **Hand In** sheet: "My Answer" (plain text, several lines, sent as paragraphs), **Attach a File** (then **Replace
   File**, the file as a removable chip), Cancel and Hand In. Nothing to send says "Write an answer or attach a file.";
   a wrong file says "Choose a PDF or a picture (PNG, JPEG or WebP)." or "The file must be 10 MB or smaller. Choose a
   smaller one."; an API refusal reads "Unable to hand in. {sentence}". **Change My Answer** and **Hand In Again**
   open with the stored answer and file, and send that file again unless it was removed or replaced (the API keeps
   only what a hand-in sends). Cancel closes the sheet, as on the website. Back or a tap on the dimmed page closes it
   only when nothing was changed; otherwise it asks "Discard Your Changes?" ("Your answer has not been handed in.",
   **Keep Editing**, **Discard**). While a file uploads or the work is being sent, neither closes it, and it is
   never dragged away.
6. **Schedule**: once a class has been held, "75%" with "Attendance So Far" and "3 of 4 sessions held"; then "Class
   Schedule" with "Next: Day 3, Tuesday 1 December" (or "All 8 classes held"), and each class: a "Day 3" pill (filled
   while its room is open), the title, the time, the venue or "On ICR Meet", the mark (Present, Late, Absent, Excused,
   "Not Marked" once the register is taken, "Register Pending" for a past class), Add to Calendar and **Join Class**.
   Join Class is pressable from 15 minutes before the start to 30 minutes after the end (the app's one join rule,
   `core/util/join_window.dart`); earlier it reads "Join Class from 9:45 AM", greyed; after it, nothing. A past class
   with no mark is dimmed. With no classes: "No Timetable Yet".

What happens instead of the page:

- **No place** (`COURSE_NOT_ENROLLED`): the page closes and the course's own page opens in its place (the API's
  `coursePath`, else `/learning/professional-development/<code>`), as the website's `router.replace`.
- **Place still waiting**: "Place Not Confirmed Yet" with the API's sentence and **My Courses**.
- **My Courses** (in these three states) is the website's link to `/learning/courses`: the page closes and My Courses
  opens. When My Courses opened the page (`openLearnerCourse`), it only closes the page.
- **A recorded course**: the page closes and the player opens on the lesson the member left off at, else the first
  lesson; with no lessons, "No Lessons Yet".
- **A failed read**: "Unable to Open Course", "We could not open this course." (or the connection sentence), **Try
  Again** and **My Courses**.

`openLearnerCourse(context, course)` is the website's `learnerCourseHref`: a CONFIRMED or COMPLETED place opens My
Course, anything else the course sheet. It answers true when a module was ticked, so My Courses can read its places
again. Another caller (the hub's cards, the timeline) passes `fromMyCourses: false`.

A bare 403 (no `COURSE_NOT_ENROLLED` code) reads as a place still waiting. The website also covers an API from before
that code by reading the member's places (`holdsPlaceOn`); the app does not need to, since dev.icr.org.in and
icr.org.in have run an API with the code since the 4 Dec 2026 deploy (`2c850bd4`).

## My Calendar

`TitleBar` "My Calendar", then "Every class of every course you are enrolled on. Join from here when a class is about
to start.", the month bar (‹ December 2026 ›, **Today**), the month as a Monday-first grid of six weeks with a dot per
class (at most four), tabs **In Person (2) · Virtual (3)** (a hybrid class counts in both), and under them "Upcoming in
December" (the month's classes not yet over) or, for a month with none left, "Classes in December" (all of them), with
"2 classes", the days as headings ("Tue 1 Dec · Today"), and a row per class: "Day 3 · Facility Basics", "10:00 AM –
1:00 PM · Fire drills", the venue for one with no link, how it meets ("Virtual — Live Online", "In Person", "Hybrid"),
**Join** only while the room is open, and Add to Calendar. The course line opens My Course on its Schedule.

The page opens on the tab holding the month's next class; a tab the member picks stays picked. Each month's six weeks
are read once (going back to a month already seen asks nothing). A failed read: "Unable to Load Classes" with **Try
Again**; an empty tab: "No Virtual Classes in December" and "Classes appear here once you are enrolled on a cohort and
your institute has set its timetable.".

## Add to Calendar

A sheet "Add to Calendar" with the website's four choices. On My Course: Google Calendar, Outlook / Teams (Work),
Outlook.com (Personal), Download .ics File. On My Calendar: Google Calendar, Outlook / Teams (Work or School),
Outlook.com (Personal), Download .ics (Apple and Others). Google and Outlook open their own add-event page; the `.ics`
is saved through the phone's Save as (`icr-class-<id>.ics`). If a calendar cannot be opened: "Unable to open your
calendar. Try again.".

## Words: website → app

| Website | App | Why |
| --- | --- | --- |
| My course (page title) | My Course | Title Case |
| My Enrolments | My Courses | The app's existing name for the page (owner choice, below) |
| Course finished — 4 CPD credits added to your record. | Course finished. 4 CPD credits were added to your record. | No dashes in sentences |
| Sent back — have another go | Sent Back, and "Please have another go." in the callout | Chip in Title Case; sentence apart |
| tick off | mark done | Plain English |
| Your answer | My Answer | "My" for "Your" in labels |
| Your file | My File | Same |
| Virtual — live online (how a class meets) | Virtual — Live Online (My Calendar's chip) | Chip in Title Case |
| Hand in, Hand in again, Change answer, Join class, Add to calendar | Hand In, Hand In Again, Change My Answer, Join Class, Add to Calendar | Title Case on buttons |

## Where the app departs from the website

- No dashboard sidebar or hero around My Course: on the phone the Learning hub is that sidebar.
- The answer is plain text (several lines, sent as paragraphs), not the website's rich-text editor. An earlier
  rich-text answer is shown as text when changed.
- Join Class shows its opening time while it is early ("Join Class from 9:45 AM"), as the app's mentoring sessions do;
  My Calendar's Join shows only while open, as on the website.
- Add to Calendar is a sheet, not a drop-down menu.
- The file picker offers PDF and pictures only, which is what the API's `learning-assignment` upload takes; the
  website's picker also offers Word, Excel and zip files, which the API then refuses.
- A handed-in file opens in the course file viewer, with **Download**; the website saves it at once. A hand-in is
  always a PDF or a picture, which the viewer shows.

## Wiring (the lead's)

- `/learning/courses/<code>[?tab=]` links and the `learning.workspace` notification open `openCourseWorkspace`.
- `/learning/calendar` and a **My Calendar** row after My Courses in the Learning workspace open
  `LearningCalendarScreen`.
- My Courses' tiles open `openLearnerCourse` once `LearningScreen` takes an `onOpenCourse`.
- Progress on My Courses' tiles ("3 of 8", "5 of 12 lessons") needs the enrolment counts on the app's `MyEnrolment`.

## Owner choices built (recommended answers)

1. My Calendar is a row after My Courses in the Learning workspace.
2. The page keeps the app's name "My Courses", not the website's "My Enrolments".
3. The answer is plain text, sent as paragraphs.
4. Add to Calendar offers the website's four choices.
5. No Share on a handout or a handed-in file, Download only, as on the website, which shares no course file (the
   lesson player's owner question 6, extended to My Course on 18 Dec 2026).
6. No name over a handout's or a handed-in file's pages: the website draws the reader's name only on a lesson's
   resources and notes.
7. My Calendar's mode chip reads the website's words in Title Case ("Virtual — Live Online"), replacing the app's own
   "Virtual (Live Online)".

## Tests

`test/learning_workspace_rules_test.dart` (every rule and format, the calendar links), `test/learning_workspace_api_test.dart`
(each call, the two refusals, the upload and hand-in bodies, the calendar span), `test/learning_workspace_screen_test.dart`
(My Course: header, tick and refusal, finished line, lessons, handouts and handed-in files in the course file viewer
with no Share or saved, hand-offs and states, a 63-character topic at
360 dp, My Courses from a link and from My Courses, assignments and the Hand In sheet with a stored answer and file and
its leave guard, schedule, join window, Add to Calendar, a confirmed place opened through `openLearnerCourse`), `test/learning_workspace_calendar_test.dart` (span, paging and reuse, tab
counts and pick, past month, grid day, errors, empty, Add to Calendar, opening the course).
`test/learning_delivery_mode_words_test.dart` holds the course pages, the partner console and My Calendar's chip to the
one delivery-mode map.
