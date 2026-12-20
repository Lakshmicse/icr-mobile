import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/rfq/demo_rfq_repository.dart';
import 'package:icr_mobile/features/rfq/widgets/composer_parts.dart' show SectionCard;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:icr_mobile/features/rfq/post_rfq_controller.dart';
import 'package:icr_mobile/features/rfq/post_rfq_screen.dart';
import 'package:icr_mobile/features/rfq/rfq_detail_screen.dart';
import 'package:icr_mobile/features/rfq/rfq_links.dart';
import 'package:icr_mobile/features/rfq/rfq_models.dart';
import 'package:icr_mobile/features/rfq/rfq_rules.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/buttons.dart' show PrimaryButton;
import 'package:icr_mobile/features/work_email/work_email_repository.dart';

import 'helpers/fonts.dart';
import 'rfq_fakes.dart';
import 'work_email_fakes.dart';

/// Every control of the composer ("Post Requirement", the website's `/rfq/new` since 3 Nov 2026), tapped: the
/// kind, "Posting for", the details, the places, the service, the description and its Key Requirement Details
/// (`test/rfq_post_details_test.dart` has the rest of them), the files, the
/// supplier criteria, the dates, the progress card, the review, the send, the refusal that keeps what was typed, the
/// edit (where a draft, a title and a budget still show) and the copy. What the API does with the body is proved in
/// `test/live/rfq_live_test.dart`.
void main() {
  late FlakyRfqRepository repo;
  late RecordingRfqLinks links;
  final posted = <PostResult>[];

  setUpAll(loadAppFonts);
  setUp(() {
    RfqClock.now = () => DateTime.utc(2026, 10, 25, 9);
    repo = FlakyRfqRepository(now: RfqClock.now());
    links = RecordingRfqLinks();
    posted.clear();
  });
  tearDown(RfqClock.reset);

  /// A window tall enough to build the whole form, so every field can be found without scrolling.
  Future<void> open(
    WidgetTester tester, {
    String? editId,
    String? copyFrom,
    RfqKind? kind,
    VoidCallback? onCreateCompany,
    WorkEmailRepository? workEmail,
    double height = 3600,
  }) async {
    tester.view.physicalSize = Size(390, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: PostRfqScreen(
          repository: repo,
          links: links,
          editRfqId: editId,
          copyFromRfqId: copyFrom,
          initialKind: kind,
          onPosted: posted.add,
          onCreateCompany: onCreateCompany,
          // Someone acting for no company has a proven work email here; `rfq_post_work_email_test.dart` has the rest.
          workEmail: workEmail ?? FakeWorkEmailRepository(personalVerified),
        ),
      ),
    );
    await settle(tester, 8);
  }

  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> tapKey(WidgetTester tester, String k, {int frames = 8}) async {
    await tester.ensureVisible(key(k));
    await tester.tap(key(k));
    await settle(tester, frames);
  }

  Future<void> type(WidgetTester tester, String k, String text) async {
    await tester.enterText(key(k), text);
    await tester.pump();
  }

  Future<void> pickFrom(WidgetTester tester, String field, String option) async {
    await tapKey(tester, field, frames: 10);
    await tester.tap(find.text(option).last);
    await settle(tester, 10);
  }

  Future<void> addPlace(WidgetTester tester, String query, String label) async {
    await tapKey(tester, 'places-add', frames: 10);
    await tester.enterText(key('place-search'), query);
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
    await tester.tap(key('place-option-$label'));
    await settle(tester);
    await tester.tap(key('place-done'));
    await settle(tester, 10);
  }

  /// What an enquiry needs to go live, besides the details the account already holds.
  Future<void> fillEnquiry(WidgetTester tester) async {
    await pickFrom(tester, 'facility-field', 'IT & ITES');
    await addPlace(tester, 'pun', 'Pune');
    await pickFrom(tester, 'category-field', 'Security Services');
    await type(tester, 'text', 'Round-the-clock guarding for our Pune campus, three shifts, about 600 staff.');
  }

  Future<void> send(WidgetTester tester) async {
    await tester.tap(key('send'));
    await settle(tester, 12);
  }

  testWidgets('opens on an enquiry, for the company, with the account\'s details filled in', (tester) async {
    await open(tester);
    expect(find.text('Post Requirement'), findsOneWidget, reason: "the owner's heading");
    expect(find.text('Bharat Facilities'), findsOneWidget);
    expect(tester.widget<TextField>(key('contact-name')).controller!.text, 'Bharat Buyer');
    expect(tester.widget<TextField>(key('contact-phone')).controller!.text, '+919879879898');
    final email = tester.widget<TextField>(key('contact-email'));
    expect(email.controller!.text, 'buyer@icr.dev');
    expect(email.readOnly, isTrue, reason: 'the account\'s address is not editable here');
    expect(
      find.descendant(of: find.byKey(const ValueKey('contact-email')), matching: find.byIcon(LucideIcons.lock)),
      findsOneWidget,
      reason: 'locked, as on the website',
    );
    expect(find.text('ENQUIRY'), findsOneWidget);
    expect(find.text('RFQ'), findsOneWidget);
    expect(find.text('Quickly connect with relevant suppliers and receive responses.'), findsOneWidget);
    expect(
      find.text('Initiate a structured quotation process with defined requirements and specifications.'),
      findsOneWidget,
    );
    expect(find.text('What kind of request'), findsNothing, reason: 'the kind card has no heading or number');
    expect(find.text('12/80'), findsNothing, reason: 'the contact fields show no counter');
    expect(
      find.text('Supplier Criteria'),
      findsNothing,
      reason: 'the RFQ\'s own sections join only when RFQ is chosen',
    );
    // What the website's composer does not ask.
    for (final gone in ['title', 'budget']) {
      expect(key(gone), findsNothing, reason: gone);
    }
    expect(find.text('Line Items'), findsNothing);
    expect(find.text('Who can reply'), findsNothing);
    expect(find.text('Reply By'), findsNothing);
    expect(find.text('Save Draft'), findsNothing, reason: 'a new requirement is posted at once');
    expect(find.text('Submit Enquiry'), findsOneWidget);
    expect(find.text('You will see a summary to check before anything is sent.'), findsOneWidget);
    // The website's rail, after the form.
    expect(key('composer-progress'), findsOneWidget);
    expect(key('what-happens-next'), findsOneWidget);
    expect(key('why-icr'), findsOneWidget);
  });

  testWidgets('the sections are numbered from Buyer details, each ticked once complete, as on the website', (
    tester,
  ) async {
    // A phone's height, so the progress card's rows have somewhere to scroll to.
    await open(tester, height: 844);
    final details = find.ancestor(of: find.text('Buyer Details'), matching: find.byType(SectionCard)).first;
    expect(tester.widget<SectionCard>(details).step, 1);
    expect(tester.widget<SectionCard>(details).done, isTrue, reason: 'the account fills it');
    final location = find.ancestor(of: find.text('Location Details'), matching: find.byType(SectionCard)).first;
    expect(tester.widget<SectionCard>(location).step, 2);
    // The kind cards' longer descriptions leave the facility field under the bottom bar: bring it up first.
    await Scrollable.ensureVisible(tester.element(key('facility-field')), alignment: 0.5);
    await tester.pump();
    await pickFrom(tester, 'facility-field', 'IT & ITES');
    await addPlace(tester, 'pun', 'Pune');
    expect(tester.widget<SectionCard>(location).done, isTrue);
    // The progress card follows the form: Buyer details and the service location of four.
    final form = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(key('progress-describe'), 300, scrollable: form);
    await settle(tester, 6);
    expect(find.text('2 of 4'), findsOneWidget);
    // A row of the progress card goes to its section.
    await tester.tap(key('progress-describe'));
    await settle(tester, 12);
    final heading = find.descendant(
      of: find.ancestor(
        of: find.text('Include scope, quantity, frequency, timelines and any specific requirements.'),
        matching: find.byType(SectionCard),
      ),
      matching: find.text('Requirement Specifications'),
    );
    final top = tester.getTopLeft(heading).dy;
    expect(top, inInclusiveRange(0, 400), reason: 'the section is brought to the top of the screen');
  });

  testWidgets('choosing RFQ adds its criteria and deadlines and keeps what was typed', (tester) async {
    await open(tester);
    await type(tester, 'text', 'Housekeeping for a 12-acre campus, daily, from 1 December.');
    await tapKey(tester, 'kind-rfq');
    expect(find.text('Supplier Criteria'), findsWidgets);
    expect(find.text('Pre-Qualification Deadline'), findsWidgets);
    expect(find.text('Quote Deadline'), findsOneWidget);
    expect(find.text('Publish RFQ'), findsOneWidget);
    expect(find.text('Scope of Services'), findsOneWidget);
    expect(tester.widget<TextField>(key('text')).controller!.text, startsWith('Housekeeping'));
    expect(find.text('5 of 5'), findsNothing);
    expect(find.textContaining('of 5'), findsOneWidget, reason: 'the RFQ adds Timeline to the progress');
    await tapKey(tester, 'kind-enquiry');
    expect(find.text('Submit Enquiry'), findsOneWidget);
    expect(
      find.text('Detailed Requirement Description'),
      findsOneWidget,
      reason: "an enquiry's text is the owner's \"Detailed requirement description\"",
    );
    expect(tester.widget<TextField>(key('text')).controller!.text, startsWith('Housekeeping'));
  });

  testWidgets('sending an empty form lists what to fix, goes to it, and sends nothing', (tester) async {
    await open(tester);
    await send(tester);
    expect(find.byKey(const ValueKey('problems')), findsOneWidget);
    expect(find.text('3 items to fix before sending'), findsNothing, reason: 'more than three are missing');
    for (final field in ['facilityType', 'locations', 'category', 'text']) {
      expect(key('problem-$field'), findsOneWidget, reason: field);
    }
    expect(find.text('Select a facility type'), findsWidgets);
    expect(find.text('Select at least one place'), findsWidgets);
    expect(find.text('Select a service category'), findsWidgets);
    expect(find.text('Add a detailed description of your requirement'), findsWidgets);
    expect(repo.created, isEmpty);
    expect(repo.calls, isNot(contains('create')));
    // A problem line is a link to its section; fixing the field takes it off the list.
    await pickFrom(tester, 'facility-field', 'IT & ITES');
    expect(key('problem-facilityType'), findsNothing);
  });

  group('the details', () {
    testWidgets('a phone of the wrong shape and a long contact name are refused as the API refuses them', (
      tester,
    ) async {
      await open(tester);
      await type(tester, 'contact-phone', '12345');
      await send(tester);
      expect(find.text('Enter a mobile number of 10 to 15 digits'), findsWidgets);
      await type(tester, 'contact-phone', '');
      await type(tester, 'contact-name', '');
      await send(tester);
      expect(find.text('Enter a mobile number'), findsWidgets);
      expect(find.text('Enter the contact person'), findsWidgets);
    });
  });

  group('the places', () {
    testWidgets('a search finds places with their state and country, and a tap adds one', (tester) async {
      await open(tester);
      await tapKey(tester, 'places-add', frames: 10);
      await tester.enterText(key('place-search'), 'dub');
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(find.text('Dubai, United Arab Emirates'), findsOneWidget);
      await tester.tap(key('place-option-Dubai, United Arab Emirates'));
      await settle(tester);
      await tester.tap(key('place-done'));
      await settle(tester, 10);
      expect(key('place-chip-Dubai, United Arab Emirates'), findsOneWidget);
    });

    testWidgets('what was typed can be added as it stands, and a place is removed with its cross', (tester) async {
      await open(tester);
      await tapKey(tester, 'places-add', frames: 10);
      await tester.enterText(key('place-search'), 'Khopoli');
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(key('place-typed'), findsOneWidget);
      await tester.tap(key('place-typed'));
      await settle(tester);
      await tester.tap(key('place-done'));
      await settle(tester, 10);
      expect(key('place-chip-Khopoli'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove Khopoli'));
      await settle(tester);
      expect(key('place-chip-Khopoli'), findsNothing);
    });

    testWidgets('a failed search says so and still lets the typed name in', (tester) async {
      repo.failPlaceSearch = true;
      await open(tester);
      await tapKey(tester, 'places-add', frames: 10);
      await tester.enterText(key('place-search'), 'Pune');
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(find.textContaining('not available right now'), findsOneWidget);
      expect(key('place-typed'), findsOneWidget);
    });

    testWidgets('at most ten places', (tester) async {
      await open(tester);
      final c = PostRfqController(repository: repo);
      for (var i = 0; i < 10; i++) {
        expect(c.addPlace(RfqPlace.typed('City $i')), isTrue);
      }
      expect(c.canAddPlace, isFalse);
      expect(c.addPlace(RfqPlace.typed('One more')), isFalse);
      expect(c.addPlace(RfqPlace.typed('city 3')), isTrue, reason: 'the same name again is not a new place');
      expect(c.draft.places, hasLength(10));
      expect(
        c.draft.problems(goingLive: true, askCompany: false, effectiveTitle: 't').containsKey('locations'),
        isFalse,
      );
    });
  });

  group('the service', () {
    testWidgets('a category opens its sub-categories, and a sub-category its specialisations', (tester) async {
      await open(tester);
      expect(key('subcategory-field'), findsNothing);
      await pickFrom(tester, 'category-field', 'Security Services');
      expect(key('subcategory-field'), findsOneWidget);
      expect(key('specialisation-field'), findsNothing);
      await pickFrom(tester, 'subcategory-field', 'Physical Security');
      await settle(tester, 8);
      expect(key('specialisation-field'), findsOneWidget);
      await pickFrom(tester, 'specialisation-field', 'Manned Guarding');
      await settle(tester, 10);
      expect(find.descendant(of: key('specialisation-field'), matching: find.text('Manned Guarding')), findsOneWidget);
      // Changing the category starts the levels below again.
      await pickFrom(tester, 'category-field', 'Engineering Services');
      expect(key('specialisation-field'), findsNothing);
      expect(find.text('Physical Security'), findsNothing);
    });

    testWidgets('a new requirement is titled from the facility and the service, as the website titles it', (
      tester,
    ) async {
      await open(tester);
      await fillEnquiry(tester);
      await send(tester);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
      expect(repo.created.single['title'], 'IT & ITES — Security Services');
    });

    test("an RFQ is titled from the company and the service, the website's way", () {
      final d = RequirementDraft()
        ..kind = RfqKind.rfq
        ..facilityType = 'IT & ITES';
      expect(
        d.suggestedTitle(serviceLabel: 'Security Services', company: 'Bharat Facilities'),
        'Bharat Facilities — Security Services RFQ',
      );
      expect(d.suggestedTitle(serviceLabel: '', company: 'Bharat Facilities'), 'Bharat Facilities — Services RFQ');
    });
  });

  group('the description', () {
    testWidgets('a detail answered and then cleared adds nothing to the description', (tester) async {
      await open(tester);
      await fillEnquiry(tester);
      await tapKey(tester, 'detail-start', frames: 10);
      await tester.tap(find.text('OK'));
      await settle(tester, 10);
      expect(find.text('1 of 6 answered'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear Expected Start Date'));
      await settle(tester);
      expect(find.text('0 of 6 answered'), findsOneWidget);
      await send(tester);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
      expect(repo.created.single['description'], isNot(contains('Start date')));
    });

    testWidgets('too short a description is refused with the count, and the API\'s limit is shown', (tester) async {
      await open(tester);
      await type(tester, 'text', 'Guards please');
      await send(tester);
      expect(find.textContaining('at least 20 characters'), findsWidgets);
    });

    testWidgets('editing a requirement shows its budget, held to a rupee amount', (tester) async {
      await open(tester, editId: DemoRfqRepository.securityId);
      await type(tester, 'budget', 'lots');
      await send(tester);
      expect(find.text('Enter an amount in rupees, like 50,00,000'), findsWidgets);
      await type(tester, 'budget', '12,00,000');
      await send(tester);
      expect(find.text('Enter an amount in rupees, like 50,00,000'), findsNothing);
    });
  });

  group('the files', () {
    PickedRfqFile pdf(String name, {int size = 2048}) => PickedRfqFile(name: name, bytes: List.filled(size, 1));

    testWidgets('a file goes up as it is chosen and comes back with a title to start from', (tester) async {
      links.toPick = [pdf('site-layout-v2.pdf')];
      await open(tester);
      await tapKey(tester, 'attach-add');
      expect(repo.calls, contains('uploadFile'));
      expect(key('file-row-0'), findsOneWidget);
      expect(tester.widget<TextField>(key('file-title-0')).controller!.text, 'site-layout-v2');
      expect(find.textContaining('site-layout-v2.pdf'), findsOneWidget);
    });

    testWidgets('the title is the buyer\'s own words, and a file with none is refused', (tester) async {
      links.toPick = [pdf('IMG_4821.pdf')];
      await open(tester);
      await tapKey(tester, 'attach-add');
      await type(tester, 'file-title-0', 'Site layout, ground floor');
      expect(repo.created, isEmpty);
      await type(tester, 'file-title-0', '');
      expect(find.text('Enter a title for this file'), findsOneWidget);
      await send(tester);
      expect(find.text('Enter a title for every file'), findsWidgets);
    });

    testWidgets('a wrong type and a file over 10 MB are turned away with the reason, without a trip to the API', (
      tester,
    ) async {
      links.toPick = [
        const PickedRfqFile(name: 'virus.exe', bytes: [1, 2, 3]),
        pdf('huge.pdf', size: 11 * 1024 * 1024),
        pdf('fine.pdf'),
      ];
      await open(tester);
      await tapKey(tester, 'attach-add');
      expect(find.textContaining('virus.exe is not a PDF'), findsOneWidget);
      expect(find.textContaining('huge.pdf is over 10 MB'), findsOneWidget);
      expect(repo.uploads.map((f) => f.name), ['fine.pdf']);
    });

    testWidgets('a refused upload stays with its sentence and Retry sends it again', (tester) async {
      links.toPick = [pdf('plan.pdf')];
      repo.refuseNextUpload = 'application/x-foo is not an accepted file type for this upload.';
      await open(tester);
      await tapKey(tester, 'attach-add');
      expect(find.textContaining('is not an accepted file type'), findsOneWidget);
      expect(key('file-row-0'), findsNothing);
      await tester.tap(key('upload-retry-plan.pdf'));
      await settle(tester, 10);
      expect(key('file-row-0'), findsOneWidget);
      expect(key('upload-plan.pdf'), findsNothing);
    });

    testWidgets('a file is removed with its bin, and at most ten fit', (tester) async {
      links.toPick = [pdf('a.pdf'), pdf('b.pdf')];
      await open(tester);
      await tapKey(tester, 'attach-add');
      await tester.tap(key('file-remove-0'));
      await settle(tester);
      expect(key('file-row-1'), findsNothing);
      expect(tester.widget<TextField>(key('file-title-0')).controller!.text, 'b');

      final c = PostRfqController(repository: repo);
      await c.addFiles([for (var i = 0; i < 12; i++) pdf('f$i.pdf')]);
      expect(c.draft.attachments, hasLength(10));
      expect(c.uploadNotice, contains('Only 10 more files fit'));
      await c.addFiles([pdf('one-more.pdf')]);
      expect(c.uploadNotice, contains('the maximum of 10 files'));
    });

    testWidgets('the files are sent with the post as titled uploads', (tester) async {
      links.toPick = [pdf('site-layout.pdf')];
      await open(tester);
      await fillEnquiry(tester);
      await tapKey(tester, 'attach-add');
      await type(tester, 'file-title-0', 'Site layout, ground floor');
      await send(tester);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
      final files = repo.created.single['attachments'] as List;
      expect(files, hasLength(1));
      expect((files.single as Map)['title'], 'Site layout, ground floor');
      expect((files.single as Map)['url'], startsWith('/uploads/'));
    });

    testWidgets('while a file is still going up the post waits', (tester) async {
      await tester.runAsync(() async {
        final c = PostRfqController(repository: _SlowUpload());
        await c.start();
        final done = c.addFiles([pdf('slow.pdf')]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(c.uploading, isTrue);
        expect(await c.submit(publish: true), isFalse, reason: 'it would go without the file');
        await done;
        expect(c.uploading, isFalse);
      });
    });
  });

  test('leaving the form while the pickers still load does not notify a disposed controller', () async {
    final slow = _SlowCategories();
    final c = PostRfqController(repository: slow);
    final started = c.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    c.dispose();
    slow.gate.complete();
    // Without the guard this throws "A PostRfqController was used after being disposed".
    await started;
  });

  group('an RFQ', () {
    testWidgets('its criteria open, are counted, and a compliance item toggles', (tester) async {
      await open(tester, kind: RfqKind.rfq);
      expect(find.text('Add Supplier Criteria'), findsOneWidget);
      await tapKey(tester, 'criteria-toggle');
      await type(tester, 'min-years', '5');
      await type(tester, 'min-turnover', '5000000');
      await tapKey(tester, 'compliance-GST');
      await tapKey(tester, 'compliance-PF');
      await tapKey(tester, 'presence-PAN_INDIA');
      await pickFrom(tester, 'min-employees', '201-500 employees');
      await tapKey(tester, 'criteria-toggle');
      expect(find.text('5 criteria set: edit'), findsOneWidget);
      await tapKey(tester, 'criteria-toggle');
      await tapKey(tester, 'presence-PAN_INDIA');
      await tapKey(tester, 'criteria-toggle');
      expect(find.text('4 criteria set: edit'), findsOneWidget, reason: 'tapping a chosen presence takes it off');
    });

    testWidgets('the last 3 years cannot be less than one year, and years are whole', (tester) async {
      await open(tester, kind: RfqKind.rfq);
      await tapKey(tester, 'criteria-toggle');
      await type(tester, 'min-years', '5.5');
      await type(tester, 'min-turnover', '5000000');
      await type(tester, 'min-turnover-3', '4000000');
      await send(tester);
      expect(find.text('Use a whole number of years'), findsOneWidget);
      expect(find.text("The last 3 years' turnover cannot be less than one year's"), findsOneWidget);
    });

    testWidgets('the two deadlines are picked from the calendar, and the quote deadline must follow', (tester) async {
      await open(tester, kind: RfqKind.rfq);
      await send(tester);
      expect(find.text('Set a pre-qualification deadline'), findsWidgets);
      expect(find.text('Set a quote deadline'), findsWidgets);
      await tapKey(tester, 'prequal-date');
      await tester.tap(find.text('28'));
      await tester.tap(find.text('OK'));
      await settle(tester, 10);
      expect(find.text('28 Oct 2026'), findsOneWidget);
      await tapKey(tester, 'due-date');
      await tester.tap(find.text('31'));
      await tester.tap(find.text('OK'));
      await settle(tester, 10);
      expect(find.text('31 Oct 2026'), findsOneWidget);
      // A later pre-qualification date clears a quote date that no longer follows it.
      await tapKey(tester, 'prequal-date');
      await tester.tap(find.text('31'));
      await tester.tap(find.text('OK'));
      await settle(tester, 10);
      expect(find.text('31 Oct 2026'), findsOneWidget);
      expect(
        find.descendant(of: key('due-date'), matching: find.text('Select a date')),
        findsOneWidget,
        reason: 'the quote deadline went with it',
      );
    });

    testWidgets('a complete RFQ is sent with its scope, criteria and deadlines as the API takes them', (tester) async {
      await open(tester, kind: RfqKind.rfq);
      await fillEnquiry(tester);
      await tapKey(tester, 'criteria-toggle');
      await type(tester, 'min-years', '5');
      await tapKey(tester, 'compliance-GST');
      await tapKey(tester, 'prequal-date');
      await tester.tap(find.text('28'));
      await tester.tap(find.text('OK'));
      await settle(tester, 10);
      await tapKey(tester, 'due-date');
      await tester.tap(find.text('31'));
      await tester.tap(find.text('OK'));
      await settle(tester, 10);
      await send(tester);
      expect(find.text('Review Your RFQ'), findsOneWidget);
      expect(find.text('Pre-qualification until 28 Oct 2026 · quotes by 31 Oct 2026'), findsOneWidget);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
      final body = repo.created.single;
      expect(body['kind'], 'RFQ');
      expect(body['status'], 'PUBLISHED');
      expect(body['visibility'], 'PUBLIC');
      expect(body['scope'], startsWith('Round-the-clock'));
      expect(body.containsKey('description'), isFalse, reason: 'the API copies an RFQ\'s scope into its description');
      expect(body['minYearsInBusiness'], 5);
      expect(body['statutoryCompliance'], ['GST']);
      expect(body['preQualEndDate'], '2026-10-28T18:29:59.999Z');
      expect(body['dueDate'], '2026-10-31T18:29:59.999Z');
      expect(body['title'], 'Bharat Facilities — Security Services RFQ');
    });
  });

  group('the review and the send', () {
    testWidgets('the review lists what suppliers will read, and Edit goes back to that section', (tester) async {
      await open(tester);
      await fillEnquiry(tester);
      await send(tester);
      expect(find.text('Review Your Enquiry'), findsOneWidget);
      // The website's rows, and no others.
      expect(find.descendant(of: key('review-type-Request Type'), matching: find.text('Enquiry')), findsOneWidget);
      expect(find.descendant(of: key('review-location-Locations'), matching: find.text('Pune')), findsOneWidget);
      expect(find.descendant(of: key('review-describe-Attachments'), matching: find.text('None')), findsOneWidget);
      expect(find.text('Bharat Facilities · Bharat Buyer · +919879879898'), findsOneWidget);
      expect(key('review-describe-Title'), findsNothing);
      expect(find.text('Every supplier that matches'), findsNothing);
      expect(find.text('Matching suppliers are alerted as soon as it is posted.'), findsWidgets);
      expect(repo.created, isEmpty, reason: 'nothing is sent before the review is confirmed');
      await tester.tap(key('review-edit-service'));
      await settle(tester, 12);
      expect(find.text('Review Your Enquiry'), findsNothing);
      expect(key('category-field'), findsOneWidget);
      await tester.tap(key('send'));
      await settle(tester, 12);
      await tester.tap(key('review-keep'));
      await settle(tester, 12);
      expect(repo.created, isEmpty);
    });

    testWidgets('confirming sends the enquiry as the API takes it, and says how many suppliers it reached', (
      tester,
    ) async {
      await open(tester);
      await fillEnquiry(tester);
      await send(tester);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
      final body = repo.created.single;
      expect(body['kind'], 'ENQUIRY');
      expect(body['status'], 'PUBLISHED');
      expect(body['visibility'], 'PUBLIC');
      expect(body['title'], 'IT & ITES — Security Services');
      expect(body['description'], startsWith('Round-the-clock'));
      expect(body['facilityType'], 'IT & ITES');
      expect(body['category'], 'SECURITY');
      // What the website's composer does not ask is not sent.
      for (final notAsked in ['budget', 'items', 'vendorIds', 'dueDate']) {
        expect(body.containsKey(notAsked), isFalse, reason: notAsked);
      }
      expect(body['contactName'], 'Bharat Buyer');
      expect(body['contactEmail'], 'buyer@icr.dev');
      expect(body['contactPhone'], '+919879879898');
      expect(body['companyName'], 'Bharat Facilities');
      // Each place as picked, and the older fields worked out from it.
      expect(body['serviceLocations'], [
        {'label': 'Pune', 'city': 'Pune', 'state': 'Maharashtra', 'country': 'India', 'countryCode': 'IN'},
      ]);
      expect(body['locations'], ['Pune']);
      expect(body['state'], 'Maharashtra');
      expect(body['country'], 'India');
      expect(find.text('Enquiry Posted'), findsOneWidget);
      expect(find.text('Shared with 6 matched suppliers.'), findsOneWidget);
      expect(posted.single.kind, RfqKind.enquiry);
    });

    testWidgets('places in two countries send no single country or state', (tester) async {
      final d = RequirementDraft()
        ..places = [
          const RfqPlace(label: 'Pune', city: 'Pune', state: 'Maharashtra', country: 'India'),
          const RfqPlace(label: 'Dubai, United Arab Emirates', city: 'Dubai', country: 'United Arab Emirates'),
        ];
      expect(d.derivedCountry, '');
      expect(d.derivedState, '', reason: "Pune's state is not Dubai's");
      expect(d.cleanLocations, ['Pune', 'Dubai']);
      // A place typed by hand names neither, so neither is claimed for the others.
      d.places = [
        const RfqPlace(label: 'Pune', city: 'Pune', state: 'Maharashtra', country: 'India'),
        RfqPlace.typed('Khopoli'),
      ];
      expect(d.derivedState, '');
      expect(d.derivedCountry, '');
      d.places = [
        const RfqPlace(label: 'Pune', city: 'Pune', state: 'Maharashtra', country: 'India'),
        const RfqPlace(label: 'Mumbai', city: 'Mumbai', state: 'Maharashtra', country: 'India'),
      ];
      expect(d.derivedState, 'Maharashtra');
      expect(d.derivedCountry, 'India');
      d.places = [
        const RfqPlace(label: 'Pune', city: 'Pune', state: 'Maharashtra', country: 'India'),
        const RfqPlace(label: 'Dubai, United Arab Emirates', city: 'Dubai', country: 'United Arab Emirates'),
      ];
      final body = d.toUpdate(effectiveTitle: 't');
      expect(body.containsKey('country'), isFalse);
      expect(body.containsKey('state'), isFalse);
    });

    testWidgets('a refusal shows the API\'s own sentence, keeps everything typed, and the next send goes through', (
      tester,
    ) async {
      await open(tester);
      await fillEnquiry(tester);
      repo.refuseNextWrite = 'The deadline for responses has already passed.';
      await send(tester);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
      expect(find.text('The deadline for responses has already passed.'), findsWidgets);
      expect(find.text('Review Your Enquiry'), findsOneWidget, reason: 'the review stays open so it can be sent again');
      expect(find.text('Enquiry Posted'), findsNothing);
      await tester.tap(key('review-keep'));
      await settle(tester, 12);
      expect(tester.widget<TextField>(key('text')).controller!.text, startsWith('Round-the-clock'));
      expect(find.text('Pune'), findsWidgets);
      expect(
        find.text('The deadline for responses has already passed.'),
        findsOneWidget,
        reason: 'and the page says it too',
      );
      await send(tester);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
      expect(find.text('Enquiry Posted'), findsOneWidget);
      expect(repo.created, hasLength(1), reason: "the refused attempt never reached the API's create");
    });

    // Someone acting for no company, as the website's composer treats them (and the API since the party guard): an
    // enquiry is theirs to send, naming who it is for; an RFQ is a registered company's.
    const pooja = Poster(
      id: 'pooja',
      name: 'Pooja Professional',
      email: 'pooja@icr.test',
      role: 'PROFESSIONAL',
      phone: '+919800000001',
    );

    testWidgets('acting for no company, an enquiry is sent for the employer "Posting for" names', (tester) async {
      repo
        ..poster = pooja
        ..posting = const PostingOptions(names: ['Zenith Hospitals']);
      await open(tester);
      expect(tester.widget<Text>(key('posting-for')).data, 'Zenith Hospitals');
      expect(key('company-name'), findsNothing, reason: 'the employer names it');
      await fillEnquiry(tester);
      await send(tester);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
      final body = repo.created.single;
      expect(body['kind'], 'ENQUIRY');
      expect(body['companyName'], 'Zenith Hospitals');
      expect(find.text('Enquiry Posted'), findsOneWidget);
    });

    testWidgets('with several employers "Posting for" is a choice, and a company to post for switches the account', (
      tester,
    ) async {
      repo
        ..poster = pooja
        ..posting = const PostingOptions(
          names: ['Zenith Hospitals', 'Acme Estates'],
          companies: [PostingCompany(id: DemoRfqRepository.companyId, name: 'Bharat Facilities')],
        );
      final switched = <String>[];
      tester.view.physicalSize = const Size(390, 3600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: PostRfqScreen(
            repository: repo,
            links: links,
            onSwitchCompany: (id) async {
              switched.add(id);
              // The account now acts for the company.
              repo.poster = const Poster(
                id: 'pooja',
                name: 'Pooja Professional',
                email: 'pooja@icr.test',
                role: 'BUYER',
                companyId: DemoRfqRepository.companyId,
                companyName: 'Bharat Facilities',
              );
            },
          ),
        ),
      );
      await settle(tester, 8);
      await tapKey(tester, 'posting-for-card', frames: 10);
      await tester.tap(key('posting-name-Acme Estates'));
      await settle(tester, 10);
      expect(tester.widget<Text>(key('posting-for')).data, 'Acme Estates');
      await tapKey(tester, 'posting-for-card', frames: 10);
      await tester.tap(key('posting-company-${DemoRfqRepository.companyId}'));
      await settle(tester, 12);
      expect(switched, [DemoRfqRepository.companyId]);
      expect(tester.widget<Text>(key('posting-for')).data, 'Bharat Facilities');
    });

    testWidgets('with no employer on the profile, the company name is asked', (tester) async {
      repo.poster = pooja;
      await open(tester);
      expect(key('posting-for-card'), findsNothing, reason: 'the website shows no line then');
      expect(key('company-name'), findsOneWidget);
      await fillEnquiry(tester);
      await send(tester);
      expect(key('problem-companyName'), findsOneWidget);
      await type(tester, 'company-name', 'Pooja Consulting');
      await send(tester);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
      expect(repo.created.single['companyName'], 'Pooja Consulting');
    });

    testWidgets('acting for no company, an RFQ says it needs one, cannot be sent, and offers the way to a company', (
      tester,
    ) async {
      repo
        ..poster = pooja
        ..posting = const PostingOptions(names: ['Zenith Hospitals']);
      var created = 0;
      await open(tester, kind: RfqKind.rfq, onCreateCompany: () => created++);
      expect(key('rfq-needs-company'), findsOneWidget);
      expect(
        find.text(
          'An RFQ is posted for a registered company, so suppliers know who is buying. An enquiry needs no registration.',
        ),
        findsOneWidget,
      );
      expect(tester.widget<PrimaryButton>(key('send')).onPressed, isNull, reason: 'Publish RFQ is disabled');
      expect(key('rfq-switch-company'), findsNothing, reason: 'no company of theirs posts requirements');
      await tester.tap(key('rfq-create-company'));
      expect(created, 1);
      expect(links.opened, isEmpty, reason: 'the lead\'s screen opens, not the website');
      // Back to an enquiry, and the form sends.
      await tapKey(tester, 'kind-enquiry');
      expect(key('rfq-needs-company'), findsNothing);
      expect(tester.widget<PrimaryButton>(key('send')).onPressed, isNotNull);
    });

    testWidgets('with no callback wired, the way to a company opens the website page', (tester) async {
      repo.poster = pooja;
      await open(tester, kind: RfqKind.rfq);
      await tester.tap(key('rfq-create-company'));
      await settle(tester);
      expect(links.opened.single.path, '/account/companies/new');
    });

    testWidgets('a failed load says so and Try again reads it again', (tester) async {
      repo.failReads = true;
      repo.failMe = true;
      await open(tester);
      expect(find.text("Unable to Open the Form"), findsOneWidget);
      repo.failMe = false;
      repo.failReads = false;
      await tester.tap(find.text('Try Again'));
      await settle(tester, 10);
      expect(find.text('Submit Enquiry'), findsOneWidget);
    });
  });

  // A new requirement is posted at once, as on the website; a draft posted before (an older one, or from the
  // website's earlier composer) is still edited, saved and published here.
  group('drafts', () {
    testWidgets('a draft being edited is saved again as a draft, held only to the fields\' own limits', (tester) async {
      await open(tester, editId: DemoRfqRepository.homeId);
      await tapKey(tester, 'save-draft');
      expect(repo.patched.single.$1, DemoRfqRepository.homeId);
      expect(repo.calls, isNot(contains('act')), reason: 'saved, not published');
      expect(find.text('Changes Saved'), findsOneWidget);
    });

    testWidgets('a draft still refuses what the API refuses at any status', (tester) async {
      await open(tester, editId: DemoRfqRepository.homeId);
      await type(tester, 'budget', 'nonsense');
      await tapKey(tester, 'save-draft');
      expect(repo.patched, isEmpty);
      expect(find.text('Enter an amount in rupees, like 50,00,000'), findsWidgets);
    });

    test('a new requirement goes out open to every matching supplier, whatever a copy carried', () async {
      final c = PostRfqController(repository: repo);
      await c.start();
      c.update((d) {
        d
          ..facilityType = 'IT & ITES'
          ..places = [RfqPlace.typed('Pune')]
          ..category = 'SECURITY'
          ..text = 'An enquiry about round-the-clock guarding for a campus.'
          // What an older requirement could carry, and the website's composer never sends.
          ..audience = Audience.invited
          ..invited = [DemoRfqRepository.blueDot]
          ..budget = '6,50,000'
          ..dueDate = DateTime(2026, 11, 30);
      });
      expect(await c.submit(publish: true), isTrue);
      final body = repo.created.single;
      expect(body['status'], 'PUBLISHED');
      expect(body['visibility'], 'PUBLIC');
      for (final notAsked in ['vendorIds', 'budget', 'dueDate', 'items']) {
        expect(body.containsKey(notAsked), isFalse, reason: notAsked);
      }
    });
  });

  group('edit and copy', () {
    testWidgets('editing a draft starts from it and Publish saves, then publishes', (tester) async {
      await open(tester, editId: DemoRfqRepository.homeId);
      expect(find.text('Edit Requirement'), findsOneWidget);
      expect(find.text('Requirement of'), findsOneWidget);
      expect(tester.widget<TextField>(key('text')).controller!.text, startsWith('Alarm systems'));
      expect(find.text('Residential Communities'), findsWidgets);
      expect(find.text('Pune'), findsWidgets);
      expect(key('kind-enquiry'), findsOneWidget);
      expect(find.text('Publish'), findsOneWidget);
      expect(find.text('Save Draft'), findsOneWidget);
      await type(tester, 'budget', '9,00,000');
      await tester.tap(key('send'));
      await settle(tester, 12);
      final (id, patch) = repo.patched.single;
      expect(id, DemoRfqRepository.homeId);
      expect(patch['budget'], 900000);
      expect(patch.containsKey('attachments'), isFalse, reason: 'the files are left alone unless they were changed');
      expect(patch.containsKey('items'), isFalse);
      expect(repo.calls, contains('act'));
      expect(find.text('Changes Saved'), findsOneWidget);
      expect(posted.single.status, RfqStatus.published);
    });

    testWidgets('editing a live requirement offers Save changes only, and cannot change its kind', (tester) async {
      await open(tester, editId: DemoRfqRepository.securityId);
      expect(find.text('Save Changes'), findsOneWidget);
      expect(find.text('Save Draft'), findsNothing);
      await tester.tap(key('kind-rfq'));
      await settle(tester);
      expect(find.text('Scope of Services'), findsNothing, reason: 'a requirement keeps its kind');
      await type(tester, 'budget', '13,00,000');
      await tester.tap(key('send'));
      await settle(tester, 12);
      expect(repo.patched.single.$2['budget'], 1300000);
      expect(repo.calls, isNot(contains('act')));
    });

    testWidgets('a changed file list is sent whole, an unchanged one is not sent', (tester) async {
      await open(tester, editId: DemoRfqRepository.securityId);
      expect(key('file-row-0'), findsOneWidget);
      expect(tester.widget<TextField>(key('file-title-0')).controller!.text, 'Floor plan — HQ');
      await type(tester, 'file-title-0', 'Floor plan, HQ');
      await tester.tap(key('send'));
      await settle(tester, 12);
      final files = repo.patched.single.$2['attachments'] as List;
      expect(files.single['title'], 'Floor plan, HQ');
      expect(files.single['url'], '/uploads/demo-floor-plan.pdf');
    });

    testWidgets('"Post a Similar Requirement" starts from the old one with its dates and files left out', (
      tester,
    ) async {
      await open(tester, copyFrom: DemoRfqRepository.ifmId);
      expect(find.text('Post Requirement'), findsOneWidget);
      expect(find.text('Scope of Services'), findsOneWidget);
      expect(tester.widget<TextField>(key('text')).controller!.text, startsWith('Integrated facility management'));
      for (final deadline in ['prequal-date', 'due-date']) {
        expect(
          find.descendant(of: key(deadline), matching: find.text('Select a date')),
          findsOneWidget,
          reason: 'dates are picked anew',
        );
      }
      expect(
        find.text('Hide Supplier Criteria'),
        findsOneWidget,
        reason: "a copy's criteria are shown, so they are not sent unseen",
      );
      expect(tester.widget<TextField>(key('min-years')).controller!.text, '5');
      expect(find.text('Publish RFQ'), findsOneWidget);
      expect(key('title'), findsNothing, reason: 'a copy is titled anew, from what it asks for');
    });
  });

  group('leaving', () {
    testWidgets('a form with something typed asks first, and Keep editing stays', (tester) async {
      await open(tester);
      await type(tester, 'text', 'Round-the-clock guarding for the campus.');
      await tester.tap(find.bySemanticsLabel('Back'));
      await settle(tester, 10);
      expect(find.text('Leave Without Sending?'), findsOneWidget);
      await tester.tap(find.text('Keep Editing').last);
      await settle(tester, 10);
      expect(find.byType(PostRfqScreen), findsOneWidget);
    });

    testWidgets('Leave goes back with no result, and an untouched form goes back at once', (tester) async {
      PostResult? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<PostResult>(
                    MaterialPageRoute(
                      builder: (_) => PostRfqScreen(repository: repo, links: links),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await settle(tester, 14);
      await tester.tap(find.bySemanticsLabel('Back'));
      await settle(tester, 14);
      expect(find.byType(PostRfqScreen), findsNothing, reason: 'nothing typed, nothing to lose');
      expect(result, isNull);
    });
  });

  group('after a post', () {
    Future<void> postEnquiry(WidgetTester tester) async {
      await open(tester);
      await fillEnquiry(tester);
      await send(tester);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
    }

    testWidgets('"View Requirement" opens it, in place of the composer', (tester) async {
      await postEnquiry(tester);
      await tester.tap(key('posted-view'));
      await settle(tester, 14);
      expect(find.byType(RfqDetailScreen), findsOneWidget);
      expect(find.byType(PostRfqScreen), findsNothing);
    });

    testWidgets('"Post Another" is a blank form for the same kind', (tester) async {
      await postEnquiry(tester);
      await tester.tap(key('posted-another'));
      await settle(tester, 10);
      expect(find.text('Submit Enquiry'), findsOneWidget);
      expect(tester.widget<TextField>(key('text')).controller!.text, isEmpty);
      expect(tester.widget<TextField>(key('contact-name')).controller!.text, 'Bharat Buyer');
      expect(key('place-chip-Pune'), findsNothing);
    });

    testWidgets('an RFQ names its pre-qualification deadline in what follows', (tester) async {
      await open(tester, kind: RfqKind.rfq);
      await fillEnquiry(tester);
      await tapKey(tester, 'prequal-date');
      await tester.tap(find.text('28'));
      await tester.tap(find.text('OK'));
      await settle(tester, 10);
      await tapKey(tester, 'due-date');
      await tester.tap(find.text('31'));
      await tester.tap(find.text('OK'));
      await settle(tester, 10);
      await send(tester);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
      expect(find.text('RFQ Created'), findsOneWidget);
      expect(find.text('Suppliers send pre-qualification responses until 28 Oct 2026.'), findsOneWidget);
    });
  });

  test('the rules: a facility type retired from the list is still accepted on an older requirement', () {
    expect(facilityTypes, isNot(contains('Corporate Offices')));
    final d = RequirementDraft()..facilityType = 'Corporate Offices';
    expect(d.facilityTypeAccepted, isTrue);
    d.facilityType = 'Spaceport';
    expect(d.problems(goingLive: false, askCompany: false, effectiveTitle: 't')['facilityType'], isNotNull);
  });
}

/// Answers the category list only when the test lets it, so the form can be left while it is still loading.
class _SlowCategories extends DemoRfqRepository {
  final gate = Completer<void>();

  @override
  Future<List<CategoryNode>> categories() async {
    await gate.future;
    return super.categories();
  }
}

class _SlowUpload extends DemoRfqRepository {
  @override
  Future<RfqFile> uploadFile(PickedRfqFile file, {required String purpose}) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return super.uploadFile(file, purpose: purpose);
  }
}
