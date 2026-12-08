import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'lw_player_ios_method_channel.dart';

abstract class LwPlayerIosPlatform extends PlatformInterface {
  /// Constructs a LwPlayerIosPlatform.
  LwPlayerIosPlatform() : super(token: _token);

  static final Object _token = Object();

  static LwPlayerIosPlatform _instance = MethodChannelLwPlayerIos();

  /// The default instance of [LwPlayerIosPlatform] to use.
  ///
  /// Defaults to [MethodChannelLwPlayerIos].
  static LwPlayerIosPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [LwPlayerIosPlatform] when
  /// they register themselves.
  static set instance(LwPlayerIosPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
