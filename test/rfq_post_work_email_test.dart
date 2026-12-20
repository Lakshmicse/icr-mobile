import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/rfq/post_rfq_screen.dart';
import 'package:icr_mobile/features/rfq/rfq_links.dart';
import 'package:icr_mobile/features/rfq/rfq_models.dart';
import 'package:icr_mobile/features/rfq/widgets/composer_parts.dart' show SectionCard;

import 'helpers/fonts.dart';
import 'rfq_fakes.dart';
import 'work_email_fakes.dart';

/// Someone acting for no company posts an enquiry with a proven work email (the website's `YourDetailsFields` with
/// `WorkEmailField`; the API's `verifiedWorkEmail`): the field takes the locked Business Email's place, the form waits
/// for the code, and the requirement carries that address, never the account's.
void main() {
  late _Repo repo;
  late FakeWorkEmailRepository emails;

  const pooja = Poster(
    id: 'pooja',
    name: 'Pooja Professional',
    email: 'pooja@icr.test',
    role: 'PROFESSIONAL',
    phone: '+919800000001',
  );
  const workEmailNeeded =
      'Confirm your work email before you send an enquiry. Suppliers reply to that address, and it shows them where '
      'you work.';

  setUpAll(loadAppFonts);
  setUp(() {
    RfqClock.now = () => DateTime.utc(2026, 10, 25, 9);
    repo = _Repo(now: RfqClock.now())
      ..poster = pooja
      ..posting = const PostingOptions(names: ['Zenith Hospitals']);
    emails = FakeWorkEmailRepository(personalUnverified);
  });
  tearDown(RfqClock.reset);

  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> open(WidgetTester tester, {String? editId}) async {
    tester.view.physicalSize = const Size(390, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: PostRfqScreen(repository: repo, links: RecordingRfqLinks(), editRfqId: editId, workEmail: emails),
      ),
    );
    await settle(tester, 8);
  }

  Future<void> tapKey(WidgetTester tester, String k, {int frames = 8}) async {
    await tester.ensureVisible(key(k));
    await tester.tap(key(k));
    await settle(tester, frames);
  }

  Future<void> pickFrom(WidgetTester tester, String field, String option) async {
    await tapKey(tester, field, frames: 10);
    await tester.tap(find.text(option).last);
    await settle(tester, 10);
  }

  Future<void> fillEnquiry(WidgetTester tester) async {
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
    await tester.enterText(key('text'), 'Round-the-clock guarding for our Pune campus, three shifts.');
    await tester.pump();
  }

  Future<void> send(WidgetTester tester) async {
    await tester.tap(key('send'));
    await settle(tester, 12);
  }

  bool detailsDone(WidgetTester tester) => tester
      .widget<SectionCard>(find.ancestor(of: find.text('Buyer Details'), matching: find.byType(SectionCard)).first)
      .done;

  testWidgets('an unproven work email takes the Business Email\'s place, and nothing goes until it is proven', (
    tester,
  ) async {
    await open(tester);
    expect(key('work-email'), findsOneWidget);
    expect(key('contact-email'), findsNothing);
    expect(find.text('pooja@zenithhospitals.in'), findsOneWidget);
    expect(key('work-email-unverified'), findsOneWidget);
    expect(detailsDone(tester), isFalse, reason: 'Buyer Details waits for the code');

    await fillEnquiry(tester);
    await send(tester);
    expect(key('problem-email'), findsOneWidget);
    expect(find.text('Business Email: Confirm your business email with the code we send to it'), findsOneWidget);
    expect(key('review-confirm'), findsNothing, reason: 'the review is not offered');
    expect(repo.created, isEmpty);

    // Verify sends a code to the address on file; the test note's code proves it.
    await tapKey(tester, 'work-email-verify');
    expect(emails.sent, ['pooja@zenithhospitals.in']);
    await tapKey(tester, 'testCode.use');
    expect(key('work-email-verified'), findsOneWidget);
    expect(key('problem-email'), findsNothing);
    expect(detailsDone(tester), isTrue);

    await send(tester);
    await tester.tap(key('review-confirm'));
    await settle(tester, 12);
    expect(repo.created.single['contactEmail'], 'pooja@zenithhospitals.in');
    expect(repo.created.single['companyName'], 'Zenith Hospitals');
  });

  testWidgets('a new address is typed, sent a code and proven in place', (tester) async {
    emails = FakeWorkEmailRepository(personalSender);
    await open(tester);
    expect(key('work-email-input'), findsOneWidget, reason: 'nothing on file: the box is open');
    await tester.enterText(key('work-email-input'), 'pooja@zenith.in');
    await tester.pump();
    await tapKey(tester, 'work-email-send');
    await tester.enterText(key('work-email-code'), '123456');
    await tester.pump();
    await tapKey(tester, 'work-email-verify');
    expect(emails.checked.single, (email: 'pooja@zenith.in', code: '123456'));
    expect(key('work-email-verified'), findsOneWidget);
    await fillEnquiry(tester);
    await send(tester);
    await tester.tap(key('review-confirm'));
    await settle(tester, 12);
    expect(repo.created.single['contactEmail'], 'pooja@zenith.in');
  });

  testWidgets('already proven: the address shows with its chip, the review names it, and the form sends', (
    tester,
  ) async {
    emails = FakeWorkEmailRepository(personalVerified);
    await open(tester);
    expect(key('work-email-verified'), findsOneWidget);
    expect(detailsDone(tester), isTrue);
    await fillEnquiry(tester);
    await send(tester);
    expect(
      find.descendant(of: key('review-details-Contact'), matching: find.textContaining('pooja@zenithhospitals.in')),
      findsOneWidget,
    );
    await tester.tap(key('review-confirm'));
    await settle(tester, 12);
    expect(repo.created.single['contactEmail'], 'pooja@zenithhospitals.in');
    expect(repo.created.single['contactEmail'], isNot(pooja.email), reason: 'never the account\'s address');
  });

  testWidgets('a buyer at a company keeps the account\'s address, locked', (tester) async {
    repo.poster = const Poster(
      id: 'buyer',
      name: 'Bharat Buyer',
      email: 'buyer@icr.dev',
      role: 'BUYER',
      companyId: 'co-bharat',
      companyName: 'Bharat Facilities',
    );
    await open(tester);
    expect(key('contact-email'), findsOneWidget);
    expect(key('work-email'), findsNothing);
    expect(tester.widget<TextField>(key('contact-email')).controller!.text, 'buyer@icr.dev');
    expect(emails.senderReads, 0, reason: 'the work email is not read for them');
  });

  testWidgets('editing a requirement posted with no company asks for the proof too', (tester) async {
    final posted = await repo.create({
      'kind': 'ENQUIRY',
      'status': 'PUBLISHED',
      'title': 'Guarding — Security Services',
      'description': 'Round-the-clock guarding for our Pune campus, three shifts.',
      'facilityType': 'IT & ITES',
      'locations': ['Pune'],
      'category': 'SECURITY',
      'contactEmail': 'pooja@zenithhospitals.in',
    });
    repo.created.clear();
    await open(tester, editId: posted.id);
    expect(find.text('Edit Requirement'), findsOneWidget);
    expect(key('work-email'), findsOneWidget);
    expect(key('contact-email'), findsNothing);
    await send(tester);
    expect(key('problem-email'), findsOneWidget);
    expect(repo.patched, isEmpty);
  });

  testWidgets('the API\'s WORK_EMAIL_NEEDED puts its sentence under the field and goes to it', (tester) async {
    emails = FakeWorkEmailRepository(personalVerified);
    await open(tester);
    await fillEnquiry(tester);
    // A phone's height, scrolled to the end of the form.
    tester.view.physicalSize = const Size(390, 844);
    await settle(tester);
    final form = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    final position = tester.state<ScrollableState>(form).position;
    position.jumpTo(position.maxScrollExtent);
    await settle(tester);
    expect(key('work-email'), findsNothing, reason: 'off screen, so not built');

    repo.refuseCreate = ApiError(workEmailNeeded, statusCode: 403, code: 'WORK_EMAIL_NEEDED');
    await send(tester);
    await tester.tap(key('review-confirm'));
    await tester.pumpAndSettle();
    expect(key('review-confirm'), findsNothing, reason: 'the review closed');
    expect(find.text(workEmailNeeded), findsOneWidget);
    expect(key('work-email-unverified'), findsOneWidget);
    final top = tester.getTopLeft(key('work-email')).dy;
    expect(top, inInclusiveRange(0, 844), reason: 'the form went to the field');
    expect(repo.created, isEmpty);
  });
}

/// The sample repository, whose create can be refused with an API error carrying a code.
class _Repo extends FlakyRfqRepository {
  _Repo({super.now});

  ApiError? refuseCreate;

  @override
  Future<PostResult> create(Map<String, dynamic> body) {
    final refusal = refuseCreate;
    if (refusal != null) {
      refuseCreate = null;
      return Future.error(refusal);
    }
    return super.create(body);
  }
}
