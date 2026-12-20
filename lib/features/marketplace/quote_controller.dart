import 'package:flutter/material.dart';

import '../../core/api/api_error.dart';
import '../rfq/rfq_rules.dart' show normalizePhone, ownPhoneProblem, parseRupees, rupeeProblem, todayIst;
import '../rfq/rfq_links.dart' show RfqClock;
import '../work_email/work_email_controller.dart';
import '../work_email/work_email_repository.dart';
import 'catalog_models.dart';
import 'marketplace_models.dart';
import 'marketplace_repository.dart';
import 'quote_models.dart';

/// The state of the request-a-quote sheet: what the member typed, what is wrong
/// with it, and the answer. Typed text lives here (not in the sheet), so a
/// refusal never costs the member what they wrote.
///
/// Two shapes, as on the website. The profile's card ([itemShape] false) has the Enquiry and Quick RFQ Desk tabs
/// ([mode]) and asks who to call: Name, Contact No. and Requested for Company, filled in from the sender
/// ([WorkEmailRepository.sender]). A product's form ([itemShape]) asks a title, a category, a city, a budget, a
/// reply-by day and a description; it may go to several suppliers at once ([alsoTo]) and carry several products
/// ([items]), as the RFQ list sends it. Someone acting for no company names the company and proves a work email in
/// both ([needsWorkEmail]), since the API refuses their enquiry without them.
class QuoteController extends ChangeNotifier {
  QuoteController({
    required this.repository,
    required this.supplier,
    CatalogService? service,
    this.product,
    List<CatalogService>? services,
    this.workEmail,
    QuoteMode? mode,
    String? enquiryAbout,
    this.itemShape = false,
    this.items = const [],
    this.alsoTo = const [],
  }) : _service = service,
       _options = services,
       _mode = mode ?? (enquiryAbout != null ? QuoteMode.enquiry : QuoteMode.rfq),
       quantity = TextEditingController(text: '1') {
    if (enquiryAbout != null && enquiryAbout.trim().isNotEmpty) notes.text = 'Enquiry about ${enquiryAbout.trim()}: ';
    // The product form starts with what is asked about, as the website's dialog does.
    if (itemShape) title.text = product?.name ?? items.firstOrNull?.name ?? '';
  }

  final MarketplaceRepository repository;
  final Supplier supplier;

  /// Who is sending, and the work-email proof; null leaves the contact fields for the person to type.
  final WorkEmailRepository? workEmail;

  /// The product asked about, if the request is for one.
  final CatalogProduct? product;

  /// The product page's form, rather than the profile's card.
  final bool itemShape;

  /// The product form's products when there is no single [product] (the RFQ list's), each with its quantity; shown as
  /// they are, never edited here.
  final List<QuoteItem> items;

  /// Further suppliers the product form's request goes to, privately to each (the RFQ list's).
  final List<QuoteRecipient> alsoTo;

  final scope = TextEditingController();
  final notes = TextEditingController();
  final TextEditingController quantity;

  /// The own mobile, asked by the product form when the profile has none.
  final phone = TextEditingController();

  /// The card's contact.
  final name = TextEditingController();
  final contactPhone = TextEditingController();
  final company = TextEditingController();

  /// The product form's own fields.
  final title = TextEditingController();
  final city = TextEditingController();
  final budget = TextEditingController();
  final description = TextEditingController();

  CatalogService? _service;
  List<CatalogService>? _options;
  QuoteMode _mode;
  QuoteTimeline _timeline = QuoteTimeline.immediate;
  bool? _needsPhone;
  bool _sending = false;

  /// The company the person acts for (null: none, or not known); a company cannot ask its own listing for a quote.
  String? _myCompanyId;
  SenderProfile? _sender;

  /// The sender was asked for (read or not): until then nobody knows whether the person acts for a company.
  bool _senderAsked = false;
  bool _askWorkEmail = false;
  WorkEmailController? _email;
  List<CategoryNode>? _categories;
  String _category = '';
  DateTime? _dueDate;
  String? _error;
  String? _quantityProblem;
  String? _phoneProblem;
  String? _nameProblem;
  String? _contactPhoneProblem;
  String? _companyProblem;
  String? _notesProblem;
  String? _titleProblem;
  String? _budgetProblem;
  String? _dueProblem;
  String? _emailProblem;
  QuoteSent? _sent;
  bool _disposed = false;

  /// The listing is the one of the company the person acts for: a company does not ask itself for a quote, so the
  /// sheet says so in place of the form (the website's profile does the same). A request that also goes to other
  /// suppliers is sent to them (the API leaves the own listing out).
  bool get ownListing => _myCompanyId != null && _myCompanyId == supplier.companyId && alsoTo.isEmpty;

  /// Every supplier the request goes to, each once: this one, then [alsoTo].
  List<QuoteRecipient> get recipients => [
    QuoteRecipient(id: supplier.id, name: supplier.name),
    for (final (i, r) in alsoTo.indexed)
      if (r.id != supplier.id && !alsoTo.take(i).any((o) => o.id == r.id)) r,
  ];

  /// Who is looking: the owner's and an ineligible member's note replace the form.
  QuoteViewer get viewer => quoteViewerOf(_sender, _myCompanyId, supplier);

  /// The sender as read (null until read, or when it could not be).
  SenderProfile? get sender => _sender;

  /// The card's tab.
  QuoteMode get mode => _mode;

  /// The service the request names: the one chosen, else the supplier's first.
  CatalogService? get service => _service ?? _options?.firstOrNull;

  /// The supplier's services to choose from, once known (null while they load).
  List<CatalogService>? get options => _options;
  QuoteTimeline get timeline => _timeline;

  /// Whether to ask for the member's own mobile (the product form): their profile has none.
  bool get needsPhone => _needsPhone ?? false;

  /// Acting for no company: the request names the company it is for and needs a proven work email.
  bool get needsWorkEmail => _askWorkEmail || (_sender?.needsWorkEmail ?? false);

  /// The sender could not be read, so whether they act for a company is not known.
  bool get senderUnknown => _sender == null && (workEmail == null || _senderAsked);

  /// "Requested for Company" is asked: always on the card; on the product form of someone acting for no company, and
  /// of a sender not known, since the API asks such a person for it ("Name the company you are posting for.").
  bool get asksCompany => !itemShape || needsWorkEmail || senderUnknown;

  /// The work email field's state, while [needsWorkEmail].
  WorkEmailController? get workEmailField => _email;

  /// The work email is proven.
  bool get workEmailVerified => _email?.verified ?? false;

  /// The product form's top-level categories (null while they load).
  List<CategoryNode>? get categories => _categories;

  /// The product form's category key ('' is "Any / Not Sure").
  String get category => _category;

  /// The category's name, or null for any.
  String? get categoryName =>
      _category.isEmpty ? null : (_categories?.where((c) => c.key == _category).firstOrNull?.name ?? _category);
  DateTime? get dueDate => _dueDate;
  bool get sending => _sending;

  /// The API's own refusal, for the line above the button.
  String? get error => _error;
  String? get quantityProblem => _quantityProblem;
  String? get phoneProblem => _phoneProblem;
  String? get nameProblem => _nameProblem;
  String? get contactPhoneProblem => _contactPhoneProblem;
  String? get companyProblem => _companyProblem;
  String? get notesProblem => _notesProblem;
  String? get titleProblem => _titleProblem;
  String? get budgetProblem => _budgetProblem;
  String? get dueProblem => _dueProblem;
  String? get emailProblem => _emailProblem;

  /// Set once the request was sent.
  QuoteSent? get sent => _sent;

  /// After a refused send: the first field that says why, in the order the form draws them, else `'error'` for the
  /// API's line above the button; null when nothing was refused. The sheet brings it into view.
  String? get firstProblem {
    final email = _emailProblem ?? (needsWorkEmail && !workEmailVerified ? _email?.refusal : null);
    final order = itemShape
        ? [
            ('quantity', _quantityProblem),
            ('title', _titleProblem),
            ('budget', _budgetProblem),
            ('due', _dueProblem),
            ('phone', _phoneProblem),
            ('company', _companyProblem),
            ('email', email),
          ]
        : [
            ('name', _nameProblem),
            ('contactPhone', _contactPhoneProblem),
            ('company', _companyProblem),
            ('email', email),
            ('notes', _notesProblem),
          ];
    for (final (field, problem) in order) {
      if (problem != null) return field;
    }
    return _error == null ? null : 'error';
  }

  @override
  void dispose() {
    _disposed = true;
    for (final c in [scope, notes, quantity, phone, name, contactPhone, company, title, city, budget, description]) {
      c.dispose();
    }
    _email?.dispose();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Reads what the form needs: whether to ask for a number, who is sending (to fill in the contact and to know
  /// whether a work email is needed), the supplier's services for the card, the categories for the product form. A
  /// part that cannot be read is left out: the person types it, and the API decides when the request is sent.
  Future<void> load() async {
    final sender = workEmail?.sender();
    await Future.wait([
      repository.hasPhone().then((has) => _needsPhone = !has).catchError((_) => false),
      repository.myCompanyId().then((id) => _myCompanyId = id).catchError((_) => null),
      // The card offers the supplier's services whatever it was opened about (a product's Enquiry included).
      if (_options == null && !itemShape)
        repository
            .servicesOf(supplier.companyId)
            .then((rows) => _options = rows)
            .catchError((_) => _options = const <CatalogService>[]),
      if (itemShape)
        repository
            .categories()
            .then((rows) => _categories = rows)
            .catchError((_) => _categories = const <CategoryNode>[]),
      if (sender != null) sender.then(_adoptSender).catchError((_) {}).whenComplete(() => _senderAsked = true),
    ]);
    _notify();
  }

  /// Reads the sender once more, when it could not be read before: whether the person acts for a company decides what
  /// the form asks, so it is asked again before deciding rather than left to the API's refusal.
  Future<void> _readSenderAgain() async {
    final emails = workEmail;
    if (_sender != null || emails == null) return;
    try {
      _adoptSender(await emails.sender());
    } catch (_) {
      // Still unknown: Requested for Company stays on the form, and the API decides.
    }
  }

  void _adoptSender(SenderProfile s) {
    _sender = s;
    if (name.text.trim().isEmpty) name.text = s.name;
    if (contactPhone.text.trim().isEmpty) contactPhone.text = s.phone ?? '';
    if (company.text.trim().isEmpty) company.text = s.companyName ?? '';
    if (s.needsWorkEmail) _workEmailField(saved: s.workEmail, verified: s.workEmailVerified);
  }

  WorkEmailController? _workEmailField({String? saved, bool verified = false}) {
    final repo = workEmail;
    if (repo == null) return null;
    final field = _email;
    if (field != null) return field;
    return _email = WorkEmailController(repository: repo, saved: saved, verified: verified, onVerified: _verified)
      ..addListener(_notify);
  }

  void _verified(String address) {
    _emailProblem = null;
    _notify();
  }

  void pickMode(QuoteMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _notesProblem = null;
    _notify();
  }

  void pickService(CatalogService? service) {
    _service = service;
    _notify();
  }

  void pickTimeline(QuoteTimeline timeline) {
    _timeline = timeline;
    _notify();
  }

  void pickCategory(String? key) {
    _category = key ?? '';
    _notify();
  }

  void pickDueDate(DateTime? day) {
    _dueDate = day == null ? null : DateTime(day.year, day.month, day.day);
    _dueProblem = null;
    _notify();
  }

  /// The request as it would be sent.
  QuoteRequest build() {
    final company = asksCompany ? this.company.text.trim() : '';
    if (itemShape) {
      final b = parseRupees(budget.text);
      return QuoteRequest(
        vendorId: supplier.id,
        supplierName: supplier.name,
        product: product,
        quantity: product == null ? null : int.tryParse(quantity.text.trim()),
        items: product == null ? items : const [],
        alsoTo: [for (final r in recipients.skip(1)) r.id],
        phone: needsPhone ? phone.text : null,
        mode: QuoteMode.enquiry,
        companyName: company,
        typedTitle: title.text,
        typedDescription: description.text,
        category: _category.isEmpty ? null : _category,
        city: city.text,
        budget: b == null || b.isNaN ? null : b,
        dueDate: _dueDate,
      );
    }
    final typedPhone = contactPhone.text.trim();
    return QuoteRequest(
      vendorId: supplier.id,
      supplierName: supplier.name,
      service: service,
      product: product,
      scope: _mode == QuoteMode.rfq ? scope.text : '',
      timeline: _timeline,
      notes: notes.text,
      quantity: product == null ? null : int.tryParse(quantity.text.trim()),
      mode: _mode,
      contactName: name.text.trim(),
      contactPhone: normalizePhone(typedPhone) ?? typedPhone,
      companyName: company,
    );
  }

  void _check() {
    _quantityProblem = null;
    _phoneProblem = null;
    _nameProblem = null;
    _contactPhoneProblem = null;
    _companyProblem = null;
    _notesProblem = null;
    _titleProblem = null;
    _budgetProblem = null;
    _dueProblem = null;
    _emailProblem = null;
    if (itemShape) {
      if (product != null) _quantityProblem = quantityIssue(quantity.text);
      if (title.text.trim().isEmpty) _titleProblem = 'A title is required';
      _budgetProblem = rupeeProblem(budget.text);
      final due = _dueDate;
      if (due != null && due.isBefore(todayIst(RfqClock.now()))) _dueProblem = 'This date has already passed';
      if (needsPhone) _phoneProblem = mobileIssue(phone.text);
    } else {
      if (name.text.trim().isEmpty) _nameProblem = 'Enter your name.';
      final typed = contactPhone.text.trim();
      _contactPhoneProblem = typed.isEmpty ? 'Enter a contact number.' : ownPhoneProblem(typed);
      if (_mode == QuoteMode.enquiry && notes.text.trim().isEmpty) _notesProblem = 'Describe what you need.';
    }
    if (needsWorkEmail) {
      if (company.text.trim().isEmpty) _companyProblem = 'Enter your company or organisation name';
      if (!workEmailVerified) _emailProblem = 'Confirm your business email with the code we send to it';
    }
  }

  bool get _hasProblem => [
    _quantityProblem,
    _phoneProblem,
    _nameProblem,
    _contactPhoneProblem,
    _companyProblem,
    _notesProblem,
    _titleProblem,
    _budgetProblem,
    _dueProblem,
    _emailProblem,
  ].any((p) => p != null);

  /// Checks what the API would, then sends. True when sent; otherwise [error] and the fields say why.
  Future<bool> submit() async {
    if (_sending) return false;
    _error = null;
    if (_sender == null && workEmail != null) {
      _sending = true;
      _notify();
      await _readSenderAgain();
      _sending = false;
    }
    if (viewer == QuoteViewer.ineligible) {
      _error = quoteIneligibleNote;
      _notify();
      return false;
    }
    _check();
    if (_hasProblem) {
      _notify();
      return false;
    }
    _sending = true;
    _notify();
    try {
      _sent = await repository.requestQuote(build());
      return true;
    } catch (e) {
      final failure = ApiError.from(e);
      if (failure.code == 'WORK_EMAIL_NEEDED') {
        // The API wants a proven work email: the field comes up (or says so again) with its sentence.
        _askWorkEmail = true;
        _workEmailField(saved: _sender?.workEmail)?.markUnverified(failure.message);
        if (_email == null) _error = failure.message;
      } else {
        _error = _worded(failure, ownListing: ownListing);
      }
      // The API asks for a number the profile lacks (or one it cannot read): the product form shows the field.
      if (itemShape &&
          failure.statusCode == 400 &&
          RegExp('mobile number|phone', caseSensitive: false).hasMatch(failure.message)) {
        _needsPhone = true;
      }
      return false;
    } finally {
      _sending = false;
      _notify();
    }
  }

  /// A refusal said for the person: the own listing's in its own words, a role that does not post with the form's
  /// note, anything else as the API worded it.
  static String _worded(ApiError e, {bool ownListing = false}) {
    // The API answers a company's request to its own listing with "No valid companies to invite.".
    if (ownListing && e.statusCode == 400 && e.message.toLowerCase().contains('no valid companies')) {
      return "This is your own company's listing. A company cannot request a quote from itself.";
    }
    if (e.statusCode == 403) {
      final said = e.message.trim().toLowerCase();
      if (said.isEmpty || said.contains('forbidden') || said.contains('insufficient role')) return quoteIneligibleNote;
    }
    return e.message.trim().isEmpty ? 'Could not send your quote request. Please try again.' : e.message;
  }
}
