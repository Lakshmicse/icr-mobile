import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship/api_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';

import 'mentor_directory_fakes.dart';

/// Find Mentors' sorts and filters against the website's directory (`MentorDiscovery.tsx`, `FilterSidebar.tsx`) and
/// the API's `MentorQueryDto`: what each is called, what goes out under which name, how a link's query reads, and
/// what the "Filters (n)" chip counts.
void main() {
  Map<String, dynamic> query(MentorFilters f) => ApiMentorshipRepository.directoryQuery(f);

  group('the sorts', () {
    test('read as the website words them, in Title Case, and go out as the API\'s sortBy', () {
      expect(MentorSort.values.map((s) => s.label), [
        'Recommended',
        'Most Mentored',
        'Most Sessions',
        'Most Experienced',
        'Newest',
      ]);
      for (final sort in MentorSort.values) {
        expect(query(MentorFilters(sort: sort))['sortBy'], sort.name);
      }
      expect(MentorSort.values.map((s) => s.name), [
        'rating',
        'menteesHelped',
        'sessionsCompleted',
        'yearsExperience',
        'createdAt',
      ]);
    });
  });

  group('the directory query', () {
    test('sends every filter under the API\'s name', () {
      final q = query(
        const MentorFilters(
          topOnly: true,
          audience: 'EARLY_CAREER',
          maxPlanPaisa: 2500000,
          companies: ['CBRE', 'JLL'],
          certifications: ['LEED', 'PMP'],
          mode: 'VIDEO',
          language: 'Hindi',
        ),
      );
      expect(q['topOnly'], true);
      expect(q['audiences'], 'EARLY_CAREER');
      expect(q['maxPlanPaisa'], 2500000);
      expect(q.containsKey('freeOnly'), isFalse);
      expect(q['companies'], 'CBRE,JLL');
      expect(q['certifications'], 'LEED,PMP');
      expect(q['mode'], 'VIDEO');
      expect(q['languages'], 'Hindi');
    });

    test('a free programme goes out as freeOnly, with no ceiling', () {
      final q = query(const MentorFilters(freeOnly: true, maxPlanPaisa: 1000000));
      expect(q['freeOnly'], true);
      expect(q.containsKey('maxPlanPaisa'), isFalse);
    });

    test('never sends availableOnly: every listed mentor takes requests', () {
      expect(query(const MentorFilters(availableOnly: true)).containsKey('availableOnly'), isFalse);
      expect(query(const MentorFilters()).containsKey('availableOnly'), isFalse);
    });

    test('a company known only from a role goes out as companies, never as words', () {
      final q = query(const MentorFilters(companies: ['SpaceX']));
      expect(q['companies'], 'SpaceX');
      expect(q.containsKey('search'), isFalse);
    });

    test('nothing chosen sends nothing but the page and the order', () {
      expect(query(const MentorFilters()), {'page': 1, 'limit': 8, 'sortBy': 'rating', 'sortDir': 'desc'});
    });

    test('the repository sends them as it searches', () async {
      final api = DirectoryApi({
        'GET /mentorship/mentors/saved/ids': (_) => {'ids': <String>[]},
        'GET /mentorship/mentors': (_) => {
          'data': [mentorRow('m1', 'Asha', 'Rao')],
          'meta': {'total': 1, 'hasNext': false},
        },
      });
      await directoryRepo(api).search(const MentorFilters(companies: ['CBRE', 'JLL'], topOnly: true, mode: 'CHAT'));
      final sent = api.queryOf('GET /mentorship/mentors')!;
      expect(sent['companies'], 'CBRE,JLL');
      expect(sent['topOnly'], true);
      expect(sent['mode'], 'CHAT');
      expect(sent.containsKey('availableOnly'), isFalse);
    });
  });

  group('what the Filters chip counts', () {
    test('one per Filtered By chip: two companies count two, and availableOnly counts nothing', () {
      expect(const MentorFilters().count, 0);
      expect(const MentorFilters(availableOnly: true).count, 0);
      expect(const MentorFilters(companies: ['CBRE', 'JLL']).count, 2);
      expect(const MentorFilters(certifications: ['LEED', 'PMP', 'BIM']).count, 3);
      expect(
        const MentorFilters(
          category: 'Energy Management',
          city: 'Pune',
          topOnly: true,
          audience: 'EARLY_CAREER',
          freeOnly: true,
          minExperience: 10,
          companies: ['CBRE'],
          certifications: ['LEED'],
          mode: 'VIDEO',
          language: 'Hindi',
        ).count,
        10,
      );
      // The words and the sort are no filters.
      expect(const MentorFilters(search: 'chiller', sort: MentorSort.createdAt).count, 0);
    });

    test('the first company is still `company`', () {
      expect(const MentorFilters(companies: ['CBRE', 'JLL']).company, 'CBRE');
      expect(const MentorFilters().company, isNull);
    });
  });

  group('a link to the website\'s directory', () {
    test('carries every filter the website reads', () {
      final f = MentorFilters.fromQuery({
        'q': 'chiller',
        'sort': 'sessionsCompleted',
        'expertise': 'Energy Management,Sustainability',
        'cert': 'LEED,PMP',
        'lang': 'Hindi,English',
        'company': 'CBRE,JLL',
        'for': 'PEOPLE_LEADER,EARLY_CAREER',
        'budget': '2500000',
        'city': 'Pune',
        'mode': 'IN_PERSON',
        'exp': '10',
        'top': '1',
      });
      expect(f.search, 'chiller');
      expect(f.sort, MentorSort.sessionsCompleted);
      // The app's chip row holds one domain: a link with two opens on the first.
      expect(f.category, 'Energy Management');
      expect(f.certifications, ['LEED', 'PMP']);
      expect(f.language, 'Hindi');
      expect(f.companies, ['CBRE', 'JLL']);
      expect(f.audience, 'PEOPLE_LEADER');
      expect(f.freeOnly, isFalse);
      expect(f.maxPlanPaisa, 2500000);
      expect(f.city, 'Pune');
      expect(f.mode, 'IN_PERSON');
      expect(f.minExperience, 10);
      expect(f.topOnly, isTrue);
    });

    test('an unknown sort reads as Recommended; an unknown mode or audience is dropped', () {
      final f = MentorFilters.fromQuery({'sort': 'loudest', 'mode': 'CARRIER_PIGEON', 'for': 'ASTRONAUT'});
      expect(f.sort, MentorSort.rating);
      expect(f.mode, isNull);
      expect(f.audience, isNull);
      // A list with one known value keeps it.
      expect(MentorFilters.fromQuery({'for': 'ASTRONAUT,RETURNER'}).audience, 'RETURNER');
    });

    test('the older category= works, and wins over expertise=', () {
      expect(MentorFilters.fromQuery({'category': 'Operations & FM'}).category, 'Operations & FM');
      expect(
        MentorFilters.fromQuery({'category': 'Operations & FM', 'expertise': 'Energy'}).category,
        'Operations & FM',
      );
    });

    test('free=1 wins over a budget', () {
      final f = MentorFilters.fromQuery({'free': '1', 'budget': '1000000'});
      expect(f.freeOnly, isTrue);
      expect(f.maxPlanPaisa, isNull);
    });

    test('a budget or years that is not a whole number above nought is dropped', () {
      for (final bad in ['0', '-5', 'ten', '2.5', '']) {
        final f = MentorFilters.fromQuery({'budget': bad, 'exp': bad});
        expect(f.maxPlanPaisa, isNull, reason: bad);
        expect(f.minExperience, isNull, reason: bad);
      }
      // Past the API's 60 years the search would be refused.
      expect(MentorFilters.fromQuery({'exp': '61'}).minExperience, isNull);
    });

    test('an empty link is the plain directory', () {
      final f = MentorFilters.fromQuery(const {});
      expect(f.count, 0);
      expect(f.search, isEmpty);
      expect(f.sort, MentorSort.rating);
    });
  });

  group('copyWith', () {
    const all = MentorFilters(
      category: 'Energy Management',
      city: 'Pune',
      topOnly: true,
      audience: 'EARLY_CAREER',
      maxPlanPaisa: 2500000,
      minExperience: 10,
      companies: ['CBRE'],
      certifications: ['LEED'],
      mode: 'VIDEO',
      language: 'Hindi',
      search: 'chiller',
      sort: MentorSort.createdAt,
    );

    test('each clear flag lifts its filter alone', () {
      expect(all.copyWith(clearCategory: true).category, isNull);
      expect(all.copyWith(clearCity: true).city, isNull);
      expect(all.copyWith(clearAudience: true).audience, isNull);
      expect(all.copyWith(clearBudget: true).hasBudget, isFalse);
      expect(all.copyWith(clearExperience: true).minExperience, isNull);
      expect(all.copyWith(clearMode: true).mode, isNull);
      expect(all.copyWith(clearLanguage: true).language, isNull);
      for (final cleared in [
        all.copyWith(clearCategory: true),
        all.copyWith(clearAudience: true),
        all.copyWith(clearBudget: true),
        all.copyWith(clearMode: true),
        all.copyWith(clearLanguage: true),
      ]) {
        expect(cleared.count, all.count - 1);
        expect(cleared.search, 'chiller');
        expect(cleared.sort, MentorSort.createdAt);
      }
    });

    test('cleared() takes every filter off and keeps the words and the sort', () {
      final c = all.cleared();
      expect(c.count, 0);
      expect(c.search, 'chiller');
      expect(c.sort, MentorSort.createdAt);
    });
  });

  group('the Filtered By chips', () {
    test('come in the website\'s order, each with its words', () {
      const f = MentorFilters(
        search: 'chiller',
        category: 'Energy Management',
        city: 'Pune',
        topOnly: true,
        audience: 'RETURNER',
        maxPlanPaisa: 2500000,
        minExperience: 10,
        companies: ['CBRE', 'JLL'],
        certifications: ['LEED'],
        mode: 'IN_PERSON',
        language: 'Hindi',
      );
      expect(activeMentorFilters(f).map((a) => (a.kind, a.label)), [
        (MentorFilterKind.words, 'chiller'),
        (MentorFilterKind.domain, 'Energy Management'),
        (MentorFilterKind.city, 'Pune'),
        (MentorFilterKind.top, 'Top Mentors'),
        (MentorFilterKind.audience, 'Returning After a Break'),
        (MentorFilterKind.budget, 'Under ₹25,000'),
        (MentorFilterKind.experience, 'Exp: 10+ Yrs'),
        (MentorFilterKind.company, 'Company: CBRE'),
        (MentorFilterKind.company, 'Company: JLL'),
        (MentorFilterKind.certification, 'LEED'),
        (MentorFilterKind.mode, 'In Person'),
        (MentorFilterKind.language, 'Hindi'),
      ]);
    });

    test('a free programme reads Free Programme, and a link\'s odd amount keeps its paise', () {
      expect(activeMentorFilters(const MentorFilters(freeOnly: true)).single.label, 'Free Programme');
      expect(activeMentorFilters(const MentorFilters(maxPlanPaisa: 1234550)).single.label, 'Under ₹12,345.50');
    });
  });
}
