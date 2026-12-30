// The Home timeline's post card (HOME_TIMELINE.md §1.8, linkedin_android_spec.md §3): the words and how they are cut,
// the line above a post, the head, the media and boxes, the poll, LinkedIn's action bar and its reactions, the
// panels that take a card's place, and the photo viewer opened from a card. Every control acts through the
// TimelineController (checked by the API calls it makes) or the TimelineNav and sheet openers (recorded here).
import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/features/account/members/block_events.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/widgets/feed_avatar.dart';
import 'package:icr_mobile/features/feed/widgets/post_photo_viewer.dart';
import 'package:icr_mobile/features/timeline/card/card_sheets.dart';
import 'package:icr_mobile/features/timeline/card/context_line.dart';
import 'package:icr_mobile/features/timeline/card/li_post_card.dart';
import 'package:icr_mobile/features/timeline/card/photos.dart';
import 'package:icr_mobile/features/timeline/card/post_body.dart';
import 'package:icr_mobile/features/timeline/card/post_media.dart';
import 'package:icr_mobile/features/timeline/card/post_panels.dart';
import 'package:icr_mobile/features/timeline/card/post_text.dart';
import 'package:icr_mobile/features/timeline/card/video_frame.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/look/reaction_art.dart';
import 'package:icr_mobile/features/timeline/post/post_page_scope.dart';
import 'package:icr_mobile/features/timeline/sheets/post_menu_sheet.dart'
    show PostMenuItem, postMenuItems, showTimelinePostMenu;
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'helpers/li_phone.dart';
import 'helpers/offline_feed.dart';

void main() {
  setUpAll(loadAppFonts);

  group('the words as runs (post_text)', () {
    test('paragraphs, a blank paragraph, a line break, bold, mentions, links, hashtags and list items', () {
      final runs = postRunsFromHtml(
        '<p>First <strong>bold</strong> line<br>second line</p><p></p>'
        '<p>Hi <a href="/members/m1">@Priya Nambiar</a> and <a href="/companies/c1">@Acme</a>, see '
        'https://icr.org.in/x. #hvac (#fm)</p>\n<ul><li>one</li><li>two</li></ul><ol><li>a</li></ol>',
      );
      expect(
        plainOf(runs),
        'First bold line\nsecond line\n\nHi @Priya Nambiar and @Acme, see https://icr.org.in/x. #hvac (#fm)\n'
        '• one\n• two\n1. a',
      );
      expect(runs.where((r) => r.bold).map((r) => r.text), ['bold']);
      expect(
        [for (final r in runs) ?r.link],
        [
          const PostLink(PostLinkKind.member, 'm1'),
          const PostLink(PostLinkKind.company, 'c1'),
          const PostLink(PostLinkKind.web, 'https://icr.org.in/x'),
          const PostLink(PostLinkKind.hashtag, 'hvac'),
          const PostLink(PostLinkKind.hashtag, 'fm'),
        ],
      );
      expect(runs.firstWhere((r) => r.link?.kind == PostLinkKind.member).text, '@Priya Nambiar');
    });

    test('whitespace between blocks is layout, blank paragraphs at the ends go, entities are decoded', () {
      expect(plainOf(postRunsFromHtml('<p></p>\n  <p>A &amp; B</p>\n<p><br></p>')), 'A & B');
      expect(plainOf(postRunsFromHtml('<p>One</p>\n<p>Two</p>')), 'One\nTwo');
      expect(plainOf(postRunsFromHtml('<p>Last line<br></p>')), 'Last line');
    });

    test('an excerpt keeps its words and links its hashtags; an address no one may follow stays words', () {
      final runs = postRunsFromPlain('Ready for #handover week…');
      expect(plainOf(runs), 'Ready for #handover week…');
      expect(runs[1].link, const PostLink(PostLinkKind.hashtag, 'handover'));
      final unsafe = postRunsFromHtml('<p><a href="javascript:alert(1)">click</a> <a href="/groups/g">group</a></p>');
      expect(unsafe.first.link, isNull);
      expect(unsafe.last.link, const PostLink(PostLinkKind.path, '/groups/g'));
    });

    test('a timeline post never draws its title; a discussion opens with it; a repost with words drops it', () {
      final post = _post(kind: ThreadKind.post, title: 'Opening line', body: 'Opening line and more');
      expect(plainOf(postWordsOf(post)), 'Opening line and more');
      final discussion = _post(kind: ThreadKind.discussion, title: 'Chiller handover', body: 'What do you check?');
      final runs = postWordsOf(discussion);
      expect(plainOf(runs), 'Chiller handover\nWhat do you check?');
      expect(runs.first.title, isTrue);
      final repost = discussion.copyWith(
        repostOf: RepostedPost(id: 'o', slug: 'o', title: 'T', author: _author, createdAt: DateTime(2026)),
      );
      expect(plainOf(postWordsOf(repost)), 'What do you check?');
      expect(wordsAreExcerpt(_post(body: 'Cut here…')), isTrue);
      expect(wordsAreExcerpt(_post(body: 'Cut here…', bodyHtml: '<p>Cut here and the rest</p>')), isFalse);
    });

    test("the line above a post in the website's words", () {
      final priya = _author;
      String line(ContextLine l) {
        final w = contextWords(l);
        return '${w.lead ?? ''}${w.named ?? ''}${w.rest}';
      }

      expect(
        line(ContextLine(ContextLineKind.reacted, person: priya, reaction: ReactionKind.like)),
        'Priya Nambiar likes this',
      );
      expect(
        [
          for (final kind in ReactionKind.values)
            line(ContextLine(ContextLineKind.reacted, person: priya, reaction: kind)).substring(14),
        ],
        ['likes this', 'celebrates this', 'supports this', 'loves this', 'finds this insightful', 'finds this funny'],
      );
      expect(line(ContextLine(ContextLineKind.commented, person: priya)), 'Priya Nambiar commented on this');
      expect(line(ContextLine(ContextLineKind.followedBy, person: priya)), 'Followed by Priya Nambiar');
      expect(line(const ContextLine(ContextLineKind.hashtag, topic: 'hvac')), 'Because you follow #hvac');
      expect(line(const ContextLine(ContextLineKind.suggested)), 'Suggested');
      expect(line(ContextLine(ContextLineKind.reposted, person: priya)), 'Priya Nambiar reposted this');
    });
  });

  group('the head and the line above it', () {
    testWidgets('photo, name, degree once known, headline, age and audience; the row opens the profile', (
      tester,
    ) async {
      final bench = await _pump(tester, [
        timelineCard(
          'a',
          author: member('u-a', 'Kavya Raman', headline: 'Energy Manager'),
          age: const Duration(hours: 20, minutes: 2),
        ),
      ]);
      expect(find.text('Kavya Raman'), findsOneWidget);
      expect(find.text('Energy Manager'), findsOneWidget);
      expect(find.text('\u00A0• 3rd+'), findsOneWidget, reason: 'the batch relations answered a stranger');
      expect(find.bySemanticsLabel('20h • Visibility: Global'), findsOneWidget);
      expect(bench.api.to('GET', '/network/relations').last.queryParameters['ids'], 'u-a');
      await tester.tap(_key('li-author:a'));
      expect(bench.nav, ['profile:u-a']);
      // The photo sits 12 dp in (32 px) and is 48 dp across.
      final photo = tester.getRect(find.bySemanticsLabel('View Kavya Raman’s profile'));
      expect(photo.size, const Size(48, 48));
      expect(photo.left, closeTo(32 / LiLook.refDpr, 0.01));
    });

    testWidgets('portal main: no degree (its relations route answers 404)', (tester) async {
      await _pump(tester, [timelineCard('a', author: member('u-a', 'Kavya Raman'))], main: true);
      expect(find.textContaining('3rd+'), findsNothing);
      expect(find.text('Kavya Raman'), findsOneWidget);
    });

    testWidgets('the audience glyphs, and a group post\'s " • in <group>", which opens the group', (tester) async {
      final bench = await _pump(tester, [
        timelineCard('c', audience: 'CONNECTIONS'),
        timelineCard('f', audience: 'FOLLOWERS'),
        timelineCard(
          'g',
          extra: {
            'group': {'kind': 'GROUP', 'id': 'g1', 'name': 'Pune Site Heads', 'slug': 'pune-site-heads'},
          },
        ),
      ]);
      expect(find.bySemanticsLabel(RegExp('Visibility: Connections only')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Visibility: Followers')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'Visibility: Global • in Pune Site Heads')), findsOneWidget);
      await tester.tapOnText(find.textRange.ofSubstring('Pune Site Heads'));
      expect(bench.nav, ['path:/groups/pune-site-heads']);
    });

    testWidgets("a larger text setting grows the head's rows: no line lies over the next", (tester) async {
      await _pump(tester, [timelineCard('a', author: member('u-a', 'Kavya Raman', headline: 'Energy Manager'))]);
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      await tester.pump();
      expect(tester.takeException(), isNull);
      final name = tester.getRect(find.text('Kavya Raman'));
      final headline = tester.getRect(find.text('Energy Manager'));
      final time = tester.getRect(find.bySemanticsLabel(RegExp('Visibility: Global')));
      expect(headline.top, greaterThanOrEqualTo(name.bottom - 1));
      expect(time.top, greaterThanOrEqualTo(headline.bottom - 1));
    });

    testWidgets("the reader's own post waiting for a moderator says so", (tester) async {
      await _pump(tester, [
        timelineCard(
          'p',
          author: member(timelineViewerId, 'Vivek Vendor'),
          source: 'OWN',
          extra: {'moderation': 'PENDING', 'heldForGroup': true},
        ),
      ]);
      expect(find.textContaining('Awaiting review', findRichText: true), findsOneWidget);
      expect(find.textContaining('Waiting for the group’s managers', findRichText: true), findsOneWidget);
    });

    testWidgets('each reason worth saying is a line above the post, with the ⋮ and X at its end', (tester) async {
      final bench = await _pump(tester, [
        timelineCard(
          'n',
          reason: _reason('NETWORK', actor: member('u-p', 'Priya Nambiar'), action: 'REACTED'),
        ),
        timelineCard('m', reason: _reason('MUTUAL', followedBy: member('u-f', 'Anita Desai'))),
        timelineCard('h', reason: _reason('HASHTAG', topic: 'Facilities')),
        timelineCard('d', source: 'DISCOVER'),
        timelineCard('k', source: 'CONNECTION'),
        timelineCard('o', author: member(timelineViewerId, 'Vivek Vendor'), source: 'POPULAR'),
      ]);
      expect(find.text('Priya Nambiar likes this', findRichText: true), findsOneWidget);
      expect(find.text('Followed by Anita Desai', findRichText: true), findsOneWidget);
      expect(find.text('Because you follow #Facilities', findRichText: true), findsOneWidget);
      expect(find.text('Suggested', findRichText: true), findsOneWidget);
      expect(_key('li-context:k'), findsNothing, reason: "a connection's post needs no reason");
      expect(_key('li-context:o'), findsNothing, reason: 'never on the reader\'s own post');
      // The corner buttons moved onto the line; the post without a line keeps them in its head.
      expect(find.descendant(of: _key('li-context:n'), matching: _key('li-more:n')), findsOneWidget);
      expect(find.descendant(of: _key('li-context:n'), matching: _key('li-hide:n')), findsOneWidget);
      expect(find.descendant(of: _key('li-author:k'), matching: _key('li-more:k')), findsOneWidget);
      expect(_key('li-hide:o'), findsNothing, reason: 'no X on the reader\'s own post');
      expect(_key('li-more:o'), findsOneWidget);

      await tester.tapOnText(find.textRange.ofSubstring('Priya Nambiar'));
      await tester.tapOnText(find.textRange.ofSubstring('#Facilities'));
      expect(bench.nav, ['profile:u-p', 'path:/community?tag=facilities']);
    });

    testWidgets('a wordless repost draws its original under "<name> reposted this"', (tester) async {
      await _pump(tester, [
        timelineCard(
          'w',
          author: member('u-w', 'Sanjay Kulkarni'),
          words: '',
          extra: {
            'postHtml': '',
            'original': timelineCard('orig', author: member('u-o', 'Deepa Nair'), words: 'The original words.'),
          },
        ),
      ]);
      expect(find.text('Sanjay Kulkarni reposted this', findRichText: true), findsOneWidget);
      expect(find.text('Deepa Nair'), findsOneWidget);
      expect(find.text('The original words.', findRichText: true), findsOneWidget);
    });

    testWidgets('⋮ opens the post menu with the item; X hides it and the panel takes its place', (tester) async {
      final bench = await _pump(tester, [timelineCard('a', author: member('u-a', 'Kavya Raman'))]);
      await tester.tap(_key('li-more:a'));
      expect(bench.opened, ['menu:a']);
      await tester.tap(_key('li-hide:a'));
      await _settle(tester);
      expect(bench.api.to('POST', '/timeline/hides').single.data, {'threadId': 'a'});
      expect(_key('li-card:a'), findsNothing);
      expect(_key('li-panel:a'), findsOneWidget);
      expect(find.text(hiddenPanelWords), findsOneWidget);
    });
  });

  group('the words', () {
    const long =
        '<p>Our chiller plant handover checklist, after three handovers this year. It started as a page of notes and '
        'grew into the list every site team now runs in the last week before a building opens. What would you add '
        'to it, and what would you take away?</p>';

    testWidgets('cut at three rows with "… more"; a tap on the words opens them in place', (tester) async {
      final bench = await _pump(tester, [
        timelineCard('a', words: '', extra: {'postHtml': long}),
      ]);
      final cut = tester.widget<RichText>(find.descendant(of: _key('li-body-more:a'), matching: find.byType(RichText)));
      final words = cut.text.toPlainText();
      expect(words, endsWith('…\u00A0more'));
      expect(words, isNot(contains('take away')));
      expect(_rows(_paragraph(tester, 'li-body-more:a')), 3);

      await tester.tap(_key('li-body:a'));
      await tester.pump();
      expect(_key('li-body-more:a'), findsNothing);
      expect(find.textContaining('what would you take away?', findRichText: true), findsOneWidget);
      // The timeline hears that the words were opened.
      await tester.runAsync(bench.controller.flushSignals);
      final sent = bench.api.to('POST', '/timeline/signals').single.data as Map;
      expect((sent['signals'] as List).single, containsPair('expanded', true));
    });

    testWidgets('words that fit are drawn whole, with no "more"', (tester) async {
      await _pump(tester, [timelineCard('a', words: 'Short and whole.')]);
      expect(_key('li-body-more:a'), findsNothing);
      expect(find.text('Short and whole.', findRichText: true), findsOneWidget);
    });

    testWidgets('a blank third row is dropped: the cut ends on the second', (tester) async {
      await _pump(tester, [
        timelineCard('a', words: '', extra: {'postHtml': '<p>Line one</p><p>Line two</p><p></p><p>Line four</p>'}),
      ]);
      final cut = tester.widget<RichText>(find.descendant(of: _key('li-body-more:a'), matching: find.byType(RichText)));
      expect(cut.text.toPlainText(), 'Line one\nLine two…\u00A0more');
    });

    testWidgets('mentions, hashtags and addresses keep their own taps', (tester) async {
      final bench = await _pump(tester, [
        timelineCard(
          'a',
          words: '',
          extra: {
            'postHtml':
                '<p>Thanks <a href="/members/m1">@Priya Nambiar</a> and <a href="/companies/c1">@Acme</a> #hvac '
                'www.icr.org.in</p>',
          },
        ),
      ]);
      await tester.tapOnText(find.textRange.ofSubstring('@Priya Nambiar'));
      await tester.tapOnText(find.textRange.ofSubstring('@Acme'));
      await tester.tapOnText(find.textRange.ofSubstring('#hvac'));
      await tester.tapOnText(find.textRange.ofSubstring('www.icr.org.in'));
      expect(bench.nav, ['profile:m1', 'company:c1', 'path:/community?tag=hvac', 'link:https://www.icr.org.in']);
    });

    testWidgets('an excerpt says "more" even when it fits; its tap reads the whole words first', (tester) async {
      final card = timelineCard('a', words: 'A post cut by the list…')..remove('postHtml');
      final whole = {
        ...timelineCard('a', words: 'A post cut by the list and the rest of it.'),
        'bodyHtml': '<p>A post cut by the list and the rest of it.</p>',
      }..remove('postHtml');
      final bench = await _pump(tester, [card], main: true, routes: {'GET /forum/threads/slug-a': (_) => whole});
      final cut = tester.widget<RichText>(find.descendant(of: _key('li-body-more:a'), matching: find.byType(RichText)));
      expect(cut.text.toPlainText(), 'A post cut by the list…\u00A0more');
      await tester.tap(_key('li-body:a'));
      await _settle(tester);
      expect(bench.api.to('GET', '/forum/threads/slug-a'), hasLength(1));
      expect(find.text('A post cut by the list and the rest of it.', findRichText: true), findsOneWidget);
      expect(_key('li-body-more:a'), findsNothing);
    });

    testWidgets("a discussion opens with its title in 600, then its excerpt", (tester) async {
      await _pump(tester, [timelineCard('d', kind: 'DISCUSSION', words: 'What do you check first?')]);
      final text = tester.widget<RichText>(find.descendant(of: _key('li-body:d'), matching: find.byType(RichText)));
      expect(text.text.toPlainText(), 'Discussion d\nWhat do you check first?');
      TextStyle? styleOf(String words) {
        TextStyle? found;
        text.text.visitChildren((span) {
          if (span is TextSpan && span.text == words) found = span.style;
          return found == null;
        });
        return found;
      }

      expect(styleOf('Discussion d'), LiType.bodyTitle);
      expect(styleOf('What do you check first?'), LiType.body);
    });

    testWidgets('on the post page the words are open, with no line above and no X', (tester) async {
      await _pump(tester, [
        timelineCard('a', words: '', extra: {'postHtml': long}, source: 'DISCOVER'),
      ], inPostPage: true);
      expect(_key('li-body-more:a'), findsNothing);
      expect(find.textContaining('take away?', findRichText: true), findsOneWidget);
      expect(_key('li-context:a'), findsNothing);
      expect(_key('li-hide:a'), findsNothing);
      expect(_key('li-more:a'), findsOneWidget);
    });
  });

  group('media and boxes', () {
    testWidgets('one photo is as tall as its shape: a portrait one fitted in 4:5 with white bars, a wide one at '
        '1.91:1', (tester) async {
      useLinkedInPhone(tester);
      final bundle = await _pictures(tester, {'tall.png': const Size(300, 600), 'wide.png': const Size(1200, 400)});
      Widget photo(String name) => PostPhotos(
        itemId: name,
        images: [FeedPicture.asset('assets/images/demo/$name')],
        alts: const [],
        onOpen: (_) {},
      );
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: bundle,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Column(children: [photo('tall.png'), photo('wide.png')]),
          ),
        ),
      );
      await _precache(tester);
      final width = liPhoneSize.width;
      final tall = tester.getRect(_key('li-photo:tall.png:0'));
      expect(tall.height, closeTo(width / 0.8, 0.01), reason: 'no taller than 4:5');
      expect(tall.width, closeTo(tall.height * 0.5, 0.01), reason: 'fitted whole, white at its sides');
      expect(tall.center.dx, closeTo(width / 2, 0.01));
      final wide = tester.getRect(_key('li-photo:wide.png:0'));
      expect(wide.height, closeTo(width / 1.91, 0.01), reason: 'no wider than 1.91:1');
      expect(wide.width, closeTo(width, 0.01));
    });

    testWidgets('several photos in the website\'s layouts, 2 dp apart; the fifth counts the rest', (tester) async {
      final bench = await _pump(
        tall: 3000,
        tester,
        [
          timelineCard('two', images: const ['p1.jpg', 'p2.jpg']),
          timelineCard('three', images: const ['p1.jpg', 'p2.jpg', 'p3.jpg']),
          timelineCard('four', images: const ['p1.jpg', 'p2.jpg', 'p3.jpg', 'p1.jpg']),
          timelineCard('six', images: const ['p1.jpg', 'p2.jpg', 'p3.jpg', 'p1.jpg', 'p2.jpg', 'p3.jpg']),
        ],
        assets: const {
          'p1.jpg': 'post_green_tower.jpg',
          'p2.jpg': 'post_rooftop_hvac.jpg',
          'p3.jpg': 'post_control_room.jpg',
        },
      );
      final w = liPhoneSize.width;
      Rect r(String id, int i) => tester.getRect(_key('li-photo:$id:$i'));
      // Two side by side.
      expect(r('two', 0).size.width, closeTo((w - 2) / 2, 0.01));
      expect(r('two', 1).left - r('two', 0).right, closeTo(2, 0.01));
      expect(r('two', 0).top, r('two', 1).top);
      // Three: one wide over two.
      expect(r('three', 0).width, closeTo(w, 0.01));
      expect(r('three', 1).top - r('three', 0).bottom, closeTo(2, 0.01));
      expect(r('three', 1).width, closeTo((w - 2) / 2, 0.01));
      // Four: one wide over three, a square in all.
      expect(r('four', 3).bottom - r('four', 0).top, closeTo(w, 0.01));
      expect(r('four', 1).width, closeTo((w - 4) / 3, 0.01));
      // Five or more: two over three, "+1" on the fifth.
      expect(_key('li-photo:six:5'), findsNothing);
      expect(r('six', 0).width, closeTo((w - 2) / 2, 0.01));
      expect(r('six', 2).width, closeTo((w - 4) / 3, 0.01));
      expect(find.descendant(of: _key('li-photo:six:4'), matching: find.text('+1')), findsOneWidget);

      await tester.ensureVisible(_key('li-photo:three:2'));
      await tester.tap(_key('li-photo:three:2'));
      expect(bench.opened, ['photos:three:2']);
    });

    // A post's photos are kept up to 2560 px: decoded whole, one tile held 18.75 MiB of the 100 MiB image cache, so a
    // few photo posts pushed the rest out (the API serves smaller WebP copies at `?w=`, api_contract.md §1.3).
    test('a stored picture is asked at the served width at or above the drawn pixels; anything else as it is', () {
      const api = 'https://dev.icr.org.in/api/v1';
      const uploads = 'https://dev.icr.org.in/uploads';
      expect(AppConfig.uploadWidthFor(42), 64);
      expect(AppConfig.uploadWidthFor(126), 128);
      expect(AppConfig.uploadWidthFor(128), 128);
      expect(AppConfig.uploadWidthFor(357), 512);
      expect(AppConfig.uploadWidthFor(1080), 1024, reason: 'the largest served');
      expect(AppConfig.sizedUpload('$uploads/a1b2.jpg', 126, apiBase: api), '$uploads/a1b2.jpg?w=128');
      expect(AppConfig.sizedUpload('$uploads/photo.PNG', 1080, apiBase: api), '$uploads/photo.PNG?w=1024');
      expect(AppConfig.sizedUpload('$uploads/x.webp', 300, apiBase: api), '$uploads/x.webp?w=512');
      for (final other in [
        '$uploads/clip.mp4', // a video
        '$uploads/checklist.pdf', // a document
        '$uploads/a.jpg?w=64', // already asked
        '$uploads/nested/a.jpg', // not a stored file name
        'https://media.licdn.com/dms/image/a.jpg', // another site's picture
        'https://icr.org.in/uploads/a.jpg', // another server's upload
        'https://dev.icr.org.in/share-image/certificate/c1', // a website page
      ]) {
        expect(AppConfig.sizedUpload(other, 126, apiBase: api), other, reason: other);
      }
    });

    testWidgets('a feed photo is asked and decoded at its tile\'s size, an avatar at its circle\'s', (tester) async {
      useLinkedInPhone(tester);
      final uploads = '${AppConfig.uploadsOrigin()}/uploads';
      Widget photos(String id, int n) => PostPhotos(
        itemId: id,
        images: [for (var i = 0; i < n; i++) FeedPicture.network('$uploads/$id$i.jpg')],
        alts: const [],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ListView(
            children: [
              photos('one', 1),
              photos('five', 5),
              FeedAvatar(photo: FeedPicture.network('$uploads/face.jpg'), initials: 'KR', size: LiLook.avatar),
              FeedAvatar(photo: FeedPicture.network('https://media.licdn.com/face.jpg'), initials: 'PN', size: 16),
            ],
          ),
        ),
      );
      (String, int) asked(String key) {
        final image = tester.widget<Image>(find.descendant(of: _key(key), matching: find.byType(Image)));
        final resized = image.image as ResizeImage;
        return ((resized.imageProvider as CachedNetworkImageProvider).url, resized.width!);
      }

      // One photo across the 1080 px screen: the largest copy. The upper pair of five: 537 px squares, cropped to
      // fill, so the copy above them. The lower three: 357 px squares.
      expect(asked('li-photo:one:0'), ('$uploads/one0.jpg?w=1024', 1024));
      expect(asked('li-photo:five:0'), ('$uploads/five0.jpg?w=1024', 1024));
      expect(asked('li-photo:five:3'), ('$uploads/five3.jpg?w=512', 512));
      // An author's 48 dp circle is 126 px on this screen; a 16 dp face 42 px, and another site's picture is decoded
      // at that size too.
      final avatars = tester.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage)).toList();
      expect((avatars[0].imageUrl, avatars[0].memCacheWidth), ('$uploads/face.jpg?w=128', 126));
      expect((avatars[1].imageUrl, avatars[1].memCacheWidth), ('https://media.licdn.com/face.jpg', 42));
      await tester.pumpWidget(const SizedBox());
    });

    group("a video's first frame", () {
      final log = <String>[];
      setUp(() {
        log.clear();
        VideoFrames.create = (url) => _FakeVideo(url, log);
      });
      tearDown(VideoFrames.reset);

      Finder frames() => find.byType(VideoPlayer);

      /// The videos [verb] was done to, in order ("init", "dispose", "volume", "play").
      List<String> did(String verb) => [
        for (final line in log)
          if (line.startsWith('$verb ')) line.substring(verb.length + 1),
      ];

      testWidgets('is read for the tiles on screen, two at most, never played, and let go off screen', (tester) async {
        useLinkedInPhone(tester);
        const tile = SizedBox(height: 20);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(
                key: const ValueKey('list'),
                children: [
                  // Three tiles on the first screen (231 dp each), then two far below.
                  const PostVideoTile(url: 'https://cdn.test/v0.mp4'),
                  tile,
                  const PostVideoTile(url: 'https://cdn.test/v1.mp4'),
                  tile,
                  const PostVideoTile(url: 'https://cdn.test/v2.mp4'),
                  const SizedBox(height: 1400),
                  const PostVideoTile(url: 'https://cdn.test/v3.mp4'),
                  const PostVideoTile(url: 'https://cdn.test/v4.mp4'),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // The third tile on screen waits: two frames at once, and none of them heard.
        expect(did('init'), ['v0.mp4', 'v1.mp4']);
        expect(did('volume'), ['v0.mp4 0.0', 'v1.mp4 0.0']);
        expect(VideoFrames.held, 2);
        expect(frames(), findsNWidgets(2), reason: 'each drawn under its play button');
        expect(
          tester.getRect(find.descendant(of: find.byType(PostVideoTile).first, matching: find.byType(FittedBox))),
          tester.getRect(find.byType(PostVideoTile).first),
          reason: 'filling its 16:9 tile',
        );

        // The first two scroll away: let go, and the third, still on screen, takes a turn.
        await tester.drag(_key('list'), const Offset(0, -600));
        await tester.pumpAndSettle();
        expect(did('dispose'), ['v0.mp4', 'v1.mp4']);
        expect(did('init'), ['v0.mp4', 'v1.mp4', 'v2.mp4']);
        expect(VideoFrames.held, 1);

        // Further down, the last two.
        await tester.drag(_key('list'), const Offset(0, -1500));
        await tester.pumpAndSettle();
        expect(VideoFrames.held, 2);
        expect(did('dispose'), ['v0.mp4', 'v1.mp4', 'v2.mp4']);
        expect(did('init'), ['v0.mp4', 'v1.mp4', 'v2.mp4', 'v3.mp4', 'v4.mp4']);
        expect(did('play'), isEmpty, reason: 'nothing plays by itself');

        // Gone with its page: every player let go.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(VideoFrames.held, 0);
        expect(did('dispose'), ['v0.mp4', 'v1.mp4', 'v2.mp4', 'v3.mp4', 'v4.mp4']);
      });

      testWidgets('a page over the tile lets its frame go; a video that cannot be read keeps the dark tile', (
        tester,
      ) async {
        useLinkedInPhone(tester);
        VideoFrames.create = (url) =>
            url.path.endsWith('bad.mp4') ? _FakeVideo(url, log, fails: true) : _FakeVideo(url, log);
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ListView(
                  children: [
                    const PostVideoTile(url: 'https://cdn.test/bad.mp4'),
                    const PostVideoTile(url: 'https://cdn.test/v0.mp4'),
                    TextButton(
                      onPressed: () => Navigator.of(
                        context,
                      ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('over')))),
                      child: const Text('open'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(log, containsAll(['init bad.mp4', 'dispose bad.mp4', 'init v0.mp4']));
        expect(VideoFrames.held, 1);
        expect(frames(), findsOneWidget, reason: 'the bad one stays dark');
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(VideoFrames.held, 0, reason: 'covered by a page');
        expect(log, contains('dispose v0.mp4'));
      });
    });

    testWidgets('a video opens the player; a document opens its file; an article its page', (tester) async {
      final bench = await _pump(tester, [
        timelineCard('v', videos: const ['/uploads/clip.mp4']),
        timelineCard(
          'f',
          extra: {
            'file': {'uploadId': 'b1.pdf', 'fileName': 'audit-checklist.pdf', 'fileSize': 1258291},
          },
        ),
        timelineCard(
          'r',
          extra: {
            'article': {
              'id': 'ar1',
              'slug': 'cutting-tender-cycles',
              'title': 'Cutting tender cycles',
              'excerpt': 'Three weeks, not six.',
              'coverUrl': null,
              'readMinutes': 4,
            },
          },
        ),
      ]);
      expect(find.text('audit-checklist.pdf'), findsOneWidget);
      expect(find.text('PDF · 1.2 MB'), findsOneWidget);
      expect(find.text('Article · 4 min read'), findsOneWidget);
      await tester.tap(_key('li-video:v'));
      await tester.ensureVisible(_key('li-file:f'));
      await tester.tap(_key('li-file:f'));
      await tester.ensureVisible(_key('li-article:r'));
      await tester.tap(_key('li-article:r'));
      expect(bench.nav, [
        'video:http://api.test/uploads/clip.mp4',
        'link:http://api.test/uploads/b1.pdf',
        'path:/blogs/cutting-tender-cycles',
      ]);
    });

    testWidgets("a repost with words boxes its original; a gone original says so", (tester) async {
      await _pump(tester, [
        timelineCard(
          'r',
          words: 'Worth a read.',
          extra: {
            'repostOf': {
              'id': 'o',
              'slug': 'o',
              'title': 'How we cut our tender cycle',
              'kind': 'DISCUSSION',
              'excerpt': 'One shared thread for every clarification.',
              'author': member('u-o', 'Deepa Nair', headline: 'Category Manager'),
              'createdAt': fixtureNow.subtract(const Duration(days: 3)).toIso8601String(),
            },
          },
        ),
        timelineCard('g', words: 'Gone now.', extra: {'repostGone': true}),
      ]);
      expect(find.descendant(of: _key('li-repost-of:r'), matching: find.text('Deepa Nair')), findsOneWidget);
      expect(find.descendant(of: _key('li-repost-of:r'), matching: find.text('3d')), findsOneWidget);
      expect(find.text('How we cut our tender cycle'), findsOneWidget);
      expect(find.text('One shared thread for every clarification.'), findsOneWidget);
      expect(find.text('The post this shared is no longer available.'), findsOneWidget);
    });

    testWidgets("an older build's repost, written as words, is drawn as the API's: no title or link, the original "
        'boxed', (tester) async {
      // Owner, 29 Dec 2026: Home drew "Repost: <title>" over "↻ Reposted from <name> “<title>” <link>", and the link
      // opened the website. The list sends such words flattened to one line and cut at 220 characters.
      Map<String, Object?> legacy(String id, String words) =>
          timelineCard(id, kind: 'DISCUSSION', words: words, extra: {'title': 'Repost: How we cut our tender cycle'});
      await _pump(
        tester,
        [
          legacy('r', '↻ Reposted from Deepa Nair “How we cut our tender cycle” https://icr.org.in/community/slug-o'),
          // Cut inside the quote: the repost's whole words name the original, and hold the reposter's words after it.
          legacy('c', 'Agreed. ↻ Reposted from Deepa Nair “How we cut our tender…'),
          legacy('g', '↻ Reposted from Sam Roy “Removed since” https://icr.org.in/community/slug-gone'),
        ],
        routes: {
          'GET /forum/threads/slug-o': (_) => {
            ...timelineCard(
              'o',
              kind: 'DISCUSSION',
              words: 'One shared thread for every clarification.',
              author: member('u-o', 'Deepa Nair', headline: 'Category Manager'),
              age: const Duration(days: 3),
              extra: {'title': 'How we cut our tender cycle'},
            ),
            'bodyHtml': '<p>One shared thread for every clarification.</p>',
          },
          'GET /forum/threads/slug-c': (_) => {
            ...legacy('c', ''),
            'bodyHtml':
                '<p>Agreed.</p><p>↻ Reposted from Deepa Nair<br>“How we cut our tender cycle”<br>'
                'https://icr.org.in/community/slug-o</p><p>Saves a week.</p>',
          },
          'GET /forum/threads/slug-gone': (_) => _refusal(404, 'Discussion not found'),
        },
        tall: 2400,
      );
      await _settle(tester);

      expect(find.textContaining('Repost:', findRichText: true), findsNothing);
      expect(find.textContaining('Reposted from', findRichText: true), findsNothing);
      expect(find.textContaining('icr.org.in', findRichText: true), findsNothing);
      for (final id in ['r', 'c']) {
        final box = _key('li-repost-of:$id');
        expect(
          find.descendant(of: box, matching: find.text('Deepa Nair')),
          findsOneWidget,
          reason: id,
        );
        expect(
          find.descendant(of: box, matching: find.text('How we cut our tender cycle')),
          findsOneWidget,
          reason: id,
        );
        expect(
          find.descendant(of: box, matching: find.text('One shared thread for every clarification.')),
          findsOneWidget,
          reason: id,
        );
      }
      expect(find.descendant(of: _key('li-repost-of:r'), matching: find.text('3d')), findsOneWidget);
      // The cut one's own words, before and after the quote, once its whole words are read.
      expect(
        find.descendant(of: _key('li-card:c'), matching: find.textContaining('Saves a week.', findRichText: true)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _key('li-card:c'), matching: find.textContaining('Agreed.', findRichText: true)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _key('li-repost-of:g'),
          matching: find.text('The post this shared is no longer available.'),
        ),
        findsOneWidget,
      );
    });

    testWidgets("an older build's repost waits in an empty box while its original is read", (tester) async {
      final read = Completer<Object?>();
      await _pump(
        tester,
        [
          timelineCard(
            'r',
            kind: 'DISCUSSION',
            words: '↻ Reposted from Deepa Nair “How we cut our tender cycle” https://icr.org.in/community/slug-o',
            extra: {'title': 'Repost: How we cut our tender cycle'},
          ),
        ],
        routes: {'GET /forum/threads/slug-o': (_) => read.future},
      );
      expect(find.descendant(of: _key('li-repost-of:r'), matching: _key('li-repost-waiting')), findsOneWidget);
      expect(find.textContaining('Reposted from', findRichText: true), findsNothing);
      read.complete(_refusal(404, 'Discussion not found'));
      await _settle(tester);
      expect(find.descendant(of: _key('li-repost-of:r'), matching: _key('li-repost-waiting')), findsNothing);
      expect(find.text('The post this shared is no longer available.'), findsOneWidget);
    });
  });

  group('the poll', () {
    Map<String, Object?> poll({
      List<String> mine = const [],
      bool closed = false,
      bool resultsHidden = false,
      bool multiple = false,
      List<int> votes = const [20, 12, 10],
    }) => {
      'id': 'poll-1',
      'question': 'Which check do you run first?',
      'totalVotes': votes.fold<int>(0, (a, b) => a + b),
      'options': [
        {'id': 'o1', 'label': 'Fire systems', 'votes': resultsHidden ? 0 : votes[0]},
        {'id': 'o2', 'label': 'HVAC', 'votes': resultsHidden ? 0 : votes[1]},
        {'id': 'o3', 'label': 'Lifts', 'votes': resultsHidden ? 0 : votes[2]},
      ],
      'myOptionId': mine.isEmpty ? null : mine.first,
      'myOptionIds': mine,
      'allowMultiple': multiple,
      'closesAt': fixtureNow.add(const Duration(days: 6)).toIso8601String(),
      'closed': closed,
      'anonymous': false,
      'resultsHidden': resultsHidden,
    };

    testWidgets('pills before a vote; a tap votes and the bars show; Undo takes it back', (tester) async {
      final bench = await _pump(
        tester,
        [
          timelineCard('q', extra: {'poll': poll()}),
        ],
        routes: {
          'POST /forum/threads/q/poll/vote': (_) => poll(mine: ['o2'], votes: [20, 13, 10]),
          'DELETE /forum/threads/q/poll/vote': (_) => poll(),
        },
      );
      expect(find.text('Which check do you run first?'), findsOneWidget);
      expect(find.text('42 votes • 6d left', findRichText: true), findsOneWidget);
      expect(find.text('48%'), findsNothing);
      await tester.tap(_key('li-poll-option:q:o2'));
      await _settle(tester);
      expect(bench.api.to('POST', '/forum/threads/q/poll/vote').single.data, {
        'optionIds': ['o2'],
      });
      expect(find.text('47%'), findsOneWidget);
      expect(find.text('30%'), findsOneWidget);
      expect(find.text('23%'), findsOneWidget);
      await tester.tapOnText(find.textRange.ofSubstring('Undo'));
      await _settle(tester);
      expect(bench.api.to('DELETE', '/forum/threads/q/poll/vote'), hasLength(1));
      expect(find.text('30%'), findsNothing);
    });

    testWidgets('a closed poll shows its results and "Poll closed"; withheld results say when they show', (
      tester,
    ) async {
      await _pump(tester, [
        timelineCard('c', extra: {'poll': poll(closed: true)}),
        timelineCard(
          'h',
          extra: {
            'poll': poll(mine: ['o1'], resultsHidden: true),
          },
        ),
      ]);
      expect(find.textContaining('Poll closed', findRichText: true), findsOneWidget);
      expect(find.text('48%'), findsOneWidget);
      expect(find.textContaining('The results show when the poll closes on', findRichText: true), findsOneWidget);
    });

    testWidgets('on portal main a vote has no Undo', (tester) async {
      await _pump(tester, [
        timelineCard(
          'q',
          extra: {
            'poll': poll(mine: ['o1']),
          },
        ),
      ], main: true);
      expect(find.textContaining('Undo', findRichText: true), findsNothing);
    });

    testWidgets('a multiple-choice pick is added and taken away, but never the last one (as the website)', (
      tester,
    ) async {
      // On portal main the route that takes a vote back does not exist (404): a press that emptied the picks used to
      // call it and showed "Cannot DELETE …".
      final bench = await _pump(
        tester,
        [
          timelineCard('q', extra: {'poll': poll(multiple: true)}),
        ],
        main: true,
        routes: {
          'POST /forum/threads/q/poll/vote': (o) {
            final ids = ((o.data as Map)['optionIds'] as List).cast<String>();
            return poll(multiple: true, mine: ids, votes: [20 + (ids.contains('o1') ? 1 : 0), 12, 10]);
          },
          'DELETE /forum/threads/q/poll/vote': (_) => _refusal(404, 'Cannot DELETE /api/v1/forum/threads/q/poll/vote'),
        },
      );
      await tester.tap(_key('li-poll-option:q:o1'));
      await _settle(tester);
      expect(bench.api.to('POST', '/forum/threads/q/poll/vote').last.data, {
        'optionIds': ['o1'],
      });
      // The results are up; a press on the only pick keeps it, and says nothing (no refusal to show either).
      await tester.tap(_key('li-poll-option:q:o1'));
      await _settle(tester);
      expect(bench.api.to('DELETE', '/forum/threads/q/poll/vote'), isEmpty);
      expect(bench.api.to('POST', '/forum/threads/q/poll/vote'), hasLength(1));
      expect(find.byType(SnackBar), findsNothing);
      expect(bench.controller.postById('q')!.poll!.myOptionIds, ['o1']);
      // A second pick is added, and either may then be taken away.
      await tester.tap(_key('li-poll-option:q:o3'));
      await _settle(tester);
      expect(bench.api.to('POST', '/forum/threads/q/poll/vote').last.data, {
        'optionIds': ['o1', 'o3'],
      });
      await tester.tap(_key('li-poll-option:q:o1'));
      await _settle(tester);
      expect(bench.api.to('POST', '/forum/threads/q/poll/vote').last.data, {
        'optionIds': ['o3'],
      });
    });

    testWidgets('on the LinkedIn pass too, only "Undo" takes a vote back, never a press on the last pick', (
      tester,
    ) async {
      final bench = await _pump(
        tester,
        [
          timelineCard(
            'q',
            extra: {
              'poll': poll(multiple: true, mine: ['o2']),
            },
          ),
        ],
        routes: {'DELETE /forum/threads/q/poll/vote': (_) => poll(multiple: true)},
      );
      await tester.tap(_key('li-poll-option:q:o2'));
      await _settle(tester);
      expect(bench.api.to('DELETE', '/forum/threads/q/poll/vote'), isEmpty);
      await tester.tapOnText(find.textRange.ofSubstring('Undo'));
      await _settle(tester);
      expect(bench.api.to('DELETE', '/forum/threads/q/poll/vote'), hasLength(1));
    });
  });

  group('the action bar', () {
    testWidgets('Like: a tap likes, the glyph turns into its face and the count takes its ink; again takes it back', (
      tester,
    ) async {
      final bench = await _pump(tester, [
        timelineCard('a', likes: 30, reactions: const {'LIKE': 20, 'CELEBRATE': 6, 'LOVE': 4}),
      ]);
      expect(find.descendant(of: _key('li-like:a'), matching: find.text('30')), findsOneWidget);
      await tester.tap(_key('li-like:a'));
      await _settle(tester);
      expect(bench.api.to('POST', '/forum/threads/a/vote').single.data, {'value': 1, 'reaction': 'LIKE'});
      expect(
        tester.widget<ReactionBadge>(find.descendant(of: _key('li-like:a'), matching: find.byType(ReactionBadge))).kind,
        ReactionKind.like,
      );
      final count = tester.widget<Text>(find.descendant(of: _key('li-like:a'), matching: find.text('31')));
      expect(count.style!.color, reactionInk(ReactionKind.like));
      await tester.tap(_key('li-like:a'));
      await _settle(tester);
      expect(bench.api.to('DELETE', '/forum/threads/a/vote'), hasLength(1));
      expect(find.descendant(of: _key('li-like:a'), matching: find.text('30')), findsOneWidget);
    });

    testWidgets('held 450 ms, Like opens the six reactions above it; a face reacts', (tester) async {
      // The second post, with room above its bar (at the top of the screen the pill opens under the button).
      final bench = await _pump(tester, [
        timelineCard('top'),
        timelineCard('a', likes: 1, reactions: const {'LIKE': 1}),
      ]);
      await tester.longPress(_key('li-like:a'));
      await tester.pumpAndSettle();
      for (final api in ['LIKE', 'CELEBRATE', 'SUPPORT', 'LOVE', 'INSIGHTFUL', 'FUNNY']) {
        expect(_key('li-reaction:$api'), findsOneWidget);
      }
      final pill = tester.getRect(_key('li-reaction-picker'));
      expect(pill.bottom, lessThan(tester.getRect(_key('li-like:a')).top), reason: 'above the button');
      await tester.tap(_key('li-reaction:CELEBRATE'));
      await tester.pumpAndSettle();
      await _settle(tester);
      expect(_key('li-reaction-picker'), findsNothing);
      expect(bench.api.to('POST', '/forum/threads/a/vote').single.data, {'value': 1, 'reaction': 'CELEBRATE'});
      final count = tester.widget<Text>(find.descendant(of: _key('li-like:a'), matching: find.text('2')));
      expect(count.style!.color, reactionInk(ReactionKind.celebrate));
    });

    testWidgets('sliding to a face lifts it and names it; lifting the finger there picks it', (tester) async {
      final bench = await _pump(tester, [timelineCard('a')]);
      final gesture = await tester.startGesture(tester.getCenter(_key('li-like:a')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(_key('li-reaction-picker'), findsOneWidget);
      await gesture.moveTo(tester.getCenter(_key('li-reaction:INSIGHTFUL')));
      await tester.pumpAndSettle();
      expect(find.text('Insightful'), findsOneWidget, reason: 'its name above the lifted face');
      await gesture.up();
      await tester.pumpAndSettle();
      await _settle(tester);
      expect(bench.api.to('POST', '/forum/threads/a/vote').single.data, {'value': 1, 'reaction': 'INSIGHTFUL'});
    });

    testWidgets('a tap outside closes the picker; the reaction given is taken back by picking it again', (
      tester,
    ) async {
      final bench = await _pump(tester, [
        timelineCard('a', likes: 1, reactions: const {'SUPPORT': 1}, myReaction: 'SUPPORT'),
      ]);
      await tester.longPress(_key('li-like:a'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(_key('li-reaction-picker'), findsNothing);
      expect(bench.api.to('POST', '/forum/threads/a/vote'), isEmpty);
      await tester.longPress(_key('li-like:a'));
      await tester.pumpAndSettle();
      await tester.tap(_key('li-reaction:SUPPORT'));
      await tester.pumpAndSettle();
      await _settle(tester);
      expect(bench.api.to('DELETE', '/forum/threads/a/vote'), hasLength(1));
    });

    testWidgets('Back with the picker open closes it and keeps Home, where Back otherwise leaves the app', (
      tester,
    ) async {
      // Home sits in the shell, whose PopScope lets Back leave the app. Android then gives Back to the app only while
      // the framework says it handles it (the root's navigation notification, `setFrameworkHandlesBack`); otherwise
      // the system closes the app (device check, 1 Dec 2026).
      final handled = <bool>[];
      final bench = await _pump(tester, [timelineCard('a')], shell: handled.add);
      expect(handled.last, isFalse, reason: 'on Home with nothing open, Back leaves the app');
      await tester.longPress(_key('li-like:a'));
      await tester.pumpAndSettle();
      expect(_key('li-reaction-picker'), findsOneWidget);
      expect(handled.last, isTrue, reason: 'while the picker is open, the app takes Back');

      // The system's Back, as Android sends it to an app that takes it.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_key('li-reaction-picker'), findsNothing);
      expect(_key('li-card:a'), findsOneWidget, reason: 'the page is still there');
      expect(bench.api.to('POST', '/forum/threads/a/vote'), isEmpty);
      expect(handled.last, isFalse, reason: 'with the picker closed, Back leaves the app again');

      // Closed by a tap instead, it lets go of Back all the same.
      await tester.longPress(_key('li-like:a'));
      await tester.pumpAndSettle();
      expect(handled.last, isTrue);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(handled.last, isFalse);
    });

    testWidgets('portal main offers four faces: no Love, no Funny', (tester) async {
      await _pump(tester, [timelineCard('a')], main: true);
      await tester.longPress(_key('li-like:a'));
      await tester.pumpAndSettle();
      expect(_key('li-reaction:LIKE'), findsOneWidget);
      expect(_key('li-reaction:INSIGHTFUL'), findsOneWidget);
      expect(_key('li-reaction:LOVE'), findsNothing);
      expect(_key('li-reaction:FUNNY'), findsNothing);
    });

    testWidgets('Comment, Repost, Send and the faces open their sheets with the item; counts never say 0', (
      tester,
    ) async {
      final bench = await _pump(tester, [
        timelineCard('a', likes: 1606, reactions: const {'LIKE': 1500, 'LOVE': 106}, replyCount: 64, repostCount: 0),
      ]);
      expect(find.descendant(of: _key('li-like:a'), matching: find.text('1,606')), findsOneWidget);
      expect(find.descendant(of: _key('li-comment:a'), matching: find.text('64')), findsOneWidget);
      expect(find.descendant(of: _key('li-repost:a'), matching: find.byType(Text)), findsNothing);
      expect(find.descendant(of: _key('li-send:a'), matching: find.byType(Text)), findsNothing);
      await tester.tap(_key('li-comment:a'));
      await tester.tap(_key('li-repost:a'));
      await tester.tap(_key('li-send:a'));
      await tester.tap(_key('li-faces:a'));
      expect(bench.opened, ['comments:a', 'repost:a', 'send:a', 'reactions:a']);
      // The bar is LinkedIn's 44 dp, its items 2 dp apart from 12 dp in.
      expect(tester.getSize(_key('li-like:a')).height, closeTo(LiLook.actionBar, 0.01));
      expect(tester.getTopLeft(_key('li-like:a')).dx, closeTo(32 / LiLook.refDpr, 0.01));
    });

    testWidgets('no Comment when comments are off, no Repost on a post that may not be reposted, no faces at 0', (
      tester,
    ) async {
      await _pump(tester, [
        timelineCard('off', extra: {'commentScope': 'NOBODY', 'commentsOff': true}),
        timelineCard('fol', audience: 'FOLLOWERS'),
        timelineCard(
          'prv',
          extra: {
            'group': {'kind': 'GROUP', 'id': 'g', 'name': 'Inner circle', 'slug': 'inner', 'private': true},
          },
        ),
      ]);
      expect(_key('li-comment:off'), findsNothing);
      expect(_key('li-repost:off'), findsOneWidget);
      expect(_key('li-repost:fol'), findsNothing);
      expect(_key('li-repost:prv'), findsNothing);
      expect(_key('li-faces:off'), findsNothing);
    });

    testWidgets('reacting to the reader\'s own post that waits for review says why not', (tester) async {
      await _pump(tester, [
        timelineCard('p', author: member(timelineViewerId, 'Vivek Vendor'), extra: {'moderation': 'PENDING'}),
      ]);
      await tester.tap(_key('li-like:p'));
      await tester.pump();
      expect(find.text(TimelineController.reactionsOpenAfterApproval), findsOneWidget);
    });

    testWidgets('a narrow phone with large text: the bar shrinks rather than overflows', (tester) async {
      await _pump(tester, [
        timelineCard('a', likes: 123456, reactions: const {'LIKE': 123456}, replyCount: 98765, repostCount: 45678),
      ]);
      tester.view.physicalSize = const Size(320 * 2.625, 2400);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pump();
      expect(tester.takeException(), isNull);
      final bar = tester.getRect(_key('li-send:a'));
      expect(bar.right, lessThanOrEqualTo(320), reason: 'Send stays on screen');
      expect(find.descendant(of: _key('li-like:a'), matching: find.text('123,456')), findsOneWidget);
    });

    testWidgets('"N impressions" under the reader\'s own post only', (tester) async {
      await _pump(tester, [
        timelineCard('mine', author: member(timelineViewerId, 'Vivek Vendor'), extra: {'impressions': 1204}),
        timelineCard('one', author: member(timelineViewerId, 'Vivek Vendor'), extra: {'impressions': 1}),
        timelineCard('theirs', extra: {'impressions': 9}),
      ]);
      expect(find.text('1,204 impressions'), findsOneWidget);
      expect(find.text('1 impression'), findsOneWidget);
      expect(_key('li-impressions:theirs'), findsNothing);
    });
  });

  group('the panels', () {
    testWidgets('hidden: LinkedIn\'s sentence, Undo brings the card back', (tester) async {
      final bench = await _pump(tester, [timelineCard('a', author: member('u-a', 'Kavya Raman'))]);
      await tester.tap(_key('li-hide:a'));
      await _settle(tester);
      expect(find.text(hiddenPanelWords), findsOneWidget);
      expect(find.text('Hide posts by Kavya Raman'), findsOneWidget);
      expect(find.text('Report post'), findsOneWidget);
      expect(find.text('Seems like AI slop'), findsNothing);
      await tester.tap(_key('li-undo:a'));
      await _settle(tester);
      expect(bench.api.to('DELETE', '/timeline/hides/a'), hasLength(1));
      expect(_key('li-card:a'), findsOneWidget);
    });

    testWidgets('"Hide posts by" mutes the author: every card of theirs says so, Undo brings them back', (
      tester,
    ) async {
      final bench = await _pump(tester, [
        timelineCard('a', author: member('u-a', 'Kavya Raman')),
        timelineCard('b', author: member('u-a', 'Kavya Raman')),
      ]);
      await tester.tap(_key('li-hide:a'));
      await _settle(tester);
      await tester.tap(_key('li-panel-mute:a'));
      await _settle(tester);
      expect(bench.api.to('POST', '/timeline/mutes').single.data, {'authorId': 'u-a'});
      expect(find.text(mutedPanelWords('Kavya Raman')), findsNWidgets(2));
      await tester.tap(_key('li-undo:b'));
      await _settle(tester);
      expect(bench.api.to('DELETE', '/timeline/mutes/u-a'), hasLength(1));
      expect(_key('li-card:b'), findsOneWidget);
    });

    testWidgets('"Report post" opens the report form; a reported post has no Undo', (tester) async {
      final bench = await _pump(tester, [timelineCard('a'), timelineCard('b')]);
      await tester.tap(_key('li-hide:a'));
      await _settle(tester);
      await tester.tap(_key('li-panel-report:a'));
      expect(bench.nav, ['report:a']);
      bench.controller.markReported(bench.controller.posts.last);
      await tester.pump();
      expect(find.text(reportedPanelWords), findsOneWidget);
      expect(_key('li-undo:b'), findsNothing);
    });

    testWidgets('no "Hide posts by" on portal main, nor for an author the reader follows', (tester) async {
      await _pump(tester, [timelineCard('a', author: member('u-a', 'Kavya Raman'))], main: true);
      await tester.tap(_key('li-hide:a'));
      await _settle(tester);
      expect(_key('li-panel-mute:a'), findsNothing);
      expect(_key('li-panel-report:a'), findsOneWidget);
    });

    testWidgets('a followed author\'s hidden post offers "Unfollow <first name>" first, then "Report post"', (
      tester,
    ) async {
      // LinkedIn's panel offers what to do next; for a followed author "Report post" was all that was left (device
      // check, 1 Dec 2026). Portal main too: following is on every server.
      final bench = await _pump(
        tester,
        [
          timelineCard('a', author: member('u-a', 'Kavya Raman')),
          timelineCard('b', author: member('u-b', 'Priya Nambiar')),
        ],
        main: true,
        routes: {
          'GET /members/me/following': (_) => page([member('u-a', 'Kavya Raman')]),
          'DELETE /members/u-a/follow': (_) => {'followers': 0, 'following': 0, 'viewerFollows': false},
        },
      );
      await tester.tap(_key('li-hide:a'));
      await tester.tap(_key('li-hide:b'));
      await _settle(tester);
      expect(_key('li-panel-unfollow:b'), findsNothing, reason: 'not followed');
      final unfollow = _key('li-panel-unfollow:a');
      expect(find.descendant(of: unfollow, matching: find.text('Unfollow Kavya')), findsOneWidget);
      expect(tester.getRect(unfollow).height, closeTo(LiLook.panelRow, 0.01));
      expect(tester.getTopLeft(unfollow).dy, lessThan(tester.getTopLeft(_key('li-panel-report:a')).dy));
      await tester.tap(unfollow);
      await _settle(tester);
      expect(bench.api.to('DELETE', '/members/u-a/follow'), hasLength(1));
      expect(find.text('You unfollowed Kavya Raman.'), findsOneWidget);
      expect(_key('li-panel-unfollow:a'), findsNothing, reason: 'no longer followed');
      expect(_key('li-panel:a'), findsOneWidget, reason: 'the post stays hidden');
    });

    testWidgets('on the LinkedIn pass the row offers "Hide posts by" once the author is no longer followed', (
      tester,
    ) async {
      await _pump(
        tester,
        [timelineCard('a', author: member('u-a', 'Kavya Raman'))],
        routes: {
          'GET /members/me/following': (_) => page([member('u-a', 'Kavya Raman')]),
          'DELETE /members/u-a/follow': (_) => {'followers': 0, 'following': 0, 'viewerFollows': false},
        },
      );
      await tester.tap(_key('li-hide:a'));
      await _settle(tester);
      expect(_key('li-panel-unfollow:a'), findsOneWidget);
      expect(_key('li-panel-mute:a'), findsNothing);
      await tester.tap(_key('li-panel-unfollow:a'));
      await _settle(tester);
      expect(_key('li-panel-unfollow:a'), findsNothing);
      expect(_key('li-panel-mute:a'), findsOneWidget);
    });

    testWidgets('a failed hide brings the card back and says so', (tester) async {
      await _pump(tester, [timelineCard('a')], routes: {'POST /timeline/hides': (_) => _refusal(500, 'Down')});
      await tester.tap(_key('li-hide:a'));
      await _settle(tester);
      expect(_key('li-card:a'), findsOneWidget);
      expect(find.text(TimelineController.hideFailed), findsOneWidget);
    });
  });

  group('the photos full screen', () {
    testWidgets('a photo opens the viewer in the timeline\'s scope: Like likes the post, the sheets are the card\'s', (
      tester,
    ) async {
      final bench = await _pump(
        tester,
        [
          timelineCard('a', words: 'Rooftop units, before and after.', images: const ['p1.jpg', 'p2.jpg'], likes: 3),
        ],
        assets: const {'p1.jpg': 'post_green_tower.jpg', 'p2.jpg': 'post_rooftop_hvac.jpg'},
        realPhotos: true,
      );
      await tester.tap(_key('li-photo:a:1'));
      await tester.pumpAndSettle();
      expect(find.byType(PostPhotoViewer), findsOneWidget);
      expect(find.bySemanticsLabel('Photo 2 of 2'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('viewer-like')), matching: find.text('3')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('viewer-like')));
      await _settle(tester);
      expect(bench.api.to('POST', '/forum/threads/a/vote'), hasLength(1));
      expect(find.descendant(of: find.byKey(const ValueKey('viewer-like')), matching: find.text('4')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('viewer-comments')));
      await tester.tap(find.byKey(const ValueKey('viewer-repost')));
      await tester.tap(find.byKey(const ValueKey('viewer-share')));
      await tester.tap(find.byKey(const ValueKey('viewer-more')));
      expect(bench.opened, ['comments:a', 'repost:a', 'send:a', 'menu:a']);
      expect(find.text('Rooftop units, before and after.', findRichText: true), findsOneWidget);
      // The timeline hears that a photo was opened.
      await tester.runAsync(bench.controller.flushSignals);
      final sent = bench.api.to('POST', '/timeline/signals').single.data as Map;
      expect((sent['signals'] as List).single, containsPair('photoOpened', true));
    });

    testWidgets("the viewer's three dots hand the menu the post as it is now: once saved, it offers Unsave", (
      tester,
    ) async {
      final bench = await _pump(
        tester,
        [
          timelineCard('a', author: member('u-a', 'Kavya Raman'), images: const ['p1.jpg']),
        ],
        assets: const {'p1.jpg': 'post_green_tower.jpg'},
        realPhotos: true,
        routes: {
          'POST /forum/threads/a/save': (_) => {'saved': true},
        },
      );
      await tester.tap(_key('li-photo:a:0'));
      await tester.pumpAndSettle();
      // The menu's Save, as the real menu runs it once its row is tapped.
      bench.menuAction = (_, p) async {
        await bench.controller.toggleSave(p);
      };
      await tester.tap(find.byKey(const ValueKey('viewer-more')));
      await _settle(tester);
      expect(postMenuItems(bench.controller, bench.menus.last), contains(PostMenuItem.save));
      expect(bench.controller.postById('a')!.saved, isTrue);
      bench.menuAction = null;
      await tester.tap(find.byKey(const ValueKey('viewer-more')));
      await _settle(tester);
      // A copy from when the viewer opened offered Save again, whose tap unsaved the post under "Post saved".
      expect(bench.menus.last.saved, isTrue);
      expect(postMenuItems(bench.controller, bench.menus.last), contains(PostMenuItem.unsave));
    });

    testWidgets("deleted from the viewer's three dots: the viewer closes, then the post page it was opened from", (
      tester,
    ) async {
      var pageClosed = 0;
      bool? viewerGoneFirst;
      final bench = await _pump(
        tester,
        [
          timelineCard('a', images: const ['p1.jpg']),
        ],
        assets: const {'p1.jpg': 'post_green_tower.jpg'},
        realPhotos: true,
        inPostPage: true,
        onPageDeleted: () {
          pageClosed++;
          // The page's own close pops the route on top: the viewer has to be gone by then.
          viewerGoneFirst = ModalRoute.of(tester.element(find.byType(LiPostCard, skipOffstage: false)))!.isCurrent;
        },
      );
      // What the menu does once "Delete post" went through on a post whose photos are open: it closes the viewer
      // with `true` (the menu's own part).
      bench.menuAction = (viewer, _) async => Navigator.of(viewer).pop(true);
      await tester.tap(_key('li-photo:a:0'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('viewer-more')));
      await tester.pumpAndSettle();
      expect(find.byType(PostPhotoViewer), findsNothing);
      expect(pageClosed, 1);
      expect(viewerGoneFirst, isTrue);

      // Closed any other way, the page stays.
      await tester.tap(_key('li-photo:a:0'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('viewer-back')));
      await tester.pumpAndSettle();
      expect(find.byType(PostPhotoViewer), findsNothing);
      expect(pageClosed, 1);
    });

    testWidgets("the real menu's Delete post, from the viewer: the viewer closes with true and the page goes", (
      tester,
    ) async {
      var pageClosed = 0;
      final bench = await _pump(
        tester,
        [
          timelineCard('a', author: member(timelineViewerId, 'Vivek Vendor'), images: const ['p1.jpg']),
        ],
        assets: const {'p1.jpg': 'post_green_tower.jpg'},
        routes: {
          'DELETE /forum/threads/a': (_) => {'success': true},
        },
        realPhotos: true,
        inPostPage: true,
        onPageDeleted: () => pageClosed++,
      );
      bench.menuAction = showTimelinePostMenu;
      await tester.tap(_key('li-photo:a:0'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('viewer-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu:delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-yes')));
      await tester.pumpAndSettle();
      expect(bench.api.to('DELETE', '/forum/threads/a'), hasLength(1));
      // Review R23: the viewer is not left open on a post that is gone, and the post page under it closes too.
      expect(find.byType(PostPhotoViewer), findsNothing);
      expect(pageClosed, 1);
    });

    testWidgets("the real menu's Block, from the viewer: once blocked, the viewer closes", (tester) async {
      final bench = await _pump(
        tester,
        [
          timelineCard('a', author: member('u-a', 'Kavya Raman'), images: const ['p1.jpg']),
        ],
        assets: const {'p1.jpg': 'post_green_tower.jpg'},
        realPhotos: true,
      );
      bench.menuAction = showTimelinePostMenu;
      await tester.tap(_key('li-photo:a:0'));
      await tester.pumpAndSettle();

      // Not blocked after all ("Cancel"): the photos stay.
      await tester.tap(find.byKey(const ValueKey('viewer-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu:block')));
      await tester.pumpAndSettle();
      expect(bench.nav, contains('block:u-a'));
      expect(find.byType(PostPhotoViewer), findsOneWidget);

      // Blocked: the viewer closes.
      bench.blocks = true;
      await tester.tap(find.byKey(const ValueKey('viewer-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu:block')));
      await tester.pumpAndSettle();
      expect(find.byType(PostPhotoViewer), findsNothing);
    });

    testWidgets('the author and the members named in the words open from the viewer, though the card has gone', (
      tester,
    ) async {
      final bench = await _pump(
        tester,
        [
          timelineCard('a', author: member('u-a', 'Kavya Raman'), images: const ['p1.jpg']),
        ],
        assets: const {'p1.jpg': 'post_green_tower.jpg'},
        realPhotos: true,
      );
      await tester.tap(_key('li-photo:a:0'));
      await tester.pumpAndSettle();
      // The author blocked from elsewhere while the photos are open (the comments over them): the card leaves the
      // list under the viewer, and a profile pushed from the card's place could not open.
      BlockEvents.note('u-a', blocked: true);
      await tester.pumpAndSettle();
      expect(_key('li-card:a'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('viewer-author')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(bench.nav, ['profile:u-a']);
    });
  });
}

// --- the bench ----------------------------------------------------------------------------------------------------

Finder _key(String key) => find.byKey(ValueKey(key));

RenderParagraph _paragraph(WidgetTester tester, String key) =>
    tester.renderObject<RenderParagraph>(find.descendant(of: _key(key), matching: find.byType(RichText)));

/// How many rows a paragraph draws.
int _rows(RenderParagraph paragraph) {
  final length = paragraph.text.toPlainText().length;
  final boxes = paragraph.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: length));
  return boxes.map((b) => b.top.round()).toSet().length;
}

const _author = FeedAuthor(id: 'u-p', name: 'Priya Nambiar');

FeedPost _post({
  ThreadKind kind = ThreadKind.post,
  String title = 'A title',
  String body = 'Words',
  String? bodyHtml,
}) => FeedPost(
  id: 'x',
  slug: 'x',
  author: _author,
  createdAt: DateTime(2026, 12),
  title: title,
  body: body,
  bodyHtml: bodyHtml,
  kind: kind,
);

Map<String, Object?> _reason(
  String source, {
  Map<String, Object?>? actor,
  String? action,
  Map<String, Object?>? followedBy,
  String? topic,
}) => {
  'source': source,
  'actor': actor,
  'action': action,
  'topic': topic,
  'group': null,
  'inGroup': false,
  'degree': null,
  'mutualCount': 0,
  'reaction': null,
  'followedBy': followedBy,
};

(int, String) _refusal(int status, String message) => (status, jsonEncode({'statusCode': status, 'message': message}));

/// What the card asked the rest of the app to do.
class _Bench {
  _Bench(Map<String, Handler> routes) : api = FakeForum(routes);

  final FakeForum api;
  late TimelineController controller;
  final nav = <String>[];
  final opened = <String>[];

  TimelineNav get timelineNav => TimelineNav(
    // A profile is pushed from the place that asks, as the app's opener does (`Navigator.of`): a place that has left
    // the screen fails here as it would there.
    openProfile: (place, id) async {
      Navigator.of(place);
      nav.add('profile:$id');
    },
    openCompany: (_, id) async => nav.add('company:$id'),
    openPath: (_, path) async => nav.add('path:$path'),
    openLink: (_, href) async => nav.add('link:$href'),
    openMessages: (_, {userId}) async => nav.add('messages:$userId'),
    openVideo: (_, url) async => nav.add('video:$url'),
    openNotifications: (_) async {},
    openSearch: (_) async {},
    openAccount: (_) async {},
    openRailTab: (_, _) {},
    report: (_, post, {reply}) async {
      nav.add('report:${post.id}');
      return true;
    },
    confirmBlock: (_, member) async {
      nav.add('block:${member.id}');
      return blocks;
    },
    share: (_, _, _) async {},
    copyLink: (_, _) async {},
  );

  /// What `Block <name>?` answers (true: the reader blocked them).
  bool blocks = false;

  /// Every post the ⋮ menu was handed, as it was handed.
  final menus = <FeedPost>[];

  /// What the ⋮ menu does once it has recorded the post (a test that needs the menu to act, as the real one would).
  Future<void> Function(BuildContext context, FeedPost post)? menuAction;

  CardSheets sheets({required bool realPhotos}) => CardSheets(
    menu: (context, p) async {
      opened.add('menu:${p.id}');
      menus.add(p);
      await menuAction?.call(context, p);
    },
    comments: (_, p) async => opened.add('comments:${p.id}'),
    repost: (_, p) async => opened.add('repost:${p.id}'),
    send: (_, p) async => opened.add('send:${p.id}'),
    reactions: (_, p) async => opened.add('reactions:${p.id}'),
    photos: realPhotos ? openTimelinePhotos : (_, p, i) async => opened.add('photos:${p.id}:$i'),
  );
}

/// The timeline over [cards], each drawn as a card in a list as Home draws them: read through the real controller
/// and API mapping (portal [main]'s relations route answers 404), with the hides, mutes and votes the cards send
/// answered.
///
/// With [shell], the page sits as Home sits in the app's shell, under a `PopScope` that lets Back leave the app, and
/// [shell] hears what the app tells the system about Back (`canHandlePop` of the root's navigation notifications,
/// which Android reads as "the app takes Back"). With [onPageDeleted], the cards sit on the post page of the first
/// (its `TimelinePostPageScope`), which calls it to close.
Future<_Bench> _pump(
  WidgetTester tester,
  List<Map<String, Object?>> cards, {
  bool main = false,
  Map<String, Handler> routes = const {},
  Map<String, String> assets = const {},
  bool realPhotos = false,
  bool inPostPage = false,
  double? tall,
  ValueChanged<bool>? shell,
  VoidCallback? onPageDeleted,
}) async {
  useLinkedInPhone(tester);
  // A phone stretched downwards, LinkedIn's width and density kept, for posts that do not fit one screen.
  if (tall != null) tester.view.physicalSize = Size(liPhonePixels.width, tall * LiLook.refDpr);
  final ids = [for (final c in cards) c['id'] as String];
  final authors = {for (final c in cards) (c['author'] as Map)['id'] as String};
  final bench = _Bench({
    ...timelineQuietRoutes(),
    'GET /timeline': (_) => timelinePage(cards),
    'POST /timeline/hides': (_) => {'success': true},
    'POST /timeline/mutes': (_) => {'success': true},
    for (final id in ids) ...{
      'DELETE /timeline/hides/$id': (_) => {'success': true},
      'POST /forum/threads/$id/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
      'DELETE /forum/threads/$id/vote': (_) => {'value': 0, 'reaction': null, 'changed': -1},
    },
    for (final id in authors) 'DELETE /timeline/mutes/$id': (_) => {'success': true},
    if (main) 'GET /network/relations': (_) => _refusal(404, 'Not found'),
    ...routes,
  });
  bench.controller = TimelineController(
    OfflineTimeline(timelineRepositoryOn(bench.api), assets: assets),
    timers: const _QuietTimers(),
  );
  addTearDown(bench.controller.dispose);
  await tester.runAsync(bench.controller.start);
  final page = Scaffold(
    body: TimelineScope(
      controller: bench.controller,
      nav: bench.timelineNav,
      observeLifecycle: false,
      child: Provider<CardSheets>.value(
        value: bench.sheets(realPhotos: realPhotos),
        child: Builder(
          builder: (context) {
            final posts = context.watch<TimelineController>().posts;
            final list = ListView(
              children: [
                for (final p in posts) ...[
                  LiPostCard(key: ValueKey(p.id), post: p, inPostPage: inPostPage),
                  const SizedBox(height: LiLook.gap),
                ],
              ],
            );
            if (onPageDeleted == null) return list;
            return TimelinePostPageScope(postId: ids.first, onDeleted: onPageDeleted, onComment: () {}, child: list);
          },
        ),
      ),
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      onNavigationNotification: shell == null
          ? null
          : (notification) {
              shell(notification.canHandlePop);
              return true;
            },
      home: shell == null ? page : PopScope(canPop: true, child: page),
    ),
  );
  await _settle(tester);
  await _precache(tester);
  return bench;
}

/// Lets the 10 ms relations window, the API's answers and the frames they cause run.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<void> _precache(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump();
}

/// Pictures of given sizes under `assets/images/demo/<name>`, on top of the app's assets.
Future<AssetBundle> _pictures(WidgetTester tester, Map<String, Size> sizes) async {
  final bytes = <String, Uint8List>{};
  await tester.runAsync(() async {
    for (final e in sizes.entries) {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(Offset.zero & e.value, Paint()..color = const Color(0xFF24476E));
      final image = await recorder.endRecording().toImage(e.value.width.round(), e.value.height.round());
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      bytes['assets/images/demo/${e.key}'] = png!.buffer.asUint8List();
    }
  });
  return _PictureBundle(bytes);
}

class _PictureBundle extends CachingAssetBundle {
  _PictureBundle(this.extra);

  final Map<String, Uint8List> extra;

  @override
  Future<ByteData> load(String key) async {
    final bytes = extra[key];
    if (bytes != null) return ByteData.sublistView(bytes);
    return rootBundle.load(key);
  }

  @override
  Future<ui.ImmutableBuffer> loadBuffer(String key) async {
    final bytes = extra[key];
    if (bytes != null) return ui.ImmutableBuffer.fromUint8List(bytes);
    return rootBundle.loadBuffer(key);
  }
}

/// Timers that never fire: no signals flush and no new-posts check runs by itself. Relations still gather in their
/// 10 ms window.
class _QuietTimers extends TimelineTimers {
  const _QuietTimers();

  @override
  Timer periodic(Duration every, void Function() tick) => Timer(const Duration(days: 365), () {});
}

/// A player that reads a "frame" with no platform behind it: it says what it was asked to do. [fails] makes the read
/// fail as an unreachable video does.
class _FakeVideo extends VideoPlayerController {
  _FakeVideo(super.url, this.log, {this.fails = false}) : super.networkUrl();

  final List<String> log;
  final bool fails;

  String get _name => Uri.parse(dataSource).pathSegments.last;

  @override
  Future<void> initialize() async {
    log.add('init $_name');
    if (fails) throw Exception('unreachable');
    value = value.copyWith(isInitialized: true, size: const Size(640, 360), duration: const Duration(seconds: 30));
  }

  @override
  Future<void> play() async => log.add('play $_name');

  @override
  Future<void> setVolume(double volume) async => log.add('volume $_name $volume');

  @override
  Future<void> dispose() async {
    log.add('dispose $_name');
    await super.dispose();
  }
}
