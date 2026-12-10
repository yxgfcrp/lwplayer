import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

import 'package:lw_player_example/widget/components/player_primitives.dart';

/// 小屏专属精简控制栏
class InlineControls extends StatefulWidget {
  const InlineControls({
    super.key,
    required this.controller,
    required this.videoView,
    required this.onEnterFullscreen,
    this.cover,
    this.accentColor = const Color(0xFFFF6699),
  });

  final PlayerController controller;
  final Widget videoView;
  final VoidCallback onEnterFullscreen;

  final Widget? cover;
  final Color accentColor;

  @override
  State<InlineControls> createState() => _InlineControlsState();
}

class _InlineControlsState extends State<InlineControls> {
  bool _showControls = false;
  Timer? _hideTimer;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && widget.controller.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _restartHideTimer();
    } else {
      _hideTimer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggleControls,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.videoView,
          if (widget.cover != null) _buildCoverOverlay(),
          PlayerLoadingIndicator(
            controller: widget.controller,
            accentColor: widget.accentColor,
            size: 26,
          ),
          ControlFadeOverlay(
            visible: _showControls,
            child: Stack(
              children: [
                Center(child: _buildCenterPlayButton()),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _buildBottomBar(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverOverlay() {
    return ValueSelectorBuilder<PlayerValue, bool>(
      valueListenable: widget.controller,
      selector: (v) =>
          !v.isInitialized || (!v.isPlaying && v.position == Duration.zero),
      builder: (_, showCover, child) {
        if (!showCover) return const SizedBox.shrink();
        return Positioned.fill(child: child!);
      },
      child: widget.cover,
    );
  }

  Widget _buildCenterPlayButton() {
    return ValueSelectorBuilder<PlayerValue, (bool, bool)>(
      valueListenable: widget.controller,
      selector: (v) => (v.isPlaying, v.isBuffering || !v.isInitialized),
      builder: (_, selected, __) {
        final (isPlaying, isLoading) = selected;
        if (isLoading) return const SizedBox.shrink();
        return ControlRoundIconButton(
          size: 32,
          icon: isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          onTap: () {
            widget.controller.playOrPause();
            _restartHideTimer();
          },
        );
      },
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 18, 6, 4),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Colors.black87, Colors.transparent],
        ),
      ),
      child: Row(
        children: [
          ValueSelectorBuilder<PlayerValue, Duration>(
            valueListenable: widget.controller,
            selector: (v) => v.position,
            builder: (_, pos, __) => Text(
              formatDuration(pos),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            child: PlayerProgressSlider(
              controller: widget.controller,
              accentColor: widget.accentColor,
              trackHeight: 2.5,
              thumbRadius: 6,
              overlayRadius: 12,
              onDragStart: () => _hideTimer?.cancel(),
              onDragEnd: _restartHideTimer,
            ),
          ),
          ValueSelectorBuilder<PlayerValue, Duration>(
            valueListenable: widget.controller,
            selector: (v) => v.duration,
            builder: (_, dur, __) => Text(
              formatDuration(dur),
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 4),
          ControlRoundIconButton(
            icon: Icons.fullscreen_rounded,
            size: 22,
            padding: 8,
            backgroundColor: Colors.transparent,
            onTap: widget.onEnterFullscreen,
          ),
        ],
      ),
    );
  }
}
