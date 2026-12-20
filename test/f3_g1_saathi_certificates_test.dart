import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart' show inAppSiteRoute;
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/core/util/links.dart' show SiteRoutes;
import 'package:icr_mobile/features/assistant/assistant_controller.dart';
import 'package:icr_mobile/features/assistant/assistant_models.dart';
import 'package:icr_mobile/features/assistant/assistant_repository.dart';
import 'package:icr_mobile/features/assistant/assistant_screen.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';

/// Saathi's answers about CPD and certificates link to the mentoring certificates page, `/mentorship/certificates`
/// (the website's `cpd` and `share-certificate` topics). The app has the page (My Mentoring's ⋯ > Certificates), so the
/// address opens it and Saathi keeps the link (LB-5, 10 Dec 2026); it used to drop it, as it drops a link the app has
/// no screen for. Only ICR's local test personas.
void main() {
  const viewer = FeedAuthor(id: 'u-pooja', name: 'Pooja Professional');
  tearDown(() => SiteRoutes.resolver = null);

  test('the address has a screen in the app', () {
    SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: viewer);
    expect(SiteRoutes.hasScreen(AppConfig.sitePage('/mentorship/certificates')), isTrue);
  });

  testWidgets('a CPD answer keeps both its links: CPD Record and Certificates', (tester) async {
    SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: viewer);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: AssistantScreen(
          controller: AssistantController(_CpdReply(), clock: () => DateTime(2026, 12, 10, 10, 30)),
          context: const AssistantContext(path: '/mentorship', signedIn: true, hasCompany: true),
          onOpenPage: (_, href) => opened.add(href),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('assistant-input')), 'Where are my mentorship certificates?');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('assistant-send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('action-/mentorship/cpd')), findsOneWidget);
    expect(find.byKey(const ValueKey('action-/mentorship/certificates')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('action-/mentorship/certificates')));
    expect(opened, ['/mentorship/certificates']);
  });
}

/// What the API sends for the `cpd` topic: the answer, then its two links.
class _CpdReply implements AssistantRepository {
  @override
  Stream<AssistantEvent> ask(List<AssistantMessage> history, AssistantContext context) async* {
    yield const AssistantDelta(
      'Mentorship sessions add CPD hours to your CPD record, and your mentorship certificates are kept together to '
      'download or share.',
    );
    yield const AssistantActions([
      QuickAction(label: 'CPD record', href: '/mentorship/cpd'),
      QuickAction(label: 'Certificates', href: '/mentorship/certificates'),
    ]);
  }
}
