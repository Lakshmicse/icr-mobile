import 'lesson_models.dart';

/// Every word the lesson player shows, from the website's `learnCourse.json` (`LessonPlayerPage`, `VideoPlayer`,
/// `CurriculumSidebar`, `LessonTabs`, `NextLessonCard`, `PreviewDialog`, `LessonLockNotice`, `RecordedEnrollPanel`,
/// `ResourceViewer`, `PdfViewer`, `QuizPanel`, `LessonResourcesMenu`).
///
/// The app's words rule (owner): Title Case on buttons, tabs, headings and chips, with small words in lower case
/// ("Mark as Done", "Go to the Course Page"); "My" in place of "Your" in a label, and no "Your" in Title Case at
/// all; sentences as the website words them.
abstract final class LessonWords {
  // ---- The page (LessonPlayerPage) ----------------------------------------
  static const back = 'Back';
  static const myCourses = 'My Courses';
  static const couldNotOpenCourse = 'We could not open this course.';
  static const goToMyLesson = 'Go to My Lesson';
  static const lessonNotInCourse = 'This lesson is not part of this course any more.';
  static const tryAgain = 'Try Again';
  static const couldNotOpenLesson = 'We could not open this lesson.';
  static const lessonDone = 'Lesson Done';
  static const saving = 'Saving…';
  static const markAsDone = 'Mark as Done';
  static const previous = 'Previous';
  static const nextLesson = 'Next Lesson';
  static const couldNotSave = 'We could not save that. Try again.';
  static const viewCertificate = 'View Certificate';
  static const leaveAReview = 'Leave a Review';
  static const finishedTitle = 'You Have Finished This Course';
  static const finishedCertificate = 'Course finished. Your certificate is ready.';
  static String finishedCpd(int credits) => 'Course finished. $credits CPD credits were added to your record.';
  static const completed = 'Completed';
  static const freePreview = 'Free Preview';
  static const downloadPdf = 'Download PDF';
  static const downloading = 'Downloading…';
  static const couldNotDownloadPdf = 'We could not download this PDF. Try again.';
  static String lessonOf(int number, int total) => 'Lesson $number of $total';
  static String whereInCourse(int section, String title, int number, int total) =>
      'Section $section: $title · Lesson $number of $total';
  static const noLessonsYet = 'This course has no lessons yet. Please check back soon.';

  // ---- The video (VideoPlayer) --------------------------------------------
  static const player = 'Video player';
  static const play = 'Play';
  static const pause = 'Pause';
  static const playAgain = 'Play Again';
  static const back10 = 'Back 10 Seconds';
  static const forward10 = 'Forward 10 Seconds';
  static const seek = 'Seek';
  static const playbackSpeed = 'Playback Speed';
  static const normalSpeed = 'Normal';
  static String speedLabel(double rate) => rate == 1 ? normalSpeed : '${_trim(rate)}x';
  static const captions = 'Captions';
  static const captionsOff = 'Off';
  static const chapters = 'Chapters';
  static const fullScreen = 'Full Screen';
  static const exitFullScreen = 'Exit Full Screen';
  static const loadingVideo = 'Loading video';
  static const videoFailed = 'This video could not be played.';
  static const videoUnsupported = 'This video could not be played on this phone.';
  static const videoExpired = 'Your viewing session has ended. Try again to carry on from where you stopped.';

  // ---- Course content (CurriculumSidebar) ---------------------------------
  static const courseContent = 'Course Content';
  static const courseProgress = 'Course progress';
  static String percent(int p) => '$p%';
  static String lessonsDoneOf(int done, int total) =>
      total == 1 ? '$done of $total lesson done' : '$done of $total lessons done';
  static String section(int number, String title) => 'Section $number: $title';
  static String sectionProgress(int done, int total, [String? length]) =>
      length == null ? '$done of $total done' : '$done of $total done · $length';
  static const done = 'Done';
  static const video = 'Video';
  static const notes = 'Notes';
  static const quiz = 'Quiz';
  static String lessonMeta(String kind, String length) => '$kind · $length';
  static String questions(int count) => count == 1 ? '$count question' : '$count questions';
  static String questionsTitle(int count) => count == 1 ? '$count Question' : '$count Questions';
  static const showContent = 'Show Course Content';
  static const hideContent = 'Hide Course Content';
  static const certificate = 'Certificate';
  static String certificateProgress(int done, int total) => total == 1 ? '$done/$total lesson' : '$done/$total lessons';

  /// A locked row's sentence (`CurriculumSidebar.locks`).
  static String lockLine(LessonLockReason reason) => switch (reason) {
    LessonLockReason.sequential => 'Finish the lesson before this one to open it.',
    LessonLockReason.notReady => 'This lesson is not ready yet.',
    LessonLockReason.blocked => 'This lesson is unavailable.',
    LessonLockReason.accessEnded => 'Your access to this course has ended.',
    LessonLockReason.notEnrolled => 'Enrol on the course to watch this lesson.',
  };

  // ---- Tabs (LessonTabs) --------------------------------------------------
  static const overview = 'Overview';
  static const transcript = 'Transcript';
  static const resources = 'Resources';
  static String resourcesCount(int count) => 'Resources ($count)';
  static const reviews = 'Reviews';
  static const noResources = 'This lesson has no resources.';
  static const couldNotOpenFile = 'We could not open this file.';
  static const noReviewsYet = 'No reviews yet. Finish the course and be the first to write one.';
  static const noDescription = 'This lesson has no description.';
  static const view = 'View';
  static const download = 'Download';
  static const openLink = 'Open Link';
  static const couldNotDownloadFile = 'We could not download this file. Try again.';
  static const writeAReview = 'Write a Review';
  static const couldNotLoadReviews = 'We could not load the reviews.';
  static const lessonTabs = 'Lesson tabs';

  // ---- Up next (NextLessonCard) -------------------------------------------
  static const upNext = 'Up Next';
  static String startsIn(int seconds) => seconds == 1 ? 'Starts in $seconds second' : 'Starts in $seconds seconds';
  static const playNow = 'Play Now';
  static const stayHere = 'Stay on This Lesson';
  static const cancel = 'Cancel';

  // ---- Free preview (PreviewDialog) ---------------------------------------
  static const close = 'Close';
  static const tooManyPreviews = 'Too many previews in a short time. Please try again in a minute.';
  static const previewUnavailable = 'This preview is not available right now.';
  static const likeWhatYouSee = 'Like what you see? The rest of the course is waiting.';

  // ---- Locks (LessonLockNotice) -------------------------------------------
  static String lockTitle(LessonLockReason reason) => switch (reason) {
    LessonLockReason.notEnrolled => 'This Lesson Is Part of the Course',
    LessonLockReason.sequential => 'Finish the Lesson Before This One First',
    LessonLockReason.accessEnded => 'Access to This Course Has Ended',
    LessonLockReason.notReady => 'This Lesson Is Not Ready Yet',
    LessonLockReason.blocked => 'This Lesson Is Unavailable',
  };

  static String lockBody(LessonLockReason reason, {DateTime? accessEndsAt}) => switch (reason) {
    LessonLockReason.notEnrolled => 'Enrol on the course to watch it. Its free preview lessons are on the course page.',
    LessonLockReason.sequential =>
      'This course is watched in order: each lesson opens once the one before it is finished.',
    LessonLockReason.accessEnded =>
      accessEndsAt == null
          ? 'Your progress and any certificate are kept. Enrol again to carry on watching.'
          : 'Your access ended on ${longDate(accessEndsAt)}. Your progress and any certificate are kept. Enrol '
                'again to carry on watching.',
    LessonLockReason.notReady => 'Its video is still being prepared. Please come back a little later.',
    LessonLockReason.blocked =>
      'ICR has taken the video of this lesson down. If you think this is a mistake, contact support.',
  };

  static const openPreviousLesson = 'Open the Lesson Before It';
  static const backToCourse = 'Back to the Course';
  static const contactSupport = 'Contact Support';
  static const goToCourse = 'Go to the Course Page';

  // ---- The learner's card (RecordedEnrollPanel) ---------------------------
  static const myProgress = 'My Progress';
  static String lessonsOf(int done, int total) => total == 1 ? '$done of $total lesson' : '$done of $total lessons';
  static String accessEndedOn(DateTime date) =>
      'Your access to this course ended on ${longDate(date)}. Your progress and any certificate are kept.';

  /// The same when the server says access has ended but sends no date.
  static const accessEndedUndated = 'Your access to this course has ended. Your progress and any certificate are kept.';
  static const watchAgain = 'Watch Again';
  static const continueLearning = 'Continue Learning';
  static const startLearning = 'Start Learning';
  static String accessUntil(DateTime date) => 'You have access until ${longDate(date)}.';

  // ---- The PDF reader (PdfViewer) -----------------------------------------
  static const document = 'Document';
  static const loadingDocument = 'Loading document';
  static const documentError = 'This document could not be opened.';
  static String pageOf(int page, int total) => 'Page $page of $total';

  // ---- Quiz (QuizPanel) ---------------------------------------------------
  static String quizIntro(int count, int pass) => pass > 0
      ? '${questions(count)}. Get $pass% right to finish this lesson.'
      : '${questions(count)}. Answer them to finish this lesson.';
  static String quizStanding(int best, int attempts) =>
      attempts == 1 ? 'Best score $best% in $attempts attempt.' : 'Best score $best% in $attempts attempts.';
  static String quizPassed(int score, int right, int total) => 'You passed with $score% ($right of $total right).';
  static String quizNotPassed(int score, int right, int total, int pass) =>
      'You scored $score% ($right of $total right). You need $pass% to pass.';
  static const passedBefore = 'You have passed this quiz. You can take it again whenever you like.';
  static const couldNotSubmit = 'We could not check your answers. Try again.';
  static const checking = 'Checking…';
  static const submitAnswers = 'Submit Answers';
  static String answered(int answered, int total) => '$answered of $total answered';
  static const previewOnly = 'Answers are checked only for learners on this course.';
  static String questionOf(int number, int total) => 'Question $number of $total';
  static const correct = 'Correct';
  static const notQuite = 'Not Quite';
  static const chooseOne = 'Choose one answer.';
  static const chooseAll = 'Choose every answer that applies.';
  static const rightAnswer = 'Right answer';
  static const explanation = 'Explanation:';
  static const startQuiz = 'Start Quiz';
  static const takeQuizAgain = 'Take the Quiz Again';

  // ---- The Resources menu (LessonResourcesMenu) ---------------------------
  static String resourcesFor(String lesson) => 'Resources for $lesson';
  static const opensOutside = 'Opens outside the app';
  static const couldNotDownloadShort = 'Could not download. Try again.';
  static String viewNamed(String title) => 'View $title';
  static String downloadNamed(String title) => 'Download $title';
  static const viewOrDownload = 'View or download';
  static String saved(String fileName) => 'Saved $fileName.';

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// "11 December 2026", on the phone's own calendar.
  static String longDate(DateTime date) {
    final d = date.toLocal();
    return '${d.day} ${_months[d.month - 1]} ${d.year}';
  }

  static String _trim(double rate) {
    final s = rate.toString();
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }
}
