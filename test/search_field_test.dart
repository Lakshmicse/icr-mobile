import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/search_field.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'helpers/fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('typed text sits in the middle of the box, as the hint does', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: IcrSearchField(controller: controller, height: 40, onSubmitted: (_) {}),
            ),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(IcrSearchField));
    final hint = tester.getRect(find.text('Search jobs, courses, partners...'));
    expect((hint.center.dy - box.center.dy).abs(), lessThan(1.5));

    controller.text = 'Srikanth';
    await tester.pump();
    final typed = tester.getRect(find.byType(EditableText));
    expect(find.text('Srikanth'), findsOneWidget);
    // The clear button is on show, and the text has not moved up to make room for it.
    expect((typed.center.dy - box.center.dy).abs(), lessThan(1.5));
  });

  Future<Rect> pumpBox(WidgetTester tester, TextEditingController controller, {Widget? trailing}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: IcrSearchField(
                controller: controller,
                height: 40,
                hint: 'Name, company, domain or topic',
                trailing: trailing,
                onSubmitted: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    return tester.getRect(find.byType(IcrSearchField));
  }

  testWidgets('the clear cross sits 25 dp in from the right edge, as the kit draws it, its tap target kept', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'chiller');
    addTearDown(controller.dispose);
    final box = await pumpBox(tester, controller);
    final cross = tester.getRect(find.byIcon(LucideIcons.x));
    // kit.css .sfield-clear: a 28 dp slot 10 dp in from the border, so its middle is 14 + 10 + 1 dp from the edge.
    expect(box.right - cross.center.dx, moreOrLessEquals(25, epsilon: 0.5));
    expect(tester.getSize(find.byType(IconButton)).width, greaterThanOrEqualTo(48), reason: 'a full tap target');

    // A tap near the edge still reaches it.
    await tester.tapAt(Offset(box.right - 4, box.center.dy));
    await tester.pump();
    expect(controller.text, isEmpty);
  });

  testWidgets('without words, and before a trailing glyph, the right end keeps its 10 dp', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var box = await pumpBox(tester, controller);
    expect(box.right - tester.getRect(find.byType(EditableText)).right, moreOrLessEquals(11, epsilon: 0.5));

    controller.text = 'chiller';
    const glyph = ValueKey('trailing-glyph');
    box = await pumpBox(tester, controller, trailing: const SizedBox(key: glyph, width: 20, height: 20));
    expect(box.right - tester.getRect(find.byKey(glyph)).right, moreOrLessEquals(11, epsilon: 0.5));
  });
}
