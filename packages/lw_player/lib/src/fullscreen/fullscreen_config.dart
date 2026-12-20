import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const Object _unset = Object();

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
    this.exitSystemUiMode,
    this.transitionDuration = Duration.zero,
    this.opaque = true,
    this.onFullscreenChanged,
    this.routePageBuilder,
    this.transitionsBuilder,
    this.inlineSlotBuilder,
  });

  final bool autoDetectOrientation;
  final List<DeviceOrientation> fullscreenOrientations;
  final List<DeviceOrientation> exitOrientations;
  final List<SystemUiOverlay> exitSystemOverlays;

  /// 退出全屏时恢复的系统 UI 模式。
  /// 为 null 时按旧逻辑推导：全量 overlay -> edgeToEdge，其余 -> manual。
  /// 显式指定可避免 edgeToEdge 与"全部可见"语义不一致的歧义。
  final SystemUiMode? exitSystemUiMode;

  final Duration transitionDuration;
  final bool opaque;
  final ValueChanged<bool>? onFullscreenChanged;
  final FullscreenRouteBuilder? routePageBuilder;
  final RouteTransitionsBuilder? transitionsBuilder;
  final WidgetBuilder? inlineSlotBuilder;

  FullscreenConfig copyWith({
    bool? autoDetectOrientation,
    List<DeviceOrientation>? fullscreenOrientations,
    List<DeviceOrientation>? exitOrientations,
    List<SystemUiOverlay>? exitSystemOverlays,
    Object? exitSystemUiMode = _unset,
    Duration? transitionDuration,
    bool? opaque,
    Object? onFullscreenChanged = _unset,
    Object? routePageBuilder = _unset,
    Object? transitionsBuilder = _unset,
    Object? inlineSlotBuilder = _unset,
  }) {
    return FullscreenConfig(
      autoDetectOrientation:
          autoDetectOrientation ?? this.autoDetectOrientation,
      fullscreenOrientations:
          fullscreenOrientations ?? this.fullscreenOrientations,
      exitOrientations: exitOrientations ?? this.exitOrientations,
      exitSystemOverlays: exitSystemOverlays ?? this.exitSystemOverlays,
      exitSystemUiMode: identical(exitSystemUiMode, _unset)
          ? this.exitSystemUiMode
          : exitSystemUiMode as SystemUiMode?,
      transitionDuration: transitionDuration ?? this.transitionDuration,
      opaque: opaque ?? this.opaque,
      onFullscreenChanged: identical(onFullscreenChanged, _unset)
          ? this.onFullscreenChanged
          : onFullscreenChanged as ValueChanged<bool>?,
      routePageBuilder: identical(routePageBuilder, _unset)
          ? this.routePageBuilder
          : routePageBuilder as FullscreenRouteBuilder?,
      transitionsBuilder: identical(transitionsBuilder, _unset)
          ? this.transitionsBuilder
          : transitionsBuilder as RouteTransitionsBuilder?,
      inlineSlotBuilder: identical(inlineSlotBuilder, _unset)
          ? this.inlineSlotBuilder
          : inlineSlotBuilder as WidgetBuilder?,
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
        other.exitSystemUiMode == exitSystemUiMode &&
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
        exitSystemUiMode,
        transitionDuration,
        opaque,
        onFullscreenChanged,
        routePageBuilder,
        transitionsBuilder,
        inlineSlotBuilder,
      );
}

/// 视图层全屏操作 Scope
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

/// 控制层构建器
typedef PlayerWidgetBuilder = Widget Function(
  BuildContext context,
  Widget videoView,
  FullscreenScope scope,
);

/// 自定义全屏路由页面构建器
typedef FullscreenRouteBuilder = Widget Function(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget videoView,
  FullscreenScope scope,
);
