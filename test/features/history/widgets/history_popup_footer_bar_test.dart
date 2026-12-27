import 'package:clipshare/features/history/widgets/history_popup_footer_bar.dart';
import 'package:clipshare/l10n/l10n.dart';
import 'package:clipshare/theme/app/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('HistoryPopupFooterBar renders cleanly at 370px across modes', (
    tester,
  ) async {
    Future<void> pumpBar({
      required int activeIndex,
      required int totalCount,
      bool selectionMode = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightThemeData,
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Builder(
            builder: (context) {
              l10n = AppLocalizations.of(context);
              return Scaffold(
                body: SizedBox(
                  width: 370,
                  child: HistoryPopupFooterBar(
                    activeIndex: activeIndex,
                    totalCount: totalCount,
                    selectionMode: selectionMode,
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
    }

    await pumpBar(activeIndex: 0, totalCount: 3);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.textContaining('粘贴'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pumpBar(activeIndex: 1, totalCount: 5, selectionMode: true);
    expect(find.text('2 / 5'), findsOneWidget);
    expect(find.textContaining('Esc'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pumpBar(activeIndex: 0, totalCount: 0);
    expect(find.text('0 / 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
