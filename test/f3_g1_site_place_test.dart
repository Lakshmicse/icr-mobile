import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/screen_trail.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show SegmentTabs;
import 'package:provider/provider.dart';

import 'helpers/mentor_side_world.dart';
import 'helpers/my_mentoring_hub.dart';

/// My Mentoring tells the app which of its tabs is open (LB-4, 10 Dec 2026), so that when Android ends the app in the
/// background it comes back on the tab the member left (owner, 14 Nov 2026; `ScreenTrail`). The address is the
/// website's: `?tab=` and the side's `?sub=` (its kept view words), never a record a link named. Aarav Khanna's world,
/// on both sides of mentoring. Only ICR's local test personas.
void main() {
  useDesignClock();

  late MentorWorld world;
  late ApiClient client;

  /// The app's navigator with the trail watching it, and a tab under everything (the trail skips the first screen).
  Future<BuildContext> pumpHost(WidgetTester tester) async {
    designPhone(tester, height: 2400);
    world = MentorWorld();
    client = FakeApi(world.routes).client();
    late BuildContext host;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: client,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          navigatorObservers: [ScreenTrail.instance],
          home: Builder(
            builder: (context) {
              host = context;
              return const Scaffold(body: Text('a tab'));
            },
          ),
        ),
      ),
    );
    return host;
  }

  MyMentoringPage page(HubPlace place) => MyMentoringPage(
    place: place,
    repository: MentorDeskRepository(api: client),
    links: LinkRecorder().links,
    now: () => designNow,
    user: aaravSession(world),
  );

  Future<void> settleAll(WidgetTester tester) async {
    await settle(tester);
    await settle(tester);
    await tester.pump();
  }

  /// Opens the page as a link does (`SiteRoutes.inApp`: the opening's address, then the push).
  Future<void> openFor(WidgetTester tester, BuildContext host, String path, HubPlace place) async {
    unawaited(
      ScreenTrail.instance.opening(
        path,
        () => Navigator.of(host).push(MaterialPageRoute<void>(builder: (_) => page(place))),
      ),
    );
    await settleAll(tester);
  }

  Future<void> chooseSub(WidgetTester tester, String label) async {
    final pill = find.descendant(of: find.byType(SegmentTabs), matching: find.textContaining(label));
    await tester.ensureVisible(pill);
    await tester.pumpAndSettle();
    await tester.tap(pill);
    await settleAll(tester);
  }

  testWidgets('the tab chosen is the address: Calendar, then Overview', (tester) async {
    final host = await pumpHost(tester);
    await openFor(tester, host, '/mentorship/my', const HubPlace());
    expect(ScreenTrail.instance.place, '/mentorship/my');
    await openHubTab(tester, HubTab.calendar);
    await tester.pump();
    expect(ScreenTrail.instance.place, '/mentorship/my?tab=calendar');
    expect(
      mentoringPlaceOf(Uri.parse(ScreenTrail.instance.place!).queryParameters),
      const HubPlace(tab: HubTab.calendar),
    );
    await openHubTab(tester, HubTab.active);
    await tester.pump();
    expect(ScreenTrail.instance.place, '/mentorship/my');
  });

  testWidgets('Mentor Engagements keeps the sub-tab chosen: Upcoming, then Requests', (tester) async {
    final host = await pumpHost(tester);
    await openFor(tester, host, '/mentorship/my', const HubPlace());
    await openHubTab(tester, HubTab.work);
    await chooseSub(tester, 'Upcoming');
    expect(ScreenTrail.instance.place, '/mentorship/my?tab=work&sub=upcoming');
    await chooseSub(tester, 'Requests');
    expect(ScreenTrail.instance.place, '/mentorship/my?tab=work&sub=requests');
  });

  testWidgets('Mentoring Sessions keeps the sub-tab chosen', (tester) async {
    final host = await pumpHost(tester);
    await openFor(tester, host, '/mentorship/my', const HubPlace());
    await openHubTab(tester, HubTab.purchases);
    await chooseSub(tester, 'Past');
    expect(ScreenTrail.instance.place, '/mentorship/my?tab=purchases&sub=past');
  });

  testWidgets('a record a link named is not kept, as the website keeps only its view words', (tester) async {
    final host = await pumpHost(tester);
    const link = '/mentorship/my?tab=work&focus=pair-rahul';
    await openFor(tester, host, link, mentoringPlaceOf(Uri.parse(link).queryParameters) as HubPlace);
    final place = ScreenTrail.instance.place!;
    expect(place, startsWith('/mentorship/my?tab=work'));
    expect(Uri.parse(place).queryParameters.keys, isNot(contains('focus')));
  });

  testWidgets('pushed with no address (a notice, the app search), it still says where it is', (tester) async {
    final host = await pumpHost(tester);
    unawaited(
      Navigator.of(host).push(
        MaterialPageRoute<void>(
          builder: (_) => const SitePlace(
            path: '/notifications',
            child: Scaffold(body: Text('notifications')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final notices = tester.element(find.text('notifications'));
    unawaited(
      Navigator.of(notices).push(MaterialPageRoute<void>(builder: (_) => page(const HubPlace(tab: HubTab.calendar)))),
    );
    await settleAll(tester);
    expect(ScreenTrail.instance.place, '/mentorship/my?tab=calendar', reason: 'the page on top, not Notifications');
  });
}
