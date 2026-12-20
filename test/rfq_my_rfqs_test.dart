import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/rfq/demo_rfq_repository.dart';
import 'package:icr_mobile/features/rfq/my_rfqs_controller.dart';
import 'package:icr_mobile/features/rfq/my_rfqs_screen.dart';
import 'package:icr_mobile/features/rfq/post_rfq_screen.dart';
import 'package:icr_mobile/features/rfq/rfq_alerts_screen.dart';
import 'package:icr_mobile/features/rfq/rfq_detail_screen.dart';
import 'package:icr_mobile/features/rfq/rfq_format.dart';
import 'package:icr_mobile/features/rfq/rfq_links.dart';
import 'package:icr_mobile/features/rfq/rfq_models.dart';
import 'package:icr_mobile/features/rfq/widgets/rfq_widgets.dart' show PillTabs;

import 'helpers/fonts.dart';
import 'rfq_fakes.dart';

/// Every control of "My RFQ's" (the buyer's list), tapped. What the API does with the filters is proved in
/// `test/live/rfq_live_test.dart`.
void main() {
  late FlakyRfqRepository repo;

  setUpAll(loadAppFonts);
  setUp(() {
    RfqClock.now = () => DateTime.utc(2026, 10, 25, 9);
    repo = FlakyRfqRepository(now: RfqClock.now());
  });
  tearDown(RfqClock.reset);

  Future<void> open(WidgetTester tester, {VoidCallback? onBack, VoidCallback? onBell}) =>
      pumpScreen(tester, MyRfqsScreen(repository: repo, links: RecordingRfqLinks(), onBack: onBack, onBell: onBell));

  Finder row(String id) => find.byKey(ValueKey('rfq-row-$id'));
  Finder chip(String key) => find.byKey(ValueKey(key));

  /// The "⋮" of one row.
  Future<void> openMenu(WidgetTester tester, String id) async {
    await tester.tap(find.descendant(of: row(id), matching: find.byTooltip('More')));
    // The sheet slides up for a quarter of a second: its last rows are off screen until it lands.
    await settle(tester, 10);
  }

  /// The tabs run past the edge of a phone: scroll them sideways until [label] is built.
  Future<void> tapTab(WidgetTester tester, String label) async {
    final sideways = find.descendant(of: find.byType(PillTabs<MyView>), matching: find.byType(Scrollable));
    await tester.scrollUntilVisible(find.text(label), 200, scrollable: sideways);
    await tester.tap(find.text(label));
    await settle(tester);
  }

  testWidgets('lists the buyer\'s requirements, newest change first, with what each has drawn', (tester) async {
    await open(tester);
    expect(find.byType(RequirementCard), findsNWidgets(3));
    // "Recently Updated": the draft (today), the RFQ, then the enquiry.
    final order = tester.widgetList<RequirementCard>(find.byType(RequirementCard)).map((c) => c.rfq.id).toList();
    expect(order, [DemoRfqRepository.homeId, DemoRfqRepository.ifmId, DemoRfqRepository.securityId]);
    expect(find.text('3 responses · 2 new'), findsOneWidget);
    expect(find.textContaining('2 to screen'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Active'), findsNWidgets(2));
    expect(find.text('Replies due in 9 days'), findsOneWidget);
    expect(find.text('Pre-qual closes in 5 days'), findsOneWidget);
  });

  testWidgets('the tabs carry their counts and each one narrows the list', (tester) async {
    await open(tester);
    expect(find.text('All 3'), findsOneWidget);
    expect(find.text('Active 2'), findsOneWidget);
    expect(find.text('Drafts 1'), findsOneWidget);
    expect(find.text('Awarded 0'), findsOneWidget);
    await tester.tap(find.text('Drafts 1'));
    await settle(tester);
    expect(find.byType(RequirementCard), findsOneWidget);
    expect(row(DemoRfqRepository.homeId), findsOneWidget);
    await tester.tap(find.text('Active 2'));
    await settle(tester);
    expect(find.byType(RequirementCard), findsNWidgets(2));
    await tester.tap(find.text('Awarded 0'));
    await settle(tester);
    expect(find.byType(RequirementCard), findsNothing);
    expect(find.text('Nothing in Awarded'), findsOneWidget);
    await tapTab(tester, 'Pending Responses 2');
    expect(find.byType(RequirementCard), findsNWidgets(2));
    await tapTab(tester, 'Closing Soon 1');
    expect(row(DemoRfqRepository.ifmId), findsOneWidget);
    expect(find.byType(RequirementCard), findsOneWidget);
  });

  testWidgets('a search is sent, narrows the list, and Clear search brings everything back', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, 'security');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    expect(find.byType(RequirementCard), findsNWidgets(2), reason: 'the enquiry and the draft both say security');
    await tester.enterText(find.byType(TextField).first, 'zzqx');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    expect(find.text('No Requirements Match'), findsOneWidget);
    await tester.tap(find.text('Clear Search'));
    await settle(tester);
    expect(find.byType(RequirementCard), findsNWidgets(3));
    expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, isEmpty);
  });

  testWidgets('the type chip picks Enquiries or RFQs, and "All Types" puts them back', (tester) async {
    await open(tester);
    await tester.tap(chip('rfq-kind'));
    await settle(tester);
    await tester.tap(find.text('RFQs'));
    await settle(tester);
    expect(find.byType(RequirementCard), findsOneWidget);
    expect(row(DemoRfqRepository.ifmId), findsOneWidget);
    expect(find.text('RFQs'), findsOneWidget, reason: 'the chip now carries the type');
    await tester.tap(chip('rfq-kind'));
    await settle(tester);
    await tester.tap(find.text('Enquiries'));
    await settle(tester);
    expect(find.byType(RequirementCard), findsNWidgets(2));
    await tester.tap(chip('rfq-kind'));
    await settle(tester);
    await tester.tap(find.text('All Types').last);
    await settle(tester);
    expect(find.byType(RequirementCard), findsNWidgets(3));
  });

  testWidgets('the sort chip reorders the list', (tester) async {
    await open(tester);
    // The row scrolls: "Find Work" sits before the sort chip since the supplier's door was added.
    await tester.drag(chip('rfq-post'), const Offset(-240, 0));
    await settle(tester);
    await tester.tap(chip('rfq-sort'));
    await settle(tester);
    await tester.tap(find.text('Title A–Z'));
    await settle(tester);
    final titles = tester.widgetList<RequirementCard>(find.byType(RequirementCard)).map((c) => c.rfq.title).toList();
    expect(titles, [...titles]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())));
    expect(find.text('Sort: Title A–Z'), findsOneWidget);
  });

  testWidgets('a row opens the requirement, and its button opens it at what is waiting', (tester) async {
    await open(tester);
    // The title is on the row and again in "Pending Actions": the row's is the one that opens it.
    await tester.tap(
      find.descendant(
        of: row(DemoRfqRepository.securityId),
        matching: find.text('Corporate Security — Biometric systems, CCTV & Manpower'),
      ),
    );
    await settle(tester, 8);
    expect(find.byType(RfqDetailScreen), findsOneWidget);
    expect(tester.widget<RfqDetailScreen>(find.byType(RfqDetailScreen)).rfqId, DemoRfqRepository.securityId);
    await tester.tap(find.bySemanticsLabel('Back').last);
    await settle(tester, 14);
    await tester.tap(find.text('Screen (2)'));
    await settle(tester, 8);
    final detail = tester.widget<RfqDetailScreen>(find.byType(RfqDetailScreen));
    expect(detail.rfqId, DemoRfqRepository.ifmId);
    expect(detail.section, 'prequal');
  });

  testWidgets('"Pending Actions" lists what needs a decision and each line opens its requirement', (tester) async {
    await open(tester);
    expect(find.text('Pending Actions'), findsOneWidget);
    expect(find.textContaining('2 pre-qualification responses to screen'), findsOneWidget);
    await tester.tap(chip('rfq-action-${DemoRfqRepository.ifmId}'));
    await settle(tester, 8);
    final detail = tester.widget<RfqDetailScreen>(find.byType(RfqDetailScreen));
    expect(detail.rfqId, DemoRfqRepository.ifmId);
    expect(detail.section, 'prequal');
  });

  testWidgets('Post RFQ opens the composer', (tester) async {
    await open(tester);
    await tester.tap(chip('rfq-post'));
    await settle(tester, 8);
    expect(find.byType(PostRfqScreen), findsOneWidget);
  });

  testWidgets('the arrow goes back and the bell opens the alerts (or what the lead wires)', (tester) async {
    var back = 0;
    var bell = 0;
    await open(tester, onBack: () => back++, onBell: () => bell++);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.tap(find.bySemanticsLabel(RegExp('Notifications')));
    expect(back, 1);
    expect(bell, 1);
  });

  testWidgets('with nothing wired the bell opens Alerts', (tester) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('Notifications')));
    await settle(tester, 8);
    expect(find.byType(RfqAlertsScreen), findsOneWidget);
  });

  group('the row menu', () {
    testWidgets('a draft offers View, Edit, Publish, a similar one and Delete', (tester) async {
      await open(tester);
      await openMenu(tester, DemoRfqRepository.homeId);
      for (final label in ['View', 'Edit', 'Publish', 'Post a Similar Requirement', 'Delete Draft']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Close Enquiry'), findsNothing);
      expect(find.text('Cancel Enquiry'), findsNothing);
    });

    testWidgets('a live enquiry offers Close and Cancel, never Publish or Delete', (tester) async {
      await open(tester);
      await openMenu(tester, DemoRfqRepository.securityId);
      expect(find.text('Close Enquiry'), findsOneWidget);
      expect(find.text('Cancel Enquiry'), findsOneWidget);
      expect(find.text('Publish'), findsNothing);
      expect(find.text('Delete Draft'), findsNothing);
    });

    testWidgets('a live RFQ is "requirement", not "enquiry", in its words', (tester) async {
      await open(tester);
      await openMenu(tester, DemoRfqRepository.ifmId);
      expect(find.text('Close Requirement'), findsOneWidget);
      expect(find.text('Cancel Requirement'), findsOneWidget);
    });

    testWidgets('View opens the requirement', (tester) async {
      await open(tester);
      await openMenu(tester, DemoRfqRepository.securityId);
      await tester.tap(find.text('View'));
      await settle(tester, 8);
      expect(find.byType(RfqDetailScreen), findsOneWidget);
    });

    testWidgets('Edit and "Post a Similar Requirement" open the composer on that requirement', (tester) async {
      await open(tester);
      await openMenu(tester, DemoRfqRepository.homeId);
      await tester.tap(find.text('Edit'));
      await settle(tester, 8);
      var composer = tester.widget<PostRfqScreen>(find.byType(PostRfqScreen));
      expect(composer.editRfqId, DemoRfqRepository.homeId);
      expect(composer.copyFromRfqId, isNull);
      await tester.tap(find.bySemanticsLabel('Back').last);
      await settle(tester, 14);
      await openMenu(tester, DemoRfqRepository.securityId);
      await tester.tap(find.text('Post a Similar Requirement'));
      await settle(tester, 8);
      composer = tester.widget<PostRfqScreen>(find.byType(PostRfqScreen));
      expect(composer.copyFromRfqId, DemoRfqRepository.securityId);
      expect(composer.editRfqId, isNull);
    });

    testWidgets('Publish makes the draft live at once', (tester) async {
      await open(tester);
      await openMenu(tester, DemoRfqRepository.homeId);
      await tester.tap(find.text('Publish'));
      await settle(tester);
      expect(repo.calls, contains('act'));
      expect(find.text('Active 3'), findsOneWidget);
      expect(find.text('Drafts 0'), findsOneWidget);
    });

    testWidgets('Close asks first; keeping it changes nothing, confirming closes it', (tester) async {
      await open(tester);
      await openMenu(tester, DemoRfqRepository.securityId);
      await tester.tap(find.text('Close Enquiry'));
      await settle(tester);
      expect(find.text('Close This Requirement?'), findsOneWidget);
      await tester.tap(find.text('Keep It'));
      await settle(tester);
      expect(find.text('Active 2'), findsOneWidget);
      await openMenu(tester, DemoRfqRepository.securityId);
      await tester.tap(find.text('Close Enquiry'));
      await settle(tester);
      await tester.tap(find.text('Close It'));
      await settle(tester);
      expect(find.text('Active 1'), findsOneWidget);
      expect(find.text('Ended 1'), findsOneWidget);
    });

    testWidgets('Cancel asks first and says it cannot be undone', (tester) async {
      await open(tester);
      await openMenu(tester, DemoRfqRepository.ifmId);
      await tester.tap(find.text('Cancel Requirement'));
      await settle(tester);
      expect(find.textContaining('cannot be undone'), findsOneWidget);
      await tester.tap(find.text('Cancel Requirement').last);
      await settle(tester);
      expect(find.text('Ended 1'), findsOneWidget);
    });

    testWidgets('Delete draft asks, then removes it from the list', (tester) async {
      await open(tester);
      await openMenu(tester, DemoRfqRepository.homeId);
      await tester.tap(find.text('Delete Draft'));
      await settle(tester);
      expect(find.text('Delete This Draft?'), findsOneWidget);
      await tester.tap(find.text('Delete Draft').last);
      await settle(tester);
      expect(row(DemoRfqRepository.homeId), findsNothing);
      expect(find.text('All 2'), findsOneWidget);
    });

    testWidgets('a refusal comes back as the API\'s own sentence and the row is put back', (tester) async {
      await open(tester);
      repo.refuseNextWrite = 'Your company is suspended.';
      await openMenu(tester, DemoRfqRepository.homeId);
      await tester.tap(find.text('Publish'));
      await settle(tester);
      expect(find.text('Your company is suspended.'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget, reason: 'the row went back to what it was');
      expect(find.text('Drafts 1'), findsOneWidget);
    });
  });

  group('when the list cannot be shown', () {
    testWidgets('a failed load says so, and Try again reads it again', (tester) async {
      repo.failReads = true;
      await open(tester);
      expect(find.text("Unable to Load Your Requirements"), findsOneWidget);
      repo.failReads = false;
      await tester.tap(find.text('Try Again'));
      await settle(tester);
      expect(find.byType(RequirementCard), findsNWidgets(3));
    });

    testWidgets('an account that may not post sees why, with the way to a company', (tester) async {
      repo.forbidMine = true;
      final links = RecordingRfqLinks();
      await pumpScreen(tester, MyRfqsScreen(repository: repo, links: links));
      expect(find.text('Requirements Are Posted by Buyers and Companies'), findsOneWidget);
    });

    testWidgets('nothing posted yet offers the first requirement', (tester) async {
      repo.emptyMine = true;
      await open(tester);
      expect(find.text('Post Your First Requirement'), findsOneWidget);
      await tester.tap(find.text('Post RFQ').last);
      await settle(tester, 8);
      expect(find.byType(PostRfqScreen), findsOneWidget);
    });

    testWidgets('pulling the list down reads it again', (tester) async {
      await open(tester);
      final before = repo.calls.where((c) => c == 'mine').length;
      await tester.fling(find.byType(RequirementCard).first, const Offset(0, 300), 1000);
      await settle(tester, 12);
      expect(repo.calls.where((c) => c == 'mine').length, greaterThan(before));
    });
  });

  // B11, 11 Dec 2026: the tester read the card's old name, "Waiting on You", as "a supplier answered", over two
  // enquiries nobody had answered; a line opened Responses, not Suppliers where the invite is; and a closed enquiry
  // with a live one's generated title looked like a copy of it, since no row showed a date.
  group('the tester\'s account on dev, 11 Dec 2026 (B11)', () {
    setUp(() => RfqClock.now = () => DateTime.utc(2026, 12, 11, 7));

    Future<void> openAccount(WidgetTester tester) => pumpScreen(
      tester,
      MyRfqsScreen(
        repository: _ApiShaped(now: RfqClock.now()),
        links: RecordingRfqLinks(),
      ),
    );

    testWidgets('the card is "Pending Actions", and an enquiry nobody has answered asks for invitations', (
      tester,
    ) async {
      await openAccount(tester);
      expect(find.text('Pending Actions'), findsOneWidget);
      expect(find.text(_quietLine), findsNWidgets(2));
      for (final id in [_liveIfm, _liveCat]) {
        expect(find.descendant(of: chip('rfq-action-$id'), matching: find.text(_quietLine)), findsOneWidget);
      }
      expect(find.textContaining('Waiting on You'), findsNothing);
      expect(find.textContaining('invite more suppliers'), findsNothing);
    });

    testWidgets('a line opens its enquiry on Suppliers, where Invite Suppliers is', (tester) async {
      await openAccount(tester);
      await tester.tap(chip('rfq-action-$_liveIfm'));
      await settle(tester, 8);
      final detail = tester.widget<RfqDetailScreen>(find.byType(RfqDetailScreen));
      expect(detail.rfqId, _liveIfm);
      expect(detail.section, 'invited');
      expect(find.text('Invited Companies (0)'), findsOneWidget);
      expect(find.byKey(const ValueKey('invite-open')), findsOneWidget);
      expect(find.text('No Responses Yet'), findsNothing);
    });

    testWidgets('the tab of requirements with responses to review is "Pending Responses"', (tester) async {
      await openAccount(tester);
      await tapTab(tester, 'Pending Responses 0');
      expect(find.text('Nothing in Pending Responses'), findsOneWidget);
      expect(find.textContaining('Waiting on You'), findsNothing);
    });

    testWidgets('two enquiries with one generated title are told apart by their dates', (tester) async {
      await openAccount(tester);
      expect(find.descendant(of: find.byType(RequirementCard), matching: find.text(_ifmTitle)), findsNWidgets(2));
      expect(find.descendant(of: row(_liveIfm), matching: find.text('Posted on 2 Nov')), findsOneWidget);
      expect(
        find.descendant(of: row(_closedIfm), matching: find.text('Posted: 5 Nov · Closed: 5 Nov')),
        findsOneWidget,
      );
      expect(find.descendant(of: row(_liveCat), matching: find.text('Posted on 1 Dec')), findsOneWidget);
    });
  });

  testWidgets('an unanswered enquiry\'s line carries its date in the sentence; the others keep " · by <day>"', (
    tester,
  ) async {
    // 25 Oct, 14:30 in India: one closes in 2 days, one tonight, one closed this morning and one two days ago.
    Map<String, dynamic> item(String kind, String id, String? deadline, {int count = 0}) => {
      'kind': kind,
      'rfqId': id,
      'title': 'Requirement $id',
      'rfqKind': 'ENQUIRY',
      'count': count,
      'deadline': deadline,
    };
    final summary = _summaryJson([
      item('NO_REPLIES', 'in-2-days', '2026-10-27T18:29:59.000Z'),
      item('NO_REPLIES', 'tonight', '2026-10-25T18:29:59.000Z'),
      item('NO_REPLIES', 'this-morning', '2026-10-25T05:00:00.000Z'),
      item('NO_REPLIES', 'two-days-ago', '2026-10-23T18:29:59.000Z'),
      item('SCREEN', 'screen', '2026-10-30T18:29:59.000Z', count: 2),
      item('BIDS', 'bids', '2026-11-03T18:29:59.000Z', count: 1),
    ]);
    await pumpScreen(
      tester,
      MyRfqsScreen(
        repository: _ApiShaped(now: RfqClock.now(), summary: summary),
        links: RecordingRfqLinks(),
      ),
    );
    Finder line(String id, String text) => find.descendant(of: chip('rfq-action-$id'), matching: find.text(text));
    expect(
      line('in-2-days', 'Responses close in 2 days. Invite relevant suppliers to increase visibility.'),
      findsOneWidget,
    );
    expect(line('tonight', 'Responses close today. Invite relevant suppliers to increase visibility.'), findsOneWidget);
    expect(line('this-morning', _quietLine), findsOneWidget, reason: 'never "Responses close closed today"');
    expect(line('two-days-ago', _quietLine), findsOneWidget);
    expect(line('screen', '2 pre-qualification responses to screen · by 30 Oct'), findsOneWidget);
    expect(line('bids', '1 new response to review · by 3 Nov'), findsOneWidget);
    expect(find.textContaining('close closed'), findsNothing);
    expect(find.textContaining('visibility. · by'), findsNothing);
  });

  group('each row says when it was posted, and when it ended (the website\'s row)', () {
    Future<void> card(WidgetTester tester, Map<String, dynamic> json) => pumpScreen(
      tester,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: RequirementCard(
            rfq: Requirement.fromJson(json),
            nameOf: (k) => k,
            onOpen: () {},
            onPrimary: () {},
            onMenu: () {},
          ),
        ),
      ),
    );

    testWidgets('a draft reads "Created by you on …", or names the colleague who created it', (tester) async {
      await card(tester, _row('d1', 'DRAFT', created: '2026-10-24T04:30:00.000Z'));
      expect(find.text('Created by you on 24 Oct'), findsOneWidget);
      await card(tester, _row('d2', 'DRAFT', created: '2026-10-24T04:30:00.000Z', postedBy: 'Asha Menon'));
      expect(find.text('Created by Asha Menon on 24 Oct'), findsOneWidget);
      expect(find.textContaining('Posted by'), findsNothing);
    });

    testWidgets('a colleague\'s live one reads "Posted by <name> on …", and names them once', (tester) async {
      await card(
        tester,
        _row(
          'l1',
          'PUBLISHED',
          created: '2026-10-19T05:00:00.000Z',
          published: '2026-10-20T05:00:00.000Z',
          postedBy: 'Asha Menon',
        ),
      );
      expect(find.text('Posted by Asha Menon on 20 Oct'), findsOneWidget, reason: 'the day it went live');
      expect(find.textContaining('Posted by'), findsOneWidget);
      expect(find.textContaining('Asha Menon'), findsOneWidget);
    });

    testWidgets('a long name wraps inside the card rather than running past it', (tester) async {
      const name = 'Venkata Lakshmi Narasimha Subrahmanya Bharadwaja Ramanujacharyulu';
      await card(tester, _row('l2', 'PUBLISHED', created: '2026-10-20T05:00:00.000Z', postedBy: name));
      expect(tester.takeException(), isNull);
      expect(find.text('Posted by $name on 20 Oct'), findsOneWidget);
    });

    testWidgets('an ended one reads both its days on the Indian calendar, and still names the winner', (tester) async {
      await card(
        tester,
        _row(
          'a1',
          'AWARDED',
          created: '2026-10-10T05:00:00.000Z',
          published: '2026-10-10T05:00:00.000Z',
          // 00:30 on 23 Oct in India, still 22 Oct in UTC.
          updated: '2026-10-22T19:00:00.000Z',
          postedBy: 'Asha Menon',
          awardedTo: 'BlueDot',
        ),
      );
      expect(find.text('Posted: 10 Oct · Awarded: 23 Oct'), findsOneWidget);
      expect(find.text('Awarded to BlueDot'), findsOneWidget);
      // The owner's review of the website's row (12 Nov 2026): an ended row names no poster.
      expect(find.textContaining('Asha Menon'), findsNothing);
      await card(
        tester,
        _row('c1', 'CANCELLED', created: '2026-10-01T05:00:00.000Z', updated: '2026-10-02T05:00:00.000Z'),
      );
      expect(find.text('Posted: 1 Oct · Cancelled: 2 Oct'), findsOneWidget);
    });
  });

  test('a line opens its requirement at its step: Screen, Suppliers for an unanswered enquiry, else Responses', () {
    ActionItem item(String kind) => ActionItem(kind: kind, rfqId: 'r', title: 't', rfqKind: RfqKind.enquiry, count: 0);
    expect(actionSection(item('SCREEN')), 'prequal');
    expect(actionSection(item('NO_REPLIES')), 'invited', reason: 'as the website\'s consoleHref(rfqId, "invited")');
    expect(actionSection(item('AWARD')), isNull);
    expect(actionSection(item('BIDS')), isNull);
  });

  test('"Responses close" is only ever followed by a day still to come', () {
    // The end of 27 Oct in India; read every hour from four days before it to a day after.
    final deadline = DateTime.utc(2026, 10, 27, 18, 29, 59);
    final quiet = ActionItem(
      kind: 'NO_REPLIES',
      rfqId: 'r',
      title: 't',
      rfqKind: RfqKind.enquiry,
      count: 0,
      deadline: deadline,
    );
    for (var h = -96; h <= 24; h++) {
      final now = deadline.add(Duration(hours: h));
      final line = actionLine(quiet, now);
      if (now.isAfter(deadline)) {
        expect(line, _quietLine, reason: 'at $now');
      } else {
        expect(line, startsWith('Responses close '), reason: 'at $now');
        expect(line, endsWith('. Invite relevant suppliers to increase visibility.'), reason: 'at $now');
        expect(line, isNot(contains('closed')), reason: 'at $now');
      }
    }
    expect(actionLine(quiet, DateTime.utc(2026, 10, 25, 9)), contains('in 2 days'));
  });

  test('the list reads more as it is scrolled and stops when a page is short', () async {
    final paged = _PagedMine();
    final c = MyRfqsController(paged);
    await c.start();
    expect(c.rows, hasLength(20));
    expect(c.hasMore, isTrue);
    await c.loadMore();
    expect(c.rows, hasLength(23));
    expect(c.hasMore, isFalse);
    await c.loadMore();
    expect(paged.pages, [1, 2]);
    await c.setSearch('x');
    expect(paged.pages.last, 1, reason: 'a new search starts from the first page');
  });

  test('a view, a type and a sort are sent as the API names them', () async {
    final seen = _PagedMine();
    final c = MyRfqsController(seen);
    await c.start();
    await c.setView(MyView.attention);
    await c.setKind(RfqKind.rfq);
    await c.setSort(MySort.closing);
    expect(seen.last, (view: MyView.attention, kind: RfqKind.rfq, sort: MySort.closing, search: '', page: 1));
  });

  test('a 403 on the list is the account\'s role, not a failure', () async {
    final c = MyRfqsController(_Forbidden());
    await c.start();
    expect(c.forbidden, isTrue);
    expect(c.rows, isEmpty);
  });
}

/// 23 requirements, 20 to a page.
class _PagedMine extends DemoRfqRepository {
  final pages = <int>[];
  ({MyView view, RfqKind? kind, MySort sort, String search, int page})? last;

  @override
  Future<RequirementPage> mine({
    MyView view = MyView.all,
    String search = '',
    RfqKind? kind,
    MySort sort = MySort.updated,
    int page = 1,
  }) async {
    pages.add(page);
    last = (view: view, kind: kind, sort: sort, search: search, page: page);
    final count = page == 1 ? 20 : 3;
    return RequirementPage(
      rows: [
        for (var i = 0; i < count; i++)
          Requirement(
            id: 'p$page-$i',
            title: 'Requirement $page-$i',
            kind: RfqKind.enquiry,
            status: RfqStatus.published,
          ),
      ],
      total: 23,
      hasMore: page == 1,
    );
  }
}

class _Forbidden extends DemoRfqRepository {
  @override
  Future<RequirementsSummary> summary() => Future.error(ApiError('Insufficient role permissions', statusCode: 403));
}

/// The website's line for an enquiry nobody has answered (`rfq.json` → `RequirementRow.noRepliesYet`).
const _quietLine = 'No responses yet. Invite relevant suppliers to increase visibility.';

const _ifmTitle = 'Manufacturing — Integrated Facility Management';
const _liveIfm = 'dev-enquiry-2-nov';
const _closedIfm = 'dev-enquiry-5-nov';
const _liveCat = 'dev-enquiry-1-dec';

/// A requirement as `GET /rfq/mine` sends it.
Map<String, dynamic> _row(
  String id,
  String status, {
  String title = 'Manufacturing — Housekeeping',
  String? created,
  String? published,
  String? updated,
  String? postedBy,
  String? awardedTo,
}) => {
  'id': id,
  'title': title,
  'kind': 'ENQUIRY',
  'status': status,
  'visibility': 'PUBLIC',
  'facilityType': 'Manufacturing',
  'createdAt': created,
  'publishedAt': published,
  'updatedAt': updated ?? published ?? created,
  'closedReason': status == 'CLOSED' ? 'BUYER' : null,
  'postedBy': postedBy == null ? null : {'id': 'colleague', 'name': postedBy},
  'awardedTo': awardedTo == null ? null : {'name': awardedTo, 'companyId': 'company-$awardedTo'},
  'responses': {'bids': 0, 'bidsPending': 0, 'prequal': 0, 'prequalPending': 0, 'invites': 0},
};

/// `GET /rfq/mine/summary` with the tester's counts on dev and [items] as its next steps.
Map<String, dynamic> _summaryJson(List<Map<String, dynamic>> items) => {
  'views': {'ALL': 8, 'LIVE': 3, 'DRAFT': 0, 'AWARDED': 1, 'ENDED': 4, 'ATTENTION': 0, 'CLOSING': 0},
  'pendingResponses': 0,
  'enquiries': 6,
  'rfqs': 2,
  'nextDeadline': null,
  'actionItems': items,
  'actionCount': items.length,
};

/// The tester's account on dev, 11 Dec 2026: two live enquiries nobody has answered, with no reply-by date (posted
/// 2 Nov and 1 Dec), and so two NO_REPLIES steps; nothing to review (ATTENTION 0); and a second enquiry with the
/// 2 Nov one's generated title, closed by its buyer on the day it was posted (5 Nov).
final _testerSummary = _summaryJson([
  {'kind': 'NO_REPLIES', 'rfqId': _liveCat, 'title': 'Manufacturing — i6158-cat-d', 'rfqKind': 'ENQUIRY', 'count': 0},
  {'kind': 'NO_REPLIES', 'rfqId': _liveIfm, 'title': _ifmTitle, 'rfqKind': 'ENQUIRY', 'count': 0},
]);

/// Its rows in "Recently Updated" order, as the API sends them: the closed one sits above the live one.
final _testerRows = [
  _row(
    _liveCat,
    'PUBLISHED',
    title: 'Manufacturing — i6158-cat-d',
    created: '2026-12-01T06:20:17.608Z',
    published: '2026-12-01T06:20:17.608Z',
    updated: '2026-12-02T06:30:00.000Z',
  ),
  _row(
    _closedIfm,
    'CLOSED',
    title: _ifmTitle,
    created: '2026-11-05T12:01:18.767Z',
    published: '2026-11-05T12:01:18.767Z',
    updated: '2026-11-05T12:02:00.000Z',
  ),
  _row(
    _liveIfm,
    'PUBLISHED',
    title: _ifmTitle,
    created: '2026-11-02T04:09:06.376Z',
    published: '2026-11-02T04:09:06.376Z',
    updated: '2026-11-03T04:10:00.000Z',
  ),
];

/// A buyer's account read from the API's JSON: by default the tester's (above).
class _ApiShaped extends DemoRfqRepository {
  _ApiShaped({super.now, Map<String, dynamic>? summary, List<Map<String, dynamic>>? rows})
    : _summary = summary ?? _testerSummary,
      _rows = [for (final j in rows ?? _testerRows) Requirement.fromJson(j)];

  final Map<String, dynamic> _summary;
  final List<Requirement> _rows;

  @override
  Future<RequirementsSummary> summary() async => RequirementsSummary.fromJson(_summary);

  @override
  Future<RequirementPage> mine({
    MyView view = MyView.all,
    String search = '',
    RfqKind? kind,
    MySort sort = MySort.updated,
    int page = 1,
  }) async {
    final rows = switch (view) {
      MyView.all => _rows,
      MyView.live => [
        for (final r in _rows)
          if (r.live) r,
      ],
      MyView.ended => [
        for (final r in _rows)
          if (r.status == RfqStatus.closed || r.status == RfqStatus.cancelled) r,
      ],
      _ => <Requirement>[],
    };
    return RequirementPage(rows: rows, total: rows.length, hasMore: false);
  }

  @override
  Future<Requirement> requirement(String id) async => _rows.firstWhere((r) => r.id == id);
}
