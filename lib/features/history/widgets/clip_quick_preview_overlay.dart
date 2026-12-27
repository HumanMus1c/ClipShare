import 'dart:io';

import 'package:clipshare/core/database/extensions/history_extension.dart';
import 'package:clipshare/core/database/tables/history.dart';
import 'package:clipshare/features/history/widgets/display_sized_image.dart';
import 'package:clipshare/l10n/l10n.dart';
import 'package:clipshare/shared/extensions/context_extension.dart';
import 'package:clipshare/shared/utils/clip_semantic_analyzer.dart';
import 'package:clipshare_ui/clipshare_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 弹窗内毛玻璃快速预览浮层（Quick Look 风格）。
class ClipQuickPreviewOverlay extends StatelessWidget {
  final History history;
  final String devName;
  final VoidCallback onClose;
  final VoidCallback onPaste;
  final VoidCallback? onPastePlainText;
  final VoidCallback onTogglePin;

  const ClipQuickPreviewOverlay({
    super.key,
    required this.history,
    required this.devName,
    required this.onClose,
    required this.onPaste,
    this.onPastePlainText,
    required this.onTogglePin,
  });

  String _formatRgb(Color color) {
    final r = (color.r * 255).round();
    final g = (color.g * 255).round();
    final b = (color.b * 255).round();
    return 'rgb($r, $g, $b)';
  }

  String _formatHsl(Color color) {
    final hsl = HSLColor.fromColor(color);
    final h = hsl.hue.round();
    final s = (hsl.saturation * 100).round();
    final l = (hsl.lightness * 100).round();
    return 'hsl($h, $s%, $l%)';
  }

  String _formatHex(Color color) {
    final argb = color.toARGB32();
    final alpha = (argb >> 24) & 0xFF;
    final rgb = argb & 0xFFFFFF;
    if (alpha == 0xFF) {
      return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
    }
    return '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';
  }

  Widget _buildBadge(BuildContext context, String label) {
    final fg = context.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: context.isDarkMode ? 0.24 : 0.14),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildImageErrorPlaceholder(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appColors.ink.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: 32,
            color: context.appColors.muted,
          ),
          const SizedBox(height: 6),
          Text(
            l10n.imageLoadFailed,
            style: TextStyle(
              fontSize: 12,
              color: context.appColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, ClipSemanticInfo? semantic) {
    if (history.isImage) {
      return Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: DisplaySizedImage(
            image: FileImage(File(history.content)),
            fit: BoxFit.contain,
            errorBuilder: (ctx, _, _) => _buildImageErrorPlaceholder(ctx),
          ),
        ),
      );
    }

    if (history.isFile) {
      final fileInfo = ClipSemanticAnalyzer.analyzeFilePath(history.content);
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.insert_drive_file_outlined, size: 26, color: Colors.blue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    fileInfo.primaryLabel ?? history.content,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (fileInfo.badgeLabel != null) _buildBadge(context, fileInfo.badgeLabel!),
              ],
            ),
            const SizedBox(height: 10),
            CSelectableText(
              history.content,
              style: const TextStyle(fontFamily: 'Consolas', fontSize: 12),
            ),
          ],
        ),
      );
    }

    if (semantic != null &&
        semantic.kind == ClipSemanticKind.color &&
        semantic.colorArgb != null) {
      final color = Color(semantic.colorArgb!);
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              key: const Key('quick_preview_color_swatch'),
              width: double.infinity,
              height: 96,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: context.appColors.ink.withValues(alpha: 0.2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            CSelectableText(
              'HEX: ${_formatHex(color)}',
              style: const TextStyle(fontFamily: 'Consolas', fontSize: 13),
            ),
            const SizedBox(height: 4),
            CSelectableText(
              'RGB: ${_formatRgb(color)}',
              style: const TextStyle(fontFamily: 'Consolas', fontSize: 13),
            ),
            const SizedBox(height: 4),
            CSelectableText(
              'HSL: ${_formatHsl(color)}',
              style: const TextStyle(fontFamily: 'Consolas', fontSize: 13),
            ),
          ],
        ),
      );
    }

    final displayText = history.isNotification
        ? (history.notificationContent ?? history.content)
        : (history.extracted ?? history.content);
    final useMono = semantic?.kind == ClipSemanticKind.json ||
        semantic?.kind == ClipSemanticKind.code;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (history.isNotification && history.notificationImage != null) ...[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 140),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    history.notificationImage!,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (ctx, _, _) => _buildImageErrorPlaceholder(ctx),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          CSelectableText(
            displayText,
            style: TextStyle(
              fontFamily: useMono ? 'Consolas' : null,
              fontSize: 13,
              height: 1.38,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radii = context.cRadii;
    final semantic = (history.isText || history.isRichText)
        ? ClipSemanticAnalyzer.analyzeText(history.extracted ?? history.content)
        : (history.isFile ? ClipSemanticAnalyzer.analyzeFilePath(history.content) : null);
    final badgeLabel = history.isImage ? 'IMAGE' : (history.isFile ? null : semantic?.badgeLabel);
    final supportsPlainText = history.isText || history.isRichText || history.isSms;

    return Material(
      key: const Key('history_quick_preview_overlay'),
      color: Colors.black.withValues(alpha: 0.42),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onClose,
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: Container(
              margin: const EdgeInsets.all(14),
              constraints: const BoxConstraints(maxHeight: 460),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: radii.borderLg,
                  border: Border.all(
                    color: colors.line.withValues(alpha: 0.8),
                  ),
                ),
                child: CGlassSurface(
                  borderRadius: radii.borderLg,
                  color: colors.panelFill.withValues(
                    alpha: context.isDarkMode ? 0.90 : 0.94,
                  ),
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        devName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (badgeLabel != null) ...[
                                      const SizedBox(width: 6),
                                      _buildBadge(context, badgeLabel),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${history.timeStr} · ${history.sizeText}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CIconButton(
                            key: const Key('history_quick_preview_close'),
                            size: .sm,
                            tooltip: l10n.hintClose,
                            onPressed: onClose,
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: colors.line.withValues(alpha: 0.7)),
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: _buildBody(context, semantic),
                      ),
                    ),
                    Divider(height: 1, color: colors.line.withValues(alpha: 0.7)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        alignment: WrapAlignment.end,
                        children: [
                          CButton(
                            key: const Key('quick_preview_pin'),
                            size: .sm,
                            tone: .plain,
                            onPressed: onTogglePin,
                            leading: Icon(
                              history.top ? Icons.push_pin : Icons.push_pin_outlined,
                              size: 15,
                            ),
                            label: history.top ? l10n.cancelTopUp : l10n.topUp,
                          ),
                          if (supportsPlainText && onPastePlainText != null)
                            CButton(
                              key: const Key('quick_preview_plain_paste'),
                              size: .sm,
                              tone: .plain,
                              onPressed: onPastePlainText,
                              leading: const Icon(Icons.text_fields_rounded, size: 15),
                              label: l10n.hintPlainPaste,
                            ),
                          CButton(
                            key: const Key('quick_preview_paste'),
                            size: .sm,
                            tone: .brand,
                            onPressed: onPaste,
                            leading: const Icon(Icons.content_paste_rounded, size: 15),
                            label: l10n.hintPaste,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
