import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/widgets/title_bar.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_controller.dart' show FixTarget;
import 'package:icr_mobile/features/become_mentor/become_mentor_models.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';

import 'become_mentor_fakes.dart';
import 'helpers/fonts.dart';
import 'mentoring_fakes.dart';

Finder card(String k) => find.byKey(ValueKey('card-$k'));

/// The page's standing: the word beside its dot at the top (since the 7 Dec redesign; the banner is gone).
Finder statusIs(String word) =>
    find.descendant(of: find.byKey(const ValueKey('status-line')), matching: find.text(word));

/// No hint under List My Profile but the turned-down one (owner question Q2): the checklist and the held button say it.
void expectNoSubmitHint() => expect(find.byKey(const ValueKey('submit-hint')), findsNothing);
Finder inCard(String k, String text) => find.descendant(of: card(k), matching: find.text(text));

Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text, {int index = 0}) async {
  final f = find.text(text).at(index);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

/// Opens a section's sheet: its "+ Add" pill while it is empty, else its pencil ([button] names which the old card
/// carried; the sections since the 7 Dec redesign have one way in at a time).
Future<void> openCard(WidgetTester tester, String key, [String? button]) async {
  final f = [
    find.byKey(ValueKey('add-$key')),
    find.byKey(ValueKey('edit-$key')),
    find.byKey(ValueKey('plus-$key')),
  ].firstWhere((f) => f.evaluate().isNotEmpty, orElse: () => inCard(key, button ?? 'Add'));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

Future<void> enter(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(ValueKey(key)), text);
  await tester.pump();
}

/// Taps the sheet's own button (the last one drawn: the page behind it may carry the same word).
Future<void> tapSheetButton(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

Map<String, Object?> credential(String code, String status, {String? name}) => {
  'id': 'cr-$code',
  'code': code,
  'name': name ?? '$code credential',
  'status': status,
};

void main() {
  setUpAll(loadAppFonts);
  setUp(() => mentoringNow = () => DateTime(2026, 10, 26, 10));
  tearDown(() => mentoringNow = DateTime.now);

  group('who it is for, and the session', () {
    testWidgets('ICR\'s own operator is told why it is not theirs, and nothing is read', (tester) async {
      final w = MentorWorld(role: 'SUPER_ADMIN');
      final api = w.api();
      final auth = await signedInOver(tester, api);
      await pumpBecomeMentor(tester, w, api: api, auth: auth);
      expect(find.text('Access Denied'), findsOneWidget);
      expect(
        find.text(
          'Platform administrators run the mentorship programme rather than take part in it. The mentor console is under Admin → Trust & review.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('application')), findsNothing);
      expect(api.count('GET /mentorship/mentors/me'), 0);
      expect(api.count('GET /mentorship/mentors/me/readiness'), 0);
    });

    for (final role in ['PROFESSIONAL', 'BUYER', 'VENDOR', 'COMPANY_ADMIN', 'LEARNING_ADMIN', 'PARTNER_ADMIN']) {
      testWidgets('every role but the operator may open it ($role)', (tester) async {
        final w = MentorWorld(role: role);
        final api = w.api();
        final auth = await signedInOver(tester, api);
        await pumpBecomeMentor(tester, w, api: api, auth: auth);
        expect(find.text('Access Denied'), findsNothing);
        expect(find.byKey(const ValueKey('application')), findsOneWidget);
        expect(api.count('GET /mentorship/mentors/me'), 1);
      });
    }

    testWidgets('the first save creates the draft, and the session\'s mentor status catches up with it', (
      tester,
    ) async {
      final w = MentorWorld(role: 'BUYER');
      final api = w.api();
      final auth = await signedInOver(tester, api);
      expect(auth.user!.mentorStatus, isNull, reason: 'never applied: the drawer offers the application');
      await pumpBecomeMentor(tester, w, api: api, auth: auth);
      expect(api.count('GET /auth/me'), 1, reason: 'the session already agrees with "no profile"');
      await openCard(tester, 'bio', 'Add');
      await enter(tester, 'bio-text', 'I help facilities leads move from running a site to owning a portfolio.');
      await tapSheetButton(tester, 'Save');
      expect(api.count('GET /auth/me'), 2);
      expect(auth.user!.mentorStatus, 'DRAFT', reason: 'the drawer now leads to "My Mentor Profile"');
    });

    testWidgets('a second save does not ask the session again', (tester) async {
      final w = completeWorld();
      final api = w.api();
      final auth = await signedInOver(tester, api);
      await pumpBecomeMentor(tester, w, api: api, auth: auth);
      await openCard(tester, 'bio', 'Edit');
      await enter(
        tester,
        'bio-text',
        'I help facilities leads move from running a site to owning a portfolio, always.',
      );
      await tapSheetButton(tester, 'Save');
      expect(api.count('PUT /mentorship/mentors/me'), 1);
      expect(api.count('GET /auth/me'), 1);
    });

    testWidgets('submitting moves the session to listed', (tester) async {
      final w = completeWorld();
      final api = w.api();
      final auth = await signedInOver(tester, api);
      expect(auth.user!.mentorStatus, 'DRAFT');
      await pumpBecomeMentor(tester, w, api: api, auth: auth);
      await tapKey(tester, 'conduct-check');
      await tapKey(tester, 'submit');
      expect(auth.user!.mentorStatus, 'APPROVED');
    });

    testWidgets('withdrawing takes the session\'s status away, so the application is offered again', (tester) async {
      final w = completeWorld();
      final api = w.api();
      final auth = await signedInOver(tester, api);
      await pumpBecomeMentor(tester, w, api: api, auth: auth);
      await tapText(tester, 'Withdraw My Profile');
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Withdraw')));
      await settle(tester);
      expect(api.count('DELETE /mentorship/mentors/me'), 1);
      expect(auth.user!.mentorStatus, isNull);
    });

    testWidgets('a status a reviewer changed elsewhere is picked up on opening, once', (tester) async {
      final w = completeWorld(status: 'APPROVED')
        ..conductAccepted = true
        ..conductVersion = '2026.1';
      var asked = 0;
      final base = w.routes()['GET /auth/me']!;
      final api = w.api(
        extra: {
          // The first answer is the session as it was before the approval.
          'GET /auth/me': (o) => {
            ...base(o) as Map<String, Object?>,
            'mentorStatus': ++asked == 1 ? 'PENDING' : 'APPROVED',
          },
        },
      );
      final auth = await signedInOver(tester, api);
      expect(auth.user!.mentorStatus, 'PENDING');
      await pumpBecomeMentor(tester, w, api: api, auth: auth);
      expect(asked, 2);
      expect(auth.user!.mentorStatus, 'APPROVED');
    });
  });

  group('a member with no mentor profile yet', () {
    testWidgets('sees where to start: the draft status, three steps, and every line still needed', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld());
      expect(find.text('Become a Mentor'), findsOneWidget);
      expect(find.text('Profile Information'), findsOneWidget);
      expect(find.text('Mentoring Preferences'), findsOneWidget);
      expect(find.text('My ICR Profile'), findsNothing, reason: 'the website\'s group titles since 7 Dec');
      expect(statusIs('Draft'), findsOneWidget);
      expect(find.byKey(const ValueKey('banner-DRAFT')), findsNothing);
      expect(find.text('Not Started'), findsOneWidget);
      expect(find.text('0 of 3'), findsOneWidget);
      for (final line in [
        'Add your current role.',
        'Add your years in the profession.',
        'Add the languages you mentor in.',
        'Add at least one role to your professional experience.',
        'Describe your mentoring approach (minimum 100 characters).',
        'Add your areas of expertise to help mentees discover you.',
        'Select the types of mentees you’d like to mentor.',
      ]) {
        expect(find.text(line), findsOneWidget, reason: line);
      }
      expect(
        find.text('Add a profile photo. It is the first thing a mentee sees.'),
        findsNothing,
        reason: 'there is a photo',
      );
      expect(find.text('Still Missing from My Card'), findsNothing);
      expect(find.text('Still Needed to List My Profile'), findsOneWidget);
      expectNoSubmitHint();
      expect(tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed, isNull);
      // Nothing is read that needs a profile.
      expect(api.count('GET /mentorship/mentors/me/documents'), 0);
      expect(find.byKey(const ValueKey('card-documents')), findsNothing);
      expect(find.byKey(const ValueKey('card-listing')), findsNothing);
    });

    testWidgets('a missing photo is the first thing needed, and its line opens the profile\'s photo sheet', (
      tester,
    ) async {
      await pumpBecomeMentor(tester, MentorWorld(avatar: null));
      expect(find.text('Add a profile photo. It is the first thing a mentee sees.'), findsOneWidget);
      expect(find.byKey(const ValueKey('photo-line')), findsNothing, reason: 'the photo is in the profile\'s head');
      await tapText(tester, 'Add a profile photo. It is the first thing a mentee sees.');
      expect(find.byKey(const Key('photo.choose')), findsOneWidget);
    });

    testWidgets('a line of the checklist opens the sheet that fixes it', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld());
      await tapText(tester, 'Describe your mentoring approach (minimum 100 characters).');
      expect(find.byKey(const ValueKey('bio-text')), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      await tapText(tester, 'Add your current role.');
      expect(find.text('Edit Intro'), findsWidgets, reason: 'the profile\'s own Edit Intro holds the headline');
      expect(find.byKey(const Key('intro.headline')), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      await tapText(tester, 'Select the types of mentees you’d like to mentor.');
      expect(find.byKey(const ValueKey('audience-EARLY_CAREER')), findsOneWidget);
    });

    testWidgets('a load that fails says why, and Try again asks again', (tester) async {
      final w = MentorWorld();
      var fail = true;
      final (api, _) = await pumpBecomeMentor(
        tester,
        w,
        extra: {'GET /mentorship/mentors/me': (_) => fail ? refuse('The mentoring service is down.', status: 500) : ''},
      );
      expect(find.text('Unable to Load My Mentor Profile'), findsOneWidget);
      expect(find.text('The mentoring service is down.'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try Again'));
      await settle(tester);
      expect(find.text('Become a Mentor'), findsOneWidget);
      expect(api.count('GET /mentorship/mentors/me'), 2);
    });

    testWidgets('the bell opens the notifications', (tester) async {
      final (_, rec) = await pumpBecomeMentor(tester, MentorWorld());
      await tester.tap(find.byType(BellButton));
      await tester.pump();
      expect(rec.opened, ['bell']);
    });

    testWidgets('pulling down reads it all again', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld(), height: 1800);
      await tester.fling(find.byType(ListView).first, const Offset(0, 500), 1000);
      await settle(tester);
      expect(api.count('GET /mentorship/mentors/me'), 2);
      expect(api.count('GET /mentorship/mentors/me/readiness'), 2);
      // The checklist's person and the profile's head read it, each once a pull.
      expect(api.count('GET /users/me/profile'), 4);
      expect(api.count('GET /profile/education'), 2);
    });
  });

  group('Mentoring Approach', () {
    testWidgets('the first save creates the draft, as paragraphs stored as HTML', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld());
      await openCard(tester, 'bio', 'Add');
      expect(
        find.text('Minimum 100 characters required to submit. Use blank lines to separate paragraphs.'),
        findsOneWidget,
      );
      await enter(tester, 'bio-text', 'Hello\n\nWorld');
      expect(
        find.text('Minimum 100 characters required to submit. Use blank lines to separate paragraphs.'),
        findsOneWidget,
        reason: 'the running count is the checklist\'s, as on the website',
      );
      await tapSheetButton(tester, 'Save');
      expect(api.bodyOf('PUT /mentorship/mentors/me'), {'bioHtml': '<p>Hello</p><p>World</p>'});
      expect(find.text('Saved.'), findsOneWidget);
      expect(find.text('My Mentor Profile'), findsOneWidget, reason: 'there is a profile now');
      expect(find.text('Hello\n\nWorld'), findsOneWidget);
      expect(find.byKey(const ValueKey('card-documents')), findsOneWidget, reason: 'a profile can hold documents');
    });

    testWidgets('a hundred characters turns the minimum into the paragraph hint, and the need disappears', (
      tester,
    ) async {
      await pumpBecomeMentor(tester, MentorWorld());
      await openCard(tester, 'bio', 'Add');
      await enter(tester, 'bio-text', 'a' * 100);
      expect(find.text('Use blank lines to separate paragraphs.'), findsOneWidget);
    });

    testWidgets('emptying it sends null, and a draft may be saved at any length under the limit', (tester) async {
      final w = MentorWorld(withProfile: true)..profile!['bioHtml'] = '<p>Short.</p>';
      final (api, _) = await pumpBecomeMentor(tester, w);
      await openCard(tester, 'bio', 'Edit');
      expect(find.text('Short.'), findsWidgets);
      await enter(tester, 'bio-text', '');
      await tapSheetButton(tester, 'Save');
      expect(api.bodyOf('PUT /mentorship/mentors/me'), {'bioHtml': null});
    });

    testWidgets('over 20,000 characters is refused here, as the API refuses it, and nothing is sent', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld());
      await openCard(tester, 'bio', 'Add');
      await enter(tester, 'bio-text', 'a' * 20001);
      await tapSheetButton(tester, 'Save');
      expect(find.text('Your mentoring approach is too long. Keep it under 20,000 characters.'), findsOneWidget);
      expect(api.count('PUT /mentorship/mentors/me'), 0);
    });

    testWidgets('a refusal stays in the sheet, with what was typed', (tester) async {
      final w = MentorWorld()..refusals['PUT me'] = refuse('We could not save your profile. Try again.');
      final (api, _) = await pumpBecomeMentor(tester, w);
      await openCard(tester, 'bio', 'Add');
      await enter(tester, 'bio-text', 'My own words');
      await tapSheetButton(tester, 'Save');
      expect(find.text('We could not save your profile. Try again.'), findsOneWidget);
      expect(find.text('My own words'), findsOneWidget);
      await tapSheetButton(tester, 'Save');
      expect(api.count('PUT /mentorship/mentors/me'), 2);
      expect(find.text('Saved.'), findsOneWidget);
    });
  });

  group('Expertise', () {
    testWidgets('areas are searched and chosen from the 24 domains, topics are typed', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld());
      await openCard(tester, 'expertise', 'Add');
      expect(find.text('0 selected, up to 12.'), findsOneWidget);
      await enter(tester, 'option-search', 'facil');
      expect(find.byKey(const ValueKey('option-Facility Management')), findsOneWidget);
      expect(find.byKey(const ValueKey('option-Vendor Management')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('option-Facility Management')));
      await tester.pump();
      expect(find.text('1 selected, up to 12.'), findsOneWidget);
      await enter(tester, 'topic-text', 'Managing your first team');
      await tester.tap(find.text('Add').last);
      await tester.pump();
      expect(find.byKey(const ValueKey('chip-Managing your first team')), findsOneWidget);
      await enter(tester, 'topic-text', 'managing YOUR first team');
      await tester.tap(find.text('Add').last);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('chip-managing YOUR first team')),
        findsNothing,
        reason: 'a duplicate is ignored',
      );
      await tapSheetButton(tester, 'Save');
      expect(api.bodyOf('PUT /mentorship/mentors/me'), {
        'competencies': ['Facility Management'],
        'topics': ['Managing your first team'],
      });
      expect(find.text('Facility Management'), findsOneWidget);
      expect(find.text('Managing your first team'), findsOneWidget);
    });

    testWidgets('no more than twelve areas can be chosen', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld());
      await openCard(tester, 'expertise', 'Add');
      for (final d in competencyDomains.take(12)) {
        final f = find.byKey(ValueKey('option-$d'));
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pump();
      }
      expect(find.text('12 of 12 selected. This is the maximum.'), findsOneWidget);
      final thirteenth = find.byKey(ValueKey('option-${competencyDomains[12]}'));
      await tester.ensureVisible(thirteenth);
      await tester.tap(thirteenth, warnIfMissed: false);
      await tester.pump();
      expect(find.text('12 of 12 selected. This is the maximum.'), findsOneWidget);
    });

    testWidgets('a topic can be taken away again, and at most twelve are held', (tester) async {
      final w = MentorWorld(withProfile: true)..profile!['topics'] = [for (var i = 0; i < 12; i++) 'Topic $i'];
      final (api, _) = await pumpBecomeMentor(tester, w);
      await openCard(tester, 'expertise', 'Edit');
      expect(find.text('Maximum reached (12).'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Remove Topic 3'));
      await tester.tap(find.byTooltip('Remove Topic 3'));
      await tester.pump();
      await tapSheetButton(tester, 'Save');
      final topics = (api.bodyOf('PUT /mentorship/mentors/me') as Map)['topics'] as List;
      expect(topics, hasLength(11));
      expect(topics, isNot(contains('Topic 3')));
    });
  });

  group('Who You Mentor', () {
    testWidgets('audiences are kept in the enum\'s order, and roles are picked from ICR\'s titles or typed', (
      tester,
    ) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld());
      await openCard(tester, 'audience', 'Choose');
      await tester.tap(find.byKey(const ValueKey('audience-PEOPLE_LEADER')));
      await tester.tap(find.byKey(const ValueKey('audience-EARLY_CAREER')));
      await tester.pump();
      await enter(tester, 'role-text', 'facil');
      expect(find.byKey(const ValueKey('suggest-Facility Manager')), findsOneWidget);
      expect(find.byKey(const ValueKey('suggest-Facilities Head')), findsOneWidget);
      expect(find.byKey(const ValueKey('suggest-Energy Manager')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('suggest-Facility Manager')));
      await tester.pump();
      await enter(tester, 'role-text', 'Portfolio Lead');
      await tester.tap(find.text('Add').last);
      await tester.pump();
      await tapSheetButton(tester, 'Save');
      expect(api.bodyOf('PUT /mentorship/mentors/me'), {
        'targetAudiences': ['EARLY_CAREER', 'PEOPLE_LEADER'],
        'targetRoles': ['Facility Manager', 'Portfolio Lead'],
      });
      expect(find.text('Early Career'), findsOneWidget);
      expect(find.text('People Leader'), findsOneWidget);
      expect(find.text('Portfolio Lead'), findsOneWidget);
    });

    testWidgets('ticking a box off removes it, and eight roles are the most', (tester) async {
      final w = MentorWorld(withProfile: true)
        ..profile!['targetAudiences'] = ['EARLY_CAREER', 'RETURNER']
        ..profile!['targetRoles'] = [for (var i = 0; i < 8; i++) 'Role $i'];
      final (api, _) = await pumpBecomeMentor(tester, w);
      await openCard(tester, 'audience', 'Edit');
      expect(find.text('Maximum reached (8).'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('audience-EARLY_CAREER')));
      await tester.pump();
      await tapSheetButton(tester, 'Save');
      expect((api.bodyOf('PUT /mentorship/mentors/me') as Map)['targetAudiences'], ['RETURNER']);
    });
  });

  group('Availability', () {
    testWidgets('opened to fix "Say when you are free", the page lands on the availability form', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld(withProfile: true), fix: FixTarget.availability);
      expect(find.byKey(const ValueKey('availability-note')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cadence-WEEKLY')));
      await enter(tester, 'availability-note', 'Weekday evenings after 7pm IST');
      await tapSheetButton(tester, 'Save');
      final body = api.bodyOf('PUT /mentorship/mentors/me') as Map;
      expect(body['cadence'], 'WEEKLY');
      expect(body['availabilityNote'], 'Weekday evenings after 7pm IST');
    });
    testWidgets('how you meet, how often and when you are free are saved as the API takes them (no mentee count: '
        'the portal keeps no limit)', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld(withProfile: true));
      expect(find.text('Mentees at a time'), findsNothing);
      await openCard(tester, 'availability', 'Edit');
      expect(find.byKey(const ValueKey('capacity-slider')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('mode-PHONE')));
      await tester.tap(find.byKey(const ValueKey('cadence-WEEKLY')));
      await enter(tester, 'availability-note', 'Weekday evenings after 7pm IST');
      await tapSheetButton(tester, 'Save');
      final body = api.bodyOf('PUT /mentorship/mentors/me') as Map;
      expect(body.containsKey('capacity'), isFalse);
      expect(body['preferredModes'], ['VIDEO', 'PHONE']);
      expect(body['cadence'], 'WEEKLY');
      expect(body['availabilityNote'], 'Weekday evenings after 7pm IST');
      expect(find.text('Video Call · Phone'), findsOneWidget);
      expect(find.text('Weekly'), findsOneWidget);
    });

    testWidgets('a cadence is cleared by tapping it again, and an emptied note is sent as null', (tester) async {
      final w = MentorWorld(withProfile: true)
        ..profile!['cadence'] = 'MONTHLY'
        ..profile!['availabilityNote'] = 'Saturdays';
      final (api, _) = await pumpBecomeMentor(tester, w);
      await openCard(tester, 'availability', 'Edit');
      await tester.tap(find.byKey(const ValueKey('cadence-MONTHLY')));
      await tester.pump();
      await enter(tester, 'availability-note', '   ');
      await tapSheetButton(tester, 'Save');
      final body = api.bodyOf('PUT /mentorship/mentors/me') as Map;
      expect(body['cadence'], isNull);
      expect(body.containsKey('cadence'), isTrue, reason: 'null is sent so the API clears it');
      expect(body['availabilityNote'], isNull);
    });

    testWidgets('a note over 280 characters is refused with the API\'s words, and nothing is sent', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld(withProfile: true));
      await openCard(tester, 'availability', 'Edit');
      await enter(tester, 'availability-note', 'a' * 281);
      expect(find.text('281 / 280'), findsOneWidget);
      await tapSheetButton(tester, 'Save');
      expect(find.text('Keep “Preferred Days & Times” to 280 characters.'), findsOneWidget);
      expect(api.count('PUT /mentorship/mentors/me'), 0);
    });
  });

  group('Weekly Hours', () {
    testWidgets('they cannot be set before there is a profile: they belong to it', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld());
      expect(find.text('Save any section above first. Your hours belong to your mentor profile.'), findsOneWidget);
      expect(inCard('hours', 'Set Hours'), findsNothing, reason: 'there is no button to press yet');
    });

    testWidgets('a window is added to a day, saved as minutes after midnight, and listed Monday first', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld(withProfile: true));
      expect(
        find.text('No weekly hours set. A mentee asks you for a time instead of selecting a free one.'),
        findsOneWidget,
      );
      await openCard(tester, 'hours', 'Set Hours');
      await tapKey(tester, 'add-window-2');
      await tapKey(tester, 'add-window-0');
      expect(find.text('2 of 21 windows'), findsOneWidget);
      await tapSheetButton(tester, 'Save Hours');
      expect(api.bodyOf('PUT /mentorship/mentors/me/availability'), {
        'blocks': [
          {'weekday': 2, 'startMin': 1080, 'endMin': 1170},
          {'weekday': 0, 'startMin': 1080, 'endMin': 1170},
        ],
      });
      expect(find.text('Hours saved.'), findsOneWidget);
      final lines = [for (final t in tester.widgetList<Text>(find.byType(Text))) t.data ?? ''];
      final tuesday = lines.indexWhere((l) => l.startsWith('Tuesday'));
      final sunday = lines.indexWhere((l) => l.startsWith('Sunday'));
      expect(tuesday, greaterThan(-1));
      expect(sunday, greaterThan(tuesday), reason: 'the week reads Monday to Sunday');
      expect(find.text('Tuesday  6:00 PM – 7:30 PM'), findsOneWidget);
    });

    testWidgets('two windows on a day must not overlap, and a window must end after it starts', (tester) async {
      final w = MentorWorld(withProfile: true)
        ..profile!['availabilityBlocks'] = [
          {'weekday': 2, 'startMin': 1080, 'endMin': 1230},
        ];
      final (api, _) = await pumpBecomeMentor(tester, w);
      expect(find.text('Tuesday  6:00 PM – 8:30 PM'), findsOneWidget);
      await openCard(tester, 'hours', 'Edit Hours');
      await tapKey(tester, 'add-window-2');
      await tester.tap(find.byKey(const ValueKey('start-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('8:00 PM').last);
      await tester.pumpAndSettle();
      await tapSheetButton(tester, 'Save Hours');
      expect(find.text('Windows on the same day must not overlap.'), findsOneWidget);
      expect(api.count('PUT /mentorship/mentors/me/availability'), 0);

      await tester.tap(find.byKey(const ValueKey('end-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5:00 PM').last);
      await tester.pumpAndSettle();
      await tapSheetButton(tester, 'Save Hours');
      expect(find.text('Each window must end after it starts.'), findsOneWidget);
      expect(api.count('PUT /mentorship/mentors/me/availability'), 0);
    });

    testWidgets(
      'a window can be removed, all of them can (the API clears the hours), and the API\'s refusal stays in the sheet',
      (tester) async {
        final w = MentorWorld(withProfile: true)
          ..profile!['availabilityBlocks'] = [
            {'weekday': 1, 'startMin': 600, 'endMin': 720},
          ]
          ..refusals['hours'] = refuse('Create a mentor profile first.', status: 404);
        final (api, _) = await pumpBecomeMentor(tester, w);
        await openCard(tester, 'hours', 'Edit Hours');
        await tapKey(tester, 'remove-window-0');
        expect(find.text('0 of 21 windows'), findsOneWidget);
        await tapSheetButton(tester, 'Save Hours');
        expect(find.text('Create a mentor profile first.'), findsOneWidget);
        await tapSheetButton(tester, 'Save Hours');
        expect(api.bodyOf('PUT /mentorship/mentors/me/availability'), {'blocks': <Object?>[]});
      },
    );
  });

  group('Certifications', () {
    MentorWorld withCredentials() => MentorWorld(withProfile: true)
      ..credentials = [
        credential('CFMP', 'VERIFIED', name: 'Certified Facility Management Professional'),
        credential('CCREA', 'SELF_DECLARED'),
        credential('OLD', 'REJECTED'),
        {'id': 'cr-x', 'code': null, 'name': 'A credential with no short code', 'status': 'VERIFIED'},
      ];

    testWidgets(
      'are picked from what the member holds, never typed; a rejected or code-less credential is not offered',
      (tester) async {
        final (api, rec) = await pumpBecomeMentor(tester, withCredentials());
        // Empty, the section shows only its "+ Add" (owner, 7 Dec 2026: one way to add at a time).
        expect(find.textContaining('Optional. Show the certifications'), findsNothing);
        expect(find.byKey(const ValueKey('add-certifications')), findsOneWidget);
        await openCard(tester, 'certifications', 'Choose');
        // The sheet says "My", never "Your", as the same page's "Still Missing from My Card" does.
        expect(find.text('Featured Certifications'), findsOneWidget);
        expect(find.text('Certifications on My Card', skipOffstage: false), findsOneWidget);
        expect(find.textContaining('Your Card', skipOffstage: false), findsNothing);
        expect(find.byKey(const ValueKey('cert-CFMP')), findsOneWidget);
        expect(find.text('CFMP · verified'), findsOneWidget);
        expect(find.byKey(const ValueKey('cert-CCREA')), findsOneWidget);
        expect(find.byKey(const ValueKey('cert-OLD')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('cert-CFMP')));
        await tester.pump();
        await tapSheetButton(tester, 'Save');
        expect(api.bodyOf('PUT /mentorship/mentors/me'), {
          'certifications': ['CFMP'],
        });
        // A credential the member holds reads "CODE · label", as the website's chip does.
        expect(find.text('CFMP · Certified Facility Management Professional'), findsOneWidget);
        expect(rec.sites, isEmpty);
      },
    );

    testWidgets('Manage my credentials opens the profile\'s credentials page on the website', (tester) async {
      final (_, rec) = await pumpBecomeMentor(tester, withCredentials());
      await openCard(tester, 'certifications', 'Choose');
      await tester.tap(find.text('Manage My Credentials'));
      await tester.pump();
      expect(rec.sites, ['/profile?tab=credentials&code=1']);
      // Back from that page, the page reads itself again (P01-R2): let it finish.
      await settle(tester);
    });

    testWidgets('a code the member no longer holds stays visible, blocks the save, and is removed first', (
      tester,
    ) async {
      final w = withCredentials()..profile!['certifications'] = ['CFMP', 'GONE'];
      final (api, _) = await pumpBecomeMentor(tester, w);
      expect(
        find.text('Remove GONE from your certifications (no longer on your profile).'),
        findsOneWidget,
        reason: 'the checklist names it',
      );
      expect(find.textContaining('GONE is no longer on your profile. Remove it before you submit.'), findsOneWidget);
      await openCard(tester, 'certifications', 'Edit');
      expect(find.byKey(const ValueKey('stale-GONE')), findsOneWidget);
      await tapSheetButton(tester, 'Save');
      expect(find.text('GONE is no longer on your profile. Remove it to save.'), findsWidgets);
      expect(api.count('PUT /mentorship/mentors/me'), 0);
      await tester.tap(find.byTooltip('Remove GONE'));
      await tester.pump();
      await tapSheetButton(tester, 'Save');
      expect(api.bodyOf('PUT /mentorship/mentors/me'), {
        'certifications': ['CFMP'],
      });
    });
  });

  group('The code of conduct', () {
    const declaration =
        'I confirm these details are true, and I have read and accepted the ICR Mentor Code of Conduct (version 2026.1) and agree to comply with applicable ICR mentoring policies.';
    const agreement =
        'I have read and accepted the ICR Mentor Code of Conduct (version 2026.1) and agree to comply with applicable ICR mentoring policies.';
    CheckboxListTile box(WidgetTester tester) =>
        tester.widget<CheckboxListTile>(find.byKey(const ValueKey('conduct-check')));

    testWidgets(
      'while the application can be sent it is one declaration beside Submit, and it waits until nothing is needed',
      (tester) async {
        final (api, _) = await pumpBecomeMentor(tester, MentorWorld());
        expect(find.text(declaration), findsOneWidget);
        expect(box(tester).onChanged, isNull, reason: 'a role, a bio and more are still needed');
        expectNoSubmitHint();
        await tapKey(tester, 'conduct-check');
        expect(box(tester).value, isFalse);
        expect(api.count('POST /mentorship/mentors/me/code-of-conduct'), 0);
        expect(find.text('Tick this to send your profile for review.'), findsNothing);
      },
    );

    testWidgets('once nothing is needed the tick is given with no write: it is recorded when Submit sends it', (
      tester,
    ) async {
      final (api, _) = await pumpBecomeMentor(tester, completeWorld());
      expect(box(tester).onChanged, isNotNull);
      expect(box(tester).value, isFalse);
      expectNoSubmitHint();
      await tapKey(tester, 'conduct-check');
      expect(box(tester).value, isTrue);
      expectNoSubmitHint();
      expect(api.count('POST /mentorship/mentors/me/code-of-conduct'), 0, reason: 'nothing is written until Submit');
      expect(api.count('PUT /mentorship/mentors/me'), 0);
      await tapKey(tester, 'conduct-check');
      expect(box(tester).value, isFalse, reason: 'it can be taken back before sending');
      expectNoSubmitHint();
    });

    testWidgets('the whole code can be read, and "I agree" ticks the same declaration (nothing is written)', (
      tester,
    ) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld(withProfile: true));
      await tapKey(tester, 'read-conduct');
      expect(find.text('ICR Mentor Code of Conduct · version 2026.1'), findsOneWidget);
      expect(find.text('My Commitment as an ICR Mentor'), findsOneWidget);
      expect(find.text('Your Commitment as an ICR Mentor'), findsNothing);
      expect(find.text('1. I am volunteering'), findsOneWidget);
      expect(find.text('3. I will keep it confidential'), findsOneWidget);
      await tapSheetButton(tester, 'I Agree');
      expect(api.count('POST /mentorship/mentors/me/code-of-conduct'), 0);
      expect(box(tester).value, isTrue);
      expect(find.text('1 of 3'), findsOneWidget, reason: 'the declaration is given; the profile is not done');
      expect(
        tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed,
        isNull,
        reason: 'what is still needed holds Submit back, as the website does',
      );
    });

    testWidgets('a listed mentor behind on the current code accepts it here, and it is recorded at once', (
      tester,
    ) async {
      final (api, _) = await pumpBecomeMentor(tester, completeWorld(status: 'APPROVED'));
      expect(find.text(agreement), findsOneWidget);
      expect(find.byKey(const ValueKey('submit')), findsNothing);
      await tapKey(tester, 'conduct-check');
      expect(api.bodyOf('POST /mentorship/mentors/me/code-of-conduct'), {'version': '2026.1'});
      expect(find.text('Agreed. Thank you.'), findsOneWidget);
      expect(find.text('Accepted · 2026.1'), findsOneWidget);
      expect(find.byKey(const ValueKey('conduct-check')), findsNothing, reason: 'it is agreed once');
    });

    testWidgets('the same agreement from the sheet, and a sheet for one who has agreed only closes', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, completeWorld(status: 'PAUSED'));
      await tapKey(tester, 'read-conduct');
      await tapSheetButton(tester, 'I Agree');
      expect(api.count('POST /mentorship/mentors/me/code-of-conduct'), 1);
      expect(find.text('Agreed. Thank you.'), findsOneWidget);
      await tapKey(tester, 'read-conduct');
      expect(find.text('You have agreed to this version.'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('a version that is no longer current is refused, in the API\'s words', (tester) async {
      final w = completeWorld(status: 'APPROVED')
        ..refusals['conduct'] = refuse('That is not the current code of conduct (2026.2). Reload and read it again.');
      await pumpBecomeMentor(tester, w);
      await tapKey(tester, 'conduct-check');
      expect(find.text('That is not the current code of conduct (2026.2). Reload and read it again.'), findsOneWidget);
      expect(box(tester).value, isFalse);
    });

    testWidgets('the box waits until the code has loaded', (tester) async {
      await pumpBecomeMentor(
        tester,
        completeWorld(),
        extra: {'GET /mentorship/code-of-conduct': (_) => refuse('Unavailable.', status: 503)},
      );
      expect(
        find.text(
          'I confirm these details are true, and I have read and accepted the ICR Mentor Code of Conduct and agree to comply with applicable ICR mentoring policies.',
        ),
        findsOneWidget,
      );
      expect(box(tester).onChanged, isNull);
      await tapKey(tester, 'read-conduct');
      expect(find.text('Unavailable.'), findsOneWidget);
    });
  });

  group('Submitting', () {
    testWidgets('a complete application is held back only by the declaration, then is listed at once carrying it', (
      tester,
    ) async {
      final (api, _) = await pumpBecomeMentor(tester, completeWorld());
      expect(find.text('Still Needed to List My Profile'), findsNothing);
      expect(
        find.text('1 of 3'),
        findsOneWidget,
        reason: 'the profile is done; the declaration and the listing are not',
      );
      expectNoSubmitHint();
      expect(tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed, isNull);
      await tapKey(tester, 'conduct-check');
      expect(find.text('2 of 3'), findsOneWidget);
      expect(tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed, isNotNull);
      await tapKey(tester, 'submit');
      expect(api.count('POST /mentorship/mentors/me/submit'), 1);
      expect(api.bodyOf('POST /mentorship/mentors/me/submit'), {
        'conductVersion': '2026.1',
      }, reason: 'the declaration travels with the application');
      expect(api.count('POST /mentorship/mentors/me/code-of-conduct'), 0, reason: 'the acceptance is the same write');
      expect(
        find.text('Your profile is live. Members can now find you in the mentor directory.'),
        findsOneWidget,
        reason: 'nobody at ICR reviews it first',
      );
      expect(statusIs('Listed'), findsOneWidget);
      expect(find.byKey(const ValueKey('submit')), findsNothing, reason: 'it is listed');
      expect(find.text('Listed in the Directory'), findsOneWidget);
      expect(find.textContaining('ICR Review'), findsNothing, reason: 'there is no review step');
      expect(find.text('Accepted · 2026.1'), findsOneWidget, reason: 'the submission recorded the acceptance');
    });

    testWidgets('the application is the member\'s own: My Application, My Profile (no Check and List)', (tester) async {
      await pumpBecomeMentor(tester, completeWorld());
      expect(find.text('Check and List'), findsNothing, reason: 'the website removed it on 10 Dec');
      expect(find.text('Check and Submit'), findsNothing);
      expect(find.text('My Application'), findsOneWidget);
      expect(find.text('Your Application'), findsNothing);
      expect(
        find.descendant(of: find.byKey(const ValueKey('application')), matching: find.text('My Profile')),
        findsOneWidget,
      );
      expect(find.text('Your Profile'), findsNothing);
      // The fields' own lines keep the website's words.
      expect(find.text('List My Profile'), findsOneWidget);
    });

    testWidgets('a listed profile missing something on its card says so as "Missing from My Card"', (tester) async {
      final w = completeWorld(status: 'APPROVED')
        ..conductAccepted = true
        ..conductVersion = '2026.1'
        ..languages = [];
      await pumpBecomeMentor(tester, w);
      expect(find.text('Still Missing from My Card'), findsOneWidget);
      expect(find.text('Still Missing from Your Card'), findsNothing);
      expect(
        find.text('Still Needed to List My Profile'),
        findsNothing,
        reason: 'there is no submit on a listed profile',
      );
      expect(find.text('Add the languages you mentor in.'), findsOneWidget);
    });

    testWidgets('a submission ICR holds says only that it is not listed yet, never why', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, completeWorld()..heldByIcr = true);
      expect(find.text('List My Profile'), findsOneWidget);
      await tapKey(tester, 'conduct-check');
      expectNoSubmitHint();
      await tapKey(tester, 'submit');
      expect(api.count('POST /mentorship/mentors/me/submit'), 1);
      expect(
        find.text('Thank you. Your profile is not listed yet. We will let you know as soon as it is.'),
        findsOneWidget,
      );
      expect(statusIs('Being Checked'), findsOneWidget);
      expect(find.textContaining('taking a look'), findsNothing, reason: 'nobody at ICR reviews a profile');
      expect(find.byKey(const ValueKey('submit')), findsNothing, reason: 'it is with ICR');
      expect(find.text('Being Checked'), findsNWidgets(2), reason: 'the head and the application');
      expect(find.text('Not Listed Yet'), findsOneWidget);
      expect(find.textContaining('safeguarding'), findsNothing, reason: 'the person a concern is about is never told');
      expect(find.textContaining('turned'), findsNothing);
    });

    testWidgets('the API\'s refusal at submit is shown as it words it, and the application stays a draft', (
      tester,
    ) async {
      final w = completeWorld()
        ..refusals['submit'] = refuse('Add your current role. Say a little more about how you mentor.');
      final (api, _) = await pumpBecomeMentor(tester, w);
      await tapKey(tester, 'conduct-check');
      await tapKey(tester, 'submit');
      expect(find.text('Add your current role. Say a little more about how you mentor.'), findsOneWidget);
      expect(statusIs('Draft'), findsOneWidget);
      expect(tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed, isNotNull);
      expect(
        tester.widget<CheckboxListTile>(find.byKey(const ValueKey('conduct-check'))).value,
        isTrue,
        reason: 'the tick stays until the application has gone',
      );
      await tapKey(tester, 'submit');
      expect(api.count('POST /mentorship/mentors/me/submit'), 2);
    });

    testWidgets('a code of conduct that moved on is refused at submit, in the API\'s words', (tester) async {
      final w = completeWorld()
        ..refusals['submit'] = refuse('That is not the current code of conduct (2026.2). Reload and read it again.');
      await pumpBecomeMentor(tester, w);
      await tapKey(tester, 'conduct-check');
      await tapKey(tester, 'submit');
      expect(find.text('That is not the current code of conduct (2026.2). Reload and read it again.'), findsOneWidget);
      expect(statusIs('Draft'), findsOneWidget);
    });

    testWidgets('saving what the checklist names makes the line go away and the application ready to tick', (
      tester,
    ) async {
      final w = completeWorld()
        ..conductAccepted = true
        ..conductVersion = '2026.1'
        ..profile!['targetAudiences'] = <String>[];
      await pumpBecomeMentor(tester, w);
      expect(find.text('Select the types of mentees you’d like to mentor.'), findsOneWidget);
      expect(tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed, isNull);
      expect(
        tester.widget<CheckboxListTile>(find.byKey(const ValueKey('conduct-check'))).onChanged,
        isNull,
        reason: 'the declaration waits for the profile',
      );
      await tapText(tester, 'Select the types of mentees you’d like to mentor.');
      await tester.tap(find.byKey(const ValueKey('audience-WORKING_PROFESSIONAL')));
      await tester.pump();
      await tapSheetButton(tester, 'Save');
      expect(find.text('Select the types of mentees you’d like to mentor.'), findsNothing);
      expect(tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed, isNull, reason: 'untick');
      await tapKey(tester, 'conduct-check');
      expect(tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed, isNotNull);
    });

    testWidgets('a sent-back application is declared again, even with the code already on record', (tester) async {
      final w = completeWorld(status: 'REJECTED')
        ..conductAccepted = true
        ..conductVersion = '2026.1';
      final (api, _) = await pumpBecomeMentor(tester, w);
      expect(find.text('Submit Again'), findsOneWidget);
      expect(tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed, isNull);
      await tapKey(tester, 'conduct-check');
      expect(
        find.text('ICR turned this profile down, so the team will look at it again before it is listed.'),
        findsOneWidget,
      );
      await tapKey(tester, 'submit');
      expect(api.bodyOf('POST /mentorship/mentors/me/submit'), {'conductVersion': '2026.1'});
      // A turned-down profile's resubmission is the one ICR looks at again before it is listed.
      expect(statusIs('Being Checked'), findsOneWidget);
    });
  });

  group('Where the application stands', () {
    testWidgets('turned down: ICR\'s note verbatim, and the way to submit again', (tester) async {
      final w = completeWorld(status: 'REJECTED')
        ..conductAccepted = true
        ..conductVersion = '2026.1'
        ..profile!['reviewNote'] = 'Please add a recent photo and say more about the sectors you know best.';
      await pumpBecomeMentor(tester, w);
      expect(statusIs('Turned Down'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('review-note')),
          matching: find.textContaining('Please add a recent photo and say more about the sectors you know best.'),
        ),
        findsOneWidget,
      );
      expect(find.text('Turned Down'), findsWidgets);
      expect(find.text('Submit Again'), findsOneWidget);
    });

    testWidgets('turned down with no note says changes were asked for', (tester) async {
      await pumpBecomeMentor(tester, completeWorld(status: 'REJECTED'));
      expect(find.textContaining('ICR turned this profile down and asked for changes.'), findsOneWidget);
    });

    testWidgets('listed: no submit, the way to the public profile, and the steps are done', (tester) async {
      final w = completeWorld(status: 'APPROVED')
        ..conductAccepted = true
        ..conductVersion = '2026.1';
      final (_, rec) = await pumpBecomeMentor(tester, w);
      expect(statusIs('Listed'), findsOneWidget);
      expect(find.text('3 of 3'), findsOneWidget);
      expect(find.text('Listed in the Directory'), findsOneWidget);
      expect(find.byKey(const ValueKey('submit')), findsNothing);
      await tapText(tester, 'View Public Profile');
      expect(rec.opened, ['mentor:mp-kiran']);
    });

    testWidgets('paused by ICR: hidden from the directory, mentorships unaffected', (tester) async {
      final w = completeWorld(status: 'PAUSED')
        ..conductAccepted = true
        ..conductVersion = '2026.1';
      await pumpBecomeMentor(tester, w);
      expect(statusIs('Paused'), findsOneWidget);
      expect(find.text('View Public Profile'), findsNothing, reason: 'it is not on the directory');
    });

    testWidgets('a listing due for renewal says when it runs out', (tester) async {
      final w = completeWorld(status: 'APPROVED')
        ..conductAccepted = true
        ..conductVersion = '2026.1'
        ..renewalDue = true;
      await pumpBecomeMentor(tester, w);
      expect(find.byKey(const ValueKey('renewal')), findsOneWidget);
      // A heading, so Title Case and the member's own "My" (the review of 9 Dec 2026, afternoon).
      expect(find.textContaining('My Listing Is Due for Renewal\n'), findsOneWidget);
      expect(find.textContaining('Your listing'), findsNothing);
      expect(
        find.textContaining(
          'Your mentor listing remains active for two years. Please ensure you have reviewed and agreed to the Code of Conduct as part of your application. It expires on 10 Nov 2026.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a renewal with no date leaves out when it runs out', (tester) async {
      final w = completeWorld(status: 'APPROVED')
        ..conductAccepted = true
        ..conductVersion = '2026.1'
        ..renewalDue = true;
      await pumpBecomeMentor(
        tester,
        w,
        extra: {
          'GET /mentorship/mentors/me/readiness': (_) => {...w.readiness, 'approvalExpiresAt': null},
        },
      );
      expect(
        find.textContaining(
          'Your mentor listing remains active for two years. Please ensure you have reviewed and agreed to the Code of Conduct as part of your application.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('It expires on'), findsNothing);
    });
  });

  group('Mentor Training', () {
    List<Map<String, Object?>> courses() => [
      {
        'courseId': 'c1',
        'code': 'MT-101',
        'title': 'Mentoring basics',
        'slug': 'mentoring-basics',
        'durationLabel': '2 hours',
        'status': 'NOT_ENROLLED',
        'completed': false,
      },
      {
        'courseId': 'c2',
        'code': 'MT-102',
        'title': 'Boundaries and escalation',
        'slug': 'boundaries',
        'durationLabel': null,
        'status': 'CONFIRMED',
        'completed': false,
      },
      {
        'courseId': 'c3',
        'code': 'MT-103',
        'title': 'Giving feedback',
        'slug': 'feedback',
        'durationLabel': null,
        'status': 'COMPLETED',
        'completed': true,
      },
    ];

    testWidgets(
      'what is required, how far along, and a step in the application (the card is hidden when none is required)',
      (tester) async {
        await pumpBecomeMentor(tester, completeWorld()..requiredCourses = courses());
        expect(find.byKey(const ValueKey('card-training')), findsOneWidget);
        expect(find.text('1 of 3 Complete'), findsOneWidget);
        expect(find.text('2 hours · Not Started'), findsOneWidget);
        expect(find.text('Enrolment Confirmed'), findsOneWidget);
        expect(find.text('Complete'), findsOneWidget);
        expect(find.text('Mentor Training'), findsWidgets);
        expect(find.text('Finish mentor training (1 of 3 modules).'), findsOneWidget);
        expect(find.text('Enrol'), findsOneWidget);
        expect(find.text('Open'), findsOneWidget);
        expect(find.text('1 of 4'), findsOneWidget);
      },
    );

    testWidgets(
      'a module opens in the learning centre (a website handoff), and the checklist line goes to the first unfinished one',
      (tester) async {
        final (_, rec) = await pumpBecomeMentor(tester, completeWorld()..requiredCourses = courses());
        await tapText(tester, 'Open');
        expect(rec.sites, ['/learning/professional-development/MT-102']);
        await tapText(tester, 'Enrol');
        expect(rec.sites.last, '/learning/professional-development/MT-101');
        await tapText(tester, 'Finish mentor training (1 of 3 modules).');
        expect(rec.sites.last, '/learning/professional-development/MT-101');
      },
    );

    testWidgets('unfinished training blocks the submit even with the declaration', (tester) async {
      await pumpBecomeMentor(tester, completeWorld()..requiredCourses = courses());
      expect(
        tester.widget<CheckboxListTile>(find.byKey(const ValueKey('conduct-check'))).onChanged,
        isNull,
        reason: 'the training is still needed',
      );
      // The sheet's "I agree" ticks it all the same, as the website's does.
      await tapKey(tester, 'read-conduct');
      await tapSheetButton(tester, 'I Agree');
      expect(tester.widget<CheckboxListTile>(find.byKey(const ValueKey('conduct-check'))).value, isTrue);
      expect(tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed, isNull);
      expectNoSubmitHint();
    });

    testWidgets('finished training lets it through', (tester) async {
      final done = [
        for (final c in courses()) {...c, 'completed': true, 'status': 'COMPLETED'},
      ];
      await pumpBecomeMentor(tester, completeWorld()..requiredCourses = done);
      expect(find.text('3 of 3 Complete'), findsOneWidget);
      expect(find.text('Enrol'), findsNothing);
      await tapKey(tester, 'conduct-check');
      expect(tester.widget<SolidButton>(find.byKey(const ValueKey('submit'))).onPressed, isNotNull);
    });
  });

  group('Supporting Documents', () {
    final pdf = PickedFile(bytes: [37, 80, 68], name: 'cfmp.pdf');
    Map<String, Object?> doc(String id, String status, {String? note, String? label}) => {
      'id': id,
      'kind': 'CERTIFICATION',
      'label': label ?? 'CFMP certificate',
      'fileUrl': '/uploads/$id.pdf',
      'fileName': '$id.pdf',
      'fileSize': 2048,
      'status': status,
      'reviewNote': note,
      'reviewedAt': null,
      'createdAt': '2026-10-20T00:00:00.000Z',
    };

    testWidgets('a file is uploaded as private screening evidence and attached', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld(withProfile: true), pickDocument: () async => pdf);
      expect(find.text('Nothing attached yet.'), findsOneWidget);
      await openCard(tester, 'documents', 'Add');
      await tapSheetButton(tester, 'Attach');
      expect(find.text('Choose the file to attach.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('kind-EMPLOYMENT_PROOF')));
      await enter(tester, 'doc-label', 'Letter from Prestige');
      await tester.tap(find.byKey(const ValueKey('doc-choose')));
      await tester.pump();
      expect(find.text('cfmp.pdf · 1 KB'), findsOneWidget);
      await tapSheetButton(tester, 'Attach');
      expect(api.queryOf('POST /uploads'), {'purpose': 'mentor-screening'});
      expect(api.bodyOf('POST /mentorship/mentors/me/documents'), {
        'kind': 'EMPLOYMENT_PROOF',
        'fileUrl': '/uploads/abc123.pdf',
        'label': 'Letter from Prestige',
        'fileName': 'upload.pdf',
        'fileSize': 3,
      });
      expect(find.text('Letter from Prestige'), findsOneWidget);
      expect(find.text('Not Checked Yet'), findsWidgets);
      // Grey, as design 15 draws it: a plain state, since no ICR review is promised for a mentor's documents.
      expect(tester.widget<StatusPill>(find.widgetWithText(StatusPill, 'Not Checked Yet').first).tone, PillTone.grey);
    });

    testWidgets('a file over 10 MB is refused before it is sent', (tester) async {
      final big = PickedFile(bytes: List.filled(10 * 1024 * 1024 + 1, 0), name: 'scan.pdf');
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld(withProfile: true), pickDocument: () async => big);
      await openCard(tester, 'documents', 'Add');
      await tester.tap(find.byKey(const ValueKey('doc-choose')));
      await tester.pump();
      expect(find.text('The file is too large. Choose one under 10 MB.'), findsOneWidget);
      await tapSheetButton(tester, 'Attach');
      expect(api.count('POST /uploads'), 0);
    });

    testWidgets('only a document nobody has reviewed can be taken back; a rejected one carries the reviewer\'s note', (
      tester,
    ) async {
      final w = MentorWorld(withProfile: true)
        ..documents = [
          doc('doc-1', 'PENDING'),
          doc('doc-2', 'REJECTED', note: 'The scan is cut off.', label: 'Reference letter'),
          doc('doc-3', 'VERIFIED', label: 'Employment proof'),
        ];
      final (api, _) = await pumpBecomeMentor(tester, w);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Not Accepted'), findsOneWidget);
      expect(find.text('The scan is cut off.'), findsOneWidget);
      expect(find.text('Remove'), findsOneWidget, reason: 'only the pending one');
      await tapText(tester, 'Remove');
      expect(api.count('DELETE /mentorship/mentors/me/documents/doc-1'), 1);
      expect(find.text('Removed.'), findsOneWidget);
      expect(find.text('CFMP certificate'), findsNothing);
    });

    testWidgets('twelve documents are the most: Add goes away', (tester) async {
      final w = MentorWorld(withProfile: true)
        ..documents = [for (var i = 0; i < 12; i++) doc('d$i', 'PENDING', label: 'Doc $i')];
      await pumpBecomeMentor(tester, w);
      expect(inCard('documents', 'Add'), findsNothing);
      expect(find.text('Doc 11'), findsOneWidget);
    });

    testWidgets('a refusal from the API stays in the sheet', (tester) async {
      final (api, _) = await pumpBecomeMentor(
        tester,
        MentorWorld(withProfile: true),
        pickDocument: () async => pdf,
        extra: {
          'POST /mentorship/mentors/me/documents': (_) =>
              refuse('That is 12 documents — remove one before adding another.'),
        },
      );
      await openCard(tester, 'documents', 'Add');
      await tester.tap(find.byKey(const ValueKey('doc-choose')));
      await tester.pump();
      await tapSheetButton(tester, 'Attach');
      expect(find.text('That is 12 documents — remove one before adding another.'), findsOneWidget);
      expect(find.text('cfmp.pdf · 1 KB'), findsOneWidget, reason: 'the chosen file stays');
      expect(api.count('POST /uploads'), 1);
    });
  });

  group('My Listing', () {
    testWidgets('"Accepting New Requests" is switched on its own', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, completeWorld());
      expect(find.text('My Listing'), findsOneWidget);
      expect(find.text('Your Listing'), findsNothing);
      // A draft is not listed yet: the switch says when it takes effect (design 15).
      expect(find.text('Mentees can find you and ask once your profile is listed.'), findsOneWidget);
      await tapKey(tester, 'visibility');
      expect(api.bodyOf('PATCH /mentorship/mentors/me/visibility'), {'discoverable': false});
      expect(find.text('Hidden. You are not taking new requests.'), findsOneWidget);
      expect(find.text('Your profile is hidden. Existing mentorships are unaffected.'), findsOneWidget);
      await tapKey(tester, 'visibility');
      expect(api.bodyOf('PATCH /mentorship/mentors/me/visibility'), {'discoverable': true});
      expect(find.text('You are taking new requests.'), findsOneWidget);
      expect(find.text('Mentees can find you and ask once your profile is listed.'), findsOneWidget);
    });

    testWidgets('a listed profile\'s switch says mentees can find them now', (tester) async {
      final w = completeWorld(status: 'APPROVED')
        ..conductAccepted = true
        ..conductVersion = '2026.1';
      await pumpBecomeMentor(tester, w);
      expect(find.text('Mentees can find you and ask.'), findsOneWidget);
      expect(find.text('Mentees can find you and ask once your profile is listed.'), findsNothing);
    });

    testWidgets('the switch row\'s words start at the same place under the title, whether its sentence takes one line '
        'or two (design 15)', (tester) async {
      final w = completeWorld(status: 'APPROVED')
        ..conductAccepted = true
        ..conductVersion = '2026.1';
      await pumpBecomeMentor(tester, w);
      double gap() =>
          tester.getRect(find.text('Accepting New Requests')).top - tester.getRect(find.text('My Listing')).top;
      bool switchedOn() => tester
          .widget<Switch>(find.descendant(of: find.byKey(const ValueKey('visibility')), matching: find.byType(Switch)))
          .value;
      // A listed profile: one line, in the design's 64 dp row.
      final one = tester.getRect(find.text('Mentees can find you and ask.')).height;
      final gaps = {'one line': gap()};
      final rowHeight = tester.getSize(find.byKey(const ValueKey('visibility'))).height;
      expect(switchedOn(), isTrue);
      // Hidden: the sentence takes two lines at a phone's width, and the words stay where they were.
      await tapKey(tester, 'visibility');
      expect(switchedOn(), isFalse);
      final two = tester.getRect(find.text('Your profile is hidden. Existing mentorships are unaffected.')).height;
      expect(two, greaterThan(one * 1.5), reason: 'two lines');
      gaps['two lines'] = gap();
      // The group's title row (16 + 24 + 12), its hairline, then the switch row's own inset: 52 dp since the 7 Dec
      // redesign drew My Listing as a group like the others.
      expect(gaps, {'one line': moreOrLessEquals(52, epsilon: 0.5), 'two lines': moreOrLessEquals(52, epsilon: 0.5)});
      expect(rowHeight, moreOrLessEquals(64, epsilon: 0.5));
    });

    testWidgets('withdrawing asks first, then the profile is gone and the page starts again', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, completeWorld());
      await tapText(tester, 'Withdraw My Profile');
      expect(find.text('Withdraw My Mentor Profile?'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Keep It')));
      await tester.pumpAndSettle();
      expect(api.count('DELETE /mentorship/mentors/me'), 0);
      await tapText(tester, 'Withdraw My Profile');
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Withdraw')));
      await settle(tester);
      expect(api.count('DELETE /mentorship/mentors/me'), 1);
      expect(find.text('Withdrawn. You can start again any time.'), findsOneWidget);
      expect(find.text('Become a Mentor'), findsOneWidget);
      expect(find.byKey(const ValueKey('card-listing')), findsNothing);
      expect(find.text('Not Started'), findsOneWidget);
    });

    testWidgets('mentorships under way stop a withdrawal, in the API\'s words, and the profile stays', (tester) async {
      final w = completeWorld()
        ..withdrawRefusal =
            'You have 2 mentorships under way. Complete them before withdrawing your profile — or pause it instead to stop new requests.';
      await pumpBecomeMentor(tester, w);
      await tapText(tester, 'Withdraw My Profile');
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Withdraw')));
      await settle(tester);
      expect(find.textContaining('You have 2 mentorships under way.'), findsOneWidget);
      expect(find.text('My Mentor Profile'), findsOneWidget);
    });
  });
}
