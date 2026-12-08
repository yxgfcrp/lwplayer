import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

import 'package:lw_player_example/components/fullscreen_bars.dart';
import 'package:lw_player_example/components/gesture_hud.dart';
import 'package:lw_player_example/components/player_primitives.dart';
import 'package:lw_player_example/components/side_drawer.dart';

/// 全屏控制界面
class FullscreenControls extends StatefulWidget {
  const FullscreenControls({
    super.key,
    required this.controller,
    required this.videoView,
    required this.onExitFullscreen,
    this.playlistController,
    this.accentColor = const Color(0xFFFF6699),
  });

  final PlayerController controller;
  final Widget videoView;
  final VoidCallback onExitFullscreen;
  final PlaylistController? playlistController;
  final Color accentColor;

  @override
  State<FullscreenControls> createState() => _FullscreenControlsState();
}

class _FullscreenControlsState extends State<FullscreenControls> {
  static const Duration _autoHideDelay = Duration(seconds: 4);

  bool _showControls = false;
  bool _isLocked = false;

  Timer? _hideTimer;
  FullscreenDrawerType _drawerType = FullscreenDrawerType.none;
  @override
  void didUpdateWidget(covariant FullscreenControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller && _showControls) {
      _restartHideTimer();
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_autoHideDelay, () {
      if (!mounted) return;
      if (widget.controller.value.isPlaying &&
          _drawerType == FullscreenDrawerType.none) {
        setState(() => _showControls = false);
      }
    });
  }

  void _cancelHideTimer() => _hideTimer?.cancel();

  void _handleScreenTap() {
    if (_drawerType != FullscreenDrawerType.none) {
      setState(() => _drawerType = FullscreenDrawerType.none);
      _restartHideTimer();
      return;
    }
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _restartHideTimer();
    } else {
      _cancelHideTimer();
    }
  }

  void _toggleLock() {
    setState(() {
      _isLocked = !_isLocked;
      if (_isLocked) _drawerType = FullscreenDrawerType.none;
    });
    _restartHideTimer();
  }

  void _openDrawer(FullscreenDrawerType type) {
    _cancelHideTimer();
    setState(() {
      _drawerType = type;
      _showControls = false;
    });
  }

  void _closeDrawer() {
    setState(() => _drawerType = FullscreenDrawerType.none);
  }

  @override
  Widget build(BuildContext context) {
    return FullscreenGestureLayer(
      controller: widget.controller,
      accentColor: widget.accentColor,
      isLocked: _isLocked,
      isDrawerOpen: _drawerType != FullscreenDrawerType.none,
      onTap: _handleScreenTap,
      onDoubleTap: () {
        widget.controller.playOrPause();
        if (_showControls) _restartHideTimer();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.videoView,
          PlayerLoadingIndicator(
            controller: widget.controller,
            accentColor: widget.accentColor,
          ),
          FullscreenLockOverlay(
            visible: _showControls,
            isLocked: _isLocked,
            accentColor: widget.accentColor,
            onToggle: _toggleLock,
          ),
          if (!_isLocked) ...[
            FullscreenTopBar(
              visible: _showControls,
              controller: widget.controller,
              onExitFullscreen: widget.onExitFullscreen,
            ),
            FullscreenBottomBar(
              visible: _showControls,
              controller: widget.controller,
              playlistController: widget.playlistController,
              accentColor: widget.accentColor,
              onInteractionStart: _cancelHideTimer,
              onInteractionEnd: _restartHideTimer,
              onOpenSpeedDrawer: () => _openDrawer(FullscreenDrawerType.speed),
              onOpenEpisodeDrawer: () =>
                  _openDrawer(FullscreenDrawerType.episodes),
              onExitFullscreen: widget.onExitFullscreen,
            ),
          ],
          if (_drawerType != FullscreenDrawerType.none)
            FullscreenSideDrawer(
              type: _drawerType,
              controller: widget.controller,
              playlistController: widget.playlistController,
              accentColor: widget.accentColor,
              onClose: _closeDrawer,
            ),
        ],
      ),
    );
  }
}
