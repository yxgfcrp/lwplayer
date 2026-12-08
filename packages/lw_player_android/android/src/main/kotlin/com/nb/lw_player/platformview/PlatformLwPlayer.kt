package com.nb.lw_player.platformview

import android.content.Context
import com.nb.lw_player.PlatformAudioPcmEvent
import com.nb.lw_player.PlatformCreateRequest
import com.nb.lw_player.PlatformVideoEvent
import com.nb.lw_player.core.LwPlayer
import com.nb.lw_player.core.QueuingEventSink

class PlatformLwPlayer(
    context: Context,
    playerId: Long,
    queuingSink: QueuingEventSink<PlatformVideoEvent>,
    pcmQueuingSink: QueuingEventSink<PlatformAudioPcmEvent>,
    request: PlatformCreateRequest,
) : LwPlayer(context, playerId, queuingSink, pcmQueuingSink, request) {

    init {
        startPrepare()
    }

    override fun dispose() {
        if (!isDisposed) {
            runCatching { player.setSurface(null) }
        }
        super.dispose()
    }
}
