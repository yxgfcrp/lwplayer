import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:lw_player/lw_player.dart';

/// 独立的不可变播单状态（与 PlayerValue 彻底隔离，互不污染）
@immutable
class PlaylistState {
  const PlaylistState({
    this.episodes = const [],
    this.currentIndex = 0,
    this.loopMode = PlaylistLoopMode.none,
    this.autoPlayNext = true,
  });

  final List<EpisodeSource> episodes;
  final int currentIndex;
  final PlaylistLoopMode loopMode;
  final bool autoPlayNext;

  bool get hasPlaylist => episodes.isNotEmpty;

  EpisodeSource? get currentEpisode =>
      (currentIndex >= 0 && currentIndex < episodes.length)
          ? episodes[currentIndex]
          : null;

  /// 是否有上一集：
  /// - [PlaylistLoopMode.all] 下首集可回绕至末集；
  /// - [PlaylistLoopMode.single] 下仍允许用户手动点击上一集跳出单集循环（仅禁止自动连播）。
  bool get hasPrevious =>
      episodes.isNotEmpty &&
          (currentIndex > 0 || loopMode == PlaylistLoopMode.all);

  /// 是否有下一集：
  /// - [PlaylistLoopMode.all] 下末集可回绕至首集；
  /// - [PlaylistLoopMode.single] 下仍允许用户手动点击下一集跳出单集循环（仅禁止自动连播）。
  bool get hasNext =>
      episodes.isNotEmpty &&
          (currentIndex < episodes.length - 1 || loopMode == PlaylistLoopMode.all);

  PlaylistState copyWith({
    List<EpisodeSource>? episodes,
    int? currentIndex,
    PlaylistLoopMode? loopMode,
    bool? autoPlayNext,
  }) {
    return PlaylistState(
      episodes: episodes ?? this.episodes,
      currentIndex: currentIndex ?? this.currentIndex,
      loopMode: loopMode ?? this.loopMode,
      autoPlayNext: autoPlayNext ?? this.autoPlayNext,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is PlaylistState &&
              runtimeType == other.runtimeType &&
              listEquals(episodes, other.episodes) &&
              currentIndex == other.currentIndex &&
              loopMode == other.loopMode &&
              autoPlayNext == other.autoPlayNext;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(episodes),
    currentIndex,
    loopMode,
    autoPlayNext,
  );
}

final _playlistNotifierExpando =
Expando<ValueNotifier<PlaylistState>>('lwPlayerPlaylistNotifier');
final _episodeGenExpando = Expando<int>('lwPlayerEpisodeGen');
final _autoNextBoundExpando = Expando<bool>('lwPlayerAutoNextBound');

/// 播单调度扩展：零侵入地为 [PlayerController] 赋予多剧集连播、异步鉴权取链与上下集切换能力。
///
/// 注意：状态通过 [Expando] 绑定在当前 [PlayerController] 实例上，随控制器销毁自动释放；
/// 若外部整体替换了新的 [PlayerController] 实例，需重新调用 [openPlaylist]。
extension PlayerPlaylistExtension on PlayerController {
  /// 播单独立状态监听源（供 UI 层的 ValueSelectorBuilder 订阅）
  ValueNotifier<PlaylistState> get playlistListenable =>
      _playlistNotifierExpando[this] ??=
          ValueNotifier<PlaylistState>(const PlaylistState());

  /// 当前播单状态快照（快捷读取）
  PlaylistState get playlistState => playlistListenable.value;

  int get _episodeGen => _episodeGenExpando[this] ?? 0;
  set _episodeGen(int v) => _episodeGenExpando[this] = v;

  /// 灌入剧集列表并从 [initialIndex] 开始加载播放
  Future<void> openPlaylist(
      List<EpisodeSource> episodes, {
        int initialIndex = 0,
        bool autoPlayNext = true,
        PlaylistLoopMode loopMode = PlaylistLoopMode.none,
      }) async {
    if (isDisposed || episodes.isEmpty) return;
    _ensureAutoNextBound();

    final targetIndex = initialIndex.clamp(0, episodes.length - 1);
    playlistListenable.value = playlistState.copyWith(
      episodes: List.unmodifiable(episodes),
      currentIndex: targetIndex,
      autoPlayNext: autoPlayNext,
      loopMode: loopMode,
    );

    // 无条件同步底层循环开关，避免上一次 single 模式的残留污染新播单
    await setLooping(loopMode == PlaylistLoopMode.single);

    await _loadEpisodeAt(targetIndex, rollbackOnResolveError: false);
  }

  /// 切换到指定索引 [index] 的剧集
  Future<void> playAt(int index) async {
    final list = playlistState.episodes;
    if (isDisposed || index < 0 || index >= list.length) return;
    _ensureAutoNextBound();

    // 若点击的是当前已正常加载的剧集，直接从头播放
    // （isCompleted 时 play() 内部会自动 seekTo(0)，避免双重 seek）
    if (index == playlistState.currentIndex &&
        !value.hasError &&
        value.isInitialized) {
      if (!value.isCompleted) {
        await seekTo(Duration.zero);
      }
      await play();
      return;
    }

    await _loadEpisodeAt(index, rollbackOnResolveError: true);
  }

  /// 重新加载当前集（适用于异步取链失败或播放报错后重试）
  Future<void> retryEpisode() async {
    if (isDisposed || playlistState.episodes.isEmpty) return;
    _ensureAutoNextBound();
    await _loadEpisodeAt(
      playlistState.currentIndex,
      rollbackOnResolveError: false,
    );
  }

  /// 播放下一集
  Future<void> next() async {
    if (isDisposed || !playlistState.hasNext) return;
    final ps = playlistState;
    final nextIndex =
    ps.currentIndex + 1 < ps.episodes.length ? ps.currentIndex + 1 : 0;
    await playAt(nextIndex);
  }

  /// 播放上一集
  Future<void> previous() async {
    if (isDisposed || !playlistState.hasPrevious) return;
    final ps = playlistState;
    final prevIndex =
    ps.currentIndex - 1 >= 0 ? ps.currentIndex - 1 : ps.episodes.length - 1;
    await playAt(prevIndex);
  }

  /// 设置列表循环模式
  Future<void> setPlaylistLoopMode(PlaylistLoopMode mode) async {
    if (isDisposed || playlistState.loopMode == mode) return;
    playlistListenable.value = playlistState.copyWith(loopMode: mode);
    await setLooping(mode == PlaylistLoopMode.single);
  }

  /// 设置单集播完后是否自动连播下一集
  void setAutoPlayNext(bool enabled) {
    if (!isDisposed && playlistState.autoPlayNext != enabled) {
      playlistListenable.value =
          playlistState.copyWith(autoPlayNext: enabled);
    }
  }

  /// 统一的剧集解析与加载核心（带代际并发锁与失败索引回滚）
  Future<void> _loadEpisodeAt(
      int index, {
        required bool rollbackOnResolveError,
      }) async {
    final gen = ++_episodeGen;
    final previousIndex = playlistState.currentIndex;
    final target = playlistState.episodes[index];

    playlistListenable.value = playlistState.copyWith(currentIndex: index);

    // 换集瞬间清除上一集残留的完成态，避免 resolve 失败时 isCompleted 卡死 true
    // 进而导致自动连播监听器的 wasCompleted 状态机无法复位。
    value = value.copyWith(
      isBuffering: true,
      clearError: true,
      isCompleted: false,
      isCompletedByNative: false,
    );

    try {
      final source = await target.resolve();
      if (isDisposed || gen != _episodeGen) return;
      await open(source);
    } catch (_) {
      if (isDisposed || gen != _episodeGen) return;
      if (rollbackOnResolveError &&
          previousIndex != index &&
          previousIndex >= 0 &&
          previousIndex < playlistState.episodes.length) {
        playlistListenable.value =
            playlistState.copyWith(currentIndex: previousIndex);
      }
      value = value.copyWith(isBuffering: false, isPlaying: false);
      rethrow;
    }
  }

  /// 幂等挂载播完自动连播监听
  void _ensureAutoNextBound() {
    if (_autoNextBoundExpando[this] == true) return;
    _autoNextBoundExpando[this] = true;

    bool wasCompletedByNative = false;
    addListener(() {
      if (isDisposed) return;

      final doneByNative = value.isCompletedByNative;

      if (doneByNative && !wasCompletedByNative) {
        wasCompletedByNative = true;
        final ps = playlistState;
        if (ps.loopMode != PlaylistLoopMode.single &&
            ps.autoPlayNext &&
            ps.hasNext) {
          unawaited(next());
        }
      } else if (!doneByNative) {
        wasCompletedByNative = false;
      }
    });
  }
}