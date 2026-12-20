/// The job page as the website's `JobDetailPane`: the bar for whoever is looking (the company's posters manage the
/// job, an applicant sees where their application stands, a closed job says so), the posting's facts and rating in the
/// header, its sections in the website's order, Similar Jobs, and a mentor's recommendation carried to the application.
library;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/detail_sheet.dart';
import 'package:icr_mobile/features/career/company_insights_controller.dart' show InsightsTab;
import 'package:icr_mobile/features/career/company_insights_screen.dart';
import 'package:icr_mobile/features/jobs/job_detail_controller.dart';
import 'package:icr_mobile/features/jobs/job_detail_sheet.dart';
import 'package:icr_mobile/features/jobs/job_models.dart';
import 'package:icr_mobile/features/jobs/widgets/job_row.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'jobs_fakes.dart';

/// The job source, with the seat on the company's hiring team and each job's page by id.
class _PageRepo extends SpyJobsRepository {
  _PageRepo({this.seat = HiringTeamSeat.none, this.pages = const {}});

  final HiringTeamSeat seat;

  /// Each job's page by id, for the similar jobs a test opens.
  final Map<String, Job> pages;

  @override
  Future<HiringTeamSeat> hiringTeamSeatAt(JobCompany company) async => seat;

  @override
  Future<Job> detail(String id) async => pages[id] ?? await super.detail(id);
}

/// "Now" for every test: 11 Dec 2026.
final _now = DateTime(2026, 12, 11, 10);

Job _job({
  String id = 'j1',
  String status = 'OPEN',
  DateTime? applyDeadline,
  bool applied = false,
  String? applicationId,
  String? applicationStage,
  JobCompany company = const JobCompany(id: 'co-1', name: 'Acme Facilities'),
  String? shift,
  String? seniority,
  String? department,
  String? highlight,
  List<String> skills = const [],
  List<String> preferredSkills = const [],
  List<String> qualifications = const [],
  List<String> preferredQualifications = const [],
  List<String> educationQualifications = const [],
  List<String> preferredIndustries = const [],
  List<String> benefits = const [],
  List<String> diversityCategories = const [],
  List<String> disabilityTypes = const [],
  List<String> diversityPerks = const [],
  bool diversityOnly = false,
  String genderPreference = 'ANY',
  bool relocationRequired = false,
  bool relocationAssistance = false,
  int? experienceMin,
  int? experienceMax,
}) => Job(
  id: id,
  title: 'Facilities Manager',
  company: company,
  city: 'Mumbai',
  country: 'India',
  workMode: WorkMode.onsite,
  easyApply: true,
  descriptionHtml: '<p>Run the estate.</p>',
  status: status,
  applyDeadline: applyDeadline,
  applied: applied,
  applicationId: applicationId,
  applicationStage: applicationStage,
  shift: shift,
  seniority: seniority,
  department: department,
  highlight: highlight,
  skills: skills,
  preferredSkills: preferredSkills,
  qualifications: qualifications,
  preferredQualifications: preferredQualifications,
  educationQualifications: educationQualifications,
  preferredIndustries: preferredIndustries,
  benefits: benefits,
  diversityCategories: diversityCategories,
  disabilityTypes: disabilityTypes,
  diversityPerks: diversityPerks,
  diversityOnly: diversityOnly,
  genderPreference: genderPreference,
  relocationRequired: relocationRequired,
  relocationAssistance: relocationAssistance,
  experienceMin: experienceMin,
  experienceMax: experienceMax,
);

class _Page {
  _Page(this.repo, this.links, this.controller);

  final _PageRepo repo;
  final RecordingLinks links;
  final JobDetailController controller;
}

Future<_Page> _pump(
  WidgetTester tester,
  Job job, {
  HiringTeamSeat seat = HiringTeamSeat.none,
  List<Job>? similar,
  Map<String, Job> pages = const {},
  double width = 390,
  double textScale = 1,
  ValueChanged<Job>? onChanged,
}) async {
  tester.view.physicalSize = Size(width, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = _PageRepo(seat: seat, pages: pages)
    ..detailAnswer = job
    ..similarAnswer = similar;
  final links = RecordingLinks();
  final controller = JobDetailController(
    repository: repo,
    seed: job,
    links: links,
    onChanged: onChanged,
    clock: () => _now,
  );
  addTearDown(controller.dispose);
  await tester.runAsync(controller.load);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      // The phone's font size (Android's Large is 1.15, Largest 1.3).
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: ChangeNotifierProvider.value(
        value: controller,
        child: const Scaffold(
          body: Column(
            children: [
              Expanded(child: JobSheetBody()),
              JobSheetBar(),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return _Page(repo, links, controller);
}

/// The sheet as the app opens it, over a page, through [showJobDetail].
Future<_PageRepo> _openSheet(
  WidgetTester tester,
  Job job, {
  _PageRepo? repo,
  List<Job>? similar,
  Map<String, Job> pages = const {},
  String? referredBy,
}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final source = (repo ?? _PageRepo(pages: pages))
    ..detailAnswer = job
    ..similarAnswer = similar;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showJobDetail(context, job, repository: source, links: RecordingLinks(), referredBy: referredBy),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  return source;
}

/// [f] drawn on the sheet itself, not on the page under it.
Finder _onSheet(Finder f) => find.descendant(of: find.byType(DetailSheetFrame), matching: f);

Finder _inBar(Finder f) => find.descendant(of: find.byType(JobSheetBar), matching: f);
Finder _inBody(Finder f) => find.descendant(of: find.byType(JobSheetBody), matching: f);
Finder _within(String key, Finder f) => find.descendant(of: find.byKey(ValueKey(key)), matching: f);

void main() {
  setUpAll(loadAppFonts);

  group('the bar, as the website\'s apply slot', () {
    testWidgets('a poster manages the job: View Applicants and Edit Job, no Easy Apply', (tester) async {
      final page = await _pump(tester, _job(), seat: HiringTeamSeat.poster);
      expect(_inBar(find.text('View Applicants')), findsOneWidget);
      expect(_inBar(find.text('Edit Job')), findsOneWidget);
      expect(_inBar(find.text('Easy Apply')), findsNothing);
      expect(
        find.text('You post jobs for Acme Facilities, so you manage this one rather than apply to it.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('view-applicants')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-job')));
      await tester.pumpAndSettle();
      expect(page.links.paths, ['/manage/jobs/j1/pipeline', '/manage/jobs/j1/edit']);
    });

    testWidgets('on a 360 dp phone with a large font, View Applicants and Edit Job still fit', (tester) async {
      await _pump(tester, _job(), seat: HiringTeamSeat.poster, width: 360, textScale: 1.3);
      expect(tester.takeException(), isNull);
      expect(_inBar(find.byKey(const ValueKey('view-applicants'))), findsOneWidget);
      expect(_inBar(find.byKey(const ValueKey('edit-job'))), findsOneWidget);
    });

    testWidgets('an application says where it stands and opens it', (tester) async {
      final page = await _pump(tester, _job(applied: true, applicationId: 'a1', applicationStage: 'INTERVIEW'));
      // The stage itself, as the website's job page words it (`JobDetailPane.stageWords`, "Applied — interview"); My
      // Jobs and My Applications word the same application in the tracker's words ("Interviewing").
      expect(_inBar(find.text('Applied • Interview')), findsOneWidget, reason: "the job page's word for the stage");
      expect(_inBar(find.text('Easy Apply')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('applied')));
      await tester.pumpAndSettle();
      expect(page.links.paths, ['/career/applications/a1']);
    });

    testWidgets('an application still at Applied reads "Applied"', (tester) async {
      await _pump(tester, _job(applied: true, applicationId: 'a1', applicationStage: 'APPLIED'));
      expect(_inBar(find.text('Applied')), findsOneWidget);
    });

    testWidgets('a job past its closing date says Applications Closed, in the bar and the status line', (tester) async {
      final page = await _pump(tester, _job(applyDeadline: DateTime(2026, 12, 1)));
      expect(_inBar(find.text('Applications Closed')), findsOneWidget);
      expect(_inBar(find.text('Easy Apply')), findsNothing);
      expect(tester.widget<Text>(find.byKey(const ValueKey('job-status'))).data, 'Applications Closed');
      expect(find.byKey(const ValueKey('apply-by')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('applications-closed')), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Submit Application'), findsNothing, reason: 'no form opens');
      expect(page.repo.applications, isEmpty);
    });

    testWidgets('a closed job says the same', (tester) async {
      await _pump(tester, _job(status: 'CLOSED'));
      expect(_inBar(find.text('Applications Closed')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('job-status'))).data, 'Applications Closed');
      await tester.tap(find.byKey(const ValueKey('applications-closed')), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Submit Application'), findsNothing);
    });
  });

  group('the header', () {
    testWidgets('the shift, seniority, department and closing date are chips', (tester) async {
      await _pump(
        tester,
        _job(shift: 'DAY', seniority: 'SENIOR', department: 'Operations', applyDeadline: DateTime(2027, 1, 12)),
      );
      for (final chip in ['Day Shift', 'Senior', 'Operations', 'Apply by 12 Jan 2027']) {
        expect(_within('fact-chips', find.text(chip)), findsOneWidget, reason: chip);
      }
    });

    testWidgets('a department the line under the title already ends with is not repeated', (tester) async {
      await _pump(tester, _job(department: 'Operations', highlight: 'Facility management • Operations', shift: 'DAY'));
      expect(_within('fact-chips', find.text('Day Shift')), findsOneWidget);
      expect(_within('fact-chips', find.text('Operations')), findsNothing);
    });

    testWidgets('a department the line under the title cuts off is a chip after all', (tester) async {
      const department = 'Mechanical, Electrical & Plumbing';
      await _pump(
        tester,
        _job(department: department, highlight: 'Integrated Facility Management • $department'),
        width: 360,
      );
      expect(_within('fact-chips', find.text(department)), findsOneWidget);
    });

    testWidgets('a rated company shows its stars and count, which open its reviews', (tester) async {
      await _pump(
        tester,
        _job(
          company: const JobCompany(id: 'co-1', name: 'Acme Facilities', rating: 4.2, ratingCount: 12),
        ),
      );
      expect(_within('company-rating', find.text('4.2')), findsOneWidget);
      expect(_within('company-rating', find.text('(12)')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('company-rating')));
      await tester.pumpAndSettle();
      expect(tester.widget<CompanyInsightsScreen>(find.byType(CompanyInsightsScreen)).tab, InsightsTab.reviews);
    });

    testWidgets('a screen reader reaches the rating on its own, and it opens the reviews', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        _job(
          company: const JobCompany(id: 'co-1', name: 'Acme Facilities', rating: 4.2, ratingCount: 12),
        ),
      );
      final rating = find.semantics.byLabel('4.2 stars from 12 reviews');
      expect(rating, findsOne, reason: 'its own node, not merged into the company row');
      expect(rating.evaluate().single.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      tester.semantics.tap(rating);
      await tester.pumpAndSettle();
      expect(tester.widget<CompanyInsightsScreen>(find.byType(CompanyInsightsScreen)).tab, InsightsTab.reviews);
      semantics.dispose();
    });

    testWidgets("More's Reviews & Salaries opens the company's reviews, as the website's link does", (tester) async {
      // `JobDetailPane`'s "Reviews & salaries" goes to the careers page's `?tab=reviews`; salaries and interviews
      // left the company page in October, so the row no longer names them.
      await _pump(tester, _job());
      await tester.tap(find.byIcon(LucideIcons.ellipsis));
      await tester.pumpAndSettle();
      expect(find.text('Reviews, Salaries and Interviews'), findsNothing);

      await tester.tap(find.text('Reviews & Salaries'));
      await tester.pumpAndSettle();
      expect(tester.widget<CompanyInsightsScreen>(find.byType(CompanyInsightsScreen)).tab, InsightsTab.reviews);
    });

    testWidgets('a company with no reviews shows no rating', (tester) async {
      await _pump(
        tester,
        _job(
          company: const JobCompany(id: 'co-1', name: 'Acme Facilities', rating: 0, ratingCount: 0),
        ),
      );
      expect(find.byKey(const ValueKey('company-rating')), findsNothing);
    });

    testWidgets('a diversity-only open job tells a seeker they will confirm it when applying', (tester) async {
      await _pump(tester, _job(diversityOnly: true, diversityCategories: const ['WOMEN']));
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('open-only-note'))).data,
        'Open only to women candidates. You will confirm this when you apply.',
      );
    });
  });

  group('the sections, in the website\'s order', () {
    testWidgets('Qualifications & Experience: who it is for in chips, then required, preferred and industry', (
      tester,
    ) async {
      await _pump(
        tester,
        _job(
          diversityOnly: true,
          diversityCategories: const ['WOMEN'],
          experienceMin: 3,
          experienceMax: 7,
          educationQualifications: const ['UG_BTECH_MECHANICAL'],
          genderPreference: 'FEMALE',
          relocationRequired: true,
          qualifications: const ['Five years running a campus'],
          preferredQualifications: const ['An IFMA credential'],
          preferredIndustries: const ['FM_SERVICES'],
        ),
      );
      Finder inSection(String text) => _within('qualifications-section', find.text(text));
      expect(inSection('Qualifications & Experience'), findsOneWidget);
      for (final chip in [
        'Only for women candidates',
        '3–7 Yrs Exp',
        'B.Tech / B.E. · Mechanical',
        'Female Only',
        'Must Be Willing to Relocate',
      ]) {
        expect(inSection(chip), findsOneWidget, reason: chip);
      }
      expect(inSection('Required'), findsOneWidget);
      expect(inSection('Five years running a campus'), findsOneWidget);
      expect(inSection('Preferred'), findsOneWidget);
      expect(inSection('An IFMA credential'), findsOneWidget);
      expect(inSection('Preferred Industry'), findsOneWidget);
      expect(inSection('Facility Management Services'), findsOneWidget);
    });

    testWidgets('Diversity & Inclusion names the disability types for a job opened to that group alone', (
      tester,
    ) async {
      await _pump(
        tester,
        _job(diversityCategories: const ['DIFFERENTLY_ABLED'], disabilityTypes: const ['Locomotor', 'Visual']),
      );
      expect(_within('diversity-section', find.text('Persons with Disabilities')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('disability-types'))).data,
        'Disability types: Locomotor, Visual',
      );
    });

    testWidgets('Diversity & Inclusion: beside another group no disability line, and perks under their group', (
      tester,
    ) async {
      await _pump(
        tester,
        _job(
          diversityCategories: const ['WOMEN', 'DIFFERENTLY_ABLED'],
          diversityPerks: const ['Maternity leaves', 'Flexi working', 'Free lunch'],
        ),
      );
      expect(find.byKey(const ValueKey('disability-types')), findsNothing);
      expect(_within('diversity-section', find.text('Women')), findsOneWidget);
      expect(_within('diversity-section', find.text('Perks for Women')), findsOneWidget);
      expect(_within('diversity-section', find.text('Maternity leaves')), findsOneWidget);
      expect(_within('diversity-section', find.text('Perks for These Candidates')), findsOneWidget);
      expect(_within('diversity-section', find.text('Free lunch')), findsOneWidget);
    });

    testWidgets('Perks & Benefits lists the benefits and relocation assistance', (tester) async {
      await _pump(tester, _job(benefits: const ['Health insurance', 'Cab facility'], relocationAssistance: true));
      for (final line in ['Perks & Benefits', 'Health insurance', 'Cab facility', 'Relocation assistance']) {
        expect(_within('benefits-section', find.text(line)), findsOneWidget, reason: line);
      }
    });

    testWidgets('no benefits and no relocation assistance: no Perks & Benefits', (tester) async {
      await _pump(tester, _job());
      expect(find.byKey(const ValueKey('benefits-section')), findsNothing);
      expect(find.byKey(const ValueKey('diversity-section')), findsNothing);
    });

    testWidgets('Skills: the required ones, then Nice to Have with the preferred', (tester) async {
      await _pump(tester, _job(skills: const ['HVAC', 'BMS'], preferredSkills: const ['Energy audits']));
      expect(_within('skills-section', find.text('Skills')), findsOneWidget);
      expect(_within('skills-section', find.text('HVAC')), findsOneWidget);
      expect(_within('skills-section', find.text('BMS')), findsOneWidget);
      expect(_within('skills-section', find.text('Nice to Have')), findsOneWidget);
      expect(_within('skills-section', find.text('Energy audits')), findsOneWidget);
      final skills = tester.getTopLeft(find.byKey(const ValueKey('skills-section'))).dy;
      final about = tester.getTopLeft(_inBody(find.text('About the Job'))).dy;
      expect(skills, greaterThan(about), reason: 'after About the Job');
    });
  });

  group('Similar Jobs', () {
    Job similar(String id) => Job(
      id: id,
      title: 'Role $id',
      company: JobCompany(id: 'c-$id', name: 'Company $id'),
      city: 'Pune',
      country: 'India',
    );

    testWidgets('shows four at most, and one opens its own page', (tester) async {
      final rows = [
        for (final id in ['s1', 's2', 's3', 's4', 's5']) similar(id),
      ];
      await _pump(tester, _job(), similar: rows, pages: {'s1': similar('s1')});
      await tester.ensureVisible(find.byKey(const ValueKey('similar-jobs')));
      await tester.pumpAndSettle();
      expect(_within('similar-jobs', find.text('Similar Jobs')), findsOneWidget);
      expect(_within('similar-jobs', find.byType(JobRow)), findsNWidgets(4));
      expect(_within('similar-jobs', find.text('Role s5')), findsNothing);

      await tester.tap(_within('similar-jobs', find.text('Role s1')));
      await tester.pumpAndSettle();
      expect(find.byType(JobSheetBody), findsNWidgets(2), reason: 'its page opens over this one');
      expect(find.text('Role s1'), findsWidgets);
    });

    testWidgets('none when the API has none', (tester) async {
      await _pump(tester, _job());
      expect(find.byKey(const ValueKey('similar-jobs')), findsNothing);
    });

    Finder rowBookmark(String title, IconData icon) => find.descendant(
      of: find.ancestor(of: find.text(title), matching: find.byType(JobRow)),
      matching: find.byIcon(icon),
    );

    testWidgets('a row\'s bookmark saves the job, the row follows, and the screen underneath is told', (tester) async {
      final told = <Job>[];
      final page = await _pump(tester, _job(), similar: [similar('s1'), similar('s2')], onChanged: told.add);
      await tester.ensureVisible(find.byKey(const ValueKey('similar-jobs')));
      await tester.pumpAndSettle();

      await tester.tap(rowBookmark('Role s1', LucideIcons.bookmark));
      await tester.pump();
      expect(page.repo.saves, [(jobId: 's1', saved: true)]);
      expect(rowBookmark('Role s1', LucideIcons.bookmarkCheck), findsOneWidget);
      expect(rowBookmark('Role s2', LucideIcons.bookmark), findsOneWidget, reason: 'the other row is untouched');
      expect(told.map((j) => (j.id, j.saved)), [('s1', true)]);

      await tester.tap(rowBookmark('Role s1', LucideIcons.bookmarkCheck));
      await tester.pump();
      expect(page.repo.saves.last, (jobId: 's1', saved: false));
      expect(rowBookmark('Role s1', LucideIcons.bookmark), findsOneWidget);
    });

    testWidgets('a refused bookmark puts the row back and says why, on the sheet', (tester) async {
      final repo = _PageRepo()..setSavedError = ApiError('Saving is off.', statusCode: 503);
      await _openSheet(tester, _job(), repo: repo, similar: [similar('s1')]);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('similar-jobs')),
        300,
        scrollable: find.descendant(of: find.byType(JobSheetBody), matching: find.byType(Scrollable)),
      );
      await tester.pumpAndSettle();

      await tester.tap(rowBookmark('Role s1', LucideIcons.bookmark));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 750));
      expect(repo.saves, [(jobId: 's1', saved: true)]);
      expect(rowBookmark('Role s1', LucideIcons.bookmarkCheck), findsNothing);
      expect(rowBookmark('Role s1', LucideIcons.bookmark), findsOneWidget, reason: 'the row flips back');
      expect(_onSheet(find.text('Saving is off.')), findsOneWidget);
    });

    testWidgets('a bookmark made on the similar job\'s own page reaches its row here and the screen underneath', (
      tester,
    ) async {
      final told = <Job>[];
      final page = await _pump(
        tester,
        _job(),
        similar: [similar('s1')],
        pages: {'s1': similar('s1')},
        onChanged: told.add,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('similar-jobs')));
      await tester.pumpAndSettle();
      await tester.tap(_within('similar-jobs', find.text('Role s1')));
      await tester.pumpAndSettle();
      expect(find.byType(JobSheetBar), findsNWidgets(2));

      final nestedBar = find.byType(JobSheetBar).last;
      await tester.tap(find.descendant(of: nestedBar, matching: find.byIcon(LucideIcons.bookmark)));
      await tester.pumpAndSettle();
      expect(page.repo.saves, [(jobId: 's1', saved: true)]);
      expect(page.controller.similar.single.saved, isTrue);
      expect(told.last.id, 's1');
      expect(told.last.saved, isTrue);

      Navigator.of(tester.element(nestedBar)).pop();
      await tester.pumpAndSettle();
      expect(find.byType(JobSheetBar), findsOneWidget);
      expect(rowBookmark('Role s1', LucideIcons.bookmarkCheck), findsOneWidget, reason: 'the row here follows');
    });
  });

  testWidgets('a mentor\'s recommendation goes with the application as referredById', (tester) async {
    final repo = await _openSheet(tester, _job(), referredBy: 'm1');
    await tester.tap(_inBar(find.text('Easy Apply')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Submit Application'));
    await tester.tap(find.text('Submit Application'));
    await tester.pumpAndSettle();
    expect(repo.applications.single.referredById, 'm1');
    expect(_onSheet(find.text('Application sent to Acme Facilities.')), findsOneWidget, reason: 'said on the sheet');
  });

  group('what the sheet says is drawn on the sheet, where the member is looking', () {
    testWidgets('a refused bookmark', (tester) async {
      await _openSheet(tester, _job(), repo: _PageRepo()..setSavedError = ApiError('Saving is off.', statusCode: 503));
      await tester.tap(_inBar(find.byIcon(LucideIcons.bookmark)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 750));
      expect(_onSheet(find.text('Saving is off.')), findsOneWidget);
      expect(_onSheet(find.byType(SnackBar)), findsOneWidget);
    });

    testWidgets('"+ Follow" says so on the company page it opens, not under it', (tester) async {
      await _openSheet(tester, _job());
      await tester.scrollUntilVisible(
        find.text('+ Follow'),
        300,
        scrollable: find.descendant(of: find.byType(JobSheetBody), matching: find.byType(Scrollable)),
      );
      await tester.tap(find.text('+ Follow'));
      await tester.pumpAndSettle();
      expect(find.byType(CompanyInsightsScreen), findsOneWidget);
      expect(
        find.descendant(of: find.byType(CompanyInsightsScreen), matching: find.text(JobSheetBody.followNotice)),
        findsOneWidget,
      );
    });
  });
}
