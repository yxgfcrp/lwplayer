import 'package:flutter_test/flutter_test.dart';
import 'package:lw_player_ios/lw_player_ios.dart';
import 'package:lw_player_ios/lw_player_ios_platform_interface.dart';
import 'package:lw_player_ios/lw_player_ios_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockLwPlayerIosPlatform
    with MockPlatformInterfaceMixin
    implements LwPlayerIosPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final LwPlayerIosPlatform initialPlatform = LwPlayerIosPlatform.instance;

  test('$MethodChannelLwPlayerIos is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelLwPlayerIos>());
  });

  test('getPlatformVersion', () async {
    LwPlayerIos lwPlayerIosPlugin = LwPlayerIos();
    MockLwPlayerIosPlatform fakePlatform = MockLwPlayerIosPlatform();
    LwPlayerIosPlatform.instance = fakePlatform;

    expect(await lwPlayerIosPlugin.getPlatformVersion(), '42');
  });
}
