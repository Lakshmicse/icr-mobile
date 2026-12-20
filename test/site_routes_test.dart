import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';

/// Which pages of the website the app opens itself. A page that resolves here never reaches the web view, so a
/// "Know more" on a cohort card or a "Verify online" lands on the app's own screen.
void main() {
  const viewer = FeedAuthor(id: 'u1', name: 'Bharat Buyer');
  Uri site(String path) => Uri.parse('https://icr.org.in$path');

  group('signed in, the mentoring records the notification router already opens', () {
    for (final path in [
      '/mentorship/programmes/leadership-cohort',
      '/mentorship/groups/g-paid',
      '/mentorship/my/pair-1',
      // The public certificate check, a "Verify online" on the member's own certificate: the app's own sheet.
      '/mentorship/certificates/ICR-MC-2026-AB12',
      // The website's mentor dashboard and its old work board: the Mentor Dashboard and My Mentor Engagements.
      '/mentorship/mentor?tab=work',
      '/mentorship/mentor',
      // The two sides of `/mentorship/my` and a bought 1:1's page (MENTORING_SIDES.md §6.3).
      '/mentorship/my?tab=work&focus=r1',
      '/mentorship/my?tab=purchases&purchase=p1',
      '/mentorship/my/sessions/p1',
      '/mentorship/my/sessions',
      '/mentorship/my?tab=calendar',
    ]) {
      test(path, () => expect(inAppSiteRoute(site(path), viewer: viewer), isNotNull));
    }

    test('the programme list and the directory still resolve', () {
      expect(inAppSiteRoute(site('/mentorship/programmes'), viewer: viewer), isNotNull);
      expect(inAppSiteRoute(site('/mentorship/mentors/m1'), viewer: viewer), isNotNull);
    });

    test('a page the app has no screen for is left to the web view', () {
      expect(inAppSiteRoute(site('/manage/articles'), viewer: viewer), isNull);
      expect(inAppSiteRoute(site('/invite/some-token'), viewer: viewer), isNull);
    });
  });

  group("the company's team, help and invitations are the app's own (5 Nov 2026)", () {
    for (final path in [
      '/manage/team',
      '/manage/team?tab=requests',
      '/manage/team?tab=pending',
      '/support',
      '/support/ticket-1',
      '/account/companies',
      '/account/companies?focus=invitations',
    ]) {
      test(path, () => expect(inAppSiteRoute(site(path), viewer: viewer), isNotNull));
    }

    test('the screens map holds a key for each team tab, so a ?tab= is not lost to the bare path', () {
      final screens = inAppScreens(viewer: viewer);
      expect(
        screens.keys,
        containsAll(['/manage/team', '/manage/team?tab=requests', '/manage/team?tab=pending', '/support']),
      );
    });
  });

  group("member groups are the app's own, from the shell (GROUPS.md §5.4)", () {
    const paths = [
      '/groups',
      '/groups?tab=requested',
      '/groups?tab=discover',
      '/groups?tab=invitations',
      '/groups?q=chiller',
      '/groups/pune-site-heads',
      '/groups/pune-site-heads?tab=about',
      '/groups/pune-site-heads?tab=manage',
      '/groups/pune-site-heads?tab=members',
      '/groups/pune-site-heads/members',
      '/groups/pune-site-heads/manage',
      '/groups/pune-site-heads/manage?tab=pending',
    ];

    testWidgets('each resolves with the shell, below the groups feature', (tester) async {
      late BuildContext shell;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            shell = context;
            return const SizedBox();
          },
        ),
      );
      for (final path in paths) {
        expect(
          inAppSiteRoute(site(path), viewer: viewer, shell: shell),
          isNotNull,
          reason: path,
        );
      }
      expect(inAppSiteRoute(site('/groups/pune-site-heads/settings'), viewer: viewer, shell: shell), isNull);
    });

    test('without the shell none is taken: the web view opens them', () {
      for (final path in paths) {
        expect(inAppSiteRoute(site(path), viewer: viewer), isNull, reason: path);
      }
    });
  });

  group('signed out, only the legal pages are the app\'s own', () {
    test('Terms of Service and Privacy Policy', () {
      expect(signedOutSiteRoute(site('/terms')), isNotNull);
      expect(signedOutSiteRoute(site('/privacy')), isNotNull);
    });

    test('anything else stays with the phone', () {
      expect(signedOutSiteRoute(site('/jobs')), isNull);
      expect(signedOutSiteRoute(site('/')), isNull);
    });
  });
}
