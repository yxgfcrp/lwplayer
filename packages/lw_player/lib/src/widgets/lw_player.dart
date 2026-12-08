import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';
import 'package:lw_player/src/fullscreen/fullscreen_controller.dart';
import 'package:lw_player/src/widgets/value_selector_builder.dart';

extension _LwScalingModeMapper on ScalingMode {
  BoxFit get toBoxFit => switch (this) {
    ScalingMode.aspectFit => BoxFit.contain,
    ScalingMode.aspectFill => BoxFit.cover,
    ScalingMode.fill => BoxFit.fill,
  };
}

class LwPlayer extends StatefulWidget {
  const LwPlayer(
    this.controller, {
    super.key,
    this.config = const LwPlayerConfig(),
  });

  final LwPlayerConfig config;
  final LwPlayerController controller;

  @override
  State<LwPlayer> createState() => _LwPlayerState();
}

class _LwPlayerState extends State<LwPlayer> with WidgetsBindingObserver {
  bool _pausedByBackground = false;

  LwPlayerConfig get _cfg => widget.config;

  int _playerId = LwPlayerController.kUninitializedPlayerId;

  FullscreenController? _fullscreenController;

  FullscreenController get _ensureFullscreen =>
      _fullscreenController ??= _createFullscreenController();

  bool get _isFullscreen => _fullscreenController?.isFullscreen ?? false;

  bool get _isPlatformView =>
      widget.controller.dataSource.viewType == VideoViewType.platformView;

  FullscreenController _createFullscreenController() {
    return FullscreenController(
      context: context,
      player: widget.controller,
      config: _cfg.fullscreenConfig,
      showControls: _cfg.showControls,
      controlsConfig: _cfg.controlsConfig,
      isPlatformView: _isPlatformView,
      videoSurfaceBuilder: _buildVideoSurface,
      fullscreenBuilder: _cfg.fullscreenBuilder,
      onChanged: (_) {
        if (mounted) setState(() {});
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _syncPlayerId();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_cfg.pauseOnBackground) return;

    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        if (widget.controller.value.isPlaying) {
          _pausedByBackground = true;
          widget.controller.pause();
        }
      case AppLifecycleState.resumed:
        if (_pausedByBackground) {
          _pausedByBackground = false;
          if (ModalRoute.of(context)?.isCurrent ?? true) {
            widget.controller.play();
          }
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = _isFullscreen
        ? _buildFullscreenSlot(context)
        : _buildPlayer(context);

    if (_cfg.height != null) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        width: _cfg.width ?? double.infinity,
        height: _cfg.height,
        child: _cfg.aspectRatio != null
            ? AspectRatio(aspectRatio: _cfg.aspectRatio!, child: content)
            : content,
      );
    }

    final ratioBox = ColoredBox(
      color: Colors.black,
      child: AspectRatio(
        aspectRatio: _cfg.aspectRatio ?? (16 / 9),
        child: content,
      ),
    );

    return _cfg.width != null
        ? SizedBox(width: _cfg.width, child: ratioBox)
        : ratioBox;
  }

  @override
  void didUpdateWidget(covariant LwPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      _pausedByBackground = false;
      _syncPlayerId();
      widget.controller.addListener(_onControllerChanged);

      if (_isFullscreen) {
        _fullscreenController?.update(player: widget.controller);
      } else {
        _fullscreenController?.dispose();
        _fullscreenController = null;
      }
      return;
    }

    final oldCfg = oldWidget.config;
    if (oldCfg.pauseOnBackground && !_cfg.pauseOnBackground) {
      _pausedByBackground = false;
    }

    final configChanged = oldCfg.fullscreenConfig != _cfg.fullscreenConfig;
    final showControlsChanged = oldCfg.showControls != _cfg.showControls;
    final controlsCfgChanged = oldCfg.controlsConfig != _cfg.controlsConfig;
    final builderChanged = oldCfg.fullscreenBuilder != _cfg.fullscreenBuilder;

    if (!configChanged &&
        !showControlsChanged &&
        !controlsCfgChanged &&
        !builderChanged) {
      return;
    }

    _fullscreenController?.update(
      config: configChanged ? _cfg.fullscreenConfig : null,
      showControls: showControlsChanged ? _cfg.showControls : null,
      controlsConfig: controlsCfgChanged ? _cfg.controlsConfig : null,
      fullscreenBuilder: builderChanged ? _cfg.fullscreenBuilder : null,
      clearFullscreenBuilder: builderChanged && _cfg.fullscreenBuilder == null,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onControllerChanged);
    _fullscreenController?.dispose();
    _fullscreenController = null;
    super.dispose();
  }

  void _syncPlayerId() {
    _playerId = widget.controller.playerId;
  }

  void _onControllerChanged() {
    final id = widget.controller.playerId;
    if (id != _playerId && mounted) {
      _pausedByBackground = false;
      setState(_syncPlayerId);
    }
  }

  Widget _buildVideoSurface() {
    if (_playerId < 0) return const SizedBox.expand();

    final surface = LwPlayerPlatform.instance.buildView(_playerId);

    if (_isPlatformView) {
      return KeyedSubtree(
        key: ValueKey('lw_pv_${_playerId}_$_isFullscreen'),
        child: surface,
      );
    }

    return ValueSelectorBuilder<LwPlayerValue, (Size, ScalingMode)>(
      valueListenable: widget.controller,
      selector: (v) => (v.size, v.scalingMode),
      builder: (_, selected, child) {
        final (size, scalingMode) = selected;
        if (size.width <= 0 || size.height <= 0) {
          return const SizedBox.expand();
        }
        return ClipRect(
          child: SizedBox.expand(
            child: FittedBox(
              fit: scalingMode.toBoxFit,
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: child,
              ),
            ),
          ),
        );
      },
      child: surface,
    );
  }

  Widget _buildFullscreenSlot(BuildContext context) {
    final slotBuilder = _cfg.fullscreenConfig.fullscreenSlot;
    if (slotBuilder != null) return slotBuilder(context);
    return const Center(
      child: Text(
        '正在全屏播放中',
        style: TextStyle(color: Colors.white54, fontSize: 14),
      ),
    );
  }

  Widget _buildPlayer(BuildContext context) {
    final surface = _buildVideoSurface();
    if (!_cfg.showControls) {
      return surface;
    }

    final scope = _ensureFullscreen.scope;

    if (_cfg.builder != null) {
      return _cfg.builder!(context, widget.controller, surface, scope);
    }

    return DefaultControls(
      controller: widget.controller,
      videoView: surface,
      fullscreen: scope,
      config: _cfg.controlsConfig,
    );
  }
}
