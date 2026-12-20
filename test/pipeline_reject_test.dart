import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/jobs/employer/applicant_detail_screen.dart';
import 'package:icr_mobile/features/jobs/employer/hiring_models.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'helpers/fonts.dart';
import 'hiring_fakes.dart';
import 'pipeline_fakes.dart';

/// A rejection, as the website has it since 11 Nov 2026: final (nothing leads out of Rejected), with one of six
/// reasons and, ticked by default, a message to the candidate; and an offer that may be made from Applied. The demo's
/// Harsh Vora is the rejected applicant (no reason on record), Aarav Khanna a new one.

Key _k(String key) => ValueKey(key);

/// [SpyHiring] whose next stage move waits for [hold], then goes through, or is refused with what it completes with.
class _HeldMoves extends SpyHiring {
  Completer<void>? hold;

  @override
  Future<void> moveStage(
    String applicationId,
    String stage, {
    String? note,
    String? rejectionReason,
    String? message,
  }) async {
    final gate = hold;
    hold = null;
    if (gate != null) await gate.future;
    return super.moveStage(applicationId, stage, note: note, rejectionReason: rejectionReason, message: message);
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(_k(key)));
  await tester.tap(find.byKey(_k(key)));
  await tester.pumpAndSettle();
}

Future<void> _rowMenu(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(_k('applicant-menu-$id')));
  await tester.pumpAndSettle();
}

Future<SpyHiring> _openList(WidgetTester tester, {SpyHiring? repo}) async {
  final hiring = repo ?? SpyHiring();
  await openApplicants(tester, hiring, size: const Size(390, 2600));
  return hiring;
}

Future<Applicant> _seed(String id) async =>
    (await SpyHiring().applicants('job-open')).applicants.firstWhere((a) => a.id == id);

Future<(SpyHiring, List<Applicant>)> _openDetail(WidgetTester tester, String id, {SpyHiring? repo}) async {
  final hiring = repo ?? SpyHiring();
  final seed = await _seed(id);
  final changes = <Applicant>[];
  await openOnPhone(
    tester,
    (context, links) => ApplicantDetailScreen(
      repository: hiring,
      applicant: seed,
      jobTitle: 'Facilities Operations Lead',
      links: links,
      onChanged: changes.add,
      clock: hiringClock,
    ),
    size: const Size(390, 4200),
  );
  return (hiring, changes);
}

Finder _inRow(String id, String text) =>
    find.descendant(of: find.byKey(_k('applicant-$id')), matching: find.text(text));

/// Lets a second go by, frame by frame: long enough for a sheet to close, while a busy row's spinner keeps
/// `pumpAndSettle` from ever settling.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Picks [reason] in the open sheet and presses Reject.
Future<void> _rejectWith(WidgetTester tester, String reason) async {
  await tester.tap(find.byKey(_k('reject-reason-$reason')));
  await tester.pump();
  await _tap(tester, 'reject-confirm');
}

void main() {
  setUpAll(loadAppFonts);

  group('a rejection is final', () {
    testWidgets('a rejected row has no menu and says no reason was recorded', (tester) async {
      await _openList(tester);
      expect(find.byKey(_k('applicant-harsh')), findsNothing, reason: 'the key is the application id');
      expect(find.byKey(_k('applicant-menu-app-harsh')), findsNothing, reason: 'nothing leads out of Rejected');
      expect(_inRow('app-harsh', 'Rejected'), findsOneWidget);
      expect(_inRow('app-harsh', 'No reason recorded'), findsOneWidget);
    });

    testWidgets('a rejected applicant\'s page offers only Message', (tester) async {
      await _openDetail(tester, 'app-harsh');
      expect(find.descendant(of: find.byKey(_k('detail-stage')), matching: find.text('Rejected')), findsOneWidget);
      final actions = find.byKey(_k('detail-actions'));
      expect(
        find.descendant(of: actions, matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)),
        findsOneWidget,
      );
      expect(find.byKey(_k('detail-message')), findsOneWidget);
      for (final key in [
        'detail-move-SCREENING',
        'detail-move-INTERVIEW',
        'detail-schedule',
        'detail-offer',
        'detail-reject',
      ]) {
        expect(find.byKey(_k(key)), findsNothing, reason: key);
      }
    });

    testWidgets('the demo refuses a move out of Rejected, as the API does', (tester) async {
      final repo = SpyHiring();
      await expectLater(
        repo.moveStage('app-harsh', 'SCREENING'),
        throwsA(
          isA<ApiError>().having((e) => e.message, 'message', 'Cannot move application from REJECTED to SCREENING.'),
        ),
      );
    });
  });

  group('the reject sheet', () {
    Future<void> checkSheet(WidgetTester tester) async {
      expect(find.byKey(_k('reject-sheet')), findsOneWidget);
      expect(find.text('Reject Aarav Khanna?'), findsOneWidget);
      expect(find.text('Reason'), findsOneWidget);
      final chips = tester
          .widgetList<ChoiceChip>(
            find.descendant(of: find.byKey(_k('reject-sheet')), matching: find.byType(ChoiceChip)),
          )
          .map((c) => (c.label as Text).data)
          .toList();
      expect(chips, [
        "Doesn't Meet Must-Haves",
        'Not Enough Experience',
        'Salary Expectation Too High',
        "Location Doesn't Suit",
        'Position Filled',
        'Other',
      ]);
      expect(tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)).every((c) => !c.selected), isTrue);
      expect(tester.widget<CheckboxListTile>(find.byKey(_k('reject-send'))).value, isTrue);
      expect(find.text('Send Them a Message'), findsOneWidget);
      expect(find.text('Message'), findsWidgets);
      final message = tester.widget<TextField>(find.byKey(_k('reject-message'))).controller!.text;
      expect(message, startsWith('Hi {first name},\n\nThank you for applying for Facilities Operations Lead.'));
      expect(find.text('{first name} becomes each candidate’s name.'), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(_k('reject-message'))).maxLength, 4000);
    }

    testWidgets('opens from a row\'s menu with the website\'s reason, message and words', (tester) async {
      final repo = await _openList(tester);
      await _rowMenu(tester, 'app-aarav');
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      await checkSheet(tester);

      // Reject waits for a reason.
      await tester.tap(find.byKey(_k('reject-confirm')));
      await tester.pumpAndSettle();
      expect(repo.rejections, isEmpty);
      expect(find.byKey(_k('reject-sheet')), findsOneWidget);
    });

    testWidgets('opens from the applicant\'s page the same way', (tester) async {
      await _openDetail(tester, 'app-aarav');
      await _tap(tester, 'detail-reject');
      await checkSheet(tester);
    });

    testWidgets('the X closes it and sends nothing', (tester) async {
      final repo = await _openList(tester);
      await _rowMenu(tester, 'app-aarav');
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_k('reject-reason-SALARY')));
      await tester.pump();
      await tester.tap(find.byKey(_k('sheet-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(_k('reject-sheet')), findsNothing);
      expect(repo.moves, isEmpty);
      expect(_inRow('app-aarav', 'Applied'), findsOneWidget);
    });

    testWidgets('Reject sends the reason and the message; the row says Rejected and why; the counts follow', (
      tester,
    ) async {
      final repo = await _openList(tester);
      expect((await tabLabels(tester)).last, 'Rejected 1');
      await _rowMenu(tester, 'app-aarav');
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      await _rejectWith(tester, 'POSITION_FILLED');

      final sent = repo.rejections.single;
      expect(sent.id, 'app-aarav');
      expect(sent.reason, 'POSITION_FILLED');
      expect(sent.message, startsWith('Hi {first name},'));
      expect(sent.message, contains('Facilities Operations Lead'));
      expect(find.byKey(_k('reject-sheet')), findsNothing);
      expect(_inRow('app-aarav', 'Rejected'), findsOneWidget);
      expect(_inRow('app-aarav', 'Position filled'), findsOneWidget);
      expect(find.byKey(_k('applicant-menu-app-aarav')), findsNothing, reason: 'final');
      expect(find.text('Aarav Khanna was rejected.'), findsOneWidget);
      final tabs = await tabLabels(tester);
      expect((tabs[1], tabs.last), ('Applied 1', 'Rejected 2'));
    });

    testWidgets('unticked sends no message; an edited one is sent as edited', (tester) async {
      final repo = await _openList(tester);
      await _rowMenu(tester, 'app-aarav');
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_k('reject-send')));
      await tester.pump();
      expect(find.byKey(_k('reject-message')), findsNothing, reason: 'the website hides the box when unticked');
      await _rejectWith(tester, 'EXPERIENCE');
      expect(repo.rejections.single.message, isNull);

      await _rowMenu(tester, 'app-divya');
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(_k('reject-message')), 'Hi {first name}, we have filled the role.');
      await _rejectWith(tester, 'OTHER');
      expect(repo.rejections.last, (
        id: 'app-divya',
        reason: 'OTHER',
        message: 'Hi {first name}, we have filled the role.',
      ));
    });

    testWidgets('from the applicant\'s page: the page, the trail and the pipeline row follow', (tester) async {
      final (repo, changes) = await _openDetail(tester, 'app-aarav');
      await _tap(tester, 'detail-reject');
      await _rejectWith(tester, 'SALARY');
      expect(repo.rejections.single.reason, 'SALARY');
      expect(find.descendant(of: find.byKey(_k('detail-stage')), matching: find.text('Rejected')), findsOneWidget);
      expect(find.text('Moved from applied to rejected'), findsOneWidget);
      expect(find.text('Aarav Khanna was rejected.'), findsOneWidget);
      expect(find.byKey(_k('detail-reject')), findsNothing);
      expect(changes.last.stage, 'REJECTED');
      expect(changes.last.rejectionReason, 'SALARY');
    });

    testWidgets('the API\'s refusal stays in the sheet with what was set', (tester) async {
      final repo = SpyHiring()..failures['moveStage'] = ApiError('This application can no longer be moved.');
      await _openList(tester, repo: repo);
      await _rowMenu(tester, 'app-aarav');
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_k('reject-send')));
      await tester.pump();
      await _rejectWith(tester, 'LOCATION');
      expect(find.byKey(_k('reject-sheet')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(_k('reject-problem')),
          matching: find.text('This application can no longer be moved.'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<ChoiceChip>(find.byKey(_k('reject-reason-LOCATION'))).selected, isTrue);
      expect(tester.widget<CheckboxListTile>(find.byKey(_k('reject-send'))).value, isFalse);
      // The row underneath was put back.
      await tester.tap(find.byKey(_k('sheet-close')));
      await tester.pumpAndSettle();
      expect(_inRow('app-aarav', 'Applied'), findsOneWidget);
      expect((await tabLabels(tester)).last, 'Rejected 1');
      expect(find.text('Aarav Khanna was rejected.'), findsNothing);
    });

    testWidgets('while a rejection is being sent the sheet cannot be closed, so a refusal is still shown', (
      tester,
    ) async {
      final repo = _HeldMoves();
      await _openList(tester, repo: repo);
      await _rowMenu(tester, 'app-aarav');
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      final sending = repo.hold = Completer<void>();
      await tester.tap(find.byKey(_k('reject-reason-LOCATION')));
      await tester.pump();
      await tester.tap(find.byKey(_k('reject-confirm')));
      await _frames(tester);
      expect(find.text('Rejecting…'), findsOneWidget);

      // The X, a tap outside, a swipe down and the back button all leave it open, as the website's dialog does.
      expect(tester.widget<IconButton>(find.byKey(_k('sheet-close'))).onPressed, isNull, reason: 'the X is off');
      await tester.tap(find.byKey(_k('sheet-close')), warnIfMissed: false);
      await _frames(tester);
      expect(find.byKey(_k('reject-sheet')), findsOneWidget, reason: 'the X');
      await tester.tapAt(const Offset(195, 10));
      await _frames(tester);
      expect(find.byKey(_k('reject-sheet')), findsOneWidget, reason: 'a tap outside');
      await tester.fling(find.text('Reject Aarav Khanna?'), const Offset(0, 600), 3000);
      await _frames(tester);
      expect(find.byKey(_k('reject-sheet')), findsOneWidget, reason: 'a swipe down');
      await tester.binding.handlePopRoute();
      await _frames(tester);
      expect(find.byKey(_k('reject-sheet')), findsOneWidget, reason: 'the back button');

      sending.completeError(ApiError('This application can no longer be moved.'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(_k('reject-problem')),
          matching: find.text('This application can no longer be moved.'),
        ),
        findsOneWidget,
      );
      expect(_inRow('app-aarav', 'Applied'), findsOneWidget, reason: 'the row underneath was put back');
      expect(tester.widget<IconButton>(find.byKey(_k('sheet-close'))).onPressed, isNotNull);
      await tester.tap(find.byKey(_k('sheet-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(_k('reject-sheet')), findsNothing);
      expect(find.text('Aarav Khanna was rejected.'), findsNothing);
    });

    testWidgets('a rejection that goes through after a try to close the sheet still closes it and says so', (
      tester,
    ) async {
      final repo = _HeldMoves();
      await _openList(tester, repo: repo);
      await _rowMenu(tester, 'app-aarav');
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      final sending = repo.hold = Completer<void>();
      await tester.tap(find.byKey(_k('reject-reason-POSITION_FILLED')));
      await tester.pump();
      await tester.tap(find.byKey(_k('reject-confirm')));
      await _frames(tester);
      await tester.fling(find.text('Reject Aarav Khanna?'), const Offset(0, 600), 3000);
      await _frames(tester);
      expect(find.byKey(_k('reject-sheet')), findsOneWidget);

      sending.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(_k('reject-sheet')), findsNothing);
      expect(_inRow('app-aarav', 'Position filled'), findsOneWidget);
      expect(find.text('Aarav Khanna was rejected.'), findsOneWidget);
    });

    testWidgets('a rejected row\'s page, opened from the list, comes back with its reason', (tester) async {
      await _openList(tester);
      await _rowMenu(tester, 'app-aarav');
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      await _rejectWith(tester, 'MUST_HAVES');
      await tester.tap(find.byKey(_k('applicant-app-aarav')));
      await tester.pumpAndSettle();
      expect(find.byKey(_k('detail-reject')), findsNothing);
      await tester.tap(find.byIcon(Symbols.arrow_back));
      await tester.pumpAndSettle();
      expect(_inRow('app-aarav', "Doesn't meet must-haves"), findsOneWidget);
    });
  });

  group('an offer from Applied', () {
    testWidgets('a new applicant can be made an offer, which moves them to Offer', (tester) async {
      final (repo, changes) = await _openDetail(tester, 'app-aarav');
      expect(find.byKey(_k('detail-offer')), findsOneWidget);
      await _tap(tester, 'detail-offer');
      await tester.enterText(find.byKey(_k('offer-amount')), '1850000');
      await _tap(tester, 'offer-send');
      expect(repo.offered.single.app, 'app-aarav');
      expect(find.descendant(of: find.byKey(_k('detail-stage')), matching: find.text('Offer')), findsOneWidget);
      expect(changes.last.stage, 'OFFER');
    });
  });

  group('the stage names on the pipeline', () {
    testWidgets('Screening and Rejected on the tabs, the menu, the snack and the trail', (tester) async {
      await _openList(tester);
      expect(await tabLabels(tester), [
        'All 6',
        'Applied 2',
        'Screening 1',
        'Interview 1',
        'Offer 1',
        'Hired 0',
        'Rejected 1',
      ]);
      await _rowMenu(tester, 'app-aarav');
      expect(find.text('Move to Screening'), findsOneWidget);
      await tester.tap(find.text('Move to Screening'));
      await tester.pumpAndSettle();
      expect(find.text('Aarav Khanna moved to screening.'), findsOneWidget);
      expect(_inRow('app-aarav', 'Screening'), findsOneWidget);

      await tester.tap(find.byKey(_k('applicant-app-aarav')));
      await tester.pumpAndSettle();
      expect(find.text('Moved from applied to screening'), findsOneWidget);
    });
  });
}
