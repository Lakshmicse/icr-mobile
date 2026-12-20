import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/widgets/title_bar.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_controller.dart' show FixTarget;
import 'package:icr_mobile/features/become_mentor/pitch/become_mentor_pitch_screen.dart' show BecomeMentorPitchScreen;
import 'package:icr_mobile/features/mentor_desk/desk_overview_tab.dart' show fixPathFor;
import 'package:icr_mobile/features/mentor_desk/mentor_desk_controller.dart';
import 'package:icr_mobile/features/mentor_desk/offerings/offerings_panel.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_asks.dart' show countMentorAsks;
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';

import 'helpers/fonts.dart';
import 'helpers/my_mentoring_hub.dart';
import 'mentor_desk_fakes.dart';
import 'mentoring_fakes.dart';

final _now = DateTime(2026, 10, 26, 10);

Finder inDialog(String text) => find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

Future<void> openTab(WidgetTester tester, String label) async {
  final tab = find.descendant(of: find.byType(SegmentTabs), matching: find.text(label));
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text, {int index = 0}) async {
  final f = find.text(text).at(index);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

Finder inCard(String key, String text) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));

/// The directory switch: Overview's "Open to New Mentees" (the Dashboard's "Let Members Find Me" until 10 Dec 2026).
Switch directorySwitch(WidgetTester tester) => tester.widget<Switch>(
  find.descendant(of: find.byKey(const ValueKey('overview-open-switch')), matching: find.byType(Switch)),
);

/// One of Overview's four figures, its words in order ("Active Mentees · 1 · 1 completed").
String figure(WidgetTester tester, String key) => [
  for (final t in tester.widgetList<Text>(
    find.descendant(of: find.byKey(ValueKey('kpi-$key')), matching: find.byType(Text)),
  ))
    t.data ?? '',
].join(' · ');

void main() {
  setUpAll(loadAppFonts);
  setUp(() => mentoringNow = () => _now);
  tearDown(() => mentoringNow = DateTime.now);

  // The Mentor Dashboard was retired into My Mentoring (owner, 10 Dec 2026): its tabs are the page's, a mentor's tab
  // without a profile says so in the website's words, and the profile's state is the header's chip.
  group('the Mentor Dashboard, retired into My Mentoring', () {
    Finder chip(String text) =>
        find.descendant(of: find.byKey(const ValueKey('hub-mentor-chip')), matching: find.text(text));

    testWidgets('a member with no mentor profile is told they are not listed yet, and offered to create one', (
      tester,
    ) async {
      final became = <String>[];
      final (_, rec) = await pumpDesk(
        tester,
        DeskWorld(hasProfile: false),
        tab: DeskTab.offerings,
        becameMentor: became,
      );
      expect(find.text('You\'re Not Listed as a Mentor Yet'), findsOneWidget);
      expect(
        find.text('Build a profile and it is listed as soon as you submit it. Most take about ten minutes to write.'),
        findsOneWidget,
      );
      expect(find.byType(OfferingsPanel), findsNothing);
      expect(find.byKey(const ValueKey('hub-mentor-chip')), findsNothing, reason: 'no profile, no mentor chip');
      await tester.tap(find.byKey(const ValueKey('hub-create-mentor-profile')));
      expect(became, ['become']);
      // What Is Involved: the app's page about mentoring, never the form (SH-7, P01).
      await tester.tap(find.byKey(const ValueKey('hub-what-is-involved')));
      await settle(tester);
      expect(find.byType(BecomeMentorPitchScreen), findsOneWidget);
      expect(rec.sites, isEmpty);
      // Its Become a Mentor opens the form as Create My Mentor Profile does.
      await tester.ensureVisible(find.byKey(const ValueKey('pitch-cta')));
      await tester.tap(find.byKey(const ValueKey('pitch-cta')));
      await settle(tester);
      expect(became, ['become', 'become']);
    });

    testWidgets('the not-yet words are gone: the profile\'s state is the header\'s chip, the mentor\'s tabs stay', (
      tester,
    ) async {
      for (final (status, words) in [
        ('PENDING', 'Being Checked'),
        ('DRAFT', 'Draft'),
        ('REJECTED', 'Turned Down'),
        ('PAUSED', 'Paused'),
        ('APPROVED', 'Open to New Mentees'),
      ]) {
        await pumpDesk(tester, DeskWorld(status: status), tab: DeskTab.offerings);
        expect(chip(words), findsOneWidget, reason: status);
        expect(find.byType(OfferingsPanel), findsOneWidget, reason: '$status: a profile in any state has its tabs');
        for (final gone in ['You Are Not a Mentor Yet', 'ICR Is Taking a Look', 'Complete My Application']) {
          expect(find.text(gone), findsNothing, reason: '$status: $gone');
        }
      }
    });

    testWidgets('a profile ICR is holding, a draft or one turned down: Edit Mentor Profile leads back to it', (
      tester,
    ) async {
      for (final status in ['PENDING', 'DRAFT', 'REJECTED']) {
        final became = <String>[];
        await pumpDesk(tester, DeskWorld(status: status), becameMentor: became);
        await tester.tap(find.byKey(const ValueKey('hub-edit-mentor-profile')));
        expect(became, ['become'], reason: status);
        // Back from it, the page reads the profile again (SH-2).
        await settle(tester);
      }
    });

    testWidgets('a dashboard that cannot load leaves the rest of Overview, a line says so, and Try Again reads it '
        'again (OV-5)', (tester) async {
      final w = DeskWorld()..offline = true;
      final (api, _) = await pumpDesk(tester, w);
      expect(find.text('Unable to load your figures and listing.'), findsOneWidget);
      for (final k in ['overview-figures', 'overview-listing', 'overview-reputation']) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
      }
      expect(find.byKey(const ValueKey('overview-needs')), findsOneWidget, reason: 'the rest of Overview stands');
      w.offline = false;
      await tapKey(tester, 'overview-dashboard-retry');
      expect(find.byKey(const ValueKey('overview-dashboard-note')), findsNothing);
      expect(find.byKey(const ValueKey('overview-figures')), findsOneWidget);
      expect(api.count('GET /mentorship/mentors/me/dashboard'), greaterThanOrEqualTo(2));
    });

    testWidgets('a mentor\'s tab whose dashboard cannot load says so too, and Try Again opens the tab', (tester) async {
      final w = DeskWorld()..offline = true;
      await pumpDesk(tester, w, tab: DeskTab.offerings);
      expect(find.text('Unable to Load My Mentor Profile'), findsOneWidget);
      expect(find.text('The desk is down.'), findsOneWidget);
      w.offline = false;
      await tester.tap(find.text('Try Again'));
      await settle(tester);
      expect(find.byType(OfferingsPanel), findsOneWidget);
    });

    testWidgets('titled My Mentoring, never Mentor Dashboard: a listed mentor who is not mentored has the mentor\'s '
        'tabs; Hours reads Availability', (tester) async {
      await pumpDesk(tester, DeskWorld());
      expect(find.text('My Mentoring'), findsOneWidget);
      expect(find.text('Mentor Dashboard'), findsNothing);
      expect(find.text('Mentor Desk'), findsNothing);
      expect(hubTabsOf(tester), [
        HubTab.active,
        HubTab.work,
        HubTab.services,
        HubTab.calendar,
        HubTab.sales,
        HubTab.settings,
      ]);
      expect(DeskTab.fromKey('hours'), DeskTab.availability, reason: 'a link to the old Hours lands on Availability');
      expect(DeskTab.fromKey('availability'), DeskTab.availability);
      // A hairline above and below the row of tabs.
      final row = tester.widget<Container>(find.descendant(of: hubRow, matching: find.byType(Container)).first);
      final border = (row.decoration! as BoxDecoration).border! as Border;
      expect((border.top.width, border.bottom.width), (1.0, 1.0));
    });

    testWidgets('the bell opens the notifications', (tester) async {
      final (_, rec) = await pumpDesk(tester, DeskWorld());
      await tester.tap(find.byType(BellButton));
      await tester.pump();
      expect(rec.opened, ['bell']);
    });
  });

  // Overview is the website's MentoringOverview since 10 Dec 2026 (owner): its four figures, Needs You, Up Next, the
  // mentees, the Directory Listing and the Reputation; the Dashboard's six figures, its two ways into Mentor
  // Engagements and its Recent Activity went with the Dashboard's Overview.
  group('Overview', () {
    testWidgets('the website\'s four figures, and Needs You holding what waits in Mentor Engagements', (tester) async {
      final (api, _) = await pumpDesk(tester, DeskWorld());
      expect(figure(tester, 'mentees'), 'Active Mentees · 1 · 1 completed');
      expect(figure(tester, 'requests'), 'Pending Requests · 2 · Oldest waiting 2 days ago');
      expect(figure(tester, 'sessions'), 'Sessions This Month · 0 · No sessions completed yet this month');
      expect(figure(tester, 'rating'), 'Average Rating · 4.8 · Based on 14 reviews');
      // Needs You counts what Mentor Engagements' Requests badge counts, as the drawer reads it.
      // Read outside the test's fake clock, which the API client's reads would wait on for ever.
      final asks = (await tester.runAsync(() => countMentorAsks(api.client(), now: _now)))!;
      expect(asks, greaterThan(0));
      expect(inCard('overview-needs', '$asks'), findsOneWidget);
      for (final gone in [
        'To Answer',
        'Mentees, sessions and requests are listed there.',
        'Recent Activity',
        'Marked complete by the mentor.',
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
    });

    testWidgets('nothing waiting reads so', (tester) async {
      final w = DeskWorld()
        ..freeRequests = []
        ..sold = []
        ..terms = [];
      await pumpDesk(tester, w);
      expect(figure(tester, 'requests'), 'Pending Requests · 0 · No requests awaiting your response');
      expect(inCard('overview-needs', 'Nothing waiting on you.'), findsOneWidget);
      expect(inCard('overview-needs', 'No items in My Mentor Engagements need your attention'), findsOneWidget);
    });

    testWidgets('the listing runs until the day the API keeps, when it keeps one', (tester) async {
      await pumpDesk(tester, DeskWorld()..listedUntil = DateTime(2028, 3, 12, 10));
      expect(inCard('overview-listing', 'Listed until 12 Mar 2028'), findsOneWidget);
      await pumpDesk(tester, DeskWorld()..listedUntil = null);
      expect(find.textContaining('Listed until'), findsNothing);
    });

    testWidgets('the directory switch lists or hides the profile, and goes back when the API refuses', (tester) async {
      final w = DeskWorld();
      var refuseOnce = true;
      final (api, _) = await pumpDesk(
        tester,
        w,
        extra: {
          'PATCH /mentorship/mentors/me/visibility': (o) {
            final v = (o.data as Map<String, dynamic>)['discoverable'] as bool;
            if (!v && refuseOnce) {
              refuseOnce = false;
              return refuse('Could not change your listing. Try again.');
            }
            w.discoverable = v;
            return {'discoverable': v};
          },
        },
      );
      String listing() => tester.widget<Text>(find.byKey(const ValueKey('listing-line'))).data!;
      expect(listing(), 'Visible to all ICR members');
      await tapKey(tester, 'overview-open-switch');
      expect(find.text('Could not change your listing. Try again.'), findsOneWidget);
      expect(directorySwitch(tester).value, isTrue, reason: 'the switch goes back');
      await tapKey(tester, 'overview-open-switch');
      expect(api.bodyOf('PATCH /mentorship/mentors/me/visibility'), {'discoverable': false});
      expect(find.text('Hidden from the directory.'), findsOneWidget);
      expect(listing(), 'Hidden from the directory');
      await tapKey(tester, 'overview-open-switch');
      expect(api.bodyOf('PATCH /mentorship/mentors/me/visibility'), {'discoverable': true});
      expect(find.text('You are listed again.'), findsOneWidget);
      expect(listing(), 'Visible to all ICR members');
    });

    testWidgets(
      'the directory switch sits as My Listing\'s does: its words 15 dp into the row and 14 dp above its foot, '
      'on or off, its sentence taking more than one line (the review of 9 Dec 2026)',
      (tester) async {
        await pumpDesk(tester, DeskWorld());
        const title = 'Open to New Mentees';
        // The website's one sentence under the switch, on or off (`VisibilityCard`'s `whenOff`, R2-3 of 10 Dec 2026).
        const sentence =
            'When this option is turned off, members cannot find you in the directory or send you new requests. '
            'Existing mentorships will not be affected.';
        Finder inSwitch(String text) =>
            find.descendant(of: find.byKey(const ValueKey('overview-open-switch')), matching: find.text(text));
        ({double top, double bottom}) insets() {
          final row = tester.getRect(find.byKey(const ValueKey('overview-open-switch')));
          return (
            top: tester.getRect(inSwitch(title)).top - row.top,
            bottom: row.bottom - tester.getRect(inSwitch(sentence)).bottom,
          );
        }

        expect(tester.getRect(inSwitch(sentence)).height, greaterThan(tester.getRect(inSwitch(title)).height * 1.5));
        final listed = insets();
        await tapKey(tester, 'overview-open-switch');
        expect(directorySwitch(tester).value, isFalse);
        final hidden = insets();
        for (final (state, i) in [('listed', listed), ('hidden', hidden)]) {
          expect(i.top, moreOrLessEquals(15, epsilon: 0.5), reason: state);
          expect(i.bottom, moreOrLessEquals(14, epsilon: 0.5), reason: state);
        }
      },
    );

    testWidgets('the completeness lists what is missing; each line opens its form, the button the editor', (
      tester,
    ) async {
      final (_, rec) = await pumpDesk(tester, DeskWorld());
      expect(find.byKey(const ValueKey('completeness')), findsOneWidget);
      expect(find.text('73%'), findsOneWidget);
      // The website's lead line over the first three items (R2-1 of 10 Dec 2026); this world lists two.
      expect(find.text('To strengthen your profile:'), findsOneWidget);
      await tapText(tester, 'List your certifications');
      await tapText(tester, 'Add your work history');
      // The mentor profile editor, which the app opens itself; never the person's /profile, which has no mentor fields.
      await tapText(tester, 'Improve Profile');
      expect(rec.sites, [
        '/mentorship/become-a-mentor?fix=certifications',
        '/mentorship/become-a-mentor?fix=experience',
        '/mentorship/become-a-mentor',
      ]);
    });

    // The API's own sentences, in its order (`CHECKS` in the portal's `mentor-dashboard.service.ts`): the line it
    // sends is the only key there is. Device, 8 Dec 2026: "Say when you are free" opened the page's top, because the
    // table matched the 13 Nov copy pass's words, which the API never sent.
    test('every line the API sends opens the form that sets it', () {
      const apiChecks = {
        'Add a profile photo': FixTarget.photo,
        'Add your current role': FixTarget.intro,
        'Describe how you mentor': FixTarget.bio,
        'Add areas of expertise': FixTarget.expertise,
        'State your years of experience': FixTarget.intro,
        'List your certifications': FixTarget.certifications,
        'Add conversation topics': FixTarget.expertise,
        'Say when you are free': FixTarget.availability,
        'Add the languages you speak': FixTarget.languages,
        'Add your work history': FixTarget.experience,
      };
      for (final MapEntry(key: line, value: fix) in apiChecks.entries) {
        expect(fixPathFor(line), '/mentorship/become-a-mentor?fix=${fix.name}', reason: line);
      }
      expect(fixPathFor('Add your education'), '/profile?tab=education');
      // The copy pass's words still land, should an older build's table be read back.
      expect(fixPathFor('Add your years of experience'), '/mentorship/become-a-mentor?fix=intro');
      expect(fixPathFor('Add your availability'), '/mentorship/become-a-mentor?fix=availability');
      // Only a sentence the app does not know opens the bare editor.
      expect(fixPathFor('Something new the API added'), '/mentorship/become-a-mentor');
    });

    testWidgets("the API's years and free-time lines open the intro and the availability forms", (tester) async {
      final world = DeskWorld();
      final (_, rec) = await pumpDesk(
        tester,
        world,
        extra: {
          'GET /mentorship/mentors/me/dashboard': (_) => {
            ...world.dashboard,
            'completeness': {
              'score': 82,
              'missing': ['State your years of experience', 'Say when you are free'],
            },
          },
        },
      );
      await tapText(tester, 'State your years of experience');
      await tapText(tester, 'Say when you are free');
      expect(rec.sites, ['/mentorship/become-a-mentor?fix=intro', '/mentorship/become-a-mentor?fix=availability']);
    });

    testWidgets('a paused profile says so, switches the directory control off, and leads back to the application', (
      tester,
    ) async {
      final became = <String>[];
      await pumpDesk(tester, DeskWorld(status: 'PAUSED'), becameMentor: became);
      expect(inCard('overview-listing', 'Paused'), findsOneWidget);
      expect(find.textContaining('Your profile is paused'), findsOneWidget);
      expect(directorySwitch(tester).onChanged, isNull);
      // The header's Edit Mentor Profile, where the Dashboard's Review My Profile led.
      await tapKey(tester, 'hub-edit-mentor-profile');
      expect(became, ['become']);
    });
  });

  group('Offerings', () {
    testWidgets('the tab mounts the offerings panel on the mentor\'s own API client', (tester) async {
      await pumpDesk(tester, DeskWorld(), tab: DeskTab.offerings);
      expect(find.byType(OfferingsPanel), findsOneWidget);
    });
  });
}
