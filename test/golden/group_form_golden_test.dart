@Tags(['golden'])
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/form/group_form_screen.dart';
import 'package:icr_mobile/features/groups/form/image_editor_screen.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';

import '../helpers/fonts.dart';
import '../helpers/groups_harness.dart';
import '../helpers/li_phone.dart';

/// The create and edit form and the picture editor (GROUPS.md §2.18-2.19) on LinkedIn's reference phone (1080 x 2400
/// px at 2.625 px per dp, a 24 dp status bar and a 24 dp gesture bar), so the form's goldens lie over LinkedIn's
/// `li/groups/g12-create.png` and `g12-create-private.png`. The two long ones (`group_form_filled.png`,
/// `group_form_edit.png`) are drawn on a taller screen that holds the whole form. Pictures are the app's own demo
/// pictures; nothing of the captures is used. Refresh with
/// `flutter test --update-goldens --tags golden test/golden/group_form_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  testWidgets('group_form_create: the empty create form, as g12-create', (tester) async {
    await _pumpForm(tester);
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/group_form_create.png'));
  });

  testWidgets('group_form_private: Private chosen, scrolled as g12-create-private', (tester) async {
    await _pumpForm(tester);
    await tester.tap(find.byKey(const ValueKey('form-type:private')));
    await tester.pumpAndSettle();
    // g12-create-private is scrolled so the "Add Industry" chip's touch box ends at the toolbar's foot.
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(438.8);
    await tester.pumpAndSettle();
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/group_form_private.png'));
  });

  testWidgets('group_form_filled: every field filled in, the whole form', (tester) async {
    await _pumpForm(tester, tall: 1560);
    await tester.enterText(_field('form-name'), 'Chennai Facility Leads');
    await tester.enterText(
      _field('form-description'),
      'Facility leads across Chennai: vendors, audits and handovers. Bring a question, leave with three answers and '
      'a contact who has solved it before.',
    );
    for (final key in ['FM_SERVICES', 'HEALTHCARE', 'DATA_CENTRE']) {
      await tester.tap(find.byKey(const ValueKey('form-industry-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('form-industry-option:$key')));
      await tester.pumpAndSettle();
    }
    await tester.enterText(_field('form-location'), 'Chennai, Tamil Nadu');
    await tester.enterText(_field('form-rules'), 'Be kind. No selling in posts.\nShare what worked, and what did not.');
    await tester.tap(find.byKey(const ValueKey('form-post-approval')));
    await tester.enterText(_field('form-topics'), 'hvac, audits, esg');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/group_form_filled.png'));
  });

  testWidgets(
    "group_form_edit: an owner's private group, its pictures, the type fixed, Delete this group at its foot",
    (tester) async {
      // The whole form: 1,680 dp, and 72 for the foot's "Delete this group" (24 dp under the topics, a 48 dp target).
      await _pumpForm(tester, editing: _ownersGroup(), tall: 1752);
      await expectLater(await _shot(tester), matchesGoldenFile('goldens/group_form_edit.png'));
    },
  );

  _shadowed('group_editor_crop: the banner on the Crop tab', (tester) async {
    await _pumpEditor(tester, 'assets/images/demo/post_control_room.jpg', GroupPicturePurpose.cover);
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/group_editor_crop.png'));
  });

  _shadowed('group_editor_filter: the logo on the Filter tab, Studio chosen', (tester) async {
    await _pumpEditor(tester, 'assets/images/demo/post_rooftop_hvac.jpg', GroupPicturePurpose.logo);
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('editor-filter:studio')));
    await tester.pumpAndSettle();
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/group_editor_filter.png'));
  });

  _shadowed('group_editor_adjust: the banner on the Adjust tab, every slider moved', (tester) async {
    await _pumpEditor(tester, 'assets/images/demo/post_control_room.jpg', GroupPicturePurpose.cover);
    await tester.tap(find.text('Adjust'));
    await tester.pumpAndSettle();
    for (final (id, value) in [('brightness', 20.0), ('contrast', 10.0), ('saturation', -30.0), ('vignette', 40.0)]) {
      final slider = find.descendant(of: find.byKey(ValueKey('editor-adjust:$id')), matching: find.byType(Slider));
      tester.widget<Slider>(slider).onChanged!(value);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/group_editor_adjust.png'));
  });
}

const _frame = ValueKey('frame');

/// A golden drawn with real shadows (the Apply pill's): flutter_test draws every shadow hard-edged unless told
/// otherwise, and the flag is put back before the test ends, as the framework checks.
void _shadowed(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

Finder _field(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextField));

/// The reference phone, its status and gesture bars the view's padding (63 px each); [tall] dp for a page longer than
/// a screen.
void _phone(WidgetTester tester, {double? tall}) {
  useLinkedInPhone(tester);
  if (tall != null) tester.view.physicalSize = Size(liPhonePixels.width, tall * LiLook.refDpr);
  tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
  tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
}

/// The form in the app's scopes over a fake API with a few of ICR's cities.
Future<void> _pumpForm(WidgetTester tester, {GroupDetail? editing, double? tall}) async {
  _phone(tester, tall: tall);
  final api = groupsApi({
    'GET /locations/cities': (_) => [
      {
        'id': 'c1',
        'name': 'Chennai',
        'state': {'name': 'Tamil Nadu'},
      },
    ],
  });
  final timeline = groupsTimelineController(api);
  final groups = groupsControllerOn(api, timeline: timeline);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: groupsApp(timeline, groups, GroupFormScreen(editing: editing)),
    ),
  );
  await settleGroups(tester);
  await _precache(tester);
}

/// The editor on a bundled picture, decoded (the decode needs the real event loop).
Future<void> _pumpEditor(WidgetTester tester, String asset, GroupPicturePurpose purpose) async {
  _phone(tester);
  final data = await rootBundle.load(asset);
  final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final api = groupsApi(const {});
  final timeline = groupsTimelineController(api);
  final groups = groupsControllerOn(api, timeline: timeline);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: groupsApp(
        timeline,
        groups,
        GroupPictureEditorScreen(source: Uint8List.fromList(bytes), fileName: asset.split('/').last, purpose: purpose),
      ),
    ),
  );
  for (var i = 0; i < 40 && find.byType(RawImage).evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pump();
  }
  expect(find.byType(RawImage), findsWidgets);
  await tester.pumpAndSettle();
}

/// An owner's private, listed group with a cover and a logo (the app's demo pictures).
GroupDetail _ownersGroup() => const GroupDetail(
  id: 'g-edit',
  slug: 'facility-heads-bengaluru',
  name: 'Facility Heads Bengaluru',
  description:
      'For people who run facilities across Bengaluru: hard and soft services, vendors, audits and the odd 2 a.m. '
      'chiller call.',
  coverPath: '/uploads/demo-cover.jpg',
  cover: FeedPicture.asset('assets/images/demo/post_control_room.jpg'),
  logoPath: '/uploads/demo-logo.jpg',
  logo: FeedPicture.asset('assets/images/demo/post_rooftop_hvac.jpg'),
  visibility: GroupVisibility.private,
  topics: ['hvac', 'audits'],
  industries: ['FM_SERVICES', 'CORPORATE_OCCUPIER'],
  location: 'Bengaluru, Karnataka',
  memberCount: 12,
  joinApproval: GroupJoinApproval.admin,
  viewerRole: GroupRole.owner,
  viewerStatus: GroupStanding.active,
  rules: 'Be kind. No selling in posts. Share what worked and what did not.',
  postApproval: true,
  memberInvites: true,
  viewer: GroupViewer(
    role: GroupRole.owner,
    status: GroupStanding.active,
    canReadPosts: true,
    canPost: true,
    canSeeMembers: true,
    canInvite: true,
    canManage: true,
    canAdminister: true,
  ),
);

Future<void> _precache(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pumpAndSettle();
}

/// The frame at the reference density (1080 px wide), so the file can be laid over a capture.
Future<ui.Image> _shot(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_frame));
  late ui.Image image;
  await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
  return image;
}
