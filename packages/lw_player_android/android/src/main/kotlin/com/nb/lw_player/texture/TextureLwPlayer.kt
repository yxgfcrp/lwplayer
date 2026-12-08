package com.nb.lw_player.texture

import android.content.Context
import com.nb.lw_player.PlatformAudioPcmEvent
import com.nb.lw_player.PlatformCreateRequest
import com.nb.lw_player.PlatformVideoEvent
import com.nb.lw_player.core.LwPlayer
import com.nb.lw_player.core.QueuingEventSink
import io.flutter.view.TextureRegistry

class TextureLwPlayer(
    context: Context,
    private val producer: TextureRegistry.SurfaceProducer,
    queuingSink: QueuingEventSink<PlatformVideoEvent>,
    pcmQueuingSink: QueuingEventSink<PlatformAudioPcmEvent>,
    request: PlatformCreateRequest,
) : LwPlayer(context, producer.id(), queuingSink, pcmQueuingSink, request) {

    init {
       // producer.setSize(16, 16)
        producer.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
            override fun onSurfaceCleanup() {
                if (!isDisposed) {
                    player.setSurface(null)
                }
            }

            override fun onSurfaceAvailable() {
                if (isDisposed) return
                if (player.videoWidth > 0 && player.videoHeight > 0) {
                    producer.setSize(player.videoWidth, player.videoHeight)
                }
                bindSurfaceAndPrepare()
            }
        })

        bindSurfaceAndPrepare()
    }

    override fun onVideoSizeUpdated(width: Int, height: Int) {
        if (isDisposed || width <= 0 || height <= 0) return
        producer.setSize(width, height)
        bindSurfaceAndPrepare(prepare = false)
    }

    private fun bindSurfaceAndPrepare(prepare: Boolean = true) {
        if (isDisposed) return
        producer.surface?.takeIf { it.isValid }?.let { surface ->
            player.setSurface(surface)
            if (prepare) startPrepare()
        }
    }

    override fun dispose() {
        producer.setCallback(null)
        if (!isDisposed) {
            player.setSurface(null)
        }
        super.dispose()
        producer.release()
    }
}
