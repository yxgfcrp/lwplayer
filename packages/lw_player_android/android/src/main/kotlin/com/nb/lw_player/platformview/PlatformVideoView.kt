package com.nb.lw_player.platformview

import android.content.Context
import android.util.Log
import android.view.Surface
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import com.nb.lw_player.core.LwPlayer
import io.flutter.plugin.platform.PlatformView

class PlatformVideoView(
    context: Context,
    private val videoPlayer: LwPlayer?
) : PlatformView, SurfaceHolder.Callback {

    private var currentSurface: Surface? = null


    private val surfaceView = SurfaceView(context).apply {
        holder.addCallback(this@PlatformVideoView)
    }

    override fun getView(): View = surfaceView


    override fun surfaceCreated(holder: SurfaceHolder) {
        releaseSurface()
        val target = videoPlayer?.takeIf { !it.isDestroyed } ?: return
        currentSurface = holder.surface
        target.player.setSurface(currentSurface)
    }

    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {

    }

    override fun surfaceDestroyed(holder: SurfaceHolder) {
        releaseSurface()
    }


    override fun dispose() {
        surfaceView.holder.removeCallback(this)
        releaseSurface()
    }

    private fun releaseSurface() {
        currentSurface?.let {
            currentSurface = null
            if (videoPlayer?.isDestroyed == false) {
                videoPlayer.player.setSurface(null)
            }
        }
    }
}