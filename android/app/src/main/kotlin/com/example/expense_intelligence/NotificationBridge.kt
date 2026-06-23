package com.example.expense_intelligence

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

object NotificationBridge {
    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val pendingPayloads = mutableListOf<Map<String, Any>>()

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
        if (sink != null) {
            flushPending()
        }
    }

    fun emit(payload: Map<String, Any>) {
        mainHandler.post {
            val sink = eventSink
            if (sink != null) {
                sink.success(payload)
            } else {
                pendingPayloads.add(payload)
            }
        }
    }

    private fun flushPending() {
        val sink = eventSink ?: return
        for (payload in pendingPayloads) {
            sink.success(payload)
        }
        pendingPayloads.clear()
    }
}
