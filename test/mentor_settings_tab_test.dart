import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_models.dart';
import 'package:icr_mobile/features/mentor_desk/desk_setup_tabs.dart' show timezoneProblem;
import 'package:icr_mobile/features/mentor_desk/mentor_desk_models.dart';
import 'package:icr_mobile/features/mentorship_my/hub/settings_cards.dart';
import 'package:icr_mobile/features/mentorship_my/hub/settings_models.dart';
import 'package:icr_mobile/features/mentorship_my/hub/settings_time_zone.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'helpers/fonts.dart';
import 'helpers/mentor_settings_world.dart';
import 'helpers/mentoring_cast.dart';

/// My Mentoring's Settings tab (the website's `MentorSettings`, `?tab=settings&section=`): the journey strip, the
/// form (How You Mentor, Scheduling Details, Weekly Availability, Group Session Defaults, one Save Settings), then
/// My Listing, Profile Strength, Listing and Conduct and How Mentees Find You, in one column in the website's order.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await settle(tester);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final f = find.text(text).last;
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await settle(tester);
  }

  Future<void> save(WidgetTester tester) => tapKey(tester, 'settings-save-button');

  /// My Time Zone: opens the list, searches it for [search] and picks [zone].
  Future<void> pickZone(WidgetTester tester, String search, String zone) async {
    await tapKey(tester, 'timezone');
    await tester.enterText(find.byKey(const ValueKey('timezone-search')), search);
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('timezone-option-$zone')));
    await settle(tester);
  }

  String footer(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('settings-footer'))).data!;

  SolidButton saveButton(WidgetTester tester) =>
      tester.widget<SolidButton>(find.byKey(const ValueKey('settings-save-button')));

  JourneyStep step(WidgetTester tester, JourneyStage s) =>
      tester.widget<JourneyStep>(find.byKey(ValueKey('journey-${s.name}')));

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  group('the layout', () {
    testWidgets(
      'one column in the website\'s order: the journey strip, the form, then the cards; Save Settings below',
      (tester) async {
        await pumpSettings(tester, SettingsWorld());
        final order = [
          find.byKey(const ValueKey('settings-journey')),
          find.text('How You Mentor'),
          find.text('Scheduling Details'),
          find.text('Weekly Availability'),
          find.text('Group Session Defaults'),
          find.text('My Listing'),
          find.text('Profile Strength'),
          find.text('Listing and Conduct'),
          find.text('How Mentees Find You'),
          // Pinned at the foot of the tab, under everything (S3).
          find.byKey(const ValueKey('settings-save-button')),
        ];
        for (final f in order) {
          expect(f, findsOneWidget);
        }
        for (var i = 1; i < order.length; i++) {
          expect(top(tester, order[i]), greaterThan(top(tester, order[i - 1])), reason: 'section $i follows ${i - 1}');
        }
        // The words rule: the member's own things say "My" (the guard test reads the folder too).
        expect(find.textContaining(RegExp(r'\bYour [A-Z]')), findsNothing);
      },
    );

    testWidgets('a failed read says so, and Try Again reads it again', (tester) async {
      final w = SettingsWorld()..profileDown = true;
      final run = await pumpSettings(tester, w);
      expect(find.text('Unable to Load My Settings'), findsOneWidget);
      w.profileDown = false;
      await tapText(tester, 'Try Again');
      expect(find.text('How You Mentor'), findsOneWidget);
      expect(run.api.count('GET /mentorship/mentors/me'), 2);
    });

    testWidgets('with no mentor profile it says settings come with one, and opens My Mentor Profile', (tester) async {
      final run = await pumpSettings(tester, SettingsWorld(hasProfile: false));
      expect(find.text('Settings appear once you have a mentor profile. Create one first.'), findsOneWidget);
      expect(find.text('How You Mentor'), findsNothing);
      await tapText(tester, 'Create My Mentor Profile');
      expect(run.links.sites, ['/mentorship/become-a-mentor']);
    });

    testWidgets('section=availability opens the tab scrolled to Weekly Availability; without it, at the top', (
      tester,
    ) async {
      await pumpSettings(tester, SettingsWorld(), height: 700, focusSection: 'availability');
      final section = find.byKey(const ValueKey('settings-availability'));
      expect(top(tester, section), lessThan(40), reason: 'the weekly hours start at the top of the screen');
      expect(find.byKey(const ValueKey('settings-journey')).hitTestable(), findsNothing);

      await pumpSettings(tester, SettingsWorld(), height: 700);
      expect(find.byKey(const ValueKey('settings-journey')).hitTestable(), findsOneWidget);
      // Built ahead (the list builds past the screen so a section can be scrolled to), but below the fold.
      final below = find.byKey(const ValueKey('settings-availability'), skipOffstage: false);
      expect(top(tester, below), greaterThan(700));
    });
  });

  group('the journey strip (Profile › Listed › Requests › Sessions)', () {
    DeskDashboard dash({bool listed = true, int active = 0, int pending = 0, int score = 50}) => DeskDashboard(
      hasProfile: true,
      isListed: listed,
      menteesActive: active,
      requestsPending: pending,
      completenessScore: score,
    );

    test('the stage and what is behind it, as the website reads them', () {
      const blocked = MentorReadiness(canSubmit: false);
      const ready = MentorReadiness(canSubmit: true);
      expect(journeyStage(dash(listed: false), blocked), JourneyStage.goals);
      expect(journeyDone(dash(listed: false), blocked), isEmpty);
      expect(journeyStage(dash(listed: false), ready), JourneyStage.preferences);
      expect(journeyDone(dash(listed: false), ready), [JourneyStage.goals]);
      expect(journeyStage(null, null), JourneyStage.preferences, reason: 'nothing read yet');
      expect(journeyStage(dash(), ready), JourneyStage.preferences, reason: 'listed, nothing waiting: be findable');
      expect(journeyDone(dash(), ready), [JourneyStage.goals, JourneyStage.preferences]);
      expect(journeyStage(dash(pending: 2), ready), JourneyStage.match);
      expect(journeyStage(dash(pending: 2, active: 1), ready), JourneyStage.sessions);
      expect(journeyDone(dash(active: 1, score: 80), blocked), [
        JourneyStage.goals,
        JourneyStage.preferences,
        JourneyStage.match,
      ]);
    });

    testWidgets('draws the mentor\'s words, the current beat marked and the ones behind ticked', (tester) async {
      await pumpSettings(tester, SettingsWorld()..pending = 1);
      for (final s in JourneyStage.values) {
        expect(find.descendant(of: find.byKey(ValueKey('journey-${s.name}')), matching: find.text(s.label)), findsOne);
      }
      expect(JourneyStage.values.map((s) => s.label), ['Profile', 'Listed', 'Requests', 'Sessions']);
      // Listed with two mentees: Sessions is the beat. Profile is not done: 73%, and the readiness still blocks a
      // submission.
      expect(step(tester, JourneyStage.sessions).current, isTrue);
      expect(step(tester, JourneyStage.preferences).done, isTrue);
      expect(step(tester, JourneyStage.match).done, isTrue);
      expect(step(tester, JourneyStage.goals).done, isFalse);
    });

    testWidgets('a draft that cannot be sent yet sits on Profile', (tester) async {
      await pumpSettings(tester, SettingsWorld(status: 'DRAFT')..active = 0);
      expect(step(tester, JourneyStage.goals).current, isTrue);
      expect(step(tester, JourneyStage.preferences).current, isFalse);
    });
  });

  group('My Listing', () {
    testWidgets('Live, with the active mentees, which open My Mentor Engagements on Mentees', (tester) async {
      final run = await pumpSettings(tester, SettingsWorld());
      final card = find.byKey(const ValueKey('settings-listing'));
      expect(find.descendant(of: card, matching: find.text('Live')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('Active Mentees')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('2')), findsOneWidget);
      await tapKey(tester, 'active-mentees');
      expect(run.tabs, [(tab: 'work', sub: 'mentees', section: null, focus: null)]);
    });

    testWidgets('Not Listed while a profile that takes mentees is not in the directory; Hidden once switched off', (
      tester,
    ) async {
      await pumpSettings(tester, SettingsWorld(status: 'PAUSED'));
      final card = find.byKey(const ValueKey('settings-listing'));
      expect(find.descendant(of: card, matching: find.text('Not Listed')), findsOneWidget);
      await pumpSettings(tester, SettingsWorld()..discoverable = false);
      expect(
        find.descendant(of: find.byKey(const ValueKey('settings-listing')), matching: find.text('Hidden')),
        findsOne,
      );
    });
  });

  group('How You Mentor: Taking New Mentees', () {
    testWidgets('switching it off saves at once, through the directory switch, and the listing says Hidden', (
      tester,
    ) async {
      final run = await pumpSettings(tester, SettingsWorld());
      expect(
        find.text(
          'Members can find you and ask. Turn it off to stop new requests. Your current mentees are not affected. '
          'Saves straight away.',
        ),
        findsOneWidget,
      );
      await tapKey(tester, 'taking-switch');
      expect(run.api.bodyOf('PATCH /mentorship/mentors/me/visibility'), {'discoverable': false});
      expect(run.api.count('PUT /mentorship/mentors/me'), 0, reason: 'the switch is not part of the form');
      expect(
        find.text('You are hidden from the directory and no one can ask. Your current mentees are not affected.'),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const ValueKey('settings-listing')), matching: find.text('Hidden')),
        findsOne,
      );
      expect(find.text('Hidden. You are not taking new mentees.'), findsOneWidget);
      expect(run.changed, isNotEmpty, reason: 'the page is told, for its header');
    });

    testWidgets('switching it back on lists the mentor again', (tester) async {
      final run = await pumpSettings(tester, SettingsWorld()..discoverable = false);
      expect(tester.widget<SwitchRow>(find.byKey(const ValueKey('taking-switch'))).value, isFalse);
      await tapKey(tester, 'taking-switch');
      expect(run.api.bodyOf('PATCH /mentorship/mentors/me/visibility'), {'discoverable': true});
      expect(find.text('You are taking new mentees.'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('settings-listing')), matching: find.text('Live')),
        findsOne,
      );
    });

    testWidgets('a refusal puts the switch back and says why', (tester) async {
      await pumpSettings(
        tester,
        SettingsWorld(),
        extra: {'PATCH /mentorship/mentors/me/visibility': (_) => refuse('Your profile is paused by ICR.')},
      );
      await tapKey(tester, 'taking-switch');
      expect(find.text('Your profile is paused by ICR.'), findsOneWidget);
      expect(tester.widget<SwitchRow>(find.byKey(const ValueKey('taking-switch'))).value, isTrue);
    });

    testWidgets('before the profile is listed there is no switch, only when it comes', (tester) async {
      await pumpSettings(tester, SettingsWorld(status: 'DRAFT'));
      expect(find.byKey(const ValueKey('taking-switch')), findsNothing);
      expect(find.text('You can take mentees once your profile is listed.'), findsOneWidget);
    });
  });

  group('the form, saved by one Save Settings', () {
    testWidgets('nothing changed: everything is saved and the button waits', (tester) async {
      await pumpSettings(tester, SettingsWorld());
      expect(footer(tester), 'Everything here is saved.');
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('only what changed is sent, in the calls the Mentor Dashboard made', (tester) async {
      final w = SettingsWorld();
      final run = await pumpSettings(tester, w);
      await tapKey(tester, 'mode-IN_PERSON');
      await tapKey(tester, 'cadence-MONTHLY');
      await pickZone(tester, 'dubai', 'Asia/Dubai');
      await tester.enterText(find.byKey(const ValueKey('standing-link')), 'meet.google.com/new-room');
      await tester.enterText(find.byKey(const ValueKey('availability-note')), 'Weekday evenings');
      await tester.enterText(find.byKey(const ValueKey('group-seats')), '20');
      await tester.enterText(find.byKey(const ValueKey('group-minutes')), '');
      await tapKey(tester, 'group-waitlist');
      await tester.pump();
      expect(footer(tester), 'You have unsaved changes.');
      await save(tester);
      // One PUT (T8): the body below is the last one sent, so a save that sent the whole form first, or the changes
      // twice, would pass it alone.
      expect(run.api.count('PUT /mentorship/mentors/me'), 1);
      expect(run.api.bodyOf('PUT /mentorship/mentors/me'), {
        'preferredModes': ['VIDEO', 'PHONE', 'IN_PERSON'],
        'cadence': 'MONTHLY',
        'timezone': 'Asia/Dubai',
        'meetingLink': 'https://meet.google.com/new-room',
        'availabilityNote': 'Weekday evenings',
        'defaultGroupSeats': 20,
        'defaultGroupDurationMin': null,
        'defaultGroupWaitlist': false,
      });
      expect(run.api.count('PUT /mentorship/mentors/me/availability'), 0, reason: 'the hours did not change');
      expect(footer(tester), 'Saved. Mentees see the change immediately.');
      expect(saveButton(tester).onPressed, isNull, reason: 'the link read back with https:// is not a change');
      expect(w.groupSeats, 20);
      expect(run.changed, isNotEmpty);
    });

    testWidgets('the chosen rhythm tapped again means no set rhythm, and no mode means any', (tester) async {
      final run = await pumpSettings(tester, SettingsWorld());
      await tapKey(tester, 'cadence-FORTNIGHTLY');
      await tapKey(tester, 'mode-VIDEO');
      await tapKey(tester, 'mode-PHONE');
      await save(tester);
      expect(run.api.bodyOf('PUT /mentorship/mentors/me'), {'preferredModes': <String>[], 'cadence': null});
      expect(find.text('Sessions can only be booked in a mode you offer. Leave all off to accept any.'), findsOne);
    });

    testWidgets('the form checks what the API checks as it is typed, and sends nothing until it is fixed', (
      tester,
    ) async {
      final run = await pumpSettings(tester, SettingsWorld());
      await tester.enterText(find.byKey(const ValueKey('standing-link')), 'not a link');
      await tester.pump();
      expect(find.textContaining('Enter a full web address'), findsOneWidget);
      expect(footer(tester), 'Fix the highlighted fields to save.');
      expect(saveButton(tester).onPressed, isNull);
      await tester.enterText(find.byKey(const ValueKey('standing-link')), '');
      await tester.enterText(find.byKey(const ValueKey('group-seats')), '1');
      await tester.enterText(find.byKey(const ValueKey('group-minutes')), '600');
      await tester.pump();
      expect(find.text('Enter 2 to 50 seats, or leave it empty.'), findsOneWidget);
      expect(find.text('Enter 15 to 480 minutes, or leave it empty.'), findsOneWidget);
      expect(saveButton(tester).onPressed, isNull);
      expect(run.api.count('PUT /mentorship/mentors/me'), 0);
    });

    testWidgets('a standing link can be cleared, as the Mentor Dashboard cleared it', (tester) async {
      final run = await pumpSettings(tester, SettingsWorld());
      await tester.enterText(find.byKey(const ValueKey('standing-link')), '');
      await tester.pump();
      await save(tester);
      expect(run.api.bodyOf('PUT /mentorship/mentors/me'), {'meetingLink': ''});
    });

    testWidgets('an API refusal is shown by the button and keeps what was typed', (tester) async {
      await pumpSettings(
        tester,
        SettingsWorld(),
        extra: {'PUT /mentorship/mentors/me': (_) => refuse('That note is too long.')},
      );
      await tester.enterText(find.byKey(const ValueKey('availability-note')), 'Evenings');
      await tester.pump();
      await save(tester);
      expect(find.text('That note is too long.'), findsOneWidget);
      expect(find.text('Evenings'), findsOneWidget);
      expect(footer(tester), 'You have unsaved changes.');
    });

    testWidgets('expertise areas are chosen from the service taxonomy and sent as its keys', (tester) async {
      final run = await pumpSettings(tester, SettingsWorld());
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('expertise-FM_SOFT_SERVICES')),
          matching: find.text('Soft Services'),
        ),
        findsOne,
      );
      await tapKey(tester, 'expertise-choose');
      expect(find.text('Facility Management'), findsOneWidget, reason: 'grouped under the top category');
      await tester.enterText(find.byKey(const ValueKey('expertise-search')), 'energy');
      await tester.pump();
      expect(find.byKey(const ValueKey('expertise-option-FM_HARD_SERVICES')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('expertise-option-ENERGY_AUDITS')));
      await tester.pump();
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(find.text('Energy Audits'), findsOneWidget);
      await save(tester);
      expect(run.api.bodyOf('PUT /mentorship/mentors/me'), {
        'expertiseKeys': ['FM_SOFT_SERVICES', 'ENERGY_AUDITS'],
      });
    });
  });

  group('Weekly Availability (the Mentor Dashboard\'s week)', () {
    // T3-13 (fix round 5, 11 Dec 2026): the website's button reads "Add hours" (`MentorSettings.addHours`); the sheet
    // it opens has the same name. The sheet's own button still adds the window.
    testWidgets('Add Hours, the website\'s words, opens the sheet of the same name', (tester) async {
      await pumpSettings(tester, SettingsWorld());
      final button = find.byKey(const ValueKey('add-window'));
      expect(find.descendant(of: button, matching: find.text('Add Hours')), findsOneWidget);
      expect(find.text('Add a Window'), findsNothing);
      await tapKey(tester, 'add-window');
      expect(find.text('Add Hours'), findsNWidgets(2), reason: 'the button under the sheet, and the sheet\'s title');
      expect(find.text('The hours you take calls, on the days you select.'), findsOneWidget);
      expect(find.text('Add Window'), findsOneWidget, reason: 'the sheet\'s own button is unchanged');
    });

    testWidgets('the week, Monday first, in the mentor\'s time zone', (tester) async {
      await pumpSettings(tester, SettingsWorld());
      for (final d in [1, 2, 3, 4, 5, 6, 0]) {
        expect(find.byKey(ValueKey('day-$d')), findsOneWidget);
      }
      expect(find.text('18:00 to 20:30'), findsNWidgets(2));
      expect(
        top(tester, find.byKey(const ValueKey('day-1'))),
        lessThan(top(tester, find.byKey(const ValueKey('day-0')))),
      );
      expect(find.textContaining('Times are in your time zone (Asia/Kolkata).'), findsOneWidget);
    });

    testWidgets('a window added on two days goes out with Save Settings, the whole week replaced', (tester) async {
      final w = SettingsWorld();
      final run = await pumpSettings(tester, w);
      await tapKey(tester, 'add-window');
      await tester.tap(find.byKey(const ValueKey('pick-day-1')));
      await tester.tap(find.byKey(const ValueKey('pick-day-3')));
      await tester.pump();
      await tester.tap(find.text('Add Window'));
      await settle(tester);
      expect(find.byKey(const ValueKey('window-1-1080-1200')), findsOneWidget);
      expect(footer(tester), 'You have unsaved changes.');
      await save(tester);
      expect(run.api.bodyOf('PUT /mentorship/mentors/me/availability'), {
        'blocks': [
          {'weekday': 1, 'startMin': 1080, 'endMin': 1200},
          {'weekday': 2, 'startMin': 1080, 'endMin': 1230},
          {'weekday': 3, 'startMin': 1080, 'endMin': 1200},
          {'weekday': 4, 'startMin': 1080, 'endMin': 1230},
          {'weekday': 6, 'startMin': 600, 'endMin': 780},
        ],
      });
      expect(run.api.count('PUT /mentorship/mentors/me'), 0, reason: 'nothing else changed');
      expect(w.blocks, hasLength(5));
      expect(footer(tester), 'Saved. Mentees see the change immediately.');
    });

    testWidgets('a window on top of another is refused before it is added', (tester) async {
      await pumpSettings(tester, SettingsWorld());
      await tapKey(tester, 'add-window');
      await tester.tap(find.byKey(const ValueKey('pick-day-2')));
      await tester.pump();
      await tester.tap(find.text('Add Window'));
      await tester.pump();
      expect(find.text('Windows on the same day must not overlap.'), findsOneWidget);
    });

    testWidgets('a removed window is saved; a refusal of the hours keeps the edit and the saved rest', (tester) async {
      final w = SettingsWorld();
      final run = await pumpSettings(
        tester,
        w,
        extra: {'PUT /mentorship/mentors/me/availability': (_) => refuse('Each window must end after it starts.')},
      );
      await tester.ensureVisible(find.byTooltip('Remove Tuesday 18:00 to 20:30'));
      await tester.tap(find.byTooltip('Remove Tuesday 18:00 to 20:30'));
      await tester.enterText(find.byKey(const ValueKey('availability-note')), 'Evenings only');
      await tester.pump();
      await save(tester);
      expect(w.availabilityNote, 'Evenings only', reason: 'the profile went first and was kept');
      expect(find.text('Each window must end after it starts.'), findsOneWidget);
      expect(find.byKey(const ValueKey('window-2-1080-1230')), findsNothing, reason: 'the edit stays');
      expect(footer(tester), 'You have unsaved changes.');
      run.api.routes['PUT /mentorship/mentors/me/availability'] = w.routes['PUT /mentorship/mentors/me/availability']!;
      await save(tester);
      final sent = ((run.api.bodyOf('PUT /mentorship/mentors/me/availability') as Map)['blocks'] as List).cast<Map>();
      expect(sent.map((b) => b['weekday']), [4, 6]);
      expect(run.api.count('PUT /mentorship/mentors/me'), 1, reason: 'the note was saved the first time');
    });
  });

  group('the cards beside the form', () {
    testWidgets('Profile Strength: the score, four of the missing lines, each opening its form', (tester) async {
      final run = await pumpSettings(tester, SettingsWorld());
      expect(find.text('73%'), findsOneWidget);
      expect(find.text('A fuller profile ranks higher and gets more requests.'), findsOneWidget);
      expect(find.byKey(const ValueKey('missing-Add a profile photo')), findsOneWidget);
      expect(find.byKey(const ValueKey('missing-Add your education')), findsNothing, reason: 'four at most');
      await tapKey(tester, 'missing-List your certifications');
      await tapText(tester, 'Edit Public Profile');
      expect(run.links.sites, ['/mentorship/become-a-mentor?fix=certifications', '/mentorship/become-a-mentor']);
    });

    testWidgets('Profile Strength is not drawn once nothing is missing (owner, 14 Nov 2026: a done card goes)', (
      tester,
    ) async {
      await pumpSettings(
        tester,
        SettingsWorld()
          ..score = 100
          ..missing = [],
      );
      expect(find.byKey(const ValueKey('settings-strength'), skipOffstage: false), findsNothing);
      expect(find.text('Profile Strength', skipOffstage: false), findsNothing);
      expect(find.text('Your profile is complete.', skipOffstage: false), findsNothing);
      // The cards around it stand.
      expect(find.byKey(const ValueKey('settings-listing'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('settings-conduct'), skipOffstage: false), findsOneWidget);
    });

    testWidgets('Listing and Conduct: listed until a day, and the code accepted', (tester) async {
      final run = await pumpSettings(tester, SettingsWorld());
      expect(find.text('Listed until 12 Mar 2028. Renewed by re-accepting the code of conduct.'), findsOneWidget);
      expect(find.text('Code of conduct v1.2 accepted.'), findsOneWidget);
      await tapKey(tester, 'open-mentor-profile');
      expect(run.links.sites, ['/mentorship/become-a-mentor']);
    });

    testWidgets('a changed code of conduct is read and accepted again from here', (tester) async {
      final w = SettingsWorld()..currentVersion = '1.3';
      final run = await pumpSettings(tester, w);
      expect(
        find.text('The code of conduct has changed. Please read and re-accept it to stay listed.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('listed-until')), findsNothing);
      await tapText(tester, 'Re-Accept');
      expect(find.text('ICR Mentor Code of Conduct · version 1.3'), findsOneWidget);
      await tapText(tester, 'I Agree');
      expect(run.api.bodyOf('POST /mentorship/mentors/me/code-of-conduct'), {'version': '1.3'});
      expect(find.text('Code of conduct v1.3 accepted.'), findsOneWidget);
      expect(find.byKey(const ValueKey('conduct-due')), findsNothing);
    });

    testWidgets('a refused re-acceptance keeps the code open and says why', (tester) async {
      final w = SettingsWorld()..currentVersion = '1.3';
      await pumpSettings(
        tester,
        w,
        extra: {
          'POST /mentorship/mentors/me/code-of-conduct': (_) => refuse('Finish mentor training before you accept.'),
        },
      );
      await tapText(tester, 'Re-Accept');
      await tapText(tester, 'I Agree');
      expect(find.text('Finish mentor training before you accept.'), findsOneWidget);
      expect(find.text('ICR Mentor Code of Conduct · version 1.3'), findsOneWidget, reason: 'the sheet stays open');
    });

    testWidgets('coming back from My Mentor Profile reads the profile, its strength and the readiness again', (
      tester,
    ) async {
      final run = await pumpSettings(tester, SettingsWorld());
      expect(run.api.count('GET /mentorship/mentors/me'), 1);
      await tapKey(tester, 'open-mentor-profile');
      expect(run.api.count('GET /mentorship/mentors/me'), 2);
      expect(run.api.count('GET /mentorship/mentors/me/dashboard'), 2);
      expect(run.api.count('GET /mentorship/mentors/me/readiness'), 2);
    });

    testWidgets('a renewal due says so', (tester) async {
      await pumpSettings(tester, SettingsWorld()..renewalDue = true);
      expect(find.text('Your renewal is due. Please re-accept the code of conduct to stay listed.'), findsOneWidget);
    });

    testWidgets('How Mentees Find You names what the directory matches on and shows the directory', (tester) async {
      final run = await pumpSettings(tester, SettingsWorld());
      for (final t in ['Expertise', 'Cadence and Modes', 'Weekly Hours']) {
        expect(find.descendant(of: find.byKey(const ValueKey('settings-find')), matching: find.text(t)), findsOne);
      }
      await tapText(tester, 'See How You Appear');
      expect(run.links.sites, ['/mentorship/mentors']);
    });
  });

  // The first review of the tab against the website (10 Dec 2026, round 1: S1 to S9).
  group('review round 1', () {
    testWidgets('S1: re-accepting a renewal lists the mentor again; My Listing, the switch and the journey move too', (
      tester,
    ) async {
      final w = SettingsWorld(status: 'PAUSED')
        ..renewalDue = true
        ..pausedByRenewal = true;
      final run = await pumpSettings(tester, w);
      final listing = find.byKey(const ValueKey('settings-listing'));
      expect(find.descendant(of: listing, matching: find.text('Not Listed')), findsOne);
      expect(find.byKey(const ValueKey('taking-switch')), findsNothing);
      expect(step(tester, JourneyStage.preferences).done, isFalse);
      await tapText(tester, 'Re-Accept');
      await tapText(tester, 'I Agree');
      expect(run.api.bodyOf('POST /mentorship/mentors/me/code-of-conduct'), {'version': '1.2'});
      expect(find.text('Listed until 7 Dec 2028. Renewed by re-accepting the code of conduct.'), findsOne);
      expect(
        find.descendant(of: listing, matching: find.text('Live')),
        findsOne,
        reason: 'listed again',
      );
      expect(find.byKey(const ValueKey('taking-switch')), findsOne, reason: 'the switch comes with the listing');
      expect(find.text('You can take mentees once your profile is listed.'), findsNothing);
      expect(step(tester, JourneyStage.preferences).done, isTrue, reason: 'the journey moved on');
      expect(run.changed, isNotEmpty, reason: 'the page header is told');
    });

    testWidgets('S1: a save reads the readiness again, as the website does after a profile save', (tester) async {
      final run = await pumpSettings(tester, SettingsWorld());
      final before = run.api.count('GET /mentorship/mentors/me/readiness');
      await tapKey(tester, 'cadence-MONTHLY');
      await save(tester);
      expect(run.api.count('GET /mentorship/mentors/me/readiness'), before + 1);
    });

    testWidgets('S1: pull to refresh reads the code of conduct again too', (tester) async {
      // A phone's height: the pull that refreshes is a share of the screen.
      final run = await pumpSettings(tester, SettingsWorld(), height: 900);
      expect(run.api.count('GET /mentorship/code-of-conduct'), 1);
      // Pulled from a heading: lower down the list is a text box, whose own scroll would take the drag.
      await tester.fling(find.text('How You Mentor'), const Offset(0, 600), 1000);
      await settle(tester);
      expect(run.api.count('GET /mentorship/mentors/me'), 2, reason: 'the refresh ran');
      expect(run.api.count('GET /mentorship/code-of-conduct'), 2);
    });

    testWidgets('S1: coming back from My Mentor Profile tells the page, whose header reads the profile too', (
      tester,
    ) async {
      final run = await pumpSettings(tester, SettingsWorld());
      await tapKey(tester, 'open-mentor-profile');
      expect(run.api.count('GET /mentorship/mentors/me'), 2);
      expect(run.changed, ['changed']);
    });

    testWidgets('S2: My Time Zone is chosen from a list of real zones, searched by city, with no counter', (
      tester,
    ) async {
      final run = await pumpSettings(tester, SettingsWorld());
      expect(find.text('12/64'), findsNothing, reason: 'a time zone has no character count');
      await tapKey(tester, 'timezone');
      expect(find.byKey(const ValueKey('timezone-search')), findsOne);
      await tester.enterText(find.byKey(const ValueKey('timezone-search')), 'dubai');
      await tester.pump();
      expect(find.byKey(const ValueKey('timezone-option-Asia/Kolkata')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('timezone-option-Asia/Dubai')));
      await settle(tester);
      expect(find.byKey(const ValueKey('timezone-search')), findsNothing, reason: 'a choice closes the sheet');
      expect(find.descendant(of: find.byKey(const ValueKey('timezone')), matching: find.text('Asia/Dubai')), findsOne);
      expect(footer(tester), 'You have unsaved changes.');
      await save(tester);
      expect(run.api.bodyOf('PUT /mentorship/mentors/me'), {'timezone': 'Asia/Dubai'});
    });

    testWidgets('S2: a stored zone the API cannot read is flagged, and nothing saves until one is chosen', (
      tester,
    ) async {
      final run = await pumpSettings(tester, SettingsWorld()..timezone = 'Asia/Kolkatta');
      expect(find.text('Choose a time zone from the list, for example Asia/Kolkata.'), findsOne);
      expect(footer(tester), 'Fix the highlighted fields to save.');
      await tapKey(tester, 'cadence-MONTHLY');
      expect(saveButton(tester).onPressed, isNull);
      await tapKey(tester, 'timezone');
      await tester.enterText(find.byKey(const ValueKey('timezone-search')), 'kolkata');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('timezone-option-Asia/Kolkata')));
      await settle(tester);
      expect(find.text('Choose a time zone from the list, for example Asia/Kolkata.'), findsNothing);
      await save(tester);
      expect(run.api.bodyOf('PUT /mentorship/mentors/me'), {'cadence': 'MONTHLY', 'timezone': 'Asia/Kolkata'});
    });

    testWidgets('S2: an older spelling the API still reads is kept as it is, and the list ticks its current name', (
      tester,
    ) async {
      await pumpSettings(tester, SettingsWorld()..timezone = 'Asia/Calcutta');
      expect(footer(tester), 'Everything here is saved.');
      await tapKey(tester, 'timezone');
      await tester.enterText(find.byKey(const ValueKey('timezone-search')), 'kolkata');
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('timezone-option-Asia/Kolkata')),
          matching: find.byIcon(LucideIcons.check),
        ),
        findsOne,
      );
    });

    test('S2: the list is the zones the API reads, by their current names, A to Z, found by city', () {
      expect(timeZones, hasLength(419), reason: 'Node 20\'s 418 zones and UTC');
      expect(timeZones.toSet(), hasLength(timeZones.length), reason: 'no zone twice');
      expect(timeZones, [...timeZones]..sort(), reason: 'A to Z');
      for (final z in ['Asia/Kolkata', 'Asia/Dubai', 'Europe/London', 'America/New_York', 'Europe/Kyiv', 'UTC']) {
        expect(isTimeZone(z), isTrue, reason: z);
      }
      // Old spellings the API still reads: kept on a profile that holds one, offered under their current names.
      for (final (old, current) in [
        ('Asia/Calcutta', 'Asia/Kolkata'),
        ('Europe/Kiev', 'Europe/Kyiv'),
        ('Etc/UTC', 'UTC'),
      ]) {
        expect(isTimeZone(old), isTrue, reason: old);
        expect(timeZones, isNot(contains(old)));
        expect(currentTimeZoneName(old), current);
      }
      // A typo, a country, an offset and an abbreviation are not zone names on the list.
      for (final z in ['', 'Asia/Kolkatta', 'India', 'GMT+5:30', 'IST']) {
        expect(isTimeZone(z), isFalse, reason: z);
      }
      expect(timezoneProblem(''), 'Enter your time zone, for example Asia/Kolkata.');
      expect(timezoneProblem('Asia/Kolkatta'), 'Choose a time zone from the list, for example Asia/Kolkata.');
      expect(timezoneProblem(' Asia/Kolkata '), isNull);
      expect(filterTimeZones('new york'), ['America/New_York']);
      expect(filterTimeZones('KOLKATA'), ['Asia/Kolkata']);
      expect(filterTimeZones('  '), timeZones);
      expect(timeZoneLabel('America/New_York'), 'America/New York');
    });

    testWidgets('S3: Save Settings stays at the foot of the tab, under a hairline, wherever the form is scrolled', (
      tester,
    ) async {
      await pumpSettings(tester, SettingsWorld(), height: 700);
      final button = find.byKey(const ValueKey('settings-save-button'));
      expect(button.hitTestable(), findsOne, reason: 'in view before anything is scrolled');
      await tapKey(tester, 'cadence-MONTHLY');
      expect(footer(tester), 'You have unsaved changes.');
      expect(button.hitTestable(), findsOne, reason: 'in view right under How Often');
      expect(tester.getBottomLeft(button).dy, greaterThan(700 - 70), reason: 'at the foot of the screen');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -5000));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings-find')).hitTestable(), findsOne, reason: 'scrolled to the end');
      expect(button.hitTestable(), findsOne, reason: 'still in view at the end');
      final bar = find.byKey(const ValueKey('settings-save-bar'));
      final rule = find.byKey(const ValueKey('settings-save-rule'));
      expect(tester.getBottomLeft(rule).dy, tester.getTopLeft(bar).dy, reason: 'a hairline right above it');
      expect(tester.getSize(rule).height, 1);

      await pumpSettings(tester, SettingsWorld(hasProfile: false), height: 700);
      expect(find.byKey(const ValueKey('settings-save-button')), findsNothing, reason: 'nothing to save');
    });

    testWidgets('S4: the page asking for the week again scrolls back to it, on the same form', (tester) async {
      final host = await pumpSettingsHost(tester, SettingsWorld(), height: 700, focusSection: 'availability');
      final section = find.byKey(const ValueKey('settings-availability'), skipOffstage: false);
      expect(top(tester, section), lessThan(40));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('availability-note')), 'Evenings only');
      await tester.pump();
      expect(top(tester, section), greaterThan(300));
      host.focus('availability');
      await tester.pumpAndSettle();
      expect(top(tester, section), lessThan(40), reason: 'Manage Availability pressed again');
      expect(find.text('Evenings only', skipOffstage: false), findsOne, reason: 'the same form, with what was typed');
      expect(host.run.api.count('GET /mentorship/mentors/me'), 1, reason: 'nothing read again');
    });

    testWidgets('S5: an empty week draws no unavailable days, since any time can be asked for', (tester) async {
      await pumpSettings(tester, SettingsWorld()..blocks = []);
      expect(find.text('Not available'), findsNothing);
      for (final d in [1, 2, 3, 4, 5, 6, 0]) {
        expect(find.byKey(ValueKey('day-$d')), findsNothing);
      }
      expect(find.text('No hours set. Members can still ask you for a time, and you select it.'), findsOne);
      await tapKey(tester, 'add-window');
      await tester.tap(find.byKey(const ValueKey('pick-day-1')));
      await tester.pump();
      await tester.tap(find.text('Add Window'));
      await settle(tester);
      expect(find.byKey(const ValueKey('window-1-1080-1200')), findsOne);
      expect(find.text('Not available'), findsNWidgets(6), reason: 'with hours set, the other days are not bookable');
      expect(find.text('No hours set. Members can still ask you for a time, and you select it.'), findsNothing);
    });

    testWidgets('S6: section=availability jumps to the week once the profile is read, before the other reads answer', (
      tester,
    ) async {
      final holds = {
        for (final k in [
          'GET /mentorship/mentors/me/dashboard',
          'GET /mentorship/mentors/me/readiness',
          'GET /mentorship/code-of-conduct',
        ])
          k: Completer<void>(),
      };
      await pumpSettings(tester, SettingsWorld(), height: 700, focusSection: 'availability', holds: holds);
      expect(find.text('Weekly Availability', skipOffstage: false), findsOne, reason: 'the form is drawn');
      final section = find.byKey(const ValueKey('settings-availability'), skipOffstage: false);
      expect(top(tester, section), lessThan(40));
      for (final h in holds.values) {
        h.complete();
      }
      await settle(tester);
      expect(top(tester, section), lessThan(40), reason: 'and it stays there when they do');
    });

    testWidgets('S7: at most 20 expertise areas; with 20 chosen, another can be ticked only once one is unticked', (
      tester,
    ) async {
      final tree = [
        {
          'key': 'FACILITY_MANAGEMENT',
          'name': 'Facility Management',
          'active': true,
          'children': [
            for (var i = 1; i <= 24; i++)
              {'key': 'AREA_$i', 'name': 'Area $i', 'active': true, 'children': <Object?>[]},
          ],
        },
      ];
      final run = await pumpSettings(
        tester,
        SettingsWorld()..expertiseKeys = [for (var i = 1; i <= 20; i++) 'AREA_$i'],
        extra: {'GET /categories/tree': (_) => tree},
      );
      await tapKey(tester, 'expertise-choose');
      expect(find.text('Choose up to 20 areas.'), findsOne);
      bool ticked(String key) => tester
          .widget<Checkbox>(
            find.descendant(of: find.byKey(ValueKey('expertise-option-$key')), matching: find.byType(Checkbox)),
          )
          .value!;
      await tester.tap(find.byKey(const ValueKey('expertise-option-AREA_21')));
      await tester.pump();
      expect(ticked('AREA_21'), isFalse, reason: 'a 21st area is refused');
      await tester.tap(find.byKey(const ValueKey('expertise-option-AREA_1')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('expertise-option-AREA_21')));
      await tester.pump();
      expect(ticked('AREA_21'), isTrue);
      await tester.tap(find.text('Done'));
      await settle(tester);
      await save(tester);
      final keys = ((run.api.bodyOf('PUT /mentorship/mentors/me') as Map)['expertiseKeys'] as List).cast<String>();
      expect(keys, hasLength(20));
      expect(keys, contains('AREA_21'));
      expect(keys, isNot(contains('AREA_1')));
    });

    testWidgets('S8: the two helper sentences say "your", as the website does', (tester) async {
      await pumpSettings(tester, SettingsWorld());
      expect(find.text('Your weekly hours use this time zone. Also used to match you with nearby mentees.'), findsOne);
      expect(
        find.text(
          'Your usual Meet or Zoom room. New sessions use it unless a one-off link is given. Leave it empty to clear it.',
        ),
        findsOne,
      );
      expect(find.textContaining('My weekly hours'), findsNothing);
      expect(find.textContaining('My usual'), findsNothing);
    });

    testWidgets('S9: How Often reads Every Two Weeks, the website\'s words', (tester) async {
      await pumpSettings(tester, SettingsWorld());
      expect(
        find.descendant(of: find.byKey(const ValueKey('cadence-FORTNIGHTLY')), matching: find.text('Every Two Weeks')),
        findsOne,
      );
      expect(find.text('Fortnightly'), findsNothing);
    });
  });
}
