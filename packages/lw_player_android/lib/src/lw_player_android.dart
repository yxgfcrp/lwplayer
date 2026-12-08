import 'package:flutter/widgets.dart';
import 'package:lw_player_android/src/lw_player_platform_view.dart';

import 'package:lw_player_platform_interface/lw_player_platform_interface.dart';

/// `lw_player` 的 Android 平台实现类
class LwPlayerAndroid extends LwPlayerPigeonPlatform {
  LwPlayerAndroid._();

  static LwPlayerAndroid? _instance;

  static void registerWith() {
    _instance ??= LwPlayerAndroid._();
    LwPlayerPlatform.instance = _instance!;
  }

  @override
  Widget buildPlatformView(int playerId) {
    return LwPlayerPlatformView(
      key: ValueKey<int>(playerId),
      playerId: playerId,
    );
  }
}
