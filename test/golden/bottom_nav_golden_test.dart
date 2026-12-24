@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart';
import 'package:icr_mobile/features/shell/nav_web_icons.dart';
import '../helpers/fonts.dart';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    // The bar's icons are parsed off the main isolate, which the fake clock never waits for.
    await NavWebIcon.precache();
  });

  testWidgets('all six bottom bar selections at phone width', (tester) async {
    const width = 390.0;
    tester.view.physicalSize = const Size(width * 3, IcrBottomNav.height * 6 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final one = ValueNotifier(3);
    final many = ValueNotifier(12);
    addTearDown(one.dispose);
    addTearDown(many.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: Material(
          child: RepaintBoundary(
            key: const Key('all-bars'),
            child: Column(
              children: [
                for (final tab in IcrBottomNav.tabs)
                  IcrBottomNav(
                    current: tab,
                    onSelect: (_) {},
                    networkBadge: tab == AppTab.network
                        ? one
                        : tab == AppTab.home
                        ? many
                        : null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('all-bars')));
    final image = await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
    addTearDown(image.dispose);
    await expectLater(image, matchesGoldenFile('goldens/bottom_nav_states.png'));
  });
}
