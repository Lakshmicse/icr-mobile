/// An edit of the reader's own post, written back over its stored body (HOME_TIMELINE.md §1.12). The website's post
/// box holds the words with their markup (web_behaviour §3.2: bold, links, "@" mentions of people and companies);
/// this box holds plain words, so the body is taken apart once when the box opens ([PostMarkup.parse]) and the
/// edited words are put back into it on Save ([PostMarkup.rebuild]). Without this an edit of one word sent the whole
/// post back as plain paragraphs, and the box has no tool to put the markup back.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../../feed/feed_models.dart' show Mention;
import '../../feed/forum_json.dart';
import '../../forum/mentions/mention_text.dart' show mentionSpans;

/// A post's stored body and the words the box opens on ([text], as [ForumJson.htmlToText] reads them), with the
/// markup each character of the words sits in.
///
/// [rebuild] writes edited words back. What the words still hold stays exactly as stored: paragraphs, headings,
/// list items, bold and italic runs, links, and mentions (`<a href="/members/{id}">@Name</a>`, and the website's
/// `<a href="/companies/{id}">@Name</a>`). Only what was typed is written anew, as a new post writes it: escaped, a
/// line break as `<br>`, a blank line as a new `<p>`, a person picked from the "@" list as a link to their profile.
/// Typed words take the markup of the words they replace (a word typed over a bold word is bold), else of the words
/// before them, never stretching a link. A mention whose words were changed becomes plain words (the website's box
/// never edits inside one), and a list item whose "• " was deleted becomes a paragraph, as the box showed it.
class PostMarkup {
  PostMarkup._(this.html, this._units) : text = _units.map((u) => u.char).join();

  /// Takes [html] (a post's `postHtml`, or its body without pictures and videos on portal `main`) apart.
  factory PostMarkup.parse(String html) => PostMarkup._(html, (_Reader(html)..read()).words());

  /// The stored body, as it was read.
  final String html;

  /// The words the box opens on.
  final String text;

  /// One for each character of [text].
  final List<_Unit> _units;

  /// [edited] words as the forum's HTML, with [mentions] (the people picked from the "@" list, as
  /// `MentionController.mentionsIn` gives them) linked wherever they were typed. Words as they were give [html].
  String rebuild(String edited, List<Mention> mentions) {
    if (edited == text) return html;
    final origin = _align(text, edited);
    final paragraphs = _paragraphs(edited, origin);
    final used = <_Leaf>{};
    final written = <_Paragraph>[];
    for (final at in paragraphs) {
      written.add(_paragraph(edited, origin, at, used));
    }
    _unlinkChangedMentions(written);
    if (mentions.isNotEmpty) _linkTyped(written, mentions);
    return _write(written);
  }

  _Unit? _unitAt(List<int> origin, int i) => origin[i] < 0 ? null : _units[origin[i]];

  /// The edited words cut into paragraphs, as positions in [edited]: at a blank line (as a new post's words are cut,
  /// `mentionedHtml`) or where the stored body ended a block that is still there. Two stored `<br>` in a row stay
  /// inside their paragraph. Blanks typed at a paragraph's ends go, as a new post's do; stored ones stay.
  List<List<int>> _paragraphs(String edited, List<int> origin) {
    bool blank(int i) => _isSpace(edited.codeUnitAt(i));
    bool lineEnd(int i) => edited.codeUnitAt(i) == 0x0A;
    bool storedBreak(int i) => _unitAt(origin, i)?.kind == _Kind.lineBreak;
    bool blockEnd(int i) => _unitAt(origin, i)?.kind == _Kind.blockEnd;
    bool breaking(int i) => blockEnd(i) || (lineEnd(i) && !storedBreak(i));

    final out = <List<int>>[];
    var current = <int>[];
    var i = 0;
    while (i < edited.length) {
      if (!blank(i)) {
        current.add(i++);
        continue;
      }
      var end = i;
      while (end < edited.length && blank(end)) {
        end++;
      }
      final ends = [
        for (var k = i; k < end; k++)
          if (lineEnd(k)) k,
      ];
      final cut =
          [for (var k = i; k < end; k++) blockEnd(k)].contains(true) ||
          (ends.length >= 2 && ends.any((k) => !storedBreak(k)));
      if (!cut) {
        for (var k = i; k < end; k++) {
          current.add(k);
        }
      } else {
        final first = [
          for (var k = i; k < end; k++)
            if (breaking(k)) k,
        ].first;
        final last = [
          for (var k = i; k < end; k++)
            if (breaking(k)) k,
        ].last;
        for (var k = i; k < first; k++) {
          current.add(k);
        }
        out.add(current);
        current = [for (var k = last + 1; k < end; k++) k];
      }
      i = end;
    }
    out.add(current);
    return [
      for (final p in out)
        if (_trimTyped(p, edited, origin) case final kept when kept.isNotEmpty) kept,
    ];
  }

  /// [positions] without the blanks typed at either end.
  List<int> _trimTyped(List<int> positions, String edited, List<int> origin) {
    bool typedBlank(int i) => origin[i] < 0 && _isSpace(edited.codeUnitAt(i));
    var from = 0;
    var to = positions.length;
    while (from < to && typedBlank(positions[from])) {
      from++;
    }
    while (to > from && typedBlank(positions[to - 1])) {
      to--;
    }
    return positions.sublist(from, to);
  }

  /// One edited paragraph: the block it is written in, and its characters with their markup.
  ///
  /// Its block is the stored one its first kept character comes from (a second paragraph cut from the same block
  /// gets a block like it), or a new `<p>` when everything in it was typed. Characters kept from another block (two
  /// paragraphs joined) move into this one with their own bold, italic and links.
  _Paragraph _paragraph(String edited, List<int> origin, List<int> positions, Set<_Leaf> used) {
    final first = positions.where((i) => origin[i] >= 0).firstOrNull;
    final home = first == null ? null : _units[origin[first]].leaf;
    // The "• " the words show for its list item (its blank goes when the post ends on an empty item).
    final bullet = [...?home?.bullet.where((u) => u.index >= 0)];
    final keepsBullet =
        bullet.isNotEmpty &&
        positions.length >= bullet.length &&
        [for (var k = 0; k < bullet.length; k++) identical(_unitAt(origin, positions[k]), bullet[k])].every((b) => b);
    final List<_Element> blocks;
    var before = const <_Leaf>[];
    if (home == null || (bullet.isNotEmpty && !keepsBullet)) {
      blocks = [_Element.paragraph()];
    } else if (used.add(home)) {
      blocks = home.blocks;
      before = home.before;
    } else {
      blocks = home.blocks.isEmpty
          ? [_Element.paragraph()]
          : [...home.blocks.take(home.blocks.length - 1), home.blocks.last.copy()];
    }

    final items = <_Item>[];
    for (final i in positions) {
      final unit = _unitAt(origin, i);
      if (unit == null) {
        final c = edited[i];
        items.add(_Item(i, c, c == '\n' ? '<br>' : ForumJson.escape(c), []));
      } else if (unit.kind == _Kind.bullet) {
        // The list item's own "• ", drawn by its block; one left in words that are no longer a list item is words.
        if (!(keepsBullet && identical(unit.leaf, home))) items.add(_Item(i, unit.char, unit.char, [], unit: unit));
      } else if (unit.kind != _Kind.blockEnd) {
        items.add(_Item(i, unit.char, unit.raw, [...unit.inline], unit: unit));
      }
    }
    _inherit(items, origin);
    return _Paragraph(blocks, before, items);
  }

  /// Gives each run of typed characters the markup of the stored words it replaces, when those were all marked
  /// alike, else of the kept character before it (or after it, at the paragraph's start), without the link that
  /// character ends (or begins): words typed after a link or a mention are not part of it.
  void _inherit(List<_Item> items, List<int> origin) {
    var k = 0;
    while (k < items.length) {
      if (items[k].unit != null) {
        k++;
        continue;
      }
      var end = k;
      while (end < items.length && items[end].unit == null) {
        end++;
      }
      final inline =
          _replaced(items[k].at, items[end - 1].at, origin) ??
          _around(k > 0 ? items[k - 1].unit : null, end < items.length ? items[end].unit : null);
      for (var j = k; j < end; j++) {
        items[j].inline = [...inline];
      }
      k = end;
    }
  }

  /// The markup of the stored words deleted where typed words now stand (between the kept characters around
  /// [from]..[to] in the edited words), when there were some and they were all marked alike; else null.
  List<_Element>? _replaced(int from, int to, List<int> origin) {
    var before = -1;
    for (var i = from - 1; i >= 0; i--) {
      if (origin[i] >= 0) {
        before = origin[i];
        break;
      }
    }
    var after = _units.length;
    for (var i = to + 1; i < origin.length; i++) {
      if (origin[i] >= 0) {
        after = origin[i];
        break;
      }
    }
    List<_Element>? marks;
    for (var u = before + 1; u < after; u++) {
      final unit = _units[u];
      if (unit.kind != _Kind.text) continue;
      if (marks == null) {
        marks = unit.inline;
      } else if (!_sameElements(marks, unit.inline)) {
        return null;
      }
    }
    return marks;
  }

  List<_Element> _around(_Unit? before, _Unit? after) {
    if (before != null && before.kind != _Kind.bullet) {
      return [
        for (final e in before.inline)
          if (!(e.isLink && _endsAt(e, before))) e,
      ];
    }
    if (after != null && after.kind != _Kind.bullet) {
      return [
        for (final e in after.inline)
          if (!(e.isLink && _startsAt(e, after))) e,
      ];
    }
    return const [];
  }

  bool _endsAt(_Element e, _Unit unit) => unit.index + 1 >= _units.length || !_units[unit.index + 1].inline.contains(e);

  bool _startsAt(_Element e, _Unit unit) => unit.index == 0 || !_units[unit.index - 1].inline.contains(e);

  /// A mention is kept only whole: every character of it kept, together, in one paragraph, nothing typed into it.
  /// Any other is written as plain words (a link the forum would still read as naming someone they no longer do).
  void _unlinkChangedMentions(List<_Paragraph> paragraphs) {
    final mentionLinks = <_Element>{
      for (final u in _units)
        for (final e in u.inline)
          if (e.isMention) e,
    };
    if (mentionLinks.isEmpty) return;
    final items = [
      for (final (p, paragraph) in paragraphs.indexed)
        for (final item in paragraph.items) (p, item),
    ];
    for (final link in mentionLinks) {
      final size = _units.where((u) => u.inline.contains(link)).length;
      final at = [
        for (final (k, (_, item)) in items.indexed)
          if (item.inline.contains(link)) k,
      ];
      final whole =
          at.length == size &&
          at.every((k) => items[k].$2.unit != null) &&
          at.last - at.first + 1 == at.length &&
          items[at.first].$1 == items[at.last].$1;
      if (whole) continue;
      for (final (_, item) in items) {
        item.inline.remove(link);
      }
    }
  }

  /// Links each person picked from the "@" list where their "@Name" stands in words that are not already a link, as
  /// a new post links them (`mentionedHtml`).
  void _linkTyped(List<_Paragraph> paragraphs, List<Mention> mentions) {
    for (final paragraph in paragraphs) {
      final items = paragraph.items;
      for (final span in mentionSpans(items.map((i) => i.char).join(), mentions)) {
        final named = items.sublist(span.start, span.end);
        if (named.any((i) => i.inline.any((e) => e.isLink))) continue;
        final link = _Element('a', '<a href="/members/${ForumJson.escape(span.mention.id)}">', block: false);
        for (final item in named) {
          item.inline.insert(0, link);
        }
      }
    }
  }

  /// The paragraphs as HTML: each element opened as it was stored (its attributes and all) where its characters
  /// begin and closed where they end, a blank block that stood before a paragraph's block (an empty `<p>`, a rule)
  /// written before it again.
  String _write(List<_Paragraph> paragraphs) {
    final out = StringBuffer();
    final open = <_Element>[];
    void moveTo(List<_Element> path) {
      var same = 0;
      while (same < open.length && same < path.length && identical(open[same], path[same])) {
        same++;
      }
      for (var k = open.length - 1; k >= same; k--) {
        out.write('</${open[k].name}>');
      }
      open.removeRange(same, open.length);
      for (var k = same; k < path.length; k++) {
        out.write(path[k].tag);
        open.add(path[k]);
      }
    }

    for (final paragraph in paragraphs) {
      for (final blank in paragraph.before) {
        moveTo(blank.blocks);
        if (blank.rule != null) out.write(blank.rule);
      }
      moveTo(paragraph.blocks);
      for (final item in paragraph.items) {
        moveTo([...paragraph.blocks, ...item.inline]);
        out.write(item.raw);
      }
    }
    moveTo(const []);
    return out.toString();
  }
}

/// What a character of the box's words is in the stored body.
enum _Kind {
  /// A character of the words (an entity read as the character it writes).
  text,

  /// A `<br>`.
  lineBreak,

  /// The "• " [ForumJson.htmlToText] puts before a list item.
  bullet,

  /// The blank line (or, after a list item, the line end) [ForumJson.htmlToText] puts where a block ends.
  blockEnd,
}

class _Unit {
  _Unit(this.char, this.kind, {this.raw = '', this.leaf, this.inline = const []});

  final String char;
  final _Kind kind;

  /// The character as stored (`&amp;` for "&"), a `<br>` as stored.
  final String raw;

  /// The block run it belongs to; null for a [_Kind.blockEnd].
  _Leaf? leaf;

  /// The inline elements it sits in (bold, italic, a link), outermost first.
  final List<_Element> inline;

  /// Where it is in the box's words.
  int index = -1;
}

/// An element of the stored body.
class _Element {
  _Element(this.name, this.tag, {required this.block});

  _Element.paragraph() : this('p', '<p>', block: true);

  /// Its tag's name, lower-case.
  final String name;

  /// Its opening tag as stored, attributes and all.
  final String tag;
  final bool block;

  /// A link whose words begin with "@": the website writes a person's and a company's mention as one.
  bool isMention = false;

  bool get isLink => name == 'a';

  /// The same element again, for a block cut in two.
  _Element copy() => _Element(name, tag, block: block);
}

/// A run of words inside one block (a paragraph, a list item, a heading), or a block that holds none.
class _Leaf {
  _Leaf(this.blocks);

  /// The blocks it sits in, outermost first (`<ul>`, `<li>`, `<p>`); none for words outside any block.
  final List<_Element> blocks;

  /// The "• " of the list item it begins.
  final List<_Unit> bullet = [];

  /// Blocks that held no words and stood right before it: written again before it.
  List<_Leaf> before = const [];

  /// A horizontal rule (`<hr>`) as stored, for a blank that is one.
  String? rule;
}

/// A character of an edited paragraph: kept ([unit]) or typed.
class _Item {
  _Item(this.at, this.char, this.raw, this.inline, {this.unit});

  /// Where it is in the edited words.
  final int at;
  final String char;
  final String raw;
  List<_Element> inline;
  final _Unit? unit;
}

class _Paragraph {
  _Paragraph(this.blocks, this.before, this.items);

  final List<_Element> blocks;
  final List<_Leaf> before;
  final List<_Item> items;
}

/// Reads a stored body into the box's words, one [_Unit] a character, as [ForumJson.htmlToText] reads it: a `<br>`
/// is a line end, a closed `p`, `div`, heading, `blockquote` or list a blank line, a list item "• " and a line end,
/// entities their characters, every other tag nothing; then three line ends or more are two, and blanks at either end
/// go. (A closed `pre` is a blank line too, where htmlToText runs it into the next block.)
class _Reader {
  _Reader(this.html);

  final String html;
  final _units = <_Unit>[];
  final _leaves = <_Leaf>[];
  final _open = <_Element>[];
  final _contentAt = <_Element, int>{};
  _Leaf? _leaf;
  int _content = 0;
  List<_Unit>? _bullet;
  _Element? _bulletOf;

  /// Elements that are blocks (the forum's sanitiser keeps `p`, `h1`-`h4`, the lists, `blockquote` and `pre`).
  static final _blocks = _names(
    'p div h1 h2 h3 h4 h5 h6 blockquote ul ol li pre section article header footer aside nav main figure figcaption '
    'table thead tbody tfoot tr td th dl dt dd address details summary',
  );

  /// Tags read as nothing and not written back: media the card draws on its own, and what holds no words.
  static final _dropped = _names(
    'img video audio source track picture iframe embed object param wbr input meta link base col area script style',
  );

  static Set<String> _names(String names) => names.split(' ').toSet();

  static const _entities = [
    ('&nbsp;', ' '),
    ('&lt;', '<'),
    ('&gt;', '>'),
    ('&quot;', '"'),
    ('&#39;', "'"),
    ('&#x27;', "'"),
    ('&amp;', '&'),
  ];

  static final _tagName = RegExp(r'^<\s*(/?)\s*([A-Za-z][A-Za-z0-9]*)');
  static final _hrefPattern = RegExp(r'''\bhref\s*=\s*["']([^"']*)["']''', caseSensitive: false);

  List<_Element> get _blockPath => [
    for (final e in _open)
      if (e.block) e,
  ];

  List<_Element> get _inlinePath => [
    for (final e in _open)
      if (!e.block) e,
  ];

  void read() {
    var i = 0;
    while (i < html.length) {
      final lt = html.indexOf('<', i);
      final gt = lt < 0 ? -1 : html.indexOf('>', lt + 1);
      if (gt < 0) {
        _text(html.substring(i));
        break;
      }
      // As htmlToText: a tag is "<", at least one character, then ">"; a bare "<>" is words.
      if (gt == lt + 1) {
        _text(html.substring(i, gt + 1));
      } else {
        if (lt > i) _text(html.substring(i, lt));
        _tag(html.substring(lt, gt + 1));
      }
      i = gt + 1;
    }
    _openBullet();
  }

  void _tag(String raw) {
    final match = _tagName.firstMatch(raw);
    if (match == null) return; // a comment or something else that is no element: nothing in the words
    final closing = match.group(1)!.isNotEmpty;
    final name = match.group(2)!.toLowerCase();
    if (name == 'br') {
      if (!closing) _units.add(_Unit('\n', _Kind.lineBreak, raw: raw, leaf: _ensureLeaf(), inline: _inlinePath));
      return;
    }
    if (name == 'hr') {
      if (!closing) {
        _leaf = null;
        _leaves.add(_Leaf(_blockPath)..rule = raw);
      }
      return;
    }
    if (_dropped.contains(name)) return;
    final block = _blocks.contains(name);
    if (closing) return block ? _closeBlock(name) : _closeInline(name);
    final element = _Element(name, raw, block: block);
    if (name == 'li') {
      // A list item inside one that has no words yet: that one's "• " is a line of its own.
      _openBullet();
    }
    _open.add(element);
    if (block) {
      _leaf = null;
      _contentAt[element] = _content;
    }
    if (name == 'li') {
      _bullet = [_Unit('•', _Kind.bullet), _Unit(' ', _Kind.bullet)];
      _bulletOf = element;
      _units.addAll(_bullet!);
    }
  }

  void _closeInline(String name) {
    final at = _open.lastIndexWhere((e) => e.name == name);
    // An inline element closes only itself; a stray closing tag is nothing.
    if (at >= 0 && !_open.skip(at).any((e) => e.block)) _open.removeAt(at);
  }

  void _closeBlock(String name) {
    final at = _open.lastIndexWhere((e) => e.name == name);
    if (at < 0) return;
    final element = _open[at];
    if (_bullet != null && _open.indexOf(_bulletOf!) >= at) {
      // A list item that held no words: its "• " is its line.
      _openBullet();
    } else if (_content == _contentAt[element]) {
      // A block that held no words (an empty paragraph between two others) is written again with the next one.
      _leaves.add(_Leaf([..._blockPath.takeWhile((e) => !identical(e, element)), element]));
    }
    _open.removeRange(at, _open.length);
    _leaf = null;
    final ends = name == 'li' ? 1 : 2;
    for (var k = 0; k < ends; k++) {
      _units.add(_Unit('\n', _Kind.blockEnd));
    }
  }

  void _text(String raw) {
    var i = 0;
    while (i < raw.length) {
      var read = false;
      if (raw.codeUnitAt(i) == 0x26) {
        for (final (entity, char) in _entities) {
          if (raw.startsWith(entity, i)) {
            _units.add(_Unit(char, _Kind.text, raw: entity, leaf: _ensureLeaf(), inline: _inlinePath));
            i += entity.length;
            read = true;
            break;
          }
        }
      }
      if (!read) {
        _units.add(_Unit(raw[i], _Kind.text, raw: raw[i], leaf: _ensureLeaf(), inline: _inlinePath));
        i++;
      }
    }
  }

  /// The run the next character belongs to: the current one, or a new one in the blocks now open, which takes the
  /// "• " of a list item still waiting for its words.
  _Leaf _ensureLeaf() {
    final current = _leaf;
    if (current != null) return current;
    final leaf = _Leaf(_blockPath);
    _leaves.add(leaf);
    _content++;
    final bullet = _bullet;
    if (bullet != null) {
      leaf.bullet.addAll(bullet);
      for (final u in bullet) {
        u.leaf = leaf;
      }
      _bullet = null;
      _bulletOf = null;
    }
    return _leaf = leaf;
  }

  /// Gives a list item's waiting "• " a run of its own.
  void _openBullet() {
    if (_bullet == null) return;
    _leaf = null;
    _ensureLeaf();
    _leaf = null;
  }

  /// The units the box's words show, in order, each knowing where it is in them: blocks that held no words are
  /// handed to the run after them, three line ends or more are two, and blanks at either end go.
  List<_Unit> words() {
    final filled = {
      for (final u in _units)
        if (u.leaf != null) u.leaf!,
    };
    var blanks = <_Leaf>[];
    for (final leaf in _leaves) {
      if (leaf.rule != null || !filled.contains(leaf)) {
        blanks.add(leaf);
      } else {
        leaf.before = blanks;
        blanks = [];
      }
    }
    final shown = List<bool>.filled(_units.length, true);
    var i = 0;
    while (i < _units.length) {
      if (_units[i].char != '\n') {
        i++;
        continue;
      }
      var end = i;
      while (end < _units.length && _units[end].char == '\n') {
        end++;
      }
      for (var k = i + 2; k < end; k++) {
        shown[k] = false;
      }
      i = end;
    }
    var first = 0;
    while (first < _units.length && (!shown[first] || _isSpace(_units[first].char.codeUnitAt(0)))) {
      shown[first++] = false;
    }
    var last = _units.length - 1;
    while (last >= first && (!shown[last] || _isSpace(_units[last].char.codeUnitAt(0)))) {
      shown[last--] = false;
    }
    final words = [
      for (final (k, u) in _units.indexed)
        if (shown[k]) u,
    ];
    for (final (k, u) in words.indexed) {
      u.index = k;
    }
    // A link to somewhere whose words begin with "@" is a mention (the website's `mentions.ts`).
    for (final u in words) {
      for (final e in u.inline) {
        final starts = u.index == 0 || !words[u.index - 1].inline.contains(e);
        if (e.isLink && starts) e.isMention = u.char == '@' && _hrefPattern.hasMatch(e.tag);
      }
    }
    return words;
  }
}

/// For each character of [edited], the character of [stored] it is, or -1 for one typed: the whole words both begin
/// and end with, then, between them, as many whole words as the two have in common, in order (so a word changed in
/// the middle leaves every word around it where it was). A word changed by a letter is changed whole, and spaces or
/// punctuation the two share with no word beside them are not taken as kept: a rewrite is typed, not stitched from
/// stray characters of the old words (each would carry its old bold or link). A rewrite too long to compare word by
/// word is all typed between the ends it shares.
List<int> _align(String stored, String edited) {
  final origin = List<int>.filled(edited.length, -1);
  final limit = math.min(stored.length, edited.length);
  var head = 0;
  while (head < limit && stored.codeUnitAt(head) == edited.codeUnitAt(head)) {
    head++;
  }
  var tail = 0;
  while (tail < limit - head &&
      stored.codeUnitAt(stored.length - 1 - tail) == edited.codeUnitAt(edited.length - 1 - tail)) {
    tail++;
  }
  // Neither end stops inside a word.
  while (head > 0 && _wordAt(stored, head - 1) && (_wordAt(stored, head) || _wordAt(edited, head))) {
    head--;
  }
  while (tail > 0 &&
      _wordAt(stored, stored.length - tail) &&
      (_wordAt(stored, stored.length - tail - 1) || _wordAt(edited, edited.length - tail - 1))) {
    tail--;
  }
  for (var k = 0; k < head; k++) {
    origin[k] = k;
  }
  for (var k = 1; k <= tail; k++) {
    origin[edited.length - k] = stored.length - k;
  }
  final ids = <String, int>{};
  final a = _words(stored, head, stored.length - tail, ids);
  final b = _words(edited, head, edited.length - tail, ids);
  if (a.isEmpty || b.isEmpty || a.length * b.length > _alignCells) return origin;
  // common[i * width + j]: how many words a[i..] and b[j..] have in common, in order.
  final width = b.length + 1;
  final common = Uint16List((a.length + 1) * width);
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      common[i * width + j] = a[i].id == b[j].id
          ? common[(i + 1) * width + j + 1] + 1
          : math.max(common[(i + 1) * width + j], common[i * width + j + 1]);
    }
  }
  final pairs = <(int, int)>[];
  var i = 0;
  var j = 0;
  while (i < a.length && j < b.length) {
    if (a[i].id == b[j].id) {
      pairs.add((i++, j++));
    } else if (common[(i + 1) * width + j] >= common[i * width + j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  // Runs of words kept side by side; one with no word in it counts only where it joins an end the two share.
  var from = 0;
  while (from < pairs.length) {
    var to = from + 1;
    while (to < pairs.length && pairs[to].$1 == pairs[to - 1].$1 + 1 && pairs[to].$2 == pairs[to - 1].$2 + 1) {
      to++;
    }
    final run = pairs.sublist(from, to);
    final hasWord = run.any((p) => a[p.$1].word);
    final joinsHead = head > 0 && run.first.$1 == 0 && run.first.$2 == 0;
    final joinsTail = tail > 0 && run.last.$1 == a.length - 1 && run.last.$2 == b.length - 1;
    if (hasWord || joinsHead || joinsTail) {
      for (final (ai, bj) in run) {
        for (var k = 0; k < a[ai].length; k++) {
          origin[b[bj].start + k] = a[ai].start + k;
        }
      }
    }
    from = to;
  }
  return origin;
}

/// The most word pairs [_align] compares (a 3,000-character post is about a thousand words and spaces).
const _alignCells = 1500000;

final _wordPattern = RegExp(r'[\p{L}\p{N}\p{M}_]+|[\s\S]', unicode: true);
final _wordChar = RegExp(r'[\p{L}\p{N}\p{M}_]', unicode: true);

bool _wordAt(String s, int i) => i >= 0 && i < s.length && _wordChar.hasMatch(s[i]);

List<({int start, int length, int id, bool word})> _words(String s, int from, int to, Map<String, int> ids) => [
  for (final m in _wordPattern.allMatches(s.substring(from, to)))
    (
      start: from + m.start,
      length: m.end - m.start,
      id: ids.putIfAbsent(m.group(0)!, () => ids.length),
      word: _wordChar.hasMatch(m.group(0)!),
    ),
];

bool _sameElements(List<_Element> a, List<_Element> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!identical(a[i], b[i])) return false;
  }
  return true;
}

/// A character [String.trim] takes off (Unicode's White_Space, and the byte-order mark).
bool _isSpace(int c) =>
    (c >= 0x09 && c <= 0x0D) ||
    c == 0x20 ||
    c == 0x85 ||
    c == 0xA0 ||
    c == 0x1680 ||
    (c >= 0x2000 && c <= 0x200A) ||
    c == 0x2028 ||
    c == 0x2029 ||
    c == 0x202F ||
    c == 0x205F ||
    c == 0x3000 ||
    c == 0xFEFF;
