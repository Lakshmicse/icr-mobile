/// Reposts older app builds wrote as words ([RepostQuote]: a discussion titled "Repost: …" whose words quote the
/// original's author, title and link), drawn as the API's reposts are (owner, 29 Dec 2026: "the Repost should show
/// like the LinkedIn Style"): the reposter's own words, if any, with the original boxed under them, read by its slug.
/// No "Repost: …" title, no quote lines and no link out to the website. Pure Dart: the card, its words and the
/// controller read these.
library;

import '../../feed/feed_models.dart';
import '../../feed/repost_quote.dart';
import 'post_text.dart';

/// What a post's words say about the original an older build's repost quotes.
class LegacyQuote {
  const LegacyQuote({required this.rest, this.slug});

  /// The reposter's own words: all of them once the quote is whole; only those before it while a list's excerpt has
  /// cut the quote short (the rest come with the whole post).
  final String rest;

  /// The original's slug, from the quote's link; null while an excerpt has cut the link off.
  final String? slug;
}

/// [post]'s words as runs, its title left out: its sanitised HTML once read whole, else the list's excerpt.
List<PostRun> rawWordsOf(FeedPost post) {
  final html = post.bodyHtml;
  return html != null ? postRunsFromHtml(html) : postRunsFromPlain(post.body.trim());
}

/// The quote in [post]'s words ([words] when the caller has them as runs already), or null when it is not an older
/// build's repost.
LegacyQuote? legacyQuoteOf(FeedPost post, {List<PostRun>? words}) {
  // Cheap first: every form the API sends keeps these words as they are (plain ASCII, never an entity).
  if (!(post.bodyHtml ?? post.body).contains('Reposted from')) return null;
  return legacyQuoteIn(plainOf(words ?? rawWordsOf(post)), whole: post.hasWholeText);
}

/// The quote in [text], or null when there is none. [whole] says [text] is the post's whole words rather than a list's
/// excerpt: an excerpt cut short ("…") inside the quote is still a quote, its original named once the whole words are
/// read; words that name no original (no link to one), whole or not cut, are only words and are drawn as they are.
LegacyQuote? legacyQuoteIn(String text, {bool whole = true}) {
  final quote = RepostQuote.of(text);
  if (quote != null) return LegacyQuote(rest: quote.rest, slug: quote.slug);
  final at = text.indexOf(RepostQuote.marker);
  if (at < 0) return null;
  // The quote is there but not whole: an excerpt cut it short, or its title does not read as one. A link to a
  // discussion after it still names the original, and the words after that link are the reposter's.
  final tail = text.substring(at);
  final link = _communityLink.firstMatch(tail);
  if (link == null) {
    return !whole && text.trimRight().endsWith('…') ? LegacyQuote(rest: text.substring(0, at).trim()) : null;
  }
  final end = at + link.end;
  return LegacyQuote(
    rest: '${text.substring(0, at)}${text.substring(end)}'.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim(),
    slug: link.group(1),
  );
}

/// A link to a discussion: its slug, and whatever follows it up to a space (a fragment, a query).
final _communityLink = RegExp(r'/community/([A-Za-z0-9._~-]+)\S*');

/// [original] (a post read by its slug) as the box the API's `repostOf` fills: its author, age, title, opening words
/// (one line of them, as the API's excerpt is) and first picture or video.
RepostedPost repostedFrom(FeedPost original) {
  final text = plainOf(rawWordsOf(original));
  final words = legacyQuoteIn(text)?.rest ?? text;
  return RepostedPost(
    id: original.id,
    slug: original.slug,
    title: original.title,
    excerpt: words.replaceAll(RegExp(r'\s+'), ' ').trim(),
    kind: original.kind,
    author: original.author,
    createdAt: original.createdAt,
    images: original.images,
    imageAlts: original.imageAlts,
    videos: original.videos,
    article: original.article,
    showFollow: original.showFollow,
  );
}

/// What an older build's repost quotes, once read: the original's box, or [gone] when it was removed or is not the
/// reader's to read.
class LegacyRepost {
  const LegacyRepost.found(RepostedPost this.original);
  const LegacyRepost.gone() : original = null;

  final RepostedPost? original;

  bool get gone => original == null;
}
