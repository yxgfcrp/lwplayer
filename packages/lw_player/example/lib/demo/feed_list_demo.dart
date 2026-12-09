import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';
import 'package:lw_player_example/player_options.dart';
import 'package:lw_player_example/widget/controls/fullscreen_controls.dart';
import 'package:lw_player_example/widget/controls/inline_controls.dart';
import 'package:scroll_spy/scroll_spy.dart';

//列表第一个完全可见自动播放 scroll_spy 实现   https://pub.dev/packages/scroll_spy
class FeedListDemo extends StatefulWidget {
  const FeedListDemo({super.key});

  @override
  State<FeedListDemo> createState() => _FeedListDemoState();
}

class _FeedListDemoState extends State<FeedListDemo> {
  static const List<(String title, String url)> _items = [
    (
      '西瓜播放器官方 720P 演示流',
      'https://sf1-cdn-tos.huoshanstatic.com/obj/media-fe/xgplayer_doc_video/hls/xgplayer-demo.m3u8',
    ),
    (
      '开发课程高清演示视频',
      'https://qiniu-web-assets.dcloud.net.cn/unidoc/zh/uni-app-video-courses.mp4',
    ),
    (
      '新闻资讯高清测试流 A',
      'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209105011F0zPoYzHry.mp4',
    ),
    (
      '开发课程高清演示视频',
      'https://qiniu-web-assets.dcloud.net.cn/unidoc/zh/uni-app-video-courses.mp4',
    ),
    (
      '西瓜播放器官方 720P 演示流',
      'https://sf1-cdn-tos.huoshanstatic.com/obj/media-fe/xgplayer_doc_video/hls/xgplayer-demo.m3u8',
    ),
    (
      '开发课程高清演示视频',
      'https://qiniu-web-assets.dcloud.net.cn/unidoc/zh/uni-app-video-courses.mp4',
    ),
    (
      '新闻资讯高清测试流 A',
      'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209105011F0zPoYzHry.mp4',
    ),
    (
      '新闻资讯高清测试流 A',
      'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209105011F0zPoYzHry.mp4',
    ),
    (
      '开发课程高清演示视频',
      'https://qiniu-web-assets.dcloud.net.cn/unidoc/zh/uni-app-video-courses.mp4',
    ),
    (
      '西瓜播放器官方 720P 演示流',
      'https://sf1-cdn-tos.huoshanstatic.com/obj/media-fe/xgplayer_doc_video/hls/xgplayer-demo.m3u8',
    ),
    (
      '开发课程高清演示视频',
      'https://qiniu-web-assets.dcloud.net.cn/unidoc/zh/uni-app-video-courses.mp4',
    ),
    (
      '新闻资讯高清测试流 A',
      'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209105011F0zPoYzHry.mp4',
    ),
    (
      '新闻资讯高清测试流 B',
      'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209104902N3v5Vpxuvb.mp4',
    ),
    (
      '新闻资讯高清测试流 B',
      'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209104902N3v5Vpxuvb.mp4',
    ),
    (
      '新闻资讯高清测试流 A',
      'https://stream7.iqilu.com/10339/upload_transcode/202002/09/20200209105011F0zPoYzHry.mp4',
    ),
  ];

  static const double _videoHeight = 200;
  static const double _listPadding = 12;
  static const double _itemGap = 16;

  final ScrollSpyController<int> _spyController = ScrollSpyController<int>();
  final ScrollSpyUpdatePolicy _updatePolicy = ScrollSpyUpdatePolicy.onScrollEnd(
    debounce: const Duration(milliseconds: 120),
  );

  final ValueNotifier<(int, PlayerController?)> _activeState = ValueNotifier((
    -1,
    null,
  ));

  int _requestId = 0;

  @override
  void dispose() {
    _spyController.dispose();
    _activeState.value.$2?.dispose();
    _activeState.dispose();

    super.dispose();
  }

  Future<void> _playAt(int index) async {
    final (currentIndex, oldController) = _activeState.value;
    if (currentIndex == index && oldController != null) return;

    final requestId = ++_requestId;

    final nextController = PlayerController(
      PlayerDataSource.network(_items[index].$2, title: _items[index].$1),
      options: PlayerOptions.vod(),
      autoPlay: true,
    );

    try {
      await nextController.initialize();
    } catch (_) {
      await nextController.dispose();
      return;
    }

    if (!mounted || requestId != _requestId) {
      await nextController.dispose();
      return;
    }

    _activeState.value = (index, nextController);

    if (oldController != null) {
      unawaited(oldController.dispose().catchError((_) {}));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('列表自动播放')),
      body: ScrollSpyPrimaryListener<int>(
        controller: _spyController,
        onChanged: (previousId, currentId) {
          if (currentId == null) return;
          _playAt(currentId);
        },
        child: ScrollSpyListView<int>.separated(
          controller: _spyController,
          padding: const EdgeInsets.all(_listPadding),
          // 检测区域精确对应列表内边距后的可视窗口
          region: ScrollSpyRegion.custom(
            anchor: const ScrollSpyAnchor.fraction(0.0),
            evaluator: (input) {
              // item 的起始边（顶部）是否已经越过锚点位置
              final focused = input.itemMainAxisStart >= input.anchorOffsetPx;
              return ScrollSpyRegionResult(
                isFocused: focused,
                focusProgress: focused ? 1.0 : 0.0,
                overlapFraction: focused ? 1.0 : 0.0,
              );
            },
          ),
          //  核心规则：只要完全可见（>= 98% 容差），选列表最靠前的那一个
          policy: ScrollSpyPolicy<int>.custom(
            compare: (a, b) {
              // 200px 高度下，>= 0.98 等价于允许上下有浮点误差
              final aFull = a.visibleFraction >= 0.98;
              final bFull = b.visibleFraction >= 0.98;

              if (aFull != bFull) {
                return aFull ? -1 : 1; // 完全可见的排在最前
              }
              if (aFull && bFull) {
                return a.id.compareTo(b.id); // 多个完全可见时，永远取第一个
              }
              // 兜底：若当前屏幕没有任何视频完全可见，选可见比例最大的
              return b.visibleFraction.compareTo(a.visibleFraction);
            },
          ),
          updatePolicy: _updatePolicy,
          itemCount: _items.length,
          separatorBuilder: (_, _) => const SizedBox(height: _itemGap),
          itemBuilder: (context, index) {
            final (title, _) = _items[index];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                //  仅将 ScrollSpyItemLite 包裹纯视频区域，确保 visibleFraction 精确代表视频画面全显
                ScrollSpyItemLite<int>(
                  id: index,
                  builder: (context, isPrimary, isFocused, child) {
                    return SizedBox(
                      height: _videoHeight,
                      width: double.infinity,
                      child:
                          ValueSelectorBuilder<
                            (int, PlayerController?),
                            PlayerController?
                          >(
                            valueListenable: _activeState,
                            selector: (state) =>
                                state.$1 == index ? state.$2 : null,
                            builder: (context, controller, _) {
                              if (controller == null) {
                                return GestureDetector(
                                  onTap: () => _playAt(index),
                                  child: const ColoredBox(
                                    color: Colors.black,
                                    child: Center(
                                      child: Icon(
                                        Icons.play_circle_outline_rounded,
                                        color: Colors.white60,
                                        size: 48,
                                      ),
                                    ),
                                  ),
                                );
                              }

                              return LwPlayer(
                                controller,
                                key: ObjectKey(controller),
                                height: _videoHeight,
                                controlsBuilder:
                                    (context, ctrl, videoView, scope) {
                                      if (scope.isFullscreen) {
                                        return FullscreenControls(
                                          key: ObjectKey(ctrl),
                                          controller: ctrl,
                                          videoView: videoView,
                                          onExitFullscreen: scope.exit,
                                        );
                                      }
                                      return InlineControls(
                                        key: ObjectKey(ctrl),
                                        controller: ctrl,
                                        videoView: videoView,
                                        onEnterFullscreen: scope.enter,
                                      );
                                    },
                              );
                            },
                          ),
                    );
                  },
                ),
                const SizedBox(height: 6),
                Text(title, style: const TextStyle(fontSize: 14)),
              ],
            );
          },
        ),
      ),
    );
  }
}
