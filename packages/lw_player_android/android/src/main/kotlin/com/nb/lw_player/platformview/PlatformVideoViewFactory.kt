package com.nb.lw_player.platformview

import android.content.Context
import com.play.fsplayer_android.LwPlayerAndroidPlugin

import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class PlatformVideoViewFactory(
    private val plugin: LwPlayerAndroidPlugin
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val playerId = (args as? Number)?.toLong() ?: -1L
        return PlatformVideoView(context, plugin.getVideoPlayer(playerId))
    }
}
