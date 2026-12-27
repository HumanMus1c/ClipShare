/// Snapshot of a Win32 window used to decide whether it is an eligible external
/// paste target (ignoring taskbar/tray chrome while preserving File Explorer and desktop).
class ForegroundWindowInfo {
  final int hwnd;
  final int rootOwnerHwnd;
  final int processId;
  final bool isWindow;
  final bool isVisible;
  final bool isIconic;
  final bool isOwnedByCurrentProcess;
  final String? className;
  final String? rootClassName;

  const ForegroundWindowInfo({
    required this.hwnd,
    required this.rootOwnerHwnd,
    required this.processId,
    required this.isWindow,
    required this.isVisible,
    required this.isIconic,
    required this.isOwnedByCurrentProcess,
    this.className,
    this.rootClassName,
  });
}

/// Tracks the most recent eligible external foreground window so opening the
/// history popup from the taskbar or system tray still restores focus and pastes
/// back into the real target application instead of `explorer.exe` tray chrome.
class WindowsFocusTracker {
  static const Set<String> ignoredChromeClasses = {
    'Shell_TrayWnd',
    'Shell_SecondaryTrayWnd',
    'NotifyIconOverflowWindow',
    'TopLevelWindowForOverflowXamlIsland',
  };

  int _lastTargetHwnd = 0;

  int get lastTargetHwnd => _lastTargetHwnd;

  static bool isIgnoredTaskbarOrTrayClass(String? className) {
    if (className == null) {
      return false;
    }
    final trimmed = className.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    return ignoredChromeClasses.contains(trimmed);
  }

  /// File Explorer (`CabinetWClass`) and desktop (`Progman`/`WorkerW`) are valid
  /// paste targets and are intentionally NOT excluded here.
  static bool isEligiblePasteTarget(ForegroundWindowInfo info) {
    if (info.hwnd == 0 ||
        !info.isWindow ||
        !info.isVisible ||
        info.isIconic ||
        info.isOwnedByCurrentProcess) {
      return false;
    }
    if (isIgnoredTaskbarOrTrayClass(info.className) ||
        isIgnoredTaskbarOrTrayClass(info.rootClassName)) {
      return false;
    }
    return true;
  }

  /// Validates whether the live foreground window satisfies focus restoration for
  /// [targetHwnd]: accepts either an exact handle match or a verifiable same-process
  /// owner tree (shared non-zero `GA_ROOTOWNER`) while rejecting unrelated sibling
  /// windows and taskbar/tray chrome.
  static bool isTargetForeground({
    required int targetHwnd,
    required int targetRootOwnerHwnd,
    required int targetProcessId,
    required int foregroundHwnd,
    required int foregroundRootOwnerHwnd,
    required int foregroundProcessId,
    required int currentProcessId,
    String? foregroundClassName,
    String? foregroundRootClassName,
  }) {
    if (targetHwnd == 0 || foregroundHwnd == 0) {
      return false;
    }
    if (foregroundHwnd == targetHwnd) {
      return true;
    }
    if (isIgnoredTaskbarOrTrayClass(foregroundClassName) ||
        isIgnoredTaskbarOrTrayClass(foregroundRootClassName)) {
      return false;
    }
    return targetRootOwnerHwnd != 0 &&
        foregroundRootOwnerHwnd == targetRootOwnerHwnd &&
        targetProcessId != 0 &&
        foregroundProcessId == targetProcessId &&
        foregroundProcessId != currentProcessId;
  }

  bool recordForeground(ForegroundWindowInfo info) {
    if (!isEligiblePasteTarget(info)) {
      return false;
    }
    _lastTargetHwnd = info.hwnd;
    return true;
  }

  int resolveTargetForPanelOpen(
    ForegroundWindowInfo currentForeground,
    ForegroundWindowInfo Function(int hwnd) inspectWindow,
  ) {
    if (recordForeground(currentForeground)) {
      return currentForeground.hwnd;
    }
    final recorded = _lastTargetHwnd;
    if (recorded == 0) {
      return 0;
    }
    final recordedInfo = inspectWindow(recorded);
    if (isEligiblePasteTarget(recordedInfo)) {
      return recorded;
    }
    _lastTargetHwnd = 0;
    return 0;
  }

  void reset() {
    _lastTargetHwnd = 0;
  }
}
