import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show AccountButton, EditSheet;
import 'package:icr_mobile/features/partner_console/course_categories.dart';
import 'package:icr_mobile/features/partner_console/courses_screen.dart';
import 'package:icr_mobile/features/partner_console/partner_console_kit.dart';
import 'package:icr_mobile/features/partner_console/partner_console_models.dart';
import 'package:icr_mobile/features/partner_console/partner_console_repository.dart';
import 'package:icr_mobile/features/site/site_kit.dart' show SiteButton;

import 'helpers/fonts.dart';

/// The pickers, answering nothing: these tests never reach the phone's dialogs.
class _NoPickers extends ConsolePickers {
  const _NoPickers();

  @override
  Future<DateTime?> pickDay(
    BuildContext context, {
    required DateTime initial,
    required DateTime first,
    required DateTime last,
    String? help,
  }) async => null;

  @override
  Future<TimeOfDay?> pickTime(BuildContext context, {required TimeOfDay initial, String? help}) async => null;

  @override
  Future<UploadFile?> pickImage() async => null;

  @override
  Future<UploadFile?> pickPdf() async => null;
}

class _NoTokens extends TokenStore {
  @override
  Future<String?> accessToken() async => null;
  @override
  Future<String?> refreshToken() async => null;
  @override
  Future<void> save({required String accessToken, required String refreshToken}) async {}
  @override
  Future<void> clear() async {}
}

/// Answers `GET /masters` with [answer]: a body, a status code (an error), or null (no network).
class _Masters implements HttpClientAdapter {
  _Masters(this.answer);

  final Object? answer;
  final paths = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add('${options.method} ${options.path}');
    final a = answer;
    if (a == null) throw DioException.connectionError(requestOptions: options, reason: 'no network');
    final headers = {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    };
    if (a is int) return ResponseBody.fromString('{"message":"Internal server error"}', a, headers: headers);
    return ResponseBody.fromString(jsonEncode(a), 200, headers: headers);
  }

  @override
  void close({bool force = false}) {}
}

/// The demo, with Master Data's course categories answered by [answer]: a live list, the seed standing in, a call
/// still waiting, or an error.
class _CategoriesRepo extends DemoPartnerConsoleRepository {
  _CategoriesRepo(this.answer, {super.courses, super.batches, super.enrolments});

  final Future<CourseCategoryOptions> Function() answer;

  @override
  Future<CourseCategoryOptions> categories() => answer();
}

/// Master Data as staff changed it: Risk Management retired, Data Centres added at the end.
final _liveCategories = CourseCategoryOptions([
  for (final c in courseCategorySeed)
    if (c.key != 'RISK_MANAGEMENT') c,
  const CourseCategory(key: 'DATA_CENTRES', name: 'Data Centres'),
], live: true);

/// A taught draft filed on the website under the subject staff added.
const _dataCentresCourse = ConsoleCourse(
  id: 'c-dc',
  code: 'DCO',
  title: 'Data Centre Operations',
  status: 'DRAFT',
  providerId: 'inst-1',
  category: 'DATA_CENTRES',
);

/// The partner's course form (the website's `CourseDialog` for a taught course): the category from Master Data's
/// twenty course subjects with no sub-category, and the fields every taught course now has: Delivery Mode,
/// Instructor, What Learners Need Before Starting, Award a Certificate and Certificate Title.
void main() {
  setUpAll(loadAppFonts);

  DateTime now() => DateTime.utc(2026, 11, 12, 6);

  late DemoPartnerConsoleRepository repo;

  group('Category list (GET /masters)', () {
    Future<(CourseCategoryOptions, _Masters)> read(Object? answer) async {
      final adapter = _Masters(answer);
      final client = ApiClient(tokens: _NoTokens(), baseUrl: 'http://api.test/api/v1');
      client.dio.httpClientAdapter = adapter;
      final list = await ApiPartnerConsoleRepository(api: client).categories();
      return (list, adapter);
    }

    test("reads Master Data's course categories in the API's order, skipping an inactive or keyless row", () async {
      final (options, api) = await read({
        'industries': [
          {'key': 'FACILITY_MANAGEMENT', 'name': 'Facility Management', 'active': true},
        ],
        'courseCategories': [
          {
            'id': 'm1',
            'kind': 'COURSE_CATEGORY',
            'key': 'PROJECTS',
            'name': 'Projects',
            'active': true,
            'sortOrder': 0,
          },
          {'id': 'm2', 'kind': 'COURSE_CATEGORY', 'key': 'RETIRED', 'name': 'Retired', 'active': false},
          {'id': 'm3', 'kind': 'COURSE_CATEGORY', 'key': 'DATA_CENTRES', 'name': 'Data Centres', 'active': true},
          {'id': 'm4', 'kind': 'COURSE_CATEGORY', 'key': '', 'name': 'No key'},
          {'id': 'm5', 'kind': 'COURSE_CATEGORY', 'name': 'No key at all'},
          {'id': 'm6', 'kind': 'COURSE_CATEGORY', 'key': 'UNNAMED'},
        ],
      });
      expect(api.paths, ['GET /masters']);
      expect(options.live, isTrue, reason: "Master Data's own list");
      final list = options.items;
      expect([for (final c in list) c.key], ['PROJECTS', 'DATA_CENTRES', 'UNNAMED']);
      expect(
        [for (final c in list) c.name],
        ['Projects', 'Data Centres', 'UNNAMED'],
        reason: 'a nameless row reads as its key',
      );
    });

    test(
      'falls back to the twenty seeded subjects when the API sends none, an empty list, an error or nothing',
      () async {
        for (final answer in <Object?>[
          {'industries': const []},
          {'courseCategories': const []},
          500,
          null,
        ]) {
          final (options, _) = await read(answer);
          expect(options.items, same(courseCategorySeed), reason: 'answer: $answer');
          expect(options.live, isFalse, reason: 'the seed only stands in: $answer');
        }
        expect(courseCategorySeed, hasLength(20));
        expect(courseCategorySeed.first.name, 'Management & Leadership');
        expect(courseCategorySeed.last.name, 'Technology & Development');
        expect(courseCategorySeed.map((c) => c.key).toSet(), hasLength(20));
      },
    );

    test('the demo offers the seeded subjects; a key reads by its name and an unknown key as unset', () async {
      // The demo plays an API that answered with the twenty, so an old key still holds Save there.
      final demo = await DemoPartnerConsoleRepository().categories();
      expect(demo.items, same(courseCategorySeed));
      expect(demo.live, isTrue);
      expect(CourseCategoryOptions.standIn.items, same(courseCategorySeed));
      expect(CourseCategoryOptions.standIn.live, isFalse);
      expect(courseCategoryName('RISK_MANAGEMENT', courseCategorySeed), 'Risk Management');
      expect(courseCategoryName('INFORMATION_TECHNOLOGY', courseCategorySeed), 'Information And Technology (IT)');
      expect(courseCategoryName('SUSTAINABILITY', courseCategorySeed), isNull);
      expect(courseCategoryName(null, courseCategorySeed), isNull);
      expect(CourseCategory.fromJson(const {'key': 'PROJECTS', 'name': 'Projects', 'children': []}).name, 'Projects');
    });
  });

  group('The body', () {
    test('a new course sends delivery COHORT, a certificate by default, the typed instructor, mode, requirements and '
        'certificate title, and never a sub-category', () {
      final draft = CourseDraft()
        ..title = '  Fire Safety Essentials '
        ..summary = 'A day on alarms and drills.'
        ..category = 'RISK_MANAGEMENT'
        ..instructor = '  Meera Iyer '
        ..deliveryMode = 'HYBRID'
        ..prerequisites = ['Two years in facilities, or an equivalent role', '   ', '']
        ..certificateTitle = ' Fire Safety Practitioner ';
      final body = draft.toJson(create: true);
      expect(body, containsPair('delivery', 'COHORT'));
      expect(body, containsPair('certificateEnabled', true));
      expect(body, containsPair('instructor', 'Meera Iyer'));
      expect(body, containsPair('deliveryMode', 'HYBRID'));
      expect(body, containsPair('prerequisites', ['Two years in facilities, or an equivalent role']));
      expect(body, containsPair('certificateTitle', 'Fire Safety Practitioner'));
      expect(body, containsPair('category', 'RISK_MANAGEMENT'));
      expect(body, containsPair('title', 'Fire Safety Essentials'));
      expect(body, containsPair('status', 'DRAFT'));
      expect(body, containsPair('kind', 'DEVELOPMENT'));
      expect(body.containsKey('subcategory'), isFalse);

      final bare =
          (CourseDraft()
                ..title = 'Fire Safety Essentials'
                ..category = 'RISK_MANAGEMENT')
              .toJson(create: true);
      for (final key in ['instructor', 'deliveryMode', 'certificateTitle', 'subcategory']) {
        expect(bare.containsKey(key), isFalse, reason: '$key is left out when empty');
      }
      expect(bare, containsPair('prerequisites', <String>[]));
      expect(bare, containsPair('certificateEnabled', true));
    });

    test("an edit sends an untouched instructor and delivery mode exactly as the API sent them, so ICR's review never "
        'reads them as changed', () {
      final course = ConsoleCourse.fromJson(const {
        'id': 'c-9',
        'code': 'FMF',
        'title': 'Facility Management Fundamentals',
        'status': 'PUBLISHED',
        'kind': 'DEVELOPMENT',
        'delivery': 'COHORT',
        'summary': 'Operations and maintenance. ',
        'description': null,
        'category': 'FACILITY_MANAGEMENT',
        'subcategory': 'HOUSEKEEPING',
        'instructor': '',
        'deliveryMode': null,
        'prerequisites': ['Two years in facilities, or an equivalent role', 'A laptop'],
        'certificateEnabled': false,
        'certificateTitle': null,
        'learningOutcomes': ['Run a fire drill'],
        'audience': ['Facility teams'],
        'access': 'FREE',
        'level': 'FOUNDATION',
        'language': 'English',
      });
      expect(course.instructor, isNull);
      expect(course.prerequisites, ['Two years in facilities, or an equivalent role', 'A laptop']);
      expect(course.certificateEnabled, isFalse);
      expect(course.recorded, isFalse);

      final draft = CourseDraft.fromCourse(course)..description = 'A new overview.';
      final body = draft.toJson(create: false);
      expect(body.containsKey('instructor'), isTrue);
      expect(body['instructor'], '', reason: "'' stored, '' sent: not null");
      expect(body.containsKey('deliveryMode'), isTrue);
      expect(body['deliveryMode'], isNull);
      expect(body, containsPair('prerequisites', ['Two years in facilities, or an equivalent role', 'A laptop']));
      expect(body, containsPair('certificateEnabled', false));
      expect(body.containsKey('certificateTitle'), isTrue);
      expect(body['certificateTitle'], isNull);
      expect(body.containsKey('subcategory'), isFalse);
      expect(body.containsKey('delivery'), isFalse, reason: 'the delivery goes only when it changes');
      expect(body, containsPair('status', 'PUBLISHED'), reason: 'carried, as fromCourse does');
      expect(body, containsPair('level', 'FOUNDATION'));
      expect(body, containsPair('description', 'A new overview.'));
      expect(body, containsPair('summary', 'Operations and maintenance. '), reason: 'untouched: its spacing kept');
      expect(body, containsPair('title', 'Facility Management Fundamentals'));

      // Nothing touched: a stored null description goes back null, not '' (which the API counts as a change).
      final idle = CourseDraft.fromCourse(course).toJson(create: false);
      expect(idle.containsKey('description'), isTrue);
      expect(idle['description'], isNull);
      final retitled =
          (CourseDraft.fromCourse(course)
                ..title = ' FM Fundamentals '
                ..summary = '  ')
              .toJson(create: false);
      expect(retitled, containsPair('title', 'FM Fundamentals'));
      expect(retitled, containsPair('summary', ''), reason: 'the summary column takes no null');

      final taught = ConsoleCourse.fromJson(const {
        'id': 'c-10',
        'code': 'EAW',
        'title': 'Energy Audit Workshop',
        'status': 'DRAFT',
        'category': 'FACILITY_MANAGEMENT',
        'instructor': ' Meera Iyer ',
        'deliveryMode': 'VIRTUAL',
      });
      final untouched = CourseDraft.fromCourse(taught).toJson(create: false);
      expect(untouched['instructor'], ' Meera Iyer ', reason: 'sent back exactly as stored');
      expect(untouched['deliveryMode'], 'VIRTUAL');

      final emptied =
          (CourseDraft.fromCourse(taught)
                ..instructor = '  '
                ..deliveryMode = null)
              .toJson(create: false);
      expect(emptied.containsKey('instructor'), isTrue);
      expect(emptied['instructor'], isNull);
      expect(emptied.containsKey('deliveryMode'), isTrue);
      expect(emptied['deliveryMode'], isNull);

      final changed =
          (CourseDraft.fromCourse(taught)
                ..instructor = ' Arjun Shetty '
                ..deliveryMode = 'IN_PERSON'
                ..certificateEnabled = true
                ..certificateTitle = 'Energy Auditor')
              .toJson(create: false);
      expect(changed, containsPair('instructor', 'Arjun Shetty'));
      expect(changed, containsPair('deliveryMode', 'IN_PERSON'));
      expect(changed, containsPair('certificateEnabled', true));
      expect(changed, containsPair('certificateTitle', 'Energy Auditor'));
    });

    test('Save waits for a name and a category that is in the list on offer', () {
      CourseDraft draft(String title, String? category) => CourseDraft(title: title, category: category);
      expect(draft('Energy Audit Workshop', 'FACILITY_MANAGEMENT').completeWith(courseCategorySeed), isTrue);
      expect(draft('Energy Audit Workshop', 'SUSTAINABILITY').completeWith(courseCategorySeed), isFalse);
      expect(draft('Energy Audit Workshop', null).completeWith(courseCategorySeed), isFalse);
      expect(draft('  ', 'FACILITY_MANAGEMENT').completeWith(courseCategorySeed), isFalse);
      // While the seed only stands in for Master Data, a key it lacks may be one staff added: the website's rule (a
      // name and any category) holds, and the API rules on the key.
      expect(draft('Energy Audit Workshop', 'DATA_CENTRES').completeWith(courseCategorySeed, live: false), isTrue);
      expect(draft('Energy Audit Workshop', 'SUSTAINABILITY').completeWith(courseCategorySeed, live: false), isTrue);
      expect(draft('Energy Audit Workshop', null).completeWith(courseCategorySeed, live: false), isFalse);
      expect(draft('Energy Audit Workshop', '').completeWith(courseCategorySeed, live: false), isFalse);
      expect(draft('  ', 'DATA_CENTRES').completeWith(courseCategorySeed, live: false), isFalse);
    });

    test("the Delivery Mode list is the website's three, and keeps a course's own words", () {
      expect(courseModeOptions(null), ['VIRTUAL', 'IN_PERSON', 'HYBRID']);
      expect(courseModeOptions('HYBRID'), ['VIRTUAL', 'IN_PERSON', 'HYBRID']);
      expect(courseModeOptions('Virtual live training'), ['VIRTUAL', 'IN_PERSON', 'HYBRID', 'Virtual live training']);
      expect(courseModeOptions('ONLINE'), ['VIRTUAL', 'IN_PERSON', 'HYBRID', 'ONLINE']);
    });
  });

  group('The sheet', () {
    void usePhone(WidgetTester tester) {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    Future<void> pumpCourses(WidgetTester tester, {DemoPartnerConsoleRepository? repository}) async {
      usePhone(tester);
      repo = repository ?? DemoPartnerConsoleRepository();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: ManageCoursesScreen(onBack: () {}, repository: repo, pickers: const _NoPickers(), now: now),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tapKey(WidgetTester tester, Key key) async {
      final target = find.byKey(key);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> openSelect(WidgetTester tester, Key fieldKey) async {
      // The field's own tap target (a clear button inside it has one too).
      final field = find.descendant(of: find.byKey(fieldKey), matching: find.byType(InkWell)).first;
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pumpAndSettle();
    }

    Finder pickerRow(String label) => find.descendant(of: find.byType(ListTile), matching: find.text(label));

    Future<void> pickFrom(WidgetTester tester, Key fieldKey, String label) async {
      await openSelect(tester, fieldKey);
      await tester.tap(pickerRow(label));
      await tester.pumpAndSettle();
    }

    Future<void> type(WidgetTester tester, Key key, String text) async {
      final target = find.byKey(key);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.enterText(target, text);
      await tester.pumpAndSettle();
    }

    Finder inSheet(String text) => find.descendant(of: find.byType(EditSheet), matching: find.text(text));
    Finder fieldWithText(String text) => find.byWidgetPredicate((w) => w is EditableText && w.controller.text == text);
    VoidCallback? saveButton(WidgetTester tester) =>
        tester.widget<AccountButton>(find.byKey(const Key('sheet.save'))).onPressed;
    Switch certificateSwitch(WidgetTester tester) => tester.widget<Switch>(
      find.descendant(of: find.byKey(const Key('course.certificate')), matching: find.byType(Switch)),
    );

    testWidgets(
      "a new course is headed as the website's scheduled course, asks its fields in the website's order and awards a "
      'certificate by default',
      (tester) async {
        await pumpCourses(tester);
        await tapKey(tester, const ValueKey('courses-new'));

        expect(inSheet('New Scheduled Course'), findsOneWidget);
        expect(
          inSheet('What learners see on the course page. Its dates, duration and seats are set on each batch.'),
          findsOneWidget,
        );
        expect(inSheet('Saves as a draft. Add a batch next.'), findsOneWidget);

        const order = [
          'Course Name *',
          'Delivery Mode',
          'Instructor',
          'Short Description *',
          'Category *',
          'Cover Image',
          'Brochure',
          'Course Overview',
          'Key Takeaways',
          'Who Should Attend',
          'What Learners Need Before Starting',
          'Access',
          'Award a Certificate',
          'Certificate Title',
        ];
        var last = double.negativeInfinity;
        for (final label in order) {
          expect(inSheet(label), findsOneWidget, reason: label);
          final y = tester.getTopLeft(inSheet(label)).dy;
          expect(y, greaterThan(last), reason: '$label comes after the field before it');
          last = y;
        }

        // Gone: the sub-category, the old name of the short description, and the Delivery line (an edit's only).
        for (final gone in ['Sub-category', 'Summary', 'Summary *', 'Delivery', 'New Course']) {
          expect(inSheet(gone), findsNothing, reason: gone);
        }
        expect(find.byKey(const Key('course.delivery')), findsNothing);
        // The helpers the website dropped.
        for (final helper in [
          'Its code and URL are generated from this.',
          'One line, shown on the card. Required before a course can be submitted for review.',
          'What a candidate can do once they finish. Shown as a numbered list.',
          'Candidates filter the course catalogue by it.',
        ]) {
          expect(find.text(helper), findsNothing, reason: helper);
        }
        // The website's words for the new fields.
        expect(inSheet('Not stated'), findsOneWidget);
        expect(inSheet('How the course is taught. Each run says its own on the batch.'), findsOneWidget);
        expect(inSheet('Printed on the course page and on the completion certificate.'), findsOneWidget);
        expect(inSheet('Experience, tools or earlier courses. Leave empty if anyone can start.'), findsOneWidget);
        expect(
          inSheet(
            'Issued when a learner finishes every section, with a number anyone can check. Switching it on also '
            'issues one to everyone who has already finished this course.',
          ),
          findsOneWidget,
        );
        expect(inSheet("What the certificate calls the achievement. Blank: the course's own title."), findsOneWidget);
        expect(inSheet('Select a category'), findsOneWidget);

        // On by default; off hides the title, and on again brings back what was typed.
        expect(certificateSwitch(tester).value, isTrue);
        await type(tester, const Key('course.certificateTitle'), 'Fire Safety Practitioner');
        await tester.tap(
          find.descendant(of: find.byKey(const Key('course.certificate')), matching: find.byType(Switch)),
        );
        await tester.pumpAndSettle();
        expect(certificateSwitch(tester).value, isFalse);
        expect(find.byKey(const Key('course.certificateTitle')), findsNothing);
        // The words switch it as well.
        await tester.tap(
          find.descendant(of: find.byKey(const Key('course.certificate')), matching: find.text('Award a Certificate')),
        );
        await tester.pumpAndSettle();
        expect(certificateSwitch(tester).value, isTrue);
        expect(fieldWithText('Fire Safety Practitioner'), findsOneWidget);
      },
    );

    testWidgets(
      'the category picker lists the twenty course subjects; Save waits for a name and a category; the new fields '
      'are sent',
      (tester) async {
        await pumpCourses(tester);
        await tapKey(tester, const ValueKey('courses-new'));
        expect(saveButton(tester), isNull);

        await type(tester, const Key('course.title'), 'Risk Basics');
        expect(saveButton(tester), isNull, reason: 'a name alone is not enough');

        await openSelect(tester, const Key('course.category'));
        for (final c in courseCategorySeed) {
          expect(pickerRow(c.name), findsOneWidget, reason: c.name);
        }
        expect(pickerRow('Sustainability'), findsNothing);
        await tester.tap(pickerRow('Risk Management'));
        await tester.pumpAndSettle();
        expect(inSheet('Risk Management'), findsOneWidget);
        expect(saveButton(tester), isNotNull);

        await pickFrom(tester, const Key('course.deliveryMode'), 'In person');
        expect(inSheet('In person'), findsOneWidget);
        await type(tester, const Key('course.instructor'), 'Meera Iyer');
        await type(tester, const Key('course.summary'), 'Spotting and ranking the risks in a building.');
        await tapKey(tester, const ValueKey('list-What Learners Need Before Starting-add'));
        await type(tester, const ValueKey('list-What Learners Need Before Starting-0'), 'A year in facilities');
        await tapKey(tester, const ValueKey('list-What Learners Need Before Starting-add'));
        await tapKey(tester, const Key('sheet.save'));

        final body = repo.sent.single;
        expect(body['action'], 'createCourse');
        expect(body, containsPair('category', 'RISK_MANAGEMENT'));
        expect(body, containsPair('deliveryMode', 'IN_PERSON'));
        expect(body, containsPair('instructor', 'Meera Iyer'));
        expect(body, containsPair('summary', 'Spotting and ranking the risks in a building.'));
        expect(body, containsPair('prerequisites', ['A year in facilities']), reason: 'the blank row is dropped');
        expect(body, containsPair('delivery', 'COHORT'));
        expect(body, containsPair('certificateEnabled', true));
        expect(body.containsKey('certificateTitle'), isFalse);
        expect(body.containsKey('subcategory'), isFalse);
      },
    );

    testWidgets(
      'a course still on an old category opens with Category unset and Save waiting, until a subject is picked',
      (tester) async {
        await pumpCourses(tester);
        await tapKey(tester, const ValueKey('edit-course-2'));

        expect(inSheet('Edit Scheduled Course'), findsOneWidget);
        expect(
          find.descendant(of: find.byKey(const Key('course.category')), matching: find.text('Select a category')),
          findsOneWidget,
        );
        expect(find.textContaining('SUSTAINABILITY'), findsNothing);
        expect(saveButton(tester), isNull);
        // A taught draft with a batch ahead offers Save and Publish, but not before it is re-filed.
        expect(find.byKey(const Key('course.saveAndPublish')), findsOneWidget);
        expect(tester.widget<SiteButton>(find.byKey(const Key('course.saveAndPublish'))).onPressed, isNull);

        await pickFrom(tester, const Key('course.category'), 'Facility Management');
        expect(saveButton(tester), isNotNull);
        await tapKey(tester, const Key('sheet.save'));

        final body = repo.sent.last;
        expect(body['action'], 'updateCourse');
        expect(body, containsPair('id', 'course-2'));
        expect(body, containsPair('category', 'FACILITY_MANAGEMENT'));
        expect(body.containsKey('subcategory'), isFalse);
        expect(body.containsKey('delivery'), isFalse);
      },
    );

    testWidgets("an existing taught course states its delivery and opens on its category, instructor, requirements and "
        'certificate; a legacy delivery mode stays as itself and can be cleared', (tester) async {
      await pumpCourses(tester);
      await tapKey(tester, const ValueKey('edit-course-1'));

      expect(inSheet('Edit Scheduled Course'), findsOneWidget);
      final delivery = find.byKey(const Key('course.delivery'));
      expect(find.descendant(of: delivery, matching: find.text('Delivery')), findsOneWidget);
      expect(find.descendant(of: delivery, matching: find.text('Live batches')), findsOneWidget);
      // The website's event-note icon before the words, on the same line.
      final taughtIcon = find.descendant(of: delivery, matching: find.byIcon(Icons.event_note_outlined));
      expect(taughtIcon, findsOneWidget);
      expect(tester.getCenter(taughtIcon).dx, lessThan(tester.getTopLeft(find.text('Live batches')).dx));
      expect((tester.getCenter(taughtIcon).dy - tester.getCenter(find.text('Live batches')).dy).abs(), lessThan(4));
      expect(find.descendant(of: delivery, matching: find.byIcon(Icons.smart_display_outlined)), findsNothing);
      expect(
        find.descendant(
          of: delivery,
          matching: find.text('Learners enrol on a scheduled batch, which carries its own dates, seats and price.'),
        ),
        findsOneWidget,
      );
      // The Delivery line sits between the name and the delivery mode, as on the website.
      expect(
        tester.getTopLeft(delivery).dy,
        inExclusiveRange(
          tester.getTopLeft(inSheet('Course Name *')).dy,
          tester.getTopLeft(inSheet('Delivery Mode')).dy,
        ),
      );
      expect(
        find.descendant(of: find.byKey(const Key('course.category')), matching: find.text('Facility Management')),
        findsOneWidget,
      );
      expect(fieldWithText('Meera Iyer'), findsOneWidget);
      expect(fieldWithText('Two years in facilities, or an equivalent role'), findsOneWidget);
      expect(certificateSwitch(tester).value, isTrue);
      expect(inSheet('Sub-category'), findsNothing);
      // Live already: no batch caption.
      expect(find.byKey(const Key('course.caption')), findsNothing);

      final mode = find.byKey(const Key('course.deliveryMode'));
      expect(find.descendant(of: mode, matching: find.text('Virtual live training')), findsOneWidget);
      await openSelect(tester, const Key('course.deliveryMode'));
      for (final label in ['Virtual — live online', 'In person', 'Hybrid', 'Virtual live training']) {
        expect(pickerRow(label), findsOneWidget, reason: label);
      }
      expect(pickerRow('Online — self-paced'), findsNothing);
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Clear Delivery Mode'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: mode, matching: find.text('Not stated')), findsOneWidget);
      await tapKey(tester, const Key('sheet.save'));

      final body = repo.sent.last;
      expect(body['action'], 'updateCourse');
      expect(body.containsKey('deliveryMode'), isTrue);
      expect(body['deliveryMode'], isNull, reason: 'cleared');
      expect(body, containsPair('instructor', 'Meera Iyer'), reason: 'untouched, sent back as it was');
      expect(body, containsPair('prerequisites', ['Two years in facilities, or an equivalent role']));
      expect(body, containsPair('certificateEnabled', true));
      expect(body, containsPair('category', 'FACILITY_MANAGEMENT'));
    });

    testWidgets(
      'a recorded course is headed Course Details with no sub-heading, states Recorded video, and has no delivery '
      'mode, batch caption or Save and Publish',
      (tester) async {
        await pumpCourses(
          tester,
          repository: DemoPartnerConsoleRepository(
            courses: [
              const ConsoleCourse(
                id: 'rec-1',
                code: 'SVR',
                title: 'Safety Video Refresher',
                status: 'DRAFT',
                providerId: 'inst-1',
                delivery: 'RECORDED',
                category: 'FACILITY_MANAGEMENT',
              ),
              const ConsoleCourse(
                id: 'rec-2',
                code: 'HVB',
                title: 'HVAC Video Basics',
                status: 'DRAFT',
                providerId: 'inst-1',
                delivery: 'RECORDED',
                category: 'FACILITY_MANAGEMENT',
              ),
            ],
            // A stray batch on the second: a taught draft with one would offer Save and Publish.
            batches: [
              ConsoleBatch(
                id: 'b-rec',
                courseId: 'rec-2',
                code: 'HVB-202701',
                status: 'OPEN',
                mode: 'VIRTUAL',
                startsAt: DateTime.utc(2027, 1, 11),
              ),
            ],
            enrolments: const [],
          ),
        );

        await tapKey(tester, const ValueKey('edit-rec-1'));
        expect(inSheet('Course Details'), findsOneWidget);
        expect(inSheet('Edit Scheduled Course'), findsNothing);
        expect(
          find.text('What learners see on the course page. Its dates, duration and seats are set on each batch.'),
          findsNothing,
        );
        final delivery = find.byKey(const Key('course.delivery'));
        expect(find.descendant(of: delivery, matching: find.text('Recorded video')), findsOneWidget);
        expect(find.descendant(of: delivery, matching: find.byIcon(Icons.smart_display_outlined)), findsOneWidget);
        expect(find.descendant(of: delivery, matching: find.byIcon(Icons.event_note_outlined)), findsNothing);
        expect(
          find.descendant(
            of: delivery,
            matching: find.text('Learners enrol on the course itself and watch its lessons in their own time.'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('course.deliveryMode')), findsNothing);
        expect(find.text('Needs a batch to publish.'), findsNothing);
        expect(find.byKey(const Key('course.caption')), findsNothing);
        expect(find.byKey(const Key('course.saveAndPublish')), findsNothing);
        // Still asked on a recorded course: the instructor and the certificate.
        expect(find.byKey(const Key('course.instructor')), findsOneWidget);
        expect(find.byKey(const Key('course.certificate')), findsOneWidget);

        await tapKey(tester, const Key('sheet.cancel'));
        await tapKey(tester, const ValueKey('edit-rec-2'));
        expect(inSheet('Course Details'), findsOneWidget);
        expect(find.byKey(const Key('course.saveAndPublish')), findsNothing);
      },
    );

    Finder categoryShows(String text) =>
        find.descendant(of: find.byKey(const Key('course.category')), matching: find.text(text));

    testWidgets(
      "the sheet offers Master Data's live list: a subject staff added reads by its name and is sent, a retired one "
      'is not offered',
      (tester) async {
        await pumpCourses(
          tester,
          repository: _CategoriesRepo(
            () async => _liveCategories,
            courses: [_dataCentresCourse],
            batches: [],
            enrolments: const [],
          ),
        );
        await tapKey(tester, const ValueKey('edit-c-dc'));

        expect(categoryShows('Data Centres'), findsOneWidget);
        expect(categoryShows('Select a category'), findsNothing);
        expect(saveButton(tester), isNotNull, reason: 'the key is on the live list');

        await openSelect(tester, const Key('course.category'));
        expect(pickerRow('Data Centres'), findsOneWidget);
        expect(pickerRow('Risk Management'), findsNothing, reason: 'retired by staff');
        expect(pickerRow('Facility Management'), findsOneWidget);
        await tester.tap(pickerRow('Data Centres'));
        await tester.pumpAndSettle();
        await tapKey(tester, const Key('sheet.save'));
        expect(repo.sent.last['action'], 'updateCourse');
        expect(repo.sent.last, containsPair('category', 'DATA_CENTRES'));

        await tapKey(tester, const ValueKey('courses-new'));
        await type(tester, const Key('course.title'), 'Edge Site Basics');
        await pickFrom(tester, const Key('course.category'), 'Data Centres');
        expect(categoryShows('Data Centres'), findsOneWidget);
        await tapKey(tester, const Key('sheet.save'));
        expect(repo.sent.last['action'], 'createCourse');
        expect(repo.sent.last, containsPair('category', 'DATA_CENTRES'));
      },
    );

    testWidgets(
      'before Master Data answers, the seed stands in: a staff-added key reads blank, as on the website, but Save is '
      'not held; the live list then names it',
      (tester) async {
        final waiting = Completer<CourseCategoryOptions>();
        await pumpCourses(
          tester,
          repository: _CategoriesRepo(
            () => waiting.future,
            courses: [_dataCentresCourse],
            batches: [],
            enrolments: const [],
          ),
        );
        await tapKey(tester, const ValueKey('edit-c-dc'));

        expect(categoryShows('Select a category'), findsOneWidget);
        expect(find.textContaining('DATA_CENTRES'), findsNothing);
        expect(saveButton(tester), isNotNull, reason: 'the seed cannot tell a staff-added key from an old one');

        waiting.complete(_liveCategories);
        await tester.pumpAndSettle();
        expect(categoryShows('Data Centres'), findsOneWidget);
        expect(saveButton(tester), isNotNull);
      },
    );

    for (final failed in [false, true]) {
      testWidgets(
        failed
            ? 'when the category list cannot be read, the seed stays, the sheet opens, and Save asks only for a name and '
                  'a category'
            : 'when Master Data sends no list, the seed stands in and Save leaves a key it lacks to the API',
        (tester) async {
          await pumpCourses(
            tester,
            repository: _CategoriesRepo(
              failed
                  ? () => Future<CourseCategoryOptions>.error(Exception('no network'))
                  : () async => CourseCategoryOptions.standIn,
              courses: [_dataCentresCourse],
              batches: [],
              enrolments: const [],
            ),
          );
          await tapKey(tester, const ValueKey('edit-c-dc'));

          expect(inSheet('Edit Scheduled Course'), findsOneWidget);
          expect(categoryShows('Select a category'), findsOneWidget);
          expect(saveButton(tester), isNotNull);
          await openSelect(tester, const Key('course.category'));
          for (final c in courseCategorySeed) {
            expect(pickerRow(c.name), findsOneWidget, reason: c.name);
          }
          expect(pickerRow('Data Centres'), findsNothing);
          await tester.tapAt(const Offset(195, 40));
          await tester.pumpAndSettle();

          await tapKey(tester, const Key('sheet.save'));
          expect(repo.sent.last['action'], 'updateCourse');
          expect(repo.sent.last, containsPair('category', 'DATA_CENTRES'), reason: 'kept; the API rules on it');

          // Still a category is needed: a new course with only a name waits.
          await tapKey(tester, const ValueKey('courses-new'));
          await type(tester, const Key('course.title'), 'Edge Site Basics');
          expect(saveButton(tester), isNull);
          await pickFrom(tester, const Key('course.category'), 'Facility Management');
          expect(saveButton(tester), isNotNull);
        },
      );
    }

    testWidgets('the list row names a stored delivery mode by its words', (tester) async {
      await pumpCourses(
        tester,
        repository: DemoPartnerConsoleRepository(
          courses: [
            const ConsoleCourse(
              id: 'c-in',
              code: 'FSE',
              title: 'Fire Safety Essentials',
              status: 'DRAFT',
              providerId: 'inst-1',
              deliveryMode: 'IN_PERSON',
              durationLabel: '2 days',
              category: 'RISK_MANAGEMENT',
            ),
          ],
          batches: [],
          enrolments: const [],
        ),
      );
      expect(find.text('In person · 2 days · Not scheduled · 0 batches · 0 CPD'), findsOneWidget);
      expect(find.textContaining('IN_PERSON'), findsNothing);
    });
  });
}
