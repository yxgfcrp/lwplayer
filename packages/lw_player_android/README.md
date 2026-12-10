# fsplayer_android

lwplayer 联合插件的 Android 端原生实现包（基于 [`fsplayer`](https://github.com/debugly/fsplayer) 内核）。

## 核心特性

* **双模式画面渲染**：
    * **外接纹理模式 (`textureView`)**
    * **原生平台视图模式 (`platformView`)**
* **完整硬件解码支持**：支持 `MediaCodec` 硬解、`HEVC (H.265)` 硬解、视频自动旋转（`mediacodec-auto-rotate`）以及动态分辨率切换。
* **丰富播放能力**：支持多音视频及字幕轨道查询与切换、外挂字幕加载（ASS/SRT 等）与样式自定义、音画与字幕延迟微调、画面缩放/旋转/色彩调节、左右声道独立控制以及异步截图。

## 使用说明

本包为 `lwplayer` 的 Android 平台默认实现包。普通业务开发者无需在 `pubspec.yaml` 中单独引入本包，只需直接引入Flutter版主包 [`lwplayer`](https://github.com/yxgfcrp/lwplayer/tree/main/packages/lw_player) 即可自动生效。

## 环境要求

* **Android `minSdkVersion`**：`24`（Android 7.0）及以上。
* **Flutter**：`>= 3.24.0`
* **Dart**：`>= 3.5.0 < 4.0.0`
