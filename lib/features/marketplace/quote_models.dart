import '../rfq/rfq_rules.dart' show deadlineIso;
import '../work_email/work_email_repository.dart';
import 'catalog_models.dart';
import 'marketplace_models.dart';

/// The profile card's two tabs (the website's `SupplierQuoteCard`, owner's review of Nov 2026): a short enquiry, or
/// the itemised quote request.
enum QuoteMode { enquiry, rfq }

/// Who is looking, as far as the quote form is concerned (the website's `QuoteViewer`, a guest aside: the app is
/// signed in).
enum QuoteViewer {
  /// The listing is the company's own: the form is replaced by a note.
  owner,

  /// May send it: a buyer or company account, or someone acting for no company.
  buyer,

  /// A member of a company in a role that does not post requirements: the form is replaced by a note.
  ineligible,
}

/// The roles that send quote requests for a company (`rfq:write`: staff, buyers, company admins and sellers).
const quoteSenderRoles = {'SUPER_ADMIN', 'BUYER', 'COMPANY_ADMIN', 'VENDOR'};

/// Who is looking at [supplier]'s quote form: the website's `viewer` (`CompanyPage.tsx`). The own listing first
/// ([myCompanyId] is the company the account acts for); then anyone acting for no company, or in a role that posts,
/// may send; a sender not read yet is let through, and the API decides.
QuoteViewer quoteViewerOf(SenderProfile? sender, String? myCompanyId, Supplier supplier) {
  if (myCompanyId != null && myCompanyId == supplier.companyId) return QuoteViewer.owner;
  if (sender == null || sender.companyId == null || sender.role == null) return QuoteViewer.buyer;
  return quoteSenderRoles.contains(sender.role) ? QuoteViewer.buyer : QuoteViewer.ineligible;
}

/// What the form says in its place to a member whose role does not send quote requests (`SupplierQuoteCard.ineligibleNote`).
const quoteIneligibleNote = 'Quote requests are sent from buyer and company accounts.';

/// How soon the buyer wants it (the card's "Target Timeline").
enum QuoteTimeline {
  immediate('Immediate', 'Immediate'),
  within30('Within 30 days', 'Within 30 Days'),
  within90('Within 90 days', 'Within 90 Days'),
  amc('AMC contract', 'AMC Contract');

  const QuoteTimeline(this.label, this.chip);

  /// Written into the requirement's description, in English: the supplier reads it.
  final String label;

  /// What the chip reads.
  final String chip;
}

/// What a requirement's limits are (`REQUIREMENT_LIMITS` in `@icr/shared`, read by
/// `CreateRfqDto`), so the form refuses what the API would.
class QuoteLimits {
  QuoteLimits._();

  static const title = 200;
  static const description = 5000;
  static const maxQuantity = 1000000;
  static const unit = 40;

  /// The scope and the notes share the description with its two fixed lines.
  static const scope = 300;
  static const notes = 3000;

  /// The contact the supplier calls (`contactName`, `companyName`).
  static const contactName = 80;
  static const companyName = 120;
  static const city = 120;
}

/// A further supplier a request goes to (the RFQ list sends one request to every supplier of its products): its
/// listing id, and the name its chip shows.
class QuoteRecipient {
  const QuoteRecipient({required this.id, required this.name});

  /// The supplier's listing id (`Vendor.id`).
  final String id;
  final String name;
}

/// One line item of a request: what, how many, in what unit (`RfqItem`).
class QuoteItem {
  const QuoteItem({required this.name, required this.quantity, this.unit});

  final String name;
  final int quantity;
  final String? unit;

  Map<String, dynamic> toJson() => {
    'name': name.length <= 200 ? name : name.substring(0, 200),
    'quantity': quantity,
    if (unit != null && unit!.trim().isNotEmpty && unit!.trim().length <= QuoteLimits.unit) 'unit': unit!.trim(),
  };
}

/// A quote request: the same private ("targeted") requirement the website's profile card and quote dialog create
/// (`POST /rfq`, `kind ENQUIRY`, sent now).
///
/// Two shapes. The **card** (the profile's Enquiry and Quick RFQ Desk tabs) names a service and carries who to call:
/// [contactName], [contactPhone] and [companyName]. The **item** form (a product's "Request a quote", the website's
/// `RequestQuoteDialog`) is the one with a [typedTitle]: its title, category, city, budget, reply-by day and
/// description are typed, and its line items are the product (or [items]).
class QuoteRequest {
  const QuoteRequest({
    required this.vendorId,
    required this.supplierName,
    this.service,
    this.product,
    this.scope = '',
    this.timeline = QuoteTimeline.immediate,
    this.notes = '',
    this.quantity,
    this.phone,
    this.mode = QuoteMode.rfq,
    this.contactName = '',
    this.contactPhone = '',
    this.companyName = '',
    this.typedTitle,
    this.typedDescription = '',
    this.category,
    this.city = '',
    this.budget,
    this.dueDate,
    this.items = const [],
    this.alsoTo = const [],
  });

  /// The supplier's listing id (`Vendor.id`).
  final String vendorId;
  final String supplierName;

  /// The service asked about; its name titles the requirement and its taxonomy keys
  /// go in the category fields (the API validates them, so free text never does).
  final CatalogService? service;

  /// The product asked about: the requirement's one line item.
  final CatalogProduct? product;
  final String scope;
  final QuoteTimeline timeline;
  final String notes;

  /// For a product, how many.
  final int? quantity;

  /// The sender's own mobile, sent only when the profile has none (the API saves it to the profile).
  final String? phone;

  /// The card's tab.
  final QuoteMode mode;

  /// The card's contact: who the supplier calls, on what number, for which company.
  final String contactName;
  final String contactPhone;
  final String companyName;

  /// The item form's "What Do You Need?": set, the request is that form's.
  final String? typedTitle;

  /// The item form's "Describe the Requirement".
  final String typedDescription;

  /// The item form's service category (a top-level taxonomy key); null is "any".
  final String? category;
  final String city;
  final double? budget;

  /// The day replies are needed by (the whole of that day in India).
  final DateTime? dueDate;

  /// Several products at once (each with its quantity), when there is no single [product].
  final List<QuoteItem> items;

  /// Further suppliers the same request goes to, privately to each (listing ids).
  final List<String> alsoTo;

  /// The item form's.
  bool get itemShape => typedTitle != null;

  /// Every supplier it goes to.
  List<String> get vendorIds => [
    vendorId,
    for (final id in alsoTo)
      if (id != vendorId) id,
  ];

  /// "Drone Facade Cleaning — enquiry", "Quote request — Vikasha Aero Tech". The title stays English: it is stored
  /// and the supplier reads it.
  String get title {
    final String text;
    if (itemShape) {
      text = typedTitle!.trim();
    } else {
      final item = product?.name ?? service?.name;
      text = mode == QuoteMode.enquiry
          ? (item == null ? 'Enquiry — $supplierName' : '$item — enquiry')
          : (item == null ? 'Quote request — $supplierName' : '$item — quote request');
    }
    return text.length <= QuoteLimits.title ? text : text.substring(0, QuoteLimits.title);
  }

  /// An enquiry is its notes; a quick RFQ its scope, timeline and notes; the item form what was typed.
  String get description {
    if (itemShape) return typedDescription.trim();
    if (mode == QuoteMode.enquiry) return notes.trim();
    return [
      if (scope.trim().isNotEmpty) 'Scope: ${scope.trim()}',
      'Timeline: ${timeline.label}',
      if (notes.trim().isNotEmpty) notes.trim(),
    ].join('\n');
  }

  List<Map<String, dynamic>> get _items {
    final p = product;
    if (p != null) {
      return [QuoteItem(name: p.name, quantity: quantity ?? 1, unit: p.unit).toJson()];
    }
    return [for (final i in items) i.toJson()];
  }

  /// The `POST /rfq` body.
  Map<String, dynamic> toJson() {
    final lines = _items;
    final text = description;
    final body = <String, dynamic>{
      'kind': 'ENQUIRY',
      'status': 'PUBLISHED',
      'visibility': 'TARGETED',
      'title': title,
      if (text.isNotEmpty) 'description': text,
    };
    if (itemShape) {
      if (category != null && category!.isNotEmpty) body['category'] = category;
      if (city.trim().isNotEmpty) body['city'] = city.trim();
      if (budget != null && !budget!.isNaN) body['budget'] = budget;
      if (dueDate != null) body['dueDate'] = deadlineIso(dueDate!);
    } else {
      if (service?.category != null) body['category'] = service!.category;
      if (service?.subcategory != null) body['subcategory'] = service!.subcategory;
    }
    if (lines.isNotEmpty) body['items'] = lines;
    body['vendorIds'] = vendorIds;
    if (contactName.trim().isNotEmpty) body['contactName'] = contactName.trim();
    if (contactPhone.trim().isNotEmpty) body['contactPhone'] = contactPhone.trim();
    if (companyName.trim().isNotEmpty) body['companyName'] = companyName.trim();
    if (phone != null && phone!.trim().isNotEmpty) body['phone'] = phone!.trim();
    return body;
  }
}

/// The requirement a quote request created.
class QuoteSent {
  const QuoteSent({required this.id, required this.title});

  final String id;
  final String title;
}

/// Why a typed quantity is refused (the API's rule: a whole number, one to a million), or null.
String? quantityIssue(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return 'Enter the quantity you need.';
  if (!RegExp(r'^\d+$').hasMatch(text)) return 'Enter a whole number.';
  final n = int.parse(text);
  if (n < 1 || n > QuoteLimits.maxQuantity) return 'Enter a number from 1 to ${_grouped(QuoteLimits.maxQuantity)}.';
  return null;
}

/// A listed product's quantity as the form shows it: "6 piece", "1,200" (the website's `quantityWithUnit`).
String quoteItemQuantity(QuoteItem item) {
  final unit = item.unit?.trim() ?? '';
  return unit.isEmpty ? _grouped(item.quantity) : '${_grouped(item.quantity)} $unit';
}

String _grouped(int n) {
  final digits = n.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Why a typed mobile number is refused before it is sent (at least eight digits); the API judges the rest.
String? mobileIssue(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (raw.trim().isEmpty) return 'Add a mobile number so the supplier can contact you.';
  if (digits.length < 8) return 'Enter a valid mobile number, with its country code if it is not Indian.';
  return null;
}

/// What the quote form says to a listing's own team, as the website's profile does (`vendors.ownerNote`).
const ownListingNote = 'This is your listing. Quote requests from buyers reach you in your console.';
