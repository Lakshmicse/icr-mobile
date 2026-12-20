import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/mentee_side/mentee_purchases.dart';
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_asks.dart' show soldPriceWords;
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/mentoring_calendar.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/purchase_sheet.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_items.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sessions_feed.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/side_rows.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/mentee_side_world.dart';
import 'helpers/mentor_side_world.dart';
import 'helpers/my_mentoring_hub.dart';

/// Bookings and money on both sides (the device check of 8 Dec 2026): a paid 1:1 booked months ahead keeps its row
/// and its moves on both sides, and the calendar's Open Booking rings it; a session row's last word is what its sale
/// says (Free, Paid, or nothing when the sale is not known); a sale a session credit paid reads as paid to its mentor
/// and free to its buyer; a call opened from Past offers what its purchase does. The design's clock and cast.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  final repo = repoOf(FakeApi({}));

  /// [days] after the design's Monday, at 11:30: 90 days is Sun 7 Mar 2027, 139 is Sun 25 Apr 2027.
  DateTime ahead(int days) => DateTime(2026, 12, 7 + days, 11, 30);

  Finder inKey(String key, String text) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));
  Finder inSheet(String text) => find.descendant(of: find.byType(PurchaseSheet), matching: find.text(text));
  int selectedTab(WidgetTester tester) => tester.widget<SegmentTabs>(find.byType(SegmentTabs)).selected;
  Color? tint(WidgetTester tester, String key) => tester.widget<MentoringCard>(find.byKey(ValueKey(key))).tint;

  /// The words of the ⋯ [moreKey] opens; it is closed again after.
  Future<List<String>> menuOf(WidgetTester tester, String moreKey) async {
    await tester.ensureVisible(find.byKey(ValueKey(moreKey)));
    await tester.tap(find.byKey(ValueKey(moreKey)));
    await tester.pumpAndSettle();
    final words = [
      for (final w in tester.widgetList<Text>(
        find.descendant(of: find.byType(PopupMenuItem<int>), matching: find.byType(Text)),
      ))
        w.data ?? '',
    ];
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    return words;
  }

  /// The words of the buttons in the purchase sheet that is open, in order.
  List<String> sheetButtons(WidgetTester tester) => [
    for (final w in tester.widgetList<Widget>(
      find.descendant(
        of: find.byType(PurchaseSheet),
        matching: find.byWidgetPredicate((w) => w is SolidButton || w is QuietButton),
      ),
    ))
      w is SolidButton ? w.label : (w as QuietButton).label,
  ];

  Future<void> tapText(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await settle(tester);
  }

  /// Opens My Mentoring's Calendar tab, then does what its Open Booking does for [item].
  Future<void> openBookingFromCalendar(WidgetTester tester, CalendarItem item) async {
    await openHubTab(tester, HubTab.calendar);
    final calendar = tester.widget<MentoringCalendarScreen>(find.byType(MentoringCalendarScreen));
    calendar.onOpenOwnCall!(item);
    await settle(tester);
    await settle(tester);
  }

  CalendarItem farEntry(int days, MentoringSide side) => CalendarItem(
    kind: CalendarKind.booking,
    id: 'bk-far',
    title: 'Annual PPM Calendar Review',
    at: ahead(days),
    durationMin: 45,
    status: 'SCHEDULED',
    purchaseId: 'p-far',
    side: side,
  );

  /// Pooja's paid call with Aarav, as Aarav sold it, booked [days] ahead.
  Map<String, Object?> farSale(int days, {String? link = 'https://meet.google.com/icr-call'}) => purchaseJson(
    'p-far',
    title: 'Annual PPM Calendar Review',
    buyer: Cast.pooja,
    paidAt: designDay(1, 10),
    createdAt: designDay(1, 9),
    netPaisa: 119920,
    booking: bookingJson(id: 'bk-far', at: ahead(days), link: link),
  );

  /// The same call as Pooja bought it from Vivek, booked [days] ahead.
  Map<String, Object?> farCall(int days) => boughtJson(
    'p-far',
    title: 'Annual PPM Calendar Review',
    mentor: Cast.vivek,
    pricePaisa: 149900,
    createdAt: designDay(2, 10),
    paidAt: designDay(2, 10),
    booking: bookingJson(id: 'bk-far', at: ahead(days)),
  );

  Future<(FakeApi, LinkRecorder, MenteeSideWorld)> pumpMentee(
    WidgetTester tester, {
    MenteeSideWorld? world,
    MenteeTab? tab,
    String? focusPurchaseId,
  }) async {
    final w = world ?? MenteeSideWorld();
    final api = w.api();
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
          home: menteeSessionsPage(api, rec, tab: tab, focus: focusPurchaseId),
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
    return (api, rec, w);
  }

  group('mentorside-1: a paid call booked months ahead, on the mentor\'s side', () {
    test('the mentor\'s Upcoming lists it after the 60 days (the mentee\'s too: far-calls-alike); the next session '
        '(C16) still looks only 60 days ahead', () async {
      final api = FakeApi({
        'GET /mentorship/sessions': (_) => const <Object>[],
        'GET /mentor-services/bookings/range': (_) => const <Object>[],
      });
      final mentor = SessionsFeed(repoOf(api), side: MentoringSide.mentor, now: () => designNow);
      await mentor.ensureUpcoming();
      for (final days in [90, 139]) {
        final sold = SessionSources(purchases: [repo.purchaseFrom(farSale(days))]);
        final items = mentor.upcomingItems(sold);
        expect(items.map((i) => i.id), ['call-bk-far'], reason: '$days days');
        expect(items.single.purchaseId, 'p-far');
        expect(items.single.person?.name, 'Pooja Professional');
        expect(items.single.statusWord, 'Scheduled');
        expect(upcomingBucketOf(items.single.at, designNow), UpcomingBucket.later);
        expect(mentor.nextScheduled(sold), isNull, reason: 'C16 is the owner\'s call');
      }
      expect(
        mentor.upcomingItems(SessionSources(purchases: [repo.purchaseFrom(farSale(90))])).single.metaLine(designNow),
        'Sun · 7 Mar 2027 · 11:30 AM · 45 min · Video Call · Paid',
      );
      // A call cancelled, or a sale closed, is no longer booked: it is not listed.
      final cancelled = repo.purchaseFrom({
        ...farSale(90),
        'booking': bookingJson(id: 'bk-far', at: ahead(90), status: 'CANCELLED'),
      });
      expect(mentor.upcomingItems(SessionSources(purchases: [cancelled])), isEmpty);
      mentor.dispose();
    });

    for (final days in [90, 139]) {
      testWidgets('$days days ahead: Open Booking rings it on Upcoming, its ⋯ moves it, its sheet sets its link', (
        tester,
      ) async {
        final w = MentorWorld()..sold = [...MentorWorld().sold, farSale(days)];
        await pumpEngagements(tester, world: w, tab: MentorTab.mentees);
        await openBookingFromCalendar(tester, farEntry(days, MentoringSide.mentor));
        expect(selectedTab(tester), MentorTab.upcoming.index);
        const row = 'session-item-call-bk-far';
        expect(find.byKey(const ValueKey(row)), findsOneWidget);
        expect(tint(tester, row), MentoringColors.focus);
        expect(await menuOf(tester, 'session-more-call-bk-far'), [
          'Propose a New Time',
          'Change Meeting Link',
          'Cancel Session',
        ]);
        await tapText(tester, inKey(row, 'Annual PPM Calendar Review'));
        expect(find.byType(PurchaseSheet), findsOneWidget);
        expect(sheetButtons(tester), ['Message', 'Change Meeting Link']);
      });
    }

    testWidgets('one with no link of its own offers Add Meeting Link', (tester) async {
      final w = MentorWorld()..sold = [...MentorWorld().sold, farSale(139, link: null)];
      await pumpEngagements(tester, world: w, tab: MentorTab.upcoming);
      expect(await menuOf(tester, 'session-more-call-bk-far'), [
        'Propose a New Time',
        'Add Meeting Link',
        'Cancel Session',
      ]);
    });
  });

  group('mentorside-2: a past call\'s payment word, on the mentor\'s Past', () {
    test('Free when its sale cost nothing, Paid when it was paid for, nothing when the sale is not known', () {
      final free = repo.purchaseFrom(
        purchaseJson('p-trial', status: 'FULFILLED', pricePaisa: 0, netPaisa: 0, paidAt: designDay(28, 10, 0, 11)),
      );
      final paid = repo.purchaseFrom(purchaseJson('p-paid', status: 'FULFILLED', paidAt: designDay(28, 10, 0, 11)));
      final unpaid = repo.purchaseFrom(
        purchaseJson(
          'p-unpaid',
          status: 'CANCELLED',
          pricePaisa: 0,
          request: sessionRequestJson(listPricePaisa: 99900),
        ),
      );
      final range = periodRange(SessionPeriod.past60, now: designNow);
      final rows = buildSessionItems(
        side: MentoringSide.mentor,
        sessions: const [],
        bookings: [
          for (final (id, day) in [('p-trial', 30), ('p-paid', 29), ('p-unpaid', 28), ('p-gone', 27)])
            repo.rangeBookingFrom(
              rangeBookingJson('b-$id', purchaseId: id, at: designDay(day, 18, 0, 11), status: 'COMPLETED'),
            ),
        ],
        sources: SessionSources(purchases: [free, paid, unpaid]),
        from: range.from,
        to: range.to,
        newestFirst: true,
        now: designNow,
      );
      expect(rows.map((i) => i.payment), [SessionPayment.free, SessionPayment.paid, null, null]);
      expect(rows.map((i) => i.paymentWord), ['Free', 'Paid', null, null]);
      expect(rows.last.metaLine(designNow), 'Fri · 6:00 PM · 45 min · Video Call');
    });

    testWidgets('a held ₹0 call reads Free; one whose sale is not on the page read says nothing', (tester) async {
      final base = MentorWorld();
      final w = MentorWorld()
        ..closed = [
          purchaseJson(
            'p-trial',
            title: 'Quick Discussion',
            status: 'FULFILLED',
            pricePaisa: 0,
            netPaisa: 0,
            buyer: Cast.pooja,
            createdAt: designDay(28, 10, 0, 11),
            paidAt: designDay(28, 10, 0, 11),
            fulfilledAt: designDay(30, 19, 0, 11),
            booking: bookingJson(id: 'bk-trial', at: designDay(30, 18, 0, 11), status: 'COMPLETED'),
          ),
          ...base.closed,
        ]
        ..bookings = [
          ...base.bookings,
          rangeBookingJson(
            'b-trial',
            purchaseId: 'p-trial',
            at: designDay(30, 18, 0, 11),
            title: 'Quick Discussion',
            status: 'COMPLETED',
            counterpart: Cast.pooja,
          ),
          rangeBookingJson(
            'b-gone',
            purchaseId: 'p-gone',
            at: designDay(2, 18),
            title: 'Fire Drill Planning',
            status: 'COMPLETED',
            counterpart: Cast.rahul,
          ),
        ];
      await pumpEngagements(tester, world: w, tab: MentorTab.past, height: 3600);
      expect(inKey('session-item-call-b-trial', 'Mon · 6:00 PM · 45 min · Video Call · Free'), findsOneWidget);
      expect(inKey('session-item-call-b-gone', 'Wed · 6:00 PM · 45 min · Video Call'), findsOneWidget);
      expect(inKey('session-item-call-b-scorecard', 'Fri · 5:00 PM · 45 min · Video Call · Paid'), findsOneWidget);
      // The same sale under Past Engagements, and its sheet: free, and the mentor earns nothing (§2.5, kept).
      expect(inKey('closed-p-trial', 'Free'), findsOneWidget);
      await tapText(tester, inKey('closed-p-trial', 'Quick Discussion'));
      expect(inSheet('Free · You earn ₹0'), findsOneWidget);
    });
  });

  group('mentorside-3: a sale a session credit paid, on the mentor\'s side', () {
    Map<String, Object?> creditSale({Map<String, Object?>? request}) => purchaseJson(
      'p-credit',
      title: 'Quick Discussion (Paid)',
      status: 'FULFILLED',
      pricePaisa: 0,
      netPaisa: 40000,
      buyer: Cast.pooja,
      createdAt: designDay(23, 10, 0, 11),
      paidAt: designDay(23, 10, 0, 11),
      fulfilledAt: designDay(25, 18, 0, 11),
      request: request,
      booking: bookingJson(id: 'bk-credit', at: designDay(25, 17, 0, 11), minutes: 30, status: 'COMPLETED'),
    );

    test('its row shows the price the credit stood in for, or no amount when that is not known', () {
      final withList = repo.purchaseFrom(creditSale(request: sessionRequestJson(listPricePaisa: 50000, minutes: 30)));
      expect(closedPurchase(withList, MentoringSide.mentor).amountPaisa, 50000);
      expect(closedPurchase(repo.purchaseFrom(creditSale()), MentoringSide.mentor).amountPaisa, isNull);
      // The buyer paid nothing: theirs says so.
      expect(closedPurchase(withList, MentoringSide.mentee).amountPaisa, 0);
      // A sale nobody earns from is free on both sides.
      final free = repo.purchaseFrom({...creditSale(), 'netPaisa': 0});
      expect(closedPurchase(free, MentoringSide.mentor).amountPaisa, 0);
    });

    testWidgets('Past Engagements shows its price, the sheet says a credit paid it, its session row reads Paid', (
      tester,
    ) async {
      final base = MentorWorld();
      final w = MentorWorld()
        ..closed = [creditSale(request: sessionRequestJson(listPricePaisa: 50000, minutes: 30)), ...base.closed]
        ..bookings = [
          ...base.bookings,
          rangeBookingJson(
            'b-credit',
            purchaseId: 'p-credit',
            at: designDay(25, 17, 0, 11),
            title: 'Quick Discussion (Paid)',
            status: 'COMPLETED',
            counterpart: Cast.pooja,
            minutes: 30,
          ),
        ];
      await pumpEngagements(tester, world: w, tab: MentorTab.past, height: 3600);
      expect(inKey('closed-p-credit', '₹500'), findsOneWidget);
      expect(inKey('closed-p-credit', 'Free'), findsNothing);
      expect(inKey('session-item-call-b-credit', 'Wed · 5:00 PM · 30 min · Video Call · Paid'), findsOneWidget);
      await tapText(tester, inKey('closed-p-credit', 'Quick Discussion (Paid)'));
      expect(inSheet('Paid with a session credit · You earn ₹400'), findsOneWidget);
      expect(find.descendant(of: find.byType(PurchaseSheet), matching: find.textContaining('Free')), findsNothing);
    });
  });

  group('menteeside-1: a paid call booked months ahead, on the mentee\'s side', () {
    for (final days in [90, 139]) {
      testWidgets('$days days ahead: its row under Mentors › Active, where Open Booking rings it, has a sheet that can '
          'move or cancel it', (tester) async {
        final w = MenteeSideWorld();
        w.purchases.add(farCall(days));
        await pumpMentee(tester, world: w, tab: MenteeTab.mentors);
        await tapText(tester, inKey('purchase-p-far', 'Annual PPM Calendar Review'));
        expect(sheetButtons(tester), ['Message', 'Ask to Move', 'Cancel Session', 'Report a Problem']);
        await tapText(tester, inSheet('Ask to Move'));
        expect(find.text('Ask to Move This Call'), findsOneWidget);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        await tapText(tester, inKey('purchase-p-far', 'Annual PPM Calendar Review'));
        await tapText(tester, inSheet('Cancel Session'));
        expect(find.text('Cancel This Session?'), findsOneWidget);
      });
    }

    testWidgets('Ask to Move waits while a move or a report is open, in the sheet and on Upcoming alike', (
      tester,
    ) async {
      final w = MenteeSideWorld();
      // A call 60 days ahead with a report open: the API refuses a move until the report is closed.
      w.purchases.add({
        ...farCall(139),
        'issueReportedAt': iso(designDay(6, 12)),
        'issueNote': 'The joining details were never sent.',
      });
      // The member's own move on a booked call: it is answered first.
      w.purchases.add(
        boughtJson(
          'p-mine',
          title: 'Soft Services Budget Review',
          mentor: Cast.hema,
          createdAt: designDay(2, 10),
          paidAt: designDay(2, 10),
          booking: bookingJson(id: 'bk-mine', at: ahead(100), proposedAt: ahead(101), proposedBy: 'BUYER'),
        ),
      );
      // The same report on a call inside the 60 days, for its ⋯ on Upcoming.
      w.purchase('p-chiller')
        ..['booking'] = bookingJson(id: 'b-chiller', at: designDay(9, 17))
        ..['issueReportedAt'] = iso(designDay(6, 12))
        ..['issueNote'] = 'The joining details were never sent.';
      w.bookings[0] = rangeBookingJson(
        'b-chiller',
        purchaseId: 'p-chiller',
        at: designDay(9, 17),
        title: 'Chiller Plant Basics for New FM Leads',
        side: 'MENTEE',
        counterpart: Cast.vivek,
      );
      await pumpMentee(tester, world: w, tab: MenteeTab.mentors);
      await tapText(tester, inKey('purchase-p-far', 'Annual PPM Calendar Review'));
      expect(sheetButtons(tester), ['Withdraw Report', 'Message', 'Cancel Session']);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tapText(tester, inKey('purchase-p-mine', 'Soft Services Budget Review'));
      expect(sheetButtons(tester), ['Withdraw Request', 'Message', 'Cancel Session', 'Report a Problem']);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(SegmentTabs), matching: find.text('Upcoming')));
      await settle(tester);
      await settle(tester);
      expect(await menuOf(tester, 'session-more-call-b-chiller'), ['Cancel Session']);
    });
  });

  group('menteeside-2: a call a session credit paid, on the buyer\'s side', () {
    Map<String, Object?> creditCall() => boughtJson(
      'p-credit',
      title: 'Vendor Contract Walkthrough',
      mentor: Cast.vivek,
      pricePaisa: 0,
      createdAt: designDay(3, 10),
      paidAt: designDay(3, 10),
      booking: bookingJson(id: 'bk-credit', at: ahead(30)),
      request: sessionRequestJson(scheduledAt: ahead(30), listPricePaisa: 60000),
    );

    test('a paid purchase reads what was paid, Free at nothing; one still owed reads the price to pay', () {
      expect(purchasePrice(repo.purchaseFrom(creditCall())), 'Free');
      expect(purchaseLine(repo.purchaseFrom(creditCall())), '1:1 Call with Vivek Vendor · Free');
      final held = repo.purchaseFrom({...creditCall(), 'status': 'FULFILLED', 'fulfilledAt': iso(designDay(4, 18))});
      expect(purchasePrice(held), 'Free');
      // Still to pay: the time was accepted and is booked, the list price is due.
      final due = repo.purchaseFrom({...creditCall(), 'status': 'CONFIRMED', 'paidAt': null});
      expect(purchasePrice(due), '₹600');
      final paid = repo.purchaseFrom({...creditCall(), 'pricePaisa': 45000});
      expect(purchasePrice(paid), '₹450');
    });

    testWidgets('the row under Mentors › Active and its sheet say the same', (tester) async {
      final w = MenteeSideWorld();
      w.purchases.add(creditCall());
      await pumpMentee(tester, world: w, tab: MenteeTab.mentors);
      expect(inKey('purchase-p-credit', '1:1 Call with Vivek Vendor · Free'), findsOneWidget);
      await tapText(tester, inKey('purchase-p-credit', 'Vendor Contract Walkthrough'));
      expect(inSheet('Free'), findsOneWidget);
      expect(find.descendant(of: find.byType(PurchaseSheet), matching: find.textContaining('₹')), findsNothing);
    });
  });

  group('menteeside-3: a past call\'s payment word, on the mentee\'s Past', () {
    testWidgets('a held ₹0 call reads Free, as its purchase does; a paid one Paid', (tester) async {
      final w = MenteeSideWorld();
      w.purchases.add(
        boughtJson(
          'p-quick',
          title: 'Quick Discussion',
          mentor: Cast.bhavna,
          status: 'FULFILLED',
          pricePaisa: 0,
          hasReview: true,
          createdAt: designDay(26, 10, 0, 11),
          paidAt: designDay(26, 10, 0, 11),
          fulfilledAt: designDay(28, 18, 0, 11),
          booking: bookingJson(id: 'bk-quick', at: designDay(28, 17, 0, 11), minutes: 30, status: 'COMPLETED'),
        ),
      );
      w.bookings.add(
        rangeBookingJson(
          'b-quick',
          purchaseId: 'p-quick',
          at: designDay(28, 17, 0, 11),
          title: 'Quick Discussion',
          side: 'MENTEE',
          status: 'COMPLETED',
          counterpart: Cast.bhavna,
          minutes: 30,
        ),
      );
      await pumpMentee(tester, world: w, tab: MenteeTab.past);
      expect(inKey('session-item-call-b-quick', 'Sat · 5:00 PM · 30 min · Video Call · Free'), findsOneWidget);
      expect(inKey('closed-p-quick', 'Free'), findsOneWidget);
      // The refunded call was paid for.
      expect(inKey('session-item-call-b-handover', 'Fri · 5:00 PM · 45 min · Video Call · Paid'), findsOneWidget);
    });
  });

  group('menteeside-4: the sheet of a call on Past', () {
    Map<String, Object?> held({bool reviewed = false}) => boughtJson(
      'p-quick',
      title: 'Quick Discussion',
      mentor: Cast.bhavna,
      status: 'FULFILLED',
      pricePaisa: 0,
      hasReview: reviewed,
      createdAt: designDay(26, 10, 0, 11),
      paidAt: designDay(26, 10, 0, 11),
      fulfilledAt: designDay(28, 18, 0, 11),
      booking: bookingJson(id: 'bk-quick', at: designDay(28, 17, 0, 11), minutes: 30, status: 'COMPLETED'),
    );

    MenteeSideWorld world({bool reviewed = false}) {
      final w = MenteeSideWorld();
      w.purchases.add(held(reviewed: reviewed));
      w.bookings.add(
        rangeBookingJson(
          'b-quick',
          purchaseId: 'p-quick',
          at: designDay(28, 17, 0, 11),
          title: 'Quick Discussion',
          side: 'MENTEE',
          status: 'COMPLETED',
          counterpart: Cast.bhavna,
          minutes: 30,
        ),
      );
      return w;
    }

    testWidgets('a held call waiting for a review: Leave a Review, Message and Report a Problem, as under Mentors', (
      tester,
    ) async {
      await pumpMentee(tester, world: world(), tab: MenteeTab.past);
      await tapText(tester, inKey('session-item-call-b-quick', 'Quick Discussion'));
      expect(find.byType(PurchaseSheet), findsOneWidget);
      expect(sheetButtons(tester), ['Leave a Review', 'Message', 'Report a Problem']);
      await tapText(tester, inSheet('Leave a Review'));
      expect(find.text('Review Quick Discussion'), findsOneWidget);
    });

    testWidgets('a reviewed one: Message and Report a Problem; a refunded one: Message', (tester) async {
      await pumpMentee(tester, world: world(reviewed: true), tab: MenteeTab.past);
      await tapText(tester, inKey('session-item-call-b-quick', 'Quick Discussion'));
      expect(sheetButtons(tester), ['Message', 'Report a Problem']);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tapText(tester, inKey('session-item-call-b-handover', 'Building Handover Checklist Review'));
      expect(sheetButtons(tester), ['Message']);
    });
  });

  // --- The review and device re-check of 9 Dec 2026 ----------------------------------------------------------------

  group('review B2: a sale a session credit paid in part, on the mentor\'s side', () {
    /// Pooja's ₹2,000 call with Aarav: her session credit paid ₹1,500 of it and she paid ₹500. Aarav earns ₹1,600.
    Map<String, Object?> partSale() => purchaseJson(
      'p-part',
      title: 'Lease Exit Planning',
      status: 'FULFILLED',
      pricePaisa: 50000,
      netPaisa: 160000,
      buyer: Cast.pooja,
      createdAt: designDay(24, 10, 0, 11),
      paidAt: designDay(24, 10, 0, 11),
      fulfilledAt: designDay(26, 18, 0, 11),
      request: sessionRequestJson(listPricePaisa: 200000, minutes: 60),
      booking: bookingJson(id: 'bk-part', at: designDay(26, 17, 0, 11), minutes: 60, status: 'COMPLETED'),
    );

    test('it is worth its whole price to the mentor; the buyer\'s side keeps what the buyer paid', () {
      final sold = repo.purchaseFrom(partSale());
      expect(closedPurchase(sold, MentoringSide.mentor).amountPaisa, 200000);
      expect(soldPriceWords(sold), '₹2,000 Paid');
      // A member discount never takes the price below what the mentor earns, so it is not read as a credit.
      final discounted = repo.purchaseFrom({...partSale(), 'pricePaisa': 180000});
      expect(closedPurchase(discounted, MentoringSide.mentor).amountPaisa, 180000);
      expect(soldPriceWords(discounted), '₹1,800 Paid');
      // The buyer never sees an earning: theirs is what they paid.
      final bought = repo.purchaseFrom({...partSale(), 'side': 'BUYER', 'netPaisa': null});
      expect(closedPurchase(bought, MentoringSide.mentee).amountPaisa, 50000);
      expect(purchasePrice(bought), '₹500');
    });

    testWidgets('Past Engagements shows ₹2,000, and the sheet says a credit paid the rest', (tester) async {
      final base = MentorWorld();
      final w = MentorWorld()..closed = [partSale(), ...base.closed];
      await pumpEngagements(tester, world: w, tab: MentorTab.past, height: 3600);
      expect(inKey('closed-p-part', '₹2,000'), findsOneWidget);
      await tapText(tester, inKey('closed-p-part', 'Lease Exit Planning'));
      expect(inSheet('Paid ₹500 and a session credit · You earn ₹1,600'), findsOneWidget);
    });
  });

  group('review B3: a call held but not paid for, on the mentee\'s side', () {
    /// Pooja's call with Bhavna, its ₹999 still owed: held on Thu 3 Dec, or still to come at [at].
    Map<String, Object?> owed({String bookingStatus = 'COMPLETED', DateTime? at}) => boughtJson(
      'p-owed',
      title: 'Snag List Walkthrough',
      mentor: Cast.bhavna,
      status: 'CONFIRMED',
      createdAt: designDay(1, 10),
      booking: bookingJson(id: 'bk-owed', at: at ?? designDay(3, 17), minutes: 30, status: bookingStatus),
      request: sessionRequestJson(scheduledAt: at ?? designDay(3, 17), listPricePaisa: 99900, minutes: 30),
    );

    /// The words of the buttons in the row [key], in order.
    List<String> rowButtons(WidgetTester tester, String key) => [
      for (final w in tester.widgetList<Widget>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byWidgetPredicate((w) => w is SolidButton || w is QuietButton),
        ),
      ))
        w is SolidButton ? w.label : (w as QuietButton).label,
    ];

    testWidgets('its row under Mentors asks for the payment and offers no Cancel, which the API refuses once held', (
      tester,
    ) async {
      final w = MenteeSideWorld();
      w.purchases.add(owed());
      await pumpMentee(tester, world: w, tab: MenteeTab.mentors);
      expect(rowButtons(tester, 'purchase-p-owed'), ['Pay ₹999']);
    });

    testWidgets('opened from Past, its sheet does the same', (tester) async {
      final w = MenteeSideWorld();
      w.purchases.add(owed());
      w.bookings.add(
        rangeBookingJson(
          'b-owed',
          purchaseId: 'p-owed',
          at: designDay(3, 17),
          title: 'Snag List Walkthrough',
          side: 'MENTEE',
          status: 'COMPLETED',
          counterpart: Cast.bhavna,
          minutes: 30,
        ),
      );
      await pumpMentee(tester, world: w, tab: MenteeTab.past);
      await tapText(tester, inKey('session-item-call-b-owed', 'Snag List Walkthrough'));
      expect(sheetButtons(tester), ['Pay ₹999']);
    });

    testWidgets('one still to come keeps its Cancel', (tester) async {
      final w = MenteeSideWorld();
      w.purchases.add(owed(bookingStatus: 'SCHEDULED', at: ahead(3)));
      await pumpMentee(tester, world: w, tab: MenteeTab.mentors);
      expect(rowButtons(tester, 'purchase-p-owed'), ['Pay ₹999', 'Cancel']);
    });
  });

  // --- The owner's choices of 9 Dec 2026 ---------------------------------------------------------------------------

  group('far-calls-alike: a call booked beyond the 60 days is under Later on both sides\' Upcoming', () {
    test(
      'the mentee\'s Upcoming lists it after the 60 days, as the mentor\'s does, paid or still to pay for',
      () async {
        final api = FakeApi({
          'GET /mentorship/sessions': (_) => const <Object>[],
          'GET /mentor-services/bookings/range': (_) => const <Object>[],
        });
        final mentee = SessionsFeed(repoOf(api), side: MentoringSide.mentee, now: () => designNow);
        await mentee.ensureUpcoming();
        for (final days in [90, 139]) {
          final bought = SessionSources(purchases: [repo.purchaseFrom(farCall(days))]);
          final items = mentee.upcomingItems(bought);
          expect(items.map((i) => i.id), ['call-bk-far'], reason: '$days days');
          expect(items.single.purchaseId, 'p-far');
          expect(items.single.person?.name, 'Vivek Vendor');
          expect(items.single.statusWord, 'Scheduled');
          expect(upcomingBucketOf(items.single.at, designNow), UpcomingBucket.later);
          expect(mentee.nextScheduled(bought), isNull, reason: 'C16 is the owner\'s call');
        }
        expect(
          mentee.upcomingItems(SessionSources(purchases: [repo.purchaseFrom(farCall(90))])).single.metaLine(designNow),
          'Sun · 7 Mar 2027 · 11:30 AM · 45 min · Video Call · Paid',
        );
        // One still to pay for reads its price, as on the mentor's side.
        final due = repo.purchaseFrom({...farCall(90), 'status': 'CONFIRMED', 'paidAt': null});
        final row = mentee.upcomingItems(SessionSources(purchases: [due])).single;
        expect(row.statusWord, 'Payment Due');
        expect(row.metaLine(designNow), 'Sun · 7 Mar 2027 · 11:30 AM · 45 min · Video Call · ₹1,499');
        mentee.dispose();
      },
    );

    for (final days in [90, 139]) {
      testWidgets('$days days ahead: the mentee\'s Upcoming lists it under Later, with its ⋯; the calendar\'s Open '
          'Booking still rings its purchase under Mentors › Active, as a notice about it does', (tester) async {
        final w = MenteeSideWorld();
        w.purchases.add(farCall(days));
        await pumpMentee(tester, world: w, tab: MenteeTab.upcoming);
        const row = 'session-item-call-bk-far';
        expect(find.byKey(const ValueKey(row)), findsOneWidget);
        // The Later heading by its start: it carries its count (T3-7).
        final later = find.textContaining(RegExp(r'^LATER · \d+$'));
        expect(tester.getRect(later).top, lessThan(tester.getRect(find.byKey(const ValueKey(row))).top));
        expect(await menuOf(tester, 'session-more-call-bk-far'), ['Ask to Move', 'Cancel Session', 'Report a Problem']);
        await tapText(tester, inKey(row, 'Annual PPM Calendar Review'));
        expect(find.byType(PurchaseSheet), findsOneWidget);
        expect(sheetButtons(tester), ['Message']);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        await openBookingFromCalendar(tester, farEntry(days, MentoringSide.mentee));
        expect(selectedTab(tester), MenteeTab.mentors.index);
        expect(tint(tester, 'purchase-p-far'), MentoringColors.focus);
      });
    }

    CalendarItem menteeEntry(String purchaseId, String bookingId, String title, DateTime at) => CalendarItem(
      kind: CalendarKind.booking,
      id: bookingId,
      title: title,
      at: at,
      durationMin: 45,
      status: 'SCHEDULED',
      purchaseId: purchaseId,
      side: MentoringSide.mentee,
    );
    final chiller = menteeEntry('p-chiller', 'b-chiller', 'Chiller Plant Basics for New FM Leads', designDay(9, 17));

    /// The chiller call with no move open, so nothing about it waits on the member.
    MenteeSideWorld quietChiller() {
      final w = MenteeSideWorld();
      w.purchase('p-chiller')['booking'] = bookingJson(id: 'b-chiller', at: designDay(9, 17), minutes: 45);
      w.bookings.first['proposedScheduledAt'] = null;
      return w;
    }

    testWidgets('a paid call inside the 60 days opens where a notice about it opens, its purchase under Mentors › '
        'Active (the website opens both on the purchase)', (tester) async {
      await pumpMentee(tester, world: quietChiller(), focusPurchaseId: 'p-chiller');
      expect(selectedTab(tester), MenteeTab.mentors.index, reason: 'a notice');
      expect(tint(tester, 'purchase-p-chiller'), MentoringColors.focus, reason: 'a notice');
      await tester.pumpWidget(const SizedBox());
      await pumpMentee(tester, world: quietChiller(), tab: MenteeTab.past);
      await openBookingFromCalendar(tester, chiller);
      expect(selectedTab(tester), MenteeTab.mentors.index, reason: 'Open Booking');
      expect(tint(tester, 'purchase-p-chiller'), MentoringColors.focus, reason: 'Open Booking');
    });

    testWidgets('a paid call with a problem report open opens with its report and Withdraw Report, which its Upcoming '
        'row does not show', (tester) async {
      final w = quietChiller();
      w.purchase('p-chiller')
        ..['issueReportedAt'] = iso(designDay(6, 12))
        ..['issueNote'] = 'The joining details were never sent.';
      await pumpMentee(tester, world: w, tab: MenteeTab.past);
      await openBookingFromCalendar(tester, chiller);
      expect(selectedTab(tester), MenteeTab.mentors.index);
      expect(tint(tester, 'purchase-p-chiller'), MentoringColors.focus);
      expect(inKey('issue-p-chiller', 'Withdraw Report'), findsOneWidget);
    });

    testWidgets('a call waiting on the member opens under Mentors too, where it is answered', (tester) async {
      final lease = menteeEntry('p-lease', 'b-lease', 'Lease Abstract Review', designDay(11, 17));
      final cases = {
        'the mentor\'s move': (MenteeSideWorld(), chiller, 'p-chiller'),
        'a payment due': (MenteeSideWorld(), lease, 'p-lease'),
        'a payment due, 90 days ahead': (
          MenteeSideWorld()..purchases.add({...farCall(90), 'status': 'CONFIRMED', 'paidAt': null}),
          farEntry(90, MentoringSide.mentee),
          'p-far',
        ),
      };
      for (final MapEntry(key: why, value: (world, item, id)) in cases.entries) {
        await tester.pumpWidget(const SizedBox());
        await pumpMentee(tester, world: world, tab: MenteeTab.past);
        await openBookingFromCalendar(tester, item);
        expect(selectedTab(tester), MenteeTab.mentors.index, reason: why);
        expect(tint(tester, 'purchase-$id'), MentoringColors.focus, reason: why);
      }
    });

    testWidgets('Upcoming never says nothing is booked while a far call is listed', (tester) async {
      MenteeSideWorld bare() => MenteeSideWorld()
        ..sessions = []
        ..bookings = []
        ..purchases = []
        ..terms = [];
      await pumpMentee(tester, world: bare()..purchases = [farCall(139)], tab: MenteeTab.upcoming);
      expect(find.byKey(const ValueKey('session-item-call-bk-far')), findsOneWidget);
      expect(find.text('No Upcoming Sessions'), findsNothing);
      // With nothing booked at all, the note is true; a new screen, not the one above kept.
      await tester.pumpWidget(const SizedBox());
      await pumpMentee(tester, world: bare(), tab: MenteeTab.upcoming);
      expect(find.text('No Upcoming Sessions'), findsOneWidget);
    });
  });

  group('ask-to-move-due: Ask to Move on a booked call still to pay for, as the website and the API allow', () {
    /// Pooja's call with Bhavna, booked [days] ahead, its ₹999 still to pay; a move open when [proposedBy] is given.
    Map<String, Object?> dueCall({int days = 3, String? proposedBy}) => boughtJson(
      'p-owed',
      title: 'Snag List Walkthrough',
      mentor: Cast.bhavna,
      status: 'CONFIRMED',
      createdAt: designDay(1, 10),
      booking: bookingJson(
        id: 'bk-owed',
        at: ahead(days),
        minutes: 30,
        proposedAt: proposedBy == null ? null : ahead(days + 1),
        proposedBy: proposedBy,
      ),
      request: sessionRequestJson(scheduledAt: ahead(days), listPricePaisa: 99900, minutes: 30),
    );

    test('offered on a booked call paid or still to pay for, never once it started or while a move is open', () {
      bool canMove(Map<String, Object?> json, {DateTime? now}) =>
          canAskToMove(repo.purchaseFrom(json), now: now ?? designNow);
      expect(canMove(dueCall()), isTrue);
      expect(canMove(farCall(90)), isTrue, reason: 'a paid call, as before');
      expect(canMove(dueCall(proposedBy: 'BUYER')), isFalse, reason: 'the member\'s own move is open');
      expect(canMove(dueCall(proposedBy: 'MENTOR')), isFalse, reason: 'the mentor\'s is answered first');
      expect(canMove(dueCall(), now: ahead(3).add(const Duration(minutes: 5))), isFalse, reason: 'it has started');
      expect(
        canMove({...dueCall(), 'booking': bookingJson(id: 'bk-owed', at: ahead(3), status: 'CANCELLED')}),
        isFalse,
        reason: 'no longer booked',
      );
      // Cancel Session stays a paid call's: one still to pay for has its own Cancel beside Pay.
      expect(canCancelCall(repo.purchaseFrom(dueCall()), now: designNow), isFalse);
    });

    testWidgets('its ⋯ on Upcoming and its sheet under Mentors offer it; it opens the move sheet', (tester) async {
      await pumpMentee(tester, tab: MenteeTab.upcoming);
      expect(await menuOf(tester, 'session-more-call-b-lease'), ['Ask to Move', 'Cancel Session']);
      await tester.tap(find.descendant(of: find.byType(SegmentTabs), matching: find.text('Mentors')));
      await settle(tester);
      // The row stays as the design draws it; the sheet adds Ask to Move before the one red button.
      expect(
        [
          for (final w in tester.widgetList<Widget>(
            find.descendant(
              of: find.byKey(const ValueKey('purchase-p-lease')),
              matching: find.byWidgetPredicate((w) => w is SolidButton || w is QuietButton),
            ),
          ))
            w is SolidButton ? w.label : (w as QuietButton).label,
        ],
        ['Pay ₹999', 'Cancel'],
      );
      await tapText(tester, inKey('purchase-p-lease', 'Lease Abstract Review'));
      expect(sheetButtons(tester), ['Pay ₹999', 'Ask to Move', 'Cancel']);
      await tapText(tester, inSheet('Ask to Move'));
      expect(find.text('Ask to Move This Call'), findsOneWidget);
    });

    testWidgets('a move the member asked for on it is withdrawn from its ⋯, as on a paid call', (tester) async {
      final w = MenteeSideWorld();
      w.purchase('p-lease')['booking'] = bookingJson(
        id: 'b-lease',
        at: designDay(11, 17),
        minutes: 30,
        proposedAt: designDay(14, 17),
        proposedBy: 'BUYER',
      );
      w.bookings[1]['proposedScheduledAt'] = iso(designDay(14, 17));
      await pumpMentee(tester, world: w, tab: MenteeTab.upcoming);
      expect(await menuOf(tester, 'session-more-call-b-lease'), ['Withdraw Request', 'Cancel Session']);
    });
  });

  group('review-move-due: a call still to pay for whose mentor asked to move it, on the mentee\'s Upcoming', () {
    /// The words of the buttons in the row [key], in order.
    List<String> buttonsIn(WidgetTester tester, String key) => [
      for (final w in tester.widgetList<Widget>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byWidgetPredicate((w) => w is SolidButton || w is QuietButton),
        ),
      ))
        w is SolidButton ? w.label : (w as QuietButton).label,
    ];

    testWidgets('its row offers Review the Move, as its pill says the reply is the member\'s; that opens it under '
        'Mentors, where the move is answered and the call paid for', (tester) async {
      final w = MenteeSideWorld();
      w.purchase('p-lease')['booking'] = bookingJson(
        id: 'b-lease',
        at: designDay(11, 17),
        minutes: 30,
        proposedAt: designDay(14, 17),
        proposedBy: 'MENTOR',
      );
      w.bookings[1]['proposedScheduledAt'] = iso(designDay(14, 17));
      await pumpMentee(tester, world: w, tab: MenteeTab.upcoming);
      const row = 'session-item-call-b-lease';
      expect(inKey(row, 'Awaiting My Reply'), findsOneWidget);
      expect(buttonsIn(tester, row), ['Review the Move', 'Message']);
      expect(await menuOf(tester, 'session-more-call-b-lease'), ['Cancel Session']);
      await tapText(tester, inKey(row, 'Review the Move'));
      expect(selectedTab(tester), MenteeTab.mentors.index);
      expect(tint(tester, 'purchase-p-lease'), MentoringColors.focus);
      expect(buttonsIn(tester, 'move-on-me-p-lease'), ['Accept New Time', 'Keep the Booked Time']);
      expect(buttonsIn(tester, 'purchase-p-lease'), ['Accept New Time', 'Keep the Booked Time', 'Pay ₹999', 'Cancel']);
    });
  });

  group('closed-sales-at-start: the mentor\'s closed sales are read when the screen opens', () {
    testWidgets('a call held earlier today reads its payment word on Upcoming at once, Past never opened', (
      tester,
    ) async {
      final base = MentorWorld();
      final w = MentorWorld()
        ..closed = [
          purchaseJson(
            'p-early',
            title: 'Monday Shift Handover Review',
            status: 'FULFILLED',
            buyer: Cast.pooja,
            createdAt: designDay(1, 10),
            paidAt: designDay(1, 10),
            fulfilledAt: designDay(7, 10),
            booking: bookingJson(id: 'bk-early', at: designDay(7, 9), status: 'COMPLETED'),
          ),
          ...base.closed,
        ]
        ..bookings = [
          ...base.bookings,
          rangeBookingJson(
            'b-early',
            purchaseId: 'p-early',
            at: designDay(7, 9),
            title: 'Monday Shift Handover Review',
            status: 'COMPLETED',
            counterpart: Cast.pooja,
          ),
        ];
      await pumpEngagements(tester, world: w, tab: MentorTab.upcoming);
      expect(inKey('session-item-call-b-early', 'Mon · 9:00 AM · 45 min · Video Call · Paid'), findsOneWidget);
    });
  });

  group('pull-closed: a pull on Upcoming reads the closed sales or purchases again, on both sides', () {
    const row = 'session-item-call-b-early';
    const line = 'Mon · 9:00 AM · 45 min · Video Call · Paid';

    /// Pulls Upcoming down from its top, as a thumb does, and lets the reads it starts answer.
    Future<void> pull(WidgetTester tester) async {
      await tester.fling(find.byKey(const ValueKey(row)), const Offset(0, 1800), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      await settle(tester);
    }

    testWidgets('the mentor\'s: a call held earlier today whose sale closed after the screen opened keeps its word', (
      tester,
    ) async {
      Map<String, Object?> early({required bool closed}) => purchaseJson(
        'p-early',
        title: 'Monday Shift Handover Review',
        status: closed ? 'FULFILLED' : 'PAID',
        buyer: Cast.pooja,
        createdAt: designDay(1, 10),
        paidAt: designDay(1, 10),
        fulfilledAt: closed ? designDay(7, 10) : null,
        booking: bookingJson(id: 'bk-early', at: designDay(7, 9), status: 'COMPLETED'),
      );
      final base = MentorWorld();
      final w = MentorWorld()
        ..sold = [early(closed: false), ...base.sold]
        ..bookings = [
          ...base.bookings,
          rangeBookingJson(
            'b-early',
            purchaseId: 'p-early',
            at: designDay(7, 9),
            title: 'Monday Shift Handover Review',
            status: 'COMPLETED',
            counterpart: Cast.pooja,
          ),
        ];
      await pumpEngagements(tester, world: w, tab: MentorTab.upcoming);
      expect(inKey(row, line), findsOneWidget);
      // The sale closes while the screen is open, then the member pulls Upcoming.
      w
        ..sold = [...base.sold]
        ..closed = [early(closed: true), ...base.closed];
      await pull(tester);
      expect(inKey(row, line), findsOneWidget);
    });

    testWidgets('the mentee\'s: a call held earlier today whose purchase closed after the screen opened keeps its '
        'word', (tester) async {
      final w = MenteeSideWorld();
      w.purchases.add(
        boughtJson(
          'p-early',
          title: 'Monday Shift Handover Review',
          mentor: Cast.vivek,
          createdAt: designDay(1, 10),
          paidAt: designDay(1, 10),
          booking: bookingJson(id: 'bk-early', at: designDay(7, 9), status: 'COMPLETED'),
        ),
      );
      w.bookings.add(
        rangeBookingJson(
          'b-early',
          purchaseId: 'p-early',
          at: designDay(7, 9),
          title: 'Monday Shift Handover Review',
          side: 'MENTEE',
          status: 'COMPLETED',
          counterpart: Cast.vivek,
        ),
      );
      await pumpMentee(tester, world: w, tab: MenteeTab.upcoming);
      expect(inKey(row, line), findsOneWidget);
      w.purchase('p-early')
        ..['status'] = 'FULFILLED'
        ..['fulfilledAt'] = iso(designDay(7, 10));
      await pull(tester);
      expect(inKey(row, line), findsOneWidget);
    });
  });
}
