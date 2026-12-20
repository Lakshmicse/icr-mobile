// My Mentoring's Overview cards against the website (the round-one review of 10 Dec 2026): Get Featured leaves the app
// for the website's checkout, the listing says until when only while the mentor is listed, Edit Public Profile is
// offered where the website offers it, a mentor with no profile is not a link, a paid call says who it is with in the
// website's words, and the rating's stars are filled to the tenth as the website draws them. Only ICR's test personas.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart' show appMentorshipLinks;
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/core/util/links.dart' show SiteRoutes;
import 'package:icr_mobile/features/mentorship_my/hub/overview_tab.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_links.dart';
import 'package:provider/provider.dart';

import 'helpers/mentoring_cast.dart';
import 'helpers/overview_world.dart';

/// A mentor's Overview world whose readiness says until when the listing runs (12 Mar 2028), with the rating the test
/// sets.
class _World extends OverviewWorld {
  _World() : super(mentor: true);

  double rating = 4.8;

  @override
  Map<String, Object?> get dashboard {
    final d = super.dashboard;
    return {
      ...d,
      'profile': {...(d['profile']! as Map<String, Object?>), 'rating': rating},
    };
  }

  @override
  Map<String, Reply> routes() => {
    ...super.routes(),
    'GET /mentorship/mentors/me/readiness': (_) => {
      'profileComplete': true,
      'conductAccepted': true,
      'trainingComplete': true,
      'canSubmit': true,
      'blockers': <String>[],
      'approvalExpiresAt': iso(DateTime(2028, 3, 12, 10)),
      'renewalDue': false,
    },
  };
}

/// Aarav's mentor side (`overviewMentorSide`), his profile in [status].
_World _mentor({String status = 'APPROVED', bool discoverable = true, double rating = 4.8}) => _World()
  ..also(overviewMentorSide)
  ..status = status
  ..discoverable = discoverable
  ..rating = rating;

Finder _inCard(String card, Finder f) => find.descendant(of: find.byKey(ValueKey(card)), matching: f);

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

/// Whether anything between [f] and the widget keyed [until] answers a tap (an [InkWell] with an `onTap`), or reads
/// as a button ([Semantics] with `button: true`).
({bool tappable, bool button}) _reach(WidgetTester tester, Finder f, Key until) {
  var tappable = false;
  var button = false;
  tester.element(f).visitAncestorElements((a) {
    final w = a.widget;
    if (w.key == until) return false;
    if (w is InkWell && w.onTap != null) tappable = true;
    if (w is Semantics && w.properties.button == true) button = true;
    return true;
  });
  return (tappable: tappable, button: button);
}

/// Whether [e] sits inside a star drawn only partly filled (an [Align] with a `widthFactor`).
bool _inPart(Element e) {
  var part = false;
  e.visitAncestorElements((a) {
    final w = a.widget;
    if (w is Align && w.widthFactor != null) {
      part = true;
      return false;
    }
    return w.key != const ValueKey('overview-reputation');
  });
  return part;
}

/// The Reputation card's whole stars of [glyph]: the filled ones a rating has fully earned, or the empty ones.
int _whole(IconData glyph) =>
    _inCard('overview-reputation', find.byIcon(glyph)).evaluate().where((e) => !_inPart(e)).length;

/// How much of the one partly earned star is filled, from the left; null when every star is whole.
double? _partial(WidgetTester tester) {
  final parts = _inCard('overview-reputation', find.byWidgetPredicate((w) => w is Align && w.widthFactor != null));
  final found = parts.evaluate().toList();
  if (found.isEmpty) return null;
  expect(found, hasLength(1), reason: 'one star at most is partly filled');
  return (found.single.widget as Align).widthFactor;
}

void main() {
  useDesignClock();

  group("Get Featured is paid for on the website: the phone's browser opens it, never the app's own screen", () {
    // The app has a screen of its own for /mentorship/my (it opens My Mentoring again): here for every page.
    final asked = <Uri>[];
    setUp(() {
      asked.clear();
      SiteRoutes.resolver = (uri) {
        asked.add(uri);
        return (context) async {};
      };
    });
    tearDown(() => SiteRoutes.resolver = null);

    testWidgets('the default payment link hands the website page to the browser and asks the app for no screen', (
      tester,
    ) async {
      final urls = launches(tester);
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) {
                context = c;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      // Unwired, the fallback with no links above a screen, and the app's own: none sets a payment link of its own.
      for (final links in [const MentorshipLinks(), MentorshipLinks.inApp, appMentorshipLinks]) {
        await links.openPayment(context, '/mentorship/my');
      }
      expect(asked, isEmpty, reason: 'the in-app route for the address is never asked');
      final page = AppConfig.sitePage('/mentorship/my').toString();
      expect(urls, [page, page, page]);
    });

    testWidgets(
      "Get Featured on the Overview, under the app's links, opens the website's My Mentoring in the browser",
      (tester) async {
        final urls = launches(tester);
        final w = _mentor();
        phone(tester, height: 14000);
        await pumpApp(
          tester,
          Provider<ApiClient>.value(
            value: FakeApi(w.routes()).client(),
            child: Provider<MentorshipLinks>.value(
              value: appMentorshipLinks,
              child: Scaffold(
                body: MentoringOverviewTab(
                  actsAsMentor: true,
                  actsAsMentee: false,
                  onOpenTab: (tab, {sub, section, focus}) {},
                ),
              ),
            ),
          ),
        );
        final button = _inCard('overview-featured', find.text('Get Featured')).last;
        await _tap(tester, button);
        expect(asked, isEmpty, reason: 'My Mentoring is not opened again over itself');
        expect(urls, [AppConfig.sitePage('/mentorship/my').toString()]);
      },
    );
  });

  group('Directory Listing says until when only while the mentor is listed (the website shows no date at all)', () {
    testWidgets('listed: the date under "Visible to all ICR members"', (tester) async {
      await pumpOverview(tester, _mentor());
      expect(tester.widget<Text>(find.byKey(const ValueKey('listing-line'))).data, 'Visible to all ICR members');
      expect(_inCard('overview-listing', find.text('Listed until 12 Mar 2028')), findsOneWidget);
    });

    // One test a state: a second pump in the same test would keep the first Overview and its reads.
    for (final (status, discoverable, line) in [
      ('APPROVED', false, 'Hidden from the directory'),
      ('PAUSED', true, 'Paused'),
      ('PENDING', true, 'Being Checked'),
      ('DRAFT', true, 'Draft'),
    ]) {
      testWidgets('"$line" ($status): no date beside a line that says the mentor is not listed', (tester) async {
        await pumpOverview(tester, _mentor(status: status, discoverable: discoverable));
        expect(tester.widget<Text>(find.byKey(const ValueKey('listing-line'))).data, line);
        expect(_inCard('overview-listing', find.textContaining('Listed until')), findsNothing);
      });
    }
  });

  group('Edit Public Profile only where the website offers it, beside the switch', () {
    for (final status in ['DRAFT', 'PENDING', 'REJECTED']) {
      testWidgets('$status: no Edit Public Profile, no switch, no View as Member', (tester) async {
        await pumpOverview(tester, _mentor(status: status));
        expect(_inCard('overview-listing', find.text('Edit Public Profile')), findsNothing);
        expect(_inCard('overview-listing', find.text('View as Member')), findsNothing);
        expect(find.byKey(const ValueKey('overview-open-switch')), findsNothing);
        // A draft keeps the one way to its form, the callout's Finish.
        expect(_inCard('overview-listing', find.text('Finish')), status == 'DRAFT' ? findsOneWidget : findsNothing);
      });
    }

    for (final (status, discoverable) in [('APPROVED', true), ('APPROVED', false), ('PAUSED', true)]) {
      testWidgets('$status${discoverable ? '' : ', hidden'}: Edit Public Profile under the switch', (tester) async {
        await pumpOverview(tester, _mentor(status: status, discoverable: discoverable));
        expect(find.byKey(const ValueKey('overview-open-switch')), findsOneWidget);
        expect(_inCard('overview-listing', find.text('Edit Public Profile')), findsOneWidget);
      });
    }

    testWidgets('it opens My Mentor Profile', (tester) async {
      final o = await pumpOverview(tester, _mentor());
      await _tap(tester, _inCard('overview-listing', find.text('Edit Public Profile')));
      expect(o.links.sites, ['/mentorship/become-a-mentor']);
    });
  });

  group('My Mentors: the mentor opens their profile, and one the API sends without a profile is plain words', () {
    testWidgets('with a profile the name opens it, as a button', (tester) async {
      final o = await pumpOverview(tester, menteeOverviewWorld());
      const row = ValueKey('my-mentor-pair-aarav');
      final name = find.descendant(of: find.byKey(row), matching: find.text('Aarav Khanna'));
      expect(_reach(tester, name, row), (tappable: true, button: true));
      await _tap(tester, name);
      expect(o.links.opened, ['mentor:${Cast.aarav.mentorProfileId}']);
    });

    testWidgets('without one nothing is offered: no tap, no button, no profile opened for an empty id', (tester) async {
      final w = menteeOverviewWorld();
      (w.pairings.single['mentor']! as Map<String, Object?>)['mentorProfileId'] = null;
      final o = await pumpOverview(tester, w);
      const row = ValueKey('my-mentor-pair-aarav');
      final name = find.descendant(of: find.byKey(row), matching: find.text('Aarav Khanna'));
      expect(name, findsOneWidget);
      expect(_reach(tester, name, row), (tappable: false, button: false));
      await _tap(tester, name);
      expect(o.links.opened, isEmpty);
      // The row's own ways on are still there.
      await _tap(tester, find.byKey(const ValueKey('my-mentor-open-pair-aarav')));
      expect(o.links.sites, ['/mentorship/my/pair-aarav']);
    });
  });

  group('Up Next: a paid call leads with its title, then who it is with in the website\'s words', () {
    testWidgets('"1:1 session with Vivek Vendor" under "Chiller Plant Efficiency Review", in sentence case', (
      tester,
    ) async {
      await pumpOverview(tester, _mentor());
      Finder inCall(String text) =>
          find.descendant(of: find.byKey(const ValueKey('up-next-paid-bk-vivek')), matching: find.text(text));
      expect(inCall('Chiller Plant Efficiency Review'), findsOneWidget);
      expect(inCall('1:1 session with Vivek Vendor'), findsOneWidget);
      expect(inCall('with Vivek Vendor'), findsNothing);
      // A pairing session has no title of its own: the person leads it, as before.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('up-next-s-rahul')),
          matching: find.text('1:1 Session with Rahul Recruiter'),
        ),
        findsOneWidget,
      );
    });
  });

  group("Reputation: the stars are filled to the tenth, as the website's Rating (precision 0.1) draws them", () {
    testWidgets('4.6 is four stars and three fifths of the fifth, never five full stars', (tester) async {
      await pumpOverview(tester, _mentor(rating: 4.6));
      expect(_inCard('overview-reputation', find.text('4.6')), findsOneWidget);
      expect(_whole(Icons.star_rounded), 4);
      expect(_partial(tester), moreOrLessEquals(0.6, epsilon: 1e-9));
    });

    testWidgets('4.4 fills two fifths of the fifth star, where rounding left it empty', (tester) async {
      await pumpOverview(tester, _mentor(rating: 4.4));
      expect(_whole(Icons.star_rounded), 4);
      expect(_partial(tester), moreOrLessEquals(0.4, epsilon: 1e-9));
    });

    testWidgets('a whole rating has no part star: 4.0 is four full stars and an empty one', (tester) async {
      await pumpOverview(tester, _mentor(rating: 4));
      expect(_whole(Icons.star_rounded), 4);
      expect(_whole(Icons.star_outline_rounded), 1);
      expect(_partial(tester), isNull);
    });

    testWidgets('4.96 is rounded to the tenth first, as the website rounds it: five full stars beside "5.0"', (
      tester,
    ) async {
      await pumpOverview(tester, _mentor(rating: 4.96));
      expect(_inCard('overview-reputation', find.text('5.0')), findsOneWidget);
      expect(_whole(Icons.star_rounded), 5);
      expect(_whole(Icons.star_outline_rounded), 0);
      expect(_partial(tester), isNull);
    });
  });
}
