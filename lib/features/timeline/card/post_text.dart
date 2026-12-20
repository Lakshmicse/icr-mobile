/// A post's words as the card draws them: runs of text, each plain, bold, a discussion's title, or a link (a web
/// address, a tagged member or company, a `#hashtag`, a page of ICR). Pure Dart: [PostWords] turns them into spans.
///
/// The API sends a timeline post's words as sanitised HTML (`postHtml`, api_contract §1.4: `p h1-h4 ul ol li strong b
/// em i a br blockquote code pre hr`), a discussion's as a plain excerpt until its whole body is read. LinkedIn draws
/// either as one block of 14 sp words (spec §3.3): paragraphs and line breaks kept, a blank paragraph one blank row,
/// bold runs at 700, links, mentions and hashtags in blue at 700. The website links `#topic` and bare addresses when
/// it renders (`postLinks.ts`), so the card does too.
library;

import '../../../core/util/link_spans.dart' show splitLinks;
import '../../feed/forum_json.dart';

/// Where a link in the words goes.
enum PostLinkKind {
  /// A web address (`https://…`, `www.…`, `mailto:`): the browser, or the app's own screen for an ICR address.
  web,

  /// A tagged member (`/members/<id>`): their profile.
  member,

  /// A tagged company (`/companies/<id>`): its page.
  company,

  /// A `#topic`: the Community's posts with that tag (`/community?tag=<topic>`).
  hashtag,

  /// Any other page of ICR by its path.
  path,
}

/// A link's target: [value] is the address, the member's or company's id, the tag (lower case, no "#") or the path.
class PostLink {
  const PostLink(this.kind, this.value);

  final PostLinkKind kind;
  final String value;

  @override
  bool operator ==(Object other) => other is PostLink && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);

  @override
  String toString() => 'PostLink(${kind.name}, $value)';
}

/// One run of a post's words.
class PostRun {
  const PostRun(this.text, {this.bold = false, this.title = false, this.link});

  final String text;

  /// A bold run of the words (14 sp, 700).
  final bool bold;

  /// A discussion's title, which opens its words (14 sp, 600).
  final bool title;

  /// Where a tap goes; null for words.
  final PostLink? link;

  PostRun withText(String text) => PostRun(text, bold: bold, title: title, link: link);

  @override
  bool operator ==(Object other) =>
      other is PostRun && other.text == text && other.bold == bold && other.title == title && other.link == link;

  @override
  int get hashCode => Object.hash(text, bold, title, link);

  @override
  String toString() => 'PostRun(${[text, if (bold) 'bold', if (title) 'title', ?link].join(', ')})';
}

/// The runs' words, one string.
String plainOf(List<PostRun> runs) => runs.map((r) => r.text).join();

/// A `#topic` the website links (`HASHTAG` in `postLinks.ts`): 2 to 32 letters, digits or "_" after a "#" that
/// starts the words or follows a space or "(".
final hashtagPattern = RegExp(r'(^|[\s(])#([\p{L}\p{N}_]{2,32})', unicode: true);

/// A post's sanitised HTML as runs: paragraphs, headings, list items, quotes and code blocks each a line of their
/// own (an empty paragraph a blank line, as LinkedIn keeps them), `<br>` a line break, bold and headings bold, links
/// by where they go, then every `#topic` and bare web address in the words linked. Pictures and videos are left out
/// (the card draws them). Blank lines before the first words and after the last are dropped.
List<PostRun> postRunsFromHtml(String html) {
  final paragraphs = <List<PostRun>>[];
  var current = <PostRun>[];
  var open = false;
  var bold = 0;
  final links = <PostLink?>[];
  final lists = <int?>[];
  var inPre = 0;

  void startBlock() {
    if (open) paragraphs.add(current);
    current = <PostRun>[];
    open = true;
  }

  void endBlock() {
    if (!open) return;
    paragraphs.add(current);
    current = <PostRun>[];
    open = false;
  }

  void add(String text) {
    if (text.isEmpty) return;
    if (!open) {
      // Whitespace between blocks is the source's layout; words outside any block (a body not wrapped in <p>) make a
      // paragraph of their own.
      if (text.trim().isEmpty) return;
      current = <PostRun>[];
      open = true;
    }
    current.add(PostRun(text, bold: bold > 0, link: links.isEmpty ? null : links.last));
  }

  final token = RegExp(r'<(/?)([a-zA-Z][a-zA-Z0-9]*)([^>]*)>|([^<]+)|<');
  for (final m in token.allMatches(html)) {
    final text = m.group(4);
    if (text != null) {
      var value = ForumJson.decodeEntities(text);
      if (inPre == 0) value = value.replaceAll(RegExp(r'\s+'), ' ');
      add(value);
      continue;
    }
    if (m.group(2) == null) {
      add('<');
      continue;
    }
    final closing = m.group(1) == '/';
    final tag = m.group(2)!.toLowerCase();
    final attrs = m.group(3) ?? '';
    switch (tag) {
      case 'p' || 'div' || 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6' || 'blockquote':
        if (closing) {
          endBlock();
          if (tag.startsWith('h') && tag.length == 2) bold = bold > 0 ? bold - 1 : 0;
        } else {
          startBlock();
          if (tag.startsWith('h') && tag.length == 2) bold++;
        }
      case 'pre':
        if (closing) {
          endBlock();
          inPre = inPre > 0 ? inPre - 1 : 0;
        } else {
          startBlock();
          inPre++;
        }
      case 'br':
        add('\n');
      case 'hr':
        endBlock();
      case 'strong' || 'b':
        bold += closing ? (bold > 0 ? -1 : 0) : 1;
      case 'a':
        if (closing) {
          if (links.isNotEmpty) links.removeLast();
        } else {
          links.add(_linkOf(attrs));
        }
      case 'ul' || 'ol':
        endBlock();
        if (closing) {
          if (lists.isNotEmpty) lists.removeLast();
        } else {
          lists.add(tag == 'ol' ? 1 : null);
        }
      case 'li':
        if (closing) {
          endBlock();
        } else {
          startBlock();
          final number = lists.isEmpty ? null : lists.last;
          if (number != null) lists[lists.length - 1] = number + 1;
          final depth = lists.length > 1 ? '    ' * (lists.length - 1) : '';
          // The item's mark is words of its own, never bold or linked.
          current.add(PostRun('$depth${number == null ? '•' : '$number.'} '));
        }
    }
  }
  endBlock();

  // Each paragraph trimmed at its edges (whitespace between tags is layout), a <br> that ends one dropped (an empty
  // `<p><br></p>` is one blank line, as a browser draws it), then blank paragraphs at either end dropped.
  final lines = [for (final p in paragraphs) _trimParagraph(p)];
  while (lines.isNotEmpty && lines.first.isEmpty) {
    lines.removeAt(0);
  }
  while (lines.isNotEmpty && lines.last.isEmpty) {
    lines.removeLast();
  }
  final runs = <PostRun>[];
  for (var i = 0; i < lines.length; i++) {
    if (i > 0) runs.add(const PostRun('\n'));
    runs.addAll(lines[i]);
  }
  return linkify(_merged(runs));
}

/// A plain text (an excerpt) as runs, its `#topic`s and web addresses linked.
List<PostRun> postRunsFromPlain(String text) => text.isEmpty ? const [] : linkify([PostRun(text)]);

/// [runs] with every `#topic` and bare web address in their words (runs that link nowhere yet) made links.
List<PostRun> linkify(List<PostRun> runs) {
  final out = <PostRun>[];
  for (final run in runs) {
    if (run.link != null || run.title) {
      out.add(run);
      continue;
    }
    for (final part in splitLinks(run.text)) {
      final uri = part.link;
      if (uri != null) {
        out.add(PostRun(part.text, bold: run.bold, link: PostLink(PostLinkKind.web, uri.toString())));
        continue;
      }
      var at = 0;
      for (final m in hashtagPattern.allMatches(part.text)) {
        final start = m.start + m.group(1)!.length;
        if (start > at) out.add(run.withText(part.text.substring(at, start)));
        final tag = m.group(2)!;
        out.add(PostRun('#$tag', bold: run.bold, link: PostLink(PostLinkKind.hashtag, tag.toLowerCase())));
        at = m.end;
      }
      if (at < part.text.length) out.add(run.withText(part.text.substring(at)));
    }
  }
  return _merged(out);
}

/// What an `<a href>` in the words points at, or null for an address no one may follow.
PostLink? _linkOf(String attrs) {
  final m = RegExp(r'''href\s*=\s*(?:"([^"]*)"|'([^']*)')''', caseSensitive: false).firstMatch(attrs);
  final raw = ForumJson.decodeEntities(m?.group(1) ?? m?.group(2) ?? '').trim();
  if (raw.isEmpty) return null;
  final member = RegExp(r'^/members/([A-Za-z0-9_\-]+)/?$').firstMatch(raw);
  if (member != null) return PostLink(PostLinkKind.member, member.group(1)!);
  final company = RegExp(r'^/companies/([A-Za-z0-9_\-]+)/?$').firstMatch(raw);
  if (company != null) return PostLink(PostLinkKind.company, company.group(1)!);
  if (raw.startsWith('/')) return PostLink(PostLinkKind.path, raw);
  final uri = Uri.tryParse(raw);
  if (uri == null || !const {'http', 'https', 'mailto'}.contains(uri.scheme.toLowerCase())) return null;
  return PostLink(PostLinkKind.web, raw);
}

/// A paragraph without the spaces at its edges and without a line break that ends it.
List<PostRun> _trimParagraph(List<PostRun> runs) {
  final out = [...runs];
  while (out.isNotEmpty) {
    final last = out.last;
    final trimmed = last.text.replaceFirst(RegExp(r'[ \t]+$'), '');
    if (trimmed.isEmpty) {
      out.removeLast();
    } else if (trimmed.endsWith('\n')) {
      out[out.length - 1] = last.withText(trimmed.substring(0, trimmed.length - 1));
    } else {
      out[out.length - 1] = last.withText(trimmed);
      break;
    }
  }
  while (out.isNotEmpty) {
    final first = out.first;
    final trimmed = first.text.replaceFirst(RegExp(r'^[ \t]+'), '');
    if (trimmed.isEmpty) {
      out.removeAt(0);
    } else {
      out[0] = first.withText(trimmed);
      break;
    }
  }
  // A space next to a line break is layout, not words.
  return [for (final r in out) r.withText(r.text.replaceAll(RegExp(r' *\n *'), '\n'))];
}

/// [runs] with neighbours of the same kind joined, and empty ones dropped.
List<PostRun> _merged(List<PostRun> runs) {
  final out = <PostRun>[];
  for (final r in runs) {
    if (r.text.isEmpty) continue;
    final last = out.isEmpty ? null : out.last;
    if (last != null && last.bold == r.bold && last.title == r.title && last.link == null && r.link == null) {
      out[out.length - 1] = last.withText(last.text + r.text);
    } else {
      out.add(r);
    }
  }
  return out;
}
