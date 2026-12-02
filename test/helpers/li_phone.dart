import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';

/// LinkedIn's reference phone, the one every timeline capture was taken on (HOME_TIMELINE.md §4): 1080 x 2400 px at
/// 420 dpi, i.e. 2.625 px per dp, which makes the screen 411.43 x 914.29 dp; text at scale 1. A golden pumped on it
/// lines up pixel for pixel with the emulator's captures (`li/*.png`). Everything is put back after the test.
const liPhonePixels = Size(1080, 2400);

/// The same screen in dp.
const liPhoneSize = Size(1080 / LiLook.refDpr, 2400 / LiLook.refDpr);

void useLinkedInPhone(WidgetTester tester) {
  tester.view.physicalSize = liPhonePixels;
  tester.view.devicePixelRatio = LiLook.refDpr;
  tester.platformDispatcher.textScaleFactorTestValue = 1;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}
