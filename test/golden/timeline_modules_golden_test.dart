@Tags(['golden'])
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/feed/widgets/home_header.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/modules/people_module.dart';
import 'package:icr_mobile/features/timeline/modules/people_you_may_know_screen.dart';
import 'package:icr_mobile/features/timeline/modules/rail_module.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';

import '../helpers/feed_fixtures.dart';
import '../helpers/fonts.dart';
import '../helpers/li_phone.dart';
import '../helpers/timeline_harness.dart';

/// The rows between posts on LinkedIn's reference phone, placed where `li/home-00.png` has its two modules (the
/// follow suggestions' top at 190 px, People you may know's at 1028 px), so the file lays over the capture pixel for
/// pixel: a rail drawn as LinkedIn's Recommended rows (no pill), and People you may know with rows shaped as the
/// capture's (a one-line headline with a plain reason, then two-line headlines with a glyph's reason row).
/// Refresh with `flutter test --update-goldens --tags golden test/golden/timeline_modules_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  testWidgets("the rows between posts where home-00 has LinkedIn's modules", (tester) async {
    useLinkedInPhone(tester);
    final api = FakeForum({
      ...timelineQuietRoutes(),
      'GET /timeline': (_) => timelinePage([for (var i = 0; i < 4; i++) timelineCard('t$i')]),
      'GET /network/suggestions': (_) => [
        suggestionJson('a', 'Ramesh Iyer', headline: 'Facilities Manager at Northgate', place: 'Northgate'),
        suggestionJson(
          'b',
          'Nikhil Sudhakar Varghese',
          headline: 'Group Manager - Supply Chain Global Ops | Strategic, Technical Purchasing & Project Management',
          signal: 'ACTIVE',
        ),
        suggestionJson(
          'c',
          'Joseph Siby',
          headline: 'Travel & Hospitality Professional | Corporate Global Mobility | Travel Sales, Ticketing',
          signal: 'ACTIVE',
        ),
      ],
      'GET /timeline/rails': (_) => [
        railJson('jobs', [
          railItemJson('jobs', 'j1', 'Facilities Manager', subtitle: 'Northgate Campus', meta: 'Hyderabad'),
          railItemJson(
            'jobs',
            'j2',
            'Energy Engineer',
            subtitle: 'Harbourline Estates',
            meta: 'Pune',
            stat: {'kind': 'applicants', 'value': 14},
          ),
          railItemJson('jobs', 'j3', 'Soft Services Supervisor', subtitle: 'Bluestone FM', meta: 'Bengaluru'),
        ]),
      ],
    });
    final controller = await startedTimeline(tester, timelineRepositoryOn(api));
    final row = controller.railOf(RailKind.jobs)!;
    await tester.pumpWidget(
      timelineApp(
        controller,
        NavSpy().nav,
        RepaintBoundary(
          key: const ValueKey('frame'),
          child: ColoredBox(
            color: LiLook.canvas,
            child: SizedBox.fromSize(
              size: liPhoneSize,
              child: Stack(
                children: [
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ColoredBox(
                      color: LiLook.white,
                      child: Column(
                        children: [
                          SizedBox(height: LiLook.statusBar),
                          HomeHeader(photo: null, initials: 'VV', unread: 0, onAvatarTap: _none, onBellTap: _none),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 190 * LiLook.refPx,
                    left: 0,
                    right: 0,
                    child: RailModule(kind: TimelineModuleKind.jobs, row: row),
                  ),
                  const Positioned(top: 1028 * LiLook.refPx, left: 0, right: 0, child: PeopleModule()),
                ],
              ),
            ),
          ),
        ),
        background: LiLook.canvas,
      ),
    );
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('frame')));
    late ui.Image image;
    await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
    await expectLater(image, matchesGoldenFile('goldens/timeline_modules.png'));
  });

  testWidgets("People you may know in full, at LinkedIn's frame", (tester) async {
    useLinkedInPhone(tester);
    tester.view.padding = const FakeViewPadding(top: LiLook.statusBar * LiLook.refDpr);
    final api = FakeForum({
      ...timelineQuietRoutes(),
      'GET /timeline': (_) => timelinePage([timelineCard('t0')]),
      'GET /network/suggestions': (o) => (o.queryParameters['page'] ?? 1) == 1
          ? [
              suggestionJson('a', 'Ramesh Iyer', headline: 'Facilities Manager at Northgate', place: 'Northgate'),
              suggestionJson(
                'b',
                'Leela Varghese',
                headline: 'Workplace Strategy Lead',
                signal: 'MUTUAL',
                count: 4,
                mutualCount: 4,
                mutuals: [suggestionJson('m', 'Asha Menon')],
              ),
              suggestionJson(
                'c',
                'Nadia Qureshi',
                headline: 'Head of Procurement · Meridian Properties',
                signal: 'ACTIVE',
              ),
              suggestionJson(
                'd',
                'Daniel Brooks',
                company: 'Bluestone FM',
                signal: 'SCHOOL',
                place: 'College of Engineering',
              ),
              suggestionJson('e', 'Farah Iqbal', headline: 'Sustainability Consultant', signal: 'FOLLOWS_YOU'),
            ]
          : const <Object>[],
    });
    final controller = await startedTimeline(tester, timelineRepositoryOn(api));
    await tester.pumpWidget(
      timelineApp(
        controller,
        NavSpy().nav,
        const RepaintBoundary(key: ValueKey('frame'), child: PeopleYouMayKnowScreen()),
      ),
    );
    await settleTimeline(tester);
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('frame')));
    late ui.Image image;
    await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
    await expectLater(image, matchesGoldenFile('goldens/timeline_people_list.png'));
  });
}

void _none() {}
