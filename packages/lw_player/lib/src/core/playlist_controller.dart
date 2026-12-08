import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:lw_player/lw_player.dart';

/// 多剧集连播调度控制器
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
    _attachPlayer(value.player, attach: true);
  }

  final bool autoPlay;
  final bool inheritPlaybackSettings;
  final VideoViewType viewType;
  final List<Option> options;

  bool _isDisposed = false;
  bool _isInitializingFirst = false;
  int _switchGeneration = 0;
  bool _lastCompletedState = false;
  Future<void> _disposeChain = Future.value();


  double _lastSpeed = 1.0;
  double _lastVolume = 1.0;
  ScalingMode _lastScaling = ScalingMode.aspectFit;

  List<PlayerDataSource> get episodes => value.episodes;

  int get currentIndex => value.currentIndex;

  PlayerController get player => value.player;

  bool get hasNext => value.hasNext;

  bool get hasPrevious => value.hasPrevious;

  PlayerController _createPlayer(PlayerDataSource source) => PlayerController(
        source,
        autoPlay: autoPlay,
        viewType: viewType,
        options: options,
      );

  /// 串行销毁旧实例，确保所有历史硬件解码器释放完毕后再执行后续逻辑
  Future<void> _enqueueDispose(PlayerController target) {
    _disposeChain = _disposeChain.then((_) async {
      try {
        await target.dispose();
      } catch (_) {}
    });
    return _disposeChain;
  }

  /// 初始化首集播放
  Future<void> initialize() async {
    if (_isDisposed || _isInitializingFirst) return;
    _isInitializingFirst = true;
    value.player.markBuffering();
    await _initAndSyncPlayer(value.player, generation: _switchGeneration);
  }

  /// 切换到指定索引 [index] 的剧集
  Future<void> playAt(int index) async {
    if (_isDisposed || index < 0 || index >= episodes.length) return;
    if (index == currentIndex) {
      await player.seekTo(Duration.zero);
      await player.play();
      return;
    }
    await _switchToEpisode(episodes, index, updateEpisodes: false);
  }

  /// 播放下一集
  Future<void> next() async {
    if (!_isDisposed && hasNext) {
      await playAt((currentIndex + 1) % episodes.length);
    }
  }

  /// 播放上一集
  Future<void> previous() async {
    if (!_isDisposed && hasPrevious) {
      await playAt((currentIndex - 1 + episodes.length) % episodes.length);
    }
  }

  /// 设置列表循环模式
  Future<void> setLoopMode(PlaylistLoopMode mode) async {
    if (_isDisposed || value.loopMode == mode) return;
    value = value.copyWith(loopMode: mode);
    await player.setLooping(mode == PlaylistLoopMode.single);
  }

  /// 设置单集播完后是否自动连播下一集
  void setAutoPlayNext(bool enabled) {
    if (!_isDisposed && value.autoPlayNext != enabled) {
      value = value.copyWith(autoPlayNext: enabled);
    }
  }

  /// 动态替换整个剧集列表
  Future<void> replaceEpisodes(
    List<PlayerDataSource> newEpisodes, {
    int initialIndex = 0,
  }) async {
    if (_isDisposed || newEpisodes.isEmpty) return;
    await _switchToEpisode(
      List.unmodifiable(newEpisodes),
      initialIndex.clamp(0, newEpisodes.length - 1),
      updateEpisodes: true,
    );
  }

  Future<void> _switchToEpisode(
    List<PlayerDataSource> targetEpisodes,
    int targetIndex, {
    required bool updateEpisodes,
  }) async {
    final generation = ++_switchGeneration;
    final oldPlayer = player;


    if (oldPlayer.value.isInitialized) {
      _lastSpeed = oldPlayer.value.playbackSpeed;
      _lastVolume = oldPlayer.value.volume;
      _lastScaling = oldPlayer.value.scalingMode;
    }

    _attachPlayer(oldPlayer, attach: false);
    final nextPlayer = _createPlayer(targetEpisodes[targetIndex])
      ..markBuffering();
    _attachPlayer(nextPlayer, attach: true);

    value = value.copyWith(
      episodes: updateEpisodes ? targetEpisodes : null,
      currentIndex: targetIndex,
      player: nextPlayer,
    );

    // 挂入串行销毁队列并等待：确保前面所有正在销毁的旧实例全部释放硬件解码器
    await _enqueueDispose(oldPlayer);

    if (_isDisposed || generation != _switchGeneration) {
      _attachPlayer(nextPlayer, attach: false);
      unawaited(_enqueueDispose(nextPlayer));
      return;
    }

    await _initAndSyncPlayer(nextPlayer, generation: generation);
  }

  void _attachPlayer(PlayerController target, {required bool attach}) {
    if (attach) {
      _lastCompletedState = false;
      target.addListener(_onPlayerChanged);
    } else {
      target.removeListener(_onPlayerChanged);
    }
  }

  void _onPlayerChanged() {
    if (_isDisposed) return;
    final isCompleted = player.value.isCompleted;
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
  }) async {
    try {
      await target.initialize();
      if (_isDisposed || generation != _switchGeneration) return;

      if (inheritPlaybackSettings) {
        if (_lastSpeed != 1.0) await target.setPlaybackSpeed(_lastSpeed);
        if (_lastVolume != 1.0) await target.setVolume(_lastVolume);
        if (_lastScaling != ScalingMode.aspectFit) {
          await target.setScalingMode(_lastScaling);
        }
      }
      if (value.loopMode == PlaylistLoopMode.single) {
        await target.setLooping(true);
      }
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    _switchGeneration++;
    _attachPlayer(player, attach: false);
    await _enqueueDispose(player);
    super.dispose();
  }
}
