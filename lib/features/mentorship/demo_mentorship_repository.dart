import '../../core/config.dart';
import 'mentorship_format.dart';
import 'mentorship_models.dart';
import 'mentorship_repository.dart';

/// The Mentorship designs' sample content, bundled for design review.
class DemoMentorshipRepository implements MentorshipRepository {
  DemoMentorshipRepository();

  static const _dir = 'assets/images/demo/mentorship';

  /// A sample mentor; most are rated 4.8 by twelve, a few stand otherwise so every card's standing line and ribbon
  /// can be seen (a featured placement, a Top Mentor, sessions without reviews, someone new).
  static Mentor _mentor(
    String id,
    String name,
    String role,
    List<String> expertise, {
    bool featured = false,
    bool topMentor = false,
    int ratingCount = 12,
    int sessionsCompleted = 18,
  }) => Mentor(
    id: id,
    name: name,
    role: role,
    avatar: FeedPicture.asset('$_dir/avatar_$id.jpg'),
    cover: FeedPicture.asset('$_dir/cover_$id.jpg'),
    expertise: expertise,
    approved: true,
    featured: featured,
    topMentor: topMentor,
    rating: ratingCount > 0 ? 4.8 : 0,
    ratingCount: ratingCount,
    sessionsCompleted: sessionsCompleted,
    yearsExperience: 14,
  );

  /// The eight cards of both designs, in their order.
  static final mentors = <Mentor>[
    _mentor('rajesh', 'Rajesh Sharma', 'VP Facility Ops @ Infosys', ['Smart Campuses', 'Smart Campuses', 'BMS']),
    _mentor('rajesh2', 'Rajesh Sharma', 'VP Facility Ops @ Infosys', ['Smart Campuses', 'Smart Campuses', 'BMS']),
    _mentor('lisa', 'Lisa Cheng', 'Director of Sustainability @ Google', [
      'Green Initiatives',
      'Renewable Energy',
      'Design',
    ], featured: true),
    _mentor('david', 'David Kim', 'Chief Technology Officer @ Cisco', [
      'Smart Cities',
      'IoT Solutions',
      'Network Optimization',
    ], topMentor: true),
    _mentor('sophia', 'Sophia Patel', 'Head of Innovation @ Microsoft', [
      'Digital Transformation',
      'AI Integration',
      'Cloud Solutions',
    ]),
    _mentor('michael', 'Michael Johnson', 'Product Manager @ Amazon', [
      'E-Commerce',
      'User Experience',
      'Data Analytics',
    ]),
    _mentor(
      'emma',
      'Emma Thompson',
      'Lead Architect @ Tesla',
      ['Electric Vehicles', 'Sustainable Engineering', 'FCM'],
      ratingCount: 0,
      sessionsCompleted: 3,
    ),
    _mentor(
      'james',
      'James Rodriguez',
      'Operations Manager @ SpaceX',
      ['Aerospace', 'Launch Operations'],
      ratingCount: 0,
      sessionsCompleted: 0,
    ),
  ];

  static const categoryList = [
    MentorCategory(label: 'Operations & FM', count: 48),
    MentorCategory(label: 'Sustainability & ESG', count: 31),
    MentorCategory(label: 'Smart Buildings & IoT', count: 19),
    MentorCategory(label: 'Workplace Strategy', count: 12),
    MentorCategory(label: 'Energy Management', count: 9),
  ];

  static const companies = [
    MentorCompany(name: 'Microsoft', mentors: 6, onAccount: true),
    MentorCompany(name: 'Amazon', mentors: 5, onAccount: true),
    MentorCompany(name: 'JLL', mentors: 5, onAccount: true),
    MentorCompany(name: 'CBRE', mentors: 4, onAccount: true),
    MentorCompany(name: 'CBRE', mentors: 4, onAccount: true),
    MentorCompany(name: 'JLL', mentors: 3, onAccount: true),
    MentorCompany(name: 'Google', mentors: 3, onAccount: true),
    MentorCompany(name: 'Infosys', mentors: 2, onAccount: true),
  ];

  static const topics = [
    MentorTopic('Space Optimization', selected: true),
    MentorTopic('Sustainability'),
    MentorTopic('Workplace Safety', tone: TopicTone.red),
    MentorTopic('Budgeting & Costing', tone: TopicTone.blue),
    MentorTopic('Vendor Management', tone: TopicTone.blue),
    MentorTopic('Employee Wellbeing', tone: TopicTone.red),
    MentorTopic('Technology Integration'),
    MentorTopic('Energy Management'),
    MentorTopic('Energy Management'),
  ];

  static const banner = MentorBanner(
    title: 'Become an ICR Mentor & Shape the Next Generation',
    body: 'Join 3,000+ senior leaders guiding emerging facility managers and corporate real estate professionals.',
    cta: 'Apply as Mentor',
    photo: FeedPicture.asset('$_dir/banner_photo.jpg'),
    link: '/mentorship/become-a-mentor',
  );

  static const cohort = MentorCohort(
    id: 'demo-cohort',
    slug: 'fm-leadership-esg-masterclass',
    name: 'FM Leadership & ESG Masterclass',
    registeredLabel: '32 Leaders Registered',
    avatars: [
      CohortAvatar(initials: 'RK'),
      CohortAvatar(initials: 'AN'),
      CohortAvatar(initials: 'SJ'),
    ],
    link: '/mentorship/programmes/fm-leadership-esg-masterclass',
  );

  /// The programmes open for applications: the design's, then a second, so the row swipes.
  static const cohorts = [
    cohort,
    MentorCohort(
      id: 'demo-cohort-2',
      slug: 'bengaluru-graduate-mentoring',
      name: 'Bengaluru Graduate Mentoring',
      registeredLabel: '18 Leaders Registered',
      avatars: [
        CohortAvatar(initials: 'LC'),
        CohortAvatar(initials: 'DK'),
      ],
      link: '/mentorship/programmes/bengaluru-graduate-mentoring',
    ),
  ];

  /// The next group sessions: the design's three titles, one for each of the buttons a seat can show.
  static const sessions = [
    FeaturedSession(
      id: 'demo-session-interview',
      title: 'Personal Interview & Leadership Strategy',
      kicker: 'PAID MASTERCLASS',
      when: 'WED, 16 DEC, 6:30 PM · 4 SEATS LEFT',
      host: 'Rajesh Sharma · Infosys',
      hostPhoto: FeedPicture.asset('$_dir/avatar_rajesh.jpg'),
      action: SessionAction.reserveSeat,
    ),
    FeaturedSession(
      id: 'demo-session-discovery',
      title: "What's going wrong? Discovery Call",
      kicker: 'CAREER GROWTH',
      when: 'FRI, 18 DEC, 11:00 AM · 12 SEATS LEFT',
      host: 'Lisa Cheng · Google',
      hostPhoto: FeedPicture.asset('$_dir/avatar_lisa.jpg'),
      action: SessionAction.registerFree,
    ),
    FeaturedSession(
      id: 'demo-session-review',
      title: 'Enterprise Resume & LinkedIn Niche Review',
      kicker: 'VIDEO CALL CLINIC',
      when: 'TUE, 5 JAN, 5:00 PM',
      host: 'David Kim · Cisco',
      hostPhoto: FeedPicture.asset('$_dir/avatar_david.jpg'),
      action: SessionAction.joinWaitlist,
    ),
  ];

  /// The numbers line.
  static const numbers = MentorshipNumbers(mentors: 48, mentorshipsCompleted: 120, domains: 15, cities: 12);

  /// Who "Matched to My Goals" ranks first.
  static const matchedIds = ['sophia', 'michael', 'emma', 'james'];

  /// The design's "48 matches".
  static const total = 48;

  /// Where each sample mentor works from: what the City sheet's "Cities With Mentors" counts and the city filter
  /// matches.
  static const mentorCities = <String, String>{
    'rajesh': 'Bengaluru',
    'rajesh2': 'Pune',
    'lisa': 'Pune',
    'david': 'Mumbai',
    'sophia': 'Hyderabad',
    'michael': 'Bengaluru',
    'emma': 'Pune',
    'james': 'Chennai',
  };

  /// A short list of places, standing in for `GET /locations/search`, with the state and country under an Indian
  /// place and none under a place abroad, whose label already names them.
  static const placeList = <CityChoice>[
    CityChoice(label: 'Pune', city: 'Pune', hint: 'Maharashtra, India'),
    CityChoice(label: 'Pudukkottai', city: 'Pudukkottai', hint: 'Tamil Nadu, India'),
    CityChoice(label: 'Puri', city: 'Puri', hint: 'Odisha, India'),
    CityChoice(label: 'Purnia', city: 'Purnia', hint: 'Bihar, India'),
    CityChoice(label: 'Pusad', city: 'Pusad', hint: 'Maharashtra, India'),
    CityChoice(label: 'Mumbai', city: 'Mumbai', hint: 'Maharashtra, India'),
    CityChoice(label: 'Mysuru', city: 'Mysuru', hint: 'Karnataka, India'),
    CityChoice(label: 'Bengaluru', city: 'Bengaluru', hint: 'Karnataka, India'),
    CityChoice(label: 'Chennai', city: 'Chennai', hint: 'Tamil Nadu, India'),
    CityChoice(label: 'Hyderabad', city: 'Hyderabad', hint: 'Telangana, India'),
    CityChoice(label: 'Dubai, United Arab Emirates', city: 'Dubai'),
    CityChoice(label: 'Singapore', city: 'Singapore', hint: 'Singapore'),
  ];

  /// How many of the sample mentors each value of [of] names, most first, in the order first seen on a tie.
  static List<MentorCategory> _tally(Iterable<String?> of) {
    final counts = <String, int>{};
    for (final v in of) {
      if (v != null && v.isNotEmpty) counts[v] = (counts[v] ?? 0) + 1;
    }
    final out = [for (final e in counts.entries) MentorCategory(label: e.key, count: e.value)];
    return rankFacets(out, '', take: out.length);
  }

  /// The employer after the role's "@".
  static String? _employer(Mentor m) {
    final role = m.role;
    final at = role?.lastIndexOf('@') ?? -1;
    return at < 0 ? null : role!.substring(at + 1).trim();
  }

  final _saved = <String>{};

  List<Mentor> get _withSaves => [for (final m in mentors) m.copyWith(saved: _saved.contains(m.id))];

  @override
  Future<MentorshipOverview> overview({String? category}) async {
    final shelf = _withSaves;
    return MentorshipOverview(
      categories: categoryList,
      selectedCategory: category ?? categoryList.first.label,
      domainsBadge: domainsBadgeFor(8),
      domains: categoryList,
      companies: companies,
      shelves: [
        MentorShelf(key: 'network', title: mentorNetworkTitle, mentors: shelf),
        MentorShelf(key: 'network-2', title: mentorNetworkTitle, mentors: shelf, sort: MentorSort.sessionsCompleted),
        MentorShelf(
          key: 'newest',
          title: newToIcrTitle,
          lead: newToIcrLead,
          mentors: shelf.reversed.toList(),
          sort: MentorSort.createdAt,
        ),
      ],
      topics: topics,
      banner: banner,
      cohorts: cohorts,
      sessions: sessions,
      numbers: numbers,
    );
  }

  @override
  Future<MatchedMentors> matched() async =>
      MatchedMentors(mentors: [for (final id in matchedIds) _withSaves.firstWhere((m) => m.id == id)]);

  @override
  Future<List<MentorCategory>> categories() async => categoryList;

  /// The Filters sheet's other facets, so every section of it can be seen in the demo.
  static const certificationFacets = [
    MentorCategory(label: 'LEED AP', count: 5),
    MentorCategory(label: 'PMP', count: 4),
    MentorCategory(label: 'IFMA FMP', count: 3),
    MentorCategory(label: 'BIM', count: 2),
  ];
  static const languageFacets = [
    MentorCategory(label: 'English', count: 8),
    MentorCategory(label: 'Hindi', count: 5),
    MentorCategory(label: 'Kannada', count: 2),
  ];
  static const audienceFacets = [
    MentorCategory(label: 'EARLY_CAREER', count: 6),
    MentorCategory(label: 'WORKING_PROFESSIONAL', count: 5),
    MentorCategory(label: 'CAREER_SWITCHER', count: 3),
    MentorCategory(label: 'PEOPLE_LEADER', count: 2),
    MentorCategory(label: 'RETURNER', count: 1),
  ];

  @override
  Future<MentorFacets> facets() async => MentorFacets(
    competencies: categoryList,
    cities: _tally(mentors.map((m) => mentorCities[m.id])),
    companies: _tally(mentors.map(_employer)),
    certifications: certificationFacets,
    languages: languageFacets,
    audiences: audienceFacets,
  );

  /// The sample mentors whose name, role or expertise holds the words, four at most.
  @override
  Future<List<Mentor>> suggestMentors(String words) async {
    final q = words.trim().toLowerCase();
    if (q.isEmpty) return const [];
    bool holds(Mentor m) => [m.name, m.roleLine, ...m.expertise].any((s) => s.toLowerCase().contains(q));
    return _withSaves.where(holds).take(4).toList();
  }

  /// The places whose name starts with the words (ICR's city list matches that way), from two letters.
  @override
  Future<List<CityChoice>> places(String query) async {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return const [];
    return [
      for (final p in placeList)
        if (p.label.toLowerCase().startsWith(q)) p,
    ];
  }

  @override
  Future<MentorPage> search(MentorFilters filters, {int page = 1}) async {
    final q = filters.search.toLowerCase();
    final companies = [for (final c in filters.companies) c.toLowerCase()];
    final city = filters.city?.toLowerCase();
    final rows = _withSaves
        .where((m) => q.isEmpty || m.name.toLowerCase().contains(q))
        .where((m) => companies.isEmpty || companies.any((c) => (m.role ?? '').toLowerCase().endsWith('@ $c')))
        .where((m) => city == null || (mentorCities[m.id] ?? '').toLowerCase().contains(city))
        .toList();
    if (q.isNotEmpty || companies.isNotEmpty || city != null) {
      return MentorPage(mentors: rows, total: rows.length, hasMore: false);
    }
    // Further pages repeat the design's eight under new ids, up to the 48.
    final shown = page * rows.length;
    return MentorPage(
      mentors: page == 1 ? rows : [for (final m in rows) _copy(m, '${m.id}-p$page')],
      total: total,
      hasMore: shown < total,
    );
  }

  static Mentor _copy(Mentor m, String id) => Mentor(
    id: id,
    name: m.name,
    role: m.role,
    avatar: m.avatar,
    cover: m.cover,
    expertise: m.expertise,
    approved: m.approved,
    rating: m.rating,
    ratingCount: m.ratingCount,
    sessionsCompleted: m.sessionsCompleted,
    menteesHelped: m.menteesHelped,
    topMentor: m.topMentor,
    featured: m.featured,
    yearsExperience: m.yearsExperience,
    saved: m.saved,
  );

  @override
  Future<void> setSaved(Mentor mentor, bool saved) async => saved ? _saved.add(mentor.id) : _saved.remove(mentor.id);

  @override
  Future<int> unreadNotifications() async => 1;

  @override
  Uri link(Mentor mentor) => AppConfig.sitePage('/mentorship/mentors');
}
