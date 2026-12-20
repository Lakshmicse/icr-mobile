import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_mentees_tab.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';

import 'helpers/fonts.dart';
import 'helpers/mentor_side_world.dart';

/// R2-4 (second device check, 10 Dec 2026): the head of Mentor Engagements › Mentees counted "1 active" in lower case
/// beside "Soonest Session First", while the Overview's Mentees heading on the same page reads "1 Active" and the
/// app's labels are Title Case. The count reads "1 Active", "3 Active · 1 Paused".
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();
  final repo = MentorDeskRepository(api: FakeApi({}).client()).mentoring;

  MenteeRowData row(String id, {String status = 'ACTIVE'}) => MenteeRowData(
    pairing: repo.pairingFrom(pairingJson2(id, mentee: Cast.pooja, status: status)),
    now: designNow,
  );

  group('the count at the head of Mentees', () {
    test('"1 Active", as the Overview\'s Mentees heading counts', () {
      expect(MenteeRows(live: [row('p-1')]).countLine, '1 Active');
    });

    test('"3 Active · 1 Paused"; a part with none is left out; no line with nobody', () {
      expect(
        MenteeRows(
          live: [
            row('p-1'),
            row('p-2'),
            row('p-3'),
            row('p-4', status: 'PAUSED'),
          ],
        ).countLine,
        '3 Active · 1 Paused',
      );
      expect(MenteeRows(live: [row('p-4', status: 'PAUSED')]).countLine, '1 Paused');
      expect(const MenteeRows().countLine, isNull);
    });

    testWidgets('on the page: "3 Active · 1 Paused" beside "Soonest Session First"', (tester) async {
      await pumpEngagements(tester, tab: MentorTab.mentees);
      expect(find.text('3 Active · 1 Paused'), findsOneWidget);
      expect(find.text('3 active · 1 paused'), findsNothing);
      expect(find.text('Soonest Session First'), findsOneWidget);
    });

    testWidgets('one mentee, as on the device: "1 Active"', (tester) async {
      final w = MentorWorld()..roster = [MentorWorld().roster.first];
      await pumpEngagements(tester, world: w, tab: MentorTab.mentees);
      expect(find.text('1 Active'), findsOneWidget);
      expect(find.text('1 active'), findsNothing);
    });
  });
}
