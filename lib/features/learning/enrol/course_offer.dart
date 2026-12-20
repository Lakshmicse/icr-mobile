/// A run's offer, by the website's one rule (`batchOffer` and `offerPaisa`, `packages/shared/src/assessment-pricing.ts`),
/// which the course page, the cart and checkout all read: a whole percent off the run's price, at most 90, running
/// through the end of its last day in India and off from the next India day.
library;

import 'dart:math' as math;

import '../learning_models.dart';

/// The biggest offer a run can carry (`MAX_ASSESSMENT_DISCOUNT_PERCENT`).
const maxOfferPercent = 90;

const _dayMs = 86400000;

/// India's clock, UTC+5:30.
const _istOffsetMs = 330 * 60 * 1000;

/// The day in India (IST) that [at] falls on, counted from 1 January 1970 (`indiaDayNumber`).
int indiaDayNumber(DateTime at) => ((at.millisecondsSinceEpoch + _istOffsetMs) / _dayMs).floor();

final _endDate = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// The India day a stored last day (`YYYY-MM-DD`) names, or null when it is not a real date of that form.
int? _indiaDayOfDate(String value) {
  if (!_endDate.hasMatch(value)) return null;
  final y = int.parse(value.substring(0, 4));
  final m = int.parse(value.substring(5, 7));
  final d = int.parse(value.substring(8, 10));
  final day = DateTime.utc(y, m, d);
  // DateTime rolls "2026-02-30" into March; a date that does not come back as written is not one.
  if (day.year != y || day.month != m || day.day != d) return null;
  return indiaDayNumber(day);
}

/// A stored last day made safe (`cleanOfferEndDate`): a real `YYYY-MM-DD`, else null, which is an offer with no end.
String? cleanOfferEndDate(String? value) => value == null || _indiaDayOfDate(value) == null ? null : value;

/// A stored percent made safe (`clampAssessmentDiscount`): rounded, nothing at or below 0, at most [maxOfferPercent].
int clampOfferPercent(num? percent) {
  if (percent == null || !percent.isFinite) return 0;
  final n = percent.round();
  if (n <= 0) return 0;
  return math.min(n, maxOfferPercent);
}

/// An offer that runs: its percent and its last day (null when it has none).
class RunOffer {
  const RunOffer({required this.percent, this.endsOn});

  final int percent;

  /// `YYYY-MM-DD`.
  final String? endsOn;
}

/// The offer [run] carries at [now], or null when it has none or its last day is over in India.
RunOffer? runOffer(CourseRun? run, {DateTime? now}) {
  if (run == null) return null;
  final percent = clampOfferPercent(run.discountPercent);
  if (percent == 0) return null;
  final endsOn = cleanOfferEndDate(run.discountEndsOn);
  if (endsOn != null && indiaDayNumber(now ?? DateTime.now()) > _indiaDayOfDate(endsOn)!) return null;
  return RunOffer(percent: percent, endsOn: endsOn);
}

/// What an offer of [percent] takes off [listPaisa], rounded to the paisa.
int offerPaisa(int listPaisa, int percent) => (math.max(0, listPaisa) * clampOfferPercent(percent) / 100).round();

/// The price the course sheet shows every member, quote or not (the website's `shownPrice`).
class ShownPrice {
  const ShownPrice({this.listPaisa = 0, this.offerPaisa = 0, this.percent = 0, this.endsOn});

  /// The place's list price; 0 shows no price at all.
  final int listPaisa;
  final int offerPaisa;
  final int percent;

  /// `YYYY-MM-DD`, the offer's last day.
  final String? endsOn;

  /// What the place costs after the offer, before GST.
  int get salePaisa => listPaisa - offerPaisa;

  static const none = ShownPrice();
}

const _shortMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _longMonths = [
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

/// An offer's last day as the website prints it (`useOfferEndDay`): "12 Dec 2026", read as a calendar date in UTC
/// so no time zone moves it a day. A value that is not a date is shown as written.
String offerEndDay(String endsOn) {
  final day = DateTime.tryParse(endsOn);
  if (day == null) return endsOn;
  final utc = DateTime.utc(day.year, day.month, day.day);
  return '${utc.day} ${_shortMonths[utc.month - 1]} ${utc.year}';
}

/// A day as the website's `DateText` prints it, on the phone's clock: "23 August 2027".
String longDay(DateTime at) {
  final local = at.toLocal();
  return '${local.day} ${_longMonths[local.month - 1]} ${local.year}';
}
