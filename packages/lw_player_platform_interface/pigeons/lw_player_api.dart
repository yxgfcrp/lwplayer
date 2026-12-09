import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(PigeonOptions(
  dartOut: 'lib/src/lw_player_api.g.dart',
  kotlinOut:
      '../lw_player_android/android/src/main/kotlin/com/nb/lw_player/LwPlayerApi.g.kt',
  kotlinOptions: KotlinOptions(package: 'com.nb.lw_player'),
  swiftOut:
      '../lw_player_ios/ios/lw_player_ios/Sources/lw_player_ios/LwPlayerApi.g.swift',
  swiftOptions: SwiftOptions(),
))
enum PlatformSourceType {
  file,
  contentUri,
  network,
}

enum PlatformVideoViewType {
  textureView,
  platformView,
}

enum PlatformOptionCategory {
  format,
  codec,
  sws,
  player,
}

enum PlatformTrackType {
  unknown,
  video,
  audio,
  timedText,
  subtitle,
  metadata,
}

enum PlatformAudioChannel {
  stereo,
  right,
  left,
}

enum PlatformScalingMode {
  aspectFit,
  aspectFill,
  fill,
}

enum PlatformSnapshotType {
  origin,
  screen,
  effectOrigin,
  effectSubtitleOrigin,
}

enum PlatformPlaybackState {
  unknown,
  idle,
  initialized,
  preparing,
  prepared,
  started,
  paused,
  completed,
  stopped,
  error,
}

enum PlatformVideoEventType {
  initialized,
  completed,
  bufferingStart,
  bufferingEnd,
  seekComplete,
  videoSizeChanged,
  playbackStateChanged,
  videoRenderingStart,
  afterSeekFirstFrame,
  timedText,
  error,
  unknown,
}

enum PlatformLogLevel {
  unknown,
  defaultLevel,
  verbose,
  debug,
  info,
  warn,
  error,
  fatal,
  silent,
}

// ==================== 协议数据模型 ====================

class PlatformOption {
  PlatformOption({
    required this.category,
    required this.key,
    required this.value,
  });

  PlatformOptionCategory category;
  String key;
  Object value;
}

class PlatformCreateRequest {
  PlatformCreateRequest({
    required this.sourceType,
    required this.uri,
    required this.autoPlay,
    required this.httpHeaders,
    required this.options,
    required this.viewType,
  });

  PlatformSourceType sourceType;
  String uri;
  bool autoPlay;
  Map<String, String> httpHeaders;
  List<PlatformOption> options;
  PlatformVideoViewType viewType;
}

class PlatformRotateDegrees {
  PlatformRotateDegrees({
    required this.x,
    required this.y,
    required this.z,
  });

  double x;
  double y;
  double z;
}

class PlatformTrackInfo {
  PlatformTrackInfo({
    required this.index,
    required this.trackType,
    this.language,
    this.codec,
    this.bitrate,
    this.width,
    this.height,
    this.frameRate,
    this.sampleRate,
    this.channelCount,
  });

  int index;
  PlatformTrackType trackType;
  String? language;
  String? codec;
  int? bitrate;
  int? width;
  int? height;
  double? frameRate;
  int? sampleRate;
  int? channelCount;
}

class PlatformSubtitleConfig {
  PlatformSubtitleConfig({
    required this.scale,
    required this.bottomMargin,
    required this.forceOverride,
    required this.fontName,
    required this.primaryColour,
    required this.secondaryColour,
    required this.backColour,
    required this.outlineColour,
    required this.outline,
    required this.fontsDir,
  });

  double scale;
  double bottomMargin;
  int forceOverride;
  String fontName;
  int primaryColour;
  int secondaryColour;
  int backColour;
  int outlineColour;
  double outline;
  String fontsDir;
}

class PlatformPlaybackMetrics {
  PlatformPlaybackMetrics({
    required this.tcpSpeedBytesPerSec,
    required this.videoCachedDurationMs,
    required this.audioCachedDurationMs,
    required this.isHdrContent,
  });

  int tcpSpeedBytesPerSec;
  int videoCachedDurationMs;
  int audioCachedDurationMs;
  bool isHdrContent;
}

class PlatformVideoEvent {
  PlatformVideoEvent({
    required this.playerId,
    required this.eventType,
    this.durationMs,
    this.width,
    this.height,
    this.sarNum,
    this.sarDen,
    this.playbackState,
    this.loadState,
    this.firstFrameCostMs,
    this.seekFirstFrameCostMs,
    this.text,
    this.what,
    this.extra,
    this.errorMessage,
  });

  int playerId;
  PlatformVideoEventType eventType;
  int? durationMs;
  int? width;
  int? height;
  int? sarNum;
  int? sarDen;
  PlatformPlaybackState? playbackState;
  int? loadState;
  int? firstFrameCostMs;
  int? seekFirstFrameCostMs;
  String? text;
  int? what;
  int? extra;
  String? errorMessage;
}

class PlatformAudioPcmEvent {
  PlatformAudioPcmEvent({
    required this.playerId,
    required this.bytes,
    required this.sampleRate,
    required this.channels,
    required this.isFlushed,
  });

  int playerId;
  Uint8List bytes;
  int sampleRate;
  int channels;
  bool isFlushed;
}

// ==================== 宿主通信接口 (Dart -> Native) ====================

@HostApi()
abstract class LwPlayerApi {
  int? create(PlatformCreateRequest request);

  void dispose(int playerId);

  void play(int playerId);

  void pause(int playerId);

  void stop(int playerId);

  void seekTo(int playerId, int positionMs, bool accurate);

  void setVolume(int playerId, double leftVolume, double rightVolume);

  void setLooping(int playerId, bool looping);

  void setPlaybackSpeed(int playerId, double speed);

  void setOption(int playerId, PlatformOption option);

  int getCurrentPosition(int playerId);

  int getDuration(int playerId);

  int getPlayableDuration(int playerId);

  void setLogLevel(int playerId, PlatformLogLevel level);

  List<PlatformTrackInfo> getTrackInfo(int playerId);

  void selectTrack(int playerId, int index);

  void deselectTrack(int playerId, int index);

  int getSelectedTrack(int playerId, PlatformTrackType trackType);

  void setAudioChannel(int playerId, PlatformAudioChannel channel);

  PlatformAudioChannel getAudioChannel(int playerId);

  @async
  Uint8List? snapshot(int playerId, PlatformSnapshotType type);

  void stepToNextFrame(int playerId);

  void setRotateDegrees(int playerId, double x, double y, double z);

  PlatformRotateDegrees getRotateDegrees(int playerId);

  int startFastRecord(int playerId, String path);

  int stopFastRecord(int playerId);

  void setScalingMode(int playerId, PlatformScalingMode mode);

  PlatformScalingMode getScalingMode(int playerId);

  @async
  void setBackgroundImage(int playerId, Uint8List? imageBytes);

  void setBackgroundBlur(int playerId, int iterations, double sigma);

  void setBackgroundColor(int playerId, int color);

  PlatformPlaybackMetrics getPlaybackMetrics(int playerId);

  void setColorPreference(int playerId,
      {required double brightness,
      required double saturation,
      required double contrast});

  bool switchVideoDecoder(int playerId, bool useHardware);

  bool loadThenActiveSubtitle(int playerId, String path);

  int addOnlyExternalSubtitle(int playerId, String path);

  int addOnlyExternalSubtitles(int playerId, List<String> paths);

  void setSubtitlePreference(int playerId, PlatformSubtitleConfig? config);

  void setSubtitleExtraDelay(int playerId, double delay);

  double getSubtitleExtraDelay(int playerId);

  void setAudioExtraDelay(int playerId, double delay);

  double getAudioExtraDelay(int playerId);

  void setAudioPcmEnabled(int playerId, bool enabled);
}

@EventChannelApi()
abstract class LwPlayerEventApi {
  PlatformVideoEvent videoEvents();

  PlatformAudioPcmEvent audioPcmEvents();
}
