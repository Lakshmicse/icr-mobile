// Create a new group, Edit group and the picture editor (GROUPS.md §2.18-2.19): every control, the route, query and
// body it sends (`POST /groups`, `PATCH /groups/:slug` with only what changed, never `visibility`, never null,
// `POST /uploads?purpose=group-cover|group-logo`), what the screen shows after the answer and after a refusal. The
// real controllers run over the real repositories on a fake API (settlement S5); the phone's picture chooser is a
// [GroupFormEnvironment] handing in pictures made here.
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart' show FormData;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/form/group_form_screen.dart';
import 'package:icr_mobile/features/picture_editor/image_edit.dart' show sniffImageType;
import 'package:icr_mobile/features/groups/form/image_editor_screen.dart';
import 'package:icr_mobile/features/picture_editor/image_render.dart' show premultiplyRgba;
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_scope.dart';
import 'package:icr_mobile/features/groups/manage/manage_screen.dart' show openGroupManage;
import 'package:icr_mobile/features/timeline/look/li_group_kit.dart';
import 'package:provider/provider.dart';

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart';

const _ownerSlug = 'facility-heads-check-mwswohea';

/// A PNG of [width] × [height] whose pixel (x, y) is [pixel] (straight RGBA). Run inside `runAsync`.
Future<Uint8List> _png(int width, int height, List<int> Function(int x, int y) pixel) async {
  final rgba = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      rgba.setRange((y * width + x) * 4, (y * width + x) * 4 + 4, pixel(x, y));
    }
  }
  premultiplyRgba(rgba);
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, width, height, ui.PixelFormat.rgba8888, done.complete);
  final image = await done.future;
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// A picture file's size and one pixel (straight RGBA). Run inside `runAsync`.
Future<({int width, int height, List<int> Function(int x, int y) at})> _read(Uint8List file) async {
  final codec = await ui.instantiateImageCodec(file);
  final frame = await codec.getNextFrame();
  codec.dispose();
  final image = frame.image;
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer.asUint8List();
  final width = image.width;
  final height = image.height;
  image.dispose();
  return (
    width: width,
    height: height,
    at: (int x, int y) => data.sublist((y * width + x) * 4, (y * width + x) * 4 + 4).toList(),
  );
}

/// The phone, as the form's tests see it: pictures queued to be chosen, and the group's own pictures read back.
class _Phone {
  final picks = <GroupPictureFile?>[];
  final loads = <FeedPicture>[];
  Uint8List? loaded;

  late final environment = GroupFormEnvironment(
    pickPicture: () async => picks.isEmpty ? null : picks.removeAt(0),
    loadPicture: (context, picture) async {
      loads.add(picture);
      return loaded;
    },
  );
}

/// A tall phone at the reference density, so the whole form is on screen without scrolling.
void _tallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 6400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

class _World {
  _World(this.api, this.groups, this.spy, this.phone);

  final FakeApi api;
  final GroupsController groups;
  final GroupsNavSpy spy;
  final _Phone phone;

  /// What the form (or the editor) opened from the launcher answered, once it closed.
  Object? answer;
  bool answered = false;
}

var _uploads = 0;

Map<String, ApiHandler> _routes() => {
  'GET /locations/cities': (_) => [
    for (final (id, name, state) in [
      ('c1', 'Pune', 'Maharashtra'),
      ('c2', 'Bengaluru', 'Karnataka'),
      ('c3', 'Kanpur', 'Uttar Pradesh'),
      ('c4', 'Chennai', 'Tamil Nadu'),
    ])
      {
        'id': id,
        'name': name,
        'state': {'name': state},
      },
  ],
  'POST /groups': (_) => ApiReply(201, groupsWritten('create.json')),
  'PATCH /groups/$_ownerSlug': (_) => groupsWritten('update.json'),
  'POST /uploads': (_) => ApiReply(201, {
    'url': '/uploads/new-${++_uploads}.png',
    'name': 'picture.png',
    'size': 1024,
    'mimeType': 'image/png',
  }),
};

/// The app's scopes with a launcher that opens the form ([editing] for Edit group) or, with [editor], the picture
/// editor on [editor]'s bytes; the launcher's own future is kept in the world's [_World.answer].
Future<_World> _pump(
  WidgetTester tester, {
  GroupDetail? editing,
  Map<String, ApiHandler> routes = const {},
  ({Uint8List source, String name, GroupPicturePurpose purpose})? editor,
  bool open = true,
}) async {
  _tallPhone(tester);
  _uploads = 0;
  final api = groupsApi({..._routes(), ...routes});
  final timeline = groupsTimelineController(api);
  final groups = groupsControllerOn(api, timeline: timeline);
  final world = _World(api, groups, GroupsNavSpy(), _Phone());
  // A fresh app: a test that opens a second page starts from an empty navigator.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    groupsApp(
      timeline,
      groups,
      Provider<GroupFormEnvironment>.value(
        value: world.phone.environment,
        child: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async {
                final asked = editor;
                world.answer = asked == null
                    ? await openGroupForm(context, editing: editing)
                    : await openGroupPictureEditor(
                        context,
                        source: asked.source,
                        fileName: asked.name,
                        purpose: asked.purpose,
                      );
                world.answered = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
      nav: world.spy.nav,
    ),
  );
  if (open) {
    await tester.tap(find.text('open'));
    await tester.pump();
    if (editor == null) {
      await settleGroups(tester);
    } else {
      // The editor turns a spinner while it opens its picture: no settling, the route's way in only.
      await tester.pump(const Duration(milliseconds: 400));
    }
  }
  return world;
}

/// Lets work that needs the real event loop (decoding and drawing pictures, an isolate, the fake API) finish, a
/// frame at a time, until [done].
Future<void> _settleReal(WidgetTester tester, bool Function() done, {int tries = 150}) async {
  for (var i = 0; i < tries && !done(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    // A frame's worth of the clock, so routes and spinners move on too.
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(done(), isTrue, reason: 'the real work did not finish');
  // Whatever page came or went finishes its way in or out (the theme's page transition runs 800 ms).
  await tester.pump(const Duration(seconds: 1));
}

/// The editor has decoded its picture and drawn it on the stage.
bool _editorReady() => find
    .descendant(of: find.byKey(const ValueKey('editor-stage')), matching: find.byType(RawImage))
    .evaluate()
    .isNotEmpty;

/// The editor has closed, its page gone.
bool _editorGone() => find.byKey(const ValueKey('image-editor'), skipOffstage: false).evaluate().isEmpty;

/// No spinner is turning (a pencil's upload is done).
bool _still() => find.byType(CircularProgressIndicator).evaluate().isEmpty;

Finder _field(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextField));

LiToolbarAction _submit(WidgetTester tester) => tester.widget<LiToolbarAction>(
  find.descendant(of: find.byKey(const ValueKey('form-submit')), matching: find.byType(LiToolbarAction)),
);

Future<void> _fillRequired(WidgetTester tester, {String name = 'Chennai Facility Leads'}) async {
  await tester.enterText(_field('form-name'), name);
  await tester.enterText(_field('form-description'), 'Facility leads across Chennai: vendors, audits and handovers.');
  await tester.pump();
}

Future<void> _tapSubmit(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('form-submit')));
  await tester.pump();
  await settleGroups(tester);
}

/// The owner's private group of the live samples (no pictures), as the API maps it.
GroupDetail _ownersPage() =>
    const GroupJson(apiBase: 'http://api.test/api/v1').detail(groupsMap('group-owner-private.json'));

/// An owner's group with a cover and a logo (bundled pictures, so nothing is fetched).
GroupDetail _ownersPageWithPictures() {
  final page = _ownersPage();
  return GroupDetail(
    id: page.id,
    slug: page.slug,
    name: page.name,
    description: page.description,
    coverPath: '/uploads/old-cover.png',
    cover: const FeedPicture.asset('assets/images/demo/councils/cover_cxo.png'),
    logoPath: '/uploads/old-logo.png',
    logo: const FeedPicture.asset('assets/images/demo/councils/cover_legal.png'),
    visibility: page.visibility,
    listed: page.listed,
    topics: page.topics,
    industries: page.industries,
    location: page.location,
    memberCount: page.memberCount,
    joinApproval: page.joinApproval,
    viewerRole: page.viewerRole,
    viewerStatus: page.viewerStatus,
    rules: page.rules,
    postApproval: page.postApproval,
    memberInvites: page.memberInvites,
    viewer: page.viewer,
  );
}

/// No value of [body] is null, and none is the group's type.
void _expectNoNullsNoType(Map<String, dynamic> body) {
  expect(body.containsKey('visibility'), isFalse, reason: 'an edit never sends the type');
  for (final entry in body.entries) {
    expect(entry.value, isNotNull, reason: '${entry.key} sent as null');
  }
}

void main() {
  setUpAll(loadAppFonts);

  group('Create a new group', () {
    testWidgets("opens empty in LinkedIn's frame with ICR's words; Create waits for a name of 3 and a description", (
      tester,
    ) async {
      final world = await _pump(tester);
      for (final words in [
        'Create a new group',
        'Create',
        '* Indicates required',
        'Group name *',
        'Name your group',
        'About this group *',
        'What is the purpose of your group?',
        'Industry (up to 3)',
        'Add Industry',
        'Location',
        'Add a location to your group',
        'Rules',
        'Set the tone and expectations of your group',
        'Group type *',
        'Public',
        'Anyone, on or off ICR, can see posts in the group. The group appears in search results and suggestions, and '
            'anyone can join at once.',
        'Private',
        'Only group members can see posts in the group. People ask to join, or are invited.',
        'Group type can’t be changed once it’s created.',
        'Discoverability',
        'Public groups always appear in search results and suggestions.',
        'Permissions',
        'Allow members to invite people',
        'Group members can invite anyone on ICR to the group. When off, only owners and managers can invite.',
        'Require new posts to be reviewed by admins',
        'Members’ posts will require admin approval within 14 days before they become visible to others.',
        'Topics (up to 5)',
        'Up to 5, separated by commas. For example: hvac, esg, workplace.',
        '0/100',
        '0/2,000',
        '0/120',
        '0/4,000',
      ]) {
        expect(find.text(words), findsWidgets, reason: words);
      }
      expect(find.bySemanticsLabel('Group background'), findsOneWidget);
      expect(find.bySemanticsLabel('Upload a background image'), findsOneWidget);
      expect(find.bySemanticsLabel('Group logo image is not set'), findsOneWidget);
      expect(find.bySemanticsLabel('Upload a group logo'), findsOneWidget);
      expect(find.bySemanticsLabel('Group type required'), findsOneWidget);
      expect(find.bySemanticsLabel('Create group'), findsOneWidget);
      // A new group starts public, listed, members' invites on and new posts reviewed.
      expect(tester.widget<LiRadioOption>(find.byKey(const ValueKey('form-type:public'))).selected, isTrue);
      expect(tester.widget<LiCheckOption>(find.byKey(const ValueKey('form-member-invites'))).value, isTrue);
      expect(tester.widget<LiCheckOption>(find.byKey(const ValueKey('form-post-approval'))).value, isTrue);

      expect(_submit(tester).onTap, isNull);
      await tester.enterText(_field('form-name'), '  Ab ');
      await tester.enterText(_field('form-description'), 'What it is for.');
      await tester.pump();
      expect(_submit(tester).onTap, isNull, reason: 'two characters once trimmed');
      await tester.enterText(_field('form-name'), 'Abc');
      await tester.enterText(_field('form-description'), '   ');
      await tester.pump();
      expect(_submit(tester).onTap, isNull, reason: 'a blank description');
      await tester.enterText(_field('form-description'), 'What it is for.');
      await tester.pump();
      expect(_submit(tester).onTap, isNotNull);
      expect(world.api.count('POST /groups'), 0);
    });

    testWidgets('says what is wrong with the name and the description once each is left', (tester) async {
      await _pump(tester);
      await tester.enterText(_field('form-name'), 'Ab');
      await tester.pump();
      expect(find.text('Use at least 3 characters.'), findsNothing, reason: 'not while it is being typed');
      await tester.tap(_field('form-description'));
      await tester.pump();
      expect(find.text('Use at least 3 characters.'), findsOneWidget);
      expect(find.text('Say what the group is for.'), findsNothing);
      await tester.tap(_field('form-rules'));
      await tester.pump();
      expect(find.text('Say what the group is for.'), findsOneWidget);
      await tester.enterText(_field('form-name'), 'Abc');
      await tester.enterText(_field('form-description'), 'For site heads.');
      await tester.pump();
      expect(find.text('Use at least 3 characters.'), findsNothing);
      expect(find.text('Say what the group is for.'), findsNothing);
    });

    testWidgets("sends only what was filled in and gives way to the new group's page", (tester) async {
      final world = await _pump(tester);
      await _fillRequired(tester, name: '  Chennai   Facility Leads ');
      await _tapSubmit(tester);
      expect(world.api.count('POST /groups'), 1);
      expect(world.api.last('POST /groups').json, {
        'name': 'Chennai Facility Leads',
        'description': 'Facility leads across Chennai: vendors, audits and handovers.',
        'visibility': 'PUBLIC',
        'listed': true,
        'postApproval': true,
        'memberInvites': true,
        'industries': <Object>[],
        'topics': <Object>[],
      });
      final opened = world.spy.of('group').single as ({String slug, GroupSummary? seed, Object? tab, bool replace});
      expect(opened.slug, 'chennai-facility-leads-5d2e9a');
      expect(opened.seed?.name, 'Chennai Facility Leads');
      expect(opened.replace, isTrue);
      // The creator is the owner, and the group is the controller's.
      expect(world.groups.viewOf('chennai-facility-leads-5d2e9a').group?.viewerRole, GroupRole.owner);
    });

    testWidgets('sends every field it was given: industries, a city, rules, a private unlisted type, the permissions '
        'and the topics as the API keeps them', (tester) async {
      final world = await _pump(tester);
      await _fillRequired(tester);
      for (final key in ['FM_SERVICES', 'HEALTHCARE']) {
        await tester.tap(find.byKey(const ValueKey('form-industry-add')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('form-industry-option:$key')));
        await tester.pumpAndSettle();
      }
      await tester.tap(_field('form-location'));
      await tester.enterText(_field('form-location'), 'pun');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('form-location-option:0')));
      await tester.pump();
      await tester.enterText(_field('form-rules'), '  Be kind. No selling in posts. ');
      await tester.tap(find.byKey(const ValueKey('form-type:private')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('form-listed:unlisted')));
      await tester.tap(find.byKey(const ValueKey('form-member-invites')));
      await tester.tap(find.byKey(const ValueKey('form-post-approval')));
      await tester.enterText(_field('form-topics'), '#HVAC, esg ,  Audits,, esg');
      await tester.pump();
      await _tapSubmit(tester);
      expect(world.api.last('POST /groups').json, {
        'name': 'Chennai Facility Leads',
        'description': 'Facility leads across Chennai: vendors, audits and handovers.',
        'visibility': 'PRIVATE',
        'listed': false,
        'postApproval': false,
        'memberInvites': false,
        'industries': ['FM_SERVICES', 'HEALTHCARE'],
        'topics': ['hvac', 'esg', 'audits'],
        'rules': 'Be kind. No selling in posts.',
        'location': 'Pune, Maharashtra',
      });
    });

    testWidgets('a public group is always listed, whatever was chosen while it was private', (tester) async {
      final world = await _pump(tester);
      await _fillRequired(tester);
      await tester.tap(find.byKey(const ValueKey('form-type:private')));
      await tester.pump();
      expect(find.text('Discoverability *'), findsOneWidget);
      expect(find.bySemanticsLabel('Group discoverability required'), findsOneWidget);
      expect(
        find.text(
          "Group members can invite anyone on ICR to the group. All requests to join will still require a manager's "
          'approval.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('form-listed:unlisted')));
      await tester.tap(find.byKey(const ValueKey('form-type:public')));
      await tester.pump();
      expect(find.byKey(const ValueKey('form-listed:unlisted')), findsNothing);
      await _tapSubmit(tester);
      expect(world.api.last('POST /groups').json['listed'], isTrue);
      expect(world.api.last('POST /groups').json['visibility'], 'PUBLIC');
    });

    testWidgets('holds the industries to three, from the sheet of those not chosen, and the topics to five', (
      tester,
    ) async {
      await _pump(tester);
      await _fillRequired(tester);
      for (final key in ['CRE_SERVICES', 'DATA_CENTRE', 'BFSI']) {
        await tester.tap(find.byKey(const ValueKey('form-industry-add')));
        await tester.pumpAndSettle();
        // A chosen industry is not offered again.
        expect(
          find.byKey(const ValueKey('form-industry-option:CRE_SERVICES')),
          key == 'CRE_SERVICES' ? findsOneWidget : findsNothing,
        );
        await tester.tap(find.byKey(ValueKey('form-industry-option:$key')));
        await tester.pumpAndSettle();
      }
      expect(find.text('Commercial real estate services'), findsOneWidget);
      expect(find.text('Banking & financial services'), findsOneWidget);
      expect(find.byKey(const ValueKey('form-industry-add')), findsNothing);
      expect(find.bySemanticsLabel('Remove Data centres'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('form-industry:DATA_CENTRE')));
      await tester.pump();
      expect(find.text('Data centres'), findsNothing);
      expect(find.byKey(const ValueKey('form-industry-add')), findsOneWidget);

      await tester.enterText(_field('form-topics'), 'a, b, c, d, e');
      await tester.pump();
      expect(find.text('Choose up to 5 topics.'), findsNothing);
      expect(_submit(tester).onTap, isNotNull);
      await tester.enterText(_field('form-topics'), 'a, b, c, d, e, f');
      await tester.pump();
      expect(find.text('Choose up to 5 topics.'), findsOneWidget);
      expect(find.text('Up to 5, separated by commas. For example: hvac, esg, workplace.'), findsNothing);
      expect(_submit(tester).onTap, isNull);
    });

    testWidgets("cuts the name, the description, the location and the rules at the website's limits", (tester) async {
      await _pump(tester);
      await tester.enterText(_field('form-name'), 'n' * 130);
      await tester.enterText(_field('form-description'), 'd' * 2100);
      await tester.enterText(_field('form-location'), 'l' * 150);
      await tester.enterText(_field('form-rules'), 'r' * 4100);
      await tester.pump();
      expect(tester.widget<TextField>(_field('form-name')).controller!.text.length, 100);
      expect(tester.widget<TextField>(_field('form-description')).controller!.text.length, 2000);
      expect(tester.widget<TextField>(_field('form-location')).controller!.text.length, 120);
      expect(tester.widget<TextField>(_field('form-rules')).controller!.text.length, 4000);
      expect(find.text('100/100'), findsOneWidget);
      expect(find.text('2,000/2,000'), findsOneWidget);
      expect(find.text('4,000/4,000'), findsOneWidget);
    });

    testWidgets("suggests ICR's cities while the location is typed, read once, and keeps any other words", (
      tester,
    ) async {
      final world = await _pump(tester);
      expect(world.api.count('GET /locations/cities'), 1);
      await tester.tap(_field('form-location'));
      await tester.enterText(_field('form-location'), 'pu');
      await tester.pump();
      // The city that starts with the words first, then one that holds them.
      expect(
        tester
            .widget<Text>(
              find.descendant(of: find.byKey(const ValueKey('form-location-option:0')), matching: find.byType(Text)),
            )
            .data,
        'Pune, Maharashtra',
      );
      expect(
        tester
            .widget<Text>(
              find.descendant(of: find.byKey(const ValueKey('form-location-option:1')), matching: find.byType(Text)),
            )
            .data,
        'Kanpur, Uttar Pradesh',
      );
      expect(find.byKey(const ValueKey('form-location-option:2')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('form-location-option:0')));
      await tester.pump();
      expect(tester.widget<TextField>(_field('form-location')).controller!.text, 'Pune, Maharashtra');
      expect(find.byKey(const ValueKey('form-location-option:0')), findsNothing);

      await tester.tap(_field('form-location'));
      await tester.enterText(_field('form-location'), 'Lonavala hills');
      await tester.pump();
      expect(find.byKey(const ValueKey('form-location-option:0')), findsNothing);
      await _fillRequired(tester);
      await _tapSubmit(tester);
      expect(world.api.last('POST /groups').json['location'], 'Lonavala hills');
      expect(world.api.count('GET /locations/cities'), 1);
    });

    testWidgets("shows the API's refusal at the top and keeps the form", (tester) async {
      final world = await _pump(
        tester,
        routes: {
          'POST /groups': (_) =>
              ApiReply.refusal(409, 'You own 30 groups, the most allowed.', code: 'GROUP.OWNED_LIMIT'),
        },
      );
      await _fillRequired(tester);
      await _tapSubmit(tester);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('form-error')),
          matching: find.text('You own 30 groups, the most allowed.'),
        ),
        findsOneWidget,
      );
      expect(world.spy.of('group'), isEmpty);
      expect(find.byKey(const ValueKey('group-form')), findsOneWidget);
      expect(_submit(tester).onTap, isNotNull, reason: 'it may be sent again');
    });

    testWidgets("joins the API's validation sentences by new lines", (tester) async {
      await _pump(
        tester,
        routes: {
          'POST /groups': (_) =>
              ApiReply.refusal(400, ["Keep the group's name to 100 characters or fewer.", 'Choose up to 5 topics.']),
        },
      );
      await _fillRequired(tester);
      await _tapSubmit(tester);
      expect(find.text("Keep the group's name to 100 characters or fewer.\nChoose up to 5 topics."), findsOneWidget);
    });

    testWidgets('closes without asking and answers nothing', (tester) async {
      final world = await _pump(tester);
      await _fillRequired(tester);
      await tester.tap(find.byKey(const ValueKey('li-toolbar-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('group-form')), findsNothing);
      expect(world.answered, isTrue);
      expect(world.answer, isNull);
      expect(world.api.count('POST /groups'), 0);
    });
  });

  group('Edit group', () {
    testWidgets('opens on the group as it is, its type fixed, Save waiting for a change', (tester) async {
      final page = _ownersPage();
      await _pump(tester, editing: page);
      expect(find.text('Edit group'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(_submit(tester).onTap, isNull);
      expect(tester.widget<TextField>(_field('form-name')).controller!.text, page.name);
      expect(tester.widget<TextField>(_field('form-description')).controller!.text, page.description);
      expect(tester.widget<TextField>(_field('form-rules')).controller!.text, page.rules);
      expect(tester.widget<TextField>(_field('form-location')).controller!.text, page.location);
      expect(tester.widget<TextField>(_field('form-topics')).controller!.text, 'hvac, audits');
      expect(find.text('Facility management services'), findsOneWidget);
      final private = tester.widget<LiRadioOption>(find.byKey(const ValueKey('form-type:private')));
      final public = tester.widget<LiRadioOption>(find.byKey(const ValueKey('form-type:public')));
      expect((private.selected, private.enabled, public.selected, public.enabled), (true, false, false, false));
      expect(find.text('Group type can’t be changed once it’s created.'), findsOneWidget);
      // A private group's discoverability can still change.
      expect(tester.widget<LiRadioOption>(find.byKey(const ValueKey('form-listed:listed'))).selected, isTrue);
      // A disabled type does not move.
      await tester.tap(find.byKey(const ValueKey('form-type:public')));
      await tester.pump();
      expect(tester.widget<LiRadioOption>(find.byKey(const ValueKey('form-type:private'))).selected, isTrue);
      expect(_submit(tester).onTap, isNull);
    });

    testWidgets('sends only what changed, never the type, never a null; says "Group saved." and answers the group', (
      tester,
    ) async {
      final world = await _pump(tester, editing: _ownersPage());
      await tester.enterText(_field('form-name'), 'Facility Heads of Bengaluru');
      await tester.tap(find.byKey(const ValueKey('form-listed:unlisted')));
      await tester.pump();
      expect(_submit(tester).onTap, isNotNull);
      await _tapSubmit(tester);
      final body = world.api.last('PATCH /groups/$_ownerSlug').json;
      expect(body, {'name': 'Facility Heads of Bengaluru', 'listed': false});
      _expectNoNullsNoType(body);
      expect(find.text('Group saved.'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('group-form')), findsNothing);
      expect(world.answered, isTrue);
      expect((world.answer as GroupDetail?)?.name, 'Facility Heads Bengaluru');
      expect(world.groups.viewOf(_ownerSlug).group?.name, 'Facility Heads Bengaluru');
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a removed picture, rules and location go as empty words', (tester) async {
      final world = await _pump(tester, editing: _ownersPageWithPictures());
      await tester.tap(find.byKey(const ValueKey('form-cover-edit')));
      await tester.pumpAndSettle();
      expect(find.text('Edit picture'), findsOneWidget);
      expect(find.text('Change picture'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('picture-sheet:remove')));
      await tester.pumpAndSettle();
      await tester.enterText(_field('form-rules'), '');
      await tester.enterText(_field('form-location'), '  ');
      await tester.pump();
      await _tapSubmit(tester);
      final body = world.api.last('PATCH /groups/$_ownerSlug').json;
      expect(body, {'rules': '', 'location': '', 'coverUrl': ''});
      _expectNoNullsNoType(body);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a refused save is shown at the top and the form stays', (tester) async {
      final world = await _pump(
        tester,
        editing: _ownersPage(),
        routes: {
          'PATCH /groups/$_ownerSlug': (_) =>
              ApiReply.refusal(403, 'Only the people who run this group can change it.', code: 'GROUP.NOT_MANAGER'),
        },
      );
      await tester.enterText(_field('form-rules'), 'Be kind.');
      await tester.pump();
      await _tapSubmit(tester);
      expect(find.text('Only the people who run this group can change it.'), findsOneWidget);
      expect(find.text('Group saved.'), findsNothing);
      expect(find.byKey(const ValueKey('group-form')), findsOneWidget);
      expect(world.answered, isFalse);
    });
  });

  // The lead's device check (4 Dec 2026): the website's Edit group ends with "Delete this group" for those who may
  // delete it (GroupFormDialog.tsx); the app's runs Manage's own dialog and delete.
  group('Edit group: Delete this group', () {
    const delete = ValueKey('form-delete');
    Map<String, ApiHandler> deleting([ApiHandler? answer]) => {
      'GET /groups/$_ownerSlug': (_) => groupsMap('group-owner-private.json'),
      'DELETE /groups/$_ownerSlug': answer ?? (_) => groupsWritten('delete.json'),
    };

    Future<void> pressDelete(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(delete));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(delete));
      await tester.pumpAndSettle();
    }

    testWidgets("an owner finds it at the form's foot: the form's grey words at its margin, 24 dp under the topics", (
      tester,
    ) async {
      await _pump(tester, editing: _ownersPage(), routes: deleting());
      final control = find.byKey(delete);
      expect(control, findsOneWidget);
      final pill = tester.widget<LiGroupPill>(control);
      expect((pill.label, pill.look), ('Delete this group', LiPillLook.textGrey));
      final words = find.descendant(of: control, matching: find.text('Delete this group'));
      expect(tester.getTopLeft(words).dx, moreOrLessEquals(24, epsilon: 0.01));
      final box = tester.getRect(control);
      expect(box.height, 48, reason: 'a 48 dp touch target');
      expect(box.top - tester.getRect(find.byKey(const ValueKey('form-topics'))).bottom, moreOrLessEquals(24));
    });

    testWidgets('it asks first, in Manage\'s words; Cancel sends nothing and keeps the form', (tester) async {
      final world = await _pump(tester, editing: _ownersPage(), routes: deleting());
      await pressDelete(tester);
      expect(find.byKey(const ValueKey('li-dialog')), findsOneWidget);
      expect(find.text('Delete Facility Heads Bengaluru?'), findsOneWidget);
      expect(
        find.text('The group and its posts will no longer be visible to anyone. This cannot be undone here.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('li-dialog-cancel')));
      await settleGroups(tester);
      expect(world.api.count('DELETE /groups/$_ownerSlug'), 0);
      expect(find.byKey(const ValueKey('group-form')), findsOneWidget);
      expect(world.groups.viewOf(_ownerSlug).deleted, isFalse);
    });

    testWidgets('Delete deletes the group; the form closes, then Manage under it, back to the group page', (
      tester,
    ) async {
      final world = await _pump(tester, routes: deleting(), open: false);
      unawaited(
        GroupsScope.push<void>(
          tester.element(find.text('open')),
          (_) => const Text('the group page'),
          place: '/groups/$_ownerSlug',
        ),
      );
      await tester.pumpAndSettle();
      unawaited(openGroupManage(tester.element(find.text('the group page')), _ownerSlug));
      await settleGroups(tester);
      unawaited(openGroupForm(tester.element(find.byKey(const ValueKey('manage-page'))), editing: _ownersPage()));
      await settleGroups(tester);
      await pressDelete(tester);
      await tester.tap(find.byKey(const ValueKey('li-dialog-confirm')));
      await settleGroups(tester);
      await tester.pumpAndSettle();
      expect(world.api.count('DELETE /groups/$_ownerSlug'), 1);
      expect(world.groups.viewOf(_ownerSlug).deleted, isTrue);
      expect(find.byKey(const ValueKey('group-form')), findsNothing);
      expect(find.byKey(const ValueKey('manage-page')), findsNothing);
      expect(find.text('the group page'), findsOneWidget);
      expect(world.spy.of('groups'), isEmpty, reason: 'a page of the group lay under them');
    });

    testWidgets('while it is on its way the control and Save wait; a refusal is toasted and the form stays', (
      tester,
    ) async {
      final world = await _pump(
        tester,
        editing: _ownersPage(),
        routes: deleting(
          (_) => ApiReply.refusal(403, 'Only an owner of this group can do that.', code: 'GROUP.NOT_OWNER'),
        ),
      );
      await tester.enterText(_field('form-rules'), 'Be kind.');
      await tester.pump();
      expect(_submit(tester).onTap, isNotNull);
      await pressDelete(tester);
      final gate = Completer<void>();
      world.api.gate = gate;
      await tester.tap(find.byKey(const ValueKey('li-dialog-confirm')));
      await tester.pumpAndSettle();
      expect(tester.widget<LiGroupPill>(find.byKey(delete)).enabled, isFalse);
      expect(_submit(tester).onTap, isNull);
      world.api.gate = null;
      gate.complete();
      await settleGroups(tester);
      expect(find.text('Only an owner of this group can do that.'), findsOneWidget);
      expect(find.byKey(const ValueKey('group-form')), findsOneWidget);
      expect(world.groups.viewOf(_ownerSlug).deleted, isFalse);
      expect(tester.widget<LiGroupPill>(find.byKey(delete)).enabled, isTrue);
      expect(_submit(tester).onTap, isNotNull);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets("only for those who may delete the group: not on a manager's form, nor on Create", (tester) async {
      await _pump(
        tester,
        editing: const GroupJson(apiBase: 'http://api.test/api/v1').detail(groupsMap('group-manager-private.json')),
      );
      expect(find.text('Edit group'), findsOneWidget);
      expect(find.byKey(delete), findsNothing);
      await _pump(tester);
      expect(find.text('Create a new group'), findsOneWidget);
      expect(find.byKey(delete), findsNothing);
      expect(find.text('Delete this group'), findsNothing);
    });
  });

  group('Pictures', () {
    testWidgets('a pencil with no picture asks the phone, edits, uploads the PNG for group-cover and shows it; Create '
        'sends it', (tester) async {
      final world = await _pump(tester);
      final photo = (await tester.runAsync(() => _png(160, 80, (x, y) => [40, 120, 200, 255])))!;
      world.phone.picks.add(GroupPictureFile(bytes: photo, name: 'IMG_0042.jpg'));
      await tester.tap(find.byKey(const ValueKey('form-cover-edit')));
      await tester.pump();
      await _settleReal(tester, _editorReady);
      expect(find.text('Edit banner image'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('editor-apply')));
      await tester.pump();
      await _settleReal(tester, () => world.api.count('POST /uploads') == 1 && _editorGone());
      await _settleReal(tester, _still);
      final upload = world.api.last('POST /uploads');
      expect(upload.query, {'purpose': 'group-cover'});
      final file = (upload.body! as FormData).files.single;
      expect(file.key, 'file');
      expect(file.value.filename, 'IMG_0042.png');
      expect(file.value.contentType.toString(), 'image/png');
      // The form shows the edited picture.
      final shown = tester.widget<Image>(
        find.descendant(of: find.byKey(const ValueKey('form-cover')), matching: find.byType(Image)),
      );
      expect(shown.image, isA<MemoryImage>());
      expect(sniffImageType((shown.image as MemoryImage).bytes), 'image/png');

      await _fillRequired(tester);
      await _tapSubmit(tester);
      expect(world.api.last('POST /groups').json['coverUrl'], '/uploads/new-1.png');
      expect(world.api.last('POST /groups').json.containsKey('logoUrl'), isFalse);
    });

    testWidgets("the logo's pencil uploads for group-logo; its sheet edits the picture again, changes it or removes "
        'it', (tester) async {
      final world = await _pump(tester);
      final photo = (await tester.runAsync(() => _png(120, 120, (x, y) => [200, 60, 60, 255])))!;
      world.phone.picks.add(GroupPictureFile(bytes: photo, name: 'logo.webp'));
      await tester.tap(find.byKey(const ValueKey('form-logo-edit')));
      await tester.pump();
      await _settleReal(tester, _editorReady);
      expect(find.text('Edit logo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('editor-apply')));
      await tester.pump();
      await _settleReal(tester, () => world.api.count('POST /uploads') == 1 && _editorGone());
      await _settleReal(tester, _still);
      expect(world.api.last('POST /uploads').query, {'purpose': 'group-logo'});
      expect(find.bySemanticsLabel('Group logo image'), findsOneWidget);

      // Edit picture: the editor on the picture as edited, nothing sent when it is left.
      await tester.tap(find.byKey(const ValueKey('form-logo-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('picture-sheet:edit')));
      await tester.pump();
      await _settleReal(tester, _editorReady);
      expect(find.text('Edit logo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('li-toolbar-back')));
      await tester.pumpAndSettle();
      expect(world.api.count('POST /uploads'), 1);
      expect(world.phone.loads, isEmpty, reason: 'a picture edited here is not read back');

      // Change picture: the phone's chooser again (backed out of here).
      await tester.tap(find.byKey(const ValueKey('form-logo-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('picture-sheet:change')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('image-editor')), findsNothing);

      // Remove picture.
      await tester.tap(find.byKey(const ValueKey('form-logo-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('picture-sheet:remove')));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Group logo image is not set'), findsOneWidget);
      await _fillRequired(tester);
      await _tapSubmit(tester);
      expect(world.api.last('POST /groups').json.containsKey('logoUrl'), isFalse);
    });

    testWidgets("Edit picture of the group's own picture reads it back and edits it", (tester) async {
      final world = await _pump(tester, editing: _ownersPageWithPictures());
      world.phone.loaded = (await tester.runAsync(() => _png(90, 90, (x, y) => [10, 10, 10, 255])))!;
      await tester.tap(find.byKey(const ValueKey('form-logo-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('picture-sheet:edit')));
      await tester.pump();
      await _settleReal(tester, _editorReady);
      expect(world.phone.loads.single.asset, 'assets/images/demo/councils/cover_legal.png');
      expect(find.text('Edit logo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('editor-apply')));
      await tester.pump();
      await _settleReal(tester, () => world.api.count('POST /uploads') == 1 && _editorGone());
      await _settleReal(tester, _still);
      await _tapSubmit(tester);
      expect(world.api.last('PATCH /groups/$_ownerSlug').json, {'logoUrl': '/uploads/new-1.png'});
      expect(world.api.last('POST /uploads').query, {'purpose': 'group-logo'});
      expect((world.api.last('POST /uploads').body! as FormData).files.single.value.filename, 'old-logo.png');
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets("a refused upload is the API's sentence at the top; an answer with no address says the picture could "
        'not be uploaded', (tester) async {
      var refuse = true;
      final world = await _pump(
        tester,
        routes: {
          'POST /uploads': (_) => refuse
              ? ApiReply.refusal(400, 'image/gif is not an accepted file type for this upload.')
              : ApiReply(201, {'name': 'x.png'}),
        },
      );
      final photo = (await tester.runAsync(() => _png(40, 40, (x, y) => [1, 2, 3, 255])))!;
      for (final expected in [
        'image/gif is not an accepted file type for this upload.',
        'The picture could not be uploaded. Try again.',
      ]) {
        world.phone.picks.add(GroupPictureFile(bytes: photo, name: 'p.png'));
        await tester.tap(find.byKey(const ValueKey('form-cover-edit')));
        await tester.pump();
        await _settleReal(tester, _editorReady);
        await tester.tap(find.byKey(const ValueKey('editor-apply')));
        await tester.pump();
        await _settleReal(tester, () => _editorGone() && find.text(expected).evaluate().isNotEmpty);
        expect(
          find.descendant(of: find.byKey(const ValueKey('form-error')), matching: find.text(expected)),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Upload a background image'), findsOneWidget);
        refuse = false;
      }
      await _fillRequired(tester);
      await _tapSubmit(tester);
      expect(world.api.last('POST /groups').json.containsKey('coverUrl'), isFalse);
    });
  });

  group('The picture editor', () {
    Future<_World> openEditor(WidgetTester tester, Uint8List source, String name, GroupPicturePurpose purpose) async {
      final world = await _pump(tester, editor: (source: source, name: name, purpose: purpose));
      if (sniffImageType(source) != null) {
        await _settleReal(tester, _editorReady);
      }
      return world;
    }

    Future<({int width, int height, List<int> Function(int x, int y) at})> apply(
      WidgetTester tester,
      _World world,
    ) async {
      await tester.tap(find.byKey(const ValueKey('editor-apply')));
      await tester.pump();
      await _settleReal(tester, () => world.answered);
      final png = world.answer! as Uint8List;
      expect(sniffImageType(png), 'image/png');
      return (await tester.runAsync(() => _read(png)))!;
    }

    testWidgets("answers a cover the frame's 4:1, at most 1,776 px wide", (tester) async {
      final source = (await tester.runAsync(() => _png(3000, 600, (x, y) => [90, 140, 200, 255])))!;
      final world = await openEditor(tester, source, 'wide.png', GroupPicturePurpose.cover);
      expect(find.text('Edit banner image'), findsOneWidget);
      final out = await apply(tester, world);
      expect((out.width, out.height), (1776, 444));
    });

    testWidgets('answers a square logo, at most 1,024 px, drawn from the picture as it is', (tester) async {
      final source = (await tester.runAsync(
        () => _png(1200, 800, (x, y) => [x < 600 ? 255 : 0, 0, x < 600 ? 0 : 255, 255]),
      ))!;
      final world = await openEditor(tester, source, 'logo.png', GroupPicturePurpose.logo);
      expect(find.text('Edit logo'), findsOneWidget);
      final out = await apply(tester, world);
      expect((out.width, out.height), (800, 800));
      // The frame sits over the middle: its left is red, its right blue.
      expect(out.at(100, 400).sublist(0, 3), [255, 0, 0]);
      expect(out.at(700, 400).sublist(0, 3), [0, 0, 255]);
    });

    testWidgets('mirrors and turns what is saved as the Crop tools show it', (tester) async {
      // Left half red, right half blue; mirrored across, the frame's left is blue.
      final halves = (await tester.runAsync(
        () => _png(200, 200, (x, y) => [x < 100 ? 255 : 0, 0, x < 100 ? 0 : 255, 255]),
      ))!;
      var world = await openEditor(tester, halves, 'halves.png', GroupPicturePurpose.logo);
      await tester.tap(find.byKey(const ValueKey('editor-flip-h')));
      await tester.pump();
      expect(
        tester.getSemantics(find.byKey(const ValueKey('editor-flip-h'))).flagsCollection.isToggled,
        ui.Tristate.isTrue,
      );
      var out = await apply(tester, world);
      expect(out.at(20, 100).sublist(0, 3), [0, 0, 255]);
      expect(out.at(180, 100).sublist(0, 3), [255, 0, 0]);

      // Top half red, bottom half blue; turned clockwise, the top lands on the right.
      final rows = (await tester.runAsync(
        () => _png(200, 200, (x, y) => [y < 100 ? 255 : 0, 0, y < 100 ? 0 : 255, 255]),
      ))!;
      world = await openEditor(tester, rows, 'rows.png', GroupPicturePurpose.logo);
      await tester.tap(find.byKey(const ValueKey('editor-rotate-right')));
      await tester.pump();
      out = await apply(tester, world);
      expect(out.at(180, 100).sublist(0, 3), [255, 0, 0]);
      expect(out.at(20, 100).sublist(0, 3), [0, 0, 255]);
    });

    testWidgets('zooms by 0.1 a press within its bounds, and reads the straightening in degrees', (tester) async {
      final source = (await tester.runAsync(() => _png(400, 200, (x, y) => [128, 128, 128, 255])))!;
      await openEditor(tester, source, 'grey.png', GroupPicturePurpose.cover);
      Slider slider(String key) =>
          tester.widget<Slider>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Slider)));
      final start = slider('editor-zoom').value;
      expect(slider('editor-zoom').min, start, reason: 'opens at the least zoom that fills the frame');
      expect(
        tester.getSemantics(find.byKey(const ValueKey('editor-zoom-out'))).flagsCollection.isEnabled,
        ui.Tristate.isFalse,
      );
      await tester.tap(find.byKey(const ValueKey('editor-zoom-in')));
      await tester.pump();
      expect(slider('editor-zoom').value, closeTo(start + 0.1, 1e-9));
      await tester.tap(find.byKey(const ValueKey('editor-zoom-out')));
      await tester.pump();
      expect(slider('editor-zoom').value, closeTo(start, 1e-9));
      expect(find.text('0°'), findsOneWidget);
      slider('editor-straighten').onChanged!(30);
      await tester.pump();
      expect(find.text('30°'), findsOneWidget);
      expect(slider('editor-zoom').value, greaterThan(start), reason: 'a straightened picture is enlarged to cover');
      slider('editor-straighten').onChanged!(-80);
      await tester.pump();
      expect(find.text('-45°'), findsOneWidget);
    });

    testWidgets("draws the chosen filter and the member's adjustments into the file", (tester) async {
      final source = (await tester.runAsync(() => _png(200, 200, (x, y) => [200, 80, 40, 255])))!;
      final world = await openEditor(tester, source, 'warm.png', GroupPicturePurpose.logo);
      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      for (final name in ['Original', 'Studio', 'Spotlight', 'Prime', 'Classic', 'Edge', 'Luminate']) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      await tester.ensureVisible(find.byKey(const ValueKey('editor-filter:classic')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('editor-filter:classic')));
      await tester.pump();
      expect(
        tester.getSemantics(find.byKey(const ValueKey('editor-filter:classic'))).flagsCollection.isChecked,
        ui.CheckedState.isTrue,
      );
      await tester.tap(find.text('Adjust'));
      await tester.pumpAndSettle();
      for (final name in ['Brightness', 'Contrast', 'Saturation', 'Vignette']) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      tester
          .widget<Slider>(
            find.descendant(of: find.byKey(const ValueKey('editor-adjust:brightness')), matching: find.byType(Slider)),
          )
          .onChanged!(-50);
      await tester.pump();
      expect(find.text('-50'), findsOneWidget);
      final out = await apply(tester, world);
      final centre = out.at(100, 100);
      // Black and white, then darker: grayscale, contrast 1.12, brightness 0.75 of the website's arithmetic.
      expect(centre[0], centre[1]);
      expect(centre[1], centre[2]);
      expect(centre[0], inInclusiveRange(55, 75));
    });

    testWidgets('leaves with nothing from Back, the close X and the phone', (tester) async {
      final source = (await tester.runAsync(() => _png(40, 40, (x, y) => [9, 9, 9, 255])))!;
      for (final leave in ['li-toolbar-back', 'editor-close', 'phone']) {
        final world = await openEditor(tester, source, 'p.png', GroupPicturePurpose.logo);
        if (leave == 'phone') {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.byKey(ValueKey(leave)));
        }
        await tester.pumpAndSettle();
        expect(world.answered, isTrue, reason: leave);
        expect(world.answer, isNull, reason: leave);
      }
    });

    testWidgets("refuses a picture it cannot redraw, in the website's words, until Change photo brings one", (
      tester,
    ) async {
      final gif = Uint8List.fromList([...'GIF89a'.codeUnits, 1, 0, 1, 0, 0, 0]);
      var world = await openEditor(tester, gif, 'moving.gif', GroupPicturePurpose.logo);
      expect(find.text('Choose a PNG, JPEG or WebP picture.'), findsOneWidget);
      expect(tester.widget<LiGroupPill>(find.byKey(const ValueKey('editor-apply'))).onTap, isNull);

      world = await openEditor(tester, Uint8List.fromList([1, 2, 3]), 'broken.png', GroupPicturePurpose.logo);
      expect(find.text('This picture could not be opened. Choose another with Change photo.'), findsOneWidget);
      final good = (await tester.runAsync(() => _png(64, 64, (x, y) => [0, 160, 0, 255])))!;
      world.phone.picks
        ..add(GroupPictureFile(bytes: gif, name: 'also.gif'))
        ..add(GroupPictureFile(bytes: good, name: 'good.png'));
      await tester.tap(find.byKey(const ValueKey('editor-change')));
      await tester.pump();
      await tester.pump();
      expect(find.text('Choose a PNG, JPEG or WebP picture.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('editor-change')));
      await tester.pump();
      await _settleReal(tester, _editorReady);
      expect(find.byKey(const ValueKey('editor-problem')), findsNothing);
      final out = await apply(tester, world);
      expect((out.width, out.height), (64, 64));
      expect(out.at(32, 32).sublist(0, 3), [0, 160, 0]);
    });
  });
}
