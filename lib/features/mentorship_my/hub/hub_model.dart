/// The rules of My Mentoring, the one mentoring page (owner, 10 Dec 2026): which tabs it has and in what order, whose
/// each tab is, which a member sees, and where a website link (`/mentorship/my?tab=…&sub=…`, `/mentorship/mentor?…`)
/// opens it. Ported from the website's `components/mentorship/my/overview/overviewModel.ts`; no widgets here.
library;

import '../sessions/sides.dart';

/// Whose a tab is: everyone's, or one side of mentoring's.
enum HubHolder { all, mentor, mentee }

/// The tab row, in the order it reads (the website's `TAB_KEYS`). [key] is the website's `?tab=` word, which links
/// already sent carry, so it is never renamed: `active` stays the Overview's key, `work` reads Mentor Engagements,
/// `purchases` Mentoring Sessions, `services` Offerings and `sales` Earnings.
enum HubTab {
  active('active', 'Overview', HubHolder.all),
  work('work', 'Mentor Engagements', HubHolder.mentor),
  purchases('purchases', 'Mentoring Sessions', HubHolder.mentee),
  services('services', 'Offerings', HubHolder.mentor),
  cohorts('cohorts', 'Cohorts', HubHolder.mentor),
  calendar('calendar', 'Calendar', HubHolder.all),
  saved('saved', 'Saved Mentors', HubHolder.mentee),
  sales('sales', 'Earnings', HubHolder.mentor),
  settings('settings', 'Settings', HubHolder.mentor),
  reports('reports', 'Reports', HubHolder.all);

  const HubTab(this.key, this.label, this.holder);

  /// The website's `?tab=` word.
  final String key;

  /// The tab's name in the row (Title Case, the app's rule).
  final String label;
  final HubHolder holder;

  /// The tab [key] is the word of; null for none.
  static HubTab? ofKey(String? key) {
    for (final t in values) {
      if (t.key == key) return t;
    }
    return null;
  }
}

/// Other names a sent link may use for a tab (the website's `TAB_ALIASES`): `plans` and `mentoring` open Offerings
/// on that section.
const hubTabAliases = <String, HubTab>{
  'overview': HubTab.active,
  'plans': HubTab.services,
  'mentoring': HubTab.services,
};

/// A tab that became a sub-tab (the website's `TAB_SUB_ALIASES`): the key a sent link still carries, and where it
/// lands now.
const hubTabSubAliases = <String, ({HubTab tab, String sub})>{
  'requests': (tab: HubTab.purchases, sub: 'requests'),
  'goals': (tab: HubTab.purchases, sub: 'goals'),
};

/// The five sub-tabs of each side, in the order they read (the website's `MENTOR_SUBS` and `MENTEE_SUBS`).
const mentorSubs = ['mentees', 'upcoming', 'past', 'requests', 'goals'];
const menteeSubs = ['mentors', 'upcoming', 'past', 'requests', 'goals'];

/// The mentor side's sub-tab (the website's `mentorSubFromParams`): `?sub=` when it names one, else what an older
/// link meant (`only=plans` and `lane=plans` were the mentees, `only=waiting` what waits on the other side,
/// `only=today|week`, `view=sessions` or any lane the sessions), else the first.
String mentorSubFromParams({String? sub, String? only, String? lane, String? view}) {
  if (mentorSubs.contains(sub)) return sub!;
  if (only == 'plans' || lane == 'plans') return 'mentees';
  if (only == 'waiting') return 'requests';
  if (only == 'today' || only == 'week' || view == 'sessions' || (lane != null && lane.isNotEmpty)) return 'upcoming';
  return 'mentees';
}

/// The mentee side's sub-tab (the website's `menteeSubFromParams`): `?sub=`, else the one an old `?tab=requests|goals`
/// names, else the first.
String menteeSubFromParams({String? sub, String? tab}) {
  if (menteeSubs.contains(sub)) return sub!;
  final alias = tab == null ? null : hubTabSubAliases[tab];
  if (alias != null && menteeSubs.contains(alias.sub)) return alias.sub;
  return 'mentors';
}

/// The tab a `?tab=` word names, through its aliases (the website's `tabFromParam`); null for none or an unknown one.
HubTab? hubTabFromParam(String? param) {
  if (param == null || param.isEmpty) return null;
  return HubTab.ofKey(param) ?? hubTabAliases[param] ?? hubTabSubAliases[param]?.tab;
}

/// The tabs a member sees (the website's `visibleTabs`): each side's tabs only while they hold that side, Cohorts only
/// while they organise a programme, Reports only once they raised a concern, plus whatever tab a link [named], so an
/// old link always lands.
List<HubTab> visibleHubTabs({
  required bool mentor,
  required bool mentee,
  required bool organising,
  required bool hasReports,
  HubTab? named,
}) => [
  for (final t in HubTab.values)
    if (t == named ||
        !((t.holder == HubHolder.mentor && !mentor) ||
            (t.holder == HubHolder.mentee && !mentee) ||
            (t == HubTab.cohorts && !organising) ||
            (t == HubTab.reports && !hasReports)))
      t,
];

// --- where a link opens -------------------------------------------------------------------------------------------

/// Where a website mentoring link opens in the app: My Mentoring on a tab ([HubPlace]), or the certificates page
/// ([CertificatesPlace]), which is not a tab.
sealed class MentoringPlace {
  const MentoringPlace();
}

/// My Mentoring on [tab] (null: Overview), with what a link says about it: Mentor Engagements' sub-tab ([mentorSub])
/// or record ([focusId], ringed on the sub-tab that lists it); Mentoring Sessions' sub-tab ([menteeSub]) or purchase
/// ([purchaseId], ringed); the report a concern notice names ([concernId]); a section of Offerings or Settings
/// ([section], `plans`, `mentoring`, `groups`, `availability`); and the calendar's chip ([calendarSide], null All).
final class HubPlace extends MentoringPlace {
  const HubPlace({
    this.tab,
    this.mentorSub,
    this.menteeSub,
    this.focusId,
    this.purchaseId,
    this.concernId,
    this.section,
    this.calendarSide,
  });

  final HubTab? tab;
  final MentorTab? mentorSub;
  final MenteeTab? menteeSub;
  final String? focusId;
  final String? purchaseId;
  final String? concernId;
  final String? section;
  final MentoringSide? calendarSide;

  /// The tab it opens on: Overview when none is named.
  HubTab get opens => tab ?? HubTab.active;

  @override
  bool operator ==(Object other) =>
      other is HubPlace &&
      other.tab == tab &&
      other.mentorSub == mentorSub &&
      other.menteeSub == menteeSub &&
      other.focusId == focusId &&
      other.purchaseId == purchaseId &&
      other.concernId == concernId &&
      other.section == section &&
      other.calendarSide == calendarSide;

  @override
  int get hashCode =>
      Object.hash(HubPlace, tab, mentorSub, menteeSub, focusId, purchaseId, concernId, section, calendarSide);

  @override
  String toString() {
    final parts = [
      if (tab != null) 'tab: ${tab!.key}',
      if (mentorSub != null) 'mentorSub: ${mentorSub!.name}',
      if (menteeSub != null) 'menteeSub: ${menteeSub!.name}',
      if (focusId != null) 'focusId: $focusId',
      if (purchaseId != null) 'purchaseId: $purchaseId',
      if (concernId != null) 'concernId: $concernId',
      if (section != null) 'section: $section',
      if (calendarSide != null) 'calendarSide: ${calendarSide!.name}',
    ];
    return 'HubPlace(${parts.join(', ')})';
  }
}

/// The mentoring certificates page (`?tab=certificates`), opened on its own as the ⋯ opens it.
final class CertificatesPlace extends MentoringPlace {
  const CertificatesPlace();

  @override
  bool operator ==(Object other) => other is CertificatesPlace;

  @override
  int get hashCode => (CertificatesPlace).hashCode;

  @override
  String toString() => 'CertificatesPlace()';
}

/// Where `/mentorship/my?<q>` opens. `?tab=` through its aliases; no tab, `overview`, `active` or a word no tab has
/// opens Overview. `work` takes `?sub=`, else `?focus=` (the sub-tab that lists the record), else the Desk's older
/// `only`, `lane` and `view` words; `purchases` (and the old `requests` and `goals`) `?sub=` and `?purchase=`;
/// `reports` `?concern=`; `services` the section an old `plans` or `mentoring` names, or `?section=`; `settings`
/// `?section=`; `certificates` the certificates page.
MentoringPlace mentoringPlaceOf(Map<String, String> q) {
  final raw = q['tab'];
  if (raw == 'certificates') return const CertificatesPlace();
  final tab = hubTabFromParam(raw);
  switch (tab) {
    case HubTab.work:
      final focus = _given(q['focus']);
      // A named record opens the sub-tab that lists it; the older words name one only when nothing else does.
      return HubPlace(
        tab: tab,
        mentorSub: MentorTab.fromSub(q['sub']) ?? (focus == null ? _oldWorkSub(q) : null),
        focusId: focus,
      );
    case HubTab.purchases:
      final alias = raw == null ? null : hubTabSubAliases[raw];
      return HubPlace(
        tab: tab,
        menteeSub: MenteeTab.fromSub(q['sub']) ?? MenteeTab.fromSub(alias?.sub),
        purchaseId: _given(q['purchase']),
      );
    case HubTab.reports:
      return HubPlace(tab: tab, concernId: _given(q['concern']));
    case HubTab.services:
      return HubPlace(tab: tab, section: raw == 'plans' || raw == 'mentoring' ? raw : _given(q['section']));
    case HubTab.settings:
      return HubPlace(tab: tab, section: _given(q['section']));
    case HubTab.active:
    case null:
      return const HubPlace();
    case HubTab.cohorts || HubTab.calendar || HubTab.saved || HubTab.sales:
      return HubPlace(tab: tab);
  }
}

/// Where `/mentorship/mentor?<q>` opens (the website redirects it to `/mentorship/my`, keeping its query; the app keeps
/// the Mentor Dashboard's own words too): no tab, `overview` and `reviews` Overview; the Desk's old people tabs
/// (`requests`, `mentees`) Mentor Engagements on that sub-tab; its `calendar` the Calendar on the Mentor chip; `hours`
/// and `availability` Settings on Availability; `earnings` Earnings; everything else as `/mentorship/my` reads it.
MentoringPlace deskPlaceOf(Map<String, String> q) => switch (q['tab']) {
  'requests' => const HubPlace(tab: HubTab.work, mentorSub: MentorTab.requests),
  'mentees' => const HubPlace(tab: HubTab.work, mentorSub: MentorTab.mentees),
  'calendar' => const HubPlace(tab: HubTab.calendar, calendarSide: MentoringSide.mentor),
  'hours' || 'availability' => const HubPlace(tab: HubTab.settings, section: 'availability'),
  'earnings' => const HubPlace(tab: HubTab.sales),
  'reviews' => const HubPlace(),
  _ => mentoringPlaceOf(q),
};

/// The website's address of [place], as `/mentorship/my` reads it again ([mentoringPlaceOf]).
String hubPath(HubPlace place) {
  final q = <String, String>{
    if (place.tab != null && place.tab != HubTab.active) 'tab': place.tab!.key,
    if (place.mentorSub != null) 'sub': place.mentorSub!.name,
    if (place.menteeSub != null) 'sub': place.menteeSub!.name,
    if (place.focusId != null) 'focus': place.focusId!,
    if (place.purchaseId != null) 'purchase': place.purchaseId!,
    if (place.concernId != null) 'concern': place.concernId!,
    if (place.section != null) 'section': place.section!,
  };
  if (q.isEmpty) return '/mentorship/my';
  return '/mentorship/my?${[for (final e in q.entries) '${e.key}=${Uri.encodeQueryComponent(e.value)}'].join('&')}';
}

/// The Desk's old words for Mentor Engagements' sub-tabs, when a link names neither a sub-tab nor a record: null when
/// it names none, so the side opens on its own default (Requests while anything waits, else Mentees). The website
/// opens Mentees then ([mentorSubFromParams] with `explicitSub` false).
MentorTab? _oldWorkSub(Map<String, String> q) {
  final only = q['only'];
  final lane = _given(q['lane']);
  final view = q['view'];
  final meant = const {'plans', 'waiting', 'today', 'week'}.contains(only) || view == 'sessions' || lane != null;
  return meant ? MentorTab.fromSub(mentorSubFromParams(only: only, lane: lane, view: view)) : null;
}

String? _given(String? value) => value == null || value.trim().isEmpty ? null : value;
