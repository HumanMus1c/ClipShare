import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 剪贴板采集暂停状态快照，支持定时自动恢复。
class ClipboardCapturePauseState {
  final bool paused;
  final DateTime? resumeAt;

  const ClipboardCapturePauseState({
    this.paused = false,
    this.resumeAt,
  });

  bool get hasAutoResume => paused && resumeAt != null;

  /// 自动恢复时间标签（HH:mm）；手动恢复模式下返回 null。
  String? get resumeTimeLabel {
    final target = resumeAt;
    if (!paused || target == null) {
      return null;
    }
    final h = target.hour.toString().padLeft(2, '0');
    final m = target.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ClipboardCapturePauseState &&
            other.paused == paused &&
            other.resumeAt == resumeAt);
  }

  @override
  int get hashCode => Object.hash(paused, resumeAt);
}

/// 全局剪贴板采集暂停状态控制器（供托盘、弹窗横幅与采集管线共享）。
class ClipboardCapturePausedNotifier
    extends Notifier<ClipboardCapturePauseState> {
  Timer? _autoResumeTimer;

  @override
  ClipboardCapturePauseState build() {
    ref.onDispose(() {
      _autoResumeTimer?.cancel();
      _autoResumeTimer = null;
    });
    return const ClipboardCapturePauseState();
  }

  /// 暂停采集；传入 [duration] 时到达时间自动恢复。
  void pause({Duration? duration}) {
    _autoResumeTimer?.cancel();
    _autoResumeTimer = null;
    if (duration != null && duration > Duration.zero) {
      final resumeAt = DateTime.now().add(duration);
      state = ClipboardCapturePauseState(paused: true, resumeAt: resumeAt);
      _autoResumeTimer = Timer(duration, resume);
      return;
    }
    state = const ClipboardCapturePauseState(paused: true);
  }

  /// 立即恢复采集并取消已排程的自动恢复定时器。
  void resume() {
    _autoResumeTimer?.cancel();
    _autoResumeTimer = null;
    if (!state.paused && state.resumeAt == null) {
      return;
    }
    state = const ClipboardCapturePauseState();
  }

  void setPaused(bool value, {Duration? duration}) {
    if (value) {
      pause(duration: duration);
    } else {
      resume();
    }
  }

  bool toggle({Duration? duration}) {
    if (state.paused) {
      resume();
      return false;
    }
    pause(duration: duration);
    return true;
  }
}

final clipboardCapturePausedProvider = NotifierProvider<
    ClipboardCapturePausedNotifier, ClipboardCapturePauseState>(
  ClipboardCapturePausedNotifier.new,
);
