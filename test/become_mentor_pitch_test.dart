/// "Become a Mentor", the pitch page (MENT-3): the website's `/become-a-mentor` (`BecomeMentorLanding` on c6714477),
/// its sections in order and in its words, the three public reads it makes, where its buttons go, and that a failed or
/// empty read only leaves its section out.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/title_bar.dart' show BellButton, TitleBar;
import 'package:icr_mobile/features/become_mentor/become_mentor_screen.dart' show BecomeMentorScreen;
import 'package:icr_mobile/features/become_mentor/pitch/become_mentor_pitch_screen.dart';
import 'package:icr_mobile/features/become_mentor/pitch/pitch_content.dart';
import 'package:icr_mobile/features/become_mentor/pitch/pitch_models.dart';
import 'package:icr_mobile/features/become_mentor/pitch/pitch_repository.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'mentoring_fakes.dart';

Map<String, Object?> _mentor(
  String id,
  String first,
  String last, {
  double rating = 0,
  int ratingCount = 0,
  String? city,
  String? headline,
  List<String> certifications = const [],
  List<String> competencies = const [],
}) => {
  'id': id,
  'user': {'id': 'u-$id', 'firstName': first, 'lastName': last, 'avatarUrl': null},
  'headline': headline,
  'competencies': competencies,
  'certifications': certifications,
  'city': city,
  'rating': rating,
  'ratingCount': ratingCount,
};

Map<String, Object?> _stats({int listed = 1234}) => {
  'listedMentors': listed,
  'competencies': 18,
  'cities': 9,
  'mentorshipsCompleted': 40,
  'chapters': 3,
  'councils': 2,
};

final _quotes = [
  {
    'id': 'q1',
    'authorName': 'Kiran Rao',
    'authorTitle': 'Head of Facilities',
    'avatarUrl': null,
    'quote': 'My first mentee now runs a campus of her own.',
    'mentorProfileId': 'm1',
  },
];

FakeApi _api({Reply? stats, Reply? mentors, Reply? quotes}) => FakeApi({
  'GET /mentorship/public-stats': stats ?? (_) => _stats(),
  'GET /mentorship/mentors':
      mentors ??
      (_) => {
        'data': [
          _mentor(
            'm1',
            'Kiran',
            'Rao',
            rating: 4.8,
            ratingCount: 12,
            city: 'Bengaluru',
            headline: 'Head of Facilities at Prestige Group',
            certifications: ['CFM', 'FMP', 'SFP'],
            competencies: ['Energy', 'Safety', 'Budgets'],
          ),
          _mentor('m2', 'Asha', 'Menon', city: 'Pune', headline: 'Workplace lead'),
        ],
        'meta': {'total': 2},
      },
  'GET /mentorship/testimonials': quotes ?? (_) => _quotes,
});

/// The page on a tall phone, so every section is built at once ([height] in physical pixels at 2x).
Future<(FakeApi, LinkRecorder, List<String>)> _pump(WidgetTester tester, FakeApi api, {double height = 12000}) async {
  phone(tester, height: height);
  final rec = LinkRecorder();
  final become = <String>[];
  await pumpApp(
    tester,
    BecomeMentorPitchScreen(
      repository: MentorPitchRepository(api: api.client()),
      links: rec.links,
      onBecomeMentor: (_) => become.add('form'),
    ),
  );
  return (api, rec, become);
}

Finder _key(String k) => find.byKey(ValueKey(k));

double _top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

void main() {
  setUpAll(loadAppFonts);

  group('the page', () {
    testWidgets('the bar reads Become a Mentor and the hero carries the website\'s words', (tester) async {
      await _pump(tester, _api());
      expect(find.descendant(of: find.byType(TitleBar), matching: find.text('Become a Mentor')), findsOneWidget);
      expect(find.text('ICR Mentoring'), findsOneWidget);
      expect(find.text('Someone is about to make the same mistake you have already made'), findsOneWidget);
      expect(
        find.text(
          'Spend one hour a month mentoring someone in the area of facility management you know best. Mentoring is a '
          'recognised CPD activity, so the time you invest counts toward your own certification.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Free for ICR members. Take on as many mentees as you like and pause at any time.'),
        findsOneWidget,
      );
      expect(find.descendant(of: _key('pitch-cta'), matching: find.text('Become a Mentor')), findsOneWidget);
      expect(find.descendant(of: _key('pitch-browse'), matching: find.text('Browse Mentors')), findsOneWidget);
    });

    testWidgets('the sections run in the website\'s order', (tester) async {
      await _pump(tester, _api());
      final order = [
        'pitch-hero',
        'pitch-facts',
        'pitch-stats',
        'pitch-mentors',
        'pitch-reasons',
        'pitch-steps',
        'pitch-quotes',
        'pitch-questions',
        'pitch-closing',
      ];
      for (final k in order) {
        expect(_key(k), findsOneWidget, reason: k);
      }
      final tops = [for (final k in order) _top(tester, _key(k))];
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i], greaterThan(tops[i - 1]), reason: '${order[i]} under ${order[i - 1]}');
      }
      expect(find.text('Why This Matters Now'), findsOneWidget);
      expect(find.text('Mentors on ICR'), findsOneWidget);
      expect(find.text('Why Mentor with ICR'), findsOneWidget);
      expect(find.text('How It Works'), findsOneWidget);
      expect(find.text('What ICR Mentors Say'), findsOneWidget);
      expect(find.text('Questions'), findsOneWidget);
      expect(find.text('Ready When You Are'), findsOneWidget);
    });

    testWidgets('each Become a Mentor opens the form, and the bell the notifications', (tester) async {
      final (_, rec, become) = await _pump(tester, _api());
      for (final k in ['pitch-cta', 'pitch-cta-2', 'pitch-cta-3']) {
        expect(
          find.descendant(of: _key(k), matching: find.text('Become a Mentor')),
          findsOneWidget,
          reason: k,
        );
        await tester.tap(_key(k));
        await tester.pump();
      }
      expect(become, ['form', 'form', 'form']);
      await tester.tap(find.byType(BellButton));
      await tester.pump();
      expect(rec.opened, ['bell']);
    });

    testWidgets('with nothing given, it reads the app\'s API and Become a Mentor opens the form', (tester) async {
      phone(tester, height: 12000);
      final api = _api();
      final rec = LinkRecorder();
      // The app's providers sit above its navigator, so a pushed screen finds them too.
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api.client(),
          child: MaterialApp(
            theme: buildAppTheme(),
            home: BecomeMentorPitchScreen(links: rec.links),
          ),
        ),
      );
      await settle(tester);
      expect(api.count('GET /mentorship/public-stats'), 1);
      expect(_key('pitch-mentor-m1'), findsOneWidget);
      await tester.tap(_key('pitch-cta'));
      await settle(tester);
      expect(find.byType(BecomeMentorScreen), findsOneWidget);
    });

    testWidgets('Browse Mentors and View All open the directory', (tester) async {
      final (_, rec, _) = await _pump(tester, _api());
      await tester.tap(_key('pitch-browse'));
      await tester.pump();
      expect(find.descendant(of: _key('pitch-view-all'), matching: find.text('View All')), findsOneWidget);
      await tester.tap(_key('pitch-view-all'));
      await tester.pump();
      expect(rec.opened, ['directory', 'directory']);
    });

    testWidgets('Contact ICR opens the contact form on the mentoring topic', (tester) async {
      final (_, rec, _) = await _pump(tester, _api());
      expect(
        find.text('Still unsure? Ask us before you apply. We would rather answer your questions than have you guess.'),
        findsOneWidget,
      );
      await tester.tap(_key('pitch-contact'));
      await tester.pump();
      expect(rec.sites, ['/contact?topic=MENTORING']);
    });

    testWidgets('pulling down reads all three again', (tester) async {
      // A phone's height: the pull that refreshes is a share of the screen's.
      final (api, _, _) = await _pump(tester, _api(), height: 1800);
      expect(api.count('GET /mentorship/public-stats'), 1);
      await tester.fling(find.byType(ListView), const Offset(0, 500), 1000);
      await settle(tester);
      expect(api.count('GET /mentorship/public-stats'), 2);
      expect(api.count('GET /mentorship/mentors'), 2);
      expect(api.count('GET /mentorship/testimonials'), 2);
    });
  });

  group('the fixed sections', () {
    testWidgets('three figures, each with its source', (tester) async {
      await _pump(tester, _api());
      for (final (id, figure, body, source) in [
        (
          'retiring',
          '40%',
          'of facility managers in high-income countries are projected to retire this decade',
          'Source: IFMA',
        ),
        ('over45', '68%', 'of US facility operators and technicians are already over 45', 'Source: IFMA / FMJ'),
        ('vacancy', '17 weeks', 'is the average time taken to fill an FM vacancy', 'Source: industry recruitment data'),
      ]) {
        for (final text in [figure, body, source]) {
          expect(
            find.descendant(of: _key('fact-$id'), matching: find.text(text)),
            findsOneWidget,
            reason: text,
          );
        }
      }
      expect(_top(tester, _key('fact-retiring')), lessThan(_top(tester, _key('fact-over45'))));
      expect(_top(tester, _key('fact-over45')), lessThan(_top(tester, _key('fact-vacancy'))));
    });

    testWidgets('four reasons and three steps in order, in Title Case', (tester) async {
      await _pump(tester, _api());
      expect(find.text('You are not volunteering without reward. Here’s what you gain in return.'), findsOneWidget);
      final reasons = {
        'cpd': 'Earn CPD Credit',
        'thinking': 'Sharpen My Own Thinking',
        'standing': 'Build My Standing',
        'profession': 'Keep the Profession Going',
      };
      var last = 0.0;
      for (final MapEntry(key: id, value: title) in reasons.entries) {
        final row = _key('reason-$id');
        expect(
          find.descendant(of: row, matching: find.text(title)),
          findsOneWidget,
          reason: id,
        );
        expect(_top(tester, row), greaterThan(last));
        last = _top(tester, row);
      }
      expect(
        find.text(
          'Facility management is losing experienced professionals faster than it can replace them. Your '
          'knowledge should not retire when you do.',
        ),
        findsOneWidget,
      );
      expect(find.text('The process has three steps, and none of them waits on us.'), findsOneWidget);
      final steps = {'profile': 'Build My Profile', 'listed': 'You Get Listed', 'mentee': 'A Mentee Reaches Out'};
      last = 0;
      for (final (i, MapEntry(key: id, value: title)) in steps.entries.indexed) {
        final row = _key('step-$id');
        expect(
          find.descendant(of: row, matching: find.text(title)),
          findsOneWidget,
          reason: id,
        );
        expect(
          find.descendant(of: row, matching: find.text('${i + 1}')),
          findsOneWidget,
          reason: id,
        );
        expect(_top(tester, row), greaterThan(last));
        last = _top(tester, row);
      }
      expect(find.textContaining('taking a look'), findsNothing);
    });

    testWidgets('eight questions in the website\'s order, each opening its answer in place', (tester) async {
      await _pump(tester, _api());
      const ids = ['cost', 'time', 'criteria', 'who', 'matching', 'privacy', 'stopping', 'certification'];
      expect([for (final f in pitchFaqs) f.id], ids);
      var last = 0.0;
      for (final f in pitchFaqs) {
        final tile = _key('faq-${f.id}');
        expect(
          find.descendant(of: tile, matching: find.text(f.question)),
          findsOneWidget,
          reason: f.id,
        );
        expect(_top(tester, tile), greaterThan(last));
        last = _top(tester, tile);
      }
      const cost =
          'Neither. Mentoring on ICR is free for both sides. It is a membership benefit, not a marketplace. You are '
          'giving your time, and what you get back is CPD credit, visibility in the directory and the professional '
          'standing that comes with it.';
      expect(find.text(cost), findsNothing);
      await tester.tap(find.text('What does it cost, and do I get paid?'));
      await tester.pumpAndSettle();
      expect(find.text(cost), findsOneWidget);
    });

    test('no dash as punctuation anywhere on the page (owner question Q1)', () {
      final words = [
        PitchText.someoneIsAboutToMake,
        PitchText.anHourAMonthWith,
        PitchText.freeForIcrMembersYou,
        PitchText.practitionersAlreadyGivingTheirTime,
        PitchText.youAreNotVolunteeringInto,
        PitchText.fourStepsTheOnlyOne,
        PitchText.stillUnsureAskUsBefore,
        PitchText.tenMinutesToBuildA,
        for (final f in pitchFacts) ...[f.body, f.source],
        for (final p in [...pitchReasons, ...pitchSteps]) ...[p.title, p.body],
        for (final f in pitchFaqs) ...[f.question, f.answer],
      ];
      for (final w in words) {
        expect(w.contains('—') || w.contains('–') || w.contains(' - '), isFalse, reason: w);
      }
      final privacy = pitchFaqs.firstWhere((f) => f.id == 'privacy').answer;
      expect(privacy, endsWith('can see that a mentorship exists and its status, never what is said inside it.'));
      final who = pitchFaqs.firstWhere((f) => f.id == 'who').answer;
      expect(who, startsWith('ICR members across corporate real estate and facility management: students'));
    });
  });

  group('the live sections', () {
    testWidgets('the six best-rated mentors are asked for, as the website asks', (tester) async {
      final (api, _, _) = await _pump(tester, _api());
      final q = api.queryOf('GET /mentorship/mentors')!;
      expect('${q['limit']}', '6');
      expect(q['sortBy'], 'rating');
      expect(q['sortDir'], 'desc');
    });

    testWidgets('the figures show in the website\'s order, digits grouped', (tester) async {
      await _pump(tester, _api());
      for (final (id, value, label) in [
        ('listedMentors', '1,234', 'Mentors Listed'),
        ('cities', '9', 'Cities'),
        ('competencies', '18', 'Areas of Expertise Covered'),
        ('mentorshipsCompleted', '40', 'Mentorships Completed'),
      ]) {
        expect(
          find.descendant(of: _key('stat-$id'), matching: find.text(value)),
          findsOneWidget,
          reason: id,
        );
        expect(
          find.descendant(of: _key('stat-$id'), matching: find.text(label)),
          findsOneWidget,
          reason: id,
        );
      }
      final listed = tester.getTopLeft(_key('stat-listedMentors'));
      final cities = tester.getTopLeft(_key('stat-cities'));
      final competencies = tester.getTopLeft(_key('stat-competencies'));
      expect(cities.dy, listed.dy);
      expect(cities.dx, greaterThan(listed.dx));
      expect(competencies.dy, greaterThan(listed.dy));
    });

    testWidgets('no figures while nobody is listed', (tester) async {
      await _pump(tester, _api(stats: (_) => _stats(listed: 0)));
      expect(_key('pitch-stats'), findsNothing);
      expect(find.text('Mentors Listed'), findsNothing);
    });

    testWidgets('a mentor row: rating or city, headline, two and two chips, and a tap opens the profile', (
      tester,
    ) async {
      final (_, rec, _) = await _pump(tester, _api());
      final kiran = _key('pitch-mentor-m1');
      Finder inKiran(String t) => find.descendant(of: kiran, matching: find.text(t));
      expect(inKiran('Kiran Rao'), findsOneWidget);
      expect(inKiran('4.8 (12)'), findsOneWidget);
      expect(inKiran('Bengaluru'), findsNothing);
      expect(inKiran('Head of Facilities at Prestige Group'), findsOneWidget);
      for (final shown in ['CFM', 'FMP', 'Energy', 'Safety']) {
        expect(inKiran(shown), findsOneWidget, reason: shown);
      }
      for (final hidden in ['SFP', 'Budgets']) {
        expect(inKiran(hidden), findsNothing, reason: hidden);
      }
      final asha = _key('pitch-mentor-m2');
      expect(find.descendant(of: asha, matching: find.text('Pune')), findsOneWidget);
      expect(find.byKey(const ValueKey('pitch-rating-m2')), findsNothing);
      expect(find.text('These practitioners are already giving their time. Join them.'), findsOneWidget);
      await tester.tap(asha);
      await tester.pump();
      expect(rec.opened, ['mentor:m2']);
    });

    testWidgets('at most six mentors', (tester) async {
      await _pump(
        tester,
        _api(
          mentors: (_) => {
            'data': [for (var i = 1; i <= 8; i++) _mentor('m$i', 'Mentor', 'No $i')],
          },
        ),
      );
      expect(
        find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('pitch-mentor-'),
        ),
        findsNWidgets(6),
      );
    });

    testWidgets('no mentors section when none are listed', (tester) async {
      await _pump(tester, _api(mentors: (_) => {'data': <Object>[], 'meta': <String, Object>{}}));
      expect(_key('pitch-mentors'), findsNothing);
      expect(find.text('Mentors on ICR'), findsNothing);
      expect(_key('pitch-view-all'), findsNothing);
      expect(_key('pitch-browse'), findsOneWidget);
    });

    testWidgets('a quote shows its words and who said them', (tester) async {
      await _pump(tester, _api());
      final row = _key('quote-q1');
      for (final t in ['My first mentee now runs a campus of her own.', 'Kiran Rao', 'Head of Facilities']) {
        expect(
          find.descendant(of: row, matching: find.text(t)),
          findsOneWidget,
          reason: t,
        );
      }
    });

    testWidgets('no quotes section when there are none', (tester) async {
      await _pump(tester, _api(quotes: (_) => <Object>[]));
      expect(_key('pitch-quotes'), findsNothing);
      expect(find.text('What ICR Mentors Say'), findsNothing);
    });

    testWidgets('failed reads leave the page up with only the fixed sections', (tester) async {
      await _pump(
        tester,
        _api(
          stats: (_) => refuse('Server error', status: 500),
          mentors: (_) => refuse('Server error', status: 500),
          quotes: (_) => refuse('Server error', status: 500),
        ),
      );
      expect(tester.takeException(), isNull);
      for (final k in ['pitch-stats', 'pitch-mentors', 'pitch-quotes']) {
        expect(_key(k), findsNothing, reason: k);
      }
      for (final k in [
        'pitch-hero',
        'pitch-facts',
        'pitch-reasons',
        'pitch-steps',
        'pitch-questions',
        'pitch-closing',
      ]) {
        expect(_key(k), findsOneWidget, reason: k);
      }
      expect(find.textContaining('Unable to Load'), findsNothing);
    });
  });

  group('the models', () {
    test('a mentor card with fields missing reads as empty, never failing', () {
      final m = PitchMentor.fromJson({'id': 'm9'});
      expect(m.id, 'm9');
      expect(m.name, '');
      expect(m.avatarUrl, isNull);
      expect(m.headline, isNull);
      expect(m.competencies, isEmpty);
      expect(m.certifications, isEmpty);
      expect(m.city, isNull);
      expect(m.rating, 0);
      expect(m.ratingCount, 0);
      final full = PitchMentor.fromJson(
        _mentor('m1', 'Kiran', 'Rao', rating: 4.75, ratingCount: 3, city: ' ', competencies: ['Energy', '', 'HVAC']),
      );
      expect(full.name, 'Kiran Rao');
      expect(full.rating, 4.75);
      expect(full.city, isNull);
      expect(full.competencies, ['Energy', 'HVAC']);
    });

    test('the figures and a quote read with defaults', () {
      final s = PitchStats.fromJson({'listedMentors': '7', 'cities': 2.0});
      expect([s.listedMentors, s.cities, s.competencies, s.mentorshipsCompleted], [7, 2, 0, 0]);
      final q = PitchTestimonial.fromJson({'id': 'q', 'authorName': 'Kiran', 'quote': 'Worth it.'});
      expect(q.authorTitle, isNull);
      expect(q.avatarUrl, isNull);
      expect(q.mentorProfileId, isNull);
    });
  });
}
