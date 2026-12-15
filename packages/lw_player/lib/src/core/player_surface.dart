import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

/// 视频画面渲染层（隔离 PlatformView 与 TextureView 的适配逻辑，响应式绑定当前 player）
class PlayerSurface extends StatelessWidget {
  const PlayerSurface({super.key, required this.player});

  final PlayerController player;

  @override
  Widget build(BuildContext context) {
    return ValueSelectorBuilder<PlayerValue, int>(
      valueListenable: player,
      selector: (v) => player.playerId,
      builder: (_, playerId, __) {
        if (playerId < 0) return const SizedBox.expand();

        final nativeView = LwPlayerPlatform.instance.buildView(playerId);

        if (player.viewType == VideoViewType.platformView) {
          return nativeView;
        }

        return ValueSelectorBuilder<PlayerValue, (Size, ScalingMode)>(
          valueListenable: player,
          selector: (v) => (v.size, v.scalingMode),
          builder: (_, selected, __) {
            final (videoSize, scalingMode) = selected;
            if (videoSize.width <= 0 || videoSize.height <= 0) {
              return const SizedBox.expand();
            }
            return ClipRect(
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
