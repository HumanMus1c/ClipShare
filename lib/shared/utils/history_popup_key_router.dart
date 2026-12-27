import 'package:flutter/services.dart';

enum HistoryPopupKeyActionType {
  ignore,
  moveUp,
  moveDown,
  pageUp,
  pageDown,
  pasteSelected,
  pasteSelectedPlainText,
  quickPasteIndex,
  focusSearch,
  togglePinSelected,
  deleteSelected,
  toggleQuickPreview,
  escapeClosePreview,
  escapeExitSelection,
  escapeClearSearch,
  escapeClosePopup,
}

class HistoryPopupKeyAction {
  final HistoryPopupKeyActionType type;
  final int? index;

  const HistoryPopupKeyAction(this.type, {this.index});

  const HistoryPopupKeyAction.ignore() : this(HistoryPopupKeyActionType.ignore);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HistoryPopupKeyAction &&
            other.type == type &&
            other.index == index);
  }

  @override
  int get hashCode => Object.hash(type, index);

  @override
  String toString() => 'HistoryPopupKeyAction($type, index: $index)';
}

class HistoryPopupKeyState {
  final bool isComposing;
  final bool searchHasText;
  final bool searchFocused;
  final bool selectionMode;
  final bool quickPreviewOpen;
  final int itemCount;
  final int activeIndex;

  const HistoryPopupKeyState({
    required this.isComposing,
    required this.searchHasText,
    required this.searchFocused,
    required this.selectionMode,
    this.quickPreviewOpen = false,
    required this.itemCount,
    required this.activeIndex,
  });
}

class HistoryPopupKeyInput {
  final LogicalKeyboardKey logicalKey;
  final bool isPrimaryModifierPressed;
  final bool isShiftPressed;
  final bool isAltPressed;

  const HistoryPopupKeyInput({
    required this.logicalKey,
    required this.isPrimaryModifierPressed,
    required this.isShiftPressed,
    required this.isAltPressed,
  });
}

/// Pure keyboard routing state machine for the desktop quick-paste history popup.
/// Guards active IME composition so CJK input keys never trigger paste or close.
class HistoryPopupKeyRouter {
  static final Map<LogicalKeyboardKey, int> _digitToIndex = {
    LogicalKeyboardKey.digit1: 0,
    LogicalKeyboardKey.digit2: 1,
    LogicalKeyboardKey.digit3: 2,
    LogicalKeyboardKey.digit4: 3,
    LogicalKeyboardKey.digit5: 4,
    LogicalKeyboardKey.digit6: 5,
    LogicalKeyboardKey.digit7: 6,
    LogicalKeyboardKey.digit8: 7,
    LogicalKeyboardKey.digit9: 8,
    LogicalKeyboardKey.numpad1: 0,
    LogicalKeyboardKey.numpad2: 1,
    LogicalKeyboardKey.numpad3: 2,
    LogicalKeyboardKey.numpad4: 3,
    LogicalKeyboardKey.numpad5: 4,
    LogicalKeyboardKey.numpad6: 5,
    LogicalKeyboardKey.numpad7: 6,
    LogicalKeyboardKey.numpad8: 7,
    LogicalKeyboardKey.numpad9: 8,
  };

  static final Set<LogicalKeyboardKey> _imeProtectedKeys = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.backspace,
    LogicalKeyboardKey.delete,
  };

  static HistoryPopupKeyAction resolve(
    HistoryPopupKeyState state,
    HistoryPopupKeyInput input,
  ) {
    final key = input.logicalKey;

    if (state.isComposing && _imeProtectedKeys.contains(key)) {
      return const HistoryPopupKeyAction.ignore();
    }

    if (key == LogicalKeyboardKey.escape) {
      if (state.quickPreviewOpen) {
        return const HistoryPopupKeyAction(
          HistoryPopupKeyActionType.escapeClosePreview,
        );
      }
      if (state.selectionMode) {
        return const HistoryPopupKeyAction(
          HistoryPopupKeyActionType.escapeExitSelection,
        );
      }
      if (state.searchHasText) {
        return const HistoryPopupKeyAction(
          HistoryPopupKeyActionType.escapeClearSearch,
        );
      }
      return const HistoryPopupKeyAction(
        HistoryPopupKeyActionType.escapeClosePopup,
      );
    }

    if (input.isPrimaryModifierPressed && !input.isAltPressed) {
      if (key == LogicalKeyboardKey.space && state.itemCount > 0) {
        return const HistoryPopupKeyAction(
          HistoryPopupKeyActionType.toggleQuickPreview,
        );
      }
      if (key == LogicalKeyboardKey.keyF) {
        return const HistoryPopupKeyAction(
          HistoryPopupKeyActionType.focusSearch,
        );
      }
      if (key == LogicalKeyboardKey.keyP && state.itemCount > 0) {
        return const HistoryPopupKeyAction(
          HistoryPopupKeyActionType.togglePinSelected,
        );
      }
      final quickIdx = _digitToIndex[key];
      if (quickIdx != null && quickIdx < state.itemCount) {
        return HistoryPopupKeyAction(
          HistoryPopupKeyActionType.quickPasteIndex,
          index: quickIdx,
        );
      }
      return const HistoryPopupKeyAction.ignore();
    }

    if (!input.isPrimaryModifierPressed && !input.isAltPressed) {
      if (key == LogicalKeyboardKey.arrowUp) {
        return const HistoryPopupKeyAction(HistoryPopupKeyActionType.moveUp);
      }
      if (key == LogicalKeyboardKey.arrowDown) {
        return const HistoryPopupKeyAction(HistoryPopupKeyActionType.moveDown);
      }
      if (key == LogicalKeyboardKey.pageUp) {
        return const HistoryPopupKeyAction(HistoryPopupKeyActionType.pageUp);
      }
      if (key == LogicalKeyboardKey.pageDown) {
        return const HistoryPopupKeyAction(HistoryPopupKeyActionType.pageDown);
      }
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter) {
        if (state.itemCount <= 0) {
          return const HistoryPopupKeyAction.ignore();
        }
        return HistoryPopupKeyAction(
          input.isShiftPressed
              ? HistoryPopupKeyActionType.pasteSelectedPlainText
              : HistoryPopupKeyActionType.pasteSelected,
        );
      }
      if (key == LogicalKeyboardKey.f3 &&
          !input.isShiftPressed &&
          state.itemCount > 0) {
        return const HistoryPopupKeyAction(
          HistoryPopupKeyActionType.toggleQuickPreview,
        );
      }
      if (key == LogicalKeyboardKey.space &&
          !state.searchFocused &&
          state.itemCount > 0) {
        return const HistoryPopupKeyAction(
          HistoryPopupKeyActionType.toggleQuickPreview,
        );
      }
      if (key == LogicalKeyboardKey.delete &&
          (!state.searchFocused || !state.searchHasText) &&
          state.itemCount > 0) {
        return const HistoryPopupKeyAction(
          HistoryPopupKeyActionType.deleteSelected,
        );
      }
    }

    return const HistoryPopupKeyAction.ignore();
  }
}
