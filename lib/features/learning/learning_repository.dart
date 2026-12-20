import 'learning_models.dart';

/// Where the Learning screens get their courses: the API, or the design's
/// sample content.
abstract class LearningRepository {
  /// Every published course, as the list shows them.
  Future<List<Course>> courses();

  /// The course in full: runs, syllabus, outcomes, audience, contact.
  Future<Course> detail(Course course);

  /// The member's own places, so rows and the sheet can say "Enrolled".
  Future<List<MyEnrolment>> myEnrolments();

  /// The course's published reviews, newest first, and how many exist.
  Future<CourseReviews> reviews(Course course);

  /// Takes a place on [run], or on the course itself when it schedules no runs: a free place or a waitlist place, or
  /// a paid place while the server takes no payment online, which is then a request the institute or ICR confirms.
  /// A paid place is otherwise bought in the app (`CourseSales.checkout`, from the enrol sheet).
  Future<MyEnrolment> enrol(Course course, {CourseRun? run});

  /// Takes back the member's place or request on [course] (`DELETE /learning/courses/:id/enroll`). The API
  /// refuses a place that is paid for, with a sentence that sends the member to ICR, who arrange the refund.
  Future<void> withdraw(Course course);

  /// Writes to the institute that awards the course. [message] is the whole
  /// text; an in-house request is a corporate lead, which also carries the
  /// [company] and how many people to train ([headcount]).
  Future<void> enquire(
    Course course, {
    required String message,
    EnquiryKind kind = EnquiryKind.question,
    String? company,
    int? headcount,
  });

  /// The member's own details, to prefill the brochure form (name, email and phone from the account; the
  /// company is theirs to type).
  Future<BrochureLead> brochureContact();

  /// Records who asked for [course]'s brochure before it is handed over: the institute's lead
  /// (`POST /learning/courses/:code/enquire`), or ICR's contact desk for a course ICR runs itself. A refusal
  /// surfaces as the API's own sentence.
  Future<void> requestBrochure(Course course, BrochureLead lead, {required BrochureIntent intent});

  /// The brochure's bytes, for the app's own viewer. A source without a file throws [UnsupportedError], and the
  /// sheet opens the brochure's address instead.
  Future<List<int>> brochureBytes(Course course);

  Future<int> unreadNotifications();

  /// The course's page on the website.
  Uri link(Course course);

  /// The website's enrolment panel for [course] (on [run]). The app sends no one there any more: a paid place is
  /// bought or requested in the app's enrol sheet (`CourseSales`).
  Uri checkoutLink(Course course, CourseRun? run);
}
