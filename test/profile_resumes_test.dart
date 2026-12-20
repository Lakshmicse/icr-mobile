import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/account_rules.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/profile/my_profile_screen.dart';
import 'package:icr_mobile/features/account/profile/resumes/resume_files.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show AccountButton, CardIconButton, CoverBand;

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';

/// "My Résumé" on the person's own profile: the library of uploaded résumés (the website's `ResumeLibraryCard`),
/// against the sample repository, which keeps `ResumesService`'s rules and sentences.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  PickedPhoto file(String name, [int size = 64]) => PickedPhoto(bytes: Uint8List(size), name: name);

  ResumeSummary row(String id, {bool file = true, bool isDefault = false, int used = 0, int day = 1}) => ResumeSummary(
    id: id,
    title: 'Résumé $id',
    fileUrl: file ? '/uploads/$id.pdf' : null,
    isDefault: isDefault,
    applicationCount: used,
    updatedAt: DateTime(2026, 11, day),
  );

  Future<DemoAccountRepository> pump(
    WidgetTester tester, {
    DemoAccountRepository? repo,
    List<PickedPhoto?>? picks,
    ResumeOpener? open,
  }) async {
    final r = repo ?? DemoAccountRepository();
    final queue = [...?picks];
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MyProfileScreen(
          repository: r,
          now: DateTime.utc(2026, 10, 26),
          pickResume: () async => queue.isEmpty ? null : queue.removeAt(0),
          openResume: open,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return r;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final target = find.byKey(Key(key));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Finder inRow(String id, Finder matching) =>
      find.descendant(of: find.byKey(Key('profile.resumes.row.$id')), matching: matching);

  bool addEnabled(WidgetTester tester) =>
      tester.widget<CardIconButton>(find.byKey(const Key('profile.resumes.add'))).onPressed != null;

  group('the card', () {
    testWidgets('lists only the résumés with a file; the one written from the profile stays out of sight', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('My Résumé'), findsOneWidget);
      expect(find.text('Private to You'), findsWidgets);
      expect(find.byKey(const Key('profile.resumes.row.res-cv')), findsOneWidget);
      expect(find.byKey(const Key('profile.resumes.row.res-profile')), findsNothing);
      expect(find.text('Operations CV 2026'), findsOneWidget);
      expect(find.text('Updated 14 Sep 2026 · Used in 2 applications'), findsOneWidget);
      expect(inRow('res-cv', find.text('Default')), findsNothing);
      expect(addEnabled(tester), isTrue);
    });

    testWidgets('the default carries the blue Default chip and its own colour', (tester) async {
      final repo = DemoAccountRepository()..resumesNow = [row('a', isDefault: true, day: 3), row('b')];
      await pump(tester, repo: repo);
      expect(inRow('a', find.text('Default')), findsOneWidget);
      expect(inRow('b', find.text('Default')), findsNothing);
      expect(find.text('Updated 3 Nov 2026'), findsOneWidget, reason: 'no applications, no count');
    });

    testWidgets('with nothing uploaded the card is its title, the note and the +', (tester) async {
      final repo = DemoAccountRepository()..resumesNow = [row('blank', file: false, isDefault: true)];
      await pump(tester, repo: repo);
      expect(find.text('My Résumé'), findsOneWidget);
      expect(find.byKey(const Key('profile.resumes.row.blank')), findsNothing);
      expect(addEnabled(tester), isTrue);
    });

    testWidgets('a list that cannot be read says so, with its own Try Again', (tester) async {
      final repo = DemoAccountRepository()..failures['libraryResumes'] = ApiError('Could not read.', statusCode: 500);
      await pump(tester, repo: repo);
      expect(find.text('Unable to Load Your Résumés'), findsOneWidget);
      expect(addEnabled(tester), isFalse);
      repo.failures.remove('libraryResumes');
      await tapKey(tester, 'retry.résumés');
      expect(find.byKey(const Key('profile.resumes.row.res-cv')), findsOneWidget);
    });
  });

  group('adding', () {
    testWidgets('the first upload fills the résumé written from the profile; the next is a new one', (tester) async {
      final repo = await pump(tester, picks: [file('Site Lead CV.pdf'), file('Second.docx')]);
      await tapKey(tester, 'profile.resumes.add');
      expect(repo.calls, contains('upload:resume'));
      expect(repo.calls, contains('saveLibraryResume:res-profile'));
      expect(repo.count('addLibraryResume'), 0);
      final filled = repo.sent['saveLibraryResume'] as Map;
      expect(filled['title'], 'Site Lead CV');
      expect(filled['fileUrl'] as String, startsWith('/uploads/'));
      expect(find.byKey(const Key('profile.resumes.row.res-profile')), findsOneWidget);
      expect(find.text('Site Lead CV'), findsOneWidget);

      await tapKey(tester, 'profile.resumes.add');
      expect(repo.count('addLibraryResume'), 1);
      expect((repo.sent['addLibraryResume'] as Map)['title'], 'Second');
      expect(find.text('Second'), findsOneWidget);
    });

    testWidgets('an upload still shows when the list cannot be read again after it', (tester) async {
      final repo = await pump(tester, picks: [file('Site Lead CV.pdf'), file('Second.docx')]);
      repo.failures['libraryResumes'] = ApiError('Could not read.', statusCode: 500);
      await tapKey(tester, 'profile.resumes.add');
      expect(repo.calls, contains('saveLibraryResume:res-profile'));
      expect(find.byKey(const Key('profile.resumes.row.res-profile')), findsOneWidget);
      expect(find.text('Site Lead CV'), findsOneWidget);
      await tapKey(tester, 'profile.resumes.add');
      expect(repo.count('addLibraryResume'), 1);
      expect(find.text('Second'), findsOneWidget, reason: 'the answer to the write stands in for the list');
      expect(find.text('Operations CV 2026'), findsOneWidget, reason: 'the rows on screen stay');
      expect(find.text('Could not read.'), findsNothing);
    });

    testWidgets('at five with no résumé to fill the + is off', (tester) async {
      final full = DemoAccountRepository()..resumesNow = [for (var i = 1; i <= 5; i++) row('r$i', isDefault: i == 1)];
      await pump(tester, repo: full);
      expect(addEnabled(tester), isFalse);
    });

    testWidgets('at five with the one written from the profile still to fill, the + stays on', (tester) async {
      final room = DemoAccountRepository()
        ..resumesNow = [row('blank', file: false, isDefault: true), for (var i = 2; i <= 5; i++) row('r$i')];
      await pump(tester, repo: room);
      expect(addEnabled(tester), isTrue);
    });

    testWidgets('a wrong kind of file or one over 10 MB is refused before anything is sent', (tester) async {
      final repo = await pump(tester, picks: [file('setup.exe'), file('big.pdf', 12 * 1024 * 1024)]);
      await tapKey(tester, 'profile.resumes.add');
      expect(
        find.text('setup.exe cannot be added. Use a PDF, Word document (.doc, .docx) or image (.png, .jpg, .webp).'),
        findsOneWidget,
      );
      await tapKey(tester, 'profile.resumes.add');
      expect(find.text('big.pdf is larger than 10 MB. Save a smaller copy and try again.'), findsOneWidget);
      expect(repo.count('upload'), 0);
      expect(repo.count('saveLibraryResume'), 0);
    });

    testWidgets('the API\'s own sentence shows in the error line, which closes', (tester) async {
      final repo = DemoAccountRepository()
        ..resumesNow = [row('a', isDefault: true), row('b')]
        ..failures['addLibraryResume'] = ApiError(
          'You can keep 5 resumes. Delete one you no longer use first.',
          statusCode: 400,
        );
      await pump(tester, repo: repo, picks: [file('cv.pdf')]);
      await tapKey(tester, 'profile.resumes.add');
      expect(
        find.descendant(
          of: find.byKey(const Key('profile.resumes.error')),
          matching: find.text('You can keep 5 resumes. Delete one you no longer use first.'),
        ),
        findsOneWidget,
      );
      await tapKey(tester, 'profile.resumes.dismissError');
      expect(find.byKey(const Key('profile.resumes.error')), findsNothing);
    });

    testWidgets('a failure with no sentence of its own reads the upload fallback', (tester) async {
      final repo = DemoAccountRepository()..failures['upload'] = ApiError('Something went wrong. Please try again.');
      await pump(tester, repo: repo, picks: [file('cv.pdf')]);
      await tapKey(tester, 'profile.resumes.add');
      expect(find.text('The upload failed. Use a PDF, Word document or image up to 10 MB.'), findsOneWidget);
    });

    test('a Word document goes up as one, not as a picture', () {
      expect(file('cv.docx').contentType, 'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
      expect(file('cv.doc').contentType, 'application/msword');
      expect(file('cv.pdf').contentType, 'application/pdf');
      expect(file('cv.JPG').contentType, 'image/jpeg');
    });

    test('the title is the file\'s name without its extension, "Résumé" when that is too short', () {
      expect(resumeTitleFromFile('Site Lead CV.pdf'), 'Site Lead CV');
      expect(resumeTitleFromFile('  cv 2026 .docx'), 'cv 2026');
      expect(resumeTitleFromFile('a.pdf'), 'Résumé');
      expect(resumeTitleFromFile('${'x' * 130}.pdf'), 'x' * 120);
      expect(resumeTitleFromFile('no-extension'), 'no-extension');
    });
  });

  group('the ⋮ menu', () {
    testWidgets('the default offers only Rename and Replace File; another offers Set as Default and Delete too', (
      tester,
    ) async {
      final repo = DemoAccountRepository()..resumesNow = [row('a', isDefault: true, day: 5), row('b')];
      await pump(tester, repo: repo);
      await tapKey(tester, 'profile.resumes.menu.a');
      expect(find.byKey(const Key('profile.resumes.rename')), findsOneWidget);
      expect(find.byKey(const Key('profile.resumes.replace')), findsOneWidget);
      expect(find.byKey(const Key('profile.resumes.default')), findsNothing);
      expect(find.byKey(const Key('profile.resumes.delete')), findsNothing);
      Navigator.of(tester.element(find.byKey(const Key('profile.resumes.rename')))).pop();
      await tester.pumpAndSettle();
      await tapKey(tester, 'profile.resumes.menu.b');
      expect(find.byKey(const Key('profile.resumes.default')), findsOneWidget);
      expect(find.byKey(const Key('profile.resumes.delete')), findsOneWidget);
    });

    testWidgets('Rename needs two characters, and sends the title alone', (tester) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.resumes.menu.res-cv');
      await tapKey(tester, 'profile.resumes.rename');
      expect(find.text('Rename Résumé'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('profile.resumes.title')), 'A');
      await tester.pump();
      expect(tester.widget<AccountButton>(find.byKey(const Key('sheet.save'))).onPressed, isNull);
      await tester.enterText(find.byKey(const Key('profile.resumes.title')), '  Pune CV ');
      await tester.pump();
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('saveLibraryResume:res-cv'));
      expect(repo.sent['saveLibraryResume'], {'title': 'Pune CV'});
      expect(find.text('Pune CV'), findsOneWidget);
    });

    testWidgets('a refused rename keeps the sheet open with the reason', (tester) async {
      final repo = DemoAccountRepository()
        ..failures['saveLibraryResume'] = ApiError('Something went wrong. Please try again.');
      await pump(tester, repo: repo);
      await tapKey(tester, 'profile.resumes.menu.res-cv');
      await tapKey(tester, 'profile.resumes.rename');
      await tester.enterText(find.byKey(const Key('profile.resumes.title')), 'Pune CV');
      await tester.pump();
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(find.text('That could not be renamed.'), findsOneWidget);
      expect(find.byKey(const Key('profile.resumes.renameSheet')), findsOneWidget);
    });

    testWidgets('Replace File swaps the file and takes its name', (tester) async {
      final repo = await pump(tester, picks: [file('New CV.pdf')]);
      await tapKey(tester, 'profile.resumes.menu.res-cv');
      await tapKey(tester, 'profile.resumes.replace');
      expect(repo.calls, contains('saveLibraryResume:res-cv'));
      final sent = repo.sent['saveLibraryResume'] as Map;
      expect(sent['title'], 'New CV');
      expect(sent['fileUrl'] as String, endsWith('New CV.pdf'));
      expect(find.text('New CV'), findsOneWidget);
    });

    testWidgets('Set as Default moves it first and reads the profile again', (tester) async {
      final repo = DemoAccountRepository()..resumesNow = [row('a', isDefault: true, day: 5), row('b', day: 1)];
      await pump(tester, repo: repo);
      final reads = repo.count('myProfile');
      expect(
        tester.getTopLeft(find.byKey(const Key('profile.resumes.row.a'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('profile.resumes.row.b'))).dy),
      );
      await tapKey(tester, 'profile.resumes.menu.b');
      await tapKey(tester, 'profile.resumes.default');
      expect(repo.calls, contains('makeDefaultResume:b'));
      expect(repo.count('myProfile'), reads + 1, reason: 'the default résumé holds the summary and preferences');
      expect(
        tester.getTopLeft(find.byKey(const Key('profile.resumes.row.b'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('profile.resumes.row.a'))).dy),
      );
      expect(inRow('b', find.text('Default')), findsOneWidget);
    });

    testWidgets('a rename, a new default and a delete show even when the list cannot be read again', (tester) async {
      final repo = DemoAccountRepository()
        ..resumesNow = [row('a', isDefault: true, day: 5), row('b', day: 3), row('c', day: 1)];
      await pump(tester, repo: repo);
      repo.failures['libraryResumes'] = ApiError('Could not read.', statusCode: 500);

      await tapKey(tester, 'profile.resumes.menu.b');
      await tapKey(tester, 'profile.resumes.rename');
      await tester.enterText(find.byKey(const Key('profile.resumes.title')), 'Pune CV');
      await tester.pump();
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(inRow('b', find.text('Pune CV')), findsOneWidget);

      await tapKey(tester, 'profile.resumes.menu.b');
      await tapKey(tester, 'profile.resumes.default');
      expect(inRow('b', find.text('Default')), findsOneWidget);
      expect(inRow('a', find.text('Default')), findsNothing);
      expect(
        tester.getTopLeft(find.byKey(const Key('profile.resumes.row.b'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('profile.resumes.row.a'))).dy),
        reason: 'the default first',
      );

      await tapKey(tester, 'profile.resumes.menu.c');
      await tapKey(tester, 'profile.resumes.delete');
      await tapKey(tester, 'confirm.ok');
      expect(repo.calls, contains('deleteLibraryResume:c'));
      expect(find.byKey(const Key('profile.resumes.row.c')), findsNothing);
      expect(find.text('Could not read.'), findsNothing);
    });

    testWidgets('one an application carries cannot be deleted: the reason and OK, nothing sent', (tester) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.resumes.menu.res-cv');
      await tapKey(tester, 'profile.resumes.delete');
      expect(find.text('Delete “Operations CV 2026”?'), findsOneWidget);
      expect(
        find.text('It is attached to 2 applications and cannot be deleted. That record belongs to the employer too.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('confirm.ok')), findsNothing);
      await tapKey(tester, 'profile.resumes.ok');
      expect(repo.count('deleteLibraryResume'), 0);
      expect(find.byKey(const Key('profile.resumes.row.res-cv')), findsOneWidget);
    });

    testWidgets('one nothing carries is deleted after a confirmation', (tester) async {
      final repo = DemoAccountRepository()..resumesNow = [row('a', isDefault: true, day: 5), row('b')];
      await pump(tester, repo: repo);
      await tapKey(tester, 'profile.resumes.menu.b');
      await tapKey(tester, 'profile.resumes.delete');
      expect(
        find.text('The file is removed from your library. Applications you already sent are not affected.'),
        findsOneWidget,
      );
      await tapKey(tester, 'confirm.ok');
      expect(repo.calls, contains('deleteLibraryResume:b'));
      expect(find.byKey(const Key('profile.resumes.row.b')), findsNothing);
    });
  });

  group('View', () {
    testWidgets('hands the file and its title to the opener', (tester) async {
      final opened = <String>[];
      await pump(tester, open: (context, url, title) async => opened.add('$url|$title'));
      await tapKey(tester, 'profile.resumes.view.res-cv');
      expect(opened, ['/uploads/demo-cv.pdf|Operations CV 2026']);
    });

    test('the viewer names the file after the résumé, as the website downloads it', () {
      expect(resumeFileNameOf('/uploads/abc.pdf', title: 'Operations CV 2026'), 'Operations CV 2026.pdf');
      expect(resumeFileNameOf('/uploads/abc.DOCX', title: 'Site Lead'), 'Site Lead.docx');
      expect(resumeFileNameOf('/uploads/abc.pdf', title: 'CV: Pune/Mumbai <2026>?'), 'CV Pune Mumbai 2026.pdf');
      expect(resumeFileNameOf('/uploads/abc.pdf', title: '  ...  '), 'resume.pdf', reason: 'nothing usable is left');
      expect(resumeFileNameOf('/uploads/abc.pdf', title: ''), 'resume.pdf');
      expect(resumeFileNameOf('/uploads/abc.pdf'), 'resume.pdf');
      expect(resumeFileNameOf('/uploads/abc', title: 'Site Lead'), 'Site Lead.pdf');
    });

    testWidgets('the sample member has no files: it says they open once signed in', (tester) async {
      await pump(tester);
      await tapKey(tester, 'profile.resumes.view.res-cv');
      expect(find.text('Résumés open in the app once you sign in.'), findsOneWidget);
    });
  });
}
