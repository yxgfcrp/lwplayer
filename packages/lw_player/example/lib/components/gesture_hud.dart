import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

import 'package:lw_player_example/components/player_primitives.dart';

enum _GestureType { none, seek, brightness, volume }

@immutable
class _GestureHudState {
  const _GestureHudState({
    this.type = _GestureType.none,
    this.isLongPressSpeed = false,
    this.icon = Icons.fast_forward_rounded,
    this.label = '',
    this.ratio = 0.0,
  });

  final _GestureType type;
  final bool isLongPressSpeed;
  final IconData icon;
  final String label;
  final double ratio;
}

/// 全屏手势与 HUD 提示层（局部 ValueNotifier 驱动，滑动 0 整树重绘）
class FullscreenGestureLayer extends StatefulWidget {
  const FullscreenGestureLayer({
    super.key,
    required this.controller,
    required this.accentColor,
    required this.isLocked,
    required this.isDrawerOpen,
    required this.onTap,
    required this.onDoubleTap,
    required this.child,
  });

  final PlayerController controller;
  final Color accentColor;
  final bool isLocked;
  final bool isDrawerOpen;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;
  final Widget child;

  @override
  State<FullscreenGestureLayer> createState() => _FullscreenGestureLayerState();
}

class _FullscreenGestureLayerState extends State<FullscreenGestureLayer> {
  final  _hudNotifier = ValueNotifier(const _GestureHudState());

  _GestureType _activeType = _GestureType.none;
  double _dx = 0;
  double _dy = 0;
  bool _isLeftZone = true;
  Duration _startPos = Duration.zero;
  Duration _targetPos = Duration.zero;
  double _brightness = 0.6;
  double _startValue = 0.6;
  double _originSpeed = 1.0;

  @override
  void didUpdateWidget(covariant FullscreenGestureLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _resetGesture();
    }
  }

  @override
  void dispose() {
    _hudNotifier.dispose();
    super.dispose();
  }

  void _resetGesture() {
    _activeType = _GestureType.none;
    _hudNotifier.value = const _GestureHudState();
  }

  void _onLongPressStart() {
    if (widget.isLocked ||
        widget.isDrawerOpen ||
        !widget.controller.value.isPlaying) {
      return;
    }
    _originSpeed = widget.controller.value.playbackSpeed;
    widget.controller.setPlaybackSpeed(2.0);
    _hudNotifier.value = const _GestureHudState(isLongPressSpeed: true);
  }

  void _onLongPressEnd() {
    if (!_hudNotifier.value.isLongPressSpeed) return;
    widget.controller.setPlaybackSpeed(_originSpeed);
    _resetGesture();
  }

  void _onPanStart(DragStartDetails details, Size size) {
    if (widget.isLocked || widget.isDrawerOpen) return;
    _activeType = _GestureType.none;
    _dx = 0;
    _dy = 0;
    _isLeftZone = details.localPosition.dx < size.width / 2;
  }

  void _onPanUpdate(DragUpdateDetails details, Size size) {
    if (widget.isLocked || widget.isDrawerOpen) return;
    _dx += details.delta.dx;
    _dy += details.delta.dy;

    if (_activeType == _GestureType.none) {
      if (_dx.abs() < 10 && _dy.abs() < 10) return;
      if (_dx.abs() >= _dy.abs()) {
        _activeType = _GestureType.seek;
        _startPos = widget.controller.value.position;
        _targetPos = _startPos;
      } else if (_isLeftZone) {
        _activeType = _GestureType.brightness;
        _startValue = _brightness;
      } else {
        _activeType = _GestureType.volume;
        _startValue = widget.controller.value.volume;
      }
    }

    switch (_activeType) {
      case _GestureType.seek:
        final totalMs = widget.controller.value.duration.inMilliseconds;
        final offsetMs = ((_dx / size.width) * 90000).round();
        _targetPos = Duration(
          milliseconds: (_startPos.inMilliseconds + offsetMs).clamp(0, totalMs),
        );
        _hudNotifier.value = _GestureHudState(
          type: _GestureType.seek,
          icon: _targetPos >= _startPos
              ? Icons.fast_forward_rounded
              : Icons.fast_rewind_rounded,
          label:
          '${formatPlayerDuration(_targetPos)} / ${formatPlayerDuration(widget.controller.value.duration)}',
          ratio: totalMs > 0
              ? (_targetPos.inMilliseconds / totalMs).clamp(0.0, 1.0)
              : 0.0,
        );
      case _GestureType.brightness:
        _brightness = (_startValue - _dy / (size.height * 0.7)).clamp(0.0, 1.0);
        _hudNotifier.value = _GestureHudState(
          type: _GestureType.brightness,
          icon: Icons.brightness_6_rounded,
          label: '${(_brightness * 100).round()}%',
          ratio: _brightness,
        );
      case _GestureType.volume:
        final vol = (_startValue - _dy / (size.height * 0.7)).clamp(0.0, 1.0);
        widget.controller.setVolume(vol);
        _hudNotifier.value = _GestureHudState(
          type: _GestureType.volume,
          icon: vol == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
          label: '${(vol * 100).round()}%',
          ratio: vol,
        );
      case _GestureType.none:
        break;
    }
  }

  void _onPanEnd() {
    if (_activeType == _GestureType.seek) {
      widget.controller.seekTo(_targetPos);
    }
    _resetGesture();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onDoubleTap: widget.isLocked ? null : widget.onDoubleTap,
          onLongPressStart: (_) => _onLongPressStart(),
          onLongPressEnd: (_) => _onLongPressEnd(),
          onPanStart: (d) => _onPanStart(d, size),
          onPanUpdate: (d) => _onPanUpdate(d, size),
          onPanEnd: (_) => _onPanEnd(),
          child: Stack(
            fit: StackFit.expand,
            children: [
              widget.child,
              ValueListenableBuilder<_GestureHudState>(
                valueListenable: _hudNotifier,
                builder: (_, hud, __) {
                  if (hud.isLongPressSpeed) {
                    return Positioned(
                      top: 28,
                      left: 0,
                      right: 0,
                      child: SafeArea(
                        bottom: false,
                        child: Center(
                          child: _SpeedPillHud(accentColor: widget.accentColor),
                        ),
                      ),
                    );
                  }
                  if (hud.type != _GestureType.none) {
                    return Center(
                      child: _CenterGestureHud(
                        hud: hud,
                        accentColor: widget.accentColor,
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SpeedPillHud extends StatelessWidget {
  const _SpeedPillHud({required this.accentColor});

  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.fast_forward_rounded, color: accentColor, size: 18),
          const SizedBox(width: 6),
          const Text(
            '2.0x 倍速播放中',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _CenterGestureHud extends StatelessWidget {
  const _CenterGestureHud({required this.hud, required this.accentColor});

  final _GestureHudState hud;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 176,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(hud.icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(
                hud.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: hud.ratio,
              minHeight: 3.5,
              backgroundColor: Colors.white24,
              valueColor: AlwaysStoppedAnimation(accentColor),
            ),
          ),
        ],
      ),
    );
  }
}
