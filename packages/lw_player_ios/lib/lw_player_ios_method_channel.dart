import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'lw_player_ios_platform_interface.dart';

/// An implementation of [LwPlayerIosPlatform] that uses method channels.
class MethodChannelLwPlayerIos extends LwPlayerIosPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('lw_player_ios');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>(
      'getPlatformVersion',
    );
    return version;
  }
}
