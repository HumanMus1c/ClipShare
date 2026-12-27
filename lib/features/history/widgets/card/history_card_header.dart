import 'package:clipshare/core/database/tables/device.dart';
import 'package:clipshare/core/database/tables/history.dart';
import 'package:clipshare/core/extensions/history_data_extension.dart';
import 'package:clipshare/core/services/device/device_provider.dart';
import 'package:clipshare/core/services/tag/tag_provider.dart';
import 'package:clipshare/features/history/widgets/copy_icon_button.dart';
import 'package:clipshare/l10n/l10n.dart';
import 'package:clipshare/shared/extensions/context_extension.dart';
import 'package:clipshare/shared/utils/consumer_wrapper.dart';
import 'package:clipshare/shared/widgets/card_select_mark.dart';
import 'package:clipshare_ui/clipshare_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app_icon.dart';
import 'history_tag_row.dart';

///历史记录中的卡片显示的额外信息部分，如时间，大小等
class HistoryCardHeader extends ConsumerWidget {
  final History history;
  final bool showOriginData;

  /// 是否处于多选模式：多选时右侧操作钮让位勾选标记。
  final bool selectMode;

  /// 当前卡片是否已选中，仅在多选模式下有意义。
  final bool selected;
  final VoidCallback? onOriginButtonClicked;

  /// 搜索态定位按钮回调；为空时不展示定位入口。
  final VoidCallback? onLocatePressed;

  /// 定位态返回搜索结果按钮回调；为空时不展示返回图标。
  final VoidCallback? onReturnPressed;

  /// 定位/返回按钮的稳定锚点 key，供涟漪圆心测量。
  final GlobalKey? actionAnchorKey;

  /// 桌面弹窗前 9 条的速贴序号角标（1..9）。
  final int? quickIndex;

  /// 当前卡片是否处于键盘焦点高亮态。
  final bool keyboardFocused;

  /// 桌面端鼠标是否悬浮在当前卡片上。
  final bool hovered;

  /// 桌面悬浮快捷动作：快速预览。
  final VoidCallback? onQuickPreviewPressed;

  /// 桌面悬浮快捷动作：纯文本粘贴。
  final VoidCallback? onPlainTextPastePressed;

  /// 桌面悬浮快捷动作：置顶/取消置顶。
  final VoidCallback? onPinPressed;

  /// 桌面悬浮快捷动作：删除。
  final VoidCallback? onDeletePressed;

  const HistoryCardHeader({
    super.key,
    required this.history,
    this.showOriginData = false,
    this.selectMode = false,
    this.selected = false,
    this.onOriginButtonClicked,
    this.onLocatePressed,
    this.onReturnPressed,
    this.actionAnchorKey,
    this.quickIndex,
    this.keyboardFocused = false,
    this.hovered = false,
    this.onQuickPreviewPressed,
    this.onPlainTextPastePressed,
    this.onPinPressed,
    this.onDeletePressed,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 返回搜索入口优先于定位入口，两者共用卡片右上角的锚点按钮位。
    final isReturnAction = onReturnPressed != null;
    return Row(
      children: [
        //剪贴板来源
        if (history.source != null)
          Container(
            margin: const EdgeInsets.only(right: 5),
            child: AppIcon(appId: history.source!),
          ),
        //来源设备
        CChip(
          leading: const Icon(Icons.devices_rounded),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          selected: true,
          child: consumerWrapper((context, ref) => _buildDeviceChip(history, context, ref)),
        ),
        //标签
        Expanded(
          child: ClipRRect(
            child: consumerWrapper((context, ref) => _buildTagsRow(history, context, ref)),
          ),
        ),
        //多选态：勾选标记占右侧操作钮位
        if (selectMode)
          CardSelectMark(selected: selected)
        else ...[
          if (isReturnAction || onLocatePressed != null)
            CIconButton(
              key: actionAnchorKey,
              tooltip: isReturnAction ? l10n.historyReturnToSearch : l10n.historyLocateAction,
              size: .sm,
              onPressed: isReturnAction ? onReturnPressed : onLocatePressed,
              icon: Icon(
                isReturnAction ? Icons.arrow_back_rounded : Icons.my_location_rounded,
                size: 16,
                color: Colors.blueGrey,
              ),
            ),
          if (history.extracted != null)
            CIconButton(
              tooltip: showOriginData ? l10n.displayExtractedContent : l10n.displayOriginContent,
              size: .sm,
              onPressed: onOriginButtonClicked,
              icon: Icon(
                showOriginData ? Icons.zoom_in_map : Icons.zoom_out_map,
                size: 16,
                color: Colors.blueGrey,
              ),
            ),
          if (hovered) ...[
            if (onQuickPreviewPressed != null)
              CIconButton(
                key: Key('card_hover_preview_${history.id}'),
                tooltip: l10n.quickPreview,
                size: .sm,
                onPressed: onQuickPreviewPressed,
                icon: const Icon(
                  Icons.visibility_outlined,
                  size: 15,
                  color: Colors.blueGrey,
                ),
              ),
            if (onPlainTextPastePressed != null)
              CIconButton(
                key: Key('card_hover_plain_paste_${history.id}'),
                tooltip: l10n.pastePlainText,
                size: .sm,
                onPressed: onPlainTextPastePressed,
                icon: const Icon(
                  Icons.text_fields_rounded,
                  size: 15,
                  color: Colors.blueGrey,
                ),
              ),
            if (onPinPressed != null)
              CIconButton(
                key: Key('card_hover_pin_${history.id}'),
                tooltip: history.top ? l10n.cancelTopUp : l10n.topUp,
                size: .sm,
                onPressed: onPinPressed,
                icon: Icon(
                  history.top ? Icons.push_pin : Icons.push_pin_outlined,
                  size: 15,
                  color: history.top
                      ? context.colorScheme.primary
                      : Colors.blueGrey,
                ),
              ),
            if (onDeletePressed != null)
              CIconButton(
                key: Key('card_hover_delete_${history.id}'),
                tooltip: l10n.delete,
                size: .sm,
                onPressed: onDeletePressed,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 15,
                  color: Colors.redAccent,
                ),
              ),
          ],
          if (history.canCopy)
            CopyIconButton(
              onClick: () {
                history.copyContent(
                  context: context,
                  showFeedback: true,
                );
              },
            ),
          if (quickIndex != null) ...[
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: keyboardFocused
                    ? context.colorScheme.primary.withValues(alpha: 0.16)
                    : context.appColors.ink.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '$quickIndex',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: keyboardFocused
                      ? context.colorScheme.primary
                      : context.appColors.muted,
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

Widget _buildDeviceChip(History history, BuildContext context, WidgetRef ref) {
  final deviceState = ref.watch(deviceProvider);
  final devId = history.devId;
  final devName = deviceState.requireValue.getStoredName(devId);
  return Text(
    devName ?? unknownDeviceName,
    style: const TextStyle(fontSize: 11.5),
  );
}

Widget _buildTagsRow(History history, BuildContext context, WidgetRef ref) {
  ref.watch(tagProvider);
  return HistoryTagRow(hisId: history.id);
}
