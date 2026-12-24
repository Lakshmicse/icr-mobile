/// The picture editor in a widget test (owner, 24 Dec 2026: every picture the app uploads opens it first). The editor
/// decodes and draws its picture for real, which a widget test's fake clock never finishes, so these let that work run
/// a frame at a time.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lets real work (the editor decoding or drawing its picture, an upload through a fake API) finish, a frame at a time,
/// until [done].
Future<void> settleReal(WidgetTester tester, bool Function() done, {int tries = 150}) async {
  for (var i = 0; i < tries && !done(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(done(), isTrue, reason: 'the real work did not finish');
  await tester.pump(const Duration(seconds: 1));
}

/// The picture editor is open, alone, with its picture drawn on the stage. An editor on its way out is not one: right
/// after Back it is still on screen for a frame, alone and drawn, before the next one (files chosen together) opens.
bool pictureEditorReady() {
  final editors = find.byKey(const ValueKey('image-editor')).evaluate().toList();
  if (editors.length != 1 || !(ModalRoute.of(editors.single)?.isCurrent ?? true)) return false;
  return find
      .descendant(of: find.byKey(const ValueKey('editor-stage')), matching: find.byType(RawImage))
      .evaluate()
      .isNotEmpty;
}

/// Waits for the picture editor and presses [button]: Apply by default, or `editor-back` / `editor-close`.
Future<void> answerPictureEditor(WidgetTester tester, {String button = 'editor-apply'}) async {
  await settleReal(tester, pictureEditorReady);
  await tester.tap(find.byKey(ValueKey(button)));
  await tester.pump();
}
