/// The words of the become-a-mentor page and its sheets as the website says them on c6714477 (MENT-1): the two groups,
/// the Mentoring Preferences sections and their labels, the sentences the redesign dropped, and the sheets' titles,
/// labels, helpers and hints. Title Case on headings and labels, "My" for the member's own, no dash as punctuation.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/become_mentor/become_mentor_controller.dart' show FixTarget;
import 'package:icr_mobile/features/become_mentor/become_mentor_forms.dart' show fixLabel;
import 'package:icr_mobile/features/become_mentor/become_mentor_models.dart';

import 'become_mentor_fakes.dart';
import 'helpers/fonts.dart';
import 'mentoring_fakes.dart';

Finder _card(String k) => find.byKey(ValueKey('card-$k'));
Finder _inCard(String k, String text) => find.descendant(of: _card(k), matching: find.text(text));

Future<void> _open(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

/// A world whose mentoring half is filled in, so every section shows its content.
MentorWorld _filled() => completeWorld()
  ..profile!.addAll({
    'topics': ['Managing your first team'],
    'targetRoles': ['Facility Manager'],
    'certifications': ['CFMP'],
    'preferredModes': ['VIDEO', 'CHAT'],
    'cadence': 'MONTHLY',
    'availabilityNote': 'Weekday evenings after 7pm IST',
  })
  ..credentials = [
    {'id': 'cr-1', 'code': 'CFMP', 'name': 'Certified Facility Manager', 'status': 'VERIFIED'},
  ];

void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  group('the page', () {
    testWidgets('two groups, and the Mentoring Preferences sections in the website\'s order', (tester) async {
      await pumpBecomeMentor(tester, _filled());
      expect(find.text('Profile Information'), findsOneWidget);
      expect(find.text('Mentoring Preferences'), findsOneWidget);
      final group = find.byKey(const ValueKey('group-mentoring'));
      final titles = [
        'Mentoring Approach',
        'Areas of Expertise',
        'Featured Certifications',
        'Preferred Mentee Groups',
        'Mentoring Availability',
        'Weekly Hours',
      ];
      final tops = [
        for (final t in titles) tester.getTopLeft(find.descendant(of: group, matching: find.text(t)).first).dy,
      ];
      expect([...tops]..sort(), tops, reason: 'in this order, Weekly Hours after Mentoring Availability');
      for (final old in [
        'How You Mentor',
        'Expertise',
        'Certifications on My Card',
        'Who You Mentor',
        'Availability',
      ]) {
        expect(find.text(old), findsNothing, reason: old);
      }
    });

    testWidgets('the lists and facts read the website\'s labels, and "Chat" for the chat mode', (tester) async {
      await pumpBecomeMentor(tester, _filled());
      expect(_inCard('expertise', 'Main Areas'), findsOneWidget);
      expect(_inCard('expertise', 'Happy to Talk About'), findsOneWidget);
      expect(_inCard('expertise', 'Managing your first team'), findsOneWidget);
      expect(_inCard('audience', 'Who You Want to Mentor'), findsOneWidget);
      expect(_inCard('audience', 'Roles You Can Help People Reach'), findsOneWidget);
      expect(_inCard('audience', 'Working Professional'), findsOneWidget);
      expect(_inCard('availability', 'Meeting Format'), findsOneWidget);
      expect(_inCard('availability', 'Video Call · Chat'), findsOneWidget);
      expect(_inCard('availability', 'Session Frequency'), findsOneWidget);
      expect(_inCard('availability', 'Monthly'), findsOneWidget);
      expect(_inCard('availability', 'Preferred Days & Times'), findsOneWidget);
      expect(_inCard('availability', 'Weekday evenings after 7pm IST'), findsOneWidget);
      expect(find.text('Chat / Async'), findsNothing);
      expect(_inCard('certifications', 'CFMP · Certified Facility Manager'), findsOneWidget);
    });

    testWidgets('with nothing chosen, the facts read "Video Call", "No preference" and "Not set"', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld());
      expect(_inCard('availability', 'Video Call'), findsOneWidget);
      expect(_inCard('availability', 'No preference'), findsOneWidget);
      expect(_inCard('availability', 'Not set'), findsOneWidget);
      expect(find.byKey(const ValueKey('edit-availability')), findsOneWidget, reason: 'its pencil is always there');
    });

    testWidgets('an empty section shows only its "+ Add", with no sentence', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpBecomeMentor(tester, MentorWorld());
      for (final (id, spoken) in [
        ('bio', 'Add My Mentoring Approach'),
        ('expertise', 'Add Areas of Expertise'),
        ('certifications', 'Manage My Credentials'),
        ('audience', 'Choose Mentee Groups'),
      ]) {
        expect(find.byKey(ValueKey('add-$id')), findsOneWidget, reason: id);
        expect(_inCard(id, 'Add'), findsOneWidget, reason: id);
        expect(find.byKey(ValueKey('edit-$id')), findsNothing, reason: id);
        expect(find.bySemanticsLabel(spoken), findsWidgets, reason: spoken);
      }
      for (final gone in [
        'Mentees filter the directory by these.',
        'None of your credentials has a short code yet',
        'Record a certification',
        'Optional. Show the certifications you hold',
        'When mentees can book you.',
        'Short modules on how ICR mentoring works',
        'None yet. Add at least one to submit.',
        'Not selected yet. Required to submit.',
        'What you are good at, who you tend to help',
        'My ICR Profile',
        'Check and List',
      ]) {
        expect(find.textContaining(gone), findsNothing, reason: gone);
      }
      handle.dispose();
    });

    testWidgets('a filled section has its pencil, spoken by what it edits', (tester) async {
      await pumpBecomeMentor(tester, _filled());
      for (final (id, tooltip) in [
        ('bio', 'Edit Mentoring Approach'),
        ('expertise', 'Edit Areas of Expertise'),
        ('certifications', 'Edit Featured Certifications'),
        ('audience', 'Edit Mentee Groups'),
        ('availability', 'Edit Mentoring Availability'),
      ]) {
        expect(find.byKey(ValueKey('edit-$id')), findsOneWidget, reason: id);
        expect(find.byKey(ValueKey('add-$id')), findsNothing, reason: id);
        expect(find.byKey(ValueKey('plus-$id')), findsNothing, reason: 'one way in at a time ($id)');
        expect(find.byTooltip(tooltip), findsOneWidget, reason: tooltip);
      }
    });

    testWidgets('nothing to pick: the certifications\' "+ Add" opens the credentials page', (tester) async {
      final (_, rec) = await pumpBecomeMentor(tester, MentorWorld(withProfile: true));
      await _open(tester, 'add-certifications');
      expect(rec.sites, ['/profile?tab=credentials&code=1']);
    });

    testWidgets('Mentor Training: no subtitle, "1 of 3 Complete" and a bar', (tester) async {
      final w = completeWorld()
        ..requiredCourses = [
          for (final (i, done) in [false, false, true].indexed)
            {
              'courseId': 'c$i',
              'code': 'MT-10$i',
              'title': 'Module $i',
              'slug': 'm$i',
              'durationLabel': null,
              'status': done ? 'COMPLETED' : 'NOT_ENROLLED',
              'completed': done,
            },
        ];
      await pumpBecomeMentor(tester, w);
      expect(_inCard('training', '1 of 3 Complete'), findsOneWidget);
      expect(find.byKey(const ValueKey('training-bar')), findsOneWidget);
      expect(find.textContaining('Short modules on how ICR mentoring works'), findsNothing);
    });

    test('the checklist\'s spoken labels name the section they open', () {
      expect(fixLabel(FixTarget.intro), 'Edit Intro');
      expect(fixLabel(FixTarget.bio), 'Edit Mentoring Approach');
      expect(fixLabel(FixTarget.expertise), 'Edit Areas of Expertise');
      expect(fixLabel(FixTarget.audience), 'Edit Mentee Groups');
      expect(fixLabel(FixTarget.availability), 'Edit Mentoring Availability');
      expect(fixLabel(FixTarget.certifications), 'Edit Featured Certifications');
    });

    test('the models carry the website\'s words', () {
      expect(mentorModes['CHAT'], 'Chat');
      expect(MentorAudience.earlyCareer.note, 'Studying, or under two years in');
    });
  });

  group('the sheets', () {
    testWidgets('Mentoring Approach: title, label, the website\'s introduction and helpers', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld());
      await _open(tester, 'add-bio');
      expect(find.text('Mentoring Approach'), findsNWidgets(3), reason: 'the section, the sheet and its field');
      expect(
        find.text(
          'Describe your key strengths, the individuals you support, and your preferred mentoring style. This '
          'introduction is prominently displayed on your Mentor Profile card and helps prospective mentees understand '
          'how you can guide them.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Minimum 100 characters required to submit. Use blank lines to separate paragraphs.'),
        findsOneWidget,
      );
      await tester.enterText(find.byKey(const ValueKey('bio-text')), 'a' * 100);
      await tester.pump();
      expect(find.text('Use blank lines to separate paragraphs.'), findsOneWidget);
    });

    testWidgets('Expertise: the helpers, "Happy to Talk About" and "Type a topic"', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld());
      await _open(tester, 'add-expertise');
      expect(find.text('It is how mentees find you. Up to 12.'), findsOneWidget);
      expect(find.text('Happy to Talk About'), findsOneWidget);
      expect(find.text('Concrete conversations, e.g. “Managing your first team”. Up to 12.'), findsOneWidget);
      expect(find.text('Type a topic'), findsOneWidget);
      expect(find.text('Conversation Topics'), findsNothing);
      expect(find.text('Enter a topic'), findsNothing);
    });

    testWidgets('Who You Mentor: the helpers, the hint, and the early-career note', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld());
      await _open(tester, 'add-audience');
      expect(find.text('Pick everyone you are happy to hear from.'), findsOneWidget);
      expect(find.text('Pick from the list or type your own. Up to 8.'), findsOneWidget);
      expect(find.text('Pick or type a role'), findsOneWidget);
      expect(find.textContaining('Studying, or under two years in'), findsOneWidget);
      expect(find.textContaining('of experience'), findsNothing);
    });

    testWidgets('Availability: "How You\'ll Meet", "Preferred Cadence", "When You\'re Free", "Chat"', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld(withProfile: true));
      await _open(tester, 'edit-availability');
      expect(find.text('How You\'ll Meet'), findsOneWidget);
      expect(find.text('Preferred Cadence'), findsOneWidget);
      expect(find.text('When You\'re Free'), findsOneWidget);
      expect(find.text('Weekday evenings after 7pm IST'), findsOneWidget);
      expect(find.text('Chat'), findsOneWidget);
      for (final old in ['Meeting Modes', 'Preferred Meeting Frequency', 'Availability Note', 'Chat / Async']) {
        expect(find.text(old), findsNothing, reason: old);
      }
    });

    testWidgets('Certifications: the website\'s helper, and the picker\'s empty line', (tester) async {
      final w = MentorWorld(withProfile: true)
        ..profile!['certifications'] = ['CFMP']
        ..credentials = [
          {'id': 'cr-1', 'code': 'CFMP', 'name': 'Certified Facility Manager', 'status': 'VERIFIED'},
        ];
      await pumpBecomeMentor(tester, w);
      await _open(tester, 'edit-certifications');
      expect(find.text('Only credentials you have recorded, by their short code.'), findsOneWidget);
      expect(find.byKey(const ValueKey('certs-none')), findsNothing, reason: 'there is one to pick');
    });

    testWidgets('Certifications with nothing recorded says so in the picker, not as a sentence on the page', (
      tester,
    ) async {
      await pumpBecomeMentor(tester, MentorWorld(withProfile: true), fix: FixTarget.certifications);
      await settle(tester);
      expect(find.text('No other certification with a short code on your profile'), findsOneWidget);
      expect(find.text('Record a certification under your credentials and you can show it here.'), findsNothing);
      expect(find.text('Only credentials you have recorded, by their short code.'), findsOneWidget);
    });
  });
}
