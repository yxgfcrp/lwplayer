import 'package:flutter/material.dart';
import 'package:lw_player/lw_player.dart';

class FullscreenPage extends StatelessWidget {
  const FullscreenPage({
    super.key,
    required this.controller,
    required this.scope,
    required this.videoView,
    this.builder,
  });

  final FullscreenScope scope;
  final PlayerController controller;
  final Widget videoView;
  final PlayerWidgetBuilder? builder;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          scope.exit();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: builder?.call(context, controller, videoView, scope) ?? videoView,
      ),
    );
  }
}
