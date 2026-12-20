import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/rfq/demo_rfq_repository.dart';
import 'package:icr_mobile/features/rfq/post_rfq_screen.dart';
import 'package:icr_mobile/features/rfq/rfq_checklist.dart';
import 'package:icr_mobile/features/rfq/rfq_links.dart';
import 'package:icr_mobile/features/rfq/rfq_models.dart';

import 'helpers/fonts.dart';
import 'rfq_fakes.dart';
import 'work_email_fakes.dart';

/// Key Requirement Details (the website's `RequirementDetailsFields` and `requirementDetails.ts`): six optional
/// answers above the description, sent as labelled English lines at its top and read back when a requirement is edited
/// or copied. The pure rules follow the website's `requirementDetails.spec.ts`.
void main() {
  group('the rules', () {
    const answered = RequirementDetails(
      scope: 'Cleaning of offices\nwashrooms and pantry',
      size: '45,000 sq ft',
      frequency: 'daily',
      start: '2026-12-01',
      hours: '7 am – 7 pm, Mon–Sat',
      sites: '2',
    );

    test('each answer is a labelled English line above the text', () {
      expect(
        composeDescription(answered, '  Uniforms provided by the supplier. '),
        [
          'Scope of work: Cleaning of offices; washrooms and pantry',
          'Size or quantity: 45,000 sq ft',
          'Frequency: Daily',
          'Start date: 1 Dec 2026',
          'Working hours: 7 am – 7 pm, Mon–Sat',
          'Number of sites: 2',
          '',
          'Uniforms provided by the supplier.',
        ].join('\n'),
      );
    });

    test('what was not answered is left out, and the text stands alone when nothing was', () {
      expect(composeDescription(const RequirementDetails(sites: '3'), ''), 'Number of sites: 3');
      expect(composeDescription(RequirementDetails.empty, 'Two guards'), 'Two guards');
      expect(hasDetails(RequirementDetails.empty), isFalse);
      expect(hasDetails(const RequirementDetails(hours: '  ')), isFalse);
      expect(const RequirementDetails(hours: 'x', sites: '2').answered, 2);
    });

    test('compose then split gives the same answers and text back (a scope on two lines joined with "; ")', () {
      final split = splitDescription(composeDescription(answered, 'Uniforms provided.'));
      expect(split.details, answered.withValue(DetailId.scope, 'Cleaning of offices; washrooms and pantry'));
      expect(split.text, 'Uniforms provided.');
    });

    test('24×7 is drawn with the multiplication sign and stored as "24x7"; a day is written "15 Nov 2026"', () {
      expect(frequencyLabels['roundTheClock'], '24×7');
      expect(composeDescription(const RequirementDetails(frequency: 'roundTheClock'), ''), 'Frequency: 24x7');
      expect(splitDescription('Frequency: 24x7').details.frequency, 'roundTheClock');
      expect(composeDescription(const RequirementDetails(start: '2026-11-15'), ''), 'Start date: 15 Nov 2026');
      expect(splitDescription('Start date: 15 Nov 2026').details.start, '2026-11-15');
      expect(frequencyLabels.keys, frequencies.keys, reason: 'every stored frequency has its word on the form');
    });

    test('older prompt lines are read where they can be; anything unreadable stays in the text', () {
      final split = splitDescription(
        'Need housekeeping for our office\nWorking hours: 9 to 6\nStart date: early next month\nFrequency: whenever',
      );
      expect(split.details.hours, '9 to 6');
      expect(split.details.start, '');
      expect(split.details.frequency, '');
      expect(split.text, 'Need housekeeping for our office\nStart date: early next month\nFrequency: whenever');
      expect(splitDescription('Two guards, night shift.').text, 'Two guards, night shift.');
      expect(splitDescription('Two guards, night shift.').details, RequirementDetails.empty);
    });

    test('a start day before today, a number of sites outside 1 to 999 and an answer too long are refused', () {
      final today = DateTime(2026, 10, 25);
      expect(detailProblems(const RequirementDetails(start: '2026-10-24'), today: today), {
        DetailId.start: 'Pick today or a later date',
      });
      expect(detailProblems(const RequirementDetails(start: '2026-10-25'), today: today), isEmpty);
      expect(detailProblems(const RequirementDetails(sites: '0'), today: today), {
        DetailId.sites: 'Enter a number from 1 to 999',
      });
      expect(detailProblems(const RequirementDetails(sites: '1000'), today: today)[DetailId.sites], isNotNull);
      expect(detailProblems(const RequirementDetails(sites: '999'), today: today), isEmpty);
      expect(detailProblems(RequirementDetails(size: 'x' * 121), today: today), {
        DetailId.size: 'Use at most 120 characters',
      });
    });
  });

  group('on the composer', () {
    late FlakyRfqRepository repo;

    setUpAll(loadAppFonts);
    setUp(() {
      RfqClock.now = () => DateTime.utc(2026, 10, 25, 9);
      repo = FlakyRfqRepository(now: RfqClock.now());
    });
    tearDown(RfqClock.reset);

    Finder key(String k) => find.byKey(ValueKey(k));

    Future<void> open(WidgetTester tester, {String? editId, String? copyFrom, RfqKind? kind}) async {
      tester.view.physicalSize = const Size(390, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: PostRfqScreen(
            repository: repo,
            links: RecordingRfqLinks(),
            editRfqId: editId,
            copyFromRfqId: copyFrom,
            initialKind: kind,
            workEmail: FakeWorkEmailRepository(),
          ),
        ),
      );
      await settle(tester, 8);
    }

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

    /// Facility, place and service: what an enquiry needs besides its description.
    Future<void> fillWhere(WidgetTester tester) async {
      await pickFrom(tester, 'facility-field', 'IT & ITES');
      await tapKey(tester, 'places-add', frames: 10);
      await tester.enterText(key('place-search'), 'pun');
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      await tester.tap(key('place-option-Pune'));
      await settle(tester);
      await tester.tap(key('place-done'));
      await settle(tester, 10);
      await pickFrom(tester, 'category-field', 'Security Services');
    }

    Future<void> postIt(WidgetTester tester) async {
      await tester.tap(key('send'));
      await settle(tester, 12);
      await tester.tap(key('review-confirm'));
      await settle(tester, 12);
    }

    String countOf(WidgetTester tester) => tester.widget<Text>(key('details-count')).data!;

    /// Gives the sample enquiry [description], as if it had been posted with it.
    Future<void> describe(String description) async {
      await repo.update(DemoRfqRepository.securityId, {'description': description});
      repo.patched.clear();
    }

    testWidgets('the block sits above the description, counts what is answered, and offers every frequency', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Key Requirement Details'), findsOneWidget);
      expect(
        find.text(
          'Answering these now avoids follow-up questions. Fill in what you know; each answer is added to your '
          'requirement.',
        ),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(key('detail-sites')).dy,
        lessThan(tester.getTopLeft(key('text')).dy),
        reason: 'the details come before the description, as on the website',
      );
      for (final label in [
        'Scope of Work',
        'Area / Quantity',
        'Service Frequency',
        'Expected Start Date',
        'Operating Hours',
        'Number of Locations',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(countOf(tester), '0 of 6 answered');
      expect(key('checklist-count'), findsNothing, reason: 'the old checklist is gone');

      await tapKey(tester, 'detail-frequency', frames: 10);
      for (final word in ['Not Decided', 'One-Off', 'Daily', 'Weekly', 'Fortnightly', 'Monthly', 'Quarterly']) {
        expect(find.text(word), findsWidgets, reason: word);
      }
      expect(find.text('Annually'), findsOneWidget);
      await tester.tap(find.text('24×7').last);
      await settle(tester, 10);
      await type(tester, 'detail-sites', '3');
      expect(countOf(tester), '2 of 6 answered');
      expect(find.text('24×7'), findsOneWidget, reason: 'the picked frequency, in its word');
    });

    testWidgets('the answers go at the top of the description, the text after a blank line', (tester) async {
      await open(tester);
      await fillWhere(tester);
      await pickFrom(tester, 'detail-frequency', '24×7');
      await type(tester, 'detail-sites', '3');
      await type(tester, 'text', 'Armed guards at both gates.');
      await postIt(tester);
      expect(repo.created.single['description'], 'Frequency: 24x7\nNumber of sites: 3\n\nArmed guards at both gates.');
      expect(find.text('Enquiry Posted'), findsOneWidget);
    });

    testWidgets('with a detail answered the description may be left empty, and the counter counts what is sent', (
      tester,
    ) async {
      await open(tester);
      await fillWhere(tester);
      expect(tester.widget<Text>(key('text-count')).data, '0 / 5,000');
      await pickFrom(tester, 'detail-frequency', '24×7');
      await type(tester, 'detail-sites', '3');
      const composed = 'Frequency: 24x7\nNumber of sites: 3';
      expect(tester.widget<Text>(key('text-count')).data, '${composed.length} / 5,000');
      expect(find.text('Detailed Requirement Description  Optional'), findsOneWidget);
      await postIt(tester);
      expect(repo.created.single['description'], composed);
    });

    testWidgets('an empty enquiry is refused in the website\'s words', (tester) async {
      await open(tester);
      await tester.tap(key('send'));
      await settle(tester, 12);
      expect(key('problem-text'), findsOneWidget);
      expect(tester.widget<Text>(key('text-error')).data, 'Add a detailed description of your requirement');
      expect(repo.created, isEmpty);
    });

    testWidgets('too short counts the details with the text', (tester) async {
      await open(tester);
      await type(tester, 'detail-sites', '3');
      await tester.tap(key('send'));
      await settle(tester, 12);
      expect(
        tester.widget<Text>(key('text-error')).data,
        'Add a little more detail: at least 20 characters (18 so far)',
        reason: '"Number of sites: 3" is 18 characters',
      );
    });

    testWidgets('a past start day says so under the field and leads the list of things to fix to the block', (
      tester,
    ) async {
      await describe('Start date: 1 Oct 2026\n\nArmed guards at both gates for the whole campus.');
      await open(tester, editId: DemoRfqRepository.securityId);
      expect(find.text('1 Oct 2026'), findsOneWidget);
      expect(find.text('Pick today or a later date'), findsOneWidget);
      await tester.tap(key('send'));
      await settle(tester, 12);
      expect(key('problem-details'), findsOneWidget);
      expect(find.textContaining('Key Requirement Details: '), findsOneWidget);
      expect(repo.patched, isEmpty);
    });

    testWidgets('editing reads the answers back into their fields and leaves the rest as text', (tester) async {
      await describe('Frequency: Daily\nNumber of sites: 3\nStart date: 15 Nov 2026\n\nArmed guards at both gates.');
      await open(tester, editId: DemoRfqRepository.securityId);
      expect(countOf(tester), '3 of 6 answered');
      expect(find.descendant(of: key('detail-frequency'), matching: find.text('Daily')), findsOneWidget);
      expect(find.descendant(of: key('detail-start'), matching: find.text('15 Nov 2026')), findsOneWidget);
      expect(tester.widget<TextField>(key('detail-sites')).controller!.text, '3');
      expect(tester.widget<TextField>(key('text')).controller!.text, 'Armed guards at both gates.');

      await tester.tap(key('send'));
      await settle(tester, 12);
      expect(
        repo.patched.single.$2['description'],
        'Frequency: Daily\nStart date: 15 Nov 2026\nNumber of sites: 3\n\nArmed guards at both gates.',
        reason: 'in the form\'s order',
      );
    });

    testWidgets('"Post a Similar Requirement" reads them back the same way', (tester) async {
      await describe('Working hours: 7 am – 7 pm\nNumber of sites: 2\n\nArmed guards at both gates.');
      await open(tester, copyFrom: DemoRfqRepository.securityId);
      expect(countOf(tester), '2 of 6 answered');
      expect(tester.widget<TextField>(key('detail-hours')).controller!.text, '7 am – 7 pm');
      expect(tester.widget<TextField>(key('detail-sites')).controller!.text, '2');
      expect(tester.widget<TextField>(key('text')).controller!.text, 'Armed guards at both gates.');
    });

    testWidgets('an RFQ\'s text is its Scope of Services until a detail is answered', (tester) async {
      await open(tester, kind: RfqKind.rfq);
      expect(find.text('Scope of Services'), findsOneWidget);
      await type(tester, 'detail-size', '45,000 sq ft');
      expect(find.text('Scope of Services'), findsNothing);
      expect(find.text('Detailed Requirement Description  Optional'), findsOneWidget);
    });
  });
}
