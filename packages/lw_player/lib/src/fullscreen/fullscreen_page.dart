import 'package:flutter/widgets.dart';
import 'package:lw_player/lw_player.dart';

class FullscreenPage extends StatelessWidget {
  const FullscreenPage({
    super.key,
    required this.scope,
    required this.videoView,
    this.builder,
  });

  final FullscreenScope scope;
  final Widget videoView;
  final PlayerWidgetBuilder? builder;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (scope.isFullscreen) {
          scope.exit();
        }
      },
      child: ColoredBox(
        color: const Color(0xFF000000),
        child: builder?.call(context, videoView, scope) ?? videoView,
      ),
    );
  }
}