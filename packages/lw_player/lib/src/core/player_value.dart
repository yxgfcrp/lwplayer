import 'package:flutter/widgets.dart';
import 'package:lw_player_platform_interface/lw_player_platform_interface.dart';

@immutable
class LwPlayerValue {
  const LwPlayerValue({
    required this.duration,
    this.size = Size.zero,
    this.position = Duration.zero,
    this.isInitialized = false,
    this.isPlaying = false,
    this.isLooping = false,
    this.isBuffering = false,
    this.volume = 1.0,
    this.playbackSpeed = 1.0,
    this.errorWhat,
    this.errorExtra,
    this.isCompleted = false,
    this.rotateDegrees = RotateDegrees.zero,
    this.scalingMode = ScalingMode.aspectFit,
    this.audioChannel = AudioChannel.stereo,
    this.subtitleExtraDelay = 0.0,
    this.audioExtraDelay = 0.0,
    this.playbackState = PlaybackState.unknown,
    this.firstFrameRendered = false,
    this.seekCompleted = false,
    this.afterSeekFirstFrame = false,
    this.subtitleText,
  });

  const LwPlayerValue.uninitialized()
    : this(duration: Duration.zero, isInitialized: false);

  const LwPlayerValue.erroneous({this.errorWhat, this.errorExtra})
    : duration = Duration.zero,
      size = Size.zero,
      position = Duration.zero,
      isCompleted = false,
      isInitialized = false,
      isPlaying = false,
      isLooping = false,
      isBuffering = false,
      volume = 1.0,
      playbackSpeed = 1.0,
      rotateDegrees = RotateDegrees.zero,
      scalingMode = ScalingMode.aspectFit,
      audioChannel = AudioChannel.stereo,
      subtitleExtraDelay = 0.0,
      audioExtraDelay = 0.0,
      playbackState = PlaybackState.unknown,
      firstFrameRendered = false,
      seekCompleted = false,
      afterSeekFirstFrame = false,
      subtitleText = null;

  /// 视频总时长（直播流或未初始化完成时通常为 [Duration.zero]）
  final Duration duration;

  /// 当前已播放的时间进度
  final Duration position;

  /// 当前是否正在播放中
  final bool isPlaying;

  /// 是否开启循环播放
  final bool isLooping;

  /// 当前是否处于网络数据缓冲卡顿状态（对应 `bufferingStart` / `bufferingEnd`）
  final bool isBuffering;

  /// 当前播放器音量，取值范围 `0.0`（静音）到 `1.0`（最大音量）
  final double volume;

  /// 当前倍速播放速率（默认 `1.0` 为常速，如 `0.5`、`1.25`、`2.0`）
  final double playbackSpeed;

  /// 底层播放器报错的主错误码（对应原生 `MEDIA_ERROR` 的 `what` 参数）
  final int? errorWhat;

  /// 底层播放器报错的附加错误码（对应原生 `MEDIA_ERROR` 的 `extra` 参数）
  final int? errorExtra;

  /// 当前视频是否已播放完毕
  final bool isCompleted;

  /// 视频画面的原始像素宽高尺寸（未初始化时为 [Size.zero]）
  final Size size;

  /// 手动设置的画面三轴旋转角度（单位：度）
  final RotateDegrees rotateDegrees;

  /// 播放器内核是否已完成初始化并准备就绪（对应 `initialized` / `onPrepared`）
  final bool isInitialized;

  /// 当前声道输出模式（对齐 [AudioChannel]）
  final AudioChannel audioChannel;

  /// 外挂/内置字幕的额外时间偏移微调（单位：秒，正数延迟、负数提前）
  final double subtitleExtraDelay;

  /// 音频轨道的额外时间偏移微调（单位：秒，用于手动修正音画不同步）
  final double audioExtraDelay;

  /// 视频画面缩放填充模式（对齐 `ScalingMode`，如适应屏幕、裁剪铺满、拉伸填充）
  final ScalingMode scalingMode;

  /// 底层播放状态机
  final PlaybackState playbackState;

  /// 首帧是否渲染完成
  final bool firstFrameRendered;

  /// seek 是否完成
  final bool seekCompleted;

  /// seek 后首帧是否渲染
  final bool afterSeekFirstFrame;

  /// 当前字幕文本
  final String? subtitleText;

  bool get hasError => errorWhat != null || errorExtra != null;

  double get aspectRatio {
    if (!isInitialized || size.width == 0 || size.height == 0) {
      return 1.0;
    }
    final double ar = size.width / size.height;
    return ar <= 0 ? 1.0 : ar;
  }

  LwPlayerValue copyWith({
    Duration? duration,
    Size? size,
    Duration? position,
    bool? isInitialized,
    bool? isPlaying,
    bool? isLooping,
    bool? isBuffering,
    double? volume,
    double? playbackSpeed,
    RotateDegrees? rotateDegrees,
    int? errorWhat,
    int? errorExtra,
    bool clearError = false,
    bool? isCompleted,
    double? subtitleExtraDelay,
    double? audioExtraDelay,
    AudioChannel? audioChannel,
    ScalingMode? scalingMode,
    PlaybackState? playbackState,
    bool? firstFrameRendered,
    bool? seekCompleted,
    bool? afterSeekFirstFrame,
    String? subtitleText,
  }) {
    return LwPlayerValue(
      duration: duration ?? this.duration,
      size: size ?? this.size,
      position: position ?? this.position,
      isInitialized: isInitialized ?? this.isInitialized,
      isPlaying: isPlaying ?? this.isPlaying,
      isLooping: isLooping ?? this.isLooping,
      isBuffering: isBuffering ?? this.isBuffering,
      volume: volume ?? this.volume,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      rotateDegrees: rotateDegrees ?? this.rotateDegrees,
      errorWhat: clearError ? null : (errorWhat ?? this.errorWhat),
      errorExtra: clearError ? null : (errorExtra ?? this.errorExtra),
      isCompleted: isCompleted ?? this.isCompleted,
      subtitleExtraDelay: subtitleExtraDelay ?? this.subtitleExtraDelay,
      audioExtraDelay: audioExtraDelay ?? this.audioExtraDelay,
      scalingMode: scalingMode ?? this.scalingMode,
      audioChannel: audioChannel ?? this.audioChannel,
      playbackState: playbackState ?? this.playbackState,
      firstFrameRendered: firstFrameRendered ?? this.firstFrameRendered,
      seekCompleted: seekCompleted ?? this.seekCompleted,
      afterSeekFirstFrame: afterSeekFirstFrame ?? this.afterSeekFirstFrame,
      subtitleText: subtitleText ?? this.subtitleText,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LwPlayerValue &&
          runtimeType == other.runtimeType &&
          duration == other.duration &&
          position == other.position &&
          isPlaying == other.isPlaying &&
          isLooping == other.isLooping &&
          isBuffering == other.isBuffering &&
          volume == other.volume &&
          playbackSpeed == other.playbackSpeed &&
          errorWhat == other.errorWhat &&
          errorExtra == other.errorExtra &&
          size == other.size &&
          rotateDegrees == other.rotateDegrees &&
          isInitialized == other.isInitialized &&
          isCompleted == other.isCompleted &&
          audioChannel == other.audioChannel &&
          subtitleExtraDelay == other.subtitleExtraDelay &&
          audioExtraDelay == other.audioExtraDelay &&
          scalingMode == other.scalingMode &&
          playbackState == other.playbackState &&
          firstFrameRendered == other.firstFrameRendered &&
          seekCompleted == other.seekCompleted &&
          afterSeekFirstFrame == other.afterSeekFirstFrame &&
          subtitleText == other.subtitleText;

  @override
  int get hashCode => Object.hashAll([
    duration,
    position,
    isPlaying,
    isLooping,
    isBuffering,
    volume,
    playbackSpeed,
    errorWhat,
    errorExtra,
    size,
    rotateDegrees,
    isInitialized,
    isCompleted,
    audioChannel,
    subtitleExtraDelay,
    audioExtraDelay,
    scalingMode,
    playbackState,
    firstFrameRendered,
    seekCompleted,
    afterSeekFirstFrame,
    subtitleText,
  ]);

  @override
  String toString() =>
      'PlayerValue('
      'duration: $duration, position: $position, '
      'isInitialized: $isInitialized, isPlaying: $isPlaying, '
      'isLooping: $isLooping, isBuffering: $isBuffering, '
      'isCompleted: $isCompleted, volume: $volume, '
      'playbackSpeed: $playbackSpeed, size: $size, '
      'rotateDegrees: $rotateDegrees, audioChannel: $audioChannel, '
      'subtitleExtraDelay: $subtitleExtraDelay, audioExtraDelay: $audioExtraDelay, '
      'scalingMode: $scalingMode, '
      'playbackState: $playbackState, firstFrameRendered: $firstFrameRendered, '
      'seekCompleted: $seekCompleted, afterSeekFirstFrame: $afterSeekFirstFrame, '
      'subtitleText: $subtitleText, errorWhat: $errorWhat, errorExtra: $errorExtra)';
}
