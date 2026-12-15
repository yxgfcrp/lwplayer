import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:lw_player/lw_player.dart';

/// 剧集数据源（支持网络、本地文件、ContentUri 或切集时异步解析）
class EpisodeSource {
  /// 直接包装已有的 [PlayerDataSource]
  EpisodeSource.source(PlayerDataSource this.dataSource)
      : title = dataSource.title,
        extra = dataSource.extra,
        loader = null;

  /// 网络流数据源
  EpisodeSource.network(
    String url, {
    this.title,
    Map<String, String> httpHeaders = const <String, String>{},
    this.extra,
  })  : dataSource = PlayerDataSource.network(
          url,
          title: title,
          httpHeaders: httpHeaders,
          extra: extra,
        ),
        loader = null;

  /// 本地文件数据源
  EpisodeSource.file(File file, {this.title, this.extra})
      : dataSource = PlayerDataSource.file(file, title: title, extra: extra),
        loader = null;

  /// Android ContentUri 数据源
  EpisodeSource.contentUri(Uri contentUri, {this.title, this.extra})
      : dataSource = PlayerDataSource.contentUri(
          contentUri,
          title: title,
          extra: extra,
        ),
        loader = null;

  /// 切集时按需异步解析数据源（可提前传入 [title] 和 [extra] 供选集列表展示）
  const EpisodeSource.async(
    Future<PlayerDataSource> Function() this.loader, {
    this.title,
    this.extra,
  }) : dataSource = null;

  final PlayerDataSource? dataSource;
  final Future<PlayerDataSource> Function()? loader;

  /// 剧集标题（可选）
  final String? title;

  /// 业务自定义扩展字段（可选）
  final Object? extra;

  /// 是否需要异步解析
  bool get isAsync => dataSource == null;

  /// 解析并返回可用的 [PlayerDataSource]
  Future<PlayerDataSource> resolve() async {
    if (dataSource != null) return dataSource!;
    final resolved = await loader!();
    if ((resolved.title == null && title != null) ||
        (resolved.extra == null && extra != null)) {
      return resolved.copyWith(
        title: resolved.title ?? title,
        extra: resolved.extra ?? extra,
      );
    }
    return resolved;
  }
}

/// 播放列表循环模式
enum PlaylistLoopMode {
  /// 顺序播放（播完最后一集停止）
  none,

  /// 列表循环（播完最后一集自动回到第一集）
  all,

  /// 单集循环（当前集循环播放）
  single,
}

/// 剧集播放列表状态快照
@immutable
class PlaylistValue {
  const PlaylistValue({
    required this.episodes,
    required this.currentIndex,
    required this.player,
    this.loopMode = PlaylistLoopMode.none,
    this.autoPlayNext = true,
    this.isLoading = false,
    this.error,
  });

  /// 剧集列表
  final List<EpisodeSource> episodes;

  /// 当前剧集索引（从 `0` 开始）
  final int currentIndex;

  /// 当前活跃的底层播放器控制器
  final PlayerController player;

  /// 列表循环模式
  final PlaylistLoopMode loopMode;

  /// 单集播完后是否自动连播下一集
  final bool autoPlayNext;

  /// 是否正在异步解析播放地址或准备新剧集
  final bool isLoading;

  /// 异步解析地址失败时的异常信息
  final Object? error;

  /// 剧集总数量
  int get length => episodes.length;

  /// 当前索引对应的剧集数据源
  EpisodeSource? get currentEpisode =>
      (currentIndex >= 0 && currentIndex < episodes.length)
          ? episodes[currentIndex]
          : null;

  /// 是否有上一集
  bool get hasPrevious =>
      episodes.isNotEmpty &&
      (currentIndex > 0 || loopMode == PlaylistLoopMode.all);

  /// 是否有下一集
  bool get hasNext =>
      episodes.isNotEmpty &&
      (currentIndex < episodes.length - 1 || loopMode == PlaylistLoopMode.all);

  PlaylistValue copyWith({
    List<EpisodeSource>? episodes,
    int? currentIndex,
    PlayerController? player,
    PlaylistLoopMode? loopMode,
    bool? autoPlayNext,
    bool? isLoading,
    Object? error,
    bool clearError = false,
  }) {
    assert(
      !(error != null && clearError),
      '不能同时传入 error 和 clearError: true',
    );
    return PlaylistValue(
      episodes: episodes ?? this.episodes,
      currentIndex: currentIndex ?? this.currentIndex,
      player: player ?? this.player,
      loopMode: loopMode ?? this.loopMode,
      autoPlayNext: autoPlayNext ?? this.autoPlayNext,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}
