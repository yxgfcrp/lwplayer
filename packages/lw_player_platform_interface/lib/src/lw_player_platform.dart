import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'enums.dart';
import 'models.dart';

/// `LwPlayer` 插件的跨平台抽象接口基类
///
/// 各平台实现包（如 `lw_player_android`、`lw_player_ios`）必须继承此类并注册为默认实例。
abstract class LwPlayerPlatform extends PlatformInterface {
  LwPlayerPlatform() : super(token: _token);

  static final Object _token = Object();

  static LwPlayerPlatform _instance = _PlaceholderLwPlayerPlatform();

  static LwPlayerPlatform get instance => _instance;

  static set instance(LwPlayerPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  // ==================== 生命周期与视图 ====================

  /// 根据 [options] 创建原生播放器实例，并返回唯一标识 `playerId`
  Future<int?> create(CreationOptions options) {
    throw UnimplementedError('create() has not been implemented.');
  }

  /// 销毁指定 [playerId] 对应的原生播放器并释放纹理/视图资源
  Future<void> dispose(int playerId) {
    throw UnimplementedError('dispose() has not been implemented.');
  }

  /// 构建渲染视频画面的平台视图
  Widget buildView(int playerId) {
    throw UnimplementedError('buildView() has not been implemented.');
  }

  /// 订阅指定 [playerId] 的原生异步事件流
  Stream<VideoEvent> videoEventsFor(int playerId) {
    throw UnimplementedError('videoEventsFor() has not been implemented.');
  }

  // ==================== 基础播放控制 ====================

  /// 开始或恢复播放
  Future<void> play(int playerId) {
    throw UnimplementedError('play() has not been implemented.');
  }

  /// 暂停播放
  Future<void> pause(int playerId) {
    throw UnimplementedError('pause() has not been implemented.');
  }

  /// 停止播放
  Future<void> stop(int playerId) {
    throw UnimplementedError('stop() has not been implemented.');
  }

  /// 跳转到指定播放位置 [position]
  /// [accurate] 是否开启精准 Seek（默认 false，快速定位关键帧；true 为精确到毫秒）
  Future<void> seekTo(
    int playerId,
    Duration position, {
    bool accurate = false,
  }) {
    throw UnimplementedError('seekTo() has not been implemented.');
  }

  /// 设置播放器音量（范围 0.0 ~ 1.0）
  Future<void> setVolume(int playerId, double volume) {
    throw UnimplementedError('setVolume() has not been implemented.');
  }

  /// 设置是否循环播放
  Future<void> setLooping(int playerId, bool looping) {
    throw UnimplementedError('setLooping() has not been implemented.');
  }

  /// 设置播放倍速（默认 `1.0`，必须大于 `0`）
  Future<void> setPlaybackSpeed(int playerId, double speed) {
    throw UnimplementedError('setPlaybackSpeed() has not been implemented.');
  }

  /// 动态设置单个底层播放器参数
  Future<void> setOption(int playerId, Option option) {
    throw UnimplementedError('setOption() has not been implemented.');
  }

  // ==================== 状态查询 ====================

  /// 获取当前已播放进度
  Future<Duration> getPosition(int playerId) {
    throw UnimplementedError('getPosition() has not been implemented.');
  }

  /// 获取媒体总时长
  Future<Duration> getDuration(int playerId) {
    throw UnimplementedError('getDuration() has not been implemented.');
  }

  /// 获取当前已缓冲的可播放时长
  Future<Duration> getPlayableDuration(int playerId) {
    throw UnimplementedError('getPlayableDuration() has not been implemented.');
  }

  Future<void> setLogLevel(int playerId, LogLevel level) {
    throw UnimplementedError('setLogLevel() has not been implemented.');
  }

  // ==================== 轨道与声道 ====================

  /// 获取当前媒体的所有音视频及字幕轨道列表
  Future<List<TrackInfo>> getTrackInfo(int playerId) {
    throw UnimplementedError('getTrackInfo() has not been implemented.');
  }

  /// 激活并切换到指定索引 index 的轨道
  Future<void> selectTrack(int playerId, int index) {
    throw UnimplementedError('selectTrack() has not been implemented.');
  }

  /// 关闭指定索引 index 的轨道
  Future<void> deselectTrack(int playerId, int index) {
    throw UnimplementedError('deselectTrack() has not been implemented.');
  }

  /// 查询指定轨道类型当前选中的轨道索引（未选中返回 `-1`）
  Future<int> getSelectedTrack(int playerId, TrackType trackType) {
    throw UnimplementedError('getSelectedTrack() has not been implemented.');
  }

  /// 切换音频输出声道模式（立体声 / 左声道 / 右声道）
  Future<void> setAudioChannel(int playerId, AudioChannel channel) {
    throw UnimplementedError('setAudioChannel() has not been implemented.');
  }

  /// 获取当前音频输出声道模式
  Future<AudioChannel> getAudioChannel(int playerId) {
    throw UnimplementedError('getAudioChannel() has not been implemented.');
  }

  /// 一次添加多个外挂字幕文件；返回实际添加成功的数量。
  Future<int> addOnlyExternalSubtitles(int playerId, List<String> paths) {
    throw UnimplementedError(
      'addOnlyExternalSubtitles() has not been implemented.',
    );
  }

  // ==================== Player 专有功能 ====================

  /// 截取当前画面并返回字节数据
  Future<Uint8List?> snapshot(int playerId, SnapshotType type) {
    throw UnimplementedError('snapshot() has not been implemented.');
  }

  /// 逐帧步进到下一帧（帧步进预览）
  Future<void> stepToNextFrame(int playerId) {
    throw UnimplementedError('stepToNextFrame() has not been implemented.');
  }

  /// 设置画面在 X / Y / Z 轴的旋转角度
  Future<void> setRotateDegrees(int playerId, double x, double y, double z) {
    throw UnimplementedError('setRotateDegrees() has not been implemented.');
  }

  /// 获取当前画面在 X / Y / Z 轴的旋转角度
  Future<RotateDegrees> getRotateDegrees(int playerId) {
    throw UnimplementedError('getRotateDegrees() has not been implemented.');
  }

  /// 设置视频画面填充缩放模式
  Future<void> setScalingMode(int playerId, ScalingMode mode) {
    throw UnimplementedError('setScalingMode() has not been implemented.');
  }

  /// 获取当前视频画面填充缩放模式
  Future<ScalingMode> getScalingMode(int playerId) {
    throw UnimplementedError('getScalingMode() has not been implemented.');
  }

  /// 设置高斯模糊背景图（传 null 清除）
  Future<void> setBackgroundImage(int playerId, Uint8List? imageBytes) {
    throw UnimplementedError('setBackgroundImage() has not been implemented.');
  }

  /// 设置背景高斯模糊参数（[iterations] 迭代次数默认 3，[sigma] 模糊半径默认 30.0）
  Future<void> setBackgroundBlur(
    int playerId, {
    int iterations = 3,
    double sigma = 30.0,
  }) {
    throw UnimplementedError('setBackgroundBlur() has not been implemented.');
  }

  /// 设置无视频区域（黑边）纯色背景
  Future<void> setBackgroundColor(int playerId, Color color) {
    throw UnimplementedError('setBackgroundColor() has not been implemented.');
  }

  /// 获取实时播放指标与诊断信息
  Future<PlaybackMetrics> getPlaybackMetrics(int playerId) {
    throw UnimplementedError('getPlaybackMetrics() has not been implemented.');
  }

  /// 动态切换视频解码器（无感切换，不断播）
  Future<bool> switchVideoDecoder(int playerId, bool useHardware) {
    throw UnimplementedError('switchVideoDecoder() has not been implemented.');
  }

  /// 开始无损流拷贝录制（将当前播放的音视频流保存到本地 [path]）
  Future<int> startFastRecord(int playerId, String path) {
    throw UnimplementedError('startFastRecord() has not been implemented.');
  }

  /// 停止录制并完成文件封装
  Future<int> stopFastRecord(int playerId) {
    throw UnimplementedError('stopFastRecord() has not been implemented.');
  }

  /// 调节视频画面色彩参数（亮度、饱和度、对比度）
  Future<void> setColorPreference(
    int playerId, {
    required double brightness,
    required double saturation,
    required double contrast,
  }) {
    throw UnimplementedError('setColorPreference() has not been implemented.');
  }

  // ==================== 字幕与音画延迟 ====================

  /// 加载并立即激活外挂字幕文件（支持本地路径或网络 URL）
  Future<bool> loadThenActiveSubtitle(int playerId, String path) {
    throw UnimplementedError(
      'loadThenActiveSubtitle() has not been implemented.',
    );
  }

  /// 仅挂载外挂字幕文件（支持本地路径或网络 URL）但不立即激活
  /// 若需获取新挂载字幕的轨道索引，请在添加成功后重新调用 [getTrackInfo] 查询。
  Future<int> addOnlyExternalSubtitle(int playerId, String path) {
    throw UnimplementedError(
      'addOnlyExternalSubtitle() has not been implemented.',
    );
  }

  /// 设置字幕渲染样式偏好
  Future<void> setSubtitlePreference(int playerId, SubtitleConfig? config) {
    throw UnimplementedError(
      'setSubtitlePreference() has not been implemented.',
    );
  }

  /// 设置字幕额外时间延迟（单位：秒，正数延后，负数提前）
  Future<void> setSubtitleExtraDelay(int playerId, double delay) {
    throw UnimplementedError(
      'setSubtitleExtraDelay() has not been implemented.',
    );
  }

  /// 获取当前字幕额外时间延迟（单位：秒）
  Future<double> getSubtitleExtraDelay(int playerId) {
    throw UnimplementedError(
      'getSubtitleExtraDelay() has not been implemented.',
    );
  }

  /// 设置音频额外时间延迟（单位：秒，正数延后，负数提前）
  Future<void> setAudioExtraDelay(int playerId, double delay) {
    throw UnimplementedError('setAudioExtraDelay() has not been implemented.');
  }

  /// 获取当前音频额外时间延迟（单位：秒）
  Future<double> getAudioExtraDelay(int playerId) {
    throw UnimplementedError(
      'getAudioExtraDelay() has not been implemented.',
    );
  }

  // ==================== 实时 PCM 输出 ====================

  /// 订阅指定 [playerId] 的实时 PCM 音频数据流
  ///
  /// 首次监听时原生侧才会注册 `OnAudioSamplesListener` 并开始推送；
  /// 所有订阅者取消后原生侧自动停止回调以节省资源。
  Stream<AudioPcmEvent> audioPcmEventsFor(int playerId) {
    throw UnimplementedError('audioPcmEventsFor() has not been implemented.');
  }

  /// 显式开启或关闭指定 [playerId] 的底层 PCM 采样监听开关
  Future<void> setAudioPcmEnabled(int playerId, bool enabled) {
    throw UnimplementedError('setAudioPcmEnabled() has not been implemented.');
  }
}

class _PlaceholderLwPlayerPlatform extends LwPlayerPlatform {}
