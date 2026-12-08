import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

enum SideDrawerType { none, speed, episodes }

/// 播放器侧边圆角抽屉（支持倍速切换 & 选集）
class SideDrawer extends StatelessWidget {
  const SideDrawer({
    super.key,
    required this.type,
    required this.controller,
    required this.playlistController,
    required this.accentColor,
    required this.onClose,
    this.width = 280,
  });

  static const List<double> _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  final SideDrawerType type;
  final PlayerController controller;
  final PlaylistController? playlistController;
  final Color accentColor;
  final VoidCallback onClose;

  final double width;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final resolvedWidth = math.min(width, screenWidth * 0.85);

    return Positioned(
      top: 12,
      bottom: 12,
      right: 12,
      width: resolvedWidth,
      child: SafeArea(
        left: false,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF18181C).withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white12),
          ),
          padding: const EdgeInsets.all(16),
          child: type == SideDrawerType.speed
              ? _buildSpeedList()
              : _buildEpisodeList(playlistController!),
        ),
      ),
    );
  }

  Widget _buildSpeedList() {
    return ValueSelectorBuilder<PlayerValue, double>(
      valueListenable: controller,
      selector: (v) => v.playbackSpeed,
      builder: (_, currentSpeed, __) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _DrawerHeader(title: '播放倍速'),
            Expanded(
              child: ListView.separated(
                itemCount: _speedOptions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, index) {
                  final speed = _speedOptions[index];
                  final isSelected = (currentSpeed - speed).abs() < 0.01;
                  return _DrawerOptionTile(
                    isSelected: isSelected,
                    accentColor: accentColor,
                    onTap: () {
                      controller.setPlaybackSpeed(speed);
                      onClose();
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${speed}x',
                          style: TextStyle(
                            color: isSelected ? accentColor : Colors.white,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                        if (isSelected)
                          Icon(
                            Icons.check_rounded,
                            color: accentColor,
                            size: 18,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEpisodeList(PlaylistController playlist) {
    return ValueSelectorBuilder<PlaylistValue, (int, int)>(
      valueListenable: playlist,
      selector: (v) => (v.currentIndex, v.length),
      builder: (_, selected, __) {
        final (currentIndex, length) = selected;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DrawerHeader(title: '选集 (${currentIndex + 1}/$length)'),
            Expanded(
              child: ListView.separated(
                itemCount: length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, index) {
                  final ep = playlist.episodes[index];
                  final isCurrent = index == currentIndex;
                  return _DrawerOptionTile(
                    isSelected: isCurrent,
                    accentColor: accentColor,
                    onTap: () {
                      playlist.playAt(index);
                      onClose();
                    },
                    child: Row(
                      children: [
                        if (isCurrent) ...[
                          Icon(
                            Icons.equalizer_rounded,
                            color: accentColor,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            ep.title ?? '第 ${index + 1} 集',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isCurrent ? accentColor : Colors.white,
                              fontSize: 13,
                              fontWeight: isCurrent
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DrawerHeader extends StatelessWidget {
  const _DrawerHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _DrawerOptionTile extends StatelessWidget {
  const _DrawerOptionTile({
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
    required this.child,
  });

  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? accentColor : Colors.transparent,
          ),
        ),
        child: child,
      ),
    );
  }
}
