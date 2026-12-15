# lw_player(老王播放器)

基于开源跨平台音视频内核 [debugly/fsplayer](https://github.com/debugly/fsplayer) 封装的 Flutter 视频播放插件。底层释放 FFmpeg 8 内核在硬件加速、4K/HDR、ASS 特效字幕及多协议上的能力，内置响应式状态管理、全屏无缝旋转调度及多剧集连播控制体系。

> 考虑到不同业务的播放器视觉与交互差异极大，`lw_player` 刻意**不内置任何预设控制栏 UI**（避免样式侵入与二次魔改成本），仅聚焦于播控核心、生命周期、多集连播与全屏调度等底层逻辑；所有界面均通过 `controlsBuilder` 外置交由开发者完全自定义（`example` 示例工程中已提供一套完整的自定义控制栏 UI 供直接参考或复用）。

## 平台支持

|       Android        | iOS | macOS |
|:--------------------:| :---: | :---: |
| ✅ 已支持（API 24+） | ✅ 已支持（iOS 13+） | 🚧 适配中 |

## 核心特性

* **强劲解码内核**：基于 `debugly/fsplayer`（FFmpeg 8），全面支持 4K、HDR、AV1、AVS3 编码及带透明通道（Alpha）的视频播放。
* **多端硬件加速**：Android 支持 Vulkan / OpenGL ES 3（原生适配 16 KB 内存页）；Apple 平台采用 Metal 零拷贝渲染，兼顾高画质与低功耗。
* **双模式渲染引擎**：支持 `VideoViewType.textureView`（外接纹理）与 `VideoViewType.platformView`（原生视图）灵活切换。
* **灵活的数据加载模型**：单集与多剧集均支持构造即自动初始化（`autoInitialize`），也支持先创建控制器、待网络请求返回播放地址后再调用 `open()` 延迟绑定。
* **全屏无缝旋转与切集**：内置 `FullscreenConfig` 与 `FullscreenScope`，支持根据视频宽高比自动切换横竖屏，全屏模式下切换剧集不退出全屏路由。
* **多剧集连播调度**：内置独立的 `PlaylistController`，支持静态列表、免费/VIP 混合按集异步取链及动态列表更新，自动继承上一集的倍速、音量与画面比例。
* **全能字幕与音轨**：支持内嵌及外挂字幕（ASS/SRT/WebVTT/PGS）、动态样式调节、多音轨/字幕轨切换，以及音画与字幕的毫秒级延迟微调。
* **多协议与流媒体**：无缝支持 HTTP(S)、HLS、RTSP、RTMP、本地文件、`ContentUri`、SMB 局域网及蓝光 ISO/BDMV。
* **画面控制与音频流**：提供缩放模式、三轴空间旋转、色彩滤镜调节、逐帧步进、多类型截图、无损快录，以及按需订阅的实时原始 PCM 音频采样流。

## 渲染视图模式说明（Texture vs PlatformView）

插件默认使用 `VideoViewType.textureView`。您可以根据实际场景在创建播放器时选择不同的渲染模式，两者的平台差异与适用场景如下表所示：

| 渲染模式 | 底层机制 | 适用场景与平台差异 |
| :--- | :--- | :--- |
| **`textureView`** | Flutter 外接纹理渲染（Android 为 `SurfaceProducer`，iOS 为 `FlutterTexture`） | 性能极佳，无原生 View 层级合成开销。建议在 Feed 流滑动、列表复用、多控件叠加等场景优先使用。<br><br>• **画面缩放适配**：Android 与 iOS 端的画面比例适配（适应/裁剪铺满/拉伸填充）均**由 Dart 层（`FittedBox`）统一接管实现**。原因在于外接纹理若按视频原始宽高初始化，底层无法直接体现裁剪铺满效果；而若随外部 `LwPlayer` 容器宽高变化动态调用 `SurfaceProducer.setSize()`，每次尺寸更新都必须重新执行 `player.setSurface()` 换绑纹理，在多次进出全屏后极易引发原生缓冲队列卡顿、画面错乱甚至崩溃。目前暂未找到兼顾原生直出裁剪与全屏零重建开销的更优方案，故统一交由 Dart 层安全处理（**如果您有更好的底层实现思路，非常欢迎提交 PR 共建！**）。<br><br>• **Android 端**：完整支持字幕渲染、色彩调节与画面旋转。<br><br>• **iOS 端限制**：此模式下仅输出解码后的原始视频帧（`CVPixelBuffer`），Flutter 引擎直接将其作为纹理渲染。**不支持**由 FSPlayer 原生渲染管线处理的内嵌/外挂字幕、色彩调节、画面三轴旋转及带特效的截图（仅支持原始帧截图）。 |
| **`platformView`** | 原生视图嵌入（Android 为原生 `SurfaceView`，iOS 为原生 `UIView`） | 性能与画质最优。Android 端利用 `SurfaceView` 的独立绘图表面，支持原生 HDR 直出与硬解低功耗；iOS 端直接接管原生渲染管线。<br><br>• **Android 端**：具备**最佳的播放性能和最低功耗**。但请注意，由于 `SurfaceView` 的底层机制，它不支持 Flutter 层的圆角裁剪（`ClipRRect`）、透明度动画和图层叠加，画面可能会“穿透”显示在最上层。<br><br>• **iOS 端全功能解锁（必选）**：在 iOS 平台上使用字幕、色彩滤镜、画面旋转或特效截图时，**必须使用此模式**。支持完整的视图层级动画与圆角裁剪。 |

## 安装

```yaml
dependencies:
  lw_player: ^1.0.1
```

## 📦 包体积说明与按需裁剪

为保证开箱即用的全格式播放体验，插件默认集成了包含完整 FFmpeg 编解码器的原生依赖，因此会增加一定的安装包体积。

如果您的业务场景仅需支持特定音视频格式，或对 App 安装包体积有严格限制，可前往 **[debugly/fsplayer](https://github.com/debugly/fsplayer)** 参考官方编译文档，按需裁剪编解码器并编译生成精简版原生产物，随后通过本地引入替换默认依赖：

* **Android 端**：将自定义编译的 `.aar` 放入宿主项目或插件的 `android/libs/` 目录，并在 `build.gradle` 中替换为本地 AAR 依赖。
* **iOS 端**：将自定义编译的 `FSPlayer.xcframework` 放入 `ios/Frameworks/` 目录，在 `.podspec` 中切换为本地 Framework 引用。

---

## 快速上手

### 1. 基础单视频播放

支持**已知地址直接初始化**（默认 `autoInitialize: true` 自动开播），也支持**先创建控制器、待接口返回播放地址后再 `open()`**：

```dart
import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

class VideoDemoPage extends StatefulWidget {
  const VideoDemoPage({super.key});

  @override
  State<VideoDemoPage> createState() => _VideoDemoPageState();
}

class _VideoDemoPageState extends State<VideoDemoPage> {
  // 方式 A：已知直链，构造即自动初始化与播放
  late final _controller = PlayerController(
    dataSource: PlayerDataSource.network(
      'https://example.com',
      title: '演示视频',
    ),
    autoPlay: true,
  );

  // 方式 B：需要先请求网络接口获取播放地址时，可先创建空控制器：
  // final _controller = PlayerController();
  // 拿到地址后再调用：await _controller.open(PlayerDataSource.network(url));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('基础播放')),
      body: LwPlayer(
        _controller,
        controlsBuilder: (context, controller, videoView, scope) {
          if (scope.isFullscreen) {
            return FullscreenControls();
          }
          return InlineControls();
        },
      ),
    );
  }
}
```

### 2. 多剧集列表与自动连播

使用 `PlaylistController` 与 `LwPlayers` 管理多集播放，支持**全量静态列表**、**免费/VIP 混合按集异步取链**，以及**先空构造、拿到接口列表后再调用 `open()`**：

```dart
// 1. 静态直链与异步鉴权混合列表（构造即自动开播首集）
final _playlistController = PlaylistController(
  episodes: [
    EpisodeSource.network('https://example.com', title: '第1集：免费试看'),
    EpisodeSource.network('https://example.com', title: '第2集：免费试看'),
    // 只有切到第 3 集时才会触发异步请求获取真实播放地址
    EpisodeSource.async(
      () async => PlayerDataSource.network(await api.getVipUrl(3)),
      title: '第3集：VIP 专享',
    ),
  ],
  initialIndex: 0,
  autoPlay: true,
  autoPlayNext: true, // 单集播完自动连播下一集
  loopMode: PlaylistLoopMode.all,
);

// 2. 若连剧集列表也需要先请求网络接口，可先无参空构造，拿到列表后调 open()：
// final _playlistController = PlaylistController();
// await _playlistController.open(episodes, initialIndex: 0);

// 绑定播放列表渲染视图（记得在 dispose 时调用 _playlistController.dispose()）
LwPlayers(
  playlistController: _playlistController,
  controlsBuilder: (context, controller, videoView, scope) {
    if (scope.isFullscreen) {
      return FullscreenControls();
    }
    return InlineControls();
  },
);
```

### 3. 全屏路由与方向自定义（`FullscreenConfig`）

```dart
LwPlayer(
  _controller,
  pauseOnBackground: true,
  fullscreenConfig: FullscreenConfig(
    autoDetectOrientation: true, // 根据视频宽高比自动选择横屏或竖屏全屏
    onFullscreenChanged: (isFullscreen) {
      debugPrint('全屏状态变更: \$isFullscreen');
    },
    // 全屏期间原小屏区域的自定义占位
    inlineSlotBuilder: (context) => const Center(
      child: Text('正在全屏播放中...', style: TextStyle(color: Colors.white54)),
    ),
  ),
  controlsBuilder: (context, controller, videoView, scope) {
    return Stack(fit: StackFit.expand, children: [videoView]);
  },
)
```

---

## 常用内核 API 速查

```dart
// 播放控制
await _controller.seekTo(const Duration(seconds: 30)); // 跳转（精准 seek 可传 accurate: true）
await _controller.setPlaybackSpeed(1.5);               // 倍速
await _controller.setVolume(0.8);                      // 音量 (0.0~1.0)
await _controller.setLooping(true);                    // 循环播放
await _controller.stepToNextFrame();                   // 单帧步进

// 字幕与多轨道
await _controller.loadThenActiveSubtitle('/path/to/sub.ass'); // 加载并激活外挂字幕
final tracks = await _controller.getTrackInfo();              // 获取音/视频/字幕轨道
await _controller.selectTrack(streamIndex);                   // 切换轨道
await _controller.setSubtitleExtraDelay(0.5);                 // 字幕延迟微调(秒)
await _controller.setAudioExtraDelay(-0.2);                   // 音频延迟微调(秒)

// 画面调节、截图、快录与 PCM 音频流
await _controller.setScalingMode(ScalingMode.aspectFit);      // 缩放模式
await _controller.setRotateDegrees(0, 0, 90);                 // 三轴旋转
await _controller.setColorPreference(brightness: 1.1);        // 亮度/饱和度/对比度
final Uint8List? img = await _controller.snapshot();          // 实时截图
await _controller.startFastRecord('/path/to/record.mp4');     // 开始无损快录
await _controller.stopFastRecord();                           // 停止快录

// 按需订阅实时 PCM 音频流（首个监听者加入时自动开启底层采样）
final sub = _controller.onAudioPcm.listen((pcm) {
  // pcm.bytes / pcm.sampleRate / pcm.channels
});
```

## `PlayerValue` 核心状态属性一览

通过 `_controller.value` 或 `ValueListenableBuilder` 可随时读取以下播放器状态：

| 属性 | 类型 | 说明 |
| :--- | :--- | :--- |
| `isInitialized` | `bool` | 播放器内核是否已初始化就绪 |
| `isPlaying` | `bool` | 是否正在播放 |
| `isBuffering` | `bool` | 是否处于缓冲中 |
| `isCompleted` | `bool` | 是否已播放结束 |
| `duration` / `position` | `Duration` | 视频总时长 / 当前播放进度 |
| `size` / `aspectRatio` | `Size` / `double` | 视频原始像素尺寸 / 宽高比 |
| `firstFrameRendered` | `bool` | 首帧画面是否已渲染 |
| `seekCompleted` | `bool` | Seek 操作是否完成 |
| `afterSeekFirstFrame` | `bool` | Seek 后的首帧画面是否已渲染 |
| `hasError` / `errorWhat` / `errorExtra` | `bool` / `int?` | 是否发生错误及底层错误码 |

## 致谢

* 底层内核基于 **[debugly/fsplayer](https://github.com/debugly/fsplayer)**，感谢原作者的开源贡献。
