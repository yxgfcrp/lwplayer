import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

import 'components/fullscreen_controls.dart';
import 'components/inline_controls.dart';


class EpisodeDemo extends StatefulWidget {
  const EpisodeDemo({super.key});

  @override
  State<EpisodeDemo> createState() => _EpisodeDemoState();
}

class _EpisodeDemoState extends State<EpisodeDemo> {
  late final PlaylistController _playlistController;

  @override
  void initState() {
    super.initState();
    _playlistController = PlaylistController(
      initialIndex: 0,
      autoPlay: true,
      autoPlayNext: true,
      loopMode: PlaylistLoopMode.none,
      viewType: VideoViewType.textureView,
      options: PlayerOptions.vod(),
      episodes: const [
        PlayerDataSource.network(
          'https://sf1-cdn-tos.huoshanstatic.com/obj/media-fe/xgplayer_doc_video/hls/xgplayer-demo.m3u8',
          title: '第1集：西瓜播放器官方 720P 演示流',
        ),
        PlayerDataSource.network(
          'https://qiniu-web-assets.dcloud.net.cn/unidoc/zh/uni-app-video-courses.mp4',
          title: '第2集：开发课程高清演示视频',
        ),
        PlayerDataSource.network(
          'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209105011F0zPoYzHry.mp4',
          title: '第3集：新闻资讯高清测试流 A',
        ),
        PlayerDataSource.network(
          'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209104902N3v5Vpxuvb.mp4',
          title: '第4集：新闻资讯高清测试流 B',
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
      appBar: AppBar(title: const Text('多剧集连播 Demo')),
      body: Column(
        children: [
          ValueSelectorBuilder<PlaylistValue, PlayerController>(
            valueListenable: _playlistController,
            selector: (v) => v.player,
            builder: (context, currentPlayer, _) {
              return LwPlayer(
                currentPlayer,
                controlsBuilder: (context, controller, videoView, fullscreen) {
                  if (fullscreen.isFullscreen) {
                    return FullscreenControls(
                      controller: controller,
                      videoView: videoView,
                      playlistController: _playlistController,
                      onExitFullscreen: fullscreen.exit,
                    );
                  }
                  return InlineControls(
                    controller: controller,
                    videoView: videoView,
                    onEnterFullscreen: fullscreen.enter,
                  );
                },
              );
            },
          ),

          Expanded(
            child: ValueSelectorBuilder<PlaylistValue, (int, int)>(
              valueListenable: _playlistController,
              selector: (v) => (v.currentIndex, v.length),
              builder: (context, selected, _) {
                final (currentIndex, length) = selected;
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final ep = _playlistController.episodes[index];
                    final isCurrent = index == currentIndex;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: isCurrent
                          ? const Color(0xFFFF6699).withValues(alpha: 0.12)
                          : Colors.grey.withValues(alpha: 0.08),
                      leading: Icon(
                        isCurrent
                            ? Icons.play_circle_fill_rounded
                            : Icons.movie_outlined,
                        color: isCurrent ? const Color(0xFFFF6699) : null,
                      ),
                      title: Text(
                        ep.title ?? '第 ${index + 1} 集',
                        style: TextStyle(
                          fontWeight: isCurrent
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: isCurrent ? const Color(0xFFFF6699) : null,
                        ),
                      ),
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
