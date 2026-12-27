import 'dart:io';

import '../desktop_window_adapter.dart';
import 'windows_window_adapter.dart';

DesktopWindowAdapter createDesktopWindowAdapter() {
  if (Platform.isWindows) {
    return WindowsWindowAdapter();
  }
  return DefaultDesktopWindowAdapter();
}
