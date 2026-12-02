import 'package:flutter/material.dart';

import '../../feed/feed_models.dart';
import '../../forum/mentions/mention_text.dart';
import 'composer_look.dart';
import 'composer_rules.dart';

/// The post box's words: plain text in which every person tagged ("@Priya Nambiar", picked from the "@" list) and
/// every `#topic` is drawn in the link style as it is typed (the website's post box draws both in the link colour,
/// semibold; LinkedIn's Android box bold blue). The IME's composing word keeps its underline.
class ComposerTextController extends TextEditingController {
  ComposerTextController({super.text, required this.tagged});

  /// The people picked so far ([MentionController.picked]); only those still spelt out in the words are drawn.
  final List<Mention> Function() tagged;

  /// Where the link style goes, in order: each tagged person and each `#topic` (2 to 32 letters).
  List<(int, int)> linkRanges() {
    final out = <(int, int)>[];
    for (final s in mentionSpans(text, tagged())) {
      out.add((s.start, s.end));
    }
    for (final m in hashtagPattern.allMatches(text)) {
      final start = m.start + m.group(1)!.length;
      if (!out.any((r) => start < r.$2 && m.end > r.$1)) out.add((start, m.end));
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return out;
  }

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final base = style ?? const TextStyle();
    final links = linkRanges();
    final composing = withComposing && value.isComposingRangeValid ? value.composing : null;
    if (links.isEmpty && composing == null) return TextSpan(style: base, text: text);
    // Cut the words wherever a link or the composing word starts or ends, and style each piece by what covers it.
    final cuts = <int>{0, text.length};
    for (final r in links) {
      cuts
        ..add(r.$1)
        ..add(r.$2);
    }
    if (composing != null) {
      cuts
        ..add(composing.start)
        ..add(composing.end);
    }
    final points = cuts.where((c) => c >= 0 && c <= text.length).toList()..sort();
    final link = composerLinkStyle(base);
    final children = <TextSpan>[];
    for (var i = 0; i + 1 < points.length; i++) {
      final from = points[i], to = points[i + 1];
      if (from == to) continue;
      final linked = links.any((r) => from >= r.$1 && to <= r.$2);
      final composed = composing != null && from >= composing.start && to <= composing.end;
      var piece = linked ? link : null;
      if (composed) piece = (piece ?? const TextStyle()).merge(const TextStyle(decoration: TextDecoration.underline));
      children.add(TextSpan(text: text.substring(from, to), style: piece));
    }
    return TextSpan(style: base, children: children);
  }
}
