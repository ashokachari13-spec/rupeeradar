package com.example.expense_intelligence

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.Manifest
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.ParcelFileDescriptor
import android.provider.Settings
import android.text.TextUtils
import android.util.Log
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import kotlinx.coroutines.runBlocking

class MainActivity : FlutterActivity() {

    private var shareChannel: MethodChannel? = null
    private var usageChannel: MethodChannel? = null
    private var lastShareKey: String? = null
    private var lastShareAtMs: Long = 0L

    override fun onCreate(savedInstanceState: Bundle?) {
        // Android 12+ system splash — dismiss as soon as Flutter draws (no second Flutter splash).
        val splashScreen = installSplashScreen()
        splashScreen.setKeepOnScreenCondition { false }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isNotificationAccessEnabled" -> {
                    result.success(isNotificationAccessEnabled())
                }
                "openNotificationSettings" -> {
                    startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                    result.success(null)
                }
                "getInboxSms" -> {
                    result.success(readInboxSms())
                }
                "getPendingNotifications" -> {
                    runBlocking {
                        val repo = NotificationQueueRepository.get(this@MainActivity)
                        val pending = repo.getPending()
                        result.success(pending.map { repo.toPayload(it) })
                    }
                }
                "markNotificationsProcessed" -> {
                    val ids = (call.argument<List<Number>>("ids") ?: emptyList())
                        .map { it.toLong() }
                    val status = call.argument<String>("status")
                        ?: NotificationEntity.STATUS_PROCESSED
                    runBlocking {
                        NotificationQueueRepository.get(this@MainActivity)
                            .markProcessed(ids, status)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        shareChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SHARE_CHANNEL,
        ).also { channel ->
            ShareIntentBridge.setMethodChannel(channel)
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialShare" -> {
                        handleShareIntent(intent)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        usageChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            USAGE_CHANNEL,
        ).also { channel ->
            UsageMonitorBridge.setMethodChannel(channel)
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "isUsageAccessGranted" -> {
                        result.success(ShareIntentBridge.isUsageAccessGranted(this))
                    }
                    "openUsageAccessSettings" -> {
                        ShareIntentBridge.openUsageAccessSettings(this)
                        result.success(null)
                    }
                    "startMonitoring" -> {
                        if (ShareIntentBridge.isUsageAccessGranted(this)) {
                            val serviceIntent = Intent(this, PaymentAppMonitorService::class.java)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(serviceIntent)
                            } else {
                                startService(serviceIntent)
                            }
                        }
                        result.success(null)
                    }
                    "stopMonitoring" -> {
                        stopService(Intent(this, PaymentAppMonitorService::class.java))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EVENT_CHANNEL,
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                NotificationBridge.setEventSink(events)
            }

            override fun onCancel(arguments: Any?) {
                NotificationBridge.setEventSink(null)
            }
        })

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SMS_EVENT_CHANNEL,
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                SmsBridge.setEventSink(events)
            }

            override fun onCancel(arguments: Any?) {
                SmsBridge.setEventSink(null)
            }
        })
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent)
    }

    private fun handleShareIntent(intent: Intent?) {
        if (intent == null) return
        val action = intent.action ?: return
        if (Intent.ACTION_SEND != action && Intent.ACTION_SEND_MULTIPLE != action) return

        val imageUri = extractSharedImageUri(intent)
        val shareKey = imageUri?.toString() ?: intent.getStringExtra(Intent.EXTRA_TEXT) ?: action
        val now = System.currentTimeMillis()
        if (shareKey == lastShareKey && now - lastShareAtMs < 4000) {
            Log.d(TAG, "Skipping duplicate share intent")
            intent.action = null
            return
        }
        lastShareKey = shareKey
        lastShareAtMs = now

        if (imageUri != null) {
            Log.d(TAG, "Share image URI: $imageUri")
            ShareIntentBridge.onShareStarted()
            val path = copyImageToCache(imageUri)
            if (path != null) {
                ShareIntentBridge.onShareImage(path)
            } else {
                Log.e(TAG, "Failed to copy shared image to cache")
                ShareIntentBridge.onShareError(
                    "Could not load screenshot from payment app. Try sharing from the payment success screen.",
                )
            }
            intent.action = null
            return
        }

        val type = intent.type ?: ""
        if (type.startsWith("text/") || intent.hasExtra(Intent.EXTRA_TEXT)) {
            val text = intent.getStringExtra(Intent.EXTRA_TEXT)
                ?: intent.getStringExtra(Intent.EXTRA_SUBJECT)
                ?: ""
            if (text.isNotBlank()) {
                Log.d(TAG, "Share text received (${text.length} chars)")
                ShareIntentBridge.onShareText(text)
            }
        }

        intent.action = null
    }

    private fun extractSharedImageUri(intent: Intent): Uri? {
        val streamUri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
        if (streamUri != null) return streamUri

        val clip = intent.clipData
        if (clip != null) {
            for (i in 0 until clip.itemCount) {
                val item = clip.getItemAt(i)
                if (item.uri != null) return item.uri
            }
        }

        if (Intent.ACTION_SEND_MULTIPLE == intent.action) {
            val uris = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM)
            }
            if (!uris.isNullOrEmpty()) return uris[0]
        }

        return null
    }

    private fun copyImageToCache(uri: Uri): String? {
        val extension = when {
            uri.toString().contains(".png", ignoreCase = true) -> "png"
            else -> "jpg"
        }
        val file = File(cacheDir, "shared_receipt_${System.currentTimeMillis()}.$extension")

        try {
            if (uri.scheme == "file") {
                val source = File(uri.path ?: return null)
                if (source.exists() && source.length() > 0) {
                    source.copyTo(file, overwrite = true)
                    if (file.length() > 0) return file.absolutePath
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "file scheme copy failed", e)
        }

        try {
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(file).use { output -> input.copyTo(output) }
            }
            if (file.exists() && file.length() > 0) {
                Log.d(TAG, "Image copied via stream to ${file.absolutePath}")
                return file.absolutePath
            }
        } catch (e: Exception) {
            Log.w(TAG, "openInputStream failed", e)
        }

        try {
            contentResolver.openAssetFileDescriptor(uri, "r")?.use { afd ->
                afd.createInputStream()?.use { input ->
                    FileOutputStream(file).use { output -> input.copyTo(output) }
                }
            }
            if (file.exists() && file.length() > 0) {
                Log.d(TAG, "Image copied via asset fd to ${file.absolutePath}")
                return file.absolutePath
            }
        } catch (e: Exception) {
            Log.w(TAG, "openAssetFileDescriptor failed", e)
        }

        try {
            val pfd: ParcelFileDescriptor? = contentResolver.openFileDescriptor(uri, "r")
            pfd?.use { descriptor ->
                BitmapFactory.decodeFileDescriptor(descriptor.fileDescriptor)?.let { bitmap ->
                    FileOutputStream(file).use { output ->
                        val format = if (extension == "png") {
                            android.graphics.Bitmap.CompressFormat.PNG
                        } else {
                            android.graphics.Bitmap.CompressFormat.JPEG
                        }
                        bitmap.compress(format, 95, output)
                    }
                    bitmap.recycle()
                }
            }
            if (file.exists() && file.length() > 0) {
                Log.d(TAG, "Image copied via bitmap decode to ${file.absolutePath}")
                return file.absolutePath
            }
        } catch (e: Exception) {
            Log.e(TAG, "copyImageToCache bitmap fallback failed", e)
        }

        return null
    }

    private fun readInboxSms(): List<Map<String, Any?>> {
        if (checkSelfPermission(Manifest.permission.READ_SMS) != PackageManager.PERMISSION_GRANTED) {
            Log.w(TAG, "READ_SMS permission not granted")
            return emptyList()
        }

        val messages = mutableListOf<Map<String, Any?>>()
        val cursor = contentResolver.query(
            Uri.parse("content://sms/inbox"),
            arrayOf("address", "body", "date"),
            null,
            null,
            "date DESC LIMIT 200",
        )

        cursor?.use {
            val addressIndex = it.getColumnIndex("address")
            val bodyIndex = it.getColumnIndex("body")
            val dateIndex = it.getColumnIndex("date")

            while (it.moveToNext()) {
                messages.add(
                    mapOf(
                        "address" to it.getString(addressIndex),
                        "body" to it.getString(bodyIndex),
                        "date" to it.getLong(dateIndex),
                    ),
                )
            }
        }

        return messages
    }

    private fun isNotificationAccessEnabled(): Boolean {
        val flat = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ) ?: return false

        val component = ComponentName(this, PaymentNotificationListenerService::class.java)
        val enabled = TextUtils.SimpleStringSplitter(':').apply {
            setString(flat)
        }

        while (enabled.hasNext()) {
            val name = ComponentName.unflattenFromString(enabled.next())
            if (name != null && name == component) {
                return true
            }
        }
        return false
    }

    companion object {
        private const val TAG = "MainActivity"
        private const val METHOD_CHANNEL = "com.example.expense_intelligence/notifications"
        private const val EVENT_CHANNEL = "com.example.expense_intelligence/notification_stream"
        private const val SMS_EVENT_CHANNEL = "com.example.expense_intelligence/sms_stream"
        private const val SHARE_CHANNEL = "com.example.expense_intelligence/share"
        private const val USAGE_CHANNEL = "com.example.expense_intelligence/usage_monitor"
    }
}
