import 'package:clipshare/core/platform/desktop/windows/windows_focus_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

ForegroundWindowInfo _info({
  required int hwnd,
  int rootOwnerHwnd = 0,
  int processId = 1000,
  bool isWindow = true,
  bool isVisible = true,
  bool isIconic = false,
  bool isOwnedByCurrentProcess = false,
  String? className = 'Notepad',
  String? rootClassName,
}) {
  return ForegroundWindowInfo(
    hwnd: hwnd,
    rootOwnerHwnd: rootOwnerHwnd == 0 ? hwnd : rootOwnerHwnd,
    processId: processId,
    isWindow: isWindow,
    isVisible: isVisible,
    isIconic: isIconic,
    isOwnedByCurrentProcess: isOwnedByCurrentProcess,
    className: className,
    rootClassName: rootClassName ?? className,
  );
}

void main() {
  group('WindowsFocusTracker.isEligiblePasteTarget', () {
    test('accepts regular app windows, File Explorer, and desktop', () {
      expect(
        WindowsFocusTracker.isEligiblePasteTarget(
          _info(hwnd: 1, className: 'Notepad'),
        ),
        isTrue,
      );
      expect(
        WindowsFocusTracker.isEligiblePasteTarget(
          _info(hwnd: 2, className: 'CabinetWClass'),
        ),
        isTrue,
      );
      expect(
        WindowsFocusTracker.isEligiblePasteTarget(
          _info(hwnd: 3, className: 'Progman'),
        ),
        isTrue,
      );
      expect(
        WindowsFocusTracker.isEligiblePasteTarget(
          _info(hwnd: 4, className: 'WorkerW'),
        ),
        isTrue,
      );
    });

    test('rejects taskbar and tray overflow chrome classes', () {
      for (final cls in WindowsFocusTracker.ignoredChromeClasses) {
        expect(
          WindowsFocusTracker.isEligiblePasteTarget(
            _info(hwnd: 10, className: cls),
          ),
          isFalse,
        );
        expect(
          WindowsFocusTracker.isEligiblePasteTarget(
            _info(hwnd: 11, className: 'ChildWindow', rootClassName: cls),
          ),
          isFalse,
        );
      }
    });

    test('rejects invalid, hidden, minimized, or own-process windows', () {
      expect(WindowsFocusTracker.isEligiblePasteTarget(_info(hwnd: 0)), isFalse);
      expect(
        WindowsFocusTracker.isEligiblePasteTarget(
          _info(hwnd: 12, isWindow: false),
        ),
        isFalse,
      );
      expect(
        WindowsFocusTracker.isEligiblePasteTarget(
          _info(hwnd: 13, isVisible: false),
        ),
        isFalse,
      );
      expect(
        WindowsFocusTracker.isEligiblePasteTarget(
          _info(hwnd: 14, isIconic: true),
        ),
        isFalse,
      );
      expect(
        WindowsFocusTracker.isEligiblePasteTarget(
          _info(hwnd: 15, isOwnedByCurrentProcess: true),
        ),
        isFalse,
      );
    });
  });

  group('WindowsFocusTracker.resolveTargetForPanelOpen', () {
    test('keeps last valid app when opened from taskbar or tray', () {
      final tracker = WindowsFocusTracker();
      final notepad = _info(hwnd: 101, processId: 2001, className: 'Notepad');
      final tray = _info(hwnd: 202, processId: 900, className: 'Shell_TrayWnd');

      expect(tracker.recordForeground(notepad), isTrue);
      final resolved = tracker.resolveTargetForPanelOpen(
        tray,
        (hwnd) => hwnd == 101 ? notepad : _info(hwnd: hwnd, isWindow: false),
      );
      expect(resolved, 101);
    });

    test('clears stale remembered handle if it is no longer eligible', () {
      final tracker = WindowsFocusTracker();
      final notepad = _info(hwnd: 101, processId: 2001, className: 'Notepad');
      final tray = _info(hwnd: 202, processId: 900, className: 'Shell_TrayWnd');

      tracker.recordForeground(notepad);
      final resolved = tracker.resolveTargetForPanelOpen(
        tray,
        (hwnd) => _info(hwnd: hwnd, isWindow: false),
      );
      expect(resolved, 0);
      expect(tracker.lastTargetHwnd, 0);
    });
  });

  group('WindowsFocusTracker.isTargetForeground', () {
    test('matches exact handle or shared GA_ROOTOWNER in same external PID', () {
      expect(
        WindowsFocusTracker.isTargetForeground(
          targetHwnd: 101,
          targetRootOwnerHwnd: 101,
          targetProcessId: 2001,
          foregroundHwnd: 101,
          foregroundRootOwnerHwnd: 101,
          foregroundProcessId: 2001,
          currentProcessId: 9999,
          foregroundClassName: 'Notepad',
        ),
        isTrue,
      );

      expect(
        WindowsFocusTracker.isTargetForeground(
          targetHwnd: 101,
          targetRootOwnerHwnd: 100,
          targetProcessId: 2001,
          foregroundHwnd: 102,
          foregroundRootOwnerHwnd: 100,
          foregroundProcessId: 2001,
          currentProcessId: 9999,
          foregroundClassName: '#32770',
        ),
        isTrue,
      );
    });

    test('rejects sibling window with different root owner or tray chrome', () {
      expect(
        WindowsFocusTracker.isTargetForeground(
          targetHwnd: 101,
          targetRootOwnerHwnd: 101,
          targetProcessId: 2001,
          foregroundHwnd: 102,
          foregroundRootOwnerHwnd: 102,
          foregroundProcessId: 2001,
          currentProcessId: 9999,
          foregroundClassName: 'CabinetWClass',
        ),
        isFalse,
      );

      expect(
        WindowsFocusTracker.isTargetForeground(
          targetHwnd: 101,
          targetRootOwnerHwnd: 100,
          targetProcessId: 2001,
          foregroundHwnd: 102,
          foregroundRootOwnerHwnd: 100,
          foregroundProcessId: 2001,
          currentProcessId: 9999,
          foregroundClassName: 'Shell_TrayWnd',
        ),
        isFalse,
      );
    });
  });
}
