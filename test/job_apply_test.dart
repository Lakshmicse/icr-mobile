/// Easy Apply as the website's `ApplyDialog`: the form starts from what the profile holds (the groups declared, the
/// gender, the expected salary), asks only what is missing, says before anything is sent when the gender on file
/// rules the member out, and takes a new résumé on the spot.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/jobs/apply_rules.dart';
import 'package:icr_mobile/features/jobs/apply_sheet.dart';
import 'package:icr_mobile/features/jobs/job_detail_controller.dart';
import 'package:icr_mobile/features/jobs/job_models.dart';
import 'package:icr_mobile/features/jobs/resume_upload.dart' show PickResumeFile;

import 'helpers/fonts.dart';
import 'jobs_fakes.dart';

Job _job({
  bool diversityOnly = false,
  List<String> diversityCategories = const [],
  String genderPreference = 'ANY',
  bool requireResume = false,
}) => Job(
  id: 'j1',
  title: 'Facilities Manager',
  company: const JobCompany(id: 'co-1', name: 'Acme Facilities'),
  city: 'Mumbai',
  country: 'India',
  diversityOnly: diversityOnly,
  diversityCategories: diversityCategories,
  genderPreference: genderPreference,
  requireResume: requireResume,
);

/// Opens the form for [job] from a button, as the sheet does. With [throughSheet] it goes through
/// [startApplication] (which reads the profile, the résumés and the quota); otherwise [ApplyForm] is shown with
/// [facts] and [resumes] as given.
Future<SpyJobsRepository> _open(
  WidgetTester tester,
  Job job, {
  SpyJobsRepository? repo,
  bool throughSheet = false,
  ApplicantFacts? facts = const ApplicantFacts(),
  List<ResumeChoice> resumes = const [],
  PickResumeFile? pickResume,
  VoidCallback? onGenderHelp,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final spy = repo ?? SpyJobsRepository();
  final controller = JobDetailController(repository: spy, seed: job, links: RecordingLinks());
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => throughSheet
                ? startApplication(context, controller)
                : showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ApplyForm(
                      controller: controller,
                      needsPhone: false,
                      resumes: resumes,
                      facts: facts,
                      pickResume: pickResume ?? () async => null,
                      onGenderHelp: onGenderHelp,
                    ),
                  ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  return spy;
}

Future<void> _submit(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Submit Application'));
  await tester.tap(find.text('Submit Application'), warnIfMissed: false);
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pump();
}

String? _text(WidgetTester tester, String key) {
  final widget = tester.widget(find.byKey(ValueKey(key)));
  if (widget is Text) return widget.data;
  return tester
      .widgetList<Text>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Text)))
      .first
      .data;
}

void main() {
  setUpAll(loadAppFonts);

  group('what the profile already holds', () {
    testWidgets('the expected salary starts from the profile, and typing replaces it', (tester) async {
      final repo = SpyJobsRepository()..factsAnswer = const ApplicantFacts(desiredSalaryMin: 1200000);
      await _open(tester, _job(), repo: repo, throughSheet: true);
      final salary = find.byKey(const ValueKey('apply-salary'));
      expect(tester.widget<TextField>(salary).controller!.text, '1200000');

      await tester.enterText(salary, '1500000');
      await _submit(tester);
      expect(repo.applications.single.expectedSalary, 1500000);
    });

    testWidgets('a declaration on file that covers the role is said, not asked again, and nothing is sent', (
      tester,
    ) async {
      final repo = SpyJobsRepository()..factsAnswer = const ApplicantFacts(identities: ['WOMEN'], gender: 'WOMAN');
      await _open(
        tester,
        _job(diversityOnly: true, diversityCategories: const ['WOMEN', 'EX_DEFENCE']),
        repo: repo,
        throughSheet: true,
      );
      expect(find.byKey(const ValueKey('apply-eligibility')), findsOneWidget);
      expect(
        _text(tester, 'apply-diversity-covered'),
        'This role is open only to women or ex-defence candidates. Your profile declaration already covers it.',
      );
      expect(find.byType(CheckboxListTile), findsNothing);

      await _submit(tester);
      expect(repo.applications.single.diversityIdentities, isNull);
    });

    testWidgets('a declaration that does not cover it: "I identify as" rows, and none ticked sends nothing', (
      tester,
    ) async {
      final repo = await _open(
        tester,
        _job(diversityOnly: true, diversityCategories: const ['EX_DEFENCE', 'LGBTQ']),
        facts: const ApplicantFacts(identities: ['WOMEN'], gender: 'WOMAN'),
      );
      expect(
        _text(tester, 'apply-diversity-note'),
        'This role is open only to ex-defence or LGBTQ+ candidates. Confirm below to apply.',
      );
      expect(find.text('I identify as: Ex-Defence Personnel'), findsOneWidget);
      expect(find.text('I identify as: LGBTQ+'), findsOneWidget);

      await _submit(tester);
      expect(find.text('Confirm your eligibility first.'), findsOneWidget);
      expect(repo.applications, isEmpty);

      await _tapKey(tester, 'apply-diversity-LGBTQ');
      await _submit(tester);
      expect(repo.applications.single.diversityIdentities, ['LGBTQ']);
    });

    testWidgets('the disabilities group reads "Persons with Disabilities"', (tester) async {
      await _open(tester, _job(diversityOnly: true, diversityCategories: const ['DIFFERENTLY_ABLED']));
      expect(find.text('I identify as: Persons with Disabilities'), findsOneWidget);
    });
  });

  group('a role for one gender', () {
    testWidgets('a gender on file that does not match says so, offers support, and sends nothing', (tester) async {
      var helped = 0;
      final repo = await _open(
        tester,
        _job(genderPreference: 'FEMALE'),
        facts: const ApplicantFacts(gender: 'MAN'),
        onGenderHelp: () => helped++,
      );
      expect(
        _text(tester, 'apply-gender-locked'),
        'This role accepts applications only from female candidates. The gender on your profile does not match, '
        'so you cannot apply to this role.',
      );
      expect(find.byKey(const ValueKey('apply-gender-WOMAN')), findsNothing, reason: 'nothing to choose');

      await tester.tap(find.text('Contact ICR Support'));
      await tester.pump();
      expect(helped, 1);

      await _submit(tester);
      expect(repo.applications, isEmpty);
    });

    testWidgets('a gender on file that matches is not asked, and none is sent', (tester) async {
      final repo = await _open(
        tester,
        _job(genderPreference: 'FEMALE'),
        facts: const ApplicantFacts(gender: 'WOMAN'),
      );
      expect(find.byKey(const ValueKey('apply-gender-note')), findsNothing);
      expect(find.byKey(const ValueKey('apply-gender-WOMAN')), findsNothing);
      expect(find.byKey(const ValueKey('apply-eligibility')), findsNothing);

      await _submit(tester);
      expect(repo.applications.single.gender, isNull);
    });

    testWidgets('an open gender is asked; a gender the role does not take is refused here, the right one sent', (
      tester,
    ) async {
      final repo = await _open(
        tester,
        _job(genderPreference: 'FEMALE'),
        facts: const ApplicantFacts(gender: 'PREFER_NOT_TO_SAY'),
      );
      expect(
        _text(tester, 'apply-gender-note'),
        'This role accepts applications only from female candidates. Choose your gender to apply.',
      );
      expect(find.text('Prefer Not to Say'), findsOneWidget);

      await _tapKey(tester, 'apply-gender-MAN');
      expect(_text(tester, 'apply-gender-problem'), 'This role accepts applications only from female candidates.');
      await _submit(tester);
      expect(repo.applications, isEmpty);

      await _tapKey(tester, 'apply-gender-WOMAN');
      expect(find.byKey(const ValueKey('apply-gender-problem')), findsNothing);
      await _submit(tester);
      expect(repo.applications.single.gender, 'WOMAN');
    });

    testWidgets('ticking Women with an open gender asks for it, and Male is refused', (tester) async {
      final repo = await _open(
        tester,
        _job(diversityOnly: true, diversityCategories: const ['WOMEN', 'EX_DEFENCE']),
        facts: const ApplicantFacts(),
      );
      expect(find.byKey(const ValueKey('apply-gender-note')), findsNothing, reason: 'nothing ticked yet');

      await _tapKey(tester, 'apply-diversity-WOMEN');
      expect(_text(tester, 'apply-gender-note'), womenGroupsAskGender);
      await _submit(tester);
      expect(find.text('Choose your gender to apply.'), findsOneWidget);
      expect(repo.applications, isEmpty);

      await _tapKey(tester, 'apply-gender-MAN');
      expect(
        _text(tester, 'apply-gender-problem'),
        '“Women” and “Women Returning to Work” do not go with the gender Male. Change one of them.',
      );
      await _submit(tester);
      expect(repo.applications, isEmpty);

      await _tapKey(tester, 'apply-gender-WOMAN');
      await _submit(tester);
      expect(repo.applications.single.gender, 'WOMAN');
      expect(repo.applications.single.diversityIdentities, ['WOMEN']);
    });

    testWidgets('a profile that cannot be read: the groups and the gender are asked, and a refusal is explained', (
      tester,
    ) async {
      final repo = SpyJobsRepository()
        ..factsError = ApiError('Internal server error', statusCode: 500)
        ..applyError = ApiError(genderOnlySentence('FEMALE')!, statusCode: 400);
      await _open(
        tester,
        _job(genderPreference: 'FEMALE', diversityOnly: true, diversityCategories: const ['EX_DEFENCE']),
        repo: repo,
        throughSheet: true,
      );
      expect(find.byKey(const ValueKey('apply-diversity-EX_DEFENCE')), findsOneWidget);
      expect(find.byKey(const ValueKey('apply-gender-WOMAN')), findsOneWidget);

      await _tapKey(tester, 'apply-diversity-EX_DEFENCE');
      await _tapKey(tester, 'apply-gender-WOMAN');
      await _submit(tester);
      expect(repo.applications.single.gender, 'WOMAN');
      expect(
        find.text(
          'Your ICR profile already holds a different gender, and it locks once set. Ask ICR support to correct it, '
          'then apply again.',
        ),
        findsOneWidget,
      );
    });
  });

  group('the résumé to send', () {
    const library = [
      ResumeChoice(id: 'r1', title: 'Facilities CV', hasFile: true, format: 'PDF', isDefault: true),
      ResumeChoice(id: 'r2', title: 'Operations CV', hasFile: true, format: 'DOCX'),
      ResumeChoice(id: 'r3', title: 'My ICR résumé'),
    ];

    testWidgets('each row says what its file is, or Profile Only', (tester) async {
      await _open(tester, _job(requireResume: true), resumes: library);
      expect(find.text('This job requires a résumé. Choose which one the recruiter sees.'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('resume-r1')), matching: find.text('PDF')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('resume-r2')), matching: find.text('DOCX')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('resume-r3')), matching: find.text('Profile Only')),
        findsOneWidget,
      );
    });

    testWidgets('a new PDF is uploaded, chosen and sent', (tester) async {
      final repo = await _open(
        tester,
        _job(),
        resumes: library,
        pickResume: () async => ResumeFile(bytes: List.filled(2048, 1), name: 'Site Lead CV.pdf'),
      );
      expect(find.text('Choose which résumé the recruiter sees.'), findsOneWidget);
      expect(find.text('New uploads are saved to your résumé library for next time.'), findsOneWidget);
      await _tapKey(tester, 'apply-upload-resume');
      await tester.pumpAndSettle();
      expect(repo.uploads.single.name, 'Site Lead CV.pdf');
      expect(find.text('Site Lead CV'), findsOneWidget);

      await _submit(tester);
      expect(repo.applications.single.resumeId, 'demo-upload-1');
    });

    testWidgets('a file the upload refuses is said here, and nothing is uploaded', (tester) async {
      var next = ResumeFile(bytes: const [1, 2, 3], name: 'notes.txt');
      final repo = await _open(tester, _job(), pickResume: () async => next);
      await _tapKey(tester, 'apply-upload-resume');
      await tester.pumpAndSettle();
      expect(_text(tester, 'apply-upload-problem'), resumeUploadFailed);

      next = ResumeFile(bytes: const [], name: 'big.pdf', size: 11 * 1024 * 1024);
      await _tapKey(tester, 'apply-upload-resume');
      await tester.pumpAndSettle();
      expect(_text(tester, 'apply-upload-problem'), resumeUploadFailed);
      expect(repo.uploads, isEmpty);
    });

    testWidgets('an upload the API refuses shows its sentence', (tester) async {
      final repo = SpyJobsRepository()
        ..uploadError = ApiError('You can keep 5 résumés. Delete one to add another.', statusCode: 400);
      await _open(
        tester,
        _job(),
        repo: repo,
        pickResume: () async => ResumeFile(bytes: const [1], name: 'cv.pdf'),
      );
      await _tapKey(tester, 'apply-upload-resume');
      await tester.pumpAndSettle();
      expect(_text(tester, 'apply-upload-problem'), 'You can keep 5 résumés. Delete one to add another.');
    });

    testWidgets('with five résumés the library is full', (tester) async {
      var picked = 0;
      await _open(
        tester,
        _job(),
        resumes: [for (var i = 1; i <= 5; i++) ResumeChoice(id: 'r$i', title: 'CV $i')],
        pickResume: () async {
          picked++;
          return null;
        },
      );
      expect(find.text('Library Full (5)'), findsOneWidget);
      expect(tester.widget<TextButton>(find.byKey(const ValueKey('apply-upload-resume'))).onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('apply-upload-resume')), warnIfMissed: false);
      await tester.pump();
      expect(picked, 0);
    });
  });
}
