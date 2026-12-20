// Every toast goes away by itself (tester report B1, 11 Dec 2026: "Your post is on the timeline." with "View post"
// stayed over every screen until View post was pressed). Since Flutter 3.38 a SnackBar with an action never times out
// unless it says `persist: false` (`SnackBar.persist` defaults to `action != null`; SnackBarThemeData has no
// persist), so every SnackBar built under lib/ that has an `action:` must pass `persist: false`. There is no
// allow-list: a bar that should wait for its button is a decision to make in this file, in review.
//
// The check reads the source: comments and strings are blanked, and only the call's own arguments count (an action's
// `label:` or a Text's `style:` is not the SnackBar's). A helper that builds the SnackBar is read where it builds it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// [source] with every comment and the inside of every string replaced by spaces, offsets and line breaks kept, so
/// a word in a comment or a string is never read as code. An interpolation (`${...}`, which may hold strings and
/// braces of its own) is part of its string and is blanked with it.
String blankCommentsAndStrings(String source) {
  final n = source.length;
  final out = source.split('');
  void blank(int from, int to) {
    for (var k = from; k < to && k < n; k++) {
      if (out[k] != '\n') out[k] = ' ';
    }
  }

  bool identifierChar(String c) => RegExp(r'[A-Za-z0-9_$]').hasMatch(c);

  late int Function(int) skipString;

  // From just inside `${` to just after its `}`.
  int skipInterpolation(int j) {
    var depth = 1;
    while (j < n && depth > 0) {
      final c = source[j];
      if (c == '"' || c == "'") {
        j = skipString(j);
        continue;
      }
      if (c == '{') depth++;
      if (c == '}') depth--;
      j++;
    }
    return j;
  }

  // From a string's opening quote to just after its closing one (an unclosed one-line string stops at the line end).
  skipString = (int i) {
    final raw = i > 0 && source[i - 1] == 'r' && (i < 2 || !identifierChar(source[i - 2]));
    final c = source[i];
    final quote = source.startsWith(c * 3, i) ? c * 3 : c;
    var j = i + quote.length;
    while (j < n) {
      if (!raw && source[j] == r'\') {
        j += 2;
        continue;
      }
      if (!raw && source.startsWith(r'${', j)) {
        j = skipInterpolation(j + 2);
        continue;
      }
      if (source.startsWith(quote, j)) return j + quote.length;
      if (quote.length == 1 && source[j] == '\n') return j;
      j++;
    }
    return n;
  };

  var i = 0;
  while (i < n) {
    if (source.startsWith('//', i)) {
      final end = source.indexOf('\n', i);
      final to = end == -1 ? n : end;
      blank(i, to);
      i = to;
      continue;
    }
    if (source.startsWith('/*', i)) {
      final end = source.indexOf('*/', i + 2);
      final to = end == -1 ? n : end + 2;
      blank(i, to);
      i = to;
      continue;
    }
    final c = source[i];
    if (c == '"' || c == "'") {
      final end = skipString(i);
      blank(i + 1, end - 1);
      i = end;
      continue;
    }
    i++;
  }
  return out.join();
}

/// One `SnackBar(` construction: where it is, the names of its own arguments, and what it passes as `persist:`.
class SnackBarSite {
  SnackBarSite(this.path, this.line, this.arguments, this.persist);

  final String path;
  final int line;
  final Set<String> arguments;
  final String? persist;

  bool get hasAction => arguments.contains('action');

  /// An action and no `persist: false`: the bar stays until its button is pressed.
  bool get staysUp => hasAction && persist != 'false';

  @override
  String toString() => '$path:$line';
}

final _construction = RegExp(r'(?<![A-Za-z0-9_$.])SnackBar\s*\(');

/// A named argument: a name and a colon at the start of the list or after a comma (never the identifier before a
/// ternary's colon, `ok ? SnackBarAction(...) : null`).
final _argument = RegExp(r'(?:^|,)\s*([A-Za-z_]\w*)\s*:');
final _persist = RegExp(r'(?:^|,)\s*persist\s*:');

/// Every SnackBar built in [source] (the file at [path]).
List<SnackBarSite> snackBarsIn(String path, String source) {
  final code = blankCommentsAndStrings(source);
  final sites = <SnackBarSite>[];
  for (final m in _construction.allMatches(code)) {
    var depth = 1;
    var j = m.end;
    while (j < code.length && depth > 0) {
      final ch = code[j];
      if (ch == '(' || ch == '[' || ch == '{') depth++;
      if (ch == ')' || ch == ']' || ch == '}') depth--;
      j++;
    }
    // The call's own arguments only: whatever is nested is blanked.
    final own = StringBuffer();
    var d = 0;
    for (var k = m.end; k < j - 1; k++) {
      final ch = code[k];
      final opens = ch == '(' || ch == '[' || ch == '{';
      final closes = ch == ')' || ch == ']' || ch == '}';
      if (closes) d--;
      own.write(d == 0 && !opens && !closes ? ch : ' ');
      if (opens) d++;
    }
    final args = own.toString();
    String? persist;
    final p = _persist.firstMatch(args);
    if (p != null) {
      final rest = args.substring(p.end);
      final comma = rest.indexOf(',');
      persist = (comma == -1 ? rest : rest.substring(0, comma)).trim();
    }
    sites.add(
      SnackBarSite(path, '\n'.allMatches(source.substring(0, m.start)).length + 1, {
        for (final a in _argument.allMatches(args)) a.group(1)!,
      }, persist),
    );
  }
  return sites;
}

void main() {
  group('the reader', () {
    test('finds a SnackBar over several lines and its own action:, never one in a comment or a string', () {
      const source = '''
void f(ScaffoldMessengerState m) {
  // SnackBar(action: x) in a comment is not one.
  final s = 'SnackBar(action: x)'; // nor in a string
  m.showSnackBar(
    SnackBar(
      content: Text('a: b'),
      action: ok ? SnackBarAction(label: 'View', onPressed: () {}) : null,
    ),
  );
  m.showSnackBar(const SnackBar(content: Text('plain')));
  m.showSnackBar(SnackBar(content: Text('x'), persist: false, action: SnackBarAction(label: 'Undo', onPressed: () {})));
}
''';
      final sites = snackBarsIn('x.dart', source);
      expect(sites.map((s) => s.line), [5, 10, 11]);
      expect(sites[0].arguments, {'content', 'action'});
      expect(sites[0].staysUp, isTrue);
      expect(sites[1].hasAction, isFalse);
      expect(sites[1].staysUp, isFalse);
      expect(sites[2].persist, 'false');
      expect(sites[2].staysUp, isFalse);
    });

    test('quotes and brackets inside strings and interpolations do not throw the count off', () {
      const source = r'''
m.showSnackBar(SnackBar(content: Text('${f('a(') ?? "b{"} and ${x ? 'y' : 'z'}'), action: go));
m.showSnackBar(SnackBar(content: Text("it's ${n}"), persist: false, action: go));
m.showSnackBar(SnackBar(content: Text(r'C:\' '( ['), duration: d));
''';
      final sites = snackBarsIn('x.dart', source);
      expect(sites.map((s) => s.line), [1, 2, 3]);
      expect(sites[0].arguments, {'content', 'action'});
      expect(sites[1].arguments, {'content', 'persist', 'action'});
      expect(sites[1].staysUp, isFalse);
      expect(sites[2].arguments, {'content', 'duration'});
    });

    test('a persist: that is not the word false still stays up, and calls on a messenger are not SnackBars', () {
      final sites = snackBarsIn('x.dart', 'SnackBar(content: t, action: a, persist: keep);');
      expect(sites.single.persist, 'keep');
      expect(sites.single.staysUp, isTrue);
      expect(snackBarsIn('x.dart', 'm.showSnackBar(bar); m.hideCurrentSnackBar(); m.clearSnackBars();'), isEmpty);
    });
  });

  test('every SnackBar under lib/ with an action says persist: false, so it goes away by itself', () {
    final all = <SnackBarSite>[];
    final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    for (final file in files) {
      all.addAll(snackBarsIn(file.path.replaceAll(r'\', '/'), file.readAsStringSync()));
    }
    expect(all, isNotEmpty, reason: 'the reader reached lib/');
    expect(
      all.where((s) => s.staysUp).map((s) => '$s').toList(),
      isEmpty,
      reason: 'a SnackBar with an action stays until its button is pressed unless it passes persist: false',
    );
  });
}
