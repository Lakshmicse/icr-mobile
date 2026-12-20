import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/pairing_screen.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/purchase_sheet.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/forms.dart' show RatingStars;
import 'package:icr_mobile/features/mentorship_my/widgets/intent_form.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:icr_mobile/features/payments/payment_screen.dart' show PaymentOutcome, PaymentServices;
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/mentee_side_world.dart';
import 'helpers/my_mentoring_hub.dart';

/// Every button and ⋯ item of My Mentoring Sessions (contract §4.3–§4.8): the endpoint it calls, the body it sends,
/// what it reads again after, and what the member is told.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Future<(FakeApi, LinkRecorder, MenteeSideWorld)> pump(
    WidgetTester tester, {
    MenteeSideWorld? world,
    MenteeTab? tab,
    Map<String, Reply> extra = const {},
  }) async {
    final w = world ?? MenteeSideWorld();
    final api = w.api(extra: extra);
    tester.view.physicalSize = const Size(822, 6000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final rec = LinkRecorder();
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: api.client(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: menteeSessionsPage(api, rec, tab: tab),
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
    return (api, rec, w);
  }

  Finder inRow(String key, String text) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));

  Future<void> tapIn(WidgetTester tester, String key, String text) async {
    final f = inRow(key, text);
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await settle(tester);
  }

  Future<void> menu(WidgetTester tester, String moreKey, String item) async {
    await tester.ensureVisible(find.byKey(ValueKey(moreKey)));
    await tester.tap(find.byKey(ValueKey(moreKey)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item).last);
    await settle(tester);
  }

  /// How many times the purchases of [scope] (and [requests]) were read.
  int reads(FakeApi api, String scope, [String? requests]) => api.requests
      .where(
        (r) =>
            r.path == '/mentor-services/purchases/mine' &&
            r.queryParameters['scope'] == scope &&
            (requests == null || r.queryParameters['requests'] == requests),
      )
      .length;

  int selected(WidgetTester tester) => tester.widget<SegmentTabs>(find.byType(SegmentTabs)).selected;

  Color? tint(WidgetTester tester, String key) => tester.widget<MentoringCard>(find.byKey(ValueKey(key))).tint;

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f.first).dy;

  /// [text] inside the purchase sheet that is open.
  Finder inSheet(String text) => find.descendant(of: find.byType(PurchaseSheet), matching: find.text(text));

  /// Opens a row's purchase sheet by tapping its title.
  Future<void> openSheet(WidgetTester tester, String key, String title) async {
    await tapIn(tester, key, title);
    expect(find.byType(PurchaseSheet), findsOneWidget);
  }

  /// Stands in for the app's payment view: pays (or gives up) at once.
  void payInTest(PaymentOutcome outcome) {
    PaymentServices.pay = (context, {required action, required fields, String title = ''}) async => outcome;
    addTearDown(PaymentServices.reset);
  }

  group('a 1:1 asked for (Requests)', () {
    testWidgets('accepting the time set books it to pay for: it moves to Mentors › Action Needed', (tester) async {
      final (api, _, w) = await pump(tester, tab: MenteeTab.requests);
      final before = reads(api, 'all', 'only');
      await tapIn(tester, 'sreq-p-contract', 'Accept This Time');
      expect(find.text('Accept the Time Bhavna Set?'), findsOneWidget);
      await tester.tap(find.text('Accept and Confirm'));
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-contract/accept-time'), {'useCredit': false});
      expect(w.purchase('p-contract')['status'], 'CONFIRMED');
      expect(reads(api, 'all', 'only'), greaterThan(before));
      expect(find.text('Accepted. Pay to confirm it.'), findsOneWidget);
      expect(find.byKey(const ValueKey('sreq-p-contract')), findsNothing);
      expect(tester.widget<SegmentTabs>(find.byType(SegmentTabs)).badges, [0, 0, 0, 0, 0]);
    });

    testWidgets('asking for another time sends the times that suit; it is hidden after two', (tester) async {
      final (api, _, w) = await pump(tester, tab: MenteeTab.requests);
      await tapIn(tester, 'sreq-p-contract', 'Ask for Another Time');
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'Weekday evenings after 7 pm');
      await tester.tap(find.text('Send to Bhavna'));
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-contract/decline-time'), {
        'note': 'Weekday evenings after 7 pm',
      });
      expect(w.purchase('p-contract')['status'], 'REQUESTED');
      expect(inRow('sreq-p-contract', 'Requested'), findsOneWidget);
      expect(inRow('sreq-p-contract', 'You asked for another time: Weekday evenings after 7 pm'), findsOneWidget);
    });

    testWidgets('a time sent back twice can no longer be sent back', (tester) async {
      final w = MenteeSideWorld();
      final row = w.purchase('p-contract');
      row['request'] = {...(row['request']! as Map<String, Object?>), 'timeDeclineCount': 2};
      await pump(tester, world: w, tab: MenteeTab.requests);
      expect(inRow('sreq-p-contract', 'Accept This Time'), findsOneWidget);
      expect(inRow('sreq-p-contract', 'Ask for Another Time'), findsNothing);
    });

    testWidgets('withdrawing asks first, then closes it and moves it under Earlier', (tester) async {
      final (api, _, w) = await pump(tester, tab: MenteeTab.requests);
      await tapIn(tester, 'sreq-p-interview', 'Withdraw');
      expect(find.byKey(const ValueKey('withdraw-confirm')), findsOneWidget);
      expect(api.count('POST /mentor-services/purchases/p-interview/withdraw'), 0);
      await tester.tap(find.byKey(const ValueKey('withdraw-yes')));
      await settle(tester);
      await settle(tester);
      expect(api.count('POST /mentor-services/purchases/p-interview/withdraw'), 1);
      expect(w.purchase('p-interview')['status'], 'CANCELLED');
      expect(find.text('Request withdrawn.'), findsOneWidget);
      expect(find.text('Earlier (2)'), findsOneWidget);
    });
  });

  group('paying', () {
    testWidgets('a booking to pay for shows the quote, then is paid in the app', (tester) async {
      final (api, _, w) = await pump(tester);
      await tapIn(tester, 'purchase-p-lease', 'Pay ₹999');
      expect(find.text('Pay for My Session'), findsOneWidget);
      await tester.tap(find.text('Pay ₹999').last);
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-lease/pay'), {'useCredit': false});
      expect(w.purchase('p-lease')['status'], 'PAID');
      expect(find.text('The session is booked.'), findsOneWidget);
      expect(inRow('purchase-p-lease', 'Booked'), findsOneWidget);
    });

    testWidgets('a real payment received says where to find it: My Mentoring Sessions', (tester) async {
      payInTest(PaymentOutcome.success);
      final (api, _, _) = await pump(tester, world: MenteeSideWorld(live: true));
      await tapIn(tester, 'purchase-p-lease', 'Pay ₹999');
      expect(find.byKey(const ValueKey('pay-handoff')), findsOneWidget);
      await tester.tap(find.text('Pay ₹999').last);
      await settle(tester);
      await settle(tester);
      expect(api.count('POST /mentor-services/purchases/p-lease/pay'), 1);
      expect(find.text('Payment received. You will find it under My Mentoring Sessions.'), findsOneWidget);
    });

    testWidgets('a payment given up says it will appear under My Mentoring Sessions if it went through', (
      tester,
    ) async {
      payInTest(PaymentOutcome.cancelled);
      await pump(tester, world: MenteeSideWorld(live: true));
      await tapIn(tester, 'purchase-p-lease', 'Pay ₹999');
      await tester.tap(find.text('Pay ₹999').last);
      await settle(tester);
      await settle(tester);
      expect(
        find.text(
          'The payment was not completed. If you paid, it will appear under My Mentoring Sessions within a minute.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a programme the mentor accepted is paid for from its row', (tester) async {
      final w = MenteeSideWorld();
      w.term('t-portfolio')['status'] = 'PENDING_PAYMENT';
      final (api, _, _) = await pump(tester, world: w);
      expect(inRow('term-t-portfolio', 'Chetan accepted. Payment of ₹9,999 starts it.'), findsOneWidget);
      await tapIn(tester, 'term-t-portfolio', 'Pay ₹9,999');
      expect(find.text('Pay for My Programme'), findsOneWidget);
      await tester.tap(find.text('Pay ₹9,999').last);
      await settle(tester);
      await settle(tester);
      expect(api.count('POST /mentor-plans/subscriptions/t-portfolio/pay'), 1);
      expect(w.term('t-portfolio')['status'], 'ACTIVE');
    });
  });

  group('a booked call', () {
    testWidgets('cancelling a booking not paid for asks a reason of five characters', (tester) async {
      final (api, _, w) = await pump(tester);
      await tapIn(tester, 'purchase-p-lease', 'Cancel');
      expect(find.text('Cancel This Unpaid Session?'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'A site shutdown came up');
      await tester.tap(find.text('Cancel Session'));
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-lease/cancel'), {'reason': 'A site shutdown came up'});
      expect(w.purchase('p-lease')['status'], 'CANCELLED');
      expect(find.byKey(const ValueKey('purchase-p-lease')), findsNothing);
    });

    testWidgets('a booked call is cancelled from its ⋯ on Upcoming', (tester) async {
      final (api, _, _) = await pump(tester, tab: MenteeTab.upcoming);
      await menu(tester, 'session-more-call-b-chiller', 'Cancel Session');
      expect(find.text('Cancel This Session?'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'A plant shutdown came up');
      await tester.tap(find.text('Cancel Session').last);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-chiller/cancel'), {'reason': 'A plant shutdown came up'});
    });

    testWidgets('the mentor\'s new time is accepted from its callout', (tester) async {
      final (api, _, _) = await pump(tester);
      final before = reads(api, 'open', 'exclude');
      await tapIn(tester, 'purchase-p-chiller', 'Accept New Time');
      await settle(tester);
      expect(api.count('POST /mentor-services/purchases/p-chiller/reschedule/accept'), 1);
      expect(reads(api, 'open', 'exclude'), greaterThan(before));
      expect(find.text('Moved to the new time.'), findsOneWidget);
      expect(find.byKey(const ValueKey('move-on-me-p-chiller')), findsNothing);
      expect(inRow('purchase-p-chiller', 'Fri 11 Dec, 6:00 PM (in 4 days) · 45 min · Video Call'), findsOneWidget);
    });

    testWidgets('or the booked time is kept, with a note', (tester) async {
      final (api, _, _) = await pump(tester);
      await tapIn(tester, 'purchase-p-chiller', 'Keep the Booked Time');
      expect(find.text('Keep the Booked Time?'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'That day does not work for me');
      await tester.tap(find.text('Keep the Booked Time').last);
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-chiller/reschedule/decline'), {
        'reason': 'That day does not work for me',
      });
      expect(find.byKey(const ValueKey('move-on-me-p-chiller')), findsNothing);
    });

    testWidgets('the member\'s own ask to move is withdrawn, from Mentors and from Upcoming', (tester) async {
      final w = MenteeSideWorld();
      final b = w.purchase('p-chiller')['booking']! as Map<String, Object?>;
      b['proposedBy'] = 'BUYER';
      final (api, _, _) = await pump(tester, world: w);
      expect(
        inRow('purchase-p-chiller', 'You asked to move this to Fri 11 Dec, 6:00 PM. Waiting for Vivek.'),
        findsOneWidget,
      );
      // Drawn red, as the same withdrawal is in the ⋯ (design-6).
      final withdraw = find.descendant(
        of: find.byKey(const ValueKey('purchase-p-chiller')),
        matching: find.widgetWithText(QuietButton, 'Withdraw Request'),
      );
      expect(tester.widget<QuietButton>(withdraw).danger, isTrue);
      await tapIn(tester, 'purchase-p-chiller', 'Withdraw Request');
      await settle(tester);
      expect(api.count('POST /mentor-services/purchases/p-chiller/reschedule/decline'), 1);
      expect(find.text('Request withdrawn.'), findsOneWidget);
      expect(find.byKey(const ValueKey('move-on-them-p-chiller')), findsNothing);
    });

    testWidgets('Upcoming\'s ⋯ withdraws the member\'s ask to move', (tester) async {
      final w = MenteeSideWorld();
      final b = w.purchase('p-chiller')['booking']! as Map<String, Object?>;
      b['proposedBy'] = 'BUYER';
      final (api, _, _) = await pump(tester, world: w, tab: MenteeTab.upcoming);
      expect(inRow('session-item-call-b-chiller', 'Awaiting Mentor'), findsOneWidget);
      await menu(tester, 'session-more-call-b-chiller', 'Withdraw Request');
      expect(api.count('POST /mentor-services/purchases/p-chiller/reschedule/decline'), 1);
    });

    testWidgets('asking to move a call picks a time from the mentor\'s hours (R4: "Ask to Move")', (tester) async {
      final w = MenteeSideWorld();
      w.purchase('p-chiller')['booking'] = bookingJson(id: 'b-chiller', at: designDay(9, 17), minutes: 45);
      w.bookings.first['proposedScheduledAt'] = null;
      final (api, _, _) = await pump(tester, world: w, tab: MenteeTab.upcoming);
      await menu(tester, 'session-more-call-b-chiller', 'Ask to Move');
      expect(find.text('Ask to Move This Call'), findsOneWidget);
      await tester.tap(find.text('6:00 PM'));
      await tester.pump();
      await tester.tap(find.text('Ask to Move').last);
      await settle(tester);
      await settle(tester);
      final body = api.bodyOf('POST /mentor-services/purchases/p-chiller/reschedule')! as Map;
      expect(DateTime.parse(body['scheduledAt'] as String).isAtSameMomentAs(designDay(10, 18)), isTrue);
    });

    testWidgets('Message opens the booking\'s thread through the record', (tester) async {
      final (api, rec, _) = await pump(tester);
      await tapIn(tester, 'purchase-p-chiller', 'Message');
      expect(api.count('POST /mentor-services/purchases/p-chiller/conversation'), 1);
      expect(rec.opened, ['conversation:conv-p-chiller']);
    });
  });

  group('after it took place (Past)', () {
    testWidgets('a review: stars and an optional comment; then the button goes', (tester) async {
      final (api, _, w) = await pump(tester, tab: MenteeTab.past);
      await tapIn(tester, 'closed-p-tracker', 'Leave a Review');
      await tester.tap(find.byWidgetPredicate((w) => w is Icon && w.icon == Icons.star_outline_rounded).last);
      await tester.pump();
      await tester.tap(find.text('Send Review'));
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-tracker/review'), {'rating': 5, 'anonymous': false});
      expect(w.purchase('p-tracker')['hasReview'], isTrue);
      expect(find.text('Thank you. Your review is on Chetan\'s profile.'), findsOneWidget);
      expect(inRow('closed-p-tracker', 'Leave a Review'), findsNothing);
    });

    testWidgets('a problem is reported from the row\'s ⋯ (ten characters at least)', (tester) async {
      final (api, _, _) = await pump(tester, tab: MenteeTab.past);
      await menu(tester, 'closed-more-p-tracker', 'Report a Problem');
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'short');
      await tester.tap(find.text('Send Report'));
      await tester.pump();
      expect(find.text('Enter at least 10 characters.'), findsOneWidget);
      expect(api.count('POST /mentor-services/purchases/p-tracker/report-issue'), 0);
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'The file would not open on my phone');
      await tester.tap(find.text('Send Report'));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-tracker/report-issue'), {
        'note': 'The file would not open on my phone',
      });
      expect(find.text('Sent. ICR will review it.'), findsOneWidget);
    });

    // The API keeps a purchase with an open report open (`openPurchaseWhere`), so after the reload it leaves Past
    // and is listed under Mentors › Active, saying so.
    testWidgets('a reported purchase leaves Past for Mentors › Active, where its report is shown', (tester) async {
      await pump(tester, tab: MenteeTab.past);
      await menu(tester, 'closed-more-p-tracker', 'Report a Problem');
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'The file would not open on my phone');
      await tester.tap(find.text('Send Report'));
      await settle(tester);
      await settle(tester);
      expect(find.byKey(const ValueKey('closed-p-tracker')), findsNothing);
      await tester.tap(find.descendant(of: find.byType(SegmentTabs), matching: find.textContaining('Mentors')));
      await settle(tester);
      expect(inRow('purchase-p-tracker', 'Problem reported on 7 Dec. The ICR team is reviewing it.'), findsOneWidget);
      expect(inRow('purchase-p-tracker', 'Withdraw Report'), findsOneWidget);
    });

    testWidgets('a bought file is read with the session\'s token and handed to the share sheet', (tester) async {
      final (api, rec, _) = await pump(tester, tab: MenteeTab.past);
      await tapIn(tester, 'closed-p-tracker', 'Download');
      expect(api.requests.any((r) => r.path.endsWith('/uploads/lease-tracker.xlsx')), isTrue);
      expect(rec.shared.single, startsWith('lease-tracker.xlsx:'));
    });

    testWidgets('Add Notes and a held session open the mentorship', (tester) async {
      await pump(tester, tab: MenteeTab.past);
      await tapIn(tester, 'session-item-session-s-bhavna-2', 'Add Notes');
      expect(tester.widget<PairingScreen>(find.byType(PairingScreen)).id, 'pair-bhavna');
    });
  });

  group('requests to be mentored', () {
    testWidgets('a pending request is withdrawn after today\'s dialog', (tester) async {
      final (api, _, _) = await pump(tester, tab: MenteeTab.requests);
      final before = api.count('GET /mentorship/requests/mine');
      await tapIn(tester, 'request-req-aarav', 'Withdraw');
      expect(find.text('Withdraw This Request?'), findsOneWidget);
      expect(find.text('Aarav will no longer see it. You can ask again later.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('withdraw-request-yes')));
      await settle(tester);
      expect(api.count('POST /mentorship/requests/req-aarav/withdraw'), 1);
      expect(api.count('GET /mentorship/requests/mine'), greaterThan(before));
      expect(find.text('Request withdrawn.'), findsOneWidget);
      expect(inRow('request-req-aarav', 'Withdrawn'), findsOneWidget);
    });

    testWidgets('View Profile opens the mentor; Find Similar Mentors, the directory on its domain', (tester) async {
      final w = MenteeSideWorld();
      final (_, rec, _) = await pump(tester, world: w, tab: MenteeTab.requests);
      await tapIn(tester, 'request-req-aarav', 'View Profile');
      await tapIn(tester, 'request-req-bina', 'Find Similar Mentors');
      expect(rec.opened, ['mentor:mp-aarav', 'directory'], reason: 'with no domain, the directory itself');
    });

    testWidgets('Find Similar Mentors on a request with domains opens Find Mentors on the first', (tester) async {
      final w = MenteeSideWorld();
      w.sent[1] = {
        ...w.sent[1],
        'focusAreas': ['Space Planning', 'Health and Safety'],
      };
      final (_, rec, _) = await pump(tester, world: w, tab: MenteeTab.requests);
      await tapIn(tester, 'request-req-bina', 'Find Similar Mentors');
      expect(rec.sites, ['/mentorship/mentors?category=Space+Planning']);
    });

    testWidgets('Send a New Request opens the mentor who declined', (tester) async {
      final (_, rec, _) = await pump(tester, tab: MenteeTab.requests);
      await tester.tap(find.byKey(const ValueKey('fold-Earlier')));
      await tester.pumpAndSettle();
      await tapIn(tester, 'sreq-p-audit', 'Send a New Request');
      expect(rec.opened, ['mentor:mp-vivek']);
    });
  });

  group('sessions in a mentorship (Upcoming)', () {
    testWidgets('a time the member asked for is withdrawn (asks first)', (tester) async {
      final (api, _, w) = await pump(tester, tab: MenteeTab.upcoming);
      final before = api.count('GET /mentorship/sessions');
      await menu(tester, 'session-more-session-s-chetan-jan', 'Withdraw Request');
      expect(find.byKey(const ValueKey('withdraw-confirm')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('withdraw-yes')));
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentorship/pair-chetan/sessions/s-chetan-jan/cancel'), {
        'reason': 'Withdrawn by the mentee.',
      });
      expect(api.count('GET /mentorship/sessions'), greaterThan(before));
      expect(find.text('Request withdrawn.'), findsOneWidget);
      expect(w.sessions.firstWhere((s) => s['id'] == 's-chetan-jan')['status'], 'CANCELLED');
      expect(inRow('session-item-session-s-chetan-jan', 'Cancelled'), findsOneWidget);
    });

    testWidgets('a booked session is cancelled with a reason', (tester) async {
      final (api, _, _) = await pump(tester, tab: MenteeTab.upcoming);
      await menu(tester, 'session-more-session-s-chetan-today', 'Cancel Session');
      expect(find.text('Cancel This Session?'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'An audit overran');
      await tester.tap(find.text('Cancel Session').last);
      await settle(tester);
      expect(api.bodyOf('POST /mentorship/pair-chetan/sessions/s-chetan-today/cancel'), {'reason': 'An audit overran'});
    });

    testWidgets('Move Session opens the mentorship\'s own form (R4)', (tester) async {
      await pump(tester, tab: MenteeTab.upcoming);
      await menu(tester, 'session-more-session-s-chetan-today', 'Move Session');
      expect(find.text('Move This Session'), findsOneWidget);
    });

    testWidgets('Open Mentorship, a row\'s tap and Message reach the pairing', (tester) async {
      final (api, rec, _) = await pump(tester, tab: MenteeTab.upcoming);
      await tapIn(tester, 'session-item-session-s-chetan-today', 'Message');
      expect(api.count('POST /mentorship/pair-chetan/conversation'), 1);
      expect(rec.opened, ['conversation:conv-pair-chetan']);
      await menu(tester, 'session-more-session-s-bhavna-3', 'Open Mentorship');
      expect(tester.widget<PairingScreen>(find.byType(PairingScreen)).id, 'pair-bhavna');
    });

    testWidgets('Review Request opens Requests on the time set, ringed', (tester) async {
      await pump(tester, tab: MenteeTab.upcoming);
      await tapIn(tester, 'session-item-held-p-contract', 'Review Request');
      expect(selected(tester), MenteeTab.requests.index);
      expect(tint(tester, 'sreq-p-contract'), MentoringColors.focus);
    });

    testWidgets('Review the Move opens Mentors on the move, ringed', (tester) async {
      await pump(tester, tab: MenteeTab.upcoming);
      await tapIn(tester, 'session-item-call-b-chiller', 'Review the Move');
      expect(selected(tester), MenteeTab.mentors.index);
      expect(tint(tester, 'purchase-p-chiller'), MentoringColors.focus);
    });

    testWidgets('Pay on a row of Upcoming opens the quote', (tester) async {
      await pump(tester, tab: MenteeTab.upcoming);
      await tapIn(tester, 'session-item-call-b-lease', 'Pay ₹999');
      expect(find.text('Pay for My Session'), findsOneWidget);
    });
  });

  group('mentors, plans, seats and cohort places (Mentors)', () {
    testWidgets('Open and Message on a mentor', (tester) async {
      final (api, rec, _) = await pump(tester);
      await tapIn(tester, 'mentor-pair-chetan', 'Message');
      expect(api.count('POST /mentorship/pair-chetan/conversation'), 1);
      expect(rec.opened, ['conversation:conv-pair-chetan']);
      await tapIn(tester, 'mentor-pair-bhavna', 'Open');
      expect(tester.widget<PairingScreen>(find.byType(PairingScreen)).id, 'pair-bhavna');
    });

    testWidgets('a programme waiting on the mentor is withdrawn (asks first)', (tester) async {
      final (api, _, w) = await pump(tester);
      await tapIn(tester, 'term-t-portfolio', 'Withdraw');
      await tester.tap(find.byKey(const ValueKey('withdraw-yes')));
      await settle(tester);
      expect(api.count('POST /mentor-plans/subscriptions/t-portfolio/cancel'), 1);
      expect(w.terms.any((t) => t['id'] == 't-portfolio'), isFalse);
      expect(find.text('Request withdrawn.'), findsOneWidget);
      expect(find.byKey(const ValueKey('term-t-portfolio')), findsNothing);
    });

    testWidgets('a free seat is given up; a cohort place is withdrawn', (tester) async {
      final w = MenteeSideWorld();
      w.seats.add(
        hostedGroupJson(
          'g-clinic',
          title: 'Soft Services Open Clinic',
          occurrences: [occurrenceJson('o-clinic', seq: 1, at: designDay(18, 17))],
          myStatus: 'REGISTERED',
        ),
      );
      w.enrolments.add(MenteeSideWorld.enrolmentJson('e-1'));
      final (api, _, _) = await pump(tester, world: w);
      expect(inRow('seat-g-clinic', 'Fri 18 Dec, 5:00 PM'), findsOneWidget);
      await tapIn(tester, 'seat-g-clinic', 'Give Up Seat');
      expect(api.count('DELETE /mentorship/group-sessions/g-clinic/register'), 1);
      expect(find.text('You gave up your seat.'), findsOneWidget);
      expect(find.byKey(const ValueKey('seat-g-clinic')), findsNothing);
      expect(inRow('enrolment-e-1', 'Cohort Programme · Applied as Mentee'), findsOneWidget);
      await tapIn(tester, 'enrolment-e-1', 'Withdraw');
      await tester.tap(find.byKey(const ValueKey('withdraw-yes')));
      await settle(tester);
      expect(api.count('POST /mentorship/programmes/enrolments/e-1/withdraw'), 1);
      expect(find.text('Application withdrawn.'), findsOneWidget);
    });
  });

  group('goals and the intent', () {
    testWidgets('the intent sheet saves what the member wants from mentoring', (tester) async {
      final (api, _, _) = await pump(tester, tab: MenteeTab.goals);
      await tapIn(tester, 'intent-card', 'Edit');
      expect(find.byType(IntentForm), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('intent-goal')), 'Lead an integrated FM contract.');
      await tester.tap(find.text('Save'));
      await settle(tester);
      await settle(tester);
      final body = api.bodyOf('PUT /mentorship/mentees/me')! as Map;
      expect(body['careerStage'], 'MID_CAREER');
      expect(body['goalSummary'], 'Lead an integrated FM contract.');
      expect(find.text('Saved. Mentors will read this before they answer.'), findsOneWidget);
    });

    // The website's goals form (`GoalsForm.tsx`) offers ICR's certification codes and takes nothing else (an
    // Autocomplete over `CERT_CODES`, no free text), so the sheet offers the same list.
    testWidgets('Target Certification shows the saved code with its name', (tester) async {
      final w = MenteeSideWorld()..intent = {...MenteeSideWorld().intent!, 'targetCertification': 'CFMP'};
      await pump(tester, world: w, tab: MenteeTab.goals);
      expect(find.text('All mentor matching criteria are complete.'), findsOneWidget);
      await tapIn(tester, 'intent-card', 'Edit');
      final field = find.byKey(const ValueKey('intent-certification'));
      expect(field, findsOneWidget);
      expect(tester.widget<DropdownButtonFormField<String?>>(field).initialValue, 'CFMP');
      expect(
        find.descendant(of: field, matching: find.text('CFMP · Certified Facility Management Professional')),
        findsWidgets,
      );
    });

    testWidgets('Target Certification is chosen from ICR\'s list and sent in the save', (tester) async {
      final (api, _, _) = await pump(tester, tab: MenteeTab.goals);
      expect(find.byKey(const ValueKey('missing-Target Certification')), findsOneWidget);
      await tapIn(tester, 'intent-card', 'Edit');
      final field = find.byKey(const ValueKey('intent-certification'));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pumpAndSettle();
      // The website's list, first to last.
      expect(find.text('CCREA · Certified Corporate Real Estate Associate'), findsWidgets);
      expect(find.text('CCFO · Certified Chief Facility Officer'), findsWidgets);
      await tester.tap(find.text('CFMP · Certified Facility Management Professional').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await settle(tester);
      await settle(tester);
      final body = api.bodyOf('PUT /mentorship/mentees/me')! as Map;
      expect(body['targetCertification'], 'CFMP');
      // The matching profile reads it again: nothing is missing any more.
      expect(find.byKey(const ValueKey('missing-Target Certification')), findsNothing);
      expect(find.text('All mentor matching criteria are complete.'), findsOneWidget);
    });

    testWidgets('a save that never touched Target Certification keeps the one set on the website', (tester) async {
      final w = MenteeSideWorld()..intent = {...MenteeSideWorld().intent!, 'targetCertification': 'CFMP'};
      final (api, _, _) = await pump(tester, world: w, tab: MenteeTab.goals);
      await tapIn(tester, 'intent-card', 'Edit');
      await tester.enterText(find.byKey(const ValueKey('intent-goal')), 'Lead an integrated FM contract.');
      await tester.tap(find.text('Save'));
      await settle(tester);
      await settle(tester);
      final body = api.bodyOf('PUT /mentorship/mentees/me')! as Map;
      // The API clears a certification a save leaves out (`upsertMine`), so the save must carry it.
      expect(body['targetCertification'], 'CFMP');
      expect(body['goalSummary'], 'Lead an integrated FM contract.');
    });

    testWidgets('a certification the list does not hold is shown and kept as it is', (tester) async {
      final w = MenteeSideWorld()..intent = {...MenteeSideWorld().intent!, 'targetCertification': 'CFM'};
      final (api, _, _) = await pump(tester, world: w, tab: MenteeTab.goals);
      await tapIn(tester, 'intent-card', 'Edit');
      final field = find.byKey(const ValueKey('intent-certification'));
      expect(tester.widget<DropdownButtonFormField<String?>>(field).initialValue, 'CFM');
      expect(find.descendant(of: field, matching: find.text('CFM')), findsWidgets);
      await tester.tap(find.text('Save'));
      await settle(tester);
      await settle(tester);
      expect((api.bodyOf('PUT /mentorship/mentees/me')! as Map)['targetCertification'], 'CFM');
    });

    testWidgets('choosing None clears Target Certification', (tester) async {
      final w = MenteeSideWorld()..intent = {...MenteeSideWorld().intent!, 'targetCertification': 'CFMP'};
      final (api, _, _) = await pump(tester, world: w, tab: MenteeTab.goals);
      await tapIn(tester, 'intent-card', 'Edit');
      final field = find.byKey(const ValueKey('intent-certification'));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester.tap(find.text('None').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await settle(tester);
      await settle(tester);
      // Left out, which the API stores as no certification (the website sends `undefined` too).
      expect((api.bodyOf('PUT /mentorship/mentees/me')! as Map).containsKey('targetCertification'), isFalse);
    });

    // The approved design, 11 (d): "A missing line: the same sheet, opened at that field."
    testWidgets('a missing line opens the sheet at its field, on a phone', (tester) async {
      final areas = [for (var i = 1; i <= 24; i++) 'Facility Topic $i'];
      final (_, _, _) = await pump(
        tester,
        tab: MenteeTab.goals,
        extra: {
          'GET /mentorship/mentors/facets': (_) => {
            'competencies': [
              for (final a in areas) {'label': a, 'count': 2},
            ],
          },
        },
      );
      tester.view.physicalSize = const Size(822, 1828);
      await tester.pumpAndSettle();
      bool onScreen(Finder f) {
        final r = tester.getRect(f);
        return r.top >= 0 && r.bottom <= 914;
      }

      final field = find.byKey(const ValueKey('intent-certification'));
      // Edit opens the sheet at its top, where the long goals list keeps the certification out of sight.
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('intent-card')), matching: find.text('Edit')));
      await settle(tester);
      expect(onScreen(field), isFalse);
      Navigator.of(tester.element(field)).pop();
      await tester.pumpAndSettle();
      // The missing line opens it at the certification (the tab's list scrolled to it, under the page's header).
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('missing-Target Certification')),
        200,
        scrollable: hubBodyList(),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('missing-Target Certification')));
      await settle(tester);
      expect(onScreen(field), isTrue);
    });

    testWidgets('a missing criterion opens the sheet that sets it; the mobile number is the profile\'s', (
      tester,
    ) async {
      final w = MenteeSideWorld()..phone = null;
      final (_, rec, _) = await pump(tester, world: w, tab: MenteeTab.goals);
      expect(find.text('4 of 6 mentor matching criteria completed'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('missing-Mobile Number')));
      await settle(tester);
      expect(rec.sites, ['/profile']);
      await tester.tap(find.byKey(const ValueKey('missing-Target Certification')));
      await settle(tester);
      expect(find.byType(IntentForm), findsOneWidget);
    });

    testWidgets('Find Matching Mentors opens Find Mentors on the member\'s first domain', (tester) async {
      final (_, rec, _) = await pump(tester, tab: MenteeTab.goals);
      await tester.tap(find.text('Find Matching Mentors'));
      await settle(tester);
      expect(rec.sites, ['/mentorship/mentors?category=Facility+Management']);
    });

    testWidgets('Add Goal asks which mentor first, then the pairing\'s goal form', (tester) async {
      await pump(tester, tab: MenteeTab.goals);
      await tester.tap(find.byKey(const ValueKey('add-goal')));
      await settle(tester);
      expect(find.text('Choose a Mentor'), findsOneWidget);
      expect(find.byKey(const ValueKey('choose-pair-chetan')), findsOneWidget);
      expect(find.byKey(const ValueKey('choose-pair-bhavna')), findsOneWidget);
    });
  });

  // The website's purchase card (`PurchasesPanel.tsx`, `latePending`): a written consultation the mentor answered
  // after its deadline waits on the member, who keeps the answer or the refund (`POST …/late-answer`).
  group('a consultation answered late (Mentors › Action Needed)', () {
    const late =
        'Vivek answered after the deadline (Sat 5 Dec, 6:00 PM). If you accept the answer, the refund is cancelled. '
        'If you keep the refund, you can still read the answer. Decide by Thu 10 Dec. If you do nothing, the refund '
        'stands.';
    MenteeSideWorld withLateAnswer() => MenteeSideWorld()..purchases.add(MenteeSideWorld.lateAnswerJson('p-cooling'));

    testWidgets('it waits on the member, with the website\'s words and the day to decide by', (tester) async {
      await pump(tester, world: withLateAnswer());
      expect(inRow('purchase-p-cooling', late), findsOneWidget);
      expect(inRow('purchase-p-cooling', 'Accept the Answer'), findsOneWidget);
      expect(inRow('purchase-p-cooling', 'Keep the Refund'), findsOneWidget);
      // Nothing is being refunded while the member decides.
      expect(inRow('purchase-p-cooling', 'A refund is due to you. ICR is processing it.'), findsNothing);
      expect(
        top(tester, find.byKey(const ValueKey('purchase-p-cooling'))),
        lessThan(top(tester, find.text('My Mentors'))),
        reason: 'under Action Needed',
      );
    });

    testWidgets('Accept the Answer keeps the answer, and it is settled', (tester) async {
      final (api, _, w) = await pump(tester, world: withLateAnswer());
      final before = reads(api, 'open', 'exclude');
      await tapIn(tester, 'purchase-p-cooling', 'Accept the Answer');
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-cooling/late-answer'), {'decision': 'ACCEPT'});
      expect(w.purchase('p-cooling')['status'], 'FULFILLED');
      expect(reads(api, 'open', 'exclude'), greaterThan(before));
      expect(find.text('You accepted the late answer.'), findsOneWidget);
      expect(find.byKey(const ValueKey('purchase-p-cooling')), findsNothing);
    });

    testWidgets('Keep the Refund keeps the refund, from the purchase\'s sheet', (tester) async {
      final (api, _, _) = await pump(tester, world: withLateAnswer());
      await openSheet(tester, 'purchase-p-cooling', 'Cooling Tower Water Treatment Question');
      expect(inSheet(late), findsOneWidget);
      expect(inSheet('A refund is due. ICR is processing it.'), findsNothing);
      expect(inSheet('Accept the Answer'), findsOneWidget);
      await tester.tap(inSheet('Keep the Refund'));
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-cooling/late-answer'), {'decision': 'REFUND'});
      expect(find.text('You kept the refund.'), findsOneWidget);
      expect(find.byKey(const ValueKey('purchase-p-cooling')), findsNothing);
    });

    testWidgets('one that lapsed unanswered (still inside its window) says the refund is due, and asks nothing', (
      tester,
    ) async {
      final w = MenteeSideWorld()
        ..purchases.add({
          ...MenteeSideWorld.lateAnswerJson('p-cooling'),
          'answeredAt': null,
          'lateAnswerDecisionDueAt': null,
        });
      await pump(tester, world: w);
      expect(inRow('purchase-p-cooling', 'A refund is due to you. ICR is processing it.'), findsOneWidget);
      expect(inRow('purchase-p-cooling', 'Accept the Answer'), findsNothing);
      expect(find.textContaining('answered after the deadline'), findsNothing);
    });
  });

  // The website offers "Report a problem" on every card but one with a report open, one to pay for, or one pending,
  // expired or refunded (`PurchasesPanel.tsx`); the API refuses CONFIRMED too (`reportIssue`).
  group('a problem with something bought', () {
    Map<String, Object?> consultation() => {
      ...boughtJson(
        'p-query',
        type: 'QUERY',
        title: 'Lift Maintenance Contract Question',
        mentor: Cast.hema,
        pricePaisa: 59900,
        createdAt: designDay(6, 9),
        paidAt: designDay(6, 9),
      ),
      'slaDeadlineAt': iso(designDay(9, 9)),
    };

    testWidgets('a paid consultation under Mentors offers Report a Problem in its sheet; once sent, it says so', (
      tester,
    ) async {
      final (api, _, _) = await pump(tester, world: MenteeSideWorld()..purchases.add(consultation()));
      await openSheet(tester, 'purchase-p-query', 'Lift Maintenance Contract Question');
      await tester.tap(inSheet('Report a Problem'));
      await settle(tester);
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'The answer left out the lift contract');
      await tester.tap(find.text('Send Report'));
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-query/report-issue'), {
        'note': 'The answer left out the lift contract',
      });
      expect(find.text('Sent. ICR will review it.'), findsOneWidget);
      expect(inRow('purchase-p-query', 'Problem reported on 7 Dec. The ICR team is reviewing it.'), findsOneWidget);
      // A report is open: it is not offered again.
      await openSheet(tester, 'purchase-p-query', 'Lift Maintenance Contract Question');
      expect(inSheet('Problem reported on 7 Dec. The ICR team is reviewing it.'), findsOneWidget);
      expect(inSheet('Report a Problem'), findsNothing);
    });

    testWidgets('a booking still to pay for offers none', (tester) async {
      await pump(tester);
      await openSheet(tester, 'purchase-p-lease', 'Lease Abstract Review');
      expect(inSheet('Pay ₹999'), findsOneWidget);
      expect(inSheet('Report a Problem'), findsNothing);
    });

    testWidgets('a booked call offers it from its ⋯ on Upcoming', (tester) async {
      final (api, _, _) = await pump(tester, tab: MenteeTab.upcoming);
      await menu(tester, 'session-more-call-b-chiller', 'Report a Problem');
      expect(find.text('Send Report'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'Vivek asked me to pay outside ICR');
      await tester.tap(find.text('Send Report'));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-chiller/report-issue'), {
        'note': 'Vivek asked me to pay outside ICR',
      });
    });

    testWidgets('a call that ended earlier today offers only Report a Problem in its ⋯', (tester) async {
      final w = MenteeSideWorld();
      w.bookings.add(
        rangeBookingJson(
          'b-boiler',
          purchaseId: 'p-boiler',
          at: designDay(7, 9),
          title: 'Boiler Room Safety Basics',
          side: 'MENTEE',
          counterpart: Cast.hema,
        ),
      );
      w.purchases.add(
        boughtJson(
          'p-boiler',
          title: 'Boiler Room Safety Basics',
          mentor: Cast.hema,
          createdAt: designDay(3, 10),
          paidAt: designDay(3, 10),
          booking: bookingJson(id: 'b-boiler', at: designDay(7, 9)),
        ),
      );
      await pump(tester, world: w, tab: MenteeTab.upcoming);
      await tester.ensureVisible(find.byKey(const ValueKey('session-more-call-b-boiler')));
      await tester.tap(find.byKey(const ValueKey('session-more-call-b-boiler')));
      await tester.pumpAndSettle();
      expect(find.text('Report a Problem'), findsOneWidget);
      expect(find.text('Cancel Session'), findsNothing);
      expect(find.text('Ask to Move'), findsNothing);
    });

    testWidgets('an open report shows the mentor\'s reply, and is withdrawn after a yes', (tester) async {
      final w = MenteeSideWorld();
      w.purchase('p-tracker')
        ..['issueReportedAt'] = iso(designDay(6, 12))
        ..['issueNote'] = 'The rent column has no formulas.'
        ..['issueResponseNote'] = 'I have sent a corrected file by message.';
      final (api, _, _) = await pump(tester, world: w);
      expect(inRow('purchase-p-tracker', 'Problem reported on 6 Dec. The ICR team is reviewing it.'), findsOneWidget);
      expect(inRow('purchase-p-tracker', 'Chetan replied: “I have sent a corrected file by message.”'), findsOneWidget);
      await tapIn(tester, 'purchase-p-tracker', 'Withdraw Report');
      expect(find.byKey(const ValueKey('withdraw-confirm')), findsOneWidget);
      expect(api.count('POST /mentor-services/purchases/p-tracker/withdraw-issue'), 0);
      await tester.tap(find.byKey(const ValueKey('withdraw-yes')));
      await settle(tester);
      await settle(tester);
      expect(api.count('POST /mentor-services/purchases/p-tracker/withdraw-issue'), 1);
      expect(find.text('Report withdrawn.'), findsOneWidget);
      // Settled, it is closed again: it leaves Mentors for Past.
      expect(find.byKey(const ValueKey('purchase-p-tracker')), findsNothing);
    });
  });

  // A refused write says the API's sentence, says nothing was done, keeps a sheet open with what was typed, and reads
  // nothing again.
  group('when the API refuses', () {
    testWidgets('a refused withdrawal says why, and the request stays', (tester) async {
      final (api, _, w) = await pump(
        tester,
        tab: MenteeTab.requests,
        extra: {
          'POST /mentor-services/purchases/p-interview/withdraw': (_) =>
              refuse('Hema has already set a time for this request.'),
        },
      );
      final before = reads(api, 'all', 'only');
      await tapIn(tester, 'sreq-p-interview', 'Withdraw');
      await tester.tap(find.byKey(const ValueKey('withdraw-yes')));
      await settle(tester);
      await settle(tester);
      expect(api.count('POST /mentor-services/purchases/p-interview/withdraw'), 1);
      expect(find.text('Hema has already set a time for this request.'), findsOneWidget);
      expect(find.text('Request withdrawn.'), findsNothing);
      expect(reads(api, 'all', 'only'), before);
      expect(w.purchase('p-interview')['status'], 'REQUESTED');
      expect(inRow('sreq-p-interview', 'Withdraw'), findsOneWidget);
    });

    testWidgets('a refused payment says why in the sheet, which stays', (tester) async {
      final (api, _, w) = await pump(
        tester,
        extra: {
          'POST /mentor-services/purchases/p-lease/pay': (_) => refuse('This booking has expired. Ask Chetan again.'),
        },
      );
      final before = reads(api, 'open', 'exclude');
      await tapIn(tester, 'purchase-p-lease', 'Pay ₹999');
      await tester.tap(find.text('Pay ₹999').last);
      await settle(tester);
      expect(find.text('Pay for My Session'), findsOneWidget);
      expect(find.text('This booking has expired. Ask Chetan again.'), findsOneWidget);
      expect(find.text('The session is booked.'), findsNothing);
      expect(reads(api, 'open', 'exclude'), before);
      expect(w.purchase('p-lease')['status'], 'CONFIRMED');
    });

    testWidgets('a refused time accepted says why in the sheet, which stays', (tester) async {
      final (api, _, _) = await pump(
        tester,
        tab: MenteeTab.requests,
        extra: {
          'POST /mentor-services/purchases/p-contract/accept-time': (_) =>
              refuse('The time Bhavna set has passed. Ask for another time.'),
        },
      );
      final before = reads(api, 'all', 'only');
      await tapIn(tester, 'sreq-p-contract', 'Accept This Time');
      await tester.tap(find.text('Accept and Confirm'));
      await settle(tester);
      expect(find.text('Accept the Time Bhavna Set?'), findsOneWidget);
      expect(find.text('The time Bhavna set has passed. Ask for another time.'), findsOneWidget);
      expect(find.text('Accepted. Pay to confirm it.'), findsNothing);
      expect(reads(api, 'all', 'only'), before);
    });

    testWidgets('a refused cancellation keeps the sheet and the reason typed', (tester) async {
      final (api, _, _) = await pump(
        tester,
        extra: {
          'POST /mentor-services/purchases/p-lease/cancel': (_) => refuse('This session can no longer be cancelled.'),
        },
      );
      final before = reads(api, 'open', 'exclude');
      await tapIn(tester, 'purchase-p-lease', 'Cancel');
      await tester.enterText(find.byKey(const ValueKey('form-text')), 'A site shutdown came up');
      await tester.tap(find.text('Cancel Session'));
      await settle(tester);
      expect(find.text('Cancel This Unpaid Session?'), findsOneWidget);
      expect(find.text('This session can no longer be cancelled.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(const ValueKey('form-text'))).controller!.text,
        'A site shutdown came up',
      );
      expect(reads(api, 'open', 'exclude'), before);
    });
  });

  // Carried over from the old Purchases tab's tests (HEAD mentoring_purchases_test.dart), against the new rows.
  group('credits, discounts, reviews and renewals', () {
    testWidgets('a session credit that covers the time set books it at once: "Booked on both calendars."', (
      tester,
    ) async {
      final w = MenteeSideWorld()
        ..discounts = {
          'services': {'bps': 0, 'planName': null},
          'plans': {'bps': 0, 'planName': null},
          'sessionCredits': {
            'perPeriod': 2,
            'remaining': 1,
            'capPaisa': 150000,
            'planName': 'Professional Gold',
            'resetsAt': iso(designDay(31, 23)),
          },
        };
      final (api, _, _) = await pump(tester, world: w, tab: MenteeTab.requests);
      await tapIn(tester, 'sreq-p-contract', 'Accept This Time');
      expect(find.text('A session credit pays for it, so there is nothing to pay.'), findsOneWidget);
      await tester.tap(find.text('Accept and Confirm'));
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-contract/accept-time'), {'useCredit': true});
      expect(w.purchase('p-contract')['status'], 'PAID');
      expect(find.text('Booked on both calendars.'), findsOneWidget);
    });

    testWidgets('the member discount is named on the quote, and its price is the one charged', (tester) async {
      final w = MenteeSideWorld()
        ..discounts = {
          'services': {'bps': 1000, 'planName': 'Professional Gold'},
          'plans': {'bps': 0, 'planName': null},
          'sessionCredits': null,
        };
      await pump(tester, world: w);
      await tapIn(tester, 'purchase-p-lease', 'Pay ₹999');
      expect(find.text('10% member discount from Professional Gold.'), findsOneWidget);
      expect(find.byKey(const ValueKey('quote-list')), findsOneWidget);
      expect(find.text('Pay ₹899.10'), findsOneWidget);
    });

    testWidgets('a review needs a rating, ten characters when a comment is written, and may hide the name', (
      tester,
    ) async {
      final (api, _, _) = await pump(tester, tab: MenteeTab.past);
      await tapIn(tester, 'closed-p-tracker', 'Leave a Review');
      await tester.tap(find.text('Send Review'));
      await tester.pump();
      expect(find.text('Select a rating from one to five stars.'), findsOneWidget);
      await tester.tap(
        find.descendant(of: find.byType(RatingStars), matching: find.byIcon(Icons.star_outline_rounded)).at(3),
      );
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey('review-comment')), 'Useful');
      await tester.tap(find.text('Send Review'));
      await tester.pump();
      expect(find.text('Enter at least 10 characters, or leave the comment empty.'), findsOneWidget);
      expect(api.count('POST /mentor-services/purchases/p-tracker/review'), 0);
      await tester.enterText(find.byKey(const ValueKey('review-comment')), 'The rent roll tab saved me a day.');
      await tester.tap(find.text('Hide My Name'));
      await tester.pump();
      await tester.tap(find.text('Send Review'));
      await settle(tester);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-tracker/review'), {
        'rating': 4,
        'comment': 'The rent roll tab saved me a day.',
        'anonymous': true,
      });
    });

    testWidgets('Do Not Renew on a running plan is sent, and the row then says it will not renew', (tester) async {
      final w = MenteeSideWorld()
        ..terms.add(
          termJson(
            't-plan',
            title: 'Monthly Mentoring Plan',
            kind: 'RECURRING',
            counterpart: Cast.hema,
            totalPaisa: 250000,
            currentPeriodEnd: designDay(31, 23),
          ),
        );
      final (api, _, _) = await pump(tester, world: w);
      await tapIn(tester, 'term-t-plan', 'Do Not Renew');
      await settle(tester);
      expect(api.count('POST /mentor-plans/subscriptions/t-plan/cancel'), 1);
      expect(inRow('term-t-plan', 'It will not renew.'), findsOneWidget);
      expect(inRow('term-t-plan', 'Do Not Renew'), findsNothing);
    });
  });
}
