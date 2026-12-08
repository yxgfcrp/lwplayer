import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

///锁屏按钮
class LockOverlay extends StatelessWidget {
  const LockOverlay({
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

/// 统一的渐隐渐显与点击穿透控制容器
class ControlFadeOverlay extends StatelessWidget {
  const ControlFadeOverlay({
    super.key,
    required this.visible,
    required this.child,
  });

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 220),
      child: IgnorePointer(ignoring: !visible, child: child),
    );
  }
}

/// 居中缓冲 / 初始化 Loading 指示器
class PlayerLoadingIndicator extends StatelessWidget {
  const PlayerLoadingIndicator({
    super.key,
    required this.controller,
    required this.accentColor,
    this.size = 28,
  });

  final PlayerController controller;
  final Color accentColor;

  final double size;

  @override
  Widget build(BuildContext context) {
    return ValueSelectorBuilder<PlayerValue, bool>(
      valueListenable: controller,
      selector: (v) => v.isBuffering || !v.isInitialized,
      builder: (_, isLoading, __) {
        if (!isLoading) return const SizedBox.shrink();
        return Center(
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.black54,
              shape: BoxShape.circle,
            ),
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: accentColor,
              strokeCap: StrokeCap.round,
            ),
          ),
        );
      },
    );
  }
}

/// 通用视频进度滑块（内置拖拽状态隔离与切集自动复位，小屏/全屏共用）
class PlayerProgressSlider extends StatefulWidget {
  const PlayerProgressSlider({
    super.key,
    required this.controller,
    required this.accentColor,
    this.trackHeight = 3.0,
    this.thumbRadius = 6.5,
    this.overlayRadius = 13.0,
    this.onDragStart,
    this.onDragEnd,
  });

  final PlayerController controller;
  final Color accentColor;
  final double trackHeight;
  final double thumbRadius;
  final double overlayRadius;
  final VoidCallback? onDragStart;
  final VoidCallback? onDragEnd;

  @override
  State<PlayerProgressSlider> createState() => _PlayerProgressSliderState();
}

class _PlayerProgressSliderState extends State<PlayerProgressSlider> {
  double? _draggingProgress;

  @override
  void didUpdateWidget(covariant PlayerProgressSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _draggingProgress = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueSelectorBuilder<PlayerValue, (Duration, Duration)>(
      valueListenable: widget.controller,
      selector: (v) => (v.position, v.duration),
      builder: (context, selected, _) {
        final (position, duration) = selected;
        final durationMs = duration.inMilliseconds;
        final posMs = position.inMilliseconds.clamp(
          0,
          durationMs > 0 ? durationMs : 1,
        );
        final progress =
            _draggingProgress ?? (durationMs > 0 ? posMs / durationMs : 0.0);

        return SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: widget.trackHeight,
            thumbShape: RoundSliderThumbShape(
              enabledThumbRadius: widget.thumbRadius,
            ),
            overlayShape: RoundSliderOverlayShape(
              overlayRadius: widget.overlayRadius,
            ),
            activeTrackColor: widget.accentColor,
            inactiveTrackColor: Colors.white30,
            thumbColor: Colors.white,
          ),
          child: Slider(
            value: progress.clamp(0.0, 1.0),
            onChangeStart: (_) => widget.onDragStart?.call(),
            onChanged: (v) => setState(() => _draggingProgress = v),
            onChangeEnd: (v) {
              widget.controller.seekTo(
                Duration(milliseconds: (v * durationMs).round()),
              );
              setState(() => _draggingProgress = null);
              widget.onDragEnd?.call();
            },
          ),
        );
      },
    );
  }
}

/// 通用圆角图标按钮
class ControlRoundIconButton extends StatelessWidget {
  const ControlRoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 20,
    this.padding = 10,
    this.iconColor = Colors.white,
    this.backgroundColor = Colors.black45,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double padding;
  final Color iconColor;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: size),
      ),
    );
  }
}

/// 通用圆角胶囊文字按钮（倍速 / 选集）
class ControlPillButton extends StatelessWidget {
  const ControlPillButton({
    super.key,
    required this.label,
    required this.accentColor,
    required this.onTap,
    this.isHighlighted = false,
  });

  final String label;
  final Color accentColor;
  final VoidCallback onTap;
  final bool isHighlighted;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isHighlighted
              ? accentColor.withValues(alpha: 0.25)
              : Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isHighlighted ? accentColor : Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// 播放器时间格式化（自动兼容超过 1 小时的视频）
String formatDuration(Duration d) {
  final hours = d.inHours;
  final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
}
