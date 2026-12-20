import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:lw_player/lw_player.dart';
import 'package:lw_player/src/core/player_surface.dart';
import 'package:lw_player/src/fullscreen/fullscreen_page.dart';
import 'package:lw_player/src/fullscreen/system_ui_delegate.dart';

/// 全屏会话调度器：负责全屏路由生命周期、系统栏/横竖屏控制及全屏状态热更新。
///
/// 并发模型：
/// - [_sessionToken] 单调递增，每次进入/退出/销毁都会推进；
///   所有异步回调（route finally、postFrame、_finalizeExit）都校验令牌，
///   旧会话的延迟回调不会污染新会话。
/// - [_isEntering] / [_isExiting] 同步置位，杜绝双击并发 push/pop。
class FullscreenController {
  FullscreenController({
    required this.context,
    required this.playerListenable,
    required this.onChanged,
    required FullscreenConfig config,
    PlayerWidgetBuilder? controlsBuilder,
  })  : _config = config,
        _controlsBuilder = controlsBuilder {
    _systemUi = SystemUiDelegate(() => _config);
  }

  final BuildContext context;
  final ValueListenable<PlayerController> playerListenable;
  final ValueChanged<bool> onChanged;

  FullscreenConfig _config;
  PlayerWidgetBuilder? _controlsBuilder;

  late final SystemUiDelegate _systemUi;
  final ValueNotifier<int> _revisionNotifier = ValueNotifier<int>(0);

  Route<void>? _fullscreenRoute;
  bool _isFullscreen = false;
  bool _isDisposed = false;
  bool _isEntering = false;
  bool _isExiting = false;
  bool _hasPendingRevision = false;

  /// 会话令牌：每次 enter/exit/dispose 推进
  int _sessionToken = 0;

  PlayerController get _player => playerListenable.value;

  bool get isFullscreen => _isFullscreen;

  FullscreenScope get scope => FullscreenScope(
    isFullscreen: _isFullscreen,
    enter: enter,
    exit: exit,
    toggle: toggle,
  );

  void _bumpRevision() {
    if (_isDisposed || !_isFullscreen) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_hasPendingRevision) return;
      _hasPendingRevision = true;
      final token = _sessionToken;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _hasPendingRevision = false;
        if (!_isDisposed && _isFullscreen && token == _sessionToken) {
          _revisionNotifier.value++;
        }
      });
    } else {
      _revisionNotifier.value++;
    }
  }

  /// 当底层视频视图标识变更时，通知全屏路由重建视频画面
  void notifySurfaceChanged() => _bumpRevision();

  /// 原地更新配置与界面构建器，保持当前全屏会话不中断。
  ///
  /// 注意：当 [clearControlsBuilder] 为 true 且同时传入 [controlsBuilder] 时，
  /// 以 [clearControlsBuilder] 为准（清空优先），[controlsBuilder] 被忽略。
  void update({
    FullscreenConfig? config,
    PlayerWidgetBuilder? controlsBuilder,
    bool clearControlsBuilder = false,
  }) {
    if (_isDisposed) return;
    var hasChanges = false;

    if (config != null && _config != config) {
      _config = config;
      hasChanges = true;
    }

    if (clearControlsBuilder && _controlsBuilder != null) {
      _controlsBuilder = null;
      hasChanges = true;
    } else if (controlsBuilder != null && _controlsBuilder != controlsBuilder) {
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
    _sessionToken++;
    _isEntering = false;
    _isExiting = false;

    final route = _fullscreenRoute;
    _fullscreenRoute = null;
    final wasFullscreen = _isFullscreen;
    _isFullscreen = false;

    if (route != null && route.isActive) {
      route.navigator?.removeRoute(route);
    }

    if (wasFullscreen) {
      try {
        await _systemUi.restore();
      } catch (e) {
        debugPrint('[lw_player] dispose restore 失败: $e');
      }
    }

    // 路由 detach 后再释放 notifier，避免 ListenableBuilder 仍持有监听
    _revisionNotifier.dispose();
  }

  Future<void> enter() async {
    if (_isDisposed ||
        _isFullscreen ||
        _isEntering ||
        _isExiting ||
        !context.mounted ||
        _player.playerId == PlayerController.kUninitializedPlayerId) {
      return;
    }

    _isEntering = true;
    final token = ++_sessionToken;

    // 先同步置全屏态，防止 await 期间重入
    _isFullscreen = true;
    _dispatchFullscreenChanged(true);

    try {
      await _systemUi.enter(_player.value.size);

      if (_isDisposed || !context.mounted || token != _sessionToken) {
        // 进入过程中被销毁/退出/重入，回滚
        await _rollbackEnter(token);
        return;
      }

      final route = _createFullscreenRoute(token);
      _fullscreenRoute = route;

      await Navigator.of(context, rootNavigator: true).push<void>(route);

      // push 返回即路由已 pop/remove
      if (!_isDisposed && token == _sessionToken) {
        _fullscreenRoute = null;
        await _systemUi.restore();
        if (_player.viewType == VideoViewType.platformView) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _finalizeExit(token);
          });
        } else {
          _finalizeExit(token);
        }
      }
    } catch (e, st) {
      debugPrint('[lw_player] enter 异常: $e\n$st');
      if (token == _sessionToken) {
        await _rollbackEnter(token);
      }
    } finally {
      if (token == _sessionToken) {
        _isEntering = false;
      }
    }
  }

  Future<void> _rollbackEnter(int token) async {
    if (_isDisposed || token != _sessionToken) return;
    _fullscreenRoute = null;
    try {
      await _systemUi.restore();
    } catch (e) {
      debugPrint('[lw_player] rollback restore 失败: $e');
    }
    if (!_isDisposed && token == _sessionToken) {
      _isFullscreen = false;
      _dispatchFullscreenChanged(false);
    }
  }

  Future<void> exit() async {
    if (_isDisposed || !_isFullscreen || _isExiting) return;
    _isExiting = true;
    final token = _sessionToken;
    try {
      final route = _fullscreenRoute;
      if (route != null && route.isActive) {
        if (route.isCurrent) {
          route.navigator?.pop();
        } else {
          route.navigator?.removeRoute(route);
        }
      } else {
        // 路由已不存在，直接收尾
        _finalizeExit(token);
      }
    } finally {
      if (token == _sessionToken) {
        _isExiting = false;
      }
    }
  }

  Future<void> toggle() => _isFullscreen ? exit() : enter();

  void _dispatchFullscreenChanged(bool isFull) {
    try {
      onChanged(isFull);
    } catch (e) {
      debugPrint('[lw_player] onChanged 回调异常: $e');
    }
    try {
      _config.onFullscreenChanged?.call(isFull);
    } catch (e) {
      debugPrint('[lw_player] config.onFullscreenChanged 回调异常: $e');
    }
  }

  void _finalizeExit(int token) {
    if (_isDisposed || !context.mounted) return;
    if (token != _sessionToken) return;
    if (!_isFullscreen) return;
    _isFullscreen = false;
    _dispatchFullscreenChanged(false);
    // 推进令牌，使旧会话的延迟回调全部失效
    _sessionToken++;
    _isExiting = false;
  }

  Route<void> _createFullscreenRoute(int token) {
    final routeScope = FullscreenScope(
      isFullscreen: true,
      enter: () async {},
      exit: exit,
      toggle: exit,
    );

    return PageRouteBuilder<void>(
      opaque: _config.opaque,
      transitionDuration: _config.transitionDuration,
      reverseTransitionDuration: _config.transitionDuration,
      pageBuilder: (routeContext, animation, secondaryAnimation) {
        return ListenableBuilder(
          listenable: Listenable.merge([playerListenable, _revisionNotifier]),
          builder: (_, __) {
            final currentPlayer = playerListenable.value;
            final surface = PlayerSurface(player: currentPlayer);

            if (_config.routePageBuilder != null) {
              return _config.routePageBuilder!(
                routeContext,
                animation,
                secondaryAnimation,
                surface,
                routeScope,
              );
            }

            return FullscreenPage(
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