import 'dart:typed_data';

import '../../../core/api/api_error.dart';
import '../../account/account_models.dart' show CityOption;
import '../../feed/feed_models.dart';
import '../../feed/forum_json.dart' show ForumJson;
import '../../timeline/data/demo_timeline_repository.dart';
import '../../timeline/data/timeline_repository.dart';
import '../group_tips_store.dart';
import 'group_models.dart';
import 'groups_repository.dart';

const _demo = 'assets/images/demo';

/// The groups feature's designed sample content (`FEED_SOURCE=demo`, GROUPS.md §3.4): seven invented groups, one in
/// each of the reader's standings, written by the demo timeline's invented people, with bundled pictures. Every
/// write changes this in-memory world, so every flow works in the demo: joining (at once or by asking), leaving,
/// invitations, the bell, pins, the people lists and their actions, held posts, join rules, the welcome note,
/// analytics, creating, editing and deleting a group, and posting in a group through the timeline's sample.
///
/// The slugs and ids are the ones Home's demo already names (`pune-site-heads` = `demo-pune`, the suggestions
/// `demo-group-1` to `demo-group-3`).
class DemoGroupsRepository implements GroupsRepository {
  /// [timeline] is the timeline's source the app writes posts through (the group page's post box goes through it):
  /// when it is the timeline's sample, what the reader writes to one of these groups joins that group's list, and an
  /// edit of a post a list holds changes it there ([noteWritten]). Any other source is left alone.
  DemoGroupsRepository({DateTime? now, TimelineRepository? timeline}) : now = now ?? DateTime.now() {
    _groups = _designed();
    _welcomes['pune-site-heads'] = GroupWelcome(note: puneWelcome, receivedAt: _puneWelcomedAt);
    if (timeline is DemoTimelineRepository) timeline.onWritten = noteWritten;
  }

  /// The moment the sample's ages count from.
  final DateTime now;

  late final List<_DemoGroup> _groups;
  final Map<String, GroupWelcome> _welcomes = {};
  final Map<String, String> _uploads = {};
  var _sequence = 0;
  var _joins = 0;

  /// What the demo's tips store starts with: Pune Site Heads' welcome note, received two days ago (decision 39), at
  /// the moment every repository's notice for it holds.
  static final GroupTips tips = GroupTips(
    bySlug: {
      'pune-site-heads': GroupTipState(
        welcome: GroupWelcome(note: puneWelcome, receivedAt: _puneWelcomedAt),
        welcomeChecked: true,
      ),
    },
  );

  /// When the reader received Pune Site Heads' welcome note: two days before the demo was first read in this run of
  /// the app. One moment, which [tips] and every repository's notice share, so a later session of the same run (a
  /// company switch, signing in again) never finds the note newer than the one the phone holds and shows it as just
  /// received.
  static final _puneWelcomedAt = DateTime.now().subtract(_twoDays);

  static const _twoDays = Duration(days: 2);

  /// Pune Site Heads' welcome note.
  static const puneWelcome =
      'Welcome to Pune Site Heads! Introduce yourself: which sites you look after, and one thing you would like '
      'help with this month.';

  /// Chiller Plant Operators' welcome note, which the reader receives on joining it.
  static const chillerWelcome = 'Welcome! Tell us which plant you look after.';

  static const _me = DemoTimelineRepository.me;
  static const _asha = DemoTimelineRepository.asha;
  static const _kiran = DemoTimelineRepository.kiran;
  static const _leela = DemoTimelineRepository.leela;
  static const _tomas = DemoTimelineRepository.tomas;
  static const _nadia = DemoTimelineRepository.nadia;
  static const _vikram = DemoTimelineRepository.vikram;
  static const _farah = DemoTimelineRepository.farah;
  static const _daniel = DemoTimelineRepository.daniel;
  static const _meera = DemoTimelineRepository.meera;
  static const _sameer = DemoTimelineRepository.sameer;
  static const _ritu = DemoTimelineRepository.ritu;
  static const _arjun = FeedAuthor(id: 'demo-arjun', name: 'Arjun Nair', headline: 'Facilities Executive');
  static const _divya = FeedAuthor(id: 'demo-divya', name: 'Divya Shah', headline: 'Workplace Coordinator');
  static const _rohan = FeedAuthor(id: 'demo-rohan', name: 'Rohan Gupta', headline: 'Site Engineer');
  static const _ishaan = FeedAuthor(id: 'demo-ishaan', name: 'Ishaan Rao', headline: 'Facilities Supervisor');
  static const _kavya = FeedAuthor(id: 'demo-kavya', name: 'Kavya Iyer', headline: 'Workplace Experience Lead');

  /// People whose profile is not public: never offered for an invitation (the API's rule, API §6.6).
  static const _privateProfiles = {'demo-divya'};

  /// The reader's connections and whom they follow (Home's demo's).
  static const _connected = {'demo-asha', 'demo-kiran', 'demo-tomas', 'demo-meera', 'demo-sameer'};
  static const _followed = {'demo-asha', 'demo-kiran', 'demo-tomas', 'demo-leela', 'demo-meera', 'demo-sameer'};

  /// Where each invented person works and studied (the people filters' and the highlights' facts).
  static const _facts = <String, (String, String, String, String)>{
    'me': ('Bengaluru', 'Northgate Campus', 'FM_SERVICES', 'IIT Madras'),
    'demo-asha': ('Bengaluru', 'Northgate Campus', 'FM_SERVICES', 'IIT Madras'),
    'demo-kiran': ('Pune', 'Harbourline Estates', 'CRE_SERVICES', 'Anna University'),
    'demo-leela': ('Pune', 'Lakeview Tech Park', 'CORPORATE_OCCUPIER', 'IIT Madras'),
    'demo-tomas': ('Bengaluru', 'Crestline Realty', 'FM_SERVICES', 'Anna University'),
    'demo-nadia': ('Mumbai', 'Meridian Properties', 'CRE_SERVICES', 'IIT Bombay'),
    'demo-vikram': ('Pune', 'Lakeview Tech Park', 'TECHNOLOGY', 'IIT Bombay'),
    'demo-farah': ('Bengaluru', 'Bluestone FM', 'FM_SERVICES', 'IIT Madras'),
    'demo-daniel': ('Hyderabad', 'Bluestone FM', 'DATA_CENTRE', 'BITS Pilani'),
    'demo-meera': ('Bengaluru', 'Crestline Realty', 'CRE_SERVICES', 'Anna University'),
    'demo-sameer': ('Pune', 'Harbourline Estates', 'FM_SERVICES', 'IIT Madras'),
    'demo-ritu': ('Mumbai', 'Meridian Properties', 'HOSPITALITY', 'BITS Pilani'),
    'demo-arjun': ('Bengaluru', 'Northgate Campus', 'FM_SERVICES', 'Anna University'),
    'demo-divya': ('Chennai', 'Harbourline Estates', 'CRE_SERVICES', 'IIT Madras'),
    'demo-rohan': ('Pune', 'Crestline Realty', 'DEVELOPER', 'IIT Bombay'),
    'demo-ishaan': ('Bengaluru', 'Northgate Campus', 'FM_SERVICES', 'IIT Madras'),
    'demo-kavya': ('Bengaluru', 'Bluestone FM', 'CORPORATE_OCCUPIER', 'BITS Pilani'),
  };

  static const _everyone = [
    _asha,
    _kiran,
    _leela,
    _tomas,
    _nadia,
    _vikram,
    _farah,
    _daniel,
    _meera,
    _sameer,
    _ritu,
    _arjun,
    _divya,
    _rohan,
    _ishaan,
    _kavya,
  ];

  static const _covers = [
    '$_demo/councils/cover_construction.png',
    '$_demo/councils/cover_cxo.png',
    '$_demo/councils/cover_legal.png',
    '$_demo/councils/cover_real_estate.png',
    '$_demo/councils/cover_smart_buildings.png',
    '$_demo/councils/cover_sustainability.png',
  ];

  @override
  String? get viewerId => _me.id;

  // --- the sample ----------------------------------------------------------------------------------------------------

  List<_DemoGroup> _designed() {
    final pune = _DemoGroup(
      id: 'demo-pune',
      slug: 'pune-site-heads',
      name: 'Pune Site Heads',
      description:
          'For the people who run facilities across Pune: handovers, vendors, audits and the odd 2 a.m. chiller '
          'call. Share what worked, and what did not.',
      rules: 'Be kind. No selling in posts. Share what worked and what did not.',
      location: 'Pune, Maharashtra',
      topics: ['hvac', 'audits'],
      industries: ['FM_SERVICES'],
      logo: '$_demo/councils/cover_construction.png',
      cover: '$_demo/cover_town.jpg',
      memberCount: 214,
      createdAt: now.subtract(const Duration(days: 64)),
      role: GroupRole.member,
      standing: GroupStanding.active,
      members: [
        _DemoMember(_vikram, GroupRole.owner, since: now.subtract(const Duration(days: 64))),
        _DemoMember(_asha, GroupRole.manager, since: now.subtract(const Duration(days: 60))),
        _DemoMember(_me, GroupRole.member, since: now.subtract(_twoDays)),
        _DemoMember(_kiran, GroupRole.member, since: now.subtract(const Duration(days: 30))),
        _DemoMember(_tomas, GroupRole.member, since: now.subtract(const Duration(days: 21))),
        _DemoMember(_meera, GroupRole.member, since: now.subtract(const Duration(days: 9))),
        _DemoMember(_sameer, GroupRole.member, since: now.subtract(const Duration(days: 4))),
      ],
      activity: const GroupActivityBadge(earned: true, posts: 9, contributors: 6),
      glance: const GroupGlance(
        newMembers: 3,
        highlights: [
          GroupHighlight(filter: GroupPeopleFilter.school, value: 'IIT Madras', count: 4),
          GroupHighlight(filter: GroupPeopleFilter.company, value: 'Harbourline Estates', count: 3),
          GroupHighlight(filter: GroupPeopleFilter.location, value: 'Pune', count: 5),
        ],
      ),
      connections: [_asha, _kiran, _tomas, _meera, _sameer],
    );
    pune.posts.addAll([
      _post(
        'demo-pune-welcome',
        pune,
        _vikram,
        'Welcome to the group! Introduce yourself in the comments: which sites you run, how big the team is, and '
            'the one vendor problem you would like solved this quarter. #introductions',
        age: const Duration(days: 12),
        pinned: true,
        likes: 64,
        comments: 23,
      ),
      _post(
        'demo-pune-monsoon',
        pune,
        _asha,
        'Monsoon prep, week two: roof drains cleared on all four blocks, the basement pumps tested under load, and '
            'the DG room sandbagged. Next: the waterproofing audit on Tower C. What is on your list?',
        age: const Duration(hours: 5),
        likes: 41,
        comments: 12,
        photo: 2,
      ),
      _post(
        'demo-pune-amc',
        pune,
        _kiran,
        'Anyone renegotiated a lift AMC this year? Ours wants 18% more for the same visits. Looking for what a fair '
            'uplift looks like in Pune right now.',
        age: const Duration(hours: 9),
        likes: 12,
        comments: 8,
      ),
      _post(
        'demo-pune-energy',
        pune,
        _tomas,
        'Chilled water setpoint up by one degree across the campus, with the tenants told first. Three weeks in: '
            '6% less energy on the chillers and two comfort complaints, both fixed with a damper.',
        age: const Duration(days: 1, hours: 3),
        likes: 88,
        comments: 17,
        photo: 0,
      ),
      _post(
        'demo-pune-housekeeping',
        pune,
        _meera,
        'We moved housekeeping to a fixed-route plan with QR checkpoints. The supervisors like it; the cleaners '
            'want fewer scans. Has anyone found the right number of checkpoints per floor?',
        age: const Duration(days: 2),
        likes: 19,
        comments: 6,
      ),
      _post(
        'demo-pune-drill',
        pune,
        _sameer,
        'Fire drill on Saturday went to plan: full evacuation in 6 minutes 40. Two exits were slow because of '
            'stacked furniture in the corridor. Fixed by Monday.',
        age: const Duration(days: 3),
        likes: 37,
        comments: 5,
      ),
    ]);

    final chiller = _DemoGroup(
      id: 'demo-group-1',
      slug: 'chiller-plant-operators',
      name: 'Chiller Plant Operators',
      description: 'Maintenance logs, retrofits and the odd 3 a.m. trip.',
      rules: 'Share data, not brochures. Name the make and model when you ask about a fault.',
      location: 'India',
      topics: ['hvac', 'chillers'],
      industries: ['FM_SERVICES', 'DATA_CENTRE'],
      logo: '$_demo/councils/cover_smart_buildings.png',
      cover: '$_demo/post_rooftop_hvac.jpg',
      memberCount: 1204,
      createdAt: now.subtract(const Duration(days: 400)),
      welcomeNote: chillerWelcome,
      members: [
        _DemoMember(_daniel, GroupRole.owner, since: now.subtract(const Duration(days: 400))),
        _DemoMember(_tomas, GroupRole.manager, since: now.subtract(const Duration(days: 300))),
        _DemoMember(_asha, GroupRole.member, since: now.subtract(const Duration(days: 90))),
        _DemoMember(_kiran, GroupRole.member, since: now.subtract(const Duration(days: 40))),
        _DemoMember(_farah, GroupRole.member, since: now.subtract(const Duration(days: 20))),
        _DemoMember(_leela, GroupRole.member, since: now.subtract(const Duration(days: 6))),
      ],
      activity: const GroupActivityBadge(earned: true, posts: 31, contributors: 14),
      glance: const GroupGlance(newMembers: 18),
      connections: [_asha, _kiran, _tomas],
    );
    chiller.posts.addAll([
      _post(
        'demo-chiller-vfd',
        chiller,
        _daniel,
        'VFDs on the condenser water pumps paid back in 14 months on our site. Happy to share the before and '
            'after kW per ton if anyone is building the case.',
        age: const Duration(hours: 4),
        likes: 52,
        comments: 14,
      ),
      _post(
        'demo-chiller-surge',
        chiller,
        _kiran,
        'Centrifugal chiller surging at low load every night around 2 a.m. Hot gas bypass is set as per the '
            'manual. What else should we check before calling the OEM?',
        age: const Duration(hours: 11),
        likes: 9,
        comments: 21,
      ),
      _post(
        'demo-chiller-tubes',
        chiller,
        _tomas,
        'Annual tube cleaning done: approach temperature back from 4.1 to 1.2 degrees. Photos of what came out '
            'below, for anyone who doubts it is worth the shutdown.',
        age: const Duration(days: 1),
        likes: 73,
        comments: 9,
        photo: 2,
      ),
      _post(
        'demo-chiller-logs',
        chiller,
        _farah,
        'We moved our chiller logs from paper to a shared sheet with alarms on approach and delta T. Template in '
            'the comments if it helps.',
        age: const Duration(days: 2),
        likes: 28,
        comments: 7,
      ),
      _post(
        'demo-chiller-refrigerant',
        chiller,
        _leela,
        'Planning the move off R-22 on two old machines. Retrofit or replace? Our numbers say replace, finance '
            'says retrofit.',
        age: const Duration(days: 5),
        likes: 15,
        comments: 30,
      ),
    ]);

    final netZero = _DemoGroup(
      id: 'demo-group-2',
      slug: 'net-zero-buildings',
      name: 'Net-Zero Buildings',
      description: 'Roadmaps, data and supplier engagement for decarbonising portfolios.',
      rules: 'Data with sources. No greenwashing.',
      location: 'Bengaluru, Karnataka',
      topics: ['esg', 'netzero'],
      industries: ['CRE_SERVICES'],
      logo: '$_demo/councils/cover_sustainability.png',
      cover: '$_demo/post_green_tower.jpg',
      visibility: GroupVisibility.private,
      joinRules: const GroupJoinRules(approval: GroupJoinApproval.admin),
      memberCount: 86,
      createdAt: now.subtract(const Duration(days: 150)),
      members: [
        _DemoMember(_farah, GroupRole.owner, since: now.subtract(const Duration(days: 150))),
        _DemoMember(_leela, GroupRole.manager, since: now.subtract(const Duration(days: 120))),
        _DemoMember(_nadia, GroupRole.member, since: now.subtract(const Duration(days: 3))),
      ],
      activity: const GroupActivityBadge(posts: 3, contributors: 2),
      glance: const GroupGlance(
        newMembers: 4,
        highlights: [
          GroupHighlight(filter: GroupPeopleFilter.school, value: 'IIT Madras', count: 6),
          GroupHighlight(filter: GroupPeopleFilter.company, value: 'Crestline Realty', count: 5),
          GroupHighlight(filter: GroupPeopleFilter.location, value: 'Bengaluru', count: 9),
        ],
      ),
    );
    netZero.posts.add(
      _post(
        'demo-netzero-scope3',
        netZero,
        _farah,
        'Scope 3 from tenant fit-outs: has anyone got a supplier questionnaire that people actually fill in?',
        age: const Duration(hours: 7),
        likes: 11,
        comments: 4,
      ),
    );

    final workplace = _DemoGroup(
      id: 'demo-group-3',
      slug: 'workplace-experience',
      name: 'Workplace Experience',
      description: 'Hybrid offices, amenities and how people feel about coming in.',
      logo: '$_demo/councils/cover_real_estate.png',
      memberCount: 1,
      createdAt: now.subtract(const Duration(days: 3)),
      members: [_DemoMember(_leela, GroupRole.owner, since: now.subtract(const Duration(days: 3)))],
    );

    final ifm = _DemoGroup(
      id: 'demo-group-6',
      slug: 'ifm-contracts',
      name: 'IFM Contracts Forum',
      description: 'Integrated FM contracts: scopes, SLAs, KPIs, penalties and the transitions between providers.',
      rules: 'Do not name a client without their consent.',
      location: 'Mumbai, Maharashtra',
      topics: ['ifm', 'contracts'],
      industries: ['FM_SERVICES', 'CORPORATE_OCCUPIER'],
      visibility: GroupVisibility.private,
      joinRules: const GroupJoinRules(approval: GroupJoinApproval.admin),
      memberCount: 41,
      createdAt: now.subtract(const Duration(days: 80)),
      standing: GroupStanding.invited,
      invitedBy: _asha,
      members: [
        _DemoMember(_asha, GroupRole.owner, since: now.subtract(const Duration(days: 80))),
        _DemoMember(_nadia, GroupRole.member, since: now.subtract(const Duration(days: 30))),
      ],
      glance: const GroupGlance(
        newMembers: 2,
        highlights: [GroupHighlight(filter: GroupPeopleFilter.company, value: 'Meridian Properties', count: 4)],
      ),
      connections: [_asha],
    );

    final heads = _DemoGroup(
      id: 'demo-group-4',
      slug: 'facility-heads-bengaluru',
      name: 'Facility Heads Bengaluru',
      description:
          'For people who run facilities across Bengaluru: hard and soft services, vendors, audits and the odd '
          '2 a.m. chiller call.',
      rules: 'Be kind. No selling in posts. Share what worked and what did not.',
      location: 'Bengaluru, Karnataka',
      topics: ['hvac', 'audits'],
      industries: ['FM_SERVICES'],
      logo: '$_demo/councils/cover_cxo.png',
      visibility: GroupVisibility.private,
      postApproval: true,
      joinRules: const GroupJoinRules(approval: GroupJoinApproval.admin),
      memberCount: 12,
      createdAt: now.subtract(const Duration(days: 30)),
      role: GroupRole.owner,
      standing: GroupStanding.active,
      welcomeNote: 'Welcome to Facility Heads Bengaluru. Say hello, and tell us which campus you look after.',
      members: [
        _DemoMember(_me, GroupRole.owner, since: now.subtract(const Duration(days: 30))),
        _DemoMember(_asha, GroupRole.manager, since: now.subtract(const Duration(days: 29))),
        _DemoMember(_kiran, GroupRole.member, since: now.subtract(const Duration(days: 27))),
        _DemoMember(_tomas, GroupRole.member, since: now.subtract(const Duration(days: 25))),
        // Two of the reader's connections (Meera, Sameer) are not members: the owner's invite list shows them first.
        _DemoMember(_ishaan, GroupRole.member, since: now.subtract(const Duration(days: 22))),
        _DemoMember(_kavya, GroupRole.member, since: now.subtract(const Duration(days: 20))),
        _DemoMember(_leela, GroupRole.member, since: now.subtract(const Duration(days: 18))),
        _DemoMember(_daniel, GroupRole.member, since: now.subtract(const Duration(days: 15))),
        _DemoMember(_farah, GroupRole.member, since: now.subtract(const Duration(days: 12))),
        _DemoMember(_nadia, GroupRole.member, since: now.subtract(const Duration(days: 9))),
        _DemoMember(_vikram, GroupRole.member, since: now.subtract(const Duration(days: 6))),
        _DemoMember(_ritu, GroupRole.member, since: now.subtract(const Duration(days: 2))),
      ],
      requests: [
        _DemoMember(
          _arjun,
          GroupRole.member,
          since: now.subtract(const Duration(days: 1)),
          note: 'I run the soft services at two campuses in Whitefield.',
        ),
        _DemoMember(_divya, GroupRole.member, since: now.subtract(const Duration(hours: 5))),
      ],
      invited: [_DemoMember(_rohan, GroupRole.member, since: now.subtract(const Duration(days: 2)))],
      activity: const GroupActivityBadge(earned: true, posts: 7, contributors: 4),
      glance: const GroupGlance(newMembers: 2),
      connections: [_asha, _kiran, _tomas],
    );
    heads.posts.addAll([
      _post(
        'demo-heads-vendors',
        heads,
        _asha,
        'Vendor scorecards for Q3 are in the shared folder. Two housekeeping partners slipped on response time; '
            'we meet them on Thursday.',
        age: const Duration(hours: 6),
        likes: 9,
        comments: 3,
      ),
      _post(
        'demo-heads-audit',
        heads,
        _me,
        'Fire NOC renewals: the new portal wants the drill records as one PDF per block. Saves you an afternoon '
            'if you start now.',
        age: const Duration(days: 1),
        likes: 14,
        comments: 5,
      ),
    ]);
    heads.held.add(
      GroupHeldPost(
        id: 'demo-held-bms',
        slug: 'demo-held-bms',
        title: 'Which BMS platform runs your sites?',
        excerpt: 'Which BMS platform runs your sites? We are choosing one for the new block.',
        author: _person(_kiran),
        createdAt: now.subtract(const Duration(hours: 3)),
        bodyHtml: '<p>We are choosing one for the new block, and would like to hear what works for you.</p>',
        pollQuestion: 'Which BMS platform runs your sites?',
        pollOptions: const ['Honeywell', 'Siemens', 'Johnson Controls', 'Something else'],
      ),
    );

    final soft = _DemoGroup(
      id: 'demo-group-5',
      slug: 'soft-services-forum',
      name: 'Soft Services Forum',
      description: 'Housekeeping, front office, pantry and the people who keep a building pleasant.',
      rules: 'Credit the teams you write about.',
      location: 'Mumbai, Maharashtra',
      topics: ['housekeeping'],
      industries: ['HOSPITALITY', 'FM_SERVICES'],
      logo: '$_demo/councils/cover_legal.png',
      joinRules: const GroupJoinRules(approval: GroupJoinApproval.admin),
      memberCount: 58,
      createdAt: now.subtract(const Duration(days: 45)),
      standing: GroupStanding.requested,
      members: [
        _DemoMember(_ritu, GroupRole.owner, since: now.subtract(const Duration(days: 45))),
        _DemoMember(_nadia, GroupRole.member, since: now.subtract(const Duration(days: 10))),
      ],
    );
    soft.posts.addAll([
      _post(
        'demo-soft-pantry',
        soft,
        _ritu,
        'Pantry restocking by sensor, not by round: two weeks in, the 4 p.m. coffee rush no longer empties the '
            'machines.',
        age: const Duration(hours: 8),
        likes: 22,
        comments: 6,
      ),
      _post(
        'demo-soft-frontdesk',
        soft,
        _nadia,
        'Visitor management: who has moved to QR invites for every visitor, couriers included?',
        age: const Duration(days: 2),
        likes: 7,
        comments: 11,
      ),
    ]);

    return [pune, chiller, netZero, workplace, ifm, heads, soft];
  }

  static const _photos = [
    '$_demo/post_control_room.jpg',
    '$_demo/post_green_tower.jpg',
    '$_demo/post_rooftop_hvac.jpg',
  ];

  FeedPost _post(
    String id,
    _DemoGroup group,
    FeedAuthor author,
    String words, {
    required Duration age,
    bool pinned = false,
    int likes = 0,
    int comments = 0,
    int photo = -1,
  }) {
    final firstLine = words.split(RegExp(r'[.!?]')).first;
    return FeedPost(
      id: id,
      slug: id,
      author: author,
      createdAt: now.subtract(age),
      title: firstLine.length > 80 ? '${firstLine.substring(0, 80)}…' : firstLine,
      body: words,
      bodyHtml: '<p>${ForumJson.escape(words)}</p>',
      kind: ThreadKind.post,
      images: photo < 0 ? const [] : [FeedPicture.asset(_photos[photo])],
      reactions: likes,
      reactionKinds: likes > 0 ? const [ReactionKind.like] : const [],
      reactionCounts: likes > 0 ? {ReactionKind.like: likes} : const {},
      comments: comments,
      shares: 0,
      showFollow: author.id != _me.id && !_followed.contains(author.id),
      // As a group's own list marks it: the author runs the group now.
      group: group.ref(authorIsAdmin: group.members.any((m) => m.person.id == author.id && m.role != GroupRole.member)),
      groupPinned: pinned,
    );
  }

  static GroupPerson _person(FeedAuthor a) {
    final parts = a.name.trim().split(RegExp(r'\s+'));
    final headline = a.headline?.split(' · ').first;
    return GroupPerson(
      id: a.id,
      profileSlug: a.id,
      firstName: parts.first,
      lastName: parts.skip(1).join(' '),
      avatar: a.photo,
      headline: headline,
      company: _facts[a.id]?.$2,
    );
  }

  static GroupMember _member(_DemoMember m, GroupStanding status) {
    final p = _person(m.person);
    return GroupMember(
      id: p.id,
      profileSlug: p.profileSlug,
      firstName: p.firstName,
      lastName: p.lastName,
      avatar: p.avatar,
      headline: p.headline,
      company: p.company,
      role: m.role,
      status: status,
      note: m.note,
      since: m.since,
    );
  }

  // --- reading -------------------------------------------------------------------------------------------------------

  _DemoGroup _find(String slug) {
    for (final g in _groups) {
      if (g.slug == slug && !g.deleted) return g;
    }
    throw ApiError('Group not found', statusCode: 404, code: 'GROUP.NOT_FOUND');
  }

  GroupSummary _summary(_DemoGroup g) => g.detail().summary;

  @override
  Future<GroupListPage<GroupSummary>> directory({String search = '', int page = 1, int limit = 12}) async {
    final words = search.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(8).toList();
    final found = [
      for (final g in [..._groups]..sort((a, b) => b.memberCount.compareTo(a.memberCount)))
        if (!g.deleted && g.listed && words.every((w) => '${g.name}\n${g.description}'.toLowerCase().contains(w)))
          _summary(g),
    ];
    return _page(found, page, limit);
  }

  @override
  Future<GroupListPage<GroupSummary>> mine({int page = 1, int limit = 100}) async {
    final rows = [
      for (final g in [..._groups]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())))
        if (!g.deleted && (g.standing == GroupStanding.active || g.standing == GroupStanding.requested)) _summary(g),
    ];
    return _page(rows, page, limit);
  }

  @override
  Future<List<GroupInvitation>> invitations() async => [
    for (final g in _groups)
      if (!g.deleted && g.standing == GroupStanding.invited)
        GroupInvitation(
          group: _summary(g),
          invitedBy: g.invitedBy == null ? null : _person(g.invitedBy!),
          invitedAt: now.subtract(const Duration(days: 1)),
          needsApproval: g.needsApproval,
        ),
  ];

  @override
  Future<List<SuggestedGroup>> suggestions({int limit = 6}) async {
    final out = <SuggestedGroup>[];
    for (final (slug, signal, count, topic) in const [
      ('chiller-plant-operators', GroupSignal.connections, 3, null),
      ('net-zero-buildings', GroupSignal.topic, null, 'ESG'),
    ]) {
      final g = _groups.firstWhere((g) => g.slug == slug);
      if (g.deleted || g.standing != null) continue;
      final card = _summary(g);
      out.add(
        SuggestedGroup(
          id: card.id,
          slug: card.slug,
          name: card.name,
          description: card.description,
          logoPath: card.logoPath,
          coverPath: card.coverPath,
          logo: card.logo,
          cover: card.cover,
          visibility: card.visibility,
          listed: card.listed,
          topics: card.topics,
          industries: card.industries,
          location: card.location,
          memberCount: card.memberCount,
          joinApproval: card.joinApproval,
          score: signal == GroupSignal.connections ? 38 : 35,
          signal: signal,
          reasonCount: count,
          reasonName: topic,
        ),
      );
    }
    return out.take(limit).toList();
  }

  @override
  Future<GroupDetail> group(String slug) async => _find(slug).detail();

  @override
  Future<GroupGlance> glance(String slug) async {
    try {
      return _find(slug).glance;
    } on ApiError {
      return GroupGlance.empty;
    }
  }

  @override
  Future<GroupListPage<FeedPost>> posts(
    String slug, {
    GroupFeedSort sort = GroupFeedSort.all,
    int page = 1,
    int limit = 10,
    String search = '',
  }) async {
    _DemoGroup g;
    try {
      g = _find(slug);
    } on ApiError {
      return const GroupListPage();
    }
    if (!g.viewer().canReadPosts) return const GroupListPage();
    final words = search.trim().toLowerCase();
    final listed = [
      for (final p in g.posts)
        if (words.isEmpty || p.title.toLowerCase().contains(words) || p.body.toLowerCase().contains(words)) p,
    ];
    int newest(FeedPost a, FeedPost b) => b.createdAt.compareTo(a.createdAt);
    listed.sort((a, b) {
      if (a.groupPinned != b.groupPinned) return a.groupPinned ? -1 : 1;
      if (sort == GroupFeedSort.recommended && a.reactions != b.reactions) return b.reactions.compareTo(a.reactions);
      return newest(a, b);
    });
    return _page(listed, page, limit);
  }

  // --- the reader's own place ----------------------------------------------------------------------------------------

  @override
  Future<GroupJoinAnswer> join(String slug, {String? note}) async {
    final g = _find(slug);
    switch (g.standing) {
      case GroupStanding.active:
        throw ApiError('Already a member of this group.', statusCode: 409, code: 'GROUP.ALREADY_MEMBER');
      case GroupStanding.requested:
        throw ApiError(
          'You have already asked to join this group. Its managers will answer.',
          statusCode: 409,
          code: 'GROUP.ALREADY_REQUESTED',
        );
      case GroupStanding.blocked:
        throw ApiError('Group not found', statusCode: 404, code: 'GROUP.NOT_FOUND');
      case GroupStanding.invited:
      case null:
        break;
    }
    final admitted = g.standing == GroupStanding.invited
        ? !g.needsApproval
        : g.joinRules.approval == GroupJoinApproval.anyone;
    if (admitted) {
      g.standing = GroupStanding.active;
      g.role = GroupRole.member;
      g.memberCount += 1;
      g.members.add(_DemoMember(_me, GroupRole.member, since: now));
      final welcome = g.welcomeNote;
      if (welcome != null) _welcomes[slug] = GroupWelcome(note: welcome, receivedAt: _joinedAt());
    } else {
      g.standing = GroupStanding.requested;
      g.role = null;
      g.requests.insert(0, _DemoMember(_me, GroupRole.member, since: now, note: note?.trim()));
    }
    return GroupJoinAnswer(outcome: admitted ? GroupJoinOutcome.joined : GroupJoinOutcome.requested, group: g.detail());
  }

  /// The moment of a join that finds the group's welcome note: the sample's [now] and a second more for each such
  /// join, so a later join's note is always newer than one the phone kept from an earlier (a re-join shows the welcome
  /// screen again, as the API writes a new notice for each join). Never the wall clock: a fixed [now] gives the same
  /// notes every run.
  DateTime _joinedAt() => now.add(Duration(seconds: ++_joins));

  @override
  Future<GroupDetail> leave(String slug) async {
    final g = _find(slug);
    if (g.standing == null) {
      throw ApiError(
        'Only members of this group can do that. Join the group first.',
        statusCode: 403,
        code: 'GROUP.NOT_MEMBER',
      );
    }
    final owners = g.members.where((m) => m.role == GroupRole.owner).length;
    if (g.standing == GroupStanding.active && g.role == GroupRole.owner && owners <= 1) {
      throw ApiError(
        'This group would be left with no owner. Make another member an owner first, or delete the group.',
        statusCode: 409,
        code: 'GROUP.LAST_OWNER',
      );
    }
    if (g.standing == GroupStanding.active) g.memberCount -= 1;
    g.members.removeWhere((m) => m.person.id == _me.id);
    g.requests.removeWhere((m) => m.person.id == _me.id);
    g.standing = null;
    g.role = null;
    g.postNotices = true;
    return g.detail();
  }

  @override
  Future<bool> setPostNotices(String slug, bool on) async {
    final g = _find(slug);
    if (g.standing != GroupStanding.active) {
      throw ApiError(
        'Only members of this group can do that. Join the group first.',
        statusCode: 403,
        code: 'GROUP.NOT_MEMBER',
      );
    }
    g.postNotices = on;
    return on;
  }

  @override
  Future<bool> setPinned(String slug, String threadId, bool pinned) async {
    final g = _find(slug);
    _assertManages(g);
    if (!g.posts.any((p) => p.id == threadId)) throw ApiError('This post is not in this group.', statusCode: 404);
    for (var i = 0; i < g.posts.length; i++) {
      final p = g.posts[i];
      // One pin per group: pinning a post clears every other.
      final on = p.id == threadId ? pinned : (pinned ? false : p.groupPinned);
      if (p.groupPinned != on) g.posts[i] = p.copyWith(groupPinned: on);
    }
    return pinned;
  }

  // --- what the reader writes through the timeline's sample ------------------------------------------------------------

  /// A post the reader wrote or edited through the timeline's sample (`DemoTimelineRepository.onWritten`, which is not
  /// told of a post scheduled for later), kept as the API keeps it. A new post written to one of these groups joins its
  /// list, where it is the newest (so it leads, under a pinned one) and may be pinned; from a member of a group whose
  /// managers review posts it waits in their held posts instead (API §5.2), with its photos and videos. An edit of a
  /// post a list holds changes its words, media and settings there and keeps its pin, counts and time, as
  /// `TimelineController.replacePost` changes a card. A post to the timeline, a chapter or a council is left alone.
  void noteWritten(FeedPost post) {
    for (final g in _groups) {
      final i = g.posts.indexWhere((p) => p.id == post.id);
      if (i >= 0) {
        g.posts[i] = _edited(g.posts[i], post);
        return;
      }
    }
    final place = post.group;
    if (place == null || place.kind != FeedGroupKind.group) return;
    final g = _groups.where((g) => g.id == place.id && !g.deleted).firstOrNull;
    if (g == null || !g.viewer().canPost) return;
    if (!g.viewer().postsHeld) {
      g.posts.insert(0, post);
      return;
    }
    final words = post.body.trim();
    g.held.add(
      GroupHeldPost(
        id: post.id,
        slug: post.slug,
        createdAt: post.createdAt,
        title: post.title,
        excerpt: words.length > 280 ? '${words.substring(0, 279)}…' : words,
        author: _person(post.author),
        bodyHtml: post.bodyHtml ?? '',
        images: post.images,
        videos: post.videos,
        fileName: post.file?.fileName,
        pollQuestion: post.poll?.question,
        pollOptions: [for (final o in post.poll?.options ?? const <FeedPollOption>[]) o.label],
      ),
    );
  }

  /// [listed] (a list's copy of a post) with [edit]'s words, media and settings; its pin, counts, time and place stay.
  static FeedPost _edited(FeedPost listed, FeedPost edit) => listed.copyWith(
    title: edit.title,
    body: edit.body,
    bodyHtml: edit.bodyHtml,
    tags: edit.tags,
    images: edit.images,
    imageAlts: edit.imageAlts,
    videos: edit.videos,
    mentions: edit.mentions,
    audience: edit.audience,
    commentScope: edit.commentScope,
    file: edit.file,
    clearFile: edit.file == null,
    poll: edit.poll,
  );

  // --- people --------------------------------------------------------------------------------------------------------

  @override
  Future<GroupListPage<GroupMember>> people(String slug, GroupPeopleQuery query, {int page = 1, int limit = 20}) async {
    final g = _find(slug);
    final viewer = g.viewer();
    if (query.list.managersOnly ? !viewer.canManage : !viewer.canSeeMembers) {
      throw ApiError('Only members can see who is in this group.', statusCode: 403, code: 'GROUP.MEMBERS_PRIVATE');
    }
    final (rows, status) = switch (query.list) {
      GroupPeopleList.members => (g.members, GroupStanding.active),
      GroupPeopleList.admins => (
        [
          for (final m in g.members)
            if (m.role != GroupRole.member) m,
        ],
        GroupStanding.active,
      ),
      GroupPeopleList.requests => (g.requests, GroupStanding.requested),
      GroupPeopleList.invited => (g.invited, GroupStanding.invited),
      GroupPeopleList.blocked => (g.blocked, GroupStanding.blocked),
    };
    final words = query.search.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(4).toList();
    final sorted = [...rows];
    if (status == GroupStanding.active) sorted.sort((a, b) => b.role.rank.compareTo(a.role.rank));
    final found = [
      for (final m in sorted)
        if (_matches(m.person, words, query.filters)) _member(m, status),
    ];
    return _page(found, page, limit);
  }

  static bool _matches(FeedAuthor person, List<String> words, Map<GroupPeopleFilter, List<String>> filters) {
    final names = person.name.toLowerCase().split(RegExp(r'\s+'));
    if (!words.every((w) => names.any((n) => n.contains(w)))) return false;
    final facts = _facts[person.id];
    for (final e in filters.entries) {
      if (e.value.isEmpty) continue;
      final held = facts == null ? null : _factOf(facts, e.key);
      if (held == null || !e.value.any((v) => v.toLowerCase() == held.toLowerCase())) return false;
    }
    return true;
  }

  static String _factOf((String, String, String, String) facts, GroupPeopleFilter filter) => switch (filter) {
    GroupPeopleFilter.location => facts.$1,
    GroupPeopleFilter.company => facts.$2,
    GroupPeopleFilter.industry => facts.$3,
    GroupPeopleFilter.school => facts.$4,
  };

  static GroupFacets _tally(Iterable<FeedAuthor> people, {bool titles = true}) {
    List<GroupFacetValue> of(String Function((String, String, String, String)) pick) {
      final counts = <String, int>{};
      for (final p in people) {
        final facts = _facts[p.id];
        if (facts == null) continue;
        counts[pick(facts)] = (counts[pick(facts)] ?? 0) + 1;
      }
      final values = counts.entries.toList()
        ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
      return [for (final e in values.take(20)) GroupFacetValue(value: e.key, count: e.value)];
    }

    final titleCounts = <String, int>{};
    for (final p in people) {
      final title = p.headline?.split(' · ').first;
      if (title != null && title.isNotEmpty) titleCounts[title] = (titleCounts[title] ?? 0) + 1;
    }
    return GroupFacets(
      location: of((f) => f.$1),
      company: of((f) => f.$2),
      industry: of((f) => f.$3),
      school: of((f) => f.$4),
      title: titles ? [for (final e in titleCounts.entries) GroupFacetValue(value: e.key, count: e.value)] : const [],
    );
  }

  @override
  Future<GroupFacets> facets(String slug, {GroupPeopleList list = GroupPeopleList.members}) async {
    final g = _find(slug);
    final rows = switch (list) {
      GroupPeopleList.members => g.members,
      GroupPeopleList.admins => [
        for (final m in g.members)
          if (m.role != GroupRole.member) m,
      ],
      GroupPeopleList.requests => g.requests,
      GroupPeopleList.invited => g.invited,
      GroupPeopleList.blocked => g.blocked,
    };
    return _tally([for (final m in rows) m.person]);
  }

  @override
  Future<GroupListPage<GroupInviteCandidate>> inviteCandidates(
    String slug, {
    String search = '',
    Map<GroupPeopleFilter, List<String>> filters = const {},
    int page = 1,
    int limit = 20,
  }) async {
    final g = _find(slug);
    final members = {for (final m in g.members) m.person.id};
    final blocked = {for (final m in g.blocked) m.person.id};
    final requested = {for (final m in g.requests) m.person.id};
    final invited = {for (final m in g.invited) m.person.id};
    final words = search.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(4).toList();
    final people =
        [
          for (final p in _everyone)
            if (!members.contains(p.id) &&
                !blocked.contains(p.id) &&
                !_privateProfiles.contains(p.id) &&
                _matches(p, words, filters))
              p,
        ]..sort((a, b) {
          final byConnection = (_connected.contains(b.id) ? 1 : 0) - (_connected.contains(a.id) ? 1 : 0);
          return byConnection != 0 ? byConnection : a.name.compareTo(b.name);
        });
    final rows = [
      for (final p in people)
        () {
          final person = _person(p);
          return GroupInviteCandidate(
            id: person.id,
            profileSlug: person.profileSlug,
            firstName: person.firstName,
            lastName: person.lastName,
            avatar: person.avatar,
            headline: person.headline,
            company: person.company,
            connected: _connected.contains(p.id),
            standing: requested.contains(p.id)
                ? GroupInviteStanding.requested
                : invited.contains(p.id)
                ? GroupInviteStanding.invited
                : GroupInviteStanding.none,
          );
        }(),
    ];
    return _page(rows, page, limit);
  }

  @override
  Future<GroupFacets> inviteFacets(String slug) async => _tally(_everyone, titles: false);

  @override
  Future<GroupInviteOutcome> invite(String slug, String userId) async {
    final g = _find(slug);
    if (g.members.any((m) => m.person.id == userId)) {
      throw ApiError('Already a member of this group.', statusCode: 409, code: 'GROUP.ALREADY_MEMBER');
    }
    final person = _everyone.firstWhere(
      (p) => p.id == userId && !_privateProfiles.contains(p.id),
      orElse: () => throw ApiError('This member cannot be invited.', statusCode: 400, code: 'GROUP.CANNOT_INVITE'),
    );
    final asked = g.requests.indexWhere((m) => m.person.id == userId);
    if (asked >= 0 && g.viewer().canManage) {
      g.requests.removeAt(asked);
      g.members.add(_DemoMember(person, GroupRole.member, since: now));
      g.memberCount += 1;
      return GroupInviteOutcome.admitted;
    }
    if (asked >= 0) g.requests.removeAt(asked);
    g.blocked.removeWhere((m) => m.person.id == userId);
    if (!g.invited.any((m) => m.person.id == userId)) {
      g.invited.insert(0, _DemoMember(person, GroupRole.member, since: now));
    }
    return GroupInviteOutcome.invited;
  }

  @override
  Future<void> approve(String slug, String userId) async {
    final g = _find(slug);
    _assertManages(g);
    final at = g.requests.indexWhere((m) => m.person.id == userId);
    if (at < 0) {
      throw ApiError('This member has no request to join waiting.', statusCode: 404, code: 'GROUP.NO_REQUEST');
    }
    final m = g.requests.removeAt(at);
    g.members.add(_DemoMember(m.person, GroupRole.member, since: now));
    g.memberCount += 1;
  }

  @override
  Future<void> decline(String slug, String userId) async {
    final g = _find(slug);
    _assertManages(g);
    final at = g.requests.indexWhere((m) => m.person.id == userId);
    if (at < 0) {
      throw ApiError('This member has no request to join waiting.', statusCode: 404, code: 'GROUP.NO_REQUEST');
    }
    g.requests.removeAt(at);
  }

  @override
  Future<void> remove(String slug, String userId, {bool block = false}) async {
    final g = _find(slug);
    _assertManages(g);
    if (userId == _me.id) {
      throw ApiError('You cannot remove this member.', statusCode: 403, code: 'GROUP.CANNOT_REMOVE');
    }
    _DemoMember? gone;
    for (final list in [g.members, g.requests, g.invited]) {
      final at = list.indexWhere((m) => m.person.id == userId);
      if (at < 0) continue;
      if (identical(list, g.members)) {
        if (list[at].role.rank >= (g.role?.rank ?? 0)) {
          throw ApiError('You cannot remove this member.', statusCode: 403, code: 'GROUP.CANNOT_REMOVE');
        }
        g.memberCount -= 1;
      }
      gone = list.removeAt(at);
    }
    if (gone == null) {
      throw ApiError(
        'Only members of this group can do that. Join the group first.',
        statusCode: 403,
        code: 'GROUP.NOT_MEMBER',
      );
    }
    if (block) g.blocked.insert(0, _DemoMember(gone.person, GroupRole.member, since: now));
  }

  @override
  Future<void> unblock(String slug, String userId) async {
    final g = _find(slug);
    _assertManages(g);
    final at = g.blocked.indexWhere((m) => m.person.id == userId);
    if (at < 0) {
      throw ApiError(
        'Only members of this group can do that. Join the group first.',
        statusCode: 403,
        code: 'GROUP.NOT_MEMBER',
      );
    }
    g.blocked.removeAt(at);
  }

  @override
  Future<GroupRole> setRole(String slug, String userId, GroupRole role) async {
    final g = _find(slug);
    if (g.role != GroupRole.owner || g.standing != GroupStanding.active) {
      throw ApiError('Only an owner of this group can do that.', statusCode: 403, code: 'GROUP.NOT_OWNER');
    }
    final m = g.members.firstWhere(
      (m) => m.person.id == userId,
      orElse: () => throw ApiError(
        'Only members of this group can do that. Join the group first.',
        statusCode: 403,
        code: 'GROUP.NOT_MEMBER',
      ),
    );
    final owners = g.members.where((x) => x.role == GroupRole.owner).length;
    if (m.role == GroupRole.owner && role != GroupRole.owner && owners <= 1) {
      throw ApiError(
        'This group would be left with no owner. Make another member an owner first, or delete the group.',
        statusCode: 409,
        code: 'GROUP.LAST_OWNER',
      );
    }
    m.role = role;
    if (userId == _me.id) g.role = role;
    return role;
  }

  void _assertManages(_DemoGroup g) {
    if (!g.viewer().canManage) {
      throw g.standing == GroupStanding.active
          ? ApiError('Only this group\'s owners and managers can do that.', statusCode: 403, code: 'GROUP.NOT_MANAGER')
          : ApiError(
              'Only members of this group can do that. Join the group first.',
              statusCode: 403,
              code: 'GROUP.NOT_MEMBER',
            );
    }
  }

  // --- managing ------------------------------------------------------------------------------------------------------

  @override
  Future<GroupDetail> setJoinRules(String slug, GroupJoinRules rules) async {
    final g = _find(slug);
    _assertManages(g);
    if (rules.approval == GroupJoinApproval.criteria &&
        rules.industries.isEmpty &&
        rules.jobTitles.isEmpty &&
        rules.skills.isEmpty) {
      throw ApiError(
        'Add at least one industry, job title or skill keyword, or choose another way for members to join.',
        statusCode: 400,
        code: 'GROUP.NO_CRITERIA',
      );
    }
    g.joinRules = switch (rules.approval) {
      GroupJoinApproval.admin => const GroupJoinRules(approval: GroupJoinApproval.admin),
      GroupJoinApproval.anyone => GroupJoinRules(
        approval: GroupJoinApproval.anyone,
        needsPhoto: rules.needsPhoto,
        minConnections: rules.minConnections,
        maxGroups: rules.maxGroups,
      ),
      GroupJoinApproval.criteria => rules,
    };
    return g.detail();
  }

  @override
  Future<GroupListPage<GroupHeldPost>> heldPosts(String slug, {int page = 1, int limit = 50}) async {
    final g = _find(slug);
    _assertManages(g);
    return _page([...g.held], page, limit);
  }

  GroupHeldPost _held(_DemoGroup g, String threadId) => g.held.firstWhere(
    (h) => h.id == threadId,
    orElse: () => throw ApiError('This post is not waiting for review.', statusCode: 404),
  );

  @override
  Future<void> release(String slug, String threadId) async {
    final g = _find(slug);
    _assertManages(g);
    final held = _held(g, threadId);
    g.held.remove(held);
    final author = held.author;
    final words = held.excerpt.isEmpty ? held.title : held.excerpt;
    g.posts.add(
      _post(
        held.id,
        g,
        author == null
            ? _me
            : FeedAuthor(id: author.id, name: author.name, headline: author.line, photo: author.avatar),
        words,
        age: Duration.zero,
      ),
    );
  }

  @override
  Future<void> reject(String slug, String threadId) async {
    final g = _find(slug);
    _assertManages(g);
    g.held.remove(_held(g, threadId));
  }

  @override
  Future<GroupAnalytics> analytics(String slug, {int days = 15, String? timeZone}) async {
    final g = _find(slug);
    _assertManages(g);
    final today = DateTime(now.year, now.month, now.day);
    final series = <GroupDay>[];
    var active = 0, joined = 0, posts = 0, views = 0;
    for (var i = days - 1; i >= 0; i--) {
      final k = days - i;
      final day = GroupFigures(
        activeMembers: (k * 7) % 5,
        newMembers: k % 4 == 0 ? 1 : 0,
        posts: k % 3 == 0 ? 1 : 0,
        postViews: (k * 5) % 9,
      );
      active += day.activeMembers;
      joined += day.newMembers;
      posts += day.posts;
      views += day.postViews;
      series.add(
        GroupDay(
          day: today.subtract(Duration(days: i)),
          figures: day,
        ),
      );
    }
    return GroupAnalytics(
      days: days,
      timeZone: timeZone ?? 'Asia/Kolkata',
      // A member active on several days counts once in the period.
      totals: GroupFigures(
        activeMembers: active > g.members.length ? g.members.length : active,
        newMembers: joined,
        posts: posts,
        postViews: views,
      ),
      series: series,
    );
  }

  @override
  Future<GroupDetail> create(GroupDraft draft) async {
    final id = 'demo-new-${++_sequence}';
    final words = draft.cleanName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final g = _DemoGroup(
      id: id,
      slug: '${words.isEmpty ? 'group' : words}-demo$_sequence',
      name: draft.cleanName,
      description: draft.description.trim(),
      rules: _blankAsNull(draft.rules),
      location: _blankAsNull(draft.location),
      topics: draft.cleanTopics,
      industries: [...draft.industries],
      visibility: draft.visibility,
      listed: draft.visibility == GroupVisibility.public || draft.listed,
      postApproval: draft.postApproval,
      memberInvites: draft.memberInvites,
      joinRules: GroupJoinRules(
        approval: draft.visibility == GroupVisibility.public ? GroupJoinApproval.anyone : GroupJoinApproval.admin,
      ),
      memberCount: 1,
      createdAt: now,
      role: GroupRole.owner,
      standing: GroupStanding.active,
      members: [_DemoMember(_me, GroupRole.owner, since: now)],
    );
    _setPicture(g, logo: true, path: draft.logoPath);
    _setPicture(g, logo: false, path: draft.coverPath);
    _groups.add(g);
    return g.detail();
  }

  @override
  Future<GroupDetail> update(String slug, Map<String, Object> changes) async {
    final g = _find(slug);
    _assertManages(g);
    for (final e in changes.entries) {
      final value = e.value;
      switch (e.key) {
        case 'name':
          g.name = '$value';
        case 'description':
          g.description = '$value';
        case 'rules':
          g.rules = _blankAsNull('$value');
        case 'location':
          g.location = _blankAsNull('$value');
        case 'welcomeNote':
          g.welcomeNote = _blankAsNull('$value');
        case 'logoUrl':
          _setPicture(g, logo: true, path: '$value');
        case 'coverUrl':
          _setPicture(g, logo: false, path: '$value');
        case 'listed':
          g.listed = g.visibility == GroupVisibility.public || value == true;
        case 'postApproval':
          g.postApproval = value == true;
        case 'memberInvites':
          g.memberInvites = value == true;
        case 'industries':
          g.industries = [for (final v in value as List) '$v'];
        case 'topics':
          g.topics = [for (final v in value as List) '$v'];
        case 'visibility':
          if (value != g.visibility.api) {
            throw ApiError(
              'A group\'s type cannot be changed once it is created.',
              statusCode: 409,
              code: 'GROUP.TYPE_FIXED',
            );
          }
      }
    }
    return g.detail();
  }

  @override
  Future<void> delete(String slug) async {
    final g = _find(slug);
    if (!g.viewer().canAdminister) {
      throw ApiError('Only an owner of this group can do that.', statusCode: 403, code: 'GROUP.NOT_OWNER');
    }
    g.deleted = true;
  }

  @override
  Future<String> uploadPicture(Uint8List bytes, String fileName, GroupPicturePurpose purpose) async {
    final n = ++_sequence;
    final path = '/uploads/demo-$n.png';
    _uploads[path] = _covers[n % _covers.length];
    return path;
  }

  void _setPicture(_DemoGroup g, {required bool logo, required String? path}) {
    final stored = _blankAsNull(path);
    // An upload answers `/uploads/demo-<n>.png` and is drawn from a bundled cover.
    final asset = stored == null ? null : FeedPicture.asset(_uploads[stored] ?? _covers.first);
    if (logo) {
      g.logoPath = stored;
      g.logo = asset;
    } else {
      g.coverPath = stored;
      g.cover = asset;
    }
  }

  // --- around --------------------------------------------------------------------------------------------------------

  @override
  Future<List<FeedGroupRef>> places() async => [
    const FeedGroupRef(
      id: 'demo-chapter-blr',
      slug: 'bengaluru',
      name: 'Bengaluru Chapter',
      kind: FeedGroupKind.chapter,
    ),
    const FeedGroupRef(
      id: 'demo-council-sust',
      slug: 'sustainability',
      name: 'Sustainability Council',
      kind: FeedGroupKind.council,
    ),
    for (final g in [..._groups]..sort((a, b) => a.name.compareTo(b.name)))
      if (!g.deleted && g.standing == GroupStanding.active)
        FeedGroupRef(id: g.id, slug: g.slug, name: g.name, isPrivate: g.isPrivate),
  ];

  @override
  Future<List<String>> jobTitles() async => const [
    'Facility Manager',
    'Head of Facilities',
    'Workplace Manager',
    'Energy Manager',
    'HSE Manager',
    'Property Manager',
    'Procurement Lead',
  ];

  @override
  Future<List<CityOption>> cities() async => const [
    CityOption(id: 'demo-blr', name: 'Bengaluru', state: 'Karnataka'),
    CityOption(id: 'demo-chn', name: 'Chennai', state: 'Tamil Nadu'),
    CityOption(id: 'demo-hyd', name: 'Hyderabad', state: 'Telangana'),
    CityOption(id: 'demo-mum', name: 'Mumbai', state: 'Maharashtra'),
    CityOption(id: 'demo-pune', name: 'Pune', state: 'Maharashtra'),
  ];

  @override
  Future<GroupWelcome?> welcomeNotice(String slug) async => _welcomes[slug];

  // --- helpers -------------------------------------------------------------------------------------------------------

  static GroupListPage<T> _page<T>(List<T> all, int page, int limit) {
    final start = (page - 1) * limit;
    final items = start >= all.length ? <T>[] : all.sublist(start, (start + limit).clamp(0, all.length));
    return GroupListPage<T>(items: items, page: page, total: all.length, hasNext: start + limit < all.length);
  }

  static String? _blankAsNull(String? value) => value == null || value.trim().isEmpty ? null : value.trim();
}

/// A person in a demo group's lists.
class _DemoMember {
  _DemoMember(this.person, this.role, {this.since, this.note});

  final FeedAuthor person;
  GroupRole role;
  final DateTime? since;
  final String? note;
}

/// A demo group: its fields, the reader's place in it, its people, posts and held posts. Changed in place by writes.
class _DemoGroup {
  _DemoGroup({
    required this.id,
    required this.slug,
    required this.name,
    required this.description,
    required this.createdAt,
    this.rules,
    this.location,
    this.topics = const [],
    this.industries = const [],
    String? logo,
    String? cover,
    this.visibility = GroupVisibility.public,
    bool? listed,
    this.postApproval = false,
    this.memberInvites = true,
    GroupJoinRules? joinRules,
    this.memberCount = 0,
    this.role,
    this.standing,
    this.welcomeNote,
    this.invitedBy,
    List<_DemoMember>? members,
    List<_DemoMember>? requests,
    List<_DemoMember>? invited,
    this.activity = const GroupActivityBadge(),
    this.glance = GroupGlance.empty,
    this.connections = const [],
  }) : listed = listed ?? true,
       joinRules =
           joinRules ??
           GroupJoinRules(
             approval: visibility == GroupVisibility.public ? GroupJoinApproval.anyone : GroupJoinApproval.admin,
           ),
       logo = logo == null ? null : FeedPicture.asset(logo),
       cover = cover == null ? null : FeedPicture.asset(cover),
       logoPath = logo == null ? null : '/uploads/demo-logo-$slug.png',
       coverPath = cover == null ? null : '/uploads/demo-cover-$slug.png',
       members = members ?? [],
       requests = requests ?? [],
       invited = invited ?? [];

  final String id;
  final String slug;
  String name;
  String description;
  final DateTime createdAt;
  String? rules;
  String? location;
  List<String> topics;
  List<String> industries;
  FeedPicture? logo;
  FeedPicture? cover;
  String? logoPath;
  String? coverPath;
  final GroupVisibility visibility;
  bool listed;
  bool postApproval;
  bool memberInvites;
  GroupJoinRules joinRules;
  int memberCount;
  GroupRole? role;
  GroupStanding? standing;
  bool postNotices = true;
  String? welcomeNote;
  final FeedAuthor? invitedBy;
  bool needsApproval = false;
  final List<_DemoMember> members;
  final List<_DemoMember> requests;
  final List<_DemoMember> invited;
  final List<_DemoMember> blocked = [];
  final List<FeedPost> posts = [];
  final List<GroupHeldPost> held = [];
  final GroupActivityBadge activity;
  final GroupGlance glance;
  final List<FeedAuthor> connections;
  bool deleted = false;

  bool get isPrivate => visibility == GroupVisibility.private;

  /// The reader's place as the API works it out (`viewerOf`, `domain/group-policy.ts`).
  GroupViewer viewer() {
    final member = standing == GroupStanding.active;
    final manager = member && (role == GroupRole.owner || role == GroupRole.manager);
    return GroupViewer(
      role: member ? role : null,
      status: standing,
      canReadPosts: !isPrivate || member,
      canPost: member,
      canSeeMembers: member,
      canInvite: member && (manager || memberInvites),
      canManage: manager,
      canAdminister: member && role == GroupRole.owner,
      postsHeld: member && postApproval && role == GroupRole.member,
      postNotices: member && postNotices,
    );
  }

  /// The group as a post's place.
  FeedGroupRef ref({bool? authorIsAdmin}) =>
      FeedGroupRef(id: id, slug: slug, name: name, isPrivate: isPrivate, logo: logo, authorIsAdmin: authorIsAdmin);

  GroupDetail detail() {
    final v = viewer();
    final admins = [
      for (final m in members)
        if (m.role == GroupRole.owner) m,
      for (final m in members)
        if (m.role == GroupRole.manager) m,
    ];
    return GroupDetail(
      id: id,
      slug: slug,
      name: name,
      description: description,
      logoPath: logoPath,
      coverPath: coverPath,
      logo: logo,
      cover: cover,
      visibility: visibility,
      listed: listed,
      topics: topics,
      industries: industries,
      location: location,
      memberCount: memberCount,
      joinApproval: joinRules.approval,
      viewerRole: v.role,
      viewerStatus: standing,
      rules: rules,
      postApproval: postApproval,
      memberInvites: memberInvites,
      createdAt: createdAt,
      owner: admins.isEmpty ? null : DemoGroupsRepository._person(admins.first.person),
      admins: [for (final m in admins.take(6)) DemoGroupsRepository._member(m, GroupStanding.active)],
      viewer: v,
      waiting: v.canManage ? GroupWaiting(requests: requests.length, heldPosts: held.length) : null,
      connections: GroupConnections(
        count: connections.length,
        people: [for (final p in connections.take(3)) DemoGroupsRepository._person(p)],
      ),
      joinRules: v.canManage ? joinRules : null,
      welcomeNote: v.canManage ? welcomeNote : null,
      activity: activity,
    );
  }
}
