import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:lw_player/lw_player.dart';
import 'package:lw_player/src/core/player_surface.dart';
import 'package:lw_player/src/fullscreen/fullscreen_page.dart';
import 'package:lw_player/src/fullscreen/system_ui_delegate.dart';

/// 全屏会话调度器：负责全屏路由生命周期、系统栏/横竖屏控制及全屏状态热更新
class FullscreenController {
  FullscreenController({
    required this.context,
    required this.playerListenable,
    required this.onChanged,
    required bool isPlatformView,
    required FullscreenConfig config,
    PlayerWidgetBuilder? controlsBuilder,
  })  : _isPlatformView = isPlatformView,
        _config = config,
        _controlsBuilder = controlsBuilder {
    _systemUi = SystemUiDelegate(() => _config);
  }

  final BuildContext context;
  final ValueListenable<PlayerController> playerListenable;
  final ValueChanged<bool> onChanged;

  bool _isPlatformView;
  FullscreenConfig _config;
  PlayerWidgetBuilder? _controlsBuilder;

  late final SystemUiDelegate _systemUi;
  final ValueNotifier<int> _revisionNotifier = ValueNotifier<int>(0);

  Route<void>? _fullscreenRoute;
  bool _isFullscreen = false;
  bool _isExitNotified = false;
  bool _isDisposed = false;
  bool _hasPendingRevision = false;

  PlayerController get _player => playerListenable.value;

  bool get isFullscreen => _isFullscreen;

  FullscreenScope get scope => FullscreenScope(
    isFullscreen: _isFullscreen,
    enter: enter,
    exit: exit,
    toggle: toggle,
  );

  // ==================== 生命周期与状态更新 ====================

  void _bumpRevision() {
    if (_isDisposed || !_isFullscreen) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_hasPendingRevision) return;
      _hasPendingRevision = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _hasPendingRevision = false;
        if (!_isDisposed && _isFullscreen) {
          _revisionNotifier.value++;
        }
      });
    } else {
      _revisionNotifier.value++;
    }
  }

  /// 当底层视频视图标识（如 playerId 或 viewType）变更时，通知全屏路由重建视频画面
  void notifySurfaceChanged({bool? isPlatformView}) {
    if (isPlatformView != null) {
      _isPlatformView = isPlatformView;
    }
    _bumpRevision();
  }

  /// 原地更新配置与界面构建器，保持当前全屏会话不中断
  void update({
    bool? isPlatformView,
    FullscreenConfig? config,
    PlayerWidgetBuilder? controlsBuilder,
    bool clearControlsBuilder = false,
  }) {
    var hasChanges = false;

    if (isPlatformView != null && _isPlatformView != isPlatformView) {
      _isPlatformView = isPlatformView;
      hasChanges = true;
    }
    if (config != null && _config != config) {
      _config = config;
      hasChanges = true;
    }

    if (clearControlsBuilder && _controlsBuilder != null) {
      _controlsBuilder = null;
      hasChanges = true;
    } else if (controlsBuilder != null &&
        _controlsBuilder != controlsBuilder) {
      _controlsBuilder = controlsBuilder;
      hasChanges = true;
    }

    if (hasChanges) {
      _bumpRevision();
    }
  }

  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    _revisionNotifier.dispose();
    final route = _fullscreenRoute;
    _fullscreenRoute = null;

    if (_isFullscreen) {
      _isFullscreen = false;
      if (route != null && route.isActive) {
        route.navigator?.removeRoute(route);
      }
      await _systemUi.restore();
    }
  }

  // ==================== 全屏进出调度 ====================

  Future<void> enter() async {
    if (_isDisposed ||
        _isFullscreen ||
        !context.mounted ||
        _player.playerId == PlayerController.kUninitializedPlayerId) {
      return;
    }

    _isExitNotified = false;
    await _systemUi.enter(_player.value.size);

    if (_isDisposed || !context.mounted) {
      await _systemUi.restore();
      return;
    }

    _isFullscreen = true;
    _dispatchFullscreenChanged(true);

    final route = _createFullscreenRoute();
    _fullscreenRoute = route;

    try {
      await Navigator.of(
        context,
        rootNavigator: true,
      ).push<void>(route);
    } finally {
      _fullscreenRoute = null;
      await _systemUi.restore();
      final currentIsPlatformView =
          _player.viewType == VideoViewType.platformView;
      if (currentIsPlatformView) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_isDisposed && context.mounted) _finalizeExit();
        });
      } else {
        _finalizeExit();
      }
    }
  }

  Future<void> exit() async {
    if (_isDisposed || !_isFullscreen || !context.mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    if (!navigator.canPop()) return;
    await _popRouteAndRestoreUi(navigator);
  }

  Future<void> toggle() => _isFullscreen ? exit() : enter();

  // ==================== 内部辅助方法 ====================

  void _dispatchFullscreenChanged(bool isFull) {
    onChanged(isFull);
    _config.onFullscreenChanged?.call(isFull);
  }

  void _finalizeExit() {
    if (_isDisposed || !context.mounted) return;
    _isFullscreen = false;
    if (!_isExitNotified) {
      _isExitNotified = true;
      _dispatchFullscreenChanged(false);
    }
  }

  Future<void> _popRouteAndRestoreUi(NavigatorState navigator) async {
    if (!navigator.mounted || !navigator.canPop()) return;
    await _systemUi.restore();
    if (navigator.mounted && navigator.canPop()) {
      navigator.pop();
    }
  }

  Route<void> _createFullscreenRoute() {
    return PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: _config.transitionDuration,
      reverseTransitionDuration: _config.transitionDuration,
      pageBuilder: (routeContext, animation, secondaryAnimation) {
        Future<void> handleRouteExit() async {
          await _popRouteAndRestoreUi(Navigator.of(routeContext));
        }

        final routeScope = FullscreenScope(
          isFullscreen: true,
          enter: () async {},
          exit: handleRouteExit,
          toggle: handleRouteExit,
        );

        return ListenableBuilder(
          listenable: Listenable.merge([playerListenable, _revisionNotifier]),
          builder: (_, __) {
            final currentPlayer = playerListenable.value;
            final surface = SizedBox.expand(
              child: PlayerSurface(
                player: currentPlayer,
                isPlatformView:
                currentPlayer.viewType == VideoViewType.platformView,
                isFullscreen: true,
              ),
            );

            if (_config.routePageBuilder != null) {
              return _config.routePageBuilder!(
                routeContext,
                animation,
                secondaryAnimation,
                currentPlayer,
                surface,
                routeScope,
              );
            }

            return FullscreenPage(
              controller: currentPlayer,
              scope: routeScope,
              videoView: surface,
              builder: _controlsBuilder,
            );
          },
        );
      },
      transitionsBuilder:
      _config.transitionsBuilder ?? (_, __, ___, child) => child,
    );
  }
}
