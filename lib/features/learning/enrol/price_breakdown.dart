/// What a place costs, as the website's enrolment panel draws it (`EnrollPanel.tsx`): the price line above the big
/// button (`:516-561`), the plan place switch (`PlaceOption`) and the price line by line with the discount code
/// (`PriceBreakdown`) in the enrol sheet. Every figure is the server's quote, or the run's price and offer.
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../course_sheet_controller.dart';
import '../learning_format.dart';
import '../learning_styles.dart';
import 'course_offer.dart';
import 'course_sales.dart';

/// The price above the big button, for every member: the sale price, the list price struck with the offer's
/// "N% Off", "+ GST", and the offer's last day; or, for a place the plan covers, the sale price struck, ₹0 and
/// "included in your plan". Nothing for a free place.
class CoursePriceLine extends StatelessWidget {
  const CoursePriceLine({super.key, required this.controller});

  final CourseSheetController controller;

  @override
  Widget build(BuildContext context) {
    final quote = controller.quote;
    if (controller.covered && quote != null) {
      return Wrap(
        key: const ValueKey('course-price'),
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(courseRupees(quote.listPaisa - quote.offerPaisa), style: LearningText.priceStruck),
          Text(courseRupees(quote.totalPaisa), style: LearningText.price),
          Text('included in your plan', style: LearningText.priceMeta),
        ],
      );
    }
    final shown = controller.shownPrice;
    if (shown.listPaisa <= 0) return const SizedBox.shrink();
    final offer = shown.offerPaisa > 0;
    final endsOn = shown.endsOn;
    return Column(
      key: const ValueKey('course-price'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(courseRupees(shown.salePaisa), style: LearningText.price),
            if (offer) ...[
              Text(courseRupees(shown.listPaisa), style: LearningText.priceStruck),
              OfferPill(percent: shown.percent),
            ],
            Text('+ GST', style: LearningText.priceMeta),
          ],
        ),
        if (offer && endsOn != null) ...[
          const SizedBox(height: 2),
          Text('Offer valid till ${offerEndDay(endsOn)}', style: LearningText.offerLine),
        ],
      ],
    );
  }
}

/// "10% Off": the green chip beside a struck price.
class OfferPill extends StatelessWidget {
  const OfferPill({super.key, required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: AppColors.emerald50, borderRadius: BorderRadius.circular(10)),
      child: Text('$percent% Off', style: LearningText.pricePill),
    );
  }
}

/// A tinted box with no edge, as `PlaceStatus` draws a requested place: blue for information, amber for a warning.
class Callout extends StatelessWidget {
  const Callout({super.key, required this.text, this.warning = false, this.onClose, this.closeLabel = 'Close'});

  final String text;
  final bool warning;

  /// A close at the end (the code's warning: it removes the code).
  final VoidCallback? onClose;
  final String closeLabel;

  @override
  Widget build(BuildContext context) {
    final fill = warning ? AppColors.amber50 : LearningColors.infoFill;
    final ink = warning ? AppColors.amber800 : AppColors.primary;
    return Container(
      padding: EdgeInsets.fromLTRB(12, 10, onClose == null ? 12 : 4, 10),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(warning ? LucideIcons.triangleAlert : LucideIcons.info, size: 16, color: ink),
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(text, style: LearningText.placeNote)),
          if (onClose != null)
            Semantics(
              button: true,
              label: closeLabel,
              child: InkResponse(
                onTap: onClose,
                radius: 18,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(LucideIcons.x, size: 16, color: ink),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A plan's course places this term, and the choice to spend one here (`PlaceOption`). With none left it says so,
/// and when they come back.
class PlanPlaceOption extends StatelessWidget {
  const PlanPlaceOption({super.key, required this.controller});

  final CourseSheetController controller;

  @override
  Widget build(BuildContext context) {
    final place = controller.quote?.place;
    if (place == null) return const SizedBox.shrink();
    if (place.remaining <= 0) {
      final back = place.resetsAt;
      return Callout(
        key: const ValueKey('course-places-used'),
        text:
            '${placesUsedSentence(place)}${back == null ? '' : ' They come back when your plan renews on ${longDay(back)}.'}',
      );
    }
    final on = controller.usePlace;
    return Container(
      key: const ValueKey('course-place-option'),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      // Tinted while the place is spent, plain white otherwise: no box around it (the owner's hairlines, not boxes).
      decoration: BoxDecoration(
        color: on ? LearningColors.infoFill : Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.planName == null
                      ? 'Use a course place from your plan'
                      : 'Use a course place from your ${place.planName} plan',
                  style: LearningText.placeTitle,
                ),
                const SizedBox(height: 2),
                Text(placesLeftSentence(place), style: LearningText.caption),
              ],
            ),
          ),
          Switch(value: on, onChanged: controller.checkingOut ? null : (v) => controller.setUsePlace(v)),
        ],
      ),
    );
  }
}

/// "2 of 3 ICR course places left this term" (`placesLeft`).
String placesLeftSentence(CoursePlaceAllowance place) {
  final kind = place.partner ? 'Partner Course' : 'ICR course';
  final noun = place.perPeriod == 1 ? 'place' : 'places';
  return '${groupThousands(place.remaining)} of ${groupThousands(place.perPeriod)} $kind $noun left this term';
}

/// "You have used all 3 ICR course places your plan includes this term." (`allUsed`).
String placesUsedSentence(CoursePlaceAllowance place) {
  final kind = place.partner ? 'Partner Course' : 'ICR course';
  return place.perPeriod == 1
      ? 'You have used the $kind place your plan includes this term.'
      : 'You have used all ${groupThousands(place.perPeriod)} $kind places your plan includes this term.';
}

/// A percent from basis points, as the website prints `bps / 100`: 1800 → "18", 1250 → "12.5".
String percentOfBps(int bps) {
  final value = bps / 100;
  return value == value.roundToDouble() ? value.round().toString() : value.toString();
}

/// What the member pays, line by line, with the discount code box under it; for a place the plan covers, the lines
/// alone (it takes no code and no payment).
class PriceBreakdown extends StatefulWidget {
  const PriceBreakdown({super.key, required this.controller});

  final CourseSheetController controller;

  @override
  State<PriceBreakdown> createState() => _PriceBreakdownState();
}

class _PriceBreakdownState extends State<PriceBreakdown> {
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _code.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _remove() async {
    _code.clear();
    await widget.controller.removeCode();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final quote = controller.quote;
    if (quote == null) return const SizedBox.shrink();
    final applied = controller.couponCode;
    final endsOn = quote.offerEndsOn;
    return Column(
      key: const ValueKey('course-price-breakdown'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Line('Course fee', courseRupees(quote.listPaisa)),
        if (quote.offerPaisa > 0)
          _Line(
            endsOn == null
                ? 'Offer (${quote.offerPercent}% off)'
                : 'Offer (${quote.offerPercent}% off, till ${offerEndDay(endsOn)})',
            '− ${courseRupees(quote.offerPaisa)}',
          ),
        if (quote.discountPaisa > 0) _Line(_discountLabel(quote), '− ${courseRupees(quote.discountPaisa)}'),
        if (quote.taxPaisa > 0) _Line('GST (${percentOfBps(quote.taxBps)}%)', courseRupees(quote.taxPaisa)),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Divider(height: 1, thickness: 1, color: AppColors.outlineVariant),
        ),
        _Line('You pay', courseRupees(quote.totalPaisa), total: true),
        if (!quote.coveredByPlace) ...[
          if (applied.isNotEmpty && quote.couponError != null) ...[
            const SizedBox(height: 10),
            Callout(text: quote.couponError!, warning: true, onClose: _remove, closeLabel: 'Remove Code $applied'),
          ],
          if (quote.notice != null) ...[const SizedBox(height: 10), Callout(text: quote.notice!)],
          const SizedBox(height: 10),
          if (applied.isNotEmpty && quote.couponError == null && quote.discountSource == CourseDiscountSource.coupon)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('remove-code'),
                onPressed: controller.checkingOut ? null : _remove,
                child: Text('Remove Code $applied', style: LearningText.textButton),
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('discount-code'),
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    style: LearningText.formInput,
                    decoration: const InputDecoration(
                      labelText: 'Discount Code',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (v) => controller.applyCode(v),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: _code.text.trim().isEmpty || controller.checkingOut
                        ? null
                        : () => controller.applyCode(_code.text),
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
          if (controller.simulated) ...[
            const SizedBox(height: 10),
            Text(
              'Test mode: no real payment will be taken — this item is activated immediately.',
              key: const ValueKey('test-mode'),
              style: LearningText.testMode,
            ),
          ],
        ],
      ],
    );
  }

  static String _discountLabel(CourseQuote quote) => switch (quote.discountSource) {
    CourseDiscountSource.credit =>
      quote.place?.partner == true
          ? 'Partner course place, included in your plan'
          : 'ICR course place, included in your plan',
    CourseDiscountSource.coupon => 'Code ${quote.couponCode ?? ''}',
    _ => 'Member discount (${percentOfBps(quote.memberDiscountBps)}%)',
  };
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.total = false});

  final String label;
  final String value;
  final bool total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: total ? LearningText.lineTotal : LearningText.lineLabel)),
          const SizedBox(width: 12),
          Text(value, style: total ? LearningText.lineTotal : LearningText.lineValue),
        ],
      ),
    );
  }
}
