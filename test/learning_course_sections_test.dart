// LEARN-12 (P11, 11 Dec 2026): the course sheet's sections the website has and the app lacked, in the website's
// order: Accredited By, What It Covers, Prerequisites, How It Is Taught, What You Get, Related Courses and Frequently
// Asked, with the rules behind them (`relatedCourses.ts`, `CourseFooterBands.tsx`, `CourseIntro.tsx`).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/detail_sheet.dart';
import 'package:icr_mobile/features/learning/course_faq.dart';
import 'package:icr_mobile/features/learning/course_framework.dart';
import 'package:icr_mobile/features/learning/course_sheet.dart';
import 'package:icr_mobile/features/learning/course_sheet_controller.dart';
import 'package:icr_mobile/features/learning/learning_controller.dart';
import 'package:icr_mobile/features/learning/learning_models.dart';
import 'package:icr_mobile/features/learning/learning_repository.dart';
import 'package:icr_mobile/features/learning/related_courses.dart';
import 'package:icr_mobile/features/learning/widgets/course_more_sections.dart';
import 'package:icr_mobile/features/learning/widgets/course_sections.dart';
import 'package:icr_mobile/features/learning_hub/hub_models.dart';
import 'package:icr_mobile/features/notifications/demo_notifications_repository.dart';
import 'package:icr_mobile/features/notifications/notifications_repository.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'learning_enrol_fakes.dart';

const _vinfraa = CourseProvider(
  id: 'p1',
  name: 'Vinfraa Institute',
  slug: 'vinfraa',
  website: 'vinfraa.in',
  verified: true,
);
const _other = CourseProvider(id: 'p2', name: 'Skystar', slug: 'skystar');

final _now = DateTime.utc(2026, 12, 10, 6);

CourseRun _run(String id, {int? price, num? percent, String? ends, String mode = 'VIRTUAL', String? location}) =>
    CourseRun(
      id: id,
      courseId: 'c',
      code: id,
      mode: mode == 'IN_PERSON' ? DeliveryMode.inPerson : DeliveryMode.virtual,
      apiMode: mode,
      startsAt: DateTime(2027, 1, 12, 12),
      location: location,
      priceAmount: price,
      discountPercent: percent,
      discountEndsOn: ends,
    );

Course _c(
  String id, {
  List<String> domains = const [],
  CourseProvider? provider,
  CourseKind kind = CourseKind.development,
  String? access = 'PAID',
  int? price,
  List<CourseRun> runs = const [],
}) => Course(
  id: id,
  code: id.toUpperCase(),
  title: 'Course $id',
  kind: kind,
  domains: domains,
  provider: provider,
  access: access,
  priceAmount: price,
  runs: runs,
  detailLoaded: true,
);

/// Records what the app hands to the browser.
class _Launches {
  final urls = <String>[];

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        if (call.method == 'launch') urls.add((call.arguments as Map)['url'] as String);
        return true;
      },
    );
  }

  void remove() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/url_launcher'),
    null,
  );
}

Widget _host(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: buildAppTheme(),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

Future<CourseSheetController> _pumpSheet(WidgetTester tester, LearningRepository repo, Course seed) async {
  tester.view.physicalSize = const Size(780, 12000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final learning = LearningController(repo);
  final controller = CourseSheetController(repository: repo, seed: seed, onChanged: learning.update, now: () => _now);
  await tester.runAsync(controller.load);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: Provider<NotificationsRepository>.value(
        value: DemoNotificationsRepository(),
        child: ChangeNotifierProvider<LearningController>.value(
          value: learning,
          child: ChangeNotifierProvider.value(
            value: controller,
            child: const Scaffold(
              body: DetailSheetFrame(topInset: 0, body: CourseSheetBody(), bottomBar: CourseSheetBar()),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

/// A course with every section's data: outcomes, modules or competencies, audience, prerequisites, formats, a
/// certificate, a specialist and an awarding body with a website.
Course _full({bool modules = true}) => Course(
  id: 'c-FULL',
  code: 'FULL',
  title: 'Full course',
  description: 'An overview of the course.',
  provider: _vinfraa,
  access: 'PAID',
  priceAmount: 1180000,
  durationLabel: '5 days · 35 hours',
  language: 'English',
  cpdCredits: 35,
  certificateEnabled: true,
  brochureUrl: 'https://files.test/full.pdf',
  runs: [_run('r1', price: 1180000, location: 'Live online')],
  modules: modules ? const [CourseModule(id: 'm1', title: 'Module one')] : const [],
  outcomes: const ['Outcome one.'],
  audience: const ['Facility managers'],
  prerequisites: const ['Two years in FM', 'A laptop'],
  formats: const ['classroom', 'virtual', 'not-a-format'],
  domains: const ['facility-management', 'not-a-domain'],
  competencies: const ['Stakeholder management', 'Budgeting'],
  aboutCertificate: 'Awarded by Vinfraa Institute.',
  contact: const CourseContact(name: 'Bushra A.', role: 'specialist – program enrollment'),
  detailLoaded: true,
);

void main() {
  setUpAll(loadAppFonts);

  group('(1) related courses', () {
    test('leaves out the course itself and certification programmes; two shared domains beat one', () {
      final course = _c('a', domains: ['facility-management', 'workplace-strategy'], provider: _vinfraa);
      final all = [
        course,
        _c('one', domains: ['facility-management']),
        _c('two', domains: ['facility-management', 'workplace-strategy']),
        _c('exam', domains: ['facility-management', 'workplace-strategy'], kind: CourseKind.assessment),
      ];
      expect(rankRelatedCourses(all, course, 9).map((c) => c.id), ['two', 'one']);
    });

    test('the same awarding body breaks a tie; ICR\'s own count as one body; equal scores keep their order', () {
      final course = _c('a', provider: _vinfraa);
      final all = [_c('x', provider: _other), _c('y', provider: _vinfraa), _c('z', provider: _other)];
      expect(rankRelatedCourses(all, course, 9).map((c) => c.id), ['y', 'x', 'z']);
      final own = _c('own');
      expect(
        rankRelatedCourses([_c('p', provider: _other), _c('q'), _c('r', provider: _other)], own, 9).map((c) => c.id),
        ['q', 'p', 'r'],
      );
      final many = [for (var i = 0; i < 12; i++) _c('n$i')];
      expect(rankRelatedCourses(many, own, 9).map((c) => c.id), [for (var i = 0; i < 9; i++) 'n$i']);
      expect(rankRelatedCourses(many, own, 4), hasLength(4));
      expect(rankRelatedCourses(const [], own, 9), isEmpty);
    });
  });

  group('(2) the lowest price a place costs', () {
    test('a free course is free; the cheapest run after its own offer; no runs, the course price', () {
      expect(fromPrice(_c('f', access: 'FREE', price: 500000)), 0);
      final runs = [_run('r1', price: 1000000, percent: 30, ends: '2026-12-31'), _run('r2', price: 800000)];
      expect(fromPrice(_c('p', price: 900000, runs: runs), now: _now), 700000);
      expect(
        fromPrice(_c('p', price: 900000, runs: [_run('r3')]), now: _now),
        900000,
        reason: "the course's",
      );
      expect(fromPrice(_c('p', price: 450000)), 450000);
    });
  });

  group('(3) Frequently Asked', () {
    test('every question the data can answer, in order', () {
      final faqs = courseFaqs(
        Course(
          id: 'c',
          code: 'C',
          title: 'Course C',
          language: 'English',
          provider: _vinfraa,
          cpdCredits: 35,
          prerequisites: const ['Two years in FM', 'A laptop'],
          runs: [
            _run('r1', mode: 'IN_PERSON', location: 'Pune'),
            _run('r2', mode: 'VIRTUAL'),
            _run('r3', mode: 'IN_PERSON', location: 'Pune'),
          ],
        ),
      );
      expect(faqs.map((f) => f.$1), [
        'What language is the course taught in?',
        'What formats is it offered in?',
        'Is this course certified by an official body?',
        'How do I register?',
        'Do I need anything before I start?',
        'Does it count toward CPD?',
      ]);
      expect(faqs[0].$2, 'Course C is delivered in English.');
      expect(
        faqs[1].$2,
        'Scheduled runs are delivered in person, virtual — live online, in Pune. Pick a date in the panel above to '
        'see what that run includes.',
      );
      expect(
        faqs[2].$2,
        'It is awarded by Vinfraa Institute, an institute ICR has verified. Your certificate carries their name.',
      );
      expect(
        faqs[3].$2,
        'Choose a date in the panel and enrol from there. You will need a professional account, which takes a minute '
        'to create.',
      );
      expect(faqs[4].$2, 'Two years in FM · A laptop');
      expect(faqs[5].$2, 'Completing it logs 35 CPD credits against your record.');
    });

    test('formats with no places; an unverified institute; ICR\'s own; no runs yet', () {
      final online = courseFaqs(Course(id: 'c', code: 'C', title: 'C', runs: [_run('r1')]));
      expect(
        online.firstWhere((f) => f.$1 == 'What formats is it offered in?').$2,
        'Scheduled runs are delivered virtual — live online. Pick a date in the panel above to see what that run '
        'includes.',
      );
      expect(
        online.firstWhere((f) => f.$1.startsWith('Is this')).$2,
        'It is ICR’s own course, and the certificate is issued by ICR. Every certificate carries a number anyone can '
        'check against the public register.',
      );
      final unverified = courseFaqs(const Course(id: 'c', code: 'C', title: 'C', provider: _other));
      expect(unverified.map((f) => f.$1), ['Is this course certified by an official body?', 'How do I register?']);
      expect(unverified[0].$2, 'It is awarded by Skystar. Your certificate carries their name.');
      expect(
        unverified[1].$2,
        'Choose a date in the panel when the next cohort is announced and enrol from there. You will need a '
        'professional account, which takes a minute to create.',
      );
    });
  });

  group('(4) What You Get', () {
    test('the six lines in order, the last always there', () {
      final lines = whatYouGet(
        const Course(
          id: 'c',
          code: 'C',
          title: 'C',
          durationLabel: '5 days · 35 hours',
          cpdCredits: 35,
          language: 'English',
          brochureUrl: 'https://files.test/c.pdf',
          provider: _vinfraa,
          modules: [
            CourseModule(id: '1', title: '1'),
            CourseModule(id: '2', title: '2'),
            CourseModule(id: '3', title: '3'),
            CourseModule(id: '4', title: '4'),
            CourseModule(id: '5', title: '5'),
          ],
        ),
      );
      expect(lines, [
        '5 days · 35 hours of teaching',
        '5 modules of syllabus',
        '35 CPD credits toward your record',
        'Taught in English',
        'A prospectus to take away',
        'A credential awarded by Vinfraa Institute',
      ]);
      expect(
        whatYouGet(
          const Course(
            id: 'c',
            code: 'C',
            title: 'C',
            modules: [CourseModule(id: '1', title: '1')],
          ),
        ),
        ['1 module of syllabus', 'A certificate of completion from ICR'],
      );
    });
  });

  test('(5) how a run is delivered, in words', () {
    expect(deliveryModeText('VIRTUAL'), 'Virtual — live online');
    expect(deliveryModeText('ONLINE'), 'Online — self-paced');
    expect(deliveryModeText('IN_PERSON'), 'In person');
    expect(deliveryModeText('HYBRID'), 'Hybrid');
    expect(deliveryModeText('Face to face and live virtual training'), 'Face to face and live virtual training');
    expect(deliveryModeText(null), isNull);
    expect(deliveryModeText('  '), isNull);
  });

  group('(6) the sections', () {
    late _Launches launches;
    final opened = <String?>[];
    final openInstitute = CourseSheetBody.openInstitute;

    setUp(() {
      launches = _Launches()..install();
      opened.clear();
      CourseSheetBody.openInstitute = (context, Institute institute) async => opened.add(institute.slug);
    });
    tearDown(() {
      launches.remove();
      CourseSheetBody.openInstitute = openInstitute;
    });

    testWidgets('Accredited By: ICR Verified only when verified; each button only when it leads somewhere', (
      tester,
    ) async {
      await tester.pumpWidget(_host(AccreditedBy(provider: _vinfraa, onVisit: () {}, onViewCourses: () {})));
      // The website's band has no heading of its own: its overline "Awarded by" says what the section is.
      expect(find.text('Accredited By'), findsNothing);
      expect(find.text('AWARDED BY'), findsNothing);
      expect(find.text('Awarded By'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Awarded By')).dy,
        lessThan(tester.getTopLeft(find.text('Vinfraa Institute')).dy),
        reason: 'the overline leads the name',
      );
      expect(find.byKey(const ValueKey('icr-verified')), findsOneWidget);
      expect(
        find.text(
          'Delivered through ICR. The credential is awarded by Vinfraa Institute; ICR hosts the delivery and stands '
          'behind the verification.',
        ),
        findsOneWidget,
      );
      expect(find.text('Visit Institute'), findsOneWidget);
      expect(find.text('View Courses'), findsOneWidget);
      await tester.pumpWidget(_host(const AccreditedBy(provider: _other)));
      expect(find.byKey(const ValueKey('icr-verified')), findsNothing);
      expect(find.text('Visit Institute'), findsNothing);
      expect(find.text('View Courses'), findsNothing);
    });

    testWidgets("on the sheet, Visit Institute opens the institute's website outside the app; View Courses its page", (
      tester,
    ) async {
      final course = _full();
      await _pumpSheet(tester, SellingFake(catalogue: [course]), course);
      await tester.tap(find.text('Visit Institute'));
      await tester.pumpAndSettle();
      expect(launches.urls, ['https://vinfraa.in']);
      await tester.tap(find.text('View Courses'));
      await tester.pumpAndSettle();
      expect(opened, ['vinfraa']);
    });

    testWidgets('What It Covers: only without modules; its headings by kind; unknown domains not counted', (
      tester,
    ) async {
      final course = _full(modules: false);
      expect(WhatItCovers.shows(course), isTrue);
      expect(WhatItCovers.shows(_full()), isFalse, reason: 'a course with modules has its outline');
      expect(WhatItCovers.shows(const Course(id: 'c', code: 'C', title: 'C', domains: ['nope'])), isFalse);
      await tester.pumpWidget(_host(WhatItCovers(course: course)));
      expect(find.text('What It Covers'), findsOneWidget);
      expect(find.text('Modules (2)'), findsOneWidget);
      expect(find.text('Stakeholder management'), findsOneWidget, reason: 'the competencies open');
      expect(find.text('Mapped Competency Domains (1)'), findsOneWidget);
      expect(find.text('Facility Management'), findsNothing, reason: 'the domains folded');
      await tester.tap(find.text('Mapped Competency Domains (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Facility Management'), findsOneWidget);
      await tester.pumpWidget(_host(WhatItCovers(course: course.asKind(CourseKind.assessment))));
      expect(find.text('Core Competencies'), findsOneWidget);
      expect(find.text('Curriculum Competencies (2)'), findsOneWidget);
    });

    testWidgets('Prerequisites and How It Is Taught list what the course says; unknown formats are dropped', (
      tester,
    ) async {
      final course = _full();
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              CoursePrerequisites(items: course.prerequisites),
              HowItIsTaught(formats: formatsOf(course)),
            ],
          ),
        ),
      );
      expect(find.text('Prerequisites'), findsOneWidget);
      expect(find.text('Two years in FM'), findsOneWidget);
      expect(find.text('A laptop'), findsOneWidget);
      expect(find.text('How It Is Taught'), findsOneWidget);
      expect(formatsOf(course).map((f) => f.key), ['classroom', 'virtual']);
      expect(find.text('Instructor-Led Classroom Programs'), findsOneWidget);
      expect(find.text('Virtual Live Training'), findsOneWidget);
      expect(find.text('not-a-format'), findsNothing);
    });

    testWidgets('Frequently Asked: a question opens its answer', (tester) async {
      await tester.pumpWidget(_host(CourseFaqSection(faqs: courseFaqs(_full()))));
      expect(find.text('Frequently Asked'), findsOneWidget);
      expect(find.text('Full course is delivered in English.'), findsNothing, reason: 'folded');
      await tester.tap(find.text('What language is the course taught in?'));
      await tester.pumpAndSettle();
      expect(find.text('Full course is delivered in English.'), findsOneWidget);
    });

    testWidgets('Related Courses: a card opens that course in a sheet of its own, over this one', (tester) async {
      final course = _full();
      final b = _c('b', domains: ['facility-management'], provider: _vinfraa, price: 500000);
      final fake = SellingFake(catalogue: [course, b, _c('c')]);
      await _pumpSheet(tester, fake, course);
      expect(find.byKey(const ValueKey('related-courses')), findsOneWidget);
      final cards = find.descendant(of: find.byKey(const ValueKey('related-courses')), matching: find.byType(InkWell));
      expect(cards, findsWidgets);
      expect(find.byKey(const ValueKey('related-b')), findsOneWidget, reason: 'the best match first');
      await tester.ensureVisible(find.byKey(const ValueKey('related-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('related-b')));
      await tester.pumpAndSettle();
      expect(find.byType(CourseSheetBody), findsNWidgets(2), reason: 'a second sheet, over the first');
      expect(find.descendant(of: find.byType(CourseSheetBody).last, matching: find.text('Course b')), findsWidgets);
    });
  });

  group('(7) the sheet', () {
    double top(WidgetTester tester, Finder finder) => tester.getTopLeft(finder.first).dy;

    testWidgets('the sections stand in the website\'s order', (tester) async {
      final course = _full();
      final fake = SellingFake(
        catalogue: [
          course,
          _c('b', provider: _vinfraa),
        ],
        reviewList: const CourseReviews(
          items: [CourseReview(id: 'rv', body: 'A review long enough to read here.', author: 'A reader')],
          total: 1,
        ),
      );
      await _pumpSheet(tester, fake, course);
      final order = <String, Finder>{
        'overview': find.text('Course Overview'),
        'takeaways': find.text('Key Takeaways'),
        'accredited': find.byKey(const ValueKey('accredited-by')),
        'outline': find.text('Course Outline'),
        'audience': find.text('Who Should Attend?'),
        'prerequisites': find.byKey(const ValueKey('prerequisites')),
        'taught': find.byKey(const ValueKey('how-it-is-taught')),
        'contact': find.byType(ContactBlock),
        'certificate': find.text('About the Certificate'),
        'get': find.byKey(const ValueKey('what-you-get')),
        'related': find.byKey(const ValueKey('related-courses')),
        'faq': find.byKey(const ValueKey('course-faq')),
        'testimonials': find.byType(Testimonials),
      };
      for (final MapEntry(:key, :value) in order.entries) {
        expect(value, findsWidgets, reason: key);
      }
      final tops = [for (final f in order.values) top(tester, f)];
      expect([...tops]..sort(), tops, reason: order.keys.join(' → '));

      // With no modules, What It Covers stands where the outline would.
      final covers = _full(modules: false);
      await _pumpSheet(tester, SellingFake(catalogue: [covers]), covers);
      final accredited = top(tester, find.byKey(const ValueKey('accredited-by')));
      final what = top(tester, find.byKey(const ValueKey('what-it-covers')));
      final audience = top(tester, find.text('Who Should Attend?'));
      expect(accredited < what && what < audience, isTrue);
      expect(find.text('Course Outline'), findsNothing);
    });

    testWidgets('a course with none of the data draws What You Get and Frequently Asked, and nothing new else', (
      tester,
    ) async {
      const bare = Course(id: 'c-BARE', code: 'BARE', title: 'Bare course', detailLoaded: true);
      await _pumpSheet(tester, SellingFake(catalogue: [bare]), bare);
      expect(find.byKey(const ValueKey('what-you-get')), findsOneWidget);
      expect(find.text('A certificate of completion from ICR'), findsOneWidget);
      expect(find.byKey(const ValueKey('course-faq')), findsOneWidget);
      for (final key in ['accredited-by', 'what-it-covers', 'prerequisites', 'how-it-is-taught', 'related-courses']) {
        expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
      }
    });
  });
}

extension on Course {
  /// The same course as a certification programme.
  Course asKind(CourseKind kind) => Course(
    id: id,
    code: code,
    title: title,
    kind: kind,
    competencies: competencies,
    domains: domains,
    detailLoaded: true,
  );
}
