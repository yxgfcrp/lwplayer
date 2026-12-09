import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';
import 'package:lw_player_example/player_options.dart';

class MultiPlayerDemo extends StatefulWidget {
  const MultiPlayerDemo({super.key});

  @override
  State<MultiPlayerDemo> createState() => _MultiPlayerDemoState();
}

class _MultiPlayerDemoState extends State<MultiPlayerDemo> {
  late final PlayerController _player1 = PlayerController(
    PlayerDataSource.network('https://sf1-cdn-tos.huoshanstatic.com/obj/media-fe/xgplayer_doc_video/hls/xgplayer-demo.m3u8'),
    options: PlayerOptions.vod(),
  );

  late final PlayerController _player2 = PlayerController(
    PlayerDataSource.network('https://qiniu-web-assets.dcloud.net.cn/unidoc/zh/uni-app-video-courses.mp4'),
    options: PlayerOptions.vod(),
  );

  @override
  void initState() {
    super.initState();
    _player1.initialize();
    _player2.initialize();
  }

  @override
  void dispose() {
    _player1.dispose();
    _player2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('多播放器同时播放')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            LwPlayer(_player1),
            const SizedBox(height: 12),
            LwPlayer(_player2),
            const SizedBox(height: 16),


            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: () {
                    _player1.play();
                    _player2.play();
                  },
                  child: const Text('同时播放'),
                ),
                ElevatedButton(
                  onPressed: () {
                    _player1.pause();
                    _player2.pause();
                  },
                  child: const Text('同时暂停'),
                ),
                OutlinedButton(
                  onPressed: _player1.play,
                  child: const Text('播放 1'),
                ),
                OutlinedButton(
                  onPressed: _player1.pause,
                  child: const Text('暂停 1'),
                ),
                OutlinedButton(
                  onPressed: _player2.play,
                  child: const Text('播放 2'),
                ),
                OutlinedButton(
                  onPressed: _player2.pause,
                  child: const Text('暂停 2'),
                ),
                OutlinedButton(
                  onPressed: () {
                    _player1.setVolume(1.0);
                    _player2.setVolume(0.0);
                  },
                  child: const Text('仅 1 发声'),
                ),
                OutlinedButton(
                  onPressed: () {
                    _player1.setVolume(0.0);
                    _player2.setVolume(1.0);
                  },
                  child: const Text('仅 2 发声'),
                ),
                OutlinedButton(
                  onPressed: () {
                    _player1.setVolume(1.0);
                    _player2.setVolume(1.0);
                  },
                  child: const Text('同时发声'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
