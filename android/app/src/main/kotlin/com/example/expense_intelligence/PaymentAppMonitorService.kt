package com.example.expense_intelligence

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat

class PaymentAppMonitorService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private var paymentAppStartTime: Long = 0
    private var lastForegroundPackage: String? = null
    private var reminderSentForSession = false

    private val pollRunnable = object : Runnable {
        override fun run() {
            checkForegroundApp()
            handler.postDelayed(this, POLL_INTERVAL_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildServiceNotification())
        handler.post(pollRunnable)
        Log.d(TAG, "Payment app monitor started")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        handler.removeCallbacks(pollRunnable)
        super.onDestroy()
    }

    private fun checkForegroundApp() {
        val usageStatsManager =
            getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return

        val end = System.currentTimeMillis()
        val begin = end - 15_000
        val events = usageStatsManager.queryEvents(begin, end)
        val event = UsageEvents.Event()

        var currentPackage: String? = null
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND ||
                event.eventType == UsageEvents.Event.ACTIVITY_RESUMED
            ) {
                currentPackage = event.packageName
            }
        }

        if (currentPackage == null) return

        if (PAYMENT_PACKAGES.contains(currentPackage)) {
            if (lastForegroundPackage != currentPackage) {
                paymentAppStartTime = System.currentTimeMillis()
                reminderSentForSession = false
                lastForegroundPackage = currentPackage
            } else if (!reminderSentForSession) {
                val elapsed = System.currentTimeMillis() - paymentAppStartTime
                if (elapsed >= REMINDER_THRESHOLD_MS) {
                    reminderSentForSession = true
                    UsageMonitorBridge.emitReminder()
                    Log.d(TAG, "Payment app reminder triggered for $currentPackage")
                }
            }
        } else {
            lastForegroundPackage = currentPackage
            paymentAppStartTime = 0
            reminderSentForSession = false
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Payment Monitor",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Monitors payment app usage for expense reminders"
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    private fun buildServiceNotification(): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("RupeeRadar active")
            .setContentText("Monitoring payment apps for expense reminders")
            .setSmallIcon(android.R.drawable.ic_menu_info_details)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .build()
    }

    companion object {
        private const val TAG = "PaymentAppMonitor"
        private const val CHANNEL_ID = "payment_monitor_channel"
        private const val NOTIFICATION_ID = 9001
        private const val POLL_INTERVAL_MS = 10_000L
        private const val REMINDER_THRESHOLD_MS = 30_000L

        val PAYMENT_PACKAGES = setOf(
            "com.google.android.apps.nbu.paisa.user",
            "com.phonepe.app",
            "net.one97.paytm",
            "in.org.npci.upiapp",
            "in.amazon.mShop.android.shopping",
            "com.dreamplug.androidapp",
            "com.mobikwik_new",
            "com.freecharge.android",
            "com.csam.icici.bank.imobile",
            "com.sbi.lotusintouch",
            "com.snapwork.hdfc",
            "com.axis.mobile",
        )
    }
}
