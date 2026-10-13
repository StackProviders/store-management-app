import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// The words of a search box, lowercased, without repeats. A row matches when
/// every word appears in it, in any order (same rule as the server's search).
List<String> searchWords(String? query) =>
    (query ?? '').toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toSet().toList();

/// Character ranges of [text] that match any of [words], merged and in order.
@visibleForTesting
List<(int, int)> matchRanges(String text, List<String> words) {
  final lower = text.toLowerCase();
  // A few characters change length when lowercased; don't guess offsets then.
  if (words.isEmpty || lower.length != text.length) return const [];
  final marked = List<bool>.filled(text.length, false);
  for (final word in words) {
    for (var i = lower.indexOf(word); i >= 0; i = lower.indexOf(word, i + word.length)) {
      marked.fillRange(i, i + word.length, true);
    }
  }
  final ranges = <(int, int)>[];
  for (var i = 0; i < marked.length; i++) {
    if (!marked[i]) continue;
    final start = i;
    while (i < marked.length && marked[i]) {
      i++;
    }
    ranges.add((start, i));
  }
  return ranges;
}

/// [text] with the parts that match the search [query] picked out, so a long
/// result list shows at a glance why each row is there.
class HighlightText extends StatelessWidget {
  const HighlightText(this.text, {super.key, this.query, this.style, this.maxLines, this.overflow});

  final String text;
  final String? query;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final ranges = matchRanges(text, searchWords(query));
    if (ranges.isEmpty) return Text(text, style: style, maxLines: maxLines, overflow: overflow);
    final mark = TextStyle(
      color: context.colors.primary,
      fontWeight: FontWeight.w800,
      backgroundColor: context.colors.primary.withValues(alpha: 0.10),
    );
    final spans = <TextSpan>[];
    var at = 0;
    for (final (start, end) in ranges) {
      if (start > at) spans.add(TextSpan(text: text.substring(at, start)));
      spans.add(TextSpan(text: text.substring(start, end), style: mark));
      at = end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(TextSpan(style: style, children: spans), maxLines: maxLines, overflow: overflow);
  }
}
