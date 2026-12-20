/// The person's half of the become-a-mentor page as the website draws it since 7 Dec 2026 ("Profile Information"):
/// the profile's own head, then Experience, Education, Languages and Contact and Links, each edited in the profile's
/// own sheet, so a change here is a change to `/profile` (MENT-2).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/become_mentor/become_mentor_controller.dart' show FixTarget;

import 'become_mentor_fakes.dart';
import 'helpers/fonts.dart';
import 'mentoring_fakes.dart';

Finder _card(String k) => find.byKey(ValueKey('card-$k'));
Finder _inCard(String k, Finder f) => find.descendant(of: _card(k), matching: f);

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

Future<void> _closeSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(20, 20));
  await settle(tester);
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    // The ready-made covers are pictures the test bundle does not carry (as the profile's own tests do).
    CoverBand.loadArt = false;
  });

  group('the head', () {
    testWidgets('is the profile\'s own: name, headline, place and the years, with no "Joined"', (tester) async {
      await pumpBecomeMentor(tester, completeWorld());
      final hero = find.byKey(const ValueKey('mentor-hero'));
      expect(hero, findsOneWidget);
      for (final text in ['Kiran Shah', 'Head of Facilities Strategy', 'Bengaluru, Karnataka']) {
        expect(
          find.descendant(of: hero, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
      expect(find.descendant(of: hero, matching: find.text('12 years in the profession')), findsOneWidget);
      expect(find.textContaining('Joined'), findsNothing, reason: 'owner question Q3: the profile has no date for it');
      expect(find.descendant(of: hero, matching: find.text('Contact Information')), findsOneWidget);
      // The old cards are gone: the head carries the photo, the headline and the years.
      for (final k in ['card-photo', 'card-intro', 'role-line', 'years-line']) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
      }
      expect(find.text('Role and Experience'), findsNothing);
      expect(find.text('Profile Photo'), findsNothing);
    });

    testWidgets('one year is "1 year in the profession"', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld(years: 1, designation: 'Facility Manager'));
      expect(find.text('1 year in the profession'), findsOneWidget);
    });

    testWidgets('the pencil opens the profile\'s Edit Intro, and saving it reads the checklist again', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld(years: 12));
      expect(find.text('Add your current role.'), findsOneWidget);
      final reads = api.count('GET /mentorship/mentors/me/readiness');
      await _tap(tester, find.byKey(const Key('profile.editIntro')));
      expect(find.text('Edit Intro'), findsWidgets);
      await tester.enterText(find.byKey(const Key('intro.headline')), 'Facility Manager');
      await tester.pump();
      await tester.tap(find.text('Save').last);
      await settle(tester);
      expect((api.bodyOf('PATCH /users/me') as Map)['designation'], 'Facility Manager');
      expect(find.text('Intro saved.'), findsOneWidget);
      expect(find.text('Add your current role.'), findsNothing, reason: 'the checklist read the person again');
      expect(api.count('GET /mentorship/mentors/me/readiness'), reads + 1);
    });

    testWidgets('the camera opens the profile\'s cover sheet, and the photo the profile\'s photo sheet', (
      tester,
    ) async {
      await pumpBecomeMentor(tester, MentorWorld(avatar: null));
      await _tap(tester, find.byKey(const Key('profile.editCover')));
      expect(find.byKey(const Key('cover.upload')), findsOneWidget);
      await _closeSheet(tester);
      await _tap(tester, find.byKey(const Key('profile.avatar')));
      expect(find.byKey(const Key('photo.choose')), findsOneWidget);
    });

    testWidgets('Contact Information opens the profile\'s read-only sheet', (tester) async {
      await pumpBecomeMentor(tester, completeWorld());
      await _tap(tester, find.byKey(const Key('profile.contactInfo')));
      expect(find.text('kiran@design.icr.test'), findsWidgets);
    });

    testWidgets('a profile that did not load says so in its place, and pulling down reads it again', (tester) async {
      final w = completeWorld()..refusals['GET profile'] = refuse('The profile service is down.', status: 500);
      final (api, _) = await pumpBecomeMentor(tester, w, height: 2400);
      expect(find.text('Your profile did not load. Pull down to try again.'), findsOneWidget);
      expect(find.byKey(const ValueKey('status-line')), findsOneWidget, reason: 'the rest of the page stays');
      await tester.fling(find.byType(ListView).first, const Offset(0, 500), 1000);
      await settle(tester);
      expect(find.text('Your profile did not load. Pull down to try again.'), findsNothing);
      expect(find.byKey(const ValueKey('mentor-hero')), findsOneWidget);
      expect(api.count('GET /users/me/profile'), greaterThanOrEqualTo(3));
    });
  });

  group('Profile Information', () {
    testWidgets('is one group with "Open My Profile", which opens the profile', (tester) async {
      final (_, rec) = await pumpBecomeMentor(tester, completeWorld());
      final group = find.byKey(const ValueKey('group-profile'));
      expect(find.descendant(of: group, matching: find.text('Profile Information')), findsOneWidget);
      for (final title in ['Experience', 'Education', 'Languages', 'Contact and Links']) {
        expect(
          find.descendant(of: group, matching: find.text(title)),
          findsOneWidget,
          reason: title,
        );
      }
      await _tap(tester, find.byKey(const ValueKey('open-my-profile')));
      expect(rec.sites, ['/profile']);
    });

    testWidgets('Experience lists the roles from /profile/experience, and a role opens the profile\'s sheet', (
      tester,
    ) async {
      await pumpBecomeMentor(tester, completeWorld());
      expect(_inCard('experience', find.text('Head of Facilities')), findsOneWidget);
      expect(find.text('Career History'), findsNothing, reason: 'the website\'s title is Experience');
      expect(find.byKey(const ValueKey('add-experience')), findsNothing, reason: 'filled: the + and the break icon');
      expect(find.byKey(const ValueKey('plus-experience')), findsOneWidget);
      expect(find.byKey(const ValueKey('plus-break')), findsOneWidget);
      await _tap(tester, find.byTooltip('Edit Head of Facilities at Prestige Group'));
      expect(find.text('Edit Experience'), findsOneWidget);
      expect(find.byKey(const Key('role.title')), findsOneWidget);
    });

    testWidgets('Experience empty shows only "+ Add" and "Career Break", which open the profile\'s sheets', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpBecomeMentor(tester, MentorWorld());
      expect(_inCard('experience', find.text('Add')), findsOneWidget);
      expect(_inCard('experience', find.text('Career Break')), findsOneWidget);
      expect(find.bySemanticsLabel('Add Experience'), findsOneWidget);
      expect(find.bySemanticsLabel('Add a Career Break'), findsOneWidget);
      expect(find.byKey(const ValueKey('plus-experience')), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('add-experience')));
      expect(find.text('Add Experience'), findsOneWidget);
      await _closeSheet(tester);
      await _tap(tester, find.byKey(const ValueKey('add-break')));
      expect(find.text('Add Career Break'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a role edited in the profile\'s sheet saves the whole list and reads the checklist again', (
      tester,
    ) async {
      final (api, _) = await pumpBecomeMentor(tester, completeWorld());
      final reads = api.count('GET /mentorship/mentors/me/readiness');
      await _tap(tester, find.byTooltip('Edit Head of Facilities at Prestige Group'));
      await tester.enterText(find.byKey(const Key('role.title')), 'Head of Facilities, South');
      await tester.pump();
      await tester.tap(find.text('Save').last);
      await settle(tester);
      final rows = (api.bodyOf('PUT /profile/experience') as Map)['rows'] as List;
      expect((rows.single as Map)['title'], 'Head of Facilities, South');
      expect(find.text('Experience saved.'), findsOneWidget);
      expect(_inCard('experience', find.text('Head of Facilities, South')), findsOneWidget);
      expect(api.count('GET /mentorship/mentors/me/readiness'), reads + 1);
    });

    testWidgets('a gap between roles is shown to its owner, with a way to account for it', (tester) async {
      final w = completeWorld()
        ..experience.add({
          'id': 'xp-1',
          'title': 'Facility Manager',
          'organisation': 'Brigade Group',
          'company': null,
          'employmentType': null,
          'city': 'Bengaluru',
          'industryKeys': <String>[],
          'startYear': 2012,
          'startMonth': 1,
          'endYear': 2016,
          'endMonth': 12,
          'isCurrent': false,
          'description': null,
          'sortOrder': 1,
        });
      await pumpBecomeMentor(tester, w);
      expect(find.byKey(const Key('career.gap')), findsOneWidget);
      expect(find.textContaining('A gap of'), findsOneWidget);
      expect(find.text('Only you see this.'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('gap.addBreak')));
      expect(find.text('Add Career Break'), findsOneWidget);
    });

    // My Profile's row, the same on both pages as the website's `CareerGapRow` is (X7).
    testWidgets('a gap running up to today offers Ready for My Next Role, written as My Profile writes it', (
      tester,
    ) async {
      final w = completeWorld();
      w.experience.single
        ..['isCurrent'] = false
        ..['endYear'] = 2025
        ..['endMonth'] = 6;
      await pumpBecomeMentor(tester, w);
      expect(find.byKey(const Key('career.gap')), findsOneWidget);
      expect(find.textContaining(' — Present', findRichText: true), findsOneWidget, reason: 'an em dash');
      expect(find.textContaining(' – Present', findRichText: true), findsNothing);
      await _tap(tester, find.byKey(const Key('gap.nextRole')));
      expect(find.byKey(const Key('prefsSheet')), findsOneWidget);
      expect(find.text('Are You Looking?'), findsOneWidget);
    });

    testWidgets('Education empty shows only "+ Add", spoken "Add Education", which opens the profile\'s sheet', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpBecomeMentor(tester, completeWorld());
      expect(_inCard('education', find.text('Add')), findsOneWidget);
      expect(find.bySemanticsLabel('Add Education'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('add-education')));
      expect(find.text('Add Education'), findsOneWidget);
      expect(find.byKey(const Key('edu.institution')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('Education lists the schools from /profile/education', (tester) async {
      final w = completeWorld()
        ..education = [
          {
            'id': 'ed-0',
            'institution': 'College of Engineering, Pune',
            'university': null,
            'degree': 'B.E.',
            'fieldOfStudy': 'Civil Engineering',
            'startYear': 2004,
            'endYear': 2008,
            'grade': null,
          },
        ];
      await pumpBecomeMentor(tester, w);
      expect(_inCard('education', find.text('College of Engineering, Pune')), findsOneWidget);
      expect(find.byKey(const ValueKey('plus-education')), findsOneWidget);
    });

    testWidgets('a failed read of the schools marks only Education, and the page stays up', (tester) async {
      final w = completeWorld()..refusals['GET education'] = refuse('Education is down.', status: 500);
      await pumpBecomeMentor(tester, w);
      expect(_inCard('education', find.text('Unable to Load Your Education')), findsOneWidget);
      expect(_inCard('experience', find.text('Head of Facilities')), findsOneWidget);
      expect(find.byKey(const ValueKey('application')), findsOneWidget);
    });

    testWidgets('Languages are chips; the pencil opens the profile\'s languages sheet', (tester) async {
      await pumpBecomeMentor(tester, completeWorld());
      expect(_inCard('languages', find.text('English')), findsOneWidget);
      expect(_inCard('languages', find.text('Hindi')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('edit-languages')));
      expect(find.byKey(const Key('languagesSheet')), findsOneWidget);
    });

    testWidgets('a language saved there is sent to PATCH /users/me, and the checklist line goes', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, MentorWorld());
      expect(find.text('Add the languages you mentor in.'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('add-languages')));
      expect(find.byKey(const Key('languagesSheet')), findsOneWidget);
      await tester.tap(find.byKey(const Key('suggest.English')));
      await tester.pump();
      await tester.tap(find.text('Save').last);
      await settle(tester);
      expect(api.bodyOf('PATCH /users/me'), {
        'languages': ['English'],
      });
      expect(find.text('Languages saved.'), findsOneWidget);
      expect(find.text('Add the languages you mentor in.'), findsNothing);
      expect(_inCard('languages', find.text('English')), findsOneWidget);
    });

    testWidgets('Contact and Links: the sign-in email, the work email\'s check, the phone, the links', (tester) async {
      final w = completeWorld()
        ..workEmail = 'kiran@prestige.example'
        ..links = {'linkedinUrl': 'https://www.linkedin.com/in/kiran-test'};
      await pumpBecomeMentor(tester, w);
      expect(find.text('Contact and Links'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('contact-email')), matching: find.text('my sign-in email')),
        findsOneWidget,
      );
      final work = find.byKey(const ValueKey('contact-work-email'));
      expect(find.descendant(of: work, matching: find.text('kiran@prestige.example')), findsOneWidget);
      expect(find.descendant(of: work, matching: find.text('Not Verified')), findsOneWidget);
      expect(find.byKey(const ValueKey('contact-add-phone')), findsOneWidget);
      expect(find.text('Add My Phone Number'), findsOneWidget);
      final link = find.byKey(const ValueKey('contact-linkedinUrl'));
      expect(find.descendant(of: link, matching: find.text('LinkedIn')), findsOneWidget);
      expect(find.byKey(const ValueKey('edit-contact')), findsOneWidget);
    });

    testWidgets('"Add My Phone Number" opens the number\'s own sheet; the pencil the profile\'s contact sheet', (
      tester,
    ) async {
      await pumpBecomeMentor(tester, completeWorld());
      await _tap(tester, find.byKey(const ValueKey('contact-add-phone')));
      expect(find.text('Mobile Number'), findsWidgets);
      await _closeSheet(tester);
      await _tap(tester, find.byKey(const ValueKey('edit-contact')));
      expect(find.text('Contact Information'), findsWidgets);
    });
  });

  group('a line of the checklist opens the profile\'s sheet (fix targets)', () {
    testWidgets('photo', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld(avatar: null), fix: FixTarget.photo);
      await settle(tester);
      expect(find.byKey(const Key('photo.choose')), findsOneWidget);
    });

    testWidgets('intro', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld(), fix: FixTarget.intro);
      await settle(tester);
      expect(find.byKey(const Key('intro.headline')), findsOneWidget);
    });

    testWidgets('languages', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld(), fix: FixTarget.languages);
      await settle(tester);
      expect(find.byKey(const Key('languagesSheet')), findsOneWidget);
    });

    testWidgets('experience', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld(), fix: FixTarget.experience);
      await settle(tester);
      expect(find.text('Add Experience'), findsOneWidget);
      expect(find.byKey(const Key('role.title')), findsOneWidget);
    });
  });
}
