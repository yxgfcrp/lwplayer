import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

import 'package:lw_player_example/components/player_primitives.dart';

/// 全屏左侧锁屏按钮
class FullscreenLockOverlay extends StatelessWidget {
  const FullscreenLockOverlay({
    super.key,
    required this.visible,
    required this.isLocked,
    required this.accentColor,
    required this.onToggle,
  });

  final bool visible;
  final bool isLocked;
  final Color accentColor;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 24,
      top: 0,
      bottom: 0,
      child: SafeArea(
        right: false,
        child: Center(
          child: ControlFadeOverlay(
            visible: visible,
            child: ControlRoundIconButton(
              icon: isLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
              iconColor: isLocked ? accentColor : Colors.white,
              onTap: onToggle,
            ),
          ),
        ),
      ),
    );
  }
}

/// 全屏顶部返回栏与标题
class FullscreenTopBar extends StatelessWidget {
  const FullscreenTopBar({
    super.key,
    required this.visible,
    required this.controller,
    required this.onExitFullscreen,
  });

  final bool visible;
  final PlayerController controller;
  final VoidCallback onExitFullscreen;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: ControlFadeOverlay(
        visible: visible,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 20, 20),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black87, Colors.transparent],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                ControlRoundIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  size: 18,
                  backgroundColor: Colors.transparent,
                  onTap: onExitFullscreen,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    controller.dataSource.title ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 全屏底部进度条与功能操作栏
class FullscreenBottomBar extends StatelessWidget {
  const FullscreenBottomBar({
    super.key,
    required this.visible,
    required this.controller,
    required this.playlistController,
    required this.accentColor,
    required this.onInteractionStart,
    required this.onInteractionEnd,
    required this.onOpenSpeedDrawer,
    required this.onOpenEpisodeDrawer,
    required this.onExitFullscreen,
  });

  final bool visible;
  final PlayerController controller;
  final PlaylistController? playlistController;
  final Color accentColor;
  final VoidCallback onInteractionStart;
  final VoidCallback onInteractionEnd;
  final VoidCallback onOpenSpeedDrawer;
  final VoidCallback onOpenEpisodeDrawer;
  final VoidCallback onExitFullscreen;

  @override
  Widget build(BuildContext context) {
    final playlist = playlistController;
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: ControlFadeOverlay(
        visible: visible,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Colors.black87, Colors.transparent],
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PlayerProgressSlider(
                  controller: controller,
                  accentColor: accentColor,
                  onDragStart: onInteractionStart,
                  onDragEnd: onInteractionEnd,
                ),
                Row(
                  children: [
                    _buildPlayPauseButton(),
                    if (playlist != null) _buildNextButton(playlist),
                    const SizedBox(width: 6),
                    _buildTimeLabel(),
                    const Spacer(),
                    _buildSpeedButton(),
                    if (playlist != null) ...[
                      const SizedBox(width: 8),
                      ControlPillButton(
                        label: '选集',
                        accentColor: accentColor,
                        onTap: onOpenEpisodeDrawer,
                      ),
                    ],
                    const SizedBox(width: 8),
                    ControlRoundIconButton(
                      icon: Icons.fullscreen_exit_rounded,
                      size: 22,
                      backgroundColor: Colors.transparent,
                      onTap: onExitFullscreen,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlayPauseButton() {
    return ValueSelectorBuilder<PlayerValue, bool>(
      valueListenable: controller,
      selector: (v) => v.isPlaying,
      builder: (_, isPlaying, __) {
        return ControlRoundIconButton(
          icon: isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          size: 26,
          backgroundColor: Colors.transparent,
          onTap: () {
            controller.playOrPause();
            onInteractionEnd();
          },
        );
      },
    );
  }

  Widget _buildNextButton(PlaylistController playlist) {
    return ValueSelectorBuilder<PlaylistValue, bool>(
      valueListenable: playlist,
      selector: (v) => v.hasNext,
      builder: (_, hasNext, __) {
        if (!hasNext) return const SizedBox.shrink();
        return ControlRoundIconButton(
          icon: Icons.skip_next_rounded,
          size: 24,
          backgroundColor: Colors.transparent,
          onTap: () {
            playlist.next();
            onInteractionEnd();
          },
        );
      },
    );
  }

  Widget _buildTimeLabel() {
    return ValueSelectorBuilder<PlayerValue, (Duration, Duration)>(
      valueListenable: controller,
      selector: (v) => (v.position, v.duration),
      builder: (_, selected, __) {
        final (position, duration) = selected;
        return Text(
          '${formatPlayerDuration(position)} / ${formatPlayerDuration(duration)}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        );
      },
    );
  }

  Widget _buildSpeedButton() {
    return ValueSelectorBuilder<PlayerValue, double>(
      valueListenable: controller,
      selector: (v) => v.playbackSpeed,
      builder: (_, speed, __) {
        return ControlPillButton(
          label: speed == 1.0 ? '倍速' : '${speed}x',
          accentColor: accentColor,
          isHighlighted: speed != 1.0,
          onTap: onOpenSpeedDrawer,
        );
      },
    );
  }
}
