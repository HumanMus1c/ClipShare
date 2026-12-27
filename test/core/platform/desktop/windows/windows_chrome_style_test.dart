import 'package:clipshare/core/platform/desktop/windows/windows_chrome_style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WindowsChromeStyle', () {
    test('uses documented Win11 DWM attribute constants', () {
      expect(WindowsChromeStyle.dwmwaUseImmersiveDarkMode, 20);
      expect(WindowsChromeStyle.dwmwaWindowCornerPreference, 33);
      expect(WindowsChromeStyle.dwmwaBorderColor, 34);
      expect(WindowsChromeStyle.dwmwcpRound, 2);
      expect(WindowsChromeStyle.dwmwcpDoNotRound, 1);
    });

    test('converts RGB channels into Win32 COLORREF (0x00BBGGRR)', () {
      expect(WindowsChromeStyle.colorRefFromRgb(0x11, 0x22, 0x33), 0x00332211);
      expect(WindowsChromeStyle.colorRefFromRgb(255, 0, 0), 0x000000FF);
      expect(WindowsChromeStyle.colorRefFromRgb(0, 0, 255), 0x00FF0000);
      expect(WindowsChromeStyle.darkBorderColorRef, 0x003A3A3A);
      expect(WindowsChromeStyle.lightBorderColorRef, 0x00DCDCDC);
    });
  });
}
