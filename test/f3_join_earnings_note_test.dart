// Join step of fix round 3 (10 Dec 2026): My Mentoring hands its Earnings tab what waits on the mentor on Mentor
// Engagements, so the tab draws the website's note above the statement (SalesPanel: "{n} sold items need your
// attention: …" with Open Engagements, while `useWorkCounts().due` is above nought). G2a built the note in the tab;
// the page passes the count and the way there. Aarav Khanna's world, where three things wait on him. Only ICR's
// local test personas.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show QuietButton;
import 'package:provider/provider.dart';

import 'helpers/mentor_side_world.dart';
import 'helpers/my_mentoring_hub.dart';

const _sentence = 'your attention: consultations to answer, sessions to close and seats to settle.';

void main() {
  useDesignClock();

  testWidgets('Earnings says how many sold items wait on the mentor, and Open Engagements opens that tab', (
    tester,
  ) async {
    designPhone(tester, height: 2400);
    final world = MentorWorld();
    final api = FakeApi({
      ...world.routes,
      'GET /mentor-services/mine/earnings': (_) => {'unsettledPaisa': 0, 'settledPaisa': 0, 'entries': <Object?>[]},
    });
    final client = api.client();
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: client,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: MyMentoringPage(
            place: const HubPlace(tab: HubTab.sales),
            repository: MentorDeskRepository(api: client),
            links: LinkRecorder().links,
            now: () => designNow,
            user: aaravSession(world),
          ),
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
    expect(openHubTabOf(tester), HubTab.sales);
    // Pooja's request, Hema's move and Bina's session request: the number on Mentor Engagements.
    expect(find.text('3 sold items need $_sentence'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('3 sold items need $_sentence')).dy,
      lessThan(tester.getTopLeft(find.text('Statement')).dy),
      reason: 'above the statement, as on the website',
    );
    await tester.tap(find.widgetWithText(QuietButton, 'Open Engagements'));
    await settle(tester);
    await settle(tester);
    expect(openHubTabOf(tester), HubTab.work);
  });
}
