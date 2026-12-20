// Fix round 4, H2 (11 Dec 2026): My Mentoring's Overview against the website, from the second emulator check of 10 Dec
// (R2-1, R2-3, R2-5). Profile Completeness names only the first three missing items, under the website's lead line,
// and offers Improve Profile (`ReputationCard`); the switch, the empty Group Sessions and Get Featured read the
// website's own sentences; and the Reputation card ends without a hairline: on the Overview a rule closes a row of a
// list, never a card (the figures' rule is the documented exception). Only ICR's test personas and invented
// facility-management content.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show MentoringCard, QuietButton;

import 'helpers/mentoring_cast.dart';
import 'helpers/overview_world.dart';

/// What the API lists for a mentor profile with nothing but a photo (9%), in its order (`CHECKS` in the portal's
/// `mentor-dashboard.service.ts`).
const _tenMissing = [
  'Add your current role',
  'Describe how you mentor',
  'Add areas of expertise',
  'State your years of experience',
  'List your certifications',
  'Add conversation topics',
  'Say when you are free',
  'Add the languages you speak',
  'Add your work history',
  'Add your education',
];

/// The website's sentence under "Open to new mentees" (`mentorDesk.VisibilityCard.whenOff`), in every state.
const _whenOff =
    'When this option is turned off, members cannot find you in the directory or send you new requests. '
    'Existing mentorships will not be affected.';

/// The website's line under "No group sessions scheduled" (`mentorDesk.GroupSessionsCard.noneHint`).
const _noneHint = 'Share your expertise with multiple mentees at once, without affecting your 1:1 availability.';

/// The website's Get Featured blurb (`mentoring.MentoringOverview.featured.blurb`).
const _blurb = 'Appear at the top of mentor search results with a Featured badge for the duration of your promotion.';

/// Every Overview card but the figures, whose hairline under "Mentorship Overview" is the documented exception.
const _cards = [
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
];

Finder _inCard(String card, Finder f) => find.descendant(of: find.byKey(ValueKey(card)), matching: f);

Rect _rectOf(Element e) {
  final box = e.renderObject! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// How the Overview keys the rows of its lists: Needs You, Up Next, Mentees, Group Sessions, My Mentors, Development
/// Goals, My Plans, and the mentors in Recommended for You and Saved Mentors.
const _rowKeys = ['need-', 'up-next-', 'roster-', 'group-', 'my-mentor-', 'goal-', 'plan-', 'rail-mentor-'];

/// The row of a list that drew [rule]: the nearest [MentoringCard] above it, when its key is one of the Overview's
/// row keys ([_rowKeys]); null when the rule closes anything else, a block drawn as a keyed card included (F4R-6).
Widget? _rowOf(Element rule) {
  Widget? row;
  rule.visitAncestorElements((a) {
    if (a.widget is! MentoringCard) return true;
    final key = a.widget.key;
    if (key is ValueKey<String> && _rowKeys.any(key.value.startsWith)) row = a.widget;
    return false;
  });
  return row;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

/// The Improve Profile button in the Reputation card.
Finder _improve() =>
    find.ancestor(of: _inCard('overview-reputation', find.text('Improve Profile')), matching: find.byType(QuietButton));

void main() {
  useDesignClock();

  group("R2-1: Profile Completeness names the first three missing items under the website's lead line", () {
    testWidgets(
      'ten missing: "To strengthen your profile:", the first three in the API\'s order, then Improve Profile',
      (tester) async {
        final o = await pumpOverview(tester, mentorOverviewWorld()..missing = [..._tenMissing]);
        expect(_inCard('overview-reputation', find.text('Profile Completeness')), findsOneWidget);
        final lead = _inCard('overview-reputation', find.text('To strengthen your profile:'));
        expect(lead, findsOneWidget);
        final rows = [
          for (final m in _tenMissing.take(3)) _inCard('overview-reputation', find.byKey(ValueKey('missing-$m'))),
        ];
        for (final (i, row) in rows.indexed) {
          expect(row, findsOneWidget, reason: _tenMissing[i]);
        }
        for (final m in _tenMissing.skip(3)) {
          expect(find.byKey(ValueKey('missing-$m')), findsNothing, reason: '$m: three at most, as the website lists');
          expect(find.text(m), findsNothing, reason: m);
        }
        double top(Finder f) => tester.getTopLeft(f).dy;
        final bar = _inCard('overview-reputation', find.byType(LinearProgressIndicator));
        expect(top(lead), greaterThan(top(bar)), reason: 'the lead line sits under the bar');
        expect(top(lead), lessThan(top(rows.first)), reason: 'and over the first item');
        expect(top(rows[0]) < top(rows[1]) && top(rows[1]) < top(rows[2]), isTrue, reason: "the API's order");
        expect(_improve(), findsOneWidget);
        expect(find.text('Complete My Profile'), findsNothing);
        // Each line still opens the form that fixes it, and the button the editor.
        await _tap(tester, rows.first);
        await _tap(tester, _improve());
        expect(o.links.sites, ['/mentorship/become-a-mentor?fix=intro', '/mentorship/become-a-mentor']);
      },
    );

    testWidgets('two missing: both, under the same lead line', (tester) async {
      await pumpOverview(
        tester,
        mentorOverviewWorld()..missing = ['List your certifications', 'Add your work history'],
      );
      expect(_inCard('overview-reputation', find.text('To strengthen your profile:')), findsOneWidget);
      expect(find.byKey(const ValueKey('missing-List your certifications')), findsOneWidget);
      expect(find.byKey(const ValueKey('missing-Add your work history')), findsOneWidget);
      expect(_improve(), findsOneWidget);
    });

    testWidgets('nothing missing: no completeness at all, so no lead line and no button (owner, 14 Nov 2026)', (
      tester,
    ) async {
      await pumpOverview(tester, mentorOverviewWorld()..missing = []);
      expect(find.byKey(const ValueKey('overview-reputation')), findsOneWidget);
      for (final gone in ['Profile Completeness', 'To strengthen your profile:', 'Improve Profile']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
    });
  });

  group("R2-3: three sentences read as the website's", () {
    // One test a state: a second pump in the same test would keep the first Overview and its reads.
    for (final (status, discoverable, line) in [
      ('APPROVED', true, 'Visible to all ICR members'),
      ('APPROVED', false, 'Hidden from the directory'),
      ('PAUSED', true, 'Paused'),
    ]) {
      testWidgets(
        'under Open to New Mentees, $status${discoverable ? '' : ' and hidden'}: the website\'s one sentence',
        (tester) async {
          await pumpOverview(
            tester,
            mentorOverviewWorld()
              ..status = status
              ..discoverable = discoverable,
          );
          expect(tester.widget<Text>(find.byKey(const ValueKey('listing-line'))).data, line);
          expect(_inCard('overview-open-switch', find.text(_whenOff)), findsOneWidget);
          for (final old in [
            'Members can find you and ask for mentoring.',
            'Turned on.',
            'Turned off. New members cannot find you. Current mentees are not affected.',
          ]) {
            expect(find.text(old), findsNothing, reason: old);
          }
        },
      );
    }

    testWidgets('Group Sessions with none ahead: the website\'s hint under No Group Sessions Scheduled', (
      tester,
    ) async {
      await pumpOverview(tester, mentorOverviewWorld()..hosted = []);
      expect(_inCard('overview-groups', find.text('No Group Sessions Scheduled')), findsOneWidget);
      expect(_inCard('overview-groups', find.text(_noneHint)), findsOneWidget);
      expect(find.textContaining('several mentees at once'), findsNothing);
    });

    testWidgets("Get Featured: the website's blurb, then the price", (tester) async {
      await pumpOverview(tester, mentorOverviewWorld());
      final body = _inCard('overview-featured', find.textContaining(_blurb));
      expect(body, findsOneWidget);
      expect(tester.widget<Text>(body).data, startsWith(_blurb), reason: 'the blurb leads, the price follows');
      expect(find.textContaining('while the promotion runs'), findsNothing);
    });
  });

  group('R2-5: the Reputation card ends without a hairline; on the Overview a rule closes a row, never a card', () {
    for (final (name, world) in [
      ('a mentor with ten items missing', () => mentorOverviewWorld()..missing = [..._tenMissing]),
      ('someone on both sides, one item missing', bothOverviewWorld),
    ]) {
      testWidgets('$name: Reputation has no rule and ends at Improve Profile; no card closes on a block\'s rule', (
        tester,
      ) async {
        await pumpOverview(tester, world());
        expect(find.text('Profile Completeness'), findsOneWidget, reason: 'the completeness is drawn');
        expect(_inCard('overview-reputation', find.byType(Divider)), findsNothing, reason: 'no rule in the card');
        expect(
          tester.getRect(find.byKey(const ValueKey('overview-reputation'))).bottom,
          moreOrLessEquals(tester.getRect(_improve()).bottom, epsilon: 0.5),
          reason: 'the card ends at its button, as Group Sessions ends at Create a Group Session',
        );
        // Anywhere else a hairline at a card's foot is only ever its last row's own: the app closes each row of a list
        // with one (`MentoringCard`, every row keyed), where the website rules between rows. Never a block's, as the
        // completeness block's was.
        var checked = 0;
        for (final card in _cards) {
          final f = find.byKey(ValueKey(card));
          if (f.evaluate().isEmpty) continue;
          checked++;
          final foot = tester.getRect(f).bottom;
          for (final rule in find.descendant(of: f, matching: find.byType(Divider)).evaluate()) {
            if (_rectOf(rule).bottom < foot - 0.5) continue;
            expect(_rowOf(rule), isNotNull, reason: '$card closes on a hairline that is no row\'s');
          }
        }
        expect(checked, greaterThan(5), reason: 'the cards were there to check');
      });
    }
  });
}
