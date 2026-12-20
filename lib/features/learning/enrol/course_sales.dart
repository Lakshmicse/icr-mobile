/// How a place on a course is priced and sold, as the website's enrolment panel sells it: the quote
/// (`GET /learning/courses/:code/quote`), the checkout (`POST …/checkout`), a requested place with a note
/// (`POST …/enroll`) and whether payments are simulated (`GET /payments/mode`).
///
/// A second interface beside `LearningRepository`, which stays as it is: fakes in other features' tests implement
/// that one, and a member added to it would break them. A source without [CourseSales] has no quote, so nothing is
/// payable and a place is requested, which is the website's own path while payments are not configured.
library;

import '../../payments/checkout_start.dart';
import '../learning_models.dart';

abstract class CourseSales {
  /// What a place on [course] costs this member: on [run] when there is one, with [couponCode], and spending a
  /// course place from their plan unless [usePlace] is false (sent only when false, as the website sends it).
  Future<CourseQuote> quote(Course course, {CourseRun? run, String? couponCode, bool usePlace = true});

  /// Buys the place: the gateway's form, or `devActivated` when the server confirmed the place itself (its test mode,
  /// or a place a plan covers). [couponCode] is not sent for a covered place, nor when blank.
  Future<CheckoutStart> checkout(Course course, {CourseRun? run, String? couponCode, bool usePlace = true});

  /// Requests a place, with what the member wants the institute to know ([note], trimmed, omitted when blank).
  Future<MyEnrolment> enrolWithNote(Course course, {CourseRun? run, String? note});

  /// The server takes no real payment (`GET /payments/mode` says `simulated`); false on any error.
  Future<bool> paymentsSimulated();
}

/// Which discount the quote took off (`discountSource`).
enum CourseDiscountSource {
  coupon,
  member,
  credit;

  static CourseDiscountSource? fromApi(Object? v) => switch (v) {
    'COUPON' => coupon,
    'MEMBER' => member,
    'CREDIT' => credit,
    _ => null,
  };
}

/// The course places a member's plan includes this term (`CoursePlaceAllowanceDto`).
class CoursePlaceAllowance {
  const CoursePlaceAllowance({
    required this.key,
    this.kind = 'ICR',
    required this.perPeriod,
    required this.remaining,
    this.planName,
    this.resetsAt,
  });

  /// The benefit's key.
  final String key;

  /// `ICR` or `PARTNER`: places on ICR's courses or on a partner institute's.
  final String kind;
  final int perPeriod;
  final int remaining;
  final String? planName;

  /// When the places come back (the plan renews).
  final DateTime? resetsAt;

  bool get partner => kind != 'ICR';

  factory CoursePlaceAllowance.fromJson(Map<String, dynamic> j) => CoursePlaceAllowance(
    key: j['key'] as String? ?? '',
    kind: j['kind'] as String? ?? 'ICR',
    perPeriod: (j['perPeriod'] as num?)?.toInt() ?? 0,
    remaining: (j['remaining'] as num?)?.toInt() ?? 0,
    planName: _text(j['planName']),
    resetsAt: j['resetsAt'] is String ? DateTime.tryParse(j['resetsAt'] as String) : null,
  );
}

/// What a place costs this member, line by line (`CourseQuoteDto`). Every figure is the server's: the app does no
/// arithmetic on money beyond the cart's "list less discount".
class CourseQuote {
  const CourseQuote({
    this.payable = false,
    this.courseId = '',
    this.batchId,
    this.currency = 'INR',
    this.listPaisa = 0,
    this.offerPercent = 0,
    this.offerPaisa = 0,
    this.offerEndsOn,
    this.discountPaisa = 0,
    this.discountSource,
    this.place,
    this.coveredByPlace = false,
    this.couponCode,
    this.couponError,
    this.notice,
    this.memberDiscountBps = 0,
    this.taxBps = 0,
    this.taxPaisa = 0,
    this.totalPaisa = 0,
  });

  /// The place is bought here: it costs something, and payments are on or a plan place covers it.
  final bool payable;
  final String courseId;
  final String? batchId;
  final String currency;
  final int listPaisa;
  final int offerPercent;
  final int offerPaisa;

  /// `YYYY-MM-DD`.
  final String? offerEndsOn;
  final int discountPaisa;
  final CourseDiscountSource? discountSource;

  /// The member's plan places, when their plan includes any.
  final CoursePlaceAllowance? place;

  /// A plan place pays for the whole place.
  final bool coveredByPlace;
  final String? couponCode;

  /// Why the code did not take ("This code has expired.").
  final String? couponError;

  /// A sentence the server adds ("Your member discount is applied instead…").
  final String? notice;
  final int memberDiscountBps;
  final int taxBps;
  final int taxPaisa;
  final int totalPaisa;

  factory CourseQuote.fromJson(Map<String, dynamic> j) {
    int whole(Object? v) => (v as num?)?.round() ?? 0;
    final place = j['place'];
    return CourseQuote(
      payable: j['payable'] == true,
      courseId: j['courseId'] as String? ?? '',
      batchId: j['batchId'] as String?,
      currency: j['currency'] as String? ?? 'INR',
      listPaisa: whole(j['listPaisa']),
      offerPercent: whole(j['offerPercent']),
      offerPaisa: whole(j['offerPaisa']),
      offerEndsOn: _text(j['offerEndsOn']),
      discountPaisa: whole(j['discountPaisa']),
      discountSource: CourseDiscountSource.fromApi(j['discountSource']),
      place: place is Map<String, dynamic> ? CoursePlaceAllowance.fromJson(place) : null,
      coveredByPlace: j['coveredByPlace'] == true,
      couponCode: _text(j['couponCode']),
      couponError: _text(j['couponError']),
      notice: _text(j['notice']),
      memberDiscountBps: whole(j['memberDiscountBps']),
      taxBps: whole(j['taxBps']),
      taxPaisa: whole(j['taxPaisa']),
      totalPaisa: whole(j['totalPaisa']),
    );
  }
}

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}
