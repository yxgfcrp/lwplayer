import 'package:flutter/material.dart';
import 'package:fsplayer/fsplayer.dart';
import 'package:fsplayer/src/fullscreen/fullscreen_page.dart';
import 'package:fsplayer/src/fullscreen/system_ui_delegate.dart';

/// 全屏会话调度器：管理状态、路由、系统 UI 与回调等。
class FullscreenController {
  FullscreenController({
    required this.context,
    required FsPlayerController player,
    required this.onChanged,
    required this.isPlatformView,
    required this.videoSurfaceBuilder,
    required FullscreenConfig config,
    bool showControls = true,
    DefaultControlsConfig controlsConfig = const DefaultControlsConfig(),
    FsPlayerWidgetBuilder? fullscreenBuilder,
  })  : _player = player,
        _config = config,
        _showControls = showControls,
        _controlsConfig = controlsConfig,
        _fullscreenBuilder = fullscreenBuilder {
    _systemUi = SystemUiDelegate(() => _config);
  }

  final BuildContext context;
  final ValueChanged<bool> onChanged;
  final bool isPlatformView;
  final Widget Function() videoSurfaceBuilder;

  FsPlayerController _player;
  FullscreenConfig _config;
  bool _showControls;
  DefaultControlsConfig _controlsConfig;
  FsPlayerWidgetBuilder? _fullscreenBuilder;

  late final SystemUiDelegate _systemUi;

  bool _isFullscreen = false;
  bool _exitNotified = false;

  bool get isFullscreen => _isFullscreen;

  FullscreenScope get scope => FullscreenScope(
        isFullscreen: _isFullscreen,
        enter: enter,
        exit: exit,
        toggle: toggle,
      );

  /// 原地更新配置与控制器引用，保留当前全屏会话状态
  void update({
    FsPlayerController? player,
    FullscreenConfig? config,
    bool? showControls,
    DefaultControlsConfig? controlsConfig,
    FsPlayerWidgetBuilder? fullscreenBuilder,
    bool clearFullscreenBuilder = false,
  }) {
    if (player != null) _player = player;
    if (config != null) _config = config;
    if (showControls != null) _showControls = showControls;
    if (controlsConfig != null) _controlsConfig = controlsConfig;
    if (clearFullscreenBuilder) {
      _fullscreenBuilder = null;
    } else if (fullscreenBuilder != null) {
      _fullscreenBuilder = fullscreenBuilder;
    }
  }

  Future<void> enter() async {
    if (_isFullscreen ||
        !context.mounted ||
        _player.playerId == FsPlayerController.kUninitializedPlayerId) {
      return;
    }
    _exitNotified = false;

    await _systemUi.enter(_player.value.size);
    if (!context.mounted) {
      await _systemUi.restore();
      return;
    }

    _isFullscreen = true;
    _notifyChanged(true);

    try {
      await Navigator.of(context, rootNavigator: true)
          .push<void>(_buildRoute());
    } finally {
      await _systemUi.restore();
      if (isPlatformView) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) _completeExit();
        });
      } else {
        _completeExit();
      }
    }
  }

  Future<void> exit() async {
    if (!_isFullscreen || !context.mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    if (!nav.canPop()) return;
    await _popAndRestore(nav);
  }

  Future<void> toggle() => _isFullscreen ? exit() : enter();

  Future<void> dispose() async {
    if (_isFullscreen) {
      await _systemUi.restore();
    }
  }

  void _notifyChanged(bool isFull) {
    onChanged(isFull);
    _config.onFullscreenChanged?.call(isFull);
  }

  void _completeExit() {
    if (!context.mounted) return;
    _isFullscreen = false;
    if (!_exitNotified) {
      _exitNotified = true;
      _notifyChanged(false);
    }
  }

  Future<void> _popAndRestore(NavigatorState nav) async {
    if (!nav.mounted || !nav.canPop()) return;
    await _systemUi.restore();
    if (nav.mounted && nav.canPop()) nav.pop();
  }

  Route<void> _buildRoute() {
    return PageRouteBuilder<void>(
      opaque: _config.opaque,
      transitionDuration: _config.transitionDuration,
      reverseTransitionDuration: _config.transitionDuration,
      pageBuilder: (routeContext, animation, secondary) {
        Future<void> handlePop() async {
          final nav = Navigator.of(routeContext);
          await _popAndRestore(nav);
        }

        final scope = FullscreenScope(
          isFullscreen: true,
          enter: () async {},
          exit: handlePop,
          toggle: handlePop,
        );

        final video = SizedBox.expand(child: videoSurfaceBuilder());

        if (_config.routePageBuilder != null) {
          return _config.routePageBuilder!(
            routeContext,
            animation,
            secondary,
            _player,
            video,
            scope,
          );
        }

        final FsPlayerWidgetBuilder effectiveBuilder = _fullscreenBuilder ??
            (!_showControls
                ? (_, __, view, ___) => view
                : (_, ctrl, view, fullScope) => DefaultControls(
                      controller: ctrl,
                      videoView: view,
                      fullscreen: fullScope,
                      config: _controlsConfig,
                    ));

        return FullscreenPage(
          controller: _player,
          scope: scope,
          videoView: video,
          builder: effectiveBuilder,
        );
      },
      transitionsBuilder:
          _config.transitionsBuilder ?? (_, __, ___, child) => child,
    );
  }
}
