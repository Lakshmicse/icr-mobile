import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/members/member_extras_repository.dart';
import 'package:icr_mobile/features/account/members/member_offerings_card.dart';
import 'package:icr_mobile/features/account/members/member_profile_screen.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/network/connections/api_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';

/// The member page's side cards (COMM-20): a mentor's offerings and More Profiles for You; and what the network's
/// and the side cards' API calls send and read.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  group('the API', () {
    test(
      'a mentor’s offerings: live services without the retired and hidden kinds, programmes, group sessions',
      () async {
        final h = AccountHarness(
          routes: {
            'GET /mentor-services/mentors/mp-1': (_) => {
              'live': true,
              'services': [
                {'type': 'RESOURCE', 'title': 'Checklist pack', 'pricePaisa': 9900},
                {'type': 'ONE_ON_ONE', 'title': 'Career conversation', 'pricePaisa': 0},
                {'type': 'QUERY', 'title': 'Ask me anything', 'pricePaisa': 50000},
                {'type': 'GROUP_SESSION', 'title': 'A seat', 'pricePaisa': 0},
                {'type': 'ONE_ON_ONE', 'title': 'Hidden one', 'pricePaisa': 0, 'hidden': true},
              ],
            },
            'GET /mentor-plans/by-mentor/mp-1': (_) => [
              {'kind': 'CURRICULUM', 'title': 'Becoming a facility manager', 'pricePaisa': 150000},
              {'kind': 'SUBSCRIPTION', 'title': 'Monthly calls', 'pricePaisa': 99900},
            ],
            'GET /mentorship/group-sessions': (_) => {
              'data': [
                {'title': 'Energy audits clinic', 'pricePaisa': 0},
              ],
            },
          },
        );
        final o = await ApiMemberExtrasRepository(api: h.client).offerings('mp-1', 'u-asha');
        expect(
          [for (final r in o.rows) '${r.kind.label}|${r.title}|${r.pricePaisa}'],
          [
            '1:1 Session|Career conversation|0',
            '1:1 Session|Becoming a facility manager|150000',
            'Group Session|Energy audits clinic|0',
            'Resources|Checklist pack|9900',
          ],
        );
        expect(h.api.last('GET /mentorship/group-sessions').query, {'hostId': 'u-asha', 'limit': 12, 'sortDir': 'asc'});
      },
    );

    test('a storefront that is not live lists no services, and a part that fails is left out', () async {
      final h = AccountHarness(
        routes: {
          'GET /mentor-services/mentors/mp-1': (_) => {
            'live': false,
            'services': [
              {'type': 'ONE_ON_ONE', 'title': 'Career conversation', 'pricePaisa': 0},
            ],
          },
          'GET /mentor-plans/by-mentor/mp-1': (_) => ApiReply.refusal(500, 'Down'),
        },
      );
      final o = await ApiMemberExtrasRepository(api: h.client).offerings('mp-1', 'u-asha');
      expect(o.rows, isEmpty);
    });

    test('suggestions ask for five and read the rows', () async {
      final h = AccountHarness(
        routes: {
          'GET /members/me/suggestions': (_) => [
            {'id': 'u-s1', 'firstName': 'Sana', 'lastName': 'Kapoor', 'company': 'CBRE', 'reason': 'Popular on ICR'},
            {'firstName': 'No id'},
          ],
        },
      );
      final people = await ApiMemberExtrasRepository(api: h.client).suggestions();
      expect(people.map((p) => p.fullName), ['Sana Kapoor']);
      expect(h.api.last('GET /members/me/suggestions').query, {'limit': 5});
    });

    test('the network: a hidden profile is no relation; a note is trimmed and sent only when there is one', () async {
      final h = AccountHarness(
        routes: {
          'GET /network/relation/u-gone': (_) => ApiReply.refusal(404, 'Not found'),
          'GET /network/relation/u-1': (_) => {'state': 'CONNECTED', 'degree': 1, 'connections': 3},
          'POST /network/invitations': (_) => {'outcome': 'SENT'},
          'DELETE /network/invitations/inv-1': (_) => {'reinviteInDays': 21},
          'GET /network/members/u-1/connections': (_) => {
            'data': [],
            'meta': {'total': 0},
          },
        },
      );
      final repo = ApiConnectionsRepository(api: h.client);
      expect(await repo.relation('u-gone'), isNull);
      expect((await repo.relation('u-1'))?.state, LinkState.connected);

      await repo.invite('u-2', note: '   ');
      expect(h.api.last('POST /network/invitations').json, {'userId': 'u-2'});
      await repo.invite('u-2', note: '  We met at the chapter meet. ');
      expect(h.api.last('POST /network/invitations').json, {'userId': 'u-2', 'note': 'We met at the chapter meet.'});

      expect(await repo.withdraw('inv-1'), 21);
      await repo.memberConnections('u-1');
      expect(h.api.last('GET /network/members/u-1/connections').query, {'page': 1, 'limit': 20, 'sort': 'recent'});
    });
  });

  test('prices read in rupees with India’s grouping', () {
    expect(offeringPrice(150000), '₹1,500');
    expect(offeringPrice(12500000), '₹1,25,000');
    expect(offeringPrice(9950), '₹99.50');
  });

  group('Mentor Offerings', () {
    testWidgets('how many, three rows with their kind and price, and every row opening the mentor', (tester) async {
      final opened = <String>[];
      usePhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: MemberOfferingsCard(
              offerings: const MemberOfferings([
                ...DemoMemberExtrasRepository.demoOfferings,
                MemberOffering(kind: OfferingKind.resource, title: 'Checklist pack', pricePaisa: 9900),
              ]),
              onOpenMentor: () => opened.add('mentor'),
            ),
          ),
        ),
      );
      expect(find.text('Mentor Offerings'), findsOneWidget);
      expect(find.text('4 Available'), findsOneWidget);
      expect(find.text('1:1 Session'), findsNWidgets(2));
      expect(find.text('Group Session'), findsOneWidget);
      expect(find.text('Career conversation'), findsOneWidget);
      expect(find.text('Free'), findsNWidgets(2));
      expect(find.text('₹1,500'), findsOneWidget);
      expect(find.text('Checklist pack'), findsNothing, reason: 'three rows; the rest on the mentor’s page');
      await tester.tap(find.byKey(const Key('member.offering.1')));
      await tester.tap(find.byKey(const Key('member.offerings.open')));
      expect(opened, ['mentor', 'mentor']);
    });
  });

  group('on the page', () {
    MemberProfile member({String? mentorProfileId = 'mp-1', bool signedIn = true, bool owner = false}) => MemberProfile(
      id: 'm-asha',
      firstName: 'Asha',
      lastName: 'Verma',
      mentorProfileId: mentorProfileId,
      chapters: const [MemberGroup(slug: 'bengaluru', name: 'Bengaluru Chapter')],
      follow: const FollowState(followers: 41, following: 12, viewerFollows: false),
      threads: 2,
      signedIn: signedIn,
      isOwner: owner,
    );

    Future<List<String>> pump(WidgetTester tester, MemberProfile m, DemoMemberExtrasRepository extras) async {
      final log = <String>[];
      final repo = DemoAccountRepository()
        ..members = {m.id: m}
        ..posts = {m.id: const []};
      usePhone(tester, height: 4000);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: MemberProfileScreen(
            key: UniqueKey(),
            userId: m.id,
            repository: repo,
            extras: extras,
            readerId: 'u-reader',
            onOpenMentor: (id) => log.add('mentor:$id'),
            onOpenMember: (id) => log.add('member:$id'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return log;
    }

    double top(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy;

    testWidgets('a mentor’s offerings after Chapters & Councils, opening the mentor’s page', (tester) async {
      final extras = DemoMemberExtrasRepository();
      final log = await pump(tester, member(), extras);
      expect(extras.calls, contains('offerings:mp-1'));
      expect(find.text('3 Available'), findsOneWidget);
      expect(top(tester, 'Chapters & Councils'), lessThan(top(tester, 'Mentor Offerings')));
      await tester.tap(find.byKey(const Key('member.offering.0')));
      expect(log, ['mentor:mp-1']);
    });

    testWidgets('no card for a member who does not mentor, or with nothing live', (tester) async {
      final none = DemoMemberExtrasRepository();
      await pump(tester, member(mentorProfileId: null), none);
      expect(none.calls.where((c) => c.startsWith('offerings')), isEmpty);
      expect(find.text('Mentor Offerings'), findsNothing);

      await pump(tester, member(), DemoMemberExtrasRepository(offerings: const []));
      expect(find.text('Mentor Offerings'), findsNothing);
      await pump(tester, member(), DemoMemberExtrasRepository()..failOfferings = true);
      expect(find.text('Mentor Offerings'), findsNothing);
    });

    testWidgets('More Profiles for You, last: five, never the member nor the reader; Follow turns to Following', (
      tester,
    ) async {
      final extras = DemoMemberExtrasRepository(
        suggestions: const [
          MemberSuggestion(id: 'm-asha', firstName: 'Asha', lastName: 'Verma'),
          MemberSuggestion(id: 'u-reader', firstName: 'The', lastName: 'Reader'),
          ...DemoMemberExtrasRepository.demoSuggestions,
        ],
      );
      final log = await pump(tester, member(), extras);
      final card = find.byKey(const Key('member.moreProfiles'));
      expect(card, findsOneWidget);
      expect(find.text('More Profiles for You'), findsOneWidget);
      expect(top(tester, 'Community Activity'), lessThan(top(tester, 'More Profiles for You')));
      expect(find.byKey(const Key('more.m-asha')), findsNothing);
      expect(find.byKey(const Key('more.u-reader')), findsNothing);
      expect(
        find.descendant(
          of: card,
          matching: find.byWidgetPredicate((w) {
            final k = w.key;
            return k is ValueKey<String> && RegExp(r'^more\.u-s\d$').hasMatch(k.value);
          }),
        ),
        findsNWidgets(5),
      );
      expect(find.descendant(of: find.byKey(const Key('more.u-s1')), matching: find.text('CBRE')), findsOneWidget);

      await tester.tap(find.byKey(const Key('more.follow.u-s1')));
      await tester.pumpAndSettle();
      expect(extras.calls, contains('follow:u-s1'));
      expect(
        find.descendant(of: find.byKey(const Key('more.follow.u-s1')), matching: find.text('Following')),
        findsOne,
      );

      await tester.tap(find.text('Dev Menon'));
      expect(log, ['member:u-s2']);
    });

    testWidgets('no card signed out, or when the read fails', (tester) async {
      final signedOut = DemoMemberExtrasRepository();
      await pump(tester, member(signedIn: false), signedOut);
      expect(signedOut.calls.where((c) => c.startsWith('suggestions')), isEmpty);
      expect(find.byKey(const Key('member.moreProfiles')), findsNothing);

      await pump(tester, member(), DemoMemberExtrasRepository()..failSuggestions = true);
      expect(find.byKey(const Key('member.moreProfiles')), findsNothing);
    });

    testWidgets('one’s own page has it too, as on the website', (tester) async {
      await pump(tester, member(owner: true), DemoMemberExtrasRepository());
      expect(find.byKey(const Key('member.moreProfiles')), findsOneWidget);
    });
  });
}
