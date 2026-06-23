package com.example.expense_intelligence

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.util.Log

class PaymentSmsReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (Telephony.Sms.Intents.SMS_RECEIVED_ACTION != intent.action) return

        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (parts.isNullOrEmpty()) return

        val body = parts.joinToString(separator = "") { it.displayMessageBody ?: "" }.trim()
        if (body.isEmpty()) return

        val sender = parts.firstOrNull()?.displayOriginatingAddress ?: ""
        val timestamp = parts.firstOrNull()?.timestampMillis ?: System.currentTimeMillis()

        if (!isFinancialSms(body, sender)) return

        Log.d(TAG, "Financial SMS from $sender (${body.length} chars)")
        SmsBridge.emit(
            mapOf(
                "address" to sender,
                "body" to body,
                "date" to timestamp,
            ),
        )
    }

    companion object {
        private const val TAG = "PaymentSmsReceiver"

        private val BANK_SENDER_HINTS = listOf(
            "hdfc", "sbi", "icici", "axis", "kotak", "bob", "pnb", "yes",
            "idfc", "indus", "canara", "union", "federal", "rbl", "bandhan",
            "paytm", "phonepe", "gpay", "upi", "vm-", "jd-", "ad-", "vk-",
        )

        fun isFinancialSms(body: String, sender: String): Boolean {
            if (PaymentNotificationListenerService.isFinancialNotification(body, "")) {
                return true
            }
            val lowerSender = sender.lowercase()
            if (BANK_SENDER_HINTS.any { lowerSender.contains(it) }) {
                return FinancialTextPatterns.matches(body)
            }
            return false
        }
    }
}

object FinancialTextPatterns {
    private val KEYWORDS = listOf(
        "debited", "credited", "paid", "payment", "spent", "received",
        "upi", "transaction", "purchase", "transfer", "sent", "withdrawn",
        "rs.", "inr", "₹", "refund", "successful", "money", "imps", "neft",
        "a/c", "acct", "account", "avl bal", "available bal", "/-",
    )

    fun matches(text: String): Boolean {
        val lower = text.lowercase()
        return KEYWORDS.any { lower.contains(it) }
    }
}
