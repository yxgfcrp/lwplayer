package com.nb.lw_player.platformview

import android.content.Context
import android.graphics.SurfaceTexture
import android.view.Surface
import android.view.TextureView
import android.view.View
import com.nb.lw_player.core.LwPlayer
import io.flutter.plugin.platform.PlatformView

class PlatformVideoView(
    context: Context,
    private val videoPlayer: LwPlayer?
) : PlatformView, TextureView.SurfaceTextureListener {

    private var currentSurface: Surface? = null

    private val textureView = TextureView(context).apply {
        surfaceTextureListener = this@PlatformVideoView
    }

    override fun getView(): View = textureView

    override fun onSurfaceTextureAvailable(
        surfaceTexture: SurfaceTexture,
        width: Int,
        height: Int
    ) {
        releaseSurface()
        val surface = Surface(surfaceTexture)
        currentSurface = surface
        videoPlayer?.player?.setSurface(surface)
    }

    override fun onSurfaceTextureSizeChanged(
        surfaceTexture: SurfaceTexture,
        width: Int,
        height: Int
    ) = Unit

    override fun onSurfaceTextureDestroyed(surfaceTexture: SurfaceTexture): Boolean {
        releaseSurface()
        return true
    }

    override fun onSurfaceTextureUpdated(surfaceTexture: SurfaceTexture) = Unit

    override fun dispose() {
        textureView.surfaceTextureListener = null
        releaseSurface()
    }

    private fun releaseSurface() {
        currentSurface?.let {
            currentSurface = null
            videoPlayer?.player?.setSurface(null)
            it.release()
        }
    }
}
