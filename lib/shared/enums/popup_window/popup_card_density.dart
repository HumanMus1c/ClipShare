import 'package:clipshare/l10n/l10n.dart';

/// 桌面历史弹窗卡片密度预设。
enum PopupCardDensity {
  compact(cardHeight: 96.0, textMaxLines: 1),
  standard(cardHeight: 120.0, textMaxLines: 2),
  detailed(cardHeight: 168.0, textMaxLines: 4);

  final double cardHeight;
  final int textMaxLines;

  const PopupCardDensity({
    required this.cardHeight,
    required this.textMaxLines,
  });

  bool get isDense => this == PopupCardDensity.compact;

  /// 按系统文字缩放比例计算卡片高度，避免大字号下内容被截断。
  double scaledCardHeight(double textScaleFactor) {
    final s = textScaleFactor.clamp(1.0, 2.0);
    final baseFixed = isDense ? 36.0 : 44.0;
    final scalable = cardHeight - baseFixed;
    return (baseFixed + scalable * s).ceilToDouble();
  }

  /// 供设置下拉与切换提示展示的本地化文案。
  String get label {
    switch (this) {
      case .compact:
        return l10n.popupCardDensityCompact;
      case .standard:
        return l10n.popupCardDensityStandard;
      case .detailed:
        return l10n.popupCardDensityDetailed;
    }
  }

  /// 从配置字符串解析，未知值回退标准密度。
  static PopupCardDensity parse(String? raw) {
    if (raw == null || raw.isEmpty) {
      return PopupCardDensity.standard;
    }
    for (final value in PopupCardDensity.values) {
      if (value.name == raw) {
        return value;
      }
    }
    return PopupCardDensity.standard;
  }

  /// 循环切换密度档位。
  PopupCardDensity get next {
    switch (this) {
      case .compact:
        return .standard;
      case .standard:
        return .detailed;
      case .detailed:
        return .compact;
    }
  }
}
