import 'package:clipshare/core/services/clipboard/clipboard_capture_pause_provider.dart';
import 'package:clipshare/core/services/clipboard/clipboard_source_provider.dart';
import 'package:clipshare/core/services/device/device_provider.dart';
import 'package:clipshare/core/services/tag/tag_provider.dart';
import 'package:clipshare/core/settings/quick_bar/quick_bar_config.dart';
import 'package:clipshare/core/settings/quick_bar/quick_bar_config_provider.dart';
import 'package:clipshare/features/history/pages/history_window.dart';
import 'package:clipshare/features/history/providers/history_provider.dart';
import 'package:clipshare/features/history/providers/search_provider.dart';
import 'package:clipshare/features/history/widgets/history_multi_selection_controller.dart';
import 'package:clipshare/l10n/gen/app_localizations_en.dart';
import 'package:clipshare/l10n/l10n_global.dart';
import 'package:clipshare_ui/clipshare_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/history_notifier_fakes.dart';
import '../../../helpers/search_notifier_fakes.dart';

void main() {
  setUp(() {
    l10n = AppLocalizationsEn();
  });

  testWidgets('popup shows indefinite & timed paused amber banners and resumes capture', (tester) async {
    final container = ProviderContainer(
      overrides: [
        deviceProvider.overrideWith(FakeDeviceNotifier.new),
        tagProvider.overrideWith(FakeTagNotifier.new),
        clipboardSourceProvider.overrideWith(FakeClipboardSourceNotifier.new),
        historiesProvider.overrideWith(() => FakeHistoriesNotifier(const [])),
        searchProvider(null).overrideWith(RecordingSearchNotifier.new),
        quickBarConfigProvider.overrideWith((ref) async => QuickBarConfig.defaults),
      ],
    );
    addTearDown(container.dispose);
    await container.read(deviceProvider.future);
    await container.read(tagProvider.future);
    await container.read(clipboardSourceProvider.future);

    final selection = HistoryMultiSelectionController();
    addTearDown(selection.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: CTheme.light(material: const CMaterialConfig(useBlur: false)),
          home: Scaffold(
            body: SizedBox(
              width: 370,
              height: 630,
              child: HistoryWindow(
                selectionController: selection,
                scrollController: scroll,
                onResetLocator: () {},
                child: HistoryPopupSearchContent(
                  listView: const SizedBox.expand(),
                  selectionController: selection,
                  onToggleSelection: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('popup_capture_paused_banner')), findsNothing);

    container.read(clipboardCapturePausedProvider.notifier).pause();
    await tester.pump();
    expect(find.byKey(const Key('popup_capture_paused_banner')), findsOneWidget);
    expect(find.text(l10n.clipboardCapturePausedBanner), findsOneWidget);

    container.read(clipboardCapturePausedProvider.notifier).pause(
          duration: const Duration(minutes: 15),
        );
    await tester.pump();
    final timeLabel = container.read(clipboardCapturePausedProvider).resumeTimeLabel!;
    expect(find.text(l10n.clipboardCapturePausedUntil(timeLabel)), findsOneWidget);

    await tester.tap(find.byKey(const Key('popup_resume_capture_btn')));
    await tester.pump();
    expect(container.read(clipboardCapturePausedProvider).paused, isFalse);
    expect(find.byKey(const Key('popup_capture_paused_banner')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
