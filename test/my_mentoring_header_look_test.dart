import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_models.dart' show DeskStatus;
import 'package:icr_mobile/features/mentorship_my/hub/hub_header.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart' show Person;
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show PersonAvatar;

import 'helpers/fonts.dart';

/// My Mentoring's header card on the owner's phone, 360 dp wide, in the app's own fonts (owner, 15 Dec 2026: nothing
/// under the name, "and its below the Buttons should come and the space should be well utilised").
///
/// `test/my_mentoring_page_test.dart` checks each way the buttons can sit, each case set up from the buttons' widths as
/// drawn, in flutter_test's font. In that font a mentee's two buttons are wider than in the app's, so on a 360 dp
/// phone they go one under the other there, and it cannot say what the owner sees. This file loads the app's fonts
/// (once loaded they stay for every later test of a file, hence a file of its own) and checks the owner's phone. A
/// mentee's Edit Goals and Find a Mentor sit side by side beside the photo with about 15 dp to spare, so a little more
/// padding, a wider icon gap or a narrower column would put them one under the other and fail here.
/// Only ICR's local test personas.
void main() {
  setUpAll(loadAppFonts);

  /// The owner's phone, and the column beside the photo on it: the phone less the card's padding (16 dp each side),
  /// the photo (56 dp) and the gap after it (12 dp).
  const phone = 360.0;
  const column = phone - 16 - 16 - 56 - 12;

  /// The header card alone on the owner's phone at a text [scale]; [goals] false is the Goals tab, where Edit Goals is
  /// not drawn.
  Future<void> pumpCard(WidgetTester tester, HubHeaderFacts facts, {bool goals = true, double scale = 1}) async {
    tester.view.physicalSize = const Size(phone * 2, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          backgroundColor: Colors.white,
          body: HubHeaderCard(
            person: const Person(id: 'u-pooja', firstName: 'Pooja', lastName: 'Professional'),
            facts: facts,
            onFindMentor: () {},
            onEditMentorProfile: () {},
            onManageAvailability: () {},
            onEditGoals: goals ? () {} : null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'nothing overflows');
  }

  Rect rectOf(WidgetTester tester, String key) => tester.getRect(find.byKey(ValueKey(key)));
  Rect nameOf(WidgetTester tester) => tester.getRect(
    find.descendant(of: find.byKey(const ValueKey('hub-header')), matching: find.text('Pooja Professional')),
  );

  /// The buttons [keys] one under the other, 8 dp apart, each across the column beside the photo, the first [top] dp
  /// down the screen.
  void oneUnderTheOther(WidgetTester tester, List<String> keys, {required double top}) {
    final left = nameOf(tester).left;
    var y = top;
    for (final key in keys) {
      final button = rectOf(tester, key);
      expect(button.top, closeTo(y, 0.5), reason: '$key in its place');
      expect(button.left, left, reason: '$key in the column beside the photo');
      expect(button.width, closeTo(column, 0.5), reason: '$key across the column');
      y = button.bottom + 8;
    }
  }

  const listed = HubHeaderMentor(status: DeskStatus.approved, isListed: true);

  testWidgets('a mentee with no mentor yet (the owner\'s case): Edit Goals and Find a Mentor side by side, right '
      'under the name, filling the column beside the photo', (tester) async {
    await pumpCard(tester, hubHeaderFacts(mentee: true));
    final (name, photo) = (nameOf(tester), tester.getRect(find.byType(PersonAvatar)));
    final (goals, findMentor) = (rectOf(tester, 'hub-edit-goals'), rectOf(tester, 'hub-find-mentor'));
    expect(name.top, photo.top, reason: 'the photo is level with the name');
    expect(name.left, photo.right + 12);
    expect(findMentor.top, goals.top, reason: 'side by side');
    expect(goals.top, closeTo(name.bottom + 10, 0.5), reason: 'right under the name');
    expect(goals.left, name.left, reason: 'in the column beside the photo');
    expect(findMentor.left, closeTo(goals.right + 8, 0.5));
    expect(findMentor.right, closeTo(phone - 16, 0.5), reason: 'filling the column');
    expect(goals.width + 8 + findMentor.width, closeTo(column, 0.5));
  });

  testWidgets('a mentee on the Goals tab: Find a Mentor alone, right under the name, across the column', (
    tester,
  ) async {
    await pumpCard(tester, hubHeaderFacts(mentee: true), goals: false);
    expect(find.byKey(const ValueKey('hub-edit-goals')), findsNothing);
    oneUnderTheOther(tester, ['hub-find-mentor'], top: nameOf(tester).bottom + 10);
  });

  testWidgets('a mentee at 1.3 times the text size: Edit Goals over Find a Mentor, still in the column beside the '
      'photo', (tester) async {
    await pumpCard(tester, hubHeaderFacts(mentee: true), scale: 1.3);
    oneUnderTheOther(tester, ['hub-edit-goals', 'hub-find-mentor'], top: nameOf(tester).bottom + 10);
  });

  testWidgets('a listed mentor: Open to New Mentees under the name, then Manage Availability over Edit Mentor '
      'Profile in the column, since the two together are wider than it', (tester) async {
    await pumpCard(tester, hubHeaderFacts(mentor: listed, mentee: false));
    final chip = rectOf(tester, 'hub-mentor-chip');
    expect(chip.top, closeTo(nameOf(tester).bottom + 4, 0.5), reason: 'the chip under the name');
    oneUnderTheOther(tester, ['hub-manage-availability', 'hub-edit-mentor-profile'], top: chip.bottom + 10);
  });

  testWidgets('a member on both sides: under their chips, Find a Mentor over Edit Mentor Profile in the column', (
    tester,
  ) async {
    await pumpCard(tester, hubHeaderFacts(mentor: listed, mentee: true, mentorCount: 1));
    final (mentorChip, menteeChip) = (rectOf(tester, 'hub-mentor-chip'), rectOf(tester, 'hub-mentee-chip'));
    final chipsFoot = mentorChip.bottom > menteeChip.bottom ? mentorChip.bottom : menteeChip.bottom;
    oneUnderTheOther(tester, ['hub-find-mentor', 'hub-edit-mentor-profile'], top: chipsFoot + 10);
  });
}
