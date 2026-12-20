// Fix round 4, H2 (11 Dec 2026): My Mentoring's Settings from the second emulator check of 10 Dec (R2-7). The last
// section, How Mentees Find You, draws no rule of its own: the pinned Save Settings bar draws its own hairline, and the
// two read as a double line. Every other section keeps its rule. Only ICR's test personas.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/mentor_settings_world.dart';
import 'helpers/mentoring_cast.dart';

Rect _rectOf(Element e) {
  final box = e.renderObject! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Every hairline drawn under [of].
List<Rect> _rulesUnder(Finder of) => [
  for (final e in find.descendant(of: of, matching: find.byType(Divider), skipOffstage: false).evaluate()) _rectOf(e),
];

void main() {
  useDesignClock();

  group('R2-7: no rule on the last Settings section above the pinned Save Settings', () {
    testWidgets("How Mentees Find You ends without a hairline: the one rule over Save Settings is the bar's", (
      tester,
    ) async {
      await pumpSettings(tester, SettingsWorld(), height: 700);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -8000));
      await tester.pumpAndSettle();
      final last = find.byKey(const ValueKey('settings-find'));
      expect(last.hitTestable(), findsOne, reason: 'scrolled to the end');
      expect(_rulesUnder(last), isEmpty, reason: 'the last section draws no rule of its own');
      // Between the last words of the tab and Save Settings, one hairline: the pinned bar's.
      final words = tester.getRect(find.text('See How You Appear')).bottom;
      final bar = tester.getRect(find.byKey(const ValueKey('settings-save-bar'))).top;
      final between = [
        for (final r in _rulesUnder(find.byType(Scaffold)))
          if (r.top >= words - 0.5 && r.bottom <= bar + 0.5) r,
      ];
      expect(between, [tester.getRect(find.byKey(const ValueKey('settings-save-rule')))]);
    });

    testWidgets('every other section and card keeps the hairline at its foot', (tester) async {
      await pumpSettings(tester, SettingsWorld());
      for (final key in [
        'settings-how',
        'settings-scheduling',
        'settings-availability',
        'settings-group',
        'settings-listing',
        'settings-strength',
        'settings-conduct',
      ]) {
        final f = find.byKey(ValueKey(key));
        expect(f, findsOneWidget, reason: key);
        final foot = tester.getRect(f).bottom;
        expect(
          _rulesUnder(f).where((r) => (r.bottom - foot).abs() < 0.5),
          hasLength(1),
          reason: '$key ends with its hairline',
        );
      }
    });
  });
}
