import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/messaging/conversation_controller.dart';
import 'package:icr_mobile/features/messaging/conversation_screen.dart';
import 'package:icr_mobile/features/messaging/messaging_models.dart';
import 'package:icr_mobile/features/messaging/widgets/share_location_sheet.dart';

import 'helpers/fonts.dart';
import 'messaging_fakes.dart';

/// The composer's Location pill (B9, 11 Dec 2026: one tap used to post the location at once). It finds where the
/// phone is, then asks "Send This Location?" with the point, how close it is and Open in Maps. Only Send sends it,
/// and it goes alone: the words, file and reply in the box wait for the person's own Send. The permission,
/// location-services and timeout paths keep their words. The phone is faked at the platform
/// (`GeolocatorPlatform.instance`), so the screen's own calls run.
void main() {
  setUpAll(loadAppFonts);
  setUp(DraftStore.clearAll);

  late _FakeGeolocator geo;
  late GeolocatorPlatform previous;
  setUp(() {
    previous = GeolocatorPlatform.instance;
    geo = _FakeGeolocator();
    GeolocatorPlatform.instance = geo;
  });
  tearDown(() => GeolocatorPlatform.instance = previous);

  late FakeMessagingRepository repo;
  final launched = <Uri>[];
  setUp(launched.clear);

  /// A one-to-one with Sarah, who asked where Bharat is; a paperclip that picks plan.pdf.
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool insets = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    if (insets) {
      // A status bar and a navigation bar, as on a phone.
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    }
    addTearDown(tester.view.reset);
    if (textScale != 1) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_launcher, (call) async {
      if (call.method == 'launch') launched.add(Uri.parse((call.arguments as Map)['url'] as String));
      return call.method == 'launch' || call.method == 'canLaunch';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_launcher, null));
    repo = FakeMessagingRepository(
      rows: [convo('sarah')],
      threads: {
        'sarah': [msg('s1', 'sarah', sarah, 'Where are you now?', ago: 30)],
      },
      contexts: {'sarah': const ConversationContext(kind: ConversationKind.direct, person: sarah)},
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: ConversationScreen(
          conversationId: 'sarah',
          repository: repo,
          pickAttachment: (context) async =>
              PickedAttachment(name: 'plan.pdf', bytes: Uint8List(2048), mimeType: attachmentMimeFor('plan.pdf')),
          poll: false,
          clock: () => testNow,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder pill() => find.byKey(const ValueKey('share-location'));
  Finder sheet() => find.byKey(const ValueKey('location-sheet'));
  Finder sendInSheet() => find.byKey(const ValueKey('location-send'));
  Finder composer() => find.byKey(const ValueKey('composer'));
  List<String> sentBodies() => [for (final s in repo.sent) s.body];

  /// A snackbar's 4 s start once it has slid in: settle, wait them out, settle again.
  Future<void> outlastNotice(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  group('one tap asks first', () {
    testWidgets('the point, how close it is, and nothing sent until Send, which sends the map link', (tester) async {
      await pump(tester);
      await tester.tap(pill());
      await tester.pumpAndSettle();
      expect(repo.sent, isEmpty, reason: 'nothing goes on the first tap (it used to post the location at once)');
      expect(sheet(), findsOneWidget);
      expect(find.text('Send This Location?'), findsOneWidget);
      expect(find.text('Everyone in this conversation will see it.'), findsOneWidget);
      expect(find.text('12.971599, 77.594563'), findsOneWidget);
      expect(find.text('Accurate to about 14 m'), findsOneWidget);
      expect(find.text('Finding your location…'), findsNothing, reason: 'the notice goes as the sheet opens');
      expect(geo.fixes, 1);

      await tester.tap(sendInSheet());
      await tester.pumpAndSettle();
      expect(sheet(), findsNothing);
      expect(sentBodies(), [_message], reason: "today's message, byte for byte");
    });

    for (final way in ['Cancel', 'a tap outside', 'a swipe down', 'Back']) {
      testWidgets('$way closes it and sends nothing; the pill works again', (tester) async {
        await pump(tester);
        await tester.tap(pill());
        await tester.pumpAndSettle();
        expect(repo.sent, isEmpty);
        expect(sheet(), findsOneWidget);
        switch (way) {
          case 'Cancel':
            await tester.tap(find.byKey(const ValueKey('location-cancel')));
          case 'a tap outside':
            await tester.tapAt(const Offset(20, 20));
          case 'a swipe down':
            await tester.drag(find.text('Send This Location?'), const Offset(0, 600));
          case 'Back':
            await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();
        expect(sheet(), findsNothing);
        expect(repo.sent, isEmpty);
        expect(repo.calls.where((c) => c.startsWith('send')), isEmpty);

        await tester.tap(pill());
        await tester.pumpAndSettle();
        expect(sheet(), findsOneWidget, reason: 'nothing is left holding the pill');
        expect(geo.fixes, 2);
      });
    }

    testWidgets('Open in Maps opens the very link that would be sent, outside the app; the sheet stays', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(pill());
      await tester.pumpAndSettle();
      expect(repo.sent, isEmpty);
      final map = find.byKey(const ValueKey('location-map'));
      expect(find.descendant(of: map, matching: find.text('Open in Maps')), findsOneWidget);
      await tester.tap(map);
      await tester.pumpAndSettle();
      expect(launched, [Uri.parse(_link)]);
      expect(sheet(), findsOneWidget, reason: 'still waiting for the answer');
      expect(repo.sent, isEmpty);

      await tester.tap(sendInSheet());
      await tester.pumpAndSettle();
      expect(sentBodies(), [_message]);
    });
  });

  group('the location goes alone', () {
    testWidgets('the words, the file and the reply in the box stay for the person\'s own Send', (tester) async {
      await pump(tester);
      await tester.longPress(find.text('Where are you now?', findRichText: true));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('action-reply')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('attach')));
      await tester.pumpAndSettle();
      await tester.enterText(composer(), 'See you soon');
      await tester.pump();
      expect(find.byKey(const ValueKey('reply-bar')), findsOneWidget);
      expect(find.byKey(const ValueKey('attachment-bar')), findsOneWidget);

      await tester.tap(pill());
      await tester.pumpAndSettle();
      expect(repo.sent, isEmpty, reason: 'asked first: the file and the reply did not go with a tap');
      await tester.tap(sendInSheet());
      await tester.pumpAndSettle();
      final location = repo.sent.single;
      expect(location.body, _message, reason: 'only the location');
      expect(location.attachmentUrl, isNull, reason: 'the file waits');
      expect(location.replyToId, isNull, reason: 'the reply waits');
      expect(tester.widget<TextField>(composer()).controller!.text, 'See you soon');
      expect(find.byKey(const ValueKey('attachment-bar')), findsOneWidget);
      expect(find.byKey(const ValueKey('reply-bar')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();
      expect(repo.sent, hasLength(2));
      final words = repo.sent.last;
      expect(words.body, 'See you soon');
      expect(words.attachmentUrl, startsWith('/uploads/up-'));
      expect(words.replyToId, 's1');
      expect(find.byKey(const ValueKey('attachment-bar')), findsNothing);
      expect(find.byKey(const ValueKey('reply-bar')), findsNothing);
    });
  });

  group('while the phone is still finding the place', () {
    testWidgets('a second tap asks the phone nothing and is answered with the notice; one sheet, one message', (
      tester,
    ) async {
      await pump(tester);
      geo.hold = Completer<Position>();
      await tester.tap(pill());
      await tester.pump();
      expect(find.text('Finding your location…'), findsOneWidget);
      await tester.tap(pill());
      await tester.pump();
      expect(geo.fixes, 1, reason: 'a second tap while finding asks for no second fix');

      // A fix may take 20 s, the notice 4 s: once it has gone, a further tap says it again.
      await outlastNotice(tester);
      expect(find.text('Finding your location…'), findsNothing);
      await tester.tap(pill());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Finding your location…'), findsOneWidget, reason: 'the tap is answered, not ignored');
      expect(geo.fixes, 1);

      geo.hold!.complete(_here);
      await tester.pumpAndSettle();
      expect(sheet(), findsOneWidget);
      expect(find.text('Finding your location…'), findsNothing);
      await tester.tap(sendInSheet());
      await tester.pumpAndSettle();
      expect(sentBodies(), [_message]);
    });

    testWidgets('a tap just before the place is found leaves no notice waiting behind the sheet', (tester) async {
      await pump(tester);
      geo.hold = Completer<Position>();
      await tester.tap(pill());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // The second tap's notice waits while the first slides out, and the place is found meanwhile.
      await tester.tap(pill());
      await tester.pump();
      geo.hold!.complete(_here);
      await tester.pumpAndSettle();
      expect(sheet(), findsOneWidget);
      expect(find.text('Finding your location…'), findsNothing, reason: 'no notice waits behind the sheet');

      await tester.tap(sendInSheet());
      await tester.pumpAndSettle();
      expect(sentBodies(), [_message]);
      expect(find.text('Finding your location…'), findsNothing, reason: 'nor shows once the location is sent');
    });
  });

  group('the states that send nothing keep their words', () {
    testWidgets('location services off: the message, and the phone\'s location settings once', (tester) async {
      await pump(tester);
      geo.serviceOn = false;
      await tester.tap(pill());
      await tester.pumpAndSettle();
      expect(find.text('Turn on location services to share where you are.'), findsOneWidget);
      expect(geo.openedLocationSettings, 1);
      expect((geo.fixes, geo.prompts), (0, 0));
      expect(sheet(), findsNothing);
      expect(repo.sent, isEmpty);
    });

    testWidgets('refused for good: the message, and ICR\'s settings page once', (tester) async {
      await pump(tester);
      geo.permission = LocationPermission.deniedForever;
      await tester.tap(pill());
      await tester.pumpAndSettle();
      expect(find.text("Allow ICR to use your location in the phone's settings to share it."), findsOneWidget);
      expect(geo.openedAppSettings, 1);
      expect(geo.fixes, 0);
      expect(sheet(), findsNothing);
      expect(repo.sent, isEmpty);
    });

    testWidgets('refused at the prompt: the message, and nothing else', (tester) async {
      await pump(tester);
      geo
        ..permission = LocationPermission.denied
        ..prompt = LocationPermission.denied;
      await tester.tap(pill());
      await tester.pumpAndSettle();
      expect(find.text('ICR needs your location to share it.'), findsOneWidget);
      expect((geo.prompts, geo.fixes, geo.openedAppSettings), (1, 0, 0));
      expect(sheet(), findsNothing);
      expect(repo.sent, isEmpty);
    });

    testWidgets('allowed at the prompt: the place is found and asked about', (tester) async {
      await pump(tester);
      geo.permission = LocationPermission.denied;
      await tester.tap(pill());
      await tester.pumpAndSettle();
      expect(geo.prompts, 1);
      expect(repo.sent, isEmpty);
      expect(sheet(), findsOneWidget);
    });

    testWidgets('no fix in time: the message, no sheet; the pill works again after', (tester) async {
      await pump(tester);
      geo.fails = TimeoutException('no fix', const Duration(seconds: 20));
      await tester.tap(pill());
      await tester.pumpAndSettle();
      expect(find.text('Unable to get your location. Try again outdoors or with Wi-Fi on.'), findsOneWidget);
      expect(sheet(), findsNothing);
      expect(repo.sent, isEmpty);

      geo.fails = null;
      await outlastNotice(tester);
      await tester.tap(pill());
      await tester.pumpAndSettle();
      expect(repo.sent, isEmpty);
      expect(sheet(), findsOneWidget, reason: 'the guard was released');
    });
  });

  group('the sheet on a phone', () {
    for (final (name, size, scale, scrolls) in <(String, Size, double, bool)>[
      ('360 dp', const Size(360, 780), 1.0, false),
      ('320 dp with 130% text', const Size(320, 640), 1.3, false),
      ('a phone on its side, 780x360, with 200% text', const Size(780, 360), 2.0, true),
    ]) {
      testWidgets('draws whole at $name, and Send is within reach', (tester) async {
        await pump(tester, size: size, textScale: scale, insets: true);
        expect(tester.takeException(), isNull, reason: 'the thread itself');
        await tester.tap(pill());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'the sheet overflows');
        expect(repo.sent, isEmpty);
        expect(sheet(), findsOneWidget);
        // Where it fits it takes no drag (a swipe down closes it); on its side with the largest text it scrolls to
        // its buttons.
        final body = tester.state<ScrollableState>(
          find.descendant(of: find.byType(ShareLocationSheet), matching: find.byType(Scrollable)),
        );
        expect(body.position.maxScrollExtent > 0, scrolls);
        await tester.ensureVisible(sendInSheet());
        await tester.pumpAndSettle();
        expect(tester.getRect(sendInSheet()).bottom, lessThanOrEqualTo(size.height));
        await tester.tap(sendInSheet());
        await tester.pumpAndSettle();
        expect(sentBodies(), [_message]);
      });
    }

    for (final (name, fix) in [
      ('not measured', _at(12.9715987, 77.5945627, accuracy: 0, hasAccuracy: false)),
      ('not a number', _at(12.9715987, 77.5945627, accuracy: double.nan)),
      ('infinite', _at(12.9715987, 77.5945627, accuracy: double.infinity)),
    ]) {
      testWidgets('an accuracy $name draws no accuracy line', (tester) async {
        await pump(tester);
        geo.answer = fix;
        await tester.tap(pill());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(sheet(), findsOneWidget);
        expect(find.byKey(const ValueKey('location-point')), findsOneWidget);
        expect(find.byKey(const ValueKey('location-accuracy')), findsNothing);
        expect(find.textContaining('Accurate to'), findsNothing);
      });
    }
  });

  group('the controller sends a location alone', () {
    Future<ConversationController> start() async {
      repo = FakeMessagingRepository(
        rows: [convo('sarah')],
        threads: {
          'sarah': [msg('s1', 'sarah', sarah, 'Where are you now?', ago: 30)],
        },
      );
      final c = ConversationController(repo, conversationId: 'sarah', viewerId: meId, clock: () => testNow);
      addTearDown(c.dispose);
      await c.start();
      final file = PickedAttachment(name: 'plan.pdf', bytes: Uint8List(2048), mimeType: attachmentMimeFor('plan.pdf'));
      expect(await c.attach(file), isNull);
      c.setReplyTo(c.messages.single);
      return c;
    }

    test('it carries neither the file nor the reply, and leaves both for the next send', () async {
      final c = await start();
      expect(await c.send(_message, alone: true), isNull);
      expect(repo.sent.single, (
        conversationId: 'sarah',
        body: _message,
        attachmentUrl: null,
        replyToId: null,
        asCompanyId: null,
      ));
      expect((c.attachment?.name, c.replyTo?.id), ('plan.pdf', 's1'));

      expect(await c.send('See you soon'), isNull);
      expect((repo.sent.last.body, repo.sent.last.replyToId), ('See you soon', 's1'));
      expect(repo.sent.last.attachmentUrl, startsWith('/uploads/up-'));
      expect((c.attachment, c.replyTo), (null, null));
    });

    test('alone, the file waiting in the box cannot stand in for the words', () async {
      final c = await start();
      expect(await c.send('   ', alone: true), 'Write a message or attach a file.');
      expect(repo.sent, isEmpty);
      expect((c.attachment?.name, c.replyTo?.id), ('plan.pdf', 's1'));
    });
  });

  group('the words of the sheet', () {
    test('how close the point is: floored at a metre, in kilometres from a thousand metres', () {
      expect([0.4, 14.2, 999.4, 999.6, 2400.0].map(accuracyLine), [
        'Accurate to about 1 m',
        'Accurate to about 14 m',
        'Accurate to about 999 m',
        'Accurate to about 1 km',
        'Accurate to about 2.4 km',
      ]);
    });

    test("the message is today's, byte for byte, south and west of the lines too", () {
      // What the pill sent before B9 (`_shareLocation` at 375f432).
      String before(double lat, double lng) =>
          '📍 My location: https://maps.google.com/?q=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';
      const here = FoundLocation(latitude: 12.9715987, longitude: 77.5945627, accuracy: 14.2);
      expect((here.coordinates, here.link, here.message), ('12.971599, 77.594563', _link, _message));
      for (final (lat, lng) in const [
        (-33.8688197, 151.2092955),
        (40.7127753, -74.0059728),
        (-22.9068467, -43.1728965),
        (0.0, 0.0),
      ]) {
        expect(FoundLocation(latitude: lat, longitude: lng).message, before(lat, lng));
      }
      const south = FoundLocation(latitude: -12.5, longitude: -45.25);
      expect(south.coordinates, '-12.500000, -45.250000');
      expect(south.message, '📍 My location: https://maps.google.com/?q=-12.500000,-45.250000');
    });
  });
}

const _launcher = MethodChannel('plugins.flutter.io/url_launcher');
const _link = 'https://maps.google.com/?q=12.971599,77.594563';
const _message = '📍 My location: $_link';

Position _at(double lat, double lng, {double accuracy = 14.2, bool hasAccuracy = true}) => Position(
  latitude: lat,
  longitude: lng,
  timestamp: DateTime(2026, 12, 11, 12),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
  hasAccuracy: hasAccuracy,
);

final _here = _at(12.9715987, 77.5945627);

/// The phone's location, steered by the test: services on or off, the permission and what its prompt answers, a
/// fix held on a [Completer] or refused, and how often each was asked.
class _FakeGeolocator extends GeolocatorPlatform {
  bool serviceOn = true;
  LocationPermission permission = LocationPermission.whileInUse;

  /// What the permission prompt answers.
  LocationPermission prompt = LocationPermission.whileInUse;
  Completer<Position>? hold;
  Object? fails;
  Position answer = _here;
  int fixes = 0;
  int prompts = 0;
  int openedLocationSettings = 0;
  int openedAppSettings = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceOn;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    prompts++;
    return prompt;
  }

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    fixes++;
    final h = hold;
    if (h != null) return h.future;
    final f = fails;
    if (f != null) throw f;
    return answer;
  }

  @override
  Future<bool> openLocationSettings() async {
    openedLocationSettings++;
    return true;
  }

  @override
  Future<bool> openAppSettings() async {
    openedAppSettings++;
    return true;
  }
}
