import 'package:lw_player/lw_player.dart';

/// 播放器底层内核配置预设集
abstract final class PlayerOptions {
  /// 1. 通用点播模式（适合长视频、多剧集、网课、本地视频）
  /// - [enableHardwareDecode]: 是否开启硬件解码（默认 true，降低发热与功耗）
  /// - [accurateSeek]: 是否开启精准 Seek（默认 true，拖动进度条不回弹）
  /// - [maxBufferSizeBytes]: 最大预缓冲大小（默认 15MB）
  static List<Option> vod({
    bool enableHardwareDecode = true,
    bool accurateSeek = true,
    int maxBufferSizeBytes = 15 * 1024 * 1024,
  }) {
    return [
      ...hardwareDecode(enableHardwareDecode),
      Option(
        OptionCategory.player,
        'enable-accurate-seek',
        accurateSeek ? 1 : 0,
      ),
      Option(OptionCategory.player, 'max-buffer-size', maxBufferSizeBytes),
      const Option(OptionCategory.player, 'framedrop', 1),
    ];
  }

  /// 2. 直播低延迟模式（适合 RTMP / HTTP-FLV / 赛事与监控直播）
  /// - 关闭首帧包缓冲、缩小流信息探测体积、弱网积压时积极追帧
  static List<Option> liveLowLatency({bool enableHardwareDecode = true}) {
    return [
      ...hardwareDecode(enableHardwareDecode),
      // 关闭缓冲等待，收到包立即渲染
      const Option(OptionCategory.player, 'packet-buffering', 0),
      // 直播无限缓冲模式（防止网络抖动触发缓冲暂停）
      const Option(OptionCategory.player, 'infbuf', 1),
      // 降低探测数据量至 100KB，加速首屏出图
      const Option(OptionCategory.format, 'probesize', 102400),
      // 最大流分析时长降至 0.5 秒（单位：微秒）
      const Option(OptionCategory.format, 'analyzeduration', 500000),
      // 弱网积压时积极丢帧追赶实时进度
      const Option(OptionCategory.player, 'framedrop', 5),
      // 开启弱网自动重连（断流时也可配合外部 httpHookReconnect 主动重连）
      const Option(OptionCategory.format, 'reconnect', 1),
    ];
  }

  /// 3. 短视频秒开模式（适合信息流上下滑、竖屏短剧连播）
  /// - 平衡首帧速度与点播流畅度
  static List<Option> fastStart({bool enableHardwareDecode = true}) {
    return [
      ...hardwareDecode(enableHardwareDecode),
      const Option(OptionCategory.format, 'probesize', 204800),
      const Option(OptionCategory.format, 'analyzeduration', 1000000),
      const Option(OptionCategory.player, 'framedrop', 1),
      const Option(OptionCategory.player, 'enable-accurate-seek', 1),
    ];
  }

  /// 4. 弱网增强模式（适合移动网络、海外跨境流、不稳定的 HTTP/HLS 源）
  static List<Option> weakNetwork({
    bool enableHardwareDecode = true,
    int timeoutUs = 15000000, // 读写超时默认 15 秒
  }) {
    return [
      ...vod(enableHardwareDecode: enableHardwareDecode),
      Option(OptionCategory.format, 'timeout', timeoutUs),
      const Option(OptionCategory.format, 'reconnect', 1),
      const Option(OptionCategory.format, 'reconnect_streamed', 1),
      const Option(OptionCategory.format, 'reconnect_delay_max', 5),
    ];
  }

  // ==================== 可自由组合的原子配置积木 ====================

  /// 硬件解码开关（统一配置 Android MediaCodec 与 iOS VideoToolbox）
  static List<Option> hardwareDecode(bool enabled) {
    final flag = enabled ? 1 : 0;
    return [
      Option(OptionCategory.player, 'mediacodec', flag),
      Option(OptionCategory.player, 'mediacodec-auto-rotate', flag),
      Option(
        OptionCategory.player,
        'mediacodec-handle-resolution-change',
        flag,
      ),
      Option(OptionCategory.player, 'videotoolbox', flag),
    ];
  }

  /// 自定义 HTTP User-Agent（常用于防盗链或特定 CDN 鉴权）
  static Option userAgent(String ua) {
    return Option(OptionCategory.format, 'user_agent', ua);
  }
}
