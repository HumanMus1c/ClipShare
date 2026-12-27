import 'desktop_window_adapter_stub.dart'
    if (dart.library.io) 'windows/windows_window_adapter_loader.dart'
    as loader;

/// Cross-platform contract for native desktop popup focus restoration,
/// modifier-key release waiting, and Win11 DWM chrome styling.
abstract class DesktopWindowAdapter {
  bool get supportsNativeWindowsFeatures => false;

  void captureTargetForegroundWindow() {}

  Future<bool> restoreTargetForegroundWindow({
    Duration pollInterval = const Duration(milliseconds: 15),
    Duration timeout = const Duration(milliseconds: 200),
  }) async {
    return true;
  }

  Future<void> waitModifiersReleased({
    Duration pollInterval = const Duration(milliseconds: 10),
    Duration timeout = const Duration(milliseconds: 350),
  }) async {}

  void applyWindowChromeStyle({
    required bool isDark,
    String? windowTitle,
    bool roundedCorners = true,
  }) {}
}

class DefaultDesktopWindowAdapter extends DesktopWindowAdapter {}

final DesktopWindowAdapter desktopWindowAdapter =
    loader.createDesktopWindowAdapter();
