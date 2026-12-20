import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lw_player/lw_player.dart';

/// 全屏进出时的系统栏与屏幕方向切换。
///
/// 所有系统调用通过内部串行队列执行，避免 enter/restore 交叠导致状态错乱；
/// 平台通道异常被吞掉，不阻断上层状态机。
class SystemUiDelegate {
  SystemUiDelegate(this._configProvider);

  final FullscreenConfig Function() _configProvider;

  FullscreenConfig get _config => _configProvider();

  /// 串行化所有系统调用
  Future<void> _queue = Future<void>.value();

  /// 是否已执行过 enter 且尚未 restore
  bool _entered = false;

  /// 是否需要 restore（防止从未 enter 就 restore 造成多余系统调用）
  bool _needsRestore = false;

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    // 吞掉队列链上的错误，避免后续任务被中断
    _queue = _queue.catchError((_) {});
    return completer.future;
  }

  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('[lw_player] SystemUiDelegate 调用失败: $e');
    }
  }

  /// 进入全屏前调用：immersiveSticky + 目标方向
  Future<void> enter(Size videoSize) {
    return _enqueue(() async {
      _entered = true;
      _needsRestore = true;

      await _safe(
        () => SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );

      final orientations = _resolveOrientations(videoSize);
      if (orientations.isNotEmpty) {
        await _safe(
          () => SystemChrome.setPreferredOrientations(orientations),
        );
      }
    });
  }

  /// 恢复系统 UI 与方向
  Future<void> restore() {
    return _enqueue(() async {
      if (!_needsRestore) return;
      _needsRestore = false;
      _entered = false;

      final config = _config;

      final explicitMode = config.exitSystemUiMode;
      if (explicitMode != null) {
        if (explicitMode == SystemUiMode.manual) {
          await _safe(
            () => SystemChrome.setEnabledSystemUIMode(
              SystemUiMode.manual,
              overlays: config.exitSystemOverlays,
            ),
          );
        } else {
          await _safe(
            () => SystemChrome.setEnabledSystemUIMode(explicitMode),
          );
        }
      } else if (setEquals(
        config.exitSystemOverlays.toSet(),
        SystemUiOverlay.values.toSet(),
      )) {
        await _safe(
          () => SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge),
        );
      } else {
        await _safe(
          () => SystemChrome.setEnabledSystemUIMode(
            SystemUiMode.manual,
            overlays: config.exitSystemOverlays,
          ),
        );
      }

      await _safe(
        () => SystemChrome.setPreferredOrientations(config.exitOrientations),
      );
    });
  }

  bool get hasEntered => _entered;

  List<DeviceOrientation> _resolveOrientations(Size videoSize) {
    final config = _config;
    final hasValidSize = videoSize.width > 0 && videoSize.height > 0;
    if (config.autoDetectOrientation && hasValidSize) {
      return videoSize.width > videoSize.height
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : const [DeviceOrientation.portraitUp];
    }
    return config.fullscreenOrientations;
  }
}
