import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/messaging/messaging_repository.dart';
import 'package:icr_mobile/features/mentorship_my/pairing_screen.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/purchase_sheet.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'helpers/fonts.dart';
import 'helpers/mentor_side_world.dart';
import 'messaging_fakes.dart' show FakeMessagingRepository;

/// Every button and ⋯ entry of My Mentor Engagements (contract §3.3 to §3.6): the endpoint it calls, with what body,
/// what it reads again after, the thread a Message opens, and the website paths the other side's records open by.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  final slot = designDay(10, 17, 30);

  /// The design world with the kinds of ask it does not draw, and the API's answers to every write.
  MentorWorld actionWorld() => MentorWorld()
    ..sold.addAll([
      {
        ...purchaseJson('p-issue', title: 'Vendor Scorecard Design', buyer: Cast.hema, createdAt: designDay(1, 9)),
        'issueReportedAt': iso(designDay(6, 10)),
        'issueNote': 'The recording link does not open.',
      },
      purchaseJson(
        'p-ended',
        title: 'Soft Services Audit',
        buyer: Cast.rahul,
        createdAt: designDay(1, 9),
        booking: bookingJson(id: 'bk-ended', at: designDay(7, 9)),
      ),
      purchaseJson(
        'p-noshow',
        title: 'Chiller Plant Basics',
        buyer: Cast.vivek,
        createdAt: designDay(1, 9),
        booking: bookingJson(
          id: 'bk-noshow',
          at: designDay(6, 17),
          status: 'NO_SHOW',
          noShowBy: 'MENTOR',
          noShowReportedById: Cast.vivek.id,
          noShowNote: 'I waited for 20 minutes.',
          noShowReportedAt: designDay(6, 18),
        ),
      ),
    ])
    ..terms.add(
      termJson(
        't-req',
        title: 'Integrated FM Foundations',
        status: 'PENDING_MENTOR',
        counterpart: Cast.pooja,
        createdAt: designDay(1, 10),
      ),
    );

  final writes = <String, Reply>{
    for (final path in [
      'POST /mentorship/requests/req-pooja/accept',
      'POST /mentorship/requests/req-pooja/decline',
      'POST /mentor-services/purchases/p-lease/accept',
      'POST /mentor-services/purchases/p-lease/decline',
      'POST /mentor-plans/subscriptions/t-req/decide',
      'POST /mentor-services/purchases/p-roster/reschedule',
      'POST /mentor-services/purchases/p-roster/reschedule/accept',
      'POST /mentor-services/purchases/p-roster/reschedule/decline',
      'POST /mentor-services/purchases/p-issue/respond-issue',
      'POST /mentor-services/purchases/p-ended/complete',
      'POST /mentor-services/purchases/p-ended/cancel',
      'POST /mentor-services/purchases/p-chiller/withdraw',
      'POST /mentor-services/purchases/p-noshow/no-show/object',
      'POST /mentor-plans/subscriptions/t-bina/refund',
      'PATCH /mentorship/pair-rahul/sessions/s-rahul-1',
      'POST /mentorship/pair-rahul/sessions/s-rahul-1/cancel',
    ])
      path: (_) => const <String, Object?>{},
    'GET /mentor-services/purchases/p-lease/suggested-times': (_) => {
      'timezone': 'Asia/Kolkata',
      'hasWeeklyHours': true,
      'suggestions': [
        {'at': iso(slot), 'preferred': true},
      ],
    },
    'GET /mentorship/mentors/mp-aarav/slots': (_) => {
      'slots': [iso(slot)],
    },
    'GET /mentorship/pair-rahul': (_) =>
        pairingJson2('pair-rahul', mentee: Cast.rahul, cadence: 'FORTNIGHTLY', startedAt: DateTime(2026, 9, 14, 10)),
    'GET /mentorship/pair-rahul/sessions': (_) => [
      rangeSessionJson('s-rahul-1', at: designDay(7, 18), mentorshipId: 'pair-rahul'),
    ],
    'GET /mentorship/pair-rahul/goals': (_) => const <Object>[],
    'GET /mentorship/pair-rahul/tasks': (_) => const <Object>[],
    'POST /mentorship/pair-rahul/sessions': (_) => rangeSessionJson('s-new', at: slot, mentorshipId: 'pair-rahul'),
    'POST /mentorship/pair-rahul/conversation': (_) => {'conversationId': 'conv-rahul'},
    'POST /mentor-services/purchases/p-lease/conversation': (_) => {'conversationId': 'conv-lease'},
  };

  Future<(FakeApi, LinkRecorder)> pump(
    WidgetTester tester, {
    MentorTab? tab,
    MentorWorld? world,
    Map<String, Reply> extra = const {},
    List<SingleChildWidget> providers = const [],
  }) => pumpEngagements(
    tester,
    world: world ?? actionWorld(),
    tab: tab,
    extra: {...writes, ...extra},
    height: 3600,
    providers: providers,
  );

  Finder inRow(String key, String text) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));

  Future<void> tapIn(WidgetTester tester, String key, String text) async {
    await tester.ensureVisible(inRow(key, text));
    await tester.tap(inRow(key, text));
    await settle(tester);
  }

  Future<void> menu(WidgetTester tester, String moreKey, String entry) async {
    await tester.ensureVisible(find.byKey(ValueKey(moreKey)));
    await tester.tap(find.byKey(ValueKey(moreKey)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(entry).last);
    await settle(tester);
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const ValueKey('form-text')), text);
    await tester.pump();
  }

  /// [read] was made again after the action.
  void readAgain(FakeApi api, String read, int before) =>
      expect(api.count(read), greaterThan(before), reason: '$read is read again');

  group('requests to be mentored', () {
    testWidgets('Accept: a meeting frequency and a note, then the mentee joins Mentees', (tester) async {
      final (api, _) = await pump(tester);
      final incoming = api.count('GET /mentorship/requests/incoming');
      final roster = api.count('GET /mentorship/mentors/me/roster');
      await tapIn(tester, 'ask-preq:req-pooja', 'Accept');
      expect(find.text('Accept Pooja'), findsOneWidget);
      await tester.tap(find.text('Monthly'));
      await tester.enterText(find.byKey(const ValueKey('accept-note')), 'Bring your vendor list to our first call.');
      await tester.tap(find.text('Accept and Start'));
      await settle(tester);
      expect(api.bodyOf('POST /mentorship/requests/req-pooja/accept'), {
        'responseNote': 'Bring your vendor list to our first call.',
        'cadence': 'MONTHLY',
      });
      expect(find.text('You are now Pooja\'s mentor.'), findsOneWidget);
      readAgain(api, 'GET /mentorship/requests/incoming', incoming);
      readAgain(api, 'GET /mentorship/mentors/me/roster', roster);
    });

    testWidgets('Decline, with a note', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-preq:req-pooja', 'Decline');
      await type(tester, 'My mentoring places are full until January.');
      await tester.tap(find.text('Decline Request'));
      await settle(tester);
      expect(api.bodyOf('POST /mentorship/requests/req-pooja/decline'), {
        'responseNote': 'My mentoring places are full until January.',
      });
      expect(find.text('Declined. Pooja has been notified.'), findsOneWidget);
    });

    testWidgets('View Profile, and a face or a name, open the member on the website', (tester) async {
      final (_, rec) = await pump(tester);
      await tapIn(tester, 'ask-preq:req-pooja', 'View Profile');
      expect(rec.sites, ['/members/u-pooja']);
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('ask-move:p-roster')), matching: find.text('HH')));
      await settle(tester);
      expect(rec.sites.last, '/members/u-hema');
    });
  });

  group('1:1 sessions asked for', () {
    testWidgets('Accept and Set Time: a suggested time, then the time is held for the mentee', (tester) async {
      final (api, _) = await pump(tester);
      final sales = api.count('GET /mentor-services/purchases/mine');
      await tapIn(tester, 'ask-sreq:p-lease', 'Accept and Set Time');
      expect(find.text('Accept Bina BranchAdmin'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('suggest-${iso(slot)}')));
      await tester.pump();
      await tester.tap(find.text('Accept').last);
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-lease/accept'), {'scheduledAt': iso(slot)});
      expect(find.text('Time set. Bina BranchAdmin confirms it and pays.'), findsOneWidget);
      readAgain(api, 'GET /mentor-services/purchases/mine', sales);
    });

    testWidgets('Decline, with a reason the mentee reads', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-sreq:p-lease', 'Decline');
      expect(find.text('Decline This Request?'), findsOneWidget);
      await type(tester, 'I am travelling for an audit that week.');
      await tester.tap(find.text('Decline Request'));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-lease/decline'), {
        'reason': 'I am travelling for an audit that week.',
      });
    });

    testWidgets('Message opens the purchase\'s thread', (tester) async {
      final (api, rec) = await pump(tester);
      await tapIn(tester, 'ask-sreq:p-lease', 'Message');
      expect(api.calls, contains('POST /mentor-services/purchases/p-lease/conversation'));
      expect(rec.opened, contains('conversation:conv-lease'));
    });
  });

  group('programme requests', () {
    testWidgets('Accept, and the buyer can pay', (tester) async {
      final (api, _) = await pump(tester);
      final terms = api.count('GET /mentor-plans/subscriptions/sold');
      await tapIn(tester, 'ask-req:t-req', 'Accept');
      expect(api.bodyOf('POST /mentor-plans/subscriptions/t-req/decide'), {'decision': 'ACCEPT'});
      expect(find.text('Accepted. They can now pay to start.'), findsOneWidget);
      readAgain(api, 'GET /mentor-plans/subscriptions/sold', terms);
    });

    testWidgets('Decline, with a reason', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-req:t-req', 'Decline');
      await type(tester, 'My programme places are full until the new year.');
      await tester.tap(find.text('Decline Request'));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-plans/subscriptions/t-req/decide'), {
        'decision': 'DECLINE',
        'reason': 'My programme places are full until the new year.',
      });
    });
  });

  group('a move the mentee asked for', () {
    testWidgets('Accept New Time', (tester) async {
      final (api, _) = await pump(tester);
      final sales = api.count('GET /mentor-services/purchases/mine');
      await tapIn(tester, 'ask-move:p-roster', 'Accept New Time');
      expect(api.calls, contains('POST /mentor-services/purchases/p-roster/reschedule/accept'));
      expect(find.text('Moved to the new time.'), findsOneWidget);
      readAgain(api, 'GET /mentor-services/purchases/mine', sales);
    });

    testWidgets('Offer Another Time: a free time and a note', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-move:p-roster', 'Offer Another Time');
      expect(find.text('Offer Another Time'), findsWidgets);
      await tester.tap(find.text('5:30 PM'));
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey('move-note')), 'Thursday suits the data hall team better.');
      await tester.tap(find.text('Send New Time'));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-roster/reschedule'), {
        'scheduledAt': iso(slot),
        'note': 'Thursday suits the data hall team better.',
      });
      expect(find.text('Sent. The call stays as booked until they accept.'), findsOneWidget);
    });

    testWidgets('Keep the Booked Time', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-move:p-roster', 'Keep the Booked Time');
      expect(api.bodyOf('POST /mentor-services/purchases/p-roster/reschedule/decline'), <String, Object?>{});
      expect(find.text('Kept the booked time.'), findsOneWidget);
    });
  });

  group('the other asks', () {
    testWidgets('Reply to a problem the mentee reported', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-issue:p-issue', 'Reply');
      expect(find.text('Reply to Hema HiringManager'), findsOneWidget);
      expect(find.text('My Reply'), findsOneWidget);
      await type(tester, 'I have shared the recording again.');
      await tester.tap(find.text('Send Reply'));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-issue/respond-issue'), {
        'note': 'I have shared the recording again.',
      });
    });

    testWidgets('Mark as Held, on a call that has ended', (tester) async {
      final (api, _) = await pump(tester);
      final sales = api.count('GET /mentor-services/purchases/mine');
      await tapIn(tester, 'ask-call:p-ended', 'Mark as Held');
      expect(api.calls, contains('POST /mentor-services/purchases/p-ended/complete'));
      expect(find.text('Marked as held.'), findsOneWidget);
      readAgain(api, 'GET /mentor-services/purchases/mine', sales);
    });

    testWidgets('Cancel Session, on a call that has ended, with a reason', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-call:p-ended', 'Cancel Session');
      // The sheet says what the button said (design-8), as the pairing's and the mentee's own do.
      expect(find.text('Cancel This Session?'), findsOneWidget);
      expect(find.text('Cancel This Call?'), findsNothing);
      await type(tester, 'The mentee could not join.');
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Cancel Session')));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-ended/cancel'), {'reason': 'The mentee could not join.'});
    });

    testWidgets('Open to Answer a missed session reported against the mentor', (tester) async {
      final (api, _) = await pump(tester);
      final sales = api.count('GET /mentor-services/purchases/mine');
      await tapIn(tester, 'ask-noshow:p-noshow', 'Open to Answer');
      expect(find.text('Answer This Report'), findsOneWidget);
      expect(
        find.text('The other person sees your answer, and ICR decides. Nothing settles until it has.'),
        findsOneWidget,
      );
      expect(find.text('What Happened'), findsOneWidget);
      await type(tester, 'No');
      await tester.tap(find.text('Send Answer'));
      await tester.pump();
      expect(find.text('Enter at least 5 characters.'), findsOneWidget);
      await type(tester, 'I joined on time and waited for 20 minutes.');
      await tester.tap(find.text('Send Answer'));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-noshow/no-show/object'), {
        'note': 'I joined on time and waited for 20 minutes.',
      });
      expect(find.text('Answer sent.'), findsOneWidget);
      readAgain(api, 'GET /mentor-services/purchases/mine', sales);
    });

    testWidgets('Record Attendance opens the host\'s own sheet for the group session', (tester) async {
      final w = actionWorld()
        ..hosted = [
          hostedGroupJson(
            'g-energy',
            pricePaisa: 49900,
            occurrences: [
              occurrenceJson('o1', seq: 1, at: designDay(5, 10)),
              occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
            ],
          ),
        ];
      final (api, _) = await pump(tester, world: w);
      await tapIn(tester, 'ask-grp:g-energy', 'Record Attendance');
      expect(api.calls, contains('GET /mentorship/group-sessions/g-energy'));
    });
  });

  group('Awaiting Their Reply', () {
    testWidgets('Withdraw This Time asks first, then takes the time back', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'wait-held:p-chiller', 'Withdraw This Time');
      expect(find.text('Withdraw This Time?'), findsOneWidget);
      await tester.tap(find.text('Keep It'));
      await settle(tester);
      expect(api.calls, isNot(contains('POST /mentor-services/purchases/p-chiller/withdraw')));
      await tapIn(tester, 'wait-held:p-chiller', 'Withdraw This Time');
      await tester.tap(find.byKey(const ValueKey('withdraw-time-yes')));
      await settle(tester);
      expect(api.calls, contains('POST /mentor-services/purchases/p-chiller/withdraw'));
      expect(find.text('Request withdrawn.'), findsOneWidget);
    });

    testWidgets('Message on an accepted programme not paid opens a thread with the buyer', (tester) async {
      final messages = FakeMessagingRepository()
        ..errors['startWithPerson'] = ApiError('Messages are not available right now.');
      await pump(tester, providers: [Provider<MessagingRepository>.value(value: messages)]);
      await tapIn(tester, 'wait-unpaid:t-fasttrack', 'Message');
      expect(messages.calls, contains('startWithPerson ${Cast.rahul.id} message=null'));
    });
  });

  group('Mentees', () {
    testWidgets('Message opens the pairing\'s thread', (tester) async {
      final (api, rec) = await pump(tester, tab: MentorTab.mentees);
      await tapIn(tester, 'mentee-pair-rahul', 'Message');
      expect(api.calls, contains('POST /mentorship/pair-rahul/conversation'));
      expect(rec.opened, contains('conversation:conv-rahul'));
    });

    testWidgets('Open shows the pairing, and everything is read again on the way back', (tester) async {
      final (api, _) = await pump(tester, tab: MentorTab.mentees);
      final roster = api.count('GET /mentorship/mentors/me/roster');
      await tapIn(tester, 'mentee-pair-rahul', 'Open');
      expect(find.byType(PairingScreen), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(tester);
      readAgain(api, 'GET /mentorship/mentors/me/roster', roster);
    });

    testWidgets('⋯ Book a Session: the pairing\'s own form, booked at once', (tester) async {
      final (api, _) = await pump(tester, tab: MentorTab.mentees);
      final sessions = api.count('GET /mentorship/sessions');
      await menu(tester, 'mentee-pair-rahul-more', 'Book a Session');
      expect(api.calls, contains('GET /mentorship/pair-rahul'));
      expect(find.text('It is added to both calendars immediately.'), findsOneWidget);
      await tester.tap(find.text('5:30 PM'));
      await tester.pump();
      await tester.tap(find.text('Book Session'));
      await settle(tester);
      final body = api.bodyOf('POST /mentorship/pair-rahul/sessions') as Map;
      expect(body['scheduledAt'], iso(slot));
      expect(find.text('Booked. Rahul has been notified.'), findsOneWidget);
      readAgain(api, 'GET /mentorship/sessions', sessions);
    });

    testWidgets('⋯ Refund This Term: the term ends, with a reason or none', (tester) async {
      final (api, _) = await pump(tester, tab: MentorTab.mentees);
      final terms = api.count('GET /mentor-plans/subscriptions/sold');
      await menu(tester, 'mentee-pair-bina-more', 'Refund This Term');
      expect(find.text('Refund This Term'), findsOneWidget);
      expect(
        find.text(
          'This ends the term today, reverses your earnings for it and notifies Bina BranchAdmin. Sessions already '
          'held are not affected. The ICR team processes the refund.',
        ),
        findsOneWidget,
      );
      expect(find.text('Reason (Optional)'), findsOneWidget);
      await type(tester, 'We agreed to end the plan early.');
      await tester.tap(find.text('Refund Term'));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-plans/subscriptions/t-bina/refund'), {
        'reason': 'We agreed to end the plan early.',
      });
      expect(find.text('Refunded. Bina has been notified.'), findsOneWidget);
      readAgain(api, 'GET /mentor-plans/subscriptions/sold', terms);

      await menu(tester, 'mentee-pair-bina-more', 'Refund This Term');
      await tester.tap(find.text('Refund Term'));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-plans/subscriptions/t-bina/refund'), <String, Object?>{});
    });
  });

  group('Upcoming', () {
    testWidgets('⋯ Move Session moves a session in a pairing at once', (tester) async {
      final (api, _) = await pump(tester, tab: MentorTab.upcoming);
      await menu(tester, 'session-more-session-s-rahul-1', 'Move Session');
      expect(find.text('Move This Session'), findsOneWidget);
      await tester.tap(find.text('5:30 PM'));
      await tester.pump();
      await tester.tap(find.text('Move Session'));
      await settle(tester);
      final body = api.bodyOf('PATCH /mentorship/pair-rahul/sessions/s-rahul-1') as Map;
      expect(body['scheduledAt'], iso(slot));
      expect(find.text('Moved. Rahul has been notified.'), findsOneWidget);
    });

    testWidgets('⋯ Cancel Session cancels a session in a pairing, with a reason', (tester) async {
      final (api, _) = await pump(tester, tab: MentorTab.upcoming);
      final sessions = api.count('GET /mentorship/sessions');
      await menu(tester, 'session-more-session-s-rahul-1', 'Cancel Session');
      expect(find.text('Cancel This Session?'), findsOneWidget);
      await type(tester, 'Away at a site audit.');
      await tester.tap(find.text('Cancel Session'));
      await settle(tester);
      expect(api.bodyOf('POST /mentorship/pair-rahul/sessions/s-rahul-1/cancel'), {'reason': 'Away at a site audit.'});
      readAgain(api, 'GET /mentorship/sessions', sessions);
    });

    testWidgets('⋯ Withdraw the Time on a time held asks first', (tester) async {
      final (api, _) = await pump(tester, tab: MentorTab.upcoming);
      await menu(tester, 'session-more-held-p-chiller', 'Withdraw the Time');
      expect(find.text('Withdraw This Time?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('withdraw-time-yes')));
      await settle(tester);
      expect(api.calls, contains('POST /mentor-services/purchases/p-chiller/withdraw'));
    });

    testWidgets('Review the Move selects Requests and rings the move', (tester) async {
      await pump(tester, tab: MentorTab.upcoming);
      await tapIn(tester, 'session-item-call-b-roster', 'Review the Move');
      expect(tester.widget<SegmentTabs>(find.byType(SegmentTabs)).selected, MentorTab.requests.index);
      final card = tester.widget<MentoringCard>(
        find
            .descendant(of: find.byKey(const ValueKey('ask-move:p-roster')), matching: find.byType(MentoringCard))
            .first,
      );
      expect(card.tint, MentoringColors.focus);
    });

    testWidgets('a call opens its sheet with the row\'s buttons; one closes the sheet before it acts', (tester) async {
      await pump(tester, tab: MentorTab.upcoming);
      await tester.tap(find.text('24x7 Shift Roster Review'));
      await settle(tester);
      expect(find.byType(PurchaseSheet), findsOneWidget);
      expect(find.text('1:1 CALL'), findsOneWidget);
      expect(find.text('Paid ₹1,499 · You earn ₹1,199.20'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(PurchaseSheet), matching: find.text('Review the Move')));
      await settle(tester);
      expect(find.byType(PurchaseSheet), findsNothing);
      expect(tester.widget<SegmentTabs>(find.byType(SegmentTabs)).selected, MentorTab.requests.index);
    });

    testWidgets('Message on a mentoring session opens the pairing\'s thread; Open Session the host\'s sheet', (
      tester,
    ) async {
      final (api, rec) = await pump(tester, tab: MentorTab.upcoming);
      await tapIn(tester, 'session-item-session-s-rahul-1', 'Message');
      expect(rec.opened, contains('conversation:conv-rahul'));
      await tapIn(tester, 'session-item-group-g-energy-2', 'Open Session');
      expect(api.calls, contains('GET /mentorship/group-sessions/g-energy'));
    });
  });

  group('Past and Goals', () {
    testWidgets('Add Notes opens the pairing; a closed sale opens its sheet', (tester) async {
      await pump(tester, tab: MentorTab.past);
      await tapIn(tester, 'session-item-session-s-bina-3', 'Add Notes');
      expect(find.byType(PairingScreen), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('closed-p-water')));
      await tester.tap(find.byKey(const ValueKey('closed-p-water')));
      await settle(tester);
      expect(find.byType(PurchaseSheet), findsOneWidget);
      expect(find.text('Refunded: The call clashed with a plant shutdown.'), findsOneWidget);
    });

    testWidgets('Add Goal asks which mentee first, then opens the goal form', (tester) async {
      await pump(tester, tab: MentorTab.goals);
      await tester.tap(find.byKey(const ValueKey('add-goal')));
      await settle(tester);
      expect(find.text('Choose a Mentee'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('choose-pair-bina')));
      await settle(tester);
      expect(find.text('Add a Goal'), findsWidgets);
    });

    testWidgets('a goal opens its pairing', (tester) async {
      await pump(tester, tab: MentorTab.goals);
      await tester.tap(find.byKey(const ValueKey('goal-goal-1')));
      await settle(tester);
      expect(find.byType(PairingScreen), findsOneWidget);
    });
  });

  group('a booked call\'s own meeting link (behaviour-2)', () {
    /// [w] with a paid call booked for ten minutes from now, with [link] or none of its own; a PATCH of its link changes
    /// what the next reads answer, as the API does.
    (MentorWorld, Map<String, Reply>) withCallAhead({String? link}) {
      final w = actionWorld();
      final at = designDay(7, 10, 40);
      w.sold.add(
        purchaseJson(
          'p-ahead',
          title: 'Lift Maintenance Contract Review',
          buyer: Cast.rahul,
          createdAt: designDay(1, 9),
          booking: bookingJson(id: 'bk-ahead', at: at, link: link),
        ),
      );
      w.bookings.add(
        rangeBookingJson(
          'b-ahead',
          purchaseId: 'p-ahead',
          at: at,
          title: 'Lift Maintenance Contract Review',
          counterpart: Cast.rahul,
          link: link,
        ),
      );
      return (
        w,
        {
          'PATCH /mentor-services/purchases/p-ahead/meeting-link': (o) {
            final value = (o.data as Map)['meetingLink'];
            (w.sold.firstWhere((p) => p['id'] == 'p-ahead')['booking'] as Map)['meetingLink'] = value;
            w.bookings.firstWhere((b) => b['id'] == 'b-ahead')['meetingLink'] = value;
            return {'meetingLink': value};
          },
        },
      );
    }

    Future<List<String>> menuWords(WidgetTester tester, String moreKey) async {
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

    testWidgets('the meeting link of a call is set, checked as the API checks it, and Join then opens it', (
      tester,
    ) async {
      final (w, routes) = withCallAhead();
      final (api, _) = await pump(tester, world: w, tab: MentorTab.upcoming, extra: routes);
      final urls = launches(tester);
      expect(inRow('session-item-call-b-ahead', 'Join'), findsNothing, reason: 'no link yet, so nothing to join');
      expect(await menuWords(tester, 'session-more-call-b-ahead'), [
        'Propose a New Time',
        'Add Meeting Link',
        'Cancel Session',
      ]);
      await menu(tester, 'session-more-call-b-ahead', 'Add Meeting Link');
      await tester.enterText(find.byKey(const ValueKey('call-link')), 'not a link');
      await tester.tap(find.text('Save Link'));
      await tester.pump();
      expect(find.textContaining('Enter a full web address'), findsOneWidget);
      expect(api.count('PATCH /mentor-services/purchases/p-ahead/meeting-link'), 0);
      final sessions = api.count('GET /mentor-services/bookings/range');
      await tester.enterText(find.byKey(const ValueKey('call-link')), 'meet.google.com/abc-defg-hij');
      await tester.tap(find.text('Save Link'));
      await settle(tester);
      expect(api.bodyOf('PATCH /mentor-services/purchases/p-ahead/meeting-link'), {
        'meetingLink': 'https://meet.google.com/abc-defg-hij',
      });
      expect(find.text('Link saved.'), findsOneWidget);
      readAgain(api, 'GET /mentor-services/bookings/range', sessions);
      await tapIn(tester, 'session-item-call-b-ahead', 'Join');
      expect(urls, ['https://meet.google.com/abc-defg-hij']);
      expect(await menuWords(tester, 'session-more-call-b-ahead'), [
        'Propose a New Time',
        'Change Meeting Link',
        'Cancel Session',
      ]);
    });

    testWidgets('the call\'s sheet offers it too, with the link it has; cleared, the standing link is used', (
      tester,
    ) async {
      final (w, routes) = withCallAhead(link: 'https://meet.google.com/icr-call');
      final (api, _) = await pump(tester, world: w, tab: MentorTab.upcoming, extra: routes);
      await tester.tap(find.text('Lift Maintenance Contract Review'));
      await settle(tester);
      expect(find.byType(PurchaseSheet), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(PurchaseSheet), matching: find.text('Change Meeting Link')));
      await settle(tester);
      expect(find.byType(PurchaseSheet), findsNothing, reason: 'the sheet closes before the form opens');
      final field = tester.widget<TextField>(find.byKey(const ValueKey('call-link')));
      expect(field.controller!.text, 'https://meet.google.com/icr-call');
      await tester.enterText(find.byKey(const ValueKey('call-link')), '');
      await tester.tap(find.text('Save Link'));
      await settle(tester);
      expect(api.bodyOf('PATCH /mentor-services/purchases/p-ahead/meeting-link'), {'meetingLink': null});
    });

    testWidgets('a call already held, or a time only held, has no link to set', (tester) async {
      await pump(tester, tab: MentorTab.upcoming);
      expect(await menuWords(tester, 'session-more-held-p-chiller'), ['Withdraw the Time']);
      await tester.tap(find.text('Thu · 7:00 PM · 45 min · Video Call · ₹1,499'));
      await settle(tester);
      expect(
        find.descendant(of: find.byType(PurchaseSheet), matching: find.textContaining('Meeting Link')),
        findsNothing,
      );
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(tester);

      await pump(tester, tab: MentorTab.past);
      await tester.ensureVisible(find.byKey(const ValueKey('session-item-call-b-scorecard')));
      await tester.tap(find.byKey(const ValueKey('session-item-call-b-scorecard')));
      await settle(tester);
      expect(find.byType(PurchaseSheet), findsOneWidget);
      expect(
        find.descendant(of: find.byType(PurchaseSheet), matching: find.textContaining('Meeting Link')),
        findsNothing,
      );
    });
  });

  group('a call that has started (behaviour-4)', () {
    /// The design world with a call in progress (10:15 to 11:00) and one booked for Wednesday, both on Upcoming beside
    /// the call that ended at 9:45 this morning.
    MentorWorld startedWorld() {
      final w = actionWorld();
      w.sold.addAll([
        purchaseJson(
          'p-live',
          title: 'Fire Safety Drill Planning',
          buyer: Cast.bhavna,
          createdAt: designDay(1, 9),
          booking: bookingJson(id: 'bk-live', at: designDay(7, 10, 15)),
        ),
        purchaseJson(
          'p-wed',
          title: 'Pest Control Contract Review',
          buyer: Cast.pooja,
          createdAt: designDay(1, 9),
          booking: bookingJson(id: 'bk-wed', at: designDay(9, 12)),
        ),
      ]);
      w.bookings.addAll([
        rangeBookingJson(
          'b-ended',
          purchaseId: 'p-ended',
          at: designDay(7, 9),
          title: 'Soft Services Audit',
          counterpart: Cast.rahul,
        ),
        rangeBookingJson(
          'b-live',
          purchaseId: 'p-live',
          at: designDay(7, 10, 15),
          title: 'Fire Safety Drill Planning',
          counterpart: Cast.bhavna,
        ),
        rangeBookingJson(
          'b-wed',
          purchaseId: 'p-wed',
          at: designDay(9, 12),
          title: 'Pest Control Contract Review',
          counterpart: Cast.pooja,
        ),
      ]);
      return w;
    }

    Future<List<String>> menuWords(WidgetTester tester, String id) async {
      await tester.ensureVisible(find.byKey(ValueKey('session-more-$id')));
      await tester.tap(find.byKey(ValueKey('session-more-$id')));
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

    testWidgets('in progress, or ended earlier today: Mark as Held, never a new time; ahead: Propose a New Time', (
      tester,
    ) async {
      await pump(tester, world: startedWorld(), tab: MentorTab.upcoming);
      const started = ['Mark as Held', 'Change Meeting Link', 'Cancel Session'];
      expect(await menuWords(tester, 'call-b-live'), started);
      expect(await menuWords(tester, 'call-b-ended'), started);
      expect(await menuWords(tester, 'call-b-wed'), ['Propose a New Time', 'Change Meeting Link', 'Cancel Session']);
    });

    testWidgets('Mark as Held on a call in progress closes it', (tester) async {
      final (api, _) = await pump(
        tester,
        world: startedWorld(),
        tab: MentorTab.upcoming,
        extra: {'POST /mentor-services/purchases/p-live/complete': (_) => const <String, Object?>{}},
      );
      final sales = api.count('GET /mentor-services/purchases/mine');
      await menu(tester, 'session-more-call-b-live', 'Mark as Held');
      expect(api.calls, contains('POST /mentor-services/purchases/p-live/complete'));
      expect(find.text('Marked as held.'), findsOneWidget);
      readAgain(api, 'GET /mentor-services/purchases/mine', sales);
    });
  });

  group('what an action reads again', () {
    int closedReads(FakeApi api) => api.requests
        .where((r) => r.path == '/mentor-services/purchases/mine' && r.queryParameters['scope'] == 'closed')
        .length;

    testWidgets('on Past too, Mark as Held reads the closed sales again (behaviour-5)', (tester) async {
      final (api, _) = await pump(tester, tab: MentorTab.past);
      final before = closedReads(api);
      expect(before, greaterThan(0));
      await tester.tap(find.descendant(of: find.byType(SegmentTabs), matching: find.text(MentorTab.requests.label)));
      await settle(tester);
      await tapIn(tester, 'ask-call:p-ended', 'Mark as Held');
      expect(find.text('Marked as held.'), findsOneWidget);
      expect(closedReads(api), greaterThan(before));
    });

    testWidgets('the screen reads only what it shows, and an action reads the sales once (tests-8)', (tester) async {
      final (api, _) = await pump(tester);
      // My Mentoring's header reads the mentor's dashboard once (its chip and lines); the engagements read none of it.
      expect(api.count('GET /mentorship/mentors/me/dashboard'), 1);
      expect(api.count('GET /mentorship/sessions/upcoming'), 0);
      // The first page of closed sales is read at start, Past opened or not: Upcoming reads a closed call's payment
      // word from it (owner, 9 Dec 2026).
      expect(closedReads(api), 1);
      int openReads() => api.count('GET /mentor-services/purchases/mine') - closedReads(api);
      final sales = openReads();
      final terms = api.count('GET /mentor-plans/subscriptions/sold');
      await tapIn(tester, 'ask-call:p-ended', 'Mark as Held');
      expect(find.text('Marked as held.'), findsOneWidget);
      expect(openReads(), sales + 1);
      expect(closedReads(api), 2, reason: 'a call marked held closes its sale, whose word is read from there');
      await tapIn(tester, 'ask-req:t-req', 'Accept');
      expect(find.text('Accepted. They can now pay to start.'), findsOneWidget);
      expect(api.count('GET /mentor-plans/subscriptions/sold'), terms + 2, reason: 'once after each action');
    });
  });

  group('when the API refuses (tests-4)', () {
    testWidgets('Mark as Held refused: the API\'s sentence, never "Marked as held.", and nothing read again', (
      tester,
    ) async {
      final (api, _) = await pump(
        tester,
        extra: {'POST /mentor-services/purchases/p-ended/complete': (_) => refuse('This call has not started yet.')},
      );
      final sales = api.count('GET /mentor-services/purchases/mine');
      final sessions = api.count('GET /mentorship/sessions');
      await tapIn(tester, 'ask-call:p-ended', 'Mark as Held');
      expect(find.text('This call has not started yet.'), findsOneWidget);
      expect(find.text('Marked as held.'), findsNothing);
      expect(api.count('GET /mentor-services/purchases/mine'), sales);
      expect(api.count('GET /mentorship/sessions'), sessions);
      expect(find.byKey(const ValueKey('ask-call:p-ended')), findsOneWidget);
    });

    testWidgets('a refused Decline keeps the sheet open with what was typed', (tester) async {
      final (api, _) = await pump(
        tester,
        extra: {'POST /mentor-services/purchases/p-lease/decline': (_) => refuse('Bina has withdrawn this request.')},
      );
      final sales = api.count('GET /mentor-services/purchases/mine');
      await tapIn(tester, 'ask-sreq:p-lease', 'Decline');
      await type(tester, 'I am travelling for an audit that week.');
      await tester.tap(find.text('Decline Request'));
      await settle(tester);
      expect(find.text('Bina has withdrawn this request.'), findsOneWidget);
      expect(find.text('Decline This Request?'), findsOneWidget, reason: 'the sheet stays open');
      expect(find.text('I am travelling for an audit that week.'), findsOneWidget);
      expect(api.count('GET /mentor-services/purchases/mine'), sales);
    });

    testWidgets('a refused Accept keeps the sheet; the full list of free times is the request\'s length, two weeks', (
      tester,
    ) async {
      final (api, _) = await pump(
        tester,
        extra: {
          'POST /mentor-services/purchases/p-lease/accept': (_) => refuse(
            'The mentor already has a session booked around that time — pick a slot that does not overlap it.',
          ),
        },
      );
      final sales = api.count('GET /mentor-services/purchases/mine');
      await tapIn(tester, 'ask-sreq:p-lease', 'Accept and Set Time');
      await tester.tap(find.byKey(const ValueKey('see-all-slots')));
      await settle(tester);
      expect(api.queryOf('GET /mentorship/mentors/mp-aarav/slots'), {'durationMin': 60, 'days': 14});
      expect(find.text('Hide Full List'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('suggest-${iso(slot)}')));
      await tester.pump();
      await tester.tap(find.text('Accept').last);
      await settle(tester);
      expect(find.textContaining('The mentor already has a session booked'), findsOneWidget);
      expect(find.text('Accept Bina BranchAdmin'), findsOneWidget, reason: 'the sheet stays open');
      expect(api.count('GET /mentor-services/purchases/mine'), sales);
    });
  });

  group('the rules of answering a request, a problem and a call (tests-5)', () {
    testWidgets('a star marks the time the mentee prefers; nothing picked says so and sends nothing', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-sreq:p-lease', 'Accept and Set Time');
      final first = find.byKey(ValueKey('suggest-${iso(slot)}'));
      expect(find.descendant(of: first, matching: find.textContaining('★')), findsOneWidget);
      await tester.tap(find.text('Accept').last);
      await tester.pump();
      expect(find.text('Select a time first.'), findsOneWidget);
      expect(api.calls, isNot(contains('POST /mentor-services/purchases/p-lease/accept')));
    });

    testWidgets('a free request is booked at once: Accept and Book', (tester) async {
      final w = actionWorld()
        ..sold.add(
          purchaseJson(
            'p-free',
            title: 'Career Clarity Call',
            status: 'REQUESTED',
            pricePaisa: 0,
            buyer: Cast.pooja,
            createdAt: designDay(6, 9),
            request: sessionRequestJson(topic: 'Mapping my next two years in FM.', minutes: 30, listPricePaisa: 0),
          ),
        );
      final (api, _) = await pump(
        tester,
        world: w,
        extra: {
          'GET /mentor-services/purchases/p-free/suggested-times': (_) => {
            'timezone': 'Asia/Kolkata',
            'hasWeeklyHours': true,
            'suggestions': [
              {'at': iso(slot), 'preferred': false},
            ],
          },
          'POST /mentor-services/purchases/p-free/accept': (_) => const <String, Object?>{},
        },
      );
      await tapIn(tester, 'ask-sreq:p-free', 'Accept and Set Time');
      expect(find.text('It is booked on both calendars immediately.'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('suggest-${iso(slot)}')));
      await tester.pump();
      await tester.tap(find.text('Accept and Book'));
      await settle(tester);
      expect(api.bodyOf('POST /mentor-services/purchases/p-free/accept'), {'scheduledAt': iso(slot)});
      expect(find.text('Booked. Pooja Professional has been notified.'), findsOneWidget);
    });

    testWidgets('a time the mentee sent back is shown on the request and in the sheet', (tester) async {
      final w = actionWorld()
        ..sold.add(
          purchaseJson(
            'p-again',
            title: 'Hard Services Contract Review',
            status: 'REQUESTED',
            buyer: Cast.rahul,
            createdAt: designDay(3, 9),
            request: sessionRequestJson(
              topic: 'Our hard services contract renews in April.',
              timeDeclinedAt: designDay(6, 9),
              timeDeclineNote: 'Evenings after 7 suit me better.',
              timeDeclineCount: 1,
            ),
          ),
        );
      await pump(
        tester,
        world: w,
        extra: {
          'GET /mentor-services/purchases/p-again/suggested-times': (_) => {
            'timezone': 'Asia/Kolkata',
            'hasWeeklyHours': false,
            'suggestions': const <Object>[],
          },
        },
      );
      expect(
        inRow('ask-sreq:p-again', 'Asked for another time (6 Dec): Evenings after 7 suit me better.'),
        findsOneWidget,
      );
      await tapIn(tester, 'ask-sreq:p-again', 'Accept and Set Time');
      expect(
        find.text('Rahul Recruiter asked for another time (6 Dec): Evenings after 7 suit me better.'),
        findsOneWidget,
      );
    });

    testWidgets('Decline needs five characters, and nothing is sent until then', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-sreq:p-lease', 'Decline');
      await type(tester, 'No');
      await tester.tap(find.text('Decline Request'));
      await tester.pump();
      expect(find.text('Enter at least 5 characters.'), findsOneWidget);
      expect(api.count('POST /mentor-services/purchases/p-lease/decline'), 0);
    });

    testWidgets('a reply to a problem needs ten characters, and nothing is sent until then', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-issue:p-issue', 'Reply');
      await type(tester, 'Sorry');
      await tester.tap(find.text('Send Reply'));
      await tester.pump();
      expect(find.text('Enter at least 10 characters.'), findsOneWidget);
      expect(api.count('POST /mentor-services/purchases/p-issue/respond-issue'), 0);
    });

    testWidgets('Cancel Session needs five characters, and nothing is sent until then', (tester) async {
      final (api, _) = await pump(tester);
      await tapIn(tester, 'ask-call:p-ended', 'Cancel Session');
      await type(tester, 'Sick');
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Cancel Session')));
      await tester.pump();
      expect(find.text('Enter at least 5 characters.'), findsOneWidget);
      expect(api.count('POST /mentor-services/purchases/p-ended/cancel'), 0);
    });
  });
}
