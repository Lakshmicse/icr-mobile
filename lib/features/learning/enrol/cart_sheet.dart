/// "Added to Cart": the website's drawer (`components/learning/course/AddedToCartDrawer.tsx`) as a bottom sheet. The
/// place just chosen and what it costs, the way on to the enrol sheet, and what else people take with it. There is no
/// basket behind it: a place is bought one course at a time.
library;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/buttons.dart';
import '../course_framework.dart';
import '../course_sheet_controller.dart';
import '../learning_format.dart';
import '../learning_models.dart';
import '../learning_styles.dart';
import '../related_courses.dart';
import '../widgets/course_picture.dart';
import 'course_offer.dart';

/// How the cart was left, when not by its close or Keep Browsing.
sealed class CartChoice {
  const CartChoice();
}

/// Checkout: on to the enrol sheet.
class CartCheckout extends CartChoice {
  const CartCheckout();
}

/// One of the courses under "Frequently Bought Together".
class CartOpenCourse extends CartChoice {
  const CartOpenCourse(this.course);

  final Course course;
}

/// How many courses the cart suggests (the website's `rankRelatedCourses(all, course, 4)`).
const cartSuggestions = 4;

Future<CartChoice?> showCartSheet(BuildContext context, CourseSheetController controller) {
  return showModalBottomSheet<CartChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => CartSheet(controller: controller),
  );
}

class CartSheet extends StatelessWidget {
  const CartSheet({super.key, required this.controller});

  final CourseSheetController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final related = controller.related(cartSuggestions);
        final loading = controller.catalogueLoading && related.isEmpty;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Added to Cart', style: LearningText.formTitle)),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Symbols.close, size: 22, color: AppColors.onSurface),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _ChosenPlace(controller: controller),
                const SizedBox(height: 24),
                PrimaryButton(
                  key: const ValueKey('cart-checkout'),
                  label: 'Checkout',
                  icon: Symbols.shopping_bag,
                  height: 44,
                  radius: 10,
                  onPressed: () => Navigator.pop(context, const CartCheckout()),
                ),
                const SizedBox(height: 8),
                _HairlineButton(label: 'Keep Browsing', onPressed: () => Navigator.pop(context)),
                if (loading || related.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Divider(height: 1, thickness: 1, color: AppColors.outlineVariant),
                  const SizedBox(height: 16),
                  Text('Frequently Bought Together', style: LearningText.section),
                  const SizedBox(height: 12),
                  if (loading)
                    for (var i = 0; i < 3; i++) ...[if (i > 0) const SizedBox(height: 12), const _Placeholder()]
                  else
                    for (final (i, c) in related.indexed) ...[
                      if (i > 0) const SizedBox(height: 12),
                      _RelatedRow(course: c, onTap: () => Navigator.pop(context, CartOpenCourse(c))),
                    ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The place just chosen: its picture with the saving, the title, how and when it is delivered, and its price.
class _ChosenPlace extends StatelessWidget {
  const _ChosenPlace({required this.controller});

  final CourseSheetController controller;

  @override
  Widget build(BuildContext context) {
    final course = controller.course;
    final run = controller.selectedRun;
    // The server's quote when the place is bought here, else the run's price and offer as the sheet shows them.
    final quote = controller.payable ? controller.quote : null;
    final shown = controller.shownPrice;
    final list = quote?.listPaisa ?? shown.listPaisa;
    final offer = quote != null ? quote.offerPaisa : shown.offerPaisa;
    final offerEnds = quote != null ? quote.offerEndsOn : shown.endsOn;
    final discount = offer + (quote?.discountPaisa ?? 0);
    final price = list - discount;
    final save = list > 0 && discount > 0 ? (discount / list * 100).round() : 0;
    final delivery = run == null ? deliveryModeText(course.deliveryMode) : deliveryModeText(runModeKey(run));
    final starts = run?.startsAt ?? course.batchStartsAt;
    return Padding(
      // Room for the badge that hangs under the picture.
      padding: EdgeInsets.only(bottom: save > 0 ? 12 : 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: _Thumb(picture: course.cover)),
                if (save > 0)
                  Positioned(
                    left: 8,
                    bottom: -12,
                    child: Container(
                      key: const ValueKey('cart-save-badge'),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: LearningColors.saveBadge,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Save', style: LearningText.saveSmall),
                          Text('$save%', style: LearningText.saveBig),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course.title, style: LearningText.cartCourse, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (delivery != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Symbols.devices, size: 14, color: AppColors.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Flexible(child: Text(delivery.toUpperCase(), style: LearningText.cartDelivery)),
                    ],
                  ),
                ],
                if (starts != null) ...[const SizedBox(height: 2), Text(longDay(starts), style: LearningText.caption)],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            key: const ValueKey('cart-price'),
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(price > 0 ? courseRupees(price) : 'Free', style: LearningText.cartPrice),
              if (discount > 0) Text(courseRupees(list), style: LearningText.priceStruck),
              if (price > 0) Text('+ GST', style: LearningText.priceMeta),
              if (offer > 0 && offerEnds != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Text(
                    'Offer valid till ${offerEndDay(offerEnds)}',
                    textAlign: TextAlign.end,
                    style: LearningText.offerLine,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One course people take with this one: its picture, its title, and its rating or its lowest price.
class _RelatedRow extends StatelessWidget {
  const _RelatedRow({required this.course, required this.onTap});

  final Course course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final average = course.ratingAverage;
    final from = fromPrice(course);
    return Semantics(
      button: true,
      child: InkWell(
        key: ValueKey('cart-related-${course.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Row(
          children: [
            SizedBox(width: 56, height: 56, child: _Thumb(picture: course.cover)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(course.title, style: LearningText.cartRelated, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  if (average != null)
                    Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(Symbols.star, fill: 1, size: 14, color: LearningColors.rating),
                        Text(average.toStringAsFixed(1), style: LearningText.rating),
                        Text(
                          '(${course.ratingCount} ${course.ratingCount == 1 ? 'review' : 'reviews'})',
                          style: LearningText.caption,
                        ),
                      ],
                    )
                  else
                    Text(from > 0 ? 'From ${courseRupees(from)}' : 'Free', style: LearningText.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A grey row while the catalogue is read.
class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: AppColors.surfaceContainer, borderRadius: BorderRadius.circular(10)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            height: 14,
            decoration: BoxDecoration(color: AppColors.surfaceContainer, borderRadius: BorderRadius.circular(4)),
          ),
        ),
      ],
    );
  }
}

/// A course's picture in a rounded square; a course with none shows the school glyph on the plate.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.picture});

  final FeedPicture? picture;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: CoursePicture(
        picture: picture,
        child: Center(
          child: Icon(Symbols.school_rounded, fill: 1, size: 26, color: Colors.white.withValues(alpha: 0.6)),
        ),
      ),
    );
  }
}

/// White with a hairline, the width of the sheet ("Keep Browsing").
class _HairlineButton extends StatelessWidget {
  const _HairlineButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.outlineVariant),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 44,
          child: Center(child: Text(label, style: LearningText.outlineButton)),
        ),
      ),
    );
  }
}
