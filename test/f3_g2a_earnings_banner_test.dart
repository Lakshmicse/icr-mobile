import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentor_desk/desk_people_tabs.dart' show DeskEarningsTab;
import 'package:icr_mobile/features/mentor_desk/mentor_desk_controller.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';

import 'helpers/fonts.dart';
import 'mentoring_fakes.dart';

final _now = DateTime(2026, 10, 26, 10);

/// The Earnings tab alone, over an API that holds no ledger line yet, with what waits on the mentor on Mentor
/// Engagements ([needsYou]) and the way there ([onOpen]), as My Mentoring hands them over.
Future<FakeApi> _pumpEarnings(WidgetTester tester, {int needsYou = 0, VoidCallback? onOpen}) async {
  phone(tester, height: 3000);
  final api = FakeApi({
    'GET /mentor-services/mine/earnings': (_) => {'unsettledPaisa': 0, 'settledPaisa': 0, 'entries': <Object?>[]},
  });
  final desk = MentorDeskController(MentorDeskRepository(api: api.client()));
  addTearDown(desk.dispose);
  await pumpApp(
    tester,
    Scaffold(
      key: UniqueKey(),
      body: ListenableBuilder(
        listenable: desk,
        builder: (_, _) => DeskEarningsTab(controller: desk, needsYou: needsYou, onOpenEngagements: onOpen),
      ),
    ),
  );
  desk.ensureTab(DeskTab.earnings);
  await settle(tester);
  return api;
}

const _sentence = 'your attention: consultations to answer, sessions to close and seats to settle.';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => mentoringNow = () => _now);
  tearDown(() => mentoringNow = DateTime.now);

  group('G2a-banner: what waits on the mentor, above the statement (the website\'s SalesPanel note)', () {
    testWidgets('says how many sold items need the mentor, and Open Engagements opens Mentor Engagements', (
      tester,
    ) async {
      var opened = 0;
      await _pumpEarnings(tester, needsYou: 2, onOpen: () => opened++);
      expect(find.text('2 sold items need $_sentence'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('2 sold items need $_sentence')).dy,
        lessThan(tester.getTopLeft(find.text('Statement')).dy),
        reason: 'above the statement, as on the website',
      );
      await tester.tap(find.widgetWithText(QuietButton, 'Open Engagements'));
      await tester.pump();
      expect(opened, 1);
    });

    testWidgets('one item reads in the singular', (tester) async {
      await _pumpEarnings(tester, needsYou: 1, onOpen: () {});
      expect(find.text('1 sold item needs $_sentence'), findsOneWidget);
    });

    testWidgets('with nothing waiting, or nowhere to open it, there is no note', (tester) async {
      await _pumpEarnings(tester, needsYou: 0, onOpen: () {});
      expect(find.textContaining(_sentence), findsNothing);
      expect(find.text('Open Engagements'), findsNothing);
      await _pumpEarnings(tester, needsYou: 3);
      expect(find.textContaining(_sentence), findsNothing);
      expect(find.text('Open Engagements'), findsNothing);
    });
  });
}
