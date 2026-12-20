// My Mentoring's rules (owner, 10 Dec 2026): the website's `overviewModel.ts` tab rules, ported, and where a link
// opens the page. `docs/mentoring/MENTORING_SIDES.md` §10, 10 Dec.
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';

void main() {
  group('the tab row', () {
    test('reads in the website\'s order, under its keys, in Title Case', () {
      expect(
        [for (final t in HubTab.values) t.key],
        ['active', 'work', 'purchases', 'services', 'cohorts', 'calendar', 'saved', 'sales', 'settings', 'reports'],
      );
      expect(
        [for (final t in HubTab.values) t.label],
        [
          'Overview',
          'Mentor Engagements',
          'Mentoring Sessions',
          'Offerings',
          'Cohorts',
          'Calendar',
          'Saved Mentors',
          'Earnings',
          'Settings',
          'Reports',
        ],
      );
    });

    test('each tab is everyone\'s or one side\'s, as the website\'s TAB_HOLDER says', () {
      expect(
        {for (final t in HubTab.values) t.key: t.holder.name},
        {
          'active': 'all',
          'work': 'mentor',
          'purchases': 'mentee',
          'services': 'mentor',
          'cohorts': 'mentor',
          'calendar': 'all',
          'saved': 'mentee',
          'sales': 'mentor',
          'settings': 'mentor',
          'reports': 'all',
        },
      );
    });
  });

  group('visibleHubTabs', () {
    List<String> keys({
      bool mentor = false,
      bool mentee = false,
      bool organising = false,
      bool hasReports = false,
      HubTab? named,
    }) => [
      for (final t in visibleHubTabs(
        mentor: mentor,
        mentee: mentee,
        organising: organising,
        hasReports: hasReports,
        named: named,
      ))
        t.key,
    ];

    test('a mentee sees Overview, Mentoring Sessions, Calendar and Saved Mentors', () {
      expect(keys(mentee: true), ['active', 'purchases', 'calendar', 'saved']);
    });

    test('a mentor sees the mentor tabs, Cohorts only while organising', () {
      expect(keys(mentor: true), ['active', 'work', 'services', 'calendar', 'sales', 'settings']);
      expect(keys(mentor: true, organising: true), [
        'active',
        'work',
        'services',
        'cohorts',
        'calendar',
        'sales',
        'settings',
      ]);
    });

    test('someone on both sides sees both, and Reports once they raised a concern', () {
      expect(keys(mentor: true, mentee: true, organising: true, hasReports: true), [
        for (final t in HubTab.values) t.key,
      ]);
    });

    test('a mentee who raised a concern sees Reports, last', () {
      expect(keys(mentee: true, hasReports: true), ['active', 'purchases', 'calendar', 'saved', 'reports']);
    });

    test('a mentor who organises and raised a concern: Cohorts right after Offerings, Reports last (the website\'s '
        'spec)', () {
      final tabs = keys(mentor: true, organising: true, hasReports: true);
      expect(tabs, ['active', 'work', 'services', 'cohorts', 'calendar', 'sales', 'settings', 'reports']);
      expect(tabs.indexOf('cohorts'), tabs.indexOf('services') + 1);
      expect(tabs.last, 'reports');
    });

    test('a tab a link names is always there, whoever reads it', () {
      expect(keys(mentee: true, named: HubTab.work), ['active', 'work', 'purchases', 'calendar', 'saved']);
      expect(keys(mentee: true, named: HubTab.reports), ['active', 'purchases', 'calendar', 'saved', 'reports']);
      expect(keys(mentor: true, named: HubTab.cohorts), contains('cohorts'));
    });
  });

  group('hubTabFromParam', () {
    test('reads a key, an alias and a tab that became a sub-tab', () {
      expect(hubTabFromParam('work'), HubTab.work);
      expect(hubTabFromParam('overview'), HubTab.active);
      expect(hubTabFromParam('plans'), HubTab.services);
      expect(hubTabFromParam('mentoring'), HubTab.services);
      expect(hubTabFromParam('requests'), HubTab.purchases);
      expect(hubTabFromParam('goals'), HubTab.purchases);
    });

    test('none or an unknown word is null', () {
      expect(hubTabFromParam(null), isNull);
      expect(hubTabFromParam(''), isNull);
      expect(hubTabFromParam('dashboard'), isNull);
      expect(hubTabFromParam('certificates'), isNull);
    });
  });

  group('the sub-tabs', () {
    test('each side has five, in order', () {
      expect(mentorSubs, [for (final t in MentorTab.values) t.name]);
      expect(menteeSubs, [for (final t in MenteeTab.values) t.name]);
    });

    test('mentorSubFromParams reads ?sub=, else the older words, else Mentees', () {
      expect(mentorSubFromParams(sub: 'past'), 'past');
      expect(mentorSubFromParams(sub: 'nonsense'), 'mentees');
      expect(mentorSubFromParams(only: 'plans'), 'mentees');
      expect(mentorSubFromParams(lane: 'plans'), 'mentees');
      expect(mentorSubFromParams(only: 'waiting'), 'requests');
      expect(mentorSubFromParams(only: 'today'), 'upcoming');
      expect(mentorSubFromParams(only: 'week'), 'upcoming');
      expect(mentorSubFromParams(view: 'sessions'), 'upcoming');
      expect(mentorSubFromParams(lane: 'calls'), 'upcoming');
      expect(mentorSubFromParams(), 'mentees');
    });

    test('menteeSubFromParams reads ?sub=, else an old tab, else Mentors', () {
      expect(menteeSubFromParams(sub: 'upcoming'), 'upcoming');
      expect(menteeSubFromParams(tab: 'requests'), 'requests');
      expect(menteeSubFromParams(tab: 'goals'), 'goals');
      expect(menteeSubFromParams(sub: 'goals', tab: 'requests'), 'goals');
      expect(menteeSubFromParams(tab: 'purchases'), 'mentors');
      expect(menteeSubFromParams(), 'mentors');
    });
  });

  group('mentoringPlaceOf (/mentorship/my)', () {
    MentoringPlace of(Map<String, String> q) => mentoringPlaceOf(q);

    test('no tab, overview, active or a word no tab has opens Overview', () {
      expect(of({}), const HubPlace());
      expect(of({'tab': 'overview'}), const HubPlace());
      expect(of({'tab': 'active'}), const HubPlace());
      expect(of({'tab': 'nonsense'}), const HubPlace());
      expect((of({}) as HubPlace).opens, HubTab.active);
    });

    test('work: the sub-tab, the record, or the older words', () {
      expect(of({'tab': 'work'}), const HubPlace(tab: HubTab.work));
      expect(of({'tab': 'work', 'sub': 'past'}), const HubPlace(tab: HubTab.work, mentorSub: MentorTab.past));
      expect(of({'tab': 'work', 'focus': 'sale-1'}), const HubPlace(tab: HubTab.work, focusId: 'sale-1'));
      expect(
        of({'tab': 'work', 'sub': 'requests', 'focus': 'req-1'}),
        const HubPlace(tab: HubTab.work, mentorSub: MentorTab.requests, focusId: 'req-1'),
      );
      expect(of({'tab': 'work', 'only': 'plans'}), const HubPlace(tab: HubTab.work, mentorSub: MentorTab.mentees));
      expect(of({'tab': 'work', 'lane': 'plans'}), const HubPlace(tab: HubTab.work, mentorSub: MentorTab.mentees));
      expect(of({'tab': 'work', 'only': 'waiting'}), const HubPlace(tab: HubTab.work, mentorSub: MentorTab.requests));
      expect(of({'tab': 'work', 'only': 'today'}), const HubPlace(tab: HubTab.work, mentorSub: MentorTab.upcoming));
      expect(of({'tab': 'work', 'view': 'sessions'}), const HubPlace(tab: HubTab.work, mentorSub: MentorTab.upcoming));
      expect(of({'tab': 'work', 'lane': 'calls'}), const HubPlace(tab: HubTab.work, mentorSub: MentorTab.upcoming));
      // A named record wins over the older words: the sub-tab that lists it opens.
      expect(
        of({'tab': 'work', 'only': 'waiting', 'focus': 'sale-1'}),
        const HubPlace(tab: HubTab.work, focusId: 'sale-1'),
      );
    });

    test('purchases, and the old requests and goals, with the sub-tab and the purchase', () {
      expect(of({'tab': 'purchases'}), const HubPlace(tab: HubTab.purchases));
      expect(
        of({'tab': 'purchases', 'sub': 'past', 'purchase': 'p-1'}),
        const HubPlace(tab: HubTab.purchases, menteeSub: MenteeTab.past, purchaseId: 'p-1'),
      );
      expect(of({'tab': 'requests'}), const HubPlace(tab: HubTab.purchases, menteeSub: MenteeTab.requests));
      expect(of({'tab': 'goals'}), const HubPlace(tab: HubTab.purchases, menteeSub: MenteeTab.goals));
    });

    test('the mentor\'s tabs, with Offerings\' and Settings\' sections', () {
      expect(of({'tab': 'services'}), const HubPlace(tab: HubTab.services));
      expect(of({'tab': 'plans'}), const HubPlace(tab: HubTab.services, section: 'plans'));
      expect(of({'tab': 'mentoring'}), const HubPlace(tab: HubTab.services, section: 'mentoring'));
      expect(of({'tab': 'services', 'section': 'groups'}), const HubPlace(tab: HubTab.services, section: 'groups'));
      expect(of({'tab': 'cohorts'}), const HubPlace(tab: HubTab.cohorts));
      expect(of({'tab': 'sales'}), const HubPlace(tab: HubTab.sales));
      expect(of({'tab': 'settings'}), const HubPlace(tab: HubTab.settings));
      expect(
        of({'tab': 'settings', 'section': 'availability'}),
        const HubPlace(tab: HubTab.settings, section: 'availability'),
      );
    });

    test('calendar, saved, reports with the concern, and the certificates page', () {
      expect(of({'tab': 'calendar'}), const HubPlace(tab: HubTab.calendar));
      expect(of({'tab': 'saved'}), const HubPlace(tab: HubTab.saved));
      expect(of({'tab': 'reports'}), const HubPlace(tab: HubTab.reports));
      expect(of({'tab': 'reports', 'concern': 'c-1'}), const HubPlace(tab: HubTab.reports, concernId: 'c-1'));
      expect(of({'tab': 'certificates'}), const CertificatesPlace());
    });

    test('a blank value is no value', () {
      expect(of({'tab': 'work', 'focus': ' '}), const HubPlace(tab: HubTab.work));
      expect(of({'tab': 'purchases', 'purchase': ''}), const HubPlace(tab: HubTab.purchases));
    });
  });

  group('deskPlaceOf (/mentorship/mentor)', () {
    test('no tab, overview and reviews open Overview', () {
      expect(deskPlaceOf({}), const HubPlace());
      expect(deskPlaceOf({'tab': 'overview'}), const HubPlace());
      expect(deskPlaceOf({'tab': 'reviews'}), const HubPlace());
    });

    test('the Desk\'s own words', () {
      expect(deskPlaceOf({'tab': 'requests'}), const HubPlace(tab: HubTab.work, mentorSub: MentorTab.requests));
      expect(deskPlaceOf({'tab': 'mentees'}), const HubPlace(tab: HubTab.work, mentorSub: MentorTab.mentees));
      expect(
        deskPlaceOf({'tab': 'calendar'}),
        const HubPlace(tab: HubTab.calendar, calendarSide: MentoringSide.mentor),
      );
      expect(deskPlaceOf({'tab': 'hours'}), const HubPlace(tab: HubTab.settings, section: 'availability'));
      expect(deskPlaceOf({'tab': 'availability'}), const HubPlace(tab: HubTab.settings, section: 'availability'));
      expect(deskPlaceOf({'tab': 'earnings'}), const HubPlace(tab: HubTab.sales));
    });

    test('everything else as /mentorship/my reads it', () {
      expect(
        deskPlaceOf({'tab': 'work', 'lane': 'plans'}),
        const HubPlace(tab: HubTab.work, mentorSub: MentorTab.mentees),
      );
      expect(deskPlaceOf({'tab': 'services'}), const HubPlace(tab: HubTab.services));
      expect(deskPlaceOf({'tab': 'plans'}), const HubPlace(tab: HubTab.services, section: 'plans'));
      expect(deskPlaceOf({'tab': 'sales'}), const HubPlace(tab: HubTab.sales));
      expect(deskPlaceOf({'tab': 'settings'}), const HubPlace(tab: HubTab.settings));
      expect(deskPlaceOf({'tab': 'purchases'}), const HubPlace(tab: HubTab.purchases));
      expect(deskPlaceOf({'tab': 'certificates'}), const CertificatesPlace());
    });
  });

  test('hubPath writes the address mentoringPlaceOf reads back', () {
    const places = [
      HubPlace(),
      HubPlace(tab: HubTab.work, mentorSub: MentorTab.requests, focusId: 'req 1'),
      HubPlace(tab: HubTab.purchases, menteeSub: MenteeTab.past, purchaseId: 'p-1'),
      HubPlace(tab: HubTab.reports, concernId: 'c-1'),
      HubPlace(tab: HubTab.settings, section: 'availability'),
      HubPlace(tab: HubTab.calendar),
    ];
    for (final p in places) {
      expect(mentoringPlaceOf(Uri.parse(hubPath(p)).queryParameters), p, reason: hubPath(p));
    }
    expect(hubPath(const HubPlace()), '/mentorship/my');
    expect(hubPath(const HubPlace(tab: HubTab.work, mentorSub: MentorTab.past)), '/mentorship/my?tab=work&sub=past');
  });
}
