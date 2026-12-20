import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/account/members/block_events.dart';
import 'package:icr_mobile/features/forum/follow_events.dart';
import 'package:icr_mobile/features/network/connections/api_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/my_network/my_network_controller.dart';
import 'package:icr_mobile/features/network/network_events.dart';

import 'helpers/account_harness.dart';

/// A recorded API answer's body (`test/fixtures/network/<name>.json`, the local API's seeded test personas).
Object? fixture(String name) =>
    (jsonDecode(File('test/fixtures/network/$name.json').readAsStringSync()) as Map<String, dynamic>)['body'];

List<MnSuggestion> firstPage(String name) => MnSuggestionPage.fromJson(fixture(name)).people;

const vendorCompany = 'E2E Test Vendor Co';
const council = 'Corporate & Commercial Real Estate Council';
const chennai = 'ICR Chennai Chapter';

/// Lets every request on its way (the demo's, the fake API's) answer.
Future<void> settle() => pumpEventQueue(times: 100);

/// Every person drawn on the landing, list by list.
List<String> drawn(MyNetworkController c) => [
  for (final s in c.sections) ...s.people.map((p) => p.id),
  ...c.suggestionsForYou.people.map((p) => p.id),
];

Iterable<String> idsOf(Iterable<MnSuggestion> people) => people.map((p) => p.id);

/// My Network's controller (NETWORK.md "Seams"): the website's sections and paging, a card's Connect, Pending and X,
/// the invitations preview and the tab's badge, and what other screens change through NetworkEvents.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the website’s sections (groupSuggestions)', () {
    void expectCut(String name, List<String> sections, int rest, {int maxSections = MnLimits.maxSections}) {
      final g = mnGroupSuggestions(firstPage(name), maxSections: maxSections);
      expect([for (final s in g.sections) '${s.cohort.name ?? 'mutual'} (${s.people.length})'], sections, reason: name);
      expect(g.rest, hasLength(rest), reason: name);
    }

    test('a place four or more people share is a section, in the order the first page names them', () {
      expectCut('suggestions-p1-vendor', ['$vendorCompany (4)', '$council (15)'], 5);
      expectCut('suggestions-p1-buyer', ['$chennai (6)', '$council (15)'], 3);
      expectCut('suggestions-p1-guest', ['$chennai (8)', '$council (14)'], 2);
      expectCut('suggestions-p1-recruiter', ['$vendorCompany (7)', '$chennai (5)', '$council (10)'], 2);
    });

    test('at most three sections: the first that qualify', () {
      expectCut('suggestions-p1-recruiter', ['$vendorCompany (7)', '$chennai (5)'], 12, maxSections: 2);
    });

    test('everyone else stays in the API’s order, and nobody is in two places', () {
      final people = firstPage('suggestions-p1-vendor');
      final g = mnGroupSuggestions(people);
      final inSections = {for (final s in g.sections) ...idsOf(s.people)};
      expect(idsOf(g.rest), [
        for (final p in people)
          if (!inSections.contains(p.id)) p.id,
      ]);
      expect(inSections.length + g.rest.length, people.length);
      expect(g.rest.map((p) => p.reason.signal).toSet(), {MnSignal.mutual, MnSignal.group});
    });

    test('shared connections make a section too; a place’s name matches whatever its capitals', () {
      MnSuggestion person(int i, String signal, [String? name]) => MnSuggestion.fromJson({
        'id': 'u-$i',
        'firstName': 'Member',
        'lastName': 'P${i.toString().padLeft(2, '0')}',
        'reason': {'signal': signal, 'name': name},
      })!;
      final people = [
        person(0, 'MUTUAL'),
        person(1, 'COMPANY', 'Acme Facilities'),
        person(2, 'MUTUAL'),
        person(3, 'COMPANY', 'ACME FACILITIES'),
        person(4, 'MUTUAL'),
        person(5, 'COMPANY', ' acme facilities '),
        person(6, 'MUTUAL'),
        person(7, 'COMPANY', 'Acme facilities'),
        person(8, 'FOLLOWS_YOU'),
        person(9, 'SCHOOL', 'Anna University'),
      ];
      final g = mnGroupSuggestions(people);
      expect(g.sections.map((s) => s.cohort.key), ['mutual', 'place:COMPANY:acme facilities']);
      expect(g.sections.map((s) => s.people.length), [4, 4]);
      expect(idsOf(g.rest), ['u-8', 'u-9']);
      expect(mnGroupSuggestions(people, row: 5).sections, isEmpty);
    });
  });

  group('People you may know on the API (the vendor persona’s captured answers)', () {
    late AccountHarness h;
    late MyNetworkController c;

    setUp(() {
      h = AccountHarness(
        routes: {
          'GET /network/summary': (_) => fixture('summary-vendor'),
          'GET /network/invitations': (_) => fixture('invitations-received-vendor'),
          'GET /network/suggestions': (call) => switch (call.query['page']) {
            1 => fixture('suggestions-p1-vendor'),
            2 => fixture('suggestions-p2-vendor'),
            3 => fixture('suggestions-p12-vendor'),
            4 => fixture('suggestions-last-vendor'),
            _ => fixture('suggestions-past-end-vendor'),
          },
          'GET /network/suggestions/cohort': (call) {
            final q = call.query;
            if (q['signal'] == 'COMPANY') return fixture('cohort-company-vendor');
            if (q['signal'] == 'GROUP' && q['name'] == council) {
              return switch (q['page']) {
                1 => fixture('cohort-group-p1-vendor'),
                2 => fixture('cohort-group-p2-vendor'),
                _ => fixture('cohort-school-none-vendor'),
              };
            }
            return const <Object>[];
          },
        },
      );
      c = MyNetworkController(repository: ApiConnectionsRepository(api: h.client));
      addTearDown(c.dispose);
    });

    Iterable<Object?> pagesAsked(String key, [String? signal]) =>
        h.api.where(key).where((x) => signal == null || x.query['signal'] == signal).map((x) => x.query['page']);

    test('the first open reads the summary, the invitations and one page, cut as the website cuts it', () async {
      await c.load();
      await settle();
      expect(h.api.count('GET /network/summary'), 1);
      expect(h.api.last('GET /network/invitations').query, containsPair('direction', 'received'));
      expect(pagesAsked('GET /network/suggestions'), [1]);
      expect((c.loaded, c.loading, c.failed), (true, false, false));
      expect(c.sections.map((s) => s.title), [
        'People you may know from $vendorCompany',
        'People you may know from $council',
      ]);
      expect(c.sections.map((s) => s.people.length), [4, 15]);
      expect(c.suggestionsForYou.title, 'Suggestions for you');
      expect(c.suggestionsForYou.people, hasLength(5));
      expect(c.badge.value, 2);
      expect(c.invitationsPreview.map((i) => i.person.firstName), ['Hema', 'Rahul']);
      expect(c.summary?.councils, 8);
      expect(h.api.count('GET /network/suggestions/cohort'), 0, reason: 'a section runs on only as its foot nears');
    });

    test('a section runs on through its cohort, drawing nobody twice, until a short page', () async {
      await c.load();
      final section = c.sections[1];
      await c.loadMoreSection(section);
      expect(h.api.last('GET /network/suggestions/cohort').query, {
        'signal': 'GROUP',
        'name': council,
        'limit': 24,
        'page': 1,
      });
      // 22 of the cohort's first 24 are drawn already: its own 15, three in the company's section, four further down.
      expect(section.people, hasLength(17));
      expect(c.sections.first.people, hasLength(4));
      expect(c.suggestionsForYou.people, hasLength(5));
      expect(drawn(c).toSet(), hasLength(drawn(c).length));

      await c.loadMoreSection(section);
      expect(section.people, hasLength(41));
      expect(section.hasMore, isTrue);
      await c.loadMoreSection(section);
      expect(section.hasMore, isFalse, reason: 'an empty page ends it');
      await c.loadMoreSection(section);
      expect(pagesAsked('GET /network/suggestions/cohort', 'GROUP'), [1, 2, 3], reason: 'nothing after the end');

      await c.loadMoreSection(c.sections.first);
      expect(c.sections.first.people, hasLength(4), reason: 'the company’s cohort holds only the four drawn');
      expect(c.sections.first.hasMore, isFalse);
    });

    test('“Suggestions for you” runs on only once every section has, then past pages drawn already', () async {
      await c.load();
      await c.loadMoreSuggestions();
      expect(pagesAsked('GET /network/suggestions'), [1], reason: 'the first unfinished section ran on instead');
      expect(h.api.last('GET /network/suggestions/cohort').query['signal'], 'COMPANY');
      expect(c.sections.first.hasMore, isFalse);
      expect(c.suggestionsReady, isFalse);

      final section = c.sections[1];
      for (var i = 0; i < 3; i++) {
        await c.loadMoreSection(section);
      }
      await settle();
      expect(c.suggestionsReady, isTrue);
      // Asked for earlier, the list ran on by itself; page 2 held only people the council's section had drawn, so
      // page 3 followed at once.
      expect(pagesAsked('GET /network/suggestions'), [1, 2, 3]);
      expect(c.suggestionsForYou.people, hasLength(29));
      expect(c.suggestionsForYou.hasMore, isTrue);

      await c.loadMoreSuggestions();
      expect(c.suggestionsForYou.people, hasLength(50));
      expect(c.suggestionsForYou.hasMore, isFalse, reason: 'page 4 was short: the last');
      await c.loadMoreSuggestions();
      expect(pagesAsked('GET /network/suggestions'), [1, 2, 3, 4]);
      expect(drawn(c).toSet(), hasLength(drawn(c).length));
    });

    test('one foot for the whole landing: the first unfinished section, then the next', () async {
      await c.load();
      await c.loadMore();
      await c.loadMore();
      expect(h.api.where('GET /network/suggestions/cohort').map((x) => x.query['signal']), ['COMPANY', 'GROUP']);
    });

    test('a failed cohort page says so and is asked again; meanwhile it holds nothing back', () async {
      var fail = true;
      final cohort = h.api.routes['GET /network/suggestions/cohort']!;
      h.api.routes['GET /network/suggestions/cohort'] = (call) =>
          fail && call.query['signal'] == 'GROUP' ? ApiReply.refusal(500, 'Something went wrong') : cohort(call);
      await c.load();
      final section = c.sections[1];
      await c.loadMoreSection(c.sections.first);
      await c.loadMoreSection(section);
      expect((section.error, section.loading, section.hasMore), (true, false, true));
      expect(c.suggestionsReady, isTrue, reason: 'a section that failed does not hold “Suggestions for you” back');

      fail = false;
      await c.loadMoreSection(section);
      expect(section.error, isFalse);
      expect(pagesAsked('GET /network/suggestions/cohort', 'GROUP'), [1, 1]);
      expect(section.people, hasLength(17));
    });

    test('an API without the cohort route leaves each section as the first page gave it', () async {
      h.api.routes.remove('GET /network/suggestions/cohort');
      await c.load();
      await c.loadMoreSection(c.sections[1]);
      expect((c.sections[1].hasMore, c.sections[1].error), (false, false));
      expect(c.sections[1].people, hasLength(15));
    });

    test('a first page that fails says so; Try again reads it', () async {
      final suggestions = h.api.routes['GET /network/suggestions']!;
      h.api.routes['GET /network/suggestions'] = (_) => ApiReply.refusal(500, 'Something went wrong');
      await c.load();
      expect((c.loaded, c.loading, c.failed), (false, false, true));
      expect(c.sections, isEmpty);
      h.api.routes['GET /network/suggestions'] = suggestions;
      await c.load();
      expect((c.loaded, c.failed), (true, false));
      expect(c.sections, hasLength(2));
    });

    test('pull to refresh cuts the cards again, and a page asked before it is dropped', () async {
      final held = Completer<void>();
      final cohort = h.api.routes['GET /network/suggestions/cohort']!;
      h.api.routes['GET /network/suggestions/cohort'] = (call) async {
        await held.future;
        return cohort(call);
      };
      await c.load();
      final before = c.sections[1];
      final asked = c.loadMoreSection(before);
      await settle();
      expect(await c.reload(), isNull);
      expect(c.sections[1], isNot(same(before)));
      held.complete();
      await asked;
      expect(c.sections[1].people, hasLength(15), reason: 'that page belonged to the cards before the refresh');
      expect(c.sections[1].loading, isFalse);
      expect(pagesAsked('GET /network/suggestions'), [1, 1]);
    });
  });

  group('“Suggestions for you” ends', () {
    List<Object?> page(int p, {int count = MnLimits.suggestionPage}) => [
      for (var i = 0; i < count; i++)
        {
          'id': 'u-p$p-$i',
          'firstName': 'Member',
          'lastName': 'P${p.toString().padLeft(2, '0')}${i.toString().padLeft(2, '0')}',
          'reason': {'signal': 'MEMBER'},
        },
    ];

    MyNetworkController controllerOver(AccountHarness h) {
      final c = MyNetworkController(repository: ApiConnectionsRepository(api: h.client));
      addTearDown(c.dispose);
      return c;
    }

    test('at page 50, past 1,000 people', () async {
      final h = AccountHarness(routes: {'GET /network/suggestions': (call) => page(call.query['page'] as int)});
      final c = controllerOver(h);
      await c.load();
      expect(c.sections, isEmpty);
      expect(c.suggestionsReady, isTrue);
      for (var i = 0; i < 60 && c.suggestionsForYou.hasMore; i++) {
        await c.loadMoreSuggestions();
      }
      expect(h.api.count('GET /network/suggestions'), MnLimits.suggestionPages);
      expect(c.suggestionsForYou.people, hasLength(1200));
      expect(c.suggestionsForYou.hasMore, isFalse);
    });

    test('at a page holding nobody new', () async {
      final h = AccountHarness(routes: {'GET /network/suggestions': (_) => page(1)});
      final c = controllerOver(h);
      await c.load();
      await c.loadMoreSuggestions();
      await c.loadMoreSuggestions();
      expect(h.api.count('GET /network/suggestions'), 2);
      expect(c.suggestionsForYou.hasMore, isFalse);
      expect(c.suggestionsForYou.people, hasLength(24));
    });

    test('at a short first page, asking nothing more', () async {
      final h = AccountHarness(routes: {'GET /network/suggestions': (_) => page(1, count: 10)});
      final c = controllerOver(h);
      await c.load();
      expect(c.suggestionsForYou.hasMore, isFalse);
      await c.loadMoreSuggestions();
      expect(h.api.count('GET /network/suggestions'), 1);
    });

    test('never at a failed page: it says so, and asking again retries it', () async {
      var fail = true;
      final h = AccountHarness(
        routes: {
          'GET /network/suggestions': (call) => fail && call.query['page'] == 2
              ? ApiReply.refusal(503, 'Something went wrong')
              : page(call.query['page'] as int),
        },
      );
      final c = controllerOver(h);
      await c.load();
      await c.loadMoreSuggestions();
      expect((c.suggestionsForYou.error, c.suggestionsForYou.hasMore), (true, true));
      fail = false;
      await c.loadMoreSuggestions();
      expect(c.suggestionsForYou.error, isFalse);
      expect(h.api.where('GET /network/suggestions').map((x) => x.query['page']), [1, 2, 2]);
      expect(c.suggestionsForYou.people, hasLength(48));
    });
  });

  group('the demo network', () {
    late DemoConnectionsRepository demo;
    late MyNetworkController c;
    late DateTime now;
    late List<NetworkChange> events;

    setUp(() {
      now = DateTime.utc(2026, 12, 15, 10);
      demo = DemoConnectionsRepository(now: now);
      c = MyNetworkController(repository: demo, clock: () => now);
      events = [];
      final sub = NetworkEvents.stream.listen(events.add);
      addTearDown(sub.cancel);
      addTearDown(c.dispose);
    });

    Future<void> open() async {
      await c.load();
      await settle();
      demo.calls.clear();
      events.clear();
    }

    Iterable<String> summaryReads() => demo.calls.where((x) => x == 'summary:me');

    test('the sample cuts into two sections and twelve others; a cohort never draws anyone twice', () async {
      await open();
      expect(c.sections.map((s) => s.title), [
        'People you may know from Facility Partners Ltd',
        'People you may know from ICR Bengaluru Chapter',
      ]);
      expect(c.sections.map((s) => s.people.length), [5, 7]);
      expect(c.suggestionsForYou.people, hasLength(12));

      final company = c.sections.first;
      final chapter = c.sections.last;
      await c.loadMoreSection(company);
      // The company's cohort holds two of the chapter's people: they stay where they were drawn first.
      expect(idsOf(company.people), isNot(contains('u-sg-1')));
      expect(idsOf(chapter.people), containsAll(['u-sg-1', 'u-sg-4']));
      expect(company.people, hasLength(22));
      await c.loadMoreSection(company);
      expect(company.people, hasLength(29));
      expect(company.hasMore, isFalse);
      await c.loadMoreSection(chapter);
      expect(idsOf(chapter.people), isNot(contains('u-sg-0')));
      expect(chapter.people, hasLength(23));
      expect(drawn(c).toSet(), hasLength(drawn(c).length));
      expect(demo.calls, [
        'cohort:place:COMPANY:facility partners ltd:1',
        'cohort:place:COMPANY:facility partners ltd:2',
        'cohort:place:GROUP:icr bengaluru chapter:1',
      ]);
    });

    test('one request at a time for a list', () async {
      await open();
      demo.gate = Completer<void>();
      final first = c.loadMoreSection(c.sections.first);
      final again = c.loadMoreSection(c.sections.first);
      expect(c.sections.first.loading, isTrue);
      await settle();
      expect(demo.calls, hasLength(1));
      final gate = demo.gate!;
      demo.gate = null;
      gate.complete();
      await Future.wait([first, again]);
      expect(c.sections.first.loading, isFalse);
      expect(demo.calls, hasLength(1));
    });

    test('Connect says Pending at once and stays; Pending withdrawn says Connect; nothing is read again', () async {
      await open();
      final sent = c.summary!.invitationsSent;
      final pressed = c.connect('u-sg-21');
      expect(c.tileStateOf('u-sg-21'), MnTileState.pending);
      expect(c.isBusy('u-sg-21'), isTrue);
      expect(await c.connect('u-sg-21'), isNull, reason: 'a second press meanwhile does nothing');
      expect(await pressed, isNull);
      expect((c.tileStateOf('u-sg-21'), c.isBusy('u-sg-21')), (MnTileState.pending, false));
      expect(events.map((e) => (e.kind, e.userId)), [(NetworkChangeKind.invited, 'u-sg-21')]);
      expect((c.summary!.invitationsSent, c.summary!.invitationsLeft), (sent + 1, 99));
      expect(idsOf(c.suggestionsForYou.people), contains('u-sg-21'), reason: 'the card stays, saying Pending');

      expect(await c.withdraw('u-sg-21'), isNull);
      expect(c.tileStateOf('u-sg-21'), MnTileState.connect);
      expect(c.summary!.invitationsSent, sent);
      expect(demo.calls, ['invite:u-sg-21', 'withdraw:inv-new-u-sg-21']);
    });

    test(
      'a refusal puts Connect back with its sentence; “already invited” and “already connected” are no refusals',
      () async {
        await open();
        demo
          ..failActions = true
          ..refuseWith = ApiError(
            'You withdrew an invitation to this member. You can invite them again in 12 days.',
            statusCode: 409,
            code: 'NETWORK.COOLDOWN',
          );
        expect(await c.connect('u-sg-21'), contains('12 days'));
        expect(c.tileStateOf('u-sg-21'), MnTileState.connect);

        demo.refuseWith = ApiError(
          'You have already invited this member.',
          statusCode: 409,
          code: 'NETWORK.ALREADY_INVITED',
        );
        expect(await c.connect('u-vikram'), isNull);
        expect(c.tileStateOf('u-vikram'), MnTileState.pending);
        await settle();
        demo
          ..failActions = false
          ..calls.clear();
        expect(await c.withdraw('u-vikram'), isNull);
        expect(demo.calls, ['withdraw:inv-s1'], reason: 'the invitation was learnt when the API said it waits');
        expect(c.tileStateOf('u-vikram'), MnTileState.connect);

        demo
          ..failActions = true
          ..refuseWith = ApiError('You are already connected.', statusCode: 409, code: 'NETWORK.ALREADY_CONNECTED');
        expect(await c.connect('u-sg-20'), isNull);
        expect(c.tileStateOf('u-sg-20'), MnTileState.connected);
        expect(events.map((e) => e.kind), [NetworkChangeKind.withdrawn], reason: 'only what the API agreed to is told');
      },
    );

    test('a withdrawal answered meanwhile shows what is true now', () async {
      await open();
      await c.connect('u-sg-21');
      demo
        ..connectedNow.add('u-sg-21')
        ..failActions = true
        ..refuseWith = ApiError(
          'This invitation is no longer open.',
          statusCode: 409,
          code: 'NETWORK.INVITATION_CLOSED',
        );
      expect(await c.withdraw('u-sg-21'), 'This invitation is no longer open.');
      expect(c.tileStateOf('u-sg-21'), MnTileState.connected);
    });

    test('Connect on someone who had invited the reader connects the two; their invitation shows accepted', () async {
      await open();
      expect(c.badge.value, 3);
      expect(await c.connect('u-kavya'), isNull);
      expect(c.tileStateOf('u-kavya'), MnTileState.connected);
      expect(c.invitationsPreview.map((i) => (i.id, i.accepted)), [
        ('inv-r1', false),
        ('inv-r2', false),
        ('inv-r3', true),
      ]);
      expect((c.badge.value, c.summary!.connections), (2, 25));
      expect(demo.calls, ['invite:u-kavya']);
    });

    test('X takes the card off at once and tells the API; a refusal brings it back where it was', () async {
      await open();
      final before = idsOf(c.suggestionsForYou.people).toList();
      final closing = c.dismiss('u-sg-14');
      expect(idsOf(c.suggestionsForYou.people), isNot(contains('u-sg-14')));
      expect(await closing, isNull);
      expect(events.map((e) => (e.kind, e.userId)), [(NetworkChangeKind.dismissed, 'u-sg-14')]);

      demo.failActions = true;
      final failing = c.dismiss('u-sg-15');
      expect(idsOf(c.suggestionsForYou.people), isNot(contains('u-sg-15')));
      expect(await failing, 'That did not work. Try again.');
      expect(idsOf(c.suggestionsForYou.people), [
        for (final id in before)
          if (id != 'u-sg-14') id,
      ]);
      expect(await c.dismiss('u-not-drawn'), isNull);
      expect(demo.calls, ['dismiss:u-sg-14', 'dismiss:u-sg-15']);
    });

    test('someone the API no longer knows (404): the X keeps the card gone and says nothing; Connect takes it off with '
        'the API’s sentence', () async {
      await open();
      demo
        ..failActions = true
        ..refuseWith = ApiError('Member not found', statusCode: 404);
      final closing = c.dismiss('u-sg-14');
      expect(idsOf(c.suggestionsForYou.people), isNot(contains('u-sg-14')));
      expect(await closing, isNull, reason: 'nothing to try again: they are not there to suggest');
      expect(idsOf(c.suggestionsForYou.people), isNot(contains('u-sg-14')));
      expect(c.isBusy('u-sg-14'), isFalse);
      expect(await c.dismiss('u-sg-14'), isNull);
      expect(demo.calls, ['dismiss:u-sg-14'], reason: 'a card that stayed gone is not dismissed again');

      demo.refuseWith = ApiError('Member not found', statusCode: 404, code: 'NETWORK.NOT_CONNECTABLE');
      expect(await c.connect('u-sg-15'), 'Member not found');
      expect(idsOf(c.suggestionsForYou.people), isNot(contains('u-sg-15')));
      expect((c.tileStateOf('u-sg-15'), c.isBusy('u-sg-15')), (MnTileState.connect, false));

      demo.refuseWith = ApiError('Something went wrong.', statusCode: 503);
      expect(await c.dismiss('u-sg-17'), 'Something went wrong.');
      expect(idsOf(c.suggestionsForYou.people), contains('u-sg-17'), reason: 'any other failure brings it back');
      expect(events, isEmpty, reason: 'nothing the API agreed to');
    });

    test('Accept keeps the row, saying so; Ignore takes it off; the badge follows each at once', () async {
      c.start();
      await settle();
      expect(MyNetworkController.current, same(c));
      expect((c.badge.value, c.invitationsTotal), (3, 3));
      await open();
      expect(await c.accept('inv-r2'), isNull);
      expect(c.invitationsPreview.map((i) => (i.id, i.accepted)), [
        ('inv-r1', false),
        ('inv-r2', true),
        ('inv-r3', false),
      ]);
      expect((c.badge.value, c.summary!.invitationsReceived, c.summary!.connections), (2, 2, 25));
      expect(await c.ignore('inv-r3'), isNull);
      expect(c.invitationsPreview.map((i) => i.id), ['inv-r1', 'inv-r2']);
      expect(c.badge.value, 1);
      expect(demo.calls, ['accept:inv-r2', 'ignore:inv-r3'], reason: 'nothing is read again');
      expect(events.map((e) => (e.kind, e.userId)), [
        (NetworkChangeKind.accepted, 'u-rahul'),
        (NetworkChangeKind.ignored, 'u-kavya'),
      ]);
    });

    test('an invitation answered elsewhere leaves the landing, and the count is read again', () async {
      await open();
      demo.received.removeWhere((i) => i.id == 'inv-r1');
      expect(await c.accept('inv-r1'), 'This invitation is no longer open.');
      await settle();
      expect(c.invitationsPreview.map((i) => i.id), ['inv-r2', 'inv-r3']);
      expect(demo.calls, ['accept:inv-r1', 'summary:me']);
      expect(c.badge.value, 2);
    });

    test('what other screens change reaches the landing through NetworkEvents and BlockEvents', () async {
      await open();
      await demo.invite('u-sg-2');
      expect(c.tileStateOf('u-sg-2'), MnTileState.pending);
      await demo.accept('inv-r1');
      expect(c.invitationsPreview.first.accepted, isTrue);
      expect(c.badge.value, 2);
      await demo.dismissSuggestion('u-sg-14');
      expect(idsOf(c.suggestionsForYou.people), isNot(contains('u-sg-14')));
      await demo.removeConnection('u-priya');
      expect(c.summary!.connections, 24, reason: 'one gained, one lost');
      expect(summaryReads(), isEmpty);

      BlockEvents.note('u-rahul', blocked: true);
      BlockEvents.note('u-sg-0', blocked: true);
      expect(c.invitationsPreview.map((i) => i.id), ['inv-r1', 'inv-r3']);
      expect(idsOf(c.sections.first.people), isNot(contains('u-sg-0')));
      await settle();
      expect(summaryReads(), isNotEmpty, reason: 'a block changes figures the app cannot count');
    });

    // BH-B1 (the review of 18 Dec 2026): a connection accepted on the landing and then removed elsewhere (My Network's
    // Connections, the member's page) takes its "You and <name> are now connected" row with it at once, as the
    // Invitation manager's accepted rows go; before, it stayed, with Message, until a pull to refresh.
    test('an accepted row leaves the landing when that connection is removed elsewhere', () async {
      await open();
      expect(await c.accept('inv-r2'), isNull);
      expect(c.invitationsPreview.map((i) => (i.id, i.accepted)), [
        ('inv-r1', false),
        ('inv-r2', true),
        ('inv-r3', false),
      ]);
      expect(c.summary!.connections, 25);

      await demo.removeConnection('u-rahul');
      expect(c.invitationsPreview.map((i) => i.id), ['inv-r1', 'inv-r3']);
      expect(c.invitationsPreview.any((i) => i.person.id == 'u-rahul'), isFalse);
      expect((c.badge.value, c.summary!.connections), (2, 24), reason: 'two still wait; the connection is gone');
      expect(demo.calls.where((x) => x.startsWith('invitations')), isEmpty, reason: 'gone with no read');
    });

    test('the summary is read at most once a minute, sooner after a follow, and at once for a notice', () async {
      c.start();
      await settle();
      expect(summaryReads(), hasLength(1));
      c.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await c.refreshSummary();
      await settle();
      expect(summaryReads(), hasLength(1));

      now = now.add(const Duration(seconds: 61));
      c.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(summaryReads(), hasLength(2));

      FollowEvents.note('u-fo-1', follows: false);
      await c.refreshSummary();
      expect(summaryReads(), hasLength(3), reason: 'a follow changed figures the app cannot count');

      demo.received.add(
        ConnectionInvitation(
          id: 'inv-r4',
          direction: InvitationDirection.received,
          person: const ConnectionPerson(id: 'u-member-p04', firstName: 'Member', lastName: 'P04'),
          sentAt: now,
        ),
      );
      c.noteNetworkNotice();
      await settle();
      expect(summaryReads(), hasLength(4));
      expect(c.badge.value, 4);
    });

    test('a notice also reads the invitations once the landing has', () async {
      await open();
      demo.received.add(
        ConnectionInvitation(
          id: 'inv-r4',
          direction: InvitationDirection.received,
          person: const ConnectionPerson(id: 'u-member-p04', firstName: 'Member', lastName: 'P04'),
          sentAt: now,
        ),
      );
      c.noteNetworkNotice();
      await settle();
      expect(demo.calls, containsAll(['summary:me', 'invitations:received']));
      expect(c.badge.value, 4);
      expect(c.invitationsPreview.map((i) => i.id), ['inv-r1', 'inv-r2', 'inv-r3']);
    });

    test('a summary that was on its way while something changed is read again rather than believed', () async {
      demo.gate = Completer<void>();
      final read = c.refreshSummary(force: true);
      await settle();
      NetworkEvents.ignored('u-rahul', invitationId: 'inv-r2');
      final gate = demo.gate!;
      demo.gate = null;
      gate.complete();
      await read;
      expect(summaryReads(), hasLength(2));
      expect(c.summary!.invitationsReceived, 3, reason: 'the second answer, as the API says now');
    });

    test(
      'the tab opening reads the landing the first time, after that the summary and the invitations once a minute',
      () async {
        c.tabShown();
        await settle();
        expect(c.loaded, isTrue);
        expect(demo.calls, ['summary:me', 'invitations:received', 'suggestions:1']);
        demo.calls.clear();
        c.tabShown();
        await settle();
        expect(demo.calls, isEmpty);
        now = now.add(const Duration(minutes: 2));
        c.tabShown();
        await settle();
        expect(demo.calls, unorderedEquals(['summary:me', 'invitations:received']));
      },
    );

    test('an invitation its sender withdrew leaves the badge and the rows together, when the tab or the app comes '
        'back', () async {
      await open();
      expect(c.badge.value, 3);
      expect(c.invitationsPreview.map((i) => i.id).toList(), ['inv-r1', 'inv-r2', 'inv-r3']);
      // Withdrawn by its sender (or answered on another device): the API only takes its notice back.
      demo.received.removeWhere((i) => i.id == 'inv-r2');
      c.tabShown();
      await settle();
      expect(demo.calls, isEmpty, reason: 'read less than a minute ago');

      now = now.add(const Duration(seconds: 61));
      c.tabShown();
      await settle();
      expect(demo.calls, unorderedEquals(['summary:me', 'invitations:received']));
      expect(c.badge.value, 2);
      expect(c.invitationsPreview.map((i) => i.id).toList(), ['inv-r1', 'inv-r3'], reason: 'no Accept on it any more');

      demo
        ..received.removeWhere((i) => i.id == 'inv-r3')
        ..calls.clear();
      now = now.add(const Duration(seconds: 61));
      c.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(demo.calls, unorderedEquals(['summary:me', 'invitations:received']));
      expect(c.badge.value, 1);
      expect(c.invitationsPreview.map((i) => i.id).toList(), ['inv-r1']);
    });

    test('before the landing has read them, the app coming back reads the summary alone', () async {
      c.start();
      await settle();
      demo.calls.clear();
      now = now.add(const Duration(seconds: 61));
      c.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(demo.calls, ['summary:me']);
    });

    test('a disposed controller hears nothing more and is no longer the session’s', () async {
      final d = MyNetworkController(repository: demo)..start();
      await settle();
      d.dispose();
      expect(MyNetworkController.current, isNull);
      NetworkEvents.invited('u-sg-3', invitationId: 'inv-x');
      BlockEvents.note('u-sg-3', blocked: true);
      expect(d.tileStateOf('u-sg-3'), MnTileState.connect);
      expect(await d.connect('u-sg-3'), isNull);
      expect(demo.calls.where((x) => x.startsWith('invite')), isEmpty);
    });

    // An answer given by an invitation's id falls back on the invitations the app has read
    // (`InvitationsController`); one read for the last member is refused by the API as not found.
    test('a new session forgets the last one’s invitations', () async {
      NetworkEvents.remember('inv-old', 'u-z');
      expect(NetworkEvents.invitationWith('u-z'), 'inv-old');
      final d = MyNetworkController(repository: demo);
      addTearDown(d.dispose);
      d.start();
      await settle();
      expect(NetworkEvents.invitationWith('u-z'), isNull);
    });

    test('stopping forgets them', () async {
      c.start();
      await settle();
      NetworkEvents.remember('inv-y', 'u-y');
      expect(NetworkEvents.userOf('inv-y'), 'u-y');
      // stop(), not dispose(): the group's tear-down disposes c.
      c.stop();
      expect(NetworkEvents.userOf('inv-y'), isNull);
    });
  });
}
