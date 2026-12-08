
import 'lw_player_ios_platform_interface.dart';

class LwPlayerIos {
  Future<String?> getPlatformVersion() {
    return LwPlayerIosPlatform.instance.getPlatformVersion();
  }
}
