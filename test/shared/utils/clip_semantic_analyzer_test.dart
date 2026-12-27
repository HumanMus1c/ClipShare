import 'package:clipshare/shared/utils/clip_semantic_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ClipSemanticAnalyzer colors', () {
    test('parses #RGB, #RGBA, #RRGGBB, #AARRGGBB', () {
      final rgb3 = ClipSemanticAnalyzer.analyzeText('#3B8');
      expect(rgb3.kind, ClipSemanticKind.color);
      expect(rgb3.colorArgb, 0xFF33BB88);
      expect(rgb3.badgeLabel, 'HEX');

      final rgba4 = ClipSemanticAnalyzer.analyzeText('#3B8C');
      expect(rgba4.kind, ClipSemanticKind.color);
      expect(rgba4.colorArgb, 0xCC33BB88);

      final rgb6 = ClipSemanticAnalyzer.analyzeText('#3B82F6');
      expect(rgb6.kind, ClipSemanticKind.color);
      expect(rgb6.colorArgb, 0xFF3B82F6);

      final argb8 = ClipSemanticAnalyzer.analyzeText('#803B82F6');
      expect(argb8.kind, ClipSemanticKind.color);
      expect(argb8.colorArgb, 0x803B82F6);
    });

    test('parses valid rgb/rgba/hsl/hsla and rejects invalid values', () {
      final rgb = ClipSemanticAnalyzer.analyzeText('rgb(59, 130, 246)');
      expect(rgb.kind, ClipSemanticKind.color);
      expect(rgb.colorArgb, 0xFF3B82F6);

      final rgba = ClipSemanticAnalyzer.analyzeText('rgba(255, 0, 0, 0.5)');
      expect(rgba.kind, ClipSemanticKind.color);
      expect(rgba.colorArgb, 0x80FF0000);

      final hsl = ClipSemanticAnalyzer.analyzeText('hsl(0, 100%, 50%)');
      expect(hsl.kind, ClipSemanticKind.color);
      expect(hsl.colorArgb, 0xFFFF0000);

      final hsla = ClipSemanticAnalyzer.analyzeText('hsla(120, 100%, 50%, 0.5)');
      expect(hsla.kind, ClipSemanticKind.color);
      expect(hsla.colorArgb, 0x8000FF00);

      expect(
        ClipSemanticAnalyzer.analyzeText('rgb(300, 0, 0)').kind,
        ClipSemanticKind.plainText,
      );
      expect(
        ClipSemanticAnalyzer.analyzeText('rgba(10, 20, 30, 1.5)').kind,
        ClipSemanticKind.plainText,
      );
      expect(
        ClipSemanticAnalyzer.analyzeText('hsl(400, 50%, 50%)').kind,
        ClipSemanticKind.plainText,
      );
      expect(
        ClipSemanticAnalyzer.analyzeText('#12345').kind,
        ClipSemanticKind.plainText,
      );
    });
  });

  group('ClipSemanticAnalyzer non-color semantics', () {
    test('detects http/https URL and extracts host badge', () {
      final info = ClipSemanticAnalyzer.analyzeText(
        'https://github.com/aa2013/ClipShare',
      );
      expect(info.kind, ClipSemanticKind.url);
      expect(info.badgeLabel, 'github.com');
    });

    test('detects email', () {
      final info = ClipSemanticAnalyzer.analyzeText('dev@clipshare.io');
      expect(info.kind, ClipSemanticKind.email);
      expect(info.badgeLabel, 'EMAIL');
    });

    test('detects valid JSON object and array, rejects invalid JSON', () {
      final obj = ClipSemanticAnalyzer.analyzeText('{"phase": 2, "ok": true}');
      expect(obj.kind, ClipSemanticKind.json);
      expect(obj.badgeLabel, 'JSON');

      final arr = ClipSemanticAnalyzer.analyzeText('[1, 2, 3]');
      expect(arr.kind, ClipSemanticKind.json);

      final invalid = ClipSemanticAnalyzer.analyzeText('{not valid json}');
      expect(invalid.kind, isNot(ClipSemanticKind.json));
    });

    test('detects Windows, UNC, and Unix file paths', () {
      final win = ClipSemanticAnalyzer.analyzeText(
        r'C:\Users\Lenovo\Pictures\shot.png',
      );
      expect(win.kind, ClipSemanticKind.filePath);
      expect(win.primaryLabel, 'shot.png');
      expect(win.secondaryLabel, r'C:\Users\Lenovo\Pictures');
      expect(win.badgeLabel, 'PNG');

      final unc = ClipSemanticAnalyzer.analyzeText(
        r'\\server\share\docs\report.pdf',
      );
      expect(unc.kind, ClipSemanticKind.filePath);
      expect(unc.primaryLabel, 'report.pdf');
      expect(unc.badgeLabel, 'PDF');

      final unix = ClipSemanticAnalyzer.analyzeText(
        '/Users/demo/project/main.dart',
      );
      expect(unix.kind, ClipSemanticKind.filePath);
      expect(unix.primaryLabel, 'main.dart');
      expect(unix.badgeLabel, 'DART');
    });

    test('detects code and shell commands without flagging normal prose', () {
      final dartCode = ClipSemanticAnalyzer.analyzeText(
        'final result = items.map((e) => e.id).toList();',
      );
      expect(dartCode.kind, ClipSemanticKind.code);
      expect(dartCode.badgeLabel, 'CODE');

      final cmd = ClipSemanticAnalyzer.analyzeText('git status --short');
      expect(cmd.kind, ClipSemanticKind.code);

      final prose = ClipSemanticAnalyzer.analyzeText(
        'Please remember to return the laptop charger tomorrow morning.',
      );
      expect(prose.kind, ClipSemanticKind.plainText);
    });
  });
}
