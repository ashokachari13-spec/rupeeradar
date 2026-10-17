package com.example.expense_intelligence

import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log

class PaymentNotificationListenerService : NotificationListenerService() {

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return

        val packageName = sbn.packageName ?: ""
        // Never ingest RupeeRadar's own notifications (e.g. capture acknowledgements).
        if (packageName == applicationContext.packageName) {
            Log.d(TAG, "REJECTED: own package $packageName")
            return
        }

        val extras = sbn.notification.extras
        val title = extras.getCharSequence("android.title")?.toString() ?: ""
        val text = extras.getCharSequence("android.text")?.toString() ?: ""
        val bigText = extras.getCharSequence("android.bigText")?.toString() ?: ""
        val textLines = extras.getCharSequenceArray("android.textLines")
            ?.mapNotNull { it?.toString()?.trim() }
            ?.filter { it.isNotEmpty() }
            ?: emptyList()
        val messagingTexts = extractMessagingTexts(extras)
        val postTime = sbn.postTime

        val cleaned = NotificationTextCleaner.clean(
            packageName = packageName,
            title = title,
            text = text,
            bigText = bigText,
            textLines = textLines,
            messagingTexts = messagingTexts,
        )

        val bodyForCheck = cleaned.text.ifBlank {
            listOf(cleaned.title, cleaned.text).filter { it.isNotBlank() }.joinToString(" ")
        }

        Log.d(TAG, "PACKAGE: $packageName")
        Log.d(TAG, "CLEAN TEXT: ${cleaned.text}")

        if (isOtpMessage(bodyForCheck)) {
            Log.d(TAG, "REJECTED: OTP message")
            return
        }

        if (!isFinancialNotification(bodyForCheck, packageName)) {
            Log.d(TAG, "REJECTED BY isFinancialNotification()")
            return
        }

        val repository = NotificationQueueRepository.get(this)
        repository.enqueue(
            packageName = packageName,
            title = cleaned.title,
            text = cleaned.text,
            bigText = bigText,
            postTime = postTime,
        ) { entity ->
            if (entity == null) {
                Log.d(TAG, "Skipped duplicate fingerprint")
                return@enqueue
            }
            val payload = repository.toPayload(entity)
            Log.d(TAG, "Saved queueId=${entity.id}, emitting to Flutter")
            NotificationBridge.emit(payload)
        }
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        Log.d(TAG, "Notification listener connected")
    }

    private fun extractMessagingTexts(extras: android.os.Bundle): List<String> {
        return try {
            @Suppress("DEPRECATION")
            val messages = extras.getParcelableArray("android.messages") ?: return emptyList()
            messages.mapNotNull { parcelable ->
                (parcelable as? android.os.Bundle)?.getCharSequence("text")?.toString()?.trim()
            }.filter { it.isNotEmpty() }
        } catch (_: Exception) {
            emptyList()
        }
    }

    companion object {
        private const val TAG = "PaymentNotification"

        private val OTP_PATTERN = Regex(
            """\botp\b|one[\s-]?time password|verification code|authentication code|is the otp""",
            RegexOption.IGNORE_CASE,
        )

        private val FINANCIAL_KEYWORDS = listOf(
            "debited", "credited", "paid to", "sent to", "received from",
            "sent ₹", "sent rs", "paid ₹", "paid rs", "paid you",
            "upi ref", "utr", "upi", "withdrawn", "rs.", "inr", "₹", "/-",
            "a/c", "avl bal", "available bal", "to you", "from",
        )

        private val PROMOTIONAL_ONLY = listOf(
            "payment successful",
            "recharge successful",
            "transaction successful",
            "transfer successful",
            "cashback available",
            "offer unlocked",
            "reward points added",
            "scratch card",
            "refer and earn",
        )

        private val AMOUNT_PATTERN = Regex(
            """(?:₹|rs\.?|inr)\s*[\d,]+(?:\.\d{1,2})?|[\d,]+(?:\.\d{1,2})?\s*(?:/\-|₹|rs\.?|inr)""",
            RegexOption.IGNORE_CASE,
        )

        fun isOtpMessage(text: String): Boolean = OTP_PATTERN.containsMatchIn(text)

        fun isFinancialNotification(text: String, packageName: String): Boolean {
            if (text.isBlank()) return false
            if (isOtpMessage(text)) return false

            val lower = text.lowercase().trim()
            val normalized = lower.replace(Regex("[^a-z0-9\\s]"), " ")
                .replace(Regex("\\s+"), " ")
                .trim()

            if (PROMOTIONAL_ONLY.any { normalized == it || normalized.startsWith("$it ") }) {
                return false
            }

            val hasFinancialKeyword = FINANCIAL_KEYWORDS.any { lower.contains(it) }
            val hasAmount = AMOUNT_PATTERN.containsMatchIn(text)

            return hasFinancialKeyword || hasAmount
        }
    }
}
