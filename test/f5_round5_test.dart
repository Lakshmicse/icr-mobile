// Fix round 5 (11 Dec 2026), the final review of My Mentoring's build 3: focus and expertise areas stored as keys
// read as words (T3-2), "Mentee since" reads its month and its year on one clock (T3-4), and the calendar's span joins
// its two times with an en dash (T3-16). Only ICR's test personas and invented facility content.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_format.dart' show keyWords, spanLabel;
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/mentee_side_world.dart';
import 'helpers/mentor_settings_world.dart';
import 'helpers/mentor_side_world.dart';
import 'helpers/overview_world.dart';

/// An instant whose year on this machine's clock is not its year in UTC: late on 31 Dec UTC east of Greenwich (in
/// India, 21:15 UTC on 31 Dec 2025 is 2:45 AM on 1 Jan 2026), early on 1 Jan UTC west of it. Null on a clock set to
/// UTC, where no instant is.
DateTime? _yearEdge() {
  final offset = DateTime(2026).timeZoneOffset;
  if (offset == Duration.zero) return null;
  final midnight = DateTime.utc(2026);
  return offset > Duration.zero ? midnight.subtract(offset ~/ 2) : midnight.add(-offset ~/ 2);
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Finder inRow(String key, String text) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));

  /// My Mentoring on the member's Mentoring Sessions tab, signed in as Pooja, on [tab].
  Future<void> pumpMenteeSide(WidgetTester tester, MenteeSideWorld w, MenteeTab tab) async {
    final api = w.api();
    tester.view.physicalSize = const Size(822, 6000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: api.client(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: menteeSessionsPage(api, LinkRecorder(), tab: tab),
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
  }

  // An older profile stores its areas as slugs ("facility-management"); the chips word them (Title Case on chips). An
  // area a member typed, with its spaces or its capitals, stays as they typed it (F5R-1: the website's chips print the
  // stored text, and its header's `humanizeKey` words lowercase slugs only). The page's header card showed the areas
  // too until the owner took its lines out (15 Dec 2026).
  group('T3-2: focus and expertise areas stored as keys read as words', () {
    const areas = ['facility-management', 'Mid-size portfolios', 'ISO-41001'];

    test('F5R-1: only a stored key is worded; an area typed with capitals and a hyphen keeps them', () {
      expect(keyWords('ISO-41001'), 'ISO-41001');
      expect(keyWords('Co-working'), 'Co-working');
      expect(keyWords('COVID-19'), 'COVID-19');
      expect(keyWords('ESG-reporting'), 'ESG-reporting');
      // The two kinds of stored key still read as words: a lowercase slug, and an enum word.
      expect(keyWords('facility-management'), 'Facility Management');
      expect(keyWords('soft_services'), 'Soft Services');
      expect(keyWords('MID_CAREER'), 'Mid Career');
    });

    testWidgets('Mentoring Sessions > Requests, My Requests to Mentors: a request\'s areas', (tester) async {
      final w = MenteeSideWorld()
        ..sent = [
          sentRequestJson(
            'req-slug',
            mentor: Cast.aarav,
            message: 'I want to run a soft services review for a mid-size portfolio on my own.',
            focusAreas: areas,
            createdAt: designDay(5, 9),
            expiresAt: designDay(26, 10),
          ),
        ];
      await pumpMenteeSide(tester, w, MenteeTab.requests);
      expect(inRow('request-req-slug', 'Facility Management'), findsOneWidget);
      expect(inRow('request-req-slug', 'Mid-size portfolios'), findsOneWidget);
      expect(inRow('request-req-slug', 'ISO-41001'), findsOneWidget);
      expect(find.text('facility-management'), findsNothing);
      expect(find.text('Iso 41001'), findsNothing);
    });

    testWidgets('Mentoring Sessions > Goals, What You Want from Mentoring: the goals\' areas', (tester) async {
      final w = MenteeSideWorld();
      w.intent = {...w.intent!, 'focusAreas': areas};
      await pumpMenteeSide(tester, w, MenteeTab.goals);
      expect(inRow('intent-card', 'Facility Management'), findsOneWidget);
      expect(inRow('intent-card', 'Mid-size portfolios'), findsOneWidget);
      expect(inRow('intent-card', 'ISO-41001'), findsOneWidget);
      expect(find.text('facility-management'), findsNothing);
      expect(find.text('Iso 41001'), findsNothing);
    });

    testWidgets('a mentor\'s Requests: a waiting request\'s areas and an answered one\'s', (tester) async {
      final w = MentorWorld()
        ..incoming = [
          incomingRequestJson('req-pooja', focusAreas: areas, createdAt: designDay(5, 9), expiresAt: designDay(26, 10)),
          incomingRequestJson(
            'req-chetan',
            status: 'DECLINED',
            mentee: Cast.chetan,
            message: 'I am looking for help with portfolio space planning across three cities.',
            focusAreas: const ['soft-services'],
            createdAt: DateTime(2026, 11, 20, 10),
            respondedAt: DateTime(2026, 11, 22, 10),
          ),
        ];
      await pumpEngagements(tester, world: w, tab: MentorTab.requests);
      expect(inRow('ask-preq:req-pooja', 'Facility Management'), findsOneWidget);
      expect(inRow('ask-preq:req-pooja', 'Mid-size portfolios'), findsOneWidget);
      expect(inRow('ask-preq:req-pooja', 'ISO-41001'), findsOneWidget);
      expect(find.text('Iso 41001'), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('fold-Earlier')));
      await tester.tap(find.byKey(const ValueKey('fold-Earlier')));
      await tester.pumpAndSettle();
      expect(inRow('answered-req-chetan', 'Soft Services'), findsOneWidget);
      expect(find.text('soft-services'), findsNothing);
    });

    testWidgets('Settings > Expertise Areas: keys the taxonomy lacks in words, a key it holds by its name', (
      tester,
    ) async {
      await pumpSettings(
        tester,
        SettingsWorld()..expertiseKeys = ['facility-management', 'soft-services', 'ENERGY_AUDITS', 'leadership'],
      );
      Finder chip(String key, String words) =>
          find.descendant(of: find.byKey(ValueKey('expertise-$key')), matching: find.text(words));
      expect(chip('facility-management', 'Facility Management'), findsOneWidget);
      expect(chip('soft-services', 'Soft Services'), findsOneWidget);
      expect(chip('ENERGY_AUDITS', 'Energy Audits'), findsOneWidget, reason: 'the taxonomy\'s own name');
      expect(chip('leadership', 'Leadership'), findsOneWidget, reason: 'one word, capitalised as before');
      expect(find.byTooltip('Remove Facility Management'), findsOneWidget);
    });
  });

  // `parseDate` keeps the API's UTC moment; the line took its month from the phone's clock and its year from UTC, so a
  // pairing begun in the last hours of 31 Dec UTC read a year early in India. The website words one date in one zone.
  group('T3-4: "Mentee since" reads its month and its year on one clock', () {
    final edge = _yearEdge();
    testWidgets('a pairing begun across the new year between UTC and this clock reads the year of its local day', (
      tester,
    ) async {
      final w = mentorOverviewWorld();
      w.roster = [pairingJson2('pair-rahul', mentee: Cast.rahul, startedAt: edge)];
      await pumpOverview(tester, w);
      final local = edge!.toLocal();
      expect(local.year, isNot(edge.year), reason: 'the instant crosses the new year');
      // Not the local month with the UTC year ("Jan 2025" in India), but both from the local day.
      expect(find.textContaining('Mentee since ${_months[local.month - 1]} ${edge.year}'), findsNothing);
      expect(find.textContaining('Mentee since ${_months[local.month - 1]} ${local.year}'), findsOneWidget);
    }, skip: edge == null);
  });

  test('T3-16: the calendar\'s span joins its two times with an en dash, as every other time range does', () {
    expect(spanLabel(DateTime(2026, 12, 7, 19), 45), '7:00 PM – 7:45 PM');
    expect(spanLabel(DateTime(2027, 4, 26, 11, 30), 45), '11:30 AM – 12:15 PM');
  });
}
