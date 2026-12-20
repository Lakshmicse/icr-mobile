// Join step of fix round 3 (10 Dec 2026): Aarav Khanna's mentor world answers the dashboard as the API does. The API
// lists what keeps a profile from 100% and sends an empty list only at 100 (`missing`); the world sent 85% with
// nothing missing, which the Overview now treats as done (owner, 14 Nov 2026: a card with nothing left to do goes), so
// page tests drew no Profile Completeness at all. Only ICR's local test personas.
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:provider/provider.dart';

import 'helpers/mentor_side_world.dart';
import 'helpers/my_mentoring_hub.dart';

void main() {
  useDesignClock();

  test('the world\'s dashboard below 100% names what is missing, as the API answers', () {
    final dashboard =
        MentorWorld().routes['GET /mentorship/mentors/me/dashboard']!(
              RequestOptions(path: '/mentorship/mentors/me/dashboard'),
            )
            as Map<String, Object?>;
    final completeness = dashboard['completeness']! as Map<String, Object?>;
    expect(completeness['score'], lessThan(100));
    expect(completeness['missing'], isNotEmpty);
  });

  testWidgets('Aarav\'s Overview draws Profile Completeness with what is missing', (tester) async {
    designPhone(tester, height: 9000);
    final world = MentorWorld();
    final client = FakeApi(world.routes).client();
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: client,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: MyMentoringPage(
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
    expect(openHubTabOf(tester), HubTab.active);
    expect(find.text('Profile Completeness'), findsOneWidget);
    expect(find.byKey(const ValueKey('completeness')), findsOneWidget);
    expect(find.textContaining('List your certifications'), findsOneWidget);
  });
}
