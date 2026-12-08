import 'package:flutter/foundation.dart';
import 'package:lw_player/lw_player.dart';

/// 播放列表循环模式
enum PlaylistLoopMode {
  /// 顺序播放（播完最后一集停止）
  none,

  /// 列表循环（播完最后一集自动回到第一集）
  all,

  /// 单集循环（当前集循环播放，不自动跳下一集）
  single,
}

/// 剧集播放列表实时状态快照
@immutable
class PlaylistValue {
  const PlaylistValue({
    required this.episodes,
    required this.currentIndex,
    required this.player,
    this.loopMode = PlaylistLoopMode.none,
    this.autoPlayNext = true,
  });

  /// 剧集数据源列表
  final List<PlayerDataSource> episodes;

  /// 当前正在播放的剧集索引
  final int currentIndex;

  /// 当前活跃的底层单集播放器控制器
  final PlayerController player;

  /// 列表循环模式
  final PlaylistLoopMode loopMode;

  /// 单集播完后是否自动连播下一集
  final bool autoPlayNext;

  bool get isEmpty => episodes.isEmpty;

  int get length => episodes.length;

  PlayerDataSource? get currentEpisode =>
      (currentIndex >= 0 && currentIndex < episodes.length)
          ? episodes[currentIndex]
          : null;

  bool get hasPrevious =>
      episodes.isNotEmpty &&
          (currentIndex > 0 || loopMode == PlaylistLoopMode.all);

  bool get hasNext =>
      episodes.isNotEmpty &&
          (currentIndex < episodes.length - 1 || loopMode == PlaylistLoopMode.all);

  PlaylistValue copyWith({
    List<PlayerDataSource>? episodes,
    int? currentIndex,
    PlayerController? player,
    PlaylistLoopMode? loopMode,
    bool? autoPlayNext,
  }) {
    return PlaylistValue(
      episodes: episodes ?? this.episodes,
      currentIndex: currentIndex ?? this.currentIndex,
      player: player ?? this.player,
      loopMode: loopMode ?? this.loopMode,
      autoPlayNext: autoPlayNext ?? this.autoPlayNext,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PlaylistValue &&
        listEquals(other.episodes, episodes) &&
        other.currentIndex == currentIndex &&
        other.player == player &&
        other.loopMode == loopMode &&
        other.autoPlayNext == autoPlayNext;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(episodes),
    currentIndex,
    player,
    loopMode,
    autoPlayNext,
  );
}
