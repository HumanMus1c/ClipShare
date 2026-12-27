import 'package:clipshare/core/database/tables/app_info.dart';
import 'package:clipshare/core/database/tables/device.dart';
import 'package:clipshare/features/history/widgets/filter/filter_dialog.dart';
import 'package:clipshare/l10n/l10n.dart';
import 'package:clipshare/shared/enums/popup_window/popup_card_density.dart';
import 'package:clipshare/shared/models/history/search_filter.dart';
import 'package:clipshare_ui/clipshare_ui.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:material_ui/material_ui.dart';

/// 历史页工具栏：搜索、更多筛选、导出、布局切换与多选。
///
/// [compact] 用于弹窗等窄窗口：图标钮取紧凑尺寸；
/// 导出、布局切换与多选可分别通过 [showExport]、[showLayoutToggle]、
/// [showSelection] 控制是否展示。
class HistoryFilter extends StatefulWidget {
  final SearchFilter value;
  final List<Device> devices;
  final List<String> tags;
  final List<AppInfo> sources;
  final ValueChanged<SearchFilter> onChanged;

  /// 搜索框关键词变化回调；[immediate] 为 true 时要求立即应用（提交或清空）。
  final void Function(String content, {bool immediate}) onContentChange;
  final VoidCallback? onExport;
  final bool selectionEnabled;
  final VoidCallback onToggleSelection;
  final bool grid;
  final VoidCallback? onToggleLayout;

  /// 是否使用紧凑图标尺寸。
  final bool compact;

  /// 是否展示导出按钮；[onExport] 为空时同样不展示。
  final bool showExport;

  /// 是否展示列布局切换按钮；[onToggleLayout] 为空时同样不展示。
  final bool showLayoutToggle;

  /// 是否展示多选按钮。
  final bool showSelection;

  /// 可选外部搜索控制器（弹窗全键盘流用于读取 IME composing 与 Esc 清空）。
  final TextEditingController? searchController;

  /// 可选外部搜索框焦点节点（弹窗呼出自动聚焦与 Ctrl+F 全选）。
  final FocusNode? searchFocusNode;

  /// 搜索框外层按键拦截回调。
  final KeyEventResult Function(FocusNode, KeyEvent)? onSearchKeyEvent;

  /// 可选桌面弹窗卡片密度（传入且提供切换回调时展示密度切换按钮）。
  final PopupCardDensity? cardDensity;

  /// 循环切换桌面弹窗卡片密度回调。
  final VoidCallback? onCycleCardDensity;

  /// 是否仅查看置顶记录。
  final bool onlyPinned;

  /// 切换仅看置顶筛选回调。
  final VoidCallback? onToggleOnlyPinned;

  const HistoryFilter({
    super.key,
    required this.value,
    required this.devices,
    required this.tags,
    required this.sources,
    required this.onChanged,
    required this.onContentChange,
    required this.selectionEnabled,
    required this.onToggleSelection,
    this.onExport,
    this.grid = false,
    this.onToggleLayout,
    this.compact = false,
    this.showExport = true,
    this.showLayoutToggle = true,
    this.showSelection = true,
    this.searchController,
    this.searchFocusNode,
    this.onSearchKeyEvent,
    this.cardDensity,
    this.onCycleCardDensity,
    this.onlyPinned = false,
    this.onToggleOnlyPinned,
  });

  @override
  State<HistoryFilter> createState() => _HistoryFilterState();
}

class _HistoryFilterState extends State<HistoryFilter> {
  TextEditingController? _ownedTextController;

  TextEditingController get _textController =>
      widget.searchController ?? _ownedTextController!;

  /// 工具栏图标钮尺寸：窄窗口用紧凑档，避免挤压搜索框。
  CIconButtonSize get _iconSize => widget.compact ? .sm : .md;

  @override
  void initState() {
    super.initState();
    if (widget.searchController == null) {
      _ownedTextController = TextEditingController(text: widget.value.content);
    } else if (_textController.text != widget.value.content) {
      _textController.text = widget.value.content;
    }
    _textController.addListener(_rebuild);
  }

  @override
  void didUpdateWidget(covariant HistoryFilter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchController != oldWidget.searchController) {
      (oldWidget.searchController ?? _ownedTextController)
          ?.removeListener(_rebuild);
      if (widget.searchController == null) {
        _ownedTextController ??=
            TextEditingController(text: widget.value.content);
      }
      _textController.addListener(_rebuild);
    }
    // 外部重置搜索条件时同步输入框；避免覆盖用户正在输入的内容。
    if (widget.value.content != oldWidget.value.content &&
        widget.value.content != _textController.text) {
      _textController.text = widget.value.content;
    }
  }

  @override
  void dispose() {
    _textController.removeListener(_rebuild);
    _ownedTextController?.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) {
      setState(() {});
    }
  }

  /// 是否存在搜索框以外的筛选条件。
  bool get _hasMoreCondition => widget.value.hasDetailCondition;

  /// 打开更多筛选弹窗（桌面与小屏统一为居中弹窗）。
  void _openFilterDetail(BuildContext context) {
    showHistoryFilterDialog(
      context,
      value: widget.value,
      devices: widget.devices,
      tags: widget.tags,
      sources: widget.sources,
      onApply: widget.onChanged,
    );
  }

  /// 清除搜索词。
  void _clearSearch() {
    _textController.clear();
    widget.onContentChange('', immediate: true);
  }

  @override
  Widget build(BuildContext context) {
    final sp = context.cSpacings;
    return Row(
      spacing: sp.sp3,
      children: [
        Expanded(child: _buildSearch(context)),
        _buildFilterButton(context),
        if (widget.showExport && widget.onExport != null)
          CIconButton(
            size: _iconSize,
            icon: const Icon(MdiIcons.trayArrowUp),
            tooltip: l10n.export2Excel,
            onPressed: widget.onExport,
          ),
        if (widget.showLayoutToggle && widget.onToggleLayout != null)
          CIconButton(
            size: _iconSize,
            icon: Icon(widget.grid ? Icons.filter_list : Icons.grid_view),
            tooltip: widget.grid ? l10n.historySwitchToList : l10n.historySwitchToGrid,
            onPressed: widget.onToggleLayout,
          ),
        if (widget.onToggleOnlyPinned != null)
          CIconButton(
            key: const Key('popup_only_pinned_btn'),
            size: _iconSize,
            selected: widget.onlyPinned,
            icon: Icon(
              widget.onlyPinned ? Icons.push_pin : Icons.push_pin_outlined,
            ),
            tooltip: l10n.onlyPinnedFilterTooltip,
            onPressed: widget.onToggleOnlyPinned,
          ),
        if (widget.cardDensity != null && widget.onCycleCardDensity != null)
          CIconButton(
            key: const Key('popup_density_toggle_btn'),
            size: _iconSize,
            icon: Icon(
              switch (widget.cardDensity!) {
                .compact => Icons.view_headline_rounded,
                .standard => Icons.view_agenda_outlined,
                .detailed => Icons.view_day_outlined,
              },
            ),
            tooltip: '${l10n.popupCardDensityToggleTooltip}: ${widget.cardDensity!.label}',
            onPressed: widget.onCycleCardDensity,
          ),
        if (widget.showSelection)
          CIconButton(
            size: _iconSize,
            icon: const Icon(Icons.checklist),
            tooltip: l10n.multiSelect,
            selected: widget.selectionEnabled,
            onPressed: widget.onToggleSelection,
          ),
      ],
    );
  }

  Widget _buildSearch(BuildContext context) {
    final input = CInput(
      controller: _textController,
      focusNode: widget.searchFocusNode,
      placeholder: l10n.historySearchPlaceholder,
      prefixIcon: const Icon(Icons.search),
      clearable: true,
      clearTooltip: l10n.clear,
      onClear: _clearSearch,
      onChanged: (text) => widget.onContentChange(text, immediate: false),
      onSubmitted: (text) => widget.onContentChange(text, immediate: true),
    );
    final onKeyEvent = widget.onSearchKeyEvent;
    if (onKeyEvent == null) {
      return input;
    }
    return Focus(
      onKeyEvent: onKeyEvent,
      child: input,
    );
  }

  Widget _buildFilterButton(BuildContext context) {
    final colors = context.appColors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CIconButton(
          size: _iconSize,
          icon: const Icon(Icons.filter_alt_outlined),
          tooltip: l10n.moreFilter,
          onPressed: () => _openFilterDetail(context),
        ),
        if (_hasMoreCondition)
          Positioned(
            top: 3,
            right: 3,
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: colors.brandFill,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }
}
