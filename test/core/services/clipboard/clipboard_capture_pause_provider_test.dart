import 'package:clipshare/core/services/clipboard/clipboard_capture_pause_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('supports indefinite pause, manual resume, and toggle', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final initial = container.read(clipboardCapturePausedProvider);
    expect(initial.paused, isFalse);
    expect(initial.hasAutoResume, isFalse);
    expect(initial.resumeTimeLabel, isNull);

    final toggled = container.read(clipboardCapturePausedProvider.notifier).toggle();
    expect(toggled, isTrue);
    final paused = container.read(clipboardCapturePausedProvider);
    expect(paused.paused, isTrue);
    expect(paused.hasAutoResume, isFalse);
    expect(paused.resumeTimeLabel, isNull);

    container.read(clipboardCapturePausedProvider.notifier).resume();
    expect(container.read(clipboardCapturePausedProvider).paused, isFalse);
  });

  test('timed pause exposes resumeTimeLabel and auto-resumes', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(clipboardCapturePausedProvider.notifier).pause(
          duration: const Duration(milliseconds: 80),
        );
    final state = container.read(clipboardCapturePausedProvider);
    expect(state.paused, isTrue);
    expect(state.hasAutoResume, isTrue);
    expect(state.resumeTimeLabel, matches(RegExp(r'^\d{2}:\d{2}$')));

    await Future<void>.delayed(const Duration(milliseconds: 140));
    final after = container.read(clipboardCapturePausedProvider);
    expect(after.paused, isFalse);
    expect(after.resumeAt, isNull);
  });

  test('manual resume cancels pending auto-resume timer', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(clipboardCapturePausedProvider.notifier);
    notifier.pause(duration: const Duration(milliseconds: 80));
    notifier.resume();
    expect(container.read(clipboardCapturePausedProvider).paused, isFalse);

    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(container.read(clipboardCapturePausedProvider).paused, isFalse);
  });
}
