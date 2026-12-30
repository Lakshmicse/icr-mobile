import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/links.dart' show SiteRoutes;
import 'package:icr_mobile/core/util/site_policy.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/repost_quote.dart';
import 'package:icr_mobile/features/timeline/card/legacy_repost.dart';
import 'package:icr_mobile/features/timeline/card/post_body.dart';
import 'package:icr_mobile/features/timeline/card/post_text.dart';

/// Reposts older app builds wrote as words ("Repost: …", then "↻ Reposted from", the original's title in quotes and
/// its link) are drawn as LinkedIn draws a repost, and an ICR address in a post opens in the app whichever ICR site it
/// names (owner, 29 Dec 2026: "Repost the links going to the Website … the Repost should show like the LinkedIn
/// Style").
void main() {
  // What the API's list sends for such a repost: its words flattened to one line (`htmlToPlainText`).
  const excerpt =
      '↻ Reposted from Ram K “Digital Library top stats” https://icr.org.in/community/digital-library-top-stats-d6a080';

  FeedPost post({
    String title = 'Repost: Digital Library top stats',
    String body = excerpt,
    String? bodyHtml,
    ThreadKind kind = ThreadKind.discussion,
  }) => FeedPost(
    id: 'r1',
    slug: 'repost-r1',
    author: const FeedAuthor(id: 'u-p', name: 'Priya Menon'),
    createdAt: DateTime(2026, 11, 2),
    title: title,
    body: body,
    bodyHtml: bodyHtml,
    kind: kind,
  );

  group('RepostQuote reads a list\'s one-line excerpt as well as the whole words', () {
    test('the excerpt: author, title, slug, nothing left over', () {
      final q = RepostQuote.of(excerpt)!;
      expect(q.author, 'Ram K');
      expect(q.title, 'Digital Library top stats');
      expect(q.slug, 'digital-library-top-stats-d6a080');
      expect(q.rest, '');
    });

    test('the reposter\'s words after the quote stay theirs, on one line or after a break', () {
      expect(RepostQuote.of('$excerpt Worth a look.')!.rest, 'Worth a look.');
      expect(RepostQuote.of('Worth a look. $excerpt')!.rest, 'Worth a look.');
    });

    test('a title holding quotes runs to the quote the link follows', () {
      final q = RepostQuote.of('↻ Reposted from A “The “smart” building” https://icr.org.in/community/smart-1')!;
      expect(q.title, 'The “smart” building');
      expect(q.slug, 'smart-1');
    });

    test('an excerpt cut inside the quote is not a whole quote', () {
      expect(RepostQuote.of('↻ Reposted from Ram K “Digital Library top…'), isNull);
    });
  });

  group('legacyQuoteIn', () {
    test('a whole quote names the original and the reposter\'s own words', () {
      final q = legacyQuoteIn(
        '↻ Reposted from Ram K\n“Digital Library top stats”\n'
        'https://icr.org.in/community/dl-1\n\nMy take.',
      )!;
      expect(q.slug, 'dl-1');
      expect(q.rest, 'My take.');
    });

    test('an excerpt cut inside the quote: no slug yet, only the words before it', () {
      final q = legacyQuoteIn('Have a look. ↻ Reposted from Ram K “Digital Library top…', whole: false)!;
      expect(q.slug, isNull);
      expect(q.rest, 'Have a look.');
    });

    test('words that name no original are only words, whole or not cut', () {
      // A local test post: the quote's title and link were deleted before it was sent.
      expect(legacyQuoteIn('↻ Reposted from Ram K'), isNull);
      expect(legacyQuoteIn('↻ Reposted from Ram K', whole: false), isNull);
      expect(legacyQuoteIn('↻ Reposted from Ram K Great points…'), isNull, reason: 'whole words ending in …');
    });

    test('a quote whose title does not read as one still names the original by its link', () {
      final q = legacyQuoteIn('↻ Reposted from Ram K “Odd title https://icr.org.in/community/odd-2?x=1 Yes.')!;
      expect(q.slug, 'odd-2');
      expect(q.rest, 'Yes.');
    });

    test('ordinary words are no repost', () {
      expect(legacyQuoteIn('Reposted from nobody: https://icr.org.in/community/x'), isNull);
      expect(legacyQuoteIn(''), isNull);
    });
  });

  group('postWordsOf', () {
    test('a post that only opens with the quote\'s first words, and names no original, keeps its title and words', () {
      final words = postWordsOf(post(title: 'Repost: Mentions check', body: '↻ Reposted from Ram K'));
      expect(plainOf(words), 'Repost: Mentions check\n↻ Reposted from Ram K');
    });

    test('an older build\'s repost draws neither its "Repost: …" title nor the quote and its link', () {
      expect(postWordsOf(post()), isEmpty);
    });

    test('only the reposter\'s own words are left, from the excerpt or the whole words', () {
      expect(plainOf(postWordsOf(post(body: '$excerpt Worth a look.'))), 'Worth a look.');
      final whole = post(
        bodyHtml:
            '<p>↻ Reposted from Ram K<br>“Digital Library top stats”<br>'
            '<a href="https://icr.org.in/community/dl-1">https://icr.org.in/community/dl-1</a></p><p>Worth a look.</p>',
      );
      expect(plainOf(postWordsOf(whole)), 'Worth a look.');
    });

    test('a discussion that is no repost keeps its title over its words', () {
      final words = postWordsOf(post(title: 'Chillers', body: 'Which do you run?'));
      expect(words.first, const PostRun('Chillers', title: true));
      expect(plainOf(words), 'Chillers\nWhich do you run?');
    });
  });

  test('repostedFrom boxes the original as the API\'s repostOf does: one line of its words', () {
    final original = FeedPost(
      id: 'o1',
      slug: 'dl-1',
      author: const FeedAuthor(id: 'u-r', name: 'Ram K', headline: 'Librarian'),
      createdAt: DateTime(2026, 10, 30),
      title: 'Digital Library top stats',
      body: '',
      bodyHtml: '<p>Downloads doubled.</p><p>Views too.</p>',
      images: const [FeedPicture.network('http://api.test/uploads/a.jpg')],
    );
    final box = repostedFrom(original);
    expect(box.id, 'o1');
    expect(box.slug, 'dl-1');
    expect(box.title, 'Digital Library top stats');
    expect(box.author.name, 'Ram K');
    expect(box.excerpt, 'Downloads doubled. Views too.');
    expect(box.images.single.url, 'http://api.test/uploads/a.jpg');
    expect(box.hasTitle, isTrue);
  });

  group('an ICR address is a page of the site the app reaches', () {
    final dev = Uri.parse('https://dev.icr.org.in');
    final prod = Uri.parse('https://icr.org.in');

    test('production, www and dev addresses land on the app\'s site, path, query and fragment kept', () {
      expect(
        SitePolicy.onSite(Uri.parse('https://icr.org.in/community/dl-1?reply=r2#top'), site: dev),
        Uri.parse('https://dev.icr.org.in/community/dl-1?reply=r2#top'),
      );
      expect(
        SitePolicy.onSite(Uri.parse('https://www.icr.org.in/jobs'), site: dev),
        Uri.parse('https://dev.icr.org.in/jobs'),
      );
      expect(
        SitePolicy.onSite(Uri.parse('https://dev.icr.org.in/community/x'), site: prod),
        Uri.parse('https://icr.org.in/community/x'),
      );
      expect(
        SitePolicy.onSite(Uri.parse('https://icr.org.in/events'), site: Uri.parse('http://10.0.2.2:3000')),
        Uri.parse('http://10.0.2.2:3000/events'),
      );
    });

    test('the app\'s own site is itself; anyone else\'s address is not ICR\'s', () {
      final page = Uri.parse('https://icr.org.in/community/x');
      expect(SitePolicy.onSite(page, site: prod), same(page));
      expect(SitePolicy.onSite(Uri.parse('https://example.com/community/x'), site: prod), isNull);
      expect(SitePolicy.onSite(Uri.parse('https://icr.org.in.example.com/x'), site: prod), isNull);
      expect(SitePolicy.onSite(Uri.parse('mailto:hello@icr.org.in'), site: prod), isNull);
    });

    test('the app opens a dev address on its own screen for the page', () {
      final asked = <Uri>[];
      SiteRoutes.resolver = (uri) {
        asked.add(uri);
        return uri.path.startsWith('/community/') ? (BuildContext context) async {} : null;
      };
      addTearDown(() => SiteRoutes.resolver = null);
      // Tests reach production (no SITE_URL or API_BASE_URL given): a dev address is that page there.
      expect(SiteRoutes.inApp(Uri.parse('https://dev.icr.org.in/community/dl-1')), isNotNull);
      expect(asked.single, Uri.parse('https://icr.org.in/community/dl-1'));
      expect(SiteRoutes.hasScreen(Uri.parse('https://www.icr.org.in/community/dl-1')), isTrue);
      expect(SiteRoutes.inApp(Uri.parse('https://example.com/community/dl-1')), isNull);
    });
  });
}
