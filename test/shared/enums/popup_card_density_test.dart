import 'package:clipshare/shared/enums/popup_window/popup_card_density.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PopupCardDensity', () {
    test('parse resolves known values and falls back to standard', () {
      expect(PopupCardDensity.parse('compact'), PopupCardDensity.compact);
      expect(PopupCardDensity.parse('standard'), PopupCardDensity.standard);
      expect(PopupCardDensity.parse('detailed'), PopupCardDensity.detailed);
      expect(PopupCardDensity.parse('unknown'), PopupCardDensity.standard);
      expect(PopupCardDensity.parse(''), PopupCardDensity.standard);
      expect(PopupCardDensity.parse(null), PopupCardDensity.standard);
    });

    test('next cycles compact -> standard -> detailed -> compact', () {
      expect(PopupCardDensity.compact.next, PopupCardDensity.standard);
      expect(PopupCardDensity.standard.next, PopupCardDensity.detailed);
      expect(PopupCardDensity.detailed.next, PopupCardDensity.compact);
    });

    test('exposes expected heights, max lines, and isDense flag', () {
      expect(PopupCardDensity.compact.cardHeight, 96.0);
      expect(PopupCardDensity.compact.textMaxLines, 1);
      expect(PopupCardDensity.compact.isDense, isTrue);

      expect(PopupCardDensity.standard.cardHeight, 120.0);
      expect(PopupCardDensity.standard.textMaxLines, 2);
      expect(PopupCardDensity.standard.isDense, isFalse);

      expect(PopupCardDensity.detailed.cardHeight, 168.0);
      expect(PopupCardDensity.detailed.textMaxLines, 4);
      expect(PopupCardDensity.detailed.isDense, isFalse);
    });

    test('scaledCardHeight keeps 1.0x base heights and scales up to 2.0x clamp', () {
      expect(PopupCardDensity.compact.scaledCardHeight(1.0), 96.0);
      expect(PopupCardDensity.standard.scaledCardHeight(1.0), 120.0);
      expect(PopupCardDensity.detailed.scaledCardHeight(1.0), 168.0);

      expect(PopupCardDensity.compact.scaledCardHeight(0.8), 96.0);
      expect(PopupCardDensity.compact.scaledCardHeight(1.42), 122.0);
      expect(PopupCardDensity.standard.scaledCardHeight(1.42), 152.0);
      expect(PopupCardDensity.detailed.scaledCardHeight(1.42), 221.0);

      expect(
        PopupCardDensity.standard.scaledCardHeight(2.5),
        PopupCardDensity.standard.scaledCardHeight(2.0),
      );
      expect(
        PopupCardDensity.standard.scaledCardHeight(1.42),
        greaterThan(PopupCardDensity.standard.scaledCardHeight(1.0)),
      );
    });
  });
}
