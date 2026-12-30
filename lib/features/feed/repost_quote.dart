/// What a repost's words carry about the original. Older app builds wrote a repost from the Forums screens as a new
/// discussion ("Repost: …") that opens with "↻ Reposted from" and the author, the original's title in quotes and its
/// link, and may go on with the reposter's own words. Those discussions are still on the server: reading those lines
/// back is how a card knows to draw the original inside the repost, with its photos and poll (owner, 11 Nov 2026:
/// "reposted post sharing the link rather than images, and poll not coming"). The app now reposts as the website does,
/// through Home's sheet (`timeline/sheets/repost_sheet.dart`, tester report B3, 11 Dec 2026).
///
/// The lines arrive two ways: whole, a line each (a post read by its slug), or as a list's excerpt, which the API
/// flattens to one line, every run of spaces and line breaks one space (`htmlToPlainText`), and cuts at 220
/// characters. Both are read (owner, 29 Dec 2026: Home drew an excerpt's words and its website link instead).
class RepostQuote {
  const RepostQuote({required this.author, required this.title, required this.slug, required this.rest});

  final String author;
  final String title;

  /// The original discussion's slug, from its link.
  final String slug;

  /// The reposter's own words with the quote taken out; empty for an instant repost.
  final String rest;

  /// How the quote opens. Words holding this and no whole quote are an excerpt cut inside the quote.
  static const marker = '↻ Reposted from ';

  // The title runs to the closing quote the link follows, so a quote inside a title does not end it.
  static final _pattern = RegExp(
    r'↻ Reposted from (?<author>[^\n“"]+?)\s*[“"](?<title>[^\n]*?)[”"]\s*'
    r'(?<link>\S*/community/(?<slug>[A-Za-z0-9._~-]+)\S*)',
  );

  /// The quote in [body], or null when the words are not a repost's or the quote in them is cut short.
  static RepostQuote? of(String body) {
    final m = _pattern.firstMatch(body);
    if (m == null) return null;
    return RepostQuote(
      author: m.namedGroup('author')!.trim(),
      title: m.namedGroup('title')!.trim(),
      slug: m.namedGroup('slug')!,
      rest: body.replaceRange(m.start, m.end, '').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim(),
    );
  }
}
