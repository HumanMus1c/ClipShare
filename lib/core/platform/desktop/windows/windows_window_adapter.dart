import 'dart:ffi' hide Size;

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

import '../desktop_window_adapter.dart';
import 'windows_chrome_style.dart';
import 'windows_focus_tracker.dart';

typedef _DwmSetWindowAttributeNative = Int32 Function(
  IntPtr hwnd,
  Uint32 dwAttribute,
  Pointer<Void> pvAttribute,
  Uint32 cbAttribute,
);
typedef _DwmSetWindowAttributeDart = int Function(
  int hwnd,
  int dwAttribute,
  Pointer<Void> pvAttribute,
  int cbAttribute,
);

/// Win32 implementation of [DesktopWindowAdapter] for Windows 10/11 (win32 6.x).
class WindowsWindowAdapter extends DesktopWindowAdapter {
  static const int _classBufferLength = 256;
  static const int _titleBufferLength = 512;
  static const int _keyPressedMask = 0x8000;
  static const List<String> _popupClassNames = [
    'FLUTTER_HOST_WINDOW',
    'FlutterMultiWindow',
  ];

  final WindowsFocusTracker _focusTracker = WindowsFocusTracker();
  int _activeTargetHwnd = 0;
  _DwmSetWindowAttributeDart? _dwmSetWindowAttribute;
  bool _dwmLookupAttempted = false;

  @override
  bool get supportsNativeWindowsFeatures => true;

  HWND _toHwnd(int address) => HWND(Pointer.fromAddress(address));

  @override
  void captureTargetForegroundWindow() {
    final foregroundHwnd = GetForegroundWindow();
    final info = _inspectWindow(foregroundHwnd.address);
    _activeTargetHwnd = _focusTracker.resolveTargetForPanelOpen(
      info,
      _inspectWindow,
    );
  }

  @override
  Future<bool> restoreTargetForegroundWindow({
    Duration pollInterval = const Duration(milliseconds: 15),
    Duration timeout = const Duration(milliseconds: 200),
  }) async {
    final targetHwnd = _activeTargetHwnd != 0
        ? _activeTargetHwnd
        : _focusTracker.lastTargetHwnd;
    if (targetHwnd == 0) {
      return false;
    }

    final targetInfo = _inspectWindow(targetHwnd);
    if (!WindowsFocusTracker.isEligiblePasteTarget(targetInfo)) {
      return false;
    }

    if (_isTargetCurrentlyForeground(targetInfo)) {
      return true;
    }

    SetForegroundWindow(_toHwnd(targetHwnd));
    if (_isTargetCurrentlyForeground(targetInfo)) {
      return true;
    }

    _attachAndSetForeground(targetHwnd);

    final deadline = DateTime.now().add(timeout);
    while (true) {
      if (_isTargetCurrentlyForeground(targetInfo)) {
        return true;
      }
      if (!DateTime.now().isBefore(deadline)) {
        return false;
      }
      await Future<void>.delayed(pollInterval);
    }
  }

  @override
  Future<void> waitModifiersReleased({
    Duration pollInterval = const Duration(milliseconds: 10),
    Duration timeout = const Duration(milliseconds: 350),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (_anyModifierPressed()) {
      if (!DateTime.now().isBefore(deadline)) {
        break;
      }
      await Future<void>.delayed(pollInterval);
    }
  }

  @override
  void applyWindowChromeStyle({
    required bool isDark,
    String? windowTitle,
    bool roundedCorners = true,
  }) {
    final hwnd = windowTitle != null && windowTitle.isNotEmpty
        ? _findCurrentProcessPopupHwnd(windowTitle: windowTitle)
        : _findCurrentProcessWindowByClass('FLUTTER_RUNNER_WIN32_WINDOW');
    if (hwnd == 0) {
      return;
    }
    final dwmSet = _lookupDwmSetWindowAttribute();
    if (dwmSet == null) {
      return;
    }
    final valuePtr = calloc<Int32>();
    final colorPtr = calloc<Uint32>();
    try {
      valuePtr.value = isDark ? TRUE : FALSE;
      dwmSet(
        hwnd,
        WindowsChromeStyle.dwmwaUseImmersiveDarkMode,
        valuePtr.cast(),
        sizeOf<Int32>(),
      );
      valuePtr.value = roundedCorners
          ? WindowsChromeStyle.dwmwcpRound
          : WindowsChromeStyle.dwmwcpDoNotRound;
      dwmSet(
        hwnd,
        WindowsChromeStyle.dwmwaWindowCornerPreference,
        valuePtr.cast(),
        sizeOf<Int32>(),
      );
      colorPtr.value = isDark
          ? WindowsChromeStyle.darkBorderColorRef
          : WindowsChromeStyle.lightBorderColorRef;
      dwmSet(
        hwnd,
        WindowsChromeStyle.dwmwaBorderColor,
        colorPtr.cast(),
        sizeOf<Uint32>(),
      );
    } finally {
      calloc.free(valuePtr);
      calloc.free(colorPtr);
    }
  }

  _DwmSetWindowAttributeDart? _lookupDwmSetWindowAttribute() {
    if (!_dwmLookupAttempted) {
      _dwmLookupAttempted = true;
      try {
        final dwmapi = DynamicLibrary.open('dwmapi.dll');
        _dwmSetWindowAttribute = dwmapi.lookupFunction<
            _DwmSetWindowAttributeNative, _DwmSetWindowAttributeDart>(
          'DwmSetWindowAttribute',
        );
      } catch (_) {
        _dwmSetWindowAttribute = null;
      }
    }
    return _dwmSetWindowAttribute;
  }

  int _findCurrentProcessWindowByClass(String className) {
    final classNamePtr = className.toNativeUtf16();
    final pidPtr = calloc<Uint32>();
    final currentPid = GetCurrentProcessId();
    try {
      var candidate = FindWindowEx(
        null,
        null,
        PCWSTR(classNamePtr),
        null,
      ).value;
      while (candidate.address != 0) {
        pidPtr.value = 0;
        GetWindowThreadProcessId(candidate, pidPtr);
        if (pidPtr.value == currentPid) {
          return candidate.address;
        }
        candidate = FindWindowEx(
          null,
          candidate,
          PCWSTR(classNamePtr),
          null,
        ).value;
      }
      return 0;
    } finally {
      free(classNamePtr);
      calloc.free(pidPtr);
    }
  }

  int _findCurrentProcessPopupHwnd({String? windowTitle}) {
    final pidPtr = calloc<Uint32>();
    final titlePtr = wsalloc(_titleBufferLength);
    final currentPid = GetCurrentProcessId();
    var fallbackHwnd = 0;

    try {
      for (final className in _popupClassNames) {
        final classNamePtr = className.toNativeUtf16();
        try {
          var candidate = FindWindowEx(
            null,
            null,
            PCWSTR(classNamePtr),
            null,
          ).value;
          while (candidate.address != 0) {
            pidPtr.value = 0;
            GetWindowThreadProcessId(candidate, pidPtr);
            if (pidPtr.value == currentPid) {
              if (fallbackHwnd == 0) {
                fallbackHwnd = candidate.address;
              }
              if (windowTitle != null && windowTitle.isNotEmpty) {
                final len = GetWindowText(
                  candidate,
                  PWSTR(titlePtr),
                  _titleBufferLength,
                ).value;
                final title = len > 0 ? titlePtr.toDartString(length: len) : '';
                if (title == windowTitle) {
                  return candidate.address;
                }
              } else {
                return candidate.address;
              }
            }
            candidate = FindWindowEx(
              null,
              candidate,
              PCWSTR(classNamePtr),
              null,
            ).value;
          }
        } finally {
          free(classNamePtr);
        }
      }
      return fallbackHwnd;
    } finally {
      calloc.free(pidPtr);
      free(titlePtr);
    }
  }

  void _attachAndSetForeground(int targetHwnd) {
    final target = _toHwnd(targetHwnd);
    final fgHwnd = GetForegroundWindow();
    final currentThreadId = GetCurrentThreadId();
    final fgThreadId =
        fgHwnd.address != 0 ? GetWindowThreadProcessId(fgHwnd, nullptr) : 0;
    final attached = fgThreadId != 0 &&
        fgThreadId != currentThreadId &&
        AttachThreadInput(currentThreadId, fgThreadId, true);
    try {
      BringWindowToTop(target);
      SetForegroundWindow(target);
    } finally {
      if (attached) {
        AttachThreadInput(currentThreadId, fgThreadId, false);
      }
    }
  }

  bool _isTargetCurrentlyForeground(ForegroundWindowInfo targetInfo) {
    final fgHwnd = GetForegroundWindow();
    final fgInfo = _inspectWindow(fgHwnd.address);
    return WindowsFocusTracker.isTargetForeground(
      targetHwnd: targetInfo.hwnd,
      targetRootOwnerHwnd: targetInfo.rootOwnerHwnd,
      targetProcessId: targetInfo.processId,
      foregroundHwnd: fgInfo.hwnd,
      foregroundRootOwnerHwnd: fgInfo.rootOwnerHwnd,
      foregroundProcessId: fgInfo.processId,
      currentProcessId: GetCurrentProcessId(),
      foregroundClassName: fgInfo.className,
      foregroundRootClassName: fgInfo.rootClassName,
    );
  }

  ForegroundWindowInfo _inspectWindow(int hwndAddr) {
    if (hwndAddr == 0) {
      return const ForegroundWindowInfo(
        hwnd: 0,
        rootOwnerHwnd: 0,
        processId: 0,
        isWindow: false,
        isVisible: false,
        isIconic: false,
        isOwnedByCurrentProcess: false,
      );
    }
    final hwnd = _toHwnd(hwndAddr);
    final isWin = IsWindow(hwnd);
    final isVis = isWin && IsWindowVisible(hwnd);
    final isMin = isWin && IsIconic(hwnd);
    final pidPtr = calloc<Uint32>();
    try {
      pidPtr.value = 0;
      if (isWin) {
        GetWindowThreadProcessId(hwnd, pidPtr);
      }
      final pid = pidPtr.value;
      final rootOwner = isWin ? GetAncestor(hwnd, GA_ROOTOWNER).address : 0;
      final className = isWin ? _readClassName(hwnd) : null;
      final rootClassName = (isWin && rootOwner != 0 && rootOwner != hwndAddr)
          ? _readClassName(_toHwnd(rootOwner))
          : className;
      return ForegroundWindowInfo(
        hwnd: hwndAddr,
        rootOwnerHwnd: rootOwner,
        processId: pid,
        isWindow: isWin,
        isVisible: isVis,
        isIconic: isMin,
        isOwnedByCurrentProcess: pid != 0 && pid == GetCurrentProcessId(),
        className: className,
        rootClassName: rootClassName,
      );
    } finally {
      calloc.free(pidPtr);
    }
  }

  String? _readClassName(HWND hwnd) {
    final buffer = wsalloc(_classBufferLength);
    try {
      final len = GetClassName(
        hwnd,
        PWSTR(buffer),
        _classBufferLength,
      ).value;
      if (len <= 0) {
        return null;
      }
      return buffer.toDartString(length: len);
    } finally {
      free(buffer);
    }
  }

  bool _anyModifierPressed() {
    const modifiers = [
      VK_CONTROL,
      VK_MENU,
      VK_SHIFT,
      VK_LWIN,
      VK_RWIN,
    ];
    for (final vk in modifiers) {
      if ((GetAsyncKeyState(vk) & _keyPressedMask) != 0) {
        return true;
      }
    }
    return false;
  }
}
