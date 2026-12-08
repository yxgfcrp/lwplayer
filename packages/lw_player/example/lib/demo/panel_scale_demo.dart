import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';
import 'package:lw_player_example/player_options.dart';
import 'package:lw_player_example/widget/controls/inline_controls.dart';

class VideoWithPanelScale extends StatefulWidget {
  const VideoWithPanelScale({
    super.key,
    required this.controller,
    required this.videoView,
    required this.onExitFullscreen,
  });

  final PlayerController controller;
  final Widget videoView;
  final VoidCallback onExitFullscreen;

  @override
  State<VideoWithPanelScale> createState() => _VideoWithPanelScaleState();
}

class _VideoWithPanelScaleState extends State<VideoWithPanelScale> {
  bool _isPanelOpen = false;

  static const Duration _animDuration = Duration(milliseconds: 260);
  static const Curve _animCurve = Curves.easeOutCubic;

  void _setPanelOpen(bool open) {
    if (_isPanelOpen != open) {
      setState(() => _isPanelOpen = open);
    }
  }

  @override
  Widget build(BuildContext context) {
    final panelWidth = (MediaQuery.sizeOf(context).width * 0.38).clamp(
      280.0,
      400.0,
    );

    return PopScope(
      canPop: !_isPanelOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isPanelOpen) _setPanelOpen(false);
      },
      child: ColoredBox(
        color: Colors.black,
        child: Row(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(child: widget.videoView),
                  IgnorePointer(
                    ignoring: _isPanelOpen,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: _isPanelOpen ? 0.0 : 1.0,
                      child: SafeArea(
                        child: Stack(
                          children: [
                            Positioned(
                              top: 12,
                              left: 12,
                              child: IconButton(
                                icon: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                onPressed: widget.onExitFullscreen,
                              ),
                            ),
                            Positioned(
                              right: 20,
                              bottom: 20,
                              child: FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white12,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => _setPanelOpen(true),
                                child: const Text('展开面板'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  if (_isPanelOpen)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _setPanelOpen(false),
                      child: const SizedBox.expand(),
                    ),
                ],
              ),
            ),


            AnimatedContainer(
              duration: _animDuration,
              curve: _animCurve,
              width: _isPanelOpen ? panelWidth : 0,
              color: const Color(0xFF1A1A1A),
              child: OverflowBox(
                minWidth: panelWidth,
                maxWidth: panelWidth,
                alignment: Alignment.topLeft,
                child: const Center(
                  child: Text(
                    '假面板内容\n（点击左侧视频收起）',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, height: 1.6),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PanelScaleDemo extends StatefulWidget {
  const PanelScaleDemo({super.key});

  @override
  State<PanelScaleDemo> createState() => _PanelScaleDemoState();
}

class _PanelScaleDemoState extends State<PanelScaleDemo> {
  late final PlayerController _controller = PlayerController(
    options: PlayerOptions.vod(),
    PlayerDataSource.network(
      'https://sf1-cdn-tos.huoshanstatic.com/obj/media-fe/xgplayer_doc_video/hls/xgplayer-demo.m3u8',
      title: '演示视频',
    ),
  );

  @override
  void initState() {
    super.initState();
    _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('LwPlayer视频缩放面板')),
      body: Column(
        children: [
          LwPlayer(
            _controller,
            height: 250,
            controlsBuilder: (context, controller, videoView, scope) {
              if (scope.isFullscreen) {
                return VideoWithPanelScale(
                  controller: controller,
                  videoView: videoView,
                  onExitFullscreen: scope.exit,
                );
              }
              return InlineControls(
                controller: controller,
                videoView: videoView,
                onEnterFullscreen: scope.enter,
              );
            },
          ),
        ],
      ),
    );
  }
}
