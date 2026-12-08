import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

/// 视频画面渲染层（隔离 PlatformView 与 TextureView 的适配逻辑，响应式绑定当前 player）
class PlayerSurface extends StatelessWidget {
  const PlayerSurface({
    super.key,
    required this.player,
    required this.isPlatformView,
    required this.isFullscreen,
  });

  final PlayerController player;
  final bool isPlatformView;
  final bool isFullscreen;

  @override
  Widget build(BuildContext context) {
    return ValueSelectorBuilder<PlayerValue, (int, Size, ScalingMode)>(
      valueListenable: player,
      selector: (v) => (player.playerId, v.size, v.scalingMode),
      builder: (_, selected, __) {
        final (playerId, videoSize, scalingMode) = selected;
        if (playerId < 0) return const SizedBox.expand();

        final nativeView = LwPlayerPlatform.instance.buildView(playerId);

        if (isPlatformView) {
          return KeyedSubtree(
            key: ValueKey('lw_${playerId}_$isFullscreen'),
            child: nativeView,
          );
        }

        if (videoSize.width <= 0 || videoSize.height <= 0) {
          return const SizedBox.expand();
        }

        return ClipRect(
          key: ValueKey('lw_surface_${playerId}_$isFullscreen'),
          child: SizedBox.expand(
            child: FittedBox(
              fit: scalingMode.boxFit,
              child: SizedBox(
                width: videoSize.width,
                height: videoSize.height,
                child: nativeView,
              ),
            ),
          ),
        );
      },
    );
  }
}

extension _ScalingModeToBoxFit on ScalingMode {
  BoxFit get boxFit => switch (this) {
    ScalingMode.aspectFit => BoxFit.contain,
    ScalingMode.aspectFill => BoxFit.cover,
    ScalingMode.fill => BoxFit.fill,
  };
}
