import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/core/theme/app_colors.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/profile/profile_drawer.dart';
import 'package:icr_mobile/features/profile/profile_drawer_data.dart';
import 'package:icr_mobile/features/workspaces/role_workspaces.dart' show accountMenuFor, workspacesFor;
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';

/// The word beside the Mentorship row's dot ("Available", "Paused") keeps its colour when the row is the one on
/// screen. Rows have had no fill since 6 Nov 2026 (the row on screen only reads in blue), but the word still turned
/// white for the old blue row, so on the Mentorship tab the menu showed the dot and no word.
void main() {
  setUpAll(loadAppFonts);

  /// The row on screen's name (`_MenuRow.blue`), any other row's (`_MenuRow.ink`), and a listed mentor's word
  /// (`_Presence.greenInk`).
  const blue = Color(0xFF1D63A3);
  const ink = Color(0xFF111C2D);
  const green = Color(0xFF006C49);

  /// The menu as the owner's drawer design draws it (the harness of `golden/screens_golden_test.dart`), for a member
  /// whose mentor profile is in [mentorStatus], with [current] as the row of the tab on screen.
  Future<void> pumpMenu(WidgetTester tester, {required String mentorStatus, required String current}) async {
    tester.view.physicalSize = const Size(614, 1748);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final tokens = _NoTokens();
    final auth = AuthController(
      api: ApiClient(tokens: tokens),
      tokens: tokens,
    );
    final member = SessionUser(
      id: 'u1',
      email: 'nikhil@icr.test',
      firstName: 'Nikhil',
      lastName: 'Majjagi',
      role: 'PROFESSIONAL',
      mentorStatus: mentorStatus,
    );
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(create: (_) => ProfileDrawerController.demo()),
          ],
          child: Scaffold(
            backgroundColor: Colors.white,
            body: ProfileDrawer(
              workspaces: workspacesFor(member, opens: (_) => true),
              account: accountMenuFor(member),
              mentorStatus: member.mentorStatus,
              currentWorkspace: current,
              onOpenSection: (_, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// [text] on the Mentorship row.
  Finder inMentorshipRow(String text) =>
      find.descendant(of: find.byKey(const ValueKey('workspace-mentorship')), matching: find.text(text));

  /// The colour [finder]'s words are drawn in.
  Color? drawnIn(WidgetTester tester, Finder finder) => tester.renderObject<RenderParagraph>(finder).text.style?.color;

  testWidgets('on the Mentorship tab, a listed mentor\'s row reads Available in green', (tester) async {
    await pumpMenu(tester, mentorStatus: 'APPROVED', current: 'mentorship');
    expect(drawnIn(tester, inMentorshipRow('Mentorship')), blue, reason: 'the row of the tab on screen');
    expect(inMentorshipRow('Available'), findsOneWidget);
    expect(drawnIn(tester, inMentorshipRow('Available')), green);
  });

  testWidgets('on the Mentorship tab, a paused mentor\'s row reads Paused in grey', (tester) async {
    await pumpMenu(tester, mentorStatus: 'PAUSED', current: 'mentorship');
    expect(drawnIn(tester, inMentorshipRow('Mentorship')), blue, reason: 'the row of the tab on screen');
    expect(inMentorshipRow('Paused'), findsOneWidget);
    expect(drawnIn(tester, inMentorshipRow('Paused')), AppColors.slate500);
  });

  testWidgets('on another tab the word is drawn the same', (tester) async {
    await pumpMenu(tester, mentorStatus: 'APPROVED', current: 'learning');
    expect(drawnIn(tester, inMentorshipRow('Mentorship')), ink, reason: 'not the row of the tab on screen');
    expect(drawnIn(tester, inMentorshipRow('Available')), green);

    await pumpMenu(tester, mentorStatus: 'PAUSED', current: 'learning');
    expect(drawnIn(tester, inMentorshipRow('Paused')), AppColors.slate500);
  });
}

class _NoTokens extends TokenStore {
  @override
  Future<String?> accessToken() async => null;
  @override
  Future<String?> refreshToken() async => null;
}
