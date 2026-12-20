@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/mentoring_calendar.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_item_tile.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_items.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../helpers/fonts.dart';
import '../helpers/mentoring_cast.dart';

/// The session row both sides draw, one of each state (the approved design, 04 and 05), and the calendar on the mentor
/// side (decision 8, R7), on the design's phone (411 dp wide; the calendar 914 dp tall, the rows' sheet as tall as its
/// six rows, as the design's own full-length renders are), its clock (Mon 7 Dec 2026, 10:30) and its cast, exported at
/// 2x to build/screens/ to look at, and pinned as goldens.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Future<void> export(WidgetTester tester, Finder finder, String name) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.ancestor(of: finder, matching: find.byType(RepaintBoundary)).first,
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/screens').createSync(recursive: true);
      File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  void designPhone(WidgetTester tester, {double height = 914}) {
    tester.view.physicalSize = Size(822, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets('a session row of each state (mentoring_session_items.png)', (tester) async {
    // Six rows run past one screen: the sheet is as tall as they are.
    designPhone(tester, height: 990);
    final repo = repoOf(FakeApi({}));
    final roster = repo.purchaseFrom(
      purchaseJson(
        'p-roster',
        title: '24x7 Shift Roster Review',
        buyer: Cast.hema,
        booking: bookingJson(
          at: designDay(9, 16),
          proposedAt: designDay(11, 17),
          proposedBy: 'BUYER',
          proposedNote: 'Our data hall cutover moved to Wednesday.',
        ),
      ),
    );
    final chiller = repo.purchaseFrom(
      purchaseJson(
        'p-chiller',
        status: 'ACCEPTED',
        buyer: Cast.vivek,
        request: sessionRequestJson(scheduledAt: designDay(10, 19), minutes: 45, listPricePaisa: 149900),
      ),
    );
    final energy = repo.groupFrom(
      hostedGroupJson(
        'g-energy',
        occurrences: [
          occurrenceJson('o1', seq: 1, at: designDay(5, 10), status: 'COMPLETED'),
          occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
        ],
      ),
    );
    final binaPlan = repo.planTermFrom(
      termJson(
        't-bina',
        kind: 'RECURRING',
        title: 'Monthly Mentoring Plan',
        mentorshipId: 'pair-bina',
        counterpart: Cast.bina,
      ),
    );
    final items = buildSessionItems(
      side: MentoringSide.mentor,
      sessions: [
        repo.sessionFrom(rangeSessionJson('rahul', at: designDay(7, 18), mentorshipId: 'pair-rahul')),
        repo.sessionFrom(
          rangeSessionJson(
            'bina',
            at: designDay(3, 18),
            status: 'COMPLETED',
            mentorshipId: 'pair-bina',
            counterpart: Cast.bina,
          ),
        ),
      ],
      bookings: [
        repo.rangeBookingFrom(
          rangeBookingJson(
            'b-roster',
            purchaseId: 'p-roster',
            at: designDay(9, 16),
            title: '24x7 Shift Roster Review',
            proposedAt: designDay(11, 17),
            counterpart: Cast.hema,
          ),
        ),
        repo.rangeBookingFrom(
          rangeBookingJson(
            'b-water',
            purchaseId: 'p-water',
            at: DateTime(2026, 10, 26, 10),
            title: 'Water Treatment Contract Review',
            status: 'CANCELLED',
          ),
        ),
      ],
      sources: SessionSources(purchases: [roster, chiller], terms: [binaPlan], groups: [energy]),
      from: DateTime(2026, 10),
      to: DateTime(2027, 2),
      newestFirst: false,
      now: designNow,
    );
    SessionItem item(String id) => items.firstWhere((i) => i.id == id);
    final message = QuietButton(label: 'Message', icon: LucideIcons.messageSquare, onPressed: () {});
    final today = item('session-rahul');
    final tiles = [
      SessionItemTile(
        item: today,
        now: designNow,
        buttons: [sessionJoinButton(today, designNow)!, message],
        menu: [
          SessionItemMenu('Move Session', () {}),
          SessionItemMenu('Cancel Session', () {}, danger: true),
          SessionItemMenu('Open Mentorship', () {}),
        ],
      ),
      SessionItemTile(
        item: item('call-b-roster'),
        now: designNow,
        buttons: [
          SolidButton(label: 'Review the Move', onPressed: () {}),
          message,
        ],
        menu: [SessionItemMenu('Cancel Session', () {}, danger: true)],
      ),
      SessionItemTile(
        item: item('held-p-chiller'),
        now: designNow,
        buttons: [message],
        menu: [SessionItemMenu('Withdraw the Time', () {}, danger: true)],
      ),
      SessionItemTile(
        item: item('group-g-energy-2'),
        now: designNow,
        buttons: [QuietButton(label: 'Open Session', onPressed: () {})],
      ),
      SessionItemTile(
        item: item('session-bina'),
        now: designNow,
        buttons: [
          QuietButton(label: 'Add Notes', icon: LucideIcons.notebookPen, onPressed: () {}),
          message,
        ],
      ),
      SessionItemTile(item: item('call-b-water'), now: designNow, buttons: [message]),
    ];
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: Scaffold(
          backgroundColor: Colors.white,
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), children: tiles),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final shot = find.byType(Scaffold).first;
    await export(tester, shot, 'mentoring_session_items');
    await expectLater(shot, matchesGoldenFile('goldens/mentoring_session_items.png'));
  });

  testWidgets('the calendar on the mentor side, today\'s entries (mentoring_calendar.png)', (tester) async {
    designPhone(tester);
    final api = FakeApi({
      'GET /mentorship/sessions': (_) => [
        rangeSessionJson('s-rahul', at: designDay(7, 18), mentorshipId: 'pair-rahul'),
        rangeSessionJson('s-bina', at: designDay(15, 18), mentorshipId: 'pair-bina', counterpart: Cast.bina),
        rangeSessionJson('s-vivek', at: designDay(17, 18, 30), mentorshipId: 'pair-vivek', counterpart: Cast.vivek),
        rangeSessionJson('s-held', at: designDay(3, 18), status: 'COMPLETED', counterpart: Cast.bina),
        // The member's own mentor's session: the mentee side, not marked while Mentor is chosen.
        rangeSessionJson('s-chetan', at: designDay(7, 19, 30), side: 'MENTEE', counterpart: Cast.chetan),
      ],
      'GET /mentor-services/bookings/range': (_) => [
        rangeBookingJson(
          'b-roster',
          purchaseId: 'p-roster',
          at: designDay(9, 16),
          title: '24x7 Shift Roster Review',
          counterpart: Cast.hema,
        ),
        rangeBookingJson(
          'b-cooling',
          purchaseId: 'p-cooling',
          at: designDay(7, 21),
          title: 'Data Hall Cooling Review',
          counterpart: Cast.hema,
        ),
      ],
      'GET /mentorship/group-sessions': (o) => o.queryParameters['mine'] == true
          ? pageOf([
              hostedGroupJson(
                'g-energy',
                occurrences: [
                  occurrenceJson('o1', seq: 1, at: designDay(5, 10), status: 'COMPLETED'),
                  occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
                ],
              ),
            ])
          : pageOf(const []),
      'GET /mentor-plans/subscriptions/sold': (_) => const <Object>[],
      'GET /mentor-plans/subscriptions/mine': (_) => const <Object>[],
    });
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: MentoringCalendarScreen(
          side: MentoringSide.mentor,
          repository: repoOf(api),
          links: LinkRecorder().links,
          now: () => designNow,
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
    final shot = find.byType(MentoringCalendarScreen);
    await export(tester, shot, 'mentoring_calendar');
    await expectLater(shot, matchesGoldenFile('goldens/mentoring_calendar.png'));
  });
}
