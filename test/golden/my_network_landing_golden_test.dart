@Tags(['golden'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/widgets/home_header.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/my_network/landing/mn_landing_parts.dart';
import 'package:icr_mobile/features/network/my_network/landing/my_network_screen.dart';
import 'package:icr_mobile/features/network/my_network/look/mn_kit.dart';
import 'package:icr_mobile/features/network/my_network/my_network_controller.dart';
import 'package:icr_mobile/features/network/my_network/my_network_words.dart' show mnCouldNotLoad;
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:provider/provider.dart';

import '../helpers/fonts.dart';
import '../helpers/li_phone.dart';

/// My Network's landing on LinkedIn's reference phone (1080 x 2400 px at 2.625 px per dp), so each shot lies over the
/// captures it was measured on (`n11`-`n17`): the busy page and the newcomer's from the local API's seeded test
/// personas (`test/fixtures/network`, the vendor's and the guest's; photos, covers and places' pictures left out, so
/// the shots are drawn offline), a section with its next page on its way, and the first page's failure.
/// Refresh with `flutter test --no-pub --update-goldens test/golden/my_network_landing_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => CoverBand.loadArt = false);
  tearDown(() => CoverBand.loadArt = true);

  testWidgets('the busy page: invitations, the website’s sections and their cards', (tester) async {
    await _pump(tester, _Recorded('vendor'));
    expect(find.text('Invites received (2)'), findsOneWidget);
    expect(find.text('People you may know from E2E Test Vendor Co'), findsOneWidget);
    await _expectShot(tester, 'my_network_landing_busy.png');
  });

  testWidgets('further down: the bar slid away, one section ending and the next beginning', (tester) async {
    final repo = _Recorded('vendor');
    await _pump(tester, repo);
    await tester.drag(_list, const Offset(0, -40));
    await _settle(tester);
    // The company's last row of cards, the band, then the council's section (as n12 shows a section's end).
    await _reveal(
      tester,
      find.text('People you may know from Corporate & Commercial Real Estate Council', skipOffstage: false),
      0.4,
    );
    expect(find.text('People you may know from Corporate & Commercial Real Estate Council'), findsOneWidget);
    expect(find.byType(HomeHeader), findsNothing, reason: 'the bar slid away');
    await _expectShot(tester, 'my_network_landing_scrolled.png');
  });

  testWidgets('the newcomer: nobody has invited them, two sections from their chapter and council', (tester) async {
    await _pump(tester, _Recorded('guest'));
    expect(find.text('Invites received'), findsOneWidget);
    expect(find.text('People you may know from ICR Chennai Chapter'), findsOneWidget);
    await _expectShot(tester, 'my_network_landing_newcomer.png');
  });

  testWidgets('a section with its next page on its way', (tester) async {
    final repo = _Recorded('vendor')..holdCohorts = Completer<void>();
    await _pump(tester, repo);
    final spinner = find.descendant(
      of: find.byType(MnGridFoot, skipOffstage: false),
      matching: find.byType(MnLoadingRow, skipOffstage: false),
    );
    expect(spinner, findsOneWidget);
    await tester.drag(_list, const Offset(0, -40));
    await _settle(tester);
    // The section's cards above the spinner.
    await _reveal(tester, spinner, 0.75);
    await _expectShot(tester, 'my_network_landing_next_page.png');
    repo.holdCohorts!.complete();
    await _settle(tester);
  });

  testWidgets('the first page could not be read: the title and Try again', (tester) async {
    await _pump(tester, _Recorded('vendor')..failSuggestionPages.add(1));
    expect(find.text(mnCouldNotLoad), findsOneWidget);
    await _expectShot(tester, 'my_network_landing_error.png');
  });
}

final _now = DateTime.utc(2026, 12, 15, 10);

const _frame = ValueKey('mn-landing-golden');

final _list = find.byKey(const ValueKey('my-network-list'));

/// A recorded answer's body, with every picture left out (the shots are drawn offline) and the one town a seeded
/// note names swapped for another.
Object? _fixture(String name) {
  Object? scrub(Object? v) => switch (v) {
    final Map<String, dynamic> m => {
      for (final e in m.entries)
        e.key: const {'avatarUrl', 'coverImage', 'imageUrl'}.contains(e.key) ? null : scrub(e.value),
    },
    final List<dynamic> l => [for (final x in l) scrub(x)],
    _ => v,
  };
  final text = File('test/fixtures/network/$name.json').readAsStringSync().replaceAll('Pune', 'Mumbai');
  return scrub((jsonDecode(text) as Map<String, dynamic>)['body']);
}

/// The landing's reads answered from the seeded persona's recordings; the sample network's writes beneath.
class _Recorded extends DemoConnectionsRepository {
  _Recorded(this.persona) : super(now: _now);

  /// `vendor` (a busy network) or `guest` (a newcomer).
  final String persona;

  /// While set, every cohort page waits for it.
  Completer<void>? holdCohorts;

  Future<T> _answer<T>(String call, T Function() body, {bool fails = false, Completer<void>? held}) async {
    calls.add(call);
    await Future<void>.delayed(Duration.zero);
    if (held != null) await held.future;
    if (fails) throw ApiError('That did not work. Try again.', statusCode: 500);
    return body();
  }

  @override
  Future<MnNetworkSummary> summary() =>
      _answer('summary:me', () => MnNetworkSummary.fromJson(_fixture('summary-$persona')));

  @override
  Future<PeoplePage<ConnectionInvitation>> invitations(InvitationDirection direction, {int page = 1}) => _answer(
    'invitations:${direction.api}',
    () => persona == 'vendor' && direction == InvitationDirection.received
        ? PeoplePage.fromJson(_fixture('invitations-received-vendor'), ConnectionInvitation.fromJson)
        : PeoplePage<ConnectionInvitation>(rows: const []),
  );

  @override
  Future<MnSuggestionPage> suggestions({int page = 1}) => _answer('suggestions:$page', () {
    final name = switch (page) {
      1 => 'suggestions-p1-$persona',
      2 when persona == 'vendor' => 'suggestions-p2-vendor',
      _ => null,
    };
    return name == null ? MnSuggestionPage.empty : MnSuggestionPage.fromJson(_fixture(name), page: page);
  }, fails: failSuggestionPages.contains(page));

  @override
  Future<MnSuggestionPage> suggestionCohort(MnSuggestionCohort cohort, {int page = 1}) =>
      _answer('cohort:${cohort.key}:$page', () {
        final name = persona != 'vendor'
            ? null
            : switch ((cohort.signal, page)) {
                (MnSignal.company, 1) => 'cohort-company-vendor',
                (MnSignal.group, 1) => 'cohort-group-p1-vendor',
                (MnSignal.group, 2) => 'cohort-group-p2-vendor',
                _ => null,
              };
        return name == null ? MnSuggestionPage.empty : MnSuggestionPage.fromJson(_fixture(name), page: page);
      }, held: holdCohorts);
}

Future<MyNetworkController> _pump(WidgetTester tester, _Recorded repo) async {
  useLinkedInPhone(tester);
  final controller = MyNetworkController(repository: repo, clock: () => _now);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: ChangeNotifierProvider<MyNetworkController>.value(
          value: controller,
          child: MyNetworkScreen(
            viewer: const FeedAuthor(id: 'u-reader', name: 'Member P99'),
            now: () => _now,
            onOpenMember: (_) {},
            onMessage: (_) {},
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
  return controller;
}

/// Lets the answers (each a turn of the clock away) and the pages they ask for arrive; a spinner keeps turning, so
/// no settling.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Scrolls the landing, without a fling, until [target] (laid out, on screen or not: find it with `skipOffstage: false`) stands at [alignment] of the
/// screen's height (0 its top); the bar, already away, stays away.
Future<void> _reveal(WidgetTester tester, Finder target, double alignment) async {
  await Scrollable.ensureVisible(tester.element(target), alignment: alignment);
  await _settle(tester);
}

/// The frame at the reference density (1080 px wide), so the file can be laid over a capture.
Future<void> _expectShot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_frame));
  late ui.Image image;
  await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
  await expectLater(image, matchesGoldenFile('goldens/$name'));
}
