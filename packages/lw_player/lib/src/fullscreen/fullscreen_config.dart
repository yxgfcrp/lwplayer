import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lw_player/lw_player.dart';

/// 全屏模式配置项
@immutable
class FullscreenConfig {
  const FullscreenConfig({
    this.autoDetectOrientation = true,
    this.fullscreenOrientations = const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ],
    this.exitOrientations = const [DeviceOrientation.portraitUp],
    this.exitSystemOverlays = SystemUiOverlay.values,
    this.transitionDuration = Duration.zero,
    this.opaque = true,
    this.onFullscreenChanged,
    this.routePageBuilder,
    this.transitionsBuilder,
    this.inlineSlotBuilder,
  });

  /// 根据视频实际宽高比自动判断横竖屏（尺寸无效或关闭时回退使用 [fullscreenOrientations]）
  final bool autoDetectOrientation;

  /// 进入全屏时的默认目标屏幕方向
  final List<DeviceOrientation> fullscreenOrientations;

  /// 退出全屏后恢复的屏幕方向
  final List<DeviceOrientation> exitOrientations;

  /// 退出全屏后恢复的系统栏
  final List<SystemUiOverlay> exitSystemOverlays;

  /// 全屏路由转场动画时长（默认 [Duration.zero]，配合系统旋转动画可避免原生视图黑屏闪烁）
  final Duration transitionDuration;

  /// 全屏路由是否不透明（默认 true，可暂停底层页面渲染以降低合成开销）
  final bool opaque;

  /// 全屏状态变化通知回调（true: 进入全屏，false: 退出全屏）。
  final ValueChanged<bool>? onFullscreenChanged;

  /// 自定义全屏路由页面构建器
  final FullscreenRouteBuilder? routePageBuilder;

  /// 自定义全屏路由转场动画（默认直接展示无渐变，避免部分平台原生视图离屏渲染闪烁）
  final RouteTransitionsBuilder? transitionsBuilder;

  /// 全屏期间原小屏区域的占位构建器（为 `null` 时展示空白占位）
  final WidgetBuilder? inlineSlotBuilder;

  FullscreenConfig copyWith({
    bool? autoDetectOrientation,
    List<DeviceOrientation>? fullscreenOrientations,
    List<DeviceOrientation>? exitOrientations,
    List<SystemUiOverlay>? exitSystemOverlays,
    Duration? transitionDuration,
    bool? opaque,
    ValueChanged<bool>? onFullscreenChanged,
    FullscreenRouteBuilder? routePageBuilder,
    RouteTransitionsBuilder? transitionsBuilder,
    WidgetBuilder? inlineSlotBuilder,
  }) {
    return FullscreenConfig(
      autoDetectOrientation:
          autoDetectOrientation ?? this.autoDetectOrientation,
      fullscreenOrientations:
          fullscreenOrientations ?? this.fullscreenOrientations,
      exitOrientations: exitOrientations ?? this.exitOrientations,
      exitSystemOverlays: exitSystemOverlays ?? this.exitSystemOverlays,
      transitionDuration: transitionDuration ?? this.transitionDuration,
      opaque: opaque ?? this.opaque,
      onFullscreenChanged: onFullscreenChanged ?? this.onFullscreenChanged,
      routePageBuilder: routePageBuilder ?? this.routePageBuilder,
      transitionsBuilder: transitionsBuilder ?? this.transitionsBuilder,
      inlineSlotBuilder: inlineSlotBuilder ?? this.inlineSlotBuilder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FullscreenConfig &&
        other.autoDetectOrientation == autoDetectOrientation &&
        listEquals(other.fullscreenOrientations, fullscreenOrientations) &&
        listEquals(other.exitOrientations, exitOrientations) &&
        listEquals(other.exitSystemOverlays, exitSystemOverlays) &&
        other.transitionDuration == transitionDuration &&
        other.opaque == opaque &&
        other.onFullscreenChanged == onFullscreenChanged &&
        other.routePageBuilder == routePageBuilder &&
        other.transitionsBuilder == transitionsBuilder &&
        other.inlineSlotBuilder == inlineSlotBuilder;
  }

  @override
  int get hashCode => Object.hash(
        autoDetectOrientation,
        Object.hashAll(fullscreenOrientations),
        Object.hashAll(exitOrientations),
        Object.hashAll(exitSystemOverlays),
        transitionDuration,
        opaque,
        onFullscreenChanged,
        routePageBuilder,
        transitionsBuilder,
        inlineSlotBuilder,
      );
}

/// 视图层全屏操作Scope
@immutable
class FullscreenScope {
  const FullscreenScope({
    required this.isFullscreen,
    required this.enter,
    required this.exit,
    required this.toggle,
  });

  final bool isFullscreen;
  final Future<void> Function() enter;
  final Future<void> Function() exit;
  final Future<void> Function() toggle;
}

typedef PlayerWidgetBuilder = Widget Function(
  BuildContext context,
  PlayerController controller,
  Widget videoView,
  FullscreenScope scope,
);

typedef FullscreenRouteBuilder = Widget Function(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  PlayerController controller,
  Widget videoView,
  FullscreenScope scope,
);
