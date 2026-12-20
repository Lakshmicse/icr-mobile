// GROUPS.md §2.12, §2.0: the invite page's title on LinkedIn's reference phone. "Invite people" takes the toolbar
// title's 20.4/500 but keeps its own baseline; its "I" inks over rows 182-219 px, on m09's foot (the 20 sp title stood
// there, and the phone drew it at 183-219, d15). The app's fonts are loaded, so the words are drawn as on the phone.
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/people/invite_screen.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';

import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart';
import 'helpers/li_phone.dart';

const _fh = facilityHeadsSlug;
const _json = GroupJson(apiBase: 'http://api.test/api/v1');
const _frame = ValueKey('frame');

void main() {
  setUpAll(loadAppFonts);

  testWidgets('"Invite people" is 20.4/500 #191919 from x 72, its "I" inked over rows 182-219 px as on m09', (
    tester,
  ) async {
    useLinkedInPhone(tester);
    // A 24 dp status bar and a 24 dp gesture bar, as on the phone the captures were taken on.
    tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
    tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
    final api = groupsApi({
      'GET /groups/$_fh/invite-candidates': (_) => groupsPageJson(const []),
      'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
    });
    final timeline = groupsTimelineController(api);
    final groups = groupsControllerOn(api, timeline: timeline);
    late BuildContext home;
    await tester.pumpWidget(
      RepaintBoundary(
        key: _frame,
        child: groupsApp(
          timeline,
          groups,
          Builder(
            builder: (context) {
              home = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    unawaited(openGroupInvite(home, _json.detail(groupsMap('group-owner-private.json'))));
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 16));
    }
    // The page's way in.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    final title = find.text('Invite people');
    final style = tester.widget<Text>(title).style!;
    expect((style.fontSize, style.fontWeight, style.color), (20.4, FontWeight.w500, const Color(0xFF191919)));
    expect(tester.getTopLeft(title).dx, closeTo(LiLook.groupToolbarTitleLeft, 0.01));
    // The "I" alone (the "n" after it starts past x 202 px): its pixels at least half inked over white.
    final ink = await _inkBox(tester, const Rect.fromLTRB(180, 150, 202, 260), 140);
    expect((ink.top.toInt(), ink.bottom.toInt()), (182, 219), reason: "m09's \"I\" of \"Invite people\"");
  });
}

/// The box of [region]'s pixels (device pixels of the frame) whose red is at most [darkest]: the ink of dark words.
Future<Rect> _inkBox(WidgetTester tester, Rect region, int darkest) async {
  final render = tester.renderObject<RenderRepaintBoundary>(find.byKey(_frame));
  late ByteData bytes;
  late int width;
  await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: LiLook.refDpr);
    width = image.width;
    bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
  });
  var left = 1 << 30, top = 1 << 30, right = -1, bottom = -1;
  for (var y = region.top.toInt(); y < region.bottom.toInt(); y++) {
    for (var x = region.left.toInt(); x < region.right.toInt(); x++) {
      final i = (y * width + x) * 4;
      if (bytes.getUint8(i + 3) < 255 || bytes.getUint8(i) > darkest) continue;
      if (x < left) left = x;
      if (x > right) right = x;
      if (y < top) top = y;
      if (y > bottom) bottom = y;
    }
  }
  return Rect.fromLTRB(left.toDouble(), top.toDouble(), right.toDouble(), bottom.toDouble());
}
