package com.example.expense_intelligence

import io.flutter.plugin.common.MethodChannel

object UsageMonitorBridge {
    private var methodChannel: MethodChannel? = null

    fun setMethodChannel(channel: MethodChannel?) {
        methodChannel = channel
    }

    fun emitReminder() {
        methodChannel?.invokeMethod("onPaymentAppReminder", null)
    }
}
