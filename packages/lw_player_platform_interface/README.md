# lw_player_platform_interface

`lw_player` 联合插件的通用平台接口包。

## 简介

该包定义了 `lw_player` 插件的统一 API 契约，并提供了基于 `MethodChannel` 的默认实现。通过将接口与具体实现分离。


## 如何使用接口

各平台需要继承 `LwPlayerPlatform` 并实现其抽象方法。

### 添加依赖

在平台实现包的 `pubspec.yaml` 中添加依赖：

```yaml
dependencies:
  flutter:
    sdk: flutter
  lw_player_platform_interface: ^1.0.0