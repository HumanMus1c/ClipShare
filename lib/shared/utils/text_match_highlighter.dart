class TextMatchSegment {
  final String text;
  final bool highlighted;

  const TextMatchSegment(this.text, {required this.highlighted});

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TextMatchSegment &&
            other.text == text &&
            other.highlighted == highlighted);
  }

  @override
  int get hashCode => Object.hash(text, highlighted);

  @override
  String toString() => 'TextMatchSegment(${highlighted ? "*" : ""}"$text")';
}

/// Pure-Dart, case-insensitive, bounded substring splitter for search highlighting.
/// Uses literal index search so special regex characters in queries are always safe.
class TextMatchHighlighter {
  static const int defaultMaxMatches = 8;

  static List<TextMatchSegment> split(
    String text,
    String query, {
    int maxMatches = defaultMaxMatches,
  }) {
    final needle = query.trim().toLowerCase();
    if (text.isEmpty || needle.isEmpty || maxMatches <= 0) {
      return [TextMatchSegment(text, highlighted: false)];
    }

    final haystack = text.toLowerCase();
    final segments = <TextMatchSegment>[];
    var cursor = 0;
    var matchCount = 0;

    while (cursor < text.length && matchCount < maxMatches) {
      final hit = haystack.indexOf(needle, cursor);
      if (hit < 0) {
        break;
      }
      if (hit > cursor) {
        segments.add(
          TextMatchSegment(text.substring(cursor, hit), highlighted: false),
        );
      }
      final matchEnd = (hit + needle.length).clamp(hit, text.length);
      segments.add(
        TextMatchSegment(text.substring(hit, matchEnd), highlighted: true),
      );
      cursor = matchEnd;
      matchCount++;
    }

    if (segments.isEmpty) {
      return [TextMatchSegment(text, highlighted: false)];
    }

    if (cursor < text.length) {
      segments.add(
        TextMatchSegment(text.substring(cursor), highlighted: false),
      );
    }

    return segments;
  }
}
