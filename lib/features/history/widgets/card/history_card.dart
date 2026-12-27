import 'package:clipshare/core/constants/platform_constants.dart';
import 'package:clipshare/core/database/app_database.dart';
import 'package:clipshare/core/extensions/history_data_extension.dart';
import 'package:clipshare/features/history/enums/history_card_menu_action.dart';
import 'package:clipshare/features/history/models/history_script_run_state.dart';
import 'package:clipshare/features/history/providers/history_script_execution_provider.dart';
import 'package:clipshare/features/history/providers/history_script_override_provider.dart';
import 'package:clipshare/features/history/utils/history_script_ui.dart';
import 'package:clipshare/features/history/widgets/history_menu.dart';
import 'package:clipshare/l10n/l10n.dart';
import 'package:clipshare/shared/constants/ui_constants.dart';
import 'package:clipshare/shared/extensions/context_extension.dart';
import 'package:clipshare/shared/extensions/number_extension.dart';
import 'package:clipshare/shared/utils/double_tap_wrapper.dart';
import 'package:clipshare_ui/clipshare_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:material_ui/material_ui.dart';

import 'history_card_content.dart';
import 'history_card_footer.dart';
import 'history_card_header.dart';
import 'history_native_drag_item_wrapper.dart';

class HistoryCard extends ConsumerStatefulWidget {
  final History history;
  final bool selected;
  final bool selectMode;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggleSelected;
  final ValueChanged<HistoryCardMenuAction> onMenuSelected;

  /// 搜索态定位按钮回调。
  final VoidCallback? onLocatePressed;

  /// 定位态卡片返回搜索结果按钮回调。
  final VoidCallback? onReturnPressed;

  /// 卡片右上角定位/返回按钮的锚点 key。
  final GlobalKey? actionAnchorKey;

  /// 本次是否触发目标高亮闪烁。
  final bool highlighted;

  /// 当前卡片菜单的定位/返回模式。
  final HistoryMenuOptions menuOptions;

  /// 桌面弹窗键盘导航高亮状态。
  final bool keyboardFocused;

  /// 桌面弹窗前 9 条速贴序号（1..9）。
  final int? quickIndex;

  /// 搜索关键词高亮查询。
  final String highlightQuery;

  /// 卡片正文最大显示行数。
  final int contentMaxLines;

  /// 是否使用紧凑卡片样式（紧缩内边距与单行语义布局）。
  final bool dense;

  /// 桌面悬浮快捷动作：快速预览。
  final VoidCallback? onQuickPreviewPressed;

  /// 桌面悬浮快捷动作：纯文本粘贴。
  final VoidCallback? onPlainTextPastePressed;

  /// 桌面悬浮快捷动作：置顶/取消置顶。
  final VoidCallback? onPinPressed;

  /// 桌面悬浮快捷动作：删除。
  final VoidCallback? onDeletePressed;

  const HistoryCard({
    super.key,
    required this.history,
    required this.onMenuSelected,
    this.selected = false,
    this.selectMode = false,
    this.onTap,
    this.onDoubleTap,
    this.onLongPress,
    this.onToggleSelected,
    this.onLocatePressed,
    this.onReturnPressed,
    this.actionAnchorKey,
    this.highlighted = false,
    this.menuOptions = const HistoryMenuOptions(),
    this.keyboardFocused = false,
    this.quickIndex,
    this.highlightQuery = '',
    this.contentMaxLines = 2,
    this.dense = false,
    this.onQuickPreviewPressed,
    this.onPlainTextPastePressed,
    this.onPinPressed,
    this.onDeletePressed,
  });

  @override
  ConsumerState<HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends ConsumerState<HistoryCard> with TickerProviderStateMixin {
  /// 选中卡片品牌淡底透明度，与原型 `brand-soft 55%` 对齐。
  static const selectedBackgroundAlpha = 0.55;

  var slided = false;
  late DoubleTapWrapper leftTapWrapper;
  late final DoubleTapWrapper rightTapWrapper;
  late final slidController = SlidableController(this);
  late final AnimationController _highlightController;
  late final Animation<double> _highlightOpacity;
  var _highlightedTriggered = false;
  var showOriginData = false;
  var _hovered = false;

  @override
  void initState() {
    leftTapWrapper = _createLeftTapWrapper();
    rightTapWrapper = DoubleTapWrapper(
      doubleTapInterval: 200.ms,
      onTap: (details) {
        showMenu(details!.globalPosition);
      },
      onDoubleTap: (details) {
        _copyDisplayedContent();
      },
    );
    slidController.animation.addListener(() {
      slided = slidController.animation.value != 0;
    });
    _highlightController = AnimationController(
      vsync: this,
      duration: locateHighlightDuration,
    );
    _highlightOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 22),
      TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 42),
    ]).animate(CurvedAnimation(parent: _highlightController, curve: Curves.easeInOut));
    if (widget.highlighted) {
      _scheduleHighlight();
    }
    super.initState();
  }

  /// 左键点击包装器：仅在提供双击回调时启用双击识别，
  /// 避免没有双击语义的列表把单击延迟一个双击间隔。
  DoubleTapWrapper _createLeftTapWrapper() {
    return DoubleTapWrapper(
      doubleTapInterval: 200.ms,
      onTap: (details) {
        if (slided) {
          slidController.close();
          return;
        }
        widget.onTap?.call();
      },
      onDoubleTap: widget.onDoubleTap == null
          ? null
          : (details) => widget.onDoubleTap?.call(),
    );
  }

  @override
  void didUpdateWidget(covariant HistoryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 双击回调出现或消失时重建包装器，切换单击是否需要等待双击判定。
    if ((oldWidget.onDoubleTap == null) != (widget.onDoubleTap == null)) {
      leftTapWrapper = _createLeftTapWrapper();
    }
    if (widget.selectMode && _hovered) {
      _hovered = false;
    }
    if (oldWidget.highlighted != widget.highlighted) {
      if (widget.highlighted) {
        _highlightedTriggered = false;
        _scheduleHighlight();
      } else {
        _highlightedTriggered = false;
        _highlightController.reset();
      }
    }
  }

  /// 在卡片挂载后触发一次定位高亮闪烁。
  void _scheduleHighlight() {
    if (_highlightedTriggered) {
      return;
    }
    _highlightedTriggered = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _highlightController.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _highlightController.dispose();
    slidController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final override = ref.watch(
      historyScriptOverridesProvider.select((map) => map[widget.history.id]),
    );
    final running = ref.watch(
      historyScriptExecutionProvider.select((map) => map[widget.history.id]),
    );
    final displayHistory = applyHistoryScriptOverride(widget.history, override);
    final card = _buildCard(displayHistory, running, override != null);
    final Widget interactiveCard = (isDesktop && !widget.selectMode)
        ? MouseRegion(
            onEnter: (_) {
              if (!_hovered) {
                setState(() => _hovered = true);
              }
            },
            onExit: (_) {
              if (_hovered) {
                setState(() => _hovered = false);
              }
            },
            child: card,
          )
        : card;
    final Widget child;
    final wrapSlidable = shouldWrapSlidable(
      mobilePlatform: isMobile,
      selectMode: widget.selectMode,
    );
    if (wrapSlidable) {
      child = _buildSlidable(interactiveCard);
    } else {
      child = HistoryNativeDragItemWrapper(
        history: displayHistory,
        child: interactiveCard,
      );
    }
    return GestureDetector(
      // 多选态禁用单卡右键菜单，交互统一为点选
      onSecondaryTapDown: widget.selectMode
          ? null
          : (details) {
              rightTapWrapper.call(details);
            },
      child: ClipRRect(child: child),
    );
  }

  /// 构建卡片主体，按临时脚本结果与执行状态渲染内容。
  Widget _buildCard(
    History history,
    HistoryScriptRunInfo? running,
    bool temporary,
  ) {
    final colors = context.appColors;
    final material = context.cMaterial;
    final isKeyboardFocus = !widget.selectMode && widget.keyboardFocused;
    // 未选中回落玻璃卡默认底色，选中铺品牌淡底；键盘焦点给予柔和主色淡底。
    final targetColor = widget.selected
        ? colors.brandSoft.withValues(alpha: selectedBackgroundAlpha)
        : isKeyboardFocus
            ? context.colorScheme.primary.withValues(
                alpha: context.isDarkMode ? 0.16 : 0.10,
              )
            : colors.resolveCardGlassBg(material.resolveBlur(null));
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HistoryCardHeader(
          history: history,
          showOriginData: showOriginData,
          selectMode: widget.selectMode,
          selected: widget.selected,
          quickIndex: widget.quickIndex,
          keyboardFocused: isKeyboardFocus,
          hovered: isDesktop && !widget.selectMode && _hovered,
          onQuickPreviewPressed: widget.onQuickPreviewPressed,
          onPlainTextPastePressed: widget.onPlainTextPastePressed,
          onPinPressed: widget.onPinPressed,
          onDeletePressed: widget.onDeletePressed,
          onOriginButtonClicked: () {
            setState(() {
              showOriginData = !showOriginData;
            });
          },
          onLocatePressed: widget.onLocatePressed,
          onReturnPressed: widget.onReturnPressed,
          actionAnchorKey: widget.actionAnchorKey,
        ),
        SizedBox(height: widget.dense ? 2 : 4),
        buildContent(context, history),
        SizedBox(height: widget.dense ? 2 : 4),
        HistoryCardFooter(history: history, temporary: temporary),
      ],
    );
    final card = TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: targetColor),
      duration: context.cMotion.micro,
      curve: context.cMotion.ease,
      builder: (context, color, child) {
        //todo glass 应该是可空参数，若空则根据主题来决定
        final cCard = CCard(
          tone: .glass,
          customPadding: widget.dense
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
              : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: color,
          onTap: leftTapWrapper.wrapperTap,
          onLongPress: () {
            widget.onLongPress?.call();
          },
          child: child!,
        );
        if (!isKeyboardFocus) {
          return cCard;
        }
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.all(
              color: context.colorScheme.primary,
              width: 1.5,
            ),
            borderRadius: context.cRadii.borderMd,
          ),
          child: cCard,
        );
      },
      child: content,
    );
    final highlightedCard = AnimatedBuilder(
      animation: _highlightOpacity,
      builder: (context, child) {
        final highlightColor = context.colorScheme.primary.withValues(
          alpha: (context.isDarkMode ? 0.22 : 0.14) * _highlightOpacity.value,
        );
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            color: highlightColor,
            borderRadius: context.cRadii.borderMd,
          ),
          child: child,
        );
      },
      child: card,
    );
    return _wrapRunningOverlay(context, running, highlightedCard);
  }

  /// 移动端常驻的滑动容器：向终点方向滑动触发多选。
  Widget _buildSlidable(Widget child) {
    return Slidable(
      key: ValueKey(widget.history.id),
      controller: slidController,
      startActionPane: ActionPane(
        motion: const SizedBox.shrink(),
        extentRatio: 0.01,
        dismissible: DismissiblePane(
          onDismissed: () {},
          dismissThreshold: 0.1,
          confirmDismiss: () {
            slidController.close();
            widget.onToggleSelected?.call();
            return Future.value(false);
          },
        ),
        children: const [],
      ),
      child: child,
    );
  }

  /// 构建卡片内容区。
  Widget buildContent(BuildContext context, History history) {
    return Expanded(
      child: Container(
        alignment: Alignment.centerLeft,
        child: HistoryCardContent(
          history: history,
          showOriginData: showOriginData,
          maxLines: widget.contentMaxLines,
          dense: widget.dense,
          highlightQuery: widget.highlightQuery,
        ),
      ),
    );
  }

  /// 为正在执行脚本的整张卡片叠加遮罩与进度提示。
  Widget _wrapRunningOverlay(
    BuildContext context,
    HistoryScriptRunInfo? running,
    Widget child,
  ) {
    if (running == null) {
      return child;
    }
    final colors = context.appColors;
    final radii = context.cRadii;
    final sp = context.cSpacings;
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.cardGlassBg.withValues(alpha: 0.45),
                borderRadius: radii.borderMd,
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: Center(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: sp.sp2, vertical: sp.sp1),
              decoration: BoxDecoration(
                color: colors.panelFill,
                borderRadius: radii.borderSm,
                border: Border.all(color: colors.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: sp.iconSm,
                    height: sp.iconSm,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.brand,
                    ),
                  ),
                  SizedBox(width: sp.sp1),
                  Flexible(
                    child: Text(
                      l10n.scriptRunningIndicator(running.scriptName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: colors.ink2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 复制卡片当前展示内容，存在临时脚本结果时复制临时内容。
  void _copyDisplayedContent() {
    final override = ref.read(historyScriptOverridesProvider)[widget.history.id];
    final display = applyHistoryScriptOverride(widget.history, override);
    display.copyContent(context: context, showFeedback: true);
  }

  ///右键菜单
  void showMenu(Offset position) {
    showHistoryMenuForHistory(
      context,
      ref,
      widget.history,
      globalPosition: position,
      onSelected: widget.onMenuSelected,
      options: widget.menuOptions,
    );
  }
}

/// 卡片是否需要用滑动容器包裹。
///
/// 移动端常驻包裹，使卡片不挂原生拖拽、长按可稳定触发多选；
/// 桌面端仅多选态包裹用于滑动补选，非多选态保留原生拖拽。
bool shouldWrapSlidable({
  required bool mobilePlatform,
  required bool selectMode,
}) {
  return mobilePlatform || selectMode;
}
