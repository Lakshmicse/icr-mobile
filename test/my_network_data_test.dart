import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/forum/follow_events.dart';
import 'package:icr_mobile/features/network/connections/api_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/network_events.dart';

import 'helpers/account_harness.dart';

/// A recorded API answer (`test/fixtures/network/<name>.json`, copied from the research's local-API captures with
/// their names redacted): its body.
Object? fixture(String name) =>
    (jsonDecode(File('test/fixtures/network/$name.json').readAsStringSync()) as Map<String, dynamic>)['body'];

MnSuggestionPage suggestionsFixture(String name, {int page = 1}) =>
    MnSuggestionPage.fromJson(fixture(name), page: page);

/// My Network's data (NETWORK.md "Seams"): the models read from the API's own answers, the API repository's
/// requests, and the events the repositories tell.
void main() {
  group('the models, from the API’s answers', () {
    test('the summary: every figure, and the rows an older API leaves out', () {
      final s = MnNetworkSummary.fromJson(fixture('summary-vendor'));
      expect(
        [s.connections, s.invitationsReceived, s.invitationsSent, s.following, s.followers, s.invitationsLeft],
        [2, 2, 2, 0, 2, 100],
      );
      expect([s.groups, s.chapters, s.councils, s.events], [1, 2, 8, 2]);

      final older = MnNetworkSummary.fromJson({'connections': 3, 'invitationsReceived': '4', 'followers': -2});
      expect([older.connections, older.invitationsReceived, older.followers], [3, 4, 0]);
      expect([older.groups, older.chapters, older.councils, older.events], everyElement(isNull));

      final nothing = MnNetworkSummary.fromJson('not a map');
      expect(nothing.invitationsReceived, 0);
      expect(nothing.copyWith(invitationsReceived: -1).invitationsReceived, 0, reason: 'never below zero');
      expect(s.copyWith(connections: 3).groups, 1, reason: 'a change keeps the rows');
    });

    test('a suggestions page: 24 people, their reasons, lines and why', () {
      final page = suggestionsFixture('suggestions-p1-vendor');
      expect(page.people, hasLength(24));
      expect(page.isLast, isFalse);

      final first = page.people.first;
      expect(first.person.fullName, 'Farah Founder');
      expect(first.reason.signal, MnSignal.company);
      expect(first.reason.name, 'E2E Test Vendor Co');
      expect(first.reason.cohort, const MnSuggestionCohort.place(MnSignal.company, 'E2E Test Vendor Co'));
      expect(first.line, isNull, reason: 'no headline, and the company is the place the reason names');
      expect(first.why.kind, MnWhyKind.place);
      expect(first.why.text, 'E2E Test Vendor Co');
      expect(first.whyWords, 'Also at E2E Test Vendor Co', reason: 'a row with no logo beside its line words it');

      final mutual = page.people.firstWhere((p) => p.reason.signal == MnSignal.mutual);
      expect(mutual.reason.count, 1);
      expect(mutual.mutuals, hasLength(1));
      expect(mutual.reason.cohort, const MnSuggestionCohort.mutual());
      expect(mutual.why.kind, MnWhyKind.mutual);
      expect(mutual.why.text, '${mutual.mutuals.first.fullName} is a mutual connection');
      expect(mutual.why.face?.id, mutual.mutuals.first.id);
      expect(mutual.whyWords, mutual.why.text);

      final chapter = page.people.firstWhere((p) => p.reason.signal == MnSignal.group && p.why.kind == MnWhyKind.place);
      expect(chapter.why.text, chapter.reason.name);
      expect(chapter.whyWords, 'Also in ${chapter.reason.name}');

      final executive = page.people.firstWhere((p) => p.person.headline == 'Facility Executive');
      expect(executive.line, 'Facility Executive');
    });

    test('the last page is short, a page past the end empty, page 50 the last there is', () {
      final last = suggestionsFixture('suggestions-last-vendor', page: 14);
      expect(last.people, hasLength(21));
      expect(last.isLast, isTrue);
      expect(suggestionsFixture('suggestions-past-end-vendor', page: 15).isLast, isTrue);
      expect(suggestionsFixture('suggestions-p2-vendor', page: 2).isLast, isFalse);
      final full50 = MnSuggestionPage.fromJson(fixture('suggestions-p2-vendor'), page: 50);
      expect(full50.isLast, isTrue);
      expect(MnSuggestionPage.fromJson({'data': []}).isLast, isTrue, reason: 'anything but an array is an empty page');
      expect(MnSuggestionPage.empty.isLast, isTrue);
    });

    test('a row that cannot be read is left out but still counts towards a full page', () {
      final rows = [...(fixture('suggestions-p2-vendor')! as List).take(23), 'garbage'];
      final page = MnSuggestionPage.fromJson(rows, page: 2);
      expect(page.people, hasLength(23));
      expect(page.sent, 24);
      expect(page.isLast, isFalse);
    });

    test('the reason in words, as the website’s SuggestionReason', () {
      MnSuggestionReason r(String signal, {Object? name, Object? count}) =>
          MnSuggestionReason.fromJson({'signal': signal, 'name': name, 'count': count});
      expect(r('MUTUAL', count: 1).line, '1 mutual connection');
      expect(r('MUTUAL', count: 3).line, '3 mutual connections');
      expect(r('MUTUAL').line, isNull);
      expect(r('COMPANY', name: ' Acme ').line, 'Also at Acme');
      expect(r('COMPANY').line, 'From a company you know');
      expect(r('SCHOOL', name: 'Anna University').line, 'Also studied at Anna University');
      expect(r('SCHOOL').line, 'Studied where you did');
      expect(r('GROUP', name: 'ICR Chennai Chapter').line, 'Also in ICR Chennai Chapter');
      expect(r('GROUP').line, 'In a group you belong to');
      expect(r('FOLLOWS_YOU').line, 'Follows you');
      expect(r('YOU_FOLLOW').line, 'You follow them');
      expect(r('ACTIVE').line, 'Active in the Community');
      expect(r('MEMBER').line, isNull);
      expect(r('SOMETHING_NEW').signal, MnSignal.member, reason: 'a signal from a newer API reads as a member');
      expect(MnSuggestionReason.fromJson(null).signal, MnSignal.member);
      expect(r('COMPANY').cohort, isNull, reason: 'an unnamed place makes no section');
      expect(r('FOLLOWS_YOU').cohort, isNull);
    });

    test('a cohort’s key is the website’s; a name matches whatever its capitals', () {
      const company = MnSuggestionCohort.place(MnSignal.company, 'E2E Test Vendor Co');
      expect(company.key, 'place:COMPANY:e2e test vendor co');
      expect(const MnSuggestionCohort.mutual().key, 'mutual');
      expect(company, const MnSuggestionCohort.place(MnSignal.company, 'e2e TEST vendor co'));
      expect(company == const MnSuggestionCohort.place(MnSignal.group, 'E2E Test Vendor Co'), isFalse);
    });

    test('a found person carries where the reader stands to them', () {
      final page = PeoplePage.fromJson(fixture('people-search-pooja-vendor'), MnPersonResult.fromJson);
      expect(page.rows, hasLength(2));
      final pooja = page.rows.first;
      expect(pooja.person.firstName, 'Pooja');
      expect(pooja.relation.state, LinkState.none);
      expect(pooja.relation.degree, 2);
      expect(pooja.relation.mutualCount, 1);
      expect(pooja.relation.mutuals, hasLength(1));
      expect(page.rows.last.relation.degree, isNull, reason: 'beyond the third degree');

      final next = PeoplePage.fromJson(fixture('people-search-p2-vendor'), MnPersonResult.fromJson);
      expect([next.page, next.total, next.hasNext], [2, 82, isTrue]);
    });

    test('the reader’s lists: connections with when, following outside connections, followers, invitations', () {
      final connections = PeoplePage.fromJson(fixture('connections-vendor'), ConnectionPerson.fromJson);
      expect(connections.total, 2);
      expect(connections.rows.every((c) => c.connectedAt != null), isTrue);
      expect(connections.rows.first.connectedAt!.isAfter(connections.rows.last.connectedAt!), isTrue);

      final following = PeoplePage.fromJson(fixture('following-outside-professional'), FollowListPerson.fromJson);
      expect(following.rows, hasLength(4));
      expect(following.rows.every((p) => p.viewerFollows), isTrue);
      expect(PeoplePage.fromJson(fixture('following-outside-vendor'), FollowListPerson.fromJson).rows, isEmpty);

      final followers = PeoplePage.fromJson(fixture('followers-vendor'), FollowListPerson.fromJson);
      expect(followers.total, 2);

      final invitations = PeoplePage.fromJson(fixture('invitations-received-vendor'), ConnectionInvitation.fromJson);
      expect(invitations.rows.map((i) => i.person.firstName), ['Hema', 'Rahul']);
    });

    test('the connection sorts and their words', () {
      expect(MnConnectionSort.values.map((s) => s.api), ['recent', 'name', 'lastName']);
      expect(MnConnectionSort.values.map((s) => s.label), ['Recently added', 'First name', 'Last name']);
    });
  });

  group('the API repository', () {
    late List<NetworkChange> events;
    late List<FollowChange> follows;

    setUp(() {
      events = [];
      follows = [];
      final a = NetworkEvents.stream.listen(events.add);
      final b = FollowEvents.stream.listen(follows.add);
      addTearDown(a.cancel);
      addTearDown(b.cancel);
    });

    test('the summary, suggestions and cohorts ask what the website asks', () async {
      final h = AccountHarness(
        routes: {
          'GET /network/summary': (_) => fixture('summary-vendor'),
          'GET /network/suggestions': (_) => fixture('suggestions-p2-vendor'),
          'GET /network/suggestions/cohort': (_) => fixture('cohort-company-vendor'),
        },
      );
      final repo = ApiConnectionsRepository(api: h.client);

      expect((await repo.summary()).councils, 8);

      final page = await repo.suggestions(page: 2);
      expect(h.api.last('GET /network/suggestions').query, {'limit': 24, 'page': 2});
      expect([page.page, page.people.length, page.isLast], [2, 24, false]);

      final cohort = await repo.suggestionCohort(
        const MnSuggestionCohort.place(MnSignal.company, 'E2E Test Vendor Co'),
      );
      expect(h.api.last('GET /network/suggestions/cohort').query, {
        'signal': 'COMPANY',
        'name': 'E2E Test Vendor Co',
        'limit': 24,
        'page': 1,
      });
      expect(cohort.isLast, isTrue, reason: 'four people, shorter than a page');

      await repo.suggestionCohort(const MnSuggestionCohort.mutual(), page: 2);
      expect(h.api.last('GET /network/suggestions/cohort').query, {'signal': 'MUTUAL', 'limit': 24, 'page': 2});
    });

    test('an API from before the cohort route answers 404, as an ApiError the controller reads', () async {
      final h = AccountHarness();
      final repo = ApiConnectionsRepository(api: h.client);
      await expectLater(
        repo.suggestionCohort(const MnSuggestionCohort.mutual()),
        throwsA(isA<Object>().having((e) => (e as dynamic).statusCode, 'statusCode', 404)),
      );
    });

    test('dismiss posts and tells NetworkEvents; a refusal tells nothing', () async {
      final h = AccountHarness(
        routes: {
          'POST /network/suggestions/u-1/dismiss': (_) => {'dismissed': true},
          'POST /network/suggestions/u-gone/dismiss': (_) => ApiReply.refusal(404, 'Member not found'),
        },
      );
      final repo = ApiConnectionsRepository(api: h.client);
      await repo.dismissSuggestion('u-1');
      expect(h.api.count('POST /network/suggestions/u-1/dismiss'), 1);
      expect(events.single.kind, NetworkChangeKind.dismissed);
      expect(events.single.userId, 'u-1');

      await expectLater(repo.dismissSuggestion('u-gone'), throwsA(anything));
      expect(events, hasLength(1));
    });

    test('Search people: nothing under two characters, the words cut to 80, ten a page', () async {
      final h = AccountHarness(routes: {'GET /network/people': (_) => fixture('people-search-pooja-vendor')});
      final repo = ApiConnectionsRepository(api: h.client);

      final none = await repo.searchPeople('  a  ');
      expect(none.rows, isEmpty);
      expect(h.api.calls, isEmpty, reason: 'no request for one character');

      final found = await repo.searchPeople(' pooja ', page: 2);
      expect(h.api.last('GET /network/people').query, {'search': 'pooja', 'page': 2, 'limit': 10});
      expect(found.rows.first.relation.degree, 2);

      await repo.searchPeople('x' * 100);
      expect((h.api.last('GET /network/people').query['search'] as String).length, 80);
    });

    test('the reader’s connections, following outside connections and followers', () async {
      final h = AccountHarness(
        routes: {
          'GET /network/connections': (_) => fixture('connections-vendor'),
          'GET /members/me/following': (_) => fixture('following-outside-professional'),
          'GET /members/me-1/followers': (_) => fixture('followers-vendor'),
        },
      );
      final repo = ApiConnectionsRepository(api: h.client);

      final connections = await repo.myConnections(search: '  bh ', sort: MnConnectionSort.lastName, page: 2);
      expect(h.api.last('GET /network/connections').query, {
        'page': 2,
        'limit': 20,
        'sort': 'lastName',
        'search': 'bh',
      });
      expect(connections.rows.first.connectedAt, isNotNull);
      await repo.myConnections(search: '   ');
      expect(h.api.last('GET /network/connections').query, {'page': 1, 'limit': 20, 'sort': 'recent'});

      final following = await repo.myFollowing();
      expect(h.api.last('GET /members/me/following').query, {'page': 1, 'limit': 20, 'outside': 'connections'});
      expect(following.total, 4);
      await repo.myFollowing(outsideConnections: false, page: 3);
      expect(h.api.last('GET /members/me/following').query, {'page': 3, 'limit': 20});

      final followers = await repo.myFollowers('me-1');
      expect(followers.rows, hasLength(2));
      expect(h.api.last('GET /members/me-1/followers').query, {'page': 1, 'limit': 20});
    });

    test('every write tells NetworkEvents once the API said yes, naming the member by the invitation', () async {
      final h = AccountHarness(
        routes: {
          'GET /network/invitations': (_) => fixture('invitations-received-vendor'),
          'POST /network/invitations': (call) => call.json['userId'] == 'u-asks'
              ? {
                  'outcome': 'CONNECTED',
                  'relation': {'state': 'CONNECTED', 'degree': 1},
                }
              : {
                  'outcome': 'SENT',
                  'relation': {'state': 'INVITED_BY_ME', 'degree': 2, 'invitationId': 'inv-mine'},
                },
          'DELETE /network/invitations/inv-mine': (_) => {'withdrawn': true, 'reinviteInDays': 21},
          'DELETE /network/connections/u-old': (_) => {'removed': true},
        },
      );
      final received = PeoplePage.fromJson(fixture('invitations-received-vendor'), ConnectionInvitation.fromJson);
      final hema = received.rows.first;
      final rahul = received.rows.last;
      h.api.routes['POST /network/invitations/${hema.id}/accept'] = (_) => {'state': 'CONNECTED', 'degree': 1};
      h.api.routes['POST /network/invitations/${rahul.id}/ignore'] = (_) => {'ignored': true};
      final repo = ApiConnectionsRepository(api: h.client);

      await repo.invitations(InvitationDirection.received);
      await repo.accept(hema.id);
      expect(events.last.kind, NetworkChangeKind.accepted);
      expect(events.last.userId, hema.person.id, reason: 'the invitations list said whose it was');
      expect(events.last.invitationId, hema.id);
      expect(follows.last, (memberId: hema.person.id, follows: true), reason: 'accepting makes each follow the other');

      await repo.ignore(rahul.id);
      expect((events.last.kind, events.last.userId), (NetworkChangeKind.ignored, rahul.person.id));

      await repo.invite('u-new');
      expect(
        (events.last.kind, events.last.userId, events.last.invitationId),
        (NetworkChangeKind.invited, 'u-new', 'inv-mine'),
      );
      expect(NetworkEvents.userOf('inv-mine'), 'u-new');

      await repo.withdraw('inv-mine');
      expect((events.last.kind, events.last.userId), (NetworkChangeKind.withdrawn, 'u-new'));

      await repo.invite('u-asks');
      expect((events.last.kind, events.last.userId), (NetworkChangeKind.accepted, 'u-asks'));
      expect(events.last.invitationId, isNull, reason: 'their invitation’s id is not in the answer');

      await repo.removeConnection('u-old');
      expect((events.last.kind, events.last.userId), (NetworkChangeKind.removed, 'u-old'));
      expect(follows.last, (memberId: 'u-old', follows: false));
      expect(events, hasLength(6));
    });

    test('a refusal is the API’s sentence and code, and tells nothing', () async {
      final h = AccountHarness(
        routes: {
          'POST /network/invitations': (_) => ApiReply.refusal(
            409,
            'You withdrew an invitation to this member. You can invite them again in 12 days.',
            code: 'NETWORK.COOLDOWN',
          ),
        },
      );
      final repo = ApiConnectionsRepository(api: h.client);
      await expectLater(
        repo.invite('u-1'),
        throwsA(
          isA<Object>()
              .having((e) => (e as dynamic).code, 'code', 'NETWORK.COOLDOWN')
              .having((e) => (e as dynamic).message, 'message', contains('12 days')),
        ),
      );
      expect(events, isEmpty);
    });
  });

  group('the demo', () {
    test('the first page cuts into the sample’s two sections and twelve others; nothing but fiction', () async {
      final demo = DemoConnectionsRepository(now: DateTime.utc(2026, 12, 15));
      final page = await demo.suggestions();
      expect(page.people, hasLength(24));
      final company = page.people.where((p) => p.reason.cohort == DemoConnectionsRepository.companyCohort);
      final chapter = page.people.where((p) => p.reason.cohort == DemoConnectionsRepository.chapterCohort);
      expect([company.length, chapter.length], [5, 7]);
      expect(demo.calls, ['suggestions:1']);

      final cohort1 = await demo.suggestionCohort(DemoConnectionsRepository.companyCohort);
      final cohort2 = await demo.suggestionCohort(DemoConnectionsRepository.companyCohort, page: 2);
      expect([cohort1.isLast, cohort2.isLast], [false, true]);
      expect(cohort1.people.map((p) => p.id), containsAll(['u-sg-1', 'u-sg-4']), reason: 'two of the chapter’s too');

      final summary = await demo.summary();
      expect([summary.connections, summary.invitationsReceived, summary.invitationsSent], [24, 3, 2]);
      expect([summary.groups, summary.chapters, summary.councils, summary.events], [3, 2, 4, 2]);
    });

    test('an invitation leaves the ranking and tells NetworkEvents; a dismissal too', () async {
      final events = <NetworkChange>[];
      final sub = NetworkEvents.stream.listen(events.add);
      addTearDown(sub.cancel);
      final demo = DemoConnectionsRepository(now: DateTime.utc(2026, 12, 15));

      final result = await demo.invite('u-sg-0');
      expect(result.outcome, InviteOutcome.sent);
      expect(result.relation?.state, LinkState.invitedByMe);
      expect(result.relation?.invitationId, 'inv-new-u-sg-0');
      expect((events.last.kind, events.last.invitationId), (NetworkChangeKind.invited, 'inv-new-u-sg-0'));
      expect((await demo.suggestions()).people.map((p) => p.id), isNot(contains('u-sg-0')));
      expect((await demo.invitations(InvitationDirection.sent)).rows.first.person.id, 'u-sg-0');

      await demo.dismissSuggestion('u-sg-1');
      expect(events.last.kind, NetworkChangeKind.dismissed);
      expect((await demo.suggestions()).people.map((p) => p.id), isNot(contains('u-sg-1')));

      await demo.accept('inv-r1');
      expect((events.last.kind, events.last.userId), (NetworkChangeKind.accepted, 'u-meera'));
      expect((await demo.myConnections()).rows.first.id, 'u-meera', reason: 'newest first');
    });

    test('the lists sort, search and page as the API', () async {
      final demo = DemoConnectionsRepository(now: DateTime.utc(2026, 12, 15));
      final recent = await demo.myConnections();
      expect(recent.rows.first.fullName, 'Priya Menon');
      expect([recent.total, recent.rows.length, recent.hasNext], [24, 20, true]);
      final byLast = await demo.myConnections(sort: MnConnectionSort.lastName);
      final lasts = byLast.rows.map((r) => r.lastName.toLowerCase()).toList();
      expect(lasts, [...lasts]..sort());
      expect((await demo.myConnections(search: 'priya')).rows.single.id, 'u-priya');

      expect((await demo.searchPeople('a')).rows, isEmpty);
      expect(demo.calls.where((c) => c.startsWith('people:')), isEmpty);
      final found = await demo.searchPeople('Facility Partners');
      expect(found.rows, isNotEmpty);
      expect(found.rows.first.relation.degree, lessThanOrEqualTo(found.rows.last.relation.degree ?? 9));

      expect((await demo.myFollowing()).total, DemoConnectionsRepository.followingOutsideCount);
      expect((await demo.myFollowers('me')).total, DemoConnectionsRepository.followerCount);
      expect(demo.calls, containsAll(['myConnections:recent::1', 'myFollowing:outside:1', 'myFollowers:me:1']));
    });
  });
}
