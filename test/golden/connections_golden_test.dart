@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/members/member_profile_screen.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/manage_invitations_screen.dart';

import '../helpers/fonts.dart';

/// The network's screens (P08, `docs/screens/network.md`) at a phone's width: the Invitation manager with a note and an
/// accepted row (LinkedIn's own phone is in `invitation_manager_golden_test.dart`), a second-degree member's head with Connect, and Experience with one company's two roles and a
/// career break. The people and companies are the demo's, invented. Not generated in the packet that wrote them:
/// create with `flutter test --update-goldens --tags golden test/golden/connections_golden_test.dart`.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  final now = DateTime.utc(2026, 12, 11, 12);

  void phone(WidgetTester tester, {double height = 844}) {
    tester.view.physicalSize = Size(780, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets('Invitation manager, Received: a note, an accepted row with Message', (tester) async {
    phone(tester);
    final network = DemoConnectionsRepository(now: now);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: ManageInvitationsScreen(repository: network, now: now, markSeen: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('invitation.accept.inv-r2')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5)); // the toast goes
    await tester.pumpAndSettle();
    await expectLater(find.byType(ManageInvitationsScreen), matchesGoldenFile('goldens/connections_invitations.png'));
  });

  MemberProfile asha({List<Experience> experience = const [], List<CareerBreak> breaks = const []}) => MemberProfile(
    id: 'm-asha',
    firstName: 'Asha',
    lastName: 'Verma',
    headline: 'Director · Workplace · DLF',
    city: 'Gurugram',
    memberSince: '2026-03-02T00:00:00.000Z',
    mentorProfileId: 'mp-1',
    yearsExperience: 20,
    experience: experience,
    careerBreaks: breaks,
    follow: const FollowState(followers: 41, following: 12, viewerFollows: false),
    signedIn: true,
  );

  Future<void> pumpMember(WidgetTester tester, MemberProfile m) async {
    final accounts = DemoAccountRepository()
      ..members = {m.id: m}
      ..posts = {m.id: const []};
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: MemberProfileScreen(
          userId: m.id,
          repository: accounts,
          connections: DemoConnectionsRepository(now: now),
          readerId: 'u-reader',
          now: now,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a 2nd-degree member’s head: 128 connections, mutuals, Connect · Follow · Mentor Profile', (
    tester,
  ) async {
    phone(tester, height: 600);
    await pumpMember(tester, asha());
    await expectLater(find.byType(MemberProfileScreen), matchesGoldenFile('goldens/connections_member_head.png'));
  });

  testWidgets('Experience: one company’s two roles as one block, and a career break', (tester) async {
    phone(tester, height: 1400);
    const dlf = LinkedCompany(id: 'co-dlf', name: 'DLF');
    await pumpMember(
      tester,
      asha(
        experience: const [
          Experience(
            id: 'e1',
            title: 'Director',
            organisation: 'DLF',
            company: dlf,
            employmentType: 'FULL_TIME',
            city: 'Gurugram',
            startYear: 2021,
            startMonth: 1,
            isCurrent: true,
            description: 'Runs workplace operations across the north.',
          ),
          Experience(
            id: 'e2',
            title: 'Facilities Manager',
            organisation: 'DLF',
            company: dlf,
            startYear: 2019,
            startMonth: 3,
            endYear: 2021,
            endMonth: 2,
          ),
          Experience(
            id: 'e3',
            title: 'Engineer',
            organisation: 'Sodexo',
            startYear: 2015,
            startMonth: 6,
            endYear: 2018,
          ),
        ],
        breaks: const [
          CareerBreak(id: 'b1', reason: 'CAREGIVING', startYear: 2018, startMonth: 3, endYear: 2019, endMonth: 2),
        ],
      ),
    );
    await expectLater(find.byType(MemberProfileScreen), matchesGoldenFile('goldens/connections_member_experience.png'));
  });
}
