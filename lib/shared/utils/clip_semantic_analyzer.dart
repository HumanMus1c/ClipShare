import 'dart:convert';

enum ClipSemanticKind {
  plainText,
  color,
  url,
  email,
  json,
  code,
  filePath,
}

class ClipSemanticInfo {
  final ClipSemanticKind kind;
  final int? colorArgb;
  final String? badgeLabel;
  final String? primaryLabel;
  final String? secondaryLabel;

  const ClipSemanticInfo({
    required this.kind,
    this.colorArgb,
    this.badgeLabel,
    this.primaryLabel,
    this.secondaryLabel,
  });

  const ClipSemanticInfo.plainText() : this(kind: ClipSemanticKind.plainText);
}

/// Pure-Dart semantic classifier for clipboard text and file paths.
/// Keeps analysis bounded so large clipboard payloads never stall scrolling.
class ClipSemanticAnalyzer {
  static const int _maxJsonLength = 8192;
  static const int _maxCodeScanLength = 1024;
  static const int _maxExtensionLength = 6;

  static final RegExp _hexColorRegex = RegExp(
    r'^#([0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$',
  );
  static final RegExp _rgbColorRegex = RegExp(
    r'^rgba?\(\s*([+-]?\d+)\s*,\s*([+-]?\d+)\s*,\s*([+-]?\d+)(?:\s*,\s*([+-]?(?:\d+\.?\d*|\.\d+)))?\s*\)$',
    caseSensitive: false,
  );
  static final RegExp _hslColorRegex = RegExp(
    r'^hsla?\(\s*([+-]?(?:\d+\.?\d*|\.\d+))\s*,\s*([+-]?(?:\d+\.?\d*|\.\d+))%\s*,\s*([+-]?(?:\d+\.?\d*|\.\d+))%(?:\s*,\s*([+-]?(?:\d+\.?\d*|\.\d+)))?\s*\)$',
    caseSensitive: false,
  );
  static final RegExp _emailRegex = RegExp(
    r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$',
  );
  static final RegExp _windowsPathRegex = RegExp(
    r'^[a-zA-Z]:[\\/][^<>:"|?*\r\n]+$',
  );
  static final RegExp _uncPathRegex = RegExp(
    r'^\\\\[^\\/\s]+[\\/][^\\/\s]+(?:[\\/][^<>:"|?*\r\n]*)?$',
  );
  static final RegExp _unixPathRegex = RegExp(
    r'^/(?:Users|home|etc|var|tmp)/[^\r\n]+$',
  );
  static final RegExp _codeKeywordRegex = RegExp(
    r'\b(?:import|export|class|interface|struct|enum|function|const|let|var|final|async|await|def|func|fn|package|namespace|SELECT|INSERT|UPDATE|DELETE|CREATE|FROM|WHERE)\b',
  );
  static final RegExp _shellCommandRegex = RegExp(
    r'^(?:curl|git|npm|pnpm|yarn|docker|kubectl|flutter|dart|cargo|go|python3?|pip3?|ssh|scp)\s+\S',
    caseSensitive: false,
  );

  static ClipSemanticInfo analyzeText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const ClipSemanticInfo.plainText();
    }

    final isSingleLine = !trimmed.contains('\n') && !trimmed.contains('\r');

    if (isSingleLine) {
      final colorArgb = _tryParseColorArgb(trimmed);
      if (colorArgb != null) {
        return ClipSemanticInfo(
          kind: ClipSemanticKind.color,
          colorArgb: colorArgb,
          badgeLabel: trimmed.toUpperCase().startsWith('#') ? 'HEX' : 'COLOR',
          primaryLabel: trimmed,
        );
      }

      if (_isHttpUrl(trimmed)) {
        final uri = Uri.tryParse(trimmed);
        if (uri != null && uri.host.isNotEmpty) {
          return ClipSemanticInfo(
            kind: ClipSemanticKind.url,
            badgeLabel: uri.host,
            primaryLabel: trimmed,
          );
        }
      }

      if (_emailRegex.hasMatch(trimmed)) {
        return ClipSemanticInfo(
          kind: ClipSemanticKind.email,
          badgeLabel: 'EMAIL',
          primaryLabel: trimmed,
        );
      }

      if (_looksLikeAbsolutePath(trimmed)) {
        return analyzeFilePath(trimmed);
      }
    }

    if (_isValidJson(trimmed)) {
      return ClipSemanticInfo(
        kind: ClipSemanticKind.json,
        badgeLabel: 'JSON',
        primaryLabel: trimmed,
      );
    }

    if (_looksLikeCode(trimmed)) {
      return ClipSemanticInfo(
        kind: ClipSemanticKind.code,
        badgeLabel: 'CODE',
        primaryLabel: trimmed,
      );
    }

    return const ClipSemanticInfo.plainText();
  }

  static ClipSemanticInfo analyzeFilePath(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      return const ClipSemanticInfo.plainText();
    }
    var normalized = trimmed;
    while (normalized.length > 1 &&
        (normalized.endsWith('\\') || normalized.endsWith('/'))) {
      if (RegExp(r'^[a-zA-Z]:[\\/]$').hasMatch(normalized)) {
        break;
      }
      normalized = normalized.substring(0, normalized.length - 1);
    }
    final lastBackslash = normalized.lastIndexOf('\\');
    final lastSlash = normalized.lastIndexOf('/');
    final splitIndex = lastBackslash > lastSlash ? lastBackslash : lastSlash;

    final String fileName;
    final String parentFolder;
    if (splitIndex >= 0 && splitIndex < normalized.length - 1) {
      fileName = normalized.substring(splitIndex + 1);
      parentFolder = normalized.substring(0, splitIndex);
    } else {
      fileName = normalized;
      parentFolder = '';
    }

    String? extBadge;
    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex > 0 && dotIndex < fileName.length - 1) {
      final ext = fileName.substring(dotIndex + 1);
      if (ext.length <= _maxExtensionLength &&
          RegExp(r'^[a-zA-Z0-9]+$').hasMatch(ext)) {
        extBadge = ext.toUpperCase();
      }
    }

    return ClipSemanticInfo(
      kind: ClipSemanticKind.filePath,
      badgeLabel: extBadge ?? 'FILE',
      primaryLabel: fileName,
      secondaryLabel: parentFolder.isEmpty ? null : parentFolder,
    );
  }

  static int? _tryParseColorArgb(String value) {
    final hexMatch = _hexColorRegex.firstMatch(value);
    if (hexMatch != null) {
      final digits = hexMatch.group(1)!;
      if (digits.length == 3) {
        final r = digits[0] * 2;
        final g = digits[1] * 2;
        final b = digits[2] * 2;
        return int.parse('FF$r$g$b', radix: 16);
      }
      if (digits.length == 4) {
        final r = digits[0] * 2;
        final g = digits[1] * 2;
        final b = digits[2] * 2;
        final a = digits[3] * 2;
        return int.parse('$a$r$g$b', radix: 16);
      }
      if (digits.length == 6) {
        return int.parse('FF$digits', radix: 16);
      }
      return int.parse(digits, radix: 16);
    }

    final rgbMatch = _rgbColorRegex.firstMatch(value);
    if (rgbMatch != null) {
      final hasAlpha = rgbMatch.group(4) != null;
      final isRgba = value.toLowerCase().startsWith('rgba(');
      if (isRgba != hasAlpha) {
        return null;
      }
      final r = int.tryParse(rgbMatch.group(1)!);
      final g = int.tryParse(rgbMatch.group(2)!);
      final b = int.tryParse(rgbMatch.group(3)!);
      if (r == null || g == null || b == null) {
        return null;
      }
      if (r < 0 || r > 255 || g < 0 || g > 255 || b < 0 || b > 255) {
        return null;
      }
      var a = 255;
      if (hasAlpha) {
        final alpha = double.tryParse(rgbMatch.group(4)!);
        if (alpha == null || alpha < 0 || alpha > 1) {
          return null;
        }
        a = (alpha * 255).round();
      }
      return (a << 24) | (r << 16) | (g << 8) | b;
    }

    final hslMatch = _hslColorRegex.firstMatch(value);
    if (hslMatch != null) {
      final hasAlpha = hslMatch.group(4) != null;
      final isHsla = value.toLowerCase().startsWith('hsla(');
      if (isHsla != hasAlpha) {
        return null;
      }
      final h = double.tryParse(hslMatch.group(1)!);
      final s = double.tryParse(hslMatch.group(2)!);
      final l = double.tryParse(hslMatch.group(3)!);
      if (h == null || s == null || l == null) {
        return null;
      }
      if (h < 0 || h > 360 || s < 0 || s > 100 || l < 0 || l > 100) {
        return null;
      }
      var a = 255;
      if (hasAlpha) {
        final alpha = double.tryParse(hslMatch.group(4)!);
        if (alpha == null || alpha < 0 || alpha > 1) {
          return null;
        }
        a = (alpha * 255).round();
      }
      return _hslToArgb(h, s / 100.0, l / 100.0, a);
    }

    return null;
  }

  static int _hslToArgb(double h, double s, double l, int alpha) {
    final c = (1 - (2 * l - 1).abs()) * s;
    final hPrime = (h % 360) / 60.0;
    final x = c * (1 - ((hPrime % 2) - 1).abs());
    double r1 = 0, g1 = 0, b1 = 0;
    if (hPrime < 1) {
      r1 = c;
      g1 = x;
    } else if (hPrime < 2) {
      r1 = x;
      g1 = c;
    } else if (hPrime < 3) {
      g1 = c;
      b1 = x;
    } else if (hPrime < 4) {
      g1 = x;
      b1 = c;
    } else if (hPrime < 5) {
      r1 = x;
      b1 = c;
    } else {
      r1 = c;
      b1 = x;
    }
    final m = l - c / 2;
    final r = ((r1 + m) * 255).round().clamp(0, 255);
    final g = ((g1 + m) * 255).round().clamp(0, 255);
    final b = ((b1 + m) * 255).round().clamp(0, 255);
    return (alpha << 24) | (r << 16) | (g << 8) | b;
  }

  static bool _isHttpUrl(String value) {
    if (value.contains(' ') || value.contains('\t')) {
      return false;
    }
    final lower = value.toLowerCase();
    return lower.startsWith('http://') || lower.startsWith('https://');
  }

  static bool _looksLikeAbsolutePath(String value) {
    return _windowsPathRegex.hasMatch(value) ||
        _uncPathRegex.hasMatch(value) ||
        _unixPathRegex.hasMatch(value);
  }

  static bool _isValidJson(String value) {
    if (value.length > _maxJsonLength) {
      return false;
    }
    final isObject = value.startsWith('{') && value.endsWith('}');
    final isArray = value.startsWith('[') && value.endsWith(']');
    if (!isObject && !isArray) {
      return false;
    }
    try {
      final decoded = jsonDecode(value);
      return decoded is Map || decoded is List;
    } catch (_) {
      return false;
    }
  }

  static bool _looksLikeCode(String value) {
    final sample = value.length > _maxCodeScanLength
        ? value.substring(0, _maxCodeScanLength)
        : value;
    if (sample.startsWith('#!')) {
      return true;
    }
    if (_shellCommandRegex.hasMatch(sample)) {
      return true;
    }
    var score = 0;
    if (_codeKeywordRegex.hasMatch(sample)) {
      score += 2;
    }
    if (sample.contains('=>') || sample.contains('->') || sample.contains('::')) {
      score += 1;
    }
    if (sample.contains('===') || sample.contains('!==') || sample.contains('!=')) {
      score += 1;
    }
    if ((sample.contains('{') && sample.contains('}')) && sample.contains(';')) {
      score += 2;
    } else if (sample.contains(';') && sample.contains('\n')) {
      score += 1;
    }
    if (sample.contains('()') || sample.contains('(') && sample.contains(') {')) {
      score += 1;
    }
    if (sample.contains('//') || sample.contains('/*')) {
      score += 1;
    }
    return score >= 3;
  }
}
