import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';
import 'package:lw_player_example/widget/components/player_primitives.dart';

class ShortVideoItem {
  const ShortVideoItem({
    required this.videoId,
    required this.author,
    required this.desc,
  });

  final String videoId;
  final String author;
  final String desc;
}

/// 精简版抖音风格 Feed 流 Demo（单实例按需加载，滑走即销毁） 这只是demo 不可用于线上环境
class FeedVideoPage extends StatefulWidget {
  const FeedVideoPage({super.key});

  @override
  State<FeedVideoPage> createState() => _FeedVideoPageState();
}

class _FeedVideoPageState extends State<FeedVideoPage> {
  final PageController _pageController = PageController();
  final ValueNotifier<({int index, PlayerController controller})?> _activePage =
      ValueNotifier(null);

  static const _videos = [
    ShortVideoItem(
      videoId: 'vid_1001',
      author: '@老王播放器',
      desc: '单实例按需加载，不预缓存上下条，内存占用最低',
    ),
    ShortVideoItem(
      videoId: 'vid_1002',
      author: '@老王播放器2',
      desc: '滑到本页才请求接口获取播放地址并开播',
    ),
    ShortVideoItem(
      videoId: 'vid_1003',
      author: '@老王播放器3',
      desc: '滑走即刻销毁解码器，支持点击暂停与进度条拖拽',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _activatePage(0);
  }

  Future<String> _mockFetchPlayUrl(String videoId) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    const mockUrls = {
      'vid_1001': 'https://sf1-cdn-tos.huoshanstatic.com/obj/media-fe/xgplayer_doc_video/hls/xgplayer-demo.m3u8',
      'vid_1002': 'https://qiniu-web-assets.dcloud.net.cn/unidoc/zh/uni-app-video-courses.mp4',
      'vid_1003': 'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209105011F0zPoYzHry.mp4',
    };
    return mockUrls[videoId]!;
  }

  void _onScrollEnd(ScrollEndNotification notification) {
    if (notification.depth != 0 || !_pageController.hasClients) return;
    final targetIndex = (_pageController.page?.round() ?? 0).clamp(
      0,
      _videos.length - 1,
    );
    if (_activePage.value?.index == targetIndex) return;
    _activatePage(targetIndex);
  }

  Future<void> _activatePage(int index) async {
    _activePage.value?.controller.dispose();

    final controller = PlayerController(autoPlay: true)..setLooping(true);
    _activePage.value = (index: index, controller: controller);

    try {
      final url = await _mockFetchPlayUrl(_videos[index].videoId);
      if (!mounted || !identical(_activePage.value?.controller, controller)) {
        return;
      }
      await controller.open(PlayerDataSource.network(url));
    } catch (_) {}
  }

  @override
  void dispose() {
    _pageController.dispose();
    _activePage.value?.controller.dispose();
    _activePage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          NotificationListener<ScrollEndNotification>(
            onNotification: (n) {
              _onScrollEnd(n);
              return false;
            },
            child: PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              itemCount: _videos.length,
              itemBuilder: (context, index) => _buildPageItem(index),
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 12,
            child: IconButton(
              icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageItem(int index) {
    final item = _videos[index];
    return ValueListenableBuilder(
      valueListenable: _activePage,
      builder: (context, active, _) {
        final controller = active?.index == index ? active!.controller : null;
        if (controller == null) return _buildCoverPlaceholder(index);

        return LwPlayer(
          controller,
          height: double.infinity,
          controlsBuilder: (context, player, surface, scope) =>
              _buildTikTokControls(
                player,
                surface,
                item,
                () => _activatePage(index),
              ),
        );
      },
    );
  }

  Widget _buildTikTokControls(
    PlayerController player,
    Widget surface,
    ShortVideoItem item,
    VoidCallback onRetry,
  ) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: player.playOrPause,
      child: Stack(
        fit: StackFit.expand,
        children: [
          surface,

          PlayerLoadingIndicator(
            controller: player,
            accentColor: Colors.white70,
            size: 32,
          ),

          ValueSelectorBuilder<PlayerValue, (bool, bool, bool)>(
            valueListenable: player,
            selector: (v) => (v.isInitialized, v.isPlaying, v.hasError),
            builder: (_, state, __) {
              final (isInit, isPlaying, hasError) = state;
              if (hasError) {
                return Center(
                  child: ElevatedButton(
                    onPressed: onRetry,
                    child: const Text('加载失败，点击重试'),
                  ),
                );
              }
              if (isInit && !isPlaying) {
                return Center(
                  child: Icon(
                    Icons.play_arrow_rounded,
                    size: 76,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),

          Positioned(
            left: 16,
            right: 80,
            bottom: 28,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.author,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.desc,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ],
            ),
          ),

          Positioned(
            left: 0,
            right: 0,
            bottom: 4,
            child: PlayerProgressSlider(
              controller: player,
              accentColor: Colors.white,
              trackHeight: 2.0,
              thumbRadius: 5.0,
              overlayRadius: 10.0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverPlaceholder(int index) {
    const gradients = [
      [Color(0xFF1A2980), Color(0xFF26D0CE)],
      [Color(0xFF42275A), Color(0xFF734B6D)],
      [Color(0xFF0F2027), Color(0xFF2C5364)],
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradients[index % gradients.length],
        ),
      ),
    );
  }
}
