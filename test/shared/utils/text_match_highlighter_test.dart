import 'package:clipshare/shared/utils/text_match_highlighter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TextMatchHighlighter', () {
    test('returns unhighlighted text when query is empty or missing', () {
      expect(
        TextMatchHighlighter.split('Hello World', ''),
        [const TextMatchSegment('Hello World', highlighted: false)],
      );
      expect(
        TextMatchHighlighter.split('Hello World', '   '),
        [const TextMatchSegment('Hello World', highlighted: false)],
      );
      expect(
        TextMatchHighlighter.split('Hello World', 'xyz'),
        [const TextMatchSegment('Hello World', highlighted: false)],
      );
    });

    test('highlights case-insensitive matches preserving original casing', () {
      final segments = TextMatchHighlighter.split(
        'E2E_BETA_02 and beta again',
        'Beta',
      );
      expect(segments, [
        const TextMatchSegment('E2E_', highlighted: false),
        const TextMatchSegment('BETA', highlighted: true),
        const TextMatchSegment('_02 and ', highlighted: false),
        const TextMatchSegment('beta', highlighted: true),
        const TextMatchSegment(' again', highlighted: false),
      ]);
    });

    test('treats regex metacharacters literally and respects maxMatches', () {
      final literal = TextMatchHighlighter.split(
        r'cost is $10.00 (final)',
        r'$10.00 (',
      );
      expect(literal.where((s) => s.highlighted).map((s) => s.text), [r'$10.00 (']);

      final bounded = TextMatchHighlighter.split(
        'a a a a a',
        'a',
        maxMatches: 2,
      );
      expect(bounded.where((s) => s.highlighted).length, 2);
      expect(bounded.last, const TextMatchSegment(' a a a', highlighted: false));
    });
  });
}
