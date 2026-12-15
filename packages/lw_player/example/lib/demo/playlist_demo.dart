import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';
import 'package:lw_player_example/player_options.dart';
import 'package:lw_player_example/widget/controls/fullscreen_controls.dart';
import 'package:lw_player_example/widget/controls/inline_controls.dart';

class PlaylistDemo extends StatefulWidget {
  const PlaylistDemo({super.key});

  @override
  State<PlaylistDemo> createState() => _PlaylistDemoState();
}


class _PlaylistDemoState extends State<PlaylistDemo> {
  late final PlaylistController _playlistController;

  @override
  void initState() {
    super.initState();
    _playlistController = PlaylistController(
      autoPlayNext: true,
      loopMode: PlaylistLoopMode.single,
      options: PlayerOptions.vod(),
      episodes: [
        EpisodeSource.network(
          'https://sf1-cdn-tos.huoshanstatic.com/obj/media-fe/xgplayer_doc_video/hls/xgplayer-demo.m3u8',
          title: '第1集：西瓜播放器官方 720P 演示流',
        ),
        EpisodeSource.network(
          'https://qiniu-web-assets.dcloud.net.cn/unidoc/zh/uni-app-video-courses.mp4',
          title: '第2集：开发课程高清演示视频',
        ),
        EpisodeSource.network(
          'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209105011F0zPoYzHry.mp4',
          title: '第3集：新闻资讯高清测试流 A',
        ),
        EpisodeSource.network(
          'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209104902N3v5Vpxuvb.mp4',
          title: '第4集：新闻资讯高清测试流 B',
        ),
        // 切集时才请求接口获取带签名的真实播放地址
        // EpisodeSource.async(
        //       () async {
        //     final url = await _fetchPlayUrlFromApi(epId: 2);
        //     return PlayerDataSource.network(
        //       url,
        //       httpHeaders: {'Referer': 'https://example.com'},
        //     );
        //   },
        //   title: '第 2 集：暗流涌动', // 提前传入标题，选集列表无需等解析即可展示
        //   extra: {'isVip': true},
        // ),
        //
        //本地文件
        // EpisodeSource.file(
        //   File('/storage/emulated/0/Download/ep3.mp4'),
        //   title: '第 3 集（已缓存）',
        // ),
      ],
    );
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
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: LwPlayers(
              playlistController: _playlistController,
              controlsBuilder: (context, controller, videoView, scope) {
                if (scope.isFullscreen) {
                  return FullscreenControls(
                    key: ObjectKey(controller),
                    controller: controller,
                    videoView: videoView,
                    playlistController: _playlistController,
                    onExitFullscreen: scope.exit,
                  );
                }
                return InlineControls(
                  key: ObjectKey(controller),
                  controller: controller,
                  videoView: videoView,
                  onEnterFullscreen: scope.enter,
                );
              },
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: ValueSelectorBuilder<PlaylistValue, (int, int)>(
              valueListenable: _playlistController,
              selector: (v) => (v.currentIndex, v.length),
              builder: (context, selected, _) {
                final (currentIndex, length) = selected;
                return SliverList.separated(
                  itemCount: length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final ep = _playlistController.episodes[index];
                    final isCurrent = index == currentIndex;
                    const activeColor = Color(0xFFFF6699);

                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: isCurrent
                          ? activeColor.withValues(alpha: 0.12)
                          : Colors.grey.withValues(alpha: 0.08),
                      leading: Icon(
                        isCurrent
                            ? Icons.play_circle_fill_rounded
                            : Icons.movie_outlined,
                        color: isCurrent ? activeColor : null,
                      ),
                      title: Text(
                        ep.title ?? '第 ${index + 1} 集',
                        style: TextStyle(
                          fontWeight: isCurrent ? FontWeight.bold : null,
                          color: isCurrent ? activeColor : null,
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
