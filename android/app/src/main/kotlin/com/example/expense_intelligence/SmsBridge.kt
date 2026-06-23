package com.example.expense_intelligence

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

object SmsBridge {
    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val pendingPayloads = mutableListOf<Map<String, Any>>()
    private val recentKeys = mutableListOf<Pair<String, Long>>()

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
        if (sink != null) {
            flushPending()
        }
    }

    fun emit(payload: Map<String, Any>) {
        mainHandler.post {
            val key = buildKey(payload)
            val now = System.currentTimeMillis()
            recentKeys.removeAll { now - it.second > 120_000 }
            if (recentKeys.any { it.first == key }) return@post
            recentKeys.add(key to now)

            val sink = eventSink
            if (sink != null) {
                sink.success(payload)
            } else {
                pendingPayloads.add(payload)
            }
        }
    }

    private fun buildKey(payload: Map<String, Any>): String {
        val address = payload["address"] as? String ?: ""
        val body = payload["body"] as? String ?: ""
        val date = payload["date"] as? Long ?: 0L
        return "$address|${body.hashCode()}|$date"
    }

    private fun flushPending() {
        val sink = eventSink ?: return
        for (payload in pendingPayloads) {
            sink.success(payload)
        }
        pendingPayloads.clear()
    }
}
