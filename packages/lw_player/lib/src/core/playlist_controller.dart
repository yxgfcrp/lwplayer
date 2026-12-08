import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:lw_player/lw_player.dart';

/// 多剧集连播调度控制器
///
/// 负责管理剧集列表、切集生命周期、用户偏好继承及自动连播，
/// 配合 [LwPlayer] 可在全屏模式下无缝切集不退出。
class PlaylistController extends ValueNotifier<PlaylistValue> {
  PlaylistController({
    required List<PlayerDataSource> episodes,
    int initialIndex = 0,
    this.autoPlay = true,
    bool autoPlayNext = true,
    PlaylistLoopMode loopMode = PlaylistLoopMode.none,
    this.inheritPlaybackSettings = true,
    this.viewType = VideoViewType.textureView,
    this.options = const [],
  })  : assert(episodes.isNotEmpty, '剧集列表不能为空'),
        super(
        PlaylistValue(
          episodes: List.unmodifiable(episodes),
          currentIndex: initialIndex.clamp(0, episodes.length - 1),
          player: PlayerController(
            episodes[initialIndex.clamp(0, episodes.length - 1)],
            autoPlay: autoPlay,
            viewType: viewType,
            options: options,
          ),
          loopMode: loopMode,
          autoPlayNext: autoPlayNext,
        ),
      ) {
    _bindPlayer(value.player);
  }

  /// 首次及切集后是否自动开始播放
  final bool autoPlay;

  /// 切换剧集时是否自动继承上一集的倍速、音量与画面缩放模式（默认 `true`）
  final bool inheritPlaybackSettings;

  /// 底层视图渲染模式（统一应用于所有剧集）
  final VideoViewType viewType;

  /// 底层内核配置项（统一应用于所有剧集）
  final List<Option> options;

  bool _isDisposed = false;
  int _switchGeneration = 0;
  bool _lastCompletedState = false;

  /// 当前剧集列表
  List<PlayerDataSource> get episodes => value.episodes;

  /// 当前集数索引
  int get currentIndex => value.currentIndex;

  /// 当前活跃的单集控制器
  PlayerController get player => value.player;

  bool get hasNext => value.hasNext;

  bool get hasPrevious => value.hasPrevious;

  /// 初始化首集播放
  Future<void> initialize() async {
    if (_isDisposed) return;
    value.player.markBuffering();
    await _initAndSyncPlayer(
      value.player,
      generation: _switchGeneration,
      applyLoopSingle: value.loopMode == PlaylistLoopMode.single,
    );
  }

  /// 切换到指定索引 [index] 的剧集
  Future<void> playAt(int index) async {
    if (_isDisposed) return;
    if (index < 0 || index >= value.episodes.length) return;
    if (index == value.currentIndex) {
      await value.player.seekTo(Duration.zero);
      await value.player.play();
      return;
    }

    await _switchToEpisode(
      targetEpisodes: value.episodes,
      targetIndex: index,
      updateEpisodes: false,
    );
  }

  /// 播放下一集
  Future<void> next() async {
    if (_isDisposed || !hasNext) return;
    final nextIndex = (value.currentIndex + 1) % value.episodes.length;
    await playAt(nextIndex);
  }

  /// 播放上一集
  Future<void> previous() async {
    if (_isDisposed || !hasPrevious) return;
    final prevIndex =
        (value.currentIndex - 1 + value.episodes.length) %
            value.episodes.length;
    await playAt(prevIndex);
  }

  /// 设置列表循环模式
  Future<void> setLoopMode(PlaylistLoopMode mode) async {
    if (_isDisposed || value.loopMode == mode) return;
    value = value.copyWith(loopMode: mode);
    await value.player.setLooping(mode == PlaylistLoopMode.single);
  }

  /// 设置单集播完后是否自动连播下一集
  void setAutoPlayNext(bool enabled) {
    if (_isDisposed || value.autoPlayNext == enabled) return;
    value = value.copyWith(autoPlayNext: enabled);
  }

  /// 动态替换整个剧集列表（例如切换剧集清晰度线路或更新剧集列表）
  Future<void> replaceEpisodes(
      List<PlayerDataSource> newEpisodes, {
        int initialIndex = 0,
      }) async {
    if (_isDisposed || newEpisodes.isEmpty) return;

    final targetIndex = initialIndex.clamp(0, newEpisodes.length - 1);
    await _switchToEpisode(
      targetEpisodes: List.unmodifiable(newEpisodes),
      targetIndex: targetIndex,
      updateEpisodes: true,
    );
  }

  // ==================== 内部生命周期与事件同步 ====================

  Future<void> _switchToEpisode({
    required List<PlayerDataSource> targetEpisodes,
    required int targetIndex,
    required bool updateEpisodes,
  }) async {
    final generation = ++_switchGeneration;
    final oldPlayer = value.player;
    final prevVal = oldPlayer.value;

    // 1. 立即中断旧播放器（掐断声音与拉流，释放带宽和硬件解码器）
    _unbindPlayer(oldPlayer);
    unawaited(oldPlayer.pause().then((_) => oldPlayer.dispose()));

    // 2. 立即创建新播放器并标记为缓冲加载中，同步更新状态让 UI 零延迟切换并转圈
    final nextPlayer = PlayerController(
      targetEpisodes[targetIndex],
      autoPlay: autoPlay,
      viewType: viewType,
      options: options,
    )..markBuffering();

    _bindPlayer(nextPlayer);

    value = value.copyWith(
      episodes: updateEpisodes ? targetEpisodes : null,
      currentIndex: targetIndex,
      player: nextPlayer,
    );

    // 3. 异步初始化新播放器，就绪后自动开始播放并恢复播放偏好
    await _initAndSyncPlayer(
      nextPlayer,
      generation: generation,
      inheritedSpeed: inheritPlaybackSettings ? prevVal.playbackSpeed : null,
      inheritedVolume: inheritPlaybackSettings ? prevVal.volume : null,
      inheritedScaling: inheritPlaybackSettings ? prevVal.scalingMode : null,
      applyLoopSingle: value.loopMode == PlaylistLoopMode.single,
    );
  }

  void _bindPlayer(PlayerController target) {
    _lastCompletedState = false;
    target.addListener(_onCurrentPlayerChanged);
  }

  void _unbindPlayer(PlayerController target) {
    target.removeListener(_onCurrentPlayerChanged);
  }

  void _onCurrentPlayerChanged() {
    if (_isDisposed) return;
    final isCompleted = value.player.value.isCompleted;

    // 仅在 isCompleted 从 false 变为 true 的边沿触发一次自动连播
    if (isCompleted && !_lastCompletedState) {
      _lastCompletedState = true;
      if (value.loopMode != PlaylistLoopMode.single &&
          value.autoPlayNext &&
          hasNext) {
        unawaited(next());
      }
    } else if (!isCompleted) {
      _lastCompletedState = false;
    }
  }

  Future<void> _initAndSyncPlayer(
      PlayerController target, {
        required int generation,
        double? inheritedSpeed,
        double? inheritedVolume,
        ScalingMode? inheritedScaling,
        required bool applyLoopSingle,
      }) async {
    try {
      await target.initialize();
      if (_isDisposed || generation != _switchGeneration) {
        return;
      }
      if (inheritedSpeed != null && inheritedSpeed != 1.0) {
        await target.setPlaybackSpeed(inheritedSpeed);
      }
      if (inheritedVolume != null && inheritedVolume != 1.0) {
        await target.setVolume(inheritedVolume);
      }
      if (inheritedScaling != null &&
          inheritedScaling != ScalingMode.aspectFit) {
        await target.setScalingMode(inheritedScaling);
      }
      if (applyLoopSingle) {
        await target.setLooping(true);
      }
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    _switchGeneration++;
    _unbindPlayer(value.player);
    await value.player.dispose();
    super.dispose();
  }
}
