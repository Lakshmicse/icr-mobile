import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/more_pages.dart';
import 'package:provider/provider.dart';

import 'helpers/mentee_side_world.dart';
import 'helpers/mentor_side_world.dart' show designPhone;
import 'helpers/my_mentoring_hub.dart';
import 'mentoring_fakes.dart' show concernJson;

/// The first frames of a list read when it is first shown (LB-7, 10 Dec 2026): a member with saved mentors,
/// certificates or reports never sees the note that says they have none while the read is on its way. The website shows
/// a spinner first (`SavedMentorsPanel`'s `isLoading && rows.length === 0`). The read starts after the first frame (the
/// page's `_ensureShown`, the stand-alone pages' `_MorePage`), so a read not started yet is a read to wait for. Pooja
/// Professional's world. Only ICR's local test personas.
void main() {
  useDesignClock();

  const noSaved = 'No Saved Mentors Yet';
  final hema = Cast.hema.firstName;

  Future<void> pumpPage(WidgetTester tester, FakeApi api, HubPlace place, {bool settled = true}) async {
    designPhone(tester, height: 2400);
    final client = api.client();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: client,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: MyMentoringPage(
            place: place,
            repository: MentorDeskRepository(api: client),
            links: LinkRecorder().links,
            now: () => designNow,
            user: poojaSession,
          ),
        ),
      ),
    );
    if (settled) {
      await settle(tester);
      await settle(tester);
    }
  }

  /// Whether [note] is drawn in this frame and in each of the next few, then everything settled.
  Future<List<bool>> framesShowing(WidgetTester tester, String note) async {
    final seen = <bool>[find.text(note).evaluate().isNotEmpty];
    for (var i = 0; i < 3; i++) {
      await tester.pump();
      seen.add(find.text(note).evaluate().isNotEmpty);
    }
    await settle(tester);
    await settle(tester);
    return seen;
  }

  group('Saved Mentors', () {
    testWidgets('a link that names it: a spinner first, never "$noSaved"', (tester) async {
      await pumpPage(tester, MenteeSideWorld().api(), const HubPlace(tab: HubTab.saved), settled: false);
      final seen = await framesShowing(tester, noSaved);
      expect(seen, everyElement(isFalse), reason: 'frame by frame');
      expect(find.textContaining(hema), findsWidgets, reason: 'then the list');
    });

    testWidgets('chosen from the Calendar, before anything read it: a spinner first', (tester) async {
      await pumpPage(tester, MenteeSideWorld().api(), const HubPlace(tab: HubTab.calendar));
      final target = hubTabFinder(HubTab.saved);
      await tester.dragUntilVisible(target, hubRow, const Offset(-120, 0));
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pump();
      final seen = await framesShowing(tester, noSaved);
      expect(seen, everyElement(isFalse), reason: 'frame by frame');
      expect(find.textContaining(hema), findsWidgets, reason: 'then the list');
    });
  });

  group('the pages a link or a notice opens on their own', () {
    Future<void> open(WidgetTester tester, FakeApi api, Future<void> Function(BuildContext context) opener) async {
      designPhone(tester, height: 2400);
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api.client(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(onPressed: () => opener(context), child: const Text('Open')),
              ),
            ),
          ),
        ),
      );
      // Tapped only: the page's first frame is the next one drawn.
      await tester.tap(find.text('Open'));
    }

    testWidgets('Certificates (`/mentorship/certificates`, a certificate notice): a spinner first', (tester) async {
      final api = MenteeSideWorld().api();
      await open(tester, api, (context) => openCertificatesPage(context, links: LinkRecorder().links));
      final seen = await framesShowing(tester, 'No Certificates Available Yet');
      expect(seen, everyElement(isFalse), reason: 'frame by frame');
      expect(find.text('Mentoring Certificate'), findsOneWidget, reason: 'then the list');
    });

    testWidgets('Reports: a spinner first', (tester) async {
      final world = MenteeSideWorld()..concerns = [concernJson()];
      await open(tester, world.api(), (context) => openReportsPage(context, links: LinkRecorder().links));
      final seen = await framesShowing(tester, 'No Reports');
      expect(seen, everyElement(isFalse), reason: 'frame by frame');
      expect(find.text('The mentor has not replied for three weeks.'), findsOneWidget, reason: 'then the list');
    });
  });
}
