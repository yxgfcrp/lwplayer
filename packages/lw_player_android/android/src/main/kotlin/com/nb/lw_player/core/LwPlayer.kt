package com.nb.lw_player.core

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.SystemClock
import androidx.core.net.toUri
import com.debugly.fsplayer.player.FSMeta
import com.debugly.fsplayer.player.FSPlayer
import com.debugly.fsplayer.player.FSSubtitlePreference
import com.debugly.fsplayer.player.IMediaPlayer
import com.nb.lw_player.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder

abstract class LwPlayer(
    context: Context,
    val playerId: Long,
    protected val queuingSink: QueuingEventSink<PlatformVideoEvent>,
    protected val pcmQueuingSink: QueuingEventSink<PlatformAudioPcmEvent>,
    request: PlatformCreateRequest,
) {
    val player = FSPlayer()


    @Volatile
    private var isPrepared = false

    @Volatile
    protected var isDisposed = false

    val isDestroyed: Boolean get() = isDisposed

    @Volatile
    private var lastPcmSendTimeMs = 0L

    @Volatile
    private var isAudioPcmEnabled = false


    init {
        request.options.forEach { opt -> applyOption(opt) }

        when (request.sourceType) {
            PlatformSourceType.FILE -> {
                val path = if (request.uri.startsWith("file://")) {
                    request.uri.toUri().path ?: request.uri
                } else {
                    request.uri
                }
                player.setDataSource(path)
            }

            PlatformSourceType.CONTENT_URI -> player.setDataSource(context, request.uri.toUri())
            PlatformSourceType.NETWORK -> player.setDataSource(
                context,
                request.uri.toUri(),
                request.httpHeaders
            )
        }
        setupListeners(request.autoPlay)
    }

    fun startPrepare() {
        if (isDisposed || isPrepared) return
        isPrepared = true
        player.prepareAsync()
    }

    open fun onVideoSizeUpdated(width: Int, height: Int) {}

    open fun dispose() {
        if (isDisposed) return
        isDisposed = true
        isAudioPcmEnabled = false

        player.setOnPreparedListener(null)
        player.setOnCompletionListener(null)
        player.setOnErrorListener(null)
        player.setOnInfoListener(null)
        player.setOnVideoSizeChangedListener(null)
        player.setOnSeekCompleteListener(null)
        player.setOnTimedTextListener(null)
        player.setOnAudioSamplesListener(null)

        runCatching {
            player.stopFastRecord()
            player.reset()
            player.release()
        }

        queuingSink.clearIf { it.playerId == playerId }
        pcmQueuingSink.clearIf { it.playerId == playerId }
    }


    // ========== 参数配置 ==========

    fun applyOption(opt: PlatformOption) {
        if (isDisposed) return
        val cat = when (opt.category) {
            PlatformOptionCategory.FORMAT -> FSPlayer.OPT_CATEGORY_FORMAT
            PlatformOptionCategory.CODEC -> FSPlayer.OPT_CATEGORY_CODEC
            PlatformOptionCategory.SWS -> FSPlayer.OPT_CATEGORY_SWS
            PlatformOptionCategory.PLAYER -> FSPlayer.OPT_CATEGORY_PLAYER
        }
        when (val v = opt.value) {
            is Number -> player.setOption(cat, opt.key, v.toLong())
            is String -> player.setOption(cat, opt.key, v)
        }
    }

    // ========== 轨道信息 ==========

    fun getTrackInfo(): List<PlatformTrackInfo> {
        if (isDisposed) return emptyList()
        val bundle = player.mediaMeta ?: return emptyList()
        val mediaMeta = FSMeta.parse(bundle) ?: return emptyList()
        val streams = mediaMeta.mStreams ?: return emptyList()

        return streams.map { stream ->
            val trackType = when {
                stream.mType.equals(
                    FSMeta.IJKM_VAL_TYPE__VIDEO,
                    ignoreCase = true
                ) -> PlatformTrackType.VIDEO

                stream.mType.equals(
                    FSMeta.IJKM_VAL_TYPE__AUDIO,
                    ignoreCase = true
                ) -> PlatformTrackType.AUDIO

                stream.mType.equals(
                    FSMeta.IJKM_VAL_TYPE__TIMEDTEXT,
                    ignoreCase = true
                ) -> PlatformTrackType.TIMED_TEXT

                else -> PlatformTrackType.UNKNOWN
            }

            PlatformTrackInfo(
                index = stream.mIndex.toLong(),
                trackType = trackType,
                language = stream.mLanguage?.takeIf { it.isNotEmpty() } ?: "und",
                codec = stream.mCodecName,
                bitrate = stream.mBitrate.takeIf { it > 0L },
                width = stream.mWidth.toLong().takeIf { it > 0L },
                height = stream.mHeight.toLong().takeIf { it > 0L },
                frameRate = if (stream.mFpsNum > 0 && stream.mFpsDen > 0) {
                    stream.mFpsNum.toDouble() / stream.mFpsDen.toDouble()
                } else null,
                sampleRate = stream.mSampleRate.toLong().takeIf { it > 0L },
                channelCount = java.lang.Long.bitCount(stream.mChannelLayout).toLong()
                    .takeIf { it > 0L }
            )
        }
    }

    // ========== 专有功能（截图 / 缩放 / 字幕 / 声道） ==========

    suspend fun takeSnapshot(type: PlatformSnapshotType): ByteArray? = runCatching {
        if (isDisposed) return null
        val nativeType = when (type) {
            PlatformSnapshotType.ORIGIN -> FSPlayer.FS_SNAPSHOT_TYPE_ORIGIN
            PlatformSnapshotType.SCREEN -> FSPlayer.FS_SNAPSHOT_TYPE_SCREEN
            PlatformSnapshotType.EFFECT_ORIGIN -> FSPlayer.FS_SNAPSHOT_TYPE_EFFECT_ORIGIN
            PlatformSnapshotType.EFFECT_SUBTITLE_ORIGIN -> FSPlayer.FS_SNAPSHOT_TYPE_EFFECT_SUBTITLE_ORIGIN
        }
        val bitmap = if (isDisposed) null else player.getSnapshot(nativeType)
        bitmap?.let { bmp ->
            withContext(Dispatchers.IO) {
                bmp.toByteArray()
            }
        }
    }.getOrNull()


    suspend fun setBackgroundImage(imageBytes: ByteArray?) {
        if (isDisposed) return
        if (imageBytes == null || imageBytes.isEmpty()) {
            player.setBackgroundImage(null)
            return
        }
        val bitmap = withContext(Dispatchers.IO) {
            runCatching {
                BitmapFactory.decodeByteArray(
                    imageBytes,
                    0,
                    imageBytes.size
                )
            }.getOrNull()
        } ?: return

        if (!isDisposed) player.setBackgroundImage(bitmap) else bitmap.recycle()
    }


    fun setAudioPcmEnabled(enabled: Boolean) {
        if (isDisposed) return
        isAudioPcmEnabled = enabled

        if (!enabled) {
            player.setOnAudioSamplesListener(null)
            pcmQueuingSink.clearIf { it.playerId == playerId }
            lastPcmSendTimeMs = 0L
            return
        }

        player.setOnAudioSamplesListener { samples, sampleRate, channels ->
            if (isDisposed || !isAudioPcmEnabled) return@setOnAudioSamplesListener

            if (samples == null) {
                // 缓冲区清空信号（如 Seek 或切音轨）：先清理旧音频帧，确保立即触发清空
                pcmQueuingSink.clearIf { it.playerId == playerId }
                lastPcmSendTimeMs = 0L
                pcmQueuingSink.success(
                    PlatformAudioPcmEvent(
                        playerId = playerId,
                        bytes = ByteArray(0),
                        sampleRate = sampleRate.toLong(),
                        channels = channels.toLong(),
                        isFlushed = true
                    )
                )
                return@setOnAudioSamplesListener
            }

            // 波形渲染节流（约 30 FPS）：拦截高频回调，减少 ByteBuffer 分配与跨端通信压力
            val now = SystemClock.elapsedRealtime()
            if (now - lastPcmSendTimeMs < 33L) return@setOnAudioSamplesListener
            lastPcmSendTimeMs = now


            val byteBuffer = ByteBuffer.allocate(samples.size * 2)
                .order(ByteOrder.LITTLE_ENDIAN)
            byteBuffer.asShortBuffer().put(samples)

            pcmQueuingSink.success(
                PlatformAudioPcmEvent(
                    playerId = playerId,
                    bytes = byteBuffer.array(),
                    sampleRate = sampleRate.toLong(),
                    channels = channels.toLong(),
                    isFlushed = false
                )
            )
        }
    }

    fun setLogLevel(level: PlatformLogLevel) {
        val nativeLevel = when (level) {
            PlatformLogLevel.UNKNOWN -> FSPlayer.IJK_LOG_UNKNOWN
            PlatformLogLevel.DEFAULT_LEVEL -> FSPlayer.IJK_LOG_DEFAULT
            PlatformLogLevel.VERBOSE -> FSPlayer.IJK_LOG_VERBOSE
            PlatformLogLevel.DEBUG -> FSPlayer.IJK_LOG_DEBUG
            PlatformLogLevel.INFO -> FSPlayer.IJK_LOG_INFO
            PlatformLogLevel.WARN -> FSPlayer.IJK_LOG_WARN
            PlatformLogLevel.ERROR -> FSPlayer.IJK_LOG_ERROR
            PlatformLogLevel.FATAL -> FSPlayer.IJK_LOG_FATAL
            PlatformLogLevel.SILENT -> FSPlayer.IJK_LOG_SILENT
        }
        FSPlayer.native_setLogLevel(nativeLevel)
    }

    fun setScalingMode(mode: PlatformScalingMode) {
        if (isDisposed) return
        player.scalingMode = when (mode) {
            PlatformScalingMode.ASPECT_FIT -> FSPlayer.FS_SCALING_MODE_ASPECT_FIT
            PlatformScalingMode.ASPECT_FILL -> FSPlayer.FS_SCALING_MODE_ASPECT_FILL
            PlatformScalingMode.FILL -> FSPlayer.FS_SCALING_MODE_FILL
        }
    }

    fun getScalingMode(): PlatformScalingMode {
        if (isDisposed) return PlatformScalingMode.ASPECT_FIT
        return when (player.scalingMode) {
            FSPlayer.FS_SCALING_MODE_ASPECT_FILL -> PlatformScalingMode.ASPECT_FILL
            FSPlayer.FS_SCALING_MODE_FILL -> PlatformScalingMode.FILL
            else -> PlatformScalingMode.ASPECT_FIT
        }
    }

    fun setSubtitlePreference(config: PlatformSubtitleConfig?) {
        if (isDisposed) return
        val pref = config?.let {
            FSSubtitlePreference().apply {
                Scale = it.scale.toFloat()
                BottomMargin = it.bottomMargin.toFloat()
                ForceOverride = it.forceOverride.toInt()
                FontName = it.fontName
                PrimaryColour = it.primaryColour.toInt()
                SecondaryColour = it.secondaryColour.toInt()
                BackColour = it.backColour.toInt()
                OutlineColour = it.outlineColour.toInt()
                Outline = it.outline.toFloat()
                FontsDir = it.fontsDir
            }
        }
        player.setSubtitlePreference(pref)
    }

    fun setAudioChannel(channel: PlatformAudioChannel) {
        if (isDisposed) return
        player.audioChannel = when (channel) {
            PlatformAudioChannel.STEREO -> FSPlayer.AUDIO_CHANNEL_STEREO
            PlatformAudioChannel.RIGHT -> FSPlayer.AUDIO_CHANNEL_RIGHT
            PlatformAudioChannel.LEFT -> FSPlayer.AUDIO_CHANNEL_LEFT
        }
    }

    fun getAudioChannel(): PlatformAudioChannel {
        if (isDisposed) return PlatformAudioChannel.STEREO
        return when (player.audioChannel) {
            FSPlayer.AUDIO_CHANNEL_RIGHT -> PlatformAudioChannel.RIGHT
            FSPlayer.AUDIO_CHANNEL_LEFT -> PlatformAudioChannel.LEFT
            else -> PlatformAudioChannel.STEREO
        }
    }

    // ========== 事件监听器 ==========
    private fun setupListeners(autoPlay: Boolean) {

        player.setOnPreparedListener {
            onVideoSizeUpdated(it.videoWidth, it.videoHeight)
            queuingSink.success(
                PlatformVideoEvent(
                    playerId = playerId,
                    eventType = PlatformVideoEventType.INITIALIZED,
                    durationMs = it.duration,
                    width = it.videoWidth.toLong(),
                    height = it.videoHeight.toLong(),
                    sarNum = it.videoSarNum.toLong(),
                    sarDen = it.videoSarDen.toLong(),
                    loadState = (FSPlayer.LOAD_STATE_PLAYABLE or FSPlayer.LOAD_STATE_PLAYTHROUGH_OK).toLong()
                )
            )
            if (autoPlay) player.start()
        }
        player.setOnCompletionListener {
            queuingSink.success(
                PlatformVideoEvent(
                    playerId = playerId,
                    eventType = PlatformVideoEventType.COMPLETED
                )
            )
        }
        player.setOnErrorListener { _, what, extra ->
            queuingSink.success(
                PlatformVideoEvent(
                    playerId = playerId,
                    eventType = PlatformVideoEventType.ERROR,
                    what = what.toLong(),
                    extra = extra.toLong()
                )
            )
            true
        }
        player.setOnInfoListener { _, what, extra ->
            when (what) {
                IMediaPlayer.MEDIA_INFO_BUFFERING_START -> queuingSink.success(
                    PlatformVideoEvent(
                        playerId = playerId,
                        eventType = PlatformVideoEventType.BUFFERING_START,
                        loadState = FSPlayer.LOAD_STATE_STALLED.toLong()
                    )
                )

                IMediaPlayer.MEDIA_INFO_BUFFERING_END -> queuingSink.success(
                    PlatformVideoEvent(
                        playerId = playerId,
                        eventType = PlatformVideoEventType.BUFFERING_END,
                        loadState = (FSPlayer.LOAD_STATE_PLAYABLE or FSPlayer.LOAD_STATE_PLAYTHROUGH_OK).toLong()
                    )
                )

                IMediaPlayer.MEDIA_INFO_PLAYBACK_STATE_CHANGED -> queuingSink.success(
                    PlatformVideoEvent(
                        playerId = playerId,
                        eventType = PlatformVideoEventType.PLAYBACK_STATE_CHANGED,
                        playbackState = when (extra) {
                            0 -> PlatformPlaybackState.IDLE
                            1 -> PlatformPlaybackState.INITIALIZED
                            2 -> PlatformPlaybackState.PREPARING
                            3 -> PlatformPlaybackState.PREPARED
                            4 -> PlatformPlaybackState.STARTED
                            5 -> PlatformPlaybackState.PAUSED
                            6 -> PlatformPlaybackState.COMPLETED
                            7 -> PlatformPlaybackState.STOPPED
                            8 -> PlatformPlaybackState.ERROR
                            9 -> PlatformPlaybackState.STOPPED
                            else -> PlatformPlaybackState.UNKNOWN
                        }
                    )
                )

                IMediaPlayer.MEDIA_INFO_VIDEO_RENDERING_START -> queuingSink.success(
                    PlatformVideoEvent(
                        playerId = playerId,
                        eventType = PlatformVideoEventType.VIDEO_RENDERING_START,
                        firstFrameCostMs = 0L
                    )
                )

                IMediaPlayer.MEDIA_INFO_AFTER_SEEK_FIRST_FRAME -> queuingSink.success(
                    PlatformVideoEvent(
                        playerId = playerId,
                        eventType = PlatformVideoEventType.AFTER_SEEK_FIRST_FRAME,
                        seekFirstFrameCostMs = extra.toLong()
                    )
                )
            }
            true
        }
        player.setOnVideoSizeChangedListener { _, width, height, sarNum, sarDen ->
            if (width > 0 && height > 0) {
                onVideoSizeUpdated(width, height)
                queuingSink.success(
                    PlatformVideoEvent(
                        playerId = playerId,
                        width = width.toLong(),
                        height = height.toLong(),
                        sarNum = sarNum.toLong(),
                        sarDen = sarDen.toLong(),
                        eventType = PlatformVideoEventType.VIDEO_SIZE_CHANGED
                    )
                )
            }
        }
        player.setOnSeekCompleteListener {
            queuingSink.success(
                PlatformVideoEvent(
                    playerId = playerId,
                    eventType = PlatformVideoEventType.SEEK_COMPLETE
                )
            )
        }
        player.setOnTimedTextListener { _, text ->
            queuingSink.success(
                PlatformVideoEvent(
                    playerId = playerId,
                    eventType = PlatformVideoEventType.TIMED_TEXT,
                    text = text?.text
                )
            )
        }
    }

    private fun Bitmap.toByteArray(quality: Int = 100, autoRecycle: Boolean = true): ByteArray {
        return try {
            ByteArrayOutputStream().use { stream ->
                compress(Bitmap.CompressFormat.PNG, quality, stream)
                stream.toByteArray()
            }
        } finally {
            if (autoRecycle && !isRecycled) {
                recycle()
            }
        }
    }
}