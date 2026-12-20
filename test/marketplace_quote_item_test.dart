import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/marketplace/quote_models.dart';
import 'package:icr_mobile/features/rfq/rfq_links.dart' show RfqClock;

import 'helpers/fonts.dart';
import 'marketplace_fakes.dart';
import 'marketplace_quote_harness.dart';
import 'work_email_fakes.dart';

/// A product's quote form, the website's `RequestQuoteDialog`: who it goes to, the product with its quantity, then what
/// is needed, its category, city, budget and reply-by day, and the description. It sends a private enquiry with the
/// product as its line item.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => RfqClock.now = () => DateTime.utc(2026, 10, 25, 9));
  tearDown(RfqClock.reset);

  Future<SpyMarketplaceRepository> openItem(
    WidgetTester tester, {
    SpyMarketplaceRepository? repo,
    FakeWorkEmailRepository? emails,
  }) => openSheet(tester, emails ?? FakeWorkEmailRepository(), repo: repo, product: quoteTerminal);

  Future<void> pickDue(WidgetTester tester) async {
    await tapKey(tester, 'quote-due');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testWidgets('the product page opens it: one company, the product, its quantity and the title filled in', (
    tester,
  ) async {
    await openProfile(tester, FakeWorkEmailRepository());
    // The company page's Products tab (the older profile's Products & Services).
    final products = key('tab-products');
    await tester.tap(products.evaluate().isNotEmpty ? products : key('tab-catalog'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('product-p1'));
    await tester.pumpAndSettle();
    await tester.tap(key('product-p1'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'item-quote');
    expect(find.text('Sent privately to 1 company:'), findsOneWidget);
    expect(find.descendant(of: key('quote-to'), matching: find.text('Vikasha Aero Tech')), findsOneWidget);
    expect(key('quote-quantity'), findsOneWidget);
    expect(find.text('What Do You Need?'), findsOneWidget);
    expect(typed(tester, 'quote-title'), 'Biometric Access Terminal');
    expect(key('quote-tab-enquiry'), findsNothing, reason: 'the product form has no tabs');
    expect(find.text('Send Request'), findsOneWidget);
  });

  testWidgets('a cleared title, a negative budget and a past day are refused before the API is asked', (tester) async {
    final repo = await openItem(tester);
    await tester.enterText(key('quote-title'), '');
    await tester.enterText(key('quote-budget'), '-5');
    await pickDue(tester);
    expect(find.text('25 Oct 2026'), findsOneWidget);
    expect(find.text('Suppliers can respond until the end of this day'), findsOneWidget);
    // The day passes while the form is open.
    RfqClock.now = () => DateTime.utc(2026, 10, 27, 9);
    await sendQuote(tester);
    expect(find.text('A title is required'), findsOneWidget);
    expect(find.text('Cannot be negative'), findsOneWidget);
    expect(find.text('This date has already passed'), findsOneWidget);
    expect(repo.quotes, isEmpty);

    await tapKey(tester, 'quote-due-clear');
    expect(find.text('Select a date'), findsOneWidget);
  });

  testWidgets('the categories start with Any / Not Sure', (tester) async {
    await openItem(tester);
    expect(find.descendant(of: key('quote-category'), matching: find.text('Any / Not Sure')), findsOneWidget);
    await tapKey(tester, 'quote-category');
    final any = tester.getTopLeft(find.text('Any / Not Sure').last).dy;
    final security = tester.getTopLeft(find.text('Security Services').last).dy;
    expect(any, lessThan(security));
    await tester.tap(find.text('Security Services').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: key('quote-category'), matching: find.text('Security Services')), findsOneWidget);
  });

  testWidgets('what it sends: the typed fields, the day in India, the product as its line, one supplier', (
    tester,
  ) async {
    final repo = await openItem(tester);
    await tester.enterText(key('quote-quantity'), '6');
    await tester.enterText(key('quote-title'), 'Terminals for two gates');
    await tapKey(tester, 'quote-category');
    await tester.tap(find.text('Security Services').last);
    await tester.pumpAndSettle();
    await tester.enterText(key('quote-city'), 'Pune');
    await tester.enterText(key('quote-budget'), '1,20,000');
    await pickDue(tester);
    await tester.enterText(key('quote-description'), 'With installation and a year of support.');
    await sendQuote(tester);

    expect(repo.quotes.single.toJson(), {
      'kind': 'ENQUIRY',
      'status': 'PUBLISHED',
      'visibility': 'TARGETED',
      'title': 'Terminals for two gates',
      'description': 'With installation and a year of support.',
      'category': 'SECURITY',
      'city': 'Pune',
      'budget': 120000.0,
      'dueDate': '2026-10-25T18:29:59.999Z',
      'items': [
        {'name': 'Biometric Access Terminal', 'quantity': 6, 'unit': 'piece'},
      ],
      'vendorIds': ['v1'],
    });
    expect(key('quote-sent'), findsOneWidget);
  });

  testWidgets('the mobile is asked and sent only when the profile has none', (tester) async {
    var repo = await openItem(tester);
    expect(find.text('Mobile Number'), findsNothing);
    await sendQuote(tester);
    expect(repo.quotes.single.toJson().containsKey('phone'), isFalse);

    await tester.pumpWidget(const SizedBox());
    repo = await openItem(tester, repo: quoteRepo()..phoneOnFile = false);
    expect(find.text('Mobile Number'), findsOneWidget);
    await tester.enterText(key('quote-phone'), '+91 98765 43210');
    await sendQuote(tester);
    expect(repo.quotes.single.toJson()['phone'], '+91 98765 43210');
  });

  testWidgets('acting for no company: Company and the work email are asked here too', (tester) async {
    final emails = FakeWorkEmailRepository(personalSender);
    final repo = await openItem(tester, emails: emails);
    await scrollSheetTo(tester, key('work-email'));
    expect(find.text('Requested for Company'), findsOneWidget);
    expect(key('work-email'), findsOneWidget);
    // A tall screen, so the code and its button are not under the pinned send bar.
    tester.view.physicalSize = const Size(390, 2400);
    await tester.pumpAndSettle();
    await sendQuote(tester);
    expect(find.text('Enter your company or organisation name'), findsOneWidget);
    expect(find.text('Confirm your business email with the code we send to it'), findsOneWidget);
    expect(repo.quotes, isEmpty);

    await tester.enterText(key('quote-company'), 'Zenith Hospitals');
    await tester.enterText(key('work-email-input'), 'pooja@zenith.in');
    await tester.pump();
    await tapKey(tester, 'work-email-send');
    await tapKey(tester, 'testCode.use');
    await sendQuote(tester);
    expect(repo.quotes.single.toJson()['companyName'], 'Zenith Hospitals');
  });

  testWidgets('a buyer at a company is asked neither', (tester) async {
    await openItem(tester, emails: FakeWorkEmailRepository(companyBuyer));
    expect(key('quote-company'), findsNothing);
    expect(key('work-email'), findsNothing);
  });

  testWidgets('a sender who could not be read is read again before sending, and then asked what the API would ask', (
    tester,
  ) async {
    final emails = FakeWorkEmailRepository(personalSender)..failSender = ApiError('offline');
    final repo = await openItem(tester, emails: emails);
    emails.failSender = null;
    tester.view.physicalSize = const Size(390, 2400);
    await tester.pumpAndSettle();
    await sendQuote(tester);
    expect(emails.senderReads, 2);
    expect(repo.quotes, isEmpty, reason: 'acting for no company, with no company named and no proven email');
    expect(find.text('Enter your company or organisation name'), findsOneWidget);
    expect(key('work-email'), findsOneWidget);
  });

  testWidgets('a sender who cannot be read at all: Company is there to fill when the API asks for it', (tester) async {
    const said = 'Name the company you are posting for.';
    final emails = FakeWorkEmailRepository(personalSender)..failSender = ApiError('offline');
    final repo = quoteRepo()..failing['requestQuote'] = ApiError(said, statusCode: 400);
    await openItem(tester, emails: emails, repo: repo);
    tester.view.physicalSize = const Size(390, 2400);
    await tester.pumpAndSettle();
    expect(key('quote-company'), findsOneWidget, reason: 'nobody knows whether this person acts for a company');
    await sendQuote(tester);
    expect(find.descendant(of: key('quote-error'), matching: find.text(said)), findsOneWidget);

    repo.failing.clear();
    await tester.enterText(key('quote-company'), 'Zenith Hospitals');
    await sendQuote(tester);
    expect(repo.quotes.last.toJson()['companyName'], 'Zenith Hospitals');
  });

  testWidgets('several suppliers and products (the RFQ list): every company named, the products listed as they are', (
    tester,
  ) async {
    final repo = await openSheet(
      tester,
      FakeWorkEmailRepository(),
      items: const [
        QuoteItem(name: 'Biometric Access Terminal', quantity: 6, unit: 'piece'),
        QuoteItem(name: 'Turnstile', quantity: 1200),
      ],
      alsoTo: const [
        QuoteRecipient(id: 'v2', name: 'Guardian Security'),
        QuoteRecipient(id: 'v3', name: 'Shield FM'),
      ],
    );
    expect(find.text('Sent privately to 3 companies:'), findsOneWidget);
    for (final name in ['Vikasha Aero Tech', 'Guardian Security', 'Shield FM']) {
      expect(
        find.descendant(of: key('quote-to'), matching: find.text(name)),
        findsOneWidget,
        reason: name,
      );
    }
    expect(key('quote-tab-enquiry'), findsNothing, reason: 'the product form');
    expect(key('quote-quantity'), findsNothing, reason: 'each product keeps the quantity it was listed with');
    expect(find.descendant(of: key('quote-items'), matching: find.text('2 Products')), findsOneWidget);
    expect(find.descendant(of: key('quote-items'), matching: find.text('6 piece')), findsOneWidget);
    expect(find.descendant(of: key('quote-items'), matching: find.text('1,200')), findsOneWidget);
    expect(typed(tester, 'quote-title'), 'Biometric Access Terminal');

    await sendQuote(tester);
    final body = repo.quotes.single.toJson();
    expect(body['vendorIds'], ['v1', 'v2', 'v3']);
    expect(body['items'], [
      {'name': 'Biometric Access Terminal', 'quantity': 6, 'unit': 'piece'},
      {'name': 'Turnstile', 'quantity': 1200},
    ]);
    expect(body['title'], 'Biometric Access Terminal');
  });

  testWidgets('one supplier reads "1 company"', (tester) async {
    await openItem(tester);
    expect(find.text('Sent privately to 1 company:'), findsOneWidget);
    expect(key('quote-items'), findsNothing);
  });

  group('the request', () {
    test('sent to further suppliers too, each once', () {
      const r = QuoteRequest(vendorId: 'v1', supplierName: 'X', typedTitle: 'Guards', alsoTo: ['v2', 'v1', 'v3']);
      expect(r.toJson()['vendorIds'], ['v1', 'v2', 'v3']);
    });

    test('several products are sent as given', () {
      const r = QuoteRequest(
        vendorId: 'v1',
        supplierName: 'X',
        typedTitle: 'Access control',
        items: [
          QuoteItem(name: 'Biometric Access Terminal', quantity: 6, unit: 'piece'),
          QuoteItem(name: 'Turnstile', quantity: 2),
        ],
      );
      expect(r.toJson()['items'], [
        {'name': 'Biometric Access Terminal', 'quantity': 6, 'unit': 'piece'},
        {'name': 'Turnstile', 'quantity': 2},
      ]);
      expect(r.title, 'Access control');
    });
  });
}
