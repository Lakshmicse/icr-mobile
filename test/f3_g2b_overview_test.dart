// Fix round 3, G2b (10 Dec 2026): My Mentoring's Overview and Settings looks. A card that is done goes (owner,
// 14 Nov 2026), My Plans' who-line in sentence case, an in-person session's venue in Up Next as the website draws it,
// the first visit's mentors drawn as the directory's cards with Career Plus a link in its sentence, and the mentor's
// Mentees rows leading with the company as the website does. Only ICR's test personas and invented facility content.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_card.dart';
import 'package:icr_mobile/features/mentorship_my/hub/overview_cards.dart';
import 'package:icr_mobile/features/mentorship_my/hub/overview_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/overview_tab.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_links.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/my_mentoring_controller.dart' show MentoringSide;
import 'package:provider/provider.dart';

import 'helpers/mentoring_cast.dart';
import 'helpers/overview_world.dart';

/// An Overview world whose member's mobile number and mentor profile completeness a test sets.
class _World extends OverviewWorld {
  _World({super.mentor, super.mentee});

  String? phone;
  Map<String, Object?>? completeness;

  @override
  Map<String, Object?> get dashboard => {...super.dashboard, 'completeness': ?completeness};

  @override
  Map<String, Reply> routes() => {
    ...super.routes(),
    'GET /users/me/profile': (_) => {
      'user': {'phone': phone},
    },
  };
}

/// Every signal mentors match on, filled in (the mobile number is the world's [_World.phone]).
const _completeIntent = <String, Object?>{
  'careerStage': 'MID_CAREER',
  'focusAreas': ['Vendor Management'],
  'targetCertification': 'Certified Facility Manager',
  'goalSummary': 'Lead vendor reviews on my own.',
  'preferredModes': ['VIDEO'],
  'cadence': 'FORTNIGHTLY',
  'discoverable': true,
};

_World _menteeWorld({String? phone = '+919800000001'}) => _World(mentee: true)
  ..also((w) => overviewMenteeSide(w, member: Cast.pooja, mentorOf: Cast.aarav, pairing: 'pair-aarav'))
  ..intent = {..._completeIntent}
  ..phone = phone;

/// A fake API that keeps one read unanswered until [gate] completes.
class _HeldApi extends FakeApi {
  _HeldApi(super.routes, this.held);

  final String held;
  final gate = Completer<void>();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if ('${options.method} ${options.path}' == held) await gate.future;
    return super.fetch(options, requestStream, cancelFuture);
  }
}

/// [pumpOverview] over [api].
Future<OverviewHarness> _pump(WidgetTester tester, OverviewWorld w, FakeApi api) async {
  phone(tester, height: 14000);
  final o = OverviewHarness(api, LinkRecorder());
  await pumpApp(
    tester,
    Provider<ApiClient>.value(
      value: o.api.client(),
      child: Provider<MentorshipLinks>.value(
        value: o.links.links,
        child: Scaffold(
          body: MentoringOverviewTab(
            actsAsMentor: w.mentor,
            actsAsMentee: w.mentee,
            onOpenTab: (tab, {sub, section, focus}) =>
                o.tabs.add(TabTarget(tab, sub: sub, section: section, focus: focus).toString()),
          ),
        ),
      ),
    ),
  );
  return o;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

const _pune = Person(id: 'u-hema', firstName: 'Hema', lastName: 'HiringManager');

PairingSession _session(String id, {String mode = 'IN_PERSON', MeetingPlace? place}) => PairingSession(
  id: id,
  mentorshipId: 'pair-hema',
  scheduledAt: designDay(9, 10),
  durationMin: 60,
  mode: mode,
  status: SessionStatus.scheduled,
  counterpart: _pune,
  viewerIsMentor: true,
  place: place,
);

/// Up Next over [sessions] and [bookings], on the mentor's side.
Future<void> _pumpUpNext(
  WidgetTester tester, {
  List<PairingSession> sessions = const [],
  List<RangeBooking> bookings = const [],
}) async {
  phone(tester, height: 2400);
  await pumpApp(
    tester,
    Scaffold(
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          OverviewUpNextCard(
            rows: upNextRows(sessions: sessions, bookings: bookings, mentor: true, mentee: false, now: designNow),
            loading: false,
            dual: false,
            menteeOnly: false,
            go: (_) {},
            onLink: (_) {},
            now: designNow,
          ),
        ],
      ),
    ),
  );
}

void main() {
  useDesignClock();

  group('RL-2: a card with nothing left to do is not drawn', () {
    testWidgets('Reputation keeps the rating and drops Profile Completeness at 100%', (tester) async {
      final w = _World(mentor: true)
        ..also(overviewMentorSide)
        ..completeness = {'score': 100, 'missing': <String>[]};
      await pumpOverview(tester, w);
      expect(find.byKey(const ValueKey('overview-reputation')), findsOneWidget);
      expect(find.text('Average rating · based on 12 reviews'), findsOneWidget);
      expect(find.byKey(const ValueKey('completeness')), findsNothing);
      expect(find.text('Profile Completeness'), findsNothing);
      expect(find.text('Your profile is complete.'), findsNothing);
    });

    testWidgets('a mentee with every matching signal filled in has no matching card; one gone brings it back', (
      tester,
    ) async {
      await pumpOverview(tester, _menteeWorld());
      expect(find.byKey(const ValueKey('overview-my-mentors')), findsOneWidget);
      expect(find.byKey(const ValueKey('overview-matching')), findsNothing);
      expect(find.text('Every signal mentors match on is filled in.'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await pumpOverview(tester, _menteeWorld(phone: null));
      expect(find.byKey(const ValueKey('overview-matching')), findsOneWidget);
      expect(find.text('• Mobile Number'), findsOneWidget);
      expect(find.text('Complete in My Goals'), findsOneWidget);
    });

    testWidgets('the matching card waits for the mobile number read: a complete member never sees it flash', (
      tester,
    ) async {
      final w = _menteeWorld();
      final api = _HeldApi(w.routes(), 'GET /users/me/profile');
      await _pump(tester, w, api);
      expect(find.byKey(const ValueKey('overview-my-mentors')), findsOneWidget, reason: 'the page is drawn');
      expect(find.byKey(const ValueKey('overview-matching')), findsNothing, reason: 'not before the read answers');
      expect(find.text('• Mobile Number'), findsNothing);

      api.gate.complete();
      await settle(tester);
      expect(find.byKey(const ValueKey('overview-matching')), findsNothing, reason: 'complete, so never drawn');
    });

    testWidgets('a member without a mobile number gets the card once the read answers', (tester) async {
      final w = _menteeWorld(phone: null);
      final api = _HeldApi(w.routes(), 'GET /users/me/profile');
      await _pump(tester, w, api);
      expect(find.byKey(const ValueKey('overview-matching')), findsNothing);

      api.gate.complete();
      await settle(tester);
      expect(find.byKey(const ValueKey('overview-matching')), findsOneWidget);
      expect(find.text('• Mobile Number'), findsOneWidget);
    });

    testWidgets('the first-visit guide leaves the matching card out once every signal is in', (tester) async {
      final w = _World(mentee: true)
        ..intent = {..._completeIntent}
        ..phone = '+919800000001';
      await pumpOverview(tester, w);
      expect(find.byKey(const ValueKey('overview-first-visit')), findsOneWidget);
      expect(find.byKey(const ValueKey('overview-matching')), findsNothing);
      expect(find.text('Every signal mentors match on is filled in.'), findsNothing);
    });
  });

  group('RL-7: My Plans', () {
    testWidgets("the plan's detail line starts with a capital, as the goal rows beside it", (tester) async {
      await pumpOverview(tester, menteeOverviewWorld());
      expect(find.text('With Aarav Khanna · use by 20 Dec'), findsOneWidget);
      expect(find.text('with Aarav Khanna · use by 20 Dec'), findsNothing);
    });
  });

  group('the venue of an in-person session in Up Next (the website\'s VenueLine)', () {
    const pinned = MeetingPlace(location: 'Harbourline Data Parks, Gate 2', lat: 13.0827, lng: 80.2707);

    testWidgets('where it is, and Directions to the pin on Google Maps', (tester) async {
      final urls = launches(tester);
      await _pumpUpNext(tester, sessions: [_session('s-walk', place: pinned)]);
      final row = find.byKey(const ValueKey('up-next-s-walk'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.textContaining('Where: Harbourline Data Parks, Gate 2 · Directions')),
        findsOneWidget,
      );
      await tester.tapOnText(find.textRange.ofSubstring('Directions'));
      await settle(tester);
      expect(urls, ['https://www.google.com/maps/search/?api=1&query=13.0827,80.2707']);
    });

    testWidgets('a venue without a pin has no Directions; a paid call in person carries its venue too', (tester) async {
      await _pumpUpNext(
        tester,
        bookings: [
          RangeBooking(
            id: 'bk-walk',
            purchaseId: 'p-walk',
            title: 'Chiller Plant Walk-Through',
            scheduledAt: designDay(10, 17),
            durationMin: 45,
            mode: 'IN_PERSON',
            status: 'SCHEDULED',
            side: MentoringSide.mentor,
            counterpart: _pune,
            place: const MeetingPlace(location: 'Plant room, Tower B'),
          ),
        ],
      );
      expect(find.text('Where: Plant room, Tower B'), findsOneWidget);
      expect(find.textContaining('Directions'), findsNothing);
    });

    testWidgets('no venue line for a call, nor for an in-person session that names no place', (tester) async {
      await _pumpUpNext(
        tester,
        sessions: [
          _session('s-video', mode: 'VIDEO', place: pinned),
          _session('s-nowhere'),
        ],
      );
      expect(find.byKey(const ValueKey('up-next-s-video')), findsOneWidget);
      expect(find.byKey(const ValueKey('up-next-s-nowhere')), findsOneWidget);
      expect(find.textContaining('Where: '), findsNothing);
    });

    test('the API row names the venue: location and pin, or nothing', () {
      final place = MeetingPlace.fromJson({
        'location': '  Plant room, Tower B ',
        'locationLat': 13,
        'locationLng': 80.5,
      });
      expect(place?.location, 'Plant room, Tower B');
      expect(place?.directions.toString(), 'https://www.google.com/maps/search/?api=1&query=13.0,80.5');
      expect(MeetingPlace.fromJson({'location': 'Lobby', 'locationLat': null})?.pinned, isFalse);
      expect(MeetingPlace.fromJson({'location': '  '}), isNull);
      expect(MeetingPlace.fromJson({'mode': 'VIDEO'}), isNull);
      expect(MeetingPlace.fromJson(null), isNull);
    });
  });

  group("the first visit's mentors and Career Plus, as the website draws them", () {
    final rahulCard = <String, Object?>{
      'id': Cast.rahul.mentorProfileId,
      'user': {
        ...castPerson(Cast.rahul),
        'company': {'name': Cast.rahul.company, 'logoUrl': null},
      },
      'headline': Cast.rahul.headline,
      'career': {
        'currentRole': {'title': Cast.rahul.role, 'organisation': Cast.rahul.company},
      },
      'competencies': ['Vendor Management', 'Soft Services'],
      'status': 'APPROVED',
      'coverImage': null,
      'rating': 4.6,
      'ratingCount': 9,
      'matchScore': 91,
    };

    testWidgets('recommended mentors are the directory cards, each with its match, opening the profile', (
      tester,
    ) async {
      final w = OverviewWorld(mentee: true)..recommended = [rahulCard];
      final o = await pumpOverview(tester, w);
      final section = find.byKey(const ValueKey('overview-recommended'));
      expect(section, findsOneWidget);
      expect(find.descendant(of: section, matching: find.byType(MentorCard)), findsOneWidget);
      expect(find.descendant(of: section, matching: find.text('Recommended for You')), findsOneWidget);
      expect(find.descendant(of: section, matching: find.text('91% Match')), findsOneWidget);
      expect(find.text('${Cast.rahul.role} @ ${Cast.rahul.company}'), findsOneWidget);
      expect(find.text('Vendor Management · Soft Services'), findsOneWidget);
      expect(find.byKey(ValueKey('rail-mentor-${Cast.rahul.mentorProfileId}')), findsNothing);

      await _tap(tester, find.byType(MentorCard));
      expect(o.links.opened, ['mentor:${Cast.rahul.mentorProfileId}']);
      await _tap(tester, find.text('Browse All Mentors'));
      expect(o.links.opened.last, 'directory');
      expect(o.api.count('GET /mentorship/mentors/recommended'), 1, reason: 'read once');
    });

    testWidgets('with none recommended, the saved mentors as the same cards', (tester) async {
      final w = OverviewWorld(mentee: true)
        ..saved = [
          {'id': Cast.bhavna.mentorProfileId, 'user': castPerson(Cast.bhavna), 'headline': Cast.bhavna.headline},
        ];
      final o = await pumpOverview(tester, w);
      expect(find.text('My Saved Mentors'), findsOneWidget);
      expect(find.byType(MentorCard), findsOneWidget);
      expect(find.text(Cast.bhavna.headline), findsOneWidget);
      await _tap(tester, find.byType(MentorCard));
      expect(o.links.opened, ['mentor:${Cast.bhavna.mentorProfileId}']);
    });

    testWidgets('Career Plus is a link inside the sentence, not a button under it', (tester) async {
      final o = await pumpOverview(tester, OverviewWorld(mentee: true));
      expect(find.byKey(const ValueKey('overview-quota')), findsOneWidget);
      expect(find.text('See Career Plus'), findsNothing);
      expect(
        find.textContaining('Free members can have 2 requests waiting at a time. Career Plus removes the limit.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('overview-quota')));
      await tester.pump();
      await tester.tapOnText(find.textRange.ofSubstring('Career Plus'));
      await settle(tester);
      expect(o.links.sites, ['/career/plans']);
    });
  });

  group("the mentor's Mentees rows lead with the company, as the website's", () {
    testWidgets('a mentee as the API sends one (no headline): company, since when, next session', (tester) async {
      final w = mentorOverviewWorld();
      Map<String, Object?> asSent(Map<String, Object?> pairing, CastMember m, {String? company}) => {
        ...pairing,
        'mentee': {
          'id': m.id,
          'firstName': m.firstName,
          'lastName': m.lastName,
          'avatarUrl': null,
          'title': null,
          'company': company == null ? null : {'name': company, 'logoUrl': null},
          'careerStage': null,
        },
      };
      w.roster = [asSent(w.roster[0], Cast.rahul, company: Cast.rahul.company), asSent(w.roster[1], Cast.hema)];
      await pumpOverview(tester, w);
      expect(find.text('${Cast.rahul.company} · Mentee since Sep 2026 · Next session 8 Dec'), findsOneWidget);
      expect(find.text('Mentee since Nov 2026'), findsOneWidget);
      final rahul = find.byKey(const ValueKey('roster-pair-rahul'));
      expect(find.descendant(of: rahul, matching: find.textContaining(Cast.rahul.role)), findsNothing);
    });
  });
}
