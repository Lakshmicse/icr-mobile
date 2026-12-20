import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/company/company_rules.dart' show workEmailMessage;
import 'package:icr_mobile/features/work_email/work_email_controller.dart';
import 'package:icr_mobile/features/work_email/work_email_field.dart';

import 'helpers/fonts.dart';
import 'work_email_fakes.dart';

/// The work email field (the website's `WorkEmailField`): an address on file with its Verified or Not Verified chip,
/// the box with Send Code, and the code with Verify. What it sends is the fake's record.
void main() {
  setUpAll(loadAppFonts);

  late FakeWorkEmailRepository repo;
  final verified = <String>[];

  setUp(() {
    repo = FakeWorkEmailRepository(personalSender);
    verified.clear();
  });

  Finder key(String k) => find.byKey(ValueKey(k));

  Future<WorkEmailController> pump(WidgetTester tester, {String? saved, bool isVerified = false, String? error}) async {
    final c = WorkEmailController(repository: repo, saved: saved, verified: isVerified, onVerified: verified.add);
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [WorkEmailField(controller: c, error: error)],
          ),
        ),
      ),
    );
    return c;
  }

  Future<void> tapKey(WidgetTester tester, String k) async {
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  testWidgets('a verified address shows with its chip and Change, and Change opens the box on it', (tester) async {
    await pump(tester, saved: 'pooja@zenith.in', isVerified: true);
    expect(find.text('pooja@zenith.in'), findsOneWidget);
    expect(key('work-email-verified'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(key('work-email-unverified'), findsNothing);
    expect(key('work-email-verify'), findsNothing, reason: 'nothing to verify');
    expect(key('work-email-input'), findsNothing);

    await tapKey(tester, 'work-email-change');
    expect(key('work-email-input'), findsOneWidget);
    expect(tester.widget<TextField>(key('work-email-input')).controller!.text, 'pooja@zenith.in');
    expect(key('work-email-cancel'), findsOneWidget, reason: 'an address is on file to go back to');
    await tapKey(tester, 'work-email-cancel');
    expect(key('work-email-input'), findsNothing);
    expect(key('work-email-verified'), findsOneWidget);
  });

  testWidgets('a free provider is refused before anything is sent, and Send Code stays off', (tester) async {
    await pump(tester);
    await tester.enterText(key('work-email-input'), 'name@gmail.com');
    await tester.pump();
    expect(find.text(workEmailMessage), findsOneWidget);
    expect(tester.widget<OutlinedButton>(key('work-email-send')).onPressed, isNull);

    await tester.enterText(key('work-email-input'), 'not an address');
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(key('work-email-send')).onPressed, isNull);
    expect(repo.sent, isEmpty);
  });

  testWidgets('Send Code, then the code from the test note verifies, and the chip reads Verified', (tester) async {
    final c = await pump(tester);
    expect(find.text('Send Code'), findsOneWidget);
    expect(find.text('Send Again'), findsNothing, reason: 'no code is out yet');
    await tester.enterText(key('work-email-input'), 'X@Acme.in ');
    await tester.pump();
    await tapKey(tester, 'work-email-send');
    expect(repo.sent, ['x@acme.in'], reason: 'lowercased before it goes');
    expect(find.text('We sent a 6-digit code to x@acme.in.'), findsOneWidget);
    expect(find.text('Send Again'), findsOneWidget);
    expect(find.byKey(const Key('testCode')), findsOneWidget);
    expect(tester.widget<FilledButton>(key('work-email-verify')).onPressed, isNull, reason: 'six digits first');

    await tapKey(tester, 'testCode.use');
    expect(repo.checked.single, (email: 'x@acme.in', code: '123456'));
    expect(verified, ['x@acme.in']);
    expect(c.verified, isTrue);
    expect(key('work-email-verified'), findsOneWidget);
    expect(find.text('x@acme.in'), findsOneWidget);
    expect(key('work-email-input'), findsNothing);
  });

  testWidgets('a wrong code shows the API\'s sentence under the box, and the address stays', (tester) async {
    await pump(tester);
    await tester.enterText(key('work-email-input'), 'x@acme.in');
    await tester.pump();
    await tapKey(tester, 'work-email-send');
    await tester.enterText(key('work-email-code'), '000000');
    await tester.pump();
    await tapKey(tester, 'work-email-verify');
    expect(
      tester.widget<Text>(key('work-email-problem')).data,
      'The OTP is incorrect. Please check your email and try again.',
    );
    expect(tester.widget<TextField>(key('work-email-input')).controller!.text, 'x@acme.in');
    expect(verified, isEmpty);
    expect(key('work-email-verified'), findsNothing);
  });

  testWidgets('a failure the API did not word gets the field\'s own sentence', (tester) async {
    repo.failSend = ApiError("Can't reach ICR right now. Check your connection and try again.");
    await pump(tester);
    await tester.enterText(key('work-email-input'), 'x@acme.in');
    await tester.pump();
    await tapKey(tester, 'work-email-send');
    expect(find.text('Could not send the code. Please try again.'), findsOneWidget);
  });

  testWidgets('a saved address not yet proven: Not Verified, and Verify sends to it', (tester) async {
    await pump(tester, saved: 'pooja@zenith.in');
    expect(key('work-email-unverified'), findsOneWidget);
    expect(find.text('Not Verified'), findsOneWidget);
    await tapKey(tester, 'work-email-verify');
    expect(repo.sent, ['pooja@zenith.in']);
    expect(find.text('We sent a 6-digit code to pooja@zenith.in.'), findsOneWidget);
    await tester.enterText(key('work-email-code'), '123456');
    await tester.pump();
    await tapKey(tester, 'work-email-verify');
    expect(verified, ['pooja@zenith.in']);
    expect(key('work-email-verified'), findsOneWidget);
  });

  testWidgets('the form\'s sentence shows under an unproven address; the API\'s refusal replaces it', (tester) async {
    final c = await pump(
      tester,
      saved: 'pooja@zenith.in',
      error: 'Confirm your business email with the code we send to it',
    );
    expect(find.text('Confirm your business email with the code we send to it'), findsOneWidget);
    c.markUnverified('Confirm your work email before you send an enquiry.');
    await tester.pump();
    expect(find.text('Confirm your work email before you send an enquiry.'), findsOneWidget);
    expect(find.text('Confirm your business email with the code we send to it'), findsNothing);
  });

  testWidgets('the label carries no star, and takes the host form\'s type and box when it gives them', (tester) async {
    await pump(tester);
    expect(find.text('Work Email'), findsOneWidget);
    expect(find.textContaining('*'), findsNothing, reason: 'the forms mark no required field');

    final hostLabel = const TextStyle(fontSize: 13, color: Colors.teal);
    final hostInput = const TextStyle(fontSize: 15, color: Colors.indigo);
    const hostBorder = OutlineInputBorder(borderSide: BorderSide(color: Colors.orange));
    final c = WorkEmailController(repository: repo);
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ListView(
            children: [
              WorkEmailField(
                controller: c,
                labelStyle: hostLabel,
                inputStyle: hostInput,
                decoration: ({hint, error}) =>
                    InputDecoration(hintText: hint, errorText: error, enabledBorder: hostBorder),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.widget<Text>(find.text('Work Email')).style, hostLabel);
    final box = tester.widget<TextField>(key('work-email-input'));
    expect(box.style, hostInput);
    expect(box.decoration!.enabledBorder, hostBorder);
    expect(box.decoration!.hintText, 'you@yourcompany.com');
    await tester.enterText(key('work-email-input'), 'pooja@zenith.in');
    await tester.pump();
    await tapKey(tester, 'work-email-send');
    final code = tester.widget<TextField>(key('work-email-code'));
    expect(code.decoration!.enabledBorder, hostBorder);
    expect(code.decoration!.labelText, '6-Digit Code');
  });

  testWidgets('every label, button and chip is in Title Case', (tester) async {
    await pump(tester, saved: 'pooja@zenith.in');
    for (final word in ['Work Email', 'Not Verified', 'Verify', 'Change']) {
      expect(find.text(word), findsOneWidget, reason: word);
    }
    await tapKey(tester, 'work-email-change');
    expect(find.textContaining('Work Email'), findsOneWidget);
    for (final word in ['Send Code', 'Cancel']) {
      expect(find.text(word), findsOneWidget, reason: word);
    }
    await tapKey(tester, 'work-email-send');
    expect(find.text('6-Digit Code'), findsOneWidget);
    expect(find.text('Send Again'), findsOneWidget);
    for (final lower in ['Work email', 'Send code', 'Send again', 'Not verified', '6-digit code']) {
      expect(find.text(lower), findsNothing, reason: lower);
    }
  });
}
