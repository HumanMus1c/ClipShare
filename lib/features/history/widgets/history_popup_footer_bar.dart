import 'package:clipshare/l10n/l10n.dart';
import 'package:clipshare_ui/clipshare_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Compact bottom status bar for the desktop floating history popup showing
/// active item position and mode-aware keyboard shortcut hints.
class HistoryPopupFooterBar extends StatelessWidget {
  final int activeIndex;
  final int totalCount;
  final bool selectionMode;

  const HistoryPopupFooterBar({
    super.key,
    required this.activeIndex,
    required this.totalCount,
    this.selectionMode = false,
  });

  String _buildCounterText() {
    if (totalCount <= 0) {
      return '0 / 0';
    }
    final displayIndex = activeIndex.clamp(0, totalCount - 1) + 1;
    return '$displayIndex / $totalCount';
  }

  String _buildHintText() {
    if (selectionMode) {
      return 'Esc ${l10n.deselect}';
    }
    return '↵ ${l10n.hintPaste}'
        ' · ⇧↵ ${l10n.hintPlainPaste}'
        ' · F3 ${l10n.hintPreview}'
        ' · Esc ${l10n.hintClose}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sp = context.cSpacings;
    final muted = colors.muted;
    return Container(
      key: const Key('history_popup_footer_bar'),
      height: 26,
      padding: EdgeInsets.symmetric(horizontal: sp.sp3),
      decoration: BoxDecoration(
        color: colors.panelFill.withValues(alpha: 0.72),
        border: Border(
          top: BorderSide(
            color: colors.line.withValues(alpha: 0.7),
            width: 0.75,
          ),
        ),
      ),
      child: Row(
        children: [
          Text(
            _buildCounterText(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: muted,
            ),
          ),
          SizedBox(width: sp.sp2),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                _buildHintText(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: muted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
