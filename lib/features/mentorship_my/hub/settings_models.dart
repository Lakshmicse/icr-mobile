/// What My Mentoring's Settings tab reads, and the website's rules for its journey strip and listing card
/// (`MentorSettings.tsx`, `mentor/settings/journey.ts`, `SettingsSidebar.tsx`). Pure: no widgets, no API.
library;

import '../../become_mentor/become_mentor_models.dart';
import '../../mentor_desk/mentor_desk_models.dart';
import '../../mentor_desk/offerings/group_schedule.dart' show GroupComposerDefaults;

/// The mentor's own profile as the Settings tab edits it (`GET /mentorship/mentors/me`, read once): the fields the
/// website's form holds, and the group-session defaults, which the profile carries beside them.
class SettingsProfile {
  const SettingsProfile({required this.mentor, this.groupSeats, this.groupMinutes, this.groupWaitlist = true});

  /// The API's answer as the become-a-mentor page reads it.
  factory SettingsProfile.fromJson(Map<String, dynamic> j) {
    final group = GroupComposerDefaults.fromJson(j);
    return SettingsProfile(
      mentor: MyMentorProfile.fromJson(j),
      groupSeats: group.seats,
      groupMinutes: group.durationMin,
      // The website's form starts the switch on when the profile keeps no choice (`defaultGroupWaitlist ?? true`).
      groupWaitlist: group.waitlist ?? true,
    );
  }

  final MyMentorProfile mentor;

  /// The usual seats of a new group session; null when the mentor keeps no preference.
  final int? groupSeats;

  /// Its usual length in minutes; null for no preference.
  final int? groupMinutes;

  /// Whether a full group session opens a waitlist.
  final bool groupWaitlist;

  MentorStatus get status => mentor.status;
  bool get discoverable => mentor.discoverable;
  String? get cadence => mentor.cadence;
  List<String> get modes => mentor.preferredModes;
  String get note => mentor.availabilityNote ?? '';
  String get timezone => mentor.timezone;
  String get meetingLink => mentor.meetingLink ?? '';
  List<String> get expertiseKeys => mentor.expertiseKeys;

  /// The weekly hours, as the Mentor Dashboard's week draws them.
  List<WeeklyBlock> get blocks => [
    for (final b in mentor.availability) WeeklyBlock(weekday: b.weekday, startMin: b.startMin, endMin: b.endMin),
  ];

  /// Taking mentees is the owner's switch, offered once the profile is listed (`status === APPROVED`).
  bool get approved => mentor.status == MentorStatus.approved;

  /// A copy with the directory switch moved (the switch moves at once and goes back on a refusal).
  SettingsProfile withDiscoverable(bool on) => SettingsProfile(
    mentor: MyMentorProfile(
      id: mentor.id,
      status: mentor.status,
      bioHtml: mentor.bioHtml,
      competencies: mentor.competencies,
      expertiseKeys: mentor.expertiseKeys,
      certifications: mentor.certifications,
      topics: mentor.topics,
      targetRoles: mentor.targetRoles,
      targetAudiences: mentor.targetAudiences,
      preferredModes: mentor.preferredModes,
      cadence: mentor.cadence,
      capacity: mentor.capacity,
      openSlots: mentor.openSlots,
      timezone: mentor.timezone,
      availabilityNote: mentor.availabilityNote,
      availability: mentor.availability,
      reviewNote: mentor.reviewNote,
      discoverable: on,
      meetingLink: mentor.meetingLink,
      headline: mentor.headline,
    ),
    groupSeats: groupSeats,
    groupMinutes: groupMinutes,
    groupWaitlist: groupWaitlist,
  );
}

// --- the journey strip (`journey.ts`) ------------------------------------------------------------------------------

/// The four beats of a mentor's journey, in order. The keys are the website's (`JourneyStage`), shared with the
/// mentee's strip; a mentor reads them as Profile, Listed, Requests and Sessions.
enum JourneyStage {
  goals('Profile'),
  preferences('Listed'),
  match('Requests'),
  sessions('Sessions');

  const JourneyStage(this.label);
  final String label;
}

/// Where a mentor is, in the order the product gates them: Profile until nothing stops a submission, Listed while
/// being findable is the work, Requests while some wait, Sessions once a mentorship runs (`journeyStage`).
JourneyStage journeyStage(DeskDashboard? d, MentorReadiness? r) {
  if (d == null || !d.isListed) return r?.canSubmit == false ? JourneyStage.goals : JourneyStage.preferences;
  if (d.menteesActive > 0) return JourneyStage.sessions;
  if (d.requestsPending > 0) return JourneyStage.match;
  // Listed, nobody waiting, nobody paired: the work is being findable.
  return JourneyStage.preferences;
}

/// The beats already behind the mentor (`journeyDone`).
List<JourneyStage> journeyDone(DeskDashboard? d, MentorReadiness? r) => [
  // "Profile" is done once there is nothing stopping a submission.
  if ((r?.canSubmit ?? false) || (d?.completenessScore ?? 0) >= 80) JourneyStage.goals,
  if (d?.isListed ?? false) JourneyStage.preferences,
  if ((d?.requestsPending ?? 0) > 0 || (d?.menteesActive ?? 0) > 0) JourneyStage.match,
];

// --- My Listing (`ListingCard`) -------------------------------------------------------------------------------------

/// The listing's one word: Live when the directory shows the mentor, Not Listed when they would take mentees but are
/// not shown, Hidden when they switched it off.
enum ListingState {
  live('Live'),
  notListed('Not Listed'),
  hidden('Hidden');

  const ListingState(this.label);
  final String label;
}

ListingState listingStateOf({required bool isListed, required bool discoverable}) => isListed
    ? ListingState.live
    : discoverable
    ? ListingState.notListed
    : ListingState.hidden;

// --- Listing and Conduct (`ApprovalCard`) ----------------------------------------------------------------------------

/// Why the listing needs the code of conduct again, or null when it does not: the code changed since the mentor
/// accepted it ([stale]), or the two-year listing is due for renewal.
enum ConductDue { stale, renewal }

/// Nothing is due while the readiness is unread (the website's card waits for it the same way).
ConductDue? conductDueOf(MentorReadiness? r, String? currentVersion) {
  if (r == null) return null;
  final stale = currentVersion != null && currentVersion.isNotEmpty && r.conductVersion != currentVersion;
  if (stale) return ConductDue.stale;
  if (r.renewalDue) return ConductDue.renewal;
  return null;
}

// --- Group Session Defaults ----------------------------------------------------------------------------------------

/// A whole number typed in a defaults field: null for blank (no preference), or the number; [ok] false when the text
/// is not a whole number within [min] and [max].
({int? value, bool ok}) wholeIn(String raw, int min, int max) {
  final t = raw.trim();
  if (t.isEmpty) return (value: null, ok: true);
  final n = int.tryParse(t);
  return (value: n, ok: n != null && n >= min && n <= max);
}
