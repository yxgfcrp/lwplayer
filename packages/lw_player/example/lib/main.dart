import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:fsplayer/fsplayer.dart';

class _PcmDebugInfo {
  const _PcmDebugInfo({
    this.sampleRate = 0,
    this.channels = 0,
    this.sampleCount = 0,
    this.peakLevel = 0.0,
    this.previewSamples = const [],
    this.frameCount = 0,
    this.isFlushed = false,
  });

  final int sampleRate;
  final int channels;
  final int sampleCount;
  final double peakLevel;
  final List<int> previewSamples;
  final int frameCount;
  final bool isFlushed;
}

const String kVideoUrl =
    'https://sf1-cdn-tos.huoshanstatic.com/obj/media-fe/xgplayer_doc_video/hls/xgplayer-demo.m3u8';
const String kSubtitleUrl = '在线字幕url';
const String kOnlySubtitleUrl = '在线字幕url';

final List<FsOption> kDefaultOptions = [
  FsOption.player('videotoolbox', 1),
  FsOption.format('probesize', 102400),
  FsOption.format('analyzeduration', 200000),
];

const String kAssContent = '''[Script Info]
Title: FSPlayer ASS Style Test
ScriptType: v4.00+
PlayResX: 1280
PlayResY: 720
ScaledBorderAndShadow: yes
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,44,&H00FFFFFF,&H0000FFFF,&H00FF6600,&H80000000,-1,0,0,0,100,100,0,0,1,2.5,1,2,30,30,35,1
Style: TopNote,Arial,36,&H0000FF7F,&H0000FFFF,&H00003300,&H99000000,-1,0,0,0,100,100,0,0,3,2,0,8,30,30,30,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:05.00,Default,,0,0,0,,【第1条】1s~5s 显示4s，间隔4s
Dialogue: 0,0:00:09.00,0:00:14.00,TopNote,,0,0,0,,▲ 第2条（顶部）9s~14s 显示5s，间隔4s
Dialogue: 0,0:00:18.00,0:00:22.00,Default,,0,0,0,,【第3条】18s~22s 显示4s，间隔5s
Dialogue: 0,0:00:27.00,0:00:33.00,Default,,0,0,0,,【第4条】27s~33s 显示6s，间隔5s
Dialogue: 0,0:00:38.00,0:00:42.00,TopNote,,0,0,0,,▲ 第5条（顶部）38s~42s 显示4s，间隔4s
Dialogue: 0,0:00:46.00,0:00:51.00,Default,,0,0,0,,【第6条】46s~51s 显示5s，间隔4s
Dialogue: 0,0:00:55.00,0:00:59.00,Default,,0,0,0,,【第7条】55s~59s 显示4s，间隔6s
Dialogue: 0,0:01:05.00,0:01:10.00,TopNote,,0,0,0,,▲ 第8条（顶部）65s~70s 显示5s，间隔6s
Dialogue: 0,0:01:16.00,0:01:22.00,Default,,0,0,0,,【第9条】76s~82s 显示6s，间隔6s
Dialogue: 0,0:01:28.00,0:01:34.00,Default,,0,0,0,,【第10条】88s~94s 显示6s 收尾（超出视频尾部可忽略）
''';

const String kAssContent1 = '''[Script Info]
Title: FSPlayer ASS Style Test
ScriptType: v4.00+
PlayResX: 1280
PlayResY: 720
ScaledBorderAndShadow: yes
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,56,&H0000FFFF,&H000000FF,&H00101010,&HAA000000,-1,0,0,0,100,100,0,0,1,3.5,2,2,40,40,50,1
Style: TopNote,Arial,48,&H00FFFF00,&H0000FFFF,&H00101010,&HAA000000,-1,0,0,0,100,100,0,0,3,3,1.5,8,40,40,45,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:00.50,0:00:04.00,Default,,0,0,0,,【测试1】0.5s~4s 加载后应立刻可见
Dialogue: 0,0:00:05.00,0:00:09.00,TopNote,,0,0,0,,▲ 【测试2】5s~9s 顶部样式
Dialogue: 0,0:00:10.00,0:00:14.00,Default,,0,0,0,,【测试3】10s~14s 普通样式
Dialogue: 0,0:00:16.00,0:00:20.00,Default,,0,0,0,,【测试4】16s~20s 挂载后检查
Dialogue: 0,0:00:22.00,0:00:26.00,TopNote,,0,0,0,,▲ 【测试5】22s~26s 切轨道后检查
Dialogue: 0,0:00:28.00,0:00:33.00,Default,,0,0,0,,【测试6】28s~33s 切回默认轨检查
Dialogue: 0,0:00:36.00,0:00:41.00,Default,,0,0,0,,【测试7】36s~41s 间隔5s
Dialogue: 0,0:00:44.00,0:00:49.00,TopNote,,0,0,0,,▲ 【测试8】44s~49s 间隔5s
Dialogue: 0,0:00:52.00,0:00:57.00,Default,,0,0,0,,【测试9】52s~57s 间隔5s
Dialogue: 0,0:01:00.00,0:01:06.00,Default,,0,0,0,,【测试10】60s~66s 收尾
''';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FSPlayer Demo',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3F51B5),
          brightness: Brightness.dark,
        ),
        cardTheme: const CardThemeData(
          elevation: 0,
          margin: EdgeInsets.only(top: 8),
          shape: RoundedRectangleBorder(
            side: BorderSide(color: Color(0xFF2A2A2A)),
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ),
      ),
      home: const FsPlayerFullDemoPage(),
    );
  }
}

class FsPlayerFullDemoPage extends StatefulWidget {
  const FsPlayerFullDemoPage({super.key});

  @override
  State<FsPlayerFullDemoPage> createState() => _FsPlayerFullDemoPageState();
}

class _FsPlayerFullDemoPageState extends State<FsPlayerFullDemoPage> {
  late FsPlayerController _controller;

  FsVideoViewType _currentViewType = FsVideoViewType.textureView;
  String _statusLog = '准备初始化...';

  String? _lastRecordPath;
  double _speed = 1.0;
  double _volume = 1.0;
  double _brightness = 1.0;
  double _saturation = 1.0;
  double _contrast = 1.0;
  double _rotX = 0, _rotY = 0, _rotZ = 0;

  // PCM
  StreamSubscription<FsAudioPcmEvent>? _pcmSub;
  bool _isPcmListening = false;
  final ValueNotifier<_PcmDebugInfo> _pcmNotifier = ValueNotifier(
    const _PcmDebugInfo(),
  );

  final ValueNotifier<FsPlaybackMetrics> _metricsNotifier =
      ValueNotifier<FsPlaybackMetrics>(const FsPlaybackMetrics());

  @override
  void initState() {
    super.initState();
    _controller = _makeController(_currentViewType);
    _controller
        .initialize()
        .then((_) => _log('初始化成功'))
        .catchError((e) => _log('初始化失败: $e'));
  }

  // ==================== PCM ====================
  void _startPcmListen() {
    _pcmSub?.cancel();
    _isPcmListening = true;
    _pcmSub = _controller.onAudioPcm.listen((event) {
      if (event.isFlushed || event.samples.isEmpty) {
        _pcmNotifier.value = _PcmDebugInfo(
          sampleRate: event.sampleRate,
          channels: event.channels,
          isFlushed: true,
        );
        return;
      }
      int maxAmp = 0;
      final samples = event.samples;
      for (int i = 0; i < samples.length; i++) {
        final amp = samples[i].abs();
        if (amp > maxAmp) maxAmp = amp;
      }
      final previewCount = samples.length < 12 ? samples.length : 12;
      final preview = samples.sublist(0, previewCount).toList();
      _pcmNotifier.value = _PcmDebugInfo(
        sampleRate: event.sampleRate,
        channels: event.channels,
        sampleCount: samples.length,
        peakLevel: (maxAmp / 32768.0).clamp(0.0, 1.0),
        previewSamples: preview,
        frameCount: _pcmNotifier.value.frameCount + 1,
      );
    });
    _log('已开启实时 PCM 监听');
  }

  Future<void> _stopPcmListen() async {
    await _pcmSub?.cancel();
    _pcmSub = null;
    _isPcmListening = false;
    _pcmNotifier.value = const _PcmDebugInfo();
    _log('已关闭 PCM 监听');
  }

  FsPlayerController _makeController(FsVideoViewType type) {
    return FsPlayerController.network(
      Uri.parse(kVideoUrl),
      autoPlay: true,
      viewType: type,
      options: kDefaultOptions,
    );
  }

  @override
  void dispose() {
    _metricsNotifier.dispose();
    _controller.dispose();
    _pcmSub?.cancel();
    _pcmNotifier.dispose();
    super.dispose();
  }

  Future<void> _switchView(FsVideoViewType type) async {
    await _pcmSub?.cancel();
    _pcmSub = null;
    await _controller.dispose();
    final c = _makeController(type);
    _currentViewType = type;
    _controller = c;
    await c.initialize();
    _log('视图切换: ${type.name}');
    if (_isPcmListening) _startPcmListen();
  }

  void _log(String msg) {
    if (!mounted) return;
    setState(() => _statusLog = msg);
  }

  // ==================== 旋转 / 色彩 辅助 ====================
  double _clampRot(double v) => ((v + 180) % 360) - 180;

  void _addRotate({double dx = 0, double dy = 0, double dz = 0}) {
    _rotX = _clampRot(_rotX + dx);
    _rotY = _clampRot(_rotY + dy);
    _rotZ = _clampRot(_rotZ + dz);
    _controller.setRotateDegrees(_rotX, _rotY, _rotZ);
    _log('旋转 X:${_rotX.toInt()} Y:${_rotY.toInt()} Z:${_rotZ.toInt()}');
  }

  void _resetRotate({required String axis}) {
    switch (axis) {
      case 'X':
        _rotX = 0;
        break;
      case 'Y':
        _rotY = 0;
        break;
      case 'Z':
        _rotZ = 0;
        break;
    }
    _controller.setRotateDegrees(_rotX, _rotY, _rotZ);
    _log('旋转 $axis 归零');
  }

  void _resetRotateAll() {
    _rotX = _rotY = _rotZ = 0;
    _controller.setRotateDegrees(0, 0, 0);
    _log('旋转全部归零');
  }

  void _applyColor() {
    _controller.setColorPreference(
      brightness: _brightness,
      saturation: _saturation,
      contrast: _contrast,
    );
    _log(
      '色彩 亮:${_brightness.toStringAsFixed(1)} '
      '饱:${_saturation.toStringAsFixed(1)} '
      '对:${_contrast.toStringAsFixed(1)}',
    );
  }

  void _addColor({
    double dBrightness = 0,
    double dSaturation = 0,
    double dContrast = 0,
  }) {
    _brightness = (_brightness + dBrightness).clamp(0.0, 2.0);
    _saturation = (_saturation + dSaturation).clamp(0.0, 2.0);
    _contrast = (_contrast + dContrast).clamp(0.0, 2.0);
    _applyColor();
  }

  void _resetColor({required String which}) {
    switch (which) {
      case '亮度':
        _brightness = 1.0;
        break;
      case '饱和度':
        _saturation = 1.0;
        break;
      case '对比度':
        _contrast = 1.0;
        break;
    }
    _applyColor();
  }

  void _resetColorAll() {
    _brightness = _saturation = _contrast = 1.0;
    _applyColor();
  }

  // ==================== UI ====================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('FSPlayer Demo'), centerTitle: false),
      body: Column(
        children: [
          FsPlayerView(
            _controller,
            config: FsPlayerViewConfig(width: double.infinity, height: 250),
          ),
          ValueListenableBuilder<FsPlayerValue>(
            valueListenable: _controller,
            builder: (_, val, _) {
              final t = val.subtitleText;
              if (t == null || t.isEmpty) return const SizedBox.shrink();
              return Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    t,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                    ),
                  ),
                ),
              );
            },
          ),
          _buildStatusPanel(),
          _buildSeekBar(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ---------- 一、视图选择 ----------
                  _card('一、视图选择', [
                    Row(
                      children: [
                        const SizedBox(width: 40, child: Text('视图')),
                        Expanded(
                          child: SegmentedButton<FsVideoViewType>(
                            showSelectedIcon: false,
                            style: _segStyle,
                            segments: const [
                              ButtonSegment(
                                value: FsVideoViewType.textureView,
                                label: Text('Texture'),
                              ),
                              ButtonSegment(
                                value: FsVideoViewType.platformView,
                                label: Text('Platform'),
                              ),
                            ],
                            selected: {_currentViewType},
                            onSelectionChanged: (s) => _switchView(s.first),
                          ),
                        ),
                      ],
                    ),
                  ]),

                  // ---------- 二、截图 / 逐帧 / 缓冲 ----------
                  _card('二、截图 / 逐帧 / 缓冲(ios textureView模式下截图只支持屏幕)', [
                    _btnRow('截图', [
                      _smallBtn('屏幕', () => _snapshot(FsSnapshotType.screen)),
                      _smallBtn('原始帧', () => _snapshot(FsSnapshotType.origin)),
                      _smallBtn(
                        '特效+字幕',
                        () => _snapshot(FsSnapshotType.effectSubtitleOrigin),
                      ),
                      _smallBtn(
                        '带色彩',
                        () => _snapshot(FsSnapshotType.effectOrigin),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: _smallBtn('下一帧', () async {
                            await _controller.pause();
                            await _controller.stepToNextFrame();
                            _log('已步进到下一帧');
                          }),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _smallBtn('查缓冲', () async {
                            final d = await _controller.getPlayableDuration();
                            _log('已缓冲 ${d.inSeconds}s');
                          }),
                        ),
                      ],
                    ),
                  ]),

                  // ---------- 三、字幕 ----------
                  _card('三、字幕(ios只支持platformView模式)', [
                    Row(
                      children: [
                        Expanded(child: _smallBtn('本地ASS', _loadLocalAss)),
                        const SizedBox(width: 6),
                        Expanded(child: _smallBtn('在线SRT', _loadOnlineSrt)),
                        const SizedBox(width: 6),
                        Expanded(child: _smallBtn('仅挂载', _mountOnly)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(child: _smallBtn('修改字幕样式', _applySubStyle)),
                        const SizedBox(width: 6),
                        Expanded(child: _smallBtn('默认样式', _resetSubStyle)),
                      ],
                    ),
                    const SizedBox(height: 6),

                    _btnRow('字幕延迟', [
                      _smallBtn('-0.1s', () async {
                        final v = _controller.value.subtitleExtraDelay - 0.1;
                        await _controller.setSubtitleExtraDelay(v);
                        _log('字幕延迟 ${v.toStringAsFixed(1)}s');
                      }),
                      _smallBtn('+0.1s', () async {
                        final v = _controller.value.subtitleExtraDelay + 0.1;
                        await _controller.setSubtitleExtraDelay(v);
                        _log('字幕延迟 ${v.toStringAsFixed(1)}s');
                      }),
                      _smallBtn('归零', () async {
                        await _controller.setSubtitleExtraDelay(0.0);
                        _log('字幕延迟归零');
                      }),
                    ]),

                    _btnRow('音频延迟', [
                      _smallBtn('-0.1s', () async {
                        final v = _controller.value.audioExtraDelay - 0.1;
                        await _controller.setAudioExtraDelay(v);
                        _log('音频延迟 ${v.toStringAsFixed(1)}s');
                      }),
                      _smallBtn('+0.1s', () async {
                        final v = _controller.value.audioExtraDelay + 0.1;
                        await _controller.setAudioExtraDelay(v);
                        _log('音频延迟 ${v.toStringAsFixed(1)}s');
                      }),
                      _smallBtn('归零', () async {
                        await _controller.setAudioExtraDelay(0.0);
                        _log('音频延迟归零');
                      }),
                    ]),
                  ]),

                  // ---------- 四、轨道与声道 ----------
                  _card('四、轨道与声道', [
                    _btnRow('声道', [
                      _smallBtn(
                        '立体声',
                        () =>
                            _controller.setAudioChannel(FsAudioChannel.stereo),
                      ),
                      _smallBtn(
                        '左',
                        () => _controller.setAudioChannel(FsAudioChannel.left),
                      ),
                      _smallBtn(
                        '右',
                        () => _controller.setAudioChannel(FsAudioChannel.right),
                      ),
                      _smallBtn(
                        '恢复',
                        () =>
                            _controller.setAudioChannel(FsAudioChannel.stereo),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(child: _smallBtn('查看轨道', _showTracks)),
                        const SizedBox(width: 6),
                        Expanded(child: _smallBtn('查询选中', _querySelectedTrack)),
                      ],
                    ),
                  ]),

                  // ---------- 五、缩放与旋转 ----------
                  _card('五、缩放与旋转(ios只支持platformView模式)', [
                    _btnRow('缩放', [
                      _smallBtn(
                        '适应',
                        () =>
                            _controller.setScalingMode(FsScalingMode.aspectFit),
                      ),
                      _smallBtn(
                        '铺满',
                        () => _controller.setScalingMode(
                          FsScalingMode.aspectFill,
                        ),
                      ),
                      _smallBtn(
                        '拉伸',
                        () => _controller.setScalingMode(FsScalingMode.fill),
                      ),
                      _smallBtn(
                        '恢复',
                        () =>
                            _controller.setScalingMode(FsScalingMode.aspectFit),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    _btnRow('X 轴', [
                      _smallBtn('-15°', () => _addRotate(dx: -15)),
                      _smallBtn('+15°', () => _addRotate(dx: 15)),
                      _smallBtn('归零', () => _resetRotate(axis: 'X')),
                    ]),
                    _btnRow('Y 轴', [
                      _smallBtn('-15°', () => _addRotate(dy: -15)),
                      _smallBtn('+15°', () => _addRotate(dy: 15)),
                      _smallBtn('归零', () => _resetRotate(axis: 'Y')),
                    ]),
                    _btnRow('Z 轴', [
                      _smallBtn('-15°', () => _addRotate(dz: -15)),
                      _smallBtn('+15°', () => _addRotate(dz: 15)),
                      _smallBtn('归零', () => _resetRotate(axis: 'Z')),
                    ]),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(fontSize: 11),
                        ),
                        onPressed: _resetRotateAll,
                        child: const Text('全部归零'),
                      ),
                    ),
                  ]),

                  // ---------- 六、色彩滤镜 ----------
                  _card('六、色彩滤镜(ios只支持platformView模式)', [
                    _btnRow('亮度', [
                      _smallBtn('-0.1', () => _addColor(dBrightness: -0.1)),
                      _smallBtn('+0.1', () => _addColor(dBrightness: 0.1)),
                      _smallBtn('恢复', () => _resetColor(which: '亮度')),
                    ]),
                    _btnRow('饱和度', [
                      _smallBtn('-0.1', () => _addColor(dSaturation: -0.1)),
                      _smallBtn('+0.1', () => _addColor(dSaturation: 0.1)),
                      _smallBtn('恢复', () => _resetColor(which: '饱和度')),
                    ]),
                    _btnRow('对比度', [
                      _smallBtn('-0.1', () => _addColor(dContrast: -0.1)),
                      _smallBtn('+0.1', () => _addColor(dContrast: 0.1)),
                      _smallBtn('恢复', () => _resetColor(which: '对比度')),
                    ]),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(fontSize: 11),
                        ),
                        onPressed: _resetColorAll,
                        child: const Text('全部恢复'),
                      ),
                    ),
                  ]),
                  // ---------- 七、背景填充与高斯模糊 ----------
                  _card('七、背景填充与高斯模糊(ios只支持platformView模式)', [
                    _btnRow('模糊图', [
                      _smallBtn('设封面图', _setDemoBackgroundImage),
                      _smallBtn('清除背景', _clearBackgroundImage),
                    ]),
                    _btnRow('模糊度', [
                      _smallBtn(
                        '轻度(15)',
                        () => _setBackgroundBlur(iterations: 2, sigma: 15.0),
                      ),
                      _smallBtn(
                        '默认(30)',
                        () => _setBackgroundBlur(iterations: 3, sigma: 30.0),
                      ),
                      _smallBtn(
                        '重度(60)',
                        () => _setBackgroundBlur(iterations: 4, sigma: 60.0),
                      ),
                    ]),
                    _btnRow('黑边纯色', [
                      _smallBtn(
                        '深灰',
                        () => _setBackgroundColor(const Color(0xFF222222)),
                      ),
                      _smallBtn(
                        '暗红',
                        () => _setBackgroundColor(const Color(0xFF4A151B)),
                      ),
                      _smallBtn(
                        '默认纯黑',
                        () => _setBackgroundColor(const Color(0xFF000000)),
                      ),
                    ]),
                  ]),
                  // ---------- 八、流媒体/点播无损录制(沙盒测试) ----------
                  _card('八、流媒体/点播无损录制(沙盒测试)', [
                    _btnRow('录制操作', [
                      _smallBtn('开始录制', _startRecord),
                      _smallBtn('停止录制', _stopRecord),
                      _smallBtn('播放录制文件', _playRecordedFile),
                    ]),
                    if (_lastRecordPath != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '保存路径: $_lastRecordPath',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                  ]),

                  // ---------- 九、弱网重连与实时指标 ----------
                  _card('九、弱网重连与实时指标', [
                    _btnRow('网络控制', [
                      _smallBtn('断流重连', _httpHookReconnect),
                      _smallBtn('刷新诊断', _fetchPlaybackMetrics),
                    ]),
                    ValueListenableBuilder<FsPlaybackMetrics>(
                      valueListenable: _metricsNotifier,
                      builder: (context, metrics, _) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '实时网速: ${metrics.formattedTcpSpeed} | '
                            'HDR: ${metrics.isHdrContent ? "是" : "否"}\n'
                            '视频缓冲: ${metrics.videoCachedDurationMs}ms | '
                            '音频缓冲: ${metrics.audioCachedDurationMs}ms',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white70,
                            ),
                          ),
                        );
                      },
                    ),
                  ]),

                  // ---------- 十、实时 PCM 音频数据 ----------
                  _card('十、实时 PCM 音频数据', [
                    Row(
                      children: [
                        Expanded(
                          child: _smallBtn(
                            _isPcmListening ? '关闭 PCM 监听' : '开启 PCM 监听',
                            () {
                              if (_isPcmListening) {
                                _stopPcmListen();
                              } else {
                                _startPcmListen();
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<_PcmDebugInfo>(
                      valueListenable: _pcmNotifier,
                      builder: (_, info, __) {
                        if (!_isPcmListening) {
                          return const Text(
                            '当前未开启（点击上方按钮实时接收音频采样）',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white38,
                            ),
                          );
                        }
                        if (info.isFlushed) {
                          return const Text(
                            '缓冲区已清空 (Flushed)',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.orangeAccent,
                            ),
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '采样率: ${info.sampleRate}Hz · '
                              '声道: ${info.channels}ch · '
                              '单帧点数: ${info.sampleCount} · '
                              '累计帧: ${info.frameCount}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.cyanAccent,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Text(
                                  '振幅 ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white70,
                                  ),
                                ),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: LinearProgressIndicator(
                                      value: info.peakLevel,
                                      minHeight: 8,
                                      backgroundColor: Colors.white12,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        info.peakLevel > 0.75
                                            ? Colors.redAccent
                                            : (info.peakLevel > 0.45
                                                  ? Colors.amberAccent
                                                  : Colors.greenAccent),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${(info.peakLevel * 100).toStringAsFixed(0)}%',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.white70,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.black38,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'PCM[0..11]: ${info.previewSamples}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white70,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ]),
                  // ---------- 十一、日志等级 ----------
                  _card('十一、内核日志', [
                    _btnRow('等级', [
                      _smallBtn(
                        'DEBUG',
                        () => _controller.setLogLevel(FsLogLevel.debug),
                      ),
                      _smallBtn(
                        'ERROR',
                        () => _controller.setLogLevel(FsLogLevel.error),
                      ),
                      _smallBtn(
                        'SILENT',
                        () => _controller.setLogLevel(FsLogLevel.silent),
                      ),
                      _smallBtn(
                        '恢复',
                        () => _controller.setLogLevel(FsLogLevel.debug),
                      ),
                    ]),
                  ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== 通用组件 ====================
  final ButtonStyle _segStyle = SegmentedButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
    minimumSize: const Size(0, 32),
    textStyle: const TextStyle(fontSize: 11),
    visualDensity: VisualDensity.compact,
  );

  Widget _card(String title, List<Widget> children) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 12, color: Color(0xFFB0B0B0)),
            ),
            const SizedBox(height: 6),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _smallBtn(String label, VoidCallback onTap) {
    return FilledButton.tonal(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 11),
      ),
      child: Text(label, overflow: TextOverflow.ellipsis),
    );
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap) {
    return IconButton.filledTonal(
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      padding: EdgeInsets.zero,
    );
  }

  Widget _btnRow(String label, List<Widget> buttons) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: buttons
                  .map((b) => SizedBox(width: 62, child: b))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== 播放区 ====================

  Widget _buildStatusPanel() {
    return ValueListenableBuilder<FsPlayerValue>(
      valueListenable: _controller,
      builder: (_, val, __) => Container(
        width: double.infinity,
        color: Colors.black26,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _statusLog,
              style: const TextStyle(color: Colors.greenAccent, fontSize: 11),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${val.playbackState.name} · '
              '${val.size.width.toInt()}x${val.size.height.toInt()} · '
              '首帧 ${val.firstFrameRendered ? "✓" : "…"}',
              style: const TextStyle(color: Colors.white54, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSeekBar() {
    return ValueListenableBuilder<FsPlayerValue>(
      valueListenable: _controller,
      builder: (_, val, _) {
        final pos = _fmt(val.position);
        final dur = _fmt(val.duration);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.replay_10, size: 22),
                onPressed: () => _seek(-10),
                visualDensity: VisualDensity.compact,
              ),
              Expanded(
                child: Text(
                  '$pos / $dur',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.forward_10, size: 22),
                onPressed: () => _seek(10),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        );
      },
    );
  }

  // ==================== 业务 ====================
  void _seek(int sec) => _controller.seekTo(
    _controller.value.position + Duration(seconds: sec),
    accurate: true,
  );

  Future<void> _loadLocalAss() async {
    final file = File('${Directory.systemTemp.path}/fsplayer_test.ass');
    await file.writeAsString(kAssContent, flush: true);
    final ok = await _controller.loadThenActiveSubtitle(file.path);
    _log('本地 ASS: $ok');
  }

  Future<void> _loadOnlineSrt() async {
    final ok = await _controller.loadThenActiveSubtitle(kSubtitleUrl);
    _log('在线 SRT: $ok');
  }

  Future<void> _mountOnly() async {
    final ret = await _controller.addOnlyExternalSubtitle(kOnlySubtitleUrl);
    _log('挂载结果:$ret');
  }

  Future<void> _applySubStyle() async {
    await _controller.setSubtitleStyle(
      const FsSubtitleConfig(
        forceOverride: 1,
        scale: 1.3,
        primaryColour: 0xFFFFFF00,
        outlineColour: 0xFF000000,
        backColour: 0x80000000,
        outline: 2.0,
        bottomMargin: 0.08,
      ),
    );
    _log('已应用字幕样式');
  }

  Future<void> _resetSubStyle() async {
    await _controller.setSubtitleStyle(const FsSubtitleConfig());
    _log('已恢复默认样式');
  }

  Future<void> _showTracks() async {
    final tracks = await _controller.getTrackInfo();
    if (!mounted) return;

    final selectedMap = <FsTrackType, int>{};
    for (final type in [
      FsTrackType.video,
      FsTrackType.audio,
      FsTrackType.subtitle,
      FsTrackType.timedText,
    ]) {
      final idx = await _controller.getSelectedTrack(type);
      if (idx >= 0) selectedMap[type] = idx;
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          return AlertDialog(
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: tracks.length,
                itemBuilder: (_, i) {
                  final t = tracks[i];
                  final detail = [
                    t.trackType.name,
                    if (t.codec != null && t.codec!.isNotEmpty) t.codec!,
                    if (t.language != null && t.language!.isNotEmpty)
                      '语言:${t.language}',
                    if (t.width != null && t.height != null)
                      '${t.width}x${t.height}',
                    if (t.frameRate != null)
                      '${t.frameRate!.toStringAsFixed(1)}fps',
                    if (t.sampleRate != null) '${t.sampleRate}Hz',
                    if (t.channelCount != null) '${t.channelCount}ch',
                    if (t.bitrate != null) '${(t.bitrate! / 1000).round()}kbps',
                  ].join(' · ');

                  final isSelected = selectedMap[t.trackType] == t.index;

                  return InkWell(
                    onTap: () {
                      setDlgState(() {
                        selectedMap[t.trackType] = t.index;
                      });
                      _controller.selectTrack(t.index);
                    },
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 20,
                        color: isSelected
                            ? Theme.of(ctx).colorScheme.primary
                            : null,
                      ),
                      title: Text('#${t.index} ${t.codec ?? ""}'),
                      subtitle: detail.isEmpty ? null : Text(detail),
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('完成'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _startRecord() async {
    if (_controller.isRecording) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('当前正在录制中，请勿重复开始'),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    final path =
        '${Directory.systemTemp.path}/fs_record_${DateTime.now().millisecondsSinceEpoch}.mp4';
    final ret = await _controller.startFastRecord(path);
    if (ret == 0) {
      _lastRecordPath = path;
      _log('开始无损录制 -> $path');
    } else {
      _log('启动录制失败 (ret=$ret)');
    }
  }

  Future<void> _stopRecord() async {
    if (!_controller.isRecording) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('当前未在录制中，无需停止'),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    final ret = await _controller.stopFastRecord();
    final file = _lastRecordPath != null ? File(_lastRecordPath!) : null;
    final sizeKb = (file != null && file.existsSync())
        ? (file.lengthSync() / 1024).toStringAsFixed(1)
        : '0';
    _log('停止录制 (ret=$ret)，文件大小: ${sizeKb}KB');
  }

  Future<void> _playRecordedFile() async {
    final path = _lastRecordPath;
    if (path == null || !File(path).existsSync()) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('暂无可播放的录制文件，请先录制并停止'),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    _log('准备播放录制文件: $path');
    final oldController = _controller;
    final newController = FsPlayerController.file(
      File(path),
      autoPlay: true,
      viewType: oldController.viewType,
    );
    setState(() {
      _controller = newController;
    });
    await oldController.dispose();
    await newController.initialize();
  }

  Future<void> _setDemoBackgroundImage() async {
    // 用截图的方式现实
    final snapBytes = await _controller.snapshot(type: FsSnapshotType.origin);
    if (snapBytes != null && snapBytes.isNotEmpty) {
      await _controller.setBackgroundImage(snapBytes);
      _log('已用当前视频截图设置高斯模糊背景');
      return;
    }
    // 本地
    // final data = await rootBundle.load('assets/cover.jpg');
    // await _controller.setBackgroundImage(data.buffer.asUint8List());
  }

  Future<void> _clearBackgroundImage() async {
    await _controller.setBackgroundImage(null);
    _log('已清除高斯模糊背景图');
  }

  Future<void> _setBackgroundBlur({
    required int iterations,
    required double sigma,
  }) async {
    await _controller.setBackgroundBlur(iterations: iterations, sigma: sigma);
    _log('已设置模糊参数: iterations=$iterations, sigma=$sigma');
  }

  Future<void> _setBackgroundColor(Color color) async {
    await _controller.setBackgroundColor(color);
    _log('已设置黑边背景色: 0x${color.toARGB32().toRadixString(16).toUpperCase()}');
  }

  Future<void> _httpHookReconnect() async {
    await _controller.httpHookReconnect();
    _log('已触发底层网络重连 (httpHookReconnect)');
  }

  Future<void> _fetchPlaybackMetrics() async {
    final metrics = await _controller.getPlaybackMetrics();
    _metricsNotifier.value = metrics;
    _log('诊断快照: $metrics');
  }

  Future<void> _querySelectedTrack() async {
    final v = await _controller.getSelectedTrack(FsTrackType.video);
    final a = await _controller.getSelectedTrack(FsTrackType.audio);
    final s = await _controller.getSelectedTrack(FsTrackType.timedText);
    _log('选中 → 视频:$v 音频:$a 字幕:$s');
  }

  Future<void> _snapshot(FsSnapshotType type) async {
    _log('截取中 (${type.name})...');
    final bytes = await _controller.snapshot(type: type);
    if (!mounted) return;
    if (bytes == null || bytes.isEmpty) {
      _log('截屏失败（硬解暂停时可能取不到帧）');
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('截屏 (${type.name})'),
        content: Image.memory(bytes),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
