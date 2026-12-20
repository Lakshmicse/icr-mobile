import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/detail_sheet.dart';
import 'package:icr_mobile/features/feed/demo_feed_repository.dart' show DemoFeedRepository;
import 'package:icr_mobile/features/learning/course_sheet.dart';
import 'package:icr_mobile/features/learning/course_sheet_controller.dart';
import 'package:icr_mobile/features/learning/demo_learning_repository.dart';
import 'package:icr_mobile/features/learning/enrol/course_sales.dart';
import 'package:icr_mobile/features/learning/learning_controller.dart';
import 'package:icr_mobile/features/learning/learning_models.dart';
import 'package:icr_mobile/features/learning/learning_screen.dart';
import 'package:icr_mobile/features/learning_assess/demo_assess_repository.dart';
import 'package:icr_mobile/features/learning_hub/demo_hub_repository.dart';
import 'package:icr_mobile/features/learning_hub/hub_controller.dart';
import 'package:icr_mobile/features/learning_hub/learning_hub_screen.dart';
import 'package:icr_mobile/features/learning_hub/partner_courses_screen.dart';
import 'package:icr_mobile/features/learning_hub/partner_screen.dart';
import 'package:icr_mobile/features/learning_study/demo_study_repository.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/layout_audit.dart';
import 'learning_enrol_fakes.dart';

/// The Learning screens on the sample content, at the widths phones come in, looked over for text drawn in a box
/// shorter than its own lines (the app's 12 sp floor, 27 Oct 2026, left the design's 14–16 dp boxes too short:
/// the course sheet's tabs and "Select Batch" row, the institute line on a course card, the "Free" and
/// "Verified by ICR" pills, the "ICR" tab, the section headings). A `clipped` line from [layoutProblems] is
/// text Flutter cuts off without a sound; none of the Learning screens may have one.
void main() {
  setUpAll(loadAppFonts);

  List<String> clipped() => layoutProblems().where((p) => p.startsWith('clipped')).toList();

  Widget app(Widget home, double scale) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: home,
  );

  /// A phone [width] dp wide and tall enough that the whole page is built.
  void phone(WidgetTester tester, double width, {double height = 4000}) {
    tester.view.physicalSize = Size(width * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  const widths = [390.0, 360.0];

  // The course sheet and its two enrolment sheets are also looked at on the narrowest phones (P11, 11 Dec 2026).
  const sheetWidths = [390.0, 360.0, 320.0];

  group('the course sheet', () {
    for (final width in sheetWidths) {
      testWidgets('has no clipped text at ${width.round()} dp', (tester) async {
        phone(tester, width);
        final repo = DemoLearningRepository();
        final controller = CourseSheetController(repository: repo, seed: repo.course);
        await tester.runAsync(controller.load);
        await tester.pumpWidget(
          app(
            ChangeNotifierProvider<LearningController>(
              create: (_) => LearningController(repo),
              child: ChangeNotifierProvider.value(
                value: controller,
                child: const Scaffold(
                  body: DetailSheetFrame(topInset: 0, body: CourseSheetBody(), bottomBar: CourseSheetBar()),
                ),
              ),
            ),
            1,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Select Batch'), findsOneWidget, reason: 'the sheet is drawn, with its dates');
        expect(clipped(), isEmpty);
      });
    }
  });

  group('the cart and the enrol sheet', () {
    // A long title, an offer, a plan place, a code and the test-mode line: everything the two sheets can draw.
    final course = Course(
      id: 'c-LONG',
      code: 'CALS-LEAD',
      title: 'Certificate in Advanced Leadership Skills for Facility and Workplace Managers',
      provider: const CourseProvider(id: 'p1', name: 'Vinfraa Institute of Corporate Real Estate', verified: true),
      access: 'PAID',
      priceAmount: 11800000,
      durationLabel: '5 days · 35 hours',
      runs: [
        CourseRun(
          id: 'r1',
          courseId: 'c-LONG',
          code: 'CALS-LEAD-202701',
          title: 'January cohort, Riyadh and live online',
          mode: DeliveryMode.inPerson,
          apiMode: 'HYBRID',
          startsAt: DateTime(2027, 9, 23, 12),
          location: 'Riyadh, KSA',
          priceAmount: 11800000,
          discountPercent: 15,
          discountEndsOn: '2027-09-30',
        ),
      ],
      detailLoaded: true,
    );
    const place = CoursePlaceAllowance(key: 'k', kind: 'PARTNER', perPeriod: 12, remaining: 11, planName: 'Enterprise');

    Future<void> pumpPaid(WidgetTester tester, double width) async {
      phone(tester, width, height: 2400);
      final fake = SellingFake(
        catalogue: [course],
        simulated: true,
        quote: (ask) => paidQuote(
          courseId: course.id,
          batchId: ask.batchId,
          list: 11800000,
          percent: 15,
          offerEndsOn: '2027-09-30',
          discount: 1003000,
          source: CourseDiscountSource.member,
          memberBps: 1000,
          place: place,
          notice: 'Your member discount is applied; a code cannot be added to it.',
        ),
      );
      final controller = CourseSheetController(repository: fake, seed: course, now: () => DateTime.utc(2027, 9, 1));
      await tester.runAsync(controller.load);
      await tester.pumpWidget(
        app(
          ChangeNotifierProvider<LearningController>(
            create: (_) => LearningController(fake),
            child: ChangeNotifierProvider.value(
              value: controller,
              child: const Scaffold(
                body: DetailSheetFrame(topInset: 0, body: CourseSheetBody(), bottomBar: CourseSheetBar()),
              ),
            ),
          ),
          1,
        ),
      );
      await tester.pumpAndSettle();
      expect(clipped(), isEmpty, reason: 'the price line over the button');
      await tester.ensureVisible(find.text('ADD TO CART'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ADD TO CART'));
      await tester.pumpAndSettle();
    }

    for (final width in sheetWidths) {
      testWidgets('the cart has no clipped text at ${width.round()} dp', (tester) async {
        await pumpPaid(tester, width);
        expect(find.text('Added to Cart'), findsOneWidget);
        expect(find.byKey(const ValueKey('cart-save-badge')), findsOneWidget);
        expect(clipped(), isEmpty);
      });

      testWidgets('the enrol sheet has no clipped text at ${width.round()} dp', (tester) async {
        await pumpPaid(tester, width);
        await tester.tap(find.byKey(const ValueKey('cart-checkout')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('course-price-breakdown')), findsOneWidget);
        expect(find.byKey(const ValueKey('course-place-option')), findsOneWidget);
        expect(find.byKey(const ValueKey('test-mode')), findsOneWidget);
        expect(clipped(), isEmpty);
      });
    }
  });

  group('the course list', () {
    for (final width in widths) {
      testWidgets('has no clipped text at ${width.round()} dp', (tester) async {
        phone(tester, width);
        final learning = LearningController(DemoLearningRepository());
        await tester.runAsync(learning.start);
        await tester.pumpWidget(
          app(
            ChangeNotifierProvider.value(
              value: learning,
              child: LearningScreen(onBack: () {}),
            ),
            1,
          ),
        );
        await tester.pumpAndSettle();
        expect(clipped(), isEmpty);
      });
    }
  });

  group('the hub, the institute directory and an institute', () {
    Future<LearningHubController> start(WidgetTester tester) async {
      final hub = LearningHubController(
        repository: DemoLearningHubRepository(),
        learning: LearningController(DemoLearningRepository()),
        assess: DemoAssessRepository(),
        study: DemoStudyRepository(),
      );
      addTearDown(hub.dispose);
      await tester.runAsync(hub.start);
      return hub;
    }

    // The 130 % pass is what the pills, the "ICR" tab and the section headings are for: boxes that fit at the
    // design's size and cut the text at a larger one.
    for (final scale in [1.0, 1.3]) {
      for (final width in widths) {
        final label = '${width.round()} dp at ${(scale * 100).round()}% text';

        testWidgets('the hub has no clipped text at $label', (tester) async {
          phone(tester, width, height: 5000);
          final hub = await start(tester);
          await tester.pumpWidget(
            app(
              LearningHubScreen(onBack: () {}, viewer: DemoFeedRepository.me, onAccount: () {}, controller: hub),
              scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(clipped(), isEmpty);
        });

        testWidgets('the institute directory has no clipped text at $label', (tester) async {
          phone(tester, width);
          final hub = await start(tester);
          await tester.pumpWidget(app(PartnerCoursesScreen(onBack: () {}, hub: hub), scale));
          await tester.pumpAndSettle();
          expect(find.text('Learning Partners'), findsOneWidget);
          expect(find.text('Verified by ICR'), findsWidgets, reason: 'a verified institute is in the sample content');
          expect(clipped(), isEmpty);
        });

        testWidgets('an institute has no clipped text at $label', (tester) async {
          phone(tester, width);
          final hub = await start(tester);
          final institute = hub.institutes.firstWhere((i) => i.verified);
          await tester.pumpWidget(app(PartnerScreen(institute: institute, onBack: () {}, hub: hub), scale));
          await tester.pumpAndSettle();
          expect(clipped(), isEmpty);
        });
      }
    }
  });
}
