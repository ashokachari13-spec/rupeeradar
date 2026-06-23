package com.example.expense_intelligence

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.MethodChannel

object ShareIntentBridge {
    private var methodChannel: MethodChannel? = null
    private var pendingText: String? = null
    private var pendingImagePath: String? = null
    private var lastImagePath: String? = null
    private var lastImageAtMs: Long = 0L

    fun setMethodChannel(channel: MethodChannel?) {
        methodChannel = channel
        flushPending()
    }

    fun onShareText(text: String) {
        if (methodChannel != null) {
            methodChannel?.invokeMethod("onShareText", text)
        } else {
            pendingText = text
        }
    }

    fun onShareStarted() {
        methodChannel?.invokeMethod("onShareStarted", null)
    }

    fun onShareImage(path: String) {
        val now = System.currentTimeMillis()
        if (path == lastImagePath && now - lastImageAtMs < 5000) {
            return
        }
        lastImagePath = path
        lastImageAtMs = now

        if (methodChannel != null) {
            methodChannel?.invokeMethod("onShareImage", path)
        } else {
            pendingImagePath = path
        }
    }

    fun onShareError(message: String) {
        if (methodChannel != null) {
            methodChannel?.invokeMethod("onShareError", message)
        }
    }

    private fun flushPending() {
        pendingText?.let {
            methodChannel?.invokeMethod("onShareText", it)
            pendingText = null
        }
        pendingImagePath?.let {
            methodChannel?.invokeMethod("onShareImage", it)
            pendingImagePath = null
        }
    }

    fun isUsageAccessGranted(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                android.os.Process.myUid(),
                context.packageName,
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                android.os.Process.myUid(),
                context.packageName,
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    fun openUsageAccessSettings(context: Context) {
        context.startActivity(
            Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
        )
    }
}
