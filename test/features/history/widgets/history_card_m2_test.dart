import 'dart:convert';
import 'dart:ui' show PointerDeviceKind;

import 'package:clipshare/core/database/app_database.dart';
import 'package:clipshare/core/services/device/device_provider.dart';
import 'package:clipshare/core/services/script/script_provider.dart';
import 'package:clipshare/core/services/tag/tag_provider.dart';
import 'package:clipshare/features/history/utils/history_card_layout.dart';
import 'package:clipshare/features/history/widgets/card/history_card.dart';
import 'package:clipshare/features/history/widgets/card/history_card_content.dart';
import 'package:clipshare/l10n/gen/app_localizations_en.dart';
import 'package:clipshare/l10n/l10n_global.dart';
import 'package:clipshare/shared/enums/history_content_type.dart';
import 'package:clipshare/shared/enums/popup_window/popup_card_density.dart';
import 'package:clipshare_ui/clipshare_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/history_notifier_fakes.dart';

/// 1x1 transparent PNG bytes.
const _tinyPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=';

History _item({
  int id = 1,
  required String content,
  HistoryContentType type = HistoryContentType.text,
  bool top = false,
}) {
  return testHistory(
    id: id,
    content: content,
    type: type,
    top: top,
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  Widget child, {
  double width = 360,
  double textScale = 1.0,
}) async {
  final container = ProviderContainer(
    overrides: [
      deviceProvider.overrideWith(FakeDeviceNotifier.new),
      tagProvider.overrideWith(FakeTagNotifier.new),
      scriptsProvider.overrideWith(FakeScriptsNotifier.new),
    ],
  );
  addTearDown(container.dispose);
  await container.read(deviceProvider.future);
  await container.read(tagProvider.future);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: CTheme.light(material: const CMaterialConfig(useBlur: false)),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: Center(
              child: SizedBox(width: width, child: child),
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

  group('HistoryCardContent M2', () {
    testWidgets('renders notification image instead of SizedBox.shrink', (tester) async {
      final withImg = _item(
        type: HistoryContentType.notification,
        content: jsonEncode({
          'title': 'New alert',
          'content': 'Image attached',
          'img': _tinyPngBase64,
        }),
      );
      await _pumpCard(tester, HistoryCardContent(history: withImg));
      expect(find.byType(Image), findsOneWidget);

      final withoutImg = _item(
        id: 2,
        type: HistoryContentType.notification,
        content: jsonEncode({
          'title': 'Text only',
          'content': 'No image here',
        }),
      );
      await _pumpCard(tester, HistoryCardContent(history: withoutImg));
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('renders semantic badges for color, URL, email, JSON, code, and file path', (tester) async {
      await _pumpCard(tester, HistoryCardContent(history: _item(content: '#3B82F6')));
      expect(find.byKey(const Key('semantic_color_swatch')), findsOneWidget);
      expect(find.text('HEX'), findsOneWidget);

      await _pumpCard(
        tester,
        HistoryCardContent(history: _item(content: 'https://github.com/aa2013/ClipShare')),
      );
      expect(find.text('github.com'), findsOneWidget);

      await _pumpCard(tester, HistoryCardContent(history: _item(content: 'dev@clipshare.app')));
      expect(find.text('EMAIL'), findsOneWidget);

      await _pumpCard(
        tester,
        HistoryCardContent(history: _item(content: '{"theme":"glass","slice":"M2"}')),
      );
      expect(find.text('JSON'), findsOneWidget);

      await _pumpCard(
        tester,
        HistoryCardContent(
          history: _item(content: 'final result = items.map((e) => e.id).toList();'),
        ),
      );
      expect(find.text('CODE'), findsOneWidget);

      await _pumpCard(
        tester,
        HistoryCardContent(
          history: _item(
            content: r'C:\Users\Demo\report.pdf',
            type: HistoryContentType.file,
          ),
        ),
      );
      expect(find.text('report.pdf'), findsOneWidget);
      expect(find.text('PDF'), findsOneWidget);
    });

    testWidgets('highlights search query via Text.rich and falls back to plain Text', (tester) async {
      await _pumpCard(
        tester,
        HistoryCardContent(
          history: _item(content: 'ClipShare Glass Theme'),
          highlightQuery: 'glass',
        ),
      );
      final rich = tester.widget<Text>(find.byType(Text).first);
      expect(rich.textSpan, isNotNull);
      final children = (rich.textSpan! as TextSpan).children!.cast<TextSpan>();
      final hit = children.firstWhere((span) => span.text == 'Glass');
      expect(hit.style?.backgroundColor, isNotNull);
      expect(hit.style?.fontWeight, FontWeight.w600);

      await _pumpCard(
        tester,
        HistoryCardContent(
          history: _item(content: 'ClipShare Glass Theme'),
          highlightQuery: '   ',
        ),
      );
      final plain = tester.widget<Text>(find.byType(Text).first);
      expect(plain.textSpan, isNull);
      expect(plain.data, 'ClipShare Glass Theme');
    });
  });

  group('HistoryCard M2 hover actions & densities', () {
    testWidgets('shows hover actions on pointer enter and invokes callbacks', (tester) async {
      var plainTaps = 0;
      var pinTaps = 0;
      var deleteTaps = 0;
      final history = _item(id: 42, content: 'Hello Hover');

      await _pumpCard(
        tester,
        SizedBox(
          height: PopupCardDensity.standard.cardHeight,
          child: HistoryCard(
            history: history,
            onMenuSelected: (_) {},
            onPlainTextPastePressed: () => plainTaps++,
            onPinPressed: () => pinTaps++,
            onDeletePressed: () => deleteTaps++,
          ),
        ),
      );

      expect(find.byKey(const Key('card_hover_plain_paste_42')), findsNothing);
      expect(find.byKey(const Key('card_hover_pin_42')), findsNothing);
      expect(find.byKey(const Key('card_hover_delete_42')), findsNothing);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.byType(HistoryCard)));
      await tester.pump();

      await tester.tap(find.byKey(const Key('card_hover_plain_paste_42')));
      await tester.tap(find.byKey(const Key('card_hover_pin_42')));
      await tester.tap(find.byKey(const Key('card_hover_delete_42')));
      await tester.pump();

      expect(plainTaps, 1);
      expect(pinTaps, 1);
      expect(deleteTaps, 1);

      await gesture.moveTo(Offset.zero);
      await tester.pump();
      expect(find.byKey(const Key('card_hover_plain_paste_42')), findsNothing);
    });

    for (final density in PopupCardDensity.values) {
      testWidgets('zero overflow at ${density.name} (${density.cardHeight}px)', (tester) async {
        final samples = [
          _item(id: 1, content: '#3B82F6'),
          _item(id: 2, content: 'https://github.com/aa2013/ClipShare'),
          _item(id: 3, content: 'dev@clipshare.app'),
          _item(id: 4, content: '{"theme":"glass","slice":"M2"}'),
          _item(id: 5, content: 'final result = items.map((e) => e.id).toList();'),
          _item(id: 6, content: r'C:\Users\Demo\shot.png', type: HistoryContentType.file),
        ];

        for (final item in samples) {
          await _pumpCard(
            tester,
            SizedBox(
              height: density.cardHeight,
              child: HistoryCard(
                history: item,
                dense: density.isDense,
                contentMaxLines: density.textMaxLines,
                quickIndex: 1,
                onMenuSelected: (_) {},
              ),
            ),
          );
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('zero overflow and full first line at 1.42x Windows text scale', (tester) async {
      const scale = 1.42;
      final samples = [
        _item(id: 1, content: '#3B82F6'),
        _item(id: 2, content: 'https://github.com/aa2013/ClipShare'),
        _item(id: 3, content: 'dev@clipshare.app'),
        _item(id: 4, content: '{"theme":"glass","slice":"M2"}'),
        _item(id: 5, content: 'final result = items.map((e) => e.id).toList();'),
        _item(id: 6, content: r'C:\Users\Demo\report.pdf', type: HistoryContentType.file),
        _item(
          id: 7,
          content: '推送到 HUMANMUSIC 体验主窗口布局与长文本显示是否会被截断',
        ),
      ];

      // Main window scaled height
      for (final item in samples) {
        await _pumpCard(
          tester,
          Builder(
            builder: (context) {
              final h = historyTextCardHeight(context);
              expect(h, greaterThanOrEqualTo(160));
              return SizedBox(
                height: h,
                child: HistoryCard(
                  history: item,
                  onMenuSelected: (_) {},
                ),
              );
            },
          ),
          width: 248,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        final contentSize = tester.getSize(find.byType(HistoryCardContent));
        expect(contentSize.height, greaterThanOrEqualTo(24));
      }

      // All 3 popup densities at 1.42x
      for (final density in PopupCardDensity.values) {
        for (final item in samples) {
          await _pumpCard(
            tester,
            SizedBox(
              height: density.scaledCardHeight(scale),
              child: HistoryCard(
                history: item,
                dense: density.isDense,
                contentMaxLines: density.textMaxLines,
                quickIndex: 1,
                onMenuSelected: (_) {},
              ),
            ),
            width: 320,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          final slotSize = tester.getSize(
            find.ancestor(
              of: find.byType(HistoryCardContent),
              matching: find.byType(Expanded),
            ).first,
          );
          final contentSize = tester.getSize(find.byType(HistoryCardContent));
          expect(slotSize.height, greaterThanOrEqualTo(24));
          expect(contentSize.height, greaterThanOrEqualTo(20));
          expect(contentSize.height, lessThanOrEqualTo(slotSize.height));
        }
      }
    });
  });
}
