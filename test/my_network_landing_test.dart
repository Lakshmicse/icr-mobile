// My Network's landing (NETWORK.md D2, D4, D5), pressed on the real screen over the real controller and the sample
// network (DemoConnectionsRepository: fictional people, every call written down): Home's bar on top, sliding away and
// back; Manage my network and Invites received opening their pages; the first three invitations answered in place;
// the website's sections of cards running on as their feet come near, then Suggestions for you; Connect, Pending and
// the X on a card; pull to refresh; the grey cards, the empty state and the failures with Try again.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/widgets/home_header.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/manage_invitations_screen.dart';
import 'package:icr_mobile/features/network/my_network/landing/mn_landing_parts.dart';
import 'package:icr_mobile/features/network/my_network/landing/my_network_screen.dart';
import 'package:icr_mobile/features/network/my_network/look/mn_kit.dart';
import 'package:icr_mobile/features/network/my_network/manage/manage_my_network_screen.dart';
import 'package:icr_mobile/features/network/my_network/my_network_controller.dart';
import 'package:icr_mobile/features/network/my_network/my_network_words.dart' show mnLoadingMore;
import 'package:provider/provider.dart';

import 'helpers/li_phone.dart';

final _now = DateTime(2026, 12, 15, 10);

const _reader = FeedAuthor(id: 'u-me', name: 'Member P99');

/// The sample's first suggestion: at the sample company, so the first card of the first section.
const _first = 'u-sg-0';
const _firstName = 'Aarav Joshi';
const _firstSlug = 'sample-aarav-joshi-0';

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _inCard(String id, Finder what) => find.descendant(of: _key('mn-card-$id'), matching: what);

Finder _toast(String text) => find.descendant(of: _key('li-toast'), matching: find.text(text));

final _list = _key('my-network-list');

void main() {
  late DemoConnectionsRepository repo;
  late MyNetworkController controller;
  late List<String> opened;
  late List<String> messaged;

  setUp(() {
    CoverBand.loadArt = false;
    opened = [];
    messaged = [];
  });
  tearDown(() => CoverBand.loadArt = true);

  /// Lets the sample's answers arrive (each waits a turn of the clock) and the pages they ask for after them.
  Future<void> settle(WidgetTester tester, [int frames = 30]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> pumpLanding(
    WidgetTester tester, {
    DemoConnectionsRepository? source,
    void Function(DemoConnectionsRepository repo)? before,
    bool wait = true,
  }) async {
    useLinkedInPhone(tester);
    repo = source ?? DemoConnectionsRepository(now: _now);
    before?.call(repo);
    controller = MyNetworkController(repository: repo, clock: () => _now);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: ChangeNotifierProvider<MyNetworkController>.value(
          value: controller,
          child: MyNetworkScreen(viewer: _reader, onOpenMember: opened.add, onMessage: messaged.add, now: () => _now),
        ),
      ),
    );
    if (wait) await settle(tester);
  }

  List<String> calls(String what) => [
    for (final c in repo.calls)
      if (c.startsWith('$what:')) c,
  ];

  String companyPage(int page) => 'cohort:${DemoConnectionsRepository.companyCohort.key}:$page';
  String chapterPage(int page) => 'cohort:${DemoConnectionsRepository.chapterCohort.key}:$page';

  Future<void> scrollBy(WidgetTester tester, double dy) async {
    await tester.drag(_list, Offset(0, -dy));
    await settle(tester);
  }

  /// Brings the first row of cards wholly on screen (under the three invitations on the first screen).
  Future<void> toCards(WidgetTester tester) => scrollBy(tester, 320);

  group('the page', () {
    testWidgets('opens on Home’s bar, Manage my network, the invitations, then the website’s sections', (tester) async {
      await pumpLanding(tester);
      final bar = tester.getRect(find.byType(HomeHeader));
      final manage = tester.getRect(_key('mn-manage-my-network'));
      final invites = tester.getRect(_key('mn-invites-received'));
      final section = tester.getRect(_key('mn-list-${DemoConnectionsRepository.companyCohort.key}'));
      expect(bar.top, 0);
      expect(manage.top, bar.bottom);
      expect(invites.top - manage.bottom, closeTo(MnLook.bandHeight, 0.01), reason: 'an 8 dp band between');
      expect(find.text('Manage my network'), findsOneWidget);
      expect(find.text('Invites received (3)'), findsOneWidget);
      for (final id in ['inv-r1', 'inv-r2', 'inv-r3']) {
        expect(_key('mn-invitation-$id'), findsOneWidget);
      }
      expect(find.text('People you may know from Facility Partners Ltd'), findsOneWidget);
      expect(section.top, greaterThan(tester.getRect(_key('mn-invitation-inv-r3')).bottom));
      expect(_inCard(_first, find.text(_firstName)), findsOneWidget);
      expect(find.text('Connect'), findsWidgets);
      // LinkedIn's tabs and cards the app leaves out (D4).
      expect(find.text('Grow'), findsNothing);
      expect(find.text('Catch up'), findsNothing);
      expect(find.text('Show all'), findsNothing);
      expect(calls('suggestions'), ['suggestions:1'], reason: 'read once, on the first open');
      expect(calls('summary'), isNotEmpty);
    });

    testWidgets('the bar slides away going down and comes back on the way up', (tester) async {
      await pumpLanding(tester);
      await scrollBy(tester, 400);
      final bar = find.byType(HomeHeader);
      expect(bar.evaluate().isEmpty || tester.getRect(bar).bottom <= 0, isTrue, reason: 'slid away');
      await tester.drag(_list, const Offset(0, 40));
      await settle(tester);
      expect(tester.getRect(find.byType(HomeHeader)).top, 0, reason: 'snapped fully in');
    });

    testWidgets('Manage my network opens its page; Invites received the Invitation manager', (tester) async {
      await pumpLanding(tester);
      await tester.tap(_key('mn-manage-my-network'));
      await settle(tester);
      expect(find.byType(ManageMyNetworkScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(ManageMyNetworkScreen))).pop();
      await settle(tester);
      await tester.tap(_key('mn-invites-received'));
      await settle(tester);
      expect(find.byType(ManageInvitationsScreen), findsOneWidget);
    });

    testWidgets('a card’s name opens the member’s page by their slug', (tester) async {
      await pumpLanding(tester);
      await tester.tap(_inCard(_first, find.text(_firstName)));
      expect(opened, [_firstSlug]);
    });

    testWidgets('on a 360 dp phone at text scale 1.3 nothing overflows', (tester) async {
      await pumpLanding(tester);
      tester.view.physicalSize = const Size(360 * 3, 800 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      await settle(tester);
      await scrollBy(tester, 900);
      expect(tester.takeException(), isNull);
    });

    testWidgets('at the end of the list the last card scrolls clear of Saathi’s launcher', (tester) async {
      // Few enough people that every list ends on its first page.
      await pumpLanding(tester, source: DemoConnectionsRepository(now: _now, suggestionCount: 8));
      final position = tester
          .state<ScrollableState>(find.descendant(of: _list, matching: find.byType(Scrollable)))
          .position;
      expect(position.maxScrollExtent, greaterThan(0));
      // Twice: a foot the first jump brings near asks for its list's next page, which moves the end.
      for (var i = 0; i < 2; i++) {
        position.jumpTo(position.maxScrollExtent);
        await settle(tester);
      }
      // A foot still loading would draw a spinner row, which alone could fill the room measured below.
      expect(find.bySemanticsLabel(mnLoadingMore), findsNothing, reason: 'every list has ended');
      // The launcher floats over the tab, 52 dp tall and 16 dp above its bottom (app_shell.dart, open_assistant.dart):
      // the last card ends above it, with 8 dp to spare.
      final last = tester.getRect(find.byType(MnSuggestionCard).last);
      expect(tester.getRect(_list).bottom - last.bottom, greaterThanOrEqualTo(52 + 16 + 8));
    });
  });

  group('the invitations', () {
    testWidgets('Accept keeps the row, saying so, moves the badge at once and says so', (tester) async {
      await pumpLanding(tester);
      await tester.tap(_key('mn-invitation-accept-inv-r1'));
      await settle(tester);
      expect(tester.widget(_key('mn-invitation-inv-r1')), isA<MnAcceptedRow>());
      expect(controller.badge.value, 2);
      expect(find.text('Invites received (2)'), findsOneWidget);
      expect(_toast('You and Meera Iyer are now connected.'), findsOneWidget);
      expect(calls('accept'), ['accept:inv-r1']);
    });

    testWidgets('Message on an accepted row opens the conversation with them', (tester) async {
      await pumpLanding(tester);
      await tester.tap(_key('mn-invitation-accept-inv-r1'));
      await settle(tester);
      final handle = tester.ensureSemantics();
      await tester.tap(find.bySemanticsLabel('Send a message to Meera Iyer'));
      expect(messaged, ['u-meera']);
      handle.dispose();
    });

    testWidgets('Ignore takes the row away, moves the badge and says so', (tester) async {
      await pumpLanding(tester);
      await tester.tap(_key('mn-invitation-ignore-inv-r2'));
      await settle(tester);
      expect(_key('mn-invitation-inv-r2'), findsNothing);
      expect(controller.badge.value, 2);
      expect(find.text('Invites received (2)'), findsOneWidget);
      expect(_toast('Invitation ignored.'), findsOneWidget);
    });

    testWidgets('none waiting: the row alone, with no number', (tester) async {
      await pumpLanding(tester, before: (r) => r.received = []);
      expect(find.text('Invites received'), findsOneWidget);
      expect(find.byType(MnPersonRow), findsNothing);
    });

    testWidgets('a failed read says so under the row, and Try again reads them again', (tester) async {
      await pumpLanding(tester, before: (r) => r.failInvitations = true);
      expect(find.text(mnCouldNotLoadInvitations), findsOneWidget);
      repo.failInvitations = false;
      await tester.tap(
        find.descendant(
          of: find.ancestor(of: find.text(mnCouldNotLoadInvitations), matching: find.byType(MnErrorRow)),
          matching: _key('mn-error-retry'),
        ),
      );
      await settle(tester);
      expect(find.text(mnCouldNotLoadInvitations), findsNothing);
      expect(_key('mn-invitation-inv-r1'), findsOneWidget);
    });
  });

  group('a card', () {
    testWidgets('Connect sends at once and turns Pending; nothing is read again', (tester) async {
      await pumpLanding(tester);
      await toCards(tester);
      final before = [...repo.calls];
      await tester.tap(_inCard(_first, find.text('Connect')));
      await settle(tester);
      expect(_inCard(_first, find.text('Pending')), findsOneWidget);
      expect(repo.calls.skip(before.length).where((c) => !c.startsWith('summary:')), ['invite:$_first']);
      expect(find.byKey(const ValueKey('li-toast')), findsNothing, reason: 'Pending says it; no toast');
    });

    testWidgets('Pending asks first; withdrawn, the card offers Connect again and says nothing more', (tester) async {
      await pumpLanding(tester);
      await toCards(tester);
      await tester.tap(_inCard(_first, find.text('Connect')));
      await settle(tester);

      await tester.tap(_inCard(_first, find.text('Pending')));
      await settle(tester);
      expect(find.text('Withdraw invitation?'), findsOneWidget);
      expect(
        find.text('If you withdraw your invitation to Aarav, you cannot invite them again for 21 days.'),
        findsOneWidget,
      );
      await tester.tap(_key('li-dialog-cancel'));
      await settle(tester);
      expect(_inCard(_first, find.text('Pending')), findsOneWidget);
      expect(calls('withdraw'), isEmpty);

      await tester.tap(_inCard(_first, find.text('Pending')));
      await settle(tester);
      await tester.tap(_key('li-dialog-confirm'));
      await settle(tester);
      expect(_inCard(_first, find.text('Connect')), findsOneWidget);
      expect(calls('withdraw'), hasLength(1));
      expect(
        find.byKey(const ValueKey('li-toast')),
        findsNothing,
        reason: 'as on the website’s card, Connect coming back says it; the question already gave the 21 days',
      );
    });

    testWidgets('a refused withdraw shows the API’s sentence and stays Pending', (tester) async {
      await pumpLanding(tester);
      await toCards(tester);
      await tester.tap(_inCard(_first, find.text('Connect')));
      await settle(tester);
      repo
        ..failActions = true
        ..refuseWith = ApiError('The invitation could not be withdrawn just now.', statusCode: 503);
      await tester.tap(_inCard(_first, find.text('Pending')));
      await settle(tester);
      await tester.tap(_key('li-dialog-confirm'));
      await settle(tester);
      expect(calls('withdraw'), hasLength(1));
      expect(_toast('The invitation could not be withdrawn just now.'), findsOneWidget);
      expect(_inCard(_first, find.text('Pending')), findsOneWidget);
    });

    testWidgets('the X takes the card away at once and tells the API', (tester) async {
      await pumpLanding(tester);
      await toCards(tester);
      final handle = tester.ensureSemantics();
      await tester.tap(find.bySemanticsLabel('Remove $_firstName as a suggestion'));
      await tester.pump();
      expect(_key('mn-card-$_first'), findsNothing);
      await settle(tester);
      expect(calls('dismiss'), ['dismiss:$_first']);
      expect(_key('mn-card-$_first'), findsNothing);
      handle.dispose();
    });

    testWidgets('a refused Connect shows the API’s sentence and offers Connect again', (tester) async {
      await pumpLanding(tester);
      await toCards(tester);
      repo
        ..failActions = true
        ..refuseWith = ApiError(
          'You have sent 100 invitations this week. Try again next week.',
          statusCode: 429,
          code: 'NETWORK.WEEKLY_LIMIT',
        );
      await tester.tap(_inCard(_first, find.text('Connect')));
      await settle(tester);
      expect(_toast('You have sent 100 invitations this week. Try again next week.'), findsOneWidget);
      expect(_inCard(_first, find.text('Connect')), findsOneWidget);
    });

    testWidgets('a screen reader hears LinkedIn’s sentences with the real names', (tester) async {
      await pumpLanding(tester);
      final handle = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Invite $_firstName to connect'), findsOneWidget);
      expect(find.bySemanticsLabel('Remove $_firstName as a suggestion'), findsOneWidget);
      expect(find.bySemanticsLabel('Invites received (3), Manage all invitations'), findsOneWidget);
      expect(find.bySemanticsLabel("Accept Meera Iyer's invitation"), findsOneWidget);
      expect(find.bySemanticsLabel("Ignore Meera Iyer's invitation"), findsOneWidget);
      await toCards(tester);
      await tester.tap(_inCard(_first, find.text('Connect')));
      await settle(tester);
      expect(find.bySemanticsLabel('Pending, press to withdraw the invitation to $_firstName'), findsOneWidget);
      handle.dispose();
    });
  });

  group('running on in place', () {
    testWidgets('a section runs on through its cohort as its foot comes near; Suggestions for you after them', (
      tester,
    ) async {
      await pumpLanding(tester);
      expect(calls('cohort'), isEmpty, reason: 'the first section’s foot is not near on the first screen');
      await scrollBy(tester, 600);
      expect(calls('cohort'), [companyPage(1)]);
      expect(controller.sections.first.people.length, greaterThan(5), reason: 'its people ran on in place');
      expect(calls('suggestions'), ['suggestions:1'], reason: 'Suggestions for you waits for the sections');

      for (var i = 0; i < 40 && calls('suggestions').length < 2; i++) {
        await scrollBy(tester, 900);
      }
      expect(calls('cohort'), containsAllInOrder([companyPage(1), companyPage(2), chapterPage(1)]));
      expect(calls('suggestions'), ['suggestions:1', 'suggestions:2']);
      expect(
        repo.calls.indexOf('suggestions:2'),
        greaterThan(repo.calls.lastIndexWhere((c) => c.startsWith('cohort:'))),
        reason: 'once every section has finished',
      );
      // Each person is drawn once, in the first list that took them; nothing is asked twice.
      final ids = [
        for (final s in controller.sections) ...s.people.map((p) => p.id),
        ...controller.suggestionsForYou.people.map((p) => p.id),
      ];
      expect(ids.toSet(), hasLength(ids.length));
      expect(repo.calls.toSet(), hasLength(repo.calls.where((c) => !c.startsWith('summary:')).length + 1));
    });

    testWidgets('a next page on its way shows the spinner under its cards', (tester) async {
      final gate = Completer<void>();
      await pumpLanding(tester);
      repo.gate = gate;
      await scrollBy(tester, 600);
      expect(calls('cohort'), [companyPage(1)]);
      final spinner = find.descendant(
        of: find.byType(MnGridFoot, skipOffstage: false),
        matching: find.byType(MnLoadingRow, skipOffstage: false),
      );
      expect(spinner, findsOneWidget);
      await tester.ensureVisible(spinner);
      await tester.pump();
      expect(find.bySemanticsLabel('Loading more people'), findsOneWidget);
      repo.gate = null;
      gate.complete();
      await settle(tester);
      expect(find.byType(MnLoadingRow, skipOffstage: false), findsNothing);
    });

    testWidgets('a page landing above the screen leaves the view still, and a foot far above asks for no more', (
      tester,
    ) async {
      await pumpLanding(tester);
      final gate = Completer<void>();
      repo.gate = gate;
      await scrollBy(tester, 600);
      expect(calls('cohort'), [companyPage(1)], reason: 'the first section’s foot came near: its page is on its way');
      // The reader flings to the end of the landing while that page is on its way, far past the section’s foot.
      final position = tester
          .state<ScrollableState>(find.descendant(of: _list, matching: find.byType(Scrollable)))
          .position;
      position.jumpTo(position.maxScrollExtent);
      await settle(tester);
      final top = tester.getRect(_list).top;
      for (final foot in tester.widgetList<MnGridFoot>(find.byType(MnGridFoot, skipOffstage: false)).take(2)) {
        final box = tester.getRect(find.byWidget(foot, skipOffstage: false));
        expect(top - box.bottom, greaterThan(MyNetworkScreen.nearFoot), reason: 'each section’s foot is far above');
      }
      final asked = calls('cohort');
      final card = find.byType(MnSuggestionCard).last;
      final key = tester.widget(card).key!;
      final before = tester.getRect(find.byKey(key));
      final sectionBefore = controller.sections.first.people.length;

      repo.gate = null;
      gate.complete();
      await settle(tester);
      expect(controller.sections.first.people.length, greaterThan(sectionBefore), reason: 'the page landed above');
      expect(find.byKey(key), findsOneWidget, reason: 'the card the reader was looking at is still on screen');
      expect(
        tester.getRect(find.byKey(key)),
        rectMoreOrLessEquals(before, epsilon: 0.01),
        reason: 'what the reader is looking at stays where it was',
      );
      expect(calls('cohort'), asked, reason: 'a list whose foot is far above the screen asks for nothing more');

      // Back up to the section’s foot: it is near again, and its next page comes.
      await tester.ensureVisible(find.byType(MnGridFoot, skipOffstage: false).first);
      await settle(tester);
      expect(calls('cohort'), contains(companyPage(2)));
    });

    testWidgets('a next page that fails says so with Try again, which asks for it again', (tester) async {
      await pumpLanding(tester, before: (r) => r.failCohortPages.add(1));
      await scrollBy(tester, 600);
      final error = find.descendant(
        of: find.byType(MnGridFoot, skipOffstage: false),
        matching: find.byType(MnErrorRow, skipOffstage: false),
      );
      expect(error, findsOneWidget);
      await tester.ensureVisible(error);
      await settle(tester);
      expect(find.descendant(of: error, matching: find.text('We could not load the list. Try again.')), findsOneWidget);
      expect(
        calls('cohort').where((c) => c == companyPage(1)),
        hasLength(1),
        reason: 'a list in error waits for its Try again',
      );
      repo.failCohortPages.clear();
      expect(controller.sections.first.error, isTrue);
      await tester.tap(find.descendant(of: error, matching: _key('mn-error-retry')).first);
      await settle(tester);
      expect(controller.sections.first.error, isFalse);
      expect(calls('cohort').where((c) => c == companyPage(1)), hasLength(2));
    });
  });

  group('the first page', () {
    testWidgets('grey cards while it is read, then the cards', (tester) async {
      final gate = Completer<void>();
      await pumpLanding(tester, before: (r) => r.gate = gate);
      expect(_key('mn-landing-skeleton'), findsOneWidget);
      expect(find.text('People you may know'), findsOneWidget);
      expect(find.text('Manage my network'), findsOneWidget, reason: 'the rows above stand meanwhile');
      repo.gate = null;
      gate.complete();
      await settle(tester);
      expect(_key('mn-landing-skeleton'), findsNothing);
      expect(_key('mn-card-$_first'), findsOneWidget);
    });

    testWidgets('its failure: the title and Try again, which reads it again', (tester) async {
      await pumpLanding(tester, before: (r) => r.failSuggestionPages.add(1));
      expect(find.text('People you may know'), findsOneWidget);
      expect(find.text('We could not load the list. Try again.'), findsOneWidget);
      expect(find.byType(MnSuggestionCard), findsNothing);
      repo.failSuggestionPages.clear();
      await tester.tap(_key('mn-error-retry'));
      await settle(tester);
      expect(_key('mn-card-$_first'), findsOneWidget);
      expect(calls('suggestions'), ['suggestions:1', 'suggestions:1']);
    });

    testWidgets('nobody to suggest: the empty state under the title', (tester) async {
      await pumpLanding(tester, source: DemoConnectionsRepository(now: _now, suggestionCount: 0));
      expect(find.text('People you may know'), findsOneWidget);
      expect(find.text('No one to suggest yet'), findsOneWidget);
      // What fills the list is everyone else on ICR who is active and public; member groups never feed it.
      expect(find.text('People you may know appear here as more members join ICR.'), findsOneWidget);
      expect(find.byType(MnSuggestionCard), findsNothing);
    });

    testWidgets('pull to refresh reads the summary, the invitations and the first page again', (tester) async {
      await pumpLanding(tester);
      final summaries = calls('summary').length;
      final invitations = calls('invitations').length;
      await tester.fling(_list, const Offset(0, 500), 1500);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await settle(tester, 60);
      expect(calls('suggestions'), ['suggestions:1', 'suggestions:1']);
      expect(calls('summary').length, greaterThan(summaries));
      expect(calls('invitations').length, greaterThan(invitations));
      expect(_key('mn-card-$_first'), findsOneWidget);
    });
  });

  testWidgets('with no session’s controller it asks to sign in (the app shows no tabs signed out)', (tester) async {
    useLinkedInPhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const MyNetworkScreen(viewer: _reader),
      ),
    );
    await tester.pump();
    expect(find.text(mnSignInTitle), findsOneWidget);
    expect(find.byType(HomeHeader), findsOneWidget);
  });
}
