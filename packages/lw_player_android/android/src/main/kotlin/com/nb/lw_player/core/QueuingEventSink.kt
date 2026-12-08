package com.play.fsplayer_android.core
import android.os.Handler
import android.os.Looper
import com.play.fsplayer_android.PigeonEventSink

class QueuingPigeonEventSink<T>(private val maxQueueSize: Int = 50) {
    private val eventQueue = ArrayDeque<T>()
    private var delegate: PigeonEventSink<T>? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    fun setDelegate(sink: PigeonEventSink<T>?) {
        synchronized(eventQueue) {
            delegate = sink
        }
        if (sink != null) {
            maybeFlush()
        }
    }

    fun success(event: T) {
        val shouldFlush: Boolean
        synchronized(eventQueue) {
            if (delegate == null && eventQueue.size >= maxQueueSize) {
                eventQueue.removeFirst()
            }
            eventQueue.addLast(event)
            shouldFlush = (delegate != null)
        }
        if (shouldFlush) {
            maybeFlush()
        }
    }

    fun clearIf(predicate: (T) -> Boolean) {
        synchronized(eventQueue) {
            eventQueue.removeAll(predicate)
        }
    }

    private fun maybeFlush() {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { maybeFlush() }
            return
        }

        synchronized(eventQueue) {
            val target = delegate ?: return
            while (eventQueue.isNotEmpty()) {
                target.success(eventQueue.removeFirst())
            }
        }
    }
}
