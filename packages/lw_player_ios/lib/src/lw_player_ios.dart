import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lw_player_platform_interface/lw_player_platform_interface.dart';

/// `lwplayer` 的 iOS 平台实现类
class LwPlayerIos extends LwPlayerPigeonPlatform {
  LwPlayerIos._();

  static LwPlayerIos? _instance;

  static void registerWith() {
    _instance ??= LwPlayerIos._();
    LwPlayerPlatform.instance = _instance!;
  }

  @override
  Widget buildPlatformView(int playerId) {
    return IgnorePointer(
      child: UiKitView(
        key: ValueKey<int>(playerId),
        viewType: 'com.nb.lw_player/video_view',
        creationParams: <String, dynamic>{'playerId': playerId},
        creationParamsCodec: const StandardMessageCodec(),
      ),
    );
  }
}