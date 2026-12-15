import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:lw_player/lw_player.dart';
import 'package:lw_player/src/core/player_surface.dart';
import 'package:lw_player/src/fullscreen/fullscreen_controller.dart';

/// 单个视频播放器组件：负责承载 [PlayerController] 的视频画面渲染、
/// 全屏路由切换、自定义控制栏构建以及前后台生命周期自动管理。
///
/// 职责边界：
/// - 视图比例：优先使用指定的 [height]，否则按 [aspectRatio]（默认 `16 / 9`）自适应计算高度；
/// - 全屏管理：内置全屏状态维护与路由转场，切集更换 [controller] 时可保持全屏不退出；
/// - 生命周期：默认在 App 退入后台时自动暂停并在返回前台时恢复（可通过 [pauseOnBackground] 关闭）；
/// - **注意**：本组件不负责 [controller] 的生命周期，调用方需在外部自行调用 `dispose`；
///   如需多剧集自动连播，请使用 [LwPlayers]。
class LwPlayer extends StatefulWidget {
  const LwPlayer(
    this.controller, {
    super.key,
    this.width,
    this.height,
    this.aspectRatio,
    this.controlsBuilder,
    this.pauseOnBackground = true,
    this.fullscreenConfig = const FullscreenConfig(),
  });

  final PlayerController controller;

  /// 播放器视图宽度（为 `null` 且未指定固定尺寸时默认撑满父容器可用宽度）。
  final double? width;

  /// 播放器视图高度（指定后使用固定高度；为 `null` 时根据 [aspectRatio] 自动计算高度）。
  final double? height;

  /// 播放器容器宽高比（如 `16 / 9`，未指定 [height] 与 [aspectRatio] 时默认回退为 `16 / 9`）。
  final double? aspectRatio;

  /// 是否在 App 退入后台时自动暂停，并在回到前台时恢复播放（默认 `true`）。
  final bool pauseOnBackground;

  /// 全屏模式配置项（控制目标屏幕方向、转场动画、全屏期间原位占位插槽等）。
  final FullscreenConfig fullscreenConfig;

  /// 自定义播放器控制 UI 构建器（通过 `scope.isFullscreen` 区分小屏与全屏布局；为 `null` 时仅渲染纯视频画面）。
  final PlayerWidgetBuilder? controlsBuilder;

  @override
  State<LwPlayer> createState() => _LwPlayerState();
}

class _LwPlayerState extends State<LwPlayer> with WidgetsBindingObserver {
  int _attachedPlayerId = PlayerController.kUninitializedPlayerId;
  bool _shouldResumeOnForeground = false;
  FullscreenController? _fullscreenController;

  VoidCallback? _detachCurrentListener;

  late final _playerNotifier =
      ValueNotifier<PlayerController>(widget.controller);

  PlayerController get _player => widget.controller;

  bool get _isFullscreen => _fullscreenController?.isFullscreen ?? false;

  FullscreenController get _activeFullscreenController =>
      _fullscreenController ??= _buildFullscreenController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _attachPlayer(_player);
  }

  @override
  void didUpdateWidget(covariant LwPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);

    final isPlayerSwitched = oldWidget.controller != _player;
    if (isPlayerSwitched) {
      _detachPlayer();
      _attachPlayer(_player);
      _syncPlayerNotifierSafe(_player);
    }

    if (!widget.pauseOnBackground) {
      _shouldResumeOnForeground = false;
    }

    _syncFullscreenState(oldWidget, isPlayerSwitched: isPlayerSwitched);
  }

  /// 避免在父组件 build 阶段同步通知全屏路由（兄弟路由）触发 setState() called during build 异常
  void _syncPlayerNotifierSafe(PlayerController nextPlayer) {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !identical(_playerNotifier.value, nextPlayer)) {
          _playerNotifier.value = nextPlayer;
        }
      });
    } else {
      _playerNotifier.value = nextPlayer;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.pauseOnBackground || !mounted) return;

    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        if (_player.value.isPlaying) {
          _shouldResumeOnForeground = true;
          _player.pause();
        }
      case AppLifecycleState.resumed:
        if (_shouldResumeOnForeground) {
          _shouldResumeOnForeground = false;
          final isTopRoute =
              _isFullscreen || (ModalRoute.of(context)?.isCurrent ?? true);
          if (isTopRoute) {
            _player.play();
          }
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detachPlayer();
    _fullscreenController?.dispose();
    _fullscreenController = null;
    _playerNotifier.dispose();
    super.dispose();
  }

  /// 挂载 [player] 的 listener，并记录解绑闭包。
  void _attachPlayer(PlayerController player) {
    _attachedPlayerId = player.playerId;
    _shouldResumeOnForeground = false;

    void onChanged() => _handlePlayerChanged(player);
    player.addListener(onChanged);
    _detachCurrentListener = () => player.removeListener(onChanged);
  }

  /// 解绑当前挂载的 listener（幂等，重复调用安全）。
  void _detachPlayer() {
    _detachCurrentListener?.call();
    _detachCurrentListener = null;
  }

  /// 只处理当前挂载实例的通知，忽略旧实例的迟到回调。
  void _handlePlayerChanged(PlayerController source) {
    if (!identical(source, _player)) return;

    final latestId = source.playerId;
    if (latestId != _attachedPlayerId && mounted) {
      setState(() {
        _attachedPlayerId = latestId;
        _shouldResumeOnForeground = false;
      });
      _fullscreenController?.notifySurfaceChanged();
    }
  }

  FullscreenController _buildFullscreenController() {
    return FullscreenController(
      context: context,
      playerListenable: _playerNotifier,
      config: widget.fullscreenConfig,
      controlsBuilder: widget.controlsBuilder,
      onChanged: (_) {
        if (mounted) setState(() {});
      },
    );
  }

  void _syncFullscreenState(
    LwPlayer oldWidget, {
    required bool isPlayerSwitched,
  }) {
    final fsController = _fullscreenController;
    if (fsController == null) return;

    if (isPlayerSwitched && !_isFullscreen) {
      fsController.dispose();
      _fullscreenController = null;
      return;
    }

    final isConfigChanged =
        oldWidget.fullscreenConfig != widget.fullscreenConfig;
    final isBuilderChanged =
        oldWidget.controlsBuilder != widget.controlsBuilder;

    if (!isConfigChanged && !isBuilderChanged) {
      return;
    }

    fsController.update(
      config: isConfigChanged ? widget.fullscreenConfig : null,
      controlsBuilder: isBuilderChanged ? widget.controlsBuilder : null,
      clearControlsBuilder: isBuilderChanged && widget.controlsBuilder == null,
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget content = _isFullscreen
        ? widget.fullscreenConfig.inlineSlotBuilder?.call(context) ??
            const SizedBox.shrink()
        : _buildInlineContent(context);

    final targetAspectRatio =
        widget.aspectRatio ?? (widget.height == null ? 16 / 9 : null);
    if (targetAspectRatio != null) {
      content = AspectRatio(aspectRatio: targetAspectRatio, child: content);
    }

    if (widget.height != null) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        width: widget.width ?? double.infinity,
        height: widget.height,
        child: content,
      );
    }

    final container = ColoredBox(color: Colors.black, child: content);
    return widget.width != null
        ? SizedBox(width: widget.width, child: container)
        : container;
  }

  Widget _buildInlineContent(BuildContext context) {
    final surface = PlayerSurface(player: _player);

    if (widget.controlsBuilder != null) {
      return widget.controlsBuilder!(
        context,
        _player,
        surface,
        _activeFullscreenController.scope,
      );
    }

    return surface;
  }
}
