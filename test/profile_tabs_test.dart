import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/profile/my_profile_screen.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';

/// What `/profile?tab=` opens: the website's tab names (`anchorForTab`), and the page arriving on a card far down
/// the list, or on My Résumé once its list is read.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  test('every name the website\'s links carry', () {
    const table = {
      'about': ProfileSection.about,
      'experience': ProfileSection.experience,
      'history': ProfileSection.experience,
      'education': ProfileSection.education,
      'licenses': ProfileSection.credentials,
      'credentials': ProfileSection.credentials,
      'skills': ProfileSection.skills,
      'languages': ProfileSection.languages,
      'next-role': ProfileSection.nextRole,
      'preferences': ProfileSection.nextRole,
      'resumes': ProfileSection.resumes,
      'diversity': ProfileSection.diversity,
    };
    for (final MapEntry(key: tab, value: section) in table.entries) {
      expect(profileSectionForTab(tab), section, reason: tab);
    }
    for (final top in [null, '', 'profile', 'contact', 'security', 'nextRole', 'Experience']) {
      expect(profileSectionForTab(top), isNull, reason: '$top');
    }
  });

  const height = 568.0;

  Future<void> pump(WidgetTester tester, ProfileSection section, {DemoAccountRepository? repo}) async {
    usePhone(tester, width: 320, height: height);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MyProfileScreen(
          repository: repo ?? DemoAccountRepository(),
          initialSection: section,
          now: DateTime(2026, 10, 26),
        ),
      ),
    );
  }

  void expectOnScreen(WidgetTester tester, String title) {
    final f = find.text(title);
    expect(f, findsOneWidget, reason: '$title is built');
    final top = tester.getTopLeft(f).dy;
    expect(top, inInclusiveRange(0, height - 40), reason: '$title is on the screen');
  }

  for (final (section, title) in [
    (ProfileSection.nextRole, 'Job Preferences'),
    (ProfileSection.diversity, 'Diversity and Inclusion'),
    (ProfileSection.languages, 'Languages'),
    (ProfileSection.skills, 'Skills'),
  ]) {
    testWidgets('?tab= for ${section.name} brings "$title" into view, far down the page as it is', (tester) async {
      await pump(tester, section);
      await tester.pumpAndSettle();
      expectOnScreen(tester, title);
    });
  }

  testWidgets('a first read that fails still arrives on the section once Try Again brings the profile', (tester) async {
    final repo = DemoAccountRepository()..failures['myProfile'] = ApiError('Could not read.', statusCode: 500);
    await pump(tester, ProfileSection.diversity, repo: repo);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account.retry')), findsOneWidget);
    repo.failures.remove('myProfile');
    await tester.tap(find.byKey(const Key('account.retry')));
    await tester.pumpAndSettle();
    expectOnScreen(tester, 'Diversity and Inclusion');
    expect(repo.count('libraryResumes'), 1, reason: 'the person\'s cards are read once the profile is in');
  });

  testWidgets('the section is brought into view once, not again on a later rebuild', (tester) async {
    await pump(tester, ProfileSection.languages);
    await tester.pumpAndSettle();
    expectOnScreen(tester, 'Languages');
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    // A pull to refresh rebuilds the page: it stays where the person put it.
    await tester.fling(find.byType(Scrollable).first, const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(scroll.pixels, 0);
  });

  testWidgets('My Résumé is brought into view once its list is read', (tester) async {
    final repo = _SlowResumes();
    await pump(tester, ProfileSection.resumes, repo: repo);
    // The card spins while its list is read, so the page never settles: a few frames instead.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(scroll.pixels, 0, reason: 'nothing to show yet: the page waits at the top');
    repo.release.complete();
    await tester.pumpAndSettle();
    expectOnScreen(tester, 'My Résumé');
    expect(find.byKey(const Key('profile.resumes.row.res-cv')), findsOneWidget);
  });
}

/// The résumé list held back until the test lets it go.
class _SlowResumes extends DemoAccountRepository {
  final release = Completer<void>();

  @override
  Future<List<ResumeSummary>> libraryResumes() async {
    await release.future;
    return super.libraryResumes();
  }
}
