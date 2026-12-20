/// Taking a place on a course, as the website's enrolment panel takes it (`EnrollPanel.tsx:337-383, 569`): the big
/// button opens the cart ("Added to Cart"), whose Checkout opens the enrol sheet; a full run's waitlist opens the enrol
/// sheet at once; a closed course asks for the member's interest instead. A place bought here is paid for only
/// through the app's own checkout ([runCheckout]), and the member's places are read afresh after it.
library;

import 'package:flutter/material.dart';

import '../../../core/util/links.dart';
import '../../payments/checkout_start.dart';
import '../../payments/payment_screen.dart' show PaymentOutcome;
import '../course_sheet.dart' show CourseSheetBody;
import '../course_sheet_controller.dart';
import '../learning_models.dart';
import 'cart_sheet.dart';
import 'enrol_sheet.dart';

/// The big button and the bar's: a place held says so; a closed course registers interest; a full run opens the
/// enrol sheet (the waitlist); otherwise the cart. A quote the server refused is asked once more, and if it is
/// refused again the sentence is said on the sheet and nothing is sent (B5).
Future<void> startEnrolment(BuildContext context, CourseSheetController controller) async {
  final course = controller.course;
  if (course.enrolled) {
    showMessage(context, CourseSheetBody.placeMessage(course));
    return;
  }
  if (!controller.canAct) return;
  if (controller.closed) {
    await openSitePage(context, registerInterestPath(course));
    return;
  }
  if (controller.quoteError != null) {
    await controller.whileBusy(controller.requote);
    if (!context.mounted) return;
    final refusal = controller.quoteError;
    if (refusal != null) {
      showMessage(context, refusal);
      return;
    }
  }
  if (controller.full) {
    await openEnrolSheet(context, controller);
    return;
  }
  await openCart(context, controller);
}

/// The cart; its Checkout opens the enrol sheet, and a suggested course opens over this one.
Future<void> openCart(BuildContext context, CourseSheetController controller) async {
  final choice = await showCartSheet(context, controller);
  if (!context.mounted || choice == null) return;
  switch (choice) {
    case CartCheckout():
      await openEnrolSheet(context, controller);
    case CartOpenCourse(:final course):
      await CourseSheetBody.openRelatedCourse(context, controller, course);
  }
}

/// The enrol sheet; then the place requested, or the payment.
Future<void> openEnrolSheet(BuildContext context, CourseSheetController controller) async {
  controller.clearCheckoutError();
  final result = await showEnrolSheet(context, controller);
  if (!context.mounted || result == null) return;
  switch (result) {
    case EnrolSheetEnrolled():
      showMessage(context, CourseSheetBody.placeMessage(controller.course));
    case EnrolSheetCheckout(:final start, :final covered):
      await payForPlace(context, controller, start, covered: covered);
  }
}

/// Runs the checkout the enrol sheet started (the gateway in the app's own payment view, or nothing to do when the
/// server confirmed the place itself), reads the member's places afresh, and says how it ended. The buttons are
/// faded meanwhile.
Future<void> payForPlace(
  BuildContext context,
  CourseSheetController controller,
  CheckoutStart start, {
  required bool covered,
}) {
  return controller.whileBusy(() async {
    final outcome = await runCheckout(context, start, title: 'Place on ${controller.course.title}');
    await controller.afterPayment();
    if (context.mounted) showMessage(context, coursePaymentMessage(outcome, covered: covered));
  });
}

/// What the member is told when a payment ends: the website's words (`EnrollPanel`), and the app's own for a payment
/// given up in the payment view, which the website has no leg for.
String coursePaymentMessage(PaymentOutcome outcome, {required bool covered}) => switch (outcome) {
  PaymentOutcome.success when covered => 'Your place is confirmed, included in your plan.',
  PaymentOutcome.success => 'Payment received. Your place is confirmed.',
  PaymentOutcome.failure => 'The payment did not go through, so you are not enrolled. You can try again.',
  PaymentOutcome.cancelled =>
    'The payment was not completed. If you paid, your place will be confirmed within a minute.',
};

/// Where "Register Interest" goes: the contact page on the Learning topic, with the course in its subject. The website
/// links to `/contact?topic=CERTIFICATION&certification=<code>`, and its contact page files CERTIFICATION under
/// LEARNING (`LEGACY_CONTACT_TOPICS`); the app names LEARNING itself, a key `ContactTopic.fromApi` reads as it is, and
/// carries the course in `subject`, which the app's contact screen opens the message with.
String registerInterestPath(Course course) {
  final subject = Uri.encodeQueryComponent('Register interest: ${course.title} (${course.code})');
  return '/contact?topic=LEARNING&subject=$subject';
}
