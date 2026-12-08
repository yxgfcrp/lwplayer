import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

/// 播放列表播放器：监听 [PlaylistController]，在其 `player` 切换时
/// 自动更新内部 [LwPlayer] 的控制器，支持小屏与全屏状态下的平滑切集。
///
/// 职责边界：
/// - 只负责「列表 → 单个播放器」的适配；
/// - 视图、全屏、生命周期、controlsBuilder 全部委托给 [LwPlayer]；
/// - 不感知手势、不感知全屏路由细节。
class LwPlayers extends StatefulWidget {
  const LwPlayers({
    super.key,
    required this.playlistController,
    this.width,
    this.height,
    this.aspectRatio,
    this.pauseOnBackground = true,
    this.fullscreenConfig = const FullscreenConfig(),
    this.controlsBuilder,
  });

  final PlaylistController playlistController;

  /// 透传给 [LwPlayer.width]。
  final double? width;

  /// 透传给 [LwPlayer.height]。
  final double? height;

  /// 透传给 [LwPlayer.aspectRatio]。
  final double? aspectRatio;

  /// 透传给 [LwPlayer.pauseOnBackground]。
  final bool pauseOnBackground;

  /// 透传给 [LwPlayer.fullscreenConfig]。
  final FullscreenConfig fullscreenConfig;

  /// 透传给 [LwPlayer.controlsBuilder]。
  final PlayerWidgetBuilder? controlsBuilder;

  @override
  State<LwPlayers> createState() => _LwPlayersState();
}

class _LwPlayersState extends State<LwPlayers> {
  late PlayerController _player;

  @override
  void initState() {
    super.initState();
    _player = widget.playlistController.value.player;
    widget.playlistController.addListener(_onPlaylistChanged);
  }

  @override
  void didUpdateWidget(covariant LwPlayers oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playlistController != widget.playlistController) {
      oldWidget.playlistController.removeListener(_onPlaylistChanged);
      widget.playlistController.addListener(_onPlaylistChanged);
      _syncPlayer();
    }
  }

  @override
  void dispose() {
    widget.playlistController.removeListener(_onPlaylistChanged);
    super.dispose();
  }

  void _onPlaylistChanged() => _syncPlayer();

  /// 只在 player 实例真正变化时触发更新，避免 playlist 其他字段
  /// （hasNext、length、episodes 等）变化导致 LwPlayer 无效重建。
  void _syncPlayer() {
    final next = widget.playlistController.value.player;
    if (identical(next, _player)) return;
    setState(() => _player = next);
  }

  @override
  Widget build(BuildContext context) {
    return LwPlayer(
      _player,
      width: widget.width,
      height: widget.height,
      aspectRatio: widget.aspectRatio,
      pauseOnBackground: widget.pauseOnBackground,
      fullscreenConfig: widget.fullscreenConfig,
      controlsBuilder: widget.controlsBuilder,
    );
  }
}
