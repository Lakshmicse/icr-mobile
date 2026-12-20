import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/marketplace/marketplace_styles.dart';
import 'package:icr_mobile/features/marketplace/quote_models.dart';

import 'helpers/fonts.dart';
import 'marketplace_quote_harness.dart';
import 'work_email_fakes.dart';

/// The profile's quote card as the website draws it (`SupplierQuoteCard`): the Enquiry and Quick RFQ Desk tabs, who to
/// call (filled in from the sender), the service, and on the RFQ tab the scope and the timeline. Someone acting for no
/// company names the company and proves a work email; a role that does not send quote requests reads why instead.

void main() {
  setUpAll(loadAppFonts);

  group('the card', () {
    testWidgets('has the Enquiry and Quick RFQ Desk tabs; the profile\'s button opens the RFQ tab', (tester) async {
      await openCard(tester, FakeWorkEmailRepository());
      expect(find.descendant(of: key('quote-tab-enquiry'), matching: find.text('Enquiry')), findsOneWidget);
      expect(find.descendant(of: key('quote-tab-rfq'), matching: find.text('Quick RFQ Desk')), findsOneWidget);
      expect(tabOn(tester, 'quote-tab-rfq'), isTrue);
      expect(tabOn(tester, 'quote-tab-enquiry'), isFalse);
      expect(key('quote-scope'), findsOneWidget);
      expect(find.text('Target Timeline'), findsOneWidget);
      for (final t in QuoteTimeline.values) {
        expect(key('timeline-${t.name}'), findsOneWidget);
      }
      expect(find.text('Within 90 Days'), findsOneWidget);
      expect(find.text('AMC Contract'), findsOneWidget);
    });

    testWidgets('a service opens the RFQ tab with that service chosen', (tester) async {
      final repo = await openSheet(tester, FakeWorkEmailRepository(), service: quoteDuct);
      expect(tabOn(tester, 'quote-tab-rfq'), isTrue);
      expect(find.descendant(of: key('quote-service'), matching: find.text('HVAC Duct Care')), findsOneWidget);
      await sendQuote(tester);
      expect(repo.quotes.single.service?.id, 'sv2');
      expect(repo.quotes.single.title, 'HVAC Duct Care — quote request');
    });

    testWidgets('Name, Contact No. and Company are filled in from the sender', (tester) async {
      await openCard(tester, FakeWorkEmailRepository(companyBuyer));
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Contact No.'), findsOneWidget);
      expect(find.text('Requested for Company'), findsOneWidget);
      expect(typed(tester, 'quote-name'), 'Priya Buyer');
      expect(typed(tester, 'quote-phone'), '9876543210');
      expect(typed(tester, 'quote-company'), 'Acme Facilities');
      expect(key('work-email'), findsNothing, reason: 'a buyer at a company proves nothing');
    });

    testWidgets('no "Not sure": the first service is chosen, and only the supplier\'s services are offered', (
      tester,
    ) async {
      await openCard(tester, FakeWorkEmailRepository());
      expect(find.textContaining('Not sure'), findsNothing);
      expect(find.descendant(of: key('quote-service'), matching: find.text('Drone Facade Cleaning')), findsOneWidget);
      await tester.tap(key('quote-service'));
      await tester.pumpAndSettle();
      expect(find.text('HVAC Duct Care'), findsWidgets);
      expect(find.textContaining('Not sure'), findsNothing);
    });

    testWidgets('the Enquiry tab hides the scope and the timeline and needs the Brief Requirement', (tester) async {
      final repo = await openCard(tester, FakeWorkEmailRepository());
      await tapKey(tester, 'quote-tab-enquiry');
      expect(tabOn(tester, 'quote-tab-enquiry'), isTrue);
      expect(key('quote-scope'), findsNothing);
      expect(find.text('Target Timeline'), findsNothing);
      expect(find.text('Brief Requirement'), findsOneWidget);
      await sendQuote(tester);
      expect(find.text('Describe what you need.'), findsOneWidget);
      expect(repo.quotes, isEmpty);

      await tester.enterText(key('quote-notes'), 'Quarterly facade wash, 14 floors.');
      await sendQuote(tester);
      final body = repo.quotes.single.toJson();
      expect(body['title'], 'Drone Facade Cleaning — enquiry');
      expect(body['description'], 'Quarterly facade wash, 14 floors.');
      expect(body['contactName'], 'Priya Buyer');
      expect(body['contactPhone'], '+919876543210');
      expect(body['companyName'], 'Acme Facilities');
      expect(body.containsKey('phone'), isFalse);
      expect(body['vendorIds'], ['v1']);
      expect(key('quote-sent'), findsOneWidget);
    });

    testWidgets('a supplier with no services: the enquiry is titled for the supplier', (tester) async {
      final repo = await openCard(tester, FakeWorkEmailRepository(), repo: quoteRepo(services: const []));
      expect(key('quote-service'), findsNothing);
      await tapKey(tester, 'quote-tab-enquiry');
      await tester.enterText(key('quote-notes'), 'A site visit next week.');
      await sendQuote(tester);
      expect(repo.quotes.single.title, 'Enquiry — Vikasha Aero Tech');
    });

    testWidgets('the RFQ tab writes the scope and the timeline into the description', (tester) async {
      final repo = await openCard(tester, FakeWorkEmailRepository());
      await tester.enterText(key('quote-scope'), '14 towers');
      await tapKey(tester, 'timeline-within90');
      await tester.enterText(key('quote-notes'), 'Night shifts only.');
      await sendQuote(tester);
      final body = repo.quotes.single.toJson();
      expect(body['title'], 'Drone Facade Cleaning — quote request');
      expect(body['description'], 'Scope: 14 towers\nTimeline: Within 90 days\nNight shifts only.');
      expect(body['category'], 'FACILITY_MANAGEMENT');
      expect(body['subcategory'], 'HOUSEKEEPING');
    });

    testWidgets('an empty Name or Contact No. is refused before the API is asked', (tester) async {
      final repo = await openCard(tester, FakeWorkEmailRepository());
      await tester.enterText(key('quote-name'), '');
      await tester.enterText(key('quote-phone'), '');
      await sendQuote(tester);
      expect(find.text('Enter your name.'), findsOneWidget);
      expect(find.text('Enter a contact number.'), findsOneWidget);
      expect(repo.quotes, isEmpty);

      await tester.enterText(key('quote-name'), 'Priya Buyer');
      await tester.enterText(key('quote-phone'), '12345');
      await sendQuote(tester);
      expect(find.text('Enter your name.'), findsNothing);
      expect(find.text('Enter a contact number.'), findsNothing);
      expect(find.byKey(const ValueKey('quote-phone')), findsOneWidget);
      expect(repo.quotes, isEmpty, reason: 'a number that is not one is refused too');
    });

    testWidgets('there is no Create a Company anywhere', (tester) async {
      final repo = quoteRepo()..failing['requestQuote'] = ApiError('Forbidden resource', statusCode: 403);
      await openCard(tester, FakeWorkEmailRepository(personalVerified), repo: repo);
      expect(key('quote-create-company'), findsNothing);
      await sendQuote(tester);
      expect(key('quote-create-company'), findsNothing);
      expect(find.text('Create a Company'), findsNothing);
    });
  });

  group('acting for no company', () {
    testWidgets('Company is asked and the work email is proven in place before it sends', (tester) async {
      final emails = FakeWorkEmailRepository(personalSender);
      final repo = await openCard(tester, emails);
      expect(typed(tester, 'quote-company'), '');
      expect(key('work-email'), findsOneWidget);
      expect(key('work-email-input'), findsOneWidget);

      await sendQuote(tester);
      expect(find.text('Enter your company or organisation name'), findsOneWidget);
      expect(find.text('Confirm your business email with the code we send to it'), findsOneWidget);
      expect(repo.quotes, isEmpty);

      await tester.enterText(key('quote-company'), 'Zenith Hospitals');
      await tester.enterText(key('work-email-input'), 'pooja@zenith.in');
      await tester.pump();
      await tapKey(tester, 'work-email-send');
      expect(emails.sent, ['pooja@zenith.in']);
      await tapKey(tester, 'testCode.use');
      expect(key('work-email-verified'), findsOneWidget);
      expect(find.text('Confirm your business email with the code we send to it'), findsNothing);

      await sendQuote(tester);
      final body = repo.quotes.single.toJson();
      expect(body['companyName'], 'Zenith Hospitals');
      expect(body['contactName'], 'Pooja Professional');
      expect(body['contactPhone'], '+919800000001');
    });

    testWidgets('the work email reads like the fields around it: no star, the sheet\'s label and box', (tester) async {
      await openCard(tester, FakeWorkEmailRepository(personalSender));
      expect(find.textContaining('*'), findsNothing);
      expect(tester.widget<Text>(find.text('Work Email')).style, MartText.sheetSection);
      expect(tester.widget<Text>(find.text('Name')).style, MartText.sheetSection);
      final box = tester.widget<TextField>(key('work-email-input')).decoration!;
      final name = tester.widget<TextField>(key('quote-name')).decoration!;
      expect(box.enabledBorder, name.enabledBorder);
      expect(box.filled, name.filled);
      expect(
        tester.widget<TextField>(key('work-email-input')).style,
        tester.widget<TextField>(key('quote-name')).style,
      );
    });

    testWidgets('an address on file but not proven: Verify sends the code to it', (tester) async {
      final emails = FakeWorkEmailRepository(personalUnverified);
      await openCard(tester, emails);
      expect(find.text('pooja@zenithhospitals.in'), findsOneWidget);
      expect(key('work-email-unverified'), findsOneWidget);
      await tapKey(tester, 'work-email-verify');
      expect(emails.sent, ['pooja@zenithhospitals.in']);
    });

    testWidgets('the API\'s WORK_EMAIL_NEEDED brings the field up with its sentence, keeping what was typed', (
      tester,
    ) async {
      const said = 'Confirm your work email before you send an enquiry.';
      final emails = FakeWorkEmailRepository(companyBuyer)..failSender = ApiError('offline');
      final repo = quoteRepo()..failing['requestQuote'] = ApiError(said, statusCode: 403, code: 'WORK_EMAIL_NEEDED');
      await openCard(tester, emails, repo: repo);
      expect(key('work-email'), findsNothing, reason: 'the sender could not be read, so nothing asked it');
      await tester.enterText(key('quote-name'), 'Pooja Professional');
      await tester.enterText(key('quote-phone'), '+91 98000 00001');
      // The API asks for the company before the work email ("Name the company you are posting for." first).
      await tester.enterText(key('quote-company'), 'Zenith Hospitals');
      await tester.enterText(key('quote-scope'), '14 towers');
      await tester.enterText(key('quote-notes'), 'Night shifts only.');
      await sendQuote(tester);

      expect(key('work-email'), findsOneWidget);
      expect(find.text(said), findsOneWidget);
      expect(key('quote-error'), findsNothing, reason: 'the field says it, once');
      expect(typed(tester, 'quote-scope'), '14 towers');
      expect(typed(tester, 'quote-notes'), 'Night shifts only.');
      expect(typed(tester, 'quote-company'), 'Zenith Hospitals');
      expect(key('quote-sent'), findsNothing);
      expect(emails.senderReads, 2, reason: 'the sender is read again before sending, while it is not known');
    });
  });

  group('on a small phone, where the card is taller than the sheet', () {
    // The keyboard is still up from typing Brief Requirement: the reader is at the foot of the card.
    void keyboardUp(WidgetTester tester) => tester.view.viewInsets = const FakeViewPadding(bottom: 280);

    testWidgets('a field refused far above the button is brought into view', (tester) async {
      final repo = await openCard(tester, FakeWorkEmailRepository(), size: smallPhone);
      keyboardUp(tester);
      await tester.enterText(key('quote-name'), '');
      await scrollSheetTo(tester, key('quote-notes'));
      await tester.enterText(key('quote-notes'), 'Night shifts only.');
      expect(key('quote-name').hitTestable(), findsNothing, reason: 'the reader is down at Brief Requirement');
      await sendQuote(tester);
      expect(repo.quotes, isEmpty);
      expect(key('quote-name').hitTestable(), findsOneWidget);
      expect(find.text('Enter your name.'), findsOneWidget);
    });

    testWidgets('the API\'s WORK_EMAIL_NEEDED brings the work email field into view', (tester) async {
      // The app read a buyer at a company, but the API acts on the account as it is now: no company, no proven email.
      const said = 'Confirm your work email before you send an enquiry.';
      final repo = quoteRepo()..failing['requestQuote'] = ApiError(said, statusCode: 403, code: 'WORK_EMAIL_NEEDED');
      await openCard(tester, FakeWorkEmailRepository(companyBuyer), repo: repo, size: smallPhone);
      keyboardUp(tester);
      await scrollSheetTo(tester, key('quote-notes'));
      await tester.enterText(key('quote-notes'), 'Night shifts only.');
      await sendQuote(tester);
      expect(repo.quotes, hasLength(1));
      expect(key('work-email-verify').hitTestable(), findsOneWidget);
      expect(find.text(said).hitTestable(), findsOneWidget);
    });

    testWidgets('at a large font size the timeline buttons grow with their words', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openSheet(tester, FakeWorkEmailRepository(), size: smallPhone);
      await scrollSheetTo(tester, key('timeline-amc'));
      for (final t in QuoteTimeline.values) {
        final words = tester.renderObject<RenderParagraph>(
          find.descendant(of: key('timeline-${t.name}'), matching: find.text(t.chip)),
        );
        expect(
          words.size.height,
          greaterThanOrEqualTo(words.getMaxIntrinsicHeight(words.size.width) - 0.5),
          reason: '"${t.chip}" is cut short',
        );
      }
    });
  });

  group('who may not send one', () {
    testWidgets('a recruiter at a company reads why, and has no button', (tester) async {
      final repo = await openCard(tester, FakeWorkEmailRepository(companyRecruiter));
      expect(key('quote-ineligible'), findsOneWidget);
      expect(find.text('Quote requests are sent from buyer and company accounts.'), findsOneWidget);
      expect(key('quote-send'), findsNothing);
      expect(key('quote-name'), findsNothing);
      expect(repo.quotes, isEmpty);
    });

    testWidgets('a 403 the API words as a role is read as the same note', (tester) async {
      final repo = quoteRepo()..failing['requestQuote'] = ApiError('Insufficient role permissions', statusCode: 403);
      await openCard(tester, FakeWorkEmailRepository(), repo: repo);
      await sendQuote(tester);
      expect(find.text('Insufficient role permissions'), findsNothing);
      expect(find.text(quoteIneligibleNote), findsOneWidget);
    });
  });

  group('opened by a lead\'s screen', () {
    testWidgets('enquiryAbout opens the Enquiry tab with the words started', (tester) async {
      final repo = await openSheet(tester, FakeWorkEmailRepository(), enquiryAbout: 'Drone Kit');
      expect(tabOn(tester, 'quote-tab-enquiry'), isTrue);
      expect(typed(tester, 'quote-notes'), 'Enquiry about Drone Kit: ');
      await sendQuote(tester);
      expect(repo.quotes.single.description, 'Enquiry about Drone Kit:');
    });

    testWidgets('a mode chooses the tab', (tester) async {
      await openSheet(tester, FakeWorkEmailRepository(), mode: QuoteMode.enquiry);
      expect(tabOn(tester, 'quote-tab-enquiry'), isTrue);
      expect(key('quote-scope'), findsNothing);
    });

    testWidgets('a product with a mode opens the card, with the supplier\'s services to choose from', (tester) async {
      final repo = await openSheet(tester, FakeWorkEmailRepository(), product: quoteTerminal, mode: QuoteMode.enquiry);
      expect(tabOn(tester, 'quote-tab-enquiry'), isTrue);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.descendant(of: key('quote-service'), matching: find.text('Drone Facade Cleaning')), findsOneWidget);
      await tester.enterText(key('quote-notes'), 'Six for the gates.');
      await sendQuote(tester);
      expect(repo.quotes.single.title, 'Biometric Access Terminal — enquiry');
    });
  });
}
