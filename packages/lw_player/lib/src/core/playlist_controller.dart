import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:lw_player/lw_player.dart';

/// [PlaylistController] 多剧集连播调度控制器（配合 [LwPlayers] 使用）
///
/// 负责管理剧集列表状态、上下集切换、播完自动连播、列表循环模式，以及切集时自动继承
/// 上一集的播放倍速、音量与画面缩放模式（全屏状态下切集不会退出全屏）。
///
/// ### 基础生命周期与 3 种常见用法
/// - **场景 1（全量直链）**：构造时传入 [episodes]（`EpisodeSource.network` 等），
///   构造自动初始化首集并播放，无需手动调用任何初始化方法；
/// - **场景 2（免费 + VIP 混合列表）**：静态集与 [EpisodeSource.async] 混排，
///   仅当切到异步集时才执行对应的鉴权/取链请求；
/// - **场景 3（纯网络动态列表）**：先无参创建 `PlaylistController()` 占位渲染，
///   待接口返回剧集列表后调用 [open] 灌入并开播；
/// - 页面销毁时**必须**手动调用 [dispose]（内部会自动释放当前活跃的 [PlayerController]）。
class PlaylistController extends ValueNotifier<PlaylistValue> {
  PlaylistController({
    List<EpisodeSource> episodes = const [],
    int initialIndex = 0,
    this.autoPlay = true,
    bool autoPlayNext = true,
    PlaylistLoopMode loopMode = PlaylistLoopMode.none,
    this.inheritPlaybackSettings = true,
    this.viewType = VideoViewType.textureView,
    this.options = const [],
  }) : super(
          PlaylistValue(
            episodes: List.unmodifiable(episodes),
            currentIndex: episodes.isEmpty
                ? 0
                : initialIndex.clamp(0, episodes.length - 1),
            player: PlayerController(
              dataSource: episodes.isEmpty
                  ? null
                  : episodes[initialIndex.clamp(0, episodes.length - 1)]
                      .dataSource,
              autoPlay: autoPlay,
              viewType: viewType,
              options: options,
            ),
            isLoading: episodes.isNotEmpty &&
                episodes[initialIndex.clamp(0, episodes.length - 1)].isAsync,
            loopMode: loopMode,
            autoPlayNext: autoPlayNext,
          ),
        ) {
    _bindCompletionListener(value.player);
    if (episodes.isNotEmpty) {
      _initialize().catchError((_) {});
    }
  }

  /// 初始化及切集后是否自动播放
  final bool autoPlay;

  /// 切集时是否继承上一集的倍速、音量与画面缩放模式
  final bool inheritPlaybackSettings;

  /// 底层渲染视图模式
  final VideoViewType viewType;

  /// 底层播放内核配置项
  final List<Option> options;

  bool _isDisposed = false;
  bool _isInitialized = false;
  int _generation = 0;
  VoidCallback? _detachCurrentListener;

  double _lastSpeed = 1.0;
  double _lastVolume = 1.0;
  ScalingMode _lastScaling = ScalingMode.aspectFit;

  List<EpisodeSource> get episodes => value.episodes;

  int get currentIndex => value.currentIndex;

  PlayerController get player => value.player;

  bool get hasNext => value.hasNext;

  bool get hasPrevious => value.hasPrevious;

  /// 内部私有首集初始化（由构造函数自动触发）
  Future<void> _initialize() async {
    if (_isDisposed || _isInitialized || episodes.isEmpty) return;
    _isInitialized = true;

    final first = episodes[currentIndex];
    if (!first.isAsync) {
      final Object? initError = await _initAndSync(player, gen: _generation);
      if (!_isDisposed && initError != null) {
        value = value.copyWith(error: initError);
      }
      return;
    }

    // 首集为异步源：直接复用构造函数创建的空壳 player 绑定数据源，避免多余创建/销毁
    await _loadEpisode(
      episodes,
      currentIndex,
      updateEpisodes: false,
      reuseEmptyPlayer: true,
    );
  }

  /// 切换到指定索引 [index] 的剧集
  Future<void> playAt(int index) async {
    if (_isDisposed || index < 0 || index >= episodes.length) return;
    if (index == currentIndex &&
        !value.isLoading &&
        value.error == null &&
        player.value.isInitialized) {
      await player.seekTo(Duration.zero);
      await player.play();
      return;
    }
    await _loadEpisode(episodes, index, updateEpisodes: false);
  }

  /// 重新加载当前集
  Future<void> retry() async {
    if (_isDisposed || episodes.isEmpty) return;
    final isEmptyShell = player.dataSource == null;
    await _loadEpisode(
      episodes,
      currentIndex,
      updateEpisodes: false,
      reuseEmptyPlayer: isEmptyShell,
    );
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

  /// 设置或替换整个剧集列表，并从 [initialIndex] 开始加载播放
  Future<void> open(
    List<EpisodeSource> newEpisodes, {
    int initialIndex = 0,
  }) async {
    if (_isDisposed || newEpisodes.isEmpty) return;
    _isInitialized = true;
    _lastSpeed = 1.0;
    _lastVolume = 1.0;
    _lastScaling = ScalingMode.aspectFit;
    await _loadEpisode(
      List.unmodifiable(newEpisodes),
      initialIndex.clamp(0, newEpisodes.length - 1),
      updateEpisodes: true,
      reuseEmptyPlayer: player.dataSource == null,
    );
  }

  Future<void> _loadEpisode(
    List<EpisodeSource> targetEpisodes,
    int targetIndex, {
    required bool updateEpisodes,
    bool reuseEmptyPlayer = false,
  }) async {
    final gen = ++_generation;
    final oldPlayer = player;

    if (!reuseEmptyPlayer) {
      if (oldPlayer.value.isInitialized) {
        _lastSpeed = oldPlayer.value.playbackSpeed;
        _lastVolume = oldPlayer.value.volume;
        _lastScaling = oldPlayer.value.scalingMode;
      }

      _detachCurrentListener?.call();
      _detachCurrentListener = null;

      if (oldPlayer.value.isPlaying) {
        unawaited(oldPlayer.pause());
      }
    }

    final target = targetEpisodes[targetIndex];
    value = value.copyWith(
      episodes: updateEpisodes ? targetEpisodes : null,
      currentIndex: targetIndex,
      isLoading: true,
      clearError: true,
    );

    final PlayerDataSource source;
    try {
      source = await target.resolve();
    } catch (e) {
      if (_isDisposed || gen != _generation) return;
      value = value.copyWith(isLoading: false, error: e);
      return;
    }

    if (_isDisposed || gen != _generation) return;

    if (reuseEmptyPlayer) {
      final Object? initError = await _initAndSync(
        oldPlayer,
        gen: gen,
        bindSource: source,
      );
      if (_isDisposed || gen != _generation) return;
      value = value.copyWith(
        isLoading: false,
        error: initError,
        clearError: initError == null,
      );
      return;
    }

    final nextPlayer = PlayerController(
      dataSource: source,
      autoPlay: autoPlay,
      viewType: viewType,
      options: options,
    );

    final Object? initError = await _initAndSync(nextPlayer, gen: gen);

    if (_isDisposed || gen != _generation) {
      unawaited(nextPlayer.dispose());
      return;
    }

    _bindCompletionListener(nextPlayer);
    value = value.copyWith(
      player: nextPlayer,
      isLoading: false,
      error: initError,
      clearError: initError == null,
    );

    unawaited(oldPlayer.dispose());
  }

  Future<Object?> _initAndSync(
    PlayerController target, {
    required int gen,
    PlayerDataSource? bindSource,
  }) async {
    try {
      if (bindSource != null) {
        await target.open(bindSource);
      } else {
        await target.ready;
      }
      if (_isDisposed || gen != _generation) return null;

      await Future.wait([
        if (inheritPlaybackSettings && _lastSpeed != 1.0)
          target.setPlaybackSpeed(_lastSpeed),
        if (inheritPlaybackSettings && _lastVolume != 1.0)
          target.setVolume(_lastVolume),
        if (inheritPlaybackSettings && _lastScaling != ScalingMode.aspectFit)
          target.setScalingMode(_lastScaling),
        target.setLooping(value.loopMode == PlaylistLoopMode.single),
      ]);
      return null;
    } catch (e) {
      return e;
    }
  }

  /// 闭包捕获具体的 [target] 实例，杜绝切集切换瞬间的跨实例误判
  void _bindCompletionListener(PlayerController target) {
    _detachCurrentListener?.call();
    bool wasCompleted = false;

    void onChanged() {
      if (_isDisposed || !identical(player, target)) return;
      final isCompleted = target.value.isCompleted;
      if (isCompleted && !wasCompleted) {
        wasCompleted = true;
        if (value.loopMode != PlaylistLoopMode.single &&
            value.autoPlayNext &&
            hasNext) {
          unawaited(next());
        }
      } else if (!isCompleted) {
        wasCompleted = false;
      }
    }

    target.addListener(onChanged);
    _detachCurrentListener = () => target.removeListener(onChanged);
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    _generation++;
    _detachCurrentListener?.call();
    _detachCurrentListener = null;
    await player.dispose();
    super.dispose();
  }
}
