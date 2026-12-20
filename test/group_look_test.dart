// The group screens' look where it follows a rule beyond the kit's own pieces (fix packet D, 4 Dec 2026): Manage's
// "Automatic member approval" says its setting's sentence whole (GROUPS.md §2.13); a post's head and a repost's box
// move the third line up to the headline's place when the author has none, as Home's card does (§2.3.3, §2.3.4); and
// the welcome screen's "Continue to group" has no shadow under it (§2.10.2, LI-MEM §1.4).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/widgets/feed_avatar.dart';
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/manage/manage_screen.dart';
import 'package:icr_mobile/features/groups/page/welcome_note_screen.dart';
import 'package:icr_mobile/features/timeline/card/group_card_context.dart';
import 'package:icr_mobile/features/timeline/card/li_post_card.dart';
import 'package:icr_mobile/features/timeline/card/post_embeds.dart' show GroupRepostBox;
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';

import 'helpers/account_harness.dart' show FakeApi;
import 'helpers/feed_fixtures.dart' show fixtureNow, timelineCard;
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart';
import 'helpers/li_phone.dart';
import 'helpers/timeline_harness.dart' show HandTimers, NavSpy;

void main() {
  setUpAll(loadAppFonts);

  group("Manage's \"Automatic member approval\" (§2.13)", () {
    // Each setting's sentence (the website's, WEB §16.5) is 62, 80 or 96 characters. A 12 sp line between x 64 and
    // 56 dp from the right edge holds about 52 on the 411 dp reference phone, so there each takes two lines; on a
    // 360 dp phone (a common Android width) or with text at 130 % a sentence may take three, and on a 320 dp phone with
    // text a little larger, four. The row grows by a line for each, and the sentence is never cut.
    for (final (width, scale, most) in [
      (liPhoneSize.width, 1.0, 2),
      (360.0, 1.0, 3),
      (liPhoneSize.width, 1.3, 3),
      (360.0, 1.3, 3),
      (320.0, 1.1, 4),
    ]) {
      for (final approval in GroupJoinApproval.values) {
        testWidgets(
          'on a ${width.round()} dp phone, text at ${(scale * 100).round()} %: says the ${approval.name} sentence '
          'whole, on at most $most lines, the row a line taller for each beyond the first',
          (tester) async {
            useLinkedInPhone(tester);
            tester.view.physicalSize = Size(width * LiLook.refDpr, liPhonePixels.height);
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            final api = groupsApi({
              'GET /groups/$facilityHeadsSlug': (_) => {
                ...groupsMap('group-owner-private.json'),
                'joinApproval': approval.name.toUpperCase(),
                'joinRules': {
                  ...(groupsMap('group-owner-private.json')['joinRules'] as Map),
                  'approval': approval.name.toUpperCase(),
                },
              },
            });
            final timeline = groupsTimelineController(api);
            final groups = groupsControllerOn(api, timeline: timeline);
            late BuildContext home;
            await tester.pumpWidget(
              groupsApp(
                timeline,
                groups,
                Builder(
                  builder: (context) {
                    home = context;
                    return const SizedBox.expand();
                  },
                ),
                nav: GroupsNavSpy().nav,
              ),
            );
            unawaited(openGroupManage(home, facilityHeadsSlug));
            await settleGroups(tester);
            final row = find.byKey(const ValueKey('manage-row:join-rules'));
            await tester.scrollUntilVisible(row, 120, scrollable: find.byType(Scrollable).last);
            await tester.pumpAndSettle();

            final sentence = find.descendant(of: row, matching: find.text(joinApprovalLine(approval)));
            expect(sentence, findsOneWidget);
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(of: sentence, matching: find.byType(RichText), matchRoot: true),
            );
            expect(paragraph.didExceedMaxLines, isFalse, reason: 'cut: ${joinApprovalLine(approval)}');
            final lines = _lineCount(paragraph);
            expect(lines, inInclusiveRange(1, most));
            // Its last line is inside the row, which clips what runs past its foot.
            expect(tester.getBottomLeft(sentence).dy, lessThanOrEqualTo(tester.getBottomLeft(row).dy));
            // The row is 54.1 dp for one sub-line, a 12 sp line taller for each more; the On/Off rows keep 54.1.
            final oneLine = tester.getSize(find.byKey(const ValueKey('manage-row:welcome-note'))).height;
            expect(oneLine, closeTo(LiLook.groupChoiceRow, 0.01));
            expect(tester.getSize(row).height, closeTo(oneLine + (lines - 1) * paragraph.size.height / lines, 0.5));
          },
        );
      }
    }
  });

  group('a head with no headline moves its third line up, as Home does (§2.3.3, §2.3.4)', () {
    testWidgets("a post's head: the third line on the headline's baseline (T + 31.62); with one, on T + 48.0", (
      tester,
    ) async {
      final bench = _Cards([_post('bare', author: _nobody), _post('full', author: _asha)]);
      await bench.open(tester);
      for (final (id, third) in [('bare', LiLook.groupHeadlineBaseline), ('full', LiLook.groupThirdBaseline)]) {
        final head = find.byKey(ValueKey('li-author:$id'));
        final photoTop = tester.getTopLeft(head).dy + 32 * LiLook.refPx;
        final age = find.descendant(of: head, matching: find.text('3d • '));
        expect(_baselineOf(tester, age) - photoTop, closeTo(third, 0.01), reason: id);
        final name = find.descendant(of: head, matching: find.textContaining(id == 'bare' ? 'Ravi' : 'Asha'));
        expect(_baselineOf(tester, name) - photoTop, closeTo(LiLook.groupNameBaseline, 0.01), reason: id);
        // The head keeps its 72 dp, as Home keeps the photo's height.
        expect(tester.getSize(head).height, closeTo(LiLook.groupPostHeader, 0.01), reason: id);
      }
    });

    testWidgets("a repost's box: the original's age on the headline's baseline when its author has none", (
      tester,
    ) async {
      final bench = _Cards([
        _post('bare', author: _asha, repostOf: _original('o-bare', _nobody)),
        _post('full', author: _asha, repostOf: _original('o-full', _asha)),
      ]);
      await bench.open(tester);
      final boxes = find.byType(GroupRepostBox);
      expect(boxes, findsNWidgets(2));
      for (final (i, third) in [(0, LiLook.groupHeadlineBaseline), (1, LiLook.groupThirdBaseline)]) {
        final box = boxes.at(i);
        await tester.ensureVisible(box);
        await tester.pumpAndSettle();
        final photoTop = tester.getTopLeft(find.descendant(of: box, matching: find.byType(FeedAvatar))).dy;
        final age = find.descendant(of: box, matching: find.text('3mo • '));
        expect(_baselineOf(tester, age) - photoTop, closeTo(third, 0.01), reason: 'box $i');
      }
    });
  });

  testWidgets('"Continue to group" is the filled pill with no shadow under it (m02-welcome-end)', (tester) async {
    useLinkedInPhone(tester);
    final api = groupsApi({});
    final timeline = groupsTimelineController(api);
    final groups = groupsControllerOn(api, timeline: timeline);
    late BuildContext home;
    await tester.pumpWidget(
      groupsApp(
        timeline,
        groups,
        Builder(
          builder: (context) {
            home = context;
            return const SizedBox.expand();
          },
        ),
        nav: GroupsNavSpy().nav,
      ),
    );
    final group = const GroupJson(
      apiBase: 'http://api.test/api/v1',
    ).detail({...groupsMap('group-member-public.json'), 'logoUrl': null});
    unawaited(
      openGroupWelcome(
        home,
        group,
        GroupWelcome(note: 'Welcome, and say hello in a post.', receivedAt: DateTime.utc(2026, 12, 4, 5)),
      ),
    );
    await settleGroups(tester);
    final pill = find.byKey(const ValueKey('group-welcome-continue'));
    expect(pill, findsOneWidget);
    final decoration = tester
        .widget<DecoratedBox>(find.descendant(of: pill, matching: find.byType(DecoratedBox)).first)
        .decoration;
    expect(decoration, isA<ShapeDecoration>());
    expect((decoration as ShapeDecoration).color, LiLook.blue);
    expect(decoration.shadows ?? const <BoxShadow>[], isEmpty);
  });
}

/// A group's list on LinkedIn's phone: [rows] answered by `GET /forum/threads?groupSlug=`, read through the groups
/// source, kept by a started timeline controller and drawn in the group look under a [GroupCardContext].
class _Cards {
  _Cards(this.rows);

  final List<Map<String, Object?>> rows;
  final nav = NavSpy();
  final timers = HandTimers();
  late final FakeApi api = groupsApi({'GET /forum/threads': (_) => groupsPageJson(rows, limit: 10)});

  Future<void> open(WidgetTester tester) async {
    final controller = TimelineController(groupsTimelineOn(api), timers: timers, seen: SeenPosts());
    addTearDown(controller.dispose);
    late List<FeedPost> posts;
    await tester.runAsync(() async {
      await controller.start();
      posts = (await groupsRepositoryOn(api).posts('pune-site-heads')).items;
    });
    controller.adopt(posts);
    useLinkedInPhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: Scaffold(
          body: TimelineScope(
            controller: controller,
            nav: nav.nav,
            observeLifecycle: false,
            child: GroupCardContext(
              groupId: 'g-pune',
              slug: 'pune-site-heads',
              member: true,
              manager: false,
              privateGroup: false,
              isAdminAuthor: (_) => false,
              child: ListView(
                children: [for (final p in posts) LiPostCard(post: p, look: PostCardLook.group)],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    timers.tick(TimelineController.relationWindow);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }
}

/// A one-line text's baseline on the screen: its paragraph's alphabetic baseline under the paragraph's top.
double _baselineOf(WidgetTester tester, Finder text) {
  final rich = find.descendant(of: text, matching: find.byType(RichText), matchRoot: true);
  final paragraph = tester.renderObject<RenderParagraph>(rich);
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    maxLines: paragraph.maxLines,
  )..layout(maxWidth: paragraph.size.width);
  final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  painter.dispose();
  return tester.getTopLeft(rich).dy + baseline;
}

/// How many lines [paragraph] is laid out on.
int _lineCount(RenderParagraph paragraph) {
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    maxLines: paragraph.maxLines,
  )..layout(maxWidth: paragraph.size.width);
  final lines = painter.computeLineMetrics().length;
  painter.dispose();
  return lines;
}

// --- the posts (invented people and words) -----------------------------------------------------------------------------

Map<String, Object?> _person(String id, String name, String? headline) {
  final parts = name.split(' ');
  return {
    'id': id,
    'firstName': parts.first,
    'lastName': parts.skip(1).join(' '),
    'avatarUrl': null,
    'headline': headline,
    'reputation': 0,
  };
}

final _asha = _person('u-asha', 'Asha Menon', 'Facilities Director, Pune campus');

/// An author with no headline, as `forum-threads-group-public-owner.json` has one.
final _nobody = _person('u-ravi', 'Ravi Kulkarni', null);

Map<String, Object?> _original(String id, Map<String, Object?> author) => {
  'id': id,
  'slug': id,
  'title': 'Three checks we run before every energy audit',
  'kind': 'POST',
  'excerpt': 'Three checks we run before every energy audit.',
  'author': author,
  'createdAt': fixtureNow.subtract(const Duration(days: 95)).toIso8601String(),
};

/// A post as a group's list sends it (`GET /forum/threads?groupSlug=`), in the public group Pune Site Heads.
Map<String, Object?> _post(String id, {required Map<String, Object?> author, Map<String, Object?>? repostOf}) =>
    timelineCard(
      id,
      author: author,
      age: const Duration(days: 3),
      extra: {
        'timeline': null,
        'postHtml': '<p>A post of a few words.</p>',
        'group': {
          'kind': 'GROUP',
          'id': 'g-pune',
          'name': 'Pune Site Heads',
          'slug': 'pune-site-heads',
          'private': false,
        },
        'moderation': 'APPROVED',
        'latestReply': null,
        'commentScope': 'ANYONE',
        'commentsOff': false,
        'repostOf': repostOf,
        'repostGone': false,
      },
    );
