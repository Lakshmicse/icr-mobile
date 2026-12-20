// A source that holds courses and also sells places (`LearningRepository` and `CourseSales`), for the enrolment tests.
// It records every place taken, quote asked and checkout started, answers each quote from a script, and refuses what
// it is told to.
import 'dart:async';

import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/learning/enrol/course_sales.dart';
import 'package:icr_mobile/features/learning/learning_models.dart';
import 'package:icr_mobile/features/learning/learning_repository.dart';
import 'package:icr_mobile/features/payments/checkout_start.dart';

/// One question to the quote, or one checkout, as it was asked.
typedef SalesAsk = ({String code, String? batchId, String? couponCode, bool usePlace});

/// What the quote answers for a question: a [CourseQuote], or a refusal (an [ApiError]) to throw.
typedef QuoteScript = FutureOr<CourseQuote> Function(SalesAsk ask);

class SellingFake implements LearningRepository, CourseSales {
  SellingFake({
    required this.catalogue,
    QuoteScript? quote,
    this.simulated = false,
    this.start = const CheckoutStart(devActivated: true),
    this.reviewList = const CourseReviews(),
  }) : script = quote ?? ((ask) => const CourseQuote());

  final List<Course> catalogue;
  CourseReviews reviewList;

  /// Answers each quote; a test may swap it between questions.
  QuoteScript script;

  /// What `/payments/mode` says.
  bool simulated;

  /// What a checkout answers.
  CheckoutStart start;

  /// A checkout refused with this sentence and [checkoutStatus].
  String? checkoutRefusal;
  int checkoutStatus = 409;

  /// A place refused with this sentence.
  String? enrolRefusal;

  /// A checkout confirms the place (as the server does in test mode, or once the gateway's callback arrives).
  bool checkoutConfirms = true;

  List<MyEnrolment> mine = [];

  /// `(code, runId, note)` for every place requested; the note is null when none was sent.
  final enrols = <(String, String?, String?)>[];
  final quotes = <SalesAsk>[];
  final checkouts = <SalesAsk>[];
  int modeReads = 0;
  int placeReads = 0;
  int courseCalls = 0;

  /// The notes sent with a requested place, in order.
  List<String?> get notes => [for (final e in enrols) e.$3];

  MyEnrolment? _mineFor(Course c) {
    for (final m in mine) {
      if (m.courseId == c.id) return m;
    }
    return null;
  }

  @override
  Future<List<Course>> courses() async {
    courseCalls++;
    return [for (final c in catalogue) c.copyWith(enrolment: _mineFor(c))];
  }

  @override
  Future<Course> detail(Course course) async =>
      catalogue.firstWhere((c) => c.id == course.id).copyWith(enrolment: _mineFor(course));

  @override
  Future<List<MyEnrolment>> myEnrolments() async {
    placeReads++;
    return mine;
  }

  @override
  Future<CourseReviews> reviews(Course course) async => reviewList;

  @override
  Future<MyEnrolment> enrol(Course course, {CourseRun? run}) => _take(course, run, null);

  @override
  Future<MyEnrolment> enrolWithNote(Course course, {CourseRun? run, String? note}) => _take(course, run, note);

  Future<MyEnrolment> _take(Course course, CourseRun? run, String? note) async {
    enrols.add((course.code, run?.id, note));
    if (enrolRefusal != null) throw ApiError(enrolRefusal!, statusCode: 400);
    final full = run?.full ?? course.full;
    final placed = MyEnrolment(
      id: 'e-${course.code}',
      courseId: course.id,
      runId: run?.id,
      status: full ? EnrolmentStatus.waitlisted : EnrolmentStatus.pending,
      startsAt: run?.startsAt,
      endsAt: run?.endsAt,
      location: run?.location,
    );
    mine = [...mine.where((m) => m.courseId != course.id), placed];
    return placed;
  }

  @override
  Future<CourseQuote> quote(Course course, {CourseRun? run, String? couponCode, bool usePlace = true}) async {
    final ask = (code: course.code, batchId: run?.id, couponCode: couponCode, usePlace: usePlace);
    quotes.add(ask);
    return script(ask);
  }

  @override
  Future<CheckoutStart> checkout(Course course, {CourseRun? run, String? couponCode, bool usePlace = true}) async {
    checkouts.add((code: course.code, batchId: run?.id, couponCode: couponCode, usePlace: usePlace));
    if (checkoutRefusal != null) throw ApiError(checkoutRefusal!, statusCode: checkoutStatus);
    if (checkoutConfirms) {
      final placed = MyEnrolment(
        id: 'e-${course.code}',
        courseId: course.id,
        runId: run?.id,
        status: EnrolmentStatus.confirmed,
        startsAt: run?.startsAt,
        endsAt: run?.endsAt,
        location: run?.location,
      );
      mine = [...mine.where((m) => m.courseId != course.id), placed];
    }
    return start;
  }

  @override
  Future<bool> paymentsSimulated() async {
    modeReads++;
    return simulated;
  }

  @override
  Future<void> withdraw(Course course) async {
    mine = [
      for (final m in mine)
        if (m.courseId != course.id) m,
    ];
  }

  @override
  Future<void> enquire(
    Course course, {
    required String message,
    EnquiryKind kind = EnquiryKind.question,
    String? company,
    int? headcount,
  }) async {}

  @override
  Future<BrochureLead> brochureContact() async => const BrochureLead(name: 'Test Member', email: 'member@icr.dev');

  @override
  Future<void> requestBrochure(Course course, BrochureLead lead, {required BrochureIntent intent}) async {}

  @override
  Future<List<int>> brochureBytes(Course course) async => throw UnsupportedError('no brochure bytes');

  @override
  Future<int> unreadNotifications() async => 0;

  @override
  Uri link(Course course) => Uri.parse('https://icr.org.in/learning/professional-development/${course.code}');

  @override
  Uri checkoutLink(Course course, CourseRun? run) => link(course);
}

/// A quote for a place bought here: [list] paise less a [percent] offer, then 18% GST on what is left, with the
/// code's discount when one is sent.
CourseQuote paidQuote({
  String courseId = 'c-PAID',
  String? batchId,
  int list = 1180000,
  int percent = 10,
  String? offerEndsOn = '2026-12-12',
  int discount = 0,
  CourseDiscountSource? source,
  String? couponCode,
  String? couponError,
  String? notice,
  int memberBps = 0,
  bool payable = true,
  CoursePlaceAllowance? place,
  bool covered = false,
}) {
  final offer = (list * percent / 100).round();
  final taxable = covered ? 0 : list - offer - discount;
  final tax = (taxable * 0.18).round();
  return CourseQuote(
    payable: payable,
    courseId: courseId,
    batchId: batchId,
    listPaisa: list,
    offerPercent: percent,
    offerPaisa: offer,
    offerEndsOn: percent > 0 ? offerEndsOn : null,
    discountPaisa: discount,
    discountSource: source,
    place: place,
    coveredByPlace: covered,
    couponCode: couponCode,
    couponError: couponError,
    notice: notice,
    memberDiscountBps: memberBps,
    taxBps: covered ? 0 : 1800,
    taxPaisa: tax,
    totalPaisa: taxable + tax,
  );
}
