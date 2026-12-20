/// What the review of the become-a-mentor redesign found (P01-R1 to R4): a screen reader can press every "+ Add",
/// the page reads itself again when the member comes back from My Profile or the credentials page, a profile saved
/// with no meeting format says "Not set" as the website does, and a section still loading or failed says so in a
/// whole sentence (and keeps its Career Break out of the way, as the website does).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/api_account_repository.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/become_mentor/become_mentor_repository.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_screen.dart';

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

/// The profile's own repository over the fake API, with the career breaks or the links held back (still loading).
class _HeldAccounts extends ApiAccountRepository {
  _HeldAccounts({required super.api, this.holdBreaks = false, this.holdLinks = false});

  final bool holdBreaks;
  final bool holdLinks;

  @override
  Future<List<CareerBreak>> careerBreaks() => holdBreaks ? Completer<List<CareerBreak>>().future : super.careerBreaks();

  @override
  Future<ProfileLinks> links() => holdLinks ? Completer<ProfileLinks>().future : super.links();
}

/// Draws the page without waiting for it to settle (a section still loading spins for ever).
Future<FakeApi> _pumpUnsettled(WidgetTester tester, MentorWorld world, {bool holdLinks = false}) async {
  phone(tester, height: 9000);
  final fake = world.api();
  final rec = LinkRecorder();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: BecomeMentorScreen(
        repository: BecomeMentorRepository(api: fake.client()),
        accountRepository: _HeldAccounts(api: fake.client(), holdLinks: holdLinks),
        now: DateTime(2026, 12, 11),
        links: rec.links,
        pickPhoto: () async => null,
        pickDocument: () async => null,
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  return fake;
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  group('P01-R1: a screen reader can press every "+ Add"', () {
    testWidgets('each empty section\'s pill keeps its spoken name and its tap', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpBecomeMentor(tester, MentorWorld(withProfile: true));
      for (final (key, spoken) in [
        ('add-bio', 'Add My Mentoring Approach'),
        ('add-expertise', 'Add Areas of Expertise'),
        ('add-certifications', 'Manage My Credentials'),
        ('add-audience', 'Choose Mentee Groups'),
        ('add-experience', 'Add Experience'),
        ('add-break', 'Add a Career Break'),
        ('add-education', 'Add Education'),
        ('add-languages', 'Add Languages'),
        ('add-documents', 'Add a Supporting Document'),
      ]) {
        final data = tester.getSemantics(find.byKey(ValueKey(key))).getSemanticsData();
        expect(data.label, spoken, reason: key);
        expect(data.hasAction(SemanticsAction.tap), isTrue, reason: '$key can be pressed by a screen reader');
      }
      handle.dispose();
    });

    testWidgets('pressing "Add Education" with the screen reader opens the profile\'s sheet', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpBecomeMentor(tester, completeWorld());
      tester.semantics.tap(find.semantics.byLabel('Add Education'));
      await settle(tester);
      expect(find.byKey(const Key('edu.institution')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a pill with no spoken name still has its tap', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpBecomeMentor(tester, completeWorld(status: 'APPROVED'));
      final open = tester.getSemantics(find.byKey(const ValueKey('open-my-profile'))).getSemanticsData();
      expect(open.hasAction(SemanticsAction.tap), isTrue);
      expect(open.label, contains('Open My Profile'));
      handle.dispose();
    });
  });

  group('P01-R2: coming back from the website\'s pages reads the page again', () {
    testWidgets('"Open My Profile": what was changed there is on the page, checklist and all', (tester) async {
      final w = MentorWorld();
      final (api, rec) = await pumpBecomeMentor(tester, w);
      expect(find.text('Add the languages you mentor in.'), findsOneWidget);
      expect(find.byKey(const ValueKey('add-languages')), findsOneWidget);
      final reads = api.count('GET /users/me/profile');
      // The member adds a language on My Profile.
      w.languages = ['English'];
      await _tap(tester, find.byKey(const ValueKey('open-my-profile')));
      expect(rec.sites, ['/profile']);
      expect(api.count('GET /users/me/profile'), greaterThan(reads));
      expect(_inCard('languages', find.text('English')), findsOneWidget);
      expect(
        find.text('Add the languages you mentor in.'),
        findsNothing,
        reason: 'the checklist read the person again',
      );
    });

    testWidgets('a credential added on the credentials page can be picked on return', (tester) async {
      final w = MentorWorld(withProfile: true);
      final (api, rec) = await pumpBecomeMentor(tester, w);
      final reads = api.count('GET /credentials/me');
      // Nothing to pick: "+ Add" opens the credentials page, where the member records one with a short code.
      w.credentials = [
        {'id': 'cr-1', 'code': 'CFMP', 'name': 'Certified Facility Manager', 'status': 'VERIFIED'},
      ];
      await _tap(tester, find.byKey(const ValueKey('add-certifications')));
      expect(rec.sites, ['/profile?tab=credentials&code=1']);
      expect(api.count('GET /credentials/me'), greaterThan(reads));
      // Back on the page, "+ Add" now opens the picker with the new credential in it.
      await _tap(tester, find.byKey(const ValueKey('add-certifications')));
      expect(rec.sites, ['/profile?tab=credentials&code=1'], reason: 'not the credentials page again');
      expect(find.text('Certifications on My Card'), findsOneWidget);
      expect(find.byKey(const ValueKey('cert-CFMP')), findsOneWidget);
    });

    testWidgets('the picker\'s "Manage My Credentials" shows the new credential in the open picker', (tester) async {
      final w = MentorWorld(withProfile: true)
        ..credentials = [
          {'id': 'cr-1', 'code': 'CFMP', 'name': 'Certified Facility Manager', 'status': 'VERIFIED'},
        ];
      final (_, rec) = await pumpBecomeMentor(tester, w);
      await _tap(tester, find.byKey(const ValueKey('add-certifications')));
      expect(find.text('Certifications on My Card'), findsOneWidget);
      expect(find.byKey(const ValueKey('cert-IFMA')), findsNothing);
      w.credentials = [
        ...w.credentials,
        {'id': 'cr-2', 'code': 'IFMA', 'name': 'IFMA Member', 'status': 'PENDING'},
      ];
      await _tap(tester, find.text('Manage My Credentials'));
      expect(rec.sites, ['/profile?tab=credentials&code=1']);
      expect(find.byKey(const ValueKey('cert-IFMA')), findsOneWidget);
      expect(find.byKey(const ValueKey('cert-CFMP')), findsOneWidget);
    });
  });

  group('P01-R3: Meeting Format', () {
    testWidgets('a profile saved with no meeting format reads "Not set", as the website does', (tester) async {
      final w = completeWorld()..profile!['preferredModes'] = <String>[];
      await pumpBecomeMentor(tester, w);
      final line = tester.widget<Text>(find.byKey(const ValueKey('modes-line')));
      expect(line.data, 'Not set');
      expect(_inCard('availability', find.text('Video Call')), findsNothing);
    });

    testWidgets('with no profile yet it reads "Video Call", what the first save starts from', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld());
      expect(tester.widget<Text>(find.byKey(const ValueKey('modes-line'))).data, 'Video Call');
    });
  });

  group('P01-R4: a section still loading or failed', () {
    testWidgets('Experience empty: no Career Break while the breaks are loading', (tester) async {
      final w = MentorWorld();
      final fake = w.api();
      await pumpBecomeMentor(
        tester,
        w,
        api: fake,
        accounts: _HeldAccounts(api: fake.client(), holdBreaks: true),
      );
      expect(find.byKey(const ValueKey('add-experience')), findsOneWidget);
      expect(find.byKey(const ValueKey('add-break')), findsNothing);
    });

    testWidgets('Experience empty: no Career Break when the breaks did not load', (tester) async {
      await pumpBecomeMentor(
        tester,
        MentorWorld(),
        extra: {'GET /profile/career-breaks': (_) => refuse('Career breaks are down.', status: 500)},
      );
      expect(find.byKey(const ValueKey('add-experience')), findsOneWidget);
      expect(find.byKey(const ValueKey('add-break')), findsNothing);
    });

    testWidgets('Experience filled: the break icon waits while the breaks load, and goes when they failed', (
      tester,
    ) async {
      final w = completeWorld();
      final fake = w.api();
      await pumpBecomeMentor(
        tester,
        w,
        api: fake,
        accounts: _HeldAccounts(api: fake.client(), holdBreaks: true),
      );
      final icon = find.descendant(of: find.byKey(const ValueKey('plus-break')), matching: find.byType(IconButton));
      expect(icon, findsOneWidget);
      expect(tester.widget<IconButton>(icon).onPressed, isNull, reason: 'disabled while the breaks load');
    });

    testWidgets('Experience filled: no break icon when the breaks did not load', (tester) async {
      await pumpBecomeMentor(
        tester,
        completeWorld(),
        extra: {'GET /profile/career-breaks': (_) => refuse('Career breaks are down.', status: 500)},
      );
      expect(find.byKey(const ValueKey('plus-experience')), findsOneWidget);
      expect(find.byKey(const ValueKey('plus-break')), findsNothing);
    });

    testWidgets('"Add My Work Email" while the links load says so in a whole sentence', (tester) async {
      // No photo: drawn unsettled, the network image's cache would ask for a folder the test has none of.
      await _pumpUnsettled(tester, completeWorld()..avatar = null, holdLinks: true);
      expect(find.byKey(const ValueKey('contact-links-loading')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('contact-add-work-email')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Your links are still loading. Try again in a moment.'), findsOneWidget);
      expect(find.textContaining('links is'), findsNothing);
    });

    testWidgets('"Add My Work Email" after the links failed says so and reads them again', (tester) async {
      var linksDown = true;
      final (api, _) = await pumpBecomeMentor(
        tester,
        completeWorld(),
        extra: {'GET /profile/links': (_) => linksDown ? refuse('Links are down.', status: 500) : <String, Object?>{}},
      );
      final reads = api.count('GET /profile/links');
      linksDown = false;
      await _tap(tester, find.byKey(const ValueKey('contact-add-work-email')));
      expect(find.text('Your links did not load. Try again in a moment.'), findsOneWidget);
      expect(find.textContaining('still loading'), findsNothing);
      expect(api.count('GET /profile/links'), reads + 1, reason: 'the failed read is tried again');
      // Read again, the links are there: the contact sheet opens.
      await _tap(tester, find.byKey(const ValueKey('contact-add-work-email')));
      expect(find.byKey(const Key('contact.workEmail')), findsOneWidget);
    });
  });
}
