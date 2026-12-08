import 'package:flutter/material.dart';
import 'package:fsplayer/fsplayer.dart';
import 'package:fsplayer/src/fullscreen/fullscreen_config.dart';



class FullscreenPage extends StatelessWidget {
  const FullscreenPage({
    super.key,
    required this.controller,
    required this.scope,
    required this.videoView,
    this.builder,
  });

  final FullscreenScope scope;
  final FsPlayerController controller;
  final Widget videoView;
  final FsPlayerWidgetBuilder? builder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: builder?.call(context, controller, videoView, scope) ?? videoView,
    );
  }
}