import 'dart:convert';

import 'package:clipshare/core/database/app_database.dart';
import 'package:clipshare/features/history/widgets/clip_quick_preview_overlay.dart';
import 'package:clipshare/l10n/gen/app_localizations_en.dart';
import 'package:clipshare/l10n/l10n_global.dart';
import 'package:clipshare/shared/enums/history_content_type.dart';
import 'package:clipshare_ui/clipshare_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/history_notifier_fakes.dart';

const _tinyPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=';

Future<void> _pumpOverlay(
  WidgetTester tester, {
  required History history,
  VoidCallback? onClose,
  VoidCallback? onPaste,
  VoidCallback? onPastePlainText,
  VoidCallback? onTogglePin,
  double textScale = 1.0,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: CTheme.light(material: const CMaterialConfig(useBlur: false)),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: SizedBox(
            width: 370,
            height: 630,
            child: ClipQuickPreviewOverlay(
              history: history,
              devName: 'Desktop',
              onClose: onClose ?? () {},
              onPaste: onPaste ?? () {},
              onPastePlainText: onPastePlainText,
              onTogglePin: onTogglePin ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() {
    l10n = AppLocalizationsEn();
  });

  testWidgets('renders color HEX/RGB/HSL swatch and fires action callbacks', (tester) async {
    var closed = 0;
    var pasted = 0;
    var plainPasted = 0;
    var pinned = 0;

    await _pumpOverlay(
      tester,
      history: testHistory(content: '#3B82F6'),
      onClose: () => closed++,
      onPaste: () => pasted++,
      onPastePlainText: () => plainPasted++,
      onTogglePin: () => pinned++,
    );

    expect(find.byKey(const Key('quick_preview_color_swatch')), findsOneWidget);
    expect(find.textContaining('HEX: #3B82F6'), findsOneWidget);
    expect(find.textContaining('RGB: rgb(59, 130, 246)'), findsOneWidget);
    expect(find.textContaining('HSL:'), findsOneWidget);

    await tester.tap(find.byKey(const Key('quick_preview_pin')));
    await tester.tap(find.byKey(const Key('quick_preview_plain_paste')));
    await tester.tap(find.byKey(const Key('quick_preview_paste')));
    await tester.tap(find.byKey(const Key('history_quick_preview_close')));
    await tester.pump();

    expect(pinned, 1);
    expect(plainPasted, 1);
    expect(pasted, 1);
    expect(closed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders JSON, file path, and notification image without overflow at 1.42x', (tester) async {
    final samples = [
      testHistory(content: '{"theme":"glass","slice":"M3"}'),
      testHistory(content: r'C:\Users\Demo\report.pdf', type: HistoryContentType.file),
      testHistory(
        type: HistoryContentType.notification,
        content: jsonEncode({
          'title': 'Sync Alert',
          'content': 'Preview attachment test',
          'img': _tinyPngBase64,
        }),
      ),
    ];

    for (final item in samples) {
      await _pumpOverlay(
        tester,
        history: item,
        onPastePlainText: () {},
        textScale: 1.42,
      );
      expect(tester.takeException(), isNull);
    }
    expect(find.byType(Image), findsOneWidget);
  });
}
