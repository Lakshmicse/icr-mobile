/// The top of the become-a-mentor page as the website draws it since 7 Dec 2026 (MENT-1, MENT-2): where the profile
/// stands as a word with a dot whose tap says what it means (no banner), ICR's note when it turned a profile down,
/// "View Public Profile" once it is listed, and a renewal falling due. No sentence promises a review: nobody at ICR
/// reviews a profile since 30 Nov 2026.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_colors.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/become_mentor/become_mentor_models.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_sections.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show MentoringColors;

import 'become_mentor_fakes.dart';
import 'helpers/fonts.dart';
import 'mentoring_fakes.dart';

final _status = find.byKey(const ValueKey('status-line'));

/// Taps the standing and reads the sentence its tooltip shows, then lets the tooltip go.
Future<void> _expectHelp(WidgetTester tester, String help) async {
  expect(find.text(help), findsNothing, reason: 'the sentence waits for a tap');
  await tester.tap(_status);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  expect(find.text(help), findsOneWidget);
  await tester.pump(const Duration(seconds: 7));
  await tester.pumpAndSettle();
}

MentorWorld _listed(String status) => completeWorld(status: status)
  ..conductAccepted = true
  ..conductVersion = '2026.1';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  group('where the profile stands', () {
    testWidgets('no profile: "Draft", and its tap says what to do; there is no banner', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld());
      expect(find.descendant(of: _status, matching: find.text('Draft')), findsOneWidget);
      for (final s in MentorStatus.values) {
        expect(find.byKey(ValueKey('banner-${s.api}')), findsNothing);
      }
      expect(find.textContaining('Draft · not yet visible'), findsNothing);
      await _expectHelp(
        tester,
        'Complete each section, agree to the code of conduct and submit. Your profile goes into the directory '
        'straight away.',
      );
    });

    testWidgets('the intro line is gone: the website has none', (tester) async {
      await pumpBecomeMentor(tester, MentorWorld());
      expect(find.textContaining('Give an hour a month'), findsNothing);
    });

    testWidgets('held by ICR: "Being Checked", and nothing anywhere says ICR is taking a look', (tester) async {
      await pumpBecomeMentor(tester, _listed('PENDING'));
      expect(find.descendant(of: _status, matching: find.text('Being Checked')), findsOneWidget);
      expect(find.textContaining('taking a look'), findsNothing);
      expect(find.textContaining('ICR is checking'), findsNothing);
      await _expectHelp(tester, 'Your profile is not in the directory yet. We will let you know as soon as it is.');
    });

    testWidgets('a submission that ICR holds thanks the member without promising a review', (tester) async {
      final (api, _) = await pumpBecomeMentor(tester, completeWorld()..heldByIcr = true);
      await tester.ensureVisible(find.byKey(const ValueKey('conduct-check')));
      await tester.tap(find.byKey(const ValueKey('conduct-check')));
      await settle(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('submit')));
      await tester.tap(find.byKey(const ValueKey('submit')));
      await settle(tester);
      expect(api.count('POST /mentorship/mentors/me/submit'), 1);
      expect(
        find.text('Thank you. Your profile is not listed yet. We will let you know as soon as it is.'),
        findsOneWidget,
      );
      expect(find.textContaining('taking a look'), findsNothing);
      expect(find.descendant(of: _status, matching: find.text('Being Checked')), findsOneWidget);
    });

    testWidgets('listed: "Listed", "View Public Profile" in the head opens the mentor, and My Listing has none', (
      tester,
    ) async {
      final (_, rec) = await pumpBecomeMentor(tester, _listed('APPROVED'));
      expect(find.descendant(of: _status, matching: find.text('Listed')), findsOneWidget);
      final view = find.byKey(const ValueKey('view-public'));
      expect(view, findsOneWidget);
      expect(find.descendant(of: view, matching: find.text('View Public Profile')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('card-listing')), matching: find.text('View Public Profile')),
        findsNothing,
      );
      expect(find.text('View Public Profile'), findsOneWidget);
      await tester.tap(view);
      await tester.pump();
      expect(rec.opened, ['mentor:mp-kiran']);
      await _expectHelp(tester, 'Members can find you in the directory. Changes go live as soon as you save them.');
    });

    testWidgets('paused: no public profile in the head, and its tap says current mentorships carry on', (tester) async {
      await pumpBecomeMentor(tester, _listed('PAUSED'));
      expect(find.descendant(of: _status, matching: find.text('Paused')), findsOneWidget);
      expect(find.byKey(const ValueKey('view-public')), findsNothing);
      await _expectHelp(
        tester,
        'Your profile is hidden from the directory and is not taking new requests. Your current mentorships carry on.',
      );
    });

    testWidgets('turned down: ICR\'s note verbatim in its own notice under the standing', (tester) async {
      const note = 'Please add a recent photo and say more about the sectors you know best.';
      final w = _listed('REJECTED')..profile!['reviewNote'] = note;
      await pumpBecomeMentor(tester, w);
      expect(find.descendant(of: _status, matching: find.text('Turned Down')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('review-note')), matching: find.text(note)), findsOneWidget);
      await _expectHelp(tester, 'ICR turned this profile down and asked for changes.');
    });

    testWidgets('turned down with no note: the notice says changes were asked for', (tester) async {
      await pumpBecomeMentor(tester, completeWorld(status: 'REJECTED'));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('review-note')),
          matching: find.text('ICR turned this profile down and asked for changes.'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('only a turned-down profile carries the note', (tester) async {
      for (final status in ['DRAFT', 'PENDING', 'APPROVED', 'PAUSED']) {
        // No photo to fetch: each status is drawn over the last in one test.
        await pumpBecomeMentor(tester, _listed(status)..avatar = null);
        expect(find.byKey(const ValueKey('review-note')), findsNothing, reason: status);
      }
    });

    test('each standing is written in its own colour (the website\'s STATUS_TEXT_COLOR)', () {
      expect(mentorStatusColor(MentorStatus.draft), AppColors.slate500);
      expect(mentorStatusColor(MentorStatus.pending), const Color(0xFF0277BD));
      expect(mentorStatusColor(MentorStatus.approved), MentoringColors.green);
      expect(mentorStatusColor(MentorStatus.paused), AppColors.amber800);
      expect(mentorStatusColor(MentorStatus.rejected), AppColors.amber800);
    });
  });

  group('the renewal', () {
    testWidgets('a listing due for renewal: the heading in Title Case and the website\'s sentence with the date', (
      tester,
    ) async {
      await pumpBecomeMentor(tester, _listed('APPROVED')..renewalDue = true);
      final renewal = find.byKey(const ValueKey('renewal'));
      expect(renewal, findsOneWidget);
      expect(
        find.descendant(
          of: renewal,
          matching: find.text(
            'My Listing Is Due for Renewal\n'
            'Your mentor listing remains active for two years. Please ensure you have reviewed and agreed to the Code '
            'of Conduct as part of your application. It expires on 10 Nov 2026.',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('with no date, the sentence stops before it', (tester) async {
      final w = _listed('APPROVED')..renewalDue = true;
      await pumpBecomeMentor(
        tester,
        w,
        extra: {
          'GET /mentorship/mentors/me/readiness': (_) => {...w.readiness, 'approvalExpiresAt': null},
        },
      );
      expect(
        find.text(
          'My Listing Is Due for Renewal\n'
          'Your mentor listing remains active for two years. Please ensure you have reviewed and agreed to the Code '
          'of Conduct as part of your application.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('no renewal, no notice', (tester) async {
      await pumpBecomeMentor(tester, _listed('APPROVED'));
      expect(find.byKey(const ValueKey('renewal')), findsNothing);
    });
  });
}
