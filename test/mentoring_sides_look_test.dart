import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_colors.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/certificate_check.dart' show showMentoringCertificateCheck;
import 'package:icr_mobile/features/mentorship_my/group_sessions_screen.dart' show GroupSessionsScreen;
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart' show MentoringCertificate;
import 'package:icr_mobile/features/mentorship_my/my_mentoring_tabs.dart' show showCertificateSheet;
import 'package:icr_mobile/features/mentorship_my/purchases_controller.dart';
import 'package:icr_mobile/features/mentorship_my/purchases_flows.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/add_goal.dart' show showAddGoalFlow;
import 'package:icr_mobile/features/mentorship_my/sessions/mentoring_calendar.dart' show MentoringCalendarScreen;
import 'package:icr_mobile/features/mentorship_my/sessions/purchase_sheet.dart' show showPurchaseSheet;
import 'package:icr_mobile/features/mentorship_my/sessions/session_item_tile.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_items.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sessions_feed.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sessions_list.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/side_frame.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/blocks.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/forms.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/intent_form.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/mentee_side_world.dart';
import 'helpers/mentor_side_world.dart';

/// The look and words of the two sides' shared parts the device check of 8 Dec 2026 found off the design (FIX-BRIEF
/// mentorside-7, -8, -9 and menteeside-6, -7, -10, -12): the ⋯ menu's type, Past's period chips, a form sheet under
/// the status bar, the day a request was sent, the Report a Problem example and the empty Goals' Add Goal.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  /// A button that opens [open] with a context under the app's navigator.
  Widget opener(Map<String, void Function(BuildContext context)> open) => Builder(
    builder: (context) => Scaffold(
      body: Column(
        children: [for (final e in open.entries) TextButton(onPressed: () => e.value(context), child: Text(e.key))],
      ),
    ),
  );

  group('mentorside-8, menteeside-10: the ⋯ menu', () {
    testWidgets('its entries read in the design\'s menu type, 14 sp medium in ink, the counts in grey meta', (
      tester,
    ) async {
      phone(tester);
      await pumpApp(
        tester,
        MentoringSideFrame(
          title: menteeSideTitle,
          caption: menteeSideCaption,
          tabs: [for (final t in MenteeTab.values) t.label],
          selected: 1,
          onSelect: (_) {},
          onCalendar: () {},
          more: [
            SideMoreEntry('Saved Mentors', count: 3, onTap: () {}, key: 'saved'),
            SideMoreEntry('Certificates', count: 1, onTap: () {}, key: 'certificates'),
          ],
          onBell: () {},
          body: const SizedBox(),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('side-more')));
      await tester.pumpAndSettle();
      TextStyle styleOf(String key, String text) => tester
          .renderObject<RenderParagraph>(
            find.descendant(of: find.byKey(ValueKey('side-more-$key')), matching: find.text(text)),
          )
          .text
          .style!;
      for (final (key, label) in [('saved', 'Saved Mentors'), ('certificates', 'Certificates')]) {
        final label0 = styleOf(key, label);
        expect(label0.fontSize, 14, reason: '$label: M3 labelLarge, as PNGs 04 and 08 draw it');
        expect(label0.fontWeight, FontWeight.w500);
        expect(label0.color, AppColors.onSurface);
      }
      for (final (key, count) in [('saved', '3'), ('certificates', '1')]) {
        final style = styleOf(key, count);
        expect(style.fontSize, MentoringText.meta.fontSize);
        expect(style.color, MentoringText.meta.color);
      }
    });
  });

  group('mentorside-9: Past\'s period toggle', () {
    testWidgets('"Past 60 Days" and "By Month" are the design\'s 32 dp chips, chosen or not', (tester) async {
      phone(tester, height: 1828);
      final feed = SessionsFeed(
        repoOf(
          FakeApi({
            'GET /mentorship/sessions': (_) => const <Object>[],
            'GET /mentor-services/bookings/range': (_) => const <Object>[],
          }),
        ),
        side: MentoringSide.mentor,
      );
      addTearDown(feed.dispose);
      await pumpApp(
        tester,
        Scaffold(
          body: SessionsList(
            feed: feed,
            past: true,
            sources: const SessionSources(),
            itemBuilder: (context, item) => SessionItemTile(item: item, now: designNow),
          ),
        ),
      );
      await settle(tester);
      for (final label in ['Past 60 Days', 'By Month']) {
        expect(tester.getSize(find.widgetWithText(ChoiceChip, label)).height, 32, reason: label);
      }
      await tester.tap(find.text('By Month'));
      await settle(tester);
      expect(find.text('December 2026'), findsOneWidget);
      for (final label in ['Past 60 Days', 'By Month']) {
        expect(tester.getSize(find.widgetWithText(ChoiceChip, label)).height, 32, reason: '$label, By Month chosen');
      }
    });
  });

  group('menteeside-6: a form sheet and the status bar', () {
    /// A phone with a 24 dp status bar and a 16 dp gesture bar.
    void phoneWithBars(WidgetTester tester) {
      phone(tester, height: 1400);
      tester.view.padding = const FakeViewPadding(top: 48, bottom: 32);
      tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 32);
    }

    testWidgets('a form taller than the screen stops under the status bar', (tester) async {
      phoneWithBars(tester);
      await pumpApp(
        tester,
        opener({
          'Open': (context) => showFormSheet(
            context,
            (_) => MentoringForm(
              title: 'Report a Problem',
              submitLabel: 'Send Report',
              onSubmit: () {},
              children: const [SizedBox(height: 2000)],
            ),
          ),
        }),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(BottomSheet)).dy, greaterThanOrEqualTo(24));
      expect(tester.getTopLeft(find.text('Report a Problem')).dy, greaterThan(24));
    });

    testWidgets('the intent sheet opened at Target Certification stops under it too', (tester) async {
      phoneWithBars(tester);
      const areas = [
        'Facility Management',
        'Energy Management',
        'Vendor Management',
        'Asset Lifecycle Management',
        'Smart Campuses',
        'BMS',
        'Leadership & Strategic Management',
        'Soft Services',
        'Hard Services',
        'Space Planning',
        'Workplace Experience',
        'Health & Safety',
        'Sustainability Reporting',
        'Critical Environments',
        'Procurement',
        'Lease Administration',
        'Contract Management',
        'Fire & Life Safety',
        'Waste Management',
        'Water Management',
        'Security Operations',
        'PPM Planning',
        'CAFM Systems',
        'Occupancy Analytics',
        'Data Centre Operations',
        'Mechanical Systems',
        'Electrical Systems',
        'HVAC Optimisation',
        'Budgeting & Cost Control',
        'Stakeholder Management',
      ];
      await pumpApp(
        tester,
        opener({
          'Edit': (context) => showIntentSheet(
            context,
            current: null,
            focusOptions: areas,
            onSave: (_) async => null,
            focus: IntentField.certification,
          ),
        }),
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(BottomSheet)).dy, greaterThanOrEqualTo(24));
    });
  });

  group('menteeside-7: a request sent to a mentor', () {
    const longHeadline =
        'Head of Facilities & Sustainability at Greenleaf Facility Services • Ex-Orchid Integrated FM • '
        'Certified Facility Manager • Energy Auditor';

    Future<void> pumpCard(WidgetTester tester, {String? headline}) async {
      phone(tester);
      final json = sentRequestJson(
        'req-aarav',
        mentor: Cast.aarav,
        message:
            'I lead soft services for a 1,200-seat campus and want to move into an integrated FM role next year. '
            'I would value your view on energy and vendor management.',
        focusAreas: const ['Facility Management', 'Energy Management', 'Vendor Management'],
        createdAt: designDay(5, 9),
        expiresAt: designDay(26, 10),
      );
      final mentor = {...(json['mentor']! as Map<String, Object?>), 'headline': ?headline};
      final request = repoOf(FakeApi({})).requestFrom({...json, 'mentor': mentor});
      await pumpApp(
        tester,
        Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [RequestCard(request: request, received: false)],
          ),
        ),
      );
    }

    testWidgets('a long headline is cut, never the day the member asked', (tester) async {
      await pumpCard(tester, headline: longHeadline);
      final asked = find.text('You asked on 5 Dec');
      expect(asked, findsOneWidget);
      expect(tester.renderObject<RenderParagraph>(asked).didExceedMaxLines, isFalse);
      final line = find.text(longHeadline);
      expect(line, findsOneWidget, reason: 'the person line is the headline alone');
      expect(tester.renderObject<RenderParagraph>(line).didExceedMaxLines, isTrue, reason: 'the headline is cut');
      // The day is a fact line of its own after the message and its areas, then the deadline.
      final expires = find.text('Expires in 19 days if not answered');
      expect(tester.getTopLeft(find.text('Vendor Management')).dy, lessThan(tester.getTopLeft(asked).dy));
      expect(tester.getTopLeft(asked).dy, lessThan(tester.getTopLeft(expires).dy));
    });

    testWidgets('a short headline reads alone on the person line', (tester) async {
      await pumpCard(tester);
      expect(find.text('Head of Facilities & Sustainability'), findsOneWidget);
      expect(find.text('You asked on 5 Dec'), findsOneWidget);
      expect(find.textContaining('· You asked on'), findsNothing);
    });
  });

  group('menteeside-12: Report a Problem', () {
    PurchasesBook book() => PurchasesBook(repoOf(FakeApi({})), () {});

    testWidgets('a 1:1 call gives no file example in What Went Wrong', (tester) async {
      phone(tester);
      final call = boughtOf(
        boughtJson(
          'p-contract',
          title: 'Contract Renewal Negotiation Basics',
          mentor: Cast.bhavna,
          booking: bookingJson(id: 'bk-contract', at: designDay(10, 18, 30)),
        ),
      );
      await pumpApp(tester, opener({'Report': (context) => showReportIssueSheet(context, book(), call)}));
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      expect(find.text('What Went Wrong'), findsOneWidget);
      expect(find.text('The file would not open'), findsNothing);
    });

    testWidgets('a resource keeps it', (tester) async {
      phone(tester);
      final guide = boughtOf(
        boughtJson(
          'p-kpi',
          title: 'FM Contract KPI Templates',
          mentor: Cast.rahul,
          type: 'RESOURCE',
          pricePaisa: 49900,
        ),
      );
      await pumpApp(tester, opener({'Report': (context) => showReportIssueSheet(context, book(), guide)}));
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      expect(find.text('The file would not open'), findsOneWidget);
    });
  });

  group('mentorside-7: the empty Goals tab', () {
    Finder addGoalWithPlus() =>
        find.descendant(of: find.widgetWithText(QuietButton, 'Add Goal'), matching: find.byIcon(LucideIcons.plus));

    testWidgets('the mentor\'s offers the quiet + Add Goal of the summary line', (tester) async {
      await pumpEngagements(tester, world: MentorWorld()..goals = [], tab: MentorTab.goals);
      expect(find.text('No Goals Yet'), findsOneWidget);
      expect(find.widgetWithText(QuietButton, 'Add Goal'), findsOneWidget);
      expect(addGoalWithPlus(), findsOneWidget);
    });

    testWidgets('the mentee\'s too', (tester) async {
      final w = MenteeSideWorld()..goals = [];
      final api = w.api();
      tester.view.physicalSize = const Size(822, 6000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api.client(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: menteeSessionsPage(api, LinkRecorder(), tab: MenteeTab.goals),
          ),
        ),
      );
      await settle(tester);
      await settle(tester);
      expect(find.text('No Goals Yet'), findsOneWidget);
      expect(addGoalWithPlus(), findsOneWidget);
    });
  });

  // --- The review and device re-check of 9 Dec 2026 ----------------------------------------------------------------

  group('review C1: a session row\'s ⋯ menu', () {
    testWidgets('its entries read as the title bar\'s do, 14 sp medium in ink, and a danger entry in red', (
      tester,
    ) async {
      phone(tester);
      await pumpApp(
        tester,
        Scaffold(
          body: Center(
            child: SessionMenuButton(
              items: [SessionItemMenu('Ask to Move', () {}), SessionItemMenu('Cancel Session', () {}, danger: true)],
            ),
          ),
        ),
      );
      await tester.tap(find.byType(SessionMenuButton));
      await tester.pumpAndSettle();
      TextStyle styleOf(String text) => tester.renderObject<RenderParagraph>(find.text(text)).text.style!;
      for (final (label, ink) in [('Ask to Move', AppColors.onSurface), ('Cancel Session', AppColors.error)]) {
        final style = styleOf(label);
        expect(style.fontSize, 14, reason: '$label: the title bar\'s menu type');
        expect(style.fontWeight, FontWeight.w500, reason: label);
        expect(style.color, ink, reason: label);
      }
    });
  });

  group('review C3: the other mentoring sheets and the status bar', () {
    /// A phone with a 24 dp status bar and a 16 dp gesture bar.
    void phoneWithBars(WidgetTester tester) {
      phone(tester, height: 1400);
      tester.view.padding = const FakeViewPadding(top: 48, bottom: 32);
      tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 32);
    }

    /// The open sheet keeps clear of the status bar, however tall it grows.
    bool keepsClear(WidgetTester tester) =>
        (ModalRoute.of(tester.element(find.byType(BottomSheet)))! as ModalBottomSheetRoute).useSafeArea;

    const cast = [Cast.rahul, Cast.bina, Cast.hema, Cast.vivek, Cast.bhavna, Cast.chetan];

    testWidgets('Choose a Mentee, with more mentees than the screen holds, stops under it', (tester) async {
      phoneWithBars(tester);
      final repo = repoOf(FakeApi({}));
      final pairings = [
        for (var i = 0; i < 30; i++) repo.pairingFrom(pairingJson2('pair-$i', mentee: cast[i % cast.length])),
      ];
      await pumpApp(
        tester,
        opener({
          'Add Goal': (context) =>
              showAddGoalFlow(context, repository: repo, pairings: pairings, chooseTitle: 'Choose a Mentee'),
        }),
      );
      await tester.tap(find.text('Add Goal'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a Mentee'), findsOneWidget);
      expect(keepsClear(tester), isTrue);
      expect(tester.getTopLeft(find.byType(BottomSheet)).dy, greaterThanOrEqualTo(24));
    });

    testWidgets('a purchase sheet taller than the screen stops under it', (tester) async {
      phoneWithBars(tester);
      final call = repoOf(FakeApi({})).purchaseFrom(
        boughtJson(
          'p-tall',
          title: 'Contract Renewal Negotiation Basics',
          mentor: Cast.bhavna,
          booking: bookingJson(id: 'bk-tall', at: designDay(10, 18, 30)),
        ),
      );
      await pumpApp(
        tester,
        opener({
          'Open': (context) => showPurchaseSheet(
            context,
            purchase: call,
            side: MentoringSide.mentee,
            notes: [for (var i = 1; i <= 40; i++) 'Note $i. Bhavna replied about the renewal terms.'],
          ),
        }),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(keepsClear(tester), isTrue);
      expect(tester.getTopLeft(find.byType(BottomSheet)).dy, greaterThanOrEqualTo(24));
    });

    testWidgets('a certificate and its check keep clear of it too', (tester) async {
      phoneWithBars(tester);
      final api = FakeApi({
        'GET /mentorship/certificates/ICR-MENTEE-2026-POOJA001': (_) => {
          'valid': true,
          'holderName': 'Pooja Professional',
          'title': 'Mentoring Completion Certificate',
        },
      });
      final cert = MentoringCertificate(
        id: 'cert-pooja',
        certificateId: 'ICR-MENTEE-2026-POOJA001',
        title: 'Mentoring Completion Certificate',
        issuedAt: designDay(1, 10),
        counterpartName: 'Aarav Khanna',
        sessionsCount: 5,
        hours: 4,
      );
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api.client(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: opener({
              'Certificate': (context) => showCertificateSheet(context, cert, links: LinkRecorder().links),
              'Check': (context) => showMentoringCertificateCheck(context, cert.certificateId),
            }),
          ),
        ),
      );
      await tester.tap(find.text('Certificate'));
      await tester.pumpAndSettle();
      expect(keepsClear(tester), isTrue, reason: 'the certificate');
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check'));
      await settle(tester);
      expect(find.text('Valid ICR Mentoring Certificate'), findsOneWidget);
      expect(keepsClear(tester), isTrue, reason: 'the check');
    });

    testWidgets('so does a calendar entry', (tester) async {
      phoneWithBars(tester);
      final api = FakeApi({
        'GET /mentorship/sessions': (_) => const <Object>[],
        'GET /mentor-services/bookings/range': (_) => [
          rangeBookingJson(
            'b-cooling',
            purchaseId: 'p-cooling',
            at: designDay(7, 21),
            title: 'Data Hall Cooling Review',
            counterpart: Cast.hema,
          ),
        ],
        'GET /mentorship/group-sessions': (_) => pageOf(const []),
        'GET /mentor-plans/subscriptions/sold': (_) => const <Object>[],
        'GET /mentor-plans/subscriptions/mine': (_) => const <Object>[],
      });
      await pumpApp(
        tester,
        MentoringCalendarScreen(
          side: MentoringSide.mentor,
          repository: repoOf(api),
          links: LinkRecorder().links,
          now: () => designNow,
        ),
      );
      await settle(tester);
      await tester.tap(find.text('Data Hall Cooling Review'));
      await tester.pumpAndSettle();
      expect(keepsClear(tester), isTrue);
    });
  });

  group('review C5: the member\'s own things say "My" on every mentoring screen (owner, 9 Dec 2026)', () {
    test('no label, heading, button, sheet title or error title in the mentoring features says "Your"', () {
      const folders = ['mentorship_my', 'mentor_desk', 'mentorship', 'mentor_profile', 'become_mentor'];
      // No exception, what waits on the member included ("Awaiting My Reply", "Nothing Needs My Attention": the owner,
      // 9 Dec 2026, afternoon). A sentence keeps its "Your" ("Your seat is booked."): only Title Case is checked.
      final your = RegExp('\\bYour [A-Z]|\'Your\'|"Your"');
      final found = <String>[];
      for (final folder in folders) {
        final files = Directory('lib/features/$folder').listSync(recursive: true).whereType<File>();
        for (final file in files.where((f) => f.path.endsWith('.dart'))) {
          for (final (i, line) in file.readAsLinesSync().indexed) {
            if (line.trimLeft().startsWith('//')) continue;
            if (your.hasMatch(line)) found.add('${file.path}:${i + 1}: ${line.trim()}');
          }
        }
      }
      expect(found, isEmpty, reason: 'the member\'s own things say "My" (My Seat, Unable to Load My Goals)');
    });
  });

  group('review D6: no group session to show', () {
    testWidgets('with no filter on, nothing is scheduled, in the website\'s words; with one, another may help', (
      tester,
    ) async {
      phone(tester);
      final api = FakeApi({
        'GET /mentorship/group-sessions': (_) => {
          'data': const <Object>[],
          'meta': {'page': 1, 'limit': 12, 'total': 0, 'totalPages': 1, 'hasNext': false, 'hasPrev': false},
        },
      });
      await pumpApp(tester, GroupSessionsScreen(repository: repoOf(api), links: LinkRecorder().links));
      expect(find.text('Nothing Scheduled Right Now'), findsOneWidget);
      expect(
        find.text('Mentors announce group sessions as they schedule them. Check back later, or ask a mentor directly.'),
        findsOneWidget,
      );
      expect(find.text('No Matching Sessions'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('mode-PHONE')));
      await settle(tester);
      expect(find.text('No Matching Sessions'), findsOneWidget);
      expect(find.text('Nothing Scheduled Right Now'), findsNothing);
    });
  });

  group('the device check of 9 Dec 2026, afternoon: Group Sessions\' filter chips', () {
    testWidgets(
      'the chips scroll from one edge of the phone to the other, 16 dp in at each end, so a chip that does not '
      'fit is cut at the phone\'s edge, never at the page\'s margin',
      (tester) async {
        // A 360 dp phone, where the four chips do not fit.
        tester.view.physicalSize = const Size(720, 1600);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final api = FakeApi({
          'GET /mentorship/group-sessions': (_) => {
            'data': const <Object>[],
            'meta': {'page': 1, 'limit': 12, 'total': 0, 'totalPages': 1, 'hasNext': false, 'hasPrev': false},
          },
        });
        await pumpApp(tester, GroupSessionsScreen(repository: repoOf(api), links: LinkRecorder().links));
        const width = 360.0;
        final scroller = find
            .ancestor(of: find.byKey(const ValueKey('seats-free')), matching: find.byType(SingleChildScrollView))
            .first;
        expect(tester.getRect(scroller).left, 0, reason: 'the row starts at the phone\'s edge');
        expect(tester.getRect(scroller).right, width, reason: 'and ends at its other edge');
        expect(tester.getRect(find.byKey(const ValueKey('mode-VIDEO'))).left, 16, reason: 'the first chip, 16 dp in');
        expect(
          tester.getRect(find.byKey(const ValueKey('seats-free'))).right,
          greaterThan(width),
          reason: 'cut at the edge',
        );

        await tester.drag(scroller, const Offset(-800, 0));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byKey(const ValueKey('seats-free'))).right,
          width - 16,
          reason: 'scrolled to its end, the last chip ends 16 dp from the edge',
        );
      },
    );
  });
}
