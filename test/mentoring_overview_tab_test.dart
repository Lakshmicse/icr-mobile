// My Mentoring's Overview tab (owner, 10 Dec 2026): the website's Overview for the sides the member holds, in its
// order, in one column; every link opens the tab or the page the website opens.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/pairing_forms.dart' show MeetingLinkForm;

import 'helpers/mentoring_cast.dart';
import 'helpers/overview_world.dart';

const _allCards = [
  'overview-figures',
  'overview-needs',
  'overview-up-next',
  'overview-roster',
  'overview-my-mentors',
  'overview-goals',
  'overview-listing',
  'overview-reputation',
  'overview-plans',
  'overview-recommended',
  'overview-matching',
  'overview-saved',
  'overview-groups',
  'overview-featured',
  'overview-first-visit',
];

/// The cards drawn, top to bottom.
List<String> _cards(WidgetTester tester) {
  final shown = [
    for (final k in _allCards)
      if (find.byKey(ValueKey(k)).evaluate().isNotEmpty) k,
  ];
  shown.sort((a, b) => _top(tester, a).compareTo(_top(tester, b)));
  return shown;
}

double _top(WidgetTester tester, String key) => tester.getTopLeft(find.byKey(ValueKey(key)).first).dy;

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

void main() {
  useDesignClock();

  group('the cards for the sides the member holds, in the website order', () {
    testWidgets('a mentee: figures, needs, up next, my mentors, goals, then matching, plans, recommended, saved', (
      tester,
    ) async {
      await pumpOverview(tester, menteeOverviewWorld());
      expect(_cards(tester), [
        'overview-figures',
        'overview-needs',
        'overview-up-next',
        'overview-my-mentors',
        'overview-goals',
        'overview-matching',
        'overview-plans',
        'overview-recommended',
        'overview-saved',
      ]);
      for (final label in ['Active Mentors', 'Sessions Completed', 'Goals Achieved', 'Next Session']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Wed 9'), findsOneWidget);
      expect(find.text('4:00 PM · with Aarav'), findsOneWidget);
      expect(find.text('1 request pending'), findsOneWidget);
      expect(find.text('3h with your mentors'), findsOneWidget);
      expect(find.text('/ 2'), findsOneWidget);
      // Needs You: the time proposed, then the programme ending; who the member waits on; nothing to pay.
      expect(find.text('Aarav Khanna proposed a session'), findsOneWidget);
      expect(find.text('4 paid sessions left with Aarav Khanna'), findsOneWidget);
      expect(find.text('Waiting on Rahul Recruiter to answer your request'), findsOneWidget);
      expect(find.text('Nothing to pay'), findsOneWidget);
      expect(find.text('As Mentee'), findsNothing);
      // My Mentors: the programme leads, its sessions used, the next session with its day and time.
      expect(find.text('Vendor Governance Programme'), findsWidgets);
      expect(find.text('2 of 6'), findsOneWidget);
      expect(find.textContaining('Next: Wed 9 Dec, 4:00 PM'), findsOneWidget);
      // Goals: open first, the achieved one with its pill.
      expect(find.text('1 of 2 Achieved'), findsOneWidget);
      expect(_top(tester, 'goal-g-open') < _top(tester, 'goal-g-done'), isTrue);
      // The matching profile: four of the six signals.
      expect(find.text('67%'), findsOneWidget);
      expect(find.text('4 of 6 mentor matching criteria completed'), findsOneWidget);
      expect(find.text('• Target Certification'), findsOneWidget);
      expect(find.text('• Mobile Number'), findsOneWidget);
      expect(find.text('91% Match'), findsOneWidget);
      expect(find.text('Bhavna Buyer'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('a mentor: figures, needs, up next, mentees, then listing, reputation, group sessions, featured', (
      tester,
    ) async {
      await pumpOverview(tester, mentorOverviewWorld());
      expect(_cards(tester), [
        'overview-figures',
        'overview-needs',
        'overview-up-next',
        'overview-roster',
        'overview-listing',
        'overview-reputation',
        'overview-groups',
        'overview-featured',
      ]);
      for (final label in ['Active Mentees', 'Pending Requests', 'Sessions This Month', 'Average Rating']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Oldest waiting 3 days ago'), findsOneWidget);
      expect(find.text('1 hour of mentoring completed'), findsOneWidget);
      expect(find.text('Based on 12 reviews'), findsOneWidget);
      // Needs You: the problem first, the request by its deadline, the notes last.
      expect(_top(tester, 'need-mentor-issue:p-issue') < _top(tester, 'need-mentor-preq:r-bina'), isTrue);
      expect(_top(tester, 'need-mentor-preq:r-bina') < _top(tester, 'need-mentor-notes'), isTrue);
      expect(find.text('Session Notes Pending (1)'), findsOneWidget);
      // Up Next: the session without a link offers one; the paid call has its title and the mentee's name.
      expect(find.text('1:1 Session with Rahul Recruiter'), findsOneWidget);
      expect(find.byKey(const ValueKey('up-next-link-s-rahul')), findsOneWidget);
      expect(find.text('Chiller Plant Efficiency Review'), findsOneWidget);
      expect(find.text('1:1 session with Vivek Vendor'), findsOneWidget);
      // Mentees: a paid term's progress, and someone with no session yet.
      expect(find.text('2 of 6'), findsOneWidget);
      expect(find.text('No sessions yet'), findsOneWidget);
      expect(find.textContaining('Next session 8 Dec'), findsOneWidget);
      // The listing, the rating, the group session ahead and the draft, the placement.
      expect(find.text('Visible to all ICR members'), findsOneWidget);
      expect(find.text('Open to New Mentees'), findsOneWidget);
      expect(find.text('4.8'), findsWidgets);
      expect(find.text('Average rating · based on 12 reviews'), findsOneWidget);
      expect(find.text('80%'), findsOneWidget);
      expect(find.text('Energy Audits for Mid-Size Offices'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Get Featured'), findsWidgets);
      expect(find.textContaining('per month + GST'), findsOneWidget);
    });

    testWidgets('both sides: the four shared figures, side pills, the mentee rail after the listing, no group card', (
      tester,
    ) async {
      await pumpOverview(tester, bothOverviewWorld());
      expect(_cards(tester), [
        'overview-figures',
        'overview-needs',
        'overview-up-next',
        'overview-roster',
        'overview-my-mentors',
        'overview-goals',
        'overview-listing',
        'overview-reputation',
        'overview-plans',
        'overview-matching',
        'overview-featured',
      ]);
      for (final label in ['Active Mentees', 'Active Mentors', 'Sessions This Month', 'Next Session']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('1h given · 0m received'), findsOneWidget);
      expect(find.text('Tue 8'), findsOneWidget);
      expect(find.text('As Mentor'), findsWidgets);
      expect(find.text('As Mentee'), findsWidgets);
    });

    testWidgets('a member with no mentor and no mentees: the guide to a first mentor', (tester) async {
      final w = OverviewWorld(mentee: true)..recommended = menteeOverviewWorld().recommended;
      final o = await pumpOverview(tester, w);
      // The guide holds the recommended mentors and the matching profile.
      expect(_cards(tester).toSet(), {'overview-first-visit', 'overview-recommended', 'overview-matching'});
      expect(_top(tester, 'overview-recommended') < _top(tester, 'overview-matching'), isTrue);
      expect(find.byKey(const ValueKey('overview-figures')), findsNothing);
      expect(find.byKey(const ValueKey('overview-up-next')), findsNothing);
      expect(find.text('Start My Mentoring'), findsOneWidget);
      expect(find.text('Step 1 of 4'), findsOneWidget);
      expect(find.text('of 2 free requests in use'), findsOneWidget);
      expect(find.text('Not Ready for 1:1?'), findsOneWidget);
      expect(find.byKey(const ValueKey('step-requests')), findsNothing);

      await _tap(tester, find.byKey(const ValueKey('step-goals')));
      await _tap(tester, find.byKey(const ValueKey('step-browse')));
      await _tap(tester, find.byKey(const ValueKey('see-group-sessions')));
      // Career Plus is a link inside its sentence, as the website writes it.
      await tester.ensureVisible(find.byKey(const ValueKey('career-plus')));
      await tester.pump();
      await tester.tapOnText(find.textRange.ofSubstring('Career Plus'));
      await settle(tester);
      expect(o.tabs, ['tab:purchases/goals']);
      // The directory is the links' own way in (a workspace's tab where it has one, OV-7), never a page of its own.
      expect(o.links.opened, ['directory']);
      expect(o.links.sites, ['/mentorship/groups', '/career/plans']);
    });

    testWidgets('the guide moves on: goals half done and a request sent is step four, with the requests', (
      tester,
    ) async {
      final w = OverviewWorld(mentee: true)
        ..intent = menteeOverviewWorld().intent
        ..sent = [incomingRequestJson('r-out', mentee: Cast.pooja, mentor: Cast.rahul)];
      final o = await pumpOverview(tester, w);
      expect(find.text('Step 4 of 4'), findsOneWidget);
      expect(find.byKey(const ValueKey('step-goals')), findsNothing);
      expect(find.text('Waiting on Rahul Recruiter to answer your request'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('step-requests')));
      expect(o.tabs, ['tab:purchases/requests']);
    });
  });

  group('loading and failing', () {
    testWidgets('a spinner while the dashboard is read, and no card', (tester) async {
      await pumpOverview(tester, mentorOverviewWorld(), settled: false);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      for (final k in _allCards) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
      }
      await settle(tester);
      expect(find.byKey(const ValueKey('overview-figures')), findsOneWidget);
    });

    testWidgets('a mentor whose dashboard fails keeps every other card, and one line says so with Try Again', (
      tester,
    ) async {
      final w = mentorOverviewWorld()..dashboardDown = true;
      final o = await pumpOverview(tester, w);
      // The website draws its Overview without the dashboard: only the cards that need it stay out (OV-5).
      expect(find.text('Unable to Load My Mentoring'), findsNothing);
      expect(find.byKey(const ValueKey('overview-dashboard-note')), findsOneWidget);
      expect(find.text('Unable to load your figures and listing.'), findsOneWidget);
      for (final k in ['overview-needs', 'overview-up-next', 'overview-roster', 'overview-groups']) {
        expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
      }
      for (final k in ['overview-figures', 'overview-listing', 'overview-reputation', 'overview-featured']) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
      }
      expect(_top(tester, 'overview-dashboard-note') < _top(tester, 'overview-needs'), isTrue, reason: 'first');

      w.dashboardDown = false;
      await _tap(tester, find.byKey(const ValueKey('overview-dashboard-retry')));
      expect(o.api.count('GET /mentorship/mentors/me/dashboard'), 2);
      expect(find.byKey(const ValueKey('overview-dashboard-note')), findsNothing);
      for (final k in ['overview-figures', 'overview-listing', 'overview-reputation', 'overview-needs']) {
        expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
      }
    });

    testWidgets('a mentee whose mentorships cannot be read is told so', (tester) async {
      final w = menteeOverviewWorld()..pairingsDown = true;
      await pumpOverview(tester, w);
      expect(find.text('Unable to Load My Mentoring'), findsOneWidget);
      expect(find.text('Pairings are down.'), findsOneWidget);
      w.pairingsDown = false;
      await _tap(tester, find.text('Try Again'));
      expect(find.byKey(const ValueKey('overview-my-mentors')), findsOneWidget);
    });
  });

  group('Needs You', () {
    testWidgets('both sides in one list: the problem first, then the soonest, five, then Show More and Fewer', (
      tester,
    ) async {
      await pumpOverview(tester, bothOverviewWorld());
      final order = [
        'need-mentor-issue:p-issue',
        'need-pay-p-pay',
        'need-proposed-s-proposed',
        'need-mentor-preq:r-bina',
        'need-plan-ending-t-mine',
      ];
      for (var i = 1; i < order.length; i++) {
        expect(_top(tester, order[i - 1]) < _top(tester, order[i]), isTrue, reason: '${order[i - 1]} > ${order[i]}');
      }
      expect(find.byKey(const ValueKey('need-mentor-notes')), findsNothing);
      expect(find.text('Show 1 More'), findsOneWidget);
      expect(find.text('Payment due for your session with Chetan CompanyAdmin'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('needs-more')));
      expect(find.byKey(const ValueKey('need-mentor-notes')), findsOneWidget);
      expect(_top(tester, 'need-plan-ending-t-mine') < _top(tester, 'need-mentor-notes'), isTrue);
      expect(find.text('Show Fewer'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('needs-more')));
      expect(find.byKey(const ValueKey('need-mentor-notes')), findsNothing);
    });

    testWidgets('a mentee with nothing waiting sees no card; a mentor with nothing waiting is told so', (tester) async {
      final mentee = menteeOverviewWorld()
        ..awaiting = []
        ..terms = []
        ..sent = [];
      await pumpOverview(tester, mentee);
      expect(find.byKey(const ValueKey('overview-needs')), findsNothing);

      final mentor = mentorOverviewWorld()
        ..incoming = []
        ..sold = []
        ..window = [];
      // A new tab over the mentor's world, not the first one's state kept by the framework.
      await tester.pumpWidget(const SizedBox());
      await pumpOverview(tester, mentor);
      expect(find.byKey(const ValueKey('overview-needs')), findsOneWidget);
      expect(find.text('Nothing waiting on you.'), findsOneWidget);
      expect(find.text('No pending mentoring requests'), findsOneWidget);
      expect(find.text('All session notes are up to date'), findsOneWidget);
    });

    testWidgets('each row opens where it is answered', (tester) async {
      final o = await pumpOverview(tester, bothOverviewWorld());
      await _tap(tester, find.byKey(const ValueKey('need-action-mentor-preq:r-bina')));
      await _tap(tester, find.byKey(const ValueKey('need-action-proposed-s-proposed')));
      await _tap(tester, find.byKey(const ValueKey('need-action-pay-p-pay')));
      // Pay Now opens Mentoring Sessions in the page, the purchase ringed (OV-2): not a second My Mentoring.
      expect(o.tabs, ['tab:work#r-bina', 'tab:purchases#p-pay']);
      expect(o.links.sites, ['/mentorship/my/pair-chetan?session=s-proposed']);
    });
  });

  group('links open the tab or the page the website opens', () {
    testWidgets('the mentor cards', (tester) async {
      final o = await pumpOverview(tester, mentorOverviewWorld());
      await _tap(tester, find.text('View Calendar'));
      await _tap(tester, find.text('Show All Mentees'));
      await _tap(tester, find.text('Manage'));
      await _tap(tester, find.byKey(const ValueKey('up-next-details-paid-bk-vivek')));
      await _tap(tester, find.byKey(const ValueKey('up-next-edit-link-paid-bk-vivek')));
      expect(o.tabs, ['tab:calendar', 'tab:work/mentees', 'tab:settings', 'tab:work#p-vivek', 'tab:work#p-vivek']);

      await _tap(tester, find.byKey(const ValueKey('roster-pair-hema')));
      await _tap(tester, find.byKey(const ValueKey('up-next-details-s-rahul')));
      await _tap(tester, find.text('Edit Public Profile'));
      await _tap(tester, find.byKey(const ValueKey('group-g-energy')));
      await _tap(tester, find.text('Get Featured').last);
      expect(o.links.sites, [
        '/mentorship/my/pair-hema',
        '/mentorship/my/pair-rahul',
        '/mentorship/become-a-mentor',
        '/mentorship/groups/g-energy',
      ]);
      // Get Featured is paid for on the website's My Mentoring, through the payment link (the phone's browser), never
      // through openSite, which inside the page would only switch it to the Overview: not in the sites above (T9).
      expect(o.links.payments, ['/mentorship/my']);
      await _tap(tester, find.text('View as Member'));
      expect(o.links.opened, ['mentor:${Cast.aarav.mentorProfileId}']);
    });

    testWidgets('the mentee cards', (tester) async {
      final o = await pumpOverview(tester, menteeOverviewWorld());
      await _tap(tester, find.byKey(const ValueKey('my-mentor-open-pair-aarav')));
      await _tap(tester, find.byKey(const ValueKey('goal-g-open')));
      await _tap(tester, find.text('Find Another'));
      await _tap(tester, find.text('Browse All Mentors'));
      expect(o.links.sites, ['/mentorship/my/pair-aarav', '/mentorship/my/pair-aarav']);
      expect(o.links.opened, ['directory', 'directory'], reason: 'Find Another and Browse All Mentors (OV-7)');
      await _tap(tester, find.byKey(const ValueKey('matching-goals')));
      await _tap(tester, find.text('See Mentoring Sessions'));
      await _tap(tester, find.text('See All Saved'));
      expect(o.tabs, ['tab:purchases/goals', 'tab:purchases', 'tab:saved']);

      await _tap(tester, find.byKey(ValueKey('rail-mentor-${Cast.rahul.mentorProfileId}')));
      await _tap(tester, find.byKey(const ValueKey('my-mentor-message-pair-aarav')));
      expect(o.links.opened, [
        'directory',
        'directory',
        'mentor:${Cast.rahul.mentorProfileId}',
        'conversation:conv-aarav',
      ]);
    });

    testWidgets('the mentor adds the link to a session from Up Next', (tester) async {
      await pumpOverview(tester, mentorOverviewWorld());
      await _tap(tester, find.byKey(const ValueKey('up-next-link-s-rahul')));
      expect(find.byType(MeetingLinkForm), findsOneWidget);
    });

    testWidgets('an in-person session asks for no meeting link, as the website leaves it', (tester) async {
      final w = mentorOverviewWorld();
      w.upcoming = [
        ...w.upcoming,
        rangeSessionJson(
          's-walk',
          at: designDay(9, 10),
          mentorshipId: 'pair-hema',
          counterpart: Cast.hema,
          mode: 'IN_PERSON',
          link: null,
        ),
      ];
      await pumpOverview(tester, w);
      final walk = find.byKey(const ValueKey('up-next-s-walk'));
      expect(walk, findsOneWidget);
      expect(find.byKey(const ValueKey('up-next-link-s-walk')), findsNothing);
      expect(find.descendant(of: walk, matching: find.text('Link not shared yet')), findsNothing);
      // A video session without a link still asks for one.
      expect(find.byKey(const ValueKey('up-next-link-s-rahul')), findsOneWidget);
    });

    testWidgets('the reviews the mentor received open from the reputation card', (tester) async {
      final w = mentorOverviewWorld();
      final o = await pumpOverview(tester, w);
      o.api.routes['GET /mentorship/mentors/${Cast.aarav.mentorProfileId}/feedback'] = (_) => [
        {'id': 'fb-1', 'rating': 5, 'comment': 'Clear and practical.', 'createdAt': iso(designDay(2, 10))},
      ];
      o.api.routes['GET /mentor-services/mine'] = (_) => {'optedIn': true, 'services': const <Object>[]};
      await _tap(tester, find.text('See My Reviews'));
      expect(find.text('My Reviews'), findsOneWidget);
      expect(find.text('FROM MY MENTEES'), findsOneWidget);
      expect(find.byKey(const ValueKey('fb-fb-1')), findsOneWidget);
      expect(find.text('Clear and practical.'), findsOneWidget);
    });
  });
}
