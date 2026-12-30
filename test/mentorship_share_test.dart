import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/share_link.dart';
import 'package:icr_mobile/features/mentorship/mentorship_share.dart';
import 'package:icr_mobile/features/messaging/conversation_controller.dart' show DraftStore;
import 'package:icr_mobile/features/messaging/conversation_screen.dart';
import 'package:icr_mobile/features/messaging/messaging_models.dart';
import 'package:icr_mobile/features/messaging/messaging_repository.dart';
import 'package:icr_mobile/features/messaging/send_in_message.dart';
import 'package:icr_mobile/features/notifications/notification_router.dart';
import 'package:icr_mobile/features/notifications/unread_counts.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'messaging_fakes.dart';

/// Sharing on Mentorship (owner, 28 Dec 2026: "Mentorship Sessions or any offerings from them can be share to the
/// others"): what a mentor's page, an offering and a group session put in a message, the Share sheet's three ways, and
/// "Send in a private message" from the New message sheet to the thread with the words waiting in its box. The mentor's
/// page and its offerings: `mentor_profile_parity_test.dart`; a group session's page: `mentoring_groups_test.dart`.
void main() {
  setUpAll(loadAppFonts);
  setUp(DraftStore.clearAll);
  tearDown(DraftStore.clearAll);

  final mentorPage = Uri.parse('https://icr.org.in/mentorship/mentors/m1');

  group('draftWith (the website\'s composeDraft.ts)', () {
    test('the words alone in an empty box', () {
      expect(draftWith(null, 'https://icr.org.in/x'), 'https://icr.org.in/x');
      expect(draftWith('', ' https://icr.org.in/x '), 'https://icr.org.in/x');
      expect(draftWith(' \n', 'https://icr.org.in/x'), 'https://icr.org.in/x');
    });

    test('on a line of their own under what is written', () {
      expect(draftWith('Have a look', 'https://icr.org.in/x'), 'Have a look\nhttps://icr.org.in/x');
      expect(draftWith('Have a look \n\n', 'https://icr.org.in/x'), 'Have a look\nhttps://icr.org.in/x');
    });

    test('the draft untouched when it already holds the words, or there are none', () {
      expect(draftWith('See https://icr.org.in/x ', 'https://icr.org.in/x'), 'See https://icr.org.in/x ');
      expect(draftWith('Hi ', '  '), 'Hi ');
      expect(draftWith('Hi', null), 'Hi');
    });
  });

  group('what is shared', () {
    test('a mentor\'s page: the link alone in a message, which the thread draws as the mentor\'s card', () {
      final share = MentorshipShare.mentor(name: 'Anand Iyer', page: mentorPage);
      expect(share.title, 'Anand Iyer');
      expect(share.message, 'https://icr.org.in/mentorship/mentors/m1');
      expect(
        share.tagged(ShareChannel.native).toString(),
        'https://icr.org.in/mentorship/mentors/m1?utm_source=share_via&utm_medium=native&utm_content=mentor',
      );
    });

    test('an offering: "<offering> by <mentor>" above the mentor\'s page', () {
      final share = MentorshipShare.offering(offering: 'Career Reset', mentor: 'Anand Iyer', mentorPage: mentorPage);
      expect(share.title, 'Career Reset by Anand Iyer');
      expect(share.message, 'Career Reset by Anand Iyer\nhttps://icr.org.in/mentorship/mentors/m1');
      expect(
        share.tagged(ShareChannel.copyLink).toString(),
        'https://icr.org.in/mentorship/mentors/m1?utm_source=share_via&utm_medium=copy_link&utm_content=mentor',
      );
    });

    test('a group session: "<session> by <host>" above the session\'s own page', () {
      final share = MentorshipShare.groupSession(id: 'g-clinic', title: 'An open clinic', host: 'Anand Iyer');
      expect(share.page.toString(), 'https://icr.org.in/mentorship/groups/g-clinic');
      expect(share.title, 'An open clinic by Anand Iyer');
      expect(share.message, 'An open clinic by Anand Iyer\nhttps://icr.org.in/mentorship/groups/g-clinic');
      expect(
        share.tagged(ShareChannel.native).toString(),
        'https://icr.org.in/mentorship/groups/g-clinic?utm_source=share_via&utm_medium=native&utm_content=group_session',
      );
      // No host's name to give: the session's title alone.
      expect(MentorshipShare.groupSession(id: 'g-clinic', title: 'An open clinic', host: ' ').title, 'An open clinic');
    });
  });

  group('the Share sheet', () {
    final share = MentorshipShare.offering(offering: 'Career Reset', mentor: 'Anand Iyer', mentorPage: mentorPage);
    late List<String> sent;

    /// A page whose button opens the sheet for [share], its two ways out recorded in [sent].
    Future<void> pumpSheet(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      sent = [];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showMentorshipShareSheet(
                    context,
                    share,
                    sendInMessage: (context, text) async => sent.add('message:$text'),
                    shareVia: (context, title, link) async => sent.add('via:$title:$link'),
                  ),
                  child: const Text('Share'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
    }

    /// What the clipboard is given; [refuse] makes it fail.
    List<String> clipboard(WidgetTester tester, {bool refuse = false}) {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method != 'Clipboard.setData') return null;
        if (refuse) throw PlatformException(code: 'unavailable');
        copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      return copied;
    }

    Future<void> choose(WidgetTester tester, String way) async {
      await tester.tap(find.byKey(ValueKey('mentorship-share:$way')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('mentorship-share-sheet')), findsNothing, reason: 'the sheet closes first');
    }

    testWidgets('three ways, as a group\'s Share draws them', (tester) async {
      await pumpSheet(tester);
      expect(find.byKey(const ValueKey('mentorship-share-sheet')), findsOneWidget);
      expect(find.text('Send in a private message'), findsOneWidget);
      expect(find.text('Share via…'), findsOneWidget);
      expect(find.text('Copy link'), findsOneWidget);
    });

    testWidgets('"Send in a private message" hands over the words and the untagged link', (tester) async {
      await pumpSheet(tester);
      await choose(tester, 'message');
      expect(sent, ['message:Career Reset by Anand Iyer\nhttps://icr.org.in/mentorship/mentors/m1']);
    });

    testWidgets('"Share via…" hands the phone\'s share sheet the name and the address tagged native', (tester) async {
      await pumpSheet(tester);
      await choose(tester, 'via');
      expect(sent, [
        'via:Career Reset by Anand Iyer:'
            'https://icr.org.in/mentorship/mentors/m1?utm_source=share_via&utm_medium=native&utm_content=mentor',
      ]);
    });

    testWidgets('"Copy link" puts the address tagged copy_link on the clipboard and says so', (tester) async {
      final copied = clipboard(tester);
      await pumpSheet(tester);
      await choose(tester, 'copy');
      expect(copied, [
        'https://icr.org.in/mentorship/mentors/m1?utm_source=share_via&utm_medium=copy_link&utm_content=mentor',
      ]);
      expect(find.text('Link copied.'), findsOneWidget);
      expect(sent, isEmpty);
    });

    testWidgets('a clipboard that refuses is said so', (tester) async {
      clipboard(tester, refuse: true);
      await pumpSheet(tester);
      await choose(tester, 'copy');
      expect(find.text('The link could not be copied.'), findsOneWidget);
      expect(find.text('Link copied.'), findsNothing);
    });
  });

  group('"Send in a private message" (sendInPrivateMessage)', () {
    const words = 'Career Reset by Anand Iyer\nhttps://icr.org.in/mentorship/mentors/m1';
    late FakeMessagingRepository repo;

    /// The app's providers over a page; answers the page's context.
    Future<BuildContext> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      repo = FakeMessagingRepository(
        rows: [convo('conv-started', last: msg('c1', 'conv-started', sarah, 'Hello Bharat', ago: 30))],
        threads: {
          'conv-started': [msg('c1', 'conv-started', sarah, 'Hello Bharat', ago: 30)],
        },
        contexts: {'conv-started': const ConversationContext(kind: ConversationKind.direct, person: sarah)},
      )..recipientsAnswer = const Recipients(people: [RecipientPerson(person: sarah)]);
      final counts = UnreadCounts(_NoUnread(), interval: const Duration(hours: 1));
      addTearDown(counts.dispose);
      late BuildContext context;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<UnreadCounts>.value(value: counts),
            Provider<NotificationRouter>.value(value: NotificationRouter()),
            Provider<MessagingRepository>.value(value: repo),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Builder(
              builder: (c) {
                context = c;
                return const Scaffold(body: Center(child: Text('the mentor\'s page')));
              },
            ),
          ),
        ),
      );
      return context;
    }

    Future<void> pickSarah(WidgetTester tester) async {
      expect(find.text('Who Would You Like to Message?'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('recipient-search')), 'sa');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('person-sarah')));
      await tester.pumpAndSettle();
    }

    String inTheBox(WidgetTester tester) =>
        tester.widget<TextField>(find.byKey(const ValueKey('composer'))).controller!.text;

    testWidgets('anyone on ICR; their thread opens with the words waiting in its box, unsent', (tester) async {
      final context = await pump(tester);
      var opened = false;
      unawaited(sendInPrivateMessage(context, words).then((v) => opened = v));
      await tester.pumpAndSettle();
      await pickSarah(tester);
      expect(repo.calls, contains('startWithPerson sarah message=null'));
      final thread = tester.widget<ConversationScreen>(find.byType(ConversationScreen));
      expect(thread.conversationId, 'conv-started');
      expect(inTheBox(tester), words);
      expect(repo.sent, isEmpty, reason: 'the member sends it');

      Navigator.of(tester.element(find.byType(ConversationScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.text('the mentor\'s page'), findsOneWidget);
      expect(opened, isTrue);
    });

    testWidgets('words already waiting in that thread are kept, the share on a line under them', (tester) async {
      DraftStore.save('conv-started', 'Hi Sarah, have a look');
      final context = await pump(tester);
      unawaited(sendInPrivateMessage(context, words));
      await tester.pumpAndSettle();
      await pickSarah(tester);
      expect(inTheBox(tester), 'Hi Sarah, have a look\n$words');
    });

    testWidgets('closing the New message sheet opens nothing', (tester) async {
      final context = await pump(tester);
      bool? opened;
      unawaited(sendInPrivateMessage(context, words).then((v) => opened = v));
      await tester.pumpAndSettle();
      expect(find.text('Who Would You Like to Message?'), findsOneWidget);
      await tester.tapAt(const Offset(195, 20));
      await tester.pumpAndSettle();
      expect(find.text('Who Would You Like to Message?'), findsNothing);
      expect(find.byType(ConversationScreen), findsNothing);
      expect(opened, isFalse);
      expect(DraftStore.has('conv-started'), isFalse);
    });
  });
}

class _NoUnread implements UnreadSource {
  @override
  Future<int> notifications() async => 0;
  @override
  Future<int> messages() async => 0;
}
