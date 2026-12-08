/// 视频数据源类型
enum DataSourceType {
  /// 本地文件路径
  file,

  /// Android ContentUri（如相册媒体库 URI）
  contentUri,

  /// 网络流媒体地址（HTTP / HTTPS / RTMP / RTSP / HLS 等）
  network,
}

/// 视频画面渲染视图类型
enum VideoViewType {
  /// 外接纹理渲染模式（默认）
  ///
  /// 渲染性能优异，适合列表滚动、弹窗遮挡等常规播放场景。
  /// **注意（iOS 平台限制）**：该模式下仅输出原始解码帧，不支持渲染外挂/内嵌特效字幕、
  /// 色彩调节滤镜及三轴画面旋转；如需使用上述功能，请切换为 [platformView]。
  textureView,

  /// 原生平台视图渲染模式（Android 为 SurfaceView，iOS 为 UIKitView）
  ///
  /// **iOS 平台使用外挂/内嵌字幕、色彩调节（亮度/饱和度/对比度）、画面旋转及特效截图时必须使用此模式。**
  platformView,
}

/// 底层播放器选项分类（对应 FFmpeg / Player Option Category）
enum OptionCategory {
  /// 解封装格式参数（AVFormatContext）
  format,

  /// 解码器参数（AVCodecContext）
  codec,

  /// 图像缩放与像素格式转换参数（SwsContext）
  sws,

  /// 播放器核心控制参数
  player,
}

/// 媒体流轨道类型
enum TrackType {
  /// 未知轨道
  unknown,

  /// 视频轨
  video,

  /// 音频轨
  audio,

  /// 内嵌文本字幕轨（TimedText）
  timedText,

  /// 图形或外挂字幕轨（Subtitle）
  subtitle,

  /// 元数据轨
  metadata,
}

/// 音频输出声道模式
enum AudioChannel {
  /// 立体声（左右双声道正常输出）
  stereo,

  /// 仅输出右声道（双声道均播放右声道声音，常用于 KTV 伴唱切换）
  right,

  /// 仅输出左声道（双声道均播放左声道声音）
  left,
}

/// 视频画面填充缩放模式
enum ScalingMode {
  /// 保持宽高比完整显示（留黑边）
  aspectFit,

  /// 保持宽高比铺满容器（超出部分裁剪）
  aspectFill,

  /// 拉伸铺满整个容器（不保持宽高比）
  fill,
}

/// 视频截图类型
enum SnapshotType {
  /// 原始解码视频帧截图
  origin,

  /// 当前屏幕渲染画面截图
  screen,

  /// 带色彩滤镜特效的原始帧截图
  effectOrigin,

  /// 带色彩滤镜特效及字幕叠加的原始帧截图
  effectSubtitleOrigin,
}

/// 底层播放器运行状态
enum PlaybackState {
  /// 未知状态
  unknown,

  /// 空闲状态
  idle,

  /// 已设置数据源
  initialized,

  /// 正在准备（解析流信息与初始化解码器）
  preparing,

  /// 准备就绪
  prepared,

  /// 正在播放
  started,

  /// 已暂停
  paused,

  /// 播放完成
  completed,

  /// 已停止
  stopped,

  /// 发生错误
  error,
}

/// 原生端向 Dart 层推送的事件类型
enum VideoEventType {
  /// 视频初始化完成（包含总时长、原始宽高与 SAR 像素比）
  initialized,

  /// 视频播放结束
  completed,

  /// 网络卡顿开始缓冲
  bufferingStart,

  /// 缓冲结束恢复播放
  bufferingEnd,

  /// 进度跳转（Seek）完成
  seekComplete,

  /// 视频画面尺寸发生变化
  videoSizeChanged,

  /// 播放状态机变更
  playbackStateChanged,

  /// 视频首帧画面渲染完成
  videoRenderingStart,

  /// Seek 跳转后的首帧画面渲染完成
  afterSeekFirstFrame,

  /// 收到内嵌文本字幕回调
  timedText,

  /// 播放发生错误
  error,

  /// 未知事件
  unknown,
}

/// 播放器底层内核（FFmpeg / Player）日志输出级别
enum LogLevel {
  /// 未知级别（默认初始状态，通常等价于 defaultLevel）
  unknown,

  /// 默认级别（输出基础的播放状态与关键节点日志）
  defaultLevel,

  /// 详尽级别（输出最细粒度的底层帧级、网络包与解码器流水日志，排查疑难问题时使用）
  verbose,

  /// 调试级别（输出开发调试所需的流信息、音视频同步及硬解初始化日志）
  debug,

  /// 信息级别（输出常规运行状态信息，如打开媒体源、首帧渲染等）
  info,

  /// 警告级别（仅输出潜在异常提示，如时间戳跳变、轻微丢帧或缓冲波动）
  warn,

  /// 错误级别（仅输出导致播放中断、解码失败或网络超时的错误信息，推荐线上环境使用）
  error,

  /// 致命级别（仅输出导致内核崩溃或无法恢复的严重错误）
  fatal,

  /// 静默级别（完全关闭所有底层 C/C++ 日志输出，性能开销最低）
  silent,
}
