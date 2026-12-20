/// A stateful fake of what My Mentoring's Settings tab reads and writes, in the shapes the real API answers with
/// (the Mentor Dashboard's and My Mentor Profile's fixtures): a write changes what the next read says, and the fake
/// API records every call and body. Aarav Khanna, a listed mentor, on the design's clock; only ICR's test personas.
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/hub/settings_controller.dart';
import 'package:icr_mobile/features/mentorship_my/hub/settings_tab.dart';

import 'mentoring_cast.dart';

/// One call of `onOpenTab`.
typedef OpenedTab = ({String tab, String? sub, String? section, String? focus});

/// A [FakeApi] whose answers to the routes in [holds] wait until the test completes that route's completer (a slow
/// read, to see what the tab draws before it answers).
class HoldingApi extends FakeApi {
  HoldingApi(super.routes, this.holds);

  final Map<String, Completer<void>> holds;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final hold = holds['${options.method} ${options.path}'];
    if (hold != null) await hold.future;
    return super.fetch(options, requestStream, cancelFuture);
  }
}

class SettingsWorld {
  SettingsWorld({this.status = 'APPROVED', this.hasProfile = true});

  String status;
  bool hasProfile;
  bool discoverable = true;
  List<String> modes = ['VIDEO', 'PHONE'];
  String? cadence = 'FORTNIGHTLY';
  String timezone = 'Asia/Kolkata';
  String? meetingLink = 'https://meet.google.com/aarav-mentoring';
  String? availabilityNote = 'Tuesday and Thursday evenings, Saturday mornings (IST).';
  List<String> expertiseKeys = ['FM_SOFT_SERVICES'];
  int? groupSeats = 12;
  int? groupMinutes = 60;
  bool? groupWaitlist = true;
  List<Map<String, Object?>> blocks = [
    {'weekday': 2, 'startMin': 1080, 'endMin': 1230},
    {'weekday': 4, 'startMin': 1080, 'endMin': 1230},
    {'weekday': 6, 'startMin': 600, 'endMin': 780},
  ];

  // The dashboard.
  int score = 73;
  List<String> missing = [
    'List your certifications',
    'Add your work history',
    'Add the languages you speak',
    'Add a profile photo',
    'Add your education',
  ];
  int pending = 0;
  int active = 2;

  // The readiness and the code of conduct.
  bool canSubmit = false;
  String? acceptedVersion = '1.2';
  String currentVersion = '1.2';
  bool renewalDue = false;
  DateTime? listedUntil = DateTime(2028, 3, 12, 10);

  /// A PAUSED profile that the two-year renewal paused (`pauseSource: RENEWAL`): accepting the code of conduct lists
  /// it again, as the API does (`acceptConduct`: status back to APPROVED).
  bool pausedByRenewal = false;

  bool profileDown = false;

  bool get isListed => status == 'APPROVED' && discoverable;

  Map<String, Object?> get profile => {
    'id': 'mp-aarav',
    'status': status,
    'bioHtml': '<p>Twelve years running integrated FM for campuses.</p>',
    'competencies': ['Facility Management'],
    'expertiseKeys': expertiseKeys,
    'preferredModes': modes,
    'cadence': cadence,
    'capacity': 2,
    'timezone': timezone,
    'availabilityNote': availabilityNote,
    'meetingLink': meetingLink,
    'discoverable': discoverable,
    'openSlots': 0,
    'availabilityBlocks': blocks,
    'defaultGroupSeats': groupSeats,
    'defaultGroupDurationMin': groupMinutes,
    'defaultGroupWaitlist': groupWaitlist,
  };

  Map<String, Object?> get dashboard => hasProfile
      ? {
          'hasProfile': true,
          'profile': {
            'id': 'mp-aarav',
            'headline': Cast.aarav.headline,
            'status': status,
            'discoverable': discoverable,
            'reviewNote': null,
            'rating': 4.8,
            'ratingCount': 6,
            'menteesHelped': 5,
          },
          'completeness': {'score': score, 'missing': missing},
          'capacity': {'total': 0, 'active': active, 'open': 0},
          'requests': {'pending': pending, 'answeredThisMonth': 2, 'acceptedThisMonth': 1, 'acceptRateThisMonth': 50},
          'mentees': {'active': active, 'completed': 3},
          'isListed': isListed,
          'recentActivity': <Object?>[],
        }
      : {
          'hasProfile': false,
          'profile': null,
          'completeness': null,
          'capacity': null,
          'requests': null,
          'mentees': null,
          'isListed': false,
          'recentActivity': <Object?>[],
        };

  Map<String, Reply> get routes => {
    'GET /mentorship/mentors/me/dashboard': (_) => dashboard,
    'GET /mentorship/mentors/me': (_) => profileDown
        ? refuse('The mentoring service is down.', status: 500)
        : (hasProfile ? profile : <String, Object?>{}),
    'GET /mentorship/mentors/me/readiness': (_) => {
      'profileComplete': true,
      'conductAccepted': acceptedVersion != null,
      'conductVersion': acceptedVersion,
      'trainingComplete': true,
      'training': {'required': <Object?>[], 'completedCount': 0, 'requiredCount': 0, 'allComplete': true},
      'canSubmit': canSubmit,
      'blockers': <String>[],
      'approvalExpiresAt': listedUntil == null ? null : iso(listedUntil!),
      'renewalDue': renewalDue,
    },
    'GET /mentorship/code-of-conduct': (_) => {
      'version': currentVersion,
      'clauses': [
        {'key': 'respect', 'title': 'Respect', 'body': 'Treat every mentee with respect.'},
      ],
    },
    'POST /mentorship/mentors/me/code-of-conduct': (o) {
      acceptedVersion = (o.data as Map<String, dynamic>)['version'] as String;
      renewalDue = false;
      // The API extends an approval that already existed by 24 months, and lifts only the pause the renewal imposed.
      if (status == 'APPROVED' || status == 'PAUSED') {
        listedUntil = DateTime(designNow.year + 2, designNow.month, designNow.day, designNow.hour, designNow.minute);
      }
      if (status == 'PAUSED' && pausedByRenewal) {
        status = 'APPROVED';
        pausedByRenewal = false;
      }
      return {'ok': true};
    },
    'PUT /mentorship/mentors/me': (o) {
      final b = o.data as Map<String, dynamic>;
      if (b.containsKey('preferredModes')) modes = (b['preferredModes'] as List).cast<String>();
      if (b.containsKey('cadence')) cadence = b['cadence'] as String?;
      if (b.containsKey('timezone')) timezone = b['timezone'] as String;
      if (b.containsKey('meetingLink')) {
        final v = b['meetingLink'] as String?;
        meetingLink = v == null || v.isEmpty ? null : v;
      }
      if (b.containsKey('availabilityNote')) {
        final v = b['availabilityNote'] as String?;
        availabilityNote = v == null || v.isEmpty ? null : v;
      }
      if (b.containsKey('expertiseKeys')) expertiseKeys = (b['expertiseKeys'] as List).cast<String>();
      if (b.containsKey('defaultGroupSeats')) groupSeats = b['defaultGroupSeats'] as int?;
      if (b.containsKey('defaultGroupDurationMin')) groupMinutes = b['defaultGroupDurationMin'] as int?;
      if (b.containsKey('defaultGroupWaitlist')) groupWaitlist = b['defaultGroupWaitlist'] as bool?;
      return profile;
    },
    'PUT /mentorship/mentors/me/availability': (o) {
      blocks = [
        for (final x in ((o.data as Map<String, dynamic>)['blocks'] as List)) {...(x as Map<String, dynamic>)},
      ];
      return profile;
    },
    'PATCH /mentorship/mentors/me/visibility': (o) {
      discoverable = (o.data as Map<String, dynamic>)['discoverable'] as bool;
      return profile;
    },
    'GET /categories/tree': (_) => [
      {
        'key': 'FACILITY_MANAGEMENT',
        'name': 'Facility Management',
        'active': true,
        'children': [
          {'key': 'FM_HARD_SERVICES', 'name': 'Hard Services', 'active': true, 'children': <Object?>[]},
          {'key': 'FM_SOFT_SERVICES', 'name': 'Soft Services', 'active': true, 'children': <Object?>[]},
        ],
      },
      {
        'key': 'SUSTAINABILITY',
        'name': 'Sustainability',
        'active': true,
        'children': [
          {'key': 'ENERGY_AUDITS', 'name': 'Energy Audits', 'active': true, 'children': <Object?>[]},
        ],
      },
    ],
  };

  FakeApi api({Map<String, Reply> extra = const {}}) => FakeApi({...routes, ...extra});
}

/// What a pumped tab did: the fake API, the links it opened and the tabs it asked the page for.
class SettingsRun {
  SettingsRun(this.api, this.links, this.tabs, this.changed);

  final FakeApi api;
  final LinkRecorder links;
  final List<OpenedTab> tabs;
  final List<String> changed;
}

/// Pumps the Settings tab over [world] in a phone of [height] dp (a long one by default, so every section is built).
/// A route named in [holds] answers only once the test completes its completer.
Future<SettingsRun> pumpSettings(
  WidgetTester tester,
  SettingsWorld world, {
  double height = 3200,
  String? focusSection,
  Map<String, Reply> extra = const {},
  Map<String, Completer<void>> holds = const {},
}) async {
  final host = await pumpSettingsHost(
    tester,
    world,
    height: height,
    focusSection: focusSection,
    extra: extra,
    holds: holds,
  );
  return host.run;
}

/// The Settings tab as the page holds it: one tab, kept while the page passes it a new section or a new request to
/// show one ([SettingsHost.focus], the header's Manage Availability pressed again).
class SettingsHost {
  SettingsHost(this.run, this._focus);

  final SettingsRun run;
  final void Function(String? section) _focus;

  /// The page asks the same tab for [section] again, with the next request number.
  void focus(String? section) => _focus(section);
}

/// Pumps the Settings tab over [world], as [pumpSettings] does, inside a host that can rebuild it with a new
/// `focusSection` and `focusRequest` while keeping its state.
Future<SettingsHost> pumpSettingsHost(
  WidgetTester tester,
  SettingsWorld world, {
  double height = 3200,
  String? focusSection,
  Map<String, Reply> extra = const {},
  Map<String, Completer<void>> holds = const {},
}) async {
  tester.view.physicalSize = Size(822, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final api = HoldingApi({...world.routes, ...extra}, holds);
  final repository = MentorSettingsRepository(api: api.client());
  final links = LinkRecorder();
  final tabs = <OpenedTab>[];
  final changed = <String>[];
  final key = UniqueKey();
  var section = focusSection;
  var request = 0;
  late StateSetter rebuild;
  await pumpApp(
    tester,
    Scaffold(
      backgroundColor: Colors.white,
      body: StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return MentorSettingsTab(
            key: key,
            focusSection: section,
            focusRequest: request,
            repository: repository,
            links: links.links,
            onChanged: () => changed.add('changed'),
            onOpenTab: (tab, {sub, section, focus}) => tabs.add((tab: tab, sub: sub, section: section, focus: focus)),
          );
        },
      ),
    ),
  );
  return SettingsHost(
    SettingsRun(api, links, tabs, changed),
    (s) => rebuild(() {
      section = s;
      request++;
    }),
  );
}
