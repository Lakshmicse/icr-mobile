/// The member network's connections, as the website's `/network` and a member's profile read them
/// (`backend/src/modules/network`, `packages/shared/src/network.ts`): where the reader stands to a member, the
/// invitations waiting either way, and the people lists a profile opens (connections, mutual connections,
/// followers and following).
///
/// A connection is two-way and starts with an invitation the other member accepts or ignores; a follow stays
/// one-way (`/members/:id/follow`). The names here avoid the timeline's own `Relation` and `ConnectState`.
library;

import 'dart:math' as math;

import '../../account/account_models.dart' show FollowState;

/// `NETWORK_LIMITS`: what the API holds a note and a withdrawal to.
abstract final class NetworkLimits {
  /// The longest note sent with an invitation.
  static const noteMax = 300;

  /// Days before a withdrawn invitation may be sent again (`reinviteCooldownDays`).
  static const reinviteDays = 21;

  /// The shared connections a relation names (`mutualPreview`).
  static const mutualPreview = 3;

  /// One page of a list here.
  static const pageSize = 20;
}

String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

int _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);

/// A member as every network list draws them (`NetworkPersonDto`): photo, name, headline, a link.
class ConnectionPerson {
  const ConnectionPerson({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.profileSlug,
    this.avatarUrl,
    this.headline,
    this.company,
    this.coverImage,
    this.nextRole = false,
    this.connectedAt,
  });

  final String id;

  /// The name URL, `/members/<slug>`; null for a member who has none yet.
  final String? profileSlug;
  final String firstName;
  final String lastName;
  final String? avatarUrl;
  final String? headline;
  final String? company;
  final String? coverImage;
  final bool nextRole;

  /// When the two connected (a member's connections list only).
  final DateTime? connectedAt;

  /// The website's `personName`, with the public page's fallback for a member with no name.
  String get fullName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? 'ICR member' : n;
  }

  /// The first name, for the questions the dialogs ask ("Invite Asha to Connect").
  String get first => firstName.trim().isEmpty ? fullName : firstName.trim();

  String get initials {
    final f = firstName.trim().isNotEmpty ? firstName.trim()[0] : '';
    final l = lastName.trim().isNotEmpty ? lastName.trim()[0] : '';
    final both = '$f$l'.toUpperCase();
    return both.isEmpty ? '?' : both;
  }

  /// The line under the name (`personLine`): the headline alone, or the company when they wrote none.
  String get line => headline ?? company ?? '';

  /// What `/members/<x>` opens them by: the slug, else the id.
  String get openKey => profileSlug ?? id;

  static ConnectionPerson? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final company = json['company'];
    return ConnectionPerson(
      id: json['id'] as String,
      profileSlug: _text(json['profileSlug']),
      firstName: _text(json['firstName']) ?? '',
      lastName: _text(json['lastName']) ?? '',
      avatarUrl: _text(json['avatarUrl']),
      headline: _text(json['headline']),
      company: company is Map ? _text(company['name']) : _text(company),
      coverImage: _text(json['coverImage']),
      nextRole: json['nextRole'] == true,
      connectedAt: DateTime.tryParse(json['connectedAt'] as String? ?? ''),
    );
  }
}

/// How the reader stands to another member (`ConnectionState`); it decides which button a profile shows.
enum LinkState { self, connected, invitedByMe, invitedMe, none }

LinkState linkStateFromApi(Object? raw) => switch (raw) {
  'SELF' => LinkState.self,
  'CONNECTED' => LinkState.connected,
  'INVITED_BY_ME' => LinkState.invitedByMe,
  'INVITED_ME' => LinkState.invitedMe,
  _ => LinkState.none,
};

/// Where the reader stands to one member (`ConnectionRelationDto`, `GET /network/relation/:userId`).
class MemberRelation {
  const MemberRelation({
    required this.state,
    this.degree,
    this.mutualCount = 0,
    this.mutuals = const [],
    this.invitationId,
    this.connections = 0,
  });

  final LinkState state;

  /// 1, 2 or 3; null out of network, signed out, or for the reader.
  final int? degree;

  /// Connections the two share.
  final int mutualCount;

  /// The first few of them, to name on the line.
  final List<ConnectionPerson> mutuals;

  /// The open invitation between the two, whichever way it went.
  final String? invitationId;

  /// How many connections this member has.
  final int connections;

  /// "1st", "2nd", "3rd" (`DegreeBadge.short`); null beyond the third.
  String? get degreeShort => switch (degree) {
    1 => '1st',
    2 => '2nd',
    3 => '3rd',
    _ => null,
  };

  /// What a screen reader says for the degree (`DegreeBadge.meaning`).
  String? get degreeMeaning => switch (degree) {
    1 => '1st-degree connection: you are connected',
    2 => '2nd-degree connection: you share a connection',
    3 => '3rd-degree connection: connected to someone your connections know',
    _ => null,
  };

  factory MemberRelation.fromJson(Map<String, dynamic> json) {
    final degree = json['degree'];
    return MemberRelation(
      state: linkStateFromApi(json['state']),
      degree: degree is num && degree >= 1 && degree <= 3 ? degree.toInt() : null,
      mutualCount: _int(json['mutualCount']),
      mutuals: [for (final m in (json['mutuals'] as List? ?? const [])) ?ConnectionPerson.fromJson(m)],
      invitationId: _text(json['invitationId']),
      connections: _int(json['connections']),
    );
  }

  MemberRelation copyWith({LinkState? state, String? invitationId, bool clearInvitation = false}) => MemberRelation(
    state: state ?? this.state,
    degree: degree,
    mutualCount: mutualCount,
    mutuals: mutuals,
    invitationId: clearInvitation ? null : (invitationId ?? this.invitationId),
    connections: connections,
  );
}

/// Received (waiting for the reader's answer) or sent (still open).
enum InvitationDirection {
  received('received'),
  sent('sent');

  const InvitationDirection(this.api);

  final String api;
}

/// One invitation (`ConnectionInvitationDto`).
class ConnectionInvitation {
  const ConnectionInvitation({
    required this.id,
    required this.direction,
    required this.person,
    this.note,
    this.sentAt,
    this.mutualCount = 0,
    this.accepted = false,
  });

  final String id;
  final InvitationDirection direction;

  /// The other person: the sender of a received one, the recipient of a sent one.
  final ConnectionPerson person;
  final String? note;
  final DateTime? sentAt;
  final int mutualCount;

  /// Accepted on this visit: the row stays, saying so, with Message as the next step. Kept here, never sent.
  final bool accepted;

  ConnectionInvitation asAccepted() => ConnectionInvitation(
    id: id,
    direction: direction,
    person: person,
    note: note,
    sentAt: sentAt,
    mutualCount: mutualCount,
    accepted: true,
  );

  static ConnectionInvitation? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final person = ConnectionPerson.fromJson(json['person']);
    if (person == null) return null;
    return ConnectionInvitation(
      id: json['id'] as String,
      direction: json['direction'] == 'sent' ? InvitationDirection.sent : InvitationDirection.received,
      person: person,
      note: _text(json['note']),
      sentAt: DateTime.tryParse(json['sentAt'] as String? ?? ''),
      mutualCount: _int(json['mutualCount']),
    );
  }
}

/// One page of a list (`{ data, meta: { total, page, limit, totalPages, hasNext, hasPrev } }`).
class PeoplePage<T> {
  const PeoplePage({required this.rows, this.total = 0, this.page = 1, this.hasNext = false});

  final List<T> rows;
  final int total;
  final int page;
  final bool hasNext;

  /// [row] answers null for a row it cannot read, which is left out.
  static PeoplePage<T> fromJson<T>(Object? json, T? Function(Object? row) row) {
    final map = json is Map ? json : const {};
    final meta = map['meta'] is Map ? map['meta'] as Map : const {};
    final rows = [for (final r in (map['data'] as List? ?? const [])) ?row(r)];
    final page = _int(meta['page']);
    final total = meta.containsKey('total') ? _int(meta['total']) : rows.length;
    final hasNext = meta['hasNext'] is bool
        ? meta['hasNext'] as bool
        : (_int(meta['totalPages']) > (page == 0 ? 1 : page));
    return PeoplePage(rows: rows, total: total, page: page == 0 ? 1 : page, hasNext: hasNext);
  }
}

/// What sending an invitation led to: it waits, or the other had already invited the reader and the two connect.
enum InviteOutcome { sent, connected }

class InviteResult {
  const InviteResult({required this.outcome, this.relation});

  final InviteOutcome outcome;
  final MemberRelation? relation;

  factory InviteResult.fromJson(Object? json) {
    final map = json is Map<String, dynamic> ? json : const <String, dynamic>{};
    final relation = map['relation'];
    return InviteResult(
      outcome: map['outcome'] == 'CONNECTED' ? InviteOutcome.connected : InviteOutcome.sent,
      relation: relation is Map<String, dynamic> ? MemberRelation.fromJson(relation) : null,
    );
  }
}

/// A row of a member's Followers or Following list (`FollowCardDto`).
class FollowListPerson {
  const FollowListPerson({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.profileSlug,
    this.avatarUrl,
    this.designation,
    this.companyName,
    this.viewerFollows = false,
    this.followedAt,
  });

  final String id;
  final String? profileSlug;
  final String firstName;
  final String lastName;
  final String? avatarUrl;
  final String? designation;
  final String? companyName;

  /// The reader follows this person.
  final bool viewerFollows;
  final DateTime? followedAt;

  String get fullName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? 'ICR member' : n;
  }

  String get initials {
    final f = firstName.trim().isNotEmpty ? firstName.trim()[0] : '';
    final l = lastName.trim().isNotEmpty ? lastName.trim()[0] : '';
    final both = '$f$l'.toUpperCase();
    return both.isEmpty ? '?' : both;
  }

  /// The line under the name: the designation, else the company's name.
  String? get line => designation ?? companyName;

  String get openKey => profileSlug ?? id;

  FollowListPerson withFollows(bool value) => FollowListPerson(
    id: id,
    firstName: firstName,
    lastName: lastName,
    profileSlug: profileSlug,
    avatarUrl: avatarUrl,
    designation: designation,
    companyName: companyName,
    viewerFollows: value,
    followedAt: followedAt,
  );

  static FollowListPerson? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final company = json['company'];
    return FollowListPerson(
      id: json['id'] as String,
      profileSlug: _text(json['profileSlug']),
      firstName: _text(json['firstName']) ?? '',
      lastName: _text(json['lastName']) ?? '',
      avatarUrl: _text(json['avatarUrl']),
      designation: _text(json['designation']),
      companyName: company is Map ? _text(company['name']) : _text(company),
      viewerFollows: json['viewerFollows'] == true,
      followedAt: DateTime.tryParse(json['followedAt'] as String? ?? ''),
    );
  }
}

/// `{ followers, following, viewerFollows }`, what a follow or unfollow answers about the person followed.
FollowState followStateFromJson(Object? json) => FollowState.fromJson(json);

// --- My Network (NETWORK.md, 15 Dec 2026) --------------------------------------------------------------------------
//
// The landing's figures and suggestions, people search, and the reader's own lists, as the website's `/network` reads
// them (`packages/shared/src/network.ts`; research/api_contract.md §2). Every field an older API may leave out is
// optional here, and a row that cannot be read is left out of its list.

/// `NETWORK_LIMITS` as My Network pages its lists.
abstract final class MnLimits {
  /// One page of suggestions or of a section's cohort (`suggestionsMax`; the API refuses more).
  static const suggestionPage = 24;

  /// The last page the API serves of suggestions and of a cohort (`suggestionPages`).
  static const suggestionPages = 50;

  /// The people of the first page a cohort needs to become a section (`SECTION_ROW`).
  static const minSection = 4;

  /// The sections before "Suggestions for you" (`MAX_SECTIONS`).
  static const maxSections = 3;

  /// One page of people search, as the website pages it (the API clamps to 20).
  static const searchPage = 10;

  /// People search asks nothing under this many characters (`searchMinLength`).
  static const searchMin = 2;

  /// The longest search the API reads (`searchMaxLength`).
  static const searchMax = 80;

  /// One page of connections, following, followers or invitations.
  static const listPage = 20;

  /// The received invitations the landing shows before "Show all".
  static const invitationsPreview = 3;
}

int? _intOrNull(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);

/// What `GET /network/summary` counts (`NetworkSummaryDto`): the landing's rows, Manage my network and the badge.
class MnNetworkSummary {
  const MnNetworkSummary({
    this.connections = 0,
    this.invitationsReceived = 0,
    this.invitationsSent = 0,
    this.following = 0,
    this.followers = 0,
    this.invitationsLeft = 0,
    this.groups,
    this.chapters,
    this.councils,
    this.events,
  });

  /// Connections whose profiles are active and public: what the Connections list shows.
  final int connections;

  /// Invitations waiting for the reader's answer: the tab's badge.
  final int invitationsReceived;

  /// The reader's open invitations (waiting or ignored; the sender is never told which).
  final int invitationsSent;

  /// LinkedIn's Following figure: the people followed outside the reader's connections.
  final int following;

  /// Everyone following the reader, connections included.
  final int followers;

  /// Invitations the reader may still send this week (100 a rolling week). The website draws it nowhere.
  final int invitationsLeft;

  /// ACTIVE memberships of member groups, chapter and council memberships, and upcoming events the reader is going
  /// to. Null on an API from before they were sent: leave that row out.
  final int? groups;
  final int? chapters;
  final int? councils;
  final int? events;

  factory MnNetworkSummary.fromJson(Object? json) {
    final map = json is Map ? json : const {};
    int count(String key) => math.max(0, _intOrNull(map[key]) ?? 0);
    int? optional(String key) {
      final n = _intOrNull(map[key]);
      return n == null ? null : math.max(0, n);
    }

    return MnNetworkSummary(
      connections: count('connections'),
      invitationsReceived: count('invitationsReceived'),
      invitationsSent: count('invitationsSent'),
      following: count('following'),
      followers: count('followers'),
      invitationsLeft: count('invitationsLeft'),
      groups: optional('groups'),
      chapters: optional('chapters'),
      councils: optional('councils'),
      events: optional('events'),
    );
  }

  /// The figures after a change the app made itself, none below zero.
  MnNetworkSummary copyWith({
    int? connections,
    int? invitationsReceived,
    int? invitationsSent,
    int? following,
    int? followers,
    int? invitationsLeft,
  }) => MnNetworkSummary(
    connections: math.max(0, connections ?? this.connections),
    invitationsReceived: math.max(0, invitationsReceived ?? this.invitationsReceived),
    invitationsSent: math.max(0, invitationsSent ?? this.invitationsSent),
    following: math.max(0, following ?? this.following),
    followers: math.max(0, followers ?? this.followers),
    invitationsLeft: math.max(0, invitationsLeft ?? this.invitationsLeft),
    groups: groups,
    chapters: chapters,
    councils: councils,
    events: events,
  );
}

/// Why a member is suggested (`SuggestionSignal`), strongest tie first as the API breaks ties.
enum MnSignal {
  mutual('MUTUAL'),
  company('COMPANY'),
  school('SCHOOL'),
  group('GROUP'),
  followsYou('FOLLOWS_YOU'),
  youFollow('YOU_FOLLOW'),
  active('ACTIVE'),
  member('MEMBER');

  const MnSignal(this.api);

  final String api;

  /// An unknown signal (a newer API) reads as [member]: on ICR, with no line to draw.
  static MnSignal fromApi(Object? raw) => values.firstWhere((s) => s.api == raw, orElse: () => MnSignal.member);

  /// A company, a school, or a chapter or council (`GROUP` never means a member group from Groups).
  bool get isPlace => this == company || this == school || this == group;

  /// The signals a section can stand for (`SUGGESTION_COHORT_SIGNALS`).
  bool get isCohort => this == mutual || isPlace;
}

/// What a section of People you may know stands for, and asks `GET /network/suggestions/cohort` for: a named
/// company, school or chapter/council, or the people met through shared connections (MUTUAL, no name). A company
/// and a chapter of one name are two cohorts; a name is matched whatever its capitals.
class MnSuggestionCohort {
  const MnSuggestionCohort.mutual() : signal = MnSignal.mutual, name = null;

  /// [signal] is [MnSignal.company], [MnSignal.school] or [MnSignal.group]; [name] as the API wrote it, trimmed.
  const MnSuggestionCohort.place(this.signal, String this.name)
    : assert(signal == MnSignal.company || signal == MnSignal.school || signal == MnSignal.group);

  final MnSignal signal;

  /// The place; null for the MUTUAL cohort.
  final String? name;

  /// The website's key (`suggestionGroups.ts`): `mutual`, or `place:<SIGNAL>:<name in lower case>`.
  String get key => name == null ? 'mutual' : 'place:${signal.api}:${name!.toLowerCase()}';

  @override
  bool operator ==(Object other) => other is MnSuggestionCohort && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => 'MnSuggestionCohort($key)';
}

/// The strongest reason a member is suggested (`SuggestionReasonDto`): a fact, never a sentence.
class MnSuggestionReason {
  const MnSuggestionReason({required this.signal, this.count, this.name, this.imageUrl});

  static const none = MnSuggestionReason(signal: MnSignal.member);

  final MnSignal signal;

  /// Shared connections (MUTUAL only).
  final int? count;

  /// The company, school or chapter/council (COMPANY, SCHOOL, GROUP), trimmed; null when the API named none.
  final String? name;

  /// The place's picture (`/uploads/…`): a company's logo, a chapter's logo or cover, a council's cover.
  final String? imageUrl;

  /// The section this reason puts the member in (`cohortOf`): a named place, or shared connections; null otherwise.
  MnSuggestionCohort? get cohort {
    if (signal.isPlace && name != null) return MnSuggestionCohort.place(signal, name!);
    return signal == MnSignal.mutual ? const MnSuggestionCohort.mutual() : null;
  }

  /// The reason in words (`community.SuggestionReason`); null for MEMBER, who is simply on ICR, and for a MUTUAL
  /// reason with no count.
  String? get line => switch (signal) {
    MnSignal.mutual => (count ?? 0) > 0 ? '${count!} ${count == 1 ? 'mutual connection' : 'mutual connections'}' : null,
    MnSignal.company => name != null ? 'Also at $name' : 'From a company you know',
    MnSignal.school => name != null ? 'Also studied at $name' : 'Studied where you did',
    MnSignal.group => name != null ? 'Also in $name' : 'In a group you belong to',
    MnSignal.followsYou => 'Follows you',
    MnSignal.youFollow => 'You follow them',
    MnSignal.active => 'Active in the Community',
    MnSignal.member => null,
  };

  static MnSuggestionReason fromJson(Object? json) {
    if (json is! Map) return none;
    final count = _intOrNull(json['count']);
    return MnSuggestionReason(
      signal: MnSignal.fromApi(json['signal']),
      count: count != null && count > 0 ? count : null,
      name: _text(json['name']),
      imageUrl: _text(json['imageUrl']),
    );
  }
}

/// How a suggestion card says why (`SuggestionWhy`): a shared connection's face, a place's mark, a worded reason, or
/// nothing for someone simply on ICR.
enum MnWhyKind { mutual, place, reason, none }

/// The line at the foot of a suggestion card, worked out as the website's tile works it out.
class MnSuggestionWhy {
  const MnSuggestionWhy({required this.kind, this.text, this.face, this.imageUrl, this.signal = MnSignal.member});

  final MnWhyKind kind;

  /// The caption; null for [MnWhyKind.none].
  final String? text;

  /// [MnWhyKind.mutual]: the first shared connection, whose face goes beside the caption.
  final ConnectionPerson? face;

  /// [MnWhyKind.place]: the place's picture, when the API sent one; else the place kind's glyph stands in.
  final String? imageUrl;

  /// The signal behind it, for the place's or the reason's glyph.
  final MnSignal signal;
}

/// One member in People you may know (`ConnectionSuggestionDto`).
class MnSuggestion {
  const MnSuggestion({
    required this.person,
    this.reason = MnSuggestionReason.none,
    this.score = 0,
    this.mutualCount = 0,
    this.mutuals = const [],
  });

  final ConnectionPerson person;
  final MnSuggestionReason reason;

  /// Strength, 0-100 (1 is the floor).
  final int score;

  /// Connections the reader shares with them.
  final int mutualCount;

  /// At most one: the shared connection a card names and pictures.
  final List<ConnectionPerson> mutuals;

  String get id => person.id;

  /// The line under the name (`suggestionLine`): the headline, else the company unless the reason already names it,
  /// else nothing.
  String? get line {
    final headline = person.headline;
    if (headline != null) return headline;
    final company = person.company;
    if (company == null) return null;
    final shared = reason.name?.toLowerCase();
    return company.toLowerCase() == shared ? null : company;
  }

  /// The card's reason line (`SuggestionWhy`): the first shared connection ("Asha Rao is a mutual connection",
  /// "Asha Rao and 2 other mutual connections"), else a named place bare, else the worded reason, else nothing.
  MnSuggestionWhy get why {
    final first = mutuals.isNotEmpty ? mutuals.first : null;
    if (first != null) {
      final others = mutualCount - 1;
      return MnSuggestionWhy(
        kind: MnWhyKind.mutual,
        text: others > 0
            ? '${first.fullName} and $others ${others == 1 ? 'other mutual connection' : 'other mutual connections'}'
            : '${first.fullName} is a mutual connection',
        face: first,
        signal: reason.signal,
      );
    }
    if (reason.signal.isPlace && reason.name != null) {
      return MnSuggestionWhy(
        kind: MnWhyKind.place,
        text: reason.name,
        imageUrl: reason.imageUrl,
        signal: reason.signal,
      );
    }
    final text = reason.line;
    if (text == null) return const MnSuggestionWhy(kind: MnWhyKind.none);
    return MnSuggestionWhy(kind: MnWhyKind.reason, text: text, signal: reason.signal);
  }

  /// The reason as words alone, for a row that draws no face or mark beside it (the Invitation manager's suggestion
  /// rows, whose third line LinkedIn words: n19): a named place as `community.SuggestionReason` words it ("Also at
  /// Facility Partners Ltd", "Also studied at …", "Also in …"), since the bare name a card sets beside the place's
  /// logo would read as the person's own company; anything else as the card says it ([why]).
  String? get whyWords => why.kind == MnWhyKind.place ? reason.line : why.text;

  static MnSuggestion? fromJson(Object? json) {
    final person = ConnectionPerson.fromJson(json);
    if (person == null || json is! Map) return null;
    return MnSuggestion(
      person: person,
      reason: MnSuggestionReason.fromJson(json['reason']),
      score: math.max(0, _intOrNull(json['score']) ?? 0),
      mutualCount: math.max(0, _intOrNull(json['mutualCount']) ?? 0),
      mutuals: [for (final m in (json['mutuals'] as List? ?? const [])) ?ConnectionPerson.fromJson(m)],
    );
  }
}

/// One page of suggestions or of a cohort: a bare array, strongest first. A page shorter than the page size ends
/// the list, as does the API's last page.
class MnSuggestionPage {
  const MnSuggestionPage({required this.people, this.page = 1, int? sent, this.limit = MnLimits.suggestionPage})
    : _sent = sent;

  static const empty = MnSuggestionPage(people: [], sent: 0);

  final List<MnSuggestion> people;
  final int page;
  final int? _sent;

  /// The rows the API sent, read or not: a row that could not be read still counts towards a full page.
  int get sent => _sent ?? people.length;
  final int limit;

  /// Nothing follows this page.
  bool get isLast => sent < limit || page >= MnLimits.suggestionPages;

  /// [json] is the API's answer; anything but an array reads as an empty last page.
  static MnSuggestionPage fromJson(Object? json, {int page = 1, int limit = MnLimits.suggestionPage}) {
    final rows = json is List ? json : const [];
    return MnSuggestionPage(
      people: [for (final r in rows) ?MnSuggestion.fromJson(r)],
      page: page,
      sent: rows.length,
      limit: limit,
    );
  }
}

/// One person found by Search people (`PeopleSearchResultDto`): the person and where the reader stands to them.
/// The relation's `connections` is always 0 here (the API does not count it): draw no count.
class MnPersonResult {
  const MnPersonResult({required this.person, required this.relation});

  final ConnectionPerson person;

  /// State (never SELF), degree, shared connections (at most one pictured) and the open invitation's id.
  final MemberRelation relation;

  String get id => person.id;

  MnPersonResult withRelation(MemberRelation next) => MnPersonResult(person: person, relation: next);

  static MnPersonResult? fromJson(Object? json) {
    final person = ConnectionPerson.fromJson(json);
    if (person == null || json is! Map) return null;
    return MnPersonResult(person: person, relation: MemberRelation.fromJson(Map<String, dynamic>.from(json)));
  }
}

/// The orders of the reader's Connections (`CONNECTION_SORTS`), with the website's words.
enum MnConnectionSort {
  recent('recent', 'Recently added'),
  name('name', 'First name'),
  lastName('lastName', 'Last name');

  const MnConnectionSort(this.api, this.label);

  final String api;
  final String label;
}

/// A row of the reader's Connections: `ConnectionPerson` with `connectedAt` set.
typedef MnConnection = ConnectionPerson;

/// A page of a My Network list: P08's envelope.
typedef MnPeoplePage<T> = PeoplePage<T>;
