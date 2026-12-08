import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lw_player/lw_player.dart';

/// 全屏进出时的系统栏与屏幕方向切换
class SystemUiDelegate {
  SystemUiDelegate(this._configProvider);

  final FullscreenConfig Function() _configProvider;

  FullscreenConfig get _config => _configProvider();

  bool _restored = true;

  /// 进入全屏前调用：immersiveSticky + 目标方向
  Future<void> enter(Size videoSize) async {
    _restored = false;

    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    final orientations = _resolveOrientations(videoSize);
    if (orientations.isNotEmpty) {
      await SystemChrome.setPreferredOrientations(orientations);
    }
  }

  /// 恢复系统 UI 与方向
  Future<void> restore() async {
    if (_restored) return;
    _restored = true;

    final config = _config;
    if (setEquals(
      config.exitSystemOverlays.toSet(),
      SystemUiOverlay.values.toSet(),
    )) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } else {
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: config.exitSystemOverlays,
      );
    }
    await SystemChrome.setPreferredOrientations(config.exitOrientations);
  }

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
