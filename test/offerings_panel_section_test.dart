// Offerings opened on the section a link names (owner, 10 Dec 2026, My Mentoring's tab): the website's
// `?tab=mentoring` and `?tab=plans` land on their section, and the app's `?section=groups|resources` on that tab of
// the panel. Only invented facility-management content.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentor_desk/offerings/offerings_panel.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show SegmentTabs;

import 'helpers/fonts.dart';
import 'mentor_offerings_fakes.dart';
import 'mentoring_fakes.dart';

/// A storefront long enough that Ongoing Plans starts below the fold of a phone.
OfferingsWorld _longWorld() => OfferingsWorld(
  services: [
    for (var i = 1; i <= 8; i++) serviceJson('svc-$i', title: 'Site walk-through $i', price: 99900, duration: 45),
  ],
);

/// The panel on a phone [height] logical pixels tall, told [section] (asked for the [focusRequest]th time).
Widget _panel(OfferingsWorld world, FakeApi api, {String? section, int focusRequest = 0}) => Scaffold(
  body: OfferingsPanel(api: api.client(), links: LinkRecorder().links, section: section, focusRequest: focusRequest),
);

int _openTab(WidgetTester tester) =>
    tester.widget<SegmentTabs>(find.byKey(const ValueKey('offerings-tabs'), skipOffstage: false)).selected;

/// Where Ongoing Plans' count sits on the screen; null while the list has not built it (far below the fold, or on
/// another tab of the panel).
double? _plansTop(WidgetTester tester) {
  final count = find.byKey(const ValueKey('add-plan-count'), skipOffstage: false);
  return count.evaluate().isEmpty ? null : tester.getTopLeft(count).dy;
}

/// Ongoing Plans is below the fold of the 700-pixel phone.
void _expectPlansBelow(WidgetTester tester, String why) =>
    expect(_plansTop(tester) ?? double.infinity, greaterThan(700), reason: why);

/// Ongoing Plans brought into view on the 1:1 tab: its heading at the top of the screen, or the list scrolled to its
/// end to come as near as it goes (a short storefront cannot lift its last section higher).
void _expectPlansShown(WidgetTester tester) {
  final top = _plansTop(tester);
  expect(top, isNotNull, reason: 'Ongoing Plans is drawn, so the 1:1 tab is open');
  expect(top!, inInclusiveRange(0, 640), reason: 'on the screen');
  final list = tester
      .state<ScrollableState>(find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first)
      .position;
  expect(top < 60 || list.pixels == list.maxScrollExtent, isTrue, reason: 'at the top, or as near as the list goes');
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => mentoringNow = () => offeringsNow);
  tearDown(() => mentoringNow = DateTime.now);

  testWidgets('groups opens Group Mentoring, resources Resources, mentoring and none the 1:1 tab at its top', (
    tester,
  ) async {
    phone(tester, height: 1400);
    for (final (section, tab) in [('groups', 1), ('group', 1), ('resources', 2), ('mentoring', 0), (null, 0)]) {
      final world = OfferingsWorld();
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, _panel(world, world.api(), section: section));
      expect(_openTab(tester), tab, reason: '$section');
    }
  });

  testWidgets('plans opens the 1:1 tab scrolled to Ongoing Plans, once the plans have answered', (tester) async {
    phone(tester, height: 1400);
    final world = _longWorld();
    await pumpApp(tester, _panel(world, world.api()));
    _expectPlansBelow(tester, 'without the section, Ongoing Plans is below the fold');

    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, _panel(world, world.api(), section: 'plans'));
    _expectPlansShown(tester);
  });

  testWidgets('a section named while the panel is open opens it there, keeping the panel and what it read', (
    tester,
  ) async {
    phone(tester, height: 1400);
    final world = _longWorld();
    final api = world.api();
    await pumpApp(tester, _panel(world, api));
    final kept = tester.state(find.byType(OfferingsPanel));
    final reads = api.requests.length;

    await pumpApp(tester, _panel(world, api, section: 'groups'));
    expect(_openTab(tester), 1);
    expect(tester.state(find.byType(OfferingsPanel)), same(kept));

    await pumpApp(tester, _panel(world, api, section: 'plans'));
    _expectPlansShown(tester);

    // Scrolled away and asked again for the same section: it scrolls there again.
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    _expectPlansBelow(tester, 'scrolled back to the top');
    await pumpApp(tester, _panel(world, api, section: 'plans', focusRequest: 1));
    _expectPlansShown(tester);
    expect(tester.state(find.byType(OfferingsPanel)), same(kept));
    expect(api.requests.length, reads, reason: 'nothing was read again');
  });
}
