import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:lw_player/lw_player.dart';
import 'package:lw_player/src/core/player_surface.dart';
import 'package:lw_player/src/fullscreen/fullscreen_controller.dart';

/// 视频播放器组件：负责承载 [PlayerController] 的视频画面渲染、
/// 全屏路由切换、自定义控制栏构建以及前后台生命周期自动管理（单集与多剧集通用）。
///
/// - [controller] 可在运行期切换（多剧集场景），切换时会重新挂载监听、
///   同步 [_playerNotifier]，并在非全屏状态下重建 [FullscreenController]。
/// - [FullscreenController] 采用懒创建：仅当首次需要（自定义 controlsBuilder
///   注入 scope 或进入全屏）时才实例化，避免无全屏需求的场景持有额外状态。
/// - 全屏期间外层 [build] 只渲染 [FullscreenConfig.inlineSlotBuilder]
///   （默认空白占位），视频画面由全屏路由内的 [PlayerSurface] 承载，
///   避免同一 [PlayerController] 的两个 surface 同时 attach 造成冲突。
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
  final double? width;
  final double? height;
  final double? aspectRatio;

  /// 是否在应用进入后台时自动暂停，回到前台且处于顶层路由时恢复播放。
  final bool pauseOnBackground;

  /// 全屏相关配置，运行期变更会通过 [FullscreenController.update] 热更新，
  /// 不中断当前全屏会话。
  final FullscreenConfig fullscreenConfig;

  /// 自定义控制层构建器；入参包含视频画面与全屏操作 scope。
  final PlayerWidgetBuilder? controlsBuilder;

  @override
  State<LwPlayer> createState() => _LwPlayerState();
}

class _LwPlayerState extends State<LwPlayer> with WidgetsBindingObserver {
  /// 当前已挂载监听的 playerId，用于检测 [PlayerController] 内部实例切换。
  int _attachedPlayerId = PlayerController.kUninitializedPlayerId;

  /// 进入后台时若正在播放则置 true，回前台且处于顶层路由时据此恢复播放。
  bool _shouldResumeOnForeground = false;

  /// 懒创建的全屏调度器；未进入过全屏且无自定义控制层时为 null。
  FullscreenController? _fullscreenController;

  /// 当前 player 监听器的移除回调，切换 player 或 dispose 时调用。
  VoidCallback? _detachCurrentListener;

  /// 供 [FullscreenController] 监听 player 切换的 notifier。
  /// 与 [widget.controller] 分离，使全屏路由能在 player 实例变更时重建画面。
  late final _playerNotifier =
  ValueNotifier<PlayerController>(widget.controller);

  PlayerController get _player => widget.controller;

  bool get _isFullscreen => _fullscreenController?.isFullscreen ?? false;

  /// 获取或懒创建全屏调度器。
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

    // player 实例切换（多剧集）：重新挂载监听并同步 notifier。
    final isPlayerSwitched = oldWidget.controller != _player;
    if (isPlayerSwitched) {
      _detachPlayer();
      _attachPlayer(_player);
      _syncPlayerNotifierSafe(_player);
    }

    // 关闭后台暂停后清除待恢复标志，避免残留状态在下次恢复时误触发 play。
    if (!widget.pauseOnBackground) {
      _shouldResumeOnForeground = false;
    }

    _syncFullscreenState(oldWidget, isPlayerSwitched: isPlayerSwitched);
  }

  /// 在持久化回调阶段（build/layout/paint 期间）同步 notifier 会触发
  /// "setState during build" 类错误，故延迟到下一帧执行。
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
      // 仅当确实在播放时才记录待恢复，避免把"本就暂停"误判为"被后台暂停"。
        if (_player.value.isPlaying) {
          _shouldResumeOnForeground = true;
          _player.pause();
        }
      case AppLifecycleState.resumed:
        if (_shouldResumeOnForeground) {
          _shouldResumeOnForeground = false;
          // 全屏态下当前路由即全屏路由；非全屏时需确保宿主路由仍在栈顶，
          // 避免在用户已跳转到其他页面时于后台恢复播放。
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

  /// 挂载对 [player] 的监听，记录移除回调以便后续切换/dispose。
  void _attachPlayer(PlayerController player) {
    _attachedPlayerId = player.playerId;
    _shouldResumeOnForeground = false;

    void onChanged() => _handlePlayerChanged(player);
    player.addListener(onChanged);
    _detachCurrentListener = () => player.removeListener(onChanged);
  }

  void _detachPlayer() {
    _detachCurrentListener?.call();
    _detachCurrentListener = null;
  }

  /// 监听 player 变化：仅当 playerId 变更（底层实例重建）时刷新状态，
  /// 并通知全屏路由重建画面。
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

  /// 同步全屏调度器状态：
  /// - player 切换且当前非全屏：直接销毁，下次按需懒创建；
  /// - player 切换且处于全屏：保留会话，由 notifySurfaceChanged 重建画面；
  /// - 配置或控制层构建器变更：原地 update，不中断全屏会话。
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
    // 全屏期间内联位置不渲染视频画面（由全屏路由承载），
    // 仅渲染调用方提供的占位槽，避免双 surface attach。
    Widget content = _isFullscreen
        ? widget.fullscreenConfig.inlineSlotBuilder?.call(context) ??
        const SizedBox.shrink()
        : _buildInlineContent(context);

    // 宽高比优先级：显式 aspectRatio > 未指定 height 时默认 16:9 > 由 height 决定。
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
        surface,
        _activeFullscreenController.scope,
      );
    }

    return surface;
  }
}