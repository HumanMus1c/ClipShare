/// Pure-Dart Windows 10/11 DWM attribute constants and COLORREF helper.
class WindowsChromeStyle {
  WindowsChromeStyle._();

  static const int dwmwaUseImmersiveDarkMode = 20;
  static const int dwmwaWindowCornerPreference = 33;
  static const int dwmwaBorderColor = 34;

  static const int dwmwcpDefault = 0;
  static const int dwmwcpDoNotRound = 1;
  static const int dwmwcpRound = 2;
  static const int dwmwcpRoundSmall = 3;

  static final int darkBorderColorRef = colorRefFromRgb(0x3A, 0x3A, 0x3A);
  static final int lightBorderColorRef = colorRefFromRgb(0xDC, 0xDC, 0xDC);

  /// Converts 8-bit RGB channels to Win32 COLORREF (`0x00BBGGRR`).
  static int colorRefFromRgb(int r, int g, int b) {
    final red = r.clamp(0, 255);
    final green = g.clamp(0, 255);
    final blue = b.clamp(0, 255);
    return (blue << 16) | (green << 8) | red;
  }
}
