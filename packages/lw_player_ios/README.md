# lw_player_ios

基于 [fsplayer](https://github.com/debugly/fsplayer) 构建的 Flutter iOS 视频播放器插件实现。

支持原生 `PlatformView` 嵌入和 `Texture` 纹理渲染两种模式，提供播放控制、轨道切换、截图、背景模糊、色彩调整、PCM 音频提取等丰富功能。

> **注意**：本包是 `lw_player` 的 iOS 端实现，通常不建议单独引入。请直接依赖主包 `lw_player`。

## 环境要求

- iOS 13.0 及以上
- Flutter 3.24.0 及以上

## 安装配置

### 1. 添加依赖
在你的 `pubspec.yaml` 中引入主包（或直接引入此包）：

```yaml
dependencies:
  lw_player_ios: ^1.0.0