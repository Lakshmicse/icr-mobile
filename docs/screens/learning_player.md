# Lesson player (recorded courses)

A recorded course is a course whose lessons are videos, notes (a PDF) and quizzes, watched in the learner's own time. The website's player (`frontend/src/components/learning/player/*`, route `/learning/courses/<code>/learn/<lessonId>`) is the reference: this page is its phone layout, with the website's elements in the website's order and its words, under the app's rules (Title Case on buttons, tabs, headings and chips; "My" in place of "Your" in a label; hairlines, not boxes; all white).

Everything is in `lib/features/learning_player/`; how a member reaches it is in "Wiring".

## Screens

- **`LessonPlayerScreen({code, lessonId, onBack, repository?, device, pdf, reviewsBuilder?, workspace?, open})`**: the player. Top to bottom:
  1. `TitleBar` with the bell; its middle is the course title on one line, which opens the course page (`/learning/professional-development/<code>`).
  2. The stage, chosen by the lesson's kind: a video, notes, a quiz, a lock notice, or "We could not open this lesson." with Try Again. While the lesson loads, a grey 16:9 block.
  3. **Course Content**: one row ("{done} of {total} lessons done", "{percent}%", a 4 dp bar, green at 100%) that opens the sections. A section is "Section {n}: {title}" with "{done} of {total} done · {length}", open by default when the course has three sections or fewer or it holds the current lesson. The list is drawn afresh for each lesson (closed, the new lesson's section open, its row brought into view when the list is opened), as the website draws each lesson's page afresh. A lesson row has its mark (green tick when done, padlock when closed, filled play on the current one, a notes, quiz or video icon otherwise), its title and "{Video|Notes|Quiz} · {4:10 | 5 questions}". The current row is tinted. A closed row says why in a snackbar ("Finish the lesson before this one to open it." and the four others). A row with resources has a **Resources** button, which opens a sheet of them. The last row is the certificate (only when the course gives one): **View Certificate**, or a padlock and "{done}/{total} lessons".
  4. **You Have Finished This Course** (once the course is finished): "Course finished. Your certificate is ready." with **View Certificate**, or "Course finished. {n} CPD credits were added to your record.", and **Leave a Review**, which opens the Reviews tab and scrolls to it.
  5. Where in the course ("Section 1: Getting Started · Lesson 2 of 5"), the lesson's title, and its chips: **Notes**, **Quiz · 5 Questions**, or the video's length (4:10); **Free Preview**; **Completed** in green.
  6. **Previous** and **Next Lesson**, each half the width. Next is disabled while the next lesson is closed, with the reason under it (a phone has no tooltip). A course watched in order opens the next lesson the moment this one is done.
  7. Tabs: **Overview** (the summary, or "This lesson has no description."; **Chapters** rows that move the video), **Transcript** (only for a lesson with captions: each line "m:ss text", a tap moves the video), **Resources** / **Resources (3)** (or "This lesson has no resources."), **Reviews** (the course's reviews, or "No reviews yet. Finish the course and be the first to write one."; with a finished course, **Write a Review** opens the course page until P21's review block is handed in as `reviewsBuilder`).

  Opening another lesson (Previous, Next, a row, Up Next, the lock notice's button) switches the lesson **in place** on the same screen, so Back still leaves the player to where it was opened from. The beats of the lesson left are sent at once.

- **The video stage** (`widgets/lesson_video.dart`, `LessonVideo`): never starts by itself; opens paused where the learner stopped (from the start within 3 s of the end), with a big play mark. Controls: **Play** / **Pause** / **Play Again**, **Back 10 Seconds**, **Forward 10 Seconds** (also a double tap on either half), a seek bar with chapter ticks and "m:ss / m:ss", **Playback Speed** (Normal, 0.75x to 2x), **Captions** (Off or each track; the caption is drawn over the picture), **Chapters**, **Full Screen**. The controls hide 3 s after a tap while playing and stay while paused, loading or failed. Nothing is counted while a player loads (it reports 0:00 until it has been moved to where it starts), so leaving or the app going away then saves no false place, and a reload starts at the playhead. The learner's name and email move about over the picture every 20 s (none on a preview). Speed and captions are kept for the rest of the app session. A pass is renewed a minute before it runs out (the same address with the same cookies keeps the player; a new address or new cookies load again at the playhead, because the app's player sends its cookies itself) and once when the player fails; after that: "Your viewing session has ended. Try again to carry on from where you stopped.", "This video could not be played." or "This video could not be played on this phone." (a format the phone cannot decode, no Try Again).
- **Full screen** (`widgets/fullscreen_video.dart`): a black page with the same player turned sideways, the system bars hidden; leaving puts the phone back upright and the bars back. The page's stage shows the poster meanwhile. A video that ends in full screen leaves it, so Up Next is seen on the page; a player taken away while in full screen takes the page with it.
- **Up Next** (`widgets/next_lesson_overlay.dart`): over the finished picture when there is a next lesson that is open: "Up Next", its title, "Starts in 5 seconds" counting down, **Play Now**, **Cancel**; after Cancel, **Play Now** and **Stay on This Lesson**. At 0 the next lesson opens (paused). A move from the chapters or the transcript closes it.
- **Notes** (`widgets/lesson_pdf_reader.dart`): the PDF drawn page by page in the app's own reader with the learner's name three times over every page, pinch to zoom, "Page n of N"; "Loading document"; "This document could not be opened." with Try Again. Under it **Mark as Done** (→ **Saving…** → **Lesson Done** with a green tick) for a learner, and **Download PDF** (→ **Downloading…**), which saves the PDF through the phone's Save sheet and says "Saved {name}."; a failed Mark as Done shows the API's own sentence, else "We could not save that. Try again."; "We could not download this PDF. Try again." has a close (×). A pass that ran out is asked for again once. Older notes written as text are drawn as the page (`HtmlView`).
- **Quiz** (`widgets/quiz_panel.dart`): "{n} questions. Get {pass}% right to finish this lesson.", "Best score {best}% in {n} attempts.", "You have passed this quiz…", **Start Quiz** / **Take the Quiz Again**; then each question ("Question 1 of 2", "Choose one answer." / "Choose every answer that applies.") as full-width rows with a radio or a checkbox; **Submit Answers** (→ **Checking…**) with "{answered} of {total} answered", disabled until every question has an answer; for someone who is not a learner "Answers are checked only for learners on this course."; the result "You passed with 100% (2 of 2 right)." or "You scored 50% (1 of 2 right). You need 60% to pass." with **Try Again**, which keeps the answers marked right. **Correct** / **Not Quite** chips, the right answer ticked and "Explanation:" only where the API sends them.
- **Lock notices** (`widgets/lock_notice.dart`), in the stage's place: **This Lesson Is Part of the Course** (→ Go to the Course Page), **Finish the Lesson Before This One First** (→ Open the Lesson Before It, else Back to the Course), **Access to This Course Has Ended** (→ Go to the Course Page), **This Lesson Is Not Ready Yet** (→ My Courses), **This Lesson Is Unavailable** (→ Contact Support), each with the website's sentence. A course the member has no place on shows the first over the whole page; a course that will not open says "We could not open this course." with **My Courses**; a lesson that is no longer in the course says "This lesson is not part of this course any more." with **Go to My Lesson** (or My Courses).
- **Resources** (`widgets/resource_rows.dart`): rows between hairlines, each with its icon, title, description and size ("2.4 MB") or the link's host; **View** for a PDF or a picture, **Download** (→ **Downloading…**) for a file, **Open Link** for a link; "We could not download this file. Try again.". The sheet from a lesson's row has the same rows with "View or download", "Download" or "Opens outside the app" and two icon buttons; a second tap on a file being saved starts nothing more. The viewer's **Download** (→ **Downloading…**) says "We could not download this file. Try again." when the Save sheet fails.
- **`ResourceViewerScreen({title, type, fileName, load, save, pdf, watermark?})`** (`resource_viewer_screen.dart`), the course file viewer: a white page with a PDF in the same reader or a picture to pinch; **Download** and **Close** in its bar, no Share; "We could not open this file.". A lesson's resource carries the learner's name over a PDF's pages (`watermark`). My Course's handouts and handed-in files open in it too (`learning_workspace/workspace_files.dart`), without the name: the website draws none on those (it opens a handout as it is and saves a handed-in file).
- **`showLessonPreview(context, {code, lessonId, title, enrolLabel?, onEnrol?, repository?})`** (`lesson_preview_sheet.dart`): a full-screen white sheet: "Free Preview", the lesson's title, **Close**; a video starts at once, with no name over it and nothing recorded; notes in the reader (or as text). "Too many previews in a short time. Please try again in a minute." (no button) or "This preview is not available right now." with **Try Again**. With `onEnrol` and `enrolLabel`: "Like what you see? The rest of the course is waiting." and the course page's own button, which closes the sheet first. A quiz is never a preview.
- **`RecordedProgressCard({code, repository?, onOpenLesson?})`** (`recorded_progress_card.dart`): the learner's half of a recorded course's page. For a confirmed or finished place: **My Progress**, "3 of 10 lessons" and a 6 dp bar (green at 100%), then **Start Learning**, **Continue Learning** or **Watch Again**, opening the lesson to continue (else the first), with "You have access until 11 March 2027." under it. Once access has ended: "Your access to this course ended on {date}. Your progress and any certificate are kept." and no button. Anyone else (no place, a place still waiting, an error) gets nothing. Once the lesson it opened closes (or the future `onOpenLesson` returns completes), the card reads the course again, keeping what it showed while it reads and if that read fails.
- **`openLessonPlayer(context, {code, lessonId, replace})`** and **`openRecordedCourse(context, code)`** (`lesson_entry.dart`): the first pushes the player as a Learning page (with `replace`, the page it came from leaves the history); the second reads the course and opens the lesson to continue, sends a member with no place to the course page, and says "This course has no lessons yet. Please check back soon." or "We could not open this course.".

## Progress

The player reports what was watched as the website does (`progress_reporter.dart`): `PlayedClock` credits only seconds actually played (a jump forward earns nothing; 2x play earns twice the wall clock), and a report goes every `heartbeatSeconds` (15) while playing, on pause, a second after a move of the playhead, at the end (`ended: true`), when the lesson is left, and when the app goes to the background. `BeatFolder` never sends two within 5 s: a report inside the gap is folded into the waiting one. A failed report is dropped; the next carries on. Each answer is laid over the course in memory (counts, the tick, the section's tick, where to continue), and an answer that finished the lesson re-reads the course (new padlocks, the certificate). Only a learner reports; a preview or a staff view reports nothing.

## Endpoints

| Call | Used for |
| --- | --- |
| `GET /learning/me/courses/:code` | the course: sections, lessons, padlocks, counts, where to continue, access, certificate. 403 `COURSE_NOT_ENROLLED` or a bare 403 → no place |
| `POST /learning/me/lessons/:id/playback { client: 'app' }` | a lesson: the stream (with CloudFront cookies in AWS mode), captions, chapters, the notes' document pass, the quiz without its answers, the watermark. 403 `LESSON_LOCKED { reason, previousLessonId? }` → the lock notice |
| `POST /learning/courses/:code/lessons/:id/preview { client: 'app' }` | a free preview (429 → the too-many sentence) |
| `PUT /learning/me/lessons/:id/progress { positionSec, playedDeltaSec, ended? }` | the heartbeat |
| `POST /learning/me/lessons/:id/complete` | Mark as Done |
| `POST /learning/me/lessons/:id/quiz { answers: [{ questionId, selected }] }` | Submit Answers |
| `GET /api/v1/learning/lesson-documents/:id?pass=…` | the notes' PDF (bytes, with the member's token) |
| `GET /uploads/:file` | a resource file (bytes, with the member's token) |
| `GET /learning/courses/:code/reviews?page=1&limit=20` | the Reviews tab |

A local stream (`localhost` on a laptop's API) is sent to the app's own API origin (`10.0.2.2` on the emulator). The demo source (`DemoLessonRepository`, `AppConfig.demo`) holds one course, FMOMS, with text notes, a quiz marked on the phone and a video that is not ready.

## Wiring

Wired on 11-15 Dec 2026 (Round 1): the address `/learning/courses/<code>/learn/<lessonId>` (`appSitePage`, `lib/app_site_pages.dart`), the `learning.lesson` notification (`lib/app_notifications.dart`), and a recorded course's `/learning/courses/<code>`, which the learner's course page hands to its lesson (`course_workspace_screen.dart`: the lesson to resume, else the first). Still to come (P21): the course page mounting `RecordedProgressCard` and `showLessonPreview`. Proved by `test/flows_r1_wiring_test.dart`.

## Every control, and the test that proves it

| Control or rule | Test |
| --- | --- |
| Course title opens the course page; a video opens paused where it stopped | `learning_player_screen_test.dart` "the bar names the course…" |
| Chips per kind | "chips: Notes and Free Preview, Quiz with its questions, a done video" |
| Previous / Next Lesson, the SEQUENTIAL sentence, opened once done | "Previous and Next Lesson move in place…" |
| Course Content: counts, open, current, ticks, padlocks, locked tap, open row, Resources sheet | "the row counts, opens, marks the current…" |
| Certificate line both ways | "the certificate line: the lessons left, or View Certificate" |
| Finished band, View Certificate, Leave a Review | "the band offers the certificate and a review…", "without a certificate the band says what CPD was added…" |
| Notes: pages with the name on each, Mark as Done → Saving… → Lesson Done, Download PDF | "the PDF is drawn with the reader's name…" |
| Notes: a stale pass renewed once, then the error line | "a pass that ran out is renewed once; a second failure says so" |
| Notes as text; a failed Mark as Done | "notes written as text are drawn as text…" |
| Mark as Done refused: the API's sentence; the download line's close | "a Mark as Done the API refuses shows the API's own sentence", "the failed download line can be closed" |
| Course Content afresh for each lesson: Next into a closed section | group "course content, moving on" |
| The viewer's Download failing; one save per row in the Resources sheet | "the viewer's Download says so…", "in the Resources sheet a second tap…" |
| Quiz: start, answer, Checking…, results, chips, Try Again keeps right answers, a pass ticks the lesson | "start, answer, check, try again keeping the right answers, pass" |
| Quiz for staff | "a quiz seen as staff cannot be sent" |
| Each of the five lock notices and its button | "$reason: its notice and where its button goes", "SEQUENTIAL opens the lesson before it in place" |
| Course refused / failed / lesson not in it / lesson failed | "a course the learner has no place on…", "a lesson that is not in the course…", "a lesson that will not open for another reason…" |
| Tabs: Overview, Transcript, Resources (N), Reviews, `reviewsBuilder` | the five tests in group "tabs" |
| No "Your" in Title Case; nothing cut off at 360 dp × 1.0 and × 1.3 and 390 dp × 1.3, Up Next and the video's error pane included | group "words and layout" |
| Video: paused open, resume, Play/Pause, ∓10 s, controls hiding, speed kept, captions, chapters, watermark moving, full screen (and leaving it at the end, or when the player goes) | `learning_player_video_test.dart` group "the stage" |
| Cookie header and the HLS hint; a local stream sent to the app's API | "sends the pass…" |
| Heartbeats, a move, the app leaving, nothing for a non-learner, nothing while a player loads | group "progress" |
| Pass renewal (new cookies reload), failures and their sentences, Try Again at the playhead after a failed reload | group "the pass" |
| Up Next countdown, Cancel, Stay on This Lesson, no card for a closed next | group "Up Next, on the page" |
| Preview: caption, title, plays at once, no name, nothing recorded, Close | `learning_player_preview_test.dart` "a video preview names itself…" |
| Preview: notes in the reader, a stale pass, Try Again on the PDF, text notes | "a notes preview draws its PDF…", "a notes PDF that will not load…", "a notes PDF that fails twice…", "notes with no PDF…" |
| Preview: 429, other failure, quiz | "too many previews…", "a preview that will not open…", "a quiz is never a free preview" |
| Preview: the enrol line and button | "the course page's own button sits under the preview…" |
| Card: My Progress, counts, bar, three labels, access until, access ended, nothing without a place, the button | `learning_player_progress_card_test.dart` group "the learner's card" |
| Card read again after the player (or the caller's page) closes; a failed read keeps it | group "the card after watching" |
| `openRecordedCourse`: resume, first, no place, no lessons, failure | group "a recorded course's door" |
| Every call's method, address and body; refusals read by code | `learning_player_api_test.dart` |
| Pure rules (clock, resume, next, locks, files, transcript, stream, quiz, plurals) | `learning_player_rules_test.dart` |
| `PlayedClock` and `BeatFolder` | `learning_player_progress_test.dart` |

## Left out, and why

- **The Quality menu.** `video_player` cannot pick an HLS rendition; the phone's player picks the quality itself (owner question 3, recommended answer built).
- **The reader's line "This document is for reading here. It cannot be downloaded or printed."** It sits right above Download PDF on the website, which the owner allowed on 2 Dec 2026; left out here and handed to the website (owner question 2).
- **Writing a review.** That is P21's review block; the Reviews tab takes it as `reviewsBuilder`. Until then **Write a Review** opens the course page.
- **Keeping the screen awake while a video plays.** `video_player` does not hold the screen on, so a long lesson dims after the phone's timeout; it needs the `wakelock_plus` package, which is the lead's to add.
- **Share on resources.** The website has none; Download only (owner question 6). The same holds for My Course's handouts and handed-in files since 18 Dec 2026.
