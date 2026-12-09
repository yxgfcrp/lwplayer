import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'enums.dart';
import 'lw_player_api.g.dart';
import 'lw_player_platform.dart';
import 'models.dart';

/// 基于 Pigeon 通信的跨平台播放器公共基类
///
/// 封装了所有通用的接口调用、EventChannel 事件流分发与数据类型转换，
/// 子类（如 Android / iOS）仅需实现 [buildPlatformView] 提供原生视图即可。
abstract class LwPlayerPigeonPlatform extends LwPlayerPlatform {
  final _api = LwPlayerApi();

  late final Stream<PlatformVideoEvent> _rawEventStream = videoEvents();
  late final Stream<PlatformAudioPcmEvent> _rawPcmStream = audioPcmEvents();

  StreamSubscription<PlatformVideoEvent>? _globalEventSubscription;

  /// 存储每个播放器对应的异步事件流控制器（playerId -> StreamController）
  final _controllers = <int, StreamController<VideoEvent>>{};

  /// 记录每个播放器创建时选用的渲染视图模式（playerId -> VideoViewType）
  final _viewTypes = <int, VideoViewType>{};

  final _pcmSubscriptions = <int, StreamSubscription<PlatformAudioPcmEvent>>{};
  final _pcmControllers = <int, StreamController<AudioPcmEvent>>{};

  /// 确保全局事件通道只建立一次单点订阅，按 playerId 分发，避免 create() 瞬间的事件丢失
  void _ensureGlobalEventListening() {
    _globalEventSubscription ??= _rawEventStream.listen(
      (pigeonEvent) {
        final controller = _controllers[pigeonEvent.playerId];
        if (controller != null && !controller.isClosed) {
          controller.add(_fromPigeonEvent(pigeonEvent));
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        for (final controller in _controllers.values) {
          if (!controller.isClosed) {
            controller.addError(error, stackTrace);
          }
        }
      },
    );
  }

  // ==================== 生命周期 ====================

  @override
  Future<void> dispose(int playerId) async {
    if (!_viewTypes.containsKey(playerId) &&
        !_controllers.containsKey(playerId)) {
      return;
    }

    _viewTypes.remove(playerId);
    await _controllers.remove(playerId)?.close();
    await _pcmSubscriptions.remove(playerId)?.cancel();
    await _pcmControllers.remove(playerId)?.close();
    await _api.dispose(playerId);
  }

  // ==================== 创建与事件监听 ====================

  @override
  Future<int?> create(CreationOptions options) async {
    _ensureGlobalEventListening();

    final request = PlatformCreateRequest(
      sourceType: _toPigeonSourceType(options.dataSource.sourceType),
      uri: options.dataSource.uri,
      autoPlay: options.autoPlay,
      httpHeaders: options.dataSource.httpHeaders,
      options: options.options.map(_toPigeonOption).toList(),
      viewType: _toPigeonViewType(options.viewType),
    );

    final id = await _api.create(request);
    if (id != null) {
      _viewTypes[id] = options.viewType;
      _controllers.putIfAbsent(
        id,
        () => StreamController<VideoEvent>.broadcast(),
      );
    }
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) =>
      _controllers[playerId]?.stream ?? const Stream.empty();

  // ==================== 实时 PCM 输出 ====================

  @override
  Future<void> setAudioPcmEnabled(int playerId, bool enabled) {
    return _api.setAudioPcmEnabled(playerId, enabled);
  }

  @override
  Stream<AudioPcmEvent> audioPcmEventsFor(int playerId) {
    if (!_viewTypes.containsKey(playerId)) {
      return const Stream.empty();
    }

    return _pcmControllers
        .putIfAbsent(
          playerId,
          () => StreamController<AudioPcmEvent>.broadcast(
            onListen: () => _startListenPcm(playerId),
            onCancel: () => _stopListenPcm(playerId),
          ),
        )
        .stream;
  }

  void _startListenPcm(int playerId) {
    if (_pcmSubscriptions.containsKey(playerId)) return;

    final controller = _pcmControllers[playerId];
    if (controller == null || controller.isClosed) return;

    unawaited(_api.setAudioPcmEnabled(playerId, true));

    _pcmSubscriptions[playerId] =
        _rawPcmStream.where((event) => event.playerId == playerId).listen(
      (pigeonEvent) {
        if (!controller.isClosed) {
          controller.add(_fromPigeonPcmEvent(pigeonEvent));
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!controller.isClosed) {
          controller.addError(error, stackTrace);
        }
      },
    );
  }

  Future<void> _stopListenPcm(int playerId) async {
    await _pcmSubscriptions.remove(playerId)?.cancel();
    if (_viewTypes.containsKey(playerId)) {
      await _api.setAudioPcmEnabled(playerId, false);
    }
  }

  // ==================== 视图构建 ====================

  @override
  Widget buildView(int playerId) {
    final viewType = _viewTypes[playerId] ?? VideoViewType.textureView;
    switch (viewType) {
      case VideoViewType.textureView:
        return Texture(textureId: playerId);
      case VideoViewType.platformView:
        return buildPlatformView(playerId);
    }
  }

  @protected
  Widget buildPlatformView(int playerId);

  // ==================== 播放控制 ====================

  @override
  Future<void> play(int playerId) => _api.play(playerId);

  @override
  Future<void> pause(int playerId) => _api.pause(playerId);

  @override
  Future<void> stop(int playerId) => _api.stop(playerId);

  @override
  Future<void> seekTo(
    int playerId,
    Duration position, {
    bool accurate = false,
  }) =>
      _api.seekTo(playerId, position.inMilliseconds, accurate);

  @override
  Future<void> setVolume(int playerId, double volume) =>
      _api.setVolume(playerId, volume, volume);

  @override
  Future<void> setLooping(int playerId, bool looping) =>
      _api.setLooping(playerId, looping);

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) =>
      _api.setPlaybackSpeed(playerId, speed);

  @override
  Future<void> setOption(int playerId, Option option) =>
      _api.setOption(playerId, _toPigeonOption(option));

  // ==================== 状态查询 ====================

  @override
  Future<Duration> getPosition(int playerId) async =>
      Duration(milliseconds: await _api.getCurrentPosition(playerId));

  @override
  Future<Duration> getDuration(int playerId) async =>
      Duration(milliseconds: await _api.getDuration(playerId));

  @override
  Future<Duration> getPlayableDuration(int playerId) async =>
      Duration(milliseconds: await _api.getPlayableDuration(playerId));

  @override
  Future<void> setLogLevel(int playerId, LogLevel level) =>
      _api.setLogLevel(playerId, _toPigeonLogLevel(level));

  // ==================== 轨道与声道 ====================

  @override
  Future<List<TrackInfo>> getTrackInfo(int playerId) async {
    final list = await _api.getTrackInfo(playerId);
    return list
        .map(
          (p) => TrackInfo(
            index: p.index,
            trackType: _fromPigeonTrackType(p.trackType),
            language: p.language,
            codec: p.codec,
            bitrate: p.bitrate,
            width: p.width,
            height: p.height,
            frameRate: p.frameRate,
            sampleRate: p.sampleRate,
            channelCount: p.channelCount,
          ),
        )
        .toList();
  }

  @override
  Future<void> selectTrack(int playerId, int index) =>
      _api.selectTrack(playerId, index);

  @override
  Future<void> deselectTrack(int playerId, int index) =>
      _api.deselectTrack(playerId, index);

  @override
  Future<int> getSelectedTrack(int playerId, TrackType trackType) =>
      _api.getSelectedTrack(playerId, _toPigeonTrackType(trackType));

  @override
  Future<void> setAudioChannel(int playerId, AudioChannel channel) =>
      _api.setAudioChannel(playerId, _toPigeonAudioChannel(channel));

  @override
  Future<AudioChannel> getAudioChannel(int playerId) async {
    final p = await _api.getAudioChannel(playerId);
    return _fromPigeonAudioChannel(p);
  }

  // ==================== Player 专有功能 ====================

  @override
  Future<Uint8List?> snapshot(int playerId, SnapshotType type) =>
      _api.snapshot(playerId, _toPigeonSnapshotType(type));

  @override
  Future<void> stepToNextFrame(int playerId) => _api.stepToNextFrame(playerId);

  @override
  Future<void> setRotateDegrees(int playerId, double x, double y, double z) =>
      _api.setRotateDegrees(playerId, x, y, z);

  @override
  Future<RotateDegrees> getRotateDegrees(int playerId) async {
    final p = await _api.getRotateDegrees(playerId);
    return RotateDegrees(x: p.x, y: p.y, z: p.z);
  }

  @override
  Future<int> startFastRecord(int playerId, String path) =>
      _api.startFastRecord(playerId, path);

  @override
  Future<int> stopFastRecord(int playerId) => _api.stopFastRecord(playerId);

  @override
  Future<void> setScalingMode(int playerId, ScalingMode mode) =>
      _api.setScalingMode(playerId, _toPigeonScalingMode(mode));

  @override
  Future<ScalingMode> getScalingMode(int playerId) async {
    final p = await _api.getScalingMode(playerId);
    return _fromPigeonScalingMode(p);
  }

  @override
  Future<void> setBackgroundImage(int playerId, Uint8List? imageBytes) =>
      _api.setBackgroundImage(playerId, imageBytes);

  @override
  Future<void> setBackgroundBlur(
    int playerId, {
    int iterations = 3,
    double sigma = 30.0,
  }) =>
      _api.setBackgroundBlur(playerId, iterations, sigma);

  @override
  Future<void> setBackgroundColor(int playerId, Color color) =>
      _api.setBackgroundColor(playerId, color.toARGB32());

  @override
  Future<void> setColorPreference(
    int playerId, {
    required double brightness,
    required double saturation,
    required double contrast,
  }) =>
      _api.setColorPreference(
        playerId,
        brightness: brightness,
        saturation: saturation,
        contrast: contrast,
      );

  @override
  Future<bool> switchVideoDecoder(int playerId, bool useHardware) =>
      _api.switchVideoDecoder(playerId, useHardware);

  @override
  Future<PlaybackMetrics> getPlaybackMetrics(int playerId) async {
    final raw = await _api.getPlaybackMetrics(playerId);
    return PlaybackMetrics(
      tcpSpeedBytesPerSec: raw.tcpSpeedBytesPerSec,
      videoCachedDurationMs: raw.videoCachedDurationMs,
      audioCachedDurationMs: raw.audioCachedDurationMs,
      isHdrContent: raw.isHdrContent,
    );
  }

// ==================== 字幕与音画延迟 ====================
  @override
  Future<bool> loadThenActiveSubtitle(int playerId, String path) =>
      _api.loadThenActiveSubtitle(playerId, path);

  @override
  Future<int> addOnlyExternalSubtitle(int playerId, String path) =>
      _api.addOnlyExternalSubtitle(playerId, path);

  @override
  Future<int> addOnlyExternalSubtitles(int playerId, List<String> paths) =>
      _api.addOnlyExternalSubtitles(playerId, paths);

  @override
  Future setSubtitlePreference(int playerId, SubtitleConfig? config) =>
      _api.setSubtitlePreference(
        playerId,
        config == null
            ? null
            : PlatformSubtitleConfig(
                scale: config.scale,
                bottomMargin: config.bottomMargin,
                forceOverride: config.forceOverride,
                fontName: config.fontName,
                primaryColour: config.primaryColour,
                secondaryColour: config.secondaryColour,
                backColour: config.backColour,
                outlineColour: config.outlineColour,
                outline: config.outline,
                fontsDir: config.fontsDir,
              ),
      );

  @override
  Future setSubtitleExtraDelay(int playerId, double delay) =>
      _api.setSubtitleExtraDelay(playerId, delay);

  @override
  Future<double> getSubtitleExtraDelay(int playerId) =>
      _api.getSubtitleExtraDelay(playerId);

  @override
  Future setAudioExtraDelay(int playerId, double delay) =>
      _api.setAudioExtraDelay(playerId, delay);

  @override
  Future<double> getAudioExtraDelay(int playerId) =>
      _api.getAudioExtraDelay(playerId);

// ==================== 类型转换辅助方法 ====================
  AudioPcmEvent _fromPigeonPcmEvent(PlatformAudioPcmEvent e) {
    final Int16List pcm16;
    if (e.isFlushed || e.bytes.isEmpty) {
      pcm16 = Int16List(0);
    } else if (e.bytes.offsetInBytes.isEven) {
      pcm16 = e.bytes.buffer.asInt16List(
        e.bytes.offsetInBytes,
        e.bytes.lengthInBytes ~/ 2,
      );
    } else {
      pcm16 = Uint8List.fromList(e.bytes).buffer.asInt16List();
    }
    return AudioPcmEvent(
      playerId: e.playerId,
      samples: pcm16,
      sampleRate: e.sampleRate,
      channels: e.channels,
      isFlushed: e.isFlushed,
    );
  }

  PlatformLogLevel _toPigeonLogLevel(LogLevel level) => switch (level) {
        LogLevel.unknown => PlatformLogLevel.unknown,
        LogLevel.defaultLevel => PlatformLogLevel.defaultLevel,
        LogLevel.verbose => PlatformLogLevel.verbose,
        LogLevel.debug => PlatformLogLevel.debug,
        LogLevel.info => PlatformLogLevel.info,
        LogLevel.warn => PlatformLogLevel.warn,
        LogLevel.error => PlatformLogLevel.error,
        LogLevel.fatal => PlatformLogLevel.fatal,
        LogLevel.silent => PlatformLogLevel.silent,
      };

  PlatformVideoViewType _toPigeonViewType(VideoViewType type) => switch (type) {
        VideoViewType.textureView => PlatformVideoViewType.textureView,
        VideoViewType.platformView => PlatformVideoViewType.platformView,
      };

  PlatformOption _toPigeonOption(Option o) => PlatformOption(
        category: _toPigeonCategory(o.category),
        key: o.key,
        value: o.value,
      );

  PlatformOptionCategory _toPigeonCategory(OptionCategory c) => switch (c) {
        OptionCategory.format => PlatformOptionCategory.format,
        OptionCategory.codec => PlatformOptionCategory.codec,
        OptionCategory.sws => PlatformOptionCategory.sws,
        OptionCategory.player => PlatformOptionCategory.player,
      };

  PlatformSourceType _toPigeonSourceType(DataSourceType type) => switch (type) {
        DataSourceType.network => PlatformSourceType.network,
        DataSourceType.file => PlatformSourceType.file,
        DataSourceType.contentUri => PlatformSourceType.contentUri,
      };

  PlatformTrackType _toPigeonTrackType(TrackType type) => switch (type) {
        TrackType.unknown => PlatformTrackType.unknown,
        TrackType.video => PlatformTrackType.video,
        TrackType.audio => PlatformTrackType.audio,
        TrackType.timedText => PlatformTrackType.timedText,
        TrackType.subtitle => PlatformTrackType.subtitle,
        TrackType.metadata => PlatformTrackType.metadata,
      };

  TrackType _fromPigeonTrackType(PlatformTrackType type) => switch (type) {
        PlatformTrackType.unknown => TrackType.unknown,
        PlatformTrackType.video => TrackType.video,
        PlatformTrackType.audio => TrackType.audio,
        PlatformTrackType.timedText => TrackType.timedText,
        PlatformTrackType.subtitle => TrackType.subtitle,
        PlatformTrackType.metadata => TrackType.metadata,
      };

  PlatformSnapshotType _toPigeonSnapshotType(SnapshotType t) => switch (t) {
        SnapshotType.origin => PlatformSnapshotType.origin,
        SnapshotType.screen => PlatformSnapshotType.screen,
        SnapshotType.effectOrigin => PlatformSnapshotType.effectOrigin,
        SnapshotType.effectSubtitleOrigin =>
          PlatformSnapshotType.effectSubtitleOrigin,
      };

  PlatformScalingMode _toPigeonScalingMode(ScalingMode m) => switch (m) {
        ScalingMode.aspectFit => PlatformScalingMode.aspectFit,
        ScalingMode.aspectFill => PlatformScalingMode.aspectFill,
        ScalingMode.fill => PlatformScalingMode.fill,
      };

  ScalingMode _fromPigeonScalingMode(PlatformScalingMode m) => switch (m) {
        PlatformScalingMode.aspectFit => ScalingMode.aspectFit,
        PlatformScalingMode.aspectFill => ScalingMode.aspectFill,
        PlatformScalingMode.fill => ScalingMode.fill,
      };

  PlatformAudioChannel _toPigeonAudioChannel(AudioChannel c) => switch (c) {
        AudioChannel.stereo => PlatformAudioChannel.stereo,
        AudioChannel.right => PlatformAudioChannel.right,
        AudioChannel.left => PlatformAudioChannel.left,
      };

  AudioChannel _fromPigeonAudioChannel(PlatformAudioChannel c) => switch (c) {
        PlatformAudioChannel.stereo => AudioChannel.stereo,
        PlatformAudioChannel.right => AudioChannel.right,
        PlatformAudioChannel.left => AudioChannel.left,
      };

  VideoEvent _fromPigeonEvent(PlatformVideoEvent e) {
    return VideoEvent(
      playerId: e.playerId,
      eventType: _fromPigeonEventType(e.eventType),
      durationMs: e.durationMs,
      width: e.width,
      height: e.height,
      sarNum: e.sarNum,
      sarDen: e.sarDen,
      playbackState: e.playbackState != null
          ? _fromPigeonPlaybackState(e.playbackState!)
          : null,
      loadState: e.loadState,
      firstFrameCostMs: e.firstFrameCostMs,
      seekFirstFrameCostMs: e.seekFirstFrameCostMs,
      text: e.text,
      what: e.what,
      extra: e.extra,
      errorMessage: e.errorMessage,
    );
  }

  VideoEventType _fromPigeonEventType(PlatformVideoEventType type) =>
      switch (type) {
        PlatformVideoEventType.initialized => VideoEventType.initialized,
        PlatformVideoEventType.completed => VideoEventType.completed,
        PlatformVideoEventType.seekComplete => VideoEventType.seekComplete,
        PlatformVideoEventType.videoSizeChanged =>
          VideoEventType.videoSizeChanged,
        PlatformVideoEventType.timedText => VideoEventType.timedText,
        PlatformVideoEventType.error => VideoEventType.error,
        PlatformVideoEventType.videoRenderingStart =>
          VideoEventType.videoRenderingStart,
        PlatformVideoEventType.bufferingStart => VideoEventType.bufferingStart,
        PlatformVideoEventType.bufferingEnd => VideoEventType.bufferingEnd,
        PlatformVideoEventType.playbackStateChanged =>
          VideoEventType.playbackStateChanged,
        PlatformVideoEventType.afterSeekFirstFrame =>
          VideoEventType.afterSeekFirstFrame,
        PlatformVideoEventType.unknown => VideoEventType.unknown,
      };

  PlaybackState _fromPigeonPlaybackState(PlatformPlaybackState state) =>
      switch (state) {
        PlatformPlaybackState.idle => PlaybackState.idle,
        PlatformPlaybackState.initialized => PlaybackState.initialized,
        PlatformPlaybackState.preparing => PlaybackState.preparing,
        PlatformPlaybackState.prepared => PlaybackState.prepared,
        PlatformPlaybackState.started => PlaybackState.started,
        PlatformPlaybackState.paused => PlaybackState.paused,
        PlatformPlaybackState.completed => PlaybackState.completed,
        PlatformPlaybackState.stopped => PlaybackState.stopped,
        PlatformPlaybackState.error => PlaybackState.error,
        PlatformPlaybackState.unknown => PlaybackState.unknown,
      };
}
