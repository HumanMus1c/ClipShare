import 'dart:io';
import 'dart:math' as math;

import 'package:clipshare/core/constants/platform_constants.dart';
import 'package:clipshare/core/database/extensions/history_extension.dart';
import 'package:clipshare/core/database/tables/history.dart';
import 'package:clipshare/features/history/pages/preview_page.dart';
import 'package:clipshare/features/history/widgets/display_sized_image.dart';
import 'package:clipshare/l10n/l10n.dart';
import 'package:clipshare/routing/app_routes.dart';
import 'package:clipshare/shared/extensions/context_extension.dart';
import 'package:clipshare/shared/extensions/string_extension.dart';
import 'package:clipshare/shared/utils/clip_semantic_analyzer.dart';
import 'package:clipshare/shared/utils/text_match_highlighter.dart';
import 'package:clipshare_ui/clipshare_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// 历史卡片图片预览参数：弹窗中仅查看单张，文件记录始终按单张处理。
({bool onlyView, bool single}) historyImagePreviewParams({
  required bool popup,
  required bool isFile,
}) {
  return (onlyView: popup, single: popup || isFile);
}

/// 历史记录中的卡片显示的内容（支持语义徽章、色值色块与搜索高亮）。
class HistoryCardContent extends StatelessWidget {
  final History history;
  final bool showOriginData;
  final bool filePathSelectable;
  final int maxLines;
  final bool dense;
  final bool showSemanticPreview;
  final String highlightQuery;

  const HistoryCardContent({
    super.key,
    required this.history,
    this.showOriginData = false,
    this.filePathSelectable = false,
    this.maxLines = 2,
    this.dense = false,
    this.showSemanticPreview = true,
    this.highlightQuery = '',
  });

  String _resolveText() {
    if (history.extracted != null && !showOriginData) {
      return history.extracted!;
    }
    if (history.isNotification) {
      return history.notificationContent ?? '';
    }
    return history.content;
  }

  Widget _buildHighlightedText(
    BuildContext context,
    String text, {
    required int maxLines,
    TextStyle? style,
    TextAlign textAlign = TextAlign.left,
  }) {
    final trimmedQuery = highlightQuery.trim();
    if (trimmedQuery.isEmpty) {
      return Text(
        text,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    final segments = TextMatchHighlighter.split(text, trimmedQuery);
    final hasMatch = segments.any((s) => s.highlighted);
    if (!hasMatch) {
      return Text(
        text,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    final highlightBg = context.colorScheme.primary.withValues(
      alpha: context.isDarkMode ? 0.30 : 0.22,
    );
    return Text.rich(
      TextSpan(
        children: [
          for (final seg in segments)
            TextSpan(
              text: seg.text,
              style: seg.highlighted
                  ? baseStyle.copyWith(
                      backgroundColor: highlightBg,
                      fontWeight: FontWeight.w600,
                    )
                  : baseStyle,
            ),
        ],
      ),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildBadge(
    BuildContext context,
    String label, {
    Color? accentColor,
    IconData? icon,
  }) {
    final fg = accentColor ?? context.colorScheme.primary;
    final bg = fg.withValues(alpha: context.isDarkMode ? 0.22 : 0.12);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 4 : 6,
        vertical: dense ? 1 : 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 11 : 12, color: fg),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: dense ? 10 : 11,
                fontWeight: FontWeight.w600,
                color: fg,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _renderColorPreview(BuildContext context, ClipSemanticInfo info) {
    final swatchSize = dense ? 16.0 : 18.0;
    final swatchColor = Color(info.colorArgb!);
    final rawText = info.primaryLabel ?? _resolveText().trim();
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: const Key('semantic_color_swatch'),
            width: swatchSize,
            height: swatchSize,
            decoration: BoxDecoration(
              color: swatchColor,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: context.appColors.ink.withValues(alpha: 0.24),
                width: 1,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: _buildHighlightedText(
              context,
              rawText,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Consolas',
                fontSize: dense ? 12 : 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (info.badgeLabel != null) ...[
            const SizedBox(width: 6),
            _buildBadge(context, info.badgeLabel!),
          ],
        ],
      ),
    );
  }

  double _estimateLineHeight(double textScale, double fontSize, double height) {
    return (fontSize * height * textScale).ceilToDouble() + 1.0;
  }

  double _estimateBadgeHeight(double textScale) {
    final badgeFontSize = dense ? 10.0 : 11.0;
    final badgeVerticalPad = dense ? 4.0 : 6.0;
    return (badgeFontSize * 1.2 * textScale + badgeVerticalPad).ceilToDouble();
  }

  Widget _renderUrlPreview(
    BuildContext context,
    ClipSemanticInfo info,
    String content,
    BoxConstraints constraints,
  ) {
    final fontSize = dense ? 12.0 : 13.0;
    final textStyle = TextStyle(
      fontSize: fontSize,
      height: 1.2,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final lineHeight = _estimateLineHeight(textScale, fontSize, 1.2);
    final badgeHeight = _estimateBadgeHeight(textScale);
    final useInline = dense ||
        (constraints.hasBoundedHeight &&
            constraints.maxHeight < badgeHeight + lineHeight + 4);
    if (useInline) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            if (info.badgeLabel != null) ...[
              Flexible(
                flex: 0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: _buildBadge(
                    context,
                    info.badgeLabel!,
                    icon: Icons.link_rounded,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: _buildHighlightedText(
                context,
                content,
                maxLines: 1,
                style: textStyle,
              ),
            ),
          ],
        ),
      );
    }
    final fallbackLines = math.max(1, maxLines - 1);
    final textLines = constraints.hasBoundedHeight
        ? ((constraints.maxHeight - badgeHeight - 3) / lineHeight)
            .floor()
            .clamp(1, fallbackLines)
        : fallbackLines;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (info.badgeLabel != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: _buildBadge(
              context,
              info.badgeLabel!,
              icon: Icons.link_rounded,
            ),
          ),
        Flexible(
          child: _buildHighlightedText(
            context,
            content,
            maxLines: textLines,
            style: textStyle,
          ),
        ),
      ],
    );
  }

  Widget _renderEmailPreview(
    BuildContext context,
    ClipSemanticInfo info,
    String content,
    BoxConstraints constraints,
  ) {
    final fontSize = dense ? 12.0 : 13.0;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final lineHeight = _estimateLineHeight(textScale, fontSize, 1.25);
    final targetLines = dense ? 1 : maxLines;
    final effectiveLines = constraints.hasBoundedHeight
        ? (constraints.maxHeight / lineHeight).floor().clamp(1, targetLines)
        : targetLines;
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          _buildBadge(
            context,
            info.badgeLabel ?? 'EMAIL',
            icon: Icons.alternate_email_rounded,
            accentColor: Colors.teal,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _buildHighlightedText(
              context,
              content,
              maxLines: effectiveLines,
              style: TextStyle(fontSize: fontSize, height: 1.25),
            ),
          ),
        ],
      ),
    );
  }

  Widget _renderMonoBadgePreview(
    BuildContext context,
    ClipSemanticInfo info,
    String content,
    BoxConstraints constraints, {
    required Color accentColor,
    required IconData icon,
  }) {
    final fontSize = dense ? 11.0 : 12.0;
    final textStyle = TextStyle(
      fontFamily: 'Consolas',
      fontSize: fontSize,
      height: 1.2,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final lineHeight = _estimateLineHeight(textScale, fontSize, 1.2);
    final badgeHeight = _estimateBadgeHeight(textScale);
    final useInline = dense ||
        (constraints.hasBoundedHeight &&
            constraints.maxHeight < badgeHeight + lineHeight + 4);
    if (useInline) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            _buildBadge(
              context,
              info.badgeLabel ?? 'CODE',
              accentColor: accentColor,
              icon: icon,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _buildHighlightedText(
                context,
                content.replaceAll(RegExp(r'\s+'), ' '),
                maxLines: 1,
                style: textStyle,
              ),
            ),
          ],
        ),
      );
    }
    final fallbackLines = math.max(1, maxLines - 1);
    final textLines = constraints.hasBoundedHeight
        ? ((constraints.maxHeight - badgeHeight - 3) / lineHeight)
            .floor()
            .clamp(1, fallbackLines)
        : fallbackLines;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: _buildBadge(
            context,
            info.badgeLabel ?? 'CODE',
            accentColor: accentColor,
            icon: icon,
          ),
        ),
        Flexible(
          child: _buildHighlightedText(
            context,
            content,
            maxLines: textLines,
            style: textStyle,
          ),
        ),
      ],
    );
  }

  Widget _renderFilePathPreview(
    BuildContext context,
    ClipSemanticInfo info,
    String fullPath,
  ) {
    final primary = info.primaryLabel ?? fullPath;
    final secondary = info.secondaryLabel;
    final fontSize = dense ? 12.0 : 13.0;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final lineHeight = _estimateLineHeight(textScale, fontSize, 1.15);
    final fileNameWidget = filePathSelectable
        ? CSelectableText(fullPath)
        : _buildHighlightedText(
            context,
            primary,
            maxLines: 1,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              height: 1.15,
            ),
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        final showSecondary = !dense &&
            !filePathSelectable &&
            secondary != null &&
            (!constraints.hasBoundedHeight ||
                constraints.maxHeight >= lineHeight + 14.0 * textScale);
        return Align(
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Icon(
                Icons.file_present_outlined,
                color: Colors.blue,
                size: dense ? 18 : 20,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(child: fileNameWidget),
                        if (info.badgeLabel != null && !filePathSelectable) ...[
                          const SizedBox(width: 5),
                          _buildBadge(
                            context,
                            info.badgeLabel!,
                            accentColor: Colors.blue,
                          ),
                        ],
                      ],
                    ),
                    if (showSecondary)
                      Text(
                        secondary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.appColors.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _renderText(BuildContext context) {
    final fullText = _resolveText();
    final content = fullText.substringMinLen(0, 200);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (showSemanticPreview && (history.isText || history.isRichText)) {
          final semantic = ClipSemanticAnalyzer.analyzeText(fullText);
          switch (semantic.kind) {
            case ClipSemanticKind.color:
              return _renderColorPreview(context, semantic);
            case ClipSemanticKind.url:
              return _renderUrlPreview(context, semantic, content, constraints);
            case ClipSemanticKind.email:
              return _renderEmailPreview(context, semantic, content, constraints);
            case ClipSemanticKind.json:
              return _renderMonoBadgePreview(
                context,
                semantic,
                content,
                constraints,
                accentColor: Colors.deepOrange,
                icon: Icons.data_object_rounded,
              );
            case ClipSemanticKind.code:
              return _renderMonoBadgePreview(
                context,
                semantic,
                content,
                constraints,
                accentColor: Colors.indigo,
                icon: Icons.code_rounded,
              );
            case ClipSemanticKind.filePath:
              return _renderFilePathPreview(context, semantic, fullText.trim());
            case ClipSemanticKind.plainText:
              break;
          }
        }
        final fontSize = dense ? 12.0 : 13.0;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final lineHeight = _estimateLineHeight(textScale, fontSize, 1.25);
        final targetMaxLines = dense ? 1 : maxLines;
        final effectiveMaxLines = constraints.hasBoundedHeight
            ? (constraints.maxHeight / lineHeight).floor().clamp(1, targetMaxLines)
            : targetMaxLines;
        return _buildHighlightedText(
          context,
          content,
          maxLines: effectiveMaxLines,
          style: TextStyle(
            fontSize: fontSize,
            height: 1.25,
          ),
        );
      },
    );
  }

  Widget _buildImageErrorPlaceholder(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 8,
        vertical: dense ? 2 : 6,
      ),
      decoration: BoxDecoration(
        color: context.appColors.ink.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: dense ? 14 : 18,
            color: context.appColors.muted,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              l10n.imageLoadFailed,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: dense ? 11 : 12,
                color: context.appColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _renderImage(BuildContext context) {
    final content = history.content;
    final Widget image;
    if (history.isNotification) {
      final notificationImage = history.notificationImage;
      if (notificationImage == null) {
        return const SizedBox.shrink();
      }
      image = ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 48, maxHeight: 48),
        child: Image.memory(
          notificationImage,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (ctx, _, _) => _buildImageErrorPlaceholder(ctx),
        ),
      );
    } else {
      image = DisplaySizedImage(image: FileImage(File(content)));
    }
    return MouseRegion(
      cursor: isMobile ? SystemMouseCursors.click : MouseCursor.defer,
      child: InkWell(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: image,
        ),
        onTap: () {
          final preview = historyImagePreviewParams(
            popup: !context.isMainWindow,
            isFile: history.isFile,
          );
          context.pushNamed(
            AppRoutes.imagePreview.name,
            extra: PreviewRouteArgs(
              history: history,
              onlyView: preview.onlyView,
              single: preview.single,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (history.isText || history.isRichText || history.isSms) {
      return _renderText(context);
    }
    if (history.isImage || (history.isFile && history.content.isImageFileName)) {
      return _renderImage(context);
    }
    if (history.isFile) {
      if (filePathSelectable) {
        return Row(
          children: [
            const Icon(
              Icons.file_present_outlined,
              color: Colors.blue,
            ),
            const SizedBox(width: 5),
            Expanded(child: CSelectableText(history.content)),
          ],
        );
      }
      final semantic = ClipSemanticAnalyzer.analyzeFilePath(history.content);
      return _renderFilePathPreview(context, semantic, history.content);
    }
    if (history.isNotification) {
      return Row(
        children: [
          _renderImage(context),
          if (history.notificationImage != null) const SizedBox(width: 8),
          Expanded(child: _renderText(context)),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}
