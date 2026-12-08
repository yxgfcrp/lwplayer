import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

import 'fullscreen_controls.dart';
import 'inline_controls.dart';

class EpisodePlayerDemo extends StatefulWidget {
  const EpisodePlayerDemo({super.key});

  @override
  State<EpisodePlayerDemo> createState() => _EpisodePlayerDemoState();
}

class _EpisodePlayerDemoState extends State<EpisodePlayerDemo> {
  late final PlaylistController _playlistController;

  @override
  void initState() {
    super.initState();
    _playlistController = PlaylistController(
      viewType: VideoViewType.textureView,
      options: PlayerOptions.vod(),
      episodes: const [
        PlayerDataSource.network(
          'https://github.io',
          title: '第1集：自然奇观（测试流 A）',
        ),
        PlayerDataSource.network(
          'https://github.io',
          title: '第2集：破茧成蝶（测试流 B）',
        ),
      ],
    )..initialize();
  }

  @override
  void dispose() {
    _playlistController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('LwPlayer 双样式 & 剧集 Demo')),
      body: Column(
        children: [
          // 监听剧集切换，全屏下切集时 LwPlayer 会原地无缝刷新画面
          ValueListenableBuilder<PlaylistValue>(
            valueListenable: _playlistController,
            builder: (context, playlistValue, _) {
              return LwPlayer(
                playlistValue.player,
                controlsBuilder: (context, controller, videoView, fullscreen) {
                  // 1. 全屏专属 UI（手势 + 锁屏 + 倍速 + 选集）
                  if (fullscreen.isFullscreen) {
                    return FullscreenPlayerControls(
                      controller: controller,
                      playlistController: _playlistController,
                      videoView: videoView,
                      onExitFullscreen: fullscreen.exit,
                    );
                  }
                  // 2. 小屏专属 UI（极简播放按钮 + 进度条 + 全屏按钮）
                  return InlinePlayerControls(
                    controller: controller,
                    videoView: videoView,
                    onEnterFullscreen: fullscreen.enter,
                  );
                },
              );
            },
          ),
          // 页面下方的外部选集列表（与全屏内选集共享同一个 PlaylistController）
          Expanded(
            child: ValueListenableBuilder<PlaylistValue>(
              valueListenable: _playlistController,
              builder: (context, playlistValue, _) {
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: playlistValue.length,
                  itemBuilder: (context, index) {
                    final ep = playlistValue.episodes[index];
                    final isCurrent = index == playlistValue.currentIndex;
                    return ListTile(
                      selected: isCurrent,
                      leading: Icon(
                        isCurrent ? Icons.play_circle_fill : Icons.movie_outlined,
                      ),
                      title: Text(ep.title ?? '第 ${index + 1} 集'),
                      onTap: () => _playlistController.playAt(index),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
