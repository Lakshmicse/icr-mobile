import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/marketplace/marketplace_navigation.dart';
import 'package:icr_mobile/features/marketplace/quote_models.dart';
import 'package:icr_mobile/features/marketplace/widgets/supplier_card.dart';

import 'helpers/fonts.dart';
import 'marketplace_fakes.dart';
import 'marketplace_harness.dart';
import 'marketplace_quote_harness.dart';
import 'work_email_fakes.dart';

/// The request-a-quote sheet: what it asks, what it refuses before the API does, what it sends (`POST /rfq`, a private
/// requirement for one supplier), and that a refusal never costs the member what they typed. The card's tabs and the
/// work email are in `marketplace_quote_card_test.dart`, the product form in `marketplace_quote_item_test.dart`, and
/// the real API's answer to the same request in `test/live/marketplace_live_test.dart`.

Future<void> pickService(WidgetTester tester, String name) async {
  await tester.tap(key('quote-service'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('the request as it is sent', () {
    test('the Quick RFQ Desk with no service: the title names the supplier, the description holds the timeline', () {
      const r = QuoteRequest(vendorId: 'v9', supplierName: 'Vikasha Aero Tech');
      expect(r.mode, QuoteMode.rfq);
      expect(r.title, 'Quote request — Vikasha Aero Tech');
      expect(r.description, 'Timeline: Immediate');
      expect(r.toJson(), {
        'kind': 'ENQUIRY',
        'status': 'PUBLISHED',
        'visibility': 'TARGETED',
        'title': 'Quote request — Vikasha Aero Tech',
        'description': 'Timeline: Immediate',
        'vendorIds': ['v9'],
      });
    });

    test('an enquiry is its notes, titled "— enquiry", with who to call', () {
      const r = QuoteRequest(
        vendorId: 'v9',
        supplierName: 'Vikasha Aero Tech',
        mode: QuoteMode.enquiry,
        scope: 'never sent',
        notes: ' Quarterly facade wash. ',
        contactName: ' Priya Buyer ',
        contactPhone: '+919876543210',
        companyName: ' Acme Facilities ',
      );
      expect(r.title, 'Enquiry — Vikasha Aero Tech');
      expect(r.description, 'Quarterly facade wash.');
      final body = r.toJson();
      expect(body['contactName'], 'Priya Buyer');
      expect(body['contactPhone'], '+919876543210');
      expect(body['companyName'], 'Acme Facilities');
      expect(body.containsKey('phone'), isFalse);
      expect(
        const QuoteRequest(vendorId: 'v', supplierName: 'X', mode: QuoteMode.enquiry, service: quoteFacade).title,
        'Drone Facade Cleaning — enquiry',
      );
      expect(
        const QuoteRequest(
          vendorId: 'v',
          supplierName: 'X',
          mode: QuoteMode.enquiry,
        ).toJson().containsKey('description'),
        isFalse,
        reason: 'nothing typed, nothing sent',
      );
    });

    test('a service on the RFQ tab: its name titles it and its taxonomy keys go in the category fields', () {
      const r = QuoteRequest(
        vendorId: 'v9',
        supplierName: 'X',
        service: quoteFacade,
        scope: '  50,000 sq ft  ',
        timeline: QuoteTimeline.amc,
        notes: ' Night shifts only. ',
      );
      expect(r.title, 'Drone Facade Cleaning — quote request');
      expect(r.description, 'Scope: 50,000 sq ft\nTimeline: AMC contract\nNight shifts only.');
      final body = r.toJson();
      expect(body['category'], 'FACILITY_MANAGEMENT');
      expect(body['subcategory'], 'HOUSEKEEPING');
      expect(body.containsKey('items'), isFalse);
    });

    test('the four timelines: the stored words and the chips', () {
      expect(QuoteTimeline.values.map((t) => t.label), [
        'Immediate',
        'Within 30 days',
        'Within 90 days',
        'AMC contract',
      ]);
      expect(QuoteTimeline.values.map((t) => t.chip), [
        'Immediate',
        'Within 30 Days',
        'Within 90 Days',
        'AMC Contract',
      ]);
    });

    test('a product is the requirement\'s one line item, with its quantity and unit, and no category guessed', () {
      const r = QuoteRequest(
        vendorId: 'v9',
        supplierName: 'X',
        product: quoteTerminal,
        quantity: 12,
        timeline: QuoteTimeline.within30,
      );
      final body = r.toJson();
      expect(body['title'], 'Biometric Access Terminal — quote request');
      expect(body['items'], [
        {'name': 'Biometric Access Terminal', 'quantity': 12, 'unit': 'piece'},
      ]);
      expect(body.containsKey('category'), isFalse);
      expect(body['description'], 'Timeline: Within 30 days');
    });

    test('the product form: its title is what was typed, and a phone is sent only when there is one', () {
      QuoteRequest item({String? phone}) =>
          QuoteRequest(vendorId: 'v', supplierName: 'X', typedTitle: ' Guards ', phone: phone);
      expect(item().title, 'Guards');
      expect(item(phone: '  +91 98765 43210 ').toJson()['phone'], '+91 98765 43210');
      expect(item(phone: '  ').toJson().containsKey('phone'), isFalse);
      expect(item().toJson().containsKey('phone'), isFalse);
    });

    test('a long name never makes a title the API refuses (200 characters at most)', () {
      expect(QuoteRequest(vendorId: 'v', supplierName: 'S' * 400).title.length, QuoteLimits.title);
      expect(
        QuoteRequest(vendorId: 'v', supplierName: 'S' * 400, mode: QuoteMode.enquiry).title.length,
        QuoteLimits.title,
      );
    });

    test('the quantity and the mobile are checked the way the API checks them', () {
      expect(quantityIssue(''), isNotNull);
      expect(quantityIssue('abc'), 'Enter a whole number.');
      expect(quantityIssue('1.5'), 'Enter a whole number.');
      expect(quantityIssue('0'), 'Enter a number from 1 to 1,000,000.');
      expect(quantityIssue('1000001'), 'Enter a number from 1 to 1,000,000.');
      expect(quantityIssue('1'), isNull);
      expect(quantityIssue(' 1000000 '), isNull);
      expect(mobileIssue(''), startsWith('Add a mobile number'));
      expect(mobileIssue('12345'), startsWith('Enter a valid mobile number'));
      expect(mobileIssue('+91 98765 43210'), isNull);
    });
  });

  group('the form', () {
    testWidgets('opens from the profile\'s Request for Quote, private to the supplier, and asks only what it needs', (
      tester,
    ) async {
      final repo = await openCard(tester, FakeWorkEmailRepository());
      expect(find.text('Sent privately to Vikasha Aero Tech.'), findsOneWidget);
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Contact No.'), findsOneWidget);
      expect(find.text('Requested for Company'), findsOneWidget);
      expect(find.text('Required Service'), findsOneWidget);
      expect(find.textContaining('Not sure'), findsNothing);
      expect(find.text('Project Scope or Area'), findsOneWidget);
      expect(find.text('Target Timeline'), findsOneWidget);
      expect(find.text('Brief Requirement'), findsOneWidget);
      expect(find.text('Submit'), findsOneWidget);
      // The card asks a contact number of everyone, so it never asks the profile's own mobile.
      expect(find.text('Mobile Number'), findsNothing);
      expect(repo.calls, containsAll(['hasPhone', 'servicesOf']));
    });

    testWidgets('sent with nothing else filled in: the first service, now, then a confirmation', (tester) async {
      final repo = await openCard(tester, FakeWorkEmailRepository());
      await sendQuote(tester);
      final q = repo.quotes.single;
      expect(q.vendorId, 'v1');
      expect(q.service?.id, 'sv1');
      expect(q.title, 'Drone Facade Cleaning — quote request');
      expect(q.timeline, QuoteTimeline.immediate);
      expect(key('quote-sent'), findsOneWidget);
      expect(find.text('Request Sent'), findsOneWidget);
      expect(find.textContaining('Vikasha Aero Tech has received your request'), findsOneWidget);
    });

    testWidgets('a chosen service, the scope, a timeline and the notes all go in the request', (tester) async {
      final repo = await openCard(tester, FakeWorkEmailRepository());
      await pickService(tester, 'HVAC Duct Care');
      await tester.enterText(key('quote-scope'), '14 towers, 600,000 sq ft');
      await tapKey(tester, 'timeline-amc');
      await tester.enterText(key('quote-notes'), 'Night shifts only.');
      await sendQuote(tester);

      final q = repo.quotes.single;
      expect(q.service?.id, 'sv2');
      expect(q.scope, '14 towers, 600,000 sq ft');
      expect(q.timeline, QuoteTimeline.amc);
      expect(q.toJson()['subcategory'], 'HVAC');
      expect(q.description, 'Scope: 14 towers, 600,000 sq ft\nTimeline: AMC contract\nNight shifts only.');
    });

    testWidgets('a service opens the card for that service', (tester) async {
      final repo = await openSheet(tester, FakeWorkEmailRepository(), service: quoteFacade);
      expect(find.descendant(of: key('quote-service'), matching: find.text('Drone Facade Cleaning')), findsOneWidget);
      await sendQuote(tester);
      expect(repo.quotes.single.title, 'Drone Facade Cleaning — quote request');
    });

    testWidgets('a product opens the product form: a quantity that must be a whole number up to a million, its unit', (
      tester,
    ) async {
      final repo = await openSheet(tester, FakeWorkEmailRepository(), product: quoteTerminal);
      expect(find.text('Biometric Access Terminal'), findsWidgets);
      expect(find.text('₹18,500 / piece'), findsWidgets);
      expect(find.text('Project Scope or Area'), findsNothing);
      expect(find.text('Send Request'), findsOneWidget);

      const refused = {
        '': 'Enter the quantity you need.',
        '0': 'Enter a number from 1 to 1,000,000.',
        '2.5': 'Enter a whole number.',
        '1000001': 'Enter a number from 1 to 1,000,000.',
        'ten': 'Enter a whole number.',
      };
      for (final entry in refused.entries) {
        await tester.enterText(key('quote-quantity'), entry.key);
        await sendQuote(tester);
        expect(find.text(entry.value), findsOneWidget, reason: 'quantity "${entry.key}"');
        expect(repo.quotes, isEmpty, reason: 'quantity "${entry.key}" is refused before the API is asked');
      }

      await tester.enterText(key('quote-quantity'), '24');
      await sendQuote(tester);
      expect(repo.quotes.single.toJson()['items'], [
        {'name': 'Biometric Access Terminal', 'quantity': 24, 'unit': 'piece'},
      ]);
    });
  });

  group('the mobile number, on the product form', () {
    testWidgets('asked when the profile has none, refused when short, sent and saved when good', (tester) async {
      final repo = await openSheet(
        tester,
        FakeWorkEmailRepository(),
        repo: quoteRepo()..phoneOnFile = false,
        product: quoteTerminal,
      );
      await reveal(tester, key('quote-phone'));
      expect(find.text('Mobile Number'), findsOneWidget);

      await sendQuote(tester);
      expect(find.text('Add a mobile number so the supplier can contact you.'), findsOneWidget);
      expect(repo.quotes, isEmpty);

      await tester.enterText(key('quote-phone'), '12345');
      await sendQuote(tester);
      expect(find.textContaining('Enter a valid mobile number'), findsOneWidget);
      expect(repo.quotes, isEmpty);

      await tester.enterText(key('quote-phone'), '+91 98765 43210');
      await sendQuote(tester);
      expect(repo.quotes.single.toJson()['phone'], '+91 98765 43210');
    });

    testWidgets('a profile that cannot be read: the API is asked, and its refusal for a number brings the field up', (
      tester,
    ) async {
      final repo = quoteRepo()..failing['hasPhone'] = ApiError('offline');
      await openSheet(tester, FakeWorkEmailRepository(), repo: repo, product: quoteTerminal);
      expect(find.text('Mobile Number'), findsNothing);
      repo.failing
        ..remove('hasPhone')
        ..['requestQuote'] = ApiError('Add a mobile number so the supplier can contact you.', statusCode: 400);
      await reveal(tester, key('quote-description'));
      await tester.enterText(key('quote-description'), 'Keep this text');
      await sendQuote(tester);
      await reveal(tester, key('quote-phone'));
      expect(find.text('Add a mobile number so the supplier can contact you.'), findsWidgets);
      expect(find.text('Mobile Number'), findsOneWidget);
      expect(find.text('Keep this text'), findsOneWidget);

      repo.failing.clear();
      await tester.enterText(key('quote-phone'), '+91 98765 43210');
      await sendQuote(tester);
      expect(repo.quotes.last.phone, '+91 98765 43210');
      expect(key('quote-sent'), findsOneWidget);
    });
  });

  group('when the API refuses', () {
    testWidgets('a member whose role does not send quote requests reads why, and keeps what they typed', (
      tester,
    ) async {
      final repo = quoteRepo()..failing['requestQuote'] = ApiError('Forbidden resource', statusCode: 403);
      await openCard(tester, FakeWorkEmailRepository(), repo: repo);
      await pickService(tester, 'HVAC Duct Care');
      await tester.enterText(key('quote-scope'), '14 towers');
      await tester.enterText(key('quote-notes'), 'Night shifts only.');
      await sendQuote(tester);

      expect(find.descendant(of: key('quote-error'), matching: find.text(quoteIneligibleNote)), findsOneWidget);
      expect(key('quote-create-company'), findsNothing);
      // Still the form, with every field as it was.
      expect(find.text('Request a Quote'), findsOneWidget);
      expect(find.text('14 towers'), findsOneWidget);
      expect(find.text('Night shifts only.'), findsOneWidget);
      expect(find.text('HVAC Duct Care'), findsWidgets);
      expect(repo.quotes, hasLength(1));

      // Trying again sends the same request.
      repo.failing.clear();
      await sendQuote(tester);
      expect(repo.quotes, hasLength(2));
      expect(repo.quotes.last.scope, '14 towers');
      expect(key('quote-sent'), findsOneWidget);
    });

    testWidgets('"Insufficient role permissions" is never shown as it is', (tester) async {
      final repo = quoteRepo()..failing['requestQuote'] = ApiError('Insufficient role permissions', statusCode: 403);
      await openCard(tester, FakeWorkEmailRepository(), repo: repo);
      await sendQuote(tester);
      expect(find.text('Insufficient role permissions'), findsNothing);
      expect(find.text(quoteIneligibleNote), findsOneWidget);
    });

    testWidgets('any other refusal is shown as the API worded it, and a later send leaves nothing behind', (
      tester,
    ) async {
      final repo = quoteRepo()
        ..failing['requestQuote'] = ApiError('You cannot invite your own company.', statusCode: 400);
      await openCard(tester, FakeWorkEmailRepository(), repo: repo);
      await sendQuote(tester);
      expect(find.text('You cannot invite your own company.'), findsOneWidget);

      // Nor is a 403 about something else, such as a suspended company, read as a role.
      repo.failing['requestQuote'] = ApiError('Your company is suspended.', statusCode: 403);
      await sendQuote(tester);
      expect(find.text('Your company is suspended.'), findsOneWidget);
      expect(find.text(quoteIneligibleNote), findsNothing);

      repo.failing.clear();
      await sendQuote(tester);
      expect(key('quote-sent'), findsOneWidget);
      expect(key('quote-error'), findsNothing);
    });

    testWidgets('a work email the API holds unproven is asked in the sheet, with its sentence', (tester) async {
      const said = 'Confirm your work email before you send an enquiry.';
      final repo = quoteRepo()..failing['requestQuote'] = ApiError(said, statusCode: 403, code: 'WORK_EMAIL_NEEDED');
      await openCard(tester, FakeWorkEmailRepository(personalVerified), repo: repo);
      await tester.enterText(key('quote-company'), 'Zenith Hospitals');
      await sendQuote(tester);
      await reveal(tester, key('work-email'));
      expect(find.descendant(of: key('work-email'), matching: find.text(said)), findsOneWidget);
      expect(key('work-email-unverified'), findsOneWidget);
      expect(typed(tester, 'quote-company'), 'Zenith Hospitals');
    });

    testWidgets('while it is sending the form cannot be sent twice', (tester) async {
      final gate = Completer<void>();
      final repo = quoteRepo()..quoteGate = gate;
      await openCard(tester, FakeWorkEmailRepository(), repo: repo);
      await tester.ensureVisible(key('quote-send'));
      await tester.tap(key('quote-send'));
      await tester.pump();
      expect(find.text('Sending…'), findsOneWidget);
      await tester.tap(key('quote-send'), warnIfMissed: false);
      await tester.pump();
      expect(repo.quotes, hasLength(1));
      gate.complete();
      await tester.pumpAndSettle();
      expect(key('quote-sent'), findsOneWidget);
    });
  });

  group('after it is sent', () {
    testWidgets('"View My Request" goes to the requirement: the lead\'s screen, else its page on the website', (
      tester,
    ) async {
      final opened = <String>[];
      await openCard(tester, FakeWorkEmailRepository(), navigation: MarketplaceNavigation(onOpenRfq: opened.add));
      await sendQuote(tester);
      await tapKey(tester, 'quote-view');
      expect(opened, ['rfq-1']);

      await tester.pumpWidget(const SizedBox());
      final links = RecordingLinks();
      await openCard(tester, FakeWorkEmailRepository(), links: links);
      await sendQuote(tester);
      await tester.tap(key('quote-view'));
      await tester.pump();
      expect(links.paths, ['/rfq/rfq-1']);
    });

    testWidgets('Done closes the sheet on the profile', (tester) async {
      await openCard(tester, FakeWorkEmailRepository());
      await sendQuote(tester);
      await tapKey(tester, 'quote-done');
      expect(find.text('Request Sent'), findsNothing);
      expect(find.text('Request for Quote (RFQ)'), findsOneWidget);
    });

    testWidgets(
      'the lead can take the request over: Request for Quote calls the screen with the supplier, no form is shown',
      (tester) async {
        final asked = <String>[];
        final mart = await pumpMart(
          tester,
          repo: quoteRepo(),
          size: const Size(390, 1000),
          navigation: MarketplaceNavigation(onRequestQuote: (s, {service, product}) => asked.add(s.id)),
        );
        await tester.tap(find.byType(SupplierCard).first);
        await tester.pumpAndSettle();
        await tester.tap(key('request-quote'));
        await tester.pumpAndSettle();
        expect(asked, ['v1']);
        expect(find.text('Request a Quote'), findsNothing);
        expect(mart.repo.calls, isNot(contains('hasPhone')));
      },
    );
  });
}
