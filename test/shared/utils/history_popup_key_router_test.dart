import 'package:clipshare/shared/utils/history_popup_key_router.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

HistoryPopupKeyState _state({
  bool isComposing = false,
  bool searchHasText = false,
  bool searchFocused = true,
  bool selectionMode = false,
  bool quickPreviewOpen = false,
  int itemCount = 10,
  int activeIndex = 0,
}) {
  return HistoryPopupKeyState(
    isComposing: isComposing,
    searchHasText: searchHasText,
    searchFocused: searchFocused,
    selectionMode: selectionMode,
    quickPreviewOpen: quickPreviewOpen,
    itemCount: itemCount,
    activeIndex: activeIndex,
  );
}

HistoryPopupKeyInput _input(
  LogicalKeyboardKey key, {
  bool primary = false,
  bool shift = false,
  bool alt = false,
}) {
  return HistoryPopupKeyInput(
    logicalKey: key,
    isPrimaryModifierPressed: primary,
    isShiftPressed: shift,
    isAltPressed: alt,
  );
}

void main() {
  group('HistoryPopupKeyRouter IME protection', () {
    test('ignores Enter, Escape, arrows, and delete while IME composing', () {
      final composing = _state(isComposing: true, searchHasText: true);
      for (final key in [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
        LogicalKeyboardKey.escape,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.pageUp,
        LogicalKeyboardKey.pageDown,
        LogicalKeyboardKey.backspace,
        LogicalKeyboardKey.delete,
      ]) {
        expect(
          HistoryPopupKeyRouter.resolve(composing, _input(key)).type,
          HistoryPopupKeyActionType.ignore,
        );
      }
    });
  });

  group('HistoryPopupKeyRouter Escape hierarchy', () {
    test('closes quick preview first before selection/search/popup', () {
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(quickPreviewOpen: true, selectionMode: true, searchHasText: true),
          _input(LogicalKeyboardKey.escape),
        ).type,
        HistoryPopupKeyActionType.escapeClosePreview,
      );
    });

    test('exits selection first, then clears search, then closes popup', () {
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(selectionMode: true, searchHasText: true),
          _input(LogicalKeyboardKey.escape),
        ).type,
        HistoryPopupKeyActionType.escapeExitSelection,
      );
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(selectionMode: false, searchHasText: true),
          _input(LogicalKeyboardKey.escape),
        ).type,
        HistoryPopupKeyActionType.escapeClearSearch,
      );
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(selectionMode: false, searchHasText: false),
          _input(LogicalKeyboardKey.escape),
        ).type,
        HistoryPopupKeyActionType.escapeClosePopup,
      );
    });
  });

  group('HistoryPopupKeyRouter actions', () {
    test('routes Enter and Shift+Enter to paste and plain-text paste', () {
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(itemCount: 3),
          _input(LogicalKeyboardKey.enter),
        ).type,
        HistoryPopupKeyActionType.pasteSelected,
      );
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(itemCount: 3),
          _input(LogicalKeyboardKey.enter, shift: true),
        ).type,
        HistoryPopupKeyActionType.pasteSelectedPlainText,
      );
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(itemCount: 0),
          _input(LogicalKeyboardKey.enter),
        ).type,
        HistoryPopupKeyActionType.ignore,
      );
    });

    test('routes Ctrl/Cmd + 1..9 within itemCount bounds', () {
      final hit = HistoryPopupKeyRouter.resolve(
        _state(itemCount: 5),
        _input(LogicalKeyboardKey.digit3, primary: true),
      );
      expect(hit.type, HistoryPopupKeyActionType.quickPasteIndex);
      expect(hit.index, 2);

      final outOfRange = HistoryPopupKeyRouter.resolve(
        _state(itemCount: 2),
        _input(LogicalKeyboardKey.digit5, primary: true),
      );
      expect(outOfRange.type, HistoryPopupKeyActionType.ignore);
    });

    test('protects Delete while typing inside non-empty search box', () {
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(searchFocused: true, searchHasText: true, itemCount: 4),
          _input(LogicalKeyboardKey.delete),
        ).type,
        HistoryPopupKeyActionType.ignore,
      );
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(searchFocused: true, searchHasText: false, itemCount: 4),
          _input(LogicalKeyboardKey.delete),
        ).type,
        HistoryPopupKeyActionType.deleteSelected,
      );
    });

    test('routes navigation, Ctrl+F, and Ctrl+P', () {
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(),
          _input(LogicalKeyboardKey.arrowDown),
        ).type,
        HistoryPopupKeyActionType.moveDown,
      );
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(),
          _input(LogicalKeyboardKey.keyF, primary: true),
        ).type,
        HistoryPopupKeyActionType.focusSearch,
      );
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(),
          _input(LogicalKeyboardKey.keyP, primary: true),
        ).type,
        HistoryPopupKeyActionType.togglePinSelected,
      );
    });

    test('routes F3 to quick preview even when search is focused', () {
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(searchFocused: true, searchHasText: true, itemCount: 3),
          _input(LogicalKeyboardKey.f3),
        ).type,
        HistoryPopupKeyActionType.toggleQuickPreview,
      );
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(searchFocused: true, itemCount: 0),
          _input(LogicalKeyboardKey.f3),
        ).type,
        HistoryPopupKeyActionType.ignore,
      );
      expect(
        HistoryPopupKeyRouter.resolve(
          _state(searchFocused: true, itemCount: 3),
          _input(LogicalKeyboardKey.f3, shift: true),
        ).type,
        HistoryPopupKeyActionType.ignore,
      );
    });
  });
}
