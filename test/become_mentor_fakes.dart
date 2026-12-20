/// A stateful fake of everything the become-a-mentor flow reads and writes, in the shapes the real API answers with
/// (each shape was checked against a live call as Kiran): a write changes what the next read says, so a test proves
/// the effect, and `api.requests` records what was sent.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/features/account/account_repository.dart';
import 'package:icr_mobile/features/account/widgets/photo_picker.dart' show PhotoPicker;
import 'package:icr_mobile/features/become_mentor/become_mentor_controller.dart' show FixTarget;
import 'package:icr_mobile/features/become_mentor/become_mentor_person_forms.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_repository.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_rules.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_screen.dart';
import 'package:provider/provider.dart';

import 'helpers/account_harness.dart' show MemoryTokenStore, NoSocial;
import 'mentoring_fakes.dart';

class MentorWorld {
  MentorWorld({
    this.withProfile = false,
    this.status = 'DRAFT',
    this.avatar = '/uploads/kiran.jpg',
    this.designation,
    this.years,
    this.languages = const [],
    this.requiredCourses = const [],
    this.role = 'PROFESSIONAL',
    this.location,
    List<Map<String, Object?>>? experience,
  }) {
    this.experience = experience ?? [];
    if (withProfile) profile = _newProfile();
  }

  final bool withProfile;

  /// The signed-in person's role, as `GET /auth/me` says it.
  final String role;
  String status;
  String? avatar;
  String? designation;
  int? years;
  List<String> languages;
  List<Map<String, Object?>> requiredCourses;
  late List<Map<String, Object?>> experience;

  /// The person's profile beyond the mentor card (`/profile` reads the same): the résumé's place, the cover, the
  /// contact details, schools, career breaks and links.
  String? location;
  String? cover;
  String email = 'kiran@design.icr.test';
  String? workEmail;
  bool workEmailVerified = false;
  String? phone;
  bool phoneVerified = false;
  String? altPhone;
  int? birthMonth;
  int? birthDay;
  List<Map<String, Object?>> education = [];
  List<Map<String, Object?>> breaks = [];
  Map<String, Object?> links = {};
  List<Map<String, Object?>> credentials = [];
  List<Map<String, Object?>> documents = [];
  Map<String, Object?>? profile;
  bool conductAccepted = false;
  String? conductVersion;
  String? reviewNote;
  bool renewalDue = false;

  /// ICR is holding this person's submission (a safeguarding concern about them is open): it answers PENDING.
  bool heldByIcr = false;
  String? withdrawRefusal;
  int _n = 0;

  /// What the next call to a route answers instead, once (a refusal).
  final Map<String, (int, String)> refusals = {};

  Map<String, Object?> _newProfile() => {
    'id': 'mp-kiran',
    'user': {'id': 'u-kiran', 'firstName': 'Kiran', 'lastName': 'Shah', 'avatarUrl': avatar},
    'headline': designation ?? '',
    'yearsExperience': years,
    'competencies': <String>[],
    'expertiseKeys': <String>[],
    'certifications': <String>[],
    'languages': languages,
    'targetRoles': <String>[],
    'targetAudiences': <String>[],
    'preferredModes': ['VIDEO'],
    'cadence': null,
    'openSlots': 2,
    'capacity': 2,
    'status': status,
    'bioHtml': null,
    'topics': <String>[],
    'availabilityNote': null,
    'availabilityBlocks': <Object?>[],
    'timezone': 'Asia/Kolkata',
    'reviewNote': reviewNote,
    'discoverable': true,
    'meetingLink': null,
  };

  List<String> _list(Object? v) => (v as List? ?? const []).map((e) => e.toString()).toList();

  MentorPersonFacts get personFacts => MentorPersonFacts(
    avatarUrl: avatar,
    designation: designation,
    yearsExperience: years,
    languages: languages,
    experienceCount: experience.length,
  );

  MentorProfileFacts get profileFacts => MentorProfileFacts(
    bioHtml: profile?['bioHtml'] as String?,
    competencies: _list(profile?['competencies']),
    expertiseKeys: _list(profile?['expertiseKeys']),
    topics: _list(profile?['topics']),
    targetRoles: _list(profile?['targetRoles']),
    targetAudiences: _list(profile?['targetAudiences']),
    availabilityNote: profile?['availabilityNote'] as String?,
  );

  bool get trainingComplete => requiredCourses.every((c) => c['completed'] == true);

  Map<String, Object?> get training => {
    'required': requiredCourses,
    'completedCount': requiredCourses.where((c) => c['completed'] == true).length,
    'requiredCount': requiredCourses.length,
    'allComplete': trainingComplete,
    'completedAt': null,
  };

  List<String> get problems => [
    for (final p in mentorPersonProblems(personFacts, forSubmit: true)) p.message,
    for (final p in mentorProfileProblems(profileFacts, forSubmit: true)) p.message,
  ];

  Map<String, Object?> get readiness {
    final blockers = [
      if (profile == null) 'Create your mentor profile.',
      if (profile != null) ...problems,
      if (!conductAccepted) 'Agree to the mentor code of conduct.',
    ];
    return {
      'profileComplete': profile != null && problems.isEmpty,
      'conductAccepted': conductAccepted,
      'conductVersion': conductVersion,
      'trainingComplete': trainingComplete,
      'training': training,
      'documentsUploaded': documents.length,
      'documentsVerified': documents.where((d) => d['status'] == 'VERIFIED').length,
      'canSubmit': blockers.isEmpty,
      'blockers': blockers,
      'approvalExpiresAt': renewalDue ? iso(DateTime(2026, 11, 10)) : null,
      'renewalDue': renewalDue,
    };
  }

  static const conduct = {
    'version': '2026.1',
    'clauses': [
      {'key': 'volunteer', 'title': 'I am volunteering', 'body': 'I offer my time freely.'},
      {'key': 'no-solicitation', 'title': 'I will not sell or recruit', 'body': 'I will not use mentoring to sell.'},
      {
        'key': 'confidentiality',
        'title': 'I will keep it confidential',
        'body': 'What my mentee tells me stays between us.',
      },
    ],
  };

  /// `GET /users/me/profile` (and what `PATCH /users/me` answers with): the account row and its résumé.
  Map<String, Object?> get me => {
    'user': {
      'id': 'u-kiran',
      'email': email,
      'firstName': 'Kiran',
      'lastName': 'Shah',
      'role': role,
      'profileSlug': 'kiran-shah',
      'designation': designation,
      'yearsExperience': years,
      'languages': languages,
      'workEmail': workEmail,
      'workEmailVerified': workEmailVerified,
      'phone': phone,
      'phoneVerified': phoneVerified,
      'altPhone': altPhone,
      'birthMonth': birthMonth,
      'birthDay': birthDay,
      'avatarUrl': avatar,
      'coverImage': cover,
    },
    'resume': {'jobTitle': designation, 'summary': null, 'skills': <String>[], 'location': location},
    'completeness': {'score': 60},
  };

  Reply _once(String key, Reply ok) => (o) {
    final r = refusals.remove(key);
    return r ?? ok(o);
  };

  Map<String, Reply> routes() => {
    'GET /mentorship/mentors/me': (_) => profile ?? '',
    'PUT /mentorship/mentors/me': _once('PUT me', (o) {
      final b = o.data as Map<String, dynamic>;
      profile ??= _newProfile();
      for (final e in b.entries) {
        profile![e.key] = e.value;
      }
      return profile!;
    }),
    'GET /auth/me': (_) => {
      'id': 'u-kiran',
      'email': 'kiran@design.icr.test',
      'firstName': 'Kiran',
      'lastName': 'Shah',
      'role': role,
      'avatarUrl': avatar,
      'emailVerified': true,
      'mentorStatus': profile?['status'],
      'mentorsSomeone': false,
    },
    // `submitMine`: the person's and the profile's problems, then the declaration's version, then the training.
    'POST /mentorship/mentors/me/submit': _once('submit', (o) {
      if (profile == null) return refuse('Create your mentor profile before submitting it.', status: 404);
      final all = problems;
      if (all.isNotEmpty) return refuse(all.join(' '));
      final sent = o.data is Map ? (o.data as Map)['conductVersion'] as String? : null;
      if (sent != null && sent != '2026.1') {
        return refuse('That is not the current code of conduct (2026.1). Reload and read it again.');
      }
      if ((sent ?? conductVersion) != '2026.1') {
        return refuse('Read and accept the mentor code of conduct before submitting — mentoring carries ICR’s name.');
      }
      if (!trainingComplete) return refuse('Finish mentor training first.');
      // The declaration is stamped in the same write as the submission.
      if (sent != null) {
        conductAccepted = true;
        conductVersion = sent;
      }
      // Nobody reviews a profile (since 30 Nov 2026): submitting lists it. Two are held for ICR instead, one
      // submitted while a concern about the person is open and one ICR turned down before.
      status = heldByIcr || status == 'REJECTED' ? 'PENDING' : 'APPROVED';
      profile!['status'] = status;
      profile!['reviewNote'] = null;
      return profile!;
    }),
    'DELETE /mentorship/mentors/me': _once('withdraw', (_) {
      if (withdrawRefusal != null) return refuse(withdrawRefusal!);
      profile = null;
      return {'status': 'withdrawn'};
    }),
    'PATCH /mentorship/mentors/me/visibility': (o) {
      profile!['discoverable'] = (o.data as Map)['discoverable'];
      return profile!;
    },
    'PUT /mentorship/mentors/me/availability': _once('hours', (o) {
      final blocks = ((o.data as Map)['blocks'] as List).cast<Map>();
      for (final b in blocks) {
        if ((b['endMin'] as int) <= (b['startMin'] as int)) return refuse('Each window must end after it starts.');
      }
      profile!['availabilityBlocks'] = blocks;
      return profile!;
    }),
    'GET /mentorship/mentors/me/readiness': (_) => readiness,
    'GET /mentorship/code-of-conduct': (_) => conduct,
    'POST /mentorship/mentors/me/code-of-conduct': _once('conduct', (o) {
      final v = (o.data as Map)['version'];
      if (v != '2026.1') return refuse('That is not the current code of conduct (2026.1). Reload and read it again.');
      if (profile == null) return refuse('Create your mentor profile first.', status: 404);
      conductAccepted = true;
      conductVersion = '2026.1';
      return readiness;
    }),
    'GET /mentorship/mentors/me/documents': (_) =>
        profile == null ? refuse('Create your mentor profile first.', status: 404) : documents,
    'POST /mentorship/mentors/me/documents': (o) {
      final b = o.data as Map<String, dynamic>;
      documents = [
        {
          'id': 'doc-${++_n}',
          'kind': b['kind'],
          'label': b['label'],
          'fileUrl': b['fileUrl'],
          'fileName': b['fileName'],
          'fileSize': b['fileSize'],
          'status': 'PENDING',
          'reviewNote': null,
          'reviewedAt': null,
          'createdAt': iso(DateTime(2026, 10, 26)),
        },
        ...documents,
      ];
      return documents.first;
    },
    'POST /uploads': (o) => {
      'url': '/uploads/abc123.pdf',
      'name': 'upload.pdf',
      'size': 3,
      'mimeType': 'application/pdf',
    },
    'GET /users/me/profile': _once('GET profile', (_) => me),
    'PATCH /users/me': _once('PATCH me', (o) {
      final b = o.data as Map<String, dynamic>;
      String? text(String k) => (b[k] as String?)?.trim().isEmpty ?? true ? null : (b[k] as String).trim();
      if (b.containsKey('designation')) designation = text('designation');
      if (b.containsKey('yearsExperience')) years = b['yearsExperience'] as int?;
      if (b.containsKey('languages')) languages = (b['languages'] as List).cast<String>();
      if (b.containsKey('avatarUrl')) avatar = text('avatarUrl');
      if (b.containsKey('coverImage')) cover = text('coverImage');
      if (b.containsKey('workEmail')) workEmail = text('workEmail');
      if (b.containsKey('altPhone')) altPhone = text('altPhone');
      if (b.containsKey('birthMonth')) birthMonth = b['birthMonth'] as int?;
      if (b.containsKey('birthDay')) birthDay = b['birthDay'] as int?;
      return me;
    }),
    'PATCH /users/me/resume': (o) {
      final b = o.data as Map<String, dynamic>;
      if (b.containsKey('location')) location = b['location'] as String?;
      return me;
    },
    'GET /profile/education': _once('GET education', (_) => education),
    'PUT /profile/education': (o) {
      final rows = ((o.data as Map)['rows'] as List).cast<Map<String, dynamic>>();
      education = [
        for (final (i, r) in rows.indexed) {...r, 'id': 'ed-$i', 'sortOrder': i},
      ];
      return education;
    },
    'GET /profile/career-breaks': (_) => breaks,
    'PUT /profile/career-breaks': (o) {
      final rows = ((o.data as Map)['rows'] as List).cast<Map<String, dynamic>>();
      breaks = [
        for (final (i, r) in rows.indexed) {...r, 'id': 'cb-$i'},
      ];
      return breaks;
    },
    'GET /profile/links': (_) => links,
    'PATCH /profile/links': (o) {
      links = {...links, ...(o.data as Map).cast<String, Object?>()};
      return links;
    },
    'GET /profile/experience': (_) => experience,
    'PUT /profile/experience': _once('PUT experience', (o) {
      final rows = ((o.data as Map)['rows'] as List).cast<Map<String, dynamic>>();
      experience = [
        for (final (i, r) in rows.indexed) {...r, 'id': 'xp-$i', 'sortOrder': i, 'company': null},
      ];
      return experience;
    }),
    'GET /credentials/me': (_) => {
      'credentials': credentials,
      'counts': {'total': credentials.length},
    },
    'GET /job-titles': (_) => [
      {'id': 'jt1', 'name': 'Facility Manager', 'active': true},
      {'id': 'jt2', 'name': 'Facilities Head', 'active': true},
      {'id': 'jt3', 'name': 'Energy Manager', 'active': true},
    ],
    'DELETE /mentorship/mentors/me/documents/doc-1': (_) {
      documents = documents.where((d) => d['id'] != 'doc-1').toList();
      return {'status': 'removed'};
    },
    'DELETE /mentorship/mentors/me/documents/doc-2': (_) {
      documents = documents.where((d) => d['id'] != 'doc-2').toList();
      return {'status': 'removed'};
    },
  };

  FakeApi api({Map<String, Reply> extra = const {}}) => FakeApi({...routes(), ...extra});
}

/// A complete applicant: everything the rules want is there but the code of conduct.
MentorWorld completeWorld({String status = 'DRAFT'}) =>
    MentorWorld(
        withProfile: true,
        status: status,
        designation: 'Head of Facilities Strategy',
        years: 12,
        languages: ['English', 'Hindi'],
        location: 'Bengaluru, Karnataka',
        experience: [
          {
            'id': 'xp-0',
            'title': 'Head of Facilities',
            'organisation': 'Prestige Group',
            'company': null,
            'employmentType': null,
            'city': 'Bengaluru',
            'industryKeys': <String>[],
            'startYear': 2019,
            'startMonth': 4,
            'endYear': null,
            'endMonth': null,
            'isCurrent': true,
            'description': null,
            'sortOrder': 0,
          },
        ],
      )
      ..profile!.addAll({
        'bioHtml': '<p>${'I help facilities leads move from running a site to owning a portfolio. ' * 2}</p>',
        'competencies': ['Facility Management'],
        'targetAudiences': ['WORKING_PROFESSIONAL'],
      });

/// The session over [api] (a signed-in person whose `GET /auth/me` the world answers), as the app mounts it.
Future<AuthController> signedInOver(WidgetTester tester, FakeApi api) async {
  final tokens = MemoryTokenStore()
    ..access = 'a1'
    ..refresh = 'r1';
  final client = ApiClient(tokens: tokens, baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  final auth = AuthController(api: client, tokens: tokens, social: NoSocial(), retryDelay: Duration.zero);
  await tester.runAsync(auth.restore);
  return auth;
}

/// Pumps the screen over the world's fake API.
Future<(FakeApi, LinkRecorder)> pumpBecomeMentor(
  WidgetTester tester,
  MentorWorld world, {
  Map<String, Reply> extra = const {},
  PhotoPicker? pickPhoto,
  FilePick? pickDocument,
  double height = 9000,
  FakeApi? api,
  FixTarget? fix,
  AuthController? auth,
  AccountRepository? accounts,
  DateTime? now,
}) async {
  phone(tester, height: height);
  final fake = api ?? world.api(extra: extra);
  final rec = LinkRecorder();
  final screen = BecomeMentorScreen(
    fix: fix,
    repository: BecomeMentorRepository(api: fake.client()),
    accountRepository: accounts,
    now: now ?? DateTime(2026, 12, 11),
    links: rec.links,
    pickPhoto: pickPhoto ?? () async => null,
    pickDocument: pickDocument ?? () async => null,
  );
  // With a session the screen reads the person's role and keeps the session's mentor status in step.
  await pumpApp(
    tester,
    auth == null ? screen : ChangeNotifierProvider<AuthController>.value(value: auth, child: screen),
  );
  return (fake, rec);
}
