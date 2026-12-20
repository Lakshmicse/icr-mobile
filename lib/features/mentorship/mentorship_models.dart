/// What the Mentorship screens draw. The live source fills it from the public
/// mentor directory (`GET /mentorship/mentors`, its `facets`), the public
/// stats, the open cohort programmes, the next group sessions and, for Find
/// Mentors, the mentors matched to the member's goals; the demo source holds
/// the designs' sample content.
library;

import '../feed/feed_models.dart' show FeedPicture;
import 'mentor_filter_labels.dart';
import 'mentorship_format.dart';

export '../feed/feed_models.dart' show FeedPicture;

/// One of the category chips ("Operations & FM"): a competency domain the
/// directory can filter on, with how many mentors list it.
class MentorCategory {
  const MentorCategory({required this.label, this.count = 0});

  final String label;
  final int count;
}

/// A mentor as the directory card draws them.
class Mentor {
  const Mentor({
    required this.id,
    this.userId,
    required this.name,
    this.headline,
    this.role,
    this.avatar,
    this.cover,
    this.coverPreset,
    this.expertise = const [],
    this.approved = true,
    this.topMentor = false,
    this.featured = false,
    this.rating = 0,
    this.ratingCount = 0,
    this.sessionsCompleted = 0,
    this.menteesHelped = 0,
    this.yearsExperience,
    this.companyName,
    this.companyLogo,
    this.companyOnAccount = false,
    this.saved = false,
  });

  final String id;

  /// The mentor's member account: what a "follow" is keyed on.
  final String? userId;
  final String name;

  /// The mentor's own one-liner, shown when they have no current role.
  final String? headline;

  /// "VP Facility Ops @ Infosys": the current role from their career history.
  final String? role;
  final FeedPicture? avatar;

  /// An uploaded banner, when the mentor has one.
  final FeedPicture? cover;

  /// One of the website's ready-made covers (`PROFILE_COVERS` ids) when the
  /// mentor picked one instead of uploading; drawn as its gradient band.
  final String? coverPreset;

  /// The competency domains on the card's small chips.
  final List<String> expertise;

  /// Listed by ICR (every mentor in the public directory is); the seal.
  final bool approved;
  final bool topMentor;
  final bool featured;
  final double rating;
  final int ratingCount;

  /// Sessions the mentor has delivered: the card's "3 sessions delivered" while nobody has reviewed them.
  final int sessionsCompleted;

  /// Mentees they have helped (the "Most Mentored" sort's measure).
  final int menteesHelped;
  final int? yearsExperience;

  /// The employer on the mentor's ICR account, else on their current role.
  final String? companyName;
  final FeedPicture? companyLogo;

  /// Only a company on the account can filter the directory.
  final bool companyOnAccount;
  final bool saved;

  String get roleLine => role ?? headline ?? '';

  /// The ribbon on the card: a paid featured placement first, else the earned Top Mentor badge (the website's
  /// `ribbonFor`); none for everyone else.
  MentorRibbon? get ribbon => featured
      ? MentorRibbon.featured
      : topMentor
      ? MentorRibbon.topMentor
      : null;

  /// The card's standing line ("★ 4.8 (12 reviews)", "3 sessions delivered", "New to the directory").
  MentorStanding get standing =>
      mentorStanding(rating: rating, ratingCount: ratingCount, sessionsCompleted: sessionsCompleted);

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return '${parts.first[0]}${parts.length > 1 ? parts.last[0] : ''}'.toUpperCase();
  }

  Mentor copyWith({bool? saved}) => Mentor(
    id: id,
    userId: userId,
    name: name,
    headline: headline,
    role: role,
    avatar: avatar,
    cover: cover,
    coverPreset: coverPreset,
    expertise: expertise,
    approved: approved,
    topMentor: topMentor,
    featured: featured,
    rating: rating,
    ratingCount: ratingCount,
    sessionsCompleted: sessionsCompleted,
    menteesHelped: menteesHelped,
    yearsExperience: yearsExperience,
    companyName: companyName,
    companyLogo: companyLogo,
    companyOnAccount: companyOnAccount,
    saved: saved ?? this.saved,
  );
}

/// The ribbon on a mentor card, with the website's words for it (`MentorShelfCard.ribbon.*`): the label on the pill
/// and the sentence a long press (and a screen reader) gives.
enum MentorRibbon {
  featured('FEATURED', 'A featured placement on ICR'),
  topMentor('TOP MENTOR', 'Rated 4.5 or higher by three or more mentees across ten or more sessions.');

  const MentorRibbon(this.label, this.title);
  final String label;
  final String title;
}

/// An employer tile ("Learn from top leaders at top enterprises").
class MentorCompany {
  const MentorCompany({required this.name, this.logo, this.mentors = 0, this.onAccount = false, this.brandColor});

  final String name;
  final FeedPicture? logo;

  /// How many listed mentors work there.
  final int mentors;

  /// The directory's company filter matches the company on a mentor's
  /// account, so only such a tile can open a filtered list.
  final bool onAccount;

  /// The wordmark colour (ARGB) when the source names one (the demo does).
  /// Otherwise the tile asks `MentorshipBrand.wordmark` for the company's.
  final int? brandColor;
}

/// How a topic chip is tinted. The design's red chips are the topics a member
/// has selected and its blue ones the topics suggested to them; the API has no
/// such thing, so live they are worked out (`toneTopics`).
enum TopicTone { neutral, blue, red }

class MentorTopic {
  const MentorTopic(this.label, {this.tone = TopicTone.neutral, this.selected = false});

  final String label;
  final TopicTone tone;

  /// Drawn on a grey fill (the design's pressed first chip); only the demo has one.
  final bool selected;
}

/// The woman at the right of the "Become an ICR Mentor" band: the design's own
/// photograph, bundled, since the API has no picture for the band. It is drawn
/// live as well as in the demo.
const mentorBannerPhoto = FeedPicture.asset('assets/images/demo/mentorship/banner_photo.jpg');

/// The "Become an ICR Mentor" band.
class MentorBanner {
  const MentorBanner({required this.title, required this.body, required this.cta, this.photo, this.link});

  final String title;
  final String body;
  final String cta;
  final FeedPicture? photo;

  /// A path on the ICR website.
  final String? link;
}

class CohortAvatar {
  const CohortAvatar({required this.initials, this.photo});

  final String initials;
  final FeedPicture? photo;
}

/// A cohort programme open for applications.
class MentorCohort {
  const MentorCohort({
    required this.id,
    required this.name,
    required this.registeredLabel,
    this.slug,
    this.avatars = const [],
    this.cover,
    this.link,
  });

  final String id;
  final String? slug;
  final String name;

  /// "32 Leaders Registered".
  final String registeredLabel;
  final List<CohortAvatar> avatars;
  final FeedPicture? cover;
  final String? link;
}

/// One of the next group sessions with a seat ("Featured Sessions"; `GET /mentorship/group-sessions`): the pill over
/// it, its title, when it is (in capitals, with the seats left), who hosts it, and what its button says. The row opens
/// the session's page, where the member registers or pays.
class FeaturedSession {
  const FeaturedSession({
    required this.id,
    required this.title,
    required this.kicker,
    required this.when,
    required this.host,
    this.hostPhoto,
    required this.action,
  });

  final String id;
  final String title;

  /// "PAID MASTERCLASS", the first focus area, or "VIDEO CALL CLINIC" (`sessionKicker`).
  final String kicker;

  /// "WED, 17 DEC, 6:30 PM · 4 SEATS LEFT" (`sessionWhen`).
  final String when;

  /// "Asha Nair · Greenleaf Facility Services".
  final String host;
  final FeedPicture? hostPhoto;
  final SessionAction action;

  /// The page the row and its button open.
  String get path => '/mentorship/groups/$id';

  /// The host's initials, for a host with no photo.
  String get hostInitials {
    final name = host.split(' · ').first.trim();
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return '${parts.first[0]}${parts.length > 1 ? parts.last[0] : ''}'.toUpperCase();
  }
}

/// The landing's numbers line (the website's `StatTiles`, `GET /mentorship/public-stats`): listed mentors, completed
/// mentorships, the domains and the cities they cover.
class MentorshipNumbers {
  const MentorshipNumbers({this.mentors = 0, this.mentorshipsCompleted = 0, this.domains = 0, this.cities = 0});

  final int mentors;
  final int mentorshipsCompleted;
  final int domains;
  final int cities;

  /// The figures with their words, zeros left out: "0 mentorships completed" says less than no figure at all.
  List<(int, String)> get shown => [
    for (final f in [
      (mentors, 'Mentors'),
      (mentorshipsCompleted, 'Mentorships Completed'),
      (domains, 'Domains'),
      (cities, 'Cities'),
    ])
      if (f.$1 > 0) f,
  ];
}

/// Find Mentors' "Matched to My Goals" (`GET /mentorship/mentors/recommended`, a Career Pro benefit): up to four
/// mentors ranked against the member's goals, or [locked] when their plan does not carry it.
class MatchedMentors {
  const MatchedMentors({this.mentors = const [], this.locked = false});

  final List<Mentor> mentors;
  final bool locked;

  MatchedMentors copyWith({List<Mentor>? mentors}) => MatchedMentors(mentors: mentors ?? this.mentors, locked: locked);
}

/// What the design calls both mentor grids, with "My" for the member's own (owner, 9 Dec 2026). ICR has no
/// network graph, so "my network" is the mentors the member saved or follows, or who work where they do, ahead
/// of the best rated.
const mentorNetworkTitle = 'Top Mentors in My Network';

/// The landing's third grid (the website's "New to ICR"): the newest listed mentors.
const newToIcrTitle = 'New to ICR';
const newToIcrLead = 'Recently listed mentors, taking on their first mentees.';

/// A titled grid of mentors on the landing.
class MentorShelf {
  const MentorShelf({required this.key, required this.title, required this.mentors, this.lead, this.sort});

  /// `network`, `network-2` or `newest`.
  final String key;
  final String title;
  final List<Mentor> mentors;

  /// The line under the title, when it has one.
  final String? lead;

  /// What its View More sorts Find Mentors by; null keeps the directory's own (Recommended).
  final MentorSort? sort;

  MentorShelf copyWith({List<Mentor>? mentors}) =>
      MentorShelf(key: key, title: title, mentors: mentors ?? this.mentors, lead: lead, sort: sort);
}

/// Everything the Mentorship tab shows at rest.
class MentorshipOverview {
  const MentorshipOverview({
    required this.categories,
    this.selectedCategory,
    required this.domainsBadge,
    this.companies = const [],
    this.shelves = const [],
    this.topics = const [],
    this.banner,
    this.cohorts = const [],
    this.sessions = const [],
    this.numbers,
    this.domains = const [],
  });

  /// The chips: the most-listed domains.
  final List<MentorCategory> categories;
  final String? selectedCategory;

  /// "8+ Domains" as the design words it: the count of domains with a mentor,
  /// rounded down with a "+" (`domainsBadgeFor`).
  final String domainsBadge;

  /// Every domain a listed mentor has, with its mentor count: what the pill opens, so the "15+" can be seen in
  /// full (the chips are only the first few).
  final List<MentorCategory> domains;
  final List<MentorCompany> companies;

  /// The two "Top Mentors in My Network" grids (`network`, `network-2`), then "New to ICR" (`newest`) when it has
  /// anyone; each without a face from an earlier one.
  final List<MentorShelf> shelves;
  final List<MentorTopic> topics;
  final MentorBanner? banner;

  /// The programmes open for applications, up to six ("Cohort Programmes").
  final List<MentorCohort> cohorts;

  /// The next group sessions with a seat ("Featured Sessions").
  final List<FeaturedSession> sessions;

  /// The numbers line; null when the stats could not be read.
  final MentorshipNumbers? numbers;

  /// The first open programme (what a single card shows).
  MentorCohort? get cohort => cohorts.firstOrNull;

  /// The "New to ICR" grid, when it has anyone.
  MentorShelf? get newest => shelves.where((s) => s.key == 'newest').firstOrNull;

  MentorshipOverview copyWith({List<MentorShelf>? shelves}) => MentorshipOverview(
    categories: categories,
    selectedCategory: selectedCategory,
    domainsBadge: domainsBadge,
    companies: companies,
    shelves: shelves ?? this.shelves,
    topics: topics,
    banner: banner,
    cohorts: cohorts,
    sessions: sessions,
    numbers: numbers,
    domains: domains,
  );
}

/// The directory's sort fields: each name is the API's `sortBy`, each label the website's (`MentorDiscovery.sorts`) in
/// Title Case. "Recommended" lists paid featured mentors first, then by plan, then by rating.
enum MentorSort {
  rating('Recommended'),
  menteesHelped('Most Mentored'),
  sessionsCompleted('Most Sessions'),
  yearsExperience('Most Experienced'),
  createdAt('Newest');

  const MentorSort(this.label);
  final String label;
}

class MentorFilters {
  const MentorFilters({
    this.category,
    this.search = '',
    this.sort = MentorSort.rating,
    this.minExperience,
    this.availableOnly = false,
    this.companies = const [],
    this.city,
    this.topOnly = false,
    this.audience,
    this.freeOnly = false,
    this.maxPlanPaisa,
    this.certifications = const [],
    this.mode,
    this.language,
  });

  /// A competency domain (the chip row's; the website takes several, the app's row one).
  final String? category;
  final String search;
  final MentorSort sort;
  final int? minExperience;

  /// Kept so older callers still compile, and does nothing: since 27 Oct 2026 every listed mentor takes requests,
  /// so the website dropped "free slot only" and the API ignores it. Never counted, sent or shown.
  final bool availableOnly;

  /// Employers ("Company: CBRE"): the API matches the company on a mentor's account or any organisation in their
  /// career, so every one goes as `companies=`.
  final List<String> companies;

  /// The city the directory is narrowed to (`city=`, which the API matches by "contains" on a mentor's office or
  /// current role, so the bare "Dubai" finds "Dubai, United Arab Emirates" too): the City pill's choice.
  final String? city;

  /// Top mentors only (`topOnly`: 4.5 or higher across ten or more sessions).
  final bool topOnly;

  /// A career stage the mentor offers mentorship to (`audiences`, a `MentorAudience` value).
  final String? audience;

  /// Only mentors who sell no plan, the free programme (`freeOnly`). Wins over [maxPlanPaisa].
  final bool freeOnly;

  /// A ceiling on a mentor's cheapest plan per month, in paisa (`maxPlanPaisa`).
  final int? maxPlanPaisa;

  /// Certifications the mentor holds (`certifications`).
  final List<String> certifications;

  /// A way of mentoring (`mode`, a `MentorshipMode` value).
  final String? mode;

  /// A language the mentor mentors in (`languages`).
  final String? language;

  /// The first employer, for callers that know only one.
  String? get company => companies.firstOrNull;

  /// Whether a budget band is on.
  bool get hasBudget => freeOnly || (maxPlanPaisa ?? 0) > 0;

  /// How many filters the "Filters (n)" chip counts: one per chip Filtered By draws, so two companies count two. The
  /// words and the sort are not counted.
  int get count =>
      (category == null ? 0 : 1) +
      (city == null ? 0 : 1) +
      (topOnly ? 1 : 0) +
      (audience == null ? 0 : 1) +
      (hasBudget ? 1 : 0) +
      (minExperience == null ? 0 : 1) +
      companies.length +
      certifications.length +
      (mode == null ? 0 : 1) +
      (language == null ? 0 : 1);

  /// The Filters sheet's and the empty list's Clear Filters: every filter goes; the words and the sort the member
  /// chose stay.
  MentorFilters cleared() => MentorFilters(search: search, sort: sort);

  MentorFilters copyWith({
    String? category,
    bool clearCategory = false,
    String? search,
    MentorSort? sort,
    int? minExperience,
    bool clearExperience = false,
    bool? availableOnly,
    List<String>? companies,
    String? city,
    bool clearCity = false,
    bool? topOnly,
    String? audience,
    bool clearAudience = false,
    bool? freeOnly,
    int? maxPlanPaisa,
    bool clearBudget = false,
    List<String>? certifications,
    String? mode,
    bool clearMode = false,
    String? language,
    bool clearLanguage = false,
  }) => MentorFilters(
    category: clearCategory ? null : category ?? this.category,
    search: search ?? this.search,
    sort: sort ?? this.sort,
    minExperience: clearExperience ? null : minExperience ?? this.minExperience,
    availableOnly: availableOnly ?? this.availableOnly,
    companies: companies ?? this.companies,
    city: clearCity ? null : city ?? this.city,
    topOnly: topOnly ?? this.topOnly,
    audience: clearAudience ? null : audience ?? this.audience,
    freeOnly: clearBudget ? false : freeOnly ?? this.freeOnly,
    maxPlanPaisa: clearBudget ? null : maxPlanPaisa ?? this.maxPlanPaisa,
    certifications: certifications ?? this.certifications,
    mode: clearMode ? null : mode ?? this.mode,
    language: clearLanguage ? null : language ?? this.language,
  );

  /// The filters a link to the website's directory carries (`/mentorship/mentors?…`, its `readFilters`): `q`, `sort`,
  /// `expertise` (or the older `category`), `cert`, `lang`, `company`, `for`, `free=1`, `budget` (paisa), `city`,
  /// `mode`, `exp` and `top=1`. A list the app holds one of (the domain, the audience, the language) takes the first;
  /// an unknown sort reads as Recommended; a mode or audience the API does not know is dropped (it would refuse the
  /// whole search); a budget or years that is not a whole number above nought is dropped; `free=1` wins over a budget.
  factory MentorFilters.fromQuery(Map<String, String> q) {
    List<String> csv(String key) => [
      for (final part in (q[key] ?? '').split(','))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    int? positive(String key, {int? max}) {
      final n = int.tryParse((q[key] ?? '').trim());
      if (n == null || n <= 0 || (max != null && n > max)) return null;
      return n;
    }

    String? text(String key) {
      final v = q[key]?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    final sort = MentorSort.values.where((s) => s.name == q['sort']).firstOrNull ?? MentorSort.rating;
    final free = q['free'] == '1';
    final mode = text('mode');
    return MentorFilters(
      search: text('q') ?? '',
      sort: sort,
      category: csv('category').firstOrNull ?? csv('expertise').firstOrNull,
      certifications: csv('cert').toSet().toList(),
      language: csv('lang').firstOrNull,
      companies: csv('company').toSet().toList(),
      audience: csv('for').where(mentorAudienceLabels.containsKey).firstOrNull,
      freeOnly: free,
      maxPlanPaisa: free ? null : positive('budget'),
      city: text('city'),
      mode: mode != null && mentorModeLabels.containsKey(mode) ? mode : null,
      // The API refuses more than 60 years.
      minExperience: positive('exp', max: 60),
      topOnly: q['top'] == '1',
    );
  }
}

/// Which filter a Filtered By chip stands for, in the order the chips are drawn.
enum MentorFilterKind { words, domain, city, top, audience, budget, experience, company, certification, mode, language }

/// One filter in force: its kind, the chip's words, and the value it removes (one company or certification of
/// several).
typedef ActiveMentorFilter = ({MentorFilterKind kind, String label, String value});

/// The filters in force, in the order Filtered By draws them (the website's `ActiveFilters`): the words, the domain,
/// the city, "Top Mentors", the audience, the budget ("Free Programme", "Under ₹25,000"), "Exp: 10+ Yrs", each
/// "Company: CBRE", each certification, the mode ("Video Call") and the language. The sort is no filter.
List<ActiveMentorFilter> activeMentorFilters(MentorFilters f) => [
  if (f.search.isNotEmpty) (kind: MentorFilterKind.words, label: f.search, value: f.search),
  if (f.category != null) (kind: MentorFilterKind.domain, label: f.category!, value: f.category!),
  if (f.city != null) (kind: MentorFilterKind.city, label: f.city!, value: f.city!),
  if (f.topOnly) (kind: MentorFilterKind.top, label: 'Top Mentors', value: 'top'),
  if (f.audience != null) (kind: MentorFilterKind.audience, label: audienceLabel(f.audience!), value: f.audience!),
  if (f.hasBudget)
    (
      kind: MentorFilterKind.budget,
      label: budgetLabel(freeOnly: f.freeOnly, maxPlanPaisa: f.maxPlanPaisa),
      value: f.freeOnly ? 'free' : '${f.maxPlanPaisa}',
    ),
  if (f.minExperience != null)
    (kind: MentorFilterKind.experience, label: 'Exp: ${f.minExperience}+ Yrs', value: '${f.minExperience}'),
  for (final c in f.companies) (kind: MentorFilterKind.company, label: 'Company: $c', value: c),
  for (final c in f.certifications) (kind: MentorFilterKind.certification, label: c, value: c),
  if (f.mode != null) (kind: MentorFilterKind.mode, label: modeLabel(f.mode!), value: f.mode!),
  if (f.language != null) (kind: MentorFilterKind.language, label: f.language!, value: f.language!),
];

/// What the directory can be narrowed by, with how many listed mentors each holds (`GET /mentorship/mentors/facets`,
/// counted over the whole listed directory, most first): the domains (the category chips and the Domain
/// suggestions), the cities (the City sheet's "Cities With Mentors"), the employers (the Company suggestions and the
/// Filters sheet's Companies), and the certifications, languages and career stages (`MentorAudience` values) the
/// Filters sheet offers.
class MentorFacets {
  const MentorFacets({
    this.competencies = const [],
    this.cities = const [],
    this.companies = const [],
    this.certifications = const [],
    this.languages = const [],
    this.audiences = const [],
  });

  final List<MentorCategory> competencies, cities, companies, certifications, languages, audiences;
}

/// A place the City sheet offers (`GET /locations/search`): the words shown ([label], "Dubai, United Arab
/// Emirates") and the city the directory is filtered on ([city], "Dubai"); [hint] is the "Tamil Nadu, India" under
/// an Indian place, none when the label already names them (the website's `CityChoice` and `hintOf`).
class CityChoice {
  const CityChoice({required this.label, required this.city, this.hint});

  final String label, city;
  final String? hint;
}

/// What the search box suggests while the member types (the website's `DirectorySearchBar`): the domains and the
/// companies the facets hold (at once), then the mentors the server finds for the words (a moment later). The rows
/// are drawn in that order, so the row under the finger never moves when the mentors arrive.
class MentorSuggestions {
  const MentorSuggestions({this.domains = const [], this.companies = const [], this.mentors = const []});

  final List<MentorCategory> domains;
  final List<MentorCategory> companies;
  final List<Mentor> mentors;

  bool get isEmpty => domains.isEmpty && companies.isEmpty && mentors.isEmpty;
  bool get isNotEmpty => !isEmpty;
}

/// The facet values that hold [words] (any case), those that start with them first, then those most mentors hold,
/// at most [take] (the website's `facetMatches`, and the City box's narrowing). With no words, the [take] most held.
/// Ties keep the order the list came in.
List<MentorCategory> rankFacets(List<MentorCategory> list, String words, {required int take}) {
  final q = words.trim().toLowerCase();
  final kept = [
    for (final (i, f) in list.indexed)
      if (q.isEmpty || f.label.toLowerCase().contains(q)) (i, f),
  ];
  int starts((int, MentorCategory) e) => q.isNotEmpty && e.$2.label.toLowerCase().startsWith(q) ? 1 : 0;
  kept.sort((a, b) {
    final first = starts(b) - starts(a);
    if (first != 0) return first;
    final more = b.$2.count - a.$2.count;
    return more != 0 ? more : a.$1 - b.$1;
  });
  return [for (final e in kept.take(take)) e.$2];
}

class MentorPage {
  const MentorPage({required this.mentors, required this.total, required this.hasMore});

  final List<Mentor> mentors;

  /// Every mentor matching the filters, not just this page.
  final int total;
  final bool hasMore;
}
