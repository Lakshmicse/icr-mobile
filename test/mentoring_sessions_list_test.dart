import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_item_tile.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_items.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sessions_feed.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sessions_list.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/side_rows.dart' show revealOnce;
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';

import 'helpers/mentoring_cast.dart';

/// The Upcoming and Past body both sides share (contract §2.5): Upcoming's groups, Past's two views and the month's
/// arrows, the empty and failed words, what follows the sessions, paging near the end and the pull.
void main() {
  useDesignClock();

  Future<SessionsFeed> pumpList(
    WidgetTester tester,
    FakeApi api, {
    required bool past,
    MentoringSide side = MentoringSide.mentor,
    List<Widget> after = const [],
    VoidCallback? onNearEnd,
    Future<void> Function()? onRefresh,
    String? emptyAction,
    VoidCallback? onEmptyAction,
  }) async {
    phone(tester, height: 1828);
    final feed = SessionsFeed(repoOf(api), side: side);
    addTearDown(feed.dispose);
    await pumpApp(
      tester,
      Scaffold(
        body: SessionsList(
          feed: feed,
          past: past,
          sources: const SessionSources(),
          itemBuilder: (context, item) => SessionItemTile(item: item, now: designNow),
          after: after,
          onNearEnd: onNearEnd,
          onRefresh: onRefresh,
          emptyAction: emptyAction,
          onEmptyAction: onEmptyAction,
        ),
      ),
    );
    await settle(tester);
    return feed;
  }

  FakeApi feeds({List<Object?> sessions = const [], List<Object?> bookings = const []}) =>
      FakeApi({'GET /mentorship/sessions': (_) => sessions, 'GET /mentor-services/bookings/range': (_) => bookings});

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  // T3-7 (fix round 5, 11 Dec 2026): each group's heading carries its count, as the website's board does ("LATER 1").
  testWidgets('Upcoming groups its rows under Today, Next 7 Days and Later, each counted, oldest first', (
    tester,
  ) async {
    await pumpList(
      tester,
      feeds(
        sessions: [
          rangeSessionJson('later', at: designDay(15, 18), counterpart: Cast.bina),
          rangeSessionJson('today', at: designDay(7, 18)),
          rangeSessionJson('mon', at: designDay(14, 9), counterpart: Cast.vivek),
        ],
        bookings: [rangeBookingJson('wed', purchaseId: 'p1', at: designDay(9, 16), counterpart: Cast.hema)],
      ),
      past: false,
    );
    final labels = ['TODAY · 1', 'NEXT 7 DAYS · 2', 'LATER · 1'];
    for (final l in labels) {
      expect(find.text(l), findsOneWidget);
    }
    final rows = [
      'session-item-session-today',
      'session-item-call-wed',
      'session-item-session-mon',
      'session-item-session-later',
    ];
    final ys = [for (final k in rows) top(tester, find.byKey(ValueKey(k)))];
    expect(ys, orderedEquals([...ys]..sort()));
    expect(top(tester, find.text('TODAY · 1')), lessThan(ys[0]));
    expect(top(tester, find.text('NEXT 7 DAYS · 2')), allOf(greaterThan(ys[0]), lessThan(ys[1])));
    expect(top(tester, find.text('LATER · 1')), allOf(greaterThan(ys[2]), lessThan(ys[3])));
  });

  testWidgets('a group with no rows draws no label', (tester) async {
    await pumpList(tester, feeds(sessions: [rangeSessionJson('later', at: designDay(20, 18))]), past: false);
    expect(find.text('LATER · 1'), findsOneWidget);
    // By prefix, so a heading with any count would be caught.
    expect(find.textContaining('TODAY'), findsNothing);
    expect(find.textContaining('NEXT 7 DAYS'), findsNothing);
  });

  testWidgets('Past opens on Past 60 Days; By Month shows the month, whose › is off on this month', (tester) async {
    final semantics = tester.ensureSemantics();
    final api = feeds(
      sessions: [rangeSessionJson('dec3', at: designDay(3, 18), status: 'COMPLETED')],
    );
    final feed = await pumpList(tester, api, past: true);
    ChoiceChip chip(String label) => tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label));
    expect(chip('Past 60 Days').selected, isTrue);
    expect(chip('By Month').selected, isFalse);
    expect(find.text('December 2026'), findsNothing);
    expect(find.byKey(const ValueKey('session-item-session-dec3')), findsOneWidget);

    await tester.tap(find.text('By Month'));
    await settle(tester);
    expect(chip('By Month').selected, isTrue);
    expect(feed.pastView, PastView.byMonth);
    expect(find.text('December 2026'), findsOneWidget);
    expect(
      tester.getSemantics(find.byKey(const ValueKey('month-previous'))),
      isSemantics(tooltip: 'Previous Month', isButton: true, isEnabled: true),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('month-next'))),
      isSemantics(tooltip: 'Next Month', isButton: true, isEnabled: false),
    );
    expect(tester.widget<IconButton>(find.byKey(const ValueKey('month-next'))).onPressed, isNull);
    expect(api.queryOf('GET /mentorship/sessions'), {'from': iso(DateTime(2026, 12)), 'to': iso(designNow)});

    await tester.tap(find.byKey(const ValueKey('month-previous')));
    await settle(tester);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('No sessions in November 2026.'), findsOneWidget);
    expect(tester.widget<IconButton>(find.byKey(const ValueKey('month-next'))).onPressed, isNotNull);
    expect(api.queryOf('GET /mentorship/sessions'), {'from': iso(DateTime(2026, 11)), 'to': iso(DateTime(2026, 12))});

    await tester.tap(find.text('Past 60 Days'));
    await settle(tester);
    expect(find.text('November 2026'), findsNothing);
    expect(chip('Past 60 Days').selected, isTrue);
    semantics.dispose();
  });

  testWidgets('the empty words of each list, and Upcoming\'s own action under them', (tester) async {
    var found = 0;
    await pumpList(tester, feeds(), past: false, emptyAction: 'Find a Mentor', onEmptyAction: () => found++);
    expect(find.text('No Upcoming Sessions'), findsOneWidget);
    expect(find.text('No sessions booked in the next 60 days.'), findsOneWidget);
    await tester.tap(find.text('Find a Mentor'));
    expect(found, 1);
  });

  testWidgets('an empty Past says how to look further back', (tester) async {
    await pumpList(tester, feeds(), past: true);
    expect(find.text('No Past Sessions'), findsOneWidget);
    expect(find.text('No sessions in the last 60 days. Select a month to look further back.'), findsOneWidget);
  });

  testWidgets('a failed read says so with Try Again, which reads again', (tester) async {
    var fail = true;
    final api = FakeApi({
      'GET /mentorship/sessions': (_) => fail ? refuse('The sessions could not be read.', status: 500) : <Object>[],
      'GET /mentor-services/bookings/range': (_) => <Object>[],
    });
    await pumpList(tester, api, past: false);
    expect(find.text('Unable to Load Sessions'), findsOneWidget);
    expect(find.text('The sessions could not be read.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try Again'));
    await settle(tester);
    expect(find.text('No Upcoming Sessions'), findsOneWidget);
  });

  testWidgets('a failed Past keeps its toggle and says so in place', (tester) async {
    final api = FakeApi({
      'GET /mentorship/sessions': (_) => refuse('The sessions could not be read.', status: 500),
      'GET /mentor-services/bookings/range': (_) => <Object>[],
    });
    await pumpList(tester, api, past: true);
    expect(find.text('Past 60 Days'), findsOneWidget);
    expect(find.text('Unable to Load Sessions'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);
  });

  testWidgets('what follows the sessions is drawn after them', (tester) async {
    await pumpList(
      tester,
      feeds(
        sessions: [rangeSessionJson('dec3', at: designDay(3, 18), status: 'COMPLETED')],
      ),
      past: true,
      after: const [Text('Past Engagements')],
    );
    expect(find.text('Past Engagements'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Past Engagements')).dy,
      greaterThan(tester.getTopLeft(find.byKey(const ValueKey('session-item-session-dec3'))).dy),
    );
  });

  testWidgets('a list too short to scroll says it is near its end once', (tester) async {
    var near = 0;
    await pumpList(
      tester,
      feeds(sessions: [rangeSessionJson('one', at: designDay(9, 9))]),
      past: false,
      onNearEnd: () => near++,
    );
    await tester.pump();
    expect(near, 1);
  });

  testWidgets('a long list says it is near its end as it comes within 400 dp of it', (tester) async {
    var near = 0;
    await pumpList(
      tester,
      feeds(
        sessions: [for (var d = 0; d < 30; d++) rangeSessionJson('s$d', at: designDay(8, 9).add(Duration(days: d)))],
      ),
      past: false,
      onNearEnd: () => near++,
    );
    expect(near, 0);
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(near, 0);
    await tester.drag(find.byType(ListView).first, const Offset(0, -6000));
    await tester.pumpAndSettle();
    expect(near, greaterThan(0));
  });

  testWidgets('a pull reads the feed again and runs the screen\'s own refresh', (tester) async {
    var refreshed = 0;
    final api = feeds(sessions: [rangeSessionJson('one', at: designDay(9, 9))]);
    await pumpList(
      tester,
      api,
      past: false,
      onRefresh: () async {
        refreshed++;
      },
    );
    final before = api.count('GET /mentorship/sessions');
    await tester.fling(find.byType(ListView).first, const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(api.count('GET /mentorship/sessions'), before + 1);
    expect(refreshed, 1);
  });

  testWidgets('a row a notice named, far down the period, is built and brought into view', (tester) async {
    phone(tester, height: 1828);
    final focus = GlobalKey();
    final feed = SessionsFeed(
      repoOf(
        feeds(
          sessions: [for (var d = 0; d < 30; d++) rangeSessionJson('s$d', at: designDay(8, 9).add(Duration(days: d)))],
        ),
      ),
      side: MentoringSide.mentor,
    );
    addTearDown(feed.dispose);
    await pumpApp(
      tester,
      Scaffold(
        body: SessionsList(
          feed: feed,
          past: false,
          sources: const SessionSources(),
          itemBuilder: (context, item) {
            final tile = SessionItemTile(item: item, now: designNow, focused: item.id == 'session-s24');
            return item.id == 'session-s24' ? KeyedSubtree(key: focus, child: tile) : tile;
          },
        ),
      ),
    );
    await settle(tester);
    expect(find.byKey(const ValueKey('session-item-session-s24'), skipOffstage: false), findsOneWidget);
    revealOnce(focus);
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(find.byKey(const ValueKey('session-item-session-s24'))).dy;
    expect(top, inInclusiveRange(0, 914 * 0.25));
  });
}
