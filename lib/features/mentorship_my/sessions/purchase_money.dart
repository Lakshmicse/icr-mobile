/// How a sale or a purchase was paid, as every row and sheet of both sides words it (contract §2.3, §2.5). Pure.
library;

import '../mentoring_models.dart';

/// It was paid for: a payment went through (a ₹0 sale included, which checkout marks paid at once), whatever
/// happened to it after. The purchase sheet's own test.
bool purchasePaid(ServicePurchase p) =>
    p.paidAt != null ||
    p.status == PurchaseStatus.paid ||
    p.status == PurchaseStatus.fulfilled ||
    p.status == PurchaseStatus.refundDue ||
    p.status == PurchaseStatus.refunded;

/// A sale a session credit paid for, in whole or in part, as its mentor reads it: the mentor earns more than the buyer
/// paid. Only a credit does that: the API takes a credit (up to ₹1,500) off what the buyer pays and leaves the mentor
/// a full-price sale's earning, while a member discount stops at ICR's fee and a code lowers the earning with the
/// price, so both leave the price at or above it. A credit no larger than ICR's fee (a call above ₹7,500 at the 20%
/// fee) is not seen; the sale then reads as what the buyer paid, as a discounted one does. The earning is the
/// seller's alone to see, so on the buyer's side this is never true: theirs is what they paid, "Free" at ₹0.
bool paidWithCredit(ServicePurchase p) => purchasePaid(p) && (p.netPaisa ?? 0) > p.pricePaisa;

/// What a sale a credit paid for was worth to its mentor: the price the credit and the buyer's payment stood for
/// together (the request's list price), or null where the sale does not carry it.
int? creditedValuePaisa(ServicePurchase p) {
  final list = p.request?.listPricePaisa ?? 0;
  return list > 0 ? list : null;
}
