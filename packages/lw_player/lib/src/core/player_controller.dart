import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lw_player/lw_player.dart';

/// [PlayerController] 视频播放器核心控制器
///
/// 负责管理单个播放器实例的生命周期、播放控制、音视频轨道切换、外挂字幕、画面特效及实时 PCM 音频流。
///
/// ### 基础生命周期
/// - **同步源**：构造时传 [dataSource] 内部自动初始化，
/// - **异步源**：先 `PlayerController()` 建空实例，拿到 URL 后
///   `await controller.open(source)`，内部自动完成绑定 + 初始化；
/// - 页面销毁时**必须**手动调用 [dispose] 释放原生播放器资源（若正在录制，请先调用 [stopFastRecord]）。
///
/// ### 渲染视图模式（[viewType]）选型提示
///
/// #### 1. [VideoViewType.textureView] 默认 — 外接纹理渲染
///
/// > Android 为 `SurfaceProducer`，iOS 为 `FlutterTexture`。
///
/// 性能最佳，零原生 View 节点开销，完美支持 Flutter 视图层级动画与圆角裁剪，
/// 建议 **Feed 流滑动、圆角裁剪及多控件叠加** 场景优先使用。
///
/// - **画面缩放适配**
///   Android 与 iOS 端的画面比例适配（适应 / 裁剪铺满 / 拉伸填充）均**由 Dart 层（`FittedBox`）统一接管实现**。
///
///   原因在于：外接纹理若按视频原始宽高初始化，底层无法直接体现裁剪铺满效果；而若随外部 [LwPlayer]
///   容器宽高变化动态调用 `SurfaceProducer.setSize()`，每次尺寸更新都必须重新执行 `player.setSurface()`
///   换绑纹理，在多次进出全屏后极易引发原生缓冲队列卡顿、画面错乱甚至崩溃。
///
///   目前暂未找到兼顾原生直出裁剪与全屏零重建开销的更优方案，故统一交由 Dart 层安全处理
///   （**如果您有更好的底层实现思路，非常欢迎提交 PR 共建！**）。
///
/// - **Android 端**
///   完整支持字幕渲染、特效截图、色彩调节与画面旋转。
///
/// - **iOS 端限制**
///   此模式下仅输出解码后的原始视频帧（`CVPixelBuffer`），**不支持**以下能力：
///   - 内嵌 / 外挂字幕渲染
///   - 色彩调节
///   - 画面三轴旋转
///   - 特效截图 / 带特效截图
///
/// #### 2. [VideoViewType.platformView] — 原生视图嵌入
///
/// > Android 为原生 `SurfaceView`，iOS 为原生 `UIView`（`UiKitView`）。
///
/// 画面渲染直接由底层原生渲染管线接管，独立硬件合成层渲染效率高。
///
/// - **iOS 端全功能解锁（必选）**
///   在 iOS 平台上使用 **字幕、色彩滤镜、画面旋转或特效截图** 时，**必须使用此模式**。
class PlayerController extends ValueNotifier<PlayerValue> {
  PlayerController({
    PlayerDataSource? dataSource,
    this.autoPlay = true,
    this.viewType = VideoViewType.textureView,
    this.options = const [],
  })  : _dataSource = dataSource,
        super(const PlayerValue()) {
    if (dataSource != null) {
      _initialize().catchError((_) {});
    }
  }

  final bool autoPlay;
  final List<Option> options;
  final VideoViewType viewType;

  PlayerDataSource? _dataSource;

  PlayerDataSource? get dataSource => _dataSource;

  static const int kUninitializedPlayerId = -1;

  int _playerId = kUninitializedPlayerId;

  int get playerId => _playerId;

  Timer? _timer;
  int _pendingSeeks = 0;
  Timer? _seekTimeoutTimer;
  Duration _anchorPosition = Duration.zero;
  final Stopwatch _stopwatch = Stopwatch();
  bool _isRecording = false;

  bool get isRecording => _isRecording;
  bool _isDisposed = false;
  bool _isDisposing = false;
  Completer<void>? _creatingCompleter;
  Completer<void>? _initializingCompleter;

  StreamSubscription<AudioPcmEvent>? _audioPcmSub;
  StreamController<AudioPcmEvent>? _audioPcmController;
  StreamSubscription<VideoEvent>? _eventSubscription;

  // ========== 数据源与初始化 ==========

  /// 绑定播放源并**自动触发初始化**，返回初始化完成的 future。
  ///
  /// 约束：
  /// - 已销毁（[dispose] 后）抛 [StateError]；
  /// - 初始化进行中抛 [StateError]；
  /// - 已完成初始化（`value.isInitialized == true`）抛 [StateError]，
  ///   已初始化的播放器如需换源请重建实例。
  ///
  /// 若初始化失败，会清空内部 completer，允许再次调用 [open] 换源重试。
  Future<void> open(PlayerDataSource source) {
    if (_isDisposed || _isDisposing) {
      throw StateError('PlayerController 已销毁，无法设置 dataSource');
    }
    if (_initializingCompleter != null) {
      throw StateError('PlayerController 正在初始化，无法替换 dataSource');
    }
    if (value.isInitialized) {
      throw StateError(
        '已初始化的 PlayerController 不支持替换 dataSource，请重建实例',
      );
    }
    _dataSource = source;
    return _initialize();
  }

  /// 等待当前初始化完成。
  ///
  /// - 构造传了 [dataSource] / 调用过 [open]：正在初始化或已初始化，返回对应的 future；
  /// - 从未绑定源：返回以 [StateError] 失败的 future。
  Future<void> get ready {
    final completer = _initializingCompleter;
    if (completer != null) return completer.future;
    if (value.isInitialized) return Future.value();
    return Future.error(
      StateError('PlayerController 尚未绑定 dataSource，请先调用 open'),
    );
  }

  /// 初始化原生播放器实例并异步准备播放。
  ///
  /// - 未绑定 [dataSource] 时抛 [StateError]。
  Future<void> _initialize() async {
    if (_isDisposed || _isDisposing) return;
    if (_initializingCompleter != null) {
      return _initializingCompleter!.future;
    }

    final source = _dataSource;
    if (source == null) {
      throw StateError('PlayerController.initialize() 前必须先设置 dataSource');
    }

    // 先清理上一次可能残留的原生实例与事件订阅（若初始化失败后重试）。
    // 此阶段尚未建立 completer，异常直接抛给调用方即可。
    try {
      await _eventSubscription?.cancel();
    } catch (_) {}
    _eventSubscription = null;
    if (_playerId != kUninitializedPlayerId) {
      final oldId = _playerId;
      _playerId = kUninitializedPlayerId;
      try {
        await LwPlayerPlatform.instance.dispose(oldId);
      } catch (_) {}
    }

    if (_isDisposed || _isDisposing) return;

    final creating = Completer<void>();
    final initializing = Completer<void>();
    _creatingCompleter = creating;
    _initializingCompleter = initializing;

    void resetCompletersOnFailure() {
      if (identical(_creatingCompleter, creating)) _creatingCompleter = null;
      if (identical(_initializingCompleter, initializing)) {
        _initializingCompleter = null;
      }
    }

    final ds = DataSource(
      uri: source.uri,
      sourceType: source.sourceType,
      httpHeaders: source.httpHeaders,
    );

    final creationOptions = CreationOptions(
      dataSource: ds,
      options: options,
      autoPlay: autoPlay,
      viewType: viewType,
    );

    final int createdId;
    try {
      createdId = (await LwPlayerPlatform.instance.create(creationOptions)) ??
          kUninitializedPlayerId;
    } catch (e, st) {
      resetCompletersOnFailure();
      if (!creating.isCompleted) creating.complete();
      if (!initializing.isCompleted) initializing.completeError(e, st);
      rethrow;
    }

    if (!creating.isCompleted) creating.complete();

    if (_isDisposed || _isDisposing) {
      resetCompletersOnFailure();
      if (createdId != kUninitializedPlayerId) {
        unawaited(LwPlayerPlatform.instance.dispose(createdId));
      }
      if (!initializing.isCompleted) {
        initializing.completeError(
          StateError('PlayerController 在初始化完成前已被销毁。'),
        );
      }
      return;
    }

    _playerId = createdId;

    if (_playerId == kUninitializedPlayerId) {
      resetCompletersOnFailure();
      const err = PlayerException(what: -1, extra: -1);
      if (!initializing.isCompleted) initializing.completeError(err);
      return initializing.future;
    }

    notifyListeners();

    void eventListener(VideoEvent event) {
      if (_isDisposed) return;
      switch (event.eventType) {
        case VideoEventType.initialized:
          final Duration duration = event.durationMs != null
              ? Duration(milliseconds: event.durationMs!)
              : Duration.zero;
          final Size size = (event.width != null && event.height != null)
              ? Size(event.width!.toDouble(), event.height!.toDouble())
              : Size.zero;

          _syncAnchor(Duration.zero, shouldRun: autoPlay);
          value = value.copyWith(
            duration: duration,
            size: size,
            position: Duration.zero,
            isInitialized: true,
            isPlaying: autoPlay,
            isBuffering: false,
            isCompleted: false,
            clearError: true,
            firstFrameRendered: false,
            seekCompleted: false,
            afterSeekFirstFrame: false,
          );
          if (!initializing.isCompleted) {
            initializing.complete();
          }
          if (value.isLooping) {
            unawaited(LwPlayerPlatform.instance.setLooping(_playerId, true));
          }
          if (value.volume != 1.0) {
            unawaited(
                LwPlayerPlatform.instance.setVolume(_playerId, value.volume));
          }
          if (value.playbackSpeed != 1.0) {
            unawaited(LwPlayerPlatform.instance
                .setPlaybackSpeed(_playerId, value.playbackSpeed));
          }
          if (value.scalingMode != ScalingMode.aspectFit) {
            unawaited(LwPlayerPlatform.instance
                .setScalingMode(_playerId, value.scalingMode));
          }
          if (autoPlay) {
            _startPositionTimer();
          }

        case VideoEventType.completed:
          _stopPositionClock();
          _anchorPosition = value.duration;
          value = value.copyWith(
            isPlaying: false,
            isCompleted: true,
            position: value.duration,
          );

        case VideoEventType.bufferingStart:
          _freezeAnchor();
          value = value.copyWith(isBuffering: true, position: _anchorPosition);

        case VideoEventType.bufferingEnd:
          value = value.copyWith(isBuffering: false);
          if (_pendingSeeks == 0) {
            _calibrateFromNative();
          }
        case VideoEventType.videoSizeChanged:
          if (event.width != null && event.height != null) {
            value = value.copyWith(
              size: Size(event.width!.toDouble(), event.height!.toDouble()),
            );
          }

        case VideoEventType.playbackStateChanged:
          if (event.playbackState != null) {
            value = value.copyWith(playbackState: event.playbackState);
          }

        case VideoEventType.videoRenderingStart:
          value = value.copyWith(firstFrameRendered: true, isBuffering: false);
          if (_pendingSeeks == 0) {
            _calibrateFromNative();
          }
        case VideoEventType.seekComplete:
          if (_pendingSeeks > 0) _pendingSeeks--;
          if (_pendingSeeks == 0) {
            _seekTimeoutTimer?.cancel();
            value = value.copyWith(seekCompleted: true);
            _calibrateFromNative();
          }
        case VideoEventType.afterSeekFirstFrame:
          value = value.copyWith(afterSeekFirstFrame: true);

        case VideoEventType.timedText:
          value = value.copyWith(subtitleText: event.text);

        case VideoEventType.error:
          _pendingSeeks = 0;
          _seekTimeoutTimer?.cancel();
          _stopPositionClock();
          value = value.copyWith(
            errorWhat: event.what,
            errorExtra: event.extra,
            isBuffering: false,
            isPlaying: false,
          );
          if (!initializing.isCompleted) {
            resetCompletersOnFailure();
            initializing.completeError(
              PlayerException(what: event.what, extra: event.extra),
            );
          }
        case VideoEventType.unknown:
          break;
      }
    }

    void errorListener(Object obj) {
      if (_isDisposed) return;
      _pendingSeeks = 0;
      _seekTimeoutTimer?.cancel();
      _stopPositionClock();
      value = value.copyWith(
        errorWhat: obj is PlayerException ? obj.what : null,
        errorExtra: obj is PlayerException ? obj.extra : null,
        isBuffering: false,
        isPlaying: false,
      );
      if (!initializing.isCompleted) {
        resetCompletersOnFailure();
        initializing.completeError(obj);
      }
    }

    _eventSubscription = LwPlayerPlatform.instance
        .videoEventsFor(_playerId)
        .listen(eventListener, onError: errorListener);

    return initializing.future;
  }

  /// 仅在状态节点（Seek完成/缓冲结束/首帧）向原生校准一次基准时间
  Future<void> _calibrateFromNative() async {
    if (_isDisposedOrNotInitialized || _pendingSeeks > 0) return;
    try {
      final pos = await LwPlayerPlatform.instance.getPosition(_playerId);
      if (_isDisposed || _pendingSeeks > 0) return;
      final canAdvance = value.isPlaying && !value.isBuffering;
      _syncAnchor(pos, shouldRun: canAdvance);
      _updatePosition(_anchorPosition);
      if (canAdvance) _startPositionTimer();
    } catch (_) {}
  }

  void _syncAnchor(Duration pos, {required bool shouldRun}) {
    _anchorPosition = _clampPosition(pos);
    _stopwatch.reset();
    if (shouldRun) {
      _stopwatch.start();
    } else {
      _stopwatch.stop();
    }
  }

  void _freezeAnchor() {
    _anchorPosition = _calculateCurrentPosition();
    _stopwatch.stop();
    _stopwatch.reset();
  }

  Duration _calculateCurrentPosition() {
    if (!_stopwatch.isRunning) return _anchorPosition;
    final elapsedMs =
        (_stopwatch.elapsedMilliseconds * value.playbackSpeed).round();
    return _clampPosition(_anchorPosition + Duration(milliseconds: elapsedMs));
  }

  Duration _clampPosition(Duration pos) {
    if (pos < Duration.zero) return Duration.zero;
    if (value.duration > Duration.zero && pos > value.duration) {
      return value.duration;
    }
    return pos;
  }

  void _startPositionTimer() {
    if (!_stopwatch.isRunning && value.isPlaying && !value.isBuffering) {
      _stopwatch.start();
    }
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
      if (_isDisposed || !value.isPlaying) {
        _stopPositionClock();
        return;
      }
      if (value.isBuffering || _pendingSeeks > 0) return;
      final current = _calculateCurrentPosition();
      if (current != value.position) {
        _updatePosition(current);
      }
    });
  }

  void _stopPositionClock() {
    _freezeAnchor();
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed || _isDisposing) return;
    _isDisposing = true;

    final creating = _creatingCompleter;
    if (creating != null && !creating.isCompleted) {
      try {
        await creating.future;
      } catch (_) {}
    }
    if (_isDisposed) return;
    _isDisposed = true;

    if (_initializingCompleter != null &&
        !_initializingCompleter!.isCompleted) {
      _initializingCompleter!.completeError(
        StateError('PlayerController 在初始化完成前已被销毁。'),
      );
    }

    _stopPositionClock();
    _seekTimeoutTimer?.cancel();
    await _audioPcmSub?.cancel();
    _audioPcmSub = null;
    await _audioPcmController?.close();
    _audioPcmController = null;
    await _eventSubscription?.cancel();
    _eventSubscription = null;
    if (_playerId != kUninitializedPlayerId) {
      await LwPlayerPlatform.instance.dispose(_playerId);
      _playerId = kUninitializedPlayerId;
    }
    super.dispose();
  }

  // ========== 播放控制 ==========

  /// 开始或恢复播放
  Future<void> play() async {
    if (_isDisposedOrNotInitialized) return;
    if (value.isCompleted ||
        (value.duration > Duration.zero && value.position >= value.duration)) {
      await seekTo(Duration.zero);
    }
    if (value.isPlaying) return;
    _syncAnchor(
      value.position,
      shouldRun: !value.isBuffering && _pendingSeeks == 0,
    );
    value = value.copyWith(isPlaying: true, isCompleted: false);
    await LwPlayerPlatform.instance.play(_playerId);
    _startPositionTimer();
  }

  /// 暂停播放
  Future<void> pause() async {
    if (_isDisposedOrNotInitialized) return;
    if (!value.isPlaying) return;
    _stopPositionClock();
    value = value.copyWith(isPlaying: false, position: _anchorPosition);
    await LwPlayerPlatform.instance.pause(_playerId);
  }

  /// 切换播放与暂停状态
  Future<void> playOrPause() async {
    if (_isDisposedOrNotInitialized) return;
    if (value.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  /// 停止播放并断开底层拉流与解码（保留播放器实例与渲染纹理）
  Future<void> stop() async {
    if (_isDisposedOrNotInitialized) return;
    _stopPositionClock();
    _anchorPosition = Duration.zero;
    value = value.copyWith(isPlaying: false, position: Duration.zero);
    await LwPlayerPlatform.instance.stop(_playerId);
  }

  /// 跳转到指定播放位置（[accurate] 为 true 时逐帧解码精确到毫秒，为 false 时极速定位到最近关键帧）。
  Future<void> seekTo(Duration position, {bool accurate = true}) async {
    if (_isDisposedOrNotInitialized) return;
    final target = _clampPosition(position);
    _pendingSeeks++;
    _syncAnchor(target, shouldRun: value.isPlaying && !value.isBuffering);
    value = value.copyWith(seekCompleted: false, afterSeekFirstFrame: false);
    _updatePosition(target);
    _seekTimeoutTimer?.cancel();
    _seekTimeoutTimer = Timer(const Duration(seconds: 3), () {
      if (!_isDisposed && _pendingSeeks > 0) {
        _pendingSeeks = 0;
        _calibrateFromNative();
      }
    });

    try {
      await LwPlayerPlatform.instance.seekTo(
        _playerId,
        target,
        accurate: accurate,
      );
    } catch (_) {
      if (_pendingSeeks > 0) _pendingSeeks--;
      if (_pendingSeeks == 0) _seekTimeoutTimer?.cancel();
      rethrow;
    }
  }

  /// 设置播放器音量（范围 `0.0` ~ `1.0`）
  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    value = value.copyWith(volume: clamped);
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setVolume(_playerId, clamped);
  }

  /// 设置是否开启循环播放
  Future<void> setLooping(bool looping) async {
    value = value.copyWith(isLooping: looping);
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setLooping(_playerId, looping);
  }

  /// 设置播放倍速（必须大于 0）
  Future<void> setPlaybackSpeed(double speed) async {
    if (speed <= 0) throw ArgumentError.value(speed, 'speed', '倍速必须大于 0');
    final current = _calculateCurrentPosition();
    _syncAnchor(
      current,
      shouldRun: value.isPlaying && !value.isBuffering && _pendingSeeks == 0,
    );
    value = value.copyWith(playbackSpeed: speed);
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setPlaybackSpeed(_playerId, speed);
  }

  void _updatePosition(Duration position) {
    if (_isDisposed) return;
    if (value.duration > Duration.zero && position > value.duration) {
      position = value.duration;
    }
    if (position < Duration.zero) position = Duration.zero;
    value = value.copyWith(
      position: position,
      isCompleted: value.duration > Duration.zero && position >= value.duration,
    );
  }

  /// 获取当前已缓冲到的可播放时间位置
  Future<Duration> getPlayableDuration() async {
    if (_isDisposedOrNotInitialized) return Duration.zero;
    return LwPlayerPlatform.instance.getPlayableDuration(_playerId);
  }

  // ========== 外挂字幕与延迟 ==========

  /// 加载并立即激活外挂字幕文件（支持本地路径或网络 URL）
  Future<bool> loadThenActiveSubtitle(String path) async {
    if (_isDisposedOrNotInitialized) return false;
    return LwPlayerPlatform.instance.loadThenActiveSubtitle(_playerId, path);
  }

  /// 仅挂载单个外挂字幕文件但不立即激活（返回分配的轨道索引）
  Future<int> addOnlyExternalSubtitle(String path) async {
    if (_isDisposedOrNotInitialized) return -1;
    return LwPlayerPlatform.instance.addOnlyExternalSubtitle(_playerId, path);
  }

  /// 批量挂载多个外挂字幕文件但不立即激活（返回实际添加成功的数量）
  Future<int> addOnlyExternalSubtitles(List<String> paths) async {
    if (_isDisposedOrNotInitialized) return -1;
    return LwPlayerPlatform.instance.addOnlyExternalSubtitles(_playerId, paths);
  }

  /// 设置字幕额外时间延迟（单位：秒，正数延后，负数提前）
  Future<void> setSubtitleExtraDelay(double delay) async {
    value = value.copyWith(subtitleExtraDelay: delay);
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setSubtitleExtraDelay(_playerId, delay);
  }

  /// 获取当前字幕额外时间延迟（单位：秒）
  Future<double> getSubtitleExtraDelay() async {
    if (_isDisposedOrNotInitialized) return 0.0;
    return LwPlayerPlatform.instance.getSubtitleExtraDelay(_playerId);
  }

  // ========== 声道与音频延迟 ==========

  /// 设置音频输出声道模式（立体声 / 左声道 / 右声道）
  Future<void> setAudioChannel(AudioChannel channel) async {
    value = value.copyWith(audioChannel: channel);
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setAudioChannel(_playerId, channel);
  }

  /// 获取当前音频输出声道模式
  Future<AudioChannel> getAudioChannel() async {
    if (_isDisposedOrNotInitialized) return AudioChannel.stereo;
    return LwPlayerPlatform.instance.getAudioChannel(_playerId);
  }

  /// 设置音频额外时间延迟（单位：秒，正数延后，负数提前）
  Future<void> setAudioExtraDelay(double delay) async {
    value = value.copyWith(audioExtraDelay: delay);
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setAudioExtraDelay(_playerId, delay);
  }

  /// 获取当前音频额外时间延迟（单位：秒）
  Future<double> getAudioExtraDelay() async {
    if (_isDisposedOrNotInitialized) return 0.0;
    return LwPlayerPlatform.instance.getAudioExtraDelay(_playerId);
  }

  // ========== 画面与特效控制 ==========

  /// 开启或关闭底层 PCM 音频采样监听开关
  Future<void> setAudioPcmEnabled(bool enabled) async {
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setAudioPcmEnabled(_playerId, enabled);
  }

  /// 截取当前视频画面并返回 PNG 字节数据
  Future<Uint8List?> snapshot({SnapshotType type = SnapshotType.screen}) async {
    if (_isDisposedOrNotInitialized) return null;
    return LwPlayerPlatform.instance.snapshot(_playerId, type);
  }

  /// 逐帧步进到下一帧画面
  Future<void> stepToNextFrame() async {
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.stepToNextFrame(_playerId);
  }

  /// 设置视频画面填充缩放模式
  Future<void> setScalingMode(ScalingMode mode) async {
    value = value.copyWith(scalingMode: mode);
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setScalingMode(_playerId, mode);
  }

  /// 获取当前视频画面填充缩放模式
  Future<ScalingMode> getScalingMode() async {
    if (_isDisposedOrNotInitialized) return ScalingMode.aspectFit;
    return LwPlayerPlatform.instance.getScalingMode(_playerId);
  }

  /// 设置画面在 X / Y / Z 三轴上的旋转角度（单位：度）
  Future<void> setRotateDegrees(double x, double y, double z) async {
    value = value.copyWith(
      rotateDegrees: RotateDegrees(x: x, y: y, z: z),
    );
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setRotateDegrees(_playerId, x, y, z);
  }

  /// 获取当前画面在 X / Y / Z 三轴上的旋转角度（单位：度）
  Future<RotateDegrees> getRotateDegrees() async {
    if (_isDisposedOrNotInitialized) return RotateDegrees.zero;
    final degrees = await LwPlayerPlatform.instance.getRotateDegrees(_playerId);
    value = value.copyWith(rotateDegrees: degrees);
    return degrees;
  }

  /// 调节视频画面色彩参数（亮度、饱和度、对比度）
  Future<void> setColorPreference({
    double brightness = 1.0,
    double saturation = 1.0,
    double contrast = 1.0,
  }) async {
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setColorPreference(
      _playerId,
      brightness: brightness,
      saturation: saturation,
      contrast: contrast,
    );
  }

  // ========== 轨道与样式配置 ==========

  /// 获取当前媒体的所有音视频及字幕轨道列表
  Future<List<TrackInfo>> getTrackInfo() async {
    if (_isDisposedOrNotInitialized) return const [];
    return LwPlayerPlatform.instance.getTrackInfo(_playerId);
  }

  /// 激活并切换到指定索引 [streamIndex] 的轨道
  Future<void> selectTrack(int streamIndex) async {
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.selectTrack(_playerId, streamIndex);
  }

  /// 关闭或取消选中指定索引 [streamIndex] 的轨道
  Future<void> deselectTrack(int streamIndex) async {
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.deselectTrack(_playerId, streamIndex);
  }

  /// 查询指定类型 [trackType] 当前选中的轨道索引（未选中返回 -1）
  Future<int> getSelectedTrack(TrackType trackType) async {
    if (_isDisposedOrNotInitialized) return -1;
    return LwPlayerPlatform.instance.getSelectedTrack(_playerId, trackType);
  }

  /// 设置字幕渲染样式偏好
  Future<void> setSubtitleStyle(SubtitleConfig? config) async {
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setSubtitlePreference(_playerId, config);
  }

  /// 设置底层播放器内核日志输出级别
  Future<void> setLogLevel(LogLevel level) async {
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setLogLevel(_playerId, level);
  }

  /// 开始无损录制当前播放的音视频流到本地 [path]（推荐 `.mp4` 或 `.mkv` 后缀）
  ///
  /// - 支持直播流（RTMP / HLS / HTTP-FLV）及点播流片段截取；
  /// - [path] 必须传入 App 可写的私有沙盒路径；
  /// - 返回 `0` 表示启动成功，负数表示失败。
  Future<int> startFastRecord(String path) async {
    if (_isDisposedOrNotInitialized || _isRecording) return -1;
    final ret = await LwPlayerPlatform.instance.startFastRecord(
      _playerId,
      path,
    );
    if (ret == 0) _isRecording = true;
    return ret;
  }

  /// 停止录制并完成文件封装（必须在销毁播放器前调用，否则生成的视频可能无法播放）
  ///
  /// 返回 `0` 表示停止成功。
  Future<int> stopFastRecord() async {
    if (_isDisposedOrNotInitialized || !_isRecording) return -1;
    final ret = await LwPlayerPlatform.instance.stopFastRecord(_playerId);
    _isRecording = false;
    return ret;
  }

  /// - 实时 PCM 音频采样数据流
  /// - 首个订阅者 .listen() 时自动开启底层 PCM 采样；
  /// - 最后一个订阅者 .cancel() 后自动关闭底层采样以节省资源。
  Stream<AudioPcmEvent> get onAudioPcm {
    if (_isDisposedOrNotInitialized) {
      return const Stream.empty();
    }
    _audioPcmController ??= StreamController.broadcast(
      onListen: () {
        if (_isDisposedOrNotInitialized) return;
        LwPlayerPlatform.instance.setAudioPcmEnabled(_playerId, true);
        _audioPcmSub =
            LwPlayerPlatform.instance.audioPcmEventsFor(_playerId).listen(
          (event) {
            if (!(_audioPcmController?.isClosed ?? true)) {
              _audioPcmController?.add(event);
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!(_audioPcmController?.isClosed ?? true)) {
              _audioPcmController?.addError(error, stackTrace);
            }
          },
        );
      },
      onCancel: () async {
        await _audioPcmSub?.cancel();
        _audioPcmSub = null;
        if (!_isDisposedOrNotInitialized) {
          await LwPlayerPlatform.instance.setAudioPcmEnabled(_playerId, false);
        }
      },
    );
    return _audioPcmController!.stream;
  }

  /// 获取当前实时网络速度、音视频缓冲时长及 HDR 内容标识快照
  Future<PlaybackMetrics> getPlaybackMetrics() async {
    if (_isDisposedOrNotInitialized) return const PlaybackMetrics();
    return LwPlayerPlatform.instance.getPlaybackMetrics(_playerId);
  }

  /// 设置高斯模糊背景图（用于填充 AspectFit 模式下的黑边留白，传 `null` 清除）
  ///
  /// 通常传入视频封面图或音频专辑封面的字节数据（PNG / JPEG / WebP）。
  Future<void> setBackgroundImage(Uint8List? imageBytes) async {
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setBackgroundImage(_playerId, imageBytes);
  }

  /// 设置背景高斯模糊参数
  ///
  /// - [iterations]：高斯模糊迭代次数（默认 `3`，至少为 `1`，值越大越平滑）；
  /// - [sigma]：单次高斯模糊半径（默认 `30.0`，必须大于 `0`，值越大越模糊）。
  Future<void> setBackgroundBlur({
    int iterations = 3,
    double sigma = 30.0,
  }) async {
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setBackgroundBlur(
      _playerId,
      iterations: iterations < 1 ? 1 : iterations,
      sigma: sigma <= 0 ? 30.0 : sigma,
    );
  }

  /// 设置无视频区域（黑边）的纯色背景（默认纯黑）
  ///
  /// 注意：若同时设置了 [setBackgroundImage] 高斯模糊背景图，黑边将由背景图填满，此颜色不会显示。
  Future<void> setBackgroundColor(Color color) async {
    if (_isDisposedOrNotInitialized) return;
    await LwPlayerPlatform.instance.setBackgroundColor(_playerId, color);
  }

  bool get _isDisposedOrNotInitialized => _isDisposed || !value.isInitialized;
}

class PlayerException implements Exception {
  const PlayerException({this.what, this.extra});

  final int? what;
  final int? extra;

  @override
  String toString() => 'PlayerException(what: $what, extra: $extra)';
}
