import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/features/account/account_labels.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/api_account_repository.dart';

import 'helpers/account_harness.dart';

/// The calls the profile's new cards make (`ApiAccountRepository` against a fake API): the résumé library, the
/// figures, the AI insights, Master Data, the file itself, and what `GET /users/me/profile` now carries.
void main() {
  late AccountHarness h;
  late ApiAccountRepository repo;

  void serve(Map<String, ApiHandler> routes) {
    h = AccountHarness(routes: routes);
    repo = ApiAccountRepository(api: h.client);
  }

  Map<String, dynamic> resumeRow(String id, {String? fileUrl, bool isDefault = false}) => {
    'id': id,
    'title': 'Résumé $id',
    'fileUrl': fileUrl,
    'isDefault': isDefault,
    'applicationCount': 1,
    'updatedAt': '2026-11-03T10:00:00.000Z',
  };

  group('the résumé library', () {
    test('GET /users/me/resumes reads every row, a missing key included', () async {
      serve({
        'GET /users/me/resumes': (_) => [
          resumeRow('r1', isDefault: true),
          resumeRow('r2', fileUrl: '/uploads/cv.pdf'),
          {'id': 'r3'},
        ],
      });
      final rows = await repo.libraryResumes();
      expect(rows.map((r) => r.id), ['r1', 'r2', 'r3']);
      expect(rows[0].isDefault, isTrue);
      expect(rows[0].hasFile, isFalse);
      expect(rows[1].hasFile, isTrue);
      expect(rows[1].applicationCount, 1);
      expect(rows[1].updatedAt, DateTime.utc(2026, 11, 3, 10).toLocal());
      expect(rows[2].title, 'Résumé');
      expect(rows[2].applicationCount, 0);
      expect(rows[2].updatedAt, isNull);
    });

    test('POST adds one; PATCH sends the title, and the file only when given', () async {
      serve({
        'POST /users/me/resumes': (c) => {
          ...resumeRow('new', fileUrl: c.json['fileUrl'] as String),
          'title': c.json['title'],
        },
        'PATCH /users/me/resumes/r2': (c) => {...resumeRow('r2', fileUrl: '/uploads/cv.pdf'), 'title': c.json['title']},
      });
      final added = await repo.addLibraryResume('Site Lead CV', '/uploads/site.pdf');
      expect(h.api.last('POST /users/me/resumes').json, {'title': 'Site Lead CV', 'fileUrl': '/uploads/site.pdf'});
      expect(added.title, 'Site Lead CV');
      expect(added.fileUrl, '/uploads/site.pdf');

      await repo.saveLibraryResume('r2', title: 'Renamed');
      expect(h.api.last('PATCH /users/me/resumes/r2').json, {'title': 'Renamed'});
      await repo.saveLibraryResume('r2', title: 'Replaced', fileUrl: '/uploads/new.pdf');
      expect(h.api.last('PATCH /users/me/resumes/r2').json, {'title': 'Replaced', 'fileUrl': '/uploads/new.pdf'});
    });

    test('Set as Default and Delete', () async {
      serve({
        'POST /users/me/resumes/r2/default': (_) => resumeRow('r2', fileUrl: '/uploads/cv.pdf', isDefault: true),
        'DELETE /users/me/resumes/r3': (_) => {'ok': true},
      });
      final made = await repo.makeDefaultResume('r2');
      expect(made.isDefault, isTrue);
      expect(h.api.count('POST /users/me/resumes/r2/default'), 1);
      await repo.deleteLibraryResume('r3');
      expect(h.api.count('DELETE /users/me/resumes/r3'), 1);
    });

    test('a refusal carries the API\'s sentence', () async {
      serve({
        'POST /users/me/resumes': (_) =>
            ApiReply.refusal(400, 'You can keep 5 resumes. Delete one you no longer use first.'),
        'DELETE /users/me/resumes/r1': (_) =>
            ApiReply.refusal(400, 'This is your default resume — make another one the default first.'),
      });
      await expectLater(
        repo.addLibraryResume('Sixth', '/uploads/six.pdf'),
        throwsA(
          isA<ApiError>().having(
            (e) => e.message,
            'message',
            'You can keep 5 resumes. Delete one you no longer use first.',
          ),
        ),
      );
      await expectLater(
        repo.deleteLibraryResume('r1'),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 400)),
      );
    });

    test('a résumé goes up with purpose=resume and its own content type', () async {
      serve({
        'POST /uploads': (_) => {'url': '/uploads/abc.docx', 'name': 'cv.docx'},
      });
      final up = await repo.upload(
        PickedPhoto(bytes: Uint8List(10), name: 'cv.docx'),
        purpose: 'resume',
      );
      expect(up.url, '/uploads/abc.docx');
      final call = h.api.last('POST /uploads');
      expect(call.query, {'purpose': 'resume'});
      final part = (call.body! as FormData).files.single.value;
      expect(part.contentType.toString(), 'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
    });

    test('the file itself is read with the session, and a refusal in bytes is read as a sentence', () async {
      final url = AppConfig.absoluteUrl('/uploads/cv.pdf', apiBase: 'http://api.test/api/v1')!;
      final denied = AppConfig.absoluteUrl('/uploads/theirs.pdf', apiBase: 'http://api.test/api/v1')!;
      serve({'GET $url': (_) => '%PDF-1.7', 'GET $denied': (_) => ApiReply.refusal(403, 'This file is not yours.')});
      final bytes = await repo.fileBytes('/uploads/cv.pdf');
      expect(utf8.decode(bytes), '"%PDF-1.7"');
      await expectLater(
        repo.fileBytes('/uploads/theirs.pdf'),
        throwsA(isA<ApiError>().having((e) => e.message, 'message', 'This file is not yours.')),
      );
    });
  });

  group('the figures, the insights and Master Data', () {
    test('GET /users/me/profile-performance', () async {
      serve({
        'GET /users/me/profile-performance': (_) => {
          'profileViewsTotal': 214,
          'profileViews30d': 37,
          'applicationsViewed': 4,
          'invites': 1,
          'searchAppearances30d': 112,
          'searchAppearancesTotal': 640,
        },
      });
      final s = await repo.profilePerformance();
      expect((s.profileViews30d, s.searchAppearances30d, s.profileViewsTotal), (37, 112, 214));
    });

    test('the plan: capabilities.aiInsights, false when missing', () async {
      for (final (caps, allowed) in [
        ({'aiInsights': true}, true),
        ({'aiInsights': false}, false),
        (<String, Object>{}, false),
      ]) {
        serve({
          'GET /applications/quota': (_) => {'used': 2, 'capabilities': caps},
        });
        expect(await repo.resumeInsightsAllowed(), allowed, reason: '$caps');
      }
    });

    test('GET /users/me/resume/insights: the score and tips; a 403 is the plan', () async {
      serve({
        'GET /users/me/resume/insights': (_) => {
          'resume': {'id': 'r1', 'title': 'CV'},
          'score': 80,
          'missing': ['summary'],
          'tips': ['Add a summary.'],
        },
      });
      final tips = await repo.resumeInsights();
      expect(tips.score, 80);
      expect(tips.tips, ['Add a summary.']);

      serve({
        'GET /users/me/resume/insights': (_) => ApiReply.refusal(403, 'Upgrade to Career Pro for AI resume insights.'),
      });
      await expectLater(repo.resumeInsights(), throwsA(isA<ApiError>().having((e) => e.statusCode, 'status', 403)));
    });

    test('GET /masters: active entries by key and name; the seed lists stand in for an empty one', () async {
      serve({
        'GET /masters': (_) => {
          'industries': [
            {'id': '1', 'kind': 'INDUSTRY', 'key': 'FM_SERVICES', 'name': 'FM services', 'active': true},
            {'id': '2', 'kind': 'INDUSTRY', 'key': 'OLD', 'name': 'Retired', 'active': false},
          ],
          'jobFunctions': <Object>[],
          'courseCategories': <Object>[],
        },
      });
      final m = await repo.masters();
      expect(m.industries, [('FM_SERVICES', 'FM services')]);
      expect(m.jobFunctions, jobFunctions);
      expect(PreferenceMasters.nameOf(m.industries, 'FM_SERVICES'), 'FM services');
      expect(PreferenceMasters.nameOf(m.industries, 'UNKNOWN'), 'UNKNOWN');
    });

    test('Master Data that cannot be read leaves the seed lists', () async {
      serve({});
      final m = await repo.masters();
      expect(m.industries, industries);
      expect(m.jobFunctions, jobFunctions);
    });
  });

  group('the profile', () {
    Map<String, dynamic> user([Map<String, dynamic> extra = const {}]) => {
      'id': 'me',
      'email': 'me@example.com',
      'firstName': 'Test',
      'lastName': 'Person',
      'role': 'PROFESSIONAL',
      ...extra,
    };

    test('today\'s keys alone: no preferences and no declaration', () {
      final p = MyProfile.fromJson({
        'user': user(),
        'resume': {'jobTitle': 'Lead', 'summary': null, 'skills': <String>[], 'location': null},
      });
      expect(p.preferences.isEmpty, isTrue);
      expect(p.preferences.visibility, 'RECRUITERS');
      expect(p.preferences.showExpectedSalary, isTrue);
      expect(p.declaration.isEmpty, isTrue);
      final none = MyProfile.fromJson({'user': user(), 'resume': null});
      expect(none.preferences.isEmpty, isTrue);
    });

    test('the preferences and the declaration it now carries', () {
      final p = MyProfile.fromJson({
        'user': user({
          'gender': 'WOMAN',
          'genderDeclaredAt': '2026-08-01T10:00:00.000Z',
          'diversityIdentities': ['WOMEN'],
          'diversityDeclaredAt': '2026-09-03T10:00:00.000Z',
        }),
        'resume': {
          'jobTitle': 'Lead',
          'nextRoleStatus': 'READY_NOW',
          'nextRoleVisibility': 'EVERYONE',
          'nextRoleSince': '2026-10-01T00:00:00.000Z',
          'desiredRoles': ['Facility Manager'],
          'desiredLocations': ['Pune'],
          'willingToRelocate': true,
          'desiredWorkModes': ['HYBRID'],
          'desiredEmploymentTypes': ['FULL_TIME'],
          'desiredIndustries': ['FM_SERVICES'],
          'desiredFunctions': ['FACILITIES_OPS'],
          'preferredShift': 'DAY',
          'noticePeriodDays': 30,
          'lastWorkingDay': null,
          'desiredSalaryMin': '1200000',
          'showExpectedSalary': false,
        },
      });
      final prefs = p.preferences;
      expect(prefs.status, 'READY_NOW');
      expect(prefs.ringShown, isTrue);
      expect(prefs.roles, ['Facility Manager']);
      expect(prefs.relocate, isTrue);
      expect(prefs.noticePeriodDays, 30);
      expect(prefs.expectedSalary, 1200000, reason: 'a decimal arrives as a string');
      expect(prefs.showExpectedSalary, isFalse);
      expect(prefs.toPatch(), {
        'nextRoleStatus': 'READY_NOW',
        'nextRoleVisibility': 'EVERYONE',
        'desiredRoles': ['Facility Manager'],
        'desiredLocations': ['Pune'],
        'willingToRelocate': true,
        'desiredWorkModes': ['HYBRID'],
        'desiredEmploymentTypes': ['FULL_TIME'],
        'desiredIndustries': ['FM_SERVICES'],
        'desiredFunctions': ['FACILITIES_OPS'],
        'preferredShift': 'DAY',
        'lastWorkingDay': null,
        'noticePeriodDays': 30,
        'desiredSalaryMin': 1200000,
        'showExpectedSalary': false,
      });
      final d = p.declaration;
      expect(d.gender, 'WOMAN');
      expect(d.genderLocked, isTrue);
      expect(d.groups, ['WOMEN']);
      expect(d.confirmedAt, DateTime.utc(2026, 9, 3, 10).toLocal());
    });

    test('copyWith keeps what it is not given and clears what it is given as null', () {
      final p = MyProfile.fromJson({
        'user': user({'designation': 'Lead', 'phone': '+919876543210'}),
        'resume': {'jobTitle': 'Lead', 'summary': 'Hello.'},
      });
      final q = p.copyWith(summary: null, preferences: const JobPreferences(status: 'READY_NOW'));
      expect(q.summary, isNull);
      expect(q.designation, 'Lead');
      expect(q.phone, '+919876543210');
      expect(q.jobTitle, 'Lead');
      expect(q.preferences.looking, isTrue);
      expect(q.declaration.isEmpty, isTrue);
      expect(p.copyWith().summary, 'Hello.');
    });

    test('PATCH /users/me/resume carries the preferences as the website sends them', () async {
      serve({
        'PATCH /users/me/resume': (c) => {
          'user': user(),
          'resume': {...c.json},
        },
      });
      const prefs = JobPreferences(status: 'READY_NOW', lastWorkingDay: '2026-12-01', expectedSalary: 900000);
      final back = await repo.updateResume(prefs.toPatch());
      final sent = h.api.last('PATCH /users/me/resume').json;
      expect(sent['lastWorkingDay'], '2026-12-01');
      expect(sent.containsKey('noticePeriodDays'), isFalse, reason: 'the API works the period out from the day');
      expect(sent['desiredSalaryMin'], 900000);
      expect(back.preferences.lastWorkingDay, '2026-12-01');
    });

    test('a résumé\'s kind of file', () {
      PickedPhoto f(String name) => PickedPhoto(bytes: Uint8List(1), name: name);
      expect(f('a.doc').contentType, 'application/msword');
      expect(f('a.DOCX').contentType, 'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
      expect(f('a.jpeg').contentType, 'image/jpeg');
      expect(f('a.webp').contentType, 'image/webp');
    });
  });
}
