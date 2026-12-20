import 'dart:async' show unawaited;

import 'package:dio/dio.dart' show DioException;
import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../../core/store_rules.dart';
import '../payments/checkout_start.dart';
import 'enrol/course_offer.dart';
import 'enrol/course_sales.dart';
import 'learning_models.dart';
import 'learning_repository.dart';
import 'notify_safely.dart';
import 'related_courses.dart';

/// One course's sheet: the course in full, the tab and run the person is
/// looking at, what a past learner said, and the person's actions on it.
///
/// A place is taken as the website's enrolment panel takes it (`EnrollPanel.tsx`): a priced place is quoted first
/// ([quote]), which says whether it is bought here ([payable]) and whether a plan place covers it ([covered]); the
/// quote is asked again whenever the run, the code or the plan place changes, and a late answer to an older question
/// is dropped.
class CourseSheetController extends ChangeNotifier with NotifySafely {
  CourseSheetController({
    required this.repository,
    required Course seed,
    this.onChanged,
    CourseSales? sales,
    List<Course> catalogue = const [],
    DateTime Function()? now,
  }) : _course = seed,
       sales = sales ?? (repository is CourseSales ? repository as CourseSales : null),
       _catalogue = catalogue,
       _now = now ?? DateTime.now;

  final LearningRepository repository;

  /// Prices and sells a place; null on a source that cannot, where a place is requested, as the website requests
  /// one while payments are not configured.
  final CourseSales? sales;

  /// Tells the list when the course's enrolment changes.
  final ValueChanged<Course>? onChanged;

  /// The clock a run's closing time and offer are read against; a test sets it.
  final DateTime Function() _now;

  /// Runs shown under a tab before "See More Dates".
  static const previewRuns = 3;

  Course _course;
  CourseReviews _reviews = const CourseReviews();
  bool _allReviews = false;
  bool _loading = true;
  bool _enrolling = false;
  bool _busy = false;
  bool _withdrawing = false;
  String? _withdrawError;
  String? _error;
  DeliveryMode _mode = DeliveryMode.inPerson;
  String? _runId;
  bool _allDates = false;

  CourseQuote? _quote;
  String? _quoteError;
  bool _quoting = false;
  bool _quoteAsked = false;
  int _quoteSeq = 0;
  String _couponCode = '';
  bool _usePlace = true;
  bool _checkingOut = false;
  String? _checkoutError;
  bool _simulated = false;
  bool _modeAsked = false;
  List<Course> _catalogue;
  bool _catalogueLoading = false;

  Course get course => _course;

  /// The lead sent for this course's brochure while the sheet has been open; null until one is sent.
  BrochureLead? get brochureLead => _brochureLead;
  BrochureLead? _brochureLead;

  /// Sends who is asking for the brochure, then remembers it. A refusal's sentence comes back; null when sent.
  /// The same details sent again while the sheet is open go nowhere: one brochure, one lead.
  Future<String?> sendBrochureLead(BrochureLead lead, {required BrochureIntent intent}) async {
    final sent = _brochureLead;
    if (sent != null &&
        sent.name == lead.name &&
        sent.email == lead.email &&
        sent.phone == lead.phone &&
        sent.company == lead.company) {
      return null;
    }
    try {
      await repository.requestBrochure(_course, lead, intent: intent);
    } on Object catch (e) {
      return ApiError.from(e).message;
    }
    _brochureLead = lead;
    notifyListeners();
    return null;
  }

  /// The published reviews, newest first; the sheet draws the first as the
  /// design's testimonial and the rest on "see all".
  List<CourseReview> get reviews => _reviews.items;
  int get reviewTotal => _reviews.total;
  CourseReview? get review => _reviews.items.isEmpty ? null : _reviews.items.first;
  bool get allReviews => _allReviews;
  bool get loading => _loading;
  bool get enrolling => _enrolling;
  bool get withdrawing => _withdrawing;

  /// A paid place is being taken: the payment, then the places read again.
  bool get busy => _busy;

  /// The API's sentence when it refused to take a place back (a paid one is withdrawn by ICR).
  String? get withdrawError => _withdrawError;

  /// A request, a waitlist place or a confirmed place can be taken back; a completed one cannot.
  bool get canWithdraw {
    final mine = _course.enrolment;
    return mine != null && mine.status.active && mine.status != EnrolmentStatus.completed;
  }

  String? get error => _error;
  DeliveryMode get mode => _mode;
  bool get allDates => _allDates;

  List<CourseRun> get runsInMode => _course.runsIn(_mode);

  /// The runs the grid draws: the first few, or all of them.
  List<CourseRun> get shownRuns => _allDates ? runsInMode : runsInMode.take(previewRuns).toList();

  bool get hasMoreRuns => runsInMode.length > previewRuns;

  /// The awarding body can be written to; ICR's own course goes to the contact page.
  bool get canEnquire => _course.provider != null;

  CourseRun? get selectedRun {
    for (final r in _course.runs) {
      if (r.id == _runId) return r;
    }
    return null;
  }

  // --- the place and its price ---------------------------------------------------------------------------------

  /// A place on what is selected costs money (website: `access === 'PAID'` and a price above 0).
  bool get priced => _course.paidAccess && (_course.priceFor(selectedRun) ?? 0) > 0;

  /// The selected run (or the course, with none) has no seat left.
  bool get full => selectedRun?.full ?? _course.full;

  /// A full run takes waitlist places.
  bool get waitlistOn => selectedRun?.waitlistEnabled ?? _course.waitlistEnabled;

  /// A priced place that is not full; [payable] says whether it is bought here.
  bool get paidPlace => priced && !full;

  /// Enrolment has closed: on the whole course; with nothing to join (no run and no cohort date, unless the course
  /// is recorded, which is enrolled on as a whole); or once the selected run's own closing time has passed (strictly
  /// before now, as the website's panel and the API compare it), or with no run the course's. Unlike the website, a
  /// run with no closing time of its own is not closed here at its start (the owner's call under B5, 11 Dec 2026):
  /// the public list holds only runs still to come, and the API's refusal ("Enrolment for this batch has closed.")
  /// is shown if one has begun.
  bool get closed {
    if (!_course.enrollmentOpen) return true;
    final run = selectedRun;
    if (run == null && !_course.recorded && _course.runs.isEmpty && _course.batchStartsAt == null) return true;
    final closes = run == null ? _course.enrollmentClosesAt : run.enrollmentClosesAt;
    return closes != null && closes.isBefore(_now());
  }

  /// The quote is asked for only when this member could take a priced place now (website `:298`).
  bool get wantsQuote => sales != null && priced && !_course.enrolled && !closed && !full;

  /// The last answer to the quote, kept on screen while the next is asked; null while none is wanted.
  CourseQuote? get quote => wantsQuote ? _quote : null;

  /// A quote is out.
  bool get quoting => _quoting;

  /// Why the last quote was refused ("Insufficient role permissions", no connection); null after one that came
  /// back. The place is then not taken: the button asks once more and says this if it is refused again (B5).
  String? get quoteError => wantsQuote ? _quoteError : null;

  /// A priced place whose first quote has not come back: the button cannot yet say what it does.
  bool get firstQuotePending => wantsQuote && !_quoteAsked;

  /// The place is bought here (a checkout), not requested.
  bool get payable => wantsQuote && _quote?.payable == true;

  /// A course place from the member's plan pays for the whole place.
  bool get covered => payable && _quote!.coveredByPlace;

  /// The code the member applied, upper case; empty when none.
  String get couponCode => _couponCode;

  /// Spend a plan place on this one (on unless the member turns it off).
  bool get usePlace => _usePlace;

  /// A checkout is being started.
  bool get checkingOut => _checkingOut;

  /// Why the checkout could not start, said in the enrol sheet.
  String? get checkoutError => _checkoutError;

  /// The server takes no real payment, so the enrol sheet says so (`TestModeNote`).
  bool get simulated => _simulated;

  /// The price on the sheet, for every member (website `shownPrice`): the quote's figures when there is one,
  /// else the selected run's price and its offer by the rule checkout prices by.
  ShownPrice get shownPrice {
    final q = quote;
    if (q != null && q.listPaisa > 0) {
      return ShownPrice(
        listPaisa: q.listPaisa,
        offerPaisa: q.offerPaisa,
        percent: q.offerPercent,
        endsOn: q.offerEndsOn,
      );
    }
    final list = priced ? (_course.priceFor(selectedRun) ?? 0) : 0;
    if (list <= 0) return ShownPrice.none;
    final offer = runOffer(selectedRun, now: _now());
    return ShownPrice(
      listPaisa: list,
      offerPaisa: offer == null ? 0 : offerPaisa(list, offer.percent),
      percent: offer?.percent ?? 0,
      endsOn: offer?.endsOn,
    );
  }

  /// What the big button says, in this order: a place held, enrolment closed, a full run, a place the plan covers,
  /// a place bought here (not in an App Store build), else a requested or free place.
  String get ctaLabel {
    final mine = _course.enrolment;
    if (mine != null && mine.status.active) return mine.status.label.toUpperCase();
    if (closed) return 'REGISTER INTEREST';
    if (full) return waitlistOn ? 'JOIN THE WAITLIST' : 'FULL';
    if (covered) return 'BOOK WITH MY PLAN';
    if (payable) return StoreRules.sellsDigitalGoods ? 'ADD TO CART' : notSoldLabel;
    return 'ENROL NOW';
  }

  /// A paid place in the App Store build, which sells none (see [StoreRules]): the button says so and does nothing.
  static const notSoldLabel = 'NOT AVAILABLE IN THE APP';

  bool get canAct =>
      !_course.enrolled &&
      !_enrolling &&
      !_busy &&
      !_checkingOut &&
      !firstQuotePending &&
      ctaLabel != 'FULL' &&
      ctaLabel != notSoldLabel;

  // --- the catalogue -------------------------------------------------------------------------------------------

  /// The courses the cart and the sheet's foot suggest from.
  List<Course> get catalogue => _catalogue;

  /// The catalogue is being read, for a sheet opened without it.
  bool get catalogueLoading => _catalogueLoading;

  /// Up to [limit] other taught courses, best first (`rankRelatedCourses`).
  List<Course> related(int limit) => rankRelatedCourses(_catalogue, _course, limit);

  // --- actions -------------------------------------------------------------------------------------------------

  /// Runs [work] as one action on the place (the payment, then the reload): the buttons are faded and a second tap
  /// does nothing until it is over.
  Future<void> whileBusy(Future<void> Function() work) async {
    if (_busy) return;
    _busy = true;
    notifyListeners();
    try {
      await work();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Reads the member's places afresh, then the course, and tells the list. After a checkout, whatever its outcome:
  /// the course is otherwise read against the places the repository read when the sheet opened, which do not hold a
  /// place the payment has just confirmed.
  Future<void> reloadPlaces() async {
    try {
      await repository.myEnrolments();
    } on Object catch (_) {
      // The course is read again all the same; it says what it can.
    }
    await load();
    onChanged?.call(_course);
  }

  /// After a payment, whatever came of it: the places read afresh (the website's `useCourseCheckout` invalidates
  /// `my-enrollments`).
  Future<void> afterPayment() => reloadPlaces();

  /// Reads the course in full; for a priced place, the first quote and the payments mode before the button is drawn
  /// (so it says the right thing on its first frame); then the reviews; then, for a sheet opened without the
  /// catalogue, the catalogue the cart and the foot suggest from.
  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final full = await repository.detail(_course);
      _course = _course.copyWith(detail: full);
      _pickDefaults();
      if (wantsQuote) {
        // The course is drawn at once, its buttons faded until the quote says what they do ([firstQuotePending]).
        notifyListeners();
        await _ask();
        if (isDisposed) return;
      }
      _loading = false;
      notifyListeners();
      _reviews = await repository.reviews(_course);
    } catch (e) {
      _error = ApiError.from(e).message;
      _loading = false;
    }
    notifyListeners();
    if (_catalogue.isEmpty && !_catalogueLoading && !isDisposed) unawaited(_loadCatalogue());
  }

  Future<void> _loadCatalogue() async {
    _catalogueLoading = true;
    notifyListeners();
    try {
      _catalogue = await repository.courses();
    } on Object catch (_) {
      // Nothing to suggest; the sections that would are not drawn.
    }
    _catalogueLoading = false;
    notifyListeners();
  }

  Future<void> _readMode() async {
    final source = sales;
    if (source == null) return;
    try {
      _simulated = await source.paymentsSimulated();
    } on Object catch (_) {
      _simulated = false;
    }
  }

  /// Asks the quote again when one is wanted; the old one stays on screen until the answer comes.
  Future<void> requote() async {
    if (!wantsQuote) return;
    final asking = _ask();
    notifyListeners();
    await asking;
    notifyListeners();
  }

  /// One question to the quote; the first one, wherever it is asked from (the sheet opening, a run picked after a
  /// full one, a withdrawal), also reads the payments mode, as the website's `TestModeNote` reads it whenever the
  /// breakdown shows.
  Future<void> _ask() async {
    if (sales == null) return;
    if (_modeAsked) return _askQuote();
    _modeAsked = true;
    await Future.wait([_askQuote(), _readMode()]);
  }

  /// The quote itself. A failed one leaves no quote, so the place is requested and the API's sentence explains if it
  /// refuses (as on the website). An answer to an older question is dropped.
  Future<void> _askQuote() async {
    final source = sales;
    if (source == null) return;
    final seq = ++_quoteSeq;
    _quoting = true;
    try {
      final answer = await source.quote(
        _course,
        run: selectedRun,
        couponCode: _couponCode.isEmpty ? null : _couponCode,
        usePlace: _usePlace,
      );
      if (seq == _quoteSeq) {
        _quote = answer;
        _quoteError = null;
      }
    } on Object catch (e) {
      if (seq == _quoteSeq) {
        _quote = null;
        _quoteError = ApiError.from(e).message;
      }
    } finally {
      if (seq == _quoteSeq) {
        _quoting = false;
        _quoteAsked = true;
      }
    }
  }

  void _pickDefaults() {
    // A member who holds a place opens on it: that run's tab, that run selected
    // (and the grid unfolded when it sits behind "See More Dates").
    final mine = _course.enrolment;
    if (mine != null && mine.status.active) {
      for (final r in _course.runs) {
        if (r.id != mine.runId) continue;
        _mode = r.mode;
        _runId = r.id;
        _allDates = runsInMode.indexOf(r) >= previewRuns;
        return;
      }
    }
    final modes = _course.scheduledModes;
    if (!modes.contains(_mode)) _mode = modes.isEmpty ? DeliveryMode.inPerson : modes.first;
    final inMode = runsInMode;
    if (selectedRun == null || selectedRun!.mode != _mode) _runId = inMode.isEmpty ? null : inMode.first.id;
  }

  void selectMode(DeliveryMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _allDates = false;
    final inMode = runsInMode;
    _runId = inMode.isEmpty ? null : inMode.first.id;
    notifyListeners();
    unawaited(requote());
  }

  void selectRun(CourseRun run) {
    final changed = run.id != _runId;
    _runId = run.id;
    notifyListeners();
    if (changed) unawaited(requote());
  }

  void toggleAllDates() {
    _allDates = !_allDates;
    notifyListeners();
  }

  /// Applies a discount code as typed: trimmed and upper case (website `onApply`).
  Future<void> applyCode(String code) async {
    final clean = code.trim().toUpperCase();
    if (clean.isEmpty || clean == _couponCode) return;
    _couponCode = clean;
    await requote();
  }

  Future<void> removeCode() async {
    if (_couponCode.isEmpty) return;
    _couponCode = '';
    await requote();
  }

  /// Spends a plan place on this one, or pays instead.
  Future<void> setUsePlace(bool use) async {
    if (use == _usePlace) return;
    _usePlace = use;
    await requote();
  }

  /// Starts buying the place: the gateway's form, or `devActivated`. Null when it could not start; the sentence is
  /// then in [checkoutError] and the quote is asked again (a plan place may have been spent meanwhile, website 409).
  Future<CheckoutStart?> startCheckout() async {
    final source = sales;
    if (source == null || _checkingOut) return null;
    _checkingOut = true;
    _checkoutError = null;
    notifyListeners();
    try {
      return await source.checkout(
        _course,
        run: selectedRun,
        couponCode: covered || _couponCode.isEmpty ? null : _couponCode,
        usePlace: _usePlace,
      );
    } on Object catch (e) {
      _checkoutError = _sentence(e, 'Could not start the payment.');
      unawaited(requote());
      return null;
    } finally {
      _checkingOut = false;
      notifyListeners();
    }
  }

  /// Forgets what the enrol sheet said last, as it opens again.
  void clearCheckoutError() {
    if (_checkoutError == null) return;
    _checkoutError = null;
    notifyListeners();
  }

  /// Takes the place at once; a sentence when the API refuses, after taking it back. [note] is what the member wants
  /// the institute to know, sent only when there is one, through [sales] (with no note the place is requested as
  /// before).
  Future<String?> enrol({String? note}) async {
    final run = selectedRun;
    final before = _course.enrolment;
    final status = full ? EnrolmentStatus.waitlisted : EnrolmentStatus.pending;
    final said = note?.trim() ?? '';
    _enrolling = true;
    _set(
      _course.copyWith(
        enrolment: MyEnrolment(id: '', courseId: _course.id, runId: run?.id, status: status),
      ),
    );
    try {
      final source = sales;
      final mine = said.isNotEmpty && source != null
          ? await source.enrolWithNote(_course, run: run, note: said)
          : await repository.enrol(_course, run: run);
      _set(_course.copyWith(enrolment: mine));
      return null;
    } catch (e) {
      _set(before == null ? _course.copyWith(clearEnrolment: true) : _course.copyWith(enrolment: before));
      return _sentence(e, 'Could not complete your enrolment.');
    } finally {
      _enrolling = false;
      notifyListeners();
    }
  }

  /// The API's sentence for a refusal or a lost connection, else the website's own words for what failed.
  static String _sentence(Object error, String otherwise) =>
      error is ApiError || error is DioException ? ApiError.from(error).message : otherwise;

  /// Takes the place back, as the website's Withdraw does: the sheet offers "add to cart" again at once. A
  /// sentence when the API refuses (a paid place is withdrawn by ICR), kept in [withdrawError] for the sheet to show.
  Future<String?> withdraw() async {
    if (!canWithdraw || _withdrawing) return null;
    _withdrawing = true;
    _withdrawError = null;
    notifyListeners();
    try {
      await repository.withdraw(_course);
      _set(_course.copyWith(clearEnrolment: true));
      // The seat is free again: read the course once more so the runs say so.
      try {
        _course = _course.copyWith(detail: await repository.detail(_course));
      } catch (_) {}
      // The place is open again, so its price is asked again.
      if (wantsQuote) await _ask();
      return null;
    } catch (e) {
      _withdrawError = ApiError.from(e).message;
      return _withdrawError;
    } finally {
      _withdrawing = false;
      notifyListeners();
    }
  }

  void toggleAllReviews() {
    _allReviews = !_allReviews;
    notifyListeners();
  }

  /// Writes to the institute; a sentence when the API refuses.
  Future<String?> enquire(
    String message, {
    EnquiryKind kind = EnquiryKind.question,
    String? company,
    int? headcount,
  }) async {
    try {
      await repository.enquire(_course, message: message, kind: kind, company: company, headcount: headcount);
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  void _set(Course course) {
    _course = course;
    onChanged?.call(course);
    notifyListeners();
  }
}
